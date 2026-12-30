import { jsonResponse, requireAdmin, requireAuth } from '../_lib/auth.js';
import { getUserTenantId } from '../_lib/tenant.js';
import { resolveTetMediaAccess } from '../_lib/tet-media.js';
import { resolveTasksAccess } from '../_lib/tasks.js';

const DEFAULT_MARQUEE = 'Chào mừng đến với Cổng Thông Tin Nội Bộ DMX275';

async function ensureSettingsTable(env) {
  await env.DB.prepare(
    `CREATE TABLE IF NOT EXISTS app_settings (
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      key TEXT NOT NULL,
      value TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL,
      PRIMARY KEY (tenant_id, key)
    )`
  ).run();
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);

  // Tài khoản Khách (PG) không đọc cài đặt nội bộ (dòng chữ chạy thông báo nội bộ, cấu hình coupon)
  if (auth.user.role === 'guest' || auth.user.role === 'pg_manager') {
    return jsonResponse({
      tenant_id: tenantId,
      marquee_text: `DMX • Cổng Đăng Ký Lịch & Check-in PG (${tenantId.toUpperCase()})`,
      show_expired_coupons: false,
    });
  }

  await ensureSettingsTable(env);
  const { results } = await env.DB.prepare(
    "SELECT key, value FROM app_settings WHERE tenant_id = ? AND key IN ('marquee_text', 'show_expired_coupons')"
  )
    .bind(tenantId)
    .all();

  const map = {};
  for (const r of results || []) map[r.key] = r.value;

  const [tetMedia, tasksAccess] = await Promise.all([
    resolveTetMediaAccess(env, auth.user).catch(() => ({
      canAccess: false,
      canManageStaff: false,
      canToggleTenant: false,
      tenantEnabled: false,
    })),
    resolveTasksAccess(env, auth.user).catch(() => ({
      canAccess: false,
      canManageTasks: false,
      canManagePermissions: false,
      canToggleTenant: false,
      tenantEnabled: false,
    })),
  ]);

  return jsonResponse({
    tenant_id: tenantId,
    marquee_text: typeof map.marquee_text === 'string' ? map.marquee_text : DEFAULT_MARQUEE,
    show_expired_coupons: map.show_expired_coupons === '1',
    can_tet_media: Boolean(tetMedia.canAccess),
    can_manage_tet_media: Boolean(tetMedia.canManageStaff),
    can_toggle_tet_media: Boolean(tetMedia.canToggleTenant),
    tet_media_enabled: Boolean(tetMedia.tenantEnabled),
    can_tasks: Boolean(tasksAccess.canAccess),
    can_manage_tasks: Boolean(tasksAccess.canManageTasks),
    can_manage_tasks_perms: Boolean(tasksAccess.canManagePermissions),
    tasks_enabled: Boolean(tasksAccess.tenantEnabled),
  });
}

export async function onRequestPut(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Dữ liệu cài đặt không hợp lệ.' }, 400);
  }

  await ensureSettingsTable(env);
  const now = Date.now();
  const resPayload = { ok: true, tenant_id: tenantId };

  if (typeof body.marquee_text === 'string') {
    const text = body.marquee_text.trim().slice(0, 300);
    await env.DB.prepare(
      `INSERT INTO app_settings (tenant_id, key, value, updated_at)
       VALUES (?, 'marquee_text', ?, ?)
       ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
    )
      .bind(tenantId, text, now)
      .run();
    resPayload.marquee_text = text;
  }

  if (typeof body.show_expired_coupons === 'boolean') {
    const val = body.show_expired_coupons ? '1' : '0';
    await env.DB.prepare(
      `INSERT INTO app_settings (tenant_id, key, value, updated_at)
       VALUES (?, 'show_expired_coupons', ?, ?)
       ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
    )
      .bind(tenantId, val, now)
      .run();
    resPayload.show_expired_coupons = body.show_expired_coupons;
  }

  return jsonResponse(resPayload);
}
