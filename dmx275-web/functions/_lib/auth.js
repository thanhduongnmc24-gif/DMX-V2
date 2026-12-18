import { DEFAULT_TENANT_ID, normalizeTenantId, parseOptionalTenantId } from './tenant.js';

const COOKIE_NAME = 'cf_portal_session';
const SESSION_TTL_SECONDS = 60 * 60 * 24 * 7; // 7 ngày
const RATE_LIMIT_WINDOW_MS = 15 * 60 * 1000; // 15 phút
const RATE_LIMIT_MAX_FAILS = 5;

export const SUPER_ADMIN_USERNAME = 'duongnt';
export const DEFAULT_DMX_WORKER_URL = 'https://dmx-line-bot.thanhduongnmc24.workers.dev';

export function isSuperAdminUsername(username) {
  return String(username || '').trim().toLowerCase() === SUPER_ADMIN_USERNAME;
}

export function isSuperAdminUser(user) {
  return Boolean(user && (user.is_super_admin === true || isSuperAdminUsername(user.username)));
}

export function normalizeMaNVCode(raw) {
  return String(raw || '')
    .trim()
    .toUpperCase()
    .replace(/[^A-Z0-9._-]/g, '')
    .slice(0, 32);
}

const encoder = new TextEncoder();
const decoder = new TextDecoder();

// Cache schema check theo từng instance DB để tránh chạy PRAGMA lặp lại mọi request
const schemaStateCache = new WeakMap();

function bytesToHex(bytes) {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
}

