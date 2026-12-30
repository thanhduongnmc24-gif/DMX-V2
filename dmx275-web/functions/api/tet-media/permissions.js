import { isSuperAdminUser, jsonResponse, requireAuth, SUPER_ADMIN_USERNAME } from '../../_lib/auth.js';
import { ensureTetMediaSettingsTable, getTetMediaConfig, resolveTetMediaAccess } from '../../_lib/tet-media.js';
import { getUserTenantId } from '../../_lib/tenant.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTetMediaAccess(env, auth.user);
  if (!access.canManageStaff && !access.canToggleTenant) {
    return jsonResponse({ error: 'Bạn không có quyền quản trị phân quyền Truyền thông Tết.' }, 403);
  }

  const tenantId = getUserTenantId(auth.user);
  const cfg = await getTetMediaConfig(env, tenantId);

  const { results: staffRows } = await env.DB.prepare(
    `SELECT id, username, display_name, role, account_type, is_active
     FROM users
     WHERE tenant_id = ?
       AND LOWER(username) != ?
       AND is_active = 1
       AND role NOT IN ('guest', 'pg_manager', 'admin')
     ORDER BY display_name ASC, username ASC`
  )
    .bind(tenantId, SUPER_ADMIN_USERNAME)
    .all();

  const allowedSet = new Set(cfg.allowedUsers);
  const staff = (staffRows || []).map((u) => {
    const uname = String(u.username || '').trim().toLowerCase();
    return {
      id: u.id,
      username: uname,
      display_name: u.display_name || u.username,
      role: u.role,
      allowed: allowedSet.has(uname),
    };
  });

  return jsonResponse({
    ok: true,
    tenant_id: tenantId,
    tenant_enabled: cfg.enabled,
    can_toggle_tenant: isSuperAdminUser(auth.user),
    allowed_users: cfg.allowedUsers,
    staff,
  });
}

export async function onRequestPut(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTetMediaAccess(env, auth.user);
  if (!access.canManageStaff && !access.canToggleTenant) {
    return jsonResponse({ error: 'Bạn không có quyền thay đổi phân quyền Truyền thông Tết.' }, 403);
  }

  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Dữ liệu không hợp lệ.' }, 400);
  }

  const tenantId = getUserTenantId(auth.user);
  await ensureTetMediaSettingsTable(env);
  const now = Date.now();
  const isSuper = isSuperAdminUser(auth.user);

  if (typeof body.tenant_enabled === 'boolean') {
    if (!isSuper) {
      return jsonResponse({ error: 'Chỉ Super Admin mới được bật/tắt tính năng này cho siêu thị.' }, 403);
    }
    await env.DB.prepare(
      `INSERT INTO app_settings (tenant_id, key, value, updated_at)
       VALUES (?, 'tet_media_enabled', ?, ?)
       ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
    )
      .bind(tenantId, body.tenant_enabled ? '1' : '0', now)
      .run();
  }

  if (Array.isArray(body.allowed_users)) {
    const cleaned = Array.from(
      new Set(
        body.allowed_users
          .map((x) => String(x || '').trim().toLowerCase())
          .filter((x) => x && x.length <= 64 && x !== SUPER_ADMIN_USERNAME)
      )
    );
    await env.DB.prepare(
      `INSERT INTO app_settings (tenant_id, key, value, updated_at)
       VALUES (?, 'tet_media_allowed_users', ?, ?)
       ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
    )
      .bind(tenantId, JSON.stringify(cleaned), now)
      .run();
  }

  const updated = await getTetMediaConfig(env, tenantId);
  return jsonResponse({
    ok: true,
    tenant_id: tenantId,
    tenant_enabled: updated.enabled,
    allowed_users: updated.allowedUsers,
  });
}
