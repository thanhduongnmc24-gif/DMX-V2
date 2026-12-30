import { DEFAULT_DMX_WORKER_URL, isSuperAdminUser, jsonResponse, requireAdmin } from '../../_lib/auth.js';
import { ensureUnifiedHubSchema } from '../../_lib/dmx-hub.js';

async function callWorkerAdminUsers(env, user, payload) {
  const workerBase = String(env.DMX_WORKER_URL || DEFAULT_DMX_WORKER_URL).trim().replace(/\/+$/, '');
  const secret = String(env.DMX_SYNC_SECRET || '').trim();
  if (!workerBase || !secret) {
    return { error: jsonResponse({ error: 'Chưa cấu hình cầu nối Worker (DMX_WORKER_URL / DMX_SYNC_SECRET).' }, 503) };
  }
  const isSuper = isSuperAdminUser(user);
  const tenantId = isSuper ? 'duongnt' : String(user?.tenant_id || user?.username || 'dung').trim().toLowerCase();
  const safePayload = payload && typeof payload === 'object' ? { ...payload } : {};
  delete safePayload.action;
  delete safePayload.tenant_id;
  delete safePayload.is_super_admin;
  const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${secret}`,
      'Content-Type': 'application/json',
      Accept: 'application/json',
    },
    body: JSON.stringify({
      ...safePayload,
      action: 'admin_users',
      tenant_id: tenantId,
      is_super_admin: isSuper,
    }),
  });
  const data = await resp.json().catch(() => ({}));
  if (!resp.ok) {
    return { error: jsonResponse({ error: data.loi || data.error || `Lỗi Worker (HTTP ${resp.status})` }, resp.status) };
  }
  return { data };
}

async function mirrorAppUserPermissionsLocal(env, u) {
  if (!u?.id && !u?.username) return;
  try {
    await ensureUnifiedHubSchema(env);
    try {
      await env.DB.prepare('ALTER TABLE dmx_users ADD COLUMN cho_giao_viec INTEGER NOT NULL DEFAULT 0').run();
    } catch {}
    await env.DB.prepare(
      `UPDATE dmx_users
       SET la_admin = ?, cho_dung_bot = ?, cho_xem_thi_dua_tinh = ?, cho_xem_don_hang_xa = ?, cho_chot_tuyen_to_roi = ?, cho_dung_web = ?, cho_giao_viec = ?
       WHERE id = ? OR lower(username) = ?`
    )
      .bind(
        u.la_admin ? 1 : 0,
        u.cho_dung_bot ? 1 : 0,
        u.cho_xem_thi_dua_tinh ? 1 : 0,
        u.cho_xem_don_hang_xa ? 1 : 0,
        u.cho_chot_tuyen_to_roi ? 1 : 0,
        u.cho_dung_web ? 1 : 0,
        u.cho_giao_viec ? 1 : 0,
        String(u.id || ''),
        String(u.username || '').toLowerCase()
      )
      .run();
    if (typeof u.cho_giao_viec === 'boolean' && u.username) {
      const tid = String(u.username).trim().toLowerCase();
      await env.DB.prepare(
        `CREATE TABLE IF NOT EXISTS app_settings (
          tenant_id TEXT NOT NULL DEFAULT 'dung',
          key TEXT NOT NULL,
          value TEXT NOT NULL DEFAULT '',
          updated_at INTEGER NOT NULL,
          PRIMARY KEY (tenant_id, key)
        )`
      ).run();
      await env.DB.prepare(
        `INSERT INTO app_settings (tenant_id, key, value, updated_at)
         VALUES (?, 'tasks_enabled', ?, ?)
         ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
      )
        .bind(tid, u.cho_giao_viec ? '1' : '0', Date.now())
        .run();
    }
  } catch {}
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;
  const res = await callWorkerAdminUsers(env, auth.user, { sub_action: 'list' });
  if (res.error) return res.error;
  return jsonResponse({ ok: true, users: res.data.users || [] });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const body = await request.json().catch(() => ({}));
  const sub = String(body?.sub_action || 'create').trim().toLowerCase();
  const res = await callWorkerAdminUsers(env, auth.user, { ...body, sub_action: sub });
  if (res.error) return res.error;

  if ((sub === 'update_permissions' || sub === 'create') && res.data?.user) {
    await mirrorAppUserPermissionsLocal(env, res.data.user);
  } else if (sub === 'delete' && body?.user_id) {
    try {
      await ensureUnifiedHubSchema(env);
      await env.DB.prepare('UPDATE dmx_users SET is_active = 0, cho_dung_bot = 0, cho_dung_web = 0 WHERE id = ?')
        .bind(String(body.user_id))
        .run();
    } catch {}
  }

  return jsonResponse({ ok: true, ...res.data });
}
