import {
  DEFAULT_DMX_WORKER_URL,
  SUPER_ADMIN_USERNAME,
  buildSessionCookie,
  checkLoginRateLimit,
  clearLoginFailures,
  ensureBootstrapAdmin,
  ensureSuperAdminRow,
  ensureWorkspaceOwnerRow,
  formatPublicUser,
  getClientIp,
  isSuperAdminUsername,
  jsonResponse,
  recordLoginFailure,
  signJwt,
  verifyPassword,
} from '../../_lib/auth.js';
import { DEFAULT_TENANT_ID, normalizeTenantId, parseOptionalTenantId } from '../../_lib/tenant.js';

async function verifyDmxOwnerCredentials(env, username, password) {
  const cleanUser = String(username || '').trim().toLowerCase();
  if (!cleanUser || !password) return null;

  // 1. Kiểm tra trực tiếp trên bảng dmx_users của D1 hợp nhất (dmx-v2-db)
  try {
    const dmxRow = await env.DB.prepare(
      'SELECT id, username, password_hash, salt, la_admin, cho_dung_web, is_active FROM dmx_users WHERE lower(username) = ? LIMIT 1'
    )
      .bind(cleanUser)
      .first();
    if (dmxRow) {
      if (Number(dmxRow.is_active) !== 1) return null;
      const webAllowed =
        isSuperAdminUsername(dmxRow.username) ||
        Number(dmxRow.la_admin) === 1 ||
        Number(dmxRow.cho_dung_web) === 1;
      if (!webAllowed) return null;
      const ok = await verifyPassword(password, dmxRow.salt, dmxRow.password_hash);
      if (ok) {
        return {
          username: String(dmxRow.username).toLowerCase(),
          password_hash: dmxRow.password_hash,
          salt: dmxRow.salt,
        };
      }
      return null;
    }
  } catch {
    // Bảng dmx_users chưa có trên DB cục bộ (ví dụ đang chạy portal-db cũ hoặc mock DB)
  }

  // 2. Fallback qua Worker trung tâm nếu đang chạy cầu nối
  const workerBase = String(env.DMX_WORKER_URL || DEFAULT_DMX_WORKER_URL).trim().replace(/\/+$/, '');
  if (!workerBase || typeof fetch !== 'function') return null;
  const syncSecret = String(env.DMX_SYNC_SECRET || '').trim();
  const ctrl = typeof AbortController !== 'undefined' ? new AbortController() : null;
  const timer = ctrl ? setTimeout(() => ctrl.abort(), 4000) : null;
  try {
    if (syncSecret.length >= 12) {
      const res = await fetch(`${workerBase}/api/dmx/web-hub/verify-owner`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${syncSecret}`,
          'Content-Type': 'application/json',
          Accept: 'application/json',
        },
        body: JSON.stringify({ username: cleanUser, password }),
        ...(ctrl ? { signal: ctrl.signal } : {}),
      });
      if (res.ok) {
        const data = await res.json().catch(() => null);
        if (data?.ok && data?.owner) return data.owner;
      }
    }
    if (isSuperAdminUsername(cleanUser)) {
      const res = await fetch(`${workerBase}/api/dmx/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ ten_dang_nhap: SUPER_ADMIN_USERNAME, mat_khau: password }),
        ...(ctrl ? { signal: ctrl.signal } : {}),
      });
      if (res.ok) {
        const data = await res.json().catch(() => null);
        if (data && (data.access_token || data.ten_dang_nhap === SUPER_ADMIN_USERNAME)) {
          return { username: SUPER_ADMIN_USERNAME };
        }
      }
    }
    return null;
  } catch {
    return null;
  } finally {
    if (timer) clearTimeout(timer);
  }
}

async function resolveDefaultSuperAdminTenant(env, tenantHint) {
  if (tenantHint) return tenantHint;
  try {
    const row = await env.DB.prepare(
      `SELECT tenant_id FROM users
       WHERE lower(username) <> ? AND is_active = 1
       ORDER BY CASE WHEN tenant_id = ? THEN 0 ELSE 1 END, id ASC
       LIMIT 1`
    )
      .bind(SUPER_ADMIN_USERNAME, DEFAULT_TENANT_ID)
      .first();
    if (row?.tenant_id) return normalizeTenantId(row.tenant_id, DEFAULT_TENANT_ID);
  } catch {
    // Fallback xuống DEFAULT_TENANT_ID
  }
  return DEFAULT_TENANT_ID;
}

