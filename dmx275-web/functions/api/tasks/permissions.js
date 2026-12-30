import { isSuperAdminUser, jsonResponse, requireAuth, SUPER_ADMIN_USERNAME } from '../../_lib/auth.js';
import { ensureTasksSchema, getTasksTenantConfig, resolveTasksAccess } from '../../_lib/tasks.js';
import { getUserTenantId } from '../../_lib/tenant.js';

async function listAllTenantsForTasks(env) {
  await ensureTasksSchema(env);
  const [{ results: userGroups }, { results: settingRows }] = await Promise.all([
    env.DB.prepare(
      `SELECT
         LOWER(tenant_id) AS tenant_id,
         COUNT(*) AS user_count,
         MAX(CASE WHEN role = 'admin' THEN display_name ELSE '' END) AS admin_name
       FROM users
       WHERE LOWER(username) != ? AND is_active = 1
       GROUP BY LOWER(tenant_id)
       ORDER BY LOWER(tenant_id) ASC`
    )
      .bind(SUPER_ADMIN_USERNAME)
      .all(),
    env.DB.prepare("SELECT LOWER(tenant_id) AS tenant_id, value FROM app_settings WHERE key = 'tasks_enabled'").all(),
  ]);

  const settingMap = new Map();
  for (const r of settingRows || []) {
    settingMap.set(String(r.tenant_id || '').trim().toLowerCase(), String(r.value || ''));
  }

  let workerFlagMap = new Map();
  try {
    const { results: wRows } = await env.DB.prepare(
      'SELECT LOWER(username) AS username, COALESCE(cho_giao_viec, 0) AS cho_giao_viec FROM dmx_users WHERE is_active = 1'
    ).all();
    for (const r of wRows || []) {
      workerFlagMap.set(String(r.username || '').trim().toLowerCase(), Number(r.cho_giao_viec) === 1);
    }
  } catch {}

  return (userGroups || [])
    .map((g) => {
      const tid = String(g.tenant_id || '').trim().toLowerCase();
      if (!tid) return null;
      const sVal = settingMap.get(tid);
      const enabled = sVal === '1' || (sVal !== '0' && Boolean(workerFlagMap.get(tid)));
      return {
        tenant_id: tid,
        admin_name: String(g.admin_name || '').trim() || tid,
        user_count: Number(g.user_count || 0),
        enabled,
      };
    })
    .filter(Boolean);
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTasksAccess(env, auth.user);
  if (!access.canManagePermissions && !access.canToggleTenant) {
    return jsonResponse({ error: 'Bạn không có quyền quản trị phân quyền Giao việc.' }, 403);
  }

  const isSuper = isSuperAdminUser(auth.user);
  const tenantId = getUserTenantId(auth.user).toLowerCase();
  const cfg = await getTasksTenantConfig(env, tenantId);

  const { results: staffRows } = await env.DB.prepare(
    `SELECT id, username, display_name, role
     FROM users
     WHERE LOWER(tenant_id) = ?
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

  const tenants = isSuper ? await listAllTenantsForTasks(env) : [];

  return jsonResponse({
    ok: true,
    tenant_id: tenantId,
    tenant_enabled: cfg.enabled,
    can_toggle_tenant: isSuper,
    tenants,
    allowed_users: cfg.allowedUsers,
    staff,
  });
}

export async function onRequestPut(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTasksAccess(env, auth.user);
  if (!access.canManagePermissions && !access.canToggleTenant) {
    return jsonResponse({ error: 'Bạn không có quyền cập nhật phân quyền Giao việc.' }, 403);
  }

  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Dữ liệu không hợp lệ.' }, 400);
  }

  const tenantId = getUserTenantId(auth.user).toLowerCase();
  await ensureTasksSchema(env);
  const now = Date.now();
  const isSuper = isSuperAdminUser(auth.user);

  if (body.tenant_flags && typeof body.tenant_flags === 'object') {
    if (!isSuper) {
      return jsonResponse({ error: 'Chỉ Super Admin mới được bật/tắt Giao việc theo cụm.' }, 403);
    }
    for (const [rawTid, flag] of Object.entries(body.tenant_flags)) {
      const tid = String(rawTid || '').trim().toLowerCase();
      if (!tid || tid.length > 64) continue;
      await env.DB.prepare(
        `INSERT INTO app_settings (tenant_id, key, value, updated_at)
         VALUES (?, 'tasks_enabled', ?, ?)
         ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
      )
        .bind(tid, flag ? '1' : '0', now)
        .run();
      try {
        await env.DB.prepare('UPDATE dmx_users SET cho_giao_viec = ? WHERE LOWER(username) = ?')
          .bind(flag ? 1 : 0, tid)
          .run();
      } catch {}
    }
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
       VALUES (?, 'tasks_allowed_users', ?, ?)
       ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
    )
      .bind(tenantId, JSON.stringify(cleaned), now)
      .run();
  }

  const updated = await getTasksTenantConfig(env, tenantId);
  return jsonResponse({
    ok: true,
    tenant_id: tenantId,
    tenant_enabled: updated.enabled,
    allowed_users: updated.allowedUsers,
  });
}
