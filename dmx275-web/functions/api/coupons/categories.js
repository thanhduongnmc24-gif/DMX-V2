import { jsonResponse, requireAdmin, requireStaff } from '../../_lib/auth.js';
import {
  DEFAULT_COUPON_CATEGORIES,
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
 * Đổi tên các ngành hàng Coupon và đồng bộ toàn bộ mã Coupon hiện có trong kho của tenant
 */
export async function onRequestPut(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureCouponsTable(env);

  const body = await request.json().catch(() => null);
  const rawList = Array.isArray(body?.categories) ? body.categories : null;
  if (!rawList || rawList.length !== DEFAULT_COUPON_CATEGORIES.length) {
    return jsonResponse(
      { error: `Cần truyền đủ ${DEFAULT_COUPON_CATEGORIES.length} tên ngành hàng.` },
      400
    );
  }

  const nextCategories = rawList.map((item) => String(item || '').trim().replace(/\s+/g, ' '));
  for (let i = 0; i < nextCategories.length; i++) {
    if (!nextCategories[i]) {
      return jsonResponse({ error: `Tên ngành hàng #${i + 1} không được để trống.` }, 400);
    }
    if (nextCategories[i].length > 60) {
      return jsonResponse({ error: `Tên ngành hàng #${i + 1} tối đa 60 ký tự.` }, 400);
    }
  }

  const seenLower = new Set();
  for (const name of nextCategories) {
    const key = name.toLowerCase();
    if (seenLower.has(key)) {
      return jsonResponse({ error: `Tên ngành hàng "${name}" bị trùng lặp.` }, 400);
    }
    seenLower.add(key);
  }

  const currentCategories = await getCouponCategories(env, tenantId);
  const changes = [];
  for (let i = 0; i < currentCategories.length; i++) {
    if (currentCategories[i] !== nextCategories[i]) {
      changes.push({
        index: i,
        old_name: currentCategories[i],
        new_name: nextCategories[i],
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

  await saveCouponCategories(env, tenantId, nextCategories);

  return jsonResponse({
    ok: true,
    categories: nextCategories,
    renamed: changes,
  });
}