export async function onRequestPost(context) {
  const { request, env } = context;

  try {
    await ensureBootstrapAdmin(env);

    const body = await request.json().catch(() => null);
    const username = (body?.username || '').trim();
    const password = body?.password || '';
    const rawTenant = body?.tenant_id ?? body?.workspace ?? '';
    const tenantHint = parseOptionalTenantId(rawTenant);

    if (!username || !password) {
      return jsonResponse({ error: 'Vui lòng nhập đầy đủ tên đăng nhập và mật khẩu.' }, 400);
    }

    const ip = getClientIp(request);
    const limitCheck = await checkLoginRateLimit(env, ip, tenantHint ? `${tenantHint}:${username}` : username);
    if (limitCheck.blocked) {
      const mins = Math.max(1, Math.ceil(limitCheck.retryAfterSec / 60));
      return jsonResponse(
        { error: `Bạn đã nhập sai quá nhiều lần. Vui lòng thử lại sau khoảng ${mins} phút.` },
        429,
        { 'Retry-After': String(limitCheck.retryAfterSec) }
      );
    }

    // Luồng đăng nhập đặc biệt cho tài khoản siêu cấp `duongnt`:
    // Vào được mọi cụm (?w=... hoặc để trống) mà không cần tạo sẵn tài khoản trong từng cụm.
    if (isSuperAdminUsername(username)) {
      const { results: superRows } = await env.DB.prepare(
        `SELECT id, tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at
         FROM users
         WHERE lower(username) = ?
         ORDER BY CASE WHEN tenant_id = ? THEN 0 ELSE 1 END, id ASC
         LIMIT 10`
      )
        .bind(SUPER_ADMIN_USERNAME, SUPER_ADMIN_USERNAME)
        .all();

      let superUser = null;
      for (const cand of superRows || []) {
        const ok = await verifyPassword(password, cand.salt, cand.password_hash);
        if (ok) {
          superUser = cand;
          break;
        }
      }

      if (!superUser) {
        const configuredSuperPass = String(env.SUPER_ADMIN_PASS || env.DMX_ADMIN_INIT_PASS || '').trim();
        const fallbackAdminPass = (!superRows || superRows.length === 0) ? String(env.ADMIN_PASS || '').trim() : '';
        let verifiedExternal = false;
        if (configuredSuperPass && password === configuredSuperPass) {
          verifiedExternal = true;
        } else if (fallbackAdminPass && password === fallbackAdminPass) {
          verifiedExternal = true;
        } else {
          verifiedExternal = Boolean(await verifyDmxOwnerCredentials(env, SUPER_ADMIN_USERNAME, password));
        }

        if (!verifiedExternal) {
          await recordLoginFailure(env, limitCheck.key);
          return jsonResponse({ error: 'Sai tên đăng nhập hoặc mật khẩu.' }, 401);
        }

        superUser = await ensureSuperAdminRow(env, {
          plainPassword: password,
          updatePassword: true,
        });
      } else if (superUser.role !== 'admin' || Number(superUser.is_active) !== 1) {
        superUser = await ensureSuperAdminRow(env, { updatePassword: false });
      }

      await clearLoginFailures(env, limitCheck.key);

      const targetTenant = await resolveDefaultSuperAdminTenant(env, tenantHint);
      const publicUser = formatPublicUser(superUser, targetTenant);
      const token = await signJwt(
        {
          sub: publicUser.id,
          tid: publicUser.tenant_id,
          role: 'admin',
          sa: 1,
          tv: Number(superUser.token_version ?? 1),
        },
        env.JWT_SECRET
      );
      const cookie = buildSessionCookie(token, request);
      return jsonResponse({ user: publicUser }, 200, { 'Set-Cookie': cookie });
    }

    let user = null;
    if (tenantHint) {
      user = await env.DB.prepare(
        'SELECT * FROM users WHERE tenant_id = ? AND username = ? LIMIT 1'
      )
        .bind(tenantHint, username)
        .first();
      let valid = user ? await verifyPassword(password, user.salt, user.password_hash) : false;
      if (!valid && normalizeTenantId(username, '') === tenantHint) {
        const dmxOwner = await verifyDmxOwnerCredentials(env, username, password);
        if (dmxOwner) {
          user = await ensureWorkspaceOwnerRow(env, {
            tenantId: tenantHint,
            username: dmxOwner.username,
            passwordHash: dmxOwner.password_hash || '',
            salt: dmxOwner.salt || '',
            plainPassword: password,
            updatePassword: true,
          });
          valid = Boolean(user);
        }
      }
      if (!user || !valid) {
        await recordLoginFailure(env, limitCheck.key);
        return jsonResponse({ error: 'Sai tên đăng nhập hoặc mật khẩu.' }, 401);
      }
    } else {
      const { results: candidates } = await env.DB.prepare(
        'SELECT * FROM users WHERE username = ? LIMIT 10'
      )
        .bind(username)
        .all();

      const list = candidates || [];
      const matched = [];
      for (const cand of list) {
        const ok = await verifyPassword(password, cand.salt, cand.password_hash);
        if (ok) matched.push(cand);
      }

      if (matched.length === 0) {
        const dmxOwner = await verifyDmxOwnerCredentials(env, username, password);
        if (dmxOwner) {
          const ownerTenant = normalizeTenantId(dmxOwner.username, DEFAULT_TENANT_ID);
          user = await ensureWorkspaceOwnerRow(env, {
            tenantId: ownerTenant,
            username: dmxOwner.username,
            passwordHash: dmxOwner.password_hash || '',
            salt: dmxOwner.salt || '',
            plainPassword: password,
            updatePassword: true,
          });
        }
        if (!user) {
          await recordLoginFailure(env, limitCheck.key);
          return jsonResponse({ error: 'Sai tên đăng nhập hoặc mật khẩu.' }, 401);
        }
      } else if (matched.length > 1) {
        return jsonResponse(
          {
            error: 'Tên đăng nhập này tồn tại ở nhiều cụm Web khác nhau. Vui lòng mở bằng link cụm riêng (?w=...) hoặc nhập Mã cụm.',
            need_tenant: true,
          },
          409
        );
      } else {
        user = matched[0];
      }
    }

    if (user.is_active !== 1) {
      return jsonResponse({ error: 'Tài khoản này đã bị Admin khóa.' }, 403);
    }

    await clearLoginFailures(env, limitCheck.key);

    const publicUser = formatPublicUser(user);
    const token = await signJwt(
      {
        sub: publicUser.id,
        tid: publicUser.tenant_id,
        role: publicUser.role,
        tv: Number(user.token_version ?? 1),
      },
      env.JWT_SECRET
    );
    const cookie = buildSessionCookie(token, request);

    return jsonResponse(
      { user: publicUser },
      200,
      { 'Set-Cookie': cookie }
    );
  } catch (err) {
    console.error('Login error', err);
    return jsonResponse({ error: 'Không thể đăng nhập lúc này. Vui lòng thử lại sau.' }, 500);
  }
}
