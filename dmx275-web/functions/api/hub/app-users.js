import { DEFAULT_DMX_WORKER_URL, isSuperAdminUser, jsonResponse, requireAuth } from '../../_lib/auth.js';
import { ensureUnifiedHubSchema } from '../../_lib/dmx-hub.js';

async function callWorkerAdminUsers(env, payload) {
  const workerBase = String(env.DMX_WORKER_URL || DEFAULT_DMX_WORKER_URL).trim().replace(/\/+$/, '');
  const secret = String(env.DMX_SYNC_SECRET || '').trim();
  if (!workerBase || !secret) {
    return { error: jsonResponse({ error: 'Chưa cấu hình cầu nối Worker (DMX_WORKER_URL / DMX_SYNC_SECRET).' }, 503) };
  }
  const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-DMX-Sync-Secret': secret,
    },
    body: JSON.stringify({
      action: 'admin_users',
      tenant_id: 'duongnt',
      is_super: true,
      ...payload,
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
    await env.DB.prepare(
      `UPDATE dmx_users
       SET la_admin = ?, cho_dung_bot = ?, cho_xem_thi_dua_tinh = ?, cho_xem_don_hang_xa = ?, cho_chot_tuyen_to_roi = ?, cho_dung_web = ?
       WHERE id = ? OR lower(username) = ?`
    )
      .bind(
        u.la_admin ? 1 : 0,
        u.cho_dung_bot ? 1 : 0,
        u.cho_xem_thi_dua_tinh ? 1 : 0,
        u.cho_xem_don_hang_xa ? 1 : 0,
        u.cho_chot_tuyen_to_roi ? 1 : 0,
        u.cho_dung_web ? 1 : 0,
        String(u.id || ''),
        String(u.username || '').toLowerCase()
      )
      .run();
  } catch {}
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;
  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Chỉ tài khoản gốc mới có quyền quản lý tài khoản App DMX.' }, 403);
  }
  const res = await callWorkerAdminUsers(env, { sub_action: 'list' });
  if (res.error) return res.error;
  return jsonResponse({ ok: true, users: res.data.users || [] });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;
  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Chỉ tài khoản gốc mới có quyền quản lý tài khoản App DMX.' }, 403);
  }

  const body = await request.json().catch(() => ({}));
  const sub = String(body?.sub_action || 'create').trim().toLowerCase();
  const res = await callWorkerAdminUsers(env, { ...body, sub_action: sub });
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
