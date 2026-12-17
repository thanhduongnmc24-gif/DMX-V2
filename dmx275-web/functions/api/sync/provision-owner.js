import { ensureUsersSchema, isSuperAdminUsername, jsonResponse } from '../../_lib/auth.js';
import { requireSyncAuth } from '../../_lib/sync-bridge.js';
import { getSyncTenantId } from '../../_lib/tenant.js';

/**
 * POST /api/sync/provision-owner?tenant=<username>
 * - Tự động tạo hoặc đồng bộ tài khoản Admin chủ cụm Web vệ tinh từ tài khoản App DMX-V2
 *   (dùng chung PBKDF2-SHA256 100k hash/salt nên chủ tài khoản App mở Web đăng nhập ngay bằng đúng nick & mật khẩu App!).
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensureUsersSchema(env);

  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Thiếu dữ liệu đồng bộ chủ cụm Web.' }, 400);
  }

  const username = String(body.username || tenantId).trim().toLowerCase();
  const displayName = String(body.display_name || username).trim().slice(0, 80) || username;
  const passwordHash = String(body.password_hash || '').trim().toLowerCase();
  const salt = String(body.salt || '').trim().toLowerCase();
  const isSuper = isSuperAdminUsername(username);
  const isActive = isSuper ? 1 : body.is_active === false || body.is_active === 0 ? 0 : 1;
  const syncPassword = body.sync_password === true;

  if (!/^[a-z0-9][a-z0-9._-]{1,47}$/.test(username)) {
    return jsonResponse({ error: 'Tên đăng nhập chủ cụm không hợp lệ.' }, 400);
  }

  const hasValidHash = /^[0-9a-f]{64}$/.test(passwordHash) && /^[0-9a-f]{16,128}$/.test(salt);

  const existing = await env.DB.prepare(
    'SELECT id, username, display_name, is_active, token_version FROM users WHERE tenant_id = ? AND username = ? LIMIT 1'
  )
    .bind(tenantId, username)
    .first();

  const now = Date.now();
  if (!existing) {
    if (isActive === 0) {
      return jsonResponse({ ok: true, tenantId, action: 'skipped_inactive' }, 200);
    }
    if (!hasValidHash) {
      return jsonResponse({ error: 'Thiếu password_hash hoặc salt hợp lệ để tạo chủ cụm Web.' }, 400);
    }
    const res = await env.DB.prepare(
      `INSERT INTO users (tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at)
       VALUES (?, ?, ?, ?, ?, 'admin', 'admin', 1, 1, 1, ?)`
    )
      .bind(tenantId, username, displayName, passwordHash, salt, now)
      .run();

    return jsonResponse(
      {
        ok: true,
        tenantId,
        action: 'created',
        user_id: res.meta?.last_row_id || null,
        username,
      },
      201
    );
  }

  const shouldRevoke = isActive !== Number(existing.is_active ?? 1) || (syncPassword && hasValidHash);
  const nextTv = Number(existing.token_version ?? 1) + (shouldRevoke ? 1 : 0);

  if (syncPassword && hasValidHash) {
    await env.DB.prepare(
      `UPDATE users
       SET password_hash = ?, salt = ?, role = 'admin', account_type = 'admin', can_post = 1, is_active = ?, token_version = ?
       WHERE id = ? AND tenant_id = ?`
    )
      .bind(passwordHash, salt, isActive, nextTv, existing.id, tenantId)
      .run();
  } else {
    await env.DB.prepare(
      `UPDATE users
       SET is_active = ?, token_version = ?
       WHERE id = ? AND tenant_id = ?`
    )
      .bind(isActive, nextTv, existing.id, tenantId)
      .run();
  }

  return jsonResponse({
    ok: true,
    tenantId,
    action: 'updated',
    user_id: existing.id,
    username,
    is_active: isActive,
  });
}
