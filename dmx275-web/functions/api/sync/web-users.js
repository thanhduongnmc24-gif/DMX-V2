import {
  SUPER_ADMIN_USERNAME,
  ensureUsersSchema,
  formatPublicUser,
  generateSaltHex,
  hashPassword,
  isSuperAdminUsername,
  jsonResponse,
  mapRoleForStorage,
  resolveEffectiveRole,
} from '../../_lib/auth.js';
import { requireSyncAuth } from '../../_lib/sync-bridge.js';
import { getSyncTenantId } from '../../_lib/tenant.js';

/**
 * GET /api/sync/web-users?tenant=<username>
 * Lấy danh sách tài khoản đăng nhập Web vệ tinh của riêng cụm `tenant` cho App iOS DMX-V2.
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensureUsersSchema(env);

  const { results } = await env.DB.prepare(
    `SELECT id, tenant_id, username, display_name, role, account_type, can_post, is_active, created_at
     FROM users
     WHERE tenant_id = ? AND lower(username) <> ?
     ORDER BY
       CASE
         WHEN role = 'admin' THEN 0
         WHEN role = 'manager' OR account_type = 'manager' THEN 1
         WHEN account_type = 'pg_manager' THEN 3
         WHEN role = 'guest' OR account_type = 'guest' THEN 4
         ELSE 2
       END,
       created_at DESC`
  )
    .bind(tenantId, SUPER_ADMIN_USERNAME)
    .all();

  const origin = new URL(request.url).origin;
  return jsonResponse({
    ok: true,
    tenantId,
    webUrl: `${origin}/?w=${encodeURIComponent(tenantId)}`,
    users: (results || []).filter((r) => !isSuperAdminUsername(r.username)).map((r) => formatPublicUser(r)),
  });
}

/**
 * POST /api/sync/web-users?tenant=<username>
 * Tạo tài khoản đăng nhập Web mới (PG / Quản lý PG / Nhân viên / Quản trị viên / Admin) cho cụm `tenant`.
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensureUsersSchema(env);

  const body = await request.json().catch(() => null);
  const username = String(body?.username || '').trim();
  const displayName = String(body?.display_name || username).trim().slice(0, 80);
  const password = String(body?.password || '');
  const desiredRole =
    body?.role === 'admin' || body?.role === 'manager' || body?.role === 'pg_manager' || body?.role === 'guest'
      ? body.role
      : 'user';
  const desiredCanPost = body?.can_post === false || body?.can_post === 0 ? 0 : 1;

  if (!/^[a-zA-Z0-9._-]{2,32}$/.test(username)) {
    return jsonResponse(
      { error: 'Tên đăng nhập dài 2–32 ký tự, chỉ gồm chữ, số, dấu chấm, gạch dưới hoặc gạch ngang.' },
      400
    );
  }
  if (isSuperAdminUsername(username)) {
    return jsonResponse({ error: 'Tên đăng nhập này đã được hệ thống bảo lưu.' }, 409);
  }
  if (password.length < 6) {
    return jsonResponse({ error: 'Mật khẩu phải có ít nhất 6 ký tự.' }, 400);
  }

  const exists = await env.DB.prepare('SELECT id FROM users WHERE tenant_id = ? AND username = ?')
    .bind(tenantId, username)
    .first();
  if (exists) {
    return jsonResponse({ error: `Tên đăng nhập "${username}" đã tồn tại trong cụm Web của bạn.` }, 409);
  }

  const mapped = await mapRoleForStorage(env, desiredRole, desiredCanPost);
  const salt = generateSaltHex();
  const passwordHash = await hashPassword(password, salt);
  const now = Date.now();

  const res = await env.DB.prepare(
    `INSERT INTO users (tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, 1, ?)`
  )
    .bind(tenantId, username, displayName, passwordHash, salt, mapped.dbRole, mapped.accountType, mapped.canPost, now)
    .run();

  return jsonResponse(
    {
      ok: true,
      tenantId,
      user: {
        id: res.meta.last_row_id,
        tenant_id: tenantId,
        username,
        display_name: displayName,
        role: mapped.effectiveRole,
        can_post: mapped.canPost,
        is_active: 1,
        created_at: now,
      },
    },
    201
  );
}

/**
 * PATCH /api/sync/web-users?tenant=<username>
 * Cập nhật vai trò, mật khẩu, tên hiển thị hoặc trạng thái khóa cho 1 tài khoản Web thuộc cụm `tenant`.
 */