function hexToBytes(hex) {
  const bytes = new Uint8Array(hex.length / 2);
  for (let i = 0; i < bytes.length; i++) {
    bytes[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

function base64UrlEncode(input) {
  const bytes = typeof input === 'string' ? encoder.encode(input) : new Uint8Array(input);
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function base64UrlDecodeToBytes(str) {
  let padded = str.replace(/-/g, '+').replace(/_/g, '/');
  while (padded.length % 4 !== 0) padded += '=';
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function timingSafeEqual(a, b) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

export function generateSaltHex(length = 16) {
  const buf = new Uint8Array(length);
  crypto.getRandomValues(buf);
  return bytesToHex(buf);
}

export async function hashPassword(password, saltHex) {
  const keyMaterial = await crypto.subtle.importKey(
    'raw',
    encoder.encode(password),
    { name: 'PBKDF2' },
    false,
    ['deriveBits']
  );
  const derivedBits = await crypto.subtle.deriveBits(
    {
      name: 'PBKDF2',
      salt: hexToBytes(saltHex),
      iterations: 100000,
      hash: 'SHA-256',
    },
    keyMaterial,
    256
  );
  return bytesToHex(new Uint8Array(derivedBits));
}

export async function verifyPassword(password, saltHex, expectedHash) {
  if (!password || !saltHex || !expectedHash) return false;
  const actualHash = await hashPassword(password, saltHex);
  return timingSafeEqual(actualHash, expectedHash);
}

async function importHmacKey(secret) {
  if (!secret || secret.length < 12) {
    throw new Error('Thiếu biến môi trường JWT_SECRET (cần ít nhất 12 ký tự).');
  }
  return crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign', 'verify']
  );
}

export async function signJwt(payload, secret) {
  const header = base64UrlEncode(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const now = Math.floor(Date.now() / 1000);
  const body = base64UrlEncode(
    JSON.stringify({
      ...payload,
      iat: now,
      exp: payload?.exp || now + SESSION_TTL_SECONDS,
    })
  );
  const data = `${header}.${body}`;
  const key = await importHmacKey(secret);
  const sig = await crypto.subtle.sign('HMAC', key, encoder.encode(data));
  return `${data}.${base64UrlEncode(sig)}`;
}

export async function verifyJwt(token, secret) {
  if (!token || typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [header, body, sig] = parts;
  const key = await importHmacKey(secret);
  let sigBytes;
  try {
    sigBytes = base64UrlDecodeToBytes(sig);
  } catch {
    return null;
  }
  const valid = await crypto.subtle.verify('HMAC', key, sigBytes, encoder.encode(`${header}.${body}`));
  if (!valid) return null;

  try {
    const payload = JSON.parse(decoder.decode(base64UrlDecodeToBytes(body)));
    const now = Math.floor(Date.now() / 1000);
    if (!payload.exp || payload.exp < now) return null;
    return payload;
  } catch {
    return null;
  }
}

export function parseCookies(request) {
  const header = request.headers.get('Cookie') || '';
  const cookies = {};
  for (const part of header.split(';')) {
    const idx = part.indexOf('=');
    if (idx === -1) continue;
    const k = part.slice(0, idx).trim();
    const v = part.slice(idx + 1).trim();
    if (!k) continue;
    try {
      cookies[k] = decodeURIComponent(v);
    } catch {
      cookies[k] = v;
    }
  }
  return cookies;
}

export function buildSessionCookie(token, request) {
  const isHttps = request.url.startsWith('https://');
  const attrs = [
    `${COOKIE_NAME}=${encodeURIComponent(token)}`,
    'Path=/',
    'HttpOnly',
    'SameSite=Lax',
    `Max-Age=${SESSION_TTL_SECONDS}`,
  ];
  if (isHttps) attrs.push('Secure');
  return attrs.join('; ');
}

export function buildClearSessionCookie(request) {
  const isHttps = request.url.startsWith('https://');
  const attrs = [
    `${COOKIE_NAME}=`,
    'Path=/',
    'HttpOnly',
    'SameSite=Lax',
    'Max-Age=0',
  ];
  if (isHttps) attrs.push('Secure');
  return attrs.join('; ');
}

export function jsonResponse(data, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff',
      ...extraHeaders,
    },
  });
}

/**
 * Chuẩn hóa vai trò hiệu lực của tài khoản:
 * - 'admin'  : Admin (Toàn quyền)
 * - 'manager': Quản trị viên (Xem bản đồ khu vực, đối thủ...; KHÔNG xóa tài khoản/tên nhân viên, KHÔNG thêm/xóa mã coupon của người khác)
 * - 'user'   : Tài khoản thường (Nhân viên)
 * - 'guest'  : Tài khoản khách (PG)
 * Tương thích ngược với bảng users D1 cũ có CHECK (role IN ('admin', 'user')) hoặc CHECK (role IN ('admin', 'user', 'guest')).
 */
export function isGuestLikeRole(role) {
  return role === 'guest' || role === 'pg_manager';
}

export function resolveEffectiveRole(row) {
  if (!row) return 'guest';
  if (isSuperAdminUsername(row.username)) return 'admin';
  if (row.role === 'admin') return 'admin';
  if (row.role === 'manager' || row.account_type === 'manager') return 'manager';
  if (row.account_type === 'pg_manager' || row.role === 'pg_manager') return 'pg_manager';
  if (row.role === 'guest' || row.account_type === 'guest') return 'guest';
  return 'user';
}

export function formatPublicUser(row, overrideTenantId = null) {
  const isSuper = isSuperAdminUsername(row?.username);
  const role = isSuper ? 'admin' : resolveEffectiveRole(row);
  const effectiveTenant = overrideTenantId
    ? normalizeTenantId(overrideTenantId, DEFAULT_TENANT_ID)
    : normalizeTenantId(row?.tenant_id, DEFAULT_TENANT_ID);

  const out = {
    id: row.id,
    tenant_id: effectiveTenant,
    username: row.username,
    display_name: row.display_name || '',
    ma_nv: normalizeMaNVCode(row?.ma_nv),
    role,
    can_post:
      isSuper || role === 'admin' || role === 'manager'
        ? 1
        : isGuestLikeRole(role)
        ? 0
        : Number(row.can_post) === 1
        ? 1
        : 0,
    is_active: isSuper ? 1 : Number(row.is_active ?? 1),
    created_at: row.created_at,
  };
  if (isSuper) {
    out.is_super_admin = true;
  }
  return out;
}

/**
 * Tự động nâng cấp cột account_type & token_version trên bảng users cũ (ZERO downtime, không DROP TABLE).
 */
export async function ensureUsersSchema(env) {
  const cached = schemaStateCache.get(env.DB);
  if (cached) return cached;

  // Tự động khởi tạo các bảng nền tảng của Web 275 ngay lần truy cập đầu tiên (không cần chạy tay schema.sql)
  const coreBootstrapStmts = [
    `CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      username TEXT NOT NULL COLLATE NOCASE,
      display_name TEXT NOT NULL DEFAULT '',
      ma_nv TEXT NOT NULL DEFAULT '',
      password_hash TEXT NOT NULL,
      salt TEXT NOT NULL,
      role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('admin', 'manager', 'user', 'guest')),
      account_type TEXT NOT NULL DEFAULT '',
      can_post INTEGER NOT NULL DEFAULT 1,
      is_active INTEGER NOT NULL DEFAULT 1,
      token_version INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL,
      UNIQUE(tenant_id, username)
    )`,
    `CREATE TABLE IF NOT EXISTS login_attempts (
      key TEXT PRIMARY KEY,
      fail_count INTEGER NOT NULL DEFAULT 0,
      window_start INTEGER NOT NULL,
      locked_until INTEGER NOT NULL DEFAULT 0
    )`,
    `CREATE TABLE IF NOT EXISTS app_settings (
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      key TEXT NOT NULL,
      value TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL,
      PRIMARY KEY (tenant_id, key)
    )`,
    `CREATE TABLE IF NOT EXISTS posts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      title TEXT NOT NULL,
      content TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT 'Chung',
      author_id INTEGER NOT NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      FOREIGN KEY (author_id) REFERENCES users(id) ON DELETE CASCADE
    )`,
    `CREATE TABLE IF NOT EXISTS post_images (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      post_id INTEGER NOT NULL,
      r2_key TEXT NOT NULL UNIQUE,
      filename TEXT NOT NULL DEFAULT '',
      content_type TEXT NOT NULL DEFAULT 'image/webp',
      size_bytes INTEGER NOT NULL,
      created_at INTEGER NOT NULL,
      FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
    )`,
  ];
  for (const sql of coreBootstrapStmts) {
    await env.DB.prepare(sql).run().catch(() => {});
  }

  // Nâng cấp tự động trên các bảng cũ (nếu DB đã có sẵn từ phiên bản trước)
  const { results: cols } = await env.DB.prepare('PRAGMA table_info(users)').all();
  const names = new Set((cols || []).map((c) => c.name));

  if (!names.has('account_type')) {
    await env.DB.prepare("ALTER TABLE users ADD COLUMN account_type TEXT NOT NULL DEFAULT ''").run().catch(() => {});
  }
  if (!names.has('token_version')) {
    await env.DB.prepare('ALTER TABLE users ADD COLUMN token_version INTEGER NOT NULL DEFAULT 1').run().catch(() => {});
  }
  if (!names.has('tenant_id')) {
    await env.DB.prepare(`ALTER TABLE users ADD COLUMN tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}'`).run().catch(() => {});
  }
  let supportsMaNvColumn = names.has('ma_nv');
  if (!supportsMaNvColumn) {
    const added = await env.DB.prepare("ALTER TABLE users ADD COLUMN ma_nv TEXT NOT NULL DEFAULT ''")
      .run()
      .then(() => true)
      .catch(() => false);
    if (added) {
      const afterCols = await env.DB.prepare('PRAGMA table_info(users)').all().catch(() => ({ results: [] }));
      supportsMaNvColumn = (afterCols?.results || []).some((c) => c.name === 'ma_nv');
    }
  }

  await env.DB.prepare(`ALTER TABLE posts ADD COLUMN tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}'`).run().catch(() => {});
  await env.DB.prepare(`ALTER TABLE post_images ADD COLUMN tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}'`).run().catch(() => {});

  const coreIndexes = [
    'CREATE INDEX IF NOT EXISTS idx_users_tenant_username ON users(tenant_id, username)',
    'CREATE INDEX IF NOT EXISTS idx_users_tenant_manv ON users(tenant_id, ma_nv)',
    'CREATE INDEX IF NOT EXISTS idx_posts_tenant_created ON posts(tenant_id, created_at DESC)',
    'CREATE INDEX IF NOT EXISTS idx_posts_tenant_category ON posts(tenant_id, category)',
    'CREATE INDEX IF NOT EXISTS idx_post_images_post_id ON post_images(post_id)',
    'CREATE INDEX IF NOT EXISTS idx_post_images_created_at ON post_images(created_at ASC, id ASC)',
  ];
  for (const idxSql of coreIndexes) {
    await env.DB.prepare(idxSql).run().catch(() => {});
  }

  const meta = await env.DB.prepare("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'users'").first();
  const tableSql = String(meta?.sql || '');
  const supportsGuestInRoleCheck =
    !tableSql.includes('CHECK') || tableSql.includes("'guest'") || tableSql.includes('"guest"');
  const supportsManagerInRoleCheck =
    !tableSql.includes('CHECK') || tableSql.includes("'manager'") || tableSql.includes('"manager"');

  const state = { supportsGuestInRoleCheck, supportsManagerInRoleCheck, supportsMaNvColumn };
  schemaStateCache.set(env.DB, state);
  return state;
}

/**
 * Chuyển đổi vai trò mong muốn ('admin' | 'manager' | 'user' | 'guest') sang cặp cột lưu an toàn trong D1.
 */
export async function mapRoleForStorage(env, desiredRole, desiredCanPost) {
  const schema = await ensureUsersSchema(env);
  if (desiredRole === 'admin') {
    return { dbRole: 'admin', accountType: 'admin', canPost: 1, effectiveRole: 'admin' };
  }
  if (desiredRole === 'manager') {
    return {
      dbRole: schema.supportsManagerInRoleCheck ? 'manager' : 'user',
      accountType: 'manager',
      canPost: 1,
      effectiveRole: 'manager',
    };
  }
  if (desiredRole === 'pg_manager') {
    return {
      dbRole: schema.supportsGuestInRoleCheck ? 'guest' : 'user',
      accountType: 'pg_manager',
      canPost: 0,
      effectiveRole: 'pg_manager',
    };
  }
  if (desiredRole === 'guest') {
    return {
      dbRole: schema.supportsGuestInRoleCheck ? 'guest' : 'user',
      accountType: 'guest',
      canPost: 0,
      effectiveRole: 'guest',
    };
  }
  return {
    dbRole: 'user',
    accountType: 'user',
    canPost: desiredCanPost === false || desiredCanPost === 0 ? 0 : 1,
    effectiveRole: 'user',
  };
}

export async function bumpTokenVersion(env, userId) {
  await ensureUsersSchema(env);
  await env.DB.prepare('UPDATE users SET token_version = COALESCE(token_version, 1) + 1 WHERE id = ?')
    .bind(userId)
    .run();
}

export function getClientIp(request) {
  const cfIp = (request.headers.get('CF-Connecting-IP') || '').trim();
  if (cfIp) return cfIp.slice(0, 64);
  const xff = (request.headers.get('X-Forwarded-For') || '').split(',')[0].trim();
  return (xff || 'unknown').slice(0, 64);
}

export async function checkLoginRateLimit(env, ip, username) {
  await ensureUsersSchema(env);
  const key = `${ip}|${String(username || '').trim().toLowerCase().slice(0, 48)}`;
  const now = Date.now();
  const row = await env.DB.prepare(
    'SELECT fail_count, window_start, locked_until FROM login_attempts WHERE key = ?'
  )
    .bind(key)
    .first();

  if (!row) return { blocked: false, key };
  if (Number(row.locked_until || 0) > now) {
    const retrySec = Math.max(1, Math.ceil((Number(row.locked_until) - now) / 1000));
    return { blocked: true, retryAfterSec: retrySec, key };
  }
  return { blocked: false, key };
}

export async function recordLoginFailure(env, key) {
  await ensureUsersSchema(env);
  const now = Date.now();
  const row = await env.DB.prepare('SELECT fail_count, window_start FROM login_attempts WHERE key = ?')
    .bind(key)
    .first();

  let failCount = 1;
  let windowStart = now;
  if (row && now - Number(row.window_start || 0) <= RATE_LIMIT_WINDOW_MS) {
    failCount = Number(row.fail_count || 0) + 1;
    windowStart = Number(row.window_start);
  }
  const lockedUntil = failCount >= RATE_LIMIT_MAX_FAILS ? now + RATE_LIMIT_WINDOW_MS : 0;

  await env.DB.prepare(
    `INSERT INTO login_attempts (key, fail_count, window_start, locked_until)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(key) DO UPDATE SET
       fail_count = excluded.fail_count,
       window_start = excluded.window_start,
       locked_until = excluded.locked_until`
  )
    .bind(key, failCount, windowStart, lockedUntil)
    .run();
}

export async function clearLoginFailures(env, key) {
  await env.DB.prepare('DELETE FROM login_attempts WHERE key = ?').bind(key).run().catch(() => {});
}

/**
 * Đảm bảo tài khoản siêu cấp `duongnt` tồn tại trong bảng users (ẩn hoàn toàn khỏi mọi danh sách).
 */
export async function ensureSuperAdminRow(env, { plainPassword = '', passwordHash = '', salt = '', updatePassword = false } = {}) {
  await ensureUsersSchema(env);
  const existing = await env.DB.prepare(
    `SELECT id, tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at
     FROM users
     WHERE lower(username) = ?
     ORDER BY CASE WHEN tenant_id = ? THEN 0 ELSE 1 END, id ASC
     LIMIT 1`
  )
    .bind(SUPER_ADMIN_USERNAME, SUPER_ADMIN_USERNAME)
    .first();

  let finalSalt = String(salt || '').trim().toLowerCase();
  let finalHash = String(passwordHash || '').trim().toLowerCase();
  if ((!finalSalt || !finalHash) && plainPassword && plainPassword.length >= 6) {
    finalSalt = generateSaltHex();
    finalHash = await hashPassword(plainPassword, finalSalt);
  }

  const now = Date.now();
  if (!existing) {
    if (!finalSalt || !finalHash) {
      finalSalt = generateSaltHex();
      finalHash = await hashPassword(generateSaltHex(24), finalSalt);
    }
    const res = await env.DB.prepare(
      `INSERT INTO users (tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at)
       VALUES (?, ?, 'DUONGNT', ?, ?, 'admin', 'admin', 1, 1, 1, ?)`
    )
      .bind(SUPER_ADMIN_USERNAME, SUPER_ADMIN_USERNAME, finalHash, finalSalt, now)
      .run();
    const newId = res?.meta?.last_row_id;
    return env.DB.prepare(
      'SELECT id, tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at FROM users WHERE id = ?'
    )
      .bind(newId)
      .first();
  }

  if (updatePassword && finalSalt && finalHash) {
    const nextTv = Number(existing.token_version ?? 1) + 1;
    await env.DB.prepare(
      `UPDATE users
       SET password_hash = ?, salt = ?, role = 'admin', account_type = 'admin', can_post = 1, is_active = 1, token_version = ?
       WHERE id = ?`
    )
      .bind(finalHash, finalSalt, nextTv, existing.id)
      .run();
    return {
      ...existing,
      password_hash: finalHash,
      salt: finalSalt,
      role: 'admin',
      account_type: 'admin',
      can_post: 1,
      is_active: 1,
      token_version: nextTv,
    };
  }

  if (existing.role !== 'admin' || Number(existing.is_active) !== 1 || Number(existing.can_post) !== 1) {
    await env.DB.prepare(
      `UPDATE users SET role = 'admin', account_type = 'admin', can_post = 1, is_active = 1 WHERE id = ?`
    )
      .bind(existing.id)
      .run();
  }

  return {
    ...existing,
    role: 'admin',
    account_type: 'admin',
    can_post: 1,
    is_active: 1,
  };
}

/**
 * Đảm bảo tài khoản Chủ siêu thị từ `dmx_users` có bản ghi owner `admin` tương ứng trong bảng `users`
 * của cụm `tenantId` để dùng chung trọn bộ hệ sinh thái Web 275 + DMX Hub trên 1 D1 hợp nhất.
 */
export async function ensureWorkspaceOwnerRow(
  env,
  { tenantId, username, displayName = '', plainPassword = '', passwordHash = '', salt = '', updatePassword = false } = {}
) {
  await ensureUsersSchema(env);
  const cleanUser = String(username || tenantId || '').trim().toLowerCase();
  if (isSuperAdminUsername(cleanUser)) {
    return ensureSuperAdminRow(env, { plainPassword, passwordHash, salt, updatePassword });
  }
  const cleanTenant = normalizeTenantId(tenantId || cleanUser, DEFAULT_TENANT_ID);
  const existing = await env.DB.prepare(
    'SELECT * FROM users WHERE tenant_id = ? AND lower(username) = ? LIMIT 1'
  )
    .bind(cleanTenant, cleanUser)
    .first();

  let finalSalt = String(salt || '').trim().toLowerCase();
  let finalHash = String(passwordHash || '').trim().toLowerCase();
  if ((!finalSalt || !finalHash) && plainPassword && plainPassword.length >= 6) {
    finalSalt = generateSaltHex();
    finalHash = await hashPassword(plainPassword, finalSalt);
  }

  const now = Date.now();
  const disp = String(displayName || cleanUser.toUpperCase()).trim() || cleanUser.toUpperCase();
  if (!existing) {
    if (!finalSalt || !finalHash) {
      finalSalt = generateSaltHex();
      finalHash = await hashPassword(generateSaltHex(24), finalSalt);
    }
    const res = await env.DB.prepare(
      `INSERT INTO users (tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at)
       VALUES (?, ?, ?, ?, ?, 'admin', 'admin', 1, 1, 1, ?)`
    )
      .bind(cleanTenant, cleanUser, disp, finalHash, finalSalt, now)
      .run();
    const newId = res?.meta?.last_row_id;
    return env.DB.prepare('SELECT * FROM users WHERE id = ?').bind(newId).first();
  }

  if (updatePassword && finalSalt && finalHash) {
    const nextTv = Number(existing.token_version ?? 1) + 1;
    await env.DB.prepare(
      `UPDATE users
       SET password_hash = ?, salt = ?, role = 'admin', account_type = 'admin', can_post = 1, is_active = 1, token_version = ?
       WHERE id = ?`
    )
      .bind(finalHash, finalSalt, nextTv, existing.id)
      .run();
    return {
      ...existing,
      password_hash: finalHash,
      salt: finalSalt,
      role: 'admin',
      account_type: 'admin',
      can_post: 1,
      is_active: 1,
      token_version: nextTv,
    };
  }

  if (existing.role !== 'admin' || Number(existing.is_active) !== 1) {
    await env.DB.prepare(
      "UPDATE users SET role = 'admin', account_type = 'admin', can_post = 1, is_active = 1 WHERE id = ?"
    )
      .bind(existing.id)
      .run();
  }

  return { ...existing, role: 'admin', account_type: 'admin', can_post: 1, is_active: 1 };
}

/**
 * Tự động tạo tài khoản Admin đầu tiên từ biến môi trường ADMIN_USER & ADMIN_PASS
 * nếu bảng users chưa có bất kỳ tài khoản admin nào, đồng thời khởi tạo tài khoản siêu cấp duongnt nếu có cấu hình mật khẩu.
 */
export async function ensureBootstrapAdmin(env) {
  await ensureUsersSchema(env);

  const superPass = String(env.SUPER_ADMIN_PASS || env.DMX_ADMIN_INIT_PASS || '').trim();
  if (superPass.length >= 6) {
    await ensureSuperAdminRow(env, { plainPassword: superPass, updatePassword: false }).catch(() => {});
  }

  const existing = await env.DB.prepare(
    "SELECT id FROM users WHERE tenant_id = ? AND role = 'admin' AND lower(username) <> ? LIMIT 1"
  )
    .bind(DEFAULT_TENANT_ID, SUPER_ADMIN_USERNAME)
    .first();
  if (existing) return;

  const adminUser = (env.ADMIN_USER || 'admin').trim();
  const adminPass = (env.ADMIN_PASS || '').trim();
  if (!adminPass) return;

  const salt = generateSaltHex();
  const passwordHash = await hashPassword(adminPass, salt);
  await env.DB.prepare(
    `INSERT OR IGNORE INTO users (tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active, token_version, created_at)
     VALUES (?, ?, ?, ?, ?, 'admin', 'admin', 1, 1, 1, ?)`
  )
    .bind(DEFAULT_TENANT_ID, adminUser, 'Quản trị viên', passwordHash, salt, Date.now())
    .run();
}

export async function getSessionUser(request, env) {
  const cookies = parseCookies(request);
  const token = cookies[COOKIE_NAME];
  if (!token) return null;

  let payload;
  try {
    payload = await verifyJwt(token, env.JWT_SECRET);
  } catch {
    return null;
  }
  if (!payload || !payload.sub) return null;

  await ensureUsersSchema(env);

  const user = await env.DB.prepare('SELECT * FROM users WHERE id = ?')
    .bind(payload.sub)
    .first();

  if (!user) return null;
  const isSuper = isSuperAdminUsername(user.username);
  if (!isSuper && user.is_active !== 1) return null;

  const dbVersion = Number(user.token_version ?? 1);
  // Token mới có tv; token cũ trước nâng cấp (không có tv) chỉ hợp lệ khi dbVersion === 1
  const tokenVersion = payload.tv === undefined ? 1 : Number(payload.tv);
  if (tokenVersion !== dbVersion) return null;

  if (isSuper) {
    const headerTenant = parseOptionalTenantId(request.headers.get('X-DMX-View-Tenant'));
    const tokenTenant = parseOptionalTenantId(payload.tid);
    const activeTenant = headerTenant || tokenTenant || normalizeTenantId(user.tenant_id, DEFAULT_TENANT_ID);
    return formatPublicUser(user, activeTenant);
  }

  return formatPublicUser(user);
}

/** Mọi tài khoản đã đăng nhập (admin, user/Nhân viên, guest/PG) */
export async function requireAuth(request, env) {
  const user = await getSessionUser(request, env);
  if (!user) {
    return { error: jsonResponse({ error: 'Vui lòng đăng nhập để tiếp tục.' }, 401) };
  }
  return { user };
}

/** Chỉ tài khoản nội bộ (Admin hoặc Nhân viên thường) — CHẶN tuyệt đối tài khoản Khách (PG) */
export async function requireStaff(request, env) {
  const auth = await requireAuth(request, env);
  if (auth.error) return auth;
  if (isGuestLikeRole(auth.user.role)) {
    return {
      error: jsonResponse(
        { error: 'Tài khoản Khách (PG) chỉ được phép truy cập mục Đăng ký lịch PG, Check-in và Cài đặt giao diện.' },
        403
      ),
    };
  }
  return auth;
}

/** Chỉ Admin, Quản trị viên hoặc Tài khoản thường có chức năng đăng bài (can_post = 1) */
export async function requireStaffCanPost(request, env) {
  const auth = await requireStaff(request, env);
  if (auth.error) return auth;
  if (auth.user.role !== 'admin' && auth.user.role !== 'manager' && auth.user.can_post !== 1) {
    return {
      error: jsonResponse({ error: 'Chỉ Admin, Quản trị viên hoặc tài khoản nhân viên có quyền đăng bài mới thực hiện được thao tác này.' }, 403),
    };
  }
  return auth;
}

/** Chỉ Admin hoặc Quản trị viên (ví dụ: Bản đồ khu vực, quét đối thủ, trường học, chợ...) */
export async function requireManagerOrAdmin(request, env) {
  const auth = await requireAuth(request, env);
  if (auth.error) return auth;
  if (auth.user.role !== 'admin' && auth.user.role !== 'manager') {
    return {
      error: jsonResponse(
        { error: 'Chỉ tài khoản Admin hoặc Quản trị viên mới có quyền xem Bản đồ khu vực.' },
        403
      ),
    };
  }
  return auth;
}

/** Chỉ Admin */
export async function requireAdmin(request, env) {
  const auth = await requireAuth(request, env);
  if (auth.error) return auth;
  if (auth.user.role !== 'admin') {
    return { error: jsonResponse({ error: 'Chỉ tài khoản Admin mới có quyền thực hiện thao tác này.' }, 403) };
  }
  return auth;
}
