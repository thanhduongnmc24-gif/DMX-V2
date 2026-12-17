import {
  SUPER_ADMIN_USERNAME,
  buildSessionCookie,
  ensureUsersSchema,
  formatPublicUser,
  isSuperAdminUser,
  jsonResponse,
  requireAuth,
  signJwt,
} from '../../_lib/auth.js';
import { DEFAULT_TENANT_ID, normalizeTenantId, parseOptionalTenantId } from '../../_lib/tenant.js';

async function safeCollectTenantCounts(db, sql, binds = []) {
  try {
    const { results } = await db.prepare(sql).bind(...binds).all();
    return results || [];
  } catch {
    return [];
  }
}

/**
 * GET /api/auth/tenants
 * Chỉ dành riêng cho tài khoản siêu cấp `duongnt`: liệt kê toàn bộ các cụm tài khoản khác có dữ liệu trên Web 275.
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;
  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Không tìm thấy tài nguyên yêu cầu.' }, 403);
  }

  await ensureUsersSchema(env);

  const [userRows, postRows, pgRows, staffRows, checkinRows, flyerRows, couponRows, orderRows, mapRows, settingRows] =
    await Promise.all([
      safeCollectTenantCounts(
        env.DB,
        'SELECT tenant_id, COUNT(*) AS cnt FROM users WHERE lower(username) <> ? GROUP BY tenant_id',
        [SUPER_ADMIN_USERNAME]
      ),
      safeCollectTenantCounts(env.DB, 'SELECT tenant_id, COUNT(*) AS cnt FROM posts GROUP BY tenant_id'),
      safeCollectTenantCounts(env.DB, 'SELECT tenant_id, COUNT(*) AS cnt FROM pg_staff GROUP BY tenant_id'),
      safeCollectTenantCounts(env.DB, 'SELECT tenant_id, COUNT(*) AS cnt FROM staff_schedules GROUP BY tenant_id'),
      safeCollectTenantCounts(env.DB, 'SELECT tenant_id, COUNT(*) AS cnt FROM checkins GROUP BY tenant_id'),
      safeCollectTenantCounts(env.DB, 'SELECT tenant_id, 1 AS cnt FROM flyer_assignments GROUP BY tenant_id'),
      safeCollectTenantCounts(env.DB, 'SELECT tenant_id, COUNT(*) AS cnt FROM coupons GROUP BY tenant_id'),
      safeCollectTenantCounts(env.DB, 'SELECT tenant_id, COUNT(*) AS cnt FROM order_requests GROUP BY tenant_id'),
      safeCollectTenantCounts(env.DB, 'SELECT tenant_id, 1 AS cnt FROM map_workspace_state GROUP BY tenant_id'),
      safeCollectTenantCounts(env.DB, 'SELECT DISTINCT tenant_id, 1 AS cnt FROM app_settings'),
    ]);

  const byTenant = new Map();
  const ensureEntry = (rawTid) => {
    const tid = normalizeTenantId(rawTid, DEFAULT_TENANT_ID);
    if (!byTenant.has(tid)) {
      byTenant.set(tid, {
        tenant_id: tid,
        user_count: 0,
        post_count: 0,
        pg_count: 0,
        schedule_count: 0,
        checkin_count: 0,
        coupon_count: 0,
        order_count: 0,
        has_flyer_plan: false,
        has_map_state: false,
      });
    }
    return byTenant.get(tid);
  };

  ensureEntry(DEFAULT_TENANT_ID);
  ensureEntry(auth.user.tenant_id);

  for (const r of userRows) ensureEntry(r.tenant_id).user_count = Number(r.cnt || 0);
  for (const r of postRows) ensureEntry(r.tenant_id).post_count = Number(r.cnt || 0);
  for (const r of pgRows) ensureEntry(r.tenant_id).pg_count = Number(r.cnt || 0);
  for (const r of staffRows) ensureEntry(r.tenant_id).schedule_count = Number(r.cnt || 0);
  for (const r of checkinRows) ensureEntry(r.tenant_id).checkin_count = Number(r.cnt || 0);
  for (const r of couponRows) ensureEntry(r.tenant_id).coupon_count = Number(r.cnt || 0);
  for (const r of orderRows) ensureEntry(r.tenant_id).order_count = Number(r.cnt || 0);
  for (const r of flyerRows) ensureEntry(r.tenant_id).has_flyer_plan = true;
  for (const r of mapRows) ensureEntry(r.tenant_id).has_map_state = true;
  for (const r of settingRows) ensureEntry(r.tenant_id);

  const tenants = Array.from(byTenant.values()).sort((a, b) => {
    if (a.tenant_id === auth.user.tenant_id) return -1;
    if (b.tenant_id === auth.user.tenant_id) return 1;
    return a.tenant_id.localeCompare(b.tenant_id, 'vi');
  });

  return jsonResponse({
    ok: true,
    active_tenant_id: auth.user.tenant_id,
    tenants,
  });
}

/**
 * POST /api/auth/tenants
 * Chuyển cụm dữ liệu đang xem trên Web 275 cho riêng tài khoản siêu cấp `duongnt`.
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;
  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Không tìm thấy tài nguyên yêu cầu.' }, 403);
  }

  const body = await request.json().catch(() => null);
  const nextTenant = parseOptionalTenantId(body?.tenant_id ?? body?.workspace ?? '');
  if (!nextTenant) {
    return jsonResponse({ error: 'Mã cụm Web không hợp lệ.' }, 400);
  }

  const row = await env.DB.prepare(
    'SELECT id, tenant_id, username, display_name, role, account_type, can_post, is_active, token_version, created_at FROM users WHERE id = ?'
  )
    .bind(auth.user.id)
    .first();
  if (!row) {
    return jsonResponse({ error: 'Phiên đăng nhập không hợp lệ.' }, 401);
  }

  const updatedUser = formatPublicUser(row, nextTenant);
  const token = await signJwt(
    {
      sub: updatedUser.id,
      tid: nextTenant,
      role: 'admin',
      sa: 1,
      tv: Number(row.token_version ?? 1),
    },
    env.JWT_SECRET
  );

  return jsonResponse(
    {
      ok: true,
      tenant_id: nextTenant,
      user: updatedUser,
    },
    200,
    { 'Set-Cookie': buildSessionCookie(token, request) }
  );
}
