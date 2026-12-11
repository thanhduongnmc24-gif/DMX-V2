import { jsonResponse, requireAdmin, requireStaff } from '../../_lib/auth.js';
import {
  ensureCouponsTable,
  getCouponCategories,
  parseCouponClipboardText,
} from '../../_lib/coupons.js';
import { getUserTenantId } from '../../_lib/tenant.js';

function getTodayKeyVN() {
  // Giờ Việt Nam UTC+7
  const vn = new Date(Date.now() + 7 * 3600 * 1000);
  const y = vn.getUTCFullYear();
  const m = vn.getUTCMonth() + 1;
  const d = vn.getUTCDate();
  return y * 10000 + m * 100 + d;
}

function parseDateKey(ddmmyyyy) {
  const m = String(ddmmyyyy || '').match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/);
  if (!m) return null;
  return Number(m[3]) * 10000 + Number(m[2]) * 100 + Number(m[1]);
}

async function getShowExpiredSetting(env, tenantId) {
  try {
    const row = await env.DB.prepare(
      "SELECT value FROM app_settings WHERE tenant_id = ? AND key = 'show_expired_coupons'"
    )
      .bind(tenantId)
      .first();
    return row?.value === '1';
  } catch {
    return false;
  }
}

/**
 * GET /api/coupons?category=...&date=...
 * Trả về danh sách model còn mã (có áp dụng tùy chọn ẩn/hiện ngày cũ theo giờ VN) và các mã user đã lấy
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireStaff(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureCouponsTable(env);

  const url = new URL(request.url);
  const category = (url.searchParams.get('category') || '').trim();
  const couponDate = (url.searchParams.get('date') || '').trim();

  const [showExpired, categories] = await Promise.all([
    getShowExpiredSetting(env, tenantId),
    getCouponCategories(env, tenantId),
  ]);
  const todayKey = getTodayKeyVN();
  const isDateAllowed = (dateStr) => {
    if (showExpired) return true;
    const key = parseDateKey(dateStr);
    if (key === null) return true;
    return key >= todayKey;
  };

  // Lấy toàn bộ nhóm mã còn khả dụng rồi lọc theo tùy chọn ngày cũ (đảm bảo category_counts, dates và models luôn đồng bộ)
  const { results: allGroups } = await env.DB.prepare(
    `SELECT category, coupon_date, model, COUNT(*) AS available_count
     FROM coupons
     WHERE tenant_id = ? AND status = 'available'
     GROUP BY category, coupon_date, model
     ORDER BY coupon_date ASC, model ASC`
  )
    .bind(tenantId)
    .all();

  const visibleGroups = (allGroups || []).filter((g) => isDateAllowed(g.coupon_date));

  const categoryCounts = {};
  for (const c of categories) categoryCounts[c] = 0;
  for (const g of visibleGroups) {
    categoryCounts[g.category] = (categoryCounts[g.category] || 0) + Number(g.available_count || 0);
  }

  const effectiveCategory =
    category && category !== 'ALL' && categories.includes(category)
      ? category
      : category === 'ALL'
        ? 'ALL'
        : categories[0];

  const byCat =
    effectiveCategory && effectiveCategory !== 'ALL'
      ? visibleGroups.filter((g) => g.category === effectiveCategory)
      : visibleGroups;

  const dateSet = new Set(byCat.map((g) => g.coupon_date));
  const availableDates = Array.from(dateSet).sort((a, b) => (parseDateKey(a) || 0) - (parseDateKey(b) || 0));

  const models =
    couponDate && couponDate !== 'ALL'
      ? byCat.filter((g) => g.coupon_date === couponDate)
      : byCat;

  // Lấy 20 mã gần nhất mà tài khoản hiện tại đã nhận
  const { results: myClaimed } = await env.DB.prepare(
    `SELECT id, category, coupon_date, model, code, claimed_at
     FROM coupons
     WHERE tenant_id = ? AND status = 'claimed' AND claimed_by = ?
     ORDER BY claimed_at DESC
     LIMIT 20`
  )
    .bind(tenantId, auth.user.id)
    .all();

  return jsonResponse({
    categories,
    selected_category: effectiveCategory,
    category_counts: categoryCounts,
    dates: availableDates,
    models,
    my_claimed: myClaimed || [],
    show_expired_coupons: showExpired,
  });
}

/**
 * POST /api/coupons (chỉ Admin)
 * Nhập hàng loạt mã coupon từ văn bản dán clipboard
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureCouponsTable(env);

  const body = await request.json().catch(() => null);
  const rawText = String(body?.raw_text || '');
  const forcedCategory = String(body?.category || 'AUTO').trim();

  const categories = await getCouponCategories(env, tenantId);
  const { items: parsed, duplicateInText } = parseCouponClipboardText(rawText, forcedCategory, categories);
  if (parsed.length === 0) {
    return jsonResponse(
      {
        error:
          'Không tìm thấy dòng mã Coupon hợp lệ nào. Đảm bảo mỗi dòng có dạng: Ngày DD/MM/YYYY : ... dùng cho <Tên Model>: <Mã DMX...>',
      },
      400
    );
  }

  const now = Date.now();
  let inserted = 0;
  let duplicateInDb = 0;

  const stmt = env.DB.prepare(
    `INSERT OR IGNORE INTO coupons (tenant_id, category, coupon_date, model, code, status, created_at)
     VALUES (?, ?, ?, ?, ?, 'available', ?)`
  );

  for (let i = 0; i < parsed.length; i += 50) {
    const chunk = parsed.slice(i, i + 50);
    const results = await env.DB.batch(
      chunk.map((item) => stmt.bind(tenantId, item.category, item.coupon_date, item.model, item.code, now))
    );
    for (const r of results) {
      if (r.meta && r.meta.changes > 0) inserted += 1;
      else duplicateInDb += 1;
    }
  }

  const totalDuplicate = duplicateInText + duplicateInDb;

  return jsonResponse(
    {
      ok: true,
      parsed_count: parsed.length + duplicateInText,
      inserted_count: inserted,
      skipped_count: totalDuplicate,
      duplicate_in_text: duplicateInText,
      duplicate_in_db: duplicateInDb,
    },
    201
  );
}

/**
 * DELETE /api/coupons?id=... | ?clear_claimed=1 | ?clear_all=1 (chỉ Admin)
 */
export async function onRequestDelete(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureCouponsTable(env);

  const url = new URL(request.url);
  const id = Number(url.searchParams.get('id'));
  const clearClaimed = url.searchParams.get('clear_claimed') === '1';
  const clearAll = url.searchParams.get('clear_all') === '1';

  if (clearAll) {
    const res = await env.DB.prepare('DELETE FROM coupons WHERE tenant_id = ?').bind(tenantId).run();
    return jsonResponse({ ok: true, deleted: res.meta?.changes || 0 });
  }

  if (clearClaimed) {
    const res = await env.DB.prepare("DELETE FROM coupons WHERE tenant_id = ? AND status = 'claimed'")
      .bind(tenantId)
      .run();
    return jsonResponse({ ok: true, deleted: res.meta?.changes || 0 });
  }

  if (!Number.isInteger(id) || id <= 0) {
    return jsonResponse({ error: 'Thiếu ID mã cần xóa.' }, 400);
  }

  await env.DB.prepare('DELETE FROM coupons WHERE id = ? AND tenant_id = ?').bind(id, tenantId).run();
  return jsonResponse({ ok: true });
}
