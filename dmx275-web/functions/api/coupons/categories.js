import { jsonResponse, requireAdmin, requireStaff } from '../../_lib/auth.js';
import {
  MAX_COUPON_CATEGORIES,
  ensureCouponsTable,
  getCouponCategories,
  saveCouponCategories,
} from '../../_lib/coupons.js';
import { getUserTenantId } from '../../_lib/tenant.js';

/**
 * GET /api/coupons/categories
 * Trả về danh sách tên ngành hàng Coupon hiện tại của tenant
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireStaff(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  const categories = await getCouponCategories(env, tenantId);
  return jsonResponse({ categories });
}

/**
 * PUT /api/coupons/categories (chỉ Admin)
 * Hỗ trợ đổi tên ngành hàng, thêm ngành hàng mới và xóa ngành hàng chưa có mã
 * Body: { items: [{ old_name?: string|null, name: string }] } hoặc { categories: string[] }
 */
export async function onRequestPut(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureCouponsTable(env);

  const body = await request.json().catch(() => null);
  const currentCategories = await getCouponCategories(env, tenantId);

  let parsedItems = null;
  if (Array.isArray(body?.items)) {
    parsedItems = body.items.map((it) => ({
      old_name: it?.old_name ? String(it.old_name).trim() : null,
      name: String(it?.name || '').trim().replace(/\s+/g, ' '),
    }));
  } else if (Array.isArray(body?.categories)) {
    parsedItems = body.categories.map((name, idx) => ({
      old_name: currentCategories[idx] || null,
      name: String(name || '').trim().replace(/\s+/g, ' '),
    }));
  }

  if (!parsedItems || parsedItems.length === 0) {
    return jsonResponse({ error: 'Cần có ít nhất 1 ngành hàng.' }, 400);
  }
  if (parsedItems.length > MAX_COUPON_CATEGORIES) {
    return jsonResponse({ error: `Tối đa ${MAX_COUPON_CATEGORIES} ngành hàng.` }, 400);
  }

  const seenLower = new Set();
  for (let i = 0; i < parsedItems.length; i++) {
    const name = parsedItems[i].name;
    if (!name) {
      return jsonResponse({ error: `Tên ngành hàng #${i + 1} không được để trống.` }, 400);
    }
    if (name.length > 60) {
      return jsonResponse({ error: `Tên ngành hàng #${i + 1} tối đa 60 ký tự.` }, 400);
    }
    const key = name.toLowerCase();
    if (seenLower.has(key)) {
      return jsonResponse({ error: `Tên ngành hàng "${name}" bị trùng lặp.` }, 400);
    }
    seenLower.add(key);
  }

  // Kiểm tra các ngành hàng bị xóa khỏi danh sách: không cho xóa nếu đang có mã Coupon trong kho
  const keptOldNames = new Set(parsedItems.map((it) => it.old_name).filter(Boolean));
  const removedNames = currentCategories.filter((c) => !keptOldNames.has(c));
  for (const rem of removedNames) {
    const row = await env.DB.prepare(
      'SELECT COUNT(*) AS cnt FROM coupons WHERE tenant_id = ? AND category = ?'
    )
      .bind(tenantId, rem)
      .first();
    const cnt = Number(row?.cnt || 0);
    if (cnt > 0) {
      return jsonResponse(
        {
          error: `Không thể xóa ngành hàng "${rem}" vì đang có ${cnt} mã Coupon trong kho. Hãy đổi tên hoặc xóa mã trước.`,
        },
        409
      );
    }
  }

  // Xác định các ngành hàng bị đổi tên (chỉ đổi những ngành cũ thực sự tồn tại và có tên mới khác tên cũ)
  const changes = [];
  const usedOld = new Set();
  for (let i = 0; i < parsedItems.length; i++) {
    const it = parsedItems[i];
    if (
      it.old_name &&
      currentCategories.includes(it.old_name) &&
      !usedOld.has(it.old_name) &&
      it.old_name !== it.name
    ) {
      usedOld.add(it.old_name);
      changes.push({
        index: i,
        old_name: it.old_name,
        new_name: it.name,
      });
    }
  }

  if (changes.length > 0) {
    const stamp = Date.now();
    const statements = [];
    // Bước 1: Đổi sang tên tạm để tránh xung đột khi hoán đổi tên giữa 2 ngành hàng
    for (const ch of changes) {
      const tmpName = `__tmp_cat_${stamp}_${ch.index}__`;
      statements.push(
        env.DB.prepare('UPDATE coupons SET category = ? WHERE tenant_id = ? AND category = ?').bind(
          tmpName,
          tenantId,
          ch.old_name
        )
      );
    }
    // Bước 2: Đổi từ tên tạm sang tên mới chính thức
    for (const ch of changes) {
      const tmpName = `__tmp_cat_${stamp}_${ch.index}__`;
      statements.push(
        env.DB.prepare('UPDATE coupons SET category = ? WHERE tenant_id = ? AND category = ?').bind(
          ch.new_name,
          tenantId,
          tmpName
        )
      );
    }
    await env.DB.batch(statements);
  }

  const nextCategories = parsedItems.map((it) => it.name);
  await saveCouponCategories(env, tenantId, nextCategories);

  return jsonResponse({
    ok: true,
    categories: nextCategories,
    renamed: changes,
    removed: removedNames,
  });
}
