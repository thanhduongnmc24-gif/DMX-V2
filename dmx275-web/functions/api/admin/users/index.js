import {
  SUPER_ADMIN_USERNAME,
  ensureUsersSchema,
  formatPublicUser,
  generateSaltHex,
  hashPassword,
  isSuperAdminUsername,
  jsonResponse,
  mapRoleForStorage,
  normalizeMaNVCode,
  requireAdmin,
} from '../../../_lib/auth.js';
import { getUserTenantId } from '../../../_lib/tenant.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureUsersSchema(env);

  const { results } = await env.DB.prepare(
    `SELECT u.*,
            (SELECT COUNT(*) FROM posts p WHERE p.author_id = u.id AND p.tenant_id = u.tenant_id) AS post_count
     FROM users u
     WHERE u.tenant_id = ? AND lower(u.username) <> ?
     ORDER BY
       CASE
         WHEN u.role = 'admin' THEN 0
         WHEN u.role = 'manager' OR u.account_type = 'manager' THEN 1
         WHEN u.account_type = 'pg_manager' THEN 3
         WHEN u.role = 'guest' OR u.account_type = 'guest' THEN 4
         ELSE 2
       END,
       u.created_at DESC`
  )
    .bind(tenantId, SUPER_ADMIN_USERNAME)
    .all();

  const users = (results || [])
    .filter((row) => !isSuperAdminUsername(row.username))
    .map((row) => ({
      ...formatPublicUser(row),
      post_count: Number(row.post_count || 0),
    }));

  return jsonResponse({ users, tenant_id: tenantId });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  const schema = await ensureUsersSchema(env);

  const body = await request.json().catch(() => null);
  const username = (body?.username || '').trim();
  const displayName = (body?.display_name || username).trim();
  const maNV = normalizeMaNVCode(body?.ma_nv ?? body?.maNV ?? '');
  const password = body?.password || '';
  const desiredRole =
    body?.role === 'admin'
      ? 'admin'
      : body?.role === 'manager'
      ? 'manager'
      : body?.role === 'pg_manager'
      ? 'pg_manager'
      : body?.role === 'guest'
      ? 'guest'
      : 'user';
  const desiredCanPost = body?.can_post === false || body?.can_post === 0 ? 0 : 1;

  if (!/^[a-zA-Z0-9._-]{3,32}$/.test(username)) {
    return jsonResponse(
      { error: 'Tên đăng nhập dài 3–32 ký tự, chỉ gồm chữ, số, dấu chấm, gạch dưới hoặc gạch ngang.' },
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
    return jsonResponse({ error: 'Tên đăng nhập này đã tồn tại trong cụm của bạn.' }, 409);
  }

  const mapped = await mapRoleForStorage(env, desiredRole, desiredCanPost);
  const salt = generateSaltHex();
  const passwordHash = await hashPassword(password, salt);
  const now = Date.now();

  const effectiveMaNV = mapped.effectiveRole === 'guest' || mapped.effectiveRole === 'pg_manager' ? '' : maNV;
  const res = schema?.supportsMaNvColumn
    ? await env.DB.prepare(
        `INSERT INTO users (tenant_id, username, display_name, ma_nv, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1, 1, ?)`
      )
        .bind(tenantId, username, displayName, effectiveMaNV, passwordHash, salt, mapped.dbRole, mapped.accountType, mapped.canPost, now)
        .run()
    : await env.DB.prepare(
        `INSERT INTO users (tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, 1, ?)`
      )
        .bind(tenantId, username, displayName, passwordHash, salt, mapped.dbRole, mapped.accountType, mapped.canPost, now)
        .run();

  return jsonResponse(
    {
      user: {
        id: res.meta.last_row_id,
        tenant_id: tenantId,
        username,
        display_name: displayName,
        ma_nv: effectiveMaNV,
        role: mapped.effectiveRole,
        can_post: mapped.canPost,
        is_active: 1,
        created_at: now,
        post_count: 0,
      },
    },
    201
  );
}