export async function onRequestPatch(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensureUsersSchema(env);

  const body = await request.json().catch(() => null);
  const targetId = Number(body?.id);
  if (!Number.isInteger(targetId) || targetId <= 0) {
    return jsonResponse({ error: 'ID tài khoản Web không hợp lệ.' }, 400);
  }

  const existing = await env.DB.prepare('SELECT * FROM users WHERE id = ? AND tenant_id = ?')
    .bind(targetId, tenantId)
    .first();
  if (!existing || isSuperAdminUsername(existing.username)) {
    return jsonResponse({ error: 'Không tìm thấy tài khoản Web này trong cụm của bạn.' }, 404);
  }

  const currentRole = resolveEffectiveRole(existing);
  const displayName =
    typeof body.display_name === 'string' && body.display_name.trim()
      ? body.display_name.trim().slice(0, 80)
      : existing.display_name;
  const desiredRole =
    body.role === 'admin' || body.role === 'manager' || body.role === 'user' || body.role === 'guest' || body.role === 'pg_manager'
      ? body.role
      : currentRole;
  const desiredCanPost =
    typeof body.can_post === 'boolean' || body.can_post === 0 || body.can_post === 1
      ? body.can_post ? 1 : 0
      : existing.can_post;
  const mapped = await mapRoleForStorage(env, desiredRole, desiredCanPost);
  const isActive =
    typeof body.is_active === 'boolean' || body.is_active === 0 || body.is_active === 1
      ? body.is_active ? 1 : 0
      : existing.is_active;

  const hasNewPassword = typeof body.password === 'string' && body.password.length > 0;
  if (hasNewPassword && body.password.length < 6) {
    return jsonResponse({ error: 'Mật khẩu mới phải có ít nhất 6 ký tự.' }, 400);
  }

  const shouldRevoke = hasNewPassword || isActive !== existing.is_active || mapped.effectiveRole !== currentRole;
  const nextTv = Number(existing.token_version ?? 1) + (shouldRevoke ? 1 : 0);

  if (hasNewPassword) {
    const newSalt = generateSaltHex();
    const newHash = await hashPassword(body.password, newSalt);
    await env.DB.prepare(
      `UPDATE users
       SET display_name = ?, role = ?, account_type = ?, can_post = ?, is_active = ?, password_hash = ?, salt = ?, token_version = ?
       WHERE id = ? AND tenant_id = ?`
    )
      .bind(displayName, mapped.dbRole, mapped.accountType, mapped.canPost, isActive, newHash, newSalt, nextTv, targetId, tenantId)
      .run();
  } else {
    await env.DB.prepare(
      `UPDATE users
       SET display_name = ?, role = ?, account_type = ?, can_post = ?, is_active = ?, token_version = ?
       WHERE id = ? AND tenant_id = ?`
    )
      .bind(displayName, mapped.dbRole, mapped.accountType, mapped.canPost, isActive, nextTv, targetId, tenantId)
      .run();
  }

  return jsonResponse({
    ok: true,
    tenantId,
    user: {
      id: targetId,
      tenant_id: tenantId,
      username: existing.username,
      display_name: displayName,
      role: mapped.effectiveRole,
      can_post: mapped.canPost,
      is_active: isActive,
      created_at: existing.created_at,
    },
  });
}

/**
 * DELETE /api/sync/web-users?tenant=<username>&id=<id>
 * Xóa 1 tài khoản Web thuộc cụm `tenant`.
 */
export async function onRequestDelete(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensureUsersSchema(env);

  const url = new URL(request.url);
  const targetId = Number(url.searchParams.get('id'));
  if (!Number.isInteger(targetId) || targetId <= 0) {
    return jsonResponse({ error: 'ID tài khoản Web không hợp lệ.' }, 400);
  }

  const existing = await env.DB.prepare('SELECT id, username FROM users WHERE id = ? AND tenant_id = ?')
    .bind(targetId, tenantId)
    .first();
  if (!existing || isSuperAdminUsername(existing.username)) {
    return jsonResponse({ error: 'Không tìm thấy tài khoản Web trong cụm của bạn.' }, 404);
  }

  const { results: imgs } = await env.DB.prepare(
    `SELECT pi.r2_key FROM post_images pi
     INNER JOIN posts p ON p.id = pi.post_id
     WHERE p.author_id = ? AND p.tenant_id = ?`
  )
    .bind(targetId, tenantId)
    .all()
    .catch(() => ({ results: [] }));

  if (imgs && imgs.length > 0 && env.BUCKET) {
    const keys = imgs.map((i) => i.r2_key);
    for (let i = 0; i < keys.length; i += 100) {
      await env.BUCKET.delete(keys.slice(i, i + 100)).catch(() => {});
    }
  }

  await env.DB.prepare('DELETE FROM users WHERE id = ? AND tenant_id = ?').bind(targetId, tenantId).run();
  return jsonResponse({ ok: true, tenantId });
}
