const LINE_REPLY_URL = "https://api.line.me/v2/bot/message/reply";
const LINE_PUSH_URL = "https://api.line.me/v2/bot/message/push";
const FB_GRAPH_API_BASE = "https://graph.facebook.com/v21.0";
const FB_AI_BOT_METADATA = "dmx_ai_bot";
const FB_GEMINI_MODELS = [
  { model: "gemini-3.6-flash", thinking: { thinkingLevel: "minimal" } },
  { model: "gemini-3.5-flash-lite", thinking: { thinkingLevel: "minimal" } },
];

const DEFAULT_DMX275_URL = "https://dmx275.pages.dev";
const DMX_EMAIL_SUFFIX = "@dmx.internal.duongnt.io.vn";
const DMX_ROOT_ADMIN = "duongnt";
const THOI_HAN_MA_PHUT = 10;
const BOT_LINE_FORBIDDEN_MSG = "Tài khoản của bạn chưa được Admin cấp quyền sử dụng Bot LINE (OA & VPS). Vui lòng liên hệ Admin bật quyền trong mục Quản trị.";

const ACCESS_TOKEN_TTL_SECONDS = 60 * 60 * 24 * 7; // 7 ngày
const REFRESH_TOKEN_TTL_SECONDS = 60 * 60 * 24 * 90; // 90 ngày
const RATE_LIMIT_WINDOW_MS = 15 * 60 * 1000; // 15 phút
const RATE_LIMIT_MAX_FAILS = 5;

const encoder = new TextEncoder();
const decoder = new TextDecoder();

function isVpsLineGroupId(groupId) {
  // Bot VPS (@evex-dev/linejs) dùng chat MID bắt đầu bằng chữ thường `c...`,
  // còn Bot OA dùng groupId/roomId bắt đầu bằng chữ hoa `C...` / `R...`.
  return /^c[0-9a-z_-]{3,64}$/.test(String(groupId || "").trim());
}

const CAC_LOAI_BAO_CAO_BOT = [
  "luyke_du_kien",
  "doanhthu_thidua_luyke",
  "doanhthu_thidua_realtime",
  "xep_hang_nv_realtime",
  "xep_hang_nv_luyke",
  "bieu_do_realtime_thang",
  "bieu_do_suc_khoe_nv",
  "cac_event_dang_chay",
  "cac_nhom_theo_doi",
  "chi_tiet_nhan_vien",
  "tongquan",
  "doanhthu",
  "realtime",
  "luyke",
  "thidua",
  "nhanvien",
  "suckhoe",
  "sk",
  "msnv",
];

// ==========================================
// CRYPTO, PASSWORD (PBKDF2-SHA256) & JWT (HS256) - 100% CLOUDFLARE D1
// ==========================================

function bytesToHex(bytes) {
  return Array.from(bytes, b => b.toString(16).padStart(2, "0")).join("");
}

function hexToBytes(hex) {
  const clean = String(hex || "").trim();
  const bytes = new Uint8Array(Math.floor(clean.length / 2));
  for (let i = 0; i < bytes.length; i++) {
    bytes[i] = parseInt(clean.slice(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

function base64UrlEncode(input) {
  const bytes = typeof input === "string" ? encoder.encode(input) : new Uint8Array(input);
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function base64UrlDecodeToBytes(str) {
  let padded = String(str || "").replace(/-/g, "+").replace(/_/g, "/");
  while (padded.length % 4 !== 0) padded += "=";
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function timingSafeEqualStr(a, b) {
  if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

async function sha256Hex(value) {
  const buf = await crypto.subtle.digest("SHA-256", encoder.encode(String(value).trim()));
  return bytesToHex(new Uint8Array(buf));
}

async function timingSafeEqualSecret(a, b) {
  if (!a || !b) return false;
  const ha = await sha256Hex(a);
  const hb = await sha256Hex(b);
  return timingSafeEqualStr(ha, hb);
}

function generateSaltHex(length = 16) {
  const buf = new Uint8Array(length);
  crypto.getRandomValues(buf);
  return bytesToHex(buf);
}

async function hashPassword(password, saltHex) {
  const keyMaterial = await crypto.subtle.importKey(
    "raw",
    encoder.encode(String(password)),
    { name: "PBKDF2" },
    false,
    ["deriveBits"]
  );
  const derivedBits = await crypto.subtle.deriveBits(
    { name: "PBKDF2", salt: hexToBytes(saltHex), iterations: 100000, hash: "SHA-256" },
    keyMaterial,
    256
  );
  return bytesToHex(new Uint8Array(derivedBits));
}

async function verifyPassword(password, saltHex, expectedHash) {
  if (!password || !saltHex || !expectedHash) return false;
  const actualHash = await hashPassword(password, saltHex);
  return timingSafeEqualStr(actualHash, expectedHash);
}

function getJwtSecret(env) {
  const secret = String(env.JWT_SECRET || "").trim();
  if (secret.length < 16) {
    throw new Error("Worker chưa cấu hình bí mật JWT_SECRET (cần ít nhất 16 ký tự).");
  }
  return secret;
}

async function importHmacKey(secret) {
  return crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"]
  );
}

async function signJwt(payload, secret, ttlSeconds) {
  const header = base64UrlEncode(JSON.stringify({ alg: "HS256", typ: "JWT" }));
  const now = Math.floor(Date.now() / 1000);
  const exp = now + ttlSeconds;
  const body = base64UrlEncode(JSON.stringify({ ...payload, iat: now, exp }));
  const data = `${header}.${body}`;
  const key = await importHmacKey(secret);
  const sig = await crypto.subtle.sign("HMAC", key, encoder.encode(data));
  return { token: `${data}.${base64UrlEncode(sig)}`, exp };
}

async function verifyJwt(token, secret) {
  if (!token || typeof token !== "string") return null;
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const [header, body, sig] = parts;
  let sigBytes;
  try {
    sigBytes = base64UrlDecodeToBytes(sig);
  } catch {
    return null;
  }
  const key = await importHmacKey(secret);
  const valid = await crypto.subtle.verify("HMAC", key, sigBytes, encoder.encode(`${header}.${body}`));
  if (!valid) return null;
  try {
    const payload = JSON.parse(decoder.decode(base64UrlDecodeToBytes(body)));
    const now = Math.floor(Date.now() / 1000);
    if (!payload?.exp || payload.exp < now) return null;
    return payload;
  } catch {
    return null;
  }
}

function isUserBotAllowed(userRow) {
  if (!userRow || Number(userRow.is_active ?? 1) !== 1) return false;
  const username = String(userRow.username || "").trim().toLowerCase();
  if (username === DMX_ROOT_ADMIN) return true;
  return Number(userRow.cho_dung_bot || 0) === 1;
}

function isUserThiDuaTinhAllowed(userRow) {
  if (!userRow || Number(userRow.is_active ?? 1) !== 1) return false;
  const username = String(userRow.username || "").trim().toLowerCase();
  if (username === DMX_ROOT_ADMIN) return true;
  if (userRow.cho_xem_thi_dua_tinh === null || userRow.cho_xem_thi_dua_tinh === undefined) {
    return Number(userRow.la_admin || 0) === 1;
  }
  return Number(userRow.cho_xem_thi_dua_tinh) === 1;
}

function isUserDonHangXaAllowed(userRow) {
  if (!userRow || Number(userRow.is_active ?? 1) !== 1) return false;
  const username = String(userRow.username || "").trim().toLowerCase();
  if (username === DMX_ROOT_ADMIN) return true;
  if (userRow.cho_xem_don_hang_xa === null || userRow.cho_xem_don_hang_xa === undefined) {
    return Number(userRow.la_admin || 0) === 1;
  }
  return Number(userRow.cho_xem_don_hang_xa) === 1;
}

function isUserChotTuyenAllowed(userRow) {
  if (!userRow || Number(userRow.is_active ?? 1) !== 1) return false;
  const username = String(userRow.username || "").trim().toLowerCase();
  if (userRow.cho_chot_tuyen_to_roi === null || userRow.cho_chot_tuyen_to_roi === undefined) {
    return username === DMX_ROOT_ADMIN;
  }
  return Number(userRow.cho_chot_tuyen_to_roi) === 1;
}

function isUserWebAllowed(userRow) {
  if (!userRow || Number(userRow.is_active ?? 1) !== 1) return false;
  const username = String(userRow.username || "").trim().toLowerCase();
  if (username === DMX_ROOT_ADMIN) return true;
  if (userRow.cho_dung_web === null || userRow.cho_dung_web === undefined) {
    return false;
  }
  return Number(userRow.cho_dung_web) === 1;
}

function isUserGiaoViecAllowed(userRow) {
  if (!userRow || Number(userRow.is_active ?? 1) !== 1) return false;
  const username = String(userRow.username || "").trim().toLowerCase();
  if (username === DMX_ROOT_ADMIN) return true;
  return Number(userRow.cho_giao_viec || 0) === 1;
}

const giaoViecColReadyDbs = new WeakSet();
async function ensureUserGiaoViecColumn(db) {
  if (!db || giaoViecColReadyDbs.has(db)) return;
  try {
    await db.prepare("ALTER TABLE dmx_users ADD COLUMN cho_giao_viec INTEGER NOT NULL DEFAULT 0").run();
  } catch {}
  giaoViecColReadyDbs.add(db);
}

function normalizeWebTenantId(username) {
  const s = String(username || "")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9._-]/g, "")
    .replace(/^\.+|\.+$/g, "")
    .slice(0, 48);
  return s || DMX_ROOT_ADMIN;
}

function isRootSuperAdmin(userOrName) {
  const raw = typeof userOrName === "string" ? userOrName : userOrName?.username || userOrName?.ten_dang_nhap || "";
  return normalizeDmxUsername(raw) === DMX_ROOT_ADMIN;
}

async function buildWeb275OwnerSsoUrl(env, baseDmx275, username, tenant) {
  const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
  if (syncSecret.length < 12) return "";
  try {
    const cleanBase = String(baseDmx275 || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
    const cleanSub = normalizeDmxUsername(username) || DMX_ROOT_ADMIN;
    const cleanTenant = normalizeWebTenantId(tenant || cleanSub);
    const { token } = await signJwt(
      {
        typ: "dmx275_sso",
        sub: cleanSub,
        tid: cleanTenant,
      },
      syncSecret,
      3600
    );
    return `${cleanBase}/?w=${encodeURIComponent(cleanTenant)}#sso=${encodeURIComponent(token)}`;
  } catch {
    return "";
  }
}

async function buildWeb275SuperSsoUrl(env, baseDmx275, tenant) {
  return buildWeb275OwnerSsoUrl(env, baseDmx275, DMX_ROOT_ADMIN, tenant);
}

async function syncWebOwnerAccount(env, { username, passwordHash, salt, isActive = true, syncPassword = false }) {
  const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
  if (!syncSecret) return false;
  const tenant = normalizeWebTenantId(username);
  const baseDmx275 = String(env.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
  try {
    const res = await fetch(`${baseDmx275}/api/sync/provision-owner?tenant=${encodeURIComponent(tenant)}`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${syncSecret}`,
        "X-DMX-Tenant": tenant,
        "Content-Type": "application/json; charset=utf-8",
        Accept: "application/json",
      },
      body: JSON.stringify({
        username: tenant,
        display_name: tenant.toUpperCase(),
        password_hash: String(passwordHash || ""),
        salt: String(salt || ""),
        is_active: isRootSuperAdmin(tenant) ? true : Boolean(isActive),
        sync_password: Boolean(syncPassword),
      }),
    });
    return res.ok;
  } catch {
    return false;
  }
}

let scanJobsTableEnsured = false;
async function ensureScanJobsTable(db) {
  if (scanJobsTableEnsured) return;
  await db.batch([
    db.prepare(
      `CREATE TABLE IF NOT EXISTS dmx_scan_jobs (
        id TEXT PRIMARY KEY,
        nguoi_dung_id TEXT NOT NULL,
        sieu_thi_id TEXT NOT NULL,
        ngay TEXT NOT NULL,
        che_do TEXT NOT NULL DEFAULT 'luy_ke',
        so_anh INTEGER NOT NULL DEFAULT 0,
        image_keys_json TEXT NOT NULL DEFAULT '[]',
        api_keys_json TEXT NOT NULL DEFAULT '[]',
        preferred_model TEXT NOT NULL DEFAULT 'auto',
        status TEXT NOT NULL DEFAULT 'pending',
        tom_tat TEXT NOT NULL DEFAULT '',
        ket_qua_json TEXT NOT NULL DEFAULT '',
        loi TEXT NOT NULL DEFAULT '',
        da_xem INTEGER NOT NULL DEFAULT 0,
        ngay_tao TEXT NOT NULL,
        ngay_cap_nhat TEXT NOT NULL
      )`
    ),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_scan_jobs_status ON dmx_scan_jobs(status, ngay_tao ASC)"),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_scan_jobs_user_unread ON dmx_scan_jobs(nguoi_dung_id, da_xem, status, ngay_cap_nhat DESC)"),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_scan_jobs_user_status ON dmx_scan_jobs(nguoi_dung_id, status)"),
  ]);
  scanJobsTableEnsured = true;
}

async function ensureFlyerDraftsTable(db) {
  await db
    .prepare(
      `CREATE TABLE IF NOT EXISTS dmx_flyer_drafts (
        id TEXT PRIMARY KEY,
        tieu_de TEXT NOT NULL DEFAULT '',
        ghi_chu TEXT NOT NULL DEFAULT '',
        so_tuyen INTEGER NOT NULL DEFAULT 0,
        so_buoi INTEGER NOT NULL DEFAULT 0,
        nguoi_gui_id TEXT NOT NULL,
        nguoi_gui_ten TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        trang_thai TEXT NOT NULL DEFAULT 'pending',
        duyet_boi TEXT NOT NULL DEFAULT '',
        ngay_tao TEXT NOT NULL,
        ngay_cap_nhat TEXT NOT NULL
      )`
    )
    .run();
}

async function layNguoiChotTuyenHienTai(db) {
  try {
    const row = await db
      .prepare("SELECT id, username FROM dmx_users WHERE is_active = 1 AND cho_chot_tuyen_to_roi = 1 AND lower(username) <> ? LIMIT 1")
      .bind(DMX_ROOT_ADMIN)
      .first();
    if (row?.username) return String(row.username).trim().toLowerCase();
  } catch {
    // Bỏ qua nếu DB cũ chưa migrate cột
  }
  return "Admin";
}

async function checkUserBotPermission(db, userId) {
  if (!userId) return false;
  const row = await db
    .prepare("SELECT id, username, is_active, cho_dung_bot FROM dmx_users WHERE id = ? LIMIT 1")
    .bind(userId)
    .first();
  return isUserBotAllowed(row);
}

async function issueUserSession(env, userRow) {
  const secret = getJwtSecret(env);
  const username = String(userRow.username || "").trim().toLowerCase();
  const laAdmin = username === DMX_ROOT_ADMIN || Number(userRow.la_admin) === 1;
  const choDungBot = isUserBotAllowed(userRow);
  const choXemThiDuaTinh = isUserThiDuaTinhAllowed(userRow);
  const choXemDonHangXa = isUserDonHangXaAllowed(userRow);
  const choChotTuyenToRoi = isUserChotTuyenAllowed(userRow);
  const choDungWeb = isUserWebAllowed(userRow);
  const tv = Number(userRow.token_version || 1);
  const access = await signJwt(
    { typ: "access", sub: userRow.id, un: username, adm: laAdmin, tv },
    secret,
    ACCESS_TOKEN_TTL_SECONDS
  );
  const refresh = await signJwt(
    { typ: "refresh", sub: userRow.id, tv },
    secret,
    REFRESH_TOKEN_TTL_SECONDS
  );
  return {
    access_token: access.token,
    refresh_token: refresh.token,
    expires_at: access.exp,
    user_id: userRow.id,
    ten_dang_nhap: username,
    la_admin: laAdmin,
    cho_dung_bot: choDungBot,
    cho_xem_thi_dua_tinh: choXemThiDuaTinh,
    cho_xem_don_hang_xa: choXemDonHangXa,
    cho_chot_tuyen_to_roi: choChotTuyenToRoi,
    cho_dung_web: choDungWeb,
  };
}

function getDb(env) {
  if (!env.DB) {
    throw new Error("Worker chưa gắn cơ sở dữ liệu Cloudflare D1 (binding DB).");
  }
  return env.DB;
}

function prepareBumpSyncMetaStmt(db, { data = false, sched = false, isoNow = new Date().toISOString() } = {}) {
  const dInc = data ? 1 : 0;
  const sInc = sched ? 1 : 0;
  return db
    .prepare(
      `INSERT INTO dmx_sync_meta (id, data_ver, sched_ver, updated_at)
       VALUES (1, ?, ?, ?)
       ON CONFLICT(id) DO UPDATE SET
         data_ver = data_ver + ?,
         sched_ver = sched_ver + ?,
         updated_at = excluded.updated_at`
    )
    .bind(1 + dInc, 1 + sInc, isoNow, dInc, sInc);
}

async function bumpSyncMeta(db, opts) {
  if (!opts?.data && !opts?.sched) return;
  await prepareBumpSyncMetaStmt(db, opts).run().catch(() => {});
}

async function readSyncMeta(db) {
  try {
    const row = await db
      .prepare("SELECT data_ver, sched_ver FROM dmx_sync_meta WHERE id = 1")
      .first();
    if (row) {
      return {
        dataVer: Math.max(1, Number(row.data_ver || 1)),
        schedVer: Math.max(1, Number(row.sched_ver || 1)),
      };
    }
  } catch {
    // Fallback an toàn nếu D1 chưa tạo bảng dmx_sync_meta
  }
  return { dataVer: 0, schedVer: 0 };
}

async function loadVpsSyncCandidates(db) {
  const { results } = await db
    .prepare(
      `SELECT s.id, s.nguoi_dung_id, s.ma_sieu_thi, s.ten_sieu_thi, s.ngay_cap_nhat AS store_updated_at,
              (SELECT d.ngay || '|' || d.ngay_cap_nhat
               FROM dmx_du_lieu_ngay d
               WHERE d.nguoi_dung_id = s.nguoi_dung_id AND d.sieu_thi_id = s.id
               ORDER BY d.ngay_cap_nhat DESC, d.ngay DESC
               LIMIT 1) AS latest_day_pair
       FROM dmx_sieu_thi s
       INNER JOIN dmx_users u ON u.id = s.nguoi_dung_id
       WHERE u.is_active = 1 AND (u.cho_dung_bot = 1 OR u.username = ?)
       LIMIT 100`
    )
    .bind(DMX_ROOT_ADMIN)
    .all();
  return (results || [])
    .map(row => {
      const pair = typeof row.latest_day_pair === "string" ? row.latest_day_pair : "";
      const sepIdx = pair.indexOf("|");
      const latest_ngay = sepIdx >= 0 ? pair.slice(0, sepIdx) : null;
      const day_updated_at = sepIdx >= 0 ? pair.slice(sepIdx + 1) : null;
      return {
        id: row.id,
        nguoi_dung_id: row.nguoi_dung_id,
        ma_sieu_thi: row.ma_sieu_thi,
        ten_sieu_thi: row.ten_sieu_thi,
        store_updated_at: row.store_updated_at,
        latest_ngay,
        day_updated_at,
      };
    })
    .sort((a, b) =>
      String(b.day_updated_at || b.store_updated_at || "").localeCompare(
        String(a.day_updated_at || a.store_updated_at || "")
      )
    );
}

const lineBindPairColsReadyDbs = new WeakSet();
const lineBroadcastTableReadyDbs = new WeakSet();
const lineStaffLockTableReadyDbs = new WeakSet();

async function ensureLineStaffLockTable(db) {
  if (!db || lineStaffLockTableReadyDbs.has(db)) return;
  await db.batch([
    db.prepare(
      `CREATE TABLE IF NOT EXISTS dmx_line_staff_lock (
        nguoi_dung_id TEXT NOT NULL,
        ma_nv TEXT NOT NULL,
        line_user_id TEXT NOT NULL,
        display_name TEXT NOT NULL DEFAULT '',
        ngay_khoa TEXT NOT NULL,
        ngay_cap_nhat TEXT NOT NULL,
        PRIMARY KEY (nguoi_dung_id, ma_nv)
      )`
    ),
    db.prepare(
      `CREATE UNIQUE INDEX IF NOT EXISTS idx_dmx_line_staff_lock_owner_uid
       ON dmx_line_staff_lock (nguoi_dung_id, line_user_id)`
    ),
  ]);
  lineStaffLockTableReadyDbs.add(db);
}

async function getStaffLockByUserOA(db, lineUserId, ownerUserId = "") {
  const cleanUid = String(lineUserId || "").trim();
  if (!cleanUid) return ownerUserId ? null : [];
  await ensureLineStaffLockTable(db);
  if (ownerUserId) {
    const row = await db
      .prepare(
        `SELECT nguoi_dung_id, ma_nv, line_user_id, display_name, ngay_khoa
         FROM dmx_line_staff_lock
         WHERE nguoi_dung_id = ? AND lower(line_user_id) = lower(?) LIMIT 1`
      )
      .bind(String(ownerUserId), cleanUid)
      .first();
    return row
      ? {
          nguoiDungId: String(row.nguoi_dung_id),
          maNV: String(row.ma_nv),
          lineUserId: String(row.line_user_id),
          displayName: String(row.display_name || ""),
          ngayKhoa: String(row.ngay_khoa || ""),
        }
      : null;
  }
  const { results } = await db
    .prepare(
      `SELECT nguoi_dung_id, ma_nv, line_user_id, display_name, ngay_khoa
       FROM dmx_line_staff_lock
       WHERE lower(line_user_id) = lower(?)`
    )
    .bind(cleanUid)
    .all();
  return (results || []).map(row => ({
    nguoiDungId: String(row.nguoi_dung_id),
    maNV: String(row.ma_nv),
    lineUserId: String(row.line_user_id),
    displayName: String(row.display_name || ""),
    ngayKhoa: String(row.ngay_khoa || ""),
  }));
}

async function getStaffLockByMaNVOA(db, ownerUserId, maNV) {
  const cleanMa = normalizeMaNVOA(maNV);
  if (!ownerUserId || !cleanMa) return null;
  await ensureLineStaffLockTable(db);
  const row = await db
    .prepare(
      `SELECT nguoi_dung_id, ma_nv, line_user_id, display_name, ngay_khoa
       FROM dmx_line_staff_lock
       WHERE nguoi_dung_id = ? AND ma_nv = ? LIMIT 1`
    )
    .bind(String(ownerUserId), cleanMa)
    .first();
  return row
    ? {
        nguoiDungId: String(row.nguoi_dung_id),
        maNV: String(row.ma_nv),
        lineUserId: String(row.line_user_id),
        displayName: String(row.display_name || ""),
        ngayKhoa: String(row.ngay_khoa || ""),
      }
    : null;
}

async function verifyAndAutoLockStaffOA(db, { ownerUserId, lineUserId, candidateMaNV, displayName = "" } = {}) {
  const cleanOwner = String(ownerUserId || "").trim();
  const cleanUid = String(lineUserId || "").trim();
  const cleanMa = normalizeMaNVOA(candidateMaNV);
  if (!cleanOwner || !cleanUid || !cleanMa) {
    return { ok: false, reason: "missing_identity" };
  }
  await ensureLineStaffLockTable(db);

  // 1. Kiểm tra tài khoản LINE U... này đã khóa với MSNV nào thuộc chủ sở hữu này chưa
  const uidLock = await getStaffLockByUserOA(db, cleanUid, cleanOwner);
  if (uidLock) {
    if (normalizeMaNVOA(uidLock.maNV) !== cleanMa) {
      return { ok: false, reason: "uid_locked_other", lockedMaNV: uidLock.maNV };
    }
    return { ok: true, maNV: cleanMa, alreadyLocked: true };
  }

  // 2. Kiểm tra MSNV này đã bị khóa cho tài khoản LINE U... khác chưa
  const maLock = await getStaffLockByMaNVOA(db, cleanOwner, cleanMa);
  if (maLock && maLock.lineUserId.toLowerCase() !== cleanUid.toLowerCase()) {
    return { ok: false, reason: "manv_locked_other", lockedMaNV: cleanMa };
  }

  // 3. Tự động khóa cứng lần đầu (Auto-Lock)
  const isoNow = new Date().toISOString();
  try {
    await db
      .prepare(
        `INSERT INTO dmx_line_staff_lock (nguoi_dung_id, ma_nv, line_user_id, display_name, ngay_khoa, ngay_cap_nhat)
         VALUES (?, ?, ?, ?, ?, ?)`
      )
      .bind(cleanOwner, cleanMa, cleanUid, String(displayName || "").slice(0, 120), isoNow, isoNow)
      .run();
    return { ok: true, maNV: cleanMa, newlyLocked: true };
  } catch {
    // Race condition: kiểm tra lại sau conflict
    const recheckUid = await getStaffLockByUserOA(db, cleanUid, cleanOwner);
    if (recheckUid && normalizeMaNVOA(recheckUid.maNV) === cleanMa) {
      return { ok: true, maNV: cleanMa, alreadyLocked: true };
    }
    if (recheckUid) {
      return { ok: false, reason: "uid_locked_other", lockedMaNV: recheckUid.maNV };
    }
    return { ok: false, reason: "manv_locked_other", lockedMaNV: cleanMa };
  }
}

async function unlockStaffLockOA(db, { ownerUserId, maNV }) {
  const cleanOwner = String(ownerUserId || "").trim();
  const cleanMa = normalizeMaNVOA(maNV);
  if (!cleanOwner || !cleanMa) return { deleted: 0 };
  await ensureLineStaffLockTable(db);
  const res = await db
    .prepare("DELETE FROM dmx_line_staff_lock WHERE nguoi_dung_id = ? AND ma_nv = ?")
    .bind(cleanOwner, cleanMa)
    .run();
  return { deleted: Number(res?.meta?.changes || 0), maNV: cleanMa };
}

async function listStaffLocksOA(db, ownerUserId) {
  const cleanOwner = String(ownerUserId || "").trim();
  if (!cleanOwner) return [];
  await ensureLineStaffLockTable(db);
  const { results } = await db
    .prepare(
      `SELECT ma_nv, line_user_id, display_name, ngay_khoa
       FROM dmx_line_staff_lock
       WHERE nguoi_dung_id = ?
       ORDER BY ma_nv ASC
       LIMIT 100`
    )
    .bind(cleanOwner)
    .all();
  return (results || []).map(r => ({
    maNV: String(r.ma_nv),
    lineUserId: String(r.line_user_id),
    displayName: String(r.display_name || ""),
    ngayKhoa: String(r.ngay_khoa || ""),
  }));
}

async function ensureLineBroadcastQueueTable(db) {
  if (!db || lineBroadcastTableReadyDbs.has(db)) return;
  await db
    .prepare(
      `CREATE TABLE IF NOT EXISTS dmx_line_broadcast_queue (
        id TEXT PRIMARY KEY,
        noi_dung TEXT NOT NULL,
        pham_vi TEXT NOT NULL DEFAULT 'all_linked',
        target_usernames TEXT NOT NULL DEFAULT '',
        nguoi_gui TEXT NOT NULL DEFAULT '',
        trang_thai TEXT NOT NULL DEFAULT 'pending',
        so_da_gui INTEGER NOT NULL DEFAULT 0,
        so_that_bai INTEGER NOT NULL DEFAULT 0,
        ket_qua_json TEXT NOT NULL DEFAULT '',
        ngay_tao TEXT NOT NULL,
        ngay_gui TEXT
      )`
    )
    .run();
  lineBroadcastTableReadyDbs.add(db);
}

async function resolveAdminBroadcastRecipients(db, phamVi = "all_linked", targetUsernames = []) {
  const { results } = await db
    .prepare(
      `SELECT l.line_user_id, u.id AS user_id, u.username, u.la_admin, u.cho_dung_bot, u.is_active
       FROM dmx_line_lien_ket l
       INNER JOIN dmx_users u ON u.id = l.nguoi_dung_id
       WHERE u.is_active = 1
       ORDER BY u.username ASC`
    )
    .all();

  const scope = String(phamVi || "all_linked").trim().toLowerCase();
  const wantedSet = new Set(
    (Array.isArray(targetUsernames) ? targetUsernames : String(targetUsernames || "").split(","))
      .map(s => String(s || "").trim().toLowerCase())
      .filter(Boolean)
  );

  const seenLineIds = new Set();
  const recipients = [];
  for (const r of results || []) {
    const lineId = String(r?.line_user_id || "").trim();
    const uname = String(r?.username || "").trim().toLowerCase();
    if (!lineId || seenLineIds.has(lineId)) continue;
    if (scope === "admins_only") {
      if (Number(r?.la_admin) !== 1 && !isRootSuperAdmin(uname)) continue;
    } else if (scope === "usernames") {
      if (!wantedSet.has(uname)) continue;
    }
    seenLineIds.add(lineId);
    recipients.push({
      lineUserId: lineId,
      username: String(r?.username || "").trim() || lineId,
      laAdmin: Number(r?.la_admin) === 1,
    });
  }
  return recipients;
}

async function dispatchAdminLineBroadcast(env, { id = "", noiDung = "", phamVi = "all_linked", targetUsernames = [], nguoiGui = DMX_ROOT_ADMIN, updateExistingRow = false } = {}) {
  const text = String(noiDung || "").trim().slice(0, 4900);
  if (!text) throw new Error("Nội dung thông báo không được để trống.");
  if (!env.LINE_CHANNEL_ACCESS_TOKEN) {
    throw new Error("Worker chưa cấu hình LINE_CHANNEL_ACCESS_TOKEN.");
  }
  const db = getDb(env);
  await ensureLineBroadcastQueueTable(db);
  const recipients = await resolveAdminBroadcastRecipients(db, phamVi, targetUsernames);
  const results = await Promise.all(
    recipients.map(async rec => {
      const ok = await pushReport(env.LINE_CHANNEL_ACCESS_TOKEN, rec.lineUserId, { text }).catch(() => false);
      return { username: rec.username, lineUserId: rec.lineUserId, ok: Boolean(ok) };
    })
  );
  const sent = results.filter(r => r.ok).map(r => r.username);
  const failed = results.filter(r => !r.ok).map(r => r.username);
  const isoNow = new Date().toISOString();
  const broadcastId = String(id || crypto.randomUUID());
  const ketQuaJson = JSON.stringify({ total: recipients.length, sent, failed });
  const targetStr = Array.isArray(targetUsernames)
    ? targetUsernames.map(s => String(s || "").trim()).filter(Boolean).join(",")
    : String(targetUsernames || "").trim();

  if (updateExistingRow && id) {
    await db
      .prepare(
        `UPDATE dmx_line_broadcast_queue
         SET trang_thai = 'sent', so_da_gui = ?, so_that_bai = ?, ket_qua_json = ?, ngay_gui = ?
         WHERE id = ?`
      )
      .bind(sent.length, failed.length, ketQuaJson, isoNow, broadcastId)
      .run();
  } else {
    await db
      .prepare(
        `INSERT INTO dmx_line_broadcast_queue
           (id, noi_dung, pham_vi, target_usernames, nguoi_gui, trang_thai, so_da_gui, so_that_bai, ket_qua_json, ngay_tao, ngay_gui)
         VALUES (?, ?, ?, ?, ?, 'sent', ?, ?, ?, ?, ?)`
      )
      .bind(broadcastId, text, String(phamVi || "all_linked"), targetStr, String(nguoiGui || DMX_ROOT_ADMIN), sent.length, failed.length, ketQuaJson, isoNow, isoNow)
      .run();
  }
  return { id: broadcastId, total: recipients.length, sent, failed, ngayGui: isoNow };
}

async function processPendingLineBroadcasts(env) {
  if (!env?.LINE_CHANNEL_ACCESS_TOKEN) return null;
  const db = getDb(env);
  await ensureLineBroadcastQueueTable(db);
  const pending = await db
    .prepare("SELECT id, noi_dung, pham_vi, target_usernames, nguoi_gui FROM dmx_line_broadcast_queue WHERE trang_thai = 'pending' ORDER BY ngay_tao ASC LIMIT 1")
    .first();
  if (!pending?.id) return null;

  const claim = await db
    .prepare("UPDATE dmx_line_broadcast_queue SET trang_thai = 'processing' WHERE id = ? AND trang_thai = 'pending'")
    .bind(String(pending.id))
    .run();
  if (!claim?.meta?.changes) return null;

  try {
    return await dispatchAdminLineBroadcast(env, {
      id: String(pending.id),
      noiDung: String(pending.noi_dung || ""),
      phamVi: String(pending.pham_vi || "all_linked"),
      targetUsernames: String(pending.target_usernames || ""),
      nguoiGui: String(pending.nguoi_gui || DMX_ROOT_ADMIN),
      updateExistingRow: true,
    });
  } catch (err) {
    await db
      .prepare("UPDATE dmx_line_broadcast_queue SET trang_thai = 'failed', ket_qua_json = ?, ngay_gui = ? WHERE id = ?")
      .bind(JSON.stringify({ error: String(err?.message || err) }), new Date().toISOString(), String(pending.id))
      .run()
      .catch(() => {});
    return null;
  }
}

async function ensureLineBindPairColumns(db) {
  if (!db || lineBindPairColsReadyDbs.has(db)) return;
  for (const sql of [
    "ALTER TABLE dmx_line_ma_gan_nhom ADD COLUMN da_gan_oa INTEGER NOT NULL DEFAULT 0",
    "ALTER TABLE dmx_line_ma_gan_nhom ADD COLUMN da_gan_vps INTEGER NOT NULL DEFAULT 0",
    "ALTER TABLE dmx_line_nhom ADD COLUMN pair_hash TEXT NOT NULL DEFAULT ''",
  ]) {
    try {
      await db.prepare(sql).run();
    } catch {}
  }
  lineBindPairColsReadyDbs.add(db);
}

async function loadVpsSchedulesAndReminders(db) {
  await ensureLineBindPairColumns(db);
  const [schedRes, remRes, grpRes, storeRes] = await Promise.all([
    db
      .prepare(
        `SELECT l.id, l.line_group_id, l.nguoi_dung_id, l.sieu_thi_id, l.gio, l.cac_thu, l.cac_noi_dung,
                l.kieu_gui, l.lan_gui_cuoi, n.dang_hoat_dong AS nhom_hoat_dong, n.ten_nhom
         FROM dmx_line_lich_gui l
         INNER JOIN dmx_line_nhom n
           ON n.line_group_id = l.line_group_id AND n.nguoi_dung_id = l.nguoi_dung_id
         INNER JOIN dmx_users u
           ON u.id = l.nguoi_dung_id
         WHERE l.dang_hoat_dong = 1
           AND n.dang_hoat_dong = 1
           AND u.is_active = 1
           AND (u.cho_dung_bot = 1 OR u.username = ?)`
      )
      .bind(DMX_ROOT_ADMIN)
      .all(),
    db
      .prepare(
        `SELECT DISTINCT c.line_group_id, c.bat_nhac_phan_hoi, c.so_phut_cho
         FROM dmx_line_cau_hinh_nhac c
         INNER JOIN dmx_line_nhom n
           ON n.line_group_id = c.line_group_id AND n.dang_hoat_dong = 1
         INNER JOIN dmx_users u
           ON u.id = n.nguoi_dung_id
         WHERE c.bat_nhac_phan_hoi = 1
           AND u.is_active = 1
           AND (u.cho_dung_bot = 1 OR u.username = ?)`
      )
      .bind(DMX_ROOT_ADMIN)
      .all(),
    db
      .prepare(
        `SELECT n.line_group_id, n.nguoi_dung_id, n.ten_nhom, COALESCE(n.pair_hash, '') AS pair_hash,
                COALESCE(
                  (SELECT l.sieu_thi_id
                   FROM dmx_line_lich_gui l
                   WHERE l.line_group_id = n.line_group_id
                     AND l.nguoi_dung_id = n.nguoi_dung_id
                     AND l.dang_hoat_dong = 1
                   ORDER BY l.ngay_cap_nhat DESC LIMIT 1),
                  (SELECT h.sieu_thi_dang_chon
                   FROM dmx_ho_so h
                   WHERE h.nguoi_dung_id = n.nguoi_dung_id
                     AND EXISTS (
                       SELECT 1 FROM dmx_sieu_thi s
                       WHERE s.id = h.sieu_thi_dang_chon AND s.nguoi_dung_id = n.nguoi_dung_id
                     )
                   LIMIT 1),
                  (SELECT s.id
                   FROM dmx_sieu_thi s
                   WHERE s.nguoi_dung_id = n.nguoi_dung_id
                   ORDER BY s.ngay_tao ASC LIMIT 1)
                ) AS sieu_thi_id
         FROM dmx_line_nhom n
         INNER JOIN dmx_users u
           ON u.id = n.nguoi_dung_id
         WHERE n.dang_hoat_dong = 1
           AND u.is_active = 1
           AND (u.cho_dung_bot = 1 OR u.username = ?)`
      )
      .bind(DMX_ROOT_ADMIN)
      .all(),
    db
      .prepare(
        `SELECT s.id AS sieu_thi_id, s.nguoi_dung_id, s.ma_sieu_thi, s.ten_sieu_thi
         FROM dmx_sieu_thi s
         INNER JOIN dmx_users u ON u.id = s.nguoi_dung_id
         WHERE u.is_active = 1
           AND (u.cho_dung_bot = 1 OR u.username = ?)
         ORDER BY s.ngay_cap_nhat DESC
         LIMIT 100`
      )
      .bind(DMX_ROOT_ADMIN)
      .all(),
  ]);
  const schedules = (schedRes?.results || []).map(r => ({
    id: r.id,
    line_group_id: r.line_group_id,
    nguoi_dung_id: r.nguoi_dung_id,
    sieu_thi_id: r.sieu_thi_id,
    gio: r.gio,
    cac_thu: safeJsonParse(r.cac_thu, []),
    cac_noi_dung: safeJsonParse(r.cac_noi_dung, []),
    kieu_gui: r.kieu_gui,
    lan_gui_cuoi: r.lan_gui_cuoi || null,
    dmx_line_nhom: { dang_hoat_dong: Number(r.nhom_hoat_dong) === 1, ten_nhom: r.ten_nhom || "Nhóm LINE" },
  }));
  const reminders = (remRes?.results || []).map(r => ({
    line_group_id: r.line_group_id,
    bat_nhac_phan_hoi: Number(r.bat_nhac_phan_hoi) === 1,
    so_phut_cho: Number(r.so_phut_cho || 30),
  }));
  const rawGroupRows = (grpRes?.results || []).filter(r => r.line_group_id && r.nguoi_dung_id && r.sieu_thi_id);
  const oaPairsByOwner = new Map();
  const oaNamesByOwner = new Map();
  for (const r of rawGroupRows) {
    if (!isVpsLineGroupId(r.line_group_id)) {
      const uid = String(r.nguoi_dung_id);
      const ph = String(r.pair_hash || "").trim();
      if (ph) {
        if (!oaPairsByOwner.has(uid)) oaPairsByOwner.set(uid, new Set());
        oaPairsByOwner.get(uid).add(ph);
      }
      const normName = normalizePairGroupName(r.ten_nhom || "");
      if (normName) {
        if (!oaNamesByOwner.has(uid)) oaNamesByOwner.set(uid, new Set());
        oaNamesByOwner.get(uid).add(normName);
      }
    }
  }
  const groups = rawGroupRows.map(r => {
    const uid = String(r.nguoi_dung_id);
    const ph = String(r.pair_hash || "").trim();
    const normName = normalizePairGroupName(r.ten_nhom || "");
    const oaLinked = isVpsLineGroupId(r.line_group_id)
      ? Boolean((ph && oaPairsByOwner.get(uid)?.has(ph)) || (normName && oaNamesByOwner.get(uid)?.has(normName)))
      : true;
    return {
      line_group_id: r.line_group_id,
      nguoi_dung_id: r.nguoi_dung_id,
      sieu_thi_id: r.sieu_thi_id,
      ten_nhom: r.ten_nhom || "Nhóm LINE",
      oa_linked: oaLinked,
    };
  });
  const stores = (storeRes?.results || [])
    .filter(r => r.sieu_thi_id && r.nguoi_dung_id)
    .map(r => ({
      sieu_thi_id: String(r.sieu_thi_id),
      nguoi_dung_id: String(r.nguoi_dung_id),
      ma_sieu_thi: String(r.ma_sieu_thi || ""),
      ten_sieu_thi: String(r.ten_sieu_thi || ""),
    }));
  return { schedules, reminders, groups, stores };
}

function safeJsonParse(raw, fallback) {
  if (raw === null || raw === undefined) return fallback;
  if (typeof raw === "object") return raw;
  try {
    const parsed = JSON.parse(String(raw));
    return parsed ?? fallback;
  } catch {
    return fallback;
  }
}

function getClientIp(request) {
  const cfIp = (request.headers.get("CF-Connecting-IP") || "").trim();
  if (cfIp) return cfIp.slice(0, 64);
  const xff = (request.headers.get("X-Forwarded-For") || "").split(",")[0].trim();
  return (xff || "unknown").slice(0, 64);
}

async function checkLoginRateLimit(env, ip, username) {
  const db = getDb(env);
  const key = `${ip}|${String(username || "").trim().toLowerCase().slice(0, 48)}`;
  const now = Date.now();
  const row = await db
    .prepare("SELECT fail_count, window_start, locked_until FROM dmx_login_attempts WHERE key = ?")
    .bind(key)
    .first();
  if (!row) return { blocked: false, key };
  if (Number(row.locked_until || 0) > now) {
    const retryAfterSec = Math.max(1, Math.ceil((Number(row.locked_until) - now) / 1000));
    return { blocked: true, retryAfterSec, key };
  }
  return { blocked: false, key };
}

async function recordLoginFailure(env, key) {
  const db = getDb(env);
  const now = Date.now();
  const row = await db
    .prepare("SELECT fail_count, window_start FROM dmx_login_attempts WHERE key = ?")
    .bind(key)
    .first();
  let failCount = 1;
  let windowStart = now;
  if (row && now - Number(row.window_start || 0) <= RATE_LIMIT_WINDOW_MS) {
    failCount = Number(row.fail_count || 0) + 1;
    windowStart = Number(row.window_start);
  }
  const lockedUntil = failCount >= RATE_LIMIT_MAX_FAILS ? now + RATE_LIMIT_WINDOW_MS : 0;
  await db
    .prepare(
      `INSERT INTO dmx_login_attempts (key, fail_count, window_start, locked_until)
       VALUES (?, ?, ?, ?)
       ON CONFLICT(key) DO UPDATE SET
         fail_count = excluded.fail_count,
         window_start = excluded.window_start,
         locked_until = excluded.locked_until`
    )
    .bind(key, failCount, windowStart, lockedUntil)
    .run();
}

async function clearLoginFailures(env, key) {
  await getDb(env).prepare("DELETE FROM dmx_login_attempts WHERE key = ?").bind(key).run().catch(() => {});
}

async function ensureBootstrapRootAdmin(env) {
  const db = getDb(env);
  const rootName = normalizeDmxUsername(env.DMX_ROOT_ADMIN || DMX_ROOT_ADMIN) || DMX_ROOT_ADMIN;
  const existing = await db.prepare("SELECT id FROM dmx_users WHERE username = ? LIMIT 1").bind(rootName).first();
  if (existing?.id) return;
  const initPass = String(env.DMX_ADMIN_INIT_PASS || "").trim();
  if (initPass.length < 6) return;
  const userId = crypto.randomUUID();
  const storeId = crypto.randomUUID();
  const nowIso = new Date().toISOString();
  const salt = generateSaltHex(16);
  const passwordHash = await hashPassword(initPass, salt);
  await db.batch([
    db
      .prepare(
        `INSERT OR IGNORE INTO dmx_users (id, username, email, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version, created_at, last_sign_in_at)
         VALUES (?, ?, ?, ?, ?, 1, 1, 1, 1, 1, 1, 1, 1, ?, '')`
      )
      .bind(userId, rootName, `${rootName}${DMX_EMAIL_SUFFIX}`, passwordHash, salt, nowIso),
    db
      .prepare(
        `INSERT OR IGNORE INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
         VALUES (?, ?, 'MAC_DINH', 'Siêu thị mặc định', '{}', ?, ?)`
      )
      .bind(storeId, userId, nowIso, nowIso),
    db
      .prepare(
        `INSERT OR IGNORE INTO dmx_ho_so (nguoi_dung_id, ten_dang_nhap, cai_dat, sieu_thi_dang_chon, ngay_tao, ngay_cap_nhat)
         VALUES (?, ?, '{}', ?, ?, ?)`
      )
      .bind(userId, rootName, storeId, nowIso, nowIso),
    prepareBumpSyncMetaStmt(db, { data: true, isoNow: nowIso }),
  ]);
  await syncWebOwnerAccount(env, {
    username: rootName,
    passwordHash,
    salt,
    isActive: true,
    syncPassword: true,
  }).catch(() => {});
}

async function verifyDmxJwtUser(env, accessToken) {
  if (!accessToken) return null;
  let secret;
  try {
    secret = getJwtSecret(env);
  } catch {
    return null;
  }
  const payload = await verifyJwt(accessToken, secret);
  if (!payload || payload.typ !== "access" || !payload.sub) return null;
  const db = getDb(env);
  const row = await db
    .prepare("SELECT id, username, email, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version, created_at, last_sign_in_at FROM dmx_users WHERE id = ?")
    .bind(String(payload.sub))
    .first();
  if (!row || Number(row.is_active) !== 1) return null;
  if (Number(payload.tv ?? 1) !== Number(row.token_version ?? 1)) return null;
  const username = String(row.username || "").trim().toLowerCase();
  return {
    id: String(row.id),
    username,
    email: String(row.email || `${username}${DMX_EMAIL_SUFFIX}`),
    laAdmin: username === DMX_ROOT_ADMIN || Number(row.la_admin) === 1,
    choDungBot: isUserBotAllowed(row),
    choXemThiDuaTinh: isUserThiDuaTinhAllowed(row),
    choXemDonHangXa: isUserDonHangXaAllowed(row),
    choChotTuyenToRoi: isUserChotTuyenAllowed(row),
    choDungWeb: isUserWebAllowed(row),
    createdAt: String(row.created_at || ""),
    lastSignInAt: String(row.last_sign_in_at || ""),
  };
}

function randomSixDigits() {
  const arr = new Uint32Array(1);
  crypto.getRandomValues(arr);
  return String(arr[0] % 1_000_000).padStart(6, "0");
}

function layGioVietNam() {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
    weekday: "short",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(new Date());
  const get = type => parts.find(p => p.type === type)?.value || "";
  const thuMap = { Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6, Sun: 7 };
  const gio = `${get("hour")}:${get("minute")}`;
  return { thu: thuMap[get("weekday")] || 1, gio, ngay: `${get("year")}-${get("month")}-${get("day")}` };
}

function normalizeDmxUsername(raw) {
  return String(raw || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "d")
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9._-]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

function formatIsoDateVN(raw) {
  if (!raw || typeof raw !== "string") return "--";
  const s = raw.trim();
  if (!s) return "--";
  if (s.includes("T")) {
    const ms = Date.parse(s);
    if (Number.isFinite(ms)) {
      const parts = new Intl.DateTimeFormat("en-CA", {
        timeZone: "Asia/Ho_Chi_Minh",
        year: "numeric",
        month: "2-digit",
        day: "2-digit",
      }).formatToParts(new Date(ms));
      const get = type => parts.find(p => p.type === type)?.value || "";
      const d = get("day");
      const mo = get("month");
      const y = get("year");
      if (d && mo && y) return `${d}/${mo}/${y}`;
    }
  }
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(s);
  return m ? `${m[3]}/${m[2]}/${m[1]}` : s.slice(0, 10);
}

async function layThongKePhatSinhDuLieuTheoUser(db) {
  const [ngayRes, sieuThiRes, fbRes, draftRes] = await Promise.all([
    db
      .prepare("SELECT nguoi_dung_id, MAX(ngay_cap_nhat) AS last_ts, COUNT(*) AS day_cnt FROM dmx_du_lieu_ngay GROUP BY nguoi_dung_id")
      .all()
      .catch(() => ({ results: [] })),
    db
      .prepare("SELECT nguoi_dung_id, MAX(ngay_cap_nhat) AS last_ts FROM dmx_sieu_thi WHERE ngay_cap_nhat > ngay_tao AND cai_dat <> '{}' GROUP BY nguoi_dung_id")
      .all()
      .catch(() => ({ results: [] })),
    db
      .prepare("SELECT nguoi_dung_id, MAX(ngay_cap_nhat) AS last_ts FROM dmx_fb_messenger_pages GROUP BY nguoi_dung_id")
      .all()
      .catch(() => ({ results: [] })),
    db
      .prepare("SELECT nguoi_gui_id AS nguoi_dung_id, MAX(ngay_cap_nhat) AS last_ts FROM dmx_flyer_drafts GROUP BY nguoi_gui_id")
      .all()
      .catch(() => ({ results: [] })),
  ]);

  const map = new Map();
  const capNhat = (uidRaw, tsRaw, dayCnt = null) => {
    const uid = String(uidRaw || "").trim();
    if (!uid) return;
    let cur = map.get(uid);
    if (!cur) {
      cur = { lastTs: "", lastMs: -1, dayCount: 0 };
      map.set(uid, cur);
    }
    if (dayCnt !== null) {
      cur.dayCount = Math.max(cur.dayCount, Number(dayCnt) || 0);
    }
    const ts = String(tsRaw || "").trim();
    if (!ts) return;
    const ms = Date.parse(ts);
    if (Number.isFinite(ms)) {
      if (ms > cur.lastMs) {
        cur.lastMs = ms;
        cur.lastTs = ts;
      }
    } else if (!cur.lastTs || ts > cur.lastTs) {
      cur.lastTs = ts;
    }
  };

  for (const r of ngayRes?.results || []) {
    capNhat(r.nguoi_dung_id, r.last_ts, r.day_cnt);
  }
  for (const r of sieuThiRes?.results || []) {
    capNhat(r.nguoi_dung_id, r.last_ts);
  }
  for (const r of fbRes?.results || []) {
    capNhat(r.nguoi_dung_id, r.last_ts);
  }
  for (const r of draftRes?.results || []) {
    capNhat(r.nguoi_dung_id, r.last_ts);
  }
  return map;
}

// ==========================================
// ENTRYPOINT: WORKER FETCH & SCHEDULED
// ==========================================

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);

    if (request.method === "GET" && url.pathname === "/health") {
      return jsonResponse({
        ok: true,
        service: "dmx-line-bot",
        mode: "cloudflare-d1-r2",
        oaRole: "commands-only",
        lineConfigured: Boolean(env.LINE_CHANNEL_SECRET && env.LINE_CHANNEL_ACCESS_TOKEN),
        fbMessengerConfigured: Boolean(env.DB),
        fbGlobalAppSecretConfigured: Boolean(String(env.FB_APP_SECRET || "").trim()),
        d1Configured: Boolean(env.DB),
        r2Configured: Boolean(env.R2_IMAGES),
        authConfigured: Boolean(String(env.JWT_SECRET || "").trim().length >= 16),
      });
    }

    if (request.method === "GET" && url.pathname === "/") {
      return new Response("DMX LINE Bot OA, Messenger AI & API (100% Cloudflare D1 + R2) is running", { status: 200 });
    }

    if (request.method === "GET" && url.pathname === "/fb/privacy") {
      return renderFacebookLegalHtml("privacy");
    }

    if (request.method === "GET" && url.pathname === "/fb/terms") {
      return renderFacebookLegalHtml("terms");
    }

    if (url.pathname === "/fb/webhook") {
      return handleFacebookWebhook(request, env, ctx);
    }

    if ((request.method === "GET" || request.method === "HEAD") && url.pathname.startsWith("/r2/img/")) {
      return handleR2ImageGet(request, env, url);
    }

    if (request.method === "POST" && url.pathname === "/r2/upload") {
      return handleR2ImageUpload(request, env, url);
    }

    if (url.pathname.startsWith("/api/vps/")) {
      return handleVpsApi(request, env, url);
    }

    if (url.pathname.startsWith("/api/dmx/web-hub/")) {
      return handleWebHubBridgeApi(request, env, url);
    }

    if (request.method === "POST" && url.pathname === "/api/dmx/app-release/upload") {
      return handleAppReleaseUpload(request, env, url);
    }

    if ((request.method === "GET" || request.method === "HEAD") && url.pathname === "/api/dmx/app-release/download") {
      return handleAppReleaseDownload(request, env, url);
    }

    if (url.pathname.startsWith("/api/dmx/")) {
      return handleDmxApi(request, env, url, ctx);
    }

    if (request.method !== "POST" || url.pathname !== "/webhook") {
      return new Response("Not found", { status: 404 });
    }

    if (!env.LINE_CHANNEL_SECRET || !env.LINE_CHANNEL_ACCESS_TOKEN) {
      return new Response("LINE secrets are not configured", { status: 503 });
    }

    const rawBody = await request.text();
    const signature = request.headers.get("x-line-signature") || "";
    const valid = await verifyLineSignature(rawBody, signature, env.LINE_CHANNEL_SECRET);
    if (!valid) return new Response("Invalid signature", { status: 401 });

    let payload;
    try {
      payload = JSON.parse(rawBody);
    } catch {
      return new Response("Invalid JSON", { status: 400 });
    }

    ctx.waitUntil(Promise.all((payload.events || []).map(event => handleLineEvent(event, env))));
    return new Response("OK", { status: 200 });
  },

  async scheduled(controller, env, ctx) {
    const cronExpr = String(controller?.cron || "").trim();
    if (cronExpr === "30 0 * * *") {
      // Đẩy yêu cầu tổng hợp Bản tin Sáng 07:30 sang hàng đợi VPS (VPS xử lý mượt, không bị timeout Worker rồi bắn Push về máy người dùng)
      ctx.waitUntil(
        enqueueAiReportJob(env, {
          loai: "morning_briefing",
          force: true,
          notifyPush: true,
        })
      );
      return;
    }
    if (cronExpr === "30 1 * * *") {
      // 08:30 sáng giờ VN: tổng kết danh sách nhân viên đã/chưa tra SK ngày hôm qua gửi về toàn bộ tài khoản đã liên kết Bot OA
      ctx.waitUntil(dispatchDailyYesterdaySkLookupDigestOA(env));
      return;
    }
    // Bot OA chỉ trả lời lệnh tương tác; gửi ảnh theo lịch, văn bản theo lịch và nhắc @tag chưa trả lời do Bot VPS đảm nhiệm.
    ctx.waitUntil(donDuLieuTamHetHan(env));
  },
};

const aiReportJobsTableReadyDbs = new WeakSet();

async function ensureAiReportJobsTable(db) {
  if (!db || aiReportJobsTableReadyDbs.has(db)) return;
  await db.batch([
    db.prepare(
      `CREATE TABLE IF NOT EXISTS dmx_ai_report_jobs (
        id TEXT PRIMARY KEY,
        loai TEXT NOT NULL DEFAULT 'secretary',
        nguoi_dung_id TEXT NOT NULL DEFAULT '',
        requester_user_id TEXT NOT NULL DEFAULT '',
        source_client TEXT NOT NULL DEFAULT '',
        sieu_thi_id TEXT NOT NULL DEFAULT '',
        ten_sieu_thi TEXT NOT NULL DEFAULT '',
        ngay TEXT NOT NULL DEFAULT '',
        fingerprint TEXT NOT NULL DEFAULT '',
        payload_json TEXT NOT NULL DEFAULT '{}',
        api_keys_json TEXT NOT NULL DEFAULT '[]',
        preferred_model TEXT NOT NULL DEFAULT 'auto',
        status TEXT NOT NULL DEFAULT 'pending',
        tieu_de TEXT NOT NULL DEFAULT '',
        noi_dung TEXT NOT NULL DEFAULT '',
        tom_tat TEXT NOT NULL DEFAULT '',
        nguon TEXT NOT NULL DEFAULT '',
        so_tin INTEGER NOT NULL DEFAULT 0,
        loi TEXT NOT NULL DEFAULT '',
        da_xem INTEGER NOT NULL DEFAULT 0,
        notify_push INTEGER NOT NULL DEFAULT 1,
        ngay_tao TEXT NOT NULL DEFAULT '',
        ngay_cap_nhat TEXT NOT NULL DEFAULT ''
      )`
    ),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_ai_jobs_status ON dmx_ai_report_jobs(status, ngay_tao ASC)"),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_ai_jobs_store ON dmx_ai_report_jobs(nguoi_dung_id, sieu_thi_id, ngay, loai, ngay_cap_nhat DESC)"),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_ai_jobs_unread ON dmx_ai_report_jobs(nguoi_dung_id, da_xem, status, ngay_cap_nhat DESC)"),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_ai_jobs_unread_lookup ON dmx_ai_report_jobs(da_xem, loai, status, ngay_cap_nhat DESC)"),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_line_lich_gui_group_lookup ON dmx_line_lich_gui(line_group_id, nguoi_dung_id, dang_hoat_dong, ngay_cap_nhat DESC)"),
  ]);
  for (const colSql of [
    "ALTER TABLE dmx_ai_report_jobs ADD COLUMN requester_user_id TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE dmx_ai_report_jobs ADD COLUMN source_client TEXT NOT NULL DEFAULT ''",
  ]) {
    try {
      await db.prepare(colSql).run();
    } catch {}
  }
  aiReportJobsTableReadyDbs.add(db);
}

async function layDanhSachTaiKhoanDangDungApp(db) {
  if (!db) return [];
  try {
    const cutoffIso = new Date(Date.now() - 45 * 24 * 3600 * 1000).toISOString();
    const { results } = await db
      .prepare("SELECT username FROM dmx_users WHERE is_active = 1 AND COALESCE(last_sign_in_at, '') >= ?")
      .bind(cutoffIso)
      .all();
    return Array.from(
      new Set(
        (results || [])
          .map((r) => normalizeDmxUsername(r?.username || ""))
          .filter(Boolean)
      )
    );
  } catch {
    return [];
  }
}

function serializeAiReportJobPublic(row) {
  if (!row || !row.id) return null;
  return {
    id: String(row.id),
    loai: String(row.loai || "secretary"),
    nguoi_dung_id: String(row.nguoi_dung_id || ""),
    sieu_thi_id: String(row.sieu_thi_id || ""),
    ten_sieu_thi: String(row.ten_sieu_thi || ""),
    ngay: String(row.ngay || ""),
    fingerprint: String(row.fingerprint || ""),
    status: String(row.status || "pending"),
    tieu_de: String(row.tieu_de || ""),
    noi_dung: String(row.noi_dung || ""),
    tom_tat: String(row.tom_tat || ""),
    nguon: String(row.nguon || ""),
    so_tin: Number(row.so_tin || 0),
    loi: String(row.loi || ""),
    da_xem: Number(row.da_xem || 0),
    ngay_tao: String(row.ngay_tao || ""),
    ngay_cap_nhat: String(row.ngay_cap_nhat || ""),
  };
}

async function collectOwnerGeminiKeysForAi(db, env, ownerUserId, sieuThiId, extraKeys = []) {
  const keys = [];
  const add = (k) => {
    const clean = String(k || "").trim();
    if (clean.length >= 20 && !keys.includes(clean)) keys.push(clean);
  };
  for (const k of Array.isArray(extraKeys) ? extraKeys : []) add(k);
  if (db && ownerUserId) {
    try {
      const { results } = await db
        .prepare(
          `SELECT id, cai_dat FROM dmx_sieu_thi
           WHERE nguoi_dung_id = ?
           ORDER BY CASE WHEN id = ? THEN 0 ELSE 1 END ASC, ngay_cap_nhat DESC
           LIMIT 6`
        )
        .bind(String(ownerUserId), String(sieuThiId || ""))
        .all();
      for (const r of results || []) {
        const cd = safeJsonParse(r?.cai_dat, {}) || {};
        add(cd.geminiApiKey);
        add(cd.geminiApiKey2);
        add(cd.geminiApiKey3);
      }
    } catch {}
  }
  add(env?.GEMINI_API_KEY);
  return keys.slice(0, 6);
}

async function enqueueAiReportJob(env, params = {}) {
  const db = env?.DB ? getDb(env) : null;
  if (!db) return { job: null, cached: false };
  await ensureAiReportJobsTable(db);

  const loai = params.loai === "morning_briefing" ? "morning_briefing" : "secretary";
  const vnNow = layGioVietNam();
  const ngay = /^\d{4}-\d{2}-\d{2}$/.test(String(params.ngay || "").trim())
    ? String(params.ngay).trim()
    : vnNow.ngay;
  const ownerUserId = loai === "morning_briefing" ? "" : String(params.nguoiDungId || "").trim();
  const requesterUserId = String(params.requesterUserId || ownerUserId || "").trim();
  const sourceClient = String(params.sourceClient || "").trim();
  const sieuThiId = loai === "morning_briefing" ? "" : String(params.sieuThiId || "").trim();
  const fingerprint = String(params.fingerprint || "").trim().slice(0, 200);
  const force = Boolean(params.force);
  const notifyPush = sourceClient === "ios_app" ? false : params.notifyPush !== false;
  const nowIso = new Date().toISOString();
  const activeCutoffIso = new Date(Date.now() - 3 * 60 * 1000).toISOString();

  // 1. Tránh tạo trùng nếu đang có job pending/processing (< 3 phút) cho cùng mục tiêu
  const activeExisting = await db
    .prepare(
      `SELECT * FROM dmx_ai_report_jobs
       WHERE loai = ? AND nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ?
         AND status IN ('pending', 'processing') AND ngay_cap_nhat >= ?
       ORDER BY ngay_tao DESC LIMIT 1`
    )
    .bind(loai, ownerUserId, sieuThiId, ngay, activeCutoffIso)
    .first();
  if (activeExisting?.id) {
    return { job: serializeAiReportJobPublic(activeExisting), cached: false, alreadyRunning: true };
  }

  // 2. Chống spam chạy lại khi tự động (!force): nếu đã có báo cáo mới hơn dữ liệu ngày hoặc vừa tạo trong 30 phút -> trả ngay bản đã xong!
  const mapLocationForMorning =
    loai === "morning_briefing" ? await resolveAreaMapLocationForWeather(db, params.tenantId) : null;

  if (!force) {
    if (loai === "morning_briefing") {
      await ensureMorningBriefingTable(db);
      const existingRaw = await db
        .prepare("SELECT ngay, tieu_de, noi_dung, tom_tat, nguon, so_tin, tao_luc, ngay_cap_nhat FROM dmx_ban_tin_sang WHERE ngay = ? LIMIT 1")
        .bind(ngay)
        .first();
      if (existingRaw?.noi_dung) {
        const existingBT = await applyAreaMapWeatherToBriefingRow(existingRaw, mapLocationForMorning);
        return {
          job: {
            id: `morning-${ngay}`,
            loai: "morning_briefing",
            nguoi_dung_id: "",
            sieu_thi_id: "",
            ten_sieu_thi: "",
            ngay,
            fingerprint: "",
            status: "done",
            tieu_de: existingBT.tieu_de,
            noi_dung: existingBT.noi_dung,
            tom_tat: existingBT.tom_tat,
            nguon: existingBT.nguon,
            so_tin: Number(existingBT.so_tin || 0),
            loi: "",
            da_xem: 1,
            ngay_tao: existingBT.tao_luc,
            ngay_cap_nhat: existingBT.ngay_cap_nhat,
          },
          cached: true,
        };
      }
    } else {
      const latestDone = await db
        .prepare(
          `SELECT * FROM dmx_ai_report_jobs
           WHERE loai = 'secretary' AND nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ?
             AND status = 'done' AND noi_dung <> ''
           ORDER BY ngay_cap_nhat DESC LIMIT 1`
        )
        .bind(ownerUserId, sieuThiId, ngay)
        .first();
      if (latestDone?.id) {
        const recentCutoff = new Date(Date.now() - 30 * 60 * 1000).toISOString();
        let dataUpdatedAt = "";
        try {
          const dayMeta = await db
            .prepare("SELECT ngay_cap_nhat FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ? LIMIT 1")
            .bind(ownerUserId, sieuThiId, ngay)
            .first();
          dataUpdatedAt = String(dayMeta?.ngay_cap_nhat || "");
        } catch {}
        const sameFp = Boolean(fingerprint && latestDone.fingerprint === fingerprint);
        const stillFreshVsData = !dataUpdatedAt || String(latestDone.ngay_cap_nhat || "") >= dataUpdatedAt;
        const createdRecently = String(latestDone.ngay_cap_nhat || "") >= recentCutoff;
        if (sameFp || stillFreshVsData || createdRecently) {
          return { job: serializeAiReportJobPublic(latestDone), cached: true };
        }
      }
    }
  }

  let tenSieuThi = String(params.tenSieuThi || "").trim();
  let preferredModel = String(params.preferredModel || "auto").trim();
  let apiKeys = [];
  if (loai === "morning_briefing") {
    apiKeys = await collectSystemGeminiKeys(db, env);
  } else {
    apiKeys = await collectOwnerGeminiKeysForAi(db, env, ownerUserId, sieuThiId, params.extraApiKeys);
    if (sieuThiId && ownerUserId) {
      const stInfo = await db
        .prepare("SELECT ten_sieu_thi, cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
        .bind(sieuThiId, ownerUserId)
        .first()
        .catch(() => null);
      if (stInfo?.ten_sieu_thi && !tenSieuThi) tenSieuThi = String(stInfo.ten_sieu_thi);
      const cd = safeJsonParse(stInfo?.cai_dat, {}) || {};
      if ((!preferredModel || preferredModel === "auto") && cd.geminiModel) {
        preferredModel = String(cd.geminiModel).trim();
      }
    }
  }

  const payloadObj =
    loai === "morning_briefing"
      ? { map_location: mapLocationForMorning || { ...DEFAULT_WEATHER_LOCATION } }
      : params.summary && typeof params.summary === "object"
        ? { summary: params.summary }
        : {};
  const jobId = crypto.randomUUID();

  await db
    .prepare(
      `INSERT INTO dmx_ai_report_jobs
        (id, loai, nguoi_dung_id, requester_user_id, source_client, sieu_thi_id, ten_sieu_thi, ngay, fingerprint, payload_json, api_keys_json, preferred_model, status, tieu_de, noi_dung, tom_tat, nguon, so_tin, loi, da_xem, notify_push, ngay_tao, ngay_cap_nhat)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending', '', '', '', '', 0, '', 0, ?, ?, ?)`
    )
    .bind(
      jobId,
      loai,
      ownerUserId,
      requesterUserId,
      sourceClient,
      sieuThiId,
      tenSieuThi,
      ngay,
      fingerprint,
      JSON.stringify(payloadObj).slice(0, 48000),
      JSON.stringify(apiKeys),
      preferredModel || "auto",
      notifyPush ? 1 : 0,
      nowIso,
      nowIso
    )
    .run();

  return {
    job: {
      id: jobId,
      loai,
      nguoi_dung_id: ownerUserId,
      sieu_thi_id: sieuThiId,
      ten_sieu_thi: tenSieuThi,
      ngay,
      fingerprint,
      status: "pending",
      tieu_de: "",
      noi_dung: "",
      tom_tat: "",
      nguon: "",
      so_tin: 0,
      loi: "",
      da_xem: 0,
      ngay_tao: nowIso,
      ngay_cap_nhat: nowIso,
    },
    cached: false,
  };
}

async function guiThongBaoPushBaoCaoAI(env, payload = {}) {
  const secret = String(env?.DMX_SYNC_SECRET || "").trim();
  if (!secret || secret.length < 16) return { ok: false, skipped: true };
  const baseDmx275 = String(env?.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
  try {
    const res = await fetch(`${baseDmx275}/api/sync/morning-briefing-notify`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${secret}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });
    const data = await res.json().catch(() => ({}));
    return { ok: res.ok, status: res.status, ...data };
  } catch (err) {
    console.error("AI report push notify error", err);
    return { ok: false, error: err instanceof Error ? err.message : String(err) };
  }
}

const MORNING_BRIEFING_MODELS = [
  "gemini-3.6-flash",
  "gemini-3.5-flash-lite",
  "gemini-3.5-flash",
  "gemini-3.7-flash",
  "gemini-flash-latest",
];

const morningBriefingTableReadyDbs = new WeakSet();

async function ensureMorningBriefingTable(db) {
  if (!db || morningBriefingTableReadyDbs.has(db)) return;
  await db
    .prepare(
      `CREATE TABLE IF NOT EXISTS dmx_ban_tin_sang (
        ngay TEXT PRIMARY KEY,
        tieu_de TEXT NOT NULL DEFAULT '',
        noi_dung TEXT NOT NULL DEFAULT '',
        tom_tat TEXT NOT NULL DEFAULT '',
        nguon TEXT NOT NULL DEFAULT 'gemini',
        so_tin INTEGER NOT NULL DEFAULT 0,
        tao_luc TEXT NOT NULL DEFAULT '',
        ngay_cap_nhat TEXT NOT NULL DEFAULT ''
      )`
    )
    .run();
  morningBriefingTableReadyDbs.add(db);
}

const HTML_ENTITY_MAP = {
  amp: "&",
  lt: "<",
  gt: ">",
  quot: '"',
  apos: "'",
  nbsp: " ",
  ndash: "–",
  mdash: "—",
  lsquo: "‘",
  rsquo: "’",
  ldquo: "“",
  rdquo: "”",
  hellip: "…",
  agrave: "à", aacute: "á", acirc: "â", atilde: "ã",
  Agrave: "À", Aacute: "Á", Acirc: "Â", Atilde: "Ã",
  egrave: "è", eacute: "é", ecirc: "ê",
  Egrave: "È", Eacute: "É", Ecirc: "Ê",
  igrave: "ì", iacute: "í",
  Igrave: "Ì", Iacute: "Í",
  ograve: "ò", oacute: "ó", ocirc: "ô", otilde: "õ",
  Ograve: "Ò", Oacute: "Ó", Ocirc: "Ô", Otilde: "Õ",
  ugrave: "ù", uacute: "ú",
  Ugrave: "Ù", Uacute: "Ú",
  yacute: "ý", Yacute: "Ý",
};

function decodeHtmlBriefingText(raw) {
  const s = String(raw || "")
    .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1")
    .replace(/<[^>]+>/g, " ")
    .replace(/&#x([0-9a-f]+);/gi, (_, hex) => {
      const cp = parseInt(hex, 16);
      return Number.isFinite(cp) ? String.fromCodePoint(cp) : "";
    })
    .replace(/&#(\d+);/g, (_, dec) => {
      const cp = parseInt(dec, 10);
      return Number.isFinite(cp) ? String.fromCodePoint(cp) : "";
    })
    .replace(/&([a-zA-Z]+);/g, (full, name) => (Object.prototype.hasOwnProperty.call(HTML_ENTITY_MAP, name) ? HTML_ENTITY_MAP[name] : full));
  return s.replace(/\s+/g, " ").trim();
}

function parseRssFeedItems(xml, sourceLabel, maxItems = 8) {
  const items = [];
  const itemRe = /<item\b[^>]*>([\s\S]*?)<\/item>/gi;
  let m;
  const seen = new Set();
  while ((m = itemRe.exec(String(xml || ""))) !== null && items.length < maxItems) {
    const block = m[1] || "";
    const pick = (tag) => {
      const r = new RegExp(`<${tag}\\b[^>]*>([\\s\\S]*?)<\\/${tag}>`, "i").exec(block);
      return r ? decodeHtmlBriefingText(r[1]) : "";
    };
    const title = pick("title");
    if (!title) continue;
    const key = title.toLowerCase().slice(0, 80);
    if (seen.has(key)) continue;
    seen.add(key);
    const desc = pick("description").slice(0, 220);
    const pubDate = pick("pubDate");
    const traffic = pick("ht:approx_traffic");
    const newsTitle = pick("ht:news_item_title").slice(0, 180);
    items.push({
      title: title.slice(0, 180),
      desc,
      pubDate,
      source: sourceLabel,
      ...(traffic ? { traffic } : {}),
      ...(newsTitle ? { newsTitle } : {}),
    });
  }
  return items;
}

async function fetchSingleRss(url, sourceLabel, maxItems) {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 6500);
  try {
    const res = await fetch(url, {
      headers: {
        "User-Agent": "Mozilla/5.0 (compatible; DMXMorningBriefing/1.0)",
        Accept: "application/rss+xml, application/xml, text/xml;q=0.9, */*;q=0.8",
      },
      signal: ctrl.signal,
    });
    if (!res.ok) return [];
    const xml = await res.text();
    return parseRssFeedItems(xml, sourceLabel, maxItems);
  } catch {
    return [];
  } finally {
    clearTimeout(timer);
  }
}

const DEFAULT_WEATHER_LOCATION = {
  lat: 15.126256,
  lng: 108.80275,
  label: "Phường Cẩm Thành, Tỉnh Quảng Ngãi",
  province: "Quảng Ngãi",
  isDefault: true,
  nearbyCompetitors: [],
};

const WORKER_WEATHER_CACHE_TTL_MS = 2 * 3600 * 1000;
const workerGeoLabelCache = new Map();
const workerWeather7DayCache = new Map();

function haversineKmWorker(lat1, lng1, lat2, lng2) {
  const R = 6371;
  const toRad = (d) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
  return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function isGenericMapLabelWorker(raw) {
  const s = String(raw || "").trim();
  if (!s) return true;
  if (/^điểm\s*quét\b/i.test(s)) return true;
  if (/^-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?$/.test(s)) return true;
  return false;
}

function normalizeWeatherHeaderLabelWorker(raw) {
  return String(raw || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "d")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
}

function describeWmoWeatherCodeWorker(code) {
  const c = Number(code);
  if (c === 0) return { icon: "☀️", text: "Trời quang, nắng đẹp" };
  if (c === 1) return { icon: "🌤️", text: "Ít mây, hửng nắng" };
  if (c === 2) return { icon: "⛅", text: "Có mây, nắng gián đoạn" };
  if (c === 3) return { icon: "☁️", text: "Nhiều mây, âm u" };
  if (c === 45 || c === 48) return { icon: "🌫️", text: "Sương mù nhẹ" };
  if (c === 51 || c === 53 || c === 55) return { icon: "🌦️", text: "Mưa phùn nhẹ" };
  if (c === 56 || c === 57) return { icon: "🌦️", text: "Mưa phùn lạnh" };
  if (c === 61) return { icon: "🌧️", text: "Mưa nhỏ" };
  if (c === 63) return { icon: "🌧️", text: "Mưa vừa" };
  if (c === 65) return { icon: "🌧️", text: "Mưa to" };
  if (c === 66 || c === 67) return { icon: "🌧️", text: "Mưa lạnh" };
  if (c === 80) return { icon: "🌦️", text: "Mưa rào nhẹ" };
  if (c === 81) return { icon: "🌧️", text: "Mưa rào vừa" };
  if (c === 82) return { icon: "⛈️", text: "Mưa rào lớn" };
  if (c === 95) return { icon: "⛈️", text: "Mưa dông" };
  if (c === 96 || c === 99) return { icon: "⛈️", text: "Mưa dông mạnh, gió giật" };
  return { icon: "🌤️", text: "Thời tiết biến đổi" };
}

function formatDayOfWeekVNWorker(ymd) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(ymd || ""));
  if (!m) return String(ymd || "");
  const dt = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 5, 0, 0));
  const dow = ["CN", "T2", "T3", "T4", "T5", "T6", "T7"][dt.getUTCDay()] || "";
  return `${dow} ${m[3]}/${m[2]}`;
}

function extractValidCoord(obj) {
  if (!obj || typeof obj !== "object") return null;
  const lat = Number(obj.lat);
  const lng = Number(obj.lng);
  if (
    !Number.isFinite(lat) ||
    !Number.isFinite(lng) ||
    lat < -90 ||
    lat > 90 ||
    lng < -180 ||
    lng > 180 ||
    (Math.abs(lat) <= 0.01 && Math.abs(lng) <= 0.01)
  ) {
    return null;
  }
  return {
    lat,
    lng,
    label: String(obj.ten || obj.label || obj.dia_chi || "").trim().slice(0, 140),
  };
}

async function resolveAreaMapLocationForWeather(db, tenantId = "") {
  const cleanTenant = normalizeDmxUsername(tenantId || "");
  if (!db || !cleanTenant) {
    return { ...DEFAULT_WEATHER_LOCATION };
  }
  try {
    const row = await db
      .prepare("SELECT payload_json FROM map_workspace_state WHERE lower(tenant_id) = ? LIMIT 1")
      .bind(cleanTenant)
      .first();
    if (!row?.payload_json) {
      return { ...DEFAULT_WEATHER_LOCATION };
    }
    const ws = safeJsonParse(row.payload_json, null);
    if (!ws || typeof ws !== "object") {
      return { ...DEFAULT_WEATHER_LOCATION };
    }

    const savedStores = Array.isArray(ws.saved_stores) ? ws.saved_stores : [];
    const selectedIds = Array.isArray(ws.selected_store_ids) ? ws.selected_store_ids.map((x) => String(x || "").trim()) : [];
    let picked = null;
    if (selectedIds.length > 0) {
      const match = savedStores.find((s) => selectedIds.includes(String(s?.id || "").trim()));
      picked = extractValidCoord(match);
    }
    if (!picked && savedStores.length > 0) {
      for (const s of savedStores) {
        picked = extractValidCoord(s);
        if (picked) break;
      }
    }
    if (!picked) {
      picked = extractValidCoord(ws.center);
    }
    if (!picked) {
      return { ...DEFAULT_WEATHER_LOCATION };
    }

    const nearbyCompetitors = [];
    if (Array.isArray(ws.places)) {
      const seenComp = new Set();
      for (const p of ws.places) {
        if (String(p?.category || "").toLowerCase() !== "doi_thu") continue;
        const nm = String(p?.ten || "").trim();
        if (!nm) continue;
        const k = nm.toLowerCase();
        if (seenComp.has(k)) continue;
        seenComp.add(k);
        nearbyCompetitors.push(nm.slice(0, 80));
        if (nearbyCompetitors.length >= 8) break;
      }
    }

    const nearDefault = haversineKmWorker(picked.lat, picked.lng, DEFAULT_WEATHER_LOCATION.lat, DEFAULT_WEATHER_LOCATION.lng) <= 3.5;
    const isGeneric = isGenericMapLabelWorker(picked.label);
    const finalLabel = isGeneric && nearDefault ? DEFAULT_WEATHER_LOCATION.label : picked.label;

    return {
      lat: picked.lat,
      lng: picked.lng,
      label: finalLabel,
      province: "Quảng Ngãi",
      isDefault: isGeneric && nearDefault,
      tenantId: cleanTenant,
      nearbyCompetitors,
    };
  } catch {
    return { ...DEFAULT_WEATHER_LOCATION };
  }
}

async function resolveCleanLocationLabelWorker(lat, lng, rawLabel = "") {
  const cleanRaw = String(rawLabel || "").trim();
  if (cleanRaw && !isGenericMapLabelWorker(cleanRaw)) {
    return cleanRaw;
  }
  if (haversineKmWorker(lat, lng, DEFAULT_WEATHER_LOCATION.lat, DEFAULT_WEATHER_LOCATION.lng) <= 3.5) {
    return DEFAULT_WEATHER_LOCATION.label;
  }
  const cacheKey = `${Number(lat).toFixed(3)},${Number(lng).toFixed(3)}`;
  const cached = workerGeoLabelCache.get(cacheKey);
  if (cached && Date.now() - cached.ts < 24 * 3600 * 1000) {
    return cached.label;
  }
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 3500);
  try {
    const res = await fetch(
      `https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${encodeURIComponent(lat)}&lon=${encodeURIComponent(lng)}&accept-language=vi&zoom=14`,
      {
        headers: { "User-Agent": "DMXMorningBriefingWorker/1.0" },
        signal: ctrl.signal,
      }
    );
    if (res.ok) {
      const data = await res.json().catch(() => null);
      const addr = data?.address || {};
      const parts = [
        addr.suburb || addr.quarter || addr.village || addr.town || addr.city_district || "",
        addr.county || addr.city || addr.town || "",
        addr.state || "",
      ]
        .map((x) => String(x || "").trim())
        .filter(Boolean);
      const uniq = [];
      for (const p of parts) {
        if (!uniq.some((u) => u.toLowerCase() === p.toLowerCase())) uniq.push(p);
      }
      if (uniq.length > 0) {
        const label = uniq.join(", ");
        workerGeoLabelCache.set(cacheKey, { label, ts: Date.now() });
        return label;
      }
    }
  } catch {
    // giữ dự phòng bên dưới
  } finally {
    clearTimeout(timer);
  }
  return cleanRaw || `${Number(lat).toFixed(4)}, ${Number(lng).toFixed(4)}`;
}

async function fetchWeather7DaysWorker(mapLocation = null) {
  const coord = extractValidCoord(mapLocation);
  const lat = coord ? coord.lat : DEFAULT_WEATHER_LOCATION.lat;
  const lng = coord ? coord.lng : DEFAULT_WEATHER_LOCATION.lng;
  const isDefault = !coord || Boolean(mapLocation?.isDefault);
  const label = isDefault
    ? DEFAULT_WEATHER_LOCATION.label
    : await resolveCleanLocationLabelWorker(lat, lng, mapLocation?.label || mapLocation?.ten || "");

  const todayYmd = layGioVietNam().ngay;
  const cacheKey = `${lat.toFixed(3)},${lng.toFixed(3)}|${todayYmd}`;
  const cached = workerWeather7DayCache.get(cacheKey);
  if (cached && Date.now() - cached.ts < WORKER_WEATHER_CACHE_TTL_MS) {
    return { ...cached.data, label };
  }

  const url =
    `https://api.open-meteo.com/v1/forecast?latitude=${encodeURIComponent(lat.toFixed(5))}` +
    `&longitude=${encodeURIComponent(lng.toFixed(5))}` +
    `&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,wind_speed_10m_max` +
    `&timezone=Asia%2FHo_Chi_Minh&forecast_days=7`;

  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 5000);
  try {
    const res = await fetch(url, {
      headers: { "User-Agent": "DMXMorningBriefingWorker/1.0" },
      signal: ctrl.signal,
    });
    if (!res.ok) return { ok: false, lat, lng, label, isDefault, days: [], retailHint: "" };
    const data = await res.json().catch(() => null);
    const d = data?.daily || {};
    const times = Array.isArray(d.time) ? d.time : [];
    const days = times.slice(0, 7).map((ymd, i) => {
      const w = describeWmoWeatherCodeWorker(d.weather_code?.[i]);
      const tMin = Number(d.temperature_2m_min?.[i]);
      const tMax = Number(d.temperature_2m_max?.[i]);
      const rainProb = Number(d.precipitation_probability_max?.[i]);
      const rainMm = Number(d.precipitation_sum?.[i]);
      const windMax = Number(d.wind_speed_10m_max?.[i]);
      return {
        ymd: String(ymd),
        dayLabel: formatDayOfWeekVNWorker(ymd),
        icon: w.icon,
        desc: w.text,
        tMin: Number.isFinite(tMin) ? Math.round(tMin) : null,
        tMax: Number.isFinite(tMax) ? Math.round(tMax) : null,
        rainProb: Number.isFinite(rainProb) ? Math.round(rainProb) : 0,
        rainMm: Number.isFinite(rainMm) ? Number(rainMm.toFixed(1)) : 0,
        windMax: Number.isFinite(windMax) ? Math.round(windMax) : 0,
      };
    });

    const rainyDays = days.filter((x) => x.rainProb >= 60 || x.rainMm >= 3).length;
    const coldDays = days.filter((x) => x.tMin !== null && x.tMin <= 22).length;
    const hotDays = days.filter((x) => x.tMax !== null && x.tMax >= 33).length;
    let retailHint = "Thời tiết ôn hòa — đẩy đều nhóm hàng trọng tâm, gia dụng nhà bếp & điện thoại/TV.";
    if (rainyDays >= 3 && coldDays >= 2) {
      retailHint = `Mưa nhiều (${rainyDays}/7 ngày) & trời se lạnh -> Đẩy mạnh Máy sấy quần áo, Máy nước nóng, Máy hút ẩm, Máy rửa chén, Nồi lẩu điện & Đèn sưởi.`;
    } else if (rainyDays >= 3) {
      retailHint = `Mưa rào kéo dài (${rainyDays}/7 ngày) -> Ưu tiên tư vấn Máy sấy quần áo, Máy giặt sấy, Máy hút ẩm & chốt đơn giao lắp tận nhà tránh mưa.`;
    } else if (hotDays >= 3) {
      retailHint = `Nắng nóng cao điểm (${hotDays}/7 ngày >=33°C) -> Tập trung đẩy Máy lạnh, Quạt điều hòa, Tủ lạnh, Máy lọc nước & dịch vụ lắp nhanh trong ngày.`;
    } else if (coldDays >= 3) {
      retailHint = `Trời mát/se lạnh (${coldDays}/7 ngày <=22°C) -> Đẩy mạnh Máy nước nóng, Ấm siêu tốc, Nồi lẩu điện & Gia dụng nhà bếp.`;
    }

    const result = { ok: days.length > 0, lat, lng, label, isDefault, days, retailHint };
    if (result.ok) {
      workerWeather7DayCache.set(cacheKey, { data: result, ts: Date.now() });
    }
    return result;
  } catch {
    return { ok: false, lat, lng, label, isDefault, days: [], retailHint: "" };
  } finally {
    clearTimeout(timer);
  }
}

function formatWeather7DaysSectionWorker(weather) {
  const label = String(weather?.label || DEFAULT_WEATHER_LOCATION.label).trim();
  const days = Array.isArray(weather?.days) ? weather.days : [];
  if (!days.length) {
    return [
      `🌦️ 1. DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — ${label.toUpperCase()}`,
      `• Tạm thời chưa lấy được dữ liệu dự báo thời tiết cho ${label}.`,
    ].join("\n");
  }
  const lines = [
    `🌦️ 1. DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — ${label.toUpperCase()}`,
    ...days.map((d, idx) => {
      const tag = idx === 0 ? " (Hôm nay)" : idx === 1 ? " (Ngày mai)" : "";
      const temp = d.tMin !== null && d.tMax !== null ? `${d.tMin}–${d.tMax}°C` : "--°C";
      const rainPart =
        d.rainMm >= 0.2 || d.rainProb >= 30
          ? ` · Mưa ${d.rainProb}%${d.rainMm >= 0.2 ? ` (${d.rainMm}mm)` : ""}`
          : " · Ít khả năng mưa";
      return `• ${d.dayLabel}${tag}: ${d.icon} ${d.desc} · ${temp}${rainPart}`;
    }),
  ];
  if (weather?.retailHint) {
    lines.push(`• 💡 Gợi ý đẩy hàng theo thời tiết: ${weather.retailHint}`);
  }
  return lines.join("\n");
}

function replaceOrPrependWeatherBlock(noiDung, weatherBlock) {
  const text = String(noiDung || "").trim();
  if (!text || !weatherBlock) return text;
  const existingRe = /(^|\n)(?:\*\*|#{1,3}\s*)?🌦️\s*1\.\s*DỰ BÁO THỜI TIẾT[\s\S]*?(?=\n\s*(?:\*\*|#{1,3}\s*)?(?:⚔️|📱|🌍|🔥|🛡️)\s*\d+\.)/u;
  if (existingRe.test(text)) {
    return text.replace(existingRe, (_, prefix) => `${prefix}${weatherBlock}\n`);
  }
  const existingTailRe = /(^|\n)(?:\*\*|#{1,3}\s*)?🌦️\s*1\.\s*DỰ BÁO THỜI TIẾT[\s\S]*$/u;
  if (existingTailRe.test(text)) {
    return text.replace(existingTailRe, (_, prefix) => `${prefix}${weatherBlock}`);
  }
  // Bản tin 5 mục cũ chưa có mục thời tiết -> tăng số mục 1..5 thành 2..6 rồi chèn mục 1 Thời tiết ngay đầu
  let renumbered = text
    .replace(/🛡️\s*5\./gu, "🛡️ 6.")
    .replace(/🔥\s*4\./gu, "🔥 5.")
    .replace(/🌍\s*3\./gu, "🌍 4.")
    .replace(/📱\s*2\./gu, "📱 3.")
    .replace(/⚔️\s*1\./gu, "⚔️ 2.");
  const leadMatch = /^((?:📅|☀️)[^\n]+\n+)/u.exec(renumbered);
  if (leadMatch) {
    return `${leadMatch[1].trimEnd()}\n\n${weatherBlock}\n\n${renumbered.slice(leadMatch[0].length).trimStart()}`;
  }
  return `${weatherBlock}\n\n${renumbered}`;
}

async function applyAreaMapWeatherToBriefingRow(row, mapLoc) {
  if (!row?.noi_dung) return row;
  const loc = mapLoc || DEFAULT_WEATHER_LOCATION;
  const coord = extractValidCoord(loc);
  const lat = coord ? coord.lat : DEFAULT_WEATHER_LOCATION.lat;
  const lng = coord ? coord.lng : DEFAULT_WEATHER_LOCATION.lng;
  const isDefault = !coord || Boolean(loc?.isDefault);
  const targetLabel = isDefault
    ? DEFAULT_WEATHER_LOCATION.label
    : await resolveCleanLocationLabelWorker(lat, lng, loc?.label || loc?.ten || "");

  const hdrMatch = /🌦️\s*1\.\s*DỰ BÁO THỜI TIẾT 7 NGÀY TỚI\s*[—–-]\s*([^\n]+)/iu.exec(String(row.noi_dung));
  if (hdrMatch) {
    const existingNorm = normalizeWeatherHeaderLabelWorker(hdrMatch[1].replace(/\*\*/g, ""));
    const targetNorm = normalizeWeatherHeaderLabelWorker(targetLabel);
    if (existingNorm && targetNorm && existingNorm === targetNorm) {
      return { ...row, weather_location: targetLabel };
    }
  }

  const weather = await fetchWeather7DaysWorker({ ...loc, lat, lng, label: targetLabel, isDefault });
  if (!weather.ok) return row;
  const weatherBlock = formatWeather7DaysSectionWorker(weather);
  return {
    ...row,
    noi_dung: replaceOrPrependWeatherBlock(row.noi_dung, weatherBlock),
    weather_location: weather.label,
  };
}

async function fetchMorningNewsDigest(options = {}) {
  const mapLocation = options?.mapLocation || null;
  const gnews = (q) => `https://news.google.com/rss/search?q=${encodeURIComponent(q)}&hl=vi&gl=VN&ceid=VN:vi`;
  const feedDefs = [
    // Nhóm 0: Đối thủ cạnh tranh TẠI QUẢNG NGÃI & khu vực Miền Trung (14 ngày gần nhất)
    {
      group: "localCompetitors",
      label: "Đối thủ tại Quảng Ngãi",
      max: 8,
      url: gnews('("Quảng Ngãi") ("FPT Shop" OR "Điện Máy Chợ Lớn" OR "Điện máy Nguyễn Kim" OR "MediaMart" OR "CellphoneS" OR "Viettel Store" OR "Hoàng Hà Mobile" OR "Di Động Việt" OR "Điện Máy Xanh" OR "Siêu thị điện máy") when:14d'),
    },
    {
      group: "localCompetitors",
      label: "Khuyến mãi Điện máy Quảng Ngãi / Miền Trung",
      max: 8,
      url: gnews('("Quảng Ngãi" OR "Miền Trung") (khuyến mãi OR giảm giá OR khai trương OR xả kho OR ưu đãi) ("điện máy" OR "gia dụng" OR "FPT Shop" OR "Điện Máy Chợ Lớn" OR "CellphoneS" OR "Viettel Store" OR "iPhone" OR "tivi" OR "tủ lạnh") when:14d'),
    },
    // Nhóm 1 (Trọng tâm số 1): Đối thủ cạnh tranh FPT Shop, Điện Máy Chợ Lớn, MediaMart, Nguyễn Kim, CellphoneS, Viettel Store...
    {
      group: "competitors",
      label: "FPT Shop / FPT Retail",
      max: 8,
      url: gnews('("FPT Shop" OR "FPT Retail" OR "FRT" OR "F.Studio") when:7d'),
    },
    {
      group: "competitors",
      label: "Điện Máy Chợ Lớn",
      max: 8,
      url: gnews('(site:dienmaycholon.com OR "Điện Máy Chợ Lớn") (khuyến mãi OR ưu đãi OR giảm giá OR rinh quà OR giải thưởng OR tặng OR trả góp) when:7d'),
    },
    {
      group: "competitors",
      label: "MediaMart / Nguyễn Kim / HC / Pico",
      max: 8,
      url: gnews('("MediaMart" OR "Điện máy Nguyễn Kim" OR "Siêu thị Nguyễn Kim" OR "Điện máy HC" OR "Siêu thị điện máy Pico") when:7d'),
    },
    {
      group: "competitors",
      label: "CellphoneS / Viettel Store / Hoàng Hà / Di Động Việt / Phong Vũ",
      max: 9,
      url: gnews('("CellphoneS" OR "Viettel Store" OR "Hoàng Hà Mobile" OR "Di Động Việt" OR "Phong Vũ") (khuyến mãi OR giảm giá OR xả kho OR ưu đãi OR mở bán OR khai trương) when:7d'),
    },
    {
      group: "competitors",
      label: "ĐMX / TGDĐ / MWG & Sàn TMĐT",
      max: 7,
      url: gnews('("Điện Máy Xanh" OR "Thế Giới Di Động" OR "MWG" OR (("Shopee" OR "TikTok Shop" OR "Lazada") ("điện máy" OR "gia dụng" OR "iPhone" OR "tivi"))) when:7d'),
    },
    // Nhóm 2: Công nghệ, Gia dụng, Điện máy
    { group: "tech", label: "VnExpress Số Hóa", max: 6, url: "https://vnexpress.net/rss/so-hoa.rss" },
    { group: "tech", label: "Thanh Niên Công nghệ", max: 5, url: "https://thanhnien.vn/rss/cong-nghe.rss" },
    { group: "tech", label: "Tuổi Trẻ Nhịp sống số", max: 5, url: "https://tuoitre.vn/rss/nhip-song-so.rss" },
    {
      group: "tech",
      label: "Tin Điện máy & Gia dụng",
      max: 8,
      url: "https://news.google.com/rss/search?q=%C4%91i%E1%BB%87n+m%C3%A1y+xanh+OR+tivi+OR+t%E1%BB%A7+l%E1%BA%A1nh+OR+%C4%91i%E1%BB%81u+h%C3%B2a+OR+gia+d%E1%BB%A5ng+OR+%C4%91i%E1%BB%87n+tho%E1%BA%A1i+when:2d&hl=vi&gl=VN&ceid=VN:vi",
    },
    // Nhóm 3: Thời sự hôm qua — Thế giới, Chính trị, Kinh tế, Xã hội
    { group: "world", label: "VnExpress Nổi bật", max: 6, url: "https://vnexpress.net/rss/tin-noi-bat.rss" },
    { group: "world", label: "VnExpress Thế giới", max: 5, url: "https://vnexpress.net/rss/the-gioi.rss" },
    { group: "world", label: "VnExpress Kinh doanh", max: 6, url: "https://vnexpress.net/rss/kinh-doanh.rss" },
    { group: "world", label: "Google News VN", max: 5, url: "https://news.google.com/rss?hl=vi&gl=VN&ceid=VN:vi" },
    // Nhóm 4: Top Trending & Hot Search VN
    { group: "trends", label: "Google Hot Search VN", max: 8, url: "https://trends.google.com/trending/rss?geo=VN" },
    {
      group: "trends",
      label: "Xu hướng Mạng Xã Hội",
      max: 6,
      url: "https://news.google.com/rss/search?q=(%22hot+trend%22+OR+%22xu+h%C6%B0%E1%BB%9Bng%22+OR+TikTok+OR+viral+OR+%22g%C3%A2y+s%E1%BB%91t%22)+when:2d&hl=vi&gl=VN&ceid=VN:vi",
    },
  ];

  const [weather, settled] = await Promise.all([
    fetchWeather7DaysWorker(mapLocation),
    Promise.allSettled(feedDefs.map((f) => fetchSingleRss(f.url, f.label, f.max))),
  ]);
  const buckets = { localCompetitors: [], competitors: [], tech: [], world: [], trends: [] };
  const seen = new Set();
  const junkCompetitorRe = /nguyễn kim vang|nguyễn kim quy|nguyễn kim thảo|truy nã|khởi tố|bắt giam/i;
  settled.forEach((res, idx) => {
    if (res.status !== "fulfilled" || !Array.isArray(res.value)) return;
    const grp = feedDefs[idx].group;
    for (const item of res.value) {
      if ((grp === "competitors" || grp === "localCompetitors") && junkCompetitorRe.test(item.title)) continue;
      const k = item.title.toLowerCase().slice(0, 75);
      if (seen.has(k)) continue;
      seen.add(k);
      buckets[grp].push(item);
    }
  });
  return {
    weather,
    localCompetitors: buckets.localCompetitors.slice(0, 12),
    competitors: buckets.competitors.slice(0, 28),
    tech: buckets.tech.slice(0, 16),
    world: buckets.world.slice(0, 16),
    trends: buckets.trends.slice(0, 12),
    total:
      buckets.localCompetitors.length +
      buckets.competitors.length +
      buckets.tech.length +
      buckets.world.length +
      buckets.trends.length,
  };
}

async function collectSystemGeminiKeys(db, env) {
  const keys = [];
  const add = (k) => {
    const clean = String(k || "").trim();
    if (clean.length >= 20 && !keys.includes(clean)) keys.push(clean);
  };
  add(env?.GEMINI_API_KEY);
  if (db) {
    try {
      const { results } = await db
        .prepare(
          `SELECT st.cai_dat
           FROM dmx_sieu_thi st
           INNER JOIN dmx_users u ON u.id = st.nguoi_dung_id
           WHERE lower(COALESCE(u.username, '')) = ?
           ORDER BY st.ngay_cap_nhat DESC
           LIMIT 5`
        )
        .bind(DMX_ROOT_ADMIN)
        .all();
      for (const r of results || []) {
        const cd = safeJsonParse(r?.cai_dat, {}) || {};
        add(cd.geminiApiKey);
        add(cd.geminiApiKey2);
        add(cd.geminiApiKey3);
        if (keys.length >= 6) break;
      }
    } catch {}
  }
  return keys.slice(0, 6);
}

function buildMorningBriefingPrompt(ngayVN, digest) {
  const weatherLabel = digest?.weather?.label || DEFAULT_WEATHER_LOCATION.label;
  const weatherBlock = formatWeather7DaysSectionWorker(digest?.weather);
  const formatList = (arr) =>
    (Array.isArray(arr) ? arr : [])
      .map((it, i) => {
        const extra = [
          it.traffic ? `lượt tìm: ${it.traffic}` : "",
          it.newsTitle ? `tin liên quan: ${it.newsTitle}` : "",
          it.desc ? it.desc.slice(0, 140) : "",
        ]
          .filter(Boolean)
          .join(" | ");
        return `${i + 1}. [${it.source}] ${it.title}${extra ? ` — ${extra}` : ""}`;
      })
      .join("\n");

  return [
    `Bạn là **Chuyên gia Tình báo Thị trường & Đối thủ Cạnh tranh** phục vụ Quản lý và Nhân viên siêu thị Điện Máy Xanh (ĐMX) khu vực ${weatherLabel}. Hôm nay là ngày ${ngayVN} (bản tin 07:30 sáng).`,
    "Dựa HOÀN TOÀN vào dữ liệu thời tiết & danh sách tin tức mới cào bên dưới (TUYỆT ĐỐI KHÔNG bịa sự kiện, không bịa giá bán hay chương trình khuyến mãi không có trong nguồn), hãy biên tập thành **Bản tin Sáng 07:30 — Thời tiết 7 ngày, Đối thủ Quảng Ngãi & Thị trường** theo đúng cấu trúc dưới đây (Mục 1 Thời tiết đã được hệ thống gắn cố định ở trên, bạn CHỈ viết từ Mục 2 đến Mục 6):",
    "",
    "⚔️ 2. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH (QUẢNG NGÃI & TOÀN QUỐC)",
    "- TRƯỚC TIÊN (Quảng Ngãi): Nếu nguồn tin địa phương Quảng Ngãi có CTKM / khai trương / xả kho của FPT Shop, Điện Máy Chợ Lớn, MediaMart, Nguyễn Kim, CellphoneS, Viettel Store... tại Quảng Ngãi thì đưa lên đầu với nhãn [Quảng Ngãi]. Nếu không có tin riêng cấp tỉnh trong 14 ngày, ghi thẳng 1 dòng trung thực rằng chưa ghi nhận CTKM báo chí riêng tại Quảng Ngãi trong 14 ngày qua (các chuỗi áp dụng chung CTKM toàn quốc bên dưới).",
    "- TIẾP THEO (Toàn quốc — áp dụng tại cửa hàng Quảng Ngãi): Chọn lọc 6–8 động thái đáng gờm nhất từ FPT Shop / FPT Retail, Điện Máy Chợ Lớn, MediaMart, Nguyễn Kim, Điện Máy HC, CellphoneS, Viettel Store, Hoàng Hà Mobile, Di Động Việt, Phong Vũ và sàn Shopee / TikTok Shop.",
    "",
    "📱 3. CÔNG NGHỆ, GIA DỤNG & SẢN PHẨM MỚI NỔI BẬT",
    "- Chọn lọc 3–4 tin mới nhất về smartphone, TV, tủ lạnh, máy giặt, điều hòa, gia dụng ảnh hưởng sức mua.",
    "",
    "🌍 4. THỜI SỰ NỔI BẬT HÔM QUA — KINH TẾ, XÃ HỘI & THẾ GIỚI",
    "- Chọn lọc 3–4 sự kiện vĩ mô, kinh tế, tiêu dùng, xã hội nổi bật nhất.",
    "",
    "🔥 5. TOP TRENDING & HOT SEARCH VIỆT NAM",
    "- Tóm tắt 4–5 từ khóa Hot Search Google VN (ghi rõ lượng tìm kiếm nếu có) và chủ đề đang viral MXH.",
    "",
    "🛡️ 6. CHIẾN THUẬT PHẢN ĐÒN & ĐẨY HÀNG THEO THỜI TIẾT CHO ĐỘI NGŨ ĐMX HÔM NAY",
    "- Đưa 3–4 gợi ý thực chiến kết hợp trực tiếp THỜI TIẾT 7 NGÀY TỚI tại khu vực siêu thị và CTKM đối thủ ở Mục 2.",
    "",
    "=== THÔNG TIN THỜI TIẾT 7 NGÀY ĐỂ THAM CHIẾU CHO MỤC 6 ===",
    weatherBlock,
    "",
    "=== NGUỒN TIN KHUYẾN MÃI & ĐỐI THỦ TẠI QUẢNG NGÃI / MIỀN TRUNG ===",
    formatList(digest.localCompetitors) || "(Chưa ghi nhận tin khuyến mãi riêng cấp tỉnh Quảng Ngãi trong 14 ngày gần nhất)",
    "",
    "=== NGUỒN TIN ĐỐI THỦ CẠNH TRANH & BÁN LẺ ĐIỆN MÁY TOÀN QUỐC (ƯU TIÊN SỐ 1) ===",
    formatList(digest.competitors) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN TIN CÔNG NGHỆ & GIA DỤNG ===",
    formatList(digest.tech) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN TIN THỜI SỰ, THẾ GIỚI, KINH TẾ, XÃ HỘI ===",
    formatList(digest.world) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN HOT SEARCH GOOGLE VN & XU HƯỚNG MXH ===",
    formatList(digest.trends) || "(Không có dữ liệu)",
    "",
    "Yêu cầu định dạng: Tiếng Việt sắc bén, thực chiến, dùng gạch đầu dòng (•), KHÔNG dùng bảng Markdown, KHÔNG lặp lại Mục 1 Thời tiết, KHÔNG tự nhận là AI, độ dài khoảng 650–900 từ.",
  ].join("\n");
}

function buildMorningBriefingFallback(ngayVN, digest) {
  const sec = (arr, limit, isTrend = false) =>
    (Array.isArray(arr) ? arr : []).slice(0, limit).map((it) => {
      if (isTrend && it.traffic) {
        return `• ${it.title} (${it.traffic})${it.newsTitle ? ` — ${it.newsTitle}` : ""}`;
      }
      return `• ${it.title} (${it.source})`;
    });
  const localLines = sec(digest.localCompetitors, 4);
  const compLines = sec(digest.competitors, 8);
  const weatherBlock = formatWeather7DaysSectionWorker(digest?.weather);
  return [
    `☀️ BẢN TIN SÁNG 07:30 — NGÀY ${ngayVN}`,
    "",
    weatherBlock,
    "",
    "⚔️ 2. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH (QUẢNG NGÃI & TOÀN QUỐC)",
    ...(localLines.length
      ? localLines.map((l) => l.replace(/^•\s*/, "• [Quảng Ngãi] "))
      : ["• [Quảng Ngãi] Chưa ghi nhận tin khuyến mãi báo chí riêng cấp tỉnh trong 14 ngày qua — theo sát CTKM toàn quốc của các chuỗi dưới đây."]),
    ...(compLines.length ? compLines : ["• Đang cập nhật chương trình khuyến mãi & động thái đối thủ bán lẻ."]),
    "",
    "📱 3. CÔNG NGHỆ, GIA DỤNG & SẢN PHẨM MỚI",
    ...(sec(digest.tech, 4).length ? sec(digest.tech, 4) : ["• Đang cập nhật tin công nghệ & điện máy mới nhất."]),
    "",
    "🌍 4. THỜI SỰ NỔI BẬT HÔM QUA — KINH TẾ, XÃ HỘI & THẾ GIỚI",
    ...(sec(digest.world, 4).length ? sec(digest.world, 4) : ["• Đang cập nhật điểm tin thời sự nổi bật."]),
    "",
    "🔥 5. TOP TRENDING & HOT SEARCH VIỆT NAM",
    ...(sec(digest.trends, 5, true).length ? sec(digest.trends, 5, true) : ["• Đang cập nhật từ khóa tìm kiếm nổi bật tại Việt Nam."]),
    "",
    "🛡️ 6. CHIẾN THUẬT PHẢN ĐÒN & ĐẨY HÀNG THEO THỜI TIẾT HÔM NAY",
    ...(digest?.weather?.retailHint ? [`• ${digest.weather.retailHint}`] : []),
    "• Phổ biến ngay đầu ca các đợt giảm giá/xả kho của FPT Shop, Điện Máy Chợ Lớn, CellphoneS, MediaMart để nhân viên chủ động tư vấn lợi thế giao lắp nhanh, bảo hành tận nhà và trả chậm 0% tại ĐMX.",
    "• Đẩy bài đăng Facebook/Zalo/TikTok đánh trực diện nhóm hàng đối thủ đang chạy khuyến mãi mạnh trong tuần này.",
  ].join("\n");
}

function extractMorningBriefingSummary(noiDung, ngayVN) {
  const lines = String(noiDung || "")
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter((l) => l.startsWith("•") || l.startsWith("-"))
    .map((l) => l.replace(/^[•\-*\s]+/, "").replace(/\*\*/g, "").trim())
    .filter(Boolean);
  if (lines.length > 0) {
    const joined = lines.slice(0, 2).join(" • ");
    return joined.length > 175 ? `${joined.slice(0, 172)}...` : joined;
  }
  return `Theo dõi đối thủ FPT Shop, Điện Máy Chợ Lớn, CellphoneS, MediaMart, Công nghệ ĐMX & Hot Trend ngày ${ngayVN}.`;
}

async function guiThongBaoPushBanTinSang(env, row) {
  const secret = String(env?.DMX_SYNC_SECRET || "").trim();
  if (!secret || secret.length < 16 || !row) return { ok: false, skipped: true };
  const baseDmx275 = String(env?.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
  try {
    const res = await fetch(`${baseDmx275}/api/sync/morning-briefing-notify`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${secret}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        ngay: row.ngay,
        tieu_de: row.tieu_de,
        tom_tat: row.tom_tat,
      }),
    });
    const data = await res.json().catch(() => ({}));
    return { ok: res.ok, status: res.status, ...data };
  } catch (err) {
    console.error("Morning briefing push notify error", err);
    return { ok: false, error: err instanceof Error ? err.message : String(err) };
  }
}

async function taoVaThongBaoBanTinSang(env, options = {}) {
  const { force = false, notifyPush = false } = options || {};
  const db = env?.DB ? getDb(env) : null;
  if (!db) return null;
  await ensureMorningBriefingTable(db);

  const vnNow = layGioVietNam();
  const ngay = vnNow.ngay;
  const ngayVN = formatIsoDateVN(ngay);

  if (!force) {
    const existing = await db
      .prepare("SELECT ngay, tieu_de, noi_dung, tom_tat, nguon, so_tin, tao_luc, ngay_cap_nhat FROM dmx_ban_tin_sang WHERE ngay = ? LIMIT 1")
      .bind(ngay)
      .first();
    if (existing?.noi_dung) return existing;
  }

  const mapLocation = await resolveAreaMapLocationForWeather(db, options?.tenantId || "");
  const digest = await fetchMorningNewsDigest({ mapLocation });
  const weatherBlock = formatWeather7DaysSectionWorker(digest.weather);
  const apiKeys = await collectSystemGeminiKeys(db, env);
  let noiDung = "";
  let nguon = "rss_digest";

  if (apiKeys.length > 0 && digest.total > 0) {
    const prompt = buildMorningBriefingPrompt(ngayVN, digest);
    outer: for (const apiKey of apiKeys) {
      for (const model of MORNING_BRIEFING_MODELS) {
        const isGemini3 = /^gemini-3/i.test(model);
        const genCfg = {
          temperature: 0.45,
          maxOutputTokens: 3200,
          ...(isGemini3 ? { thinkingConfig: { thinkingLevel: "minimal" } } : {}),
        };
        try {
          let res = await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`,
            {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify({
                contents: [{ parts: [{ text: prompt }] }],
                generationConfig: genCfg,
              }),
            }
          );
          if (res.status === 400 && genCfg.thinkingConfig) {
            const { thinkingConfig: _tc, ...plainCfg } = genCfg;
            res = await fetch(
              `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`,
              {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({
                  contents: [{ parts: [{ text: prompt }] }],
                  generationConfig: plainCfg,
                }),
              }
            );
          }
          if (res.ok) {
            const raw = await res.json().catch(() => null);
            const parts = raw?.candidates?.[0]?.content?.parts || [];
            const txt = parts
              .map((p) => (typeof p?.text === "string" ? p.text : ""))
              .join("\n")
              .trim();
            if (txt.length >= 200) {
              noiDung = /🌦️\s*1\.\s*DỰ BÁO THỜI TIẾT/iu.test(txt) ? txt : `${weatherBlock}\n\n${txt}`;
              nguon = `gemini:${model}`;
              break outer;
            }
          }
          if (res.status === 401 || res.status === 403) break;
        } catch {}
      }
    }
  }

  if (!noiDung) {
    noiDung = buildMorningBriefingFallback(ngayVN, digest);
  }

  const nowIso = new Date().toISOString();
  const tieuDe = `☀️ Bản tin Sáng 07:30 — ${ngayVN}`;
  const tomTat = extractMorningBriefingSummary(noiDung, ngayVN);

  await db
    .prepare(
      `INSERT INTO dmx_ban_tin_sang (ngay, tieu_de, noi_dung, tom_tat, nguon, so_tin, tao_luc, ngay_cap_nhat)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT(ngay) DO UPDATE SET
         tieu_de = excluded.tieu_de,
         noi_dung = excluded.noi_dung,
         tom_tat = excluded.tom_tat,
         nguon = excluded.nguon,
         so_tin = excluded.so_tin,
         ngay_cap_nhat = excluded.ngay_cap_nhat`
    )
    .bind(ngay, tieuDe, noiDung, tomTat, nguon, digest.total, nowIso, nowIso)
    .run();

  const saved = {
    ngay,
    tieu_de: tieuDe,
    noi_dung: noiDung,
    tom_tat: tomTat,
    nguon,
    so_tin: digest.total,
    tao_luc: nowIso,
    ngay_cap_nhat: nowIso,
  };

  if (notifyPush) {
    await guiThongBaoPushBanTinSang(env, saved);
  }
  return saved;
}

async function layBanTinSangHienTai(env, options = {}) {
  const { ngay = "", autoGenerate = false, tenantId = "" } = options || {};
  const db = getDb(env);
  await ensureMorningBriefingTable(db);
  await ensureAiReportJobsTable(db);

  const vnNow = layGioVietNam();
  const todayYmd = vnNow.ngay;
  const targetYmd = /^\d{4}-\d{2}-\d{2}$/.test(String(ngay || "").trim()) ? String(ngay).trim() : todayYmd;

  let row = await db
    .prepare("SELECT ngay, tieu_de, noi_dung, tom_tat, nguon, so_tin, tao_luc, ngay_cap_nhat FROM dmx_ban_tin_sang WHERE ngay = ? LIMIT 1")
    .bind(targetYmd)
    .first();

  let activeJob = null;
  if (!row && targetYmd === todayYmd) {
    const [hhStr, mmStr] = String(vnNow.gio || "00:00").split(":");
    const mins = (Number(hhStr) || 0) * 60 + (Number(mmStr) || 0);
    if (autoGenerate || mins >= 7 * 60 + 30) {
      const enq = await enqueueAiReportJob(env, {
        loai: "morning_briefing",
        ngay: todayYmd,
        tenantId,
        force: false,
        notifyPush: true,
      });
      if (enq?.job && (enq.job.status === "pending" || enq.job.status === "processing")) {
        activeJob = enq.job;
      }
    }
  } else {
    const activeCutoff = new Date(Date.now() - 3 * 60 * 1000).toISOString();
    const running = await db
      .prepare(
        `SELECT * FROM dmx_ai_report_jobs
         WHERE loai = 'morning_briefing' AND ngay = ? AND status IN ('pending', 'processing') AND ngay_cap_nhat >= ?
         ORDER BY ngay_tao DESC LIMIT 1`
      )
      .bind(targetYmd, activeCutoff)
      .first();
    if (running?.id) activeJob = serializeAiReportJobPublic(running);
  }

  if (!row) {
    row = await db
      .prepare("SELECT ngay, tieu_de, noi_dung, tom_tat, nguon, so_tin, tao_luc, ngay_cap_nhat FROM dmx_ban_tin_sang ORDER BY ngay DESC LIMIT 1")
      .first();
  }

  if (row?.noi_dung) {
    const mapLoc = await resolveAreaMapLocationForWeather(db, tenantId);
    row = await applyAreaMapWeatherToBriefingRow(row, mapLoc);
  }

  return {
    briefing: row || null,
    active_job: activeJob,
    ngay_hom_nay: todayYmd,
    la_hom_nay: Boolean(row && row.ngay === todayYmd),
  };
}

const skLookupTableReadyDbs = new WeakSet();

function getVnDateYmdOffsetOA(offsetDays = 0, now = new Date()) {
  const vn = new Date(now.getTime() + (7 * 3600 + offsetDays * 86400) * 1000);
  const y = vn.getUTCFullYear();
  const m = String(vn.getUTCMonth() + 1).padStart(2, "0");
  const d = String(vn.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

function getVnTimeHHMMOA(now = new Date()) {
  const vn = new Date(now.getTime() + 7 * 3600 * 1000);
  return `${String(vn.getUTCHours()).padStart(2, "0")}:${String(vn.getUTCMinutes()).padStart(2, "0")}`;
}

function formatYmdToDmyOA(ymd) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(ymd || "").trim());
  return m ? `${m[3]}/${m[2]}/${m[1]}` : String(ymd || "");
}

function parseKiemTraSkDateArgOA(rawArg) {
  const s = stripVietnameseTonesFunOA(rawArg || "");
  if (!s || s === "homnay" || s === "hom nay" || s === "today") {
    return { ymd: getVnDateYmdOffsetOA(0), label: "HÔM NAY" };
  }
  if (s === "homqua" || s === "hom qua" || s === "yesterday" || s === "hq") {
    return { ymd: getVnDateYmdOffsetOA(-1), label: "HÔM QUA" };
  }
  const mYmd = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(s);
  if (mYmd) {
    const ymd = `${mYmd[1]}-${mYmd[2].padStart(2, "0")}-${mYmd[3].padStart(2, "0")}`;
    return { ymd, label: `NGÀY ${formatYmdToDmyOA(ymd)}` };
  }
  const mDmy = /^(\d{1,2})[\/-](\d{1,2})(?:[\/-](\d{2,4}))?$/.exec(s);
  if (mDmy) {
    const nowVn = new Date(Date.now() + 7 * 3600 * 1000);
    let yr = mDmy[3] ? Number(mDmy[3]) : nowVn.getUTCFullYear();
    if (yr < 100) yr += 2000;
    const ymd = `${yr}-${mDmy[2].padStart(2, "0")}-${mDmy[1].padStart(2, "0")}`;
    return { ymd, label: `NGÀY ${formatYmdToDmyOA(ymd)}` };
  }
  return { ymd: getVnDateYmdOffsetOA(0), label: "HÔM NAY" };
}

async function ensureSkLookupLogsTableOA(db) {
  if (!db || skLookupTableReadyDbs.has(db)) return;
  await db.batch([
    db.prepare(
      `CREATE TABLE IF NOT EXISTS dmx_sk_lookup_logs (
        nguoi_dung_id TEXT NOT NULL,
        sieu_thi_id TEXT NOT NULL,
        ngay TEXT NOT NULL,
        ma_nv TEXT NOT NULL,
        ho_ten TEXT NOT NULL DEFAULT '',
        nguon TEXT NOT NULL DEFAULT 'oa',
        so_lan INTEGER NOT NULL DEFAULT 1,
        lan_dau TEXT NOT NULL DEFAULT '',
        lan_cuoi TEXT NOT NULL DEFAULT '',
        PRIMARY KEY (nguoi_dung_id, sieu_thi_id, ngay, ma_nv)
      )`
    ),
    db.prepare(
      `CREATE INDEX IF NOT EXISTS idx_dmx_sk_lookup_logs_user_date ON dmx_sk_lookup_logs (nguoi_dung_id, ngay)`
    ),
  ]);
  skLookupTableReadyDbs.add(db);
}

async function recordSkLookupLogOA(env, { nguoiDungId, sieuThiId, maNV, hoTen = "", nguon = "oa" } = {}) {
  try {
    const uid = String(nguoiDungId || "").trim();
    const sid = String(sieuThiId || "").trim();
    const ma = normalizeMaNVOA(maNV);
    if (!env?.DB || !uid || !sid || !ma) return;
    const db = getDb(env);
    await ensureSkLookupLogsTableOA(db);
    const ngay = getVnDateYmdOffsetOA(0);
    const hhmm = getVnTimeHHMMOA();
    const cleanName = String(hoTen || "").trim().slice(0, 120);
    const cleanSrc = String(nguon || "oa").trim().slice(0, 24);
    await db
      .prepare(
        `INSERT INTO dmx_sk_lookup_logs (nguoi_dung_id, sieu_thi_id, ngay, ma_nv, ho_ten, nguon, so_lan, lan_dau, lan_cuoi)
         VALUES (?, ?, ?, ?, ?, ?, 1, ?, ?)
         ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay, ma_nv) DO UPDATE SET
           so_lan = dmx_sk_lookup_logs.so_lan + 1,
           lan_cuoi = excluded.lan_cuoi,
           nguon = excluded.nguon,
           ho_ten = CASE WHEN excluded.ho_ten != '' THEN excluded.ho_ten ELSE dmx_sk_lookup_logs.ho_ten END`
      )
      .bind(uid, sid, ngay, ma, cleanName, cleanSrc, hhmm, hhmm)
      .run();
  } catch (err) {
    console.warn("RECORD_SK_LOOKUP_LOG_ERROR", err?.message || err);
  }
}

async function buildAdminSkLookupReportOA(env, nguoiDungId, targetDateYmd, { titlePrefix = "", isYesterdayDigest = false } = {}) {
  const db = getDb(env);
  await ensureSkLookupLogsTableOA(db);
  const uid = String(nguoiDungId || "").trim();
  const ymd = String(targetDateYmd || getVnDateYmdOffsetOA(-1)).trim();
  const dmy = formatYmdToDmyOA(ymd);

  const [storesRes, logsRes] = await Promise.all([
    db
      .prepare("SELECT id, ten_sieu_thi, cai_dat FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ten_sieu_thi ASC")
      .bind(uid)
      .all(),
    db
      .prepare(
        `SELECT sieu_thi_id, ma_nv, ho_ten, nguon, so_lan, lan_dau, lan_cuoi
         FROM dmx_sk_lookup_logs
         WHERE nguoi_dung_id = ? AND ngay = ?
         ORDER BY lan_cuoi DESC`
      )
      .bind(uid, ymd)
      .all(),
  ]);

  const stores = Array.isArray(storesRes?.results) ? storesRes.results : [];
  const logs = Array.isArray(logsRes?.results) ? logsRes.results : [];
  const logsByStore = new Map();
  for (const row of logs) {
    const sid = String(row.sieu_thi_id || "");
    if (!logsByStore.has(sid)) logsByStore.set(sid, new Map());
    logsByStore.get(sid).set(normalizeMaNVOA(row.ma_nv), row);
  }

  const headerTitle = titlePrefix
    ? `${titlePrefix} — ĐIỂM DANH TRA CỨU SK (${dmy})`
    : `📊 ĐIỂM DANH TRA CỨU SK — NGÀY ${dmy}`;

  if (stores.length === 0) {
    return `${headerTitle}\nℹ️ Tài khoản chưa có siêu thị nào trên hệ thống.`;
  }

  const sections = [headerTitle];
  for (const st of stores) {
    const sid = String(st.id || "");
    const tenST = String(st.ten_sieu_thi || "Siêu thị ĐMX").trim();
    const caiDat = doiTuong(safeJsonParse(st.cai_dat, {}));
    const rosterRaw = Array.isArray(caiDat?.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];
    const storeLogMap = logsByStore.get(sid) || new Map();

    const rosterMap = new Map();
    for (const nv of rosterRaw) {
      const ma = normalizeMaNVOA(nv?.maNV);
      if (!ma || rosterMap.has(ma)) continue;
      rosterMap.set(ma, String(nv?.hoTen || ma).trim());
    }

    const checked = [];
    const unchecked = [];
    const seenMa = new Set();

    for (const [ma, hoTen] of rosterMap.entries()) {
      seenMa.add(ma);
      const log = storeLogMap.get(ma);
      if (log) {
        checked.push({
          ma,
          hoTen: hoTen || String(log.ho_ten || ma),
          soLan: Number(log.so_lan || 1),
          lanCuoi: String(log.lan_cuoi || ""),
        });
      } else {
        unchecked.push({ ma, hoTen });
      }
    }
    // Bổ sung trường hợp nhân viên đã tra SK nhưng chưa có trong danhSachNhanVien
    for (const [ma, log] of storeLogMap.entries()) {
      if (seenMa.has(ma)) continue;
      checked.push({
        ma,
        hoTen: String(log.ho_ten || ma).trim(),
        soLan: Number(log.so_lan || 1),
        lanCuoi: String(log.lan_cuoi || ""),
      });
    }

    checked.sort((a, b) => String(a.lanCuoi).localeCompare(String(b.lanCuoi)));
    const total = checked.length + unchecked.length;
    const pct = total > 0 ? Math.round((checked.length / total) * 100) : 0;

    const lines = [`\n🏪 ${tenST} (${checked.length}/${total} NV đã tra • ${pct}%)`];
    if (checked.length > 0) {
      lines.push("✅ Đã tra SK:");
      for (const item of checked) {
        const countPart = item.soLan > 1 ? ` (${item.soLan} lần)` : "";
        const timePart = item.lanCuoi ? ` • ${item.lanCuoi}` : "";
        lines.push(`  • ${item.hoTen} (${item.ma})${timePart}${countPart}`);
      }
    } else {
      lines.push("✅ Đã tra SK: Chưa có ai tra cứu.");
    }

    if (unchecked.length > 0) {
      const maxShow = 25;
      const shown = unchecked.slice(0, maxShow).map(u => `${u.hoTen} (${u.ma})`);
      const more = unchecked.length > maxShow ? ` và ${unchecked.length - maxShow} NV khác` : "";
      lines.push(`⏳ Chưa tra (${unchecked.length} NV): ${shown.join(", ")}${more}`);
    } else if (total > 0) {
      lines.push("🎉 Tuyệt vời! 100% nhân viên siêu thị đã tra SK!");
    }

    sections.push(lines.join("\n"));
  }

  sections.push(
    isYesterdayDigest
      ? "\n💡 Quản lý có thể gõ /kiemtrask bất cứ lúc nào để xem ai đã tra SK hôm nay (hoặc /kiemtrask homqua để xem lại hôm qua)."
      : "\n💡 Gõ /kiemtrask homqua để xem tổng kết ngày hôm qua, hoặc /kiemtrask DD/MM/YYYY để xem ngày bất kỳ."
  );

  return sections.join("\n").slice(0, 4850);
}

async function dispatchDailyYesterdaySkLookupDigestOA(env) {
  if (!env?.DB || !env?.LINE_CHANNEL_ACCESS_TOKEN) return;
  try {
    const db = getDb(env);
    await ensureSkLookupLogsTableOA(db);
    const yesterdayYmd = getVnDateYmdOffsetOA(-1);
    const { results } = await db
      .prepare(
        `SELECT l.nguoi_dung_id, l.line_user_id, u.username
         FROM dmx_line_lien_ket l
         INNER JOIN dmx_users u ON u.id = l.nguoi_dung_id
         WHERE u.is_active = 1
           AND l.line_user_id IS NOT NULL
           AND TRIM(l.line_user_id) != ''`
      )
      .all();
    const recipients = Array.isArray(results) ? results : [];
    const seen = new Set();
    let sentCount = 0;
    for (const rec of recipients) {
      const key = `${rec.nguoi_dung_id}|${rec.line_user_id}`;
      if (seen.has(key)) continue;
      seen.add(key);
      try {
        const text = await buildAdminSkLookupReportOA(env, rec.nguoi_dung_id, yesterdayYmd, {
          titlePrefix: "☀️ TỔNG KẾT 08:30 SÁNG",
          isYesterdayDigest: true,
        });
        const ok = await pushReport(env.LINE_CHANNEL_ACCESS_TOKEN, rec.line_user_id, { text });
        if (ok) sentCount += 1;
      } catch (err) {
        console.warn("DAILY_SK_DIGEST_USER_ERROR", rec.username, err?.message || err);
      }
    }
    console.log("DAILY_SK_DIGEST_SENT", { yesterdayYmd, total: seen.size, sentCount });
  } catch (err) {
    console.error("DAILY_SK_DIGEST_ERROR", err);
  }
}

async function donDuLieuTamHetHan(env) {
  if (!env.DB) return;
  try {
    const isoNow = new Date().toISOString();
    const expiredWindow = Date.now() - RATE_LIMIT_WINDOW_MS * 2;
    const fbThreadCutoff = new Date(Date.now() - 30 * 24 * 60 * 60 * 1000).toISOString();
    const jobCutoff = new Date(Date.now() - 14 * 24 * 60 * 60 * 1000).toISOString();
    await env.DB.batch([
      env.DB.prepare("DELETE FROM dmx_line_ma_lien_ket WHERE het_han <= ?").bind(isoNow),
      env.DB.prepare("DELETE FROM dmx_line_ma_gan_nhom WHERE het_han <= ?").bind(isoNow),
      env.DB.prepare("DELETE FROM dmx_login_attempts WHERE window_start < ? AND locked_until < ?").bind(expiredWindow, Date.now()),
      env.DB.prepare("DELETE FROM dmx_fb_messenger_threads WHERE ngay_cap_nhat < ?").bind(fbThreadCutoff),
    ]);
    await env.DB
      .prepare("DELETE FROM dmx_sk_lookup_logs WHERE ngay < ?")
      .bind(getVnDateYmdOffsetOA(-14))
      .run()
      .catch(() => null);
    await env.DB
      .prepare("DELETE FROM dmx_scan_jobs WHERE status IN ('done', 'error') AND ngay_cap_nhat < ?")
      .bind(jobCutoff)
      .run()
      .catch(() => null);
    await env.DB
      .prepare("DELETE FROM dmx_ai_report_jobs WHERE status IN ('done', 'error') AND ngay_cap_nhat < ?")
      .bind(jobCutoff)
      .run()
      .catch(() => null);
    await donAnhBaoCaoR2HetHan(env).catch(() => null);
  } catch (error) {
    console.error("Clean expired D1 temp rows error", error);
  }
}

const R2_REPORT_IMAGE_RETENTION_MS = 7 * 24 * 60 * 60 * 1000; // Lưu ảnh Bot OA 7 ngày trước khi dọn

async function donAnhBaoCaoR2HetHan(env) {
  if (!env?.R2_IMAGES || typeof env.R2_IMAGES.list !== "function") return;
  const activeKeys = new Set();
  if (env.DB) {
    try {
      const { results } = await env.DB
        .prepare("SELECT url_ben_ngoai FROM dmx_line_anh_bao_cao WHERE url_ben_ngoai LIKE '%/r2/img/bot-anh/%'")
        .all();
      for (const r of results || []) {
        const u = String(r?.url_ben_ngoai || "");
        const idx = u.indexOf("/r2/img/");
        if (idx >= 0) {
          try {
            activeKeys.add(decodeURIComponent(u.slice(idx + "/r2/img/".length)));
          } catch {
            activeKeys.add(u.slice(idx + "/r2/img/".length));
          }
        }
      }
    } catch {
      // Nếu lỗi đọc D1, không xóa để tránh xóa nhầm ảnh đang dùng
      return;
    }
  }

  const cutoffMs = Date.now() - R2_REPORT_IMAGE_RETENTION_MS;
  let cursor;
  let pages = 0;
  const toDelete = [];
  do {
    const listed = await env.R2_IMAGES.list({ prefix: "bot-anh/", limit: 500, cursor }).catch(() => null);
    if (!listed) break;
    for (const obj of listed.objects || []) {
      const key = String(obj?.key || "");
      if (!key || !key.toLowerCase().endsWith(".jpg") || activeKeys.has(key)) continue;
      // Lấy timestamp từ tên file `<loai>-<13-digit-ms>-<rand>.jpg` hoặc `obj.uploaded`
      const m = /-(\d{13})-[a-f0-9]+\.jpg$/i.exec(key);
      const tsMs = m ? Number(m[1]) : (obj?.uploaded ? new Date(obj.uploaded).getTime() : 0);
      if (tsMs > 0 && tsMs < cutoffMs) {
        toDelete.push(key);
      }
    }
    cursor = listed.truncated ? listed.cursor : undefined;
    pages += 1;
  } while (cursor && pages < 6 && toDelete.length < 400);

  if (toDelete.length > 0) {
    await Promise.all(toDelete.map((k) => env.R2_IMAGES.delete(k).catch(() => {})));
  }
}

// ==========================================
// LINE BOT OA WEBHOOK (COMMANDS-ONLY)
// ==========================================


function parseMemberNameAndMsnvOA(displayName) {
  const raw = String(displayName || "").trim();
  if (!raw) return null;
  const tail4 = /^(.+?)[\s]*[-–—/_\s]\s*(\d{4,10})\s*$/.exec(raw);
  if (tail4) return { maNV: tail4[2].trim(), namePart: tail4[1].trim(), displayName: raw };
  const head4 = /^(\d{4,10})\s*[-–—/_]\s*(.+)$/.exec(raw);
  if (head4) return { maNV: head4[1].trim(), namePart: head4[2].trim(), displayName: raw };
  const parts = raw.split(/\s*[-–—/_]\s*/).map(s => s.trim()).filter(Boolean);
  for (let i = parts.length - 1; i >= 0; i--) {
    if (/^\d{4,10}$/.test(parts[i])) {
      const maNV = parts[i];
      const namePart = parts.filter((_, idx) => idx !== i).join(" / ").trim() || raw;
      return { maNV, namePart, displayName: raw };
    }
  }
  const tail3 = /^(.+?)\s*[-–—/_]\s*(\d{3})\s*$/.exec(raw);
  if (tail3) return { maNV: tail3[2].trim(), namePart: tail3[1].trim(), displayName: raw };
  return null;
}

function normalizeLineKeyOA(value) {
  return String(value || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "d")
    .toLowerCase()
    .replace(/\s+/g, " ")
    .trim();
}

function normalizePairGroupName(value) {
  const norm = normalizeLineKeyOA(value || "");
  if (!norm || norm === "nhom line") return "";
  return norm;
}

function extractLineTokensOA(raw) {
  return String(raw || "")
    .split(/[,;\n|]+/)
    .map(p => p.trim().replace(/^@+/, "").trim())
    .filter(Boolean);
}

async function getLineUserProfile(accessToken, userId) {
  if (!accessToken || !userId) return null;
  try {
    const res = await fetch(`https://api.line.me/v2/bot/profile/${encodeURIComponent(userId)}`, {
      headers: { Authorization: `Bearer ${accessToken}` },
    });
    if (!res.ok) return null;
    const data = await res.json();
    return {
      userId: String(data?.userId || userId),
      displayName: String(data?.displayName || "").trim(),
    };
  } catch {
    return null;
  }
}

async function getGroupMemberProfileOA(accessToken, groupId, userId) {
  if (!accessToken || !groupId || !userId) return null;
  try {
    const res = await fetch(
      `https://api.line.me/v2/bot/group/${encodeURIComponent(groupId)}/member/${encodeURIComponent(userId)}`,
      { headers: { Authorization: `Bearer ${accessToken}` } }
    );
    if (!res.ok) return null;
    const data = await res.json();
    return {
      userId: String(data?.userId || userId),
      displayName: String(data?.displayName || "").trim(),
    };
  } catch {
    return null;
  }
}

async function tryFetchAllGroupMembersOA(accessToken, groupId) {
  const ids = [];
  let start = "";
  for (let page = 0; page < 5; page++) {
    const url = new URL(`https://api.line.me/v2/bot/group/${encodeURIComponent(groupId)}/members/ids`);
    if (start) url.searchParams.set("start", start);
    const res = await fetch(url, { headers: { Authorization: `Bearer ${accessToken}` } });
    if (!res.ok) {
      return { ok: false, status: res.status, members: [] };
    }
    const data = await res.json();
    if (Array.isArray(data?.memberIds)) ids.push(...data.memberIds);
    if (!data?.next) break;
    start = String(data.next);
  }
  const members = [];
  for (let i = 0; i < ids.length; i += 10) {
    const chunk = ids.slice(i, i + 10);
    const profiles = await Promise.all(chunk.map(uid => getGroupMemberProfileOA(accessToken, groupId, uid)));
    for (let j = 0; j < chunk.length; j++) {
      members.push({
        mid: chunk[j],
        displayName: profiles[j]?.displayName || "",
      });
    }
  }
  return { ok: true, status: 200, members };
}

function formatPasteReadyStaffIdsOA(groupName, members) {
  const matchedLines = [];
  const unmatchedLines = [];
  for (const m of members) {
    const disp = String(m.displayName || "").trim();
    const parsed = parseMemberNameAndMsnvOA(disp);
    const cleanMid = String(m.mid).trim();
    if (parsed) {
      matchedLines.push(`${parsed.maNV} | ${cleanMid}`);
    } else {
      unmatchedLines.push(`• ${disp || "Thành viên"}: ${cleanMid}`);
    }
  }
  matchedLines.sort((a, b) => a.localeCompare(b, "vi"));
  const blocks = [
    `📋 DANH SÁCH MSNV + LINE ID — ${groupName || "Nhóm LINE"}`,
    `Copy nguyên đoạn dưới → App ĐMX Hub → Quản lý nhân viên → 📋 Dán nhanh → Lưu (App tự khớp MSNV điền ID):`,
    "",
  ];
  if (matchedLines.length) blocks.push(...matchedLines);
  else blocks.push("(Chưa có thành viên nào có MSNV trong tên LINE)");
  if (unmatchedLines.length) {
    blocks.push("", `⚠️ Chưa tách được MSNV từ tên LINE (${unmatchedLines.length} người):`, ...unmatchedLines);
  }
  return blocks.join("\n").slice(0, 4800);
}

/**
 * Tìm đúng 1 nhân viên trong các siêu thị đang bật Bot khớp với tài khoản LINE đang nhắn riêng cho Bot OA.
 * Ưu tiên khớp chính xác `lineUserId` (`U...`), dự phòng khớp chuẩn hóa `displayName` trong `taiKhoanLine`.
 */
function normalizeMaNVOA(value) {
  return String(value || "").trim().toUpperCase().replace(/\s+/g, "");
}

/**
 * Tìm TẤT CẢ siêu thị đang bật Bot có nhân viên khớp với tài khoản LINE đang nhắn riêng cho Bot OA.
 * Hỗ trợ chính sách ĐMX: 1 nhân viên đóng góp doanh thu ở nhiều siêu thị / nhiều nhóm sẽ nhận đầy đủ
 * dữ liệu của tất cả siêu thị được gắn, đồng thời vẫn chặn trường hợp gắn trùng 1 ID cho 2 người khác nhau trong cùng 1 siêu thị.
 */
async function findStaffForDirectMessageOA(env, lineUserId, displayName = "") {
  const db = getDb(env);
  await ensureLineStaffLockTable(db);
  const [{ results }, { results: allLockRows }] = await Promise.all([
    db
      .prepare(
        `SELECT s.id AS sieu_thi_id, s.nguoi_dung_id, s.ma_sieu_thi, s.ten_sieu_thi, s.cai_dat
         FROM dmx_sieu_thi s
         INNER JOIN dmx_users u ON u.id = s.nguoi_dung_id
         WHERE u.is_active = 1 AND (u.cho_dung_bot = 1 OR u.username = ?)
         ORDER BY s.ngay_cap_nhat DESC
         LIMIT 100`
      )
      .bind(DMX_ROOT_ADMIN)
      .all(),
    db
      .prepare("SELECT nguoi_dung_id, ma_nv, line_user_id FROM dmx_line_staff_lock")
      .all()
      .catch(() => ({ results: [] })),
  ]);

  const cleanUid = String(lineUserId || "").trim().toLowerCase();
  const normDisp = normalizeLineKeyOA(displayName);
  const parsedMsnv = normalizeMaNVOA(parseMemberNameAndMsnvOA(displayName)?.maNV || "");

  const locksByOwnerForUid = new Map(); // ownerId -> lockedMaNV
  const locksByOwnerMa = new Map(); // `${ownerId}|${maNV}` -> lockedLineUserIdLower
  for (const lk of allLockRows || []) {
    const oId = String(lk.nguoi_dung_id || "").trim();
    const ma = normalizeMaNVOA(lk.ma_nv || "");
    const uid = String(lk.line_user_id || "").trim().toLowerCase();
    if (!oId || !ma || !uid) continue;
    locksByOwnerMa.set(`${oId}|${ma}`, uid);
    if (cleanUid && uid === cleanUid) {
      locksByOwnerForUid.set(oId, ma);
    }
  }

  const allStoreRows = [];
  const idMatches = [];
  const nameMatches = [];
  const msnvMatches = [];
  let impersonationBlockedMa = "";

  for (const row of results || []) {
    const caiDat = safeJsonParse(row.cai_dat, {});
    const dsNV = Array.isArray(caiDat?.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];
    const ownerId = String(row.nguoi_dung_id);
    const storeBase = {
      nguoiDungId: ownerId,
      sieuThiId: String(row.sieu_thi_id),
      maSieuThi: String(row.ma_sieu_thi || ""),
      tenSieuThi: String(row.ten_sieu_thi || ""),
      caiDat,
      dsNV,
    };
    allStoreRows.push(storeBase);

    // Ưu tiên cao nhất (#0): Khóa chính chủ Auto-Lock (U... ↔ MSNV) — không cho đổi tên LINE để nhảy sang mã khác!
    const lockedMaForThisUid = locksByOwnerForUid.get(ownerId) || "";
    if (lockedMaForThisUid) {
      const lockedNV = dsNV.find(nv => normalizeMaNVOA(nv?.maNV) === lockedMaForThisUid);
      if (lockedNV) {
        idMatches.push({ ...storeBase, employee: lockedNV, matchedBy: "lock" });
      }
      continue;
    }

    const storeIdHits = [];
    const storeNameHits = [];
    const storeMsnvHits = [];

    for (const nv of dsNV) {
      const rawLine = nv?.taiKhoanLine ?? nv?.tai_khoan_line ?? nv?.lineUserId ?? nv?.line_user_id ?? nv?.lineId ?? nv?.line_id ?? "";
      const tokens = extractLineTokensOA(rawLine);
      const normNvMa = normalizeMaNVOA(nv?.maNV);
      const lockedOwnerUid = normNvMa ? locksByOwnerMa.get(`${ownerId}|${normNvMa}`) || "" : "";
      const lockedToDifferentUser = Boolean(lockedOwnerUid && cleanUid && lockedOwnerUid !== cleanUid);

      if (tokens.length) {
        if (cleanUid && tokens.some(t => /^[uU][0-9a-f]{16,64}$/.test(t) && t.toLowerCase() === cleanUid)) {
          storeIdHits.push(nv);
          continue;
        }
        if (normDisp) {
          const nonIdTokens = tokens.filter(t => !/^[uU][0-9a-f]{16,64}$/.test(t));
          if (nonIdTokens.some(t => normalizeLineKeyOA(t) === normDisp)) {
            if (lockedToDifferentUser) {
              impersonationBlockedMa = impersonationBlockedMa || normNvMa;
              continue;
            }
            storeNameHits.push(nv);
            continue;
          }
        }
      }
      if (parsedMsnv && normNvMa === parsedMsnv) {
        if (lockedToDifferentUser) {
          impersonationBlockedMa = impersonationBlockedMa || normNvMa;
          continue;
        }
        storeMsnvHits.push(nv);
      }
    }

    if (storeIdHits.length > 1) return { status: "ambiguous" };
    if (storeIdHits.length === 1) {
      idMatches.push({ ...storeBase, employee: storeIdHits[0], matchedBy: "id" });
      continue;
    }
    if (storeNameHits.length > 1) return { status: "ambiguous" };
    if (storeNameHits.length === 1) {
      nameMatches.push({ ...storeBase, employee: storeNameHits[0], matchedBy: "name" });
      continue;
    }
    if (storeMsnvHits.length > 1) return { status: "ambiguous" };
    if (storeMsnvHits.length === 1) {
      msnvMatches.push({ ...storeBase, employee: storeMsnvHits[0], matchedBy: "msnv" });
    }
  }

  let selected = [];
  if (idMatches.length > 0) {
    const verifiedMaSet = new Set(idMatches.map(m => normalizeMaNVOA(m.employee?.maNV)).filter(Boolean));
    selected = [...idMatches];
    for (const extra of [...nameMatches, ...msnvMatches]) {
      const ma = normalizeMaNVOA(extra.employee?.maNV);
      if (ma && verifiedMaSet.has(ma) && !selected.some(s => s.sieuThiId === extra.sieuThiId)) {
        selected.push(extra);
      }
    }
  } else if (nameMatches.length > 0) {
    const distinctMa = new Set(nameMatches.map(m => normalizeMaNVOA(m.employee?.maNV)).filter(Boolean));
    if (distinctMa.size > 1) return { status: "ambiguous" };
    selected = [...nameMatches];
  } else if (msnvMatches.length > 0) {
    const distinctMa = new Set(msnvMatches.map(m => normalizeMaNVOA(m.employee?.maNV)).filter(Boolean));
    if (distinctMa.size > 1) return { status: "ambiguous" };
    selected = [...msnvMatches];
  } else if (impersonationBlockedMa) {
    return { status: "impersonation_blocked", maNV: impersonationBlockedMa, matches: [] };
  } else {
    return { status: "unlinked", matches: [] };
  }

  // Gộp tự động các siêu thị anh em thuộc CÙNG tài khoản quản lý (`nguoiDungId`) có cùng MSNV đóng góp
  const selectedStoreIds = new Set(selected.map(s => s.sieuThiId));
  const verifiedOwners = selected
    .map(s => ({ uid: s.nguoiDungId, ma: normalizeMaNVOA(s.employee?.maNV), baseEmp: s.employee }))
    .filter(x => x.uid && x.ma);

  for (const st of allStoreRows) {
    if (selectedStoreIds.has(st.sieuThiId)) continue;
    const ownerHit = verifiedOwners.find(x => x.uid === st.nguoiDungId);
    if (!ownerHit) continue;
    const siblingNV = st.dsNV.find(nv => normalizeMaNVOA(nv?.maNV) === ownerHit.ma);
    if (siblingNV) {
      const sibTokens = extractLineTokensOA(siblingNV?.taiKhoanLine ?? siblingNV?.tai_khoan_line ?? "");
      const sibMids = sibTokens.filter(t => /^[uU][0-9a-f]{16,64}$/.test(t)).map(t => t.toLowerCase());
      if (sibMids.length > 0 && cleanUid && !sibMids.includes(cleanUid)) continue;
      selectedStoreIds.add(st.sieuThiId);
      selected.push({
        ...st,
        employee: {
          ...siblingNV,
          maNV: siblingNV.maNV || ownerHit.baseEmp.maNV,
          hoTen: siblingNV.hoTen || ownerHit.baseEmp.hoTen,
        },
        matchedBy: "same_owner_msnv",
      });
    }
  }

  return {
    status: "matched",
    ...selected[0],
    matches: selected,
  };
}

function filterMatchedStoresByArgOA(matches = [], arg = "", employee = null) {
  const list = Array.isArray(matches) ? matches : [];
  const cleanArg = String(arg || "").trim();
  if (!cleanArg || list.length <= 1) return list;

  const ownMa = normalizeMaNVOA(employee?.maNV || list[0]?.employee?.maNV);
  if (ownMa && normalizeMaNVOA(cleanArg) === ownMa) return list;
  const ownName = normalizeLineKeyOA(employee?.hoTen || list[0]?.employee?.hoTen || "");
  if (ownName && normalizeLineKeyOA(cleanArg) === ownName) return list;

  const argKey = khoaSoSanhThuan(cleanArg);
  if (!argKey || argKey.length < 2) return [];
  return list.filter(m => {
    const kTen = khoaSoSanhThuan(m.tenSieuThi || "");
    const kMa = khoaSoSanhThuan(m.maSieuThi || "");
    return (kMa && (kMa === argKey || kMa.includes(argKey))) || (kTen && kTen.includes(argKey));
  });
}

function isArgForbiddenForStaffOA(arg, employee, matches = []) {
  const cleanArg = String(arg || "").trim();
  if (!cleanArg) return false;
  const ownMa = normalizeMaNVOA(employee?.maNV);
  if (ownMa && normalizeMaNVOA(cleanArg) === ownMa) return false;
  const ownName = normalizeLineKeyOA(employee?.hoTen || "");
  if (ownName && normalizeLineKeyOA(cleanArg) === ownName) return false;
  if (Array.isArray(matches) && matches.length > 1) {
    if (filterMatchedStoresByArgOA(matches, cleanArg, employee).length > 0) return false;
  }
  return true;
}

function classifyRankTierOA(rank, total) {
  const n = Math.max(1, Number(total) || 1);
  const r = Math.min(n, Math.max(1, Number(rank) || 1));
  if (n === 1) return { tier: "top", tierLabel: "🔥 TOP ĐẦU", topCutoff: 1, bottomStart: 2 };
  if (n === 2) {
    const isTop = r === 1;
    return { tier: isTop ? "top" : "bottom", tierLabel: isTop ? "🔥 TOP ĐẦU" : "🌱 NHÓM CUỐI", topCutoff: 1, bottomStart: 2 };
  }
  if (n <= 5) {
    const tier = r <= 1 ? "top" : r >= n ? "bottom" : "middle";
    return { tier, tierLabel: tier === "top" ? "🔥 TOP 1 ĐẦU BẢNG" : tier === "bottom" ? "🌱 NHÓM CUỐI (BOTTOM)" : "⚖️ NHÓM GIỮA", topCutoff: 1, bottomStart: n };
  }
  if (n <= 7) {
    const topCutoff = 2;
    const bottomStart = n - 1;
    const tier = r <= topCutoff ? "top" : r >= bottomStart ? "bottom" : "middle";
    return { tier, tierLabel: tier === "top" ? `🔥 TOP ${r} ĐẦU BẢNG` : tier === "bottom" ? "🌱 NHÓM CUỐI (BOTTOM)" : "⚖️ NHÓM GIỮA", topCutoff, bottomStart };
  }
  const topCutoff = 3;
  const bottomStart = n - 2;
  const tier = r <= topCutoff ? "top" : r >= bottomStart ? "bottom" : "middle";
  return {
    tier,
    tierLabel: tier === "top" ? `🔥 TOP ${r} ĐẦU BẢNG` : tier === "bottom" ? "🌱 NHÓM CUỐI (BOTTOM)" : "⚖️ NHÓM GIỮA",
    topCutoff,
    bottomStart,
  };
}

function deduplicateStaffRevenueOA(items) {
  const map = new Map();
  for (const raw of danhSach(items)) {
    const ma = normalizeMaNVOA(raw.maNV);
    if (!ma) continue;
    const rec = {
      maNV: chuoi(raw.maNV).trim() || ma,
      hoTen: chuoi(raw.hoTen).trim(),
      doanhThuQD: so(raw.doanhThuQD),
      doanhThuThuc: so(raw.doanhThuThuc),
      target: so(raw.target),
      phanTramHT: so(raw.phanTramHT),
      soLuong: so(raw.soLuong),
      phanTramTraGop: so(raw.phanTramTraGop),
      gioCong: so(raw.gioCong),
      gioCongHoTro: so(raw.gioCongHoTro),
      nangSuat: so(raw.nangSuat),
    };
    const prev = map.get(ma);
    if (!prev) {
      map.set(ma, rec);
    } else {
      const scorePrev = Math.abs(prev.doanhThuQD) * 1000 + Math.abs(prev.soLuong) * 10;
      const scoreNext = Math.abs(rec.doanhThuQD) * 1000 + Math.abs(rec.soLuong) * 10;
      const primary = scoreNext >= scorePrev ? { ...rec } : { ...prev };
      const secondary = scoreNext >= scorePrev ? prev : rec;
      for (const f of ["doanhThuQD", "doanhThuThuc", "target", "phanTramHT", "soLuong", "phanTramTraGop", "gioCong", "gioCongHoTro", "nangSuat"]) {
        if (Math.abs(primary[f]) < 0.0001 && Math.abs(secondary[f]) > 0.0001) primary[f] = secondary[f];
      }
      if (!primary.hoTen) primary.hoTen = secondary.hoTen;
      map.set(ma, primary);
    }
  }
  return map;
}

function evaluateEmployeeStoreRankOA(duLieu, caiDat, ngay, tenSieuThi, employee) {
  const dl = doiTuong(duLieu);
  const cd = doiTuong(caiDat);
  const maTarget = normalizeMaNVOA(employee?.maNV);
  const hoTen = String(employee?.hoTen || `NV ${maTarget}`).trim();
  const ngayStr = hienThiNgay(ngay || "");
  const dtLKByMa = deduplicateStaffRevenueOA(dl.doanhThuNhanVien);
  const dtRTByMa = deduplicateStaffRevenueOA(dl.doanhThuNhanVienRealtime);
  const skMap = doiTuong(dl.sucKhoeBoSungNhanVien);
  const dsQuanLy = danhSach(cd.danhSachNhanVien);

  const findSk = (rawMa, normMa) => {
    if (rawMa && skMap[rawMa] && typeof skMap[rawMa] === "object") return doiTuong(skMap[rawMa]);
    if (normMa && skMap[normMa] && typeof skMap[normMa] === "object") return doiTuong(skMap[normMa]);
    for (const [k, v] of Object.entries(skMap)) {
      if (normalizeMaNVOA(k) === normMa) return doiTuong(v);
    }
    return {};
  };

  const poolMap = new Map();
  if (dsQuanLy.length > 0) {
    for (const nv of dsQuanLy) {
      const ma = normalizeMaNVOA(nv.maNV);
      if (ma && !poolMap.has(ma)) poolMap.set(ma, { ma, rawMa: chuoi(nv.maNV).trim() || ma, hoTen: chuoi(nv.hoTen).trim() || `NV ${ma}` });
    }
  } else {
    for (const [ma, r] of dtLKByMa.entries()) if (!poolMap.has(ma)) poolMap.set(ma, { ma, rawMa: r.maNV, hoTen: r.hoTen || `NV ${ma}` });
    for (const [ma, r] of dtRTByMa.entries()) if (!poolMap.has(ma)) poolMap.set(ma, { ma, rawMa: r.maNV, hoTen: r.hoTen || `NV ${ma}` });
    for (const k of Object.keys(skMap)) {
      const ma = normalizeMaNVOA(k);
      if (ma && !poolMap.has(ma)) poolMap.set(ma, { ma, rawMa: k, hoTen: `NV ${ma}` });
    }
  }
  if (maTarget && !poolMap.has(maTarget)) {
    poolMap.set(maTarget, { ma: maTarget, rawMa: String(employee?.maNV || maTarget).trim(), hoTen });
  }

  const poolRows = [];
  for (const p of poolMap.values()) {
    const rLK = dtLKByMa.get(p.ma) || null;
    const rRT = dtRTByMa.get(p.ma) || null;
    const skP = findSk(p.rawMa, p.ma);
    const dtQDLK = rLK && Math.abs(rLK.doanhThuQD) > 0.0001 ? rLK.doanhThuQD : so(skP.doanhThuQDSucKhoe);
    const slLK = rLK && Math.abs(rLK.soLuong) > 0.0001 ? rLK.soLuong : so(skP.soLuotBillBanHang);
    const dtQDRT = rRT ? rRT.doanhThuQD : 0;
    const slRT = rRT ? rRT.soLuong : 0;
    poolRows.push({ ma: p.ma, hoTen: p.hoTen, dtQDLK, slLK, dtQDRT, slRT });
  }

  const totalStaff = Math.max(1, poolRows.length);
  const sortedLK = [...poolRows].sort((a, b) => (Math.abs(b.dtQDLK - a.dtQDLK) > 0.001 ? b.dtQDLK - a.dtQDLK : b.slLK !== a.slLK ? b.slLK - a.slLK : a.hoTen.localeCompare(b.hoTen, "vi")));
  const rankLK = Math.max(1, sortedLK.findIndex(r => r.ma === maTarget) + 1);
  const tierInfoLK = classifyRankTierOA(rankLK, totalStaff);

  const hasAnyRealtime = poolRows.some(r => Math.abs(r.dtQDRT) > 0.001 || r.slRT > 0);
  const sortedRT = [...poolRows].sort((a, b) => (Math.abs(b.dtQDRT - a.dtQDRT) > 0.001 ? b.dtQDRT - a.dtQDRT : b.slRT !== a.slRT ? b.slRT - a.slRT : a.hoTen.localeCompare(b.hoTen, "vi")));
  const rankRT = Math.max(1, sortedRT.findIndex(r => r.ma === maTarget) + 1);
  const tierInfoRT = classifyRankTierOA(rankRT, totalStaff);

  const recLK = dtLKByMa.get(maTarget) || null;
  const recRT = dtRTByMa.get(maTarget) || null;
  const sk = findSk(employee?.maNV, maTarget);

  const dtQDLK = recLK && Math.abs(recLK.doanhThuQD) > 0.0001 ? recLK.doanhThuQD : so(sk.doanhThuQDSucKhoe);
  const dtThucLK = recLK ? recLK.doanhThuThuc : 0;
  const targetLK = recLK && recLK.target > 0 ? recLK.target : so(sk.mucTieuTargetQD);
  const ptHTLK = targetLK > 0 ? (dtQDLK / targetLK) * 100 : (so(recLK?.phanTramHT) || so(sk.phanTramTarget));
  const slLK = recLK && Math.abs(recLK.soLuong) > 0.0001 ? recLK.soLuong : so(sk.soLuotBillBanHang);
  const ptTraGop = so(recLK?.phanTramTraGop) || so(sk.phanTramTraGop) || so(sk.phanTramTraCham);
  const gioCong = so(recLK?.gioCong) || so(sk.gioCong) || so(sk.gioCongTaiST);
  const gioCongHoTro = so(recLK?.gioCongHoTro) || so(sk.gioCongHoTroSTKhac);
  const tongGioCong = gioCong + gioCongHoTro;
  const nangSuat = so(recLK?.nangSuat) || so(sk.dtqdGioCong) || (gioCong > 0 && dtQDLK > 0 ? dtQDLK / gioCong : 0);

  const dtQDRT = recRT ? recRT.doanhThuQD : 0;
  const dtThucRT = recRT ? recRT.doanhThuThuc : 0;
  const targetRT = recRT ? recRT.target : 0;
  const ptHTRT = targetRT > 0 ? (dtQDRT / targetRT) * 100 : so(recRT?.phanTramHT);
  const slRT = recRT ? recRT.soLuong : 0;

  const dsSK = thongKeSucKhoe(dl, cd);
  const ownHealth = dsSK.find(x => normalizeMaNVOA(x.maNV) === maTarget) || null;
  const diemSucKhoe = ownHealth ? so(ownHealth.diem) : Math.min(100, Math.max(0, ptHTLK));
  const mucSucKhoe = ownHealth ? ownHealth.muc : (diemSucKhoe >= 70 ? "KHỎE" : diemSucKhoe >= 45 ? "TRUNG BÌNH" : "YẾU");
  const soMonDat = ownHealth ? so(ownHealth.soMonDat) : 0;
  const tongMon = ownHealth ? so(ownHealth.tongMon) : 0;
  const monEntriesOA = ownHealth && ownHealth.mon && typeof ownHealth.mon === "object"
    ? Object.entries(ownHealth.mon).map(([ten, v]) => ({ ten, pt: so(v) }))
    : [];
  const monManhNhat = monEntriesOA.filter(e => e.pt >= 100).sort((a, b) => b.pt - a.pt).slice(0, 2);
  const monGanDat = monEntriesOA.filter(e => e.pt >= 65 && e.pt < 100).sort((a, b) => b.pt - a.pt).slice(0, 2);
  const ganDatSetOA = new Set(monGanDat.map(e => e.ten));
  const monYeuChiTiet = monEntriesOA.filter(e => e.pt < 80 && !ganDatSetOA.has(e.ten)).sort((a, b) => a.pt - b.pt).slice(0, 2);
  const monYeuNhat = (monYeuChiTiet.length ? monYeuChiTiet : monEntriesOA.filter(e => e.pt < 80).sort((a, b) => a.pt - b.pt).slice(0, 2)).map(e => e.ten);

  const ranksToTopLK = rankLK > tierInfoLK.topCutoff ? rankLK - tierInfoLK.topCutoff : 0;
  const topAnchorDTLK = sortedLK[Math.max(0, tierInfoLK.topCutoff - 1)]?.dtQDLK || 0;
  const approxGapToTopLK = ranksToTopLK > 0 && dtQDLK > 0.001 && topAnchorDTLK > dtQDLK ? Math.max(1, Math.ceil(topAnchorDTLK - dtQDLK)) : 0;
  const ranksAboveBottomLK = rankLK < tierInfoLK.bottomStart ? tierInfoLK.bottomStart - rankLK : 0;
  const ranksToEscapeBottomLK = tierInfoLK.tier === "bottom" && tierInfoLK.bottomStart > 1 ? rankLK - (tierInfoLK.bottomStart - 1) : 0;

  const ranksToTopRT = rankRT > tierInfoRT.topCutoff ? rankRT - tierInfoRT.topCutoff : 0;
  const ranksAboveBottomRT = rankRT < tierInfoRT.bottomStart ? tierInfoRT.bottomStart - rankRT : 0;
  const ranksToEscapeBottomRT = tierInfoRT.tier === "bottom" && tierInfoRT.bottomStart > 1 ? rankRT - (tierInfoRT.bottomStart - 1) : 0;

  return {
    maNV: String(employee?.maNV || maTarget).trim(),
    maTarget,
    hoTen,
    tenSieuThi: String(tenSieuThi || "").trim(),
    ngayStr,
    hasLKRecord: Boolean(recLK || dtQDLK !== 0 || slLK !== 0),
    hasRTRecord: Boolean(recRT),
    hasAnyRealtime,
    dtQDLK, dtThucLK, targetLK, ptHTLK, slLK, ptTraGop, gioCong, gioCongHoTro, tongGioCong, nangSuat,
    dtQDRT, dtThucRT, targetRT, ptHTRT, slRT,
    rankLK, totalStaff, tierLK: tierInfoLK.tier, tierLabelLK: tierInfoLK.tierLabel,
    ranksToTopLK, approxGapToTopLK, ranksAboveBottomLK, ranksToEscapeBottomLK,
    rankRT, tierRT: tierInfoRT.tier, tierLabelRT: tierInfoRT.tierLabel,
    ranksToTopRT, ranksAboveBottomRT, ranksToEscapeBottomRT,
    diemSucKhoe, mucSucKhoe, soMonDat, tongMon, monYeuNhat, monManhNhat, monGanDat, monYeuChiTiet,
  };
}

function formatRankLineOA(ev, { realtime = false } = {}) {
  if (realtime) {
    if (!ev.hasAnyRealtime) return `🏆 Xếp hạng LK tham chiếu: Hạng ${ev.rankLK}/${ev.totalStaff} (${ev.tierLabelLK})`;
    const extra = ev.tierRT === "middle" ? ` • cách Top đầu ${ev.ranksToTopRT} bậc, cách Bottom ${ev.ranksAboveBottomRT} bậc` : "";
    return `🏆 Xếp hạng Realtime: Hạng ${ev.rankRT}/${ev.totalStaff} (${ev.tierLabelRT}${extra})`;
  }
  const extra = ev.tierLK === "middle" ? ` • cách Top đầu ${ev.ranksToTopLK} bậc, cách Bottom ${ev.ranksAboveBottomLK} bậc` : "";
  const skPart = ev.diemSucKhoe > 0 ? ` • SK: ${dinhDangPhanTram(ev.diemSucKhoe)} (${ev.mucSucKhoe})` : "";
  return `🏆 Xếp hạng LK: Hạng ${ev.rankLK}/${ev.totalStaff} (${ev.tierLabelLK}${extra})${skPart}`;
}

function formatStaffPersonalRevenueOA(duLieu, ngay, tenSieuThi, employee, { realtimeOnly = false, caiDat = {}, cheerText = "" } = {}) {
  const ev = evaluateEmployeeStoreRankOA(duLieu, caiDat, ngay, tenSieuThi, employee);
  const cleanCheer = String(cheerText || "").trim();

  if (realtimeOnly) {
    const lines = [
      `⚡ DOANH THU REALTIME CÁ NHÂN${ev.ngayStr ? ` (${ev.ngayStr})` : ""}`,
      `👤 ${ev.hoTen} (${ev.maNV})${ev.tenSieuThi ? ` • ${ev.tenSieuThi}` : ""}`,
      formatRankLineOA(ev, { realtime: true }),
      "━━━━━━━━━━━━━━━━━━",
    ];
    if (!ev.hasRTRecord) {
      lines.push("• Chưa có dữ liệu Realtime hôm nay cho bạn.");
    } else {
      lines.push(`• DT Quy đổi: ${dinhDangSo(ev.dtQDRT)}${ev.targetRT > 0 ? ` / Target ${dinhDangSo(ev.targetRT)} (${dinhDangPhanTram(ev.ptHTRT)})` : ""}`);
      if (ev.dtThucRT > 0) lines.push(`• DT Thực: ${dinhDangSo(ev.dtThucRT)}`);
      lines.push(`• Số lượng / Bill: ${dinhDangSo(ev.slRT, 0)}`);
    }
    if (cleanCheer) {
      lines.push("━━━━━━━━━━━━━━━━━━", `🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
    }
    return lines.join("\n");
  }

  const lines = [
    `📊 KẾT QUẢ CÁ NHÂN${ev.ngayStr ? ` (${ev.ngayStr})` : ""}`,
    `👤 ${ev.hoTen} (${ev.maNV})${ev.tenSieuThi ? ` • ${ev.tenSieuThi}` : ""}`,
    formatRankLineOA(ev, { realtime: false }),
    "━━━━━━━━━━━━━━━━━━",
    "🔹 LŨY KẾ THÁNG:",
  ];
  if (!ev.hasLKRecord) {
    lines.push("• Chưa có dữ liệu lũy kế cho bạn.");
  } else {
    lines.push(`• DT Quy đổi: ${dinhDangSo(ev.dtQDLK)}${ev.targetLK > 0 ? ` / Target ${dinhDangSo(ev.targetLK)} (${dinhDangPhanTram(ev.ptHTLK)})` : ""}`);
    if (ev.dtThucLK > 0) lines.push(`• DT Thực: ${dinhDangSo(ev.dtThucLK)}`);
    lines.push(`• Số lượng / Bill: ${dinhDangSo(ev.slLK, 0)}`);
    if (ev.ptTraGop > 0) lines.push(`• Tỷ lệ Trả góp: ${dinhDangPhanTram(ev.ptTraGop)}`);
    if (ev.tongGioCong > 0) lines.push(`• Giờ công: ${dinhDangSo(ev.tongGioCong, 1)}h${ev.nangSuat > 0 ? ` • Năng suất: ${dinhDangSo(ev.nangSuat)}` : ""}`);
    if (ev.tongMon > 0) lines.push(`• Thi đua ngành hàng: ${ev.soMonDat}/${ev.tongMon} môn đạt`);
  }
  lines.push("", "⚡ REALTIME HÔM NAY:");
  if (!ev.hasRTRecord) {
    lines.push("• Chưa có số Realtime hôm nay.");
  } else {
    lines.push(`• DT Quy đổi: ${dinhDangSo(ev.dtQDRT)}${ev.targetRT > 0 ? ` / Target ${dinhDangSo(ev.targetRT)} (${dinhDangPhanTram(ev.ptHTRT)})` : ""}`);
    if (ev.dtThucRT > 0) lines.push(`• DT Thực: ${dinhDangSo(ev.dtThucRT)}`);
    lines.push(`• Số lượng / Bill: ${dinhDangSo(ev.slRT, 0)}`);
  }
  if (cleanCheer) {
    lines.push("━━━━━━━━━━━━━━━━━━", `🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
  }
  lines.push("━━━━━━━━━━━━━━━━━━", "💡 Gõ sk để xem ảnh Hồ sơ sức khỏe chi tiết của riêng bạn.");
  return lines.join("\n");
}

function formatMultiStorePersonalRevenueOA(storeContexts = [], { realtimeOnly = false, cheerText = "" } = {}) {
  if (!storeContexts.length) return "⚠️ Chưa có dữ liệu báo cáo trên hệ thống cho siêu thị của bạn.";
  if (storeContexts.length === 1) {
    const c = storeContexts[0];
    return formatStaffPersonalRevenueOA(c.duLieu, c.ngay, c.tenSieuThi, c.employee, {
      realtimeOnly,
      caiDat: c.caiDat,
      cheerText,
    });
  }

  const evals = storeContexts.map(c => c.evalInfo);
  const first = evals[0];
  const cleanCheer = String(cheerText || "").trim();
  const tongDTLK = evals.reduce((s, e) => s + e.dtQDLK, 0);
  const tongDTThucLK = evals.reduce((s, e) => s + e.dtThucLK, 0);
  const tongBillLK = evals.reduce((s, e) => s + e.slLK, 0);
  const tongGioCong = evals.reduce((s, e) => s + e.tongGioCong, 0);
  const tongDTRT = evals.reduce((s, e) => s + e.dtQDRT, 0);
  const tongBillRT = evals.reduce((s, e) => s + e.slRT, 0);

  if (realtimeOnly) {
    const lines = [
      `⚡ REALTIME CÁ NHÂN ĐA SIÊU THỊ (${evals.length} siêu thị)`,
      `👤 ${first.hoTen} (${first.maNV})`,
      "━━━━━━━━━━━━━━━━━━",
      `🌐 TỔNG REALTIME ${evals.length} SIÊU THỊ: ${dinhDangSo(tongDTRT)} (${dinhDangSo(tongBillRT, 0)} bill)`,
      "━━━━━━━━━━━━━━━━━━",
    ];
    evals.forEach((ev, idx) => {
      lines.push(`🏪 ${idx + 1}. ${ev.tenSieuThi || `Siêu thị ${idx + 1}`}${ev.ngayStr ? ` (${ev.ngayStr})` : ""}`);
      lines.push(`   ${formatRankLineOA(ev, { realtime: true })}`);
      if (!ev.hasRTRecord) lines.push("   • Chưa có số Realtime hôm nay.");
      else lines.push(`   • DT QĐ: ${dinhDangSo(ev.dtQDRT)}${ev.targetRT > 0 ? ` / ${dinhDangSo(ev.targetRT)} (${dinhDangPhanTram(ev.ptHTRT)})` : ""} • ${dinhDangSo(ev.slRT, 0)} bill`);
      if (idx < evals.length - 1) lines.push("");
    });
    if (cleanCheer) lines.push("━━━━━━━━━━━━━━━━━━", `🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
    return lines.join("\n").slice(0, 4900);
  }

  const lines = [
    `📊 KẾT QUẢ CÁ NHÂN ĐA SIÊU THỊ (${evals.length} siêu thị)`,
    `👤 ${first.hoTen} (${first.maNV})`,
    "━━━━━━━━━━━━━━━━━━",
    `🌐 TỔNG ĐÓNG GÓP ${evals.length} SIÊU THỊ:`,
    `• Tổng DT Quy đổi LK: ${dinhDangSo(tongDTLK)}${tongDTThucLK > 0 ? ` • DT Thực: ${dinhDangSo(tongDTThucLK)}` : ""}`,
    `• Tổng Số lượng / Bill LK: ${dinhDangSo(tongBillLK, 0)}${tongGioCong > 0 ? ` • Tổng Giờ công: ${dinhDangSo(tongGioCong, 1)}h` : ""}`,
    `• Tổng Realtime hôm nay: ${dinhDangSo(tongDTRT)} (${dinhDangSo(tongBillRT, 0)} bill)`,
    "━━━━━━━━━━━━━━━━━━",
  ];
  evals.forEach((ev, idx) => {
    lines.push(`🏪 ${idx + 1}. ${ev.tenSieuThi || `Siêu thị ${idx + 1}`}${ev.ngayStr ? ` (${ev.ngayStr})` : ""}`);
    lines.push(`   ${formatRankLineOA(ev, { realtime: false })}`);
    if (!ev.hasLKRecord) {
      lines.push("   • Lũy kế: Chưa có dữ liệu.");
    } else {
      const extras = [`${dinhDangSo(ev.slLK, 0)} bill`];
      if (ev.ptTraGop > 0) extras.push(`TG ${dinhDangPhanTram(ev.ptTraGop)}`);
      if (ev.tongGioCong > 0) extras.push(`${dinhDangSo(ev.tongGioCong, 1)}h`);
      if (ev.tongMon > 0) extras.push(`Thi đua ${ev.soMonDat}/${ev.tongMon} môn`);
      lines.push(`   • Lũy kế: DT QĐ ${dinhDangSo(ev.dtQDLK)}${ev.targetLK > 0 ? ` / ${dinhDangSo(ev.targetLK)} (${dinhDangPhanTram(ev.ptHTLK)})` : ""} • ${extras.join(" • ")}`);
    }
    if (!ev.hasRTRecord) lines.push("   • Realtime: Chưa có số hôm nay.");
    else lines.push(`   • Realtime: DT QĐ ${dinhDangSo(ev.dtQDRT)} • ${dinhDangSo(ev.slRT, 0)} bill`);
    if (idx < evals.length - 1) lines.push("");
  });
  if (cleanCheer) lines.push("━━━━━━━━━━━━━━━━━━", `🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
  lines.push("━━━━━━━━━━━━━━━━━━", "💡 Gõ sk để xem ảnh Hồ sơ sức khỏe từng siêu thị.");
  return lines.join("\n").slice(0, 4900);
}

const OA_CHEER_STYLE_LENSES = [
  "Bình luận viên bóng đá cuồng nhiệt (ví bảng xếp hạng ĐMX như giải Ngoại Hạng, đua vô địch và trụ hạng phút 90)",
  "Game thủ leo rank eSports (ví doanh số như leo rank Thách Đấu, gánh team và tránh chuỗi thua rớt xuống Đồng Đoàn)",
  "Kiếm hiệp võ lâm Kim Dung phiên bản Điện Máy Xanh (cao thủ đại hội võ lâm, tuyệt kỹ chốt đơn Tivi - Tủ lạnh)",
  "Táo Quân chầu trời cuối năm (Nam Tào - Bắc Đẩu cầm sổ thiên đình soi KPI doanh thu quy đổi cực duyên)",
  "Bác sĩ chuyên khoa Sức Khỏe Doanh Số ĐMX (bắt mạch KPI, đo huyết áp quy đổi, kê toa vitamin chốt bill)",
  "Đua xe F1 trên đường đua siêu thị (bật DRS tăng tốc ở khúc cua cuối, coi chừng đối thủ sau lưng vượt mặt)",
  "Bản tin Dự báo thời tiết siêu thị ĐMX (đỉnh bảng nắng ấm rực rỡ, giữa bảng gió lốc sát vùng áp thấp Bottom)",
  "Thần Tài - Ông Địa vi hành quầy Điện Máy (nhả vía khách chốt combo Tivi - Máy giặt - Gia dụng ầm ầm)",
  "Huấn luyện viên Gym & Thể hình KPI (gánh tạ doanh số, lên cơ bắp quy đổi, đốt mỡ các môn còn yếu)",
  "Thuyền trưởng hải tặc săn kho báu Target (cưỡi sóng lớn ra khơi, tránh vùng xoáy nước Bottom)",
  "MC Rap Việt thả nhịp gieo vần nhẹ bắt tai, vừa hài hước vừa truyền lửa máu chiến cho dân sale ĐMX",
  "Đạo diễn phim hành động bom tấn (nhiệm vụ bất khả thi trên sàn bán hàng, cắt dây bom doanh số đúng giờ vàng)",
  "Đầu bếp MasterChef Điện Máy Xanh (nêm gia vị trả góp, xào nấu đơn bán kèm thơm phức cả siêu thị)",
  "Trung tâm điều khiển tên lửa NASA (phóng tàu lên quỹ đạo Top đầu hay bị lực hút hố đen Bottom kéo tụt)",
  "Thầy phong thủy vui tính xem quẻ mở hàng (phán vận khí chốt đơn, chỉ hướng đón khách sộp tại siêu thị)",
  "Nhà leo núi chinh phục đỉnh Everest ĐMX (cắm cờ đỉnh Top đầu, cẩn thận sườn dốc trơn trượt về vùng Bottom)",
  "Cuộc thi Đường Lên Đỉnh Olympia (bấm chuông Vượt chướng ngại vật, Tăng tốc ngoạn mục về đích)",
  "Phóng viên chiến trường trực tiếp tại quầy thu ngân ĐMX (tường thuật nóng không khí chốt bill từng giờ)",
];

const OA_CHEER_FORMATS = [
  { key: "vanxuoi", instruction: "ĐỊNH DẠNG VĂN XUÔI TẤU HÀI: Viết 2-3 câu tự nhiên, duyên dáng, nhịp nhanh, pha trò cực mặn đúng chất dân sale ĐMX." },
  { key: "tho", instruction: "ĐỊNH DẠNG THƠ CHẾ / LỤC BÁT HÀI HƯỚC: Viết đúng 4 dòng thơ ngắn (lục bát hoặc 4 câu 5-7 chữ gieo vần mượt, xuống dòng từng câu) lồng ghép tên, hạng và môn thi đua." },
  { key: "boique", instruction: "ĐỊNH DẠNG GIEO QUẺ CHỐT ĐƠN HÔM NAY: Mở đầu bằng tên Quẻ vui (Quẻ Thượng Cát / Quẻ Nhấn Ga Vượt Đèo / Quẻ Lò Xo Bật Nóc), phán vận chốt đơn cực hài và chốt 1 'Môn hộ mệnh' cụ thể." },
  { key: "breaking", instruction: "ĐỊNH DẠNG BREAKING NEWS / RADIO NỘI BỘ ĐMX: Giật tít nóng hổi kiểu thời sự trực tiếp tại quầy thu ngân rồi bình luận hài hước 1-2 câu sắc bén." },
  { key: "nhiemvu", instruction: "ĐỊNH DẠNG NHIỆM VỤ MINI-QUEST TRONG CA: Giọng game nhập vai giao 1 nhiệm vụ cụ thể siêu thực tế (ưu tiên môn sắp cán đích hoặc khoảng cách bậc) kèm phần thưởng tinh thần hài hước." },
  { key: "danhhieu", instruction: "ĐỊNH DẠNG PHONG DANH HIỆU & TRAO GIẢI VUI: Đặt 1 biệt danh hài hước gắn với môn tủ hoặc phong độ hiện tại rồi tung 1-2 câu truyền lửa cực chất." },
];

const OA_CHEER_OPENINGS = [
  "Mở đầu bằng câu cảm thán gọi tên nhân viên thật bất ngờ và hài hước",
  "Mở đầu bằng một hình ảnh so sánh / ẩn dụ lầy lội ngay câu đầu tiên",
  "Mở đầu bằng cách đọc vang vị trí xếp hạng như bản tin nóng gay cấn",
  "Mở đầu bằng một câu hỏi tu từ dí dỏm khiến nhân viên bật cười",
  "Mở đầu bằng lời phán vui như bắt mạch / xem quẻ doanh số chuẩn không cần chỉnh",
  "Mở đầu bằng âm thanh tượng thanh sôi động (Ting ting, Báo động vui, Loa loa...)",
];

const oaRecentStaffCheerHistory = new Map();
let oaCheerTableReady = false;

function getVietnamTimeContextOA(now = new Date()) {
  const vn = new Date(now.getTime() + 7 * 3600 * 1000);
  const hour = vn.getUTCHours();
  const day = vn.getUTCDate();
  const dow = vn.getUTCDay();
  const slot =
    hour >= 5 && hour < 11
      ? "Ca sáng mở hàng (nhả vía khai trương, săn bill đầu ngày)"
      : hour >= 11 && hour < 17
        ? "Ca trưa - chiều cao điểm (giữ nhiệt, đón sóng khách chiều)"
        : hour >= 17 && hour < 23
          ? "Ca tối phút bù giờ (khung giờ vàng nước rút chốt sổ)"
          : "Khung giờ đêm khuya (cú đêm soi KPI chuẩn bị ca mai)";
  const weekend = dow === 0 || dow === 6 ? "CUỐI TUẦN (khách đông, thời điểm vàng săn đơn lớn)" : "";
  const monthPhase =
    day <= 5
      ? "Đầu tháng (chạy đà mở bát)"
      : day >= 24
        ? "Tuần nước rút CUỐI THÁNG (chung kết tháng, từng đơn đều quý như vàng)"
        : "Giữa tháng (tăng tốc giữ nhịp & vá các môn thi đua)";
  return [slot, weekend, monthPhase].filter(Boolean).join(" • ");
}

async function loadStaffCheerHistoryOA(env, maKey) {
  const fallbackMem = () => {
    let h = oaRecentStaffCheerHistory.get(maKey);
    if (!h) {
      h = { styles: [], formats: [], hooks: [], fb: [], texts: [], snapshots: {}, prepared: {} };
      oaRecentStaffCheerHistory.set(maKey, h);
    }
    if (!Array.isArray(h.formats)) h.formats = [];
    if (!Array.isArray(h.hooks)) h.hooks = [];
    if (!h.snapshots || typeof h.snapshots !== "object") h.snapshots = {};
    if (!h.prepared || typeof h.prepared !== "object") h.prepared = {};
    return h;
  };
  if (!env?.DB || !maKey || maKey === "ANON") return fallbackMem();
  try {
    if (!oaCheerTableReady) {
      await env.DB.prepare(
        "CREATE TABLE IF NOT EXISTS dmx_ai_cheer_history (ma_nv TEXT PRIMARY KEY, state_json TEXT NOT NULL, updated_at TEXT NOT NULL)"
      ).run();
      oaCheerTableReady = true;
    }
    const row = await env.DB.prepare("SELECT state_json FROM dmx_ai_cheer_history WHERE ma_nv = ?").bind(maKey).first();
    if (row?.state_json) {
      const parsed = JSON.parse(row.state_json);
      const h = {
        styles: Array.isArray(parsed?.styles) ? parsed.styles.slice(-18) : [],
        formats: Array.isArray(parsed?.formats) ? parsed.formats.slice(-6) : [],
        hooks: Array.isArray(parsed?.hooks) ? parsed.hooks.slice(-6) : [],
        fb: Array.isArray(parsed?.fb) ? parsed.fb.slice(-8) : [],
        texts: Array.isArray(parsed?.texts) ? parsed.texts.slice(-6) : [],
        snapshots: parsed?.snapshots && typeof parsed.snapshots === "object" ? parsed.snapshots : {},
        prepared: parsed?.prepared && typeof parsed.prepared === "object" ? parsed.prepared : {},
      };
      oaRecentStaffCheerHistory.set(maKey, h);
      return h;
    }
  } catch {
    // Bỏ qua lỗi D1 mock/schema và dùng bộ nhớ đệm
  }
  return fallbackMem();
}

async function saveStaffCheerHistoryOA(env, maKey, hist) {
  oaRecentStaffCheerHistory.set(maKey, hist);
  if (!env?.DB || !maKey || maKey === "ANON") return;
  try {
    if (!oaCheerTableReady) {
      await env.DB.prepare(
        "CREATE TABLE IF NOT EXISTS dmx_ai_cheer_history (ma_nv TEXT PRIMARY KEY, state_json TEXT NOT NULL, updated_at TEXT NOT NULL)"
      ).run();
      oaCheerTableReady = true;
    }
    const payload = JSON.stringify({
      styles: (hist.styles || []).slice(-18),
      formats: (hist.formats || []).slice(-6),
      hooks: (hist.hooks || []).slice(-6),
      fb: (hist.fb || []).slice(-8),
      texts: (hist.texts || []).slice(-6),
      snapshots: hist.snapshots || {},
      prepared: hist.prepared && typeof hist.prepared === "object" ? hist.prepared : {},
    });
    await env.DB.prepare(
      "INSERT INTO dmx_ai_cheer_history (ma_nv, state_json, updated_at) VALUES (?, ?, ?) ON CONFLICT(ma_nv) DO UPDATE SET state_json = excluded.state_json, updated_at = excluded.updated_at"
    )
      .bind(maKey, payload, new Date().toISOString())
      .run();
  } catch {
    // Bỏ qua lỗi D1 để không ảnh hưởng phản hồi bot
  }
}

function computeDeltasOA(evals, hist, realtime = false) {
  return evals.map(ev => {
    const storeKey = ev.tenSieuThi || "DEFAULT";
    const prev = hist.snapshots?.[storeKey] || null;
    const useRT = realtime && ev.hasAnyRealtime;
    const curRank = useRT ? ev.rankRT : ev.rankLK;
    const curTier = useRT ? ev.tierRT : ev.tierLK;
    const curDt = useRT ? ev.dtQDRT : ev.dtQDLK;
    const curMon = Number(ev.soMonDat || 0);
    const curNgay = String(ev.ngayStr || "");

    let rankDelta = 0, dtDelta = 0, monDelta = 0, escapedBottom = false, enteredTop = false;
    let topStreak = curTier === "top" ? 1 : 0;
    if (prev) {
      const prevRank = useRT ? Number(prev.rankRT || 0) : Number(prev.rankLK || 0);
      const prevTier = useRT ? prev.tierRT : prev.tierLK;
      const prevDt = useRT ? Number(prev.dtQDRT || 0) : Number(prev.dtQDLK || 0);
      if (prevRank > 0 && curRank > 0) rankDelta = prevRank - curRank;
      if (curDt > prevDt + 0.5) dtDelta = Math.round((curDt - prevDt) * 10) / 10;
      if (!useRT && curMon > Number(prev.soMonDat || 0)) monDelta = curMon - Number(prev.soMonDat || 0);
      escapedBottom = prevTier === "bottom" && curTier !== "bottom";
      enteredTop = prevTier !== "top" && curTier === "top";
      if (curTier === "top") {
        const prevStreak = Number(prev.topStreak || 0);
        topStreak = prev.ngay && curNgay && prev.ngay !== curNgay ? prevStreak + 1 : Math.max(1, prevStreak);
      }
    }
    return { storeKey, rankDelta, dtDelta, monDelta, escapedBottom, enteredTop, topStreak };
  });
}

function updateSnapshotsOA(hist, evals, deltas) {
  if (!hist.snapshots) hist.snapshots = {};
  evals.forEach((ev, idx) => {
    const d = deltas[idx] || {};
    const storeKey = ev.tenSieuThi || "DEFAULT";
    hist.snapshots[storeKey] = {
      rankLK: ev.rankLK,
      rankRT: ev.rankRT,
      tierLK: ev.tierLK,
      tierRT: ev.tierRT,
      dtQDLK: Math.round(Number(ev.dtQDLK || 0) * 100) / 100,
      dtQDRT: Math.round(Number(ev.dtQDRT || 0) * 100) / 100,
      soMonDat: Number(ev.soMonDat || 0),
      ngay: String(ev.ngayStr || ""),
      topStreak: Number(d.topStreak || 0),
    };
  });
}

function shortGivenNameOA(hoTen) {
  const parts = String(hoTen || "").trim().split(/\s+/).filter(Boolean);
  return parts.length ? parts[parts.length - 1] : "bạn";
}

function pickFreshIdxOA(total, used = []) {
  const usedSet = new Set(used);
  const avail = [];
  for (let i = 0; i < total; i++) if (!usedSet.has(i)) avail.push(i);
  if (avail.length) return avail[Math.floor(Math.random() * avail.length)];
  const lastUsed = used.length ? used[used.length - 1] : -1;
  const fresh = [];
  for (let i = 0; i < total; i++) if (i !== lastUsed || total <= 1) fresh.push(i);
  return fresh[Math.floor(Math.random() * fresh.length)];
}

function pushCycleOA(arr, idx, cycleSize) {
  const list = Array.isArray(arr) ? arr : [];
  if (list.length >= cycleSize || list.includes(idx)) return [idx];
  return [...list, idx];
}

function subjectHintOA(ev) {
  const ganDat = Array.isArray(ev?.monGanDat) && ev.monGanDat[0];
  if (ganDat) return ` (môn dễ ăn nhất là ${ganDat.ten} đang ${Math.round(ganDat.pt)}%, nhích nhẹ là cán đích 100%!)`;
  const yeu = Array.isArray(ev?.monYeuNhat) && ev.monYeuNhat[0];
  if (yeu) return ` (nhớ ghé đánh thức môn ${yeu} nha!)`;
  return "";
}

function buildFallbackCheerOA(evals, realtime, hist, deltas = []) {
  const first = evals[0];
  const ten = shortGivenNameOA(first.hoTen);
  if (evals.length > 1) {
    const sum = evals.map(ev => {
      const r = realtime && ev.hasAnyRealtime ? ev.rankRT : ev.rankLK;
      const t = realtime && ev.hasAnyRealtime ? ev.tierRT : ev.tierLK;
      const st = ev.tenSieuThi || "Siêu thị";
      if (t === "top") return `${st} giữ Hạng ${r}/${ev.totalStaff} (Top đầu)`;
      if (t === "middle") return `${st} đứng Hạng ${r}/${ev.totalStaff} (cách Top đầu ${realtime && ev.hasAnyRealtime ? ev.ranksToTopRT : ev.ranksToTopLK} bậc, sát Bottom ${realtime && ev.hasAnyRealtime ? ev.ranksAboveBottomRT : ev.ranksAboveBottomLK} bậc)`;
      return `${st} tạm đứng Hạng ${r}/${ev.totalStaff} (nhóm cuối)`;
    });
    const hasMid = evals.some(e => (realtime && e.hasAnyRealtime ? e.tierRT : e.tierLK) === "middle");
    const hasBot = evals.some(e => (realtime && e.hasAnyRealtime ? e.tierRT : e.tierLK) === "bottom");
    const templates = [
      `Phân thân chi thuật chuẩn Điện Máy Xanh gọi tên ${ten}: ${sum.join("; ")}! ${hasMid ? "Mặt trận nào đang lơ lửng giữa bảng thì đạp ga leo thẳng lên Top đầu ngay nha, chứ nhóm Bottom đang phả hơi nóng sát gót chân rồi đó!" : hasBot ? "Truyền ngay 200% vía chốt đơn phủ đều mọi mặt trận để bật lò xo thoát vùng đèn đỏ nào! 🚀🔥" : "Đi tới đâu gánh team tới đó thế này thì cuối tháng đếm thưởng mỏi tay nha chiến thần! 🏆😂"}`,
      `Radar đa siêu thị bắt sóng ${ten}: ${sum.join(" • ")}! ${hasMid ? "Đứng giữa bảng nghe tưởng êm nhưng sẩy chân một ca là trượt thẳng xuống hố Bottom đó nha, chốt liền vài combo Tivi - Tủ lạnh xông lên Top đầu cho chắc cú! ⚡😆" : hasBot ? "Đáy bảng chỉ là bệ phóng lấy đà thôi, mở hàng vài đơn trả góp lật kèo ngoạn mục luôn nhé! 💪✨" : "Sân nào cũng rực sáng trên đỉnh bảng, giữ chắc ngai vàng đừng cho ai soán ngôi nha! 👑🎉"}`,
      `Táo Quân ĐMX soi sổ thấy ${ten} chinh chiến ${evals.length} siêu thị: ${sum.join(" | ")}! ${hasMid || hasBot ? "Nơi nào chưa lên Top đầu thì săn ngay khách sộp bứt tốc lên đỉnh, quyết không để vùng nguy hiểm Bottom níu áo nha! 🏎️🔥" : "Đỉnh của chóp trên mọi mặt trận, xứng danh idol chốt bill Điện Máy Xanh! 🥳👏"}`,
    ];
    const idx = pickFreshIdxOA(templates.length, hist.fb);
    hist.fb.push(idx);
    if (hist.fb.length > 8) hist.fb.shift();
    updateSnapshotsOA(hist, evals, deltas);
    return templates[idx];
  }

  const ev = first;
  const d0 = deltas[0] || {};
  const useRT = realtime && ev.hasAnyRealtime;
  const rank = useRT ? ev.rankRT : ev.rankLK;
  const total = ev.totalStaff;
  const tier = useRT ? ev.tierRT : ev.tierLK;
  const toTop = useRT ? ev.ranksToTopRT : ev.ranksToTopLK;
  const aboveBot = useRT ? ev.ranksAboveBottomRT : ev.ranksAboveBottomLK;
  const escapeBot = Math.max(1, useRT ? ev.ranksToEscapeBottomRT : ev.ranksToEscapeBottomLK);
  const stLabel = ev.tenSieuThi ? ` tại ${ev.tenSieuThi}` : "";
  const sHint = subjectHintOA(ev);
  const dPrefix = d0.escapedBottom
    ? `🎉 CHẤN ĐỘNG! ${ten} vừa thoát nhóm Bottom ngoạn mục! `
    : d0.rankDelta >= 2
      ? `🚀 Bứt tốc kinh hoàng: ${ten} vừa nhảy vọt +${d0.rankDelta} bậc! `
      : "";

  let bank;
  if (tier === "top") {
    bank = [
      `${dPrefix}Ối giồi ôi chiến thần ${ten} đang chễm chệ Hạng ${rank}/${total}${stLabel}! Đề nghị siêu thị kiểm tra xem lưng ${ten} gánh team có mỏi không, nhớ giữ chặt ngai vàng kẻo anh em phía sau đang mài dao phục kích nha!${sHint} 👑😂`,
      `🔮 Quẻ Thượng Cát gọi tên ${ten} (Hạng ${rank}/${total}${stLabel}): Vận chốt đơn đang đỏ rực như son! Khách gặp ${ten} là tự nguyện gật đầu quẹt thẻ, giữ vững phong độ đừng để đội sau lật kèo nhé! ✨🏆`,
      `📜 Thơ tặng ${ten} (Hạng ${rank}/${total}${stLabel}):\nĐứng trên đỉnh bảng gió vi vu,\nChốt đơn tới tấp khách mê tít mù.\nGiữ vững ngai vàng đừng lơ là,\nCuối tháng đếm thưởng cười ha ha! 👑🔥`,
      `${dPrefix}VAR xác nhận ${ten} đang bay cao ở Hạng ${rank}/${total}${stLabel} cực kỳ uy tín! Tivi, Tủ lạnh qua tay ${ten} cứ gọi là bay vèo vèo, nhớ đạp thêm ga bỏ xa đội bám đuổi phía sau luôn nha! ⚽🥳`,
      `🎯 Nhiệm vụ VIP của ${ten} (Hạng ${rank}/${total}${stLabel}): Bảo vệ ngai vàng Top đầu và dọn nốt các môn thi đua${sHint} để lên hàng huyền thoại siêu thị nha! 🚀💰`,
      `Thần Tài ghé${stLabel} phải ngả mũ trước phong độ Hạng ${rank}/${total} của ${ten}! Giữ vững tay lái ở nhóm Top đầu đến hết tháng để đếm thưởng mỏi tay nhé idol! 💰✨`,
    ];
  } else if (tier === "middle") {
    bank = [
      `${dPrefix}Báo động vui cho ${ten}: đứng Hạng ${rank}/${total}${stLabel} nhìn tưởng an toàn nhưng chỉ còn cách "hố tử thần Bottom" đúng ${aboveBot} bậc thôi đó! Nhích thêm ${toTop} bậc xông thẳng lên Top đầu ngồi cho sang nha!${sHint} ⚡😂`,
      `🔮 Quẻ Nhấn Ga Vượt Đèo cho ${ten} (Hạng ${rank}/${total}${stLabel}): Phía trên cách Top đầu có ${toTop} bậc mà sau lưng vùng áp thấp Bottom chỉ cách ${aboveBot} bậc! Chốt ngay 1-2 đơn ngon${sHint} để bay lên ghế VIP! 🏎️🔥`,
      `📜 Thơ cảnh báo vui gửi ${ten} (Hạng ${rank}/${total}${stLabel}):\nGiữa bảng lơ lửng tưởng là êm,\nSau lưng Bottom sát gót thêm ${aboveBot} bậc!\nNhích nhẹ ${toTop} bậc leo lên đỉnh,\nChốt bill rực rỡ hết phần thiên hạ! ⚡😆`,
      `🎯 Mini-Quest ca này của ${ten} (Hạng ${rank}/${total}${stLabel}): Vượt ${toTop} bậc lên Top đầu trước khi nhóm Bottom (cách đúng ${aboveBot} bậc) kịp kéo áo!${sHint} Bật mode săn khách sộp thôi! 🎮🔥`,
      `Bác sĩ KPI bắt mạch ${ten} (Hạng ${rank}/${total}${stLabel}): đứng dạo mát giữa bảng nguy hiểm lắm vì nhóm Bottom đang phả hơi nóng cách gót chân có ${aboveBot} bậc! Kê đơn chốt gấp combo trả góp vượt ${toTop} bậc gia nhập hội Top đầu nha! 🩺😆`,
      `Alo ${ten} ơi, đứng ở Hạng ${rank}/${total}${stLabel} giống như đứng trên thang cuốn trôi ngược vậy — đứng yên là tụt ${aboveBot} bậc xuống nhóm Bottom liền! Guồng chân chạy nước rút vượt ${toTop} bậc giành ghế VIP Top đầu ngay thôi! 🏃‍♂️💨`,
    ];
  } else {
    bank = [
      `Đừng lo nha ${ten} ơi, Hạng ${rank}/${total}${stLabel} hiện tại chỉ là thế "lò xo nén sát đất chờ bật tung nóc" thôi! Chỉ cần vượt ${escapeBot} bậc là thoát ngay vùng đèn đỏ${sHint}, ra quầy nở nụ cười tỏa nắng lụm liền đơn mở màn lật kèo nào! 🌱🚀`,
      `🔮 Quẻ Lò Xo Bật Nóc cho ${ten} (Hạng ${rank}/${total}${stLabel}): Đáy bảng hôm nay là bệ phóng ngày mai! Vượt nhẹ ${escapeBot} bậc là rời vùng đèn đỏ${sHint}, Thần Tài đang dẫn khách sộp tới quầy rồi đó! ✨🍀`,
      `📜 Thơ tiếp sức cho ${ten} (Hạng ${rank}/${total}${stLabel}):\nNén đà một chút chẳng hề chi,\nLò xo bật mạnh sợ điều gì!\nVượt ${escapeBot} bậc thôi là thoát hiểm,\nMở bát đơn to sáng rực kỳ! 💪😄`,
      `🎯 Nhiệm vụ Lật Kèo của ${ten} (Hạng ${rank}/${total}${stLabel}): Săn ngay 1-2 bill ngon${sHint} để nhảy vọt ${escapeBot} bậc chia tay nhóm cuối bảng! Phim hay luôn chờ cú comeback phút chót! ⚽🌟`,
      `Bác sĩ tinh thần ĐMX gửi 1000 viên vitamin may mắn tới ${ten} (Hạng ${rank}/${total}${stLabel})! Chốt ngọt 1-2 bill hôm nay là bứt ${escapeBot} bậc chia tay khu vực Bottom cái rẹt, cố lên chiến binh! 🩺🔥`,
      `Thần Tài nhắn riêng cho ${ten}${stLabel}: "Đang mang khách sộp tới quầy đây, đừng nản!". Hạng ${rank}/${total} hôm nay chỉ là bước lấy đà để tung cú comeback chấn động vượt ${escapeBot} bậc thoát hiểm ngoạn mục nha! ✨🍀`,
    ];
  }
  const idx = pickFreshIdxOA(bank.length, hist.fb);
  hist.fb.push(idx);
  if (hist.fb.length > 8) hist.fb.shift();
  updateSnapshotsOA(hist, evals, deltas);
  return bank[idx];
}

async function generateStaffRankCheerOA(env, storeContexts = [], commandKey = "dt") {
  if (!storeContexts.length) return "";
  const evals = storeContexts.map(c => c.evalInfo);
  const first = evals[0];
  const realtime = commandKey === "rt" || commandKey === "nvrealtime";
  const maKey = first.maTarget || "ANON";
  const mode = realtime ? "rt" : "lk";
  const hist = await loadStaffCheerHistoryOA(env, maKey);
  const deltas = computeDeltasOA(evals, hist, realtime);

  // Ưu tiên trả NGAY từ câu VPS đã tiền sinh sẵn trong D1 (không phải chờ Gemini)
  const prep = hist.prepared?.[mode];
  if (prep?.text && Date.now() - Number(prep.createdAt || 0) < 12 * 3600 * 1000) {
    delete hist.prepared[mode];
    if (Number.isInteger(prep.styleIdx)) hist.styles = pushCycleOA(hist.styles, prep.styleIdx, OA_CHEER_STYLE_LENSES.length);
    if (Number.isInteger(prep.formatIdx)) hist.formats = pushCycleOA(hist.formats, prep.formatIdx, OA_CHEER_FORMATS.length);
    if (Number.isInteger(prep.hookIdx)) hist.hooks = pushCycleOA(hist.hooks, prep.hookIdx, OA_CHEER_OPENINGS.length);
    hist.texts = [...(hist.texts || []), prep.text].slice(-6);
    updateSnapshotsOA(hist, evals, deltas);
    await saveStaffCheerHistoryOA(env, maKey, hist);
    return prep.text;
  }

  const ownerIds = [...new Set(storeContexts.map(c => c.nguoiDungId).filter(Boolean))];
  const geminiKeys = [];
  for (const uid of ownerIds) {
    const ks = await loadUserGeminiKeys(env, uid);
    for (const k of ks) if (!geminiKeys.includes(k)) geminiKeys.push(k);
  }
  if (!geminiKeys.length) {
    const fb = buildFallbackCheerOA(evals, realtime, hist, deltas);
    await saveStaffCheerHistoryOA(env, maKey, hist);
    return fb;
  }

  const styleIdx = pickFreshIdxOA(OA_CHEER_STYLE_LENSES.length, hist.styles);
  const formatIdx = pickFreshIdxOA(OA_CHEER_FORMATS.length, hist.formats);
  const hookIdx = pickFreshIdxOA(OA_CHEER_OPENINGS.length, hist.hooks);
  const tenGoi = shortGivenNameOA(first.hoTen);

  const systemInstruction = [
    `Bạn là "Trợ lý AI Truyền Lửa & Tấu Hài" cực duyên dáng, mặn mà và thông minh của nội bộ siêu thị Điện Máy Xanh (ĐMX).`,
    `Nhiệm vụ: Dựa vào vị trí xếp hạng, biến động gần đây và chi tiết các môn thi đua của CHÍNH nhân viên vừa tra cứu, hãy viết ĐÚNG MỘT lời nhắn ngắn gọn (45-105 từ, tối đa 460 ký tự), tiếng Việt tự nhiên, cực hài hước chất dân sale Điện Máy Xanh, có 2-4 emoji sinh động.`,
    `QUY TẮC BẮT BUỘC THEO VỊ TRÍ XẾP HẠNG:`,
    `1. Nếu thuộc NHÓM TOP ĐẦU (TOP): Phải BIỂU DƯƠNG nồng nhiệt, khen ngợi cực hài hước đẳng cấp chiến thần chốt đơn, nhắc vui giữ vững ngôi cao kẻo đồng đội phía sau soán ngôi.`,
    `2. Nếu thuộc NHÓM Ở GIỮA (MIDDLE): BẮT BUỘC có đủ CẢ 2 VẾ hài hước: (a) Khuyên nhủ & xúi bứt tốc vươn lên Top đầu (nêu số bậc/doanh thu hoặc môn sắp cán đích), VÀ (b) CẢNH BÁO hài hước nhưng giật mình rằng họ đang đứng chênh vênh sát mép vực, sắp trượt chân rơi vào nhóm Bottom tới nơi rồi (dựa vào số bậc ít ỏi cách nhóm Bottom)!`,
    `3. Nếu thuộc NHÓM CUỐI BẢNG (BOTTOM): Phải KHÍCH LỆ, động viên ấm áp mà cực hài hước, truyền lửa tích cực để họ "bật lò xo lật kèo thoát Bottom" (TUYỆT ĐỐI không chê bai nặng lời hay làm nản lòng).`,
    `4. TẬN DỤNG DỮ LIỆU THI ĐUA MÔN & BIẾN ĐỘNG: Có biến động tăng/tụt bậc hay chuỗi Top thì chọc/khen ngay. Có "Môn sắp cán đích (65%-99%)" thì ưu tiên gợi ý đẩy môn đó vì dễ ăn nhất; có "Môn tủ (>=100%)" thì khen trúng phóc; có "Môn đang ngủ quên" thì nhắc vui nhẹ.`,
    `5. Nếu đóng góp ở NHIỀU SIÊU THỊ: Nhận xét hài hước kết hợp vị thế của nhân viên ở từng siêu thị.`,
    `6. Không dùng dấu ** Markdown hay tiêu đề thừa, trả về trực tiếp lời nhắn (được phép xuống dòng nếu viết thơ 4 câu).`,
  ].join("\n");

  const storeDesc = evals.map((ev, idx) => {
    const d = deltas[idx] || {};
    const useRT = realtime && ev.hasAnyRealtime;
    const rank = useRT ? ev.rankRT : ev.rankLK;
    const tier = useRT ? ev.tierRT : ev.tierLK;
    const toTop = useRT ? ev.ranksToTopRT : ev.ranksToTopLK;
    const aboveBot = useRT ? ev.ranksAboveBottomRT : ev.ranksAboveBottomLK;
    const escSteps = useRT ? ev.ranksToEscapeBottomRT : ev.ranksToEscapeBottomLK;
    const rows = [
      `- Siêu thị ${idx + 1}: ${ev.tenSieuThi || `Siêu thị #${idx + 1}`}`,
      `  + Chế độ: ${useRT ? "Realtime hôm nay" : "Lũy kế tháng"} (${commandKey})`,
      `  + Hạng: ${rank}/${ev.totalStaff} -> ${tier === "top" ? "TOP ĐẦU (BIỂU DƯƠNG)" : tier === "middle" ? "TOP GIỮA (KHUYÊN VƯƠN LÊN TOP ĐẦU + CẢNH BÁO SẮP RƠI VÀO BOTTOM)" : "TOP CUỐI / BOTTOM (KHÍCH LỆ)"}`,
      `  + DT Quy đổi: ${dinhDangSo(useRT ? ev.dtQDRT : ev.dtQDLK)} tr${!useRT && ev.ptHTLK > 0 ? ` (${dinhDangPhanTram(ev.ptHTLK)} target)` : ""}${ev.ptTraGop > 0 ? `, Trả góp: ${dinhDangPhanTram(ev.ptTraGop)}` : ""}, Điểm SK: ${dinhDangPhanTram(ev.diemSucKhoe)} (${ev.mucSucKhoe})${ev.tongMon > 0 ? `, đạt ${ev.soMonDat}/${ev.tongMon} môn` : ""}`,
    ];
    if (Array.isArray(ev.monManhNhat) && ev.monManhNhat.length) {
      rows.push(`  + Môn tủ / Sở trường (>=100%): ${ev.monManhNhat.map(m => `${m.ten} (${Math.round(m.pt)}%)`).join(", ")}`);
    }
    if (Array.isArray(ev.monGanDat) && ev.monGanDat.length) {
      rows.push(`  + Môn SẮP CÁN ĐÍCH (kèo dễ ăn nhất, ưu tiên gợi ý đẩy): ${ev.monGanDat.map(m => `${m.ten} (${Math.round(m.pt)}%)`).join(", ")}`);
    }
    if (Array.isArray(ev.monYeuChiTiet) && ev.monYeuChiTiet.length) {
      rows.push(`  + Môn đang ngủ quên / còn yếu: ${ev.monYeuChiTiet.map(m => `${m.ten} (${Math.round(m.pt)}%)`).join(", ")}`);
    }
    const deltaNotes = [];
    if (d.escapedBottom) deltaNotes.push("VỪA THOÁT NHÓM BOTTOM ngoạn mục!");
    if (d.enteredTop) deltaNotes.push("VỪA LỌT TOP ĐẦU!");
    if (d.rankDelta > 0) deltaNotes.push(`vừa nhảy +${d.rankDelta} bậc`);
    else if (d.rankDelta < 0) deltaNotes.push(`vừa tụt ${Math.abs(d.rankDelta)} bậc`);
    if (d.dtDelta > 0) deltaNotes.push(`vừa chốt thêm +${d.dtDelta} tr QĐ`);
    if (d.monDelta > 0) deltaNotes.push(`vừa cán đích thêm +${d.monDelta} môn`);
    if (d.topStreak >= 2) deltaNotes.push(`đang giữ chuỗi ${d.topStreak} ngày Top đầu`);
    if (deltaNotes.length) rows.push(`  + Diễn biến nóng: ${deltaNotes.join("; ")}`);

    if (tier === "middle") {
      rows.push(`  + Cách Top đầu ${toTop} bậc${!useRT && ev.approxGapToTopLK > 0 ? ` (~${ev.approxGapToTopLK} tr QĐ)` : ""}; chỉ còn cách nhóm Bottom đúng ${aboveBot} bậc!`);
    } else if (tier === "bottom") {
      rows.push(`  + Chỉ cần vượt ${Math.max(1, escSteps)} bậc là thoát khỏi vùng đèn đỏ Bottom.`);
    }
    return rows.join("\n");
  });

  const promptLines = [
    `Nhân viên: ${first.hoTen} (gọi thân mật là "${tenGoi}").`,
    `Bối cảnh thời điểm: ${getVietnamTimeContextOA()}.`,
    ...storeDesc,
    `Phong cách hài hước bắt buộc lần này (#${Math.floor(100000 + Math.random() * 900000)}): ${OA_CHEER_STYLE_LENSES[styleIdx]}.`,
    `${OA_CHEER_FORMATS[formatIdx].instruction}`,
    `Cách mở đầu: ${OA_CHEER_OPENINGS[hookIdx]}.`,
  ];
  if (hist.texts.length > 0) {
    promptLines.push(
      `CÁC CÂU ĐÃ GỬI TRƯỚC ĐÓ (CẤM LẶP LẠI Ý TƯỞNG, VÍ VON HAY CÂU CHỮ):`,
      ...hist.texts.slice(-4).map((t, i) => `[${i + 1}] "${t}"`)
    );
  }

  for (let mIdx = 0; mIdx < FB_GEMINI_MODELS.length; mIdx++) {
    const { model, thinking } = FB_GEMINI_MODELS[mIdx];
    for (let kIdx = 0; kIdx < Math.min(2, geminiKeys.length); kIdx++) {
      const apiKey = geminiKeys[(mIdx + kIdx + styleIdx) % geminiKeys.length];
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 6500);
      try {
        const res = await fetch(
          `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
          {
            method: "POST",
            headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
            body: JSON.stringify({
              systemInstruction: { parts: [{ text: systemInstruction }] },
              contents: [{ role: "user", parts: [{ text: promptLines.join("\n") }] }],
              generationConfig: { temperature: 1.0, topP: 0.95, maxOutputTokens: 380, thinkingConfig: thinking },
            }),
            signal: controller.signal,
          }
        );
        clearTimeout(timer);
        if (!res.ok) {
          if (res.status === 404 || res.status >= 500) break;
          continue;
        }
        const data = await res.json();
        const parts = data?.candidates?.[0]?.content?.parts || [];
        const nonThought = parts.filter(p => p && p.thought !== true && typeof p.text === "string");
        const reply = (nonThought.length ? nonThought : parts)
          .map(p => (typeof p?.text === "string" ? p.text : ""))
          .join(" ")
          .replace(/\*\*/g, "")
          .replace(/^["'“”]+|["'“”]+$/g, "")
          .replace(/[ \t]+/g, " ")
          .replace(/\n{3,}/g, "\n\n")
          .trim();
        if (reply && reply.length >= 20) {
          const clipped = reply.slice(0, 680);
          hist.styles = pushCycleOA(hist.styles, styleIdx, OA_CHEER_STYLE_LENSES.length);
          hist.formats = pushCycleOA(hist.formats, formatIdx, OA_CHEER_FORMATS.length);
          hist.hooks = pushCycleOA(hist.hooks, hookIdx, OA_CHEER_OPENINGS.length);
          hist.texts = [...(hist.texts || []), clipped].slice(-6);
          updateSnapshotsOA(hist, evals, deltas);
          await saveStaffCheerHistoryOA(env, maKey, hist);
          return clipped;
        }
      } catch {
        clearTimeout(timer);
        break;
      }
    }
  }

  const fb = buildFallbackCheerOA(evals, realtime, hist, deltas);
  await saveStaffCheerHistoryOA(env, maKey, hist);
  return fb;
}

const ALL_STAFF_COMMANDS_OA = [
  { key: "sk", btn: "Sức khỏe", label: "sk (Hồ sơ sức khỏe cá nhân)", aliases: ["sk", "suckhoe", "hoso"], scope: "personal" },
  { key: "dt", btn: "Doanh thu", label: "dt (Doanh thu Lũy kế & Realtime cá nhân)", aliases: ["dt", "doanhthu", "luyke", "lk", "msnv"], scope: "personal" },
  { key: "rt", btn: "Realtime", label: "rt (Doanh thu Realtime hôm nay cá nhân)", aliases: ["rt", "realtime"], scope: "personal" },
  { key: "myid", btn: "Mã LINE", label: "myid (Xem mã LINE ID cá nhân)", aliases: ["myid", "id"], scope: "personal" },
  { key: "tongquan", btn: "Tổng quan", label: "tongquan (Tổng quan siêu thị)", aliases: ["tongquan"], scope: "store", loai: "tongquan" },
  { key: "thidua", btn: "Thi đua", label: "thidua (Bảng Thi đua Lũy kế siêu thị)", aliases: ["thidua"], scope: "store", loai: "thidua" },
  { key: "bieudo", btn: "Biểu đồ RT", label: "bieudo (Biểu đồ Realtime tháng)", aliases: ["bieudo", "bieudorealtime"], scope: "store", loai: "bieu_do_realtime_thang" },
  { key: "nhanvien", btn: "XH NV LK", label: "nhanvien (Xếp hạng NV Lũy kế)", aliases: ["nhanvien", "nvluyke", "xephang"], scope: "store", loai: "nhanvien" },
  { key: "nvrealtime", btn: "XH NV RT", label: "nvrealtime (Xếp hạng NV Realtime)", aliases: ["nvrealtime", "nhanvienrt"], scope: "store", loai: "xep_hang_nv_realtime" },
];
const DEFAULT_STAFF_COMMANDS_OA = ["sk", "dt", "rt", "myid"];
const ADMIN_ONLY_COMMANDS_OA = new Set([
  "gannhom", "gannhomvps", "gannhomoa", "chuatraloi", "kenhbaorieng",
  "layid", "idnv", "dsid", "lienket", "taikhoan", "huyketnoi", "ping",
  "mokhoanv", "mokhoa", "dskhoanv", "dskhoa", "thongbao", "thongbaoadmin",
]);

function getAllowedStaffCommandsOA(caiDat) {
  const valid = new Set(ALL_STAFF_COMMANDS_OA.map(c => c.key));
  if (caiDat && Array.isArray(caiDat.lenhBotNhanVienDuocDung)) {
    return new Set(
      caiDat.lenhBotNhanVienDuocDung
        .map(k => String(k || "").trim().toLowerCase())
        .filter(k => valid.has(k))
    );
  }
  return new Set(DEFAULT_STAFF_COMMANDS_OA);
}

function getUnionAllowedStaffCommandsOA(matches = []) {
  if (!Array.isArray(matches) || matches.length === 0) {
    return new Set(DEFAULT_STAFF_COMMANDS_OA);
  }
  const union = new Set();
  for (const m of matches) {
    for (const k of getAllowedStaffCommandsOA(m.caiDat)) union.add(k);
  }
  return union;
}

function buildStaffQuickReplyOA(allowedSet) {
  const items = ALL_STAFF_COMMANDS_OA
    .filter(c => allowedSet.has(c.key))
    .slice(0, 12)
    .map(c => ({
      type: "action",
      action: { type: "message", label: c.btn, text: c.key },
    }));
  return items.length ? { items } : undefined;
}

function formatSuggestedStaffLinesOA(allowedSet) {
  const allowed = ALL_STAFF_COMMANDS_OA.filter(c => allowedSet.has(c.key));
  if (!allowed.length) return ["• (Hiện Quản lý chưa bật lệnh nào cho nhân viên)"];
  return allowed.map(c => `• ${c.label}`);
}

function staffMenuReportOA(employee = null, allowedSet = new Set(DEFAULT_STAFF_COMMANDS_OA), matches = []) {
  const header = employee
    ? `📋 LỆNH ĐƯỢC PHÉP DÙNG — ${employee.hoTen} (${employee.maNV})`
    : "📋 LỆNH TRA CỨU CÁ NHÂN (BOT OA)";
  const lines = [header];
  if (Array.isArray(matches) && matches.length > 1) {
    lines.push(`🏪 Đang liên kết ${matches.length} siêu thị: ${matches.map((m, i) => m.tenSieuThi || `Siêu thị ${i + 1}`).join(", ")}`);
  }
  lines.push(
    ...formatSuggestedStaffLinesOA(allowedSet),
    "🔒 Bạn có thể nhắn riêng cho Bot OA hoặc Bot VPS đều được."
  );
  const report = { text: lines.join("\n") };
  const qr = buildStaffQuickReplyOA(allowedSet);
  if (qr) report.quickReply = qr;
  return report;
}

function staffNoPermissionReportOA(allowedSet) {
  const report = {
    text: [
      "⛔ Bạn không có quyền sử dụng lệnh này.",
      "",
      "📋 Các lệnh bạn được phép dùng:",
      ...formatSuggestedStaffLinesOA(allowedSet),
    ].join("\n"),
  };
  const qr = buildStaffQuickReplyOA(allowedSet);
  if (qr) report.quickReply = qr;
  return report;
}

function staffInvalidCommandReportOA(allowedSet) {
  const report = {
    text: [
      "❌ Câu lệnh sai. Vui lòng nhập đúng một trong các lệnh gợi ý sau:",
      ...formatSuggestedStaffLinesOA(allowedSet),
    ].join("\n"),
  };
  const qr = buildStaffQuickReplyOA(allowedSet);
  if (qr) report.quickReply = qr;
  return report;
}

async function handleStaffDirectMessageOA(env, rawCommand, lineUserId) {
  const raw = String(rawCommand || "").trim();
  const cleaned = raw.replace(/^\/+/, "").trim();
  const tokenMatch = /^([a-zA-Z0-9_]+)(?:\s+([\s\S]+))?$/.exec(cleaned);
  const cmd = tokenMatch ? tokenMatch[1].toLowerCase() : "";
  const arg = tokenMatch ? String(tokenMatch[2] || "").trim() : "";

  const profile = await getLineUserProfile(env.LINE_CHANNEL_ACCESS_TOKEN, lineUserId);
  const displayName = profile?.displayName || "";
  const match = await findStaffForDirectMessageOA(env, lineUserId, displayName);
  const allMatches = match.status === "matched" ? match.matches : [];
  const allowedSet = match.status === "matched"
    ? getUnionAllowedStaffCommandsOA(allMatches)
    : new Set(DEFAULT_STAFF_COMMANDS_OA);

  if (raw === "/" || ["menu", "help", "trogiup", "lenh"].includes(cmd)) {
    return staffMenuReportOA(match.status === "matched" ? match.employee : null, allowedSet, allMatches);
  }

  const matchedCmd = cmd ? ALL_STAFF_COMMANDS_OA.find(c => c.aliases.includes(cmd)) : null;

  if (cmd && ADMIN_ONLY_COMMANDS_OA.has(cmd)) {
    return staffNoPermissionReportOA(allowedSet);
  }
  if (!matchedCmd) {
    return staffInvalidCommandReportOA(allowedSet);
  }
  if (!allowedSet.has(matchedCmd.key)) {
    return staffNoPermissionReportOA(allowedSet);
  }

  if (matchedCmd.key === "myid") {
    const lines = [
      "🆔 THÔNG TIN LINE CỦA BẠN (BOT OA)",
      `• LINE ID: ${lineUserId}`,
    ];
    if (displayName) lines.push(`• Tên hiển thị: ${displayName}`);
    if (match.status === "matched") {
      if (allMatches.length > 1) {
        lines.push(`• Đang gắn tại ${allMatches.length} siêu thị:`);
        allMatches.forEach((m, idx) => {
          lines.push(`  ${idx + 1}. ${m.tenSieuThi || `Siêu thị ${idx + 1}`}: ${m.employee.maNV} - ${m.employee.hoTen}`);
        });
      } else {
        const stSuffix = match.tenSieuThi ? ` (${match.tenSieuThi})` : "";
        lines.push(`• Đang gắn với NV: ${match.employee.maNV} - ${match.employee.hoTen}${stSuffix}`);
      }
    } else {
      lines.push("• Trạng thái: Chưa gắn nhân viên (gửi LINE ID hoặc Tên hiển thị cho Quản lý nhập vào Quản lý nhân viên).");
    }
    return { text: lines.join("\n") };
  }

  if (match.status === "impersonation_blocked") {
    return {
      text: `🔒 MSNV ${match.maNV} đã được khóa chính chủ cho một tài khoản LINE khác. Để chống giả mạo, hệ thống đã chặn truy cập (nếu bạn mới đổi tài khoản LINE, báo Quản lý gõ /mokhoanv ${match.maNV}).`,
    };
  }
  if (match.status === "unlinked") {
    return {
      text: [
        "🔒 Tài khoản LINE của bạn chưa được gắn với nhân viên nào trong App ĐMX Hub.",
        displayName ? `👤 Tên LINE: ${displayName}` : null,
        `🆔 LINE ID: ${lineUserId}`,
        "👉 Hãy đổi tên LINE có kèm MSNV của bạn (VD: Tên_281232) hoặc báo Quản lý gõ /layid trong nhóm.",
      ].filter(Boolean).join("\n"),
    };
  }
  if (match.status === "ambiguous") {
    return { text: "⚠️ Tài khoản LINE của bạn đang bị gắn trùng cho nhiều nhân viên khác nhau trong cùng một siêu thị trên App ĐMX Hub. Vui lòng báo Quản lý kiểm tra lại." };
  }

  const emp = match.employee;
  if (matchedCmd.scope === "personal" && isArgForbiddenForStaffOA(arg, emp, allMatches)) {
    return { text: `⛔ Bạn không có quyền xem dữ liệu của nhân viên khác. Bạn chỉ được xem kết quả của chính mình (${emp.maNV} - ${emp.hoTen}).` };
  }

  // Tự động khóa cứng chính chủ (Auto-Lock U... ↔ MSNV) ngay lần tra cứu hợp lệ đầu tiên qua chat riêng 1:1
  const dbLock = getDb(env);
  const seenOwnerLock = new Set();
  for (const m of allMatches) {
    const ownerId = String(m.nguoiDungId || "").trim();
    const maNV = normalizeMaNVOA(m.employee?.maNV || emp?.maNV);
    if (!ownerId || !maNV || seenOwnerLock.has(ownerId)) continue;
    seenOwnerLock.add(ownerId);
    const lkRes = await verifyAndAutoLockStaffOA(dbLock, {
      ownerUserId: ownerId,
      lineUserId,
      candidateMaNV: maNV,
      displayName,
    });
    if (!lkRes.ok) {
      if (lkRes.reason === "uid_locked_other") {
        return {
          text: `🔒 Tài khoản LINE của bạn đã được khóa chính chủ với MSNV ${lkRes.lockedMaNV}. Bạn chỉ tra cứu được số liệu của chính mình (nếu đổi MSNV, báo Quản lý gõ /mokhoanv ${lkRes.lockedMaNV}).`,
        };
      }
      return {
        text: `🔒 MSNV ${maNV} đã được khóa chính chủ cho một tài khoản LINE khác. Nếu bạn mới đổi tài khoản LINE, báo Quản lý gõ /mokhoanv ${maNV}.`,
      };
    }
  }

  let targetMatches = allMatches.filter(m => getAllowedStaffCommandsOA(m.caiDat).has(matchedCmd.key));
  if (!targetMatches.length) {
    return staffNoPermissionReportOA(allowedSet);
  }
  if (arg) {
    const argFiltered = filterMatchedStoresByArgOA(targetMatches, arg, emp);
    if (argFiltered.length > 0) targetMatches = argFiltered;
  }

  // Nạp dữ liệu song song cho TẤT CẢ siêu thị mà nhân viên đóng góp
  const loadedContexts = (
    await Promise.all(
      targetMatches.map(async m => {
        try {
          const { ngay, duLieu } = await docDuLieuNgay(env, m.nguoiDungId, m.sieuThiId, "");
          const evalInfo = evaluateEmployeeStoreRankOA(duLieu, m.caiDat, ngay, m.tenSieuThi, m.employee);
          return { ...m, ngay, duLieu, evalInfo, hasData: true };
        } catch {
          return { ...m, ngay: "", duLieu: {}, evalInfo: null, hasData: false };
        }
      })
    )
  ).filter(x => x.hasData && x.evalInfo);

  if (matchedCmd.key === "sk") {
    if (!loadedContexts.length) {
      return { text: "⚠️ Các siêu thị của bạn hiện chưa đồng bộ dữ liệu báo cáo lên hệ thống." };
    }
    await Promise.all(
      loadedContexts.map(c =>
        recordSkLookupLogOA(env, {
          nguoiDungId: c.nguoiDungId,
          sieuThiId: c.sieuThiId,
          maNV: c.employee?.maNV || emp?.maNV,
          hoTen: c.employee?.hoTen || emp?.hoTen,
          nguon: "oa_dm",
        })
      )
    );
    const [anhList, cheerText] = await Promise.all([
      Promise.all(
        loadedContexts.map(c =>
          layAnhBaoCaoDaTaoSan(env, c.nguoiDungId, "sk", c.sieuThiId, c.ngay, c.employee.maNV).catch(() => null)
        )
      ),
      generateStaffRankCheerOA(env, loadedContexts, "sk"),
    ]);

    const imageUrls = anhList.map(a => a?.url || "").filter(isHttpsUrl).slice(0, 4);
    if (imageUrls.length > 0) {
      const captionLines = loadedContexts.length === 1
        ? [
            `📋 Hồ sơ sức khỏe cá nhân: ${loadedContexts[0].evalInfo.hoTen} (${loadedContexts[0].evalInfo.maNV})${loadedContexts[0].tenSieuThi ? ` • ${loadedContexts[0].tenSieuThi}` : ""}`,
            formatRankLineOA(loadedContexts[0].evalInfo, { realtime: false }),
          ]
        : [
            `📋 HỒ SƠ SỨC KHỎE ĐA SIÊU THỊ (${loadedContexts.length} siêu thị) — ${emp.hoTen} (${emp.maNV})`,
            ...loadedContexts.map((c, idx) =>
              `🏪 ${idx + 1}. ${c.tenSieuThi || `Siêu thị ${idx + 1}`}: Hạng ${c.evalInfo.rankLK}/${c.evalInfo.totalStaff} (${c.evalInfo.tierLabelLK}) • SK ${dinhDangPhanTram(c.evalInfo.diemSucKhoe)} (${c.evalInfo.mucSucKhoe})`
            ),
          ];
      if (cheerText) {
        captionLines.push("━━━━━━━━━━━━━━━━━━", `🎭 Góc AI Truyền Lửa:\n${cheerText}`);
      }
      return {
        imageUrl: imageUrls[0],
        previewImageUrl: imageUrls[0],
        imageUrls,
        text: captionLines.join("\n").slice(0, 4900),
      };
    }
    return { text: formatMultiStorePersonalRevenueOA(loadedContexts, { realtimeOnly: false, cheerText }) };
  }

  if (matchedCmd.key === "rt") {
    if (!loadedContexts.length) {
      return { text: "⚠️ Các siêu thị của bạn hiện chưa đồng bộ dữ liệu báo cáo lên hệ thống." };
    }
    const cheerText = await generateStaffRankCheerOA(env, loadedContexts, "rt");
    return { text: formatMultiStorePersonalRevenueOA(loadedContexts, { realtimeOnly: true, cheerText }) };
  }

  if (matchedCmd.key === "dt") {
    if (!loadedContexts.length) {
      return { text: "⚠️ Các siêu thị của bạn hiện chưa đồng bộ dữ liệu báo cáo lên hệ thống." };
    }
    const cheerText = await generateStaffRankCheerOA(env, loadedContexts, "dt");
    return { text: formatMultiStorePersonalRevenueOA(loadedContexts, { realtimeOnly: false, cheerText }) };
  }

  // Các lệnh toàn siêu thị (hỗ trợ trả về tất cả siêu thị được gắn quyền + lời nhắn Gemini cho lệnh bảng xếp hạng)
  if (matchedCmd.scope === "store" && matchedCmd.loai) {
    const isRankingCmd = matchedCmd.key === "nhanvien" || matchedCmd.key === "nvrealtime";
    const [reports, cheerText] = await Promise.all([
      Promise.all(
        targetMatches.map(m =>
          loadDmxReport(env, matchedCmd.loai, "", m.nguoiDungId, "", m.sieuThiId, "")
        )
      ),
      isRankingCmd && loadedContexts.length > 0
        ? generateStaffRankCheerOA(env, loadedContexts, matchedCmd.key)
        : Promise.resolve(""),
    ]);

    const imageUrls = reports.map(r => r?.imageUrl || "").filter(isHttpsUrl).slice(0, 4);
    const textBlocks = reports.map((r, idx) => {
      const stName = targetMatches[idx]?.tenSieuThi || `Siêu thị ${idx + 1}`;
      const prefix = targetMatches.length > 1 ? `🏪 [${stName}] ` : "";
      return `${prefix}${String(r?.text || "").trim()}`;
    }).filter(Boolean);

    if (isRankingCmd && loadedContexts.length > 0) {
      for (const c of loadedContexts) {
        const stPrefix = loadedContexts.length > 1 && c.tenSieuThi ? `(${c.tenSieuThi}) ` : "";
        textBlocks.push(`📍 Vị trí của bạn ${stPrefix}: ${formatRankLineOA(c.evalInfo, { realtime: matchedCmd.key === "nvrealtime" })}`);
      }
      if (cheerText) {
        textBlocks.push(`🎭 Góc AI Truyền Lửa:\n${cheerText}`);
      }
    }

    return {
      imageUrl: imageUrls[0] || "",
      previewImageUrl: imageUrls[0] || "",
      imageUrls,
      text: textBlocks.join("\n\n").slice(0, 4900),
    };
  }

  return staffInvalidCommandReportOA(allowedSet);
}

async function autoPairOaGroupFromExistingVps(env, oaGroupId, lineUserId = "") {
  if (!oaGroupId || !/^[CR][0-9a-f]{20,64}$/.test(oaGroupId)) return null;
  const db = getDb(env);
  await ensureLineBindPairColumns(db);

  const existing = await db
    .prepare("SELECT nguoi_dung_id, ten_nhom FROM dmx_line_nhom WHERE line_group_id = ? AND dang_hoat_dong = 1 LIMIT 1")
    .bind(oaGroupId)
    .first();
  if (existing?.nguoi_dung_id) {
    return { nguoiDungId: String(existing.nguoi_dung_id), tenNhom: String(existing.ten_nhom || "Nhóm LINE"), already: true };
  }

  const { results: allActive } = await db
    .prepare(
      `SELECT n.line_group_id, n.nguoi_dung_id, n.ten_nhom, COALESCE(n.pair_hash, '') AS pair_hash
       FROM dmx_line_nhom n
       INNER JOIN dmx_users u ON u.id = n.nguoi_dung_id
       WHERE n.dang_hoat_dong = 1
         AND u.is_active = 1
         AND (u.cho_dung_bot = 1 OR u.username = ?)`
    )
    .bind(DMX_ROOT_ADMIN)
    .all();

  const rows = Array.isArray(allActive) ? allActive : [];
  const existingOaPairHashes = new Set();
  const existingOaByOwnerName = new Set();
  for (const r of rows) {
    if (!isVpsLineGroupId(r.line_group_id)) {
      if (r.pair_hash) existingOaPairHashes.add(`${r.nguoi_dung_id}|${r.pair_hash}`);
      const nk = normalizePairGroupName(r.ten_nhom || "");
      if (nk) existingOaByOwnerName.add(`${r.nguoi_dung_id}|${nk}`);
    }
  }

  const unpairedVpsRows = rows.filter(r => {
    if (!isVpsLineGroupId(r.line_group_id)) return false;
    const nk = normalizePairGroupName(r.ten_nhom || "");
    if (!nk) return false;
    if (r.pair_hash && existingOaPairHashes.has(`${r.nguoi_dung_id}|${r.pair_hash}`)) return false;
    if (existingOaByOwnerName.has(`${r.nguoi_dung_id}|${nk}`)) return false;
    return true;
  });
  if (unpairedVpsRows.length === 0) return null;

  const tenNhom = await getGroupName(env.LINE_CHANNEL_ACCESS_TOKEN, oaGroupId, "");
  const normName = normalizePairGroupName(tenNhom);
  if (!normName) return null;

  const vpsCandidates = unpairedVpsRows.filter(r => normalizePairGroupName(r.ten_nhom || "") === normName);
  if (vpsCandidates.length === 0) return null;

  let chosen = null;
  const distinctOwners = Array.from(new Set(vpsCandidates.map(c => String(c.nguoi_dung_id))));
  if (distinctOwners.length === 1) {
    chosen = vpsCandidates[0];
  } else if (lineUserId) {
    const adminLink = await db
      .prepare("SELECT nguoi_dung_id FROM dmx_line_lien_ket WHERE line_user_id = ? LIMIT 1")
      .bind(lineUserId)
      .first()
      .catch(() => null);
    if (adminLink?.nguoi_dung_id) {
      chosen = vpsCandidates.find(c => String(c.nguoi_dung_id) === String(adminLink.nguoi_dung_id)) || null;
    }
  }
  if (!chosen) return null;

  const isoNow = new Date().toISOString();
  const pairHash = String(chosen.pair_hash || "").trim() || `auto:${chosen.line_group_id}`;
  await db.batch([
    db
      .prepare(
        `INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, pair_hash, ngay_tao, ngay_cap_nhat)
         VALUES (?, ?, ?, 1, ?, ?, ?)
         ON CONFLICT(line_group_id, nguoi_dung_id) DO UPDATE SET
           ten_nhom = excluded.ten_nhom,
           dang_hoat_dong = 1,
           pair_hash = excluded.pair_hash,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      )
      .bind(oaGroupId, String(chosen.nguoi_dung_id), String(tenNhom).slice(0, 120), pairHash, isoNow, isoNow),
    db
      .prepare("UPDATE dmx_line_nhom SET pair_hash = ? WHERE line_group_id = ? AND nguoi_dung_id = ? AND COALESCE(pair_hash, '') = ''")
      .bind(pairHash, String(chosen.line_group_id), String(chosen.nguoi_dung_id)),
    prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
  ]);

  return { nguoiDungId: String(chosen.nguoi_dung_id), tenNhom, paired: true };
}

async function appendAiCheerToGroupPersonalReportOA(env, personalReport, { cmdKind = "sk" } = {}) {
  if (!personalReport || !personalReport.userId || !personalReport.sieuThiId || !personalReport.maNV) {
    return personalReport;
  }
  const db = getDb(env);
  const [{ ngay, duLieu }, stRow] = await Promise.all([
    docDuLieuNgay(env, personalReport.userId, personalReport.sieuThiId, ""),
    db
      .prepare("SELECT ten_sieu_thi, cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
      .bind(personalReport.sieuThiId, personalReport.userId)
      .first()
      .catch(() => null),
  ]);
  const caiDat = doiTuong(safeJsonParse(stRow?.cai_dat, {}));
  const tenSieuThi = String(stRow?.ten_sieu_thi || personalReport.tenSieuThi || "").trim();
  const employee = {
    maNV: String(personalReport.maNV || "").trim(),
    hoTen: String(personalReport.hoTen || "").trim() || String(personalReport.maNV || "").trim(),
  };
  const evalInfo = evaluateEmployeeStoreRankOA(duLieu, caiDat, ngay, tenSieuThi, employee);
  if (!evalInfo) return personalReport;

  const cheerText = await generateStaffRankCheerOA(
    env,
    [{ nguoiDungId: personalReport.userId, sieuThiId: personalReport.sieuThiId, tenSieuThi, ngay, duLieu, caiDat, employee, evalInfo }],
    "sk"
  );
  const rankLine = formatRankLineOA(evalInfo, { realtime: false });
  const hasImage = Boolean(personalReport.imageUrl);

  if (cmdKind !== "msnv" && hasImage) {
    const staleLine = String(personalReport.text || "")
      .split("\n")
      .find(l => l.includes("VPS đang dựng ảnh mới"));
    const ngayStr = personalReport.reportDate ? ` (${hienThiNgay(personalReport.reportDate)})` : "";
    const captionLines = [
      `📋 Hồ sơ sức khỏe cá nhân: ${evalInfo.hoTen} (${evalInfo.maNV})${tenSieuThi ? ` • ${tenSieuThi}` : ""}${ngayStr}`,
      rankLine,
    ];
    if (staleLine) captionLines.push(staleLine);
    if (cheerText) {
      const cheerWithOptionalHint = maybeAppendFunCommandHintOA(cheerText, `dm:${personalReport.maNV}`, { probability: 0.2 });
      captionLines.push("━━━━━━━━━━━━━━━━━━", `🎭 Góc AI Truyền Lửa:\n${cheerWithOptionalHint}`);
    }
    personalReport.text = captionLines.join("\n").slice(0, 4900);
  } else {
    const extra = [rankLine];
    if (cheerText) extra.push("━━━━━━━━━━━━━━━━━━", `🎭 Góc AI Truyền Lửa:\n${cheerText}`);
    personalReport.text = [String(personalReport.text || "").trim(), ...extra].filter(Boolean).join("\n").slice(0, 4900);
  }
  return personalReport;
}

const oaFunPromoLastSent = new Map();
const FUN_COMMAND_PROMO_HINTS_OA = [
  "💡 Mẹo vui: Rảnh tay gõ `boique` (hoặc `boique cho [tên]`) để gieo quẻ chốt đơn, hoặc `nhavia [tên]` để nhả vía cho đồng nghiệp nha!",
  "🎲 Góc giải trí nhóm: Gõ `nhavia` để xin vía mở hàng, hay `nhavia cho [tên]` để truyền 200% công lực chốt bill cho đồng đội nhé!",
  "🔮 Thử chưa cả nhà: Gõ `boique [tên đồng nghiệp]` để bói quẻ bán hàng giùm nhau hoặc `nhavia [tên]` để truyền vía chốt đơn nha!",
];

function stripVietnameseTonesFunOA(str) {
  return String(str || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/đ/g, "d")
    .replace(/Đ/g, "D")
    .toLowerCase()
    .trim();
}

function getShortNameFunOA(fullName) {
  const parts = String(fullName || "").trim().replace(/_\d+$/, "").split(/\s+/).filter(Boolean);
  if (!parts.length) return "chiến binh";
  return parts[parts.length - 1];
}

function maybeAppendFunCommandHintOA(text, scopeKey = "global", { probability = 0.25, cooldownMs = 2 * 3600 * 1000 } = {}) {
  const base = String(text || "").trim();
  if (!base) return base;
  const key = String(scopeKey || "global");
  const now = Date.now();
  const last = Number(oaFunPromoLastSent.get(key) || 0);
  if (now - last < cooldownMs) return base;
  if (Math.random() > probability) return base;
  oaFunPromoLastSent.set(key, now);
  const hint = FUN_COMMAND_PROMO_HINTS_OA[Math.floor(Math.random() * FUN_COMMAND_PROMO_HINTS_OA.length)];
  return `${base}\n${hint}`;
}

function cleanTargetColleagueArgOA(raw) {
  let s = String(raw || "").trim();
  s = s.replace(/^(?:cho|giup|giúp|ho|hộ|toi|tới|gui|gửi|gium|giùm|tang|tặng)\s+/i, "").trim();
  s = s.replace(/^@+/, "").trim();
  s = s.replace(/[.,!?]+$/g, "").trim();
  return s.slice(0, 40);
}

function parseFunGroupCommandOA(rawText) {
  const raw = String(rawText || "").trim();
  if (!raw) return null;
  const stripped = raw.replace(/^\/+/, "").trim();
  if (!stripped) return null;
  const norm = stripVietnameseTonesFunOA(stripped);

  const mBoi = /^(?:boique|boi\s+que|gieoque|gieo\s+que|xemque|xem\s+que)(?:\s+(.+))?$/i.exec(norm);
  if (mBoi) {
    let targetRaw = "";
    if (mBoi[1]) {
      const mOrig = /^(?:b[oóòỏõọ]i\s*qu[eẻéèẽẹ]|gieo\s*qu[eẻéèẽẹ]|xem\s*qu[eẻéèẽẹ]|boique|gieoque|xemque)\s+(.+)$/i.exec(stripped);
      targetRaw = cleanTargetColleagueArgOA(mOrig ? mOrig[1] : mBoi[1]);
    }
    return { kind: "boique", targetRaw };
  }
  const mVia = /^(?:nhavia|nha\s+via|xinvia|xin\s+via|truyenvia|truyen\s+via)(?:\s+(.+))?$/i.exec(norm);
  if (mVia) {
    let targetRaw = "";
    if (mVia[1]) {
      const mOrig = /^(?:nh[aảáàãạ]\s*v[iíìỉĩị]a|xin\s*v[iíìỉĩị]a|truy[eềếểễệ]n\s*v[iíìỉĩị]a|nhavia|xinvia|truyenvia)\s+(.+)$/i.exec(stripped);
      targetRaw = cleanTargetColleagueArgOA(mOrig ? mOrig[1] : mVia[1]);
    }
    return { kind: "nhavia", targetRaw };
  }
  return null;
}

function resolveColleagueDisplayNameOA(targetRaw, caiDat = {}) {
  const clean = cleanTargetColleagueArgOA(targetRaw);
  if (!clean) return "";
  const normTarget = stripVietnameseTonesFunOA(clean);
  const roster = Array.isArray(caiDat?.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];
  for (const nv of roster) {
    const hoTen = String(nv?.hoTen || "").trim();
    if (!hoTen) continue;
    if (
      stripVietnameseTonesFunOA(hoTen) === normTarget ||
      stripVietnameseTonesFunOA(getShortNameFunOA(hoTen)) === normTarget
    ) {
      return getShortNameFunOA(hoTen);
    }
  }
  return clean;
}

function buildGroupPrivateSentTeaserLineOA(empName, scopeKey = "global") {
  const ten = getShortNameFunOA(empName || "chiến binh");
  const lines = [
    `🤫 Tèo đã ship hỏa tốc "mật thư KPI" kèm lời phán riêng cho ${ten} — mở hộp thư cười nhẹ rồi ra quầy hốt đơn nha! 🔥`,
    `📩 Hồ sơ mật + liều doping tinh thần vừa hạ cánh an toàn trong inbox của ${ten}! Cả nhà đoán xem hôm nay ${ten} nhận Quẻ gì nè? 😆✨`,
    `🚀 Tín hiệu mật đã gửi riêng cho ${ten}! Chúc ${ten} đọc xong là bật mode chốt bill liên thanh tới cuối ca! ⚡`,
    `🎭 Đã giao trọn bộ "bí kíp truyền lửa" tận tay ${ten} trong tin nhắn riêng — bí mật tuyệt đối, chỉ bật mí là cực cháy! 🔥😄`,
    `📬 Hàng nóng vừa cập bến inbox của ${ten}! Mở xem nhanh rồi ra đón khách sộp thôi chiến thần ơi! 💪✨`,
    `🔔 Ting ting! Mật thư riêng đã tới tay ${ten} — đọc xong nhớ truyền vía lại cho anh em trong nhóm nha! 🌟`,
  ];
  const line = lines[Math.floor(Math.random() * lines.length)];
  return maybeAppendFunCommandHintOA(line, scopeKey, { probability: 0.25 });
}

function buildFallbackFunReplyOA({ kind, senderName, targetName, storeLabel }) {
  const sender = getShortNameFunOA(senderName || "chiến binh");
  const isForOther = Boolean(targetName && stripVietnameseTonesFunOA(targetName) !== stripVietnameseTonesFunOA(sender));
  const target = isForOther ? targetName : sender;
  const stPart = storeLabel ? ` tại ${storeLabel}` : "";

  if (kind === "boique") {
    const selfBank = [
      `🔮 Quẻ Thượng Cát cho ${sender}${stPart}: Hôm nay vận chốt đơn đỏ rực! Khách ghé hỏi chơi chơi nhưng lát sau quẹt thẻ combo Tivi + Gia dụng thiệt luôn. Vật phẩm hộ mệnh: nụ cười tươi như hoa hướng dương! ✨😆`,
      `🔮 Quẻ Thần Tài Gõ Cửa gọi tên ${sender}: Giờ vàng sắp tới cực hợp tư vấn Trả góp 0% — khách vừa nghe bạn phân tích là gật đầu cái rụp! Cứ đứng gần lối vào đón khách sộp nha! 💰🔥`,
      `🔮 Quẻ Đại Cát ĐMX phán cho ${sender}: Hôm nay vía bán kèm cực vượng, bán 1 món chính dễ dính thêm 2 món phụ kiện/gia dụng! Giữ cái đầu lạnh và giọng tư vấn thật ngọt nhé! 🎯✨`,
      `🔮 Quẻ Lò Xo Bật Nóc cho ${sender}: Đầu ca hơi êm nhưng càng về cuối ca vía chốt đơn càng nổ giòn tan như bắp rang bơ! Ai hỏi gì cũng cười tươi tiếp chiêu là dính đơn liền! 🌟🔥`,
    ];
    const otherBank = [
      `🔮 ${sender} vừa đốt 3 nén nhang điện tử gieo quẻ giùm ${target}${stPart} nè! Quẻ báo: ĐẠI CÁT HÚT KHÁCH SỘP — sắp có khách vào chốt gọn đơn điện máy to kèm trả góp, ${target} chuẩn bị bấm bill mỏi tay đi nha! ✨😆`,
      `🔮 Loa loa! ${sender} vừa lắc ống xăm ra Quẻ Thượng Cát gửi tặng ${target}: Hôm nay ${target} có vía "nói câu nào khách chốt câu đó", cực hợp kèo Tivi & Gia dụng! Nhớ cảm ơn thầy bói ${sender} ly trà sữa cuối ca nha! 🧋🔥`,
      `🔮 ${sender} vừa bấm độn xem quẻ cho ${target}${stPart}: Vận khí chốt đơn của ${target} đang lên đỉnh, khách hỏi giá xong tự giác rút ví luôn! Môn hộ mệnh hôm nay: mời khéo thêm đồ gia dụng bán kèm nhé! 🎯✨`,
      `🔮 Thầy phong thủy ${sender} vừa rút Quẻ Thần Tài cho ${target}: Sắp có luồng khách VIP bước thẳng tới quầy của ${target}! Đứng ngay vị trí đẹp, bật nụ cười 10 điểm là đơn tự bay vào túi! 💰🚀`,
    ];
    const pool = isForOther ? otherBank : selfBank;
    return pool[Math.floor(Math.random() * pool.length)];
  }

  const selfViaBank = [
    `✨⚡ Tèo vừa truyền thẳng 200% luồng VÍA CHỐT ĐƠN SIÊU CẤP cho ${sender}${stPart}! Nhận vía xong là từ giờ tới cuối ca khách gặp ${sender} tự động hỏi mua combo lớn, trả góp duyệt trong 3 nốt nhạc nha! 🚀🔥`,
    `🍀💰 BÙM! Cơn mưa vía Thần Tài vừa đổ thẳng xuống quầy của ${sender}! Khách đi ngang lỡ nhìn vào mắt ${sender} là tự nhiên muốn sắm liền Tivi mới + Máy giặt xịn luôn! ✨😆`,
    `🔥🎯 Nạp đầy bình VÍA MỞ HÀNG cho ${sender}${stPart}! Chúc ${sender} ca này tư vấn mượt như nhung, chốt bill giòn tan liên thanh không kịp thở luôn nha! 💪🌟`,
  ];
  const otherViaBank = [
    `✨⚡ BÙM! ${sender} vừa vận 200% nội công truyền thẳng luồng VÍA CHỐT ĐƠN SIÊU CẤP sang cho ${target}${stPart}! Nhận vía nóng hổi này xong là ${target} chuẩn bị chốt bill liên thanh tới cuối ca nha! 🚀🔥`,
    `🍀💰 ${sender} vừa hào phóng chia nửa gia tài VÍA THẦN TÀI sang cho ${target}! Chúc ${target} đón toàn khách sộp dễ tính, hỏi 1 câu chốt luôn combo điện máy + trả góp 0% nhé! ✨😆`,
    `🔥👏 Tình đồng đội quá đỉnh: ${sender} vừa bắn tia laser NHẢ VÍA MỞ HÀNG tới thẳng quầy của ${target}${stPart}! ${target} hứng trọn vía này rồi bung lụa chốt đơn rực rỡ cho cả nhóm vỗ tay nào! 🎯🌟`,
    `⚡🎉 Loa loa! ${sender} vừa gửi gói chuyển phát nhanh 1000kg VÍA CHỐT BILL cho ${target}! Từ phút này trở đi khách bước qua cửa từ là tự động đi tìm ${target} để mua hàng nha! 💰🚀`,
  ];
  const pool = isForOther ? otherViaBank : selfViaBank;
  return pool[Math.floor(Math.random() * pool.length)];
}

async function generateFunGroupReplyOA(env, { kind = "boique", senderName = "", targetName = "", storeLabel = "", caiDat = {} } = {}) {
  const sender = getShortNameFunOA(senderName || "chiến binh");
  const isForOther = Boolean(targetName && stripVietnameseTonesFunOA(targetName) !== stripVietnameseTonesFunOA(sender));
  const target = isForOther ? targetName : sender;

  const keys = [];
  const pushKey = (k) => {
    const s = String(k || "").trim();
    if (s && s.length >= 20 && !keys.includes(s)) keys.push(s);
  };
  pushKey(caiDat?.geminiApiKey);
  pushKey(caiDat?.geminiApiKey2);
  pushKey(caiDat?.geminiApiKey3);
  pushKey(env?.GEMINI_API_KEY);

  if (!keys.length) {
    return buildFallbackFunReplyOA({ kind, senderName: sender, targetName: target, storeLabel });
  }

  const actionDesc =
    kind === "boique"
      ? isForOther
        ? `${sender} đang gieo quẻ bán hàng giùm đồng nghiệp tên ${target}`
        : `${sender} đang tự gieo quẻ bán hàng hôm nay cho chính mình`
      : isForOther
        ? `${sender} đang nhả vía / truyền vía chốt đơn siêu mạnh sang cho đồng nghiệp tên ${target}`
        : `${sender} đang xin vía chốt đơn đầu ca cho chính mình`;

  const systemInstruction = [
    `Bạn là "Trợ lý Tấu Hài & Nhả Vía" cực duyên dáng của nhóm nội bộ siêu thị Điện Máy Xanh (ĐMX).`,
    `Nhiệm vụ: Viết ĐÚNG MỘT tin nhắn ngắn gọn (2-3 câu, 40-80 từ), cực kỳ hài hước, vui nhộn, tích cực, đậm chất dân bán hàng Điện Máy Xanh (Tivi, Tủ lạnh, Máy giặt, Gia dụng, Trả góp 0%, Bán kèm...), có 2-4 emoji.`,
    `TUYỆT ĐỐI BẢO MẬT: Không nhắc tới bất kỳ con số doanh thu, xếp hạng, Top/Bottom hay KPI thật nào (đây là trò giải trí khuấy động nhóm).`,
    `Không dùng dấu ** Markdown hay tiêu đề thừa, trả về trực tiếp lời nhắn.`,
  ].join("\n");

  const userPrompt = [
    `Tình huống (#${Math.floor(100000 + Math.random() * 900000)}): ${actionDesc}${storeLabel ? ` tại ${storeLabel}` : ""}.`,
    `Bối cảnh thời gian: ${getVietnamTimeContextOA()}.`,
    kind === "boique"
      ? `Yêu cầu: Đặt 1 tên Quẻ thật hài hước, phán vận bán hàng siêu duyên và gợi ý 1 "vật phẩm/hành động hộ mệnh" vui nhộn (nếu làm hộ đồng nghiệp thì chọc nhẹ tình đồng đội giữa ${sender} và ${target}).`
      : `Yêu cầu: Tạo hiệu ứng truyền vía/nhả vía cực sung, hài hước kiểu kiếm hiệp/Thần Tài/game để cả nhóm đọc xong phải bật cười và muốn thả tim (nếu ${sender} nhả vía cho ${target} thì khen vui tình đồng đội).`,
  ].join("\n");

  const models = ["gemini-2.5-flash", "gemini-2.5-flash-lite"];
  for (let i = 0; i < models.length; i++) {
    const model = models[i];
    const apiKey = keys[i % keys.length];
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 4000);
    try {
      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
          body: JSON.stringify({
            systemInstruction: { parts: [{ text: systemInstruction }] },
            contents: [{ role: "user", parts: [{ text: userPrompt }] }],
            generationConfig: { temperature: 1.05, topP: 0.95, maxOutputTokens: 260 },
          }),
          signal: controller.signal,
        }
      );
      clearTimeout(timer);
      if (!res.ok) continue;
      const data = await res.json();
      const parts = data?.candidates?.[0]?.content?.parts || [];
      const nonThought = parts.filter((pt) => pt && pt.thought !== true && typeof pt.text === "string");
      const text = (nonThought.length ? nonThought : parts)
        .map((pt) => (typeof pt?.text === "string" ? pt.text : ""))
        .join(" ")
        .replace(/\*\*/g, "")
        .replace(/^["'“”]+|["'“”]+$/g, "")
        .replace(/[ \t]+/g, " ")
        .trim();
      if (text && text.length >= 20) return text.slice(0, 500);
    } catch {
      clearTimeout(timer);
    }
  }
  return buildFallbackFunReplyOA({ kind, senderName: sender, targetName: target, storeLabel });
}

const STORE_DAILY_FORTUNE_18_STYLES_OA = [
  (ten) => `⚽ BLV BÓNG ĐÁ GIEO QUẺ — ${ten}: Quẻ "Hattrick Mở Bát"! Hôm nay đội hình ra sân với sơ đồ 4-3-3 tấn công tổng lực: 4 nụ cười tươi, 3 câu tư vấn ngọt, 3 phát chốt combo gọn ơ! Còi khai cuộc vang lên, bung lụa thôi anh em! 🔥`,
  (ten) => `🐉 TÁO QUÂN BÁO MỘNG — ${ten}: Táo Điện Máy vừa cưỡi cá chép xuống truyền Quẻ "Thượng Cát Đỏ Rực"! Hôm nay vía khách sộp bay rợp trời, ai mở miệng mời khéo là khách gật đầu rụp rụp, quầy thu ngân cứ gọi là nổ bill liên thanh! ✨`,
  (ten) => `⚔️ KIẾM HIỆP CHỐT ĐƠN — ${ten}: Quẻ "Độc Cô Cầu Bại"! Toàn bộ cao thủ môn phái ${ten} hôm nay nội công sung mãn, xuất chiêu Tư Vấn Nhẹ Nhàng là thu phục mọi khách hàng khó tính nhất trong vòng 3 nốt nhạc! 🥋🔥`,
  (ten) => `🔮 THẦY PHONG THỦY PHÁN QUẺ — ${ten}: Quẻ "Thần Tài Gõ Cửa"! Hôm nay hướng tốt nhất là hướng về phía cửa đón khách, vật phẩm hộ mệnh là nụ cười 10 điểm và câu chào thật giòn — đảm bảo khách bước vào là tự động muốn sắm đồ mới! 💰✨`,
  (ten) => `👨‍🍳 MASTERCHEF ĐIỆN MÁY — ${ten}: Quẻ "Combo Thơm Phức"! Hôm nay bếp trưởng ${ten} nêm nếm cực chuẩn: 1 phần tư vấn có tâm + 2 muỗng hài hước + chút gia vị trả góp 0%, ra lò toàn siêu phẩm đơn to làm khách mê tít! 🍳🚀`,
  (ten) => `🚀 TRẠM NASA PHÓNG TÊN LỬA — ${ten}: Quẻ "Cất Cánh Thẳng Đứng"! Hệ thống tên lửa ${ten} đã nạp đầy nhiên liệu năng lượng tích cực, đếm ngược 3-2-1 phóng thẳng lên quỹ đạo chốt đơn không phanh! 🌌🔥`,
  (ten) => `🦈 SHARK TANK THƯƠNG VỤ — ${ten}: Quẻ "Chốt Deal Triệu Đô"! Hôm nay khách ghé ${ten} toàn các "cá mập" dễ thương, chỉ cần anh em trình bày mượt là khách rút thẻ đầu tư ngay combo xịn sò không cần suy nghĩ! 💼✨`,
  (ten) => `🎤 MC GAMESHOW KHAI MÀN — ${ten}: Quẻ "Vòng Quay May Mắn"! Xin chào đại gia đình ${ten}, hôm nay ô may mắn quay trúng ngay giải "Khách Đông – Đơn Mượt – Cười Hết Cỡ"! Chơi hết mình nhận lộc đầy tay nhé cả nhà! 🎉😆`,
  (ten) => `📖 CỔ TÍCH THỜI HIỆN ĐẠI — ${ten}: Quẻ "Ông Bụt Ghé Thăm"! Hôm nay ở xứ sở ${ten}, cứ mỗi lần anh em nở nụ cười tiếp khách là phép màu xuất hiện: khách hỏi 1 món lại hứng lên chốt luôn 2 món cho có đôi có cặp! 🌟✨`,
  (ten) => `🎙️ PHÓNG VIÊN CHIẾN TRƯỜNG — ${ten}: Quẻ "Sóng Thần Chốt Bill"! Tin nóng trực tiếp từ ${ten}: bầu không khí đang hừng hực khí thế, dự báo hôm nay quầy thanh toán sẽ hoạt động hết công suất từ sáng tới tối! 📡🔥`,
  (ten) => `🌤️ DỰ BÁO THỜI TIẾT NỘI BỘ — ${ten}: Quẻ "Gió Đông Thổi Lộc"! Bản tin dự báo tại ${ten} hôm nay: nắng đẹp rực rỡ, có mưa rào khách sộp rải rác khắp các quầy hàng, đề nghị anh em chuẩn bị sẵn tinh thần hốt lộc! ☀️💰`,
  (ten) => `🔔 ĐƯỜNG LÊN ĐỈNH OLYMPIA — ${ten}: Quẻ "Tăng Tốc Ngoạn Mục"! Cả đội ${ten} bước vào vòng Khởi Động cực mượt, sẵn sàng bấm chuông Vượt Chướng Ngại Vật và Về Đích với nụ cười rạng rỡ nhất! 🏆⚡`,
  (ten) => `⚡ ANIME SIÊU ANH HÙNG — ${ten}: Quẻ "Bật Mode Siêu Xayda"! Hào quang chốt đơn của toàn đội ${ten} hôm nay sáng chói lòa, độ thân thiện max cấp 100, khách đi ngang lỡ nhìn vào là muốn ghé liền! 💥😄`,
  (ten) => `🎵 RAPPER BẮN FLOW — ${ten}: Quẻ "Nhịp Điệu Nổ Đơn"! Yo yo anh em ${ten} ơi — sáng ra cười tươi đón khách tới chơi, tư vấn mượt mà đơn bay phấp phới, cuối ngày đếm lộc vui quên lối về luôn nha! 🎧🔥`,
  (ten) => `🩺 BÁC SĨ BẮT MẠCH VẬN KHÍ — ${ten}: Quẻ "Mạch Đập Cực Sung"! Bác sĩ vừa đo nhịp tim cả nhà ${ten}: huyết áp chốt đơn cực ổn định, năng lượng dồi dào 200%, kê đơn duy nhất hôm nay là "cười nhiều + tư vấn thật nhiệt"! 💊✨`,
  (ten) => `🕵️ THÁM TỬ SHERLOCK PHÁ ÁN — ${ten}: Quẻ "Manh Mối Khách VIP"! Sherlock soi kính lúp thấy rõ dấu vết của những vị khách cực dễ tính đang tiến thẳng về phía ${ten}, anh em chỉ việc đón tiếp thật chu đáo là phá án chốt bill ngọt xớt! 🔍🎯`,
  (ten) => `🏛️ ĐẤU TRƯỜNG LA MÃ — ${ten}: Quẻ "Chiến Binh Bất Bại"! Cổng đấu trường ${ten} đã mở, các chiến binh áo xanh bước ra với khiên Nhiệt Tình và kiếm Chuyên Nghiệp — hôm nay chắc chắn thắng lớn rực rỡ! 🛡️🔥`,
  (ten) => `🏎️ ĐƯỜNG ĐUA CÔNG THỨC 1 — ${ten}: Quẻ "Đạp Ga Về Đích"! Đèn xanh đã bật tại đường đua ${ten}, cả đội vào cua cực ngọt, giữ tốc độ ổn định và tăng tốc ngoạn mục đón những đơn hàng chất lượng nhất trong ngày! 🏁🚀`,
];

async function buildStoreShiftOpeningFortuneOA(env, { storeLabel = "", scopeKey = "" } = {}) {
  const tenST = (storeLabel || "Siêu thị ĐMX").trim().toUpperCase();
  const vnNow = new Date(Date.now() + 7 * 3600 * 1000);
  const vnDateKey = vnNow.toISOString().slice(0, 10);
  const histKey = `STORE_FORTUNE:${String(scopeKey || tenST).trim().toLowerCase()}`;
  const hist = await loadStaffCheerHistoryOA(env, histKey);

  if (hist.prepared?.dailyFortune?.date === vnDateKey && hist.prepared?.dailyFortune?.text) {
    return hist.prepared.dailyFortune.text;
  }

  const used = new Set(Array.isArray(hist.styles) ? hist.styles : []);
  const candidates = [];
  for (let i = 0; i < STORE_DAILY_FORTUNE_18_STYLES_OA.length; i++) {
    if (!used.has(i)) candidates.push(i);
  }
  let styleIdx = 0;
  if (candidates.length > 0) {
    styleIdx = candidates[Math.floor(Math.random() * candidates.length)];
    hist.styles = [...(hist.styles || []), styleIdx];
  } else {
    const last = hist.styles?.length ? hist.styles[hist.styles.length - 1] : -1;
    const fresh = [];
    for (let i = 0; i < STORE_DAILY_FORTUNE_18_STYLES_OA.length; i++) {
      if (i !== last) fresh.push(i);
    }
    styleIdx = fresh[Math.floor(Math.random() * fresh.length)];
    hist.styles = [styleIdx];
  }

  const dmy = `${String(vnNow.getUTCDate()).padStart(2, "0")}/${String(vnNow.getUTCMonth() + 1).padStart(2, "0")}`;
  const body = STORE_DAILY_FORTUNE_18_STYLES_OA[styleIdx](tenST);
  const msg = maybeAppendFunCommandHintOA(`☀️ QUẺ MỞ HÀNG NGÀY ${dmy} — ${tenST}\n${body}`, scopeKey || tenST, {
    probability: 0.35,
  });

  if (!hist.prepared || typeof hist.prepared !== "object") hist.prepared = {};
  hist.prepared.dailyFortune = { date: vnDateKey, styleIdx, text: msg };
  await saveStaffCheerHistoryOA(env, histKey, hist).catch(() => null);
  return msg;
}

async function handleFunGroupCommandOA(env, event, { funCmd, sourceType, groupId, lineUserId }) {
  const db = getDb(env);
  let storeLabel = "";
  let caiDat = {};
  let duLieu = {};

  try {
    let userId = "";
    let sieuThiId = "";
    if (groupId) {
      const grp = await db
        .prepare("SELECT nguoi_dung_id, sieu_thi_id, ten_nhom FROM dmx_line_nhom WHERE line_group_id = ? AND dang_hoat_dong = 1 LIMIT 1")
        .bind(groupId)
        .first()
        .catch(() => null);
      if (grp?.nguoi_dung_id) {
        userId = String(grp.nguoi_dung_id);
        sieuThiId = String(grp.sieu_thi_id || "");
        storeLabel = String(grp.ten_nhom || "").trim();
      }
    }
    if (!userId && lineUserId) {
      userId = await layNguoiDungTheoLine(env, lineUserId, groupId || "").catch(() => "");
    }
    if (userId) {
      const stRow = sieuThiId
        ? await db.prepare("SELECT id, ten_sieu_thi, cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1").bind(sieuThiId, userId).first().catch(() => null)
        : await db.prepare("SELECT id, ten_sieu_thi, cai_dat FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY updated_at DESC LIMIT 1").bind(userId).first().catch(() => null);
      if (stRow) {
        sieuThiId = String(stRow.id || sieuThiId);
        if (stRow.ten_sieu_thi) storeLabel = String(stRow.ten_sieu_thi).trim();
        caiDat = doiTuong(safeJsonParse(stRow.cai_dat, {}));
      }
    }
  } catch {
    // Không chặn lệnh giải trí nếu chưa gắn siêu thị
  }

  let senderName = "";
  try {
    const prof =
      (lineUserId && groupId && (await getGroupMemberProfileOA(env.LINE_CHANNEL_ACCESS_TOKEN, groupId, lineUserId))) ||
      (lineUserId && (await getLineUserProfile(env.LINE_CHANNEL_ACCESS_TOKEN, lineUserId))) ||
      null;
    senderName = String(prof?.displayName || "").trim();
  } catch {}
  if (!senderName) senderName = "chiến binh";

  const targetName = funCmd.targetRaw ? resolveColleagueDisplayNameOA(funCmd.targetRaw, caiDat) : "";
  const text = await generateFunGroupReplyOA(env, {
    kind: funCmd.kind,
    senderName,
    targetName,
    storeLabel,
    caiDat,
  });

  await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, { text });
}

async function isAdminSenderForGroupOA(env, lineUserId, groupId) {
  if (!lineUserId) return false;
  const db = getDb(env);
  const link = await db
    .prepare(
      `SELECT l.nguoi_dung_id, u.username, u.la_admin
       FROM dmx_line_lien_ket l
       LEFT JOIN dmx_users u ON u.id = l.nguoi_dung_id
       WHERE l.line_user_id = ? LIMIT 1`
    )
    .bind(lineUserId)
    .first()
    .catch(() => null);
  if (!link?.nguoi_dung_id) return false;
  if (Number(link.la_admin) === 1 || isRootSuperAdmin(link.username)) return true;
  if (!groupId) return true;
  const grp = await db
    .prepare("SELECT nguoi_dung_id FROM dmx_line_nhom WHERE line_group_id = ? AND nguoi_dung_id = ? AND dang_hoat_dong = 1 LIMIT 1")
    .bind(groupId, String(link.nguoi_dung_id))
    .first()
    .catch(() => null);
  return Boolean(grp?.nguoi_dung_id);
}

async function handleLineEvent(event, env) {
  const sourceType = event.source?.type || "";
  const groupId = event.source?.groupId || event.source?.roomId || "";
  const lineUserId = event.source?.userId || "";

  // Khi Bot OA mới được mời vào 1 nhóm ĐÃ gắn Bot VPS từ trước -> tự động liên kết luôn Bot OA (không làm xáo trộn nhóm cũ)
  if (event.type === "join" && (sourceType === "group" || sourceType === "room") && groupId) {
    await autoPairOaGroupFromExistingVps(env, groupId, lineUserId).catch(() => null);
    return;
  }

  if (event.type !== "message" || event.message?.type !== "text" || !event.replyToken) return;

  const rawCommand = event.message.text.trim();
  const normalizedRaw = rawCommand.replace(/^\/+/, "").trim();
  const command = normalizedRaw.toLowerCase();

  if (sourceType === "group" || sourceType === "room") {
    // 1. Gắn nhóm 1 lần duy nhất `/gannhom <6 số>` cho cả Bot OA và Bot VPS (mã OTP lấy từ App)
    const matchGanNhomChung = /^(?:\/)?gannhom(?:vps)?\s+(\d{6})$/i.exec(rawCommand);
    if (matchGanNhomChung && groupId) {
      const report = await bindGroup(env, groupId, matchGanNhomChung[1], "", { viaUnifiedCommand: true });
      if (report && !report.silent) {
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, report);
      }
      return;
    }

    // Lệnh gắn riêng Bot OA tường minh `/gannhomoa <6 số>` (giữ tương thích)
    const matchGanNhomOa = /^(?:\/)?gannhomoa\s+(\d{6})$/i.exec(rawCommand);
    if (matchGanNhomOa && groupId) {
      const report = await bindGroup(env, groupId, matchGanNhomOa[1], "", { viaUnifiedCommand: false });
      if (report && !report.silent) {
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, report);
      }
      return;
    }

    // Lệnh Admin mở khóa chính chủ nhân viên khi đổi nick LINE mới: `/mokhoanv <MSNV>` & xem danh sách khóa `/dskhoanv`
    const matchUnlockStaff = /^\/?(?:mokhoanv|mokhoa)\s+(\S+)$/i.exec(rawCommand);
    if (matchUnlockStaff && lineUserId) {
      const isAdminInGroup = await isAdminSenderForGroupOA(env, lineUserId, groupId);
      if (!isAdminInGroup) return;
      const targetOwnerId = await layNguoiDungTheoLine(env, lineUserId, groupId).catch(() => "");
      if (!targetOwnerId) return;
      const res = await unlockStaffLockOA(getDb(env), { ownerUserId: targetOwnerId, maNV: matchUnlockStaff[1] });
      await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
        text: res.deleted > 0
          ? `🔓 Đã mở khóa chính chủ cho MSNV ${res.maNV}. Lần tới nhân viên gõ sk sẽ tự động khóa lại với tài khoản LINE mới.`
          : `ℹ️ MSNV ${res.maNV} hiện chưa có khóa tài khoản LINE nào trên hệ thống.`,
      });
      return;
    }
    if (/^\/?(?:dskhoanv|dskhoa)$/i.test(rawCommand) && lineUserId) {
      const isAdminInGroup = await isAdminSenderForGroupOA(env, lineUserId, groupId);
      if (!isAdminInGroup) return;
      const targetOwnerId = await layNguoiDungTheoLine(env, lineUserId, groupId).catch(() => "");
      if (!targetOwnerId) return;
      const locks = await listStaffLocksOA(getDb(env), targetOwnerId);
      const text = locks.length
        ? [
            `🔐 DANH SÁCH NV ĐÃ KHÓA CHÍNH CHỦ (${locks.length} NV):`,
            ...locks.map((l, idx) => `${idx + 1}. ${l.maNV}${l.displayName ? ` — ${l.displayName}` : ""}`),
            "",
            "💡 Để mở khóa cho NV đổi nick LINE, gõ: /mokhoanv <MSNV>",
          ].join("\n").slice(0, 4800)
        : "ℹ️ Hiện chưa có nhân viên nào khóa chính chủ. Khi nhân viên gõ sk lần đầu, hệ thống sẽ tự khóa tự động.";
      await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, { text });
      return;
    }

    // Lệnh /layid, /idnv, /dsid trong nhóm: Admin lấy danh sách ID + MSNV gửi riêng qua Bot OA
    if (["layid", "idnv", "dsid"].includes(command) && groupId && lineUserId) {
      const db = getDb(env);
      const adminLink = await db
        .prepare("SELECT nguoi_dung_id FROM dmx_line_lien_ket WHERE line_user_id = ? LIMIT 1")
        .bind(lineUserId)
        .first();
      if (!adminLink?.nguoi_dung_id) return;

      const oaMembers = await tryFetchAllGroupMembersOA(env.LINE_CHANNEL_ACCESS_TOKEN, groupId);
      if (oaMembers.ok && oaMembers.members.length > 0) {
        const tenNhom = await getGroupName(env.LINE_CHANNEL_ACCESS_TOKEN, groupId);
        const sieuThiId = await laySieuThiBaoCao(env, String(adminLink.nguoi_dung_id), "", groupId).catch(() => "");
        let dsNV = [];
        if (sieuThiId) {
          const st = await db
            .prepare("SELECT cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
            .bind(sieuThiId, String(adminLink.nguoi_dung_id))
            .first();
          dsNV = Array.isArray(safeJsonParse(st?.cai_dat, {})?.danhSachNhanVien)
            ? safeJsonParse(st?.cai_dat, {}).danhSachNhanVien
            : [];
        }
        const dmText = formatPasteReadyStaffIdsOA(tenNhom, oaMembers.members, dsNV);
        const pushed = await pushReport(env.LINE_CHANNEL_ACCESS_TOKEN, lineUserId, { text: dmText });
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
          text: pushed
            ? "✅ Bot OA đã gửi riêng danh sách ID + MSNV cho Admin để copy-paste vào App."
            : "⚠️ Chưa gửi riêng được cho Admin. Hãy kiểm tra đã kết bạn với Bot OA chưa.",
        });
      }
      // Nếu OA chưa Verified (403), nhường cho Bot VPS quét thành viên nhóm và đẩy qua /api/vps/push-staff-ids để Bot OA gửi riêng cho Admin.
      return;
    }
  }

  // Lệnh giải trí nhóm / DM 100% bảo mật (KHÔNG lộ KPI): boique [tên], nhavia [tên], quesieuthi
  const funGroupCmd = parseFunGroupCommandOA(rawCommand);
  if (funGroupCmd) {
    if ((sourceType === "group" || sourceType === "room") && groupId) {
      await autoPairOaGroupFromExistingVps(env, groupId, lineUserId).catch(() => null);
    }
    await handleFunGroupCommandOA(env, event, { funCmd: funGroupCmd, sourceType, groupId, lineUserId });
    return;
  }

  // Chat riêng 1:1 với Bot OA: nếu không phải Admin đã liên kết (`dmx_line_lien_ket`), chạy chế độ Nhân viên cô lập tuyệt đối
  if (sourceType === "user" && lineUserId && !["lienket", "taikhoan", "huyketnoi", "ping"].includes(command)) {
    const db = getDb(env);
    const adminLink = await db
      .prepare(
        `SELECT l.nguoi_dung_id, u.username
         FROM dmx_line_lien_ket l
         LEFT JOIN dmx_users u ON u.id = l.nguoi_dung_id
         WHERE l.line_user_id = ? LIMIT 1`
      )
      .bind(lineUserId)
      .first();
    if (!adminLink?.nguoi_dung_id) {
      const staffReport = await handleStaffDirectMessageOA(env, rawCommand, lineUserId);
      if (staffReport) {
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, staffReport);
      }
      return;
    }

    // Lệnh Admin kiểm tra danh sách nhân viên đã/chưa tra SK bất cứ lúc nào: `/kiemtrask [homnay|homqua|DD/MM/YYYY]`
    const matchKiemTraSk = /^\/?kiemtrask(?:\s+(.+))?$/i.exec(rawCommand);
    if (matchKiemTraSk) {
      const parsedDate = parseKiemTraSkDateArgOA(matchKiemTraSk[1] || "");
      const reportText = await buildAdminSkLookupReportOA(env, String(adminLink.nguoi_dung_id), parsedDate.ymd, {
        titlePrefix: `📋 KIỂM TRA SK (${parsedDate.label})`,
        isYesterdayDigest: parsedDate.ymd === getVnDateYmdOffsetOA(-1),
      });
      await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, { text: reportText });
      return;
    }

    // Lệnh Admin mở khóa chính chủ nhân viên trong chat riêng 1:1 với Bot OA: `/mokhoanv <MSNV>` & `/dskhoanv`
    const matchDmUnlock = /^\/?(?:mokhoanv|mokhoa)\s+(\S+)$/i.exec(rawCommand);
    if (matchDmUnlock) {
      const res = await unlockStaffLockOA(db, { ownerUserId: String(adminLink.nguoi_dung_id), maNV: matchDmUnlock[1] });
      await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
        text: res.deleted > 0
          ? `🔓 Đã mở khóa chính chủ cho MSNV ${res.maNV}. Lần tới nhân viên gõ sk sẽ tự động khóa lại với tài khoản LINE mới.`
          : `ℹ️ MSNV ${res.maNV} hiện chưa có khóa tài khoản LINE nào trên tài khoản của bạn.`,
      });
      return;
    }
    if (/^\/?(?:dskhoanv|dskhoa)$/i.test(rawCommand)) {
      const locks = await listStaffLocksOA(db, String(adminLink.nguoi_dung_id));
      const text = locks.length
        ? [
            `🔐 DANH SÁCH NV ĐÃ KHÓA CHÍNH CHỦ (${locks.length} NV):`,
            ...locks.map((l, idx) => `${idx + 1}. ${l.maNV}${l.displayName ? ` — ${l.displayName}` : ""}`),
            "",
            "💡 Để mở khóa cho NV đổi nick LINE, gõ: /mokhoanv <MSNV>",
          ].join("\n").slice(0, 4800)
        : "ℹ️ Hiện chưa có nhân viên nào khóa chính chủ trên tài khoản của bạn.";
      await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, { text });
      return;
    }

    // Lệnh gửi thông báo hàng loạt tới các tài khoản quản lý/Admin đã liên kết Bot OA (chỉ dành riêng cho duongnt)
    const matchBroadcast = /^\/?(thongbaoadmin|thongbao)\s+([\s\S]+)$/i.exec(rawCommand);
    if (matchBroadcast) {
      if (!isRootSuperAdmin(adminLink.username)) {
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
          text: "⛔ Chỉ tài khoản quản trị hệ thống mới được gửi thông báo hàng loạt.",
        });
        return;
      }
      const phamVi = matchBroadcast[1].toLowerCase() === "thongbaoadmin" ? "admins_only" : "all_linked";
      const noiDung = matchBroadcast[2].trim();
      try {
        const res = await dispatchAdminLineBroadcast(env, {
          noiDung,
          phamVi,
          nguoiGui: String(adminLink.username || DMX_ROOT_ADMIN),
        });
        const lines = [
          `✅ Đã gửi thông báo Bot OA (${phamVi === "admins_only" ? "chỉ Admin hệ thống" : "tất cả tài khoản quản lý đã liên kết"}): ${res.sent.length}/${res.total} thành công.`,
        ];
        if (res.sent.length) lines.push(`• Thành công: ${res.sent.join(", ")}`);
        if (res.failed.length) lines.push(`• Chưa gửi được: ${res.failed.join(", ")}`);
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, { text: lines.join("\n") });
      } catch (err) {
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
          text: `❌ Không gửi được thông báo: ${err instanceof Error ? err.message : String(err)}`,
        });
      }
      return;
    }
  }

  const isSkOrMsnvCmd = /^(?:\/)?(?:sk|msnv)(?:\s+\S+)?$/i.test(rawCommand);
  const isKiemTraSkCmd = /^\/?kiemtrask(?:\s+.+)?$/i.test(rawCommand);
  const isKnownGroupCmd =
    rawCommand === "/" ||
    isSkOrMsnvCmd ||
    isKiemTraSkCmd ||
    [
      "menu", "help", "trogiup", "lenh", "ping", "id", "groupid",
      "lienket", "taikhoan", "huyketnoi",
      "tongquan", "doanhthu", "realtime", "luyke", "nhanvien",
      "nvrealtime", "thidua", "suckhoe", "bieudo", "bieudorealtime",
    ].includes(command);

  if (!isKnownGroupCmd) return;

  // Tự động ghép Bot OA cho các nhóm CŨ đã gắn Bot VPS trước đó (không cần gắn lại, không làm xáo trộn)
  if ((sourceType === "group" || sourceType === "room") && groupId) {
    await autoPairOaGroupFromExistingVps(env, groupId, lineUserId).catch(() => null);
  }

  // Trong nhóm LINE: Admin gõ `/kiemtrask [homqua]` -> gửi riêng báo cáo điểm danh SK qua DM cho Admin
  if ((sourceType === "group" || sourceType === "room") && groupId && isKiemTraSkCmd) {
    const isAdminInGroup = await isAdminSenderForGroupOA(env, lineUserId, groupId);
    if (!isAdminInGroup) return;
    const db = getDb(env);
    const adminRow = await db
      .prepare("SELECT nguoi_dung_id FROM dmx_line_lien_ket WHERE line_user_id = ? LIMIT 1")
      .bind(lineUserId)
      .first()
      .catch(() => null);
    if (!adminRow?.nguoi_dung_id) return;
    const argStr = rawCommand.replace(/^\/?kiemtrask\s*/i, "").trim();
    const parsedDate = parseKiemTraSkDateArgOA(argStr);
    const reportText = await buildAdminSkLookupReportOA(env, String(adminRow.nguoi_dung_id), parsedDate.ymd, {
      titlePrefix: `📋 KIỂM TRA SK (${parsedDate.label})`,
      isYesterdayDigest: parsedDate.ymd === getVnDateYmdOffsetOA(-1),
    });
    const pushed = await pushReport(env.LINE_CHANNEL_ACCESS_TOKEN, lineUserId, { text: reportText });
    await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
      text: pushed
        ? `📩 Đã gửi bảng điểm danh tra cứu SK (${formatYmdToDmyOA(parsedDate.ymd)}) qua tin nhắn riêng cho Quản lý!`
        : "⚠️ Chưa gửi riêng được cho Quản lý. Hãy nhắn trực tiếp lệnh /kiemtrask trong chat riêng 1:1 với Bot OA nhé!",
    });
    return;
  }

  // Trong nhóm LINE: Nhân viên gõ `sk` / `sk xxx` / `msnv xxx` -> gửi kết quả QUA TIN NHẮN RIÊNG (DM)
  // và trả lời 1 dòng thông báo ngắn trong nhóm để mọi người biết Bot vẫn đang hoạt động.
  // Admin gõ trong nhóm thì trả lời ngay trong nhóm như bình thường!
  if ((sourceType === "group" || sourceType === "room") && groupId && isSkOrMsnvCmd) {
    const isAdminInGroup = await isAdminSenderForGroupOA(env, lineUserId, groupId);
    if (!isAdminInGroup) {
      const parts = normalizedRaw.split(/\s+/);
      const cmdKind = /^\/?msnv\b/i.test(rawCommand) ? "msnv" : "sk";
      const argMa = (parts[1] || "").trim();
      const db = getDb(env);
      const groupOwnerId = await layNguoiDungTheoLine(env, "", groupId).catch(() => "");
      // Kiểm tra trạng thái kết bạn với Bot OA bằng GET /v2/bot/profile/{userId}:
      // Lưu ý của LINE Messaging API: POST /message/push vẫn trả 200 OK rồi âm thầm hủy tin nếu user CHƯA kết bạn hoặc đã chặn Bot OA!
      // Chỉ GET /v2/bot/profile/{userId} mới trả 200 khi user ĐÃ kết bạn và KHÔNG chặn Bot OA (trả 404 nếu chưa kết bạn / bị chặn).
      const friendProf = lineUserId ? await getLineUserProfile(env.LINE_CHANNEL_ACCESS_TOKEN, lineUserId) : null;
      const isFriendWithOA = Boolean(friendProf);
      const memberProf =
        friendProf ||
        (lineUserId && (await getGroupMemberProfileOA(env.LINE_CHANNEL_ACCESS_TOKEN, groupId, lineUserId))) ||
        null;
      const dispName = memberProf?.displayName || "";

      // Ưu tiên #1: Khóa chính chủ Auto-Lock (U... ↔ MSNV) cho chủ nhóm này -> bất biến kể cả khi nhân viên đổi tên LINE!
      const uidLock = lineUserId && groupOwnerId ? await getStaffLockByUserOA(db, lineUserId, groupOwnerId) : null;
      const staffMatch = lineUserId ? await findStaffForDirectMessageOA(env, lineUserId, dispName) : { status: "unlinked" };
      if (!uidLock && staffMatch?.status === "impersonation_blocked") {
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
          text: `🔒 MSNV ${staffMatch.maNV} đã được khóa chính chủ cho một tài khoản LINE khác. Để chống giả mạo, hệ thống đã chặn truy cập (nếu bạn mới đổi tài khoản LINE, báo Quản lý gõ /mokhoanv ${staffMatch.maNV}).`,
        });
        return;
      }

      const ownMa = uidLock?.maNV || (staffMatch?.status === "matched" ? String(staffMatch.employee?.maNV || "").trim() : "");
      const ownName = staffMatch?.status === "matched" ? String(staffMatch.employee?.hoTen || "").trim() : "";
      const dispMsnv = normalizeMaNVOA(parseMemberNameAndMsnvOA(dispName)?.maNV || "");
      const verifiedMa = normalizeMaNVOA(ownMa || dispMsnv);

      // Chặn tuyệt đối Khe hở 1: Nhân viên chưa khóa chính chủ, chưa gán LINE ID và tên LINE không có MSNV -> KHÔNG cho gõ bừa sk <MSNV người khác>!
      if (!verifiedMa) {
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
          text: [
            "🔒 Để bảo mật số liệu cá nhân, hệ thống cần xác minh chính chủ trước khi gửi kết quả.",
            "👉 Hãy đổi tên hiển thị LINE có kèm MSNV của bạn (VD: Tên_281232) hoặc báo Quản lý gán LINE ID rồi gõ lại lệnh sk nhé!",
          ].join("\n"),
        });
        return;
      }

      if (argMa) {
        const normArg = normalizeMaNVOA(argMa);
        if (verifiedMa !== normArg) {
          await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
            text: uidLock
              ? `🔒 Tài khoản LINE của bạn đã được khóa chính chủ với MSNV ${uidLock.maNV}. Bạn chỉ tra cứu được số liệu của chính mình (nếu đổi MSNV, báo Quản lý gõ /mokhoanv ${uidLock.maNV}).`
              : `🔒 Để bảo mật số liệu cá nhân, bạn chỉ tra cứu được mã của chính mình (${verifiedMa}).`,
          });
          return;
        }
        if (staffMatch?.status === "matched" && isArgForbiddenForStaffOA(argMa, staffMatch.employee, staffMatch.matches)) {
          await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
            text: `🔒 Để bảo mật số liệu cá nhân, bạn chỉ tra cứu được mã của chính mình (${verifiedMa}).`,
          });
          return;
        }
      }

      const personalReport = await loadDmxReport(env, cmdKind, lineUserId, "", verifiedMa, "", groupId);
      if (!personalReport?.reportType) {
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, personalReport);
        return;
      }
      const resolvedName = ownName || String(personalReport.hoTen || "").trim();
      const resolvedMa = String(personalReport.maNV || verifiedMa).trim();
      const labelNV = resolvedName ? `${resolvedName} (${resolvedMa})` : `MSNV ${resolvedMa}`;

      // Chặn tuyệt đối Khe hở 2 (Auto-Lock): khóa cứng cặp (ownerId, lineUserId ↔ resolvedMa) sau khi xác nhận MSNV tồn tại thật trong siêu thị!
      if (lineUserId && personalReport.userId) {
        const lockRes = await verifyAndAutoLockStaffOA(db, {
          ownerUserId: personalReport.userId,
          lineUserId,
          candidateMaNV: resolvedMa,
          displayName: dispName,
        });
        if (!lockRes.ok) {
          await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
            text:
              lockRes.reason === "uid_locked_other"
                ? `🔒 Tài khoản LINE của bạn đã được khóa chính chủ với MSNV ${lockRes.lockedMaNV}. Bạn chỉ tra cứu được số liệu của chính mình (nếu đổi MSNV, báo Quản lý gõ /mokhoanv ${lockRes.lockedMaNV}).`
                : `🔒 MSNV ${resolvedMa} đã được khóa chính chủ cho một tài khoản LINE khác. Để chống giả mạo, hệ thống đã chặn truy cập (nếu bạn mới đổi tài khoản LINE, báo Quản lý gõ /mokhoanv ${resolvedMa}).`,
          });
          return;
        }
      }

      if (personalReport.choPhepBaoSucKhoeTrongNhom) {
        await appendAiCheerToGroupPersonalReportOA(env, personalReport, { cmdKind }).catch(() => null);
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, personalReport);
        if (personalReport.userId && personalReport.sieuThiId && resolvedMa) {
          await recordSkLookupLogOA(env, {
            nguoiDungId: personalReport.userId,
            sieuThiId: personalReport.sieuThiId,
            maNV: resolvedMa,
            hoTen: resolvedName,
            nguon: "oa_group",
          });
        }
        console.log("GROUP_SK_PUBLIC_REPLY", { groupId, maNV: resolvedMa, hasImage: Boolean(personalReport.imageUrl) });
        return;
      }

      if (!lineUserId || !isFriendWithOA) {
        console.log("GROUP_SK_NOT_FRIEND", { groupId, maNV: resolvedMa, hasUserId: Boolean(lineUserId) });
        await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
          text: [
            `⚠️ ${labelNV} chưa kết bạn (hoặc đang chặn) với Bot OA nên chưa nhận được tin nhắn riêng!`,
            `👉 Hãy bấm vào ảnh đại diện của BOT ở tin nhắn này → chọn "Thêm bạn" (Add) → sau đó gõ lại lệnh sk ${resolvedMa} nhé!`,
          ].join("\n"),
        });
        return;
      }

      await appendAiCheerToGroupPersonalReportOA(env, personalReport, { cmdKind }).catch(() => null);
      const pushed = await pushReport(env.LINE_CHANNEL_ACCESS_TOKEN, lineUserId, personalReport);
      if (pushed && personalReport.userId && personalReport.sieuThiId && resolvedMa) {
        await recordSkLookupLogOA(env, {
          nguoiDungId: personalReport.userId,
          sieuThiId: personalReport.sieuThiId,
          maNV: resolvedMa,
          hoTen: resolvedName,
          nguon: "oa_group",
        });
      }
      const hasImage = Boolean(personalReport.imageUrl);
      console.log("GROUP_SK_PUSH", { groupId, maNV: resolvedMa, hasImage, pushed });
      const baseConfirmLine = hasImage
        ? `📩 Đã gửi ảnh Hồ sơ sức khỏe + Góc AI Truyền Lửa của ${labelNV} qua tin nhắn riêng (1:1 với Bot OA)!`
        : `📩 Đã gửi kết quả Hồ sơ sức khỏe (dạng chữ) + Góc AI Truyền Lửa của ${labelNV} qua tin nhắn riêng (1:1 với Bot OA)!`;
      const confirmWithTeaser = pushed
        ? `${baseConfirmLine}\n${buildGroupPrivateSentTeaserLineOA(resolvedName || labelNV, groupId)}`
        : `⚠️ Chưa gửi được qua tin nhắn riêng cho ${labelNV}. Hãy kiểm tra kết bạn với Bot OA rồi gõ lại lệnh nhé!`;
      await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, {
        text: confirmWithTeaser,
      });
      return;
    }
  }

  let report = null;

  if (rawCommand === "/" || ["menu", "help", "trogiup", "lenh"].includes(command)) {
    report = commandMenuReport();
  } else if (command === "ping") {
    report = { text: "DMX Bot OA đang hoạt động trên Cloudflare D1 + R2 (trả lời lệnh; gửi lịch & nhắc @tag chạy trên Bot VPS)." };
  } else if (command === "id" || command === "groupid") {
    report = {
      text: groupId ? `LINE_GROUP_ID: ${groupId}` : `LINE_USER_ID: ${lineUserId || "Không đọc được"}`,
    };
  } else if (["lienket", "taikhoan", "huyketnoi"].includes(command)) {
    report = await handleAccountCommand(env, `/${command}`, lineUserId);
  } else if (/^(?:\/)?sk\s+\S+$/i.test(rawCommand)) {
    const maNV = normalizedRaw.split(/\s+/)[1] || "";
    report = await loadDmxReport(env, "sk", lineUserId, "", maNV, "", groupId);
  } else if (/^(?:\/)?msnv\s+\S+$/i.test(rawCommand)) {
    const maNV = normalizedRaw.split(/\s+/)[1] || "";
    report = await loadDmxReport(env, "msnv", lineUserId, "", maNV, "", groupId);
  } else if (command === "sk" || command === "msnv") {
    report = {
      text: "💡 Admin vui lòng gõ kèm mã nhân viên: sk <MSNV> (VD: sk 281232) để xem 1 nhân viên, hoặc gõ suckhoe để xem sức khỏe cả đội ngũ.",
    };
  } else if ([
    "tongquan", "doanhthu", "realtime", "luyke", "nhanvien",
    "nvrealtime", "thidua", "suckhoe", "bieudo", "bieudorealtime",
  ].includes(command)) {
    const loaiMap = {
      nvrealtime: "xep_hang_nv_realtime",
      bieudo: "bieu_do_realtime_thang",
      bieudorealtime: "bieu_do_realtime_thang",
    };
    const loaiBaoCao = loaiMap[command] || command;
    report = await loadDmxReport(env, loaiBaoCao, lineUserId, "", "", "", groupId);
  } else {
    return;
  }

  const laLenhRieng = ["lienket", "taikhoan", "huyketnoi"].includes(command);
  if (groupId && lineUserId && laLenhRieng) {
    const daGuiRieng = await pushReport(env.LINE_CHANNEL_ACCESS_TOKEN, lineUserId, report);
    report = daGuiRieng
      ? { text: "Bot đã gửi thông tin liên kết tài khoản riêng cho bạn." }
      : { text: "Chưa gửi riêng được. Hãy kết bạn với bot, mở chat riêng rồi gõ lại lệnh." };
  }
  await replyReport(env.LINE_CHANNEL_ACCESS_TOKEN, event.replyToken, report);
}

// ==========================================
// TRUY VẤN & ĐỊNH DẠNG BÁO CÁO TRỰC TIẾP TỪ CLOUDFLARE D1 + R2
// ==========================================

function chuoi(value, macDinh = "") {
  return typeof value === "string" ? value : macDinh;
}

function so(value) {
  const parsed = typeof value === "number" ? value : Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
}

function doiTuong(value) {
  return value && typeof value === "object" && !Array.isArray(value) ? value : {};
}

function danhSach(value) {
  return Array.isArray(value) ? value.filter(item => item && typeof item === "object") : [];
}

function dinhDangSo(value, toiDa = 2) {
  return new Intl.NumberFormat("vi-VN", {
    minimumFractionDigits: 0,
    maximumFractionDigits: toiDa,
  }).format(value);
}

function dinhDangPhanTram(value) {
  return `${dinhDangSo(value, 1)}%`;
}

function tinhPhanTram(thucHien, target, giaTriGoc) {
  const goc = so(giaTriGoc);
  if (goc !== 0) return goc;
  return target !== 0 ? (thucHien / target) * 100 : 0;
}

function escapeRegExp(s) {
  return String(s).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function apDungLocCumTu(tenGoc, caiDat) {
  const raw = chuoi(tenGoc).trim();
  if (!raw) return "";
  const dsLoc = Array.isArray(caiDat?.danhSachCumTuLocBo) ? caiDat.danhSachCumTuLocBo : [];
  if (!dsLoc.length) return raw;
  let s = raw;
  for (const cumTu of dsLoc) {
    const sach = chuoi(cumTu).trim();
    if (!sach) continue;
    s = s.replace(new RegExp(escapeRegExp(sach), "gi"), "");
  }
  s = s
    .replace(/^[\s|¦\-–—−•◦○●⊕⊖/\\.:;,…]+/, "")
    .replace(/[\s|¦\-–—−•◦○●⊕⊖/\\.:;,…]+$/, "")
    .replace(/\|\s*\|+/g, "|")
    .replace(/\s+/g, " ")
    .trim();
  return s || raw;
}

function tenHienThiMon(item, caiDat) {
  const goc = chuoi(item?.tenNganhHangGoc).trim();
  const hienTai = chuoi(item?.tenNganhHang).trim();
  if (goc) return apDungLocCumTu(goc, caiDat);
  return apDungLocCumTu(hienTai, caiDat) || hienTai;
}

function khoaSoSanhThuan(value) {
  return chuoi(value)
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "D")
    .toUpperCase()
    .replace(/[^A-Z0-9]/g, "");
}

function khoaMonThiDua(value, caiDat = null) {
  const daLoc = caiDat ? apDungLocCumTu(value, caiDat) : chuoi(value);
  return khoaSoSanhThuan(daLoc);
}

function mergeMonValueMap(prev, next) {
  if (!prev) return { ...next };
  const merged = { ...prev };
  for (const [k, v] of Object.entries(next)) {
    if (merged[k] === undefined || so(merged[k]) === 0) {
      merged[k] = v;
    }
  }
  return merged;
}

function resolveBangThiDuaMon(bangThiDuaTheoKhoa, bangThiDuaNormEntries, exactMatchedKeys, ten, tenGoc, kRaw, kLoc, kTenField) {
  const exact =
    (kRaw && bangThiDuaTheoKhoa.get(kRaw)) ||
    (kLoc && bangThiDuaTheoKhoa.get(kLoc)) ||
    (kTenField && bangThiDuaTheoKhoa.get(kTenField)) ||
    bangThiDuaTheoKhoa.get(tenGoc) ||
    bangThiDuaTheoKhoa.get(ten);
  if (exact) return exact;
  for (const needle of [kLoc, kRaw, kTenField]) {
    if (!needle || needle.length < 14) continue;
    const candidates = bangThiDuaNormEntries.filter(
      ([ck]) => !exactMatchedKeys.has(ck) && ck.length >= 14 && (ck.startsWith(needle) || needle.startsWith(ck))
    );
    if (candidates.length === 1) return candidates[0][1];
  }
  return {};
}

function locMonTheoDoi(items, caiDat, realtime) {
  const khoa = realtime ? "monThiDuaTheoDoiRealtime" : "monThiDuaTheoDoiLuyKe";
  const rawList = Array.isArray(caiDat[khoa]) ? caiDat[khoa] : [];
  if (!rawList.length) return items;
  const tap = new Set();
  for (const k of rawList) {
    const kRaw = khoaSoSanhThuan(k);
    const kLoc = khoaMonThiDua(k, caiDat);
    if (kRaw) tap.add(kRaw);
    if (kLoc) tap.add(kLoc);
  }
  if (!tap.size) return items;
  return items.filter(item => {
    const goc = chuoi(item.tenNganhHangGoc).trim();
    const ten = tenHienThiMon(item, caiDat);
    return (
      tap.has(khoaSoSanhThuan(goc)) ||
      tap.has(khoaMonThiDua(goc, caiDat)) ||
      tap.has(khoaSoSanhThuan(ten)) ||
      tap.has(khoaMonThiDua(item.tenNganhHang, caiDat))
    );
  });
}

function phanTramTarget(caiDat, realtime) {
  const raw = so(caiDat[realtime ? "phanTramTargetRealtime" : "phanTramTargetLuyKe"]) || 100;
  return Math.min(200, Math.max(50, raw));
}

function hienThiNgay(khoaNgay) {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(khoaNgay);
  return match ? `${match[3]}/${match[2]}/${match[1]}` : khoaNgay;
}

function docLoaiBaoCaoBot(value) {
  const raw = String(value || "tongquan").trim().toLowerCase();
  if (CAC_LOAI_BAO_CAO_BOT.includes(raw)) return raw;
  const chuanHoa = raw.replaceAll("_", "");
  if (chuanHoa === "doanhthu" || chuanHoa === "luykedukien") return "doanhthu";
  if (chuanHoa === "tongquan") return "tongquan";
  if (chuanHoa === "realtime") return "realtime";
  if (chuanHoa === "luyke") return "luyke";
  if (chuanHoa === "thidua") return "thidua";
  if (chuanHoa === "nhanvien" || chuanHoa === "nvluyke" || chuanHoa === "xephang") return "nhanvien";
  if (chuanHoa === "nvrealtime" || chuanHoa === "nhanvienrt" || chuanHoa === "xephangnvrealtime") return "xep_hang_nv_realtime";
  if (chuanHoa === "bieudo" || chuanHoa === "bieudorealtime" || chuanHoa === "bieudorealtimethang") return "bieu_do_realtime_thang";
  if (chuanHoa === "suckhoe" || chuanHoa === "bieudosuckhoe" || chuanHoa === "bieudosuckhoenv") return "suckhoe";
  if (chuanHoa === "sk") return "sk";
  if (chuanHoa === "msnv") return "msnv";
  return "tongquan";
}

async function layNguoiDungBot(env) {
  const userId = String(env.DMX_BOT_USER_ID || "").trim();
  if (userId) return userId;
  const tenDangNhap = String(env.DMX_BOT_USERNAME || DMX_ROOT_ADMIN).trim().toLowerCase();
  const db = getDb(env);
  const row = await db
    .prepare("SELECT id FROM dmx_users WHERE username = ? LIMIT 1")
    .bind(tenDangNhap)
    .first();
  if (row?.id) return String(row.id);
  const hoSo = await db
    .prepare("SELECT nguoi_dung_id FROM dmx_ho_so WHERE lower(ten_dang_nhap) = ? LIMIT 1")
    .bind(tenDangNhap)
    .first();
  if (!hoSo?.nguoi_dung_id) throw new Error("Không tìm thấy tài khoản DMX dành cho bot.");
  return String(hoSo.nguoi_dung_id);
}

async function layNguoiDungTheoLine(env, lineUserId, lineGroupId = "") {
  const db = getDb(env);
  // Trong nhóm đã gắn Bot: ưu tiên chủ sở hữu của chính nhóm đó trước để Admin hệ thống (VD: duongnt) gõ lệnh trong nhóm của tài khoản khác vẫn lấy đúng dữ liệu nhóm đó
  if (lineGroupId) {
    const row = await db
      .prepare("SELECT nguoi_dung_id FROM dmx_line_nhom WHERE line_group_id = ? AND dang_hoat_dong = 1 ORDER BY ngay_cap_nhat DESC LIMIT 1")
      .bind(lineGroupId)
      .first();
    if (row?.nguoi_dung_id) return String(row.nguoi_dung_id);
  }
  if (lineUserId) {
    const data = await db
      .prepare("SELECT nguoi_dung_id FROM dmx_line_lien_ket WHERE line_user_id = ? LIMIT 1")
      .bind(lineUserId)
      .first();
    if (data?.nguoi_dung_id) return String(data.nguoi_dung_id);
  }
  throw new Error("Tài khoản hoặc nhóm LINE chưa liên kết DMX. Gõ lienket (chat riêng với Bot OA) hoặc /gannhom MÃ (trong nhóm) để tra cứu lệnh.");
}

function matchStoreIdByGroupName(groupName, stores = []) {
  const gNorm = normalizeLineKeyOA(groupName || "");
  if (!gNorm || !Array.isArray(stores) || stores.length <= 1) return "";
  const gTokens = new Set(gNorm.split(/[^a-z0-9]+/).filter(Boolean));
  let bestId = "";
  let bestScore = 0;
  let tie = false;

  for (const st of stores) {
    const sid = String(st?.id || "").trim();
    if (!sid) continue;
    const rawName = normalizeLineKeyOA(st?.ten_sieu_thi || "");
    const coreName = rawName
      .replace(/^(?:dmx|dml|dms|tgdd|sieu thi|st)\b[\s\-_\/]*/i, "")
      .replace(/\s+/g, " ")
      .trim();
    const maSt = normalizeLineKeyOA(st?.ma_sieu_thi || "");
    let score = 0;
    if (coreName && coreName.length >= 3 && coreName !== "mac dinh" && coreName !== "sieu thi mac dinh") {
      if (gNorm.includes(coreName)) {
        score = Math.max(score, 100 + coreName.length);
      } else {
        const coreWords = coreName.split(/[^a-z0-9]+/).filter(w => w.length >= 2);
        if (coreWords.length >= 2 && coreWords.every(w => gNorm.includes(w))) {
          score = Math.max(score, 90 + coreName.length);
        }
      }
    }
    if (maSt && maSt.length >= 3 && (gTokens.has(maSt) || gNorm.includes(maSt))) {
      score = Math.max(score, 80 + maSt.length);
    }
    if (score > bestScore) {
      bestScore = score;
      bestId = sid;
      tie = false;
    } else if (score > 0 && score === bestScore) {
      tie = true;
    }
  }
  return bestScore > 0 && !tie ? bestId : "";
}

async function laySieuThiBaoCao(env, userId, storeIdYeuCau = "", lineGroupId = "") {
  const db = getDb(env);
  if (storeIdYeuCau) {
    const data = await db
      .prepare("SELECT id FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
      .bind(storeIdYeuCau, userId)
      .first();
    if (data?.id) return String(data.id);
  }
  if (lineGroupId) {
    const row = await db
      .prepare("SELECT sieu_thi_id FROM dmx_line_lich_gui WHERE line_group_id = ? AND nguoi_dung_id = ? AND dang_hoat_dong = 1 ORDER BY ngay_cap_nhat DESC LIMIT 1")
      .bind(lineGroupId, userId)
      .first();
    if (row?.sieu_thi_id) return String(row.sieu_thi_id);

    await ensureLineBindPairColumns(db);
    const groupRow = await db
      .prepare("SELECT ten_nhom, COALESCE(pair_hash, '') AS pair_hash FROM dmx_line_nhom WHERE line_group_id = ? AND nguoi_dung_id = ? AND dang_hoat_dong = 1 LIMIT 1")
      .bind(lineGroupId, userId)
      .first()
      .catch(() => null);

    // Nếu nhóm OA (C...) được ghép cặp với nhóm VPS (c...) có lịch gửi riêng -> lấy đúng siêu thị của nhóm VPS đó
    if (!isVpsLineGroupId(lineGroupId) && groupRow) {
      const ph = String(groupRow.pair_hash || "").trim();
      const nk = normalizePairGroupName(groupRow.ten_nhom || "");
      const { results: userGroups } = await db
        .prepare("SELECT line_group_id, ten_nhom, COALESCE(pair_hash, '') AS pair_hash FROM dmx_line_nhom WHERE nguoi_dung_id = ? AND dang_hoat_dong = 1")
        .bind(userId)
        .all()
        .catch(() => ({ results: [] }));
      const pairedVps = (userGroups || []).find(g => {
        if (!isVpsLineGroupId(g.line_group_id)) return false;
        if (ph && String(g.pair_hash || "").trim() === ph) return true;
        if (nk && normalizePairGroupName(g.ten_nhom || "") === nk) return true;
        return false;
      });
      if (pairedVps?.line_group_id) {
        const vpsSched = await db
          .prepare("SELECT sieu_thi_id FROM dmx_line_lich_gui WHERE line_group_id = ? AND nguoi_dung_id = ? AND dang_hoat_dong = 1 ORDER BY ngay_cap_nhat DESC LIMIT 1")
          .bind(String(pairedVps.line_group_id), userId)
          .first()
          .catch(() => null);
        if (vpsSched?.sieu_thi_id) return String(vpsSched.sieu_thi_id);
      }
    }

    // Nếu tài khoản có nhiều siêu thị và nhóm chưa cài lịch gửi -> tự khớp tên nhóm (VD: "ĐỨC THẠNH - VẬN HÀNH" -> "ĐỨC THẠNH") để không bị nhảy siêu thị khi quản lý chuyển ST trên App!
    if (groupRow?.ten_nhom) {
      const { results: ownerStores } = await db
        .prepare("SELECT id, ma_sieu_thi, ten_sieu_thi FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC")
        .bind(userId)
        .all()
        .catch(() => ({ results: [] }));
      const matchedSid = matchStoreIdByGroupName(groupRow.ten_nhom, ownerStores || []);
      if (matchedSid) return matchedSid;
    }
  }
  const profile = await db
    .prepare("SELECT sieu_thi_dang_chon FROM dmx_ho_so WHERE nguoi_dung_id = ? LIMIT 1")
    .bind(userId)
    .first();
  if (profile?.sieu_thi_dang_chon) {
    const owned = await db
      .prepare("SELECT id FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
      .bind(String(profile.sieu_thi_dang_chon), userId)
      .first();
    if (owned?.id) return String(owned.id);
  }
  const first = await db
    .prepare("SELECT id FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC LIMIT 1")
    .bind(userId)
    .first();
  if (!first?.id) throw new Error("Tài khoản chưa có siêu thị để tạo báo cáo.");
  return String(first.id);
}

function taoKetQuaAnhTuBanGhi(loaiAnh, banGhi) {
  if (!banGhi) return null;
  const rawUrl = String(banGhi.url_ben_ngoai || "");
  if (isHttpsUrl(rawUrl)) {
    return {
      loai: loaiAnh,
      url: rawUrl,
      ngay: String(banGhi.ngay || ""),
      ngayCapNhat: String(banGhi.ngay_cap_nhat || ""),
      nhaCungCap: String(banGhi.nha_cung_cap || "r2"),
    };
  }
  return null;
}

async function layAnhBaoCaoDaTaoSan(env, userId, loai, sieuThiId, ngayBaoCao, maNV = "") {
  const db = getDb(env);
  if (loai === "sk" || loai === "msnv") {
    const maSach = maNV.trim().toLowerCase().replace(/[^a-z0-9_-]/g, "");
    if (!maSach) return null;
    const loaiSK = `sk_${maSach}`;

    const dungNgay = await db
      .prepare("SELECT ngay, nha_cung_cap, url_ben_ngoai, ngay_cap_nhat FROM dmx_line_anh_bao_cao WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND loai = ? AND ngay = ? LIMIT 1")
      .bind(userId, sieuThiId, loaiSK, ngayBaoCao)
      .first();
    if (dungNgay) {
      const kq = taoKetQuaAnhTuBanGhi(loaiSK, dungNgay);
      if (kq) return kq;
    }

    const moiNhat = await db
      .prepare("SELECT ngay, nha_cung_cap, url_ben_ngoai, ngay_cap_nhat FROM dmx_line_anh_bao_cao WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND loai = ? ORDER BY ngay_cap_nhat DESC LIMIT 1")
      .bind(userId, sieuThiId, loaiSK)
      .first();
    if (moiNhat) {
      const kq = taoKetQuaAnhTuBanGhi(loaiSK, moiNhat);
      if (kq) return kq;
    }

    if (env.R2_IMAGES) {
      const r2MetaObj = await env.R2_IMAGES.get(`bot-anh/${userId}/${sieuThiId}/meta-${loaiSK}.json`);
      if (r2MetaObj) {
        try {
          const r2Meta = await r2MetaObj.json();
          const kq = taoKetQuaAnhTuBanGhi(loaiSK, {
            ngay: r2Meta.ngay,
            nha_cung_cap: r2Meta.nhaCungCap || "r2",
            url_ben_ngoai: r2Meta.urlBenNgoai,
            ngay_cap_nhat: r2Meta.ngayCapNhat,
          });
          if (kq) return kq;
        } catch { /* Bỏ qua nếu tệp metadata R2 lỗi */ }
      }
    }
    return null;
  }

  const loaiAnh = ({
    tongquan: "luyke_du_kien",
    doanhthu: "luyke_du_kien",
    luyke: "doanhthu_thidua_luyke",
    thidua: "doanhthu_thidua_luyke",
    realtime: "doanhthu_thidua_realtime",
    nhanvien: "xep_hang_nv_luyke",
    suckhoe: "bieu_do_suc_khoe_nv",
  })[loai] || loai;

  const dungNgay = await db
    .prepare("SELECT ngay, nha_cung_cap, url_ben_ngoai, ngay_cap_nhat FROM dmx_line_anh_bao_cao WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND loai = ? AND ngay = ? LIMIT 1")
    .bind(userId, sieuThiId, loaiAnh, ngayBaoCao)
    .first();
  if (dungNgay) {
    const kq = taoKetQuaAnhTuBanGhi(loaiAnh, dungNgay);
    if (kq) return kq;
  }

  const moiNhat = await db
    .prepare("SELECT ngay, nha_cung_cap, url_ben_ngoai, ngay_cap_nhat FROM dmx_line_anh_bao_cao WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND loai = ? ORDER BY ngay_cap_nhat DESC LIMIT 1")
    .bind(userId, sieuThiId, loaiAnh)
    .first();
  if (moiNhat) {
    return taoKetQuaAnhTuBanGhi(loaiAnh, moiNhat);
  }
  return null;
}

async function docDuLieuNgay(env, userId, sieuThiId, ngayYeuCau = "") {
  const db = getDb(env);
  const res = ngayYeuCau
    ? await db
        .prepare("SELECT ngay, du_lieu, ngay_cap_nhat FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ? LIMIT 1")
        .bind(userId, sieuThiId, ngayYeuCau)
        .all()
    : await db
        .prepare("SELECT ngay, du_lieu, ngay_cap_nhat FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? ORDER BY ngay DESC LIMIT 31")
        .bind(userId, sieuThiId)
        .all();

  const rawRows = Array.isArray(res?.results) ? res.results : [];
  const rows = rawRows
    .map(r => ({
      ngay: String(r?.ngay || ""),
      ngay_cap_nhat: String(r?.ngay_cap_nhat || ""),
      du_lieu: safeJsonParse(r?.du_lieu, null),
    }))
    .filter(r => r.ngay && r.du_lieu && typeof r.du_lieu === "object")
    .sort((a, b) => b.ngay.localeCompare(a.ngay));

  if (!rows.length) {
    throw new Error("Chưa có dữ liệu DMX trên hệ thống Cloudflare D1 để tạo báo cáo.");
  }
  if (ngayYeuCau) {
    const data = rows[0];
    const duLieu = { ...data.du_lieu };
    if (!chuoi(duLieu.capNhatLuc) && data.ngay_cap_nhat) duLieu.capNhatLuc = data.ngay_cap_nhat;
    return { ngay: data.ngay, duLieu, ngayCapNhat: data.ngay_cap_nhat };
  }
  const todayVN = layGioVietNam().ngay;
  const targetMonth = todayVN.slice(0, 7);
  const sameMonth = rows.filter(r => r.ngay.startsWith(targetMonth));
  if (!sameMonth.length) {
    return { ngay: todayVN, duLieu: {}, ngayCapNhat: "" };
  }
  const latest = sameMonth[0];
  const latestDl = doiTuong(latest.du_lieu);
  const pickLatestArray = field => {
    for (const r of sameMonth) {
      const a = danhSach(r.du_lieu?.[field]);
      if (a.length > 0) return a;
    }
    return danhSach(latestDl[field]);
  };
  const pickLatestObj = field => {
    for (const r of sameMonth) {
      const o = doiTuong(r.du_lieu?.[field]);
      if (Object.keys(o).length > 0) return o;
    }
    return doiTuong(latestDl[field]);
  };
  const pickLatestRevenue = field => {
    for (const r of sameMonth) {
      const rev = doiTuong(r.du_lieu?.[field]);
      if (so(rev.doanhThuQuyDoi) > 0 || so(rev.targetQuyDoi) > 0 || so(rev.doanhThuThuc) > 0) return rev;
    }
    return doiTuong(latestDl[field]);
  };
  const duLieu = {
    ...latestDl,
    doanhThu: pickLatestRevenue("doanhThu"),
    doanhThuRealtime: doiTuong(latestDl.doanhThuRealtime),
    danhSachThiDua: pickLatestArray("danhSachThiDua"),
    danhSachThiDuaRealtime: danhSach(latestDl.danhSachThiDuaRealtime),
    doanhThuNhanVien: pickLatestArray("doanhThuNhanVien"),
    doanhThuNhanVienRealtime: danhSach(latestDl.doanhThuNhanVienRealtime),
    thiDuaNhanVien: pickLatestObj("thiDuaNhanVien"),
    sucKhoeBoSungNhanVien: pickLatestObj("sucKhoeBoSungNhanVien"),
  };
  if (!chuoi(duLieu.capNhatLuc) && latest.ngay_cap_nhat) duLieu.capNhatLuc = latest.ngay_cap_nhat;
  return { ngay: latest.ngay, duLieu, ngayCapNhat: latest.ngay_cap_nhat };
}

function taoDongThiDua(items, gioiHan = 12, caiDat = null) {
  return items
    .map(item => {
      const thucHien = so(item.thucHien);
      const target = so(item.target);
      const phanTram = tinhPhanTram(thucHien, target, item.phanTramHTGoc);
      const duKien = so(item.duKienGoc);
      const phanTramDuKien = so(item.phanTramDuBaoGoc);
      const chiTietDuKien = phanTramDuKien !== 0 || duKien !== 0
        ? ` • Dự kiến ${dinhDangSo(duKien)} (${dinhDangPhanTram(phanTramDuKien)})`
        : "";
      return {
        ten: tenHienThiMon(item, caiDat) || "Chưa rõ ngành hàng",
        giaTri: dinhDangPhanTram(phanTram),
        chiTiet: `Thực hiện ${dinhDangSo(thucHien)} / Target ${dinhDangSo(target)}${chiTietDuKien}`,
        sapXep: phanTram,
      };
    })
    .sort((a, b) => b.sapXep - a.sapXep)
    .slice(0, gioiHan);
}

function taoDongNhanVien(items, gioiHan = 16) {
  const tongDoanhThu = items.reduce((sum, item) => sum + so(item.doanhThuQD), 0);
  return items
    .map(item => {
      const doanhThu = so(item.doanhThuQD);
      const tiTrong = tongDoanhThu !== 0 ? (doanhThu / tongDoanhThu) * 100 : 0;
      return {
        ten: `${chuoi(item.maNV)} - ${chuoi(item.hoTen)}`.replace(/^\s*-\s*/, ""),
        giaTri: dinhDangSo(doanhThu),
        chiTiet: `Số lượng ${dinhDangSo(so(item.soLuong))} • Tỉ trọng ${dinhDangPhanTram(tiTrong)}`,
        sapXep: doanhThu,
      };
    })
    .sort((a, b) => b.sapXep - a.sapXep)
    .slice(0, gioiHan);
}

function thongKeSucKhoe(duLieu, caiDat) {
  const luyKe = danhSach(duLieu.doanhThuNhanVien);
  const realtime = danhSach(duLieu.doanhThuNhanVienRealtime);
  const bangThiDua = doiTuong(duLieu.thiDuaNhanVien);
  const sucKhoeBoSung = doiTuong(duLieu.sucKhoeBoSungNhanVien);
  const dsQuanLy = danhSach(caiDat.danhSachNhanVien);
  const chiaTarget = doiTuong(caiDat.chiaTargetNganhHang);
  const cacMon = locMonTheoDoi(danhSach(duLieu.danhSachThiDua), caiDat, false);

  const bangThiDuaTheoKhoa = new Map();
  const bangThiDuaNormMap = new Map();
  const maNVTuThiDua = new Set();
  for (const [kNganh, inner] of Object.entries(bangThiDua)) {
    const m = doiTuong(inner);
    const kRaw = khoaSoSanhThuan(kNganh);
    const kLoc = khoaMonThiDua(kNganh, caiDat);
    for (const kKey of new Set([kRaw, kLoc].filter(Boolean))) {
      const mergedNorm = mergeMonValueMap(bangThiDuaNormMap.get(kKey), m);
      bangThiDuaNormMap.set(kKey, mergedNorm);
      bangThiDuaTheoKhoa.set(kKey, mergedNorm);
    }
    bangThiDuaTheoKhoa.set(kNganh, mergeMonValueMap(bangThiDuaTheoKhoa.get(kNganh), m));
    for (const kNV of Object.keys(m)) {
      if (kNV && !kNV.startsWith("__") && /^\d+$/.test(kNV.trim())) {
        maNVTuThiDua.add(kNV.trim());
      }
    }
  }
  const bangThiDuaNormEntries = [...bangThiDuaNormMap.entries()];

  const chiaTargetTheoKhoa = new Map();
  for (const [kChia, dsMa] of Object.entries(chiaTarget)) {
    if (!Array.isArray(dsMa)) continue;
    const list = dsMa.map(String);
    chiaTargetTheoKhoa.set(kChia, list);
    for (const kKey of [khoaSoSanhThuan(kChia), khoaMonThiDua(kChia, caiDat)]) {
      if (kKey && !chiaTargetTheoKhoa.has(kKey)) chiaTargetTheoKhoa.set(kKey, list);
    }
  }

  const exactMatchedKeys = new Set();
  for (const item of cacMon) {
    const ten = tenHienThiMon(item, caiDat);
    const tenGoc = chuoi(item.tenNganhHangGoc).trim() || ten;
    for (const kKey of [khoaSoSanhThuan(tenGoc), khoaMonThiDua(tenGoc, caiDat), khoaSoSanhThuan(ten), khoaSoSanhThuan(item.tenNganhHang)]) {
      if (kKey && bangThiDuaNormMap.has(kKey)) exactMatchedKeys.add(kKey);
    }
  }

  const cacMonPrepared = cacMon.map(item => {
    const ten = tenHienThiMon(item, caiDat) || "Ngành hàng";
    const tenGoc = chuoi(item.tenNganhHangGoc).trim() || ten;
    const kRaw = khoaSoSanhThuan(tenGoc) || khoaSoSanhThuan(ten);
    const kLoc = khoaMonThiDua(tenGoc, caiDat) || khoaSoSanhThuan(ten);
    const kTenField = khoaSoSanhThuan(item.tenNganhHang);
    const nguoiDuocGiao =
      chiaTargetTheoKhoa.get(tenGoc) ||
      chiaTargetTheoKhoa.get(ten) ||
      (kRaw && chiaTargetTheoKhoa.get(kRaw)) ||
      (kLoc && chiaTargetTheoKhoa.get(kLoc)) ||
      (kTenField && chiaTargetTheoKhoa.get(kTenField)) ||
      [];
    const mapMon = resolveBangThiDuaMon(
      bangThiDuaTheoKhoa,
      bangThiDuaNormEntries,
      exactMatchedKeys,
      ten,
      tenGoc,
      kRaw,
      kLoc,
      kTenField
    );
    return { item, ten, tenGoc, kRaw, kLoc, kTenField, nguoiDuocGiao, mapMon };
  });

  const maNVs = new Set([
    ...dsQuanLy.map(item => chuoi(item.maNV).trim()).filter(Boolean),
    ...luyKe.map(item => chuoi(item.maNV).trim()).filter(Boolean),
    ...realtime.map(item => chuoi(item.maNV).trim()).filter(Boolean),
    ...maNVTuThiDua,
    ...Object.keys(sucKhoeBoSung).map(k => k.trim()).filter(Boolean),
  ]);
  const tongDT = luyKe.reduce((sum, item) => sum + Math.max(0, so(item.doanhThuQD)), 0);
  return [...maNVs].map(maNV => {
    const nvQuanLy = dsQuanLy.find(item => chuoi(item.maNV).trim() === maNV) || {};
    const nvLK = luyKe.find(item => chuoi(item.maNV).trim() === maNV) || {};
    const nvRT = realtime.find(item => chuoi(item.maNV).trim() === maNV) || {};
    const nv = Object.keys(nvLK).length ? nvLK : Object.keys(nvRT).length ? nvRT : nvQuanLy;
    const skBoSung = doiTuong(sucKhoeBoSung[maNV]);
    const mon = {};
    const monByNorm = new Map();
    for (const { item, ten, tenGoc, kRaw, kLoc, kTenField, nguoiDuocGiao, mapMon } of cacMonPrepared) {
      if (nguoiDuocGiao.length && !nguoiDuocGiao.includes(maNV)) continue;
      const soNguoi = Math.max(1, nguoiDuocGiao.length || dsQuanLy.length || 1);
      const targetCaNhan = so(mapMon[`__target_${maNV}__`]) || so(mapMon.__target_ca_nhan__) || (so(item.target) / soNguoi);
      const thucHien = so(mapMon[maNV]);
      mon[ten] = targetCaNhan > 0 ? (thucHien / targetCaNhan) * 100 : 0;
      if (tenGoc) monByNorm.set(tenGoc, ten);
      if (kRaw) monByNorm.set(kRaw, ten);
      if (kLoc) monByNorm.set(kLoc, ten);
      if (kTenField) monByNorm.set(kTenField, ten);
    }
    const phanTramThiDuaSK = doiTuong(skBoSung.phanTramThiDuaCaNhan);
    for (const [tenMon, ptVal] of Object.entries(phanTramThiDuaSK)) {
      const kSKRaw = khoaSoSanhThuan(tenMon);
      const kSKLoc = khoaMonThiDua(tenMon, caiDat);
      let targetTen =
        (mon[tenMon] !== undefined ? tenMon : undefined) ||
        (kSKRaw ? monByNorm.get(kSKRaw) : undefined) ||
        (kSKLoc ? monByNorm.get(kSKLoc) : undefined);
      if (!targetTen) {
        for (const needle of [kSKLoc, kSKRaw]) {
          if (!needle || needle.length < 14) continue;
          const matches = [...new Set(
            [...monByNorm.entries()]
              .filter(([kM]) => kM.length >= 14 && (kM.startsWith(needle) || needle.startsWith(kM)))
              .map(([, name]) => name)
          )];
          if (matches.length === 1) {
            targetTen = matches[0];
            break;
          }
        }
      }
      if (targetTen && mon[targetTen] === 0 && so(ptVal) > 0) {
        mon[targetTen] = so(ptVal);
      }
    }
    const cacTyLe = Object.values(mon);
    const soMonDat = cacTyLe.filter(v => v >= 100).length;
    const tbThiDua = cacTyLe.length ? cacTyLe.reduce((a, b) => a + Math.min(100, Math.max(0, b)), 0) / cacTyLe.length : 0;
    const dt = so(skBoSung.doanhThuQDSucKhoe) || so(nv.doanhThuQD);
    const tiTrong = so(skBoSung.phanTramQuyDoi) || (tongDT > 0 ? (Math.max(0, dt) / tongDT) * 100 : 0);
    const diemDoanhThu = Math.min(100, Math.max(0, so(skBoSung.phanTramTarget) || so(nv.phanTramHT) || tiTrong * 4));
    const diem = cacTyLe.length ? 0.65 * tbThiDua + 0.35 * diemDoanhThu : diemDoanhThu;
    const muc = diem >= 70 ? "KHỎE" : diem >= 45 ? "TRUNG BÌNH" : "YẾU";
    return { maNV, hoTen: chuoi(nv.hoTen).trim() || chuoi(nvQuanLy.hoTen).trim() || `NV ${maNV}`, diem, muc, soMonDat, tongMon: cacTyLe.length, dt, tiTrong, nv, skBoSung, mon };
  }).sort((a, b) => b.diem - a.diem);
}

function laTenSieuThiMacDinh(ten) {
  const s = String(ten || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/đ/gi, "d")
    .trim()
    .toLowerCase()
    .replace(/\s+/g, " ");
  return !s || s === "sieu thi mac dinh" || s === "default" || s === "dmx hub";
}

function chonTenDonViSieuThi(sieuThiRow, fallbackDonVi = "") {
  const tenST = chuoi(sieuThiRow?.ten_sieu_thi).trim();
  if (tenST && !laTenSieuThiMacDinh(tenST)) return tenST;
  const scraped = chuoi(fallbackDonVi).trim();
  if (scraped) return scraped;
  const maST = chuoi(sieuThiRow?.ma_sieu_thi).trim();
  if (maST && !laTenSieuThiMacDinh(maST)) return maST;
  return "ĐIỆN MÁY XANH";
}

async function taoBaoCaoBot(env, loai, userId, sieuThiId, maNV = "") {
  const { ngay, duLieu, ngayCapNhat } = await docDuLieuNgay(env, userId, sieuThiId);
  const sieuThi = await getDb(env)
    .prepare("SELECT ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_cap_nhat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
    .bind(sieuThiId, userId)
    .first();
  const caiDat = doiTuong(safeJsonParse(sieuThi?.cai_dat, {}));
  const dayMs = Date.parse(ngayCapNhat || "") || 0;
  const storeMs = Date.parse(sieuThi?.ngay_cap_nhat || "") || 0;
  const dataUpdatedAt = storeMs > dayMs ? String(sieuThi?.ngay_cap_nhat || "") : String(ngayCapNhat || "");
  const ngayHienThi = hienThiNgay(ngay);
  const capNhatLuc = chuoi(duLieu.capNhatLuc, new Date().toISOString());
  const donVi = chonTenDonViSieuThi(sieuThi, duLieu.thongTinDonVi);

  if (["tongquan", "doanhthu", "realtime", "luyke", "luyke_du_kien", "bieu_do_realtime_thang"].includes(loai)) {
    const luyKe = doiTuong(duLieu.doanhThu);
    const realtime = doiTuong(duLieu.doanhThuRealtime);
    const qdLuyKe = so(luyKe.doanhThuQuyDoi);
    const qdRealtime = so(realtime.doanhThuQuyDoi);
    const targetLuyKeQD = (so(luyKe.targetQuyDoi) || so(luyKe.targetThuc)) * phanTramTarget(caiDat, false) / 100;
    const targetRealtimeQD = (so(realtime.targetQuyDoi) || so(realtime.targetThuc)) * phanTramTarget(caiDat, true) / 100;
    const phanTramLuyKe = tinhPhanTram(qdLuyKe, targetLuyKeQD);
    const phanTramRealtime = tinhPhanTram(qdRealtime, targetRealtimeQD);
    const duKienLuyKe = so(luyKe.duKienQuyDoi) || so(luyKe.duKienThuc);
    const phanTramDuKien = tinhPhanTram(duKienLuyKe, targetLuyKeQD);

    const noiDung = [
      `BÁO CÁO DOANH THU ${ngayHienThi}`,
      donVi,
      `• Lũy kế QĐ: ${dinhDangSo(qdLuyKe)}/${dinhDangSo(targetLuyKeQD)} | HT ${dinhDangPhanTram(phanTramLuyKe)}`,
      `• Dự kiến: ${dinhDangSo(duKienLuyKe)}/${dinhDangSo(targetLuyKeQD)} | ${dinhDangPhanTram(phanTramDuKien)}`,
      `• Realtime QĐ: ${dinhDangSo(qdRealtime)}/${dinhDangSo(targetRealtimeQD)} | HT ${dinhDangPhanTram(phanTramRealtime)}`,
      `• Khách/Bill: ${dinhDangSo(so(realtime.luotKhach), 0)}/${dinhDangSo(so(realtime.soBill), 0)}`,
      `Cập nhật: ${capNhatLuc}`,
    ].join("\n");

    const tieuDe = loai === "bieu_do_realtime_thang"
      ? "BIỂU ĐỒ REALTIME THÁNG"
      : ["realtime", "doanhthu_thidua_realtime"].includes(loai)
        ? "DOANH THU REALTIME"
        : ["luyke", "doanhthu_thidua_luyke", "luyke_du_kien"].includes(loai)
          ? "DOANH THU LŨY KẾ"
          : "TỔNG QUAN DOANH THU";

    return { loai, ngay, ngayHienThi, capNhatLuc, dataUpdatedAt, donVi, tieuDe, noiDung };
  }

  if (["suckhoe", "sk", "msnv", "bieu_do_suc_khoe_nv", "chi_tiet_nhan_vien"].includes(loai)) {
    const ds = thongKeSucKhoe(duLieu, caiDat);
    if (loai === "msnv" || loai === "sk") {
      const maTim = maNV.trim().toLowerCase();
      const item = ds.find(x => x.maNV.toLowerCase() === maTim || x.maNV.toLowerCase().endsWith(maTim));
      if (!maNV || !item) throw new Error(`Không tìm thấy nhân viên có mã ${maNV || "đã nhập"}.`);
      const nv = item.nv;
      const sk = item.skBoSung || {};
      const mon = Object.entries(item.mon).sort((a, b) => so(b[1]) - so(a[1]));
      const cacDong = [
        { ten: "Doanh thu quy đổi", giaTri: `${dinhDangSo(item.dt)} tr` },
        ...(so(sk.phanTramTarget) > 0 || so(sk.mucTieuTargetQD) > 0
          ? [{ ten: "% Target doanh thu", giaTri: dinhDangPhanTram(so(sk.phanTramTarget)) }]
          : []),
        ...(so(sk.phanTramTraCham) > 0 || so(sk.phanTramBanKem) > 0
          ? [{ ten: "Trả chậm / Bán kèm", giaTri: `${dinhDangPhanTram(so(sk.phanTramTraCham))} / ${dinhDangPhanTram(so(sk.phanTramBanKem))}` }]
          : [{ ten: "Số lượng đơn", giaTri: dinhDangSo(so(nv.soLuong)) }]),
        ...mon.map(([ten, pt]) => ({ ten, giaTri: dinhDangPhanTram(so(pt)) })),
      ];
      return {
        loai,
        ngay,
        ngayHienThi,
        capNhatLuc,
        dataUpdatedAt,
        donVi,
        maNV: item.maNV,
        hoTen: item.hoTen,
        choPhepBaoSucKhoeTrongNhom: Boolean(caiDat?.choPhepBaoSucKhoeTrongNhom),
        tieuDe: `SỨC KHỎE ${item.hoTen.toUpperCase()} (${item.maNV})`,
        noiDung: [
          `SỨC KHỎE NHÂN VIÊN ${item.hoTen} (${item.maNV})`,
          donVi,
          `• Điểm: ${dinhDangPhanTram(item.diem)} • ${item.muc}`,
          `• Thi đua: ${item.soMonDat}/${item.tongMon} môn đạt`,
          `• DT QĐ: ${dinhDangSo(item.dt)} • Tỉ trọng ${dinhDangPhanTram(item.tiTrong)}`,
          ...cacDong.slice(1).map(x => `• ${x.ten}: ${x.giaTri}`),
          `Cập nhật: ${capNhatLuc}`,
        ].join("\n"),
      };
    }
    const khoe = ds.filter(x => x.muc === "KHỎE").length;
    const tb = ds.filter(x => x.muc === "TRUNG BÌNH").length;
    const yeu = ds.filter(x => x.muc === "YẾU").length;
    return {
      loai,
      ngay,
      ngayHienThi,
      capNhatLuc,
      dataUpdatedAt,
      donVi,
      tieuDe: "SỨC KHỎE ĐỘI NGŨ",
      noiDung: [
        `SỨC KHỎE ĐỘI NGŨ ${ngayHienThi}`,
        donVi,
        `• Khỏe ${khoe} • Trung bình ${tb} • Yếu ${yeu}`,
        ...ds.map((x, i) => `${i + 1}. ${x.maNV} - ${x.hoTen}: ${dinhDangPhanTram(x.diem)} • ${x.muc} • ${x.soMonDat}/${x.tongMon} môn • DT QĐ ${dinhDangSo(x.dt)}`),
        `Cập nhật: ${capNhatLuc}`,
      ].join("\n"),
    };
  }

  if (["nhanvien", "xep_hang_nv_luyke", "xep_hang_nv_realtime"].includes(loai)) {
    const laRealtime = loai === "xep_hang_nv_realtime";
    const items = danhSach(laRealtime ? duLieu.doanhThuNhanVienRealtime : duLieu.doanhThuNhanVien);
    const cacDong = taoDongNhanVien(items);
    const tong = items.reduce((sum, item) => sum + so(item.doanhThuQD), 0);
    const dtST = doiTuong(laRealtime ? duLieu.doanhThuRealtime : duLieu.doanhThu);
    const targetST = (so(dtST.targetQuyDoi) || so(dtST.targetThuc)) * phanTramTarget(caiDat, laRealtime) / 100;
    const soNV = danhSach(caiDat.danhSachNhanVien).length || items.length;
    const targetMoiNV = soNV > 0 && targetST > 0 ? targetST / soNV : 0;
    return {
      loai,
      ngay,
      ngayHienThi,
      capNhatLuc,
      dataUpdatedAt,
      donVi,
      tieuDe: `XẾP HẠNG NHÂN VIÊN ${laRealtime ? "REALTIME" : "LŨY KẾ"}`,
      noiDung: [
        `XẾP HẠNG NHÂN VIÊN ${laRealtime ? "REALTIME" : "LŨY KẾ"} ${ngayHienThi}`,
        donVi,
        ...(targetMoiNV > 0 ? [`Target doanh thu/NV: ${dinhDangSo(targetMoiNV, 1)} tr`] : []),
        `Tổng doanh thu quy đổi: ${dinhDangSo(tong)}`,
        ...cacDong.slice(0, 10).map((item, index) => `${index + 1}. ${item.ten}: ${item.giaTri} • ${item.chiTiet}`),
        `Cập nhật: ${capNhatLuc}`,
      ].join("\n"),
    };
  }

  const luyKe = locMonTheoDoi(danhSach(duLieu.danhSachThiDua), caiDat, false);
  const realtime = locMonTheoDoi(danhSach(duLieu.danhSachThiDuaRealtime), caiDat, true);
  const cacDongLuyKe = taoDongThiDua(luyKe, 12, caiDat).map(item => ({ ...item, ten: `Lũy kế • ${item.ten}` }));
  const cacDongRealtime = taoDongThiDua(realtime, 12, caiDat).map(item => ({ ...item, ten: `Realtime • ${item.ten}` }));
  const chiLuyKe = loai === "doanhthu_thidua_luyke";
  const chiRealtime = loai === "doanhthu_thidua_realtime";
  const cacDong = chiLuyKe ? cacDongLuyKe : chiRealtime ? cacDongRealtime : [...cacDongLuyKe, ...cacDongRealtime];
  const daDatLuyKe = luyKe.filter(item => tinhPhanTram(so(item.thucHien), so(item.target), item.phanTramHTGoc) >= 100).length;
  const daDatRealtime = realtime.filter(item => tinhPhanTram(so(item.thucHien), so(item.target), item.phanTramHTGoc) >= 100).length;

  return {
    loai,
    ngay,
    ngayHienThi,
    capNhatLuc,
    dataUpdatedAt,
    donVi,
    tieuDe: chiLuyKe ? "DOANH THU & THI ĐUA LŨY KẾ" : chiRealtime ? "DOANH THU & THI ĐUA REALTIME" : "BẢNG THI ĐUA NGÀNH HÀNG",
    noiDung: [
      `THI ĐUA NGÀNH HÀNG ${ngayHienThi}`,
      donVi,
      `Lũy kế đạt: ${daDatLuyKe}/${luyKe.length} • Realtime đạt: ${daDatRealtime}/${realtime.length}`,
      ...cacDong.map((item, index) => `${index + 1}. ${item.ten}: ${item.giaTri} • ${item.chiTiet}`),
      `Cập nhật: ${capNhatLuc}`,
    ].join("\n"),
  };
}

async function loadDmxReport(env, reportType, lineUserId = "", dmxUserId = "", maNV = "", storeId = "", lineGroupId = "") {
  try {
    const [maLoai, sieuThiTrongLoai = ""] = String(reportType || "tongquan").split("~", 2);
    const loai = docLoaiBaoCaoBot(maLoai);
    const userId = /^[0-9a-f-]{36}$/i.test(dmxUserId)
      ? dmxUserId
      : (lineUserId || lineGroupId)
        ? await layNguoiDungTheoLine(env, lineUserId, lineGroupId)
        : await layNguoiDungBot(env);
    const botAllowed = await checkUserBotPermission(getDb(env), userId);
    if (!botAllowed) {
      return { text: `⛔ ${BOT_LINE_FORBIDDEN_MSG}` };
    }
    let sieuThiId = await laySieuThiBaoCao(env, userId, storeId || sieuThiTrongLoai, lineGroupId);
    let baoCao = null;
    try {
      baoCao = await taoBaoCaoBot(env, loai, userId, sieuThiId, maNV);
    } catch (primaryErr) {
      // Tài khoản có nhiều siêu thị (VD: lambello quản lý ĐMX Mộ Đức + ĐỨC THẠNH + ĐMS Đức Thắng):
      // nếu sk/msnv không thấy ở siêu thị mặc định -> tự tìm qua tất cả siêu thị còn lại của chủ nhóm!
      if ((loai === "sk" || loai === "msnv") && maNV && !storeId && !sieuThiTrongLoai) {
        const { results: otherStores } = await getDb(env)
          .prepare("SELECT id FROM dmx_sieu_thi WHERE nguoi_dung_id = ? AND id <> ? ORDER BY ngay_cap_nhat DESC LIMIT 20")
          .bind(userId, sieuThiId)
          .all()
          .catch(() => ({ results: [] }));
        for (const st of otherStores || []) {
          const altSid = String(st?.id || "").trim();
          if (!altSid) continue;
          try {
            const altBaoCao = await taoBaoCaoBot(env, loai, userId, altSid, maNV);
            sieuThiId = altSid;
            baoCao = altBaoCao;
            break;
          } catch {}
        }
      }
      if (!baoCao) throw primaryErr;
    }
    const anhDaTao = await layAnhBaoCaoDaTaoSan(env, userId, loai, sieuThiId, baoCao.ngay, baoCao.maNV || maNV);
    const urlAnhCuoi = anhDaTao?.url || "";
    const ngayHienThiCuoi = anhDaTao?.ngay ? hienThiNgay(anhDaTao.ngay) : baoCao.ngayHienThi;
    const imgMs = Date.parse(anhDaTao?.ngayCapNhat || "") || 0;
    const dataMs = Date.parse(baoCao.dataUpdatedAt || "") || 0;
    const anhCuHonDuLieu = Boolean(
      urlAnhCuoi &&
      ((imgMs > 0 && dataMs > 0 && (dataMs - imgMs) > 5000) ||
        (anhDaTao?.ngay && baoCao.ngay && anhDaTao.ngay < baoCao.ngay))
    );
    const storeLabel = String(baoCao.donVi || "").trim();
    const storePart = storeLabel ? ` ${storeLabel}` : "";
    const shortTitle = anhCuHonDuLieu
      ? `${baoCao.tieuDe}${storePart} ngày ${ngayHienThiCuoi}\n⏳ Dữ liệu mới vừa đồng bộ — VPS đang dựng ảnh mới, thử gõ lại sau ~15 giây.`
      : `${baoCao.tieuDe}${storePart} ngày ${ngayHienThiCuoi}`;
    const fullText = baoCao.noiDung || shortTitle;
    const reportDate = String(anhDaTao?.ngay || baoCao.ngay || "");
    const updatedAt = String(anhDaTao?.ngayCapNhat || baoCao.capNhatLuc || "");
    const finalReportType = anhDaTao?.loai || loai;

    return {
      text: (reportType === "msnv" || !urlAnhCuoi) ? fullText : shortTitle,
      fullText,
      imageUrl: isHttpsUrl(urlAnhCuoi) ? urlAnhCuoi : "",
      previewImageUrl: isHttpsUrl(urlAnhCuoi) ? urlAnhCuoi : "",
      reportType: finalReportType,
      reportDate,
      updatedAt,
      userId,
      sieuThiId,
      maNV: String(baoCao.maNV || ""),
      hoTen: String(baoCao.hoTen || ""),
      choPhepBaoSucKhoeTrongNhom: Boolean(baoCao.choPhepBaoSucKhoeTrongNhom),
      imageVersion: [finalReportType, reportDate, updatedAt, updatedAt ? "" : urlAnhCuoi].join("|"),
    };
  } catch (error) {
    console.error("DMX report error", error);
    return { text: error instanceof Error ? error.message : "Không đọc được dữ liệu DMX từ Cloudflare D1. Vui lòng thử lại sau." };
  }
}

async function bindGroup(env, groupId, ma, tenNhom, options = {}) {
  const { viaUnifiedCommand = false } = options || {};
  try {
    const maSach = String(ma || "").replace(/\D/g, "");
    if (maSach.length !== 6 || !/^[CR][0-9a-f]{20,64}$/.test(groupId)) {
      return viaUnifiedCommand ? { silent: true } : { text: "Mã gắn nhóm hoặc mã nhóm LINE OA không hợp lệ." };
    }
    const db = getDb(env);
    await ensureLineBindPairColumns(db);
    const maHash = await sha256Hex(maSach);
    const isoNow = new Date().toISOString();
    const maGan = await db
      .prepare("SELECT nguoi_dung_id, COALESCE(da_gan_oa, 0) AS da_gan_oa, COALESCE(da_gan_vps, 0) AS da_gan_vps FROM dmx_line_ma_gan_nhom WHERE ma_hash = ? AND het_han > ? LIMIT 1")
      .bind(maHash, isoNow)
      .first();
    if (!maGan?.nguoi_dung_id) {
      return viaUnifiedCommand ? { silent: true } : { text: "Mã gắn nhóm không đúng hoặc đã hết hạn." };
    }
    if (Number(maGan.da_gan_oa) === 1 && viaUnifiedCommand) {
      return { silent: true };
    }
    const botAllowed = await checkUserBotPermission(db, maGan.nguoi_dung_id);
    if (!botAllowed) {
      return viaUnifiedCommand ? { silent: true } : { text: `⛔ ${BOT_LINE_FORBIDDEN_MSG}` };
    }
    const resolvedTenNhom = String(tenNhom || "").trim() || (await getGroupName(env.LINE_CHANNEL_ACCESS_TOKEN, groupId));
    const vpsAlreadyBound = Number(maGan.da_gan_vps) === 1;
    const otpStmt = !viaUnifiedCommand || vpsAlreadyBound
      ? db.prepare("DELETE FROM dmx_line_ma_gan_nhom WHERE ma_hash = ?").bind(maHash)
      : db.prepare("UPDATE dmx_line_ma_gan_nhom SET da_gan_oa = 1 WHERE ma_hash = ?").bind(maHash);

    await db.batch([
      db
        .prepare(
          `INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, pair_hash, ngay_tao, ngay_cap_nhat)
           VALUES (?, ?, ?, 1, ?, ?, ?)
           ON CONFLICT(line_group_id, nguoi_dung_id) DO UPDATE SET
             ten_nhom = excluded.ten_nhom,
             dang_hoat_dong = 1,
             pair_hash = excluded.pair_hash,
             ngay_cap_nhat = excluded.ngay_cap_nhat`
        )
        .bind(groupId, maGan.nguoi_dung_id, resolvedTenNhom.slice(0, 120), maHash, isoNow, isoNow),
      otpStmt,
      prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
    ]);

    if (viaUnifiedCommand && !vpsAlreadyBound) {
      // Nhường Bot VPS (chạy chậm hơn ~2-8 giây) gửi 1 tin xác nhận gộp duy nhất cho cả 2 bot
      return { silent: true };
    }
    if (viaUnifiedCommand && vpsAlreadyBound) {
      return {
        text: `✅ Đã gắn nhóm “${resolvedTenNhom}” thành công cho cả Bot VPS (lịch gửi ảnh & nhắc @tag) và Bot OA (tra cứu lệnh & SK cá nhân).`,
      };
    }
    return {
      text: `✅ Đã gắn nhóm “${resolvedTenNhom}” cho Bot OA (tra cứu lệnh & SK cá nhân).`,
    };
  } catch (error) {
    console.error("Bind group error", error);
    return viaUnifiedCommand ? { silent: true } : { text: "Không kết nối được cơ sở dữ liệu khi gắn nhóm. Vui lòng thử lại." };
  }
}

async function getGroupName(accessToken, groupId, fallbackName = "Nhóm LINE") {
  try {
    const response = await fetch(`https://api.line.me/v2/bot/group/${encodeURIComponent(groupId)}/summary`, {
      headers: { Authorization: `Bearer ${accessToken}` },
    });
    const data = await response.json();
    return response.ok && data.groupName ? String(data.groupName) : fallbackName;
  } catch {
    return fallbackName;
  }
}

async function handleAccountCommand(env, command, lineUserId) {
  if (!lineUserId) return { text: "LINE chưa cung cấp mã người gửi. Hãy kết bạn với bot rồi thử lại trong chat riêng." };
  const hanhDong = command === "/lienket" ? "tao_ma" : command === "/taikhoan" ? "trang_thai" : "huy";
  try {
    const db = getDb(env);
    if (hanhDong === "tao_ma") {
      const ma = randomSixDigits();
      const maHash = await sha256Hex(ma);
      const isoNow = new Date().toISOString();
      const hetHan = new Date(Date.now() + THOI_HAN_MA_PHUT * 60_000).toISOString();
      await db.batch([
        db.prepare("DELETE FROM dmx_line_ma_lien_ket WHERE line_user_id = ?").bind(lineUserId),
        db
          .prepare("INSERT INTO dmx_line_ma_lien_ket (ma_hash, line_user_id, het_han, ngay_tao) VALUES (?, ?, ?, ?)")
          .bind(maHash, lineUserId, hetHan, isoNow),
      ]);
      return {
        text: [
          "MÃ LIÊN KẾT DMX",
          ma,
          `Mã có hiệu lực ${THOI_HAN_MA_PHUT} phút.`,
          "Mở ứng dụng DMX → Quản trị/Cài đặt → Kết nối LINE, rồi nhập mã trên.",
          "Không gửi mã này cho người khác.",
        ].join("\n"),
      };
    }

    if (hanhDong === "trang_thai") {
      const lk = await db
        .prepare("SELECT nguoi_dung_id FROM dmx_line_lien_ket WHERE line_user_id = ? LIMIT 1")
        .bind(lineUserId)
        .first();
      if (!lk?.nguoi_dung_id) {
        return { text: "LINE chưa kết nối tài khoản DMX. Gõ lienket để bắt đầu." };
      }
      const u = await db
        .prepare("SELECT username, is_active, cho_dung_bot FROM dmx_users WHERE id = ? LIMIT 1")
        .bind(lk.nguoi_dung_id)
        .first();
      const hoSo = u?.username
        ? { ten_dang_nhap: u.username }
        : await db
            .prepare("SELECT ten_dang_nhap FROM dmx_ho_so WHERE nguoi_dung_id = ? LIMIT 1")
            .bind(lk.nguoi_dung_id)
            .first();
      const duocDung = isUserBotAllowed(u);
      return {
        text: `LINE đang kết nối với tài khoản DMX: ${hoSo?.ten_dang_nhap || "đã xác nhận"}.\nQuyền dùng Bot LINE: ${duocDung ? "✅ Đang bật" : "⛔ Đang khóa (liên hệ Admin)"}.`,
      };
    }

    await db.batch([
      db.prepare("DELETE FROM dmx_line_lien_ket WHERE line_user_id = ?").bind(lineUserId),
      db.prepare("DELETE FROM dmx_line_ma_lien_ket WHERE line_user_id = ?").bind(lineUserId),
    ]);
    return { text: "Đã ngắt kết nối tài khoản DMX khỏi LINE." };
  } catch (error) {
    console.error("DMX link error", error);
    return { text: "Không kết nối được dịch vụ tài khoản DMX. Vui lòng thử lại sau." };
  }
}

function commandMenuReport() {
  const commands = [
    ["Doanh thu", "doanhthu"],
    ["Realtime", "realtime"],
    ["Lũy kế", "luyke"],
    ["NV Lũy kế", "nhanvien"],
    ["NV Realtime", "nvrealtime"],
    ["Thi đua", "thidua"],
    ["Sức khỏe ĐN", "suckhoe"],
    ["Biểu đồ RT", "bieudo"],
    ["Tổng quan", "tongquan"],
    ["Tài khoản", "taikhoan"],
    ["Liên kết", "lienket"],
    ["Mã nhóm", "id"],
    ["Kiểm tra bot", "ping"],
  ];
  return {
    text: [
      "📋 DANH SÁCH LỆNH DMX BOT OA",
      "• Chọn nút gợi ý bên dưới hoặc gõ trực tiếp tên lệnh (không cần dấu /):",
      "• Ảnh sức khỏe 1 NV: sk MÃ_NV (VD: sk 116719)",
      "• Chi tiết chữ + ảnh 1 NV: msnv MÃ_NV (VD: msnv 116719)",
      "• Gắn nhóm 1 lần cho cả Bot VPS & Bot OA: /gannhom MÃ_6_SỐ (lấy mã trong App)",
      "• Giải trí khuấy động nhóm (100% bảo mật): boique [tên], nhavia [tên]",
      "• Admin điểm danh nhân viên tra SK: /kiemtrask (hôm nay) hoặc /kiemtrask homqua (hôm qua)",
    ].join("\n"),
    quickReply: {
      items: commands.map(([label, text]) => ({
        type: "action",
        action: { type: "message", label, text },
      })),
    },
  };
}

function createMessages(report) {
  const messages = [];
  const multiUrls = Array.isArray(report?.imageUrls) ? report.imageUrls.filter(isHttpsUrl) : [];
  if (multiUrls.length > 0) {
    for (const imgUrl of multiUrls.slice(0, 4)) {
      messages.push({
        type: "image",
        originalContentUrl: imgUrl,
        previewImageUrl: imgUrl,
      });
    }
  } else if (isHttpsUrl(report.imageUrl)) {
    messages.push({
      type: "image",
      originalContentUrl: report.imageUrl,
      previewImageUrl: isHttpsUrl(report.previewImageUrl) ? report.previewImageUrl : report.imageUrl,
    });
  }
  const tieuDe = String(report.text || "").trim();
  if (tieuDe && messages.length < 5) {
    const textMessage = { type: "text", text: tieuDe.slice(0, 5000) };
    if (report.quickReply) textMessage.quickReply = report.quickReply;
    messages.push(textMessage);
  }
  if (!messages.length) messages.push({ type: "text", text: "Báo cáo hiện chưa có nội dung." });
  return messages.slice(0, 5);
}

async function replyReport(accessToken, replyToken, report) {
  const response = await fetch(LINE_REPLY_URL, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${accessToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ replyToken, messages: createMessages(report) }),
  });
  if (!response.ok) {
    console.error("LINE reply failed", response.status, await response.text());
    return false;
  }
  return true;
}

async function pushReport(accessToken, to, report) {
  const response = await fetch(LINE_PUSH_URL, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${accessToken}`,
      "Content-Type": "application/json",
      "X-Line-Retry-Key": crypto.randomUUID(),
    },
    body: JSON.stringify({ to, messages: createMessages(report) }),
  });
  if (!response.ok) {
    const responseBody = await response.text();
    console.error("LINE push failed", response.status, responseBody);
    return false;
  }
  return true;
}

function isHttpsUrl(value) {
  if (typeof value !== "string" || !value) return false;
  try {
    return new URL(value).protocol === "https:";
  } catch {
    return false;
  }
}

async function verifyLineSignature(body, signature, secret) {
  if (!signature) return false;
  try {
    const key = await crypto.subtle.importKey(
      "raw",
      encoder.encode(secret),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["verify"]
    );
    const signatureBytes = Uint8Array.from(atob(signature), char => char.charCodeAt(0));
    return await crypto.subtle.verify("HMAC", key, signatureBytes, encoder.encode(body));
  } catch {
    return false;
  }
}

function jsonResponse(value, status = 200) {
  return new Response(JSON.stringify(value), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

// ==========================================
// CLOUDFLARE R2 IMAGE UPLOAD & SERVING (MIỄN PHÍ 10GB + 0Đ EGRESS)
// ==========================================

function isAllowedImageBytes(buf) {
  const b = new Uint8Array(buf);
  if (b.length < 4) return false;
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return true; // JPEG
  if (b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) return true; // PNG
  if (
    b.length >= 12 &&
    b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 &&
    b[8] === 0x57 && b[9] === 0x45 && b[10] === 0x42 && b[11] === 0x50
  ) {
    return true; // WebP
  }
  return false;
}

async function resolveStoreAccess(env, user, requestedSid) {
  if (!user?.id) return null;
  const sid = String(requestedSid || "").trim();
  const db = getDb(env);
  const isSuper = isRootSuperAdmin(user);

  if (sid) {
    if (!/^[0-9a-f-]{36}$/i.test(sid)) return null;
    if (isSuper) {
      const anyRow = await db
        .prepare(
          `SELECT s.id, s.nguoi_dung_id, u.username
           FROM dmx_sieu_thi s
           LEFT JOIN dmx_users u ON u.id = s.nguoi_dung_id
           WHERE s.id = ?
           LIMIT 1`
        )
        .bind(sid)
        .first();
      if (!anyRow?.id) return null;
      return {
        sieuThiId: String(anyRow.id),
        ownerUserId: String(anyRow.nguoi_dung_id),
        ownerUsername: normalizeDmxUsername(anyRow.username) || DMX_ROOT_ADMIN,
      };
    }
    const owned = await db
      .prepare("SELECT id FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
      .bind(sid, user.id)
      .first();
    return owned?.id
      ? { sieuThiId: String(owned.id), ownerUserId: String(user.id), ownerUsername: String(user.username || "") }
      : null;
  }

  if (isSuper) {
    const profile = await db
      .prepare("SELECT sieu_thi_dang_chon FROM dmx_ho_so WHERE nguoi_dung_id = ? LIMIT 1")
      .bind(user.id)
      .first();
    const chosenId = profile?.sieu_thi_dang_chon ? String(profile.sieu_thi_dang_chon).trim() : "";
    if (chosenId) {
      const chosenRow = await db
        .prepare(
          `SELECT s.id, s.nguoi_dung_id, u.username
           FROM dmx_sieu_thi s
           LEFT JOIN dmx_users u ON u.id = s.nguoi_dung_id
           WHERE s.id = ?
           LIMIT 1`
        )
        .bind(chosenId)
        .first();
      if (chosenRow?.id) {
        return {
          sieuThiId: String(chosenRow.id),
          ownerUserId: String(chosenRow.nguoi_dung_id),
          ownerUsername: normalizeDmxUsername(chosenRow.username) || DMX_ROOT_ADMIN,
        };
      }
    }
  }

  try {
    const fallbackSid = await laySieuThiBaoCao(env, user.id, "");
    return fallbackSid
      ? { sieuThiId: String(fallbackSid), ownerUserId: String(user.id), ownerUsername: String(user.username || "") }
      : null;
  } catch {
    return null;
  }
}

async function resolveVerifiedStoreId(env, userId, requestedSid, usernameHint = "") {
  const access = await resolveStoreAccess(env, { id: userId, username: usernameHint }, requestedSid);
  return access?.sieuThiId || null;
}

async function resolveOpsTargetAccount(env, user, request, url) {
  if (!isRootSuperAdmin(user)) {
    const tenant = normalizeWebTenantId(user.username);
    return { tenant, ownerUserId: String(user.id), ownerUsername: String(user.username || "") };
  }
  const explicitTenant = String(
    url?.searchParams?.get("tenant") || request?.headers?.get("x-dmx-tenant") || ""
  ).trim();
  if (explicitTenant) {
    const cleanTenant = normalizeWebTenantId(explicitTenant);
    const ownerRow = await getDb(env)
      .prepare("SELECT id, username FROM dmx_users WHERE username = ? LIMIT 1")
      .bind(cleanTenant)
      .first()
      .catch(() => null);
    return {
      tenant: cleanTenant,
      ownerUserId: ownerRow?.id ? String(ownerRow.id) : String(user.id),
      ownerUsername: ownerRow?.username ? String(ownerRow.username) : cleanTenant,
    };
  }
  const requestedSid = String(
    url?.searchParams?.get("sid") || request?.headers?.get("x-dmx-store-id") || ""
  ).trim();
  const access = await resolveStoreAccess(env, user, requestedSid);
  if (access?.ownerUsername) {
    return {
      tenant: normalizeWebTenantId(access.ownerUsername),
      ownerUserId: access.ownerUserId,
      ownerUsername: access.ownerUsername,
    };
  }
  return {
    tenant: normalizeWebTenantId(user.username),
    ownerUserId: String(user.id),
    ownerUsername: String(user.username || DMX_ROOT_ADMIN),
  };
}

async function handleR2ImageGet(request, env, url) {
  if (!env.R2_IMAGES) {
    return new Response("R2 storage is not bound", { status: 503 });
  }
  const key = decodeURIComponent(url.pathname.slice("/r2/img/".length));
  if (!key || !key.startsWith("bot-anh/") || key.includes("..") || !/\.(jpg|jpeg|png|webp)$/i.test(key)) {
    return new Response("Invalid key", { status: 400 });
  }
  const isHead = request.method === "HEAD";
  const object = isHead && typeof env.R2_IMAGES.head === "function"
    ? await env.R2_IMAGES.head(key)
    : await env.R2_IMAGES.get(key);
  if (!object) {
    return new Response("Not found", { status: 404 });
  }
  const headers = new Headers();
  object.writeHttpMetadata(headers);
  if (!headers.has("Content-Type")) headers.set("Content-Type", "image/jpeg");
  if (typeof object.size === "number") headers.set("Content-Length", String(object.size));
  headers.set("X-Content-Type-Options", "nosniff");
  headers.set("Cache-Control", "public, max-age=31536000, immutable");
  headers.set("ETag", object.httpEtag);
  return new Response(isHead ? null : object.body, { status: 200, headers });
}

async function storeReportImageInR2(env, url, { userId, sieuThiId, loai, ngay, bytes }) {
  const db = getDb(env);
  const banGhiCu = await db
    .prepare("SELECT url_ben_ngoai FROM dmx_line_anh_bao_cao WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND loai = ? LIMIT 1")
    .bind(userId, sieuThiId, loai)
    .first();

  const laAnhSK = loai.startsWith("sk_");
  let oldUrl = String(banGhiCu?.url_ben_ngoai || "");
  const r2MetaKey = `bot-anh/${userId}/${sieuThiId}/meta-${loai}.json`;
  if (laAnhSK && !oldUrl) {
    const oldMetaObj = await env.R2_IMAGES.get(r2MetaKey);
    if (oldMetaObj) {
      try {
        const oldMeta = await oldMetaObj.json();
        if (typeof oldMeta?.urlBenNgoai === "string") oldUrl = oldMeta.urlBenNgoai;
      } catch { /* Bỏ qua nếu metadata cũ lỗi */ }
    }
  }

  const phienBan = `${Date.now()}-${crypto.randomUUID().slice(0, 8)}`;
  const r2Key = `bot-anh/${userId}/${sieuThiId}/${loai}-${phienBan}.jpg`;
  await env.R2_IMAGES.put(r2Key, bytes, {
    httpMetadata: {
      contentType: "image/jpeg",
      cacheControl: "public, max-age=31536000, immutable",
    },
  });

  const publicUrl = `${url.origin}/r2/img/${r2Key}`;
  const isoNow = new Date().toISOString();

  if (laAnhSK) {
    await env.R2_IMAGES.put(
      r2MetaKey,
      JSON.stringify({
        loai,
        ngay,
        nhaCungCap: "r2",
        duongDanLuuTru: null,
        urlBenNgoai: publicUrl,
        ngayCapNhat: isoNow,
      }),
      { httpMetadata: { contentType: "application/json", cacheControl: "no-store" } }
    );
  }

  await db
    .prepare(
      `INSERT INTO dmx_line_anh_bao_cao (nguoi_dung_id, sieu_thi_id, loai, ngay, nha_cung_cap, duong_dan_luu_tru, url_ben_ngoai, ngay_cap_nhat, xoa_sau)
       VALUES (?, ?, ?, ?, 'r2', NULL, ?, ?, NULL)
       ON CONFLICT(nguoi_dung_id, sieu_thi_id, loai) DO UPDATE SET
         ngay = excluded.ngay,
         nha_cung_cap = 'r2',
         duong_dan_luu_tru = NULL,
         url_ben_ngoai = excluded.url_ben_ngoai,
         ngay_cap_nhat = excluded.ngay_cap_nhat,
         xoa_sau = NULL`
    )
    .bind(userId, sieuThiId, loai, ngay, publicUrl, isoNow)
    .run();

  // Giữ ảnh cũ trên R2 trong 7 ngày để các tin nhắn Bot OA đã gửi trên LINE vẫn xem lại được;
  // cron `donAnhBaoCaoR2HetHan` sẽ tự động dọn ảnh cũ quá 7 ngày (không xóa ảnh đang active).
  return { ok: true, url: publicUrl, key: r2Key, ngay, loai, ngayCapNhat: isoNow };
}

async function handleR2ImageUpload(request, env, url) {
  if (!env.R2_IMAGES) {
    return jsonResponse({ loi: "Worker chưa gắn R2 bucket (R2_IMAGES)." }, 503);
  }
  try {
    const authHeader = request.headers.get("authorization") || "";
    const token = authHeader.replace(/^Bearer\s+/i, "").trim();
    const user = await verifyDmxJwtUser(env, token);
    if (!user?.id) {
      return jsonResponse({ loi: "Phiên đăng nhập không hợp lệ." }, 401);
    }
    if (!user.choDungBot) {
      return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
    }

    const loai = String(url.searchParams.get("loai") || "").trim().toLowerCase();
    const ngay = String(url.searchParams.get("ngay") || "").trim();
    const requestedSid = String(url.searchParams.get("sid") || request.headers.get("x-dmx-store-id") || "").trim();
    if (!loai || !/^[a-z0-9_-]{2,48}$/.test(loai) || !/^\d{4}-\d{2}-\d{2}$/.test(ngay)) {
      return jsonResponse({ loi: "Loại báo cáo hoặc ngày không hợp lệ." }, 400);
    }
    const storeAccess = await resolveStoreAccess(env, user, requestedSid);
    if (!storeAccess?.sieuThiId) {
      return jsonResponse({ loi: "Siêu thị không hợp lệ hoặc không thuộc tài khoản này." }, 403);
    }

    const bytes = await request.arrayBuffer();
    if (!bytes || bytes.byteLength === 0 || bytes.byteLength > 10 * 1024 * 1024) {
      return jsonResponse({ loi: "Dung lượng ảnh không hợp lệ (tối đa 10MB)." }, 413);
    }
    if (!isAllowedImageBytes(bytes)) {
      return jsonResponse({ loi: "Định dạng ảnh không hợp lệ (chỉ nhận JPEG/PNG/WebP)." }, 400);
    }

    const result = await storeReportImageInR2(env, url, {
      userId: storeAccess.ownerUserId,
      sieuThiId: storeAccess.sieuThiId,
      loai,
      ngay,
      bytes,
    });
    return jsonResponse(result);
  } catch (error) {
    console.error("POST /r2/upload error", error);
    return jsonResponse({ loi: error instanceof Error ? error.message : "Chưa tải được ảnh lên Cloudflare R2." }, 500);
  }
}

// ==========================================
// INTERNAL VPS API (/api/vps/* - XÁC THỰC BẰNG VPS_R2_UPLOAD_SECRET)
// ==========================================

function getRecentMonthRangesOA(anchorYmd, count = 6) {
  const m = /^(\d{4})-(\d{2})/.exec(String(anchorYmd || "").trim());
  const nowVn = new Date(Date.now() + 7 * 3600 * 1000);
  let y = m ? Number(m[1]) : nowVn.getUTCFullYear();
  let mo = m ? Number(m[2]) : nowVn.getUTCMonth() + 1;
  const ranges = [];
  for (let i = 0; i < count; i++) {
    const start = `${y}-${String(mo).padStart(2, "0")}-01`;
    const ny = mo === 12 ? y + 1 : y;
    const nm = mo === 12 ? 1 : mo + 1;
    const end = `${ny}-${String(nm).padStart(2, "0")}-01`;
    ranges.push({ maThang: `${y}-${String(mo).padStart(2, "0")}`, start, end });
    mo -= 1;
    if (mo === 0) {
      mo = 12;
      y -= 1;
    }
  }
  return ranges.reverse();
}

async function handleVpsApi(request, env, url) {
  const expectedSecret = String(env.VPS_R2_UPLOAD_SECRET || "").trim();
  if (!expectedSecret) {
    return jsonResponse({ loi: "Worker chưa cấu hình VPS_R2_UPLOAD_SECRET." }, 503);
  }
  const authHeader = request.headers.get("authorization") || "";
  const token = authHeader.replace(/^Bearer\s+/i, "").trim();
  if (!(await timingSafeEqualSecret(token, expectedSecret))) {
    return jsonResponse({ loi: "Khóa xác thực VPS không hợp lệ." }, 401);
  }

  const path = url.pathname;
  const method = request.method.toUpperCase();

  try {
    if (method === "POST" && path === "/api/vps/sk-lookup-log") {
      const body = await request.json().catch(() => null);
      const items = Array.isArray(body?.items) ? body.items.slice(0, 100) : body?.maNV ? [body] : [];
      let recorded = 0;
      for (const item of items) {
        if (!item?.nguoiDungId || !item?.sieuThiId || !item?.maNV) continue;
        await recordSkLookupLogOA(env, {
          nguoiDungId: item.nguoiDungId,
          sieuThiId: item.sieuThiId,
          maNV: item.maNV,
          hoTen: item.hoTen || "",
          nguon: item.nguon || "vps",
        });
        recorded += 1;
      }
      return jsonResponse({ ok: true, recorded });
    }

    if (method === "POST" && path === "/api/vps/cheer-cache") {
      const body = await request.json().catch(() => null);
      const items = Array.isArray(body?.items) ? body.items.slice(0, 50) : [];
      let saved = 0;
      if (env?.DB && items.length > 0) {
        if (!oaCheerTableReady) {
          await env.DB.prepare(
            "CREATE TABLE IF NOT EXISTS dmx_ai_cheer_history (ma_nv TEXT PRIMARY KEY, state_json TEXT NOT NULL, updated_at TEXT NOT NULL)"
          ).run();
          oaCheerTableReady = true;
        }
        const nowIso = new Date().toISOString();
        const stmts = [];
        for (const it of items) {
          const ma = normalizeMaNVOA(it?.ma_nv);
          if (!ma || !it?.state || typeof it.state !== "object") continue;
          const payload = JSON.stringify({
            styles: Array.isArray(it.state.styles) ? it.state.styles.slice(-18) : [],
            formats: Array.isArray(it.state.formats) ? it.state.formats.slice(-6) : [],
            hooks: Array.isArray(it.state.hooks) ? it.state.hooks.slice(-6) : [],
            fb: Array.isArray(it.state.fb) ? it.state.fb.slice(-8) : [],
            texts: Array.isArray(it.state.texts) ? it.state.texts.slice(-6) : [],
            snapshots: it.state.snapshots && typeof it.state.snapshots === "object" ? it.state.snapshots : {},
            prepared: it.state.prepared && typeof it.state.prepared === "object" ? it.state.prepared : {},
          });
          stmts.push(
            env.DB.prepare(
              "INSERT INTO dmx_ai_cheer_history (ma_nv, state_json, updated_at) VALUES (?, ?, ?) ON CONFLICT(ma_nv) DO UPDATE SET state_json = excluded.state_json, updated_at = excluded.updated_at"
            ).bind(ma, payload, nowIso)
          );
          saved++;
        }
        if (stmts.length > 0) {
          await env.DB.batch(stmts);
        }
      }
      return jsonResponse({ ok: true, saved });
    }

    if (method === "POST" && path === "/api/vps/r2-upload") {
      if (!env.R2_IMAGES) {
        return jsonResponse({ loi: "Worker chưa gắn R2 bucket (R2_IMAGES)." }, 503);
      }
      const userId = String(url.searchParams.get("uid") || "").trim();
      const requestedSid = String(url.searchParams.get("sid") || "").trim();
      const loai = String(url.searchParams.get("loai") || "").trim().toLowerCase();
      const ngay = String(url.searchParams.get("ngay") || "").trim();
      if (!/^[0-9a-f-]{36}$/i.test(userId) || !/^[0-9a-f-]{36}$/i.test(requestedSid)) {
        return jsonResponse({ loi: "Mã tài khoản hoặc siêu thị không hợp lệ." }, 400);
      }
      if (!loai || !/^[a-z0-9_-]{2,48}$/.test(loai) || !/^\d{4}-\d{2}-\d{2}$/.test(ngay)) {
        return jsonResponse({ loi: "Loại báo cáo hoặc ngày không hợp lệ." }, 400);
      }
      const sieuThiId = await resolveVerifiedStoreId(env, userId, requestedSid);
      if (!sieuThiId) {
        return jsonResponse({ loi: "Siêu thị không thuộc tài khoản này." }, 403);
      }
      const bytes = await request.arrayBuffer();
      if (!bytes || bytes.byteLength === 0 || bytes.byteLength > 10 * 1024 * 1024) {
        return jsonResponse({ loi: "Dung lượng ảnh không hợp lệ (tối đa 10MB)." }, 413);
      }
      if (!isAllowedImageBytes(bytes)) {
        return jsonResponse({ loi: "Định dạng ảnh không hợp lệ (chỉ nhận JPEG/PNG/WebP)." }, 400);
      }
      const result = await storeReportImageInR2(env, url, { userId, sieuThiId, loai, ngay, bytes });
      return jsonResponse(result);
    }

    const db = getDb(env);

    // 0. Poll tổng hợp siêu nhẹ: chỉ đọc 1 dòng dmx_sync_meta khi chưa có dữ liệu/lịch mới (giảm >99% D1 rows_read)
    if (method === "GET" && path === "/api/vps/poll") {
      const reqDataVer = Number(url.searchParams.get("data_ver") || 0) || 0;
      const reqSchedVer = Number(url.searchParams.get("sched_ver") || 0) || 0;
      const wantData = url.searchParams.get("include_data") !== "0";
      const meta = await readSyncMeta(db);
      const dataChanged = wantData && (meta.dataVer === 0 || reqDataVer !== meta.dataVer);
      const schedChanged = meta.schedVer === 0 || reqSchedVer !== meta.schedVer;

      const payload = {
        data_ver: meta.dataVer,
        sched_ver: meta.schedVer,
        data_changed: dataChanged,
        sched_changed: schedChanged,
      };
      if (dataChanged || schedChanged) {
        const [candList, sr] = await Promise.all([
          dataChanged ? loadVpsSyncCandidates(db) : Promise.resolve(null),
          schedChanged ? loadVpsSchedulesAndReminders(db) : Promise.resolve(null),
        ]);
        if (dataChanged) payload.candidates = candList;
        if (schedChanged) {
          payload.schedules = sr.schedules;
          payload.reminders = sr.reminders;
          payload.groups = sr.groups;
          payload.stores = sr.stores;
        }
      }
      return jsonResponse(payload);
    }

    // 1. Lấy danh sách siêu thị + ngày cập nhật mới nhất (dùng covering index + hỗ trợ ?ver= để bỏ qua khi chưa đổi)
    if (method === "GET" && path === "/api/vps/sync-candidates") {
      const rawVer = url.searchParams.get("ver");
      const meta = await readSyncMeta(db);
      if (rawVer !== null && meta.dataVer > 0 && Number(rawVer) === meta.dataVer) {
        return jsonResponse({ unchanged: true, ver: meta.dataVer });
      }
      const candidates = await loadVpsSyncCandidates(db);
      return jsonResponse({ candidates, ver: meta.dataVer });
    }

    // 2. Lấy toàn bộ dữ liệu 1 tháng của siêu thị để dựng ảnh báo cáo
    if (method === "GET" && path === "/api/vps/store-dataset") {
      const userId = String(url.searchParams.get("uid") || "").trim();
      const sieuThiId = String(url.searchParams.get("sid") || "").trim();
      const includeMonthly = url.searchParams.get("include_monthly") !== "0";
      if (!/^[0-9a-f-]{36}$/i.test(userId) || !/^[0-9a-f-]{36}$/i.test(sieuThiId)) {
        return jsonResponse({ loi: "uid hoặc sid không hợp lệ." }, 400);
      }
      const [storeRow, daysRes] = await Promise.all([
        db
          .prepare("SELECT id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_cap_nhat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
          .bind(sieuThiId, userId)
          .first(),
        db
          .prepare("SELECT ngay, du_lieu, ngay_cap_nhat FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? ORDER BY ngay DESC LIMIT 31")
          .bind(userId, sieuThiId)
          .all(),
      ]);
      const store = storeRow
        ? { ...storeRow, cai_dat: safeJsonParse(storeRow.cai_dat, {}) }
        : null;
      if (store && store.cai_dat && !String(store.cai_dat.geminiApiKey || "").trim()) {
        const inheritedKeys = await loadUserGeminiKeys(env, userId);
        if (inheritedKeys[0]) store.cai_dat.geminiApiKey = inheritedKeys[0];
        if (inheritedKeys[1] && !store.cai_dat.geminiApiKey2) store.cai_dat.geminiApiKey2 = inheritedKeys[1];
        if (inheritedKeys[2] && !store.cai_dat.geminiApiKey3) store.cai_dat.geminiApiKey3 = inheritedKeys[2];
      }
      const dayRowsRaw = daysRes?.results || [];
      const days = dayRowsRaw.map(r => ({
        ngay: r.ngay,
        du_lieu: safeJsonParse(r.du_lieu, {}),
        ngay_cap_nhat: r.ngay_cap_nhat,
      }));

      // Lấy ngày chốt mới nhất của 6 tháng gần nhất bằng index lookup (nguoi_dung_id, sieu_thi_id, ngay DESC)
      // Tái sử dụng trực tiếp các tháng đã nằm trọn trong daysRes (0 extra D1 reads),
      // các tháng cũ hơn chỉ tốn tối đa 1 row read/tháng thay vì GROUP BY SUBSTR(ngay,1,7) quét toàn bảng (~1.548 rows).
      const monthlyRows = [];
      if (includeMonthly && dayRowsRaw.length > 0) {
        const latestNgay = String(dayRowsRaw[0]?.ngay || "");
        const oldestNgay = String(dayRowsRaw[dayRowsRaw.length - 1]?.ngay || "");
        const ranges = getRecentMonthRangesOA(latestNgay, 6);
        const bestInDays = new Map();
        for (const r of dayRowsRaw) {
          const mk = String(r.ngay || "").slice(0, 7);
          if (mk && !bestInDays.has(mk)) bestInDays.set(mk, r);
        }
        const needQueries = [];
        for (const range of ranges) {
          const fullyCovered = range.maThang === latestNgay.slice(0, 7) || (oldestNgay && oldestNgay < range.start);
          if (fullyCovered) {
            const hit = bestInDays.get(range.maThang);
            if (hit) monthlyRows.push(hit);
          } else {
            needQueries.push(range);
          }
        }
        if (needQueries.length > 0) {
          const stmts = needQueries.map((range) =>
            db
              .prepare(
                "SELECT ngay, du_lieu FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay >= ? AND ngay < ? ORDER BY ngay DESC LIMIT 1"
              )
              .bind(userId, sieuThiId, range.start, range.end)
          );
          const batchRes = await db.batch(stmts).catch(() => []);
          for (const res of batchRes || []) {
            const row = res?.results?.[0];
            if (row) monthlyRows.push(row);
          }
          monthlyRows.sort((a, b) => String(a.ngay || "").localeCompare(String(b.ngay || "")));
        }
      }

      const monthlyStaffDTQD = monthlyRows.map(r => {
        const ngayStr = String(r.ngay || "");
        const maThang = ngayStr.slice(0, 7);
        const parts = maThang.split("-");
        const nhanThang = parts.length === 2 ? `${parts[1]}/${parts[0]}` : maThang;
        const dl = safeJsonParse(r.du_lieu, {});
        const dsNV = Array.isArray(dl?.doanhThuNhanVien) ? dl.doanhThuNhanVien : [];
        const mapNV = {};
        for (const nv of dsNV) {
          const ma = normalizeMaNVOA(nv?.maNV);
          const val = Number(nv?.doanhThuQD || 0);
          if (ma && val > 0.0001) mapNV[ma] = val;
        }
        return { maThang, nhanThang, nhanVien: mapNV };
      }).filter(m => m.maThang && Object.keys(m.nhanVien).length > 0);
      return jsonResponse({ store, days, monthlyStaffDTQD });
    }

    // 3. Lấy lịch gửi đang hoạt động + cấu hình nhắc @tag trong 1 call (hỗ trợ ?ver= để bỏ qua khi chưa đổi)
    if (method === "GET" && path === "/api/vps/schedules-and-reminders") {
      const rawVer = url.searchParams.get("ver");
      const meta = await readSyncMeta(db);
      if (rawVer !== null && meta.schedVer > 0 && Number(rawVer) === meta.schedVer) {
        return jsonResponse({ unchanged: true, ver: meta.schedVer });
      }
      const { schedules, reminders, groups, stores } = await loadVpsSchedulesAndReminders(db);
      return jsonResponse({ schedules, reminders, groups, stores, ver: meta.schedVer });
    }

    // 4. Kiểm tra lịch còn hoạt động ngay trước khi gửi (kèm kiểm tra quyền cho_dung_bot)
    if (method === "GET" && path === "/api/vps/schedule-active") {
      const id = String(url.searchParams.get("id") || "").trim();
      if (!id) return jsonResponse({ active: false });
      const row = await db
        .prepare(
          `SELECT l.id
           FROM dmx_line_lich_gui l
           INNER JOIN dmx_line_nhom n
             ON n.line_group_id = l.line_group_id AND n.nguoi_dung_id = l.nguoi_dung_id
           INNER JOIN dmx_users u
             ON u.id = l.nguoi_dung_id
           WHERE l.id = ?
             AND l.dang_hoat_dong = 1
             AND n.dang_hoat_dong = 1
             AND u.is_active = 1
             AND (u.cho_dung_bot = 1 OR u.username = ?)
           LIMIT 1`
        )
        .bind(id, DMX_ROOT_ADMIN)
        .first();
      return jsonResponse({ active: Boolean(row?.id) });
    }

    // 5. Đánh dấu lịch đã gửi
    if (method === "POST" && path === "/api/vps/schedule-mark") {
      const body = await request.json().catch(() => ({}));
      const id = String(body?.id || "").trim();
      if (!id) return jsonResponse({ loi: "Thiếu id lịch." }, 400);
      const isoNow = String(body?.lan_gui_cuoi || new Date().toISOString());
      await db.batch([
        db.prepare("UPDATE dmx_line_lich_gui SET lan_gui_cuoi = ? WHERE id = ?").bind(isoNow, id),
        prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
      ]);
      return jsonResponse({ ok: true });
    }

    // 6. Gắn nhóm Bot VPS bằng mã OTP 6 số
    if (method === "POST" && path === "/api/vps/group-bind") {
      await ensureLineBindPairColumns(db);
      const body = await request.json().catch(() => ({}));
      const maHash = String(body?.ma_hash || "").trim();
      const lineGroupId = String(body?.line_group_id || "").trim();
      const tenNhom = String(body?.ten_nhom || "Nhóm LINE").slice(0, 120);
      if (!maHash || !lineGroupId) {
        return jsonResponse({ loi: "Thiếu mã gắn nhóm hoặc mã nhóm LINE." }, 400);
      }
      const isoNow = new Date().toISOString();
      const maGan = await db
        .prepare("SELECT nguoi_dung_id, COALESCE(da_gan_oa, 0) AS da_gan_oa, COALESCE(da_gan_vps, 0) AS da_gan_vps FROM dmx_line_ma_gan_nhom WHERE ma_hash = ? AND het_han > ? LIMIT 1")
        .bind(maHash, isoNow)
        .first();
      if (!maGan?.nguoi_dung_id) {
        return jsonResponse({ loi: "Mã gắn nhóm không đúng hoặc đã hết hạn." }, 400);
      }
      const botAllowed = await checkUserBotPermission(db, maGan.nguoi_dung_id);
      if (!botAllowed) {
        return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
      }
      const oaAlreadyBound = Number(maGan.da_gan_oa) === 1;
      const otpStmt = oaAlreadyBound
        ? db.prepare("DELETE FROM dmx_line_ma_gan_nhom WHERE ma_hash = ?").bind(maHash)
        : db.prepare("UPDATE dmx_line_ma_gan_nhom SET da_gan_vps = 1 WHERE ma_hash = ?").bind(maHash);

      await db.batch([
        db
          .prepare(
            `INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, pair_hash, ngay_tao, ngay_cap_nhat)
             VALUES (?, ?, ?, 1, ?, ?, ?)
             ON CONFLICT(line_group_id, nguoi_dung_id) DO UPDATE SET
               ten_nhom = excluded.ten_nhom,
               dang_hoat_dong = 1,
               pair_hash = excluded.pair_hash,
               ngay_cap_nhat = excluded.ngay_cap_nhat`
          )
          .bind(lineGroupId, maGan.nguoi_dung_id, tenNhom, maHash, isoNow, isoNow),
        otpStmt,
        prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
      ]);
      return jsonResponse({
        ok: true,
        nguoi_dung_id: String(maGan.nguoi_dung_id),
        oa_bound: oaAlreadyBound,
      });
    }

    // 6a-bis. Tự động gắn Bot VPS cho nhóm CŨ đã gắn Bot OA trước đó (không cần gắn lại, không làm xáo trộn)
    if (method === "POST" && path === "/api/vps/auto-pair-group") {
      await ensureLineBindPairColumns(db);
      const body = await request.json().catch(() => ({}));
      const lineGroupId = String(body?.line_group_id || "").trim();
      const tenNhom = String(body?.ten_nhom || "").trim().slice(0, 120);
      if (!lineGroupId || !isVpsLineGroupId(lineGroupId) || !tenNhom) {
        return jsonResponse({ ok: true, paired: false });
      }
      const existing = await db
        .prepare("SELECT nguoi_dung_id FROM dmx_line_nhom WHERE line_group_id = ? AND dang_hoat_dong = 1 LIMIT 1")
        .bind(lineGroupId)
        .first();
      if (existing?.nguoi_dung_id) {
        return jsonResponse({ ok: true, paired: false, already: true, nguoi_dung_id: String(existing.nguoi_dung_id) });
      }

      const normName = normalizePairGroupName(tenNhom);
      if (!normName) return jsonResponse({ ok: true, paired: false });

      const { results: allActive } = await db
        .prepare(
          `SELECT n.line_group_id, n.nguoi_dung_id, n.ten_nhom, COALESCE(n.pair_hash, '') AS pair_hash
           FROM dmx_line_nhom n
           INNER JOIN dmx_users u ON u.id = n.nguoi_dung_id
           WHERE n.dang_hoat_dong = 1
             AND u.is_active = 1
             AND (u.cho_dung_bot = 1 OR u.username = ?)`
        )
        .bind(DMX_ROOT_ADMIN)
        .all();

      const rows = Array.isArray(allActive) ? allActive : [];
      const existingVpsPairs = new Set();
      const existingVpsByOwnerName = new Set();
      for (const r of rows) {
        if (isVpsLineGroupId(r.line_group_id)) {
          if (r.pair_hash) existingVpsPairs.add(`${r.nguoi_dung_id}|${r.pair_hash}`);
          const nk = normalizePairGroupName(r.ten_nhom || "");
          if (nk) existingVpsByOwnerName.add(`${r.nguoi_dung_id}|${nk}`);
        }
      }

      const oaCandidates = rows.filter(r => {
        if (isVpsLineGroupId(r.line_group_id)) return false;
        if (normalizePairGroupName(r.ten_nhom || "") !== normName) return false;
        if (r.pair_hash && existingVpsPairs.has(`${r.nguoi_dung_id}|${r.pair_hash}`)) return false;
        if (existingVpsByOwnerName.has(`${r.nguoi_dung_id}|${normName}`)) return false;
        return true;
      });
      const distinctOwners = Array.from(new Set(oaCandidates.map(c => String(c.nguoi_dung_id))));
      if (distinctOwners.length !== 1) {
        return jsonResponse({ ok: true, paired: false });
      }

      const chosen = oaCandidates[0];
      const isoNow = new Date().toISOString();
      const pairHash = String(chosen.pair_hash || "").trim() || `auto:${lineGroupId}`;
      await db.batch([
        db
          .prepare(
            `INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, pair_hash, ngay_tao, ngay_cap_nhat)
             VALUES (?, ?, ?, 1, ?, ?, ?)
             ON CONFLICT(line_group_id, nguoi_dung_id) DO UPDATE SET
               ten_nhom = excluded.ten_nhom,
               dang_hoat_dong = 1,
               pair_hash = excluded.pair_hash,
               ngay_cap_nhat = excluded.ngay_cap_nhat`
          )
          .bind(lineGroupId, String(chosen.nguoi_dung_id), tenNhom, pairHash, isoNow, isoNow),
        db
          .prepare("UPDATE dmx_line_nhom SET pair_hash = ? WHERE line_group_id = ? AND nguoi_dung_id = ? AND COALESCE(pair_hash, '') = ''")
          .bind(pairHash, String(chosen.line_group_id), String(chosen.nguoi_dung_id)),
        prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
      ]);
      return jsonResponse({ ok: true, paired: true, nguoi_dung_id: String(chosen.nguoi_dung_id) });
    }

    // 6b. Bot VPS nhờ Bot OA gửi riêng danh sách ID + MSNV cho Admin (sau lệnh /layid trong nhóm)
    if (method === "POST" && path === "/api/vps/push-staff-ids") {
      const body = await request.json().catch(() => ({}));
      const nguoiDungId = String(body?.nguoi_dung_id || "").trim();
      const text = String(body?.text || "").trim().slice(0, 4800);
      if (!nguoiDungId || !text) {
        return jsonResponse({ loi: "Thiếu nguoi_dung_id hoặc nội dung danh sách." }, 400);
      }
      if (!env.LINE_CHANNEL_ACCESS_TOKEN) {
        return jsonResponse({ pushed: false, reason: "missing_oa_token" });
      }
      const adminLink = await db
        .prepare("SELECT line_user_id FROM dmx_line_lien_ket WHERE nguoi_dung_id = ? ORDER BY ngay_cap_nhat DESC LIMIT 1")
        .bind(nguoiDungId)
        .first();
      if (!adminLink?.line_user_id) {
        return jsonResponse({ pushed: false, reason: "admin_not_linked_oa" });
      }
      const pushed = await pushReport(env.LINE_CHANNEL_ACCESS_TOKEN, String(adminLink.line_user_id), { text });
      return jsonResponse({ pushed, reason: pushed ? "ok" : "line_push_failed" });
    }

    // 7. Kiểm tra / đánh dấu phiên bản ảnh đã gửi trong ngày
    if (method === "GET" && path === "/api/vps/sent-image") {
      const gid = String(url.searchParams.get("gid") || "").trim();
      const uid = String(url.searchParams.get("uid") || "").trim();
      const sid = String(url.searchParams.get("sid") || "").trim();
      const loai = String(url.searchParams.get("loai") || "").trim();
      const row = await db
        .prepare("SELECT phien_ban_anh, ngay_gui FROM dmx_line_anh_da_gui WHERE line_group_id = ? AND nguoi_dung_id = ? AND sieu_thi_id = ? AND loai = ? LIMIT 1")
        .bind(gid, uid, sid, loai)
        .first();
      return jsonResponse({ record: row || null });
    }

    if (method === "POST" && path === "/api/vps/sent-image") {
      const body = await request.json().catch(() => ({}));
      const gid = String(body?.line_group_id || "").trim();
      const uid = String(body?.nguoi_dung_id || "").trim();
      const sid = String(body?.sieu_thi_id || "").trim();
      const loai = String(body?.loai || "").trim();
      const phienBan = String(body?.phien_ban_anh || "").trim();
      const ngayGui = String(body?.ngay_gui || new Date().toISOString());
      if (!gid || !uid || !sid || !loai) {
        return jsonResponse({ loi: "Thiếu thông tin đánh dấu ảnh đã gửi." }, 400);
      }
      await db
        .prepare(
          `INSERT INTO dmx_line_anh_da_gui (line_group_id, nguoi_dung_id, sieu_thi_id, loai, phien_ban_anh, ngay_gui)
           VALUES (?, ?, ?, ?, ?, ?)
           ON CONFLICT(line_group_id, nguoi_dung_id, sieu_thi_id, loai) DO UPDATE SET
             phien_ban_anh = excluded.phien_ban_anh,
             ngay_gui = excluded.ngay_gui`
        )
        .bind(gid, uid, sid, loai, phienBan, ngayGui)
        .run();
      return jsonResponse({ ok: true });
    }

    // 8. Hàng đợi quét ảnh Gemini trên VPS (cách ly tuyệt đối theo nguoi_dung_id + tự xóa ảnh tạm & key sau khi xong)
    if (method === "POST" && path === "/api/vps/scan-jobs/claim") {
      await ensureScanJobsTable(db);
      const nowIso = new Date().toISOString();
      const staleIso = new Date(Date.now() - 3 * 60 * 1000).toISOString();
      await db
        .prepare("UPDATE dmx_scan_jobs SET status = 'pending', ngay_cap_nhat = ? WHERE status = 'processing' AND ngay_cap_nhat < ?")
        .bind(nowIso, staleIso)
        .run();

      const row = await db
        .prepare("SELECT * FROM dmx_scan_jobs WHERE status = 'pending' ORDER BY ngay_tao ASC LIMIT 1")
        .first();
      if (!row?.id) {
        return jsonResponse({ job: null });
      }
      await db
        .prepare("UPDATE dmx_scan_jobs SET status = 'processing', ngay_cap_nhat = ? WHERE id = ?")
        .bind(nowIso, String(row.id))
        .run();

      let imageKeys = [];
      let apiKeys = [];
      try { imageKeys = JSON.parse(String(row.image_keys_json || "[]")); } catch {}
      try { apiKeys = JSON.parse(String(row.api_keys_json || "[]")); } catch {}
      return jsonResponse({
        job: {
          id: String(row.id),
          nguoi_dung_id: String(row.nguoi_dung_id),
          sieu_thi_id: String(row.sieu_thi_id),
          ngay: String(row.ngay),
          che_do: String(row.che_do || "luy_ke"),
          so_anh: Number(row.so_anh || imageKeys.length || 0),
          image_keys: Array.isArray(imageKeys) ? imageKeys : [],
          api_keys: Array.isArray(apiKeys) ? apiKeys : [],
          preferred_model: String(row.preferred_model || "auto"),
        },
      });
    }

    if (method === "GET" && path === "/api/vps/scan-jobs/image") {
      const key = String(url.searchParams.get("key") || "").trim();
      if (!key.startsWith("scan-tmp/") || !env.R2_IMAGES) {
        return jsonResponse({ loi: "Khóa ảnh tạm không hợp lệ." }, 400);
      }
      const obj = await env.R2_IMAGES.get(key);
      if (!obj) {
        return jsonResponse({ loi: "Không tìm thấy ảnh tạm trên R2." }, 404);
      }
      return new Response(obj.body, {
        status: 200,
        headers: { "Content-Type": obj.httpMetadata?.contentType || "image/jpeg" },
      });
    }

function normScanKeyWorker(raw) {
  return String(raw || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "D")
    .toUpperCase()
    .replace(/[^A-Z0-9]+/g, " ")
    .trim();
}

function compactScanKeyWorker(raw) {
  return normScanKeyWorker(raw)
    .replace(/^T\d{1,2}\s+/, "")
    .replace(/\s+/g, "");
}

function normMaNvWorker(raw) {
  return String(raw || "").trim().toUpperCase().replace(/[^A-Z0-9]/g, "");
}

function parseScanNumWorker(v) {
  if (typeof v === "number") return Number.isFinite(v) ? v : 0;
  if (typeof v !== "string") return 0;
  let s = v.replace(/[%\s+]/g, "").replace(/[−–—﹣－]/g, "-").trim();
  if (!s || s === "-") return 0;
  if (s.includes(",") && s.includes(".")) {
    s = s.lastIndexOf(",") > s.lastIndexOf(".")
      ? s.replace(/\./g, "").replace(",", ".")
      : s.replace(/,/g, "");
  } else if (s.includes(",")) {
    s = /^-?\d{1,3}(,\d{3})+$/.test(s) ? s.replace(/,/g, "") : s.replace(",", ".");
  }
  const n = Number(s);
  return Number.isFinite(n) ? n : 0;
}

function cleanSubjectNameWorker(raw) {
  return String(raw || "")
    .replace(/\r?\n/g, " ")
    .replace(/^[★⭐+\-•\s]+/, "")
    .replace(/\s*\((?:DT|SL)\)\s*$/i, "")
    .replace(/\s+/g, " ")
    .trim();
}

function mergeVpsScanBucketIntoDay(targetDuLieu, bucket, isRT, storeCaiDat = null) {
  if (!bucket || typeof bucket !== "object") return false;
  let changed = false;
  const numVal = parseScanNumWorker;

  if (bucket.capNhatLuc) targetDuLieu.capNhatLuc = String(bucket.capNhatLuc);
  if (bucket.thongTinDonVi && !targetDuLieu.thongTinDonVi) targetDuLieu.thongTinDonVi = String(bucket.thongTinDonVi);

  // 1. Doanh thu (kiểm tra đủ toàn bộ 18 trường số + coTangGiam, dùng parseScanNumWorker chống mất số có dấu phẩy/%)
  const dt = bucket.doanhThu;
  if (dt && typeof dt === "object" && Object.keys(dt).length > 0) {
    const numericFields = [
      "doanhThuThuc", "targetThuc", "duKienThuc", "phanTramHTThuc",
      "doanhThuQuyDoi", "targetQuyDoi", "duKienQuyDoi", "phanTramHTQuyDoi",
      "phanTramTraGop", "doanhThuTraGop", "luotKhach", "soBill", "phanTramPVTC",
      "tangGiamCungKy", "tb3Thang", "soNgayDaQua", "tongSoNgay", "phanTramTienDoThang",
    ];
    const hasRev =
      Boolean(dt.coTangGiam) ||
      numericFields.some((f) => Math.abs(numVal(dt[f])) > 0.0001);
    if (hasRev) {
      const key = isRT ? "doanhThuRealtime" : "doanhThu";
      const prev = targetDuLieu[key] && typeof targetDuLieu[key] === "object" ? targetDuLieu[key] : {};
      const next = { ...prev };
      for (const f of numericFields) {
        const v = numVal(dt[f]);
        if (Math.abs(v) > 0.0001) {
          next[f] = (f === "soNgayDaQua" || f === "tongSoNgay") ? Math.round(v) : v;
        }
      }
      if (dt.coTangGiam || Math.abs(numVal(dt.tangGiamCungKy)) > 0.0001) {
        next.coTangGiam = true;
      }
      targetDuLieu[key] = next;
      changed = true;
    }
  }

  // 2. Bảng thi đua siêu thị (khớp 100% logic App iOS: sửa dấu âm, tự tính % HT & Dự kiến thiếu, giữ UUID hợp lệ cho Swift Codable)
  if (Array.isArray(bucket.nganhHang) && bucket.nganhHang.length > 0) {
    const key = isRT ? "danhSachThiDuaRealtime" : "danhSachThiDua";
    const prevList = Array.isArray(targetDuLieu[key]) ? targetDuLieu[key] : [];
    const byKey = new Map();
    const order = [];
    for (const p of prevList) {
      const k = compactScanKeyWorker(p?.tenNganhHangGoc || p?.tenNganhHang);
      if (!k) continue;
      if (!byKey.has(k)) order.push(k);
      byKey.set(k, { ...p });
    }
    bucket.nganhHang.forEach((x) => {
      const ten = cleanSubjectNameWorker(x?.ten || x?.tenNganhHang);
      const k = compactScanKeyWorker(ten);
      if (!ten || !k) return;
      const prev = byKey.get(k) || {};
      if (!byKey.has(k)) order.push(k);
      const upTen = ten.toUpperCase();
      const isCardSL = upTen.includes("VPBANK") && upTen.includes("EVO");
      const loaiChiTieu = (String(x.loai || prev.loaiChiTieu || "").toUpperCase().includes("SL") || isCardSL) ? "SL" : "DT";
      let th = numVal(x.thucHien);
      const rawTg = numVal(x.target);
      const tg = rawTg > 0 ? rawTg : numVal(prev.target);
      let ht = numVal(x.phanTramHT);
      if (ht < -0.05 && th > 0) th = -Math.abs(th);
      else if (th < -0.0001 && ht > 0) ht = -Math.abs(ht);
      if (Math.abs(ht) <= 0.0001 && tg > 0 && Math.abs(th) > 0.0001) {
        ht = Math.round((th / tg) * 1000) / 10;
      }
      const rawDb = numVal(x.phanTramDuKien);
      let dk = numVal(x.duKien);
      let phanTramDuBaoGoc;
      if (isRT || Math.abs(rawDb) <= 0.0001) {
        phanTramDuBaoGoc = Math.abs(ht) > 0.0001 ? ht : numVal(prev.phanTramDuBaoGoc);
        if (isRT) dk = 0;
      } else {
        phanTramDuBaoGoc = rawDb;
        if (dk <= 0 && tg > 0) {
          const uoc = tg * (rawDb / 100);
          dk = loaiChiTieu === "SL" ? Math.round(uoc) : Math.round(uoc * 100) / 100;
        }
      }
      const keepPrevTh = Math.abs(th) <= 0.0001 && rawTg <= 0 && Math.abs(numVal(prev.thucHien)) > 0.0001;
      const finalTh = keepPrevTh ? numVal(prev.thucHien) : th;
      const finalHt = keepPrevTh ? numVal(prev.phanTramHTGoc) : ht;
      const validUuid = typeof prev.id === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(prev.id)
        ? prev.id
        : crypto.randomUUID();
      byKey.set(k, {
        ...prev,
        id: validUuid,
        tenNganhHangGoc: ten.length >= String(prev.tenNganhHangGoc || "").length ? ten : prev.tenNganhHangGoc,
        tenNganhHang: ten.length >= String(prev.tenNganhHang || "").length ? ten : prev.tenNganhHang,
        loaiChiTieu,
        thucHien: finalTh,
        target: tg,
        targetGoc: rawTg > 0 ? rawTg : (numVal(prev.targetGoc) || tg),
        phanTramHTGoc: finalHt,
        duKienGoc: dk > 0 ? dk : (isRT ? 0 : numVal(prev.duKienGoc)),
        phanTramDuBaoGoc,
      });
    });
    targetDuLieu[key] = order.map((k) => byKey.get(k));
    changed = true;
  }

  // Chuẩn bị danh sách nhân viên quản lý chính thức (nếu siêu thị có khai báo)
  const roster = Array.isArray(storeCaiDat?.danhSachNhanVien) ? storeCaiDat.danhSachNhanVien : [];
  const rosterByMa = new Map();
  const rosterByName = new Map();
  for (const nv of roster) {
    const mk = normMaNvWorker(nv?.maNV);
    if (!mk) continue;
    const item = { maNV: String(nv.maNV || mk).trim(), hoTen: String(nv.hoTen || mk).trim(), maKey: mk };
    rosterByMa.set(mk, item);
    const nk = normScanKeyWorker(item.hoTen);
    if (nk) rosterByName.set(nk, item);
  }
  const hasRoster = rosterByMa.size > 0;
  const resolveRosterStaff = (rawMa, rawName) => {
    const mk = normMaNvWorker(rawMa);
    if (!hasRoster) return mk ? { maNV: mk, hoTen: String(rawName || mk).trim(), maKey: mk } : null;
    if (mk && rosterByMa.has(mk)) return rosterByMa.get(mk);
    const nk = normScanKeyWorker(rawName);
    if (nk && rosterByName.has(nk)) return rosterByName.get(nk);
    return null;
  };

  // 3. Doanh thu & Giờ công nhân viên
  const nvArr = Array.isArray(bucket.nhanVien) ? bucket.nhanVien.filter((x) => normMaNvWorker(x?.maNV) || String(x?.hoTen || "").trim()) : [];
  const gioArr = Array.isArray(bucket.gioCongNhanVien) ? bucket.gioCongNhanVien.filter((x) => normMaNvWorker(x?.maNV) || String(x?.hoTen || "").trim()) : [];
  if (nvArr.length > 0 || gioArr.length > 0) {
    const key = isRT ? "doanhThuNhanVienRealtime" : "doanhThuNhanVien";
    const prevList = Array.isArray(targetDuLieu[key]) ? targetDuLieu[key] : [];
    const byMa = new Map();
    for (const p of prevList) {
      const k = normMaNvWorker(p?.maNV);
      if (k && (!hasRoster || rosterByMa.has(k))) byMa.set(k, { ...p });
    }
    const batchBest = new Map();
    for (const r of nvArr) {
      const st = resolveRosterStaff(r.maNV, r.hoTen);
      if (!st) continue;
      const k = st.maKey;
      const dtQd = numVal(r.doanhThuQD);
      const sl = numVal(r.soLuong);
      const tt = numVal(r.phanTramTiTrong ?? r.phanTramQuyDoi);
      const score = Math.abs(dtQd) * 1000 + Math.abs(sl) * 10 + Math.abs(tt);
      if (batchBest.has(k) && score < batchBest.get(k)) continue;
      batchBest.set(k, score);
      const prev = byMa.get(k) || {};
      byMa.set(k, {
        ...prev,
        maNV: st.maNV,
        hoTen: st.hoTen,
        soLuong: sl,
        doanhThuQD: dtQd,
        dtQDKhoanVay: numVal(r.dtKhoanVay ?? r.dtQDKhoanVay) || numVal(prev.dtQDKhoanVay),
        phanTramQuyDoi: tt || numVal(prev.phanTramQuyDoi),
        gioCong: numVal(r.gioCongTaiST ?? r.gioCong) || numVal(prev.gioCong),
        gioCongHoTro: numVal(r.gioCongHoTro) || numVal(prev.gioCongHoTro),
      });
    }
    for (const g of gioArr) {
      const st = resolveRosterStaff(g.maNV, g.hoTen);
      if (!st) continue;
      const k = st.maKey;
      const prev = byMa.get(k) || { maNV: st.maNV, hoTen: st.hoTen, doanhThuQD: 0, soLuong: 0 };
      if (numVal(g.gioCongTaiST) > 0) prev.gioCong = numVal(g.gioCongTaiST);
      if (numVal(g.gioCongHoTro) > 0) prev.gioCongHoTro = numVal(g.gioCongHoTro);
      byMa.set(k, prev);
    }
    targetDuLieu[key] = Array.from(byMa.values());
    changed = true;
  }

  // 4. Thi đua nhân viên theo ngành hàng (đúng chuẩn [String: [String: Double]] của Swift DuLieuNgayDMX)
  if (Array.isArray(bucket.thiDuaNhanVien) && bucket.thiDuaNhanVien.length > 0) {
    const key = isRT ? "thiDuaNhanVienRealtime" : "thiDuaNhanVien";
    const tdListKey = isRT ? "danhSachThiDuaRealtime" : "danhSachThiDua";
    const tdList = Array.isArray(targetDuLieu[tdListKey]) ? targetDuLieu[tdListKey] : [];
    const canonicalSubjectByCompact = new Map();
    for (const mon of tdList) {
      const ten = String(mon?.tenNganhHang || mon?.tenNganhHangGoc || "").trim();
      const ck = compactScanKeyWorker(ten);
      if (ck && ten) canonicalSubjectByCompact.set(ck, normScanKeyWorker(ten));
    }

    const matOut = targetDuLieu[key] && typeof targetDuLieu[key] === "object" ? { ...targetDuLieu[key] } : {};
    for (const block of bucket.thiDuaNhanVien) {
      const rawTen = String(block?.tenNganhHang || "").trim();
      const ck = compactScanKeyWorker(rawTen);
      const kMon = canonicalSubjectByCompact.get(ck) || normScanKeyWorker(rawTen);
      if (!kMon || !Array.isArray(block?.danhSach) || !block.danhSach.length) continue;
      const monMap = matOut[kMon] && typeof matOut[kMon] === "object" ? { ...matOut[kMon] } : {};
      for (const item of block.danhSach) {
        const st = resolveRosterStaff(item?.maNV, item?.hoTen);
        const ma = st ? st.maNV : normMaNvWorker(item?.maNV);
        if (!ma) continue;
        monMap[ma] = numVal(item.thucHien);
      }
      matOut[kMon] = monMap;
    }
    targetDuLieu[key] = matOut;
    changed = true;
  }

  // 5. Sức khỏe cá nhân 27 chỉ số (đúng tên trường Swift DuLieuSucKhoeBoSungNV để không lỗi Codable)
  if (!isRT && Array.isArray(bucket.sucKhoeNhanVien) && bucket.sucKhoeNhanVien.length > 0) {
    const prevSK = targetDuLieu.sucKhoeBoSungNhanVien && typeof targetDuLieu.sucKhoeBoSungNhanVien === "object"
      ? { ...targetDuLieu.sucKhoeBoSungNhanVien }
      : {};
    for (const sk of bucket.sucKhoeNhanVien) {
      const st = resolveRosterStaff(sk?.maNV, sk?.hoTen);
      const ma = st ? st.maNV : normMaNvWorker(sk?.maNV);
      if (!ma) continue;
      const cur = prevSK[ma] && typeof prevSK[ma] === "object" ? { ...prevSK[ma] } : {};
      const setIfPos = (destKey, srcVal) => {
        const v = numVal(srcVal);
        if (Math.abs(v) > 0.0001) cur[destKey] = v;
      };
      setIfPos("doanhThuQDSucKhoe", sk.doanhThuQD);
      setIfPos("tbDoanhThuQDSieuThi", sk.tbDoanhThuQD);
      setIfPos("mucTieuTargetQD", sk.mucTieuTargetQD);
      setIfPos("phanTramTarget", sk.phanTramTarget);
      setIfPos("tbPhanTramTarget", sk.tbPhanTramTarget);
      setIfPos("soLuotBillBanHang", sk.soLuotBill);
      setIfPos("tbSoLuotBillBanHang", sk.tbSoLuotBill);
      setIfPos("phanTramQuyDoi", sk.phanTramQuyDoi);
      setIfPos("tbPhanTramQuyDoi", sk.tbPhanTramQuyDoi);
      setIfPos("phanTramTraCham", sk.phanTramTraCham);
      setIfPos("tbPhanTramTraCham", sk.tbPhanTramTraCham);
      setIfPos("phanTramBanKem", sk.phanTramBanKem);
      setIfPos("tbPhanTramBanKem", sk.tbPhanTramBanKem);
      setIfPos("diemThuongERP", sk.diemThuongERP);
      setIfPos("tbDiemThuongERP", sk.tbDiemThuongERP);
      setIfPos("diemThuongTrenGioCong", sk.diemThuongGioCong);
      setIfPos("tbDiemThuongTrenGioCong", sk.tbDiemThuongGioCong);
      setIfPos("dtqdTrenGioCong", sk.dtqdGioCong);
      setIfPos("tbDtqdTrenGioCong", sk.tbDtqdGioCong);
      if (Array.isArray(sk.thiDua) && sk.thiDua.length > 0) {
        const ptMap = cur.phanTramThiDuaCaNhan && typeof cur.phanTramThiDuaCaNhan === "object" ? { ...cur.phanTramThiDuaCaNhan } : {};
        for (const td of sk.thiDua) {
          const tn = String(td?.ten || "").trim();
          if (tn) ptMap[tn] = numVal(td.phanTram);
        }
        cur.phanTramThiDuaCaNhan = ptMap;
      }
      // Bắt buộc đủ 5 từ điển non-optional để Swift Codable giải mã an toàn
      if (!cur.hieuQuaKhaiThac || typeof cur.hieuQuaKhaiThac !== "object") cur.hieuQuaKhaiThac = {};
      if (!cur.donGiaCaNhan || typeof cur.donGiaCaNhan !== "object") cur.donGiaCaNhan = {};
      if (!cur.donGiaTrungBinhST || typeof cur.donGiaTrungBinhST !== "object") cur.donGiaTrungBinhST = {};
      if (!cur.tyTrongNganhHang || typeof cur.tyTrongNganhHang !== "object") cur.tyTrongNganhHang = {};
      if (!cur.doanhThuQDTungThang || typeof cur.doanhThuQDTungThang !== "object") cur.doanhThuQDTungThang = {};
      prevSK[ma] = cur;
    }
    targetDuLieu.sucKhoeBoSungNhanVien = prevSK;
    changed = true;
  }

  return changed;
}

function mergeVpsScanResultIntoDay(curDuLieu, parsed, fallbackCheDo = "luy_ke", storeCaiDat = null) {
  const next = curDuLieu && typeof curDuLieu === "object" ? { ...curDuLieu } : {};
  let changed = false;
  if (parsed && typeof parsed === "object") {
    if (parsed.luyKe || parsed.realtime) {
      if (parsed.luyKe && mergeVpsScanBucketIntoDay(next, parsed.luyKe, false, storeCaiDat)) changed = true;
      if (parsed.realtime && mergeVpsScanBucketIntoDay(next, parsed.realtime, true, storeCaiDat)) changed = true;
    } else {
      const isRT = String(fallbackCheDo || "").toLowerCase() === "realtime";
      if (mergeVpsScanBucketIntoDay(next, parsed, isRT, storeCaiDat)) changed = true;
    }
  }
  return { next, changed };
}

    if (method === "POST" && path === "/api/vps/scan-jobs/complete") {
      await ensureScanJobsTable(db);
      const body = await request.json().catch(() => ({}));
      const id = String(body?.id || "").trim();
      if (!id) return jsonResponse({ loi: "Thiếu id job." }, 400);

      const existing = await db
        .prepare("SELECT id, nguoi_dung_id, sieu_thi_id, ngay, che_do, image_keys_json FROM dmx_scan_jobs WHERE id = ? LIMIT 1")
        .bind(id)
        .first();
      if (!existing?.id) return jsonResponse({ loi: "Không tìm thấy job." }, 404);

      let imageKeys = [];
      try { imageKeys = JSON.parse(String(existing.image_keys_json || "[]")); } catch {}
      if (env.R2_IMAGES && Array.isArray(imageKeys)) {
        await Promise.all(
          imageKeys
            .filter((k) => typeof k === "string" && k.startsWith("scan-tmp/"))
            .map((k) => env.R2_IMAGES.delete(k).catch(() => {}))
        );
      }

      const status = body?.status === "error" ? "error" : "done";
      const tomTat = String(body?.tom_tat || "").slice(0, 2000);
      const loi = String(body?.loi || "").slice(0, 1000);
      const ketQuaJson = typeof body?.ket_qua_json === "string"
        ? body.ket_qua_json
        : (body?.ket_qua ? JSON.stringify(body.ket_qua) : "");
      const nowIso = new Date().toISOString();

      const batchStmts = [
        db
          .prepare(
            `UPDATE dmx_scan_jobs
             SET status = ?, tom_tat = ?, ket_qua_json = ?, loi = ?, api_keys_json = '[]', image_keys_json = '[]', da_xem = 0, ngay_cap_nhat = ?
             WHERE id = ?`
          )
          .bind(status, tomTat, ketQuaJson, loi, nowIso, id),
      ];

      // Tự động gộp kết quả quét VPS thẳng vào dmx_du_lieu_ngay (dmx-v2-db) để App iOS, Web 275 và Bot LINE đồng bộ ngay lập tức!
      if (status === "done" && ketQuaJson && existing.nguoi_dung_id && existing.sieu_thi_id && /^\d{4}-\d{2}-\d{2}$/.test(String(existing.ngay || ""))) {
        const parsed = safeJsonParse(ketQuaJson, null);
        if (parsed && typeof parsed === "object") {
          await ensureDayDataVersionColumn(db);
          const [curRow, storeRow] = await Promise.all([
            db
              .prepare("SELECT du_lieu FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ? LIMIT 1")
              .bind(String(existing.nguoi_dung_id), String(existing.sieu_thi_id), String(existing.ngay))
              .first()
              .catch(() => null),
            db
              .prepare("SELECT ten_sieu_thi, cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
              .bind(String(existing.sieu_thi_id), String(existing.nguoi_dung_id))
              .first()
              .catch(() => null),
          ]);
          const curDl = curRow ? (safeJsonParse(curRow.du_lieu, {}) || {}) : {};
          const storeCaiDat = storeRow ? (safeJsonParse(storeRow.cai_dat, {}) || {}) : {};
          const { next, changed } = mergeVpsScanResultIntoDay(curDl, parsed, existing.che_do || "luy_ke", storeCaiDat);
          if (changed) {
            next.khoaNgay = String(existing.ngay);
            if (!next.capNhatLuc) next.capNhatLuc = formatIsoDateVN(nowIso);
            if (!next.thongTinDonVi && storeRow?.ten_sieu_thi) next.thongTinDonVi = String(storeRow.ten_sieu_thi);
            batchStmts.push(
              db
                .prepare(
                  `INSERT INTO dmx_du_lieu_ngay (id, nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat)
                   VALUES (?, ?, ?, ?, ?, ?, ?)
                   ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
                     du_lieu = excluded.du_lieu,
                     ngay_cap_nhat = excluded.ngay_cap_nhat`
                )
                .bind(crypto.randomUUID(), String(existing.nguoi_dung_id), String(existing.sieu_thi_id), String(existing.ngay), JSON.stringify(next), nowIso, nowIso),
              db
                .prepare(
                  `INSERT INTO dmx_du_lieu_ngay_ver (nguoi_dung_id, sieu_thi_id, ngay, data_version, updated_by, ngay_cap_nhat)
                   VALUES (?, ?, ?, 1, 'vps_scan', ?)
                   ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
                     data_version = dmx_du_lieu_ngay_ver.data_version + 1,
                     updated_by = 'vps_scan',
                     ngay_cap_nhat = excluded.ngay_cap_nhat`
                )
                .bind(String(existing.nguoi_dung_id), String(existing.sieu_thi_id), String(existing.ngay), nowIso),
              prepareBumpSyncMetaStmt(db, { data: true, isoNow: nowIso })
            );
          }
        }
      }

      await db.batch(batchStmts);
      // Sau khi VPS quét ảnh và gộp xong số liệu mới -> tự động đẩy 1 job Thư ký AI lên hàng đợi VPS phân tích ngầm
      if (status === "done" && existing.nguoi_dung_id && existing.sieu_thi_id && /^\d{4}-\d{2}-\d{2}$/.test(String(existing.ngay || ""))) {
        try {
          await enqueueAiReportJob(env, {
            loai: "secretary",
            nguoiDungId: String(existing.nguoi_dung_id),
            sieuThiId: String(existing.sieu_thi_id),
            ngay: String(existing.ngay),
            fingerprint: `scan:${id}`,
            force: true,
            notifyPush: true,
          });
        } catch (err) {
          console.error("Auto-enqueue secretary AI job after VPS scan error", err);
        }
      }
      return jsonResponse({ ok: true });
    }

    // 9. Hàng đợi Tổng hợp Báo cáo AI trên VPS (Thư ký Điều hành + Bản tin Sáng 07:30)
    if (method === "POST" && path === "/api/vps/ai-jobs/claim") {
      await ensureAiReportJobsTable(db);
      await processPendingLineBroadcasts(env).catch(() => null);
      const nowIso = new Date().toISOString();
      const staleIso = new Date(Date.now() - 3 * 60 * 1000).toISOString();
      await db
        .prepare("UPDATE dmx_ai_report_jobs SET status = 'pending', ngay_cap_nhat = ? WHERE status = 'processing' AND ngay_cap_nhat < ?")
        .bind(nowIso, staleIso)
        .run();

      const row = await db
        .prepare("SELECT * FROM dmx_ai_report_jobs WHERE status = 'pending' ORDER BY ngay_tao ASC LIMIT 1")
        .first();
      if (!row?.id) {
        return jsonResponse({ job: null });
      }
      await db
        .prepare("UPDATE dmx_ai_report_jobs SET status = 'processing', ngay_cap_nhat = ? WHERE id = ?")
        .bind(nowIso, String(row.id))
        .run();

      const apiKeys = safeJsonParse(row.api_keys_json, []) || [];
      const payload = safeJsonParse(row.payload_json, {}) || {};
      let storeCaiDat = null;
      let dayDuLieu = null;
      let recentDays = [];

      if (String(row.loai) === "secretary" && row.nguoi_dung_id && row.sieu_thi_id) {
        const [stRow, daysRes] = await Promise.all([
          db
            .prepare("SELECT ten_sieu_thi, cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
            .bind(String(row.sieu_thi_id), String(row.nguoi_dung_id))
            .first()
            .catch(() => null),
          db
            .prepare(
              `SELECT ngay, du_lieu FROM dmx_du_lieu_ngay
               WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay LIKE ?
               ORDER BY ngay DESC LIMIT 31`
            )
            .bind(String(row.nguoi_dung_id), String(row.sieu_thi_id), `${String(row.ngay || "").slice(0, 7)}%`)
            .all()
            .catch(() => ({ results: [] })),
        ]);
        storeCaiDat = safeJsonParse(stRow?.cai_dat, {}) || {};
        const rows = Array.isArray(daysRes?.results) ? daysRes.results : [];
        recentDays = rows.map((r) => ({ ngay: String(r.ngay), du_lieu: safeJsonParse(r.du_lieu, {}) || {} }));
        dayDuLieu = recentDays.find((d) => d.ngay === String(row.ngay))?.du_lieu || recentDays[0]?.du_lieu || {};
      }

      return jsonResponse({
        job: {
          id: String(row.id),
          loai: String(row.loai || "secretary"),
          nguoi_dung_id: String(row.nguoi_dung_id || ""),
          sieu_thi_id: String(row.sieu_thi_id || ""),
          ten_sieu_thi: String(row.ten_sieu_thi || ""),
          ngay: String(row.ngay || ""),
          fingerprint: String(row.fingerprint || ""),
          preferred_model: String(row.preferred_model || "auto"),
          api_keys: Array.isArray(apiKeys) ? apiKeys : [],
          payload,
          store_cai_dat: storeCaiDat,
          day_du_lieu: dayDuLieu,
          recent_days: recentDays,
        },
      });
    }

    if (method === "POST" && path === "/api/vps/ai-jobs/complete") {
      await ensureAiReportJobsTable(db);
      const body = await request.json().catch(() => ({}));
      const id = String(body?.id || "").trim();
      if (!id) return jsonResponse({ loi: "Thiếu id job báo cáo AI." }, 400);

      const existing = await db
        .prepare("SELECT * FROM dmx_ai_report_jobs WHERE id = ? LIMIT 1")
        .bind(id)
        .first();
      if (!existing?.id) return jsonResponse({ loi: "Không tìm thấy job báo cáo AI." }, 404);

      const status = body?.status === "error" ? "error" : "done";
      const tieuDe = String(body?.tieu_de || "").trim().slice(0, 220);
      const noiDung = String(body?.noi_dung || "").trim().slice(0, 32000);
      const tomTat = String(body?.tom_tat || "").trim().slice(0, 400);
      const nguon = String(body?.nguon || "VPS AI").trim().slice(0, 120);
      const soTin = Number(body?.so_tin || 0) || 0;
      const loi = String(body?.loi || "").trim().slice(0, 800);
      const nowIso = new Date().toISOString();

      await db
        .prepare(
          `UPDATE dmx_ai_report_jobs
           SET status = ?, tieu_de = ?, noi_dung = ?, tom_tat = ?, nguon = ?, so_tin = ?, loi = ?,
               api_keys_json = '[]', payload_json = '{}', da_xem = 0, ngay_cap_nhat = ?
           WHERE id = ?`
        )
        .bind(status, tieuDe, noiDung, tomTat, nguon, soTin, loi, nowIso, id)
        .run();

      const loai = String(existing.loai || "secretary");
      const ngay = String(existing.ngay || layGioVietNam().ngay);

      if (status === "done" && noiDung && loai === "morning_briefing") {
        await ensureMorningBriefingTable(db);
        await db
          .prepare(
            `INSERT INTO dmx_ban_tin_sang (ngay, tieu_de, noi_dung, tom_tat, nguon, so_tin, tao_luc, ngay_cap_nhat)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(ngay) DO UPDATE SET
               tieu_de = excluded.tieu_de,
               noi_dung = excluded.noi_dung,
               tom_tat = excluded.tom_tat,
               nguon = excluded.nguon,
               so_tin = excluded.so_tin,
               ngay_cap_nhat = excluded.ngay_cap_nhat`
          )
          .bind(
            ngay,
            tieuDe || `☀️ Bản tin Sáng 07:30 — ${formatIsoDateVN(ngay)}`,
            noiDung,
            tomTat || extractMorningBriefingSummary(noiDung, formatIsoDateVN(ngay)),
            nguon,
            soTin,
            nowIso,
            nowIso
          )
          .run();
      }

      // Bắn Web Push cho người CHỈ dùng Web (nếu vừa dùng App iOS vừa dùng Web -> CHỈ thông báo trên App, KHÔNG spam Web Push!)
      const isFromIosApp = String(existing.source_client || "") === "ios_app";
      if (status === "done" && noiDung && Number(existing.notify_push) === 1 && !isFromIosApp) {
        const excludeAppUsernames = await layDanhSachTaiKhoanDangDungApp(db);
        if (loai === "morning_briefing") {
          await guiThongBaoPushBaoCaoAI(env, {
            scope: "all",
            ngay,
            tieu_de: tieuDe || `☀️ Bản tin Sáng 07:30 — ${formatIsoDateVN(ngay)}`,
            tom_tat: tomTat || extractMorningBriefingSummary(noiDung, formatIsoDateVN(ngay)),
            url: "/#hub-morning",
            tag: `dmx-morning-${ngay}`,
            exclude_usernames: excludeAppUsernames,
          });
        } else if (existing.nguoi_dung_id) {
          const ownerRow = await db
            .prepare("SELECT username FROM dmx_users WHERE id = ? LIMIT 1")
            .bind(String(existing.nguoi_dung_id))
            .first()
            .catch(() => null);
          const tenantUsername = normalizeDmxUsername(ownerRow?.username || "");
          if (tenantUsername) {
            const stName = String(existing.ten_sieu_thi || "Siêu thị ĐMX");
            await guiThongBaoPushBaoCaoAI(env, {
              scope: "tenant",
              tenant_username: tenantUsername,
              ngay,
              tieu_de: tieuDe || `🤖 Trợ lý AI đã phân tích xong — ${stName}`,
              tom_tat: tomTat || `Đã tổng hợp Doanh thu, Thi đua, Nhân sự & Kế hoạch ngày ${formatIsoDateVN(ngay)}. Chạm để xem chi tiết.`,
              url: "/#hub-overview",
              tag: `dmx-ai-sec-${existing.sieu_thi_id || "st"}-${ngay}`,
              exclude_usernames: excludeAppUsernames,
            });
          }
        }
      }

      return jsonResponse({ ok: true });
    }

    return jsonResponse({ loi: "Không tìm thấy VPS API yêu cầu." }, 404);
  } catch (error) {
    console.error(`VPS API ${method} ${path} error`, error);
    return jsonResponse({ loi: error instanceof Error ? error.message : "Lỗi xử lý VPS API." }, 500);
  }
}

// ==========================================
// API CHO APP iOS DMX-V2 (100% CLOUDFLARE D1 + R2)
// ==========================================

async function loadUserStoresState(env, userId, usernameFallback = "") {
  const db = getDb(env);
  let resolvedUsername = normalizeDmxUsername(usernameFallback);
  if (!resolvedUsername && userId) {
    const uRow = await db.prepare("SELECT username FROM dmx_users WHERE id = ? LIMIT 1").bind(userId).first().catch(() => null);
    resolvedUsername = normalizeDmxUsername(uRow?.username);
  }
  const isSuper = isRootSuperAdmin(resolvedUsername);

  let { results: ownStores } = await db
    .prepare("SELECT id, ma_sieu_thi, ten_sieu_thi FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC")
    .bind(userId)
    .all();
  ownStores = Array.isArray(ownStores) ? ownStores : [];

  const nowIso = new Date().toISOString();
  if (!ownStores.length) {
    const newId = crypto.randomUUID();
    await db.batch([
      db
        .prepare(
          `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
           VALUES (?, ?, 'MAC_DINH', 'Siêu thị mặc định', '{}', ?, ?)`
        )
        .bind(newId, userId, nowIso, nowIso),
      prepareBumpSyncMetaStmt(db, { data: true, isoNow: nowIso }),
    ]);
    ownStores = [{ id: newId, ma_sieu_thi: "MAC_DINH", ten_sieu_thi: "Siêu thị mặc định" }];
  }

  let stores = ownStores;
  if (isSuper) {
    const { results: allRows } = await db
      .prepare(
        `SELECT s.id, s.nguoi_dung_id, s.ma_sieu_thi, s.ten_sieu_thi, u.username AS owner_username
         FROM dmx_sieu_thi s
         LEFT JOIN dmx_users u ON u.id = s.nguoi_dung_id
         WHERE s.nguoi_dung_id = ? OR u.is_active = 1
         ORDER BY CASE WHEN s.nguoi_dung_id = ? THEN 0 ELSE 1 END ASC,
                  LOWER(COALESCE(u.username, '')) ASC,
                  s.ngay_tao ASC`
      )
      .bind(userId, userId)
      .all();
    stores = (allRows || []).map(r => {
      const laCuaMinh = String(r.nguoi_dung_id) === String(userId);
      const ownerName = laCuaMinh
        ? resolvedUsername || DMX_ROOT_ADMIN
        : normalizeDmxUsername(r.owner_username) || "khac";
      return {
        id: String(r.id),
        ma_sieu_thi: String(r.ma_sieu_thi || ""),
        ten_sieu_thi: String(r.ten_sieu_thi || ""),
        chu_tai_khoan: ownerName,
        la_cua_minh: laCuaMinh,
      };
    });
  }

  const profile = await db
    .prepare("SELECT sieu_thi_dang_chon FROM dmx_ho_so WHERE nguoi_dung_id = ? LIMIT 1")
    .bind(userId)
    .first();
  const saved = profile?.sieu_thi_dang_chon ? String(profile.sieu_thi_dang_chon) : null;
  const chonHopLe = saved && stores.some(s => s.id === saved) ? saved : stores[0].id;
  if (!profile || chonHopLe !== saved) {
    await upsertUserSelectedStore(env, userId, resolvedUsername || usernameFallback, chonHopLe);
  }
  return { sieuThi: stores, sieuThiDangChon: chonHopLe };
}

async function upsertUserSelectedStore(env, userId, username, storeId) {
  const db = getDb(env);
  const nowIso = new Date().toISOString();
  const cleanName = String(username || `user-${userId.slice(0, 6)}`).trim().toLowerCase();
  await db
    .prepare(
      `INSERT INTO dmx_ho_so (nguoi_dung_id, ten_dang_nhap, cai_dat, sieu_thi_dang_chon, ngay_tao, ngay_cap_nhat)
       VALUES (?, ?, '{}', ?, ?, ?)
       ON CONFLICT(nguoi_dung_id) DO UPDATE SET
         ten_dang_nhap = CASE WHEN excluded.ten_dang_nhap <> '' THEN excluded.ten_dang_nhap ELSE dmx_ho_so.ten_dang_nhap END,
         sieu_thi_dang_chon = excluded.sieu_thi_dang_chon,
         ngay_cap_nhat = excluded.ngay_cap_nhat`
    )
    .bind(userId, cleanName, storeId || null, nowIso, nowIso)
    .run();
}

async function handleDmxApi(request, env, url, ctx = null) {
  const path = url.pathname;
  const method = request.method.toUpperCase();

  try {
    // --- 0. PUBLIC AUTH ROUTES (Login / Refresh) ---

    if (method === "POST" && path === "/api/dmx/auth/login") {
      await ensureBootstrapRootAdmin(env);
      const body = await request.json().catch(() => ({}));
      let rawUser = String(body?.ten_dang_nhap || body?.username || body?.email || "").trim().toLowerCase();
      if (rawUser.endsWith(DMX_EMAIL_SUFFIX)) {
        rawUser = rawUser.slice(0, -DMX_EMAIL_SUFFIX.length);
      }
      const username = normalizeDmxUsername(rawUser);
      const password = String(body?.mat_khau || body?.password || "");
      if (!username || !password) {
        return jsonResponse({ loi: "Vui lòng nhập đầy đủ tên đăng nhập và mật khẩu." }, 400);
      }

      const ip = getClientIp(request);
      const rl = await checkLoginRateLimit(env, ip, username);
      if (rl.blocked) {
        return jsonResponse({ loi: `Nhập sai quá nhiều lần. Vui lòng thử lại sau ${Math.ceil(rl.retryAfterSec / 60)} phút.` }, 429);
      }

      const db = getDb(env);
      const row = await db
        .prepare("SELECT id, username, email, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version FROM dmx_users WHERE username = ? LIMIT 1")
        .bind(username)
        .first();
      if (!row || Number(row.is_active) !== 1) {
        await recordLoginFailure(env, rl.key);
        return jsonResponse({ loi: "Tên đăng nhập hoặc mật khẩu chưa đúng." }, 401);
      }
      const valid = await verifyPassword(password, row.salt, row.password_hash);
      if (!valid) {
        await recordLoginFailure(env, rl.key);
        return jsonResponse({ loi: "Tên đăng nhập hoặc mật khẩu chưa đúng." }, 401);
      }

      await clearLoginFailures(env, rl.key);
      const isoNow = new Date().toISOString();
      await db
        .prepare("UPDATE dmx_users SET last_sign_in_at = ? WHERE id = ?")
        .bind(isoNow, row.id)
        .run();
      await loadUserStoresState(env, row.id, row.username).catch(() => {});
      if (isRootSuperAdmin(row.username)) {
        const syncPromise = syncWebOwnerAccount(env, {
          username: row.username,
          passwordHash: row.password_hash,
          salt: row.salt,
          isActive: true,
          syncPassword: true,
        }).catch(() => {});
        if (typeof ctx?.waitUntil === "function") ctx.waitUntil(syncPromise);
      }
      const session = await issueUserSession(env, row);
      return jsonResponse(session, 200);
    }

    if (method === "POST" && path === "/api/dmx/auth/refresh") {
      const body = await request.json().catch(() => ({}));
      const refreshToken = String(body?.refresh_token || "").trim();
      if (!refreshToken) {
        return jsonResponse({ loi: "Thiếu refresh_token." }, 400);
      }
      const secret = getJwtSecret(env);
      const payload = await verifyJwt(refreshToken, secret);
      if (!payload || payload.typ !== "refresh" || !payload.sub) {
        return jsonResponse({ loi: "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại." }, 401);
      }
      const dbRefresh = getDb(env);
      const row = await dbRefresh
        .prepare("SELECT id, username, email, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version FROM dmx_users WHERE id = ? LIMIT 1")
        .bind(String(payload.sub))
        .first();
      if (!row || Number(row.is_active) !== 1 || Number(row.token_version ?? 1) !== Number(payload.tv ?? 1)) {
        return jsonResponse({ loi: "Phiên đăng nhập đã bị thu hồi. Vui lòng đăng nhập lại." }, 401);
      }
      const session = await issueUserSession(env, row);
      return jsonResponse(session, 200);
    }

    // --- TẤT CẢ ROUTE BÊN DƯỚI YÊU CẦU ACCESS TOKEN HỢP LỆ ---

    const authHeader = request.headers.get("authorization") || "";
    const token = authHeader.replace(/^Bearer\s+/i, "").trim();
    const user = await verifyDmxJwtUser(env, token);
    if (!user?.id) {
      return jsonResponse({ loi: "Phiên đăng nhập không hợp lệ hoặc đã hết hạn." }, 401);
    }

    if (method === "GET" && path === "/api/dmx/auth/me") {
      return jsonResponse({
        id: user.id,
        ten_dang_nhap: user.username,
        email: user.email,
        la_admin: user.laAdmin,
        cho_dung_bot: user.choDungBot,
        cho_xem_thi_dua_tinh: user.choXemThiDuaTinh,
        cho_xem_don_hang_xa: user.choXemDonHangXa,
        cho_chot_tuyen_to_roi: user.choChotTuyenToRoi,
        cho_dung_web: user.choDungWeb,
      });
    }

    if (method === "POST" && path === "/api/dmx/auth/password") {
      const body = await request.json().catch(() => ({}));
      const matKhauCu = String(body?.mat_khau_cu || body?.old_password || body?.current_password || "");
      const matKhauMoi = String(body?.mat_khau_moi || body?.password || "");
      if (!matKhauCu) {
        return jsonResponse({ loi: "Vui lòng nhập mật khẩu hiện tại để xác nhận." }, 400);
      }
      if (matKhauMoi.length < 6) {
        return jsonResponse({ loi: "Mật khẩu mới cần có ít nhất 6 ký tự." }, 400);
      }
      const db = getDb(env);
      const currentRow = await db
        .prepare("SELECT password_hash, salt FROM dmx_users WHERE id = ? LIMIT 1")
        .bind(user.id)
        .first();
      const validOld = currentRow
        ? await verifyPassword(matKhauCu, String(currentRow.salt || ""), String(currentRow.password_hash || ""))
        : false;
      if (!validOld) {
        return jsonResponse({ loi: "Mật khẩu hiện tại không đúng." }, 403);
      }
      const salt = generateSaltHex(16);
      const hash = await hashPassword(matKhauMoi, salt);
      await db
        .prepare("UPDATE dmx_users SET password_hash = ?, salt = ?, token_version = COALESCE(token_version, 1) + 1 WHERE id = ?")
        .bind(hash, salt, user.id)
        .run();
      const updated = await db
        .prepare("SELECT id, username, email, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version FROM dmx_users WHERE id = ? LIMIT 1")
        .bind(user.id)
        .first();
      if (updated && isUserWebAllowed(updated)) {
        await syncWebOwnerAccount(env, {
          username: updated.username,
          passwordHash: hash,
          salt,
          isActive: true,
          syncPassword: true,
        });
      }
      const session = updated ? await issueUserSession(env, updated) : null;
      return jsonResponse({ ok: true, ...(session || {}) });
    }

    // --- 1. QUẢN LÝ SIÊU THỊ & ĐỒNG BỘ DỮ LIỆU NGÀY (D1) ---

    if (method === "GET" && path === "/api/dmx/stores") {
      const state = await loadUserStoresState(env, user.id, user.username);
      return jsonResponse(state);
    }

    if (method === "POST" && path === "/api/dmx/stores") {
      const body = await request.json().catch(() => ({}));
      const hanhDong = String(body?.hanhDong || body?.hanh_dong || "").trim().toLowerCase();
      const db = getDb(env);
      const isoNow = new Date().toISOString();

      if (hanhDong === "them") {
        const ma = String(body?.maSieuThi || body?.ma_sieu_thi || "").trim().toUpperCase();
        const ten = String(body?.tenSieuThi || body?.ten_sieu_thi || "").trim();
        if (!/^[A-Z0-9._-]{1,30}$/.test(ma) || !ten || ten.length > 120) {
          return jsonResponse({ loi: "Mã siêu thị chỉ gồm chữ, số, dấu chấm, gạch ngang; tên tối đa 120 ký tự." }, 400);
        }
        const newId = crypto.randomUUID();
        await db.batch([
          db
            .prepare(
              `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
               VALUES (?, ?, ?, ?, '{}', ?, ?)`
            )
            .bind(newId, user.id, ma, ten, isoNow, isoNow),
          prepareBumpSyncMetaStmt(db, { data: true, isoNow }),
        ]);
        await upsertUserSelectedStore(env, user.id, user.username, newId);
        const state = await loadUserStoresState(env, user.id, user.username);
        return jsonResponse(state, 201);
      }

      if (hanhDong === "chon") {
        const sid = String(body?.sieuThiId || body?.sieu_thi_id || "").trim();
        const access = await resolveStoreAccess(env, user, sid);
        if (!access?.sieuThiId) {
          return jsonResponse({ loi: "Siêu thị không hợp lệ hoặc không thuộc tài khoản này." }, 403);
        }
        await upsertUserSelectedStore(env, user.id, user.username, access.sieuThiId);
        const state = await loadUserStoresState(env, user.id, user.username);
        return jsonResponse(state);
      }

      if (hanhDong === "doi_ten" || hanhDong === "sua") {
        const sid = String(body?.sieuThiId || body?.sieu_thi_id || "").trim();
        const access = await resolveStoreAccess(env, user, sid);
        if (!access?.sieuThiId) {
          return jsonResponse({ loi: "Không tìm thấy siêu thị cần đổi tên." }, 404);
        }
        const ma = String(body?.maSieuThi || body?.ma_sieu_thi || "").trim().toUpperCase();
        const ten = String(body?.tenSieuThi || body?.ten_sieu_thi || "").trim();
        if (!/^[A-Z0-9._-]{1,30}$/.test(ma) || !ten || ten.length > 120) {
          return jsonResponse({ loi: "Mã siêu thị chỉ gồm chữ, số, dấu chấm, gạch ngang; tên tối đa 120 ký tự." }, 400);
        }
        await db.batch([
          db
            .prepare("UPDATE dmx_sieu_thi SET ma_sieu_thi = ?, ten_sieu_thi = ?, ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?")
            .bind(ma, ten, isoNow, access.sieuThiId, access.ownerUserId),
          prepareBumpSyncMetaStmt(db, { data: true, isoNow }),
        ]);
        const state = await loadUserStoresState(env, user.id, user.username);
        return jsonResponse(state);
      }

      if (hanhDong === "xoa") {
        const sid = String(body?.sieuThiId || body?.sieu_thi_id || "").trim();
        const access = await resolveStoreAccess(env, user, sid);
        if (!access?.sieuThiId) {
          return jsonResponse({ loi: "Không tìm thấy siêu thị cần xoá." }, 404);
        }
        const targetOwnerId = access.ownerUserId;
        if (targetOwnerId !== user.id) {
          return jsonResponse({ loi: "Bạn chỉ có thể xóa siêu thị do chính mình quản lý. Không được phép xóa siêu thị của tài khoản khác." }, 403);
        }
        const { results: allStores } = await db
          .prepare("SELECT id FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC")
          .bind(targetOwnerId)
          .all();
        if (!allStores || allStores.length <= 1) {
          return jsonResponse({ loi: "Tài khoản sở hữu siêu thị này phải còn ít nhất một siêu thị." }, 400);
        }
        if (!allStores.some(s => s.id === sid)) {
          return jsonResponse({ loi: "Không tìm thấy siêu thị cần xoá." }, 404);
        }
        await db.batch([
          db.prepare("DELETE FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ?").bind(targetOwnerId, sid),
          db.prepare("DELETE FROM dmx_line_lich_gui WHERE nguoi_dung_id = ? AND sieu_thi_id = ?").bind(targetOwnerId, sid),
          db.prepare("DELETE FROM dmx_line_anh_bao_cao WHERE nguoi_dung_id = ? AND sieu_thi_id = ?").bind(targetOwnerId, sid),
          db.prepare("DELETE FROM dmx_line_anh_da_gui WHERE nguoi_dung_id = ? AND sieu_thi_id = ?").bind(targetOwnerId, sid),
          db.prepare("DELETE FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ?").bind(sid, targetOwnerId),
          prepareBumpSyncMetaStmt(db, { data: true, sched: true, isoNow }),
        ]);
        const conLai = allStores.find(s => s.id !== sid)?.id || null;
        if (targetOwnerId === user.id) {
          await upsertUserSelectedStore(env, user.id, user.username, conLai);
        } else {
          await upsertUserSelectedStore(env, targetOwnerId, access.ownerUsername, conLai);
          await upsertUserSelectedStore(env, user.id, user.username, conLai);
        }
        await deleteR2Prefix(env, `bot-anh/${targetOwnerId}/${sid}/`).catch(() => {});
        const state = await loadUserStoresState(env, user.id, user.username);
        return jsonResponse(state);
      }

      return jsonResponse({ loi: "Hành động siêu thị không hợp lệ." }, 400);
    }

    if (method === "GET" && path === "/api/dmx/data") {
      const requestedSid = url.searchParams.get("sid") || request.headers.get("x-dmx-store-id") || "";
      const storeAccess = await resolveStoreAccess(env, user, requestedSid);
      if (!storeAccess?.sieuThiId) {
        return jsonResponse({ loi: "Không xác định được siêu thị hợp lệ." }, 403);
      }
      const { sieuThiId, ownerUserId } = storeAccess;
      const db = getDb(env);
      await ensureDayDataVersionColumn(db);
      const [storeRow, daysRes] = await Promise.all([
        db
          .prepare("SELECT cai_dat, ngay_cap_nhat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
          .bind(sieuThiId, ownerUserId)
          .first(),
        db
          .prepare(
            `SELECT d.ngay, d.du_lieu, COALESCE(v.data_version, 1) AS data_version, d.ngay_cap_nhat
             FROM dmx_du_lieu_ngay d
             LEFT JOIN dmx_du_lieu_ngay_ver v
               ON v.nguoi_dung_id = d.nguoi_dung_id AND v.sieu_thi_id = d.sieu_thi_id AND v.ngay = d.ngay
             WHERE d.nguoi_dung_id = ? AND d.sieu_thi_id = ?
             ORDER BY d.ngay DESC LIMIT 366`
          )
          .bind(ownerUserId, sieuThiId)
          .all(),
      ]);
      const parsedCaiDat = safeJsonParse(storeRow?.cai_dat, null);
      const caiDat = parsedCaiDat && typeof parsedCaiDat === "object" && Object.keys(parsedCaiDat).length > 0 ? parsedCaiDat : null;
      const cacNgay = {};
      const phienBanNgay = {};
      for (const r of daysRes?.results || []) {
        const parsed = safeJsonParse(r.du_lieu, null);
        if (r.ngay && parsed && typeof parsed === "object") {
          const key = String(r.ngay);
          cacNgay[key] = parsed;
          phienBanNgay[key] = {
            version: Number(r.data_version || 1),
            updatedAt: String(r.ngay_cap_nhat || ""),
          };
        }
      }
      return jsonResponse({ caiDat, cacNgay, phienBanNgay });
    }

    if (method === "POST" && path === "/api/dmx/data") {
      const body = await request.json().catch(() => ({}));
      const requestedSid = String(body?.sieu_thi_id || body?.sieuThiId || request.headers.get("x-dmx-store-id") || "").trim();
      const storeAccess = await resolveStoreAccess(env, user, requestedSid);
      if (!storeAccess?.sieuThiId) {
        return jsonResponse({ loi: "Siêu thị không thuộc tài khoản này." }, 403);
      }
      const { sieuThiId, ownerUserId } = storeAccess;
      const db = getDb(env);
      await ensureDayDataVersionColumn(db);
      const isoNow = new Date().toISOString();
      const stmts = [];

      const caiDat = body?.cai_dat ?? body?.caiDat;
      if (caiDat && typeof caiDat === "object" && !Array.isArray(caiDat)) {
        stmts.push(
          db
            .prepare("UPDATE dmx_sieu_thi SET cai_dat = ?, ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?")
            .bind(JSON.stringify(caiDat), isoNow, sieuThiId, ownerUserId)
        );
      }

      const cacNgay = body?.cac_ngay ?? body?.cacNgay;
      let updatedDays = 0;
      if (cacNgay && typeof cacNgay === "object" && !Array.isArray(cacNgay)) {
        for (const [ngay, duLieu] of Object.entries(cacNgay)) {
          if (!/^\d{4}-\d{2}-\d{2}$/.test(ngay) || !duLieu || typeof duLieu !== "object") continue;
          stmts.push(
            db
              .prepare(
                `INSERT INTO dmx_du_lieu_ngay (id, nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat)
                 VALUES (?, ?, ?, ?, ?, ?, ?)
                 ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
                   du_lieu = excluded.du_lieu,
                   ngay_cap_nhat = excluded.ngay_cap_nhat`
              )
              .bind(crypto.randomUUID(), ownerUserId, sieuThiId, ngay, JSON.stringify(duLieu), isoNow, isoNow),
            db
              .prepare(
                `INSERT INTO dmx_du_lieu_ngay_ver (nguoi_dung_id, sieu_thi_id, ngay, data_version, updated_by, ngay_cap_nhat)
                 VALUES (?, ?, ?, 1, ?, ?)
                 ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
                   data_version = dmx_du_lieu_ngay_ver.data_version + 1,
                   updated_by = excluded.updated_by,
                   ngay_cap_nhat = excluded.ngay_cap_nhat`
              )
              .bind(ownerUserId, sieuThiId, ngay, String(user.username || "app"), isoNow)
          );
          updatedDays++;
        }
      }

      if (stmts.length > 0) {
        if (user.choDungBot) {
          stmts.push(prepareBumpSyncMetaStmt(db, { data: true, isoNow }));
        }
        await db.batch(stmts);
      }
      return jsonResponse({ ok: true, updatedDays });
    }

    // --- 2. LINE & BOT ROUTES (Yêu cầu tài khoản được Admin bật quyền cho_dung_bot) ---

    if (method === "POST" && path === "/api/dmx/line/link") {
      if (!user.choDungBot) {
        return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
      }
      const body = await request.json().catch(() => ({}));
      const maSach = String(body?.ma || "").replace(/\D/g, "");
      if (maSach.length !== 6) {
        return jsonResponse({ loi: "Mã liên kết LINE phải gồm đúng 6 chữ số." }, 400);
      }
      const db = getDb(env);
      const maHash = await sha256Hex(maSach);
      const isoNow = new Date().toISOString();
      const row = await db
        .prepare("SELECT line_user_id FROM dmx_line_ma_lien_ket WHERE ma_hash = ? AND het_han > ? LIMIT 1")
        .bind(maHash, isoNow)
        .first();
      if (!row?.line_user_id) {
        return jsonResponse({ loi: "Mã liên kết không đúng hoặc đã hết hạn. Hãy gõ /lienket để lấy mã mới." }, 400);
      }
      await db.batch([
        db.prepare("DELETE FROM dmx_line_lien_ket WHERE nguoi_dung_id = ?").bind(user.id),
        db
          .prepare(
            `INSERT INTO dmx_line_lien_ket (line_user_id, nguoi_dung_id, ngay_tao, ngay_cap_nhat)
             VALUES (?, ?, ?, ?)
             ON CONFLICT(line_user_id) DO UPDATE SET
               nguoi_dung_id = excluded.nguoi_dung_id,
               ngay_cap_nhat = excluded.ngay_cap_nhat`
          )
          .bind(row.line_user_id, user.id, isoNow, isoNow),
        db.prepare("DELETE FROM dmx_line_ma_lien_ket WHERE line_user_id = ?").bind(row.line_user_id),
      ]);
      return jsonResponse({ ok: true, thongBao: `Đã liên kết LINE với tài khoản ${user.username || "DMX"}.` });
    }

    if (method === "POST" && path === "/api/dmx/line/group-code") {
      if (!user.choDungBot) {
        return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
      }
      const db = getDb(env);
      const soPhut = THOI_HAN_MA_PHUT;
      const ma = randomSixDigits();
      const maHash = await sha256Hex(ma);
      const isoNow = new Date().toISOString();
      const hetHan = new Date(Date.now() + soPhut * 60_000).toISOString();
      await ensureLineBindPairColumns(db);
      await db.batch([
        db.prepare("DELETE FROM dmx_line_ma_gan_nhom WHERE nguoi_dung_id = ?").bind(user.id),
        db
          .prepare("INSERT INTO dmx_line_ma_gan_nhom (ma_hash, nguoi_dung_id, het_han, ngay_tao, da_gan_oa, da_gan_vps) VALUES (?, ?, ?, ?, 0, 0)")
          .bind(maHash, user.id, hetHan, isoNow),
      ]);
      return jsonResponse({ ok: true, ma, soPhut });
    }

    if (method === "GET" && path === "/api/dmx/line/config") {
      const requestedSid = url.searchParams.get("sid") || request.headers.get("x-dmx-store-id") || "";
      const storeAccess = await resolveStoreAccess(env, user, requestedSid);
      if (!storeAccess?.sieuThiId) {
        return jsonResponse({ loi: "Không xác định được siêu thị hợp lệ." }, 403);
      }
      const { sieuThiId, ownerUserId } = storeAccess;
      const db = getDb(env);
      await ensureLineBindPairColumns(db);
      const [nhomRes, lichRes] = await Promise.all([
        db
          .prepare("SELECT line_group_id, ten_nhom, dang_hoat_dong, COALESCE(pair_hash, '') AS pair_hash FROM dmx_line_nhom WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC")
          .bind(ownerUserId)
          .all(),
        db
          .prepare("SELECT id, line_group_id, sieu_thi_id, gio, cac_thu, cac_noi_dung, kieu_gui, dang_hoat_dong FROM dmx_line_lich_gui WHERE nguoi_dung_id = ? AND sieu_thi_id = ? ORDER BY gio ASC")
          .bind(ownerUserId, sieuThiId)
          .all(),
      ]);
      const allOwnerGroups = nhomRes?.results || [];
      const oaPairSet = new Set();
      const oaNameSet = new Set();
      for (const g of allOwnerGroups) {
        if (!isVpsLineGroupId(g.line_group_id) && Number(g.dang_hoat_dong) === 1) {
          if (g.pair_hash) oaPairSet.add(String(g.pair_hash));
          const nk = normalizePairGroupName(g.ten_nhom || "");
          if (nk) oaNameSet.add(nk);
        }
      }
      const dsNhomVps = allOwnerGroups.filter(item => isVpsLineGroupId(item.line_group_id));
      const dsLichVps = (lichRes?.results || [])
        .filter(item => isVpsLineGroupId(item.line_group_id))
        .map(item => ({
          id: item.id,
          line_group_id: item.line_group_id,
          sieu_thi_id: item.sieu_thi_id,
          gio: item.gio,
          cac_thu: safeJsonParse(item.cac_thu, []),
          cac_noi_dung: safeJsonParse(item.cac_noi_dung, []),
          kieu_gui: item.kieu_gui,
          dang_hoat_dong: Number(item.dang_hoat_dong) === 1,
        }));

      const groupIds = dsNhomVps.map(x => String(x.line_group_id || "")).filter(Boolean);
      const mapCauHinh = new Map();
      if (groupIds.length) {
        const placeholders = groupIds.map(() => "?").join(",");
        const nhacRes = await db
          .prepare(`SELECT line_group_id, bat_nhac_phan_hoi, so_phut_cho FROM dmx_line_cau_hinh_nhac WHERE line_group_id IN (${placeholders})`)
          .bind(...groupIds)
          .all()
          .catch(() => ({ results: [] }));
        for (const r of nhacRes?.results || []) {
          mapCauHinh.set(String(r.line_group_id), {
            bat: Number(r.bat_nhac_phan_hoi) === 1,
            phut: Number(r.so_phut_cho || 30),
          });
        }
      }
      const nhom = dsNhomVps.map(item => {
        const ch = mapCauHinh.get(String(item.line_group_id));
        const ph = String(item.pair_hash || "").trim();
        const nk = normalizePairGroupName(item.ten_nhom || "");
        const daGanOa = Boolean((ph && oaPairSet.has(ph)) || (nk && oaNameSet.has(nk)));
        return {
          line_group_id: item.line_group_id,
          ten_nhom: item.ten_nhom,
          dang_hoat_dong: Number(item.dang_hoat_dong) === 1,
          da_gan_oa: daGanOa,
          bat_nhac_phan_hoi: ch ? ch.bat : false,
          so_phut_cho: ch ? ch.phut : 30,
        };
      });
      return jsonResponse({ nhom, lich: dsLichVps, cho_dung_bot: user.choDungBot });
    }

    if (method === "POST" && path === "/api/dmx/line/schedule") {
      if (!user.choDungBot) {
        return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
      }
      const body = await request.json().catch(() => ({}));
      const groupId = String(body?.line_group_id || "").trim();
      const gio = String(body?.gio || "").trim();
      const cacThu = Array.isArray(body?.cac_thu) ? body.cac_thu.map(Number).filter(n => n >= 1 && n <= 7) : [];
      const cacNoiDung = Array.isArray(body?.cac_noi_dung) ? body.cac_noi_dung.map(String).filter(Boolean) : [];
      const kieuGui = body?.kieu_gui === "text" ? "text" : "anh";
      const dangHoatDong = body?.dang_hoat_dong !== false;
      const requestedSid = String(body?.sieu_thi_id || request.headers.get("x-dmx-store-id") || "").trim();

      if (!groupId || !/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/.test(gio) || !cacThu.length || !cacNoiDung.length) {
        return jsonResponse({ loi: "Thông tin lịch gửi chưa hợp lệ." }, 400);
      }
      if (!isVpsLineGroupId(groupId)) {
        return jsonResponse(
          { loi: "Nhóm này thuộc Bot OA (chỉ trả lời lệnh). Hãy dùng /gannhom MÃ trong nhóm để gắn Bot VPS cho lịch gửi." },
          400
        );
      }
      const storeAccess = await resolveStoreAccess(env, user, requestedSid);
      if (!storeAccess?.sieuThiId) {
        return jsonResponse({ loi: "Siêu thị không thuộc tài khoản này." }, 403);
      }
      const { sieuThiId, ownerUserId } = storeAccess;
      const db = getDb(env);
      const ownedGroup = await db
        .prepare("SELECT line_group_id FROM dmx_line_nhom WHERE line_group_id = ? AND nguoi_dung_id = ? LIMIT 1")
        .bind(groupId, ownerUserId)
        .first();
      if (!ownedGroup?.line_group_id) {
        return jsonResponse({ loi: "Nhóm LINE không thuộc tài khoản này." }, 403);
      }

      const isoNow = new Date().toISOString();
      const gioFull = gio.length === 5 ? `${gio}:00` : gio;
      const editId = String(body?.id || "").trim();
      const scheduleId = editId || crypto.randomUUID();

      if (editId) {
        const res = await db
          .prepare(
            `UPDATE dmx_line_lich_gui
             SET line_group_id = ?, sieu_thi_id = ?, gio = ?, cac_thu = ?, cac_noi_dung = ?,
                 kieu_gui = ?, dang_hoat_dong = ?, lan_gui_cuoi = NULL, ngay_cap_nhat = ?
             WHERE id = ? AND nguoi_dung_id = ?`
          )
          .bind(groupId, sieuThiId, gioFull, JSON.stringify(cacThu), JSON.stringify(cacNoiDung), kieuGui, dangHoatDong ? 1 : 0, isoNow, editId, ownerUserId)
          .run();
        if (!res?.meta?.changes) {
          return jsonResponse({ loi: "Không tìm thấy lịch cần cập nhật." }, 404);
        }
        await bumpSyncMeta(db, { sched: true, isoNow });
      } else {
        await db.batch([
          db
            .prepare(
              `INSERT INTO dmx_line_lich_gui (id, line_group_id, nguoi_dung_id, sieu_thi_id, gio, cac_thu, cac_noi_dung, kieu_gui, dang_hoat_dong, lan_gui_cuoi, ngay_tao, ngay_cap_nhat)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)`
            )
            .bind(scheduleId, groupId, ownerUserId, sieuThiId, gioFull, JSON.stringify(cacThu), JSON.stringify(cacNoiDung), kieuGui, dangHoatDong ? 1 : 0, isoNow, isoNow),
          prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
        ]);
      }

      return jsonResponse({
        ok: true,
        lich: {
          id: scheduleId,
          line_group_id: groupId,
          sieu_thi_id: sieuThiId,
          gio: gioFull,
          cac_thu: cacThu,
          cac_noi_dung: cacNoiDung,
          kieu_gui: kieuGui,
          dang_hoat_dong: dangHoatDong,
        },
      });
    }

    if (method === "DELETE" && path === "/api/dmx/line/schedule") {
      if (!user.choDungBot) {
        return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
      }
      const id = String(url.searchParams.get("id") || "").trim();
      if (!/^[0-9a-f-]{36}$/i.test(id)) {
        return jsonResponse({ loi: "Mã lịch không hợp lệ." }, 400);
      }
      const db = getDb(env);
      const delStmt = isRootSuperAdmin(user)
        ? db.prepare("DELETE FROM dmx_line_lich_gui WHERE id = ?").bind(id)
        : db.prepare("DELETE FROM dmx_line_lich_gui WHERE id = ? AND nguoi_dung_id = ?").bind(id, user.id);
      await db.batch([
        delStmt,
        prepareBumpSyncMetaStmt(db, { sched: true }),
      ]);
      return jsonResponse({ ok: true });
    }

    if (method === "POST" && path === "/api/dmx/line/reminder") {
      if (!user.choDungBot) {
        return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
      }
      const body = await request.json().catch(() => ({}));
      const groupId = String(body?.line_group_id || "").trim();
      const bat = Boolean(body?.bat_nhac_phan_hoi);
      const soPhutCho = Math.max(1, Math.min(1440, Math.round(Number(body?.so_phut_cho || 30))));
      if (!groupId) {
        return jsonResponse({ loi: "Thiếu mã nhóm LINE." }, 400);
      }
      if (!isVpsLineGroupId(groupId)) {
        return jsonResponse(
          { loi: "Tính năng theo dõi @tag chưa trả lời chỉ chạy trên Bot VPS. Hãy dùng /gannhom MÃ để gắn Bot VPS." },
          400
        );
      }
      const db = getDb(env);
      const ownedGroup = isRootSuperAdmin(user)
        ? await db.prepare("SELECT line_group_id FROM dmx_line_nhom WHERE line_group_id = ? LIMIT 1").bind(groupId).first()
        : await db
            .prepare("SELECT line_group_id FROM dmx_line_nhom WHERE line_group_id = ? AND nguoi_dung_id = ? LIMIT 1")
            .bind(groupId, user.id)
            .first();
      if (!ownedGroup?.line_group_id) {
        return jsonResponse({ loi: "Nhóm LINE không thuộc tài khoản này." }, 403);
      }
      const isoNow = new Date().toISOString();
      await db.batch([
        db
          .prepare(
            `INSERT INTO dmx_line_cau_hinh_nhac (line_group_id, bat_nhac_phan_hoi, so_phut_cho, ngay_cap_nhat)
             VALUES (?, ?, ?, ?)
             ON CONFLICT(line_group_id) DO UPDATE SET
               bat_nhac_phan_hoi = excluded.bat_nhac_phan_hoi,
               so_phut_cho = excluded.so_phut_cho,
               ngay_cap_nhat = excluded.ngay_cap_nhat`
          )
          .bind(groupId, bat ? 1 : 0, soPhutCho, isoNow),
        prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
      ]);
      return jsonResponse({ ok: true });
    }

    if (method === "POST" && path === "/api/dmx/bot/image-meta") {
      if (!user.choDungBot) {
        return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
      }
      const body = await request.json().catch(() => ({}));
      const loai = String(body?.loai || "").trim().toLowerCase();
      const ngay = String(body?.ngay || "").trim();
      const requestedSid = String(body?.sieu_thi_id || request.headers.get("x-dmx-store-id") || "").trim();
      const nhaCungCap = body?.nha_cung_cap === "r2" ? "r2" : "google_drive";
      const urlBenNgoai = body?.url_ben_ngoai ? String(body.url_ben_ngoai).trim() : null;

      if (!/^[a-z0-9_-]{2,48}$/.test(loai) || !/^\d{4}-\d{2}-\d{2}$/.test(ngay)) {
        return jsonResponse({ loi: "Loại báo cáo hoặc ngày không hợp lệ." }, 400);
      }
      if (!urlBenNgoai || !isHttpsUrl(urlBenNgoai)) {
        return jsonResponse({ loi: "URL ảnh bên ngoài phải dùng HTTPS." }, 400);
      }
      const storeAccess = await resolveStoreAccess(env, user, requestedSid);
      if (!storeAccess?.sieuThiId) {
        return jsonResponse({ loi: "Siêu thị không thuộc tài khoản này." }, 403);
      }
      const isoNow = new Date().toISOString();
      await getDb(env)
        .prepare(
          `INSERT INTO dmx_line_anh_bao_cao (nguoi_dung_id, sieu_thi_id, loai, ngay, nha_cung_cap, duong_dan_luu_tru, url_ben_ngoai, ngay_cap_nhat, xoa_sau)
           VALUES (?, ?, ?, ?, ?, NULL, ?, ?, NULL)
           ON CONFLICT(nguoi_dung_id, sieu_thi_id, loai) DO UPDATE SET
             ngay = excluded.ngay,
             nha_cung_cap = excluded.nha_cung_cap,
             duong_dan_luu_tru = NULL,
             url_ben_ngoai = excluded.url_ben_ngoai,
             ngay_cap_nhat = excluded.ngay_cap_nhat,
             xoa_sau = NULL`
        )
        .bind(storeAccess.ownerUserId, storeAccess.sieuThiId, loai, ngay, nhaCungCap, urlBenNgoai, isoNow)
        .run();
      return jsonResponse({ ok: true });
    }

    // Route dự phòng upload ảnh từ app cũ -> tự chuyển thẳng sang Cloudflare R2
    if (method === "POST" && path === "/api/dmx/bot/image-upload") {
      if (!user.choDungBot) {
        return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
      }
      if (!env.R2_IMAGES) {
        return jsonResponse({ loi: "Worker chưa gắn R2 bucket (R2_IMAGES)." }, 503);
      }
      const loai = String(url.searchParams.get("loai") || "").trim().toLowerCase();
      const ngay = String(url.searchParams.get("ngay") || "").trim();
      const requestedSid = String(url.searchParams.get("sid") || request.headers.get("x-dmx-store-id") || "").trim();
      if (!/^[a-z0-9_-]{2,48}$/.test(loai) || !/^\d{4}-\d{2}-\d{2}$/.test(ngay)) {
        return jsonResponse({ loi: "Loại báo cáo hoặc ngày không hợp lệ." }, 400);
      }
      const storeAccess = await resolveStoreAccess(env, user, requestedSid);
      if (!storeAccess?.sieuThiId) {
        return jsonResponse({ loi: "Siêu thị không thuộc tài khoản này." }, 403);
      }
      const bytes = await request.arrayBuffer();
      if (!bytes || bytes.byteLength === 0 || bytes.byteLength > 10 * 1024 * 1024 || !isAllowedImageBytes(bytes)) {
        return jsonResponse({ loi: "Ảnh báo cáo không hợp lệ (JPEG/PNG/WebP tối đa 10MB)." }, 400);
      }
      const result = await storeReportImageInR2(env, url, {
        userId: storeAccess.ownerUserId,
        sieuThiId: storeAccess.sieuThiId,
        loai,
        ngay,
        bytes,
      });
      return jsonResponse({ ok: true, duongDanLuuTru: result.key, url: result.url });
    }

    // --- 2B. ĐỒNG BỘ VẬN HÀNH DMX275 (CLOUDFLARE D1 + R2) <-> WORKER <-> APP DMX-V2 ---

    if (method === "GET" && path === "/api/dmx/ops/sync") {
      if (!user.choDungWeb) {
        return jsonResponse({
          loi: `Tài khoản "${user.username}" chưa được Admin cấp quyền dùng Web vệ tinh (DMX275).`,
          code: "WEB_ACCESS_DISABLED",
        }, 403);
      }
      const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
      if (!syncSecret) {
        return jsonResponse({ loi: "Worker chưa cấu hình khóa DMX_SYNC_SECRET để đồng bộ với cổng DMX275." }, 503);
      }
      const db = getDb(env);
      const opsTarget = await resolveOpsTargetAccount(env, user, request, url);
      const tenant = opsTarget.tenant;
      const baseDmx275 = String(env.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
      const upstream = await fetch(`${baseDmx275}/api/sync/ops?tenant=${encodeURIComponent(tenant)}`, {
        method: "GET",
        headers: {
          Authorization: `Bearer ${syncSecret}`,
          "X-DMX-Tenant": tenant,
          Accept: "application/json",
        },
      });
      const data = await upstream.json().catch(() => null);
      if (!upstream.ok || !data) {
        const msg = data?.error || data?.loi || `Cổng DMX275 từ chối đồng bộ (HTTP ${upstream.status}).`;
        return jsonResponse({ loi: msg }, upstream.status >= 400 ? upstream.status : 502);
      }
      // Tự động tạo sẵn tài khoản Admin chủ cụm trên Web nếu cụm mới chưa có tài khoản nào (trừ tài khoản ẩn duongnt để không lộ trên danh sách cụm khác)
      if (Number(data.webUserCount || 0) === 0 && !isRootSuperAdmin(opsTarget.ownerUsername)) {
        const credRow = await db
          .prepare("SELECT username, password_hash, salt FROM dmx_users WHERE id = ? LIMIT 1")
          .bind(opsTarget.ownerUserId)
          .first()
          .catch(() => null);
        if (credRow?.password_hash && credRow?.salt && !isRootSuperAdmin(credRow.username)) {
          const okProv = await syncWebOwnerAccount(env, {
            username: credRow.username,
            passwordHash: credRow.password_hash,
            salt: credRow.salt,
            isActive: true,
            syncPassword: false,
          });
          if (okProv) data.webUserCount = 1;
        }
      }
      let soBanNhapChoDuyet = 0;
      try {
        await ensureFlyerDraftsTable(db);
        const cntRow = isRootSuperAdmin(user)
          ? await db.prepare("SELECT COUNT(*) AS cnt FROM dmx_flyer_drafts WHERE trang_thai = 'pending'").first()
          : await db
              .prepare("SELECT COUNT(*) AS cnt FROM dmx_flyer_drafts WHERE nguoi_gui_id = ? AND trang_thai = 'pending'")
              .bind(user.id)
              .first();
        soBanNhapChoDuyet = Number(cntRow?.cnt || 0);
      } catch {
        // Không làm hỏng đồng bộ nếu truy vấn phụ gặp lỗi
      }
      const webSsoUrl = await buildWeb275OwnerSsoUrl(env, baseDmx275, user.username, tenant);
      return jsonResponse({
        ...data,
        choDungWeb: true,
        webTenant: tenant,
        webUrl: `${baseDmx275}/?w=${encodeURIComponent(tenant)}`,
        ...(webSsoUrl ? { webSsoUrl } : {}),
        choChotTuyenToRoi: true,
        nguoiChotTuyen: isRootSuperAdmin(user) ? opsTarget.ownerUsername : user.username,
        soBanNhapChoDuyet,
      }, 200);
    }

    if (method === "POST" && path === "/api/dmx/ops/flyer-plan") {
      if (!user.choDungWeb) {
        return jsonResponse({
          loi: `Tài khoản "${user.username}" chưa được Admin cấp quyền dùng Web vệ tinh (DMX275).`,
          code: "WEB_ACCESS_DISABLED",
        }, 403);
      }
      const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
      if (!syncSecret) {
        return jsonResponse({ loi: "Worker chưa cấu hình khóa DMX_SYNC_SECRET để đồng bộ với cổng DMX275." }, 503);
      }
      const rawText = await request.text();
      if (!rawText || rawText.length > 512 * 1024) {
        return jsonResponse({ loi: "Dữ liệu kế hoạch phát tờ rơi không hợp lệ hoặc quá lớn." }, 400);
      }
      let body;
      try {
        body = JSON.parse(rawText);
      } catch {
        return jsonResponse({ loi: "JSON kế hoạch phát tờ rơi không hợp lệ." }, 400);
      }
      if (!body || typeof body !== "object" || (!Array.isArray(body.cacPhanCong) && !Array.isArray(body.cacTuyen))) {
        return jsonResponse({ loi: "Thiếu danh sách tuyến hoặc phân công phát tờ rơi." }, 400);
      }
      const opsTarget = await resolveOpsTargetAccount(env, user, request, url);
      const tenant = opsTarget.tenant;
      const payload = {
        ...body,
        tenantId: tenant,
        updatedBy: isRootSuperAdmin(user) ? "Admin" : (user.username || "dmx-ios"),
      };
      const baseDmx275 = String(env.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
      const upstream = await fetch(`${baseDmx275}/api/sync/flyer-plan?tenant=${encodeURIComponent(tenant)}`, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${syncSecret}`,
          "X-DMX-Tenant": tenant,
          "Content-Type": "application/json; charset=utf-8",
          Accept: "application/json",
        },
        body: JSON.stringify(payload),
      });
      const data = await upstream.json().catch(() => null);
      if (!upstream.ok || !data) {
        const msg = data?.error || data?.loi || `Cổng DMX275 từ chối lưu kế hoạch (HTTP ${upstream.status}).`;
        return jsonResponse({ loi: msg }, upstream.status >= 400 ? upstream.status : 502);
      }
      return jsonResponse(data, 200);
    }

    // Gửi thông báo Web Push từ App DMX-V2 sang các thiết bị đã bật thông báo trên Web 275
    if (method === "POST" && path === "/api/dmx/ops/push-broadcast") {
      if (!user.choDungWeb && !user.laAdmin) {
        return jsonResponse({
          loi: `Tài khoản "${user.username}" chưa được Admin cấp quyền dùng Web vệ tinh (DMX275).`,
          code: "WEB_ACCESS_DISABLED",
        }, 403);
      }
      const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
      if (!syncSecret) {
        return jsonResponse({ loi: "Worker chưa cấu hình khóa DMX_SYNC_SECRET để nối với cổng DMX275." }, 503);
      }
      let body;
      try {
        body = await request.json();
      } catch {
        return jsonResponse({ loi: "Dữ liệu thông báo không hợp lệ." }, 400);
      }
      const title = String(body?.title || "").replace(/\s+/g, " ").trim();
      const message = String(body?.message || "").trim();
      if (!message) {
        return jsonResponse({ loi: "Vui lòng nhập nội dung thông báo." }, 400);
      }
      if (message.length > 500) {
        return jsonResponse({ loi: "Nội dung thông báo tối đa 500 ký tự." }, 400);
      }
      const opsTarget = await resolveOpsTargetAccount(env, user, request, url);
      const tenant = opsTarget.tenant;
      const baseDmx275 = String(env.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
      const upstream = await fetch(`${baseDmx275}/api/push/broadcast?tenant=${encodeURIComponent(tenant)}`, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${syncSecret}`,
          "X-DMX-Tenant": tenant,
          "Content-Type": "application/json; charset=utf-8",
          Accept: "application/json",
        },
        body: JSON.stringify({
          title,
          message,
          includeSelf: Boolean(body?.includeSelf ?? true),
          senderName: isRootSuperAdmin(user) ? "Quản lý" : (user.username || "Quản lý"),
        }),
      });
      const data = await upstream.json().catch(() => null);
      if (!upstream.ok || !data) {
        const msg = data?.error || data?.loi || `Cổng DMX275 không gửi được thông báo (HTTP ${upstream.status}).`;
        return jsonResponse({ loi: msg }, upstream.status >= 400 ? upstream.status : 502);
      }
      return jsonResponse(data, 200);
    }

    // Quản lý Bộ PG riêng trên Web vệ tinh của chính tài khoản App (duongnt xem/chỉnh được cụm đang chọn)
    if (path === "/api/dmx/ops/pg-staff" && (method === "GET" || method === "POST" || method === "DELETE")) {
      if (!user.choDungWeb) {
        return jsonResponse({
          loi: `Tài khoản "${user.username}" chưa được Admin cấp quyền dùng Web vệ tinh (DMX275).`,
          code: "WEB_ACCESS_DISABLED",
        }, 403);
      }
      const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
      if (!syncSecret) {
        return jsonResponse({ loi: "Worker chưa cấu hình khóa DMX_SYNC_SECRET để đồng bộ với cổng DMX275." }, 503);
      }
      const opsTarget = await resolveOpsTargetAccount(env, user, request, url);
      const tenant = opsTarget.tenant;
      const baseDmx275 = String(env.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
      const qs = new URLSearchParams({ tenant });
      if (method === "DELETE") {
        const idParam = String(url.searchParams.get("id") || "").trim();
        if (idParam) qs.set("id", idParam);
      }
      const init = {
        method,
        headers: {
          Authorization: `Bearer ${syncSecret}`,
          "X-DMX-Tenant": tenant,
          Accept: "application/json",
        },
      };
      if (method === "POST") {
        init.headers["Content-Type"] = "application/json; charset=utf-8";
        init.body = await request.text();
      }
      const upstream = await fetch(`${baseDmx275}/api/sync/pg-staff?${qs.toString()}`, init);
      const data = await upstream.json().catch(() => null);
      if (!upstream.ok || !data) {
        const msg = data?.error || data?.loi || `Không thể đồng bộ bộ PG lên Web (HTTP ${upstream.status}).`;
        return jsonResponse({ loi: msg }, upstream.status >= 400 ? upstream.status : 502);
      }
      return jsonResponse(data, upstream.status);
    }

    // Quản lý Bộ Nhân viên & Lịch làm việc Nhân viên riêng trên Web vệ tinh của chính tài khoản App
    if (path === "/api/dmx/ops/staff-schedule" && (method === "GET" || method === "POST" || method === "DELETE")) {
      if (!user.choDungWeb) {
        return jsonResponse({
          loi: `Tài khoản "${user.username}" chưa được Admin cấp quyền dùng Web vệ tinh (DMX275).`,
          code: "WEB_ACCESS_DISABLED",
        }, 403);
      }
      const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
      if (!syncSecret) {
        return jsonResponse({ loi: "Worker chưa cấu hình khóa DMX_SYNC_SECRET để đồng bộ với cổng DMX275." }, 503);
      }
      const opsTarget = await resolveOpsTargetAccount(env, user, request, url);
      const tenant = opsTarget.tenant;
      const baseDmx275 = String(env.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
      const qs = new URLSearchParams({ tenant });
      if (method === "DELETE") {
        const weekParam = String(url.searchParams.get("week") || "").trim();
        const nameParam = String(url.searchParams.get("name") || "").trim();
        if (weekParam) qs.set("week", weekParam);
        if (nameParam) qs.set("name", nameParam);
      }
      const init = {
        method,
        headers: {
          Authorization: `Bearer ${syncSecret}`,
          "X-DMX-Tenant": tenant,
          Accept: "application/json",
        },
      };
      if (method === "POST") {
        init.headers["Content-Type"] = "application/json; charset=utf-8";
        init.body = await request.text();
      }
      const upstream = await fetch(`${baseDmx275}/api/sync/staff-schedule?${qs.toString()}`, init);
      const data = await upstream.json().catch(() => null);
      if (!upstream.ok || !data) {
        const msg = data?.error || data?.loi || `Không thể đồng bộ danh sách/lịch Nhân viên lên Web (HTTP ${upstream.status}).`;
        return jsonResponse({ loi: msg }, upstream.status >= 400 ? upstream.status : 502);
      }
      return jsonResponse(data, upstream.status);
    }

    // Quản lý Tài khoản đăng nhập Web (PG / Quản lý PG / NV / Admin) của chính cụm Web vệ tinh
    if (path === "/api/dmx/ops/web-users" && (method === "GET" || method === "POST" || method === "PATCH" || method === "DELETE")) {
      if (!user.choDungWeb) {
        return jsonResponse({
          loi: `Tài khoản "${user.username}" chưa được Admin cấp quyền dùng Web vệ tinh (DMX275).`,
          code: "WEB_ACCESS_DISABLED",
        }, 403);
      }
      const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
      if (!syncSecret) {
        return jsonResponse({ loi: "Worker chưa cấu hình khóa DMX_SYNC_SECRET để đồng bộ với cổng DMX275." }, 503);
      }
      const opsTarget = await resolveOpsTargetAccount(env, user, request, url);
      const tenant = opsTarget.tenant;
      const baseDmx275 = String(env.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
      const qs = new URLSearchParams({ tenant });
      if (method === "DELETE") {
        const idParam = String(url.searchParams.get("id") || "").trim();
        if (idParam) qs.set("id", idParam);
      }
      const init = {
        method,
        headers: {
          Authorization: `Bearer ${syncSecret}`,
          "X-DMX-Tenant": tenant,
          Accept: "application/json",
        },
      };
      if (method === "POST" || method === "PATCH") {
        init.headers["Content-Type"] = "application/json; charset=utf-8";
        init.body = await request.text();
      }
      const upstream = await fetch(`${baseDmx275}/api/sync/web-users?${qs.toString()}`, init);
      const data = await upstream.json().catch(() => null);
      if (!upstream.ok || !data) {
        const msg = data?.error || data?.loi || `Không thể đồng bộ tài khoản Web (HTTP ${upstream.status}).`;
        return jsonResponse({ loi: msg }, upstream.status >= 400 ? upstream.status : 502);
      }
      if (method === "GET" && isRootSuperAdmin(user)) {
        const webSsoUrl = await buildWeb275SuperSsoUrl(env, baseDmx275, tenant);
        if (webSsoUrl) data.webSsoUrl = webSsoUrl;
      }
      return jsonResponse(data, upstream.status);
    }

    if (method === "GET" && path === "/api/dmx/ops/flyer-drafts") {
      const db = getDb(env);
      await ensureFlyerDraftsTable(db);
      const q = isRootSuperAdmin(user)
        ? db.prepare(
            `SELECT id, tieu_de, ghi_chu, so_tuyen, so_buoi, nguoi_gui_id, nguoi_gui_ten, payload_json, trang_thai, duyet_boi, ngay_tao, ngay_cap_nhat
             FROM dmx_flyer_drafts
             ORDER BY CASE WHEN trang_thai = 'pending' THEN 0 ELSE 1 END ASC, ngay_tao DESC
             LIMIT 50`
          )
        : db
            .prepare(
              `SELECT id, tieu_de, ghi_chu, so_tuyen, so_buoi, nguoi_gui_id, nguoi_gui_ten, payload_json, trang_thai, duyet_boi, ngay_tao, ngay_cap_nhat
               FROM dmx_flyer_drafts
               WHERE nguoi_gui_id = ?
               ORDER BY CASE WHEN trang_thai = 'pending' THEN 0 ELSE 1 END ASC, ngay_tao DESC
               LIMIT 25`
            )
            .bind(user.id);
      const { results } = await q.all();
      const drafts = (results || []).map((r) => ({
        id: String(r.id),
        tieuDe: String(r.tieu_de || ""),
        ghiChu: String(r.ghi_chu || ""),
        soTuyen: Number(r.so_tuyen || 0),
        soBuoi: Number(r.so_buoi || 0),
        nguoiGuiTen: String(r.nguoi_gui_ten || ""),
        trangThai: String(r.trang_thai || "pending"),
        duyetBoi: String(r.duyet_boi || ""),
        ngayTao: formatIsoDateVN(r.ngay_tao),
        ngayTaoIso: String(r.ngay_tao || ""),
        payloadJson: String(r.payload_json || ""),
      }));
      return jsonResponse({
        drafts,
        choChotTuyenToRoi: Boolean(user.choDungWeb),
        nguoiChotTuyen: user.username,
      });
    }

    if (method === "POST" && path === "/api/dmx/ops/flyer-drafts") {
      const db = getDb(env);
      await ensureFlyerDraftsTable(db);
      const rawText = await request.text();
      if (!rawText || rawText.length > 512 * 1024) {
        return jsonResponse({ loi: "Dữ liệu bản nháp không hợp lệ hoặc quá lớn (tối đa 512KB)." }, 400);
      }
      let body;
      try {
        body = JSON.parse(rawText);
      } catch {
        return jsonResponse({ loi: "JSON bản nháp không hợp lệ." }, 400);
      }
      const planPayload = body?.payload && typeof body.payload === "object" ? body.payload : body;
      if (!planPayload || (!Array.isArray(planPayload.cacTuyen) && !Array.isArray(planPayload.cacPhanCong))) {
        return jsonResponse({ loi: "Bản nháp thiếu danh sách tuyến hoặc lịch phân công." }, 400);
      }
      const soTuyen = Array.isArray(planPayload.cacTuyen) ? planPayload.cacTuyen.length : 0;
      const soBuoi = Array.isArray(planPayload.cacPhanCong) ? planPayload.cacPhanCong.length : 0;
      const tieuDe = String(body?.tieuDe || body?.tieu_de || `Bản nháp ${soTuyen} tuyến (${user.username})`).trim().slice(0, 120);
      const ghiChu = String(body?.ghiChu || body?.ghi_chu || "").trim().slice(0, 400);
      const draftId = crypto.randomUUID();
      const isoNow = new Date().toISOString();
      const storedPayload = {
        ...planPayload,
        draftBy: user.username,
        draftSavedAt: isoNow,
      };
      await db
        .prepare(
          `INSERT INTO dmx_flyer_drafts (id, tieu_de, ghi_chu, so_tuyen, so_buoi, nguoi_gui_id, nguoi_gui_ten, payload_json, trang_thai, duyet_boi, ngay_tao, ngay_cap_nhat)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'pending', '', ?, ?)`
        )
        .bind(draftId, tieuDe, ghiChu, soTuyen, soBuoi, user.id, user.username, JSON.stringify(storedPayload), isoNow, isoNow)
        .run();
      await db
        .prepare(
          `DELETE FROM dmx_flyer_drafts
           WHERE nguoi_gui_id = ?
             AND id NOT IN (SELECT id FROM dmx_flyer_drafts WHERE nguoi_gui_id = ? ORDER BY ngay_tao DESC LIMIT 25)`
        )
        .bind(user.id, user.id)
        .run()
        .catch(() => {});
      const nguoiChot = await layNguoiChotTuyenHienTai(db);
      return jsonResponse({
        ok: true,
        draftId,
        tieuDe,
        soTuyen,
        soBuoi,
        nguoiChotTuyen: nguoiChot,
        ngayTao: formatIsoDateVN(isoNow),
      }, 201);
    }

    if (method === "POST" && path === "/api/dmx/ops/flyer-drafts/approve") {
      const db = getDb(env);
      if (!user.choDungWeb) {
        return jsonResponse({
          loi: `Tài khoản "${user.username}" chưa được Admin cấp quyền dùng Web vệ tinh (DMX275).`,
          code: "WEB_ACCESS_DISABLED",
        }, 403);
      }
      const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
      if (!syncSecret) {
        return jsonResponse({ loi: "Worker chưa cấu hình khóa DMX_SYNC_SECRET để đồng bộ với cổng DMX275." }, 503);
      }
      await ensureFlyerDraftsTable(db);
      const body = await request.json().catch(() => ({}));
      const draftId = String(body?.draft_id || body?.id || "").trim();
      if (!draftId) {
        return jsonResponse({ loi: "Thiếu mã bản nháp cần duyệt." }, 400);
      }
      const draftRow = isRootSuperAdmin(user)
        ? await db
            .prepare("SELECT id, tieu_de, nguoi_gui_id, nguoi_gui_ten, payload_json FROM dmx_flyer_drafts WHERE id = ? LIMIT 1")
            .bind(draftId)
            .first()
        : await db
            .prepare("SELECT id, tieu_de, nguoi_gui_id, nguoi_gui_ten, payload_json FROM dmx_flyer_drafts WHERE id = ? AND nguoi_gui_id = ? LIMIT 1")
            .bind(draftId, user.id)
            .first();
      if (!draftRow?.id) {
        return jsonResponse({ loi: "Không tìm thấy bản nháp hoặc bản nháp đã bị xóa." }, 404);
      }
      let parsedPayload;
      try {
        parsedPayload = JSON.parse(String(draftRow.payload_json || "{}"));
      } catch {
        return jsonResponse({ loi: "Nội dung bản nháp bị lỗi JSON." }, 400);
      }
      const tenant = isRootSuperAdmin(user)
        ? normalizeWebTenantId(draftRow.nguoi_gui_ten || (await resolveOpsTargetAccount(env, user, request, url)).tenant)
        : normalizeWebTenantId(user.username);
      const approverLabel = isRootSuperAdmin(user) ? "Admin" : user.username;
      const publishPayload = {
        ...parsedPayload,
        tenantId: tenant,
        updatedBy: approverLabel,
        approvedFrom: String(draftRow.nguoi_gui_ten || ""),
        approvedDraftId: String(draftRow.id),
      };
      const baseDmx275 = String(env.DMX275_URL || DEFAULT_DMX275_URL).trim().replace(/\/+$/, "");
      const upstream = await fetch(`${baseDmx275}/api/sync/flyer-plan?tenant=${encodeURIComponent(tenant)}`, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${syncSecret}`,
          "X-DMX-Tenant": tenant,
          "Content-Type": "application/json; charset=utf-8",
          Accept: "application/json",
        },
        body: JSON.stringify(publishPayload),
      });
      const upData = await upstream.json().catch(() => null);
      if (!upstream.ok || !upData) {
        const msg = upData?.error || upData?.loi || `Cổng DMX275 từ chối áp dụng bản nháp (HTTP ${upstream.status}).`;
        return jsonResponse({ loi: msg }, upstream.status >= 400 ? upstream.status : 502);
      }
      const isoNow = new Date().toISOString();
      await db
        .prepare("UPDATE dmx_flyer_drafts SET trang_thai = 'approved', duyet_boi = ?, ngay_cap_nhat = ? WHERE id = ?")
        .bind(approverLabel, isoNow, draftId)
        .run();
      return jsonResponse({
        ok: true,
        capNhatLuc: upData.capNhatLuc || isoNow,
        draftId,
        nguoiGuiTen: String(draftRow.nguoi_gui_ten || ""),
      }, 200);
    }

    if (method === "DELETE" && path === "/api/dmx/ops/flyer-drafts") {
      const db = getDb(env);
      await ensureFlyerDraftsTable(db);
      const draftId = String(url.searchParams.get("id") || "").trim();
      if (!draftId) {
        return jsonResponse({ loi: "Thiếu mã bản nháp cần xóa." }, 400);
      }
      const existingDraft = await db
        .prepare("SELECT id, nguoi_gui_id FROM dmx_flyer_drafts WHERE id = ? LIMIT 1")
        .bind(draftId)
        .first();
      if (!existingDraft?.id) {
        return jsonResponse({ loi: "Không tìm thấy bản nháp." }, 404);
      }
      if (!isRootSuperAdmin(user) && String(existingDraft.nguoi_gui_id) !== user.id) {
        return jsonResponse({ loi: "Bạn chỉ có thể xóa bản nháp do chính mình gửi." }, 403);
      }
      await db.prepare("DELETE FROM dmx_flyer_drafts WHERE id = ?").bind(draftId).run();
      return jsonResponse({ ok: true });
    }

    // --- 2c. QUÉT ẢNH GEMINI QUA VPS (CÁCH LY TUYỆT ĐỐI THEO user.id) ---
    if (path.startsWith("/api/dmx/scan-jobs")) {
      const db = getDb(env);
      await ensureScanJobsTable(db);
      const nowIso = new Date().toISOString();

      if (method === "POST" && path === "/api/dmx/scan-jobs") {
        const body = await request.json().catch(() => ({}));
        const sieuThiId = String(body?.sieu_thi_id || "").trim();
        const ngay = String(body?.ngay || "").trim();
        const cheDo = String(body?.che_do || "luy_ke").trim();
        const preferredModel = String(body?.preferred_model || "auto").trim();
        const apiKeys = Array.isArray(body?.api_keys)
          ? body.api_keys.map((k) => String(k || "").trim()).filter(Boolean).slice(0, 5)
          : [];
        if (!sieuThiId || !/^\d{4}-\d{2}-\d{2}$/.test(ngay)) {
          return jsonResponse({ loi: "Thiếu thông tin siêu thị hoặc ngày báo cáo không hợp lệ (YYYY-MM-DD)." }, 400);
        }
        const access = await resolveStoreAccess(env, user, sieuThiId);
        if (!access) {
          return jsonResponse({ loi: "Không tìm thấy siêu thị hợp lệ thuộc quyền của bạn." }, 403);
        }
        if (apiKeys.length === 0) {
          return jsonResponse({ loi: "Tài khoản chưa nhập Gemini API Key trong Cài đặt." }, 400);
        }
        const jobId = crypto.randomUUID();
        await db
          .prepare(
            `INSERT INTO dmx_scan_jobs
              (id, nguoi_dung_id, sieu_thi_id, ngay, che_do, so_anh, image_keys_json, api_keys_json, preferred_model, status, tom_tat, ket_qua_json, loi, da_xem, ngay_tao, ngay_cap_nhat)
             VALUES (?, ?, ?, ?, ?, 0, '[]', ?, ?, 'uploading', '', '', '', 0, ?, ?)`
          )
          .bind(jobId, access.ownerUserId, access.sieuThiId, ngay, cheDo, JSON.stringify(apiKeys), preferredModel, nowIso, nowIso)
          .run();
        return jsonResponse({ ok: true, id: jobId });
      }

      if (method === "POST" && path === "/api/dmx/scan-jobs/upload-image") {
        if (!env.R2_IMAGES) {
          return jsonResponse({ loi: "Chưa cấu hình R2 lưu ảnh tạm." }, 500);
        }
        const jobId = String(url.searchParams.get("job_id") || "").trim();
        const idx = Math.max(0, Math.floor(Number(url.searchParams.get("idx") || 0) || 0));
        if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
        if (idx >= 25) return jsonResponse({ loi: "Vượt quá giới hạn tối đa 25 ảnh cho mỗi phiên quét." }, 400);

        const job = await db
          .prepare("SELECT id, nguoi_dung_id, image_keys_json, status FROM dmx_scan_jobs WHERE id = ? LIMIT 1")
          .bind(jobId)
          .first();
        if (!job?.id || (String(job.nguoi_dung_id) !== user.id && !isRootSuperAdmin(user))) {
          return jsonResponse({ loi: "Không tìm thấy phiên quét của bạn." }, 404);
        }
        if (String(job.status || "") !== "uploading") {
          return jsonResponse({ loi: "Phiên quét đã gửi hoặc đã kết thúc, không thể tải thêm ảnh." }, 409);
        }

        const contentLen = Number(request.headers.get("Content-Length") || 0);
        if (contentLen > 10 * 1024 * 1024) {
          return jsonResponse({ loi: "Ảnh vượt quá dung lượng tối đa 10MB." }, 413);
        }
        const bytes = await request.arrayBuffer();
        if (!bytes || bytes.byteLength === 0) {
          return jsonResponse({ loi: "Dữ liệu ảnh trống." }, 400);
        }
        if (bytes.byteLength > 10 * 1024 * 1024) {
          return jsonResponse({ loi: "Ảnh vượt quá dung lượng tối đa 10MB." }, 413);
        }
        if (!isAllowedImageBytes(bytes)) {
          return jsonResponse({ loi: "Định dạng ảnh không hợp lệ (chỉ hỗ trợ JPG, PNG, WebP)." }, 415);
        }

        let keys = [];
        try { keys = JSON.parse(String(job.image_keys_json || "[]")); } catch {}
        if (!Array.isArray(keys)) keys = [];

        const b = new Uint8Array(bytes);
        const isPng = b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47;
        const isWebp = b.length >= 12 && b[0] === 0x52 && b[1] === 0x49 && b[8] === 0x57 && b[9] === 0x45;
        const contentType = isPng ? "image/png" : isWebp ? "image/webp" : "image/jpeg";
        const ext = isPng ? "png" : isWebp ? "webp" : "jpg";
        const r2Key = `scan-tmp/${String(job.nguoi_dung_id)}/${jobId}/${idx}.${ext}`;
        if (!keys.includes(r2Key) && keys.length >= 25) {
          return jsonResponse({ loi: "Vượt quá giới hạn tối đa 25 ảnh cho mỗi phiên quét." }, 400);
        }
        await env.R2_IMAGES.put(r2Key, bytes, { httpMetadata: { contentType } });

        if (!keys.includes(r2Key)) keys.push(r2Key);
        await db
          .prepare("UPDATE dmx_scan_jobs SET image_keys_json = ?, so_anh = ?, ngay_cap_nhat = ? WHERE id = ?")
          .bind(JSON.stringify(keys), keys.length, nowIso, jobId)
          .run();
        return jsonResponse({ ok: true, key: r2Key, count: keys.length });
      }

      if (method === "POST" && path === "/api/dmx/scan-jobs/submit") {
        const body = await request.json().catch(() => ({}));
        const jobId = String(body?.job_id || "").trim();
        if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
        const job = await db
          .prepare("SELECT id, nguoi_dung_id, so_anh FROM dmx_scan_jobs WHERE id = ? LIMIT 1")
          .bind(jobId)
          .first();
        if (!job?.id || String(job.nguoi_dung_id) !== user.id) {
          return jsonResponse({ loi: "Không tìm thấy phiên quét của bạn." }, 404);
        }
        await db
          .prepare("UPDATE dmx_scan_jobs SET status = 'pending', ngay_cap_nhat = ? WHERE id = ?")
          .bind(nowIso, jobId)
          .run();
        return jsonResponse({ ok: true, id: jobId, so_anh: Number(job.so_anh || 0) });
      }

      if (method === "GET" && path === "/api/dmx/scan-jobs/latest-unread") {
        const [unread, activeRow] = await Promise.all([
          db
            .prepare(
              `SELECT id, sieu_thi_id, ngay, che_do, so_anh, status, tom_tat, ket_qua_json, loi, ngay_tao, ngay_cap_nhat
               FROM dmx_scan_jobs
               WHERE nguoi_dung_id = ? AND da_xem = 0 AND status IN ('done', 'error')
               ORDER BY ngay_cap_nhat DESC LIMIT 1`
            )
            .bind(user.id)
            .first(),
          db
            .prepare(
              `SELECT COUNT(*) AS cnt FROM dmx_scan_jobs
               WHERE nguoi_dung_id = ? AND status IN ('pending', 'processing')`
            )
            .bind(user.id)
            .first(),
        ]);
        return jsonResponse({
          job: unread || null,
          pending_count: Number(activeRow?.cnt || 0),
        });
      }

      if (method === "POST" && path === "/api/dmx/scan-jobs/ack") {
        const body = await request.json().catch(() => ({}));
        const jobId = String(body?.job_id || "").trim();
        if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
        await db
          .prepare("UPDATE dmx_scan_jobs SET da_xem = 1, ket_qua_json = '', ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?")
          .bind(nowIso, jobId, user.id)
          .run();
        return jsonResponse({ ok: true });
      }
    }

    // --- 2D. BẢN TIN SÁNG 07:30 & HÀNG ĐỢI BÁO CÁO AI TRÊN VPS ---
    if (path === "/api/dmx/morning-briefing" && method === "GET") {
      const ngayParam = String(url.searchParams.get("ngay") || "").trim();
      const autoParam = url.searchParams.get("auto") === "1";
      const data = await layBanTinSangHienTai(env, { ngay: ngayParam, autoGenerate: autoParam, tenantId: user.username });
      return jsonResponse({ ok: true, ...data });
    }

      if (method === "POST" && path === "/api/dmx/morning-briefing/generate") {
        const enq = await enqueueAiReportJob(env, {
          loai: "morning_briefing",
          requesterUserId: user.id,
          tenantId: user.username,
          sourceClient: "ios_app",
          force: true,
          notifyPush: false,
        });
      const vnNow = layGioVietNam();
      return jsonResponse({
        ok: true,
        queued: true,
        job: enq.job,
        ngay_hom_nay: vnNow.ngay,
      });
    }

    if (path.startsWith("/api/dmx/ai-reports/")) {
      const db = getDb(env);
      await ensureAiReportJobsTable(db);
      const nowIso = new Date().toISOString();

      if (method === "POST" && path === "/api/dmx/ai-reports/enqueue") {
        const body = await request.json().catch(() => ({}));
        const loai = body?.loai === "morning_briefing" ? "morning_briefing" : "secretary";
        let ownerUid = user.id;
        let sid = "";
        let tenST = String(body?.ten_sieu_thi || "").trim();
        if (loai === "secretary") {
          const reqSid = String(body?.sieu_thi_id || request.headers.get("x-dmx-store-id") || "").trim();
          const access = await resolveStoreAccess(env, user, reqSid);
          if (!access) return jsonResponse({ loi: "Không tìm thấy siêu thị hợp lệ." }, 404);
          ownerUid = access.ownerUserId;
          sid = access.sieuThiId;
        }
        const enq = await enqueueAiReportJob(env, {
          loai,
          nguoiDungId: ownerUid,
          requesterUserId: user.id,
          tenantId: user.username,
          sourceClient: "ios_app",
          sieuThiId: sid,
          tenSieuThi: tenST,
          ngay: String(body?.ngay || "").trim(),
          fingerprint: String(body?.fingerprint || "").trim(),
          summary: body?.summary && typeof body.summary === "object" ? body.summary : null,
          preferredModel: String(body?.preferred_model || "auto"),
          force: Boolean(body?.force),
          notifyPush: false,
        });
        return jsonResponse({
          ok: true,
          queued: !enq.cached,
          cached: Boolean(enq.cached),
          job: enq.job,
        });
      }

      if (method === "GET" && path === "/api/dmx/ai-reports/status") {
        const jobId = String(url.searchParams.get("job_id") || "").trim();
        if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
        const row = await db.prepare("SELECT * FROM dmx_ai_report_jobs WHERE id = ? LIMIT 1").bind(jobId).first();
        if (!row?.id) return jsonResponse({ ok: true, job: null });
        const canRead =
          user.laAdmin ||
          String(row.loai) === "morning_briefing" ||
          String(row.nguoi_dung_id) === user.id ||
          String(row.requester_user_id) === user.id;
        if (!canRead) return jsonResponse({ loi: "Không có quyền xem phiên báo cáo này." }, 403);
        return jsonResponse({ ok: true, job: serializeAiReportJobPublic(row) });
      }

      if (method === "GET" && path === "/api/dmx/ai-reports/latest") {
        const loai = url.searchParams.get("loai") === "morning_briefing" ? "morning_briefing" : "secretary";
        const ngayParam = String(url.searchParams.get("ngay") || layGioVietNam().ngay).trim();
        const activeCutoff = new Date(Date.now() - 3 * 60 * 1000).toISOString();
        if (loai === "morning_briefing") {
          const data = await layBanTinSangHienTai(env, { ngay: ngayParam, autoGenerate: false, tenantId: user.username });
          return jsonResponse({ ok: true, ...data });
        }
        const reqSid = String(url.searchParams.get("sieu_thi_id") || request.headers.get("x-dmx-store-id") || "").trim();
        const access = await resolveStoreAccess(env, user, reqSid);
        if (!access) return jsonResponse({ ok: true, latest_done: null, active_job: null });

        const [doneRow, activeRow] = await Promise.all([
          db
            .prepare(
              `SELECT * FROM dmx_ai_report_jobs
               WHERE loai = 'secretary' AND nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ?
                 AND status = 'done' AND noi_dung <> ''
               ORDER BY ngay_cap_nhat DESC LIMIT 1`
            )
            .bind(access.ownerUserId, access.sieuThiId, ngayParam)
            .first(),
          db
            .prepare(
              `SELECT * FROM dmx_ai_report_jobs
               WHERE loai = 'secretary' AND nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ?
                 AND status IN ('pending', 'processing') AND ngay_cap_nhat >= ?
               ORDER BY ngay_tao DESC LIMIT 1`
            )
            .bind(access.ownerUserId, access.sieuThiId, ngayParam, activeCutoff)
            .first(),
        ]);
        return jsonResponse({
          ok: true,
          latest_done: serializeAiReportJobPublic(doneRow),
          active_job: serializeAiReportJobPublic(activeRow),
        });
      }

      if (method === "GET" && path === "/api/dmx/ai-reports/latest-unread") {
        const activeCutoff = new Date(Date.now() - 3 * 60 * 1000).toISOString();
        const [unread, activeCnt] = await Promise.all([
          db
            .prepare(
              `SELECT * FROM dmx_ai_report_jobs
               WHERE loai = 'secretary' AND (requester_user_id = ? OR nguoi_dung_id = ?) AND da_xem = 0 AND status IN ('done', 'error')
               ORDER BY ngay_cap_nhat DESC LIMIT 1`
            )
            .bind(user.id, user.id)
            .first(),
          db
            .prepare(
              `SELECT COUNT(*) AS cnt FROM dmx_ai_report_jobs
               WHERE (requester_user_id = ? OR nguoi_dung_id = ? OR loai = 'morning_briefing')
                 AND status IN ('pending', 'processing') AND ngay_cap_nhat >= ?`
            )
            .bind(user.id, user.id, activeCutoff)
            .first(),
        ]);
        return jsonResponse({
          ok: true,
          job: serializeAiReportJobPublic(unread),
          pending_count: Number(activeCnt?.cnt || 0),
        });
      }

      if (method === "POST" && path === "/api/dmx/ai-reports/ack") {
        const body = await request.json().catch(() => ({}));
        const jobId = String(body?.job_id || "").trim();
        if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
        await db
          .prepare("UPDATE dmx_ai_report_jobs SET da_xem = 1, ngay_cap_nhat = ? WHERE id = ? AND (requester_user_id = ? OR nguoi_dung_id = ? OR ? = 1)")
          .bind(nowIso, jobId, user.id, user.id, isRootSuperAdmin(user) ? 1 : 0)
          .run();
        return jsonResponse({ ok: true });
      }
    }

    // --- 3. ADMIN USER MANAGEMENT ROUTES (CHỈ ADMIN ĐƯỢC XÁC MINH PHÍA SERVER - D1) ---

    if (path.startsWith("/api/dmx/admin/")) {
      if (!user.laAdmin) {
        return jsonResponse({ loi: "Chỉ tài khoản Admin mới có quyền thực hiện thao tác này." }, 403);
      }
      const db = getDb(env);

      if (method === "GET" && path === "/api/dmx/admin/users") {
        await ensureUserGiaoViecColumn(db);
        const [{ results }, thongKeDuLieu] = await Promise.all([
          db
            .prepare("SELECT id, username, email, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, COALESCE(cho_giao_viec, 0) AS cho_giao_viec, is_active, created_at, last_sign_in_at FROM dmx_users WHERE is_active = 1 AND lower(username) <> ?")
            .bind(DMX_ROOT_ADMIN)
            .all(),
          layThongKePhatSinhDuLieuTheoUser(db),
        ]);
        const users = (results || [])
          .map(u => {
            const idStr = String(u.id);
            const ten = String(u.username || "").trim().toLowerCase();
            const tkDl = thongKeDuLieu.get(idStr);
            const lastDataIso = tkDl?.lastTs || "";
            return {
              id: idStr,
              tenDangNhap: ten,
              email: String(u.email || `${ten}${DMX_EMAIL_SUFFIX}`),
              laAdmin: Number(u.la_admin) === 1,
              choDungBot: isUserBotAllowed(u),
              choXemThiDuaTinh: isUserThiDuaTinhAllowed(u),
              choXemDonHangXa: isUserDonHangXaAllowed(u),
              choChotTuyenToRoi: isUserChotTuyenAllowed(u),
              choDungWeb: isUserWebAllowed(u),
              choGiaoViec: isUserGiaoViecAllowed(u),
              ngayTao: formatIsoDateVN(u.created_at),
              dangNhapCuoi: formatIsoDateVN(u.last_sign_in_at),
              duLieuGanNhat: formatIsoDateVN(lastDataIso),
              duLieuGanNhatIso: lastDataIso,
              soNgayDuLieu: Number(tkDl?.dayCount || 0),
            };
          })
          .filter(u => u.tenDangNhap && !isRootSuperAdmin(u.tenDangNhap))
          .sort((a, b) => {
            if (a.laAdmin !== b.laAdmin) return a.laAdmin ? -1 : 1;
            return a.tenDangNhap.localeCompare(b.tenDangNhap, "vi");
          });
        return jsonResponse({ users });
      }

      if (method === "POST" && path === "/api/dmx/admin/users") {
        const body = await request.json().catch(() => ({}));
        const tenChuan = normalizeDmxUsername(body?.ten_dang_nhap);
        const matKhau = String(body?.mat_khau || "");
        if (!/^[a-z0-9][a-z0-9._-]{2,39}$/.test(tenChuan)) {
          return jsonResponse({ loi: "Tên đăng nhập gồm 3–40 ký tự: chữ thường, số, dấu chấm, gạch ngang hoặc gạch dưới." }, 400);
        }
        if (matKhau.length < 6) {
          return jsonResponse({ loi: "Mật khẩu cần có ít nhất 6 ký tự." }, 400);
        }
        if (isRootSuperAdmin(tenChuan) && !isRootSuperAdmin(user)) {
          return jsonResponse({ loi: "Tên đăng nhập này đã được hệ thống bảo lưu." }, 409);
        }
        const exists = await db
          .prepare("SELECT id FROM dmx_users WHERE username = ? LIMIT 1")
          .bind(tenChuan)
          .first();
        if (exists?.id) {
          return jsonResponse({ loi: isRootSuperAdmin(tenChuan) ? "Tên đăng nhập này đã được hệ thống bảo lưu." : `Tên đăng nhập "${tenChuan}" đã tồn tại.` }, 409);
        }
        const email = `${tenChuan}${DMX_EMAIL_SUFFIX}`;
        const quyenAdmin = tenChuan === DMX_ROOT_ADMIN ? true : Boolean(body?.la_admin);
        const choDungBot = tenChuan === DMX_ROOT_ADMIN
          ? true
          : typeof body?.cho_dung_bot === "boolean"
            ? body.cho_dung_bot
            : quyenAdmin;
        const choXemThiDuaTinh = tenChuan === DMX_ROOT_ADMIN
          ? true
          : typeof body?.cho_xem_thi_dua_tinh === "boolean"
            ? body.cho_xem_thi_dua_tinh
            : quyenAdmin;
        const choXemDonHangXa = tenChuan === DMX_ROOT_ADMIN
          ? true
          : typeof body?.cho_xem_don_hang_xa === "boolean"
            ? body.cho_xem_don_hang_xa
            : quyenAdmin;
        const choDungWeb = tenChuan === DMX_ROOT_ADMIN
          ? true
          : typeof body?.cho_dung_web === "boolean"
            ? body.cho_dung_web
            : false;
        const newId = crypto.randomUUID();
        const storeId = crypto.randomUUID();
        const isoNow = new Date().toISOString();
        const salt = generateSaltHex(16);
        const hash = await hashPassword(matKhau, salt);

        const batchStmts = [
          db
            .prepare(
              `INSERT INTO dmx_users (id, username, email, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version, created_at, last_sign_in_at)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, 1, 1, ?, '')`
            )
            .bind(newId, tenChuan, email, hash, salt, quyenAdmin ? 1 : 0, choDungBot ? 1 : 0, choXemThiDuaTinh ? 1 : 0, choXemDonHangXa ? 1 : 0, choDungWeb ? 1 : 0, isoNow),
          db
            .prepare(
              `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
               VALUES (?, ?, 'MAC_DINH', 'Siêu thị mặc định', '{}', ?, ?)`
            )
            .bind(storeId, newId, isoNow, isoNow),
          db
            .prepare(
              `INSERT INTO dmx_ho_so (nguoi_dung_id, ten_dang_nhap, cai_dat, sieu_thi_dang_chon, ngay_tao, ngay_cap_nhat)
               VALUES (?, ?, '{}', ?, ?, ?)`
            )
            .bind(newId, tenChuan, storeId, isoNow, isoNow),
        ];
        if (choDungBot) {
          batchStmts.push(prepareBumpSyncMetaStmt(db, { data: true, isoNow }));
        }
        await db.batch(batchStmts);
        if (choDungWeb) {
          await syncWebOwnerAccount(env, {
            username: tenChuan,
            passwordHash: hash,
            salt,
            isActive: true,
            syncPassword: true,
          });
        }

        return jsonResponse(
          {
            user: {
              id: newId,
              tenDangNhap: tenChuan,
              email,
              laAdmin: quyenAdmin,
              choDungBot,
              choXemThiDuaTinh,
              choXemDonHangXa,
              choChotTuyenToRoi: false,
              choDungWeb,
              ngayTao: formatIsoDateVN(isoNow),
              dangNhapCuoi: "--",
              duLieuGanNhat: "--",
              duLieuGanNhatIso: "",
              soNgayDuLieu: 0,
            },
          },
          201
        );
      }

      if (method === "PATCH" && path === "/api/dmx/admin/users") {
        const body = await request.json().catch(() => ({}));
        const targetId = String(body?.user_id || "").trim();
        if (!/^[0-9a-f-]{36}$/i.test(targetId)) {
          return jsonResponse({ loi: "Mã tài khoản không hợp lệ." }, 400);
        }
        const existing = await db
          .prepare("SELECT id, username, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web FROM dmx_users WHERE id = ? LIMIT 1")
          .bind(targetId)
          .first();
        if (!existing?.id) {
          return jsonResponse({ loi: "Không tìm thấy tài khoản DMX." }, 404);
        }
        const targetUsername = String(existing.username || "").trim().toLowerCase();
        const isTargetRoot = targetUsername === DMX_ROOT_ADMIN;
        if (isTargetRoot && !isRootSuperAdmin(user)) {
          return jsonResponse({ loi: "Không tìm thấy tài khoản DMX." }, 404);
        }
        let latestHash = String(existing.password_hash || "");
        let latestSalt = String(existing.salt || "");
        let passwordChanged = false;

        if (typeof body?.mat_khau_moi === "string" && body.mat_khau_moi.length > 0) {
          if (body.mat_khau_moi.length < 6) {
            return jsonResponse({ loi: "Mật khẩu mới cần có ít nhất 6 ký tự." }, 400);
          }
          if (isTargetRoot && user.username !== DMX_ROOT_ADMIN) {
            return jsonResponse({ loi: `Không thể đổi mật khẩu của Admin gốc "${DMX_ROOT_ADMIN}".` }, 403);
          }
          const salt = generateSaltHex(16);
          const hash = await hashPassword(body.mat_khau_moi, salt);
          latestHash = hash;
          latestSalt = salt;
          passwordChanged = true;
          await db
            .prepare("UPDATE dmx_users SET password_hash = ?, salt = ?, token_version = COALESCE(token_version, 1) + 1 WHERE id = ?")
            .bind(hash, salt, targetId)
            .run();
        }
        let botPermissionChanged = false;
        if (typeof body?.la_admin === "boolean") {
          if (isTargetRoot && !body.la_admin) {
            return jsonResponse({ loi: `Tài khoản "${DMX_ROOT_ADMIN}" là Admin gốc, không thể gỡ quyền Admin.` }, 400);
          }
          const quyenMoi = isTargetRoot ? 1 : body.la_admin ? 1 : 0;
          const setCols = ["la_admin = ?"];
          const setVals = [quyenMoi];
          if (quyenMoi === 1 && typeof body?.cho_dung_bot !== "boolean" && Number(existing.cho_dung_bot || 0) !== 1) {
            setCols.push("cho_dung_bot = 1");
            botPermissionChanged = true;
          }
          if (typeof body?.cho_xem_thi_dua_tinh !== "boolean") {
            setCols.push("cho_xem_thi_dua_tinh = ?");
            setVals.push(quyenMoi);
          }
          if (typeof body?.cho_xem_don_hang_xa !== "boolean") {
            setCols.push("cho_xem_don_hang_xa = ?");
            setVals.push(quyenMoi);
          }
          setVals.push(targetId);
          await db.prepare(`UPDATE dmx_users SET ${setCols.join(", ")} WHERE id = ?`).bind(...setVals).run();
        }
        if (typeof body?.cho_dung_bot === "boolean") {
          if (isTargetRoot && !body.cho_dung_bot) {
            return jsonResponse({ loi: `Tài khoản "${DMX_ROOT_ADMIN}" là Admin gốc, không thể tắt quyền dùng Bot LINE.` }, 400);
          }
          const botMoi = isTargetRoot ? 1 : body.cho_dung_bot ? 1 : 0;
          await db.prepare("UPDATE dmx_users SET cho_dung_bot = ? WHERE id = ?").bind(botMoi, targetId).run();
          botPermissionChanged = true;
        }
        if (typeof body?.cho_xem_thi_dua_tinh === "boolean") {
          if (isTargetRoot && !body.cho_xem_thi_dua_tinh) {
            return jsonResponse({ loi: `Tài khoản "${DMX_ROOT_ADMIN}" là Admin gốc, không thể tắt tab Thi đua Tỉnh (VTB).` }, 400);
          }
          const quyenThiDua = isTargetRoot ? 1 : body.cho_xem_thi_dua_tinh ? 1 : 0;
          await db.prepare("UPDATE dmx_users SET cho_xem_thi_dua_tinh = ? WHERE id = ?").bind(quyenThiDua, targetId).run();
        }
        if (typeof body?.cho_xem_don_hang_xa === "boolean") {
          if (isTargetRoot && !body.cho_xem_don_hang_xa) {
            return jsonResponse({ loi: `Tài khoản "${DMX_ROOT_ADMIN}" là Admin gốc, không thể tắt tab Đơn hàng theo Xã.` }, 400);
          }
          const quyenDonHang = isTargetRoot ? 1 : body.cho_xem_don_hang_xa ? 1 : 0;
          await db.prepare("UPDATE dmx_users SET cho_xem_don_hang_xa = ? WHERE id = ?").bind(quyenDonHang, targetId).run();
        }
        let webPermissionChanged = false;
        let finalWebAllowed = isTargetRoot || Number(existing.cho_dung_web || 0) === 1;
        if (typeof body?.cho_dung_web === "boolean") {
          if (isTargetRoot && !body.cho_dung_web) {
            return jsonResponse({ loi: `Tài khoản "${DMX_ROOT_ADMIN}" là Admin gốc, không thể tắt quyền dùng Web vệ tinh.` }, 400);
          }
          const quyenWeb = isTargetRoot ? 1 : body.cho_dung_web ? 1 : 0;
          finalWebAllowed = quyenWeb === 1;
          webPermissionChanged = true;
          await db.prepare("UPDATE dmx_users SET cho_dung_web = ? WHERE id = ?").bind(quyenWeb, targetId).run();
        }
        if (webPermissionChanged || (passwordChanged && finalWebAllowed)) {
          await syncWebOwnerAccount(env, {
            username: targetUsername,
            passwordHash: latestHash,
            salt: latestSalt,
            isActive: finalWebAllowed,
            syncPassword: passwordChanged,
          });
        }
        if (typeof body?.cho_giao_viec === "boolean") {
          await ensureUserGiaoViecColumn(db);
          const quyenGV = isTargetRoot ? 1 : body.cho_giao_viec ? 1 : 0;
          await db.prepare("UPDATE dmx_users SET cho_giao_viec = ? WHERE id = ?").bind(quyenGV, targetId).run();
        }
        if (typeof body?.cho_chot_tuyen_to_roi === "boolean") {
          if (body.cho_chot_tuyen_to_roi) {
            // Độc quyền: chỉ 1 tài khoản duy nhất giữ quyền Chốt tuyến chính thức tại một thời điểm
            await db.batch([
              db.prepare("UPDATE dmx_users SET cho_chot_tuyen_to_roi = 0"),
              db.prepare("UPDATE dmx_users SET cho_chot_tuyen_to_roi = 1 WHERE id = ?").bind(targetId),
            ]);
          } else {
            return jsonResponse({
              loi: "Hệ thống cần đúng 1 người giữ quyền Chốt tuyến chính thức. Hãy chọn tài khoản khác và bấm “Giao quyền Chốt tuyến” để chuyển quyền.",
            }, 400);
          }
        }
        if (botPermissionChanged) {
          await bumpSyncMeta(db, { data: true, sched: true });
        }
        return jsonResponse({ ok: true });
      }

      if (method === "DELETE" && path === "/api/dmx/admin/users") {
        const targetId = String(url.searchParams.get("user_id") || "").trim();
        if (!/^[0-9a-f-]{36}$/i.test(targetId)) {
          return jsonResponse({ loi: "Mã tài khoản không hợp lệ." }, 400);
        }
        const existing = await db
          .prepare("SELECT id, username FROM dmx_users WHERE id = ? LIMIT 1")
          .bind(targetId)
          .first();
        if (!existing?.id) {
          return jsonResponse({ loi: "Không tìm thấy tài khoản DMX." }, 404);
        }
        if (String(existing.username || "").trim().toLowerCase() === DMX_ROOT_ADMIN) {
          return jsonResponse({ loi: isRootSuperAdmin(user) ? "Không thể xóa tài khoản quản trị hệ thống." : "Không tìm thấy tài khoản DMX." }, isRootSuperAdmin(user) ? 400 : 404);
        }
        await deleteDmxUserAndData(env, targetId);
        return jsonResponse({ ok: true });
      }

      if (method === "POST" && path === "/api/dmx/admin/cleanup-users") {
        if (!isRootSuperAdmin(user)) {
          return jsonResponse({ loi: "Chỉ Quản trị hệ thống mới được thực hiện thao tác này." }, 403);
        }
        const { results } = await db
          .prepare("SELECT id, username FROM dmx_users WHERE username <> ?")
          .bind(DMX_ROOT_ADMIN)
          .all();
        let soDaXoa = 0;
        for (const u of results || []) {
          await deleteDmxUserAndData(env, u.id);
          soDaXoa++;
        }
        return jsonResponse({ ok: true, soDaXoa });
      }

      if (method === "POST" && path === "/api/dmx/admin/notify-line") {
        if (!isRootSuperAdmin(user)) {
          return jsonResponse({ loi: "Chỉ Quản trị hệ thống mới được gửi thông báo hàng loạt." }, 403);
        }
        const body = await request.json().catch(() => ({}));
        const noiDung = String(body?.noi_dung || body?.message || "").trim();
        const phamVi = ["all_linked", "admins_only", "usernames"].includes(String(body?.pham_vi || ""))
          ? String(body.pham_vi)
          : "all_linked";
        const targetUsernames = Array.isArray(body?.target_usernames) ? body.target_usernames : [];
        if (!noiDung) {
          return jsonResponse({ loi: "Vui lòng nhập nội dung thông báo." }, 400);
        }
        const result = await dispatchAdminLineBroadcast(env, {
          noiDung,
          phamVi,
          targetUsernames,
          nguoiGui: String(user.username || DMX_ROOT_ADMIN),
        });
        return jsonResponse({ ok: true, ...result });
      }

      if (method === "GET" && path === "/api/dmx/admin/notify-line") {
        if (!isRootSuperAdmin(user)) {
          return jsonResponse({ loi: "Chỉ Quản trị hệ thống mới được xem lịch sử thông báo." }, 403);
        }
        await ensureLineBroadcastQueueTable(db);
        const { results } = await db
          .prepare(
            `SELECT id, noi_dung, pham_vi, target_usernames, nguoi_gui, trang_thai, so_da_gui, so_that_bai, ket_qua_json, ngay_tao, ngay_gui
             FROM dmx_line_broadcast_queue
             ORDER BY ngay_tao DESC
             LIMIT 20`
          )
          .all();
        return jsonResponse({ items: results || [] });
      }
    }

    if (path.startsWith("/api/dmx/fb-messenger/")) {
      return handleDmxFacebookMessengerApi(request, env, url, user, ctx);
    }

    if (path === "/api/dmx/feedback" || path === "/api/dmx/feedback/image") {
      return handleDmxFeedbackApi(request, env, url, user);
    }

    if (method === "GET" && path === "/api/dmx/app-release/latest") {
      return handleAppReleaseLatest(request, env, url);
    }

    if (method === "POST" && path === "/api/dmx/app-release/publish") {
      return handleAppReleasePublish(request, env, url, user);
    }

    return jsonResponse({ loi: "Không tìm thấy API yêu cầu." }, 404);
  } catch (error) {
    console.error("DMX API error", error);
    return jsonResponse({ loi: error instanceof Error ? error.message : "Lỗi xử lý máy chủ." }, 500);
  }
}

async function deleteR2Prefix(env, prefix) {
  if (!env.R2_IMAGES || typeof env.R2_IMAGES.list !== "function") return;
  let cursor;
  do {
    const listed = await env.R2_IMAGES.list({ prefix, cursor });
    const keys = (listed?.objects || []).map(o => o.key).filter(Boolean);
    if (keys.length) {
      await Promise.all(keys.map(k => env.R2_IMAGES.delete(k).catch(() => {})));
    }
    cursor = listed?.truncated ? listed.cursor : undefined;
  } while (cursor);
}

async function deleteDmxUserAndData(env, userId) {
  const db = getDb(env);
  await db.batch([
    db.prepare("DELETE FROM dmx_fb_messenger_threads WHERE page_id IN (SELECT page_id FROM dmx_fb_messenger_pages WHERE nguoi_dung_id = ?)").bind(userId),
    db.prepare("DELETE FROM dmx_fb_messenger_pages WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_line_anh_da_gui WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_line_anh_bao_cao WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_line_lich_gui WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_line_nhom WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_line_lien_ket WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_line_ma_gan_nhom WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_sieu_thi WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_ho_so WHERE nguoi_dung_id = ?").bind(userId),
    db.prepare("DELETE FROM dmx_users WHERE id = ?").bind(userId),
    prepareBumpSyncMetaStmt(db, { data: true, sched: true }),
  ]);
  await deleteR2Prefix(env, `bot-anh/${userId}/`).catch(() => {});
  return true;
}

// ==========================================
// FACEBOOK MESSENGER AI AUTO-REPLY (META WEBHOOK + D1 + GEMINI)
// ==========================================

async function deriveFbAesKey(env) {
  const secret = getJwtSecret(env);
  const hash = await crypto.subtle.digest("SHA-256", encoder.encode(`dmx-fb-messenger-v1:${secret}`));
  return crypto.subtle.importKey("raw", hash, { name: "AES-GCM" }, false, ["encrypt", "decrypt"]);
}

async function encryptFbSecret(env, plaintext) {
  const clean = String(plaintext || "").trim();
  if (!clean) return "";
  const key = await deriveFbAesKey(env);
  const iv = new Uint8Array(12);
  crypto.getRandomValues(iv);
  const ct = await crypto.subtle.encrypt({ name: "AES-GCM", iv }, key, encoder.encode(clean));
  return `v1:${base64UrlEncode(iv)}.${base64UrlEncode(new Uint8Array(ct))}`;
}

async function decryptFbSecret(env, encoded) {
  const raw = String(encoded || "").trim();
  if (!raw || !raw.startsWith("v1:")) return "";
  const parts = raw.slice(3).split(".");
  if (parts.length !== 2) return "";
  try {
    const key = await deriveFbAesKey(env);
    const iv = base64UrlDecodeToBytes(parts[0]);
    const ct = base64UrlDecodeToBytes(parts[1]);
    const pt = await crypto.subtle.decrypt({ name: "AES-GCM", iv }, key, ct);
    return decoder.decode(pt);
  } catch {
    return "";
  }
}

async function verifyFacebookSignature(rawBody, signatureHeader, appSecret) {
  const sig = String(signatureHeader || "").trim();
  const secret = String(appSecret || "").trim();
  if (!sig.startsWith("sha256=") || !secret) return false;
  const providedHex = sig.slice(7).toLowerCase();
  if (!/^[0-9a-f]{64}$/.test(providedHex)) return false;
  try {
    const key = await importHmacKey(secret);
    const mac = await crypto.subtle.sign("HMAC", key, encoder.encode(rawBody));
    const expectedHex = bytesToHex(new Uint8Array(mac)).toLowerCase();
    return timingSafeEqualStr(providedHex, expectedHex);
  } catch {
    return false;
  }
}

function renderFacebookLegalHtml(kind) {
  const isPrivacy = kind === "privacy";
  const title = isPrivacy ? "Chính sách Quyền riêng tư — Trợ lý AI Messenger DMX" : "Điều khoản Dịch vụ — Trợ lý AI Messenger DMX";
  const body = isPrivacy
    ? `<h1>Chính sách Quyền riêng tư (Privacy Policy)</h1>
       <p>Ứng dụng Trợ lý AI Messenger của Siêu thị Điện Máy Xanh chỉ sử dụng tin nhắn khách hàng gửi đến Fanpage nhằm tự động tư vấn sản phẩm, khuyến mãi, trả góp và kết nối nhân viên hỗ trợ.</p>
       <ul>
         <li><strong>Dữ liệu thu thập:</strong> Nội dung tin nhắn gần nhất (tối đa 12 lượt hội thoại) và tên hiển thị Messenger để trả lời đúng ngữ cảnh.</li>
         <li><strong>Lưu trữ &amp; xóa dữ liệu:</strong> Lịch sử hội thoại ngắn tự động xóa sau 30 ngày. Khách hàng có thể nhắn trực tiếp vào Fanpage yêu cầu xóa lịch sử bất kỳ lúc nào.</li>
         <li><strong>Không chia sẻ thương mại:</strong> Không bán hoặc chia sẻ dữ liệu khách hàng cho bên thứ ba ngoài hạ tầng xử lý AI (Google Gemini API) và Meta Messenger Platform để phản hồi tin nhắn.</li>
       </ul>`
    : `<h1>Điều khoản Dịch vụ (Terms of Service)</h1>
       <p>Trợ lý AI Messenger hỗ trợ tư vấn nhanh thông tin sản phẩm, khuyến mãi và giờ mở cửa của siêu thị. Giá bán và tồn kho cuối cùng được xác nhận bởi nhân viên siêu thị tại thời điểm đặt hàng.</p>`;
  const html = `<!doctype html><html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${title}</title><style>body{font-family:system-ui,-apple-system,sans-serif;max-width:720px;margin:32px auto;padding:0 16px;line-height:1.6;color:#1f2937}h1{color:#0b5ed7;font-size:22px}</style></head><body>${body}</body></html>`;
  return new Response(html, {
    status: 200,
    headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "public, max-age=3600" },
  });
}

function isAllowedFacebookCdnUrl(rawUrl) {
  if (!isHttpsUrl(rawUrl)) return false;
  try {
    const host = new URL(rawUrl).hostname.toLowerCase();
    return host.endsWith(".fbcdn.net") || host === "fbcdn.net" || host.endsWith(".fbsbx.com") || host === "fbsbx.com";
  } catch {
    return false;
  }
}

async function fetchFacebookImageInlineData(imageUrl) {
  if (!isAllowedFacebookCdnUrl(imageUrl)) return null;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 5000);
  try {
    const res = await fetch(imageUrl, { signal: controller.signal, redirect: "error" });
    if (!res.ok) return null;
    const ct = String(res.headers.get("content-type") || "").toLowerCase();
    const mime = ct.includes("png") ? "image/png" : ct.includes("webp") ? "image/webp" : "image/jpeg";
    const buf = await res.arrayBuffer();
    if (!buf || buf.byteLength === 0 || buf.byteLength > 2_500_000) return null;
    if (!isAllowedImageBytes(buf)) return null;
    const bytes = new Uint8Array(buf);
    let binary = "";
    const chunk = 0x8000;
    for (let i = 0; i < bytes.length; i += chunk) {
      binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
    }
    return { mime_type: mime, data: btoa(binary) };
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

async function loadUserGeminiKeys(env, userId) {
  const keys = [];
  const pushKey = raw => {
    const k = String(raw || "").trim();
    if (k && k.length >= 20 && !keys.includes(k)) keys.push(k);
  };
  if (env.DB && userId) {
    try {
      const { results } = await env.DB
        .prepare("SELECT cai_dat FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ngay_cap_nhat DESC LIMIT 5")
        .bind(userId)
        .all();
      for (const row of results || []) {
        let cfg = {};
        try { cfg = JSON.parse(String(row.cai_dat || "{}")); } catch { cfg = {}; }
        pushKey(cfg.geminiApiKey);
        pushKey(cfg.geminiApiKey2);
        pushKey(cfg.geminiApiKey3);
      }
    } catch (err) {
      console.error("Load Gemini keys from D1 error", err);
    }
  }
  pushKey(env.GEMINI_API_KEY);
  return keys;
}

function buildFacebookSystemPrompt(pageRow, customerName = "") {
  const tenST = String(pageRow.ten_sieu_thi || pageRow.ten_fanpage || "Siêu thị Điện Máy Xanh").trim();
  const diaChi = String(pageRow.dia_chi || "").trim();
  const gioMoCua = String(pageRow.gio_mo_cua || "08:00 - 22:00 hàng ngày").trim();
  const hotline = String(pageRow.hotline || "").trim();
  const giongDieu = String(pageRow.giong_dieu || "thân thiện, lịch sự, xưng em và gọi khách là anh/chị, ngắn gọn dễ hiểu").trim();
  const kienThuc = String(pageRow.kien_thuc || "").trim();

  const lines = [
    `Bạn là nhân viên tư vấn chăm sóc khách hàng trên Facebook Messenger của "${tenST}".`,
    `Phong cách trả lời: ${giongDieu}.`,
    customerName ? `Tên khách hàng hiện tại: ${customerName} (có thể gọi tự nhiên là anh/chị ${customerName}).` : "",
    diaChi ? `Địa chỉ siêu thị: ${diaChi}.` : "",
    gioMoCua ? `Giờ mở cửa: ${gioMoCua}.` : "",
    hotline ? `Hotline / Zalo tư vấn trực tiếp: ${hotline}.` : "",
    kienThuc ? `\nKHO KIẾN THỨC & CHƯƠNG TRÌNH KHUYẾN MÃI HIỆN CÓ:\n${kienThuc}` : "",
    `\nQUY TẮC BẮT BUỘC:`,
    `1. Trả lời bằng tiếng Việt tự nhiên, ngắn gọn (thường 2-4 câu, tối đa 600 ký tự), không dùng bảng Markdown hay ký tự ** thừa.`,
    `2. TUYỆT ĐỐI KHÔNG tự bịa giá bán, mã giảm giá, quà tặng hoặc tồn kho không có trong kho kiến thức ở trên.`,
    `3. Nếu khách hỏi giá cụ thể, tồn kho từng model hoặc chương trình chưa có trong kho kiến thức: hãy lịch sự hỏi rõ model/nhu cầu hoặc xin SĐT (Zalo) để nhân viên siêu thị kiểm tra chính xác và báo giá ưu đãi tốt nhất ngay.`,
    `4. Nếu khách gửi ảnh sản phẩm, hãy nhận diện sản phẩm trong ảnh và tư vấn ngắn gọn dựa trên thông tin có sẵn, rồi mời khách để lại SĐT/nhu cầu để nhân viên báo giá chính xác tại siêu thị.`,
    `5. Nếu khách đã để lại số điện thoại hoặc yêu cầu nhân viên gọi lại: cảm ơn khách, xác nhận đã ghi nhận thông tin và nhân viên siêu thị sẽ liên hệ hỗ trợ ngay.`,
  ].filter(Boolean);
  return lines.join("\n");
}

async function generateFacebookAiReply({ pageRow, history = [], userText = "", imageInline = null, geminiKeys = [], customerName = "" }) {
  if (!geminiKeys.length) {
    throw new Error("Chưa có Gemini API Key trong cài đặt siêu thị.");
  }
  const systemInstruction = buildFacebookSystemPrompt(pageRow, customerName);
  const contents = [];
  for (const item of history.slice(-8)) {
    const role = item.role === "model" ? "model" : "user";
    const text = String(item.text || "").trim();
    if (!text) continue;
    contents.push({ role, parts: [{ text }] });
  }
  const currentParts = [];
  if (userText) {
    currentParts.push({ text: userText });
  } else if (imageInline) {
    currentParts.push({ text: "Khách hàng vừa gửi hình ảnh sản phẩm này, hãy nhận diện ngắn gọn và tư vấn/hỏi nhu cầu cho khách." });
  }
  if (imageInline) {
    currentParts.push({ inline_data: imageInline });
  }
  if (!currentParts.length) {
    throw new Error("Tin nhắn trống.");
  }
  contents.push({ role: "user", parts: currentParts });

  const t0 = Date.now();
  let lastErr = "Không kết nối được Gemini.";

  for (let mIdx = 0; mIdx < FB_GEMINI_MODELS.length; mIdx++) {
    const { model, thinking } = FB_GEMINI_MODELS[mIdx];
    for (let kIdx = 0; kIdx < Math.min(3, geminiKeys.length); kIdx++) {
      const apiKey = geminiKeys[(mIdx + kIdx) % geminiKeys.length];
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 14000);
      try {
        const res = await fetch(
          `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
          {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              "x-goog-api-key": apiKey,
            },
            body: JSON.stringify({
              systemInstruction: { parts: [{ text: systemInstruction }] },
              contents,
              generationConfig: {
                temperature: 0.35,
                maxOutputTokens: 512,
                thinkingConfig: thinking,
              },
            }),
            signal: controller.signal,
          }
        );
        clearTimeout(timer);
        if (!res.ok) {
          const errTxt = await res.text().catch(() => "");
          lastErr = `Gemini HTTP ${res.status}: ${errTxt.slice(0, 180)}`;
          if (res.status === 503 || res.status === 500 || res.status === 502 || res.status === 504) {
            break; // Chuyển ngay sang model tiếp theo
          }
          continue;
        }
        const data = await res.json();
        const parts = data?.candidates?.[0]?.content?.parts || [];
        const nonThought = parts.filter(p => p && p.thought !== true && typeof p.text === "string");
        const reply = (nonThought.length ? nonThought : parts)
          .map(p => (typeof p?.text === "string" ? p.text : ""))
          .join("\n")
          .replace(/\*\*/g, "")
          .trim();
        if (reply) {
          return { text: reply.slice(0, 1800), model, elapsedMs: Date.now() - t0 };
        }
        lastErr = "Gemini trả về phản hồi rỗng.";
      } catch (err) {
        clearTimeout(timer);
        lastErr = err instanceof Error ? err.message : "Lỗi kết nối Gemini.";
        break;
      }
    }
  }
  throw new Error(lastErr);
}

// ==========================================
// DIENMAYXANH.COM LIVE PRODUCT SEARCH & 3-STEP SALES FUNNEL
// ==========================================

const DMX_WEB_ORIGIN = "https://www.dienmayxanh.com";
const DMX_CATALOG_CACHE_TTL_SEC = 900; // 15 phút

const DMX_CATALOG_CATEGORIES = {
  tivi: {
    id: "tivi",
    label: "Tivi",
    buttonTitle: "📺 Tivi",
    path: "/tivi",
    catalogUrls: [
      { path: "/tivi?p=duoi-5-trieu", min: 0, max: 5_000_000 },
      { path: "/tivi?p=tu-5tr-7tr", min: 5_000_000, max: 7_000_000 },
      { path: "/tivi?p=tu-7tr-10tr", min: 7_000_000, max: 10_000_000 },
      { path: "/tivi?p=tu-10tr-15tr", min: 10_000_000, max: 15_000_000 },
      { path: "/tivi?p=tu-15tr-30tr", min: 15_000_000, max: 30_000_000 },
      { path: "/tivi?p=tu-30tr-50tr", min: 30_000_000, max: 500_000_000 },
    ],
    priceTiers: [
      { label: "Dưới 7 triệu", min: 0, max: 7_000_000, urls: ["/tivi?p=duoi-5-trieu", "/tivi?p=tu-5tr-7tr"] },
      { label: "7 - 12 triệu", min: 7_000_000, max: 12_000_000, urls: ["/tivi?p=tu-7tr-10tr", "/tivi?p=tu-10tr-15tr"] },
      { label: "12 - 20 triệu", min: 12_000_000, max: 20_000_000, urls: ["/tivi?p=tu-10tr-15tr", "/tivi?p=tu-15tr-30tr"] },
      { label: "Trên 20 triệu", min: 20_000_000, max: 500_000_000, urls: ["/tivi?p=tu-15tr-30tr", "/tivi?p=tu-30tr-50tr"] },
    ],
  },
  "tu-lanh": {
    id: "tu-lanh",
    label: "Tủ lạnh",
    buttonTitle: "❄️ Tủ lạnh",
    path: "/tu-lanh",
    catalogUrls: [
      { path: "/tu-lanh?p=duoi-8-trieu", min: 0, max: 8_000_000 },
      { path: "/tu-lanh?p=tu-8-12-trieu", min: 8_000_000, max: 12_000_000 },
      { path: "/tu-lanh?p=tu-12-15-trieu", min: 12_000_000, max: 15_000_000 },
      { path: "/tu-lanh?p=tu-15-20-trieu", min: 15_000_000, max: 20_000_000 },
      { path: "/tu-lanh?p=tu-20-30-trieu", min: 20_000_000, max: 30_000_000 },
      { path: "/tu-lanh?p=tren-30-trieu", min: 30_000_000, max: 500_000_000 },
    ],
    priceTiers: [
      { label: "Dưới 8 triệu", min: 0, max: 8_000_000, urls: ["/tu-lanh?p=duoi-8-trieu"] },
      { label: "8 - 12 triệu", min: 8_000_000, max: 12_000_000, urls: ["/tu-lanh?p=tu-8-12-trieu"] },
      { label: "12 - 20 triệu", min: 12_000_000, max: 20_000_000, urls: ["/tu-lanh?p=tu-12-15-trieu", "/tu-lanh?p=tu-15-20-trieu"] },
      { label: "Trên 20 triệu", min: 20_000_000, max: 500_000_000, urls: ["/tu-lanh?p=tu-20-30-trieu", "/tu-lanh?p=tren-30-trieu"] },
    ],
  },
  "may-giat": {
    id: "may-giat",
    label: "Máy giặt",
    buttonTitle: "🌀 Máy giặt",
    path: "/may-giat",
    catalogUrls: [
      { path: "/may-giat?p=duoi-5-trieu", min: 0, max: 5_000_000 },
      { path: "/may-giat?p=tu-5tr-7tr", min: 5_000_000, max: 7_000_000 },
      { path: "/may-giat?p=tu-7tr-10tr", min: 7_000_000, max: 10_000_000 },
      { path: "/may-giat?p=tu-10tr-12tr", min: 10_000_000, max: 12_000_000 },
      { path: "/may-giat?p=tu-12tr-15tr", min: 12_000_000, max: 15_000_000 },
      { path: "/may-giat?p=tren-15-trieu", min: 15_000_000, max: 500_000_000 },
    ],
    priceTiers: [
      { label: "Dưới 7 triệu", min: 0, max: 7_000_000, urls: ["/may-giat?p=duoi-5-trieu", "/may-giat?p=tu-5tr-7tr"] },
      { label: "7 - 10 triệu", min: 7_000_000, max: 10_000_000, urls: ["/may-giat?p=tu-7tr-10tr"] },
      { label: "10 - 15 triệu", min: 10_000_000, max: 15_000_000, urls: ["/may-giat?p=tu-10tr-12tr", "/may-giat?p=tu-12tr-15tr"] },
      { label: "Trên 15 triệu", min: 15_000_000, max: 500_000_000, urls: ["/may-giat?p=tren-15-trieu"] },
    ],
  },
  "may-lanh": {
    id: "may-lanh",
    label: "Máy lạnh",
    buttonTitle: "🌬️ Máy lạnh",
    path: "/may-lanh",
    catalogUrls: [
      { path: "/may-lanh?p=duoi-7-trieu", min: 0, max: 7_000_000 },
      { path: "/may-lanh?p=tu-7tr-9tr", min: 7_000_000, max: 9_000_000 },
      { path: "/may-lanh?p=tu-9tr-12tr", min: 9_000_000, max: 12_000_000 },
      { path: "/may-lanh?p=tu-12tr-15tr", min: 12_000_000, max: 15_000_000 },
      { path: "/may-lanh?p=tu-15tr-20tr", min: 15_000_000, max: 20_000_000 },
      { path: "/may-lanh?p=tren-20-trieu", min: 20_000_000, max: 500_000_000 },
    ],
    priceTiers: [
      { label: "Dưới 9 triệu", min: 0, max: 9_000_000, urls: ["/may-lanh?p=duoi-7-trieu", "/may-lanh?p=tu-7tr-9tr"] },
      { label: "9 - 12 triệu", min: 9_000_000, max: 12_000_000, urls: ["/may-lanh?p=tu-9tr-12tr"] },
      { label: "12 - 15 triệu", min: 12_000_000, max: 15_000_000, urls: ["/may-lanh?p=tu-12tr-15tr"] },
      { label: "Trên 15 triệu", min: 15_000_000, max: 500_000_000, urls: ["/may-lanh?p=tu-15tr-20tr", "/may-lanh?p=tren-20-trieu"] },
    ],
  },
  "may-loc-nuoc": {
    id: "may-loc-nuoc",
    label: "Máy lọc nước",
    buttonTitle: "💧 Lọc nước",
    path: "/may-loc-nuoc",
    priceTiers: [
      { label: "Dưới 5 triệu", min: 0, max: 5_000_000, urls: ["/may-loc-nuoc?p=duoi-5-trieu"] },
      { label: "5 - 7 triệu", min: 5_000_000, max: 7_000_000, urls: ["/may-loc-nuoc?p=tu-5-7-trieu"] },
      { label: "7 - 15 triệu", min: 7_000_000, max: 15_000_000, urls: ["/may-loc-nuoc?p=tu-7-15-trieu"] },
      { label: "Trên 15 triệu", min: 15_000_000, max: 500_000_000, urls: ["/may-loc-nuoc"] },
    ],
  },
  "dien-thoai": {
    id: "dien-thoai",
    label: "Điện thoại",
    buttonTitle: "📱 Điện thoại",
    path: "/dien-thoai",
    priceTiers: [
      { label: "Dưới 4 triệu", min: 0, max: 4_000_000, urls: ["/dien-thoai?p=duoi-2-trieu", "/dien-thoai?p=tu-2-4-trieu"] },
      { label: "4 - 7 triệu", min: 4_000_000, max: 7_000_000, urls: ["/dien-thoai?p=tu-4-7-trieu"] },
      { label: "7 - 13 triệu", min: 7_000_000, max: 13_000_000, urls: ["/dien-thoai?p=tu-7-13-trieu"] },
      { label: "Trên 13 triệu", min: 13_000_000, max: 500_000_000, urls: ["/dien-thoai?p=tu-13-20-trieu", "/dien-thoai?p=tren-20-trieu"] },
    ],
  },
  laptop: {
    id: "laptop",
    label: "Laptop",
    buttonTitle: "💻 Laptop",
    path: "/laptop",
    priceTiers: [
      { label: "Dưới 15 triệu", min: 0, max: 15_000_000, urls: ["/laptop?p=10-15-trieu"] },
      { label: "15 - 20 triệu", min: 15_000_000, max: 20_000_000, urls: ["/laptop?p=15-20-trieu"] },
      { label: "20 - 25 triệu", min: 20_000_000, max: 25_000_000, urls: ["/laptop?p=20-25-trieu"] },
      { label: "Trên 25 triệu", min: 25_000_000, max: 500_000_000, urls: ["/laptop?p=25-30-trieu", "/laptop"] },
    ],
  },
  "gia-dung": {
    id: "gia-dung",
    label: "Gia dụng",
    buttonTitle: "🍳 Gia dụng",
    path: "/gia-dung",
    priceTiers: [
      { label: "Dưới 1 triệu", min: 0, max: 1_000_000, urls: [] },
      { label: "1 - 3 triệu", min: 1_000_000, max: 3_000_000, urls: [] },
      { label: "3 - 7 triệu", min: 3_000_000, max: 7_000_000, urls: [] },
      { label: "Trên 7 triệu", min: 7_000_000, max: 500_000_000, urls: [] },
    ],
  },
};

const DMX_GIA_DUNG_SUBITEMS = [
  { key: "nồi cơm điện", title: "🍚 Nồi cơm điện", pattern: /\b(noi com|noi com dien)\b/ },
  { key: "nồi chiên không dầu", title: "🍟 Nồi chiên", pattern: /\b(noi chien|chien khong dau)\b/ },
  { key: "bếp từ", title: "🔥 Bếp từ", pattern: /\b(bep tu|bep dien|bep hong ngoai|bep ga)\b/ },
  { key: "máy hút bụi", title: "🧹 Hút bụi", pattern: /\b(hut bui|robot hut bui)\b/ },
  { key: "quạt điện", title: "🌀 Quạt", pattern: /\b(quat|quat dieu hoa|quat hoi nuoc|quat dung|quat tran)\b/ },
  { key: "lò vi sóng", title: "📦 Lò vi sóng", pattern: /\b(lo vi song|lo nuong)\b/ },
  { key: "máy sấy quần áo", title: "👕 Máy sấy", pattern: /\b(may say)\b/ },
  { key: "tủ đông", title: "🧊 Tủ đông/mát", pattern: /\b(tu dong|tu mat)\b/ },
  { key: "máy nước nóng", title: "🚿 Nước nóng", pattern: /\b(may nuoc nong|binh nong lanh)\b/ },
  { key: "máy rửa chén", title: "🍽️ Rửa chén", pattern: /\b(may rua chen|may rua bat)\b/ },
  { key: "loa bluetooth", title: "🔊 Loa", pattern: /\b(loa|dan am thanh|karaoke)\b/ },
];

function foldViSimple(text) {
  return String(text || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "d")
    .toLowerCase()
    .replace(/\s+/g, " ")
    .trim();
}

function decodeHtmlEntities(str) {
  return String(str || "")
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"')
    .replace(/&#x27;|&#39;/g, "'")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&nbsp;/g, " ")
    .trim();
}

function formatVndShort(amount) {
  const n = Number(amount || 0);
  if (!Number.isFinite(n) || n <= 0) return "0đ";
  if (n >= 1_000_000) {
    const tr = Math.round((n / 1_000_000) * 10) / 10;
    return `${tr % 1 === 0 ? tr.toFixed(0) : tr} triệu`;
  }
  return `${Math.round(n / 1000)} nghìn`;
}

function describePriceRange(minPrice, maxPrice) {
  if (minPrice <= 0 && maxPrice > 0 && maxPrice < 400_000_000) {
    return `dưới ${formatVndShort(maxPrice)}`;
  }
  if (minPrice > 0 && (!maxPrice || maxPrice >= 400_000_000)) {
    return `trên ${formatVndShort(minPrice)}`;
  }
  if (minPrice > 0 && maxPrice > 0) {
    return `${formatVndShort(minPrice)} – ${formatVndShort(maxPrice)}`;
  }
  return "tốt nhất hiện nay";
}

function makeQuickReply(title, payload) {
  return {
    content_type: "text",
    title: String(title || "").trim().slice(0, 20),
    payload: String(payload || "").slice(0, 1000),
  };
}

function buildMainCategoryQuickReplies() {
  return [
    makeQuickReply("📺 Tivi", "DMX_CAT:tivi"),
    makeQuickReply("❄️ Tủ lạnh", "DMX_CAT:tu-lanh"),
    makeQuickReply("🌀 Máy giặt", "DMX_CAT:may-giat"),
    makeQuickReply("🌬️ Máy lạnh", "DMX_CAT:may-lanh"),
    makeQuickReply("💧 Lọc nước", "DMX_CAT:may-loc-nuoc"),
    makeQuickReply("📱 Điện thoại", "DMX_CAT:dien-thoai"),
    makeQuickReply("💻 Laptop", "DMX_CAT:laptop"),
    makeQuickReply("🍳 Gia dụng", "DMX_CAT:gia-dung"),
    makeQuickReply("🎁 Khuyến mãi", "DMX_PROMO"),
    makeQuickReply("📞 Gặp nhân viên", "DMX_STAFF"),
  ];
}

function buildPriceTierQuickReplies(catId, searchKey = "") {
  const cat = DMX_CATALOG_CATEGORIES[catId] || DMX_CATALOG_CATEGORIES["gia-dung"];
  const keyPart = searchKey ? encodeURIComponent(searchKey) : "";
  const list = cat.priceTiers.map(t =>
    makeQuickReply(t.label, `DMX_PRICE:${cat.id}:${t.min}:${t.max}:${keyPart}`)
  );
  list.push(makeQuickReply("🎁 Khuyến mãi", "DMX_PROMO"));
  list.push(makeQuickReply("🏠 Đổi sản phẩm", "DMX_MENU"));
  return list;
}

function buildGiaDungSubQuickReplies() {
  const list = DMX_GIA_DUNG_SUBITEMS.slice(0, 7).map(item =>
    makeQuickReply(item.title, `DMX_SEARCH:${encodeURIComponent(item.key)}`)
  );
  list.push(makeQuickReply("🏠 Chọn SP khác", "DMX_MENU"));
  return list;
}

function detectDmxCategoryAndSearch(text) {
  const f = foldViSimple(text);
  if (!f) return null;
  if (/\b(ti\s*vi|tivi|tv|smart\s*tv|google\s*tv|qled|oled|mini\s*led)\b/.test(f)) {
    return { catId: "tivi", searchKey: "" };
  }
  if (/\b(tu\s*lanh|side\s*by\s*side|multidoor)\b/.test(f)) {
    return { catId: "tu-lanh", searchKey: "" };
  }
  if (/\b(may\s*giat|giat\s*say)\b/.test(f)) {
    return { catId: "may-giat", searchKey: "" };
  }
  if (/\b(may\s*lanh|dieu\s*hoa|1\s*hp|1[.,]5\s*hp|2\s*hp)\b/.test(f)) {
    return { catId: "may-lanh", searchKey: "" };
  }
  if (/\b(loc\s*nuoc|may\s*loc|nong\s*lanh\s*ro)\b/.test(f)) {
    return { catId: "may-loc-nuoc", searchKey: "" };
  }
  const fForPhoneCat = f.replace(/\b(?:so\s+dien\s+thoai|dien\s+thoai\s+(?:cua\s+hang|sieu\s+thi|shop|hotline|lien\s+he|ho\s+tro|tong\s+dai))\b/g, " ");
  if (/\b(dien\s*thoai|smartphone|iphone|samsung\s*galaxy|redmi|xiaomi|oppo|vivo|realme)\b/.test(fForPhoneCat)) {
    return { catId: "dien-thoai", searchKey: "" };
  }
  if (/\b(laptop|macbook|may\s*tinh\s*xach\s*tay)\b/.test(f)) {
    return { catId: "laptop", searchKey: "" };
  }
  for (const sub of DMX_GIA_DUNG_SUBITEMS) {
    if (sub.pattern.test(f)) {
      return { catId: "gia-dung", searchKey: sub.key };
    }
  }
  if (/\b(gia\s*dung|do\s*bep|nha\s*bep)\b/.test(f)) {
    return { catId: "gia-dung", searchKey: "" };
  }
  return null;
}

function extractProductFilterKeywords(text) {
  const f = foldViSimple(text);
  const kws = [];
  const brands = [
    "samsung", "sony", "lg", "tcl", "toshiba", "hisense", "casper", "panasonic", "daikin",
    "aqua", "sharp", "electrolux", "hitachi", "beko", "funiki", "nagakawa", "comfee", "gree",
    "kangaroo", "karofi", "sunhouse", "hoa phat", "sanaky", "alaska", "midea", "bluestone",
    "philips", "cuckoo", "lock", "delites", "ava", "hommy", "dyson",
    "iphone", "apple", "xiaomi", "redmi", "oppo", "vivo", "realme", "honor", "tecno",
    "dell", "asus", "acer", "lenovo", "msi", "macbook", "hp",
  ];
  for (const b of brands) {
    if (new RegExp(`\\b${b.replace(/\s+/g, "\\s+")}\\b`).test(f)) kws.push(b);
  }
  const inchMatch = f.match(/\b(32|40|42|43|48|50|55|58|60|65|70|75|85|98)\s*(?:inch|in|")\b/);
  if (inchMatch) kws.push(`${inchMatch[1]} inch`);
  const hpMatch = f.match(/\b(1|1[.,]5|2|2[.,]5)\s*(?:hp|ngua)\b/);
  if (hpMatch) kws.push(`${hpMatch[1].replace(",", ".")} hp`);
  const kgMatch = f.match(/\b(\d{1,2}(?:[.,]5)?)\s*kg\b/);
  if (kgMatch) kws.push(`${kgMatch[1].replace(",", ".")} kg`);
  if (/\b(inverter)\b/.test(f)) kws.push("inverter");
  if (/\b(cua\s*ngang|long\s*ngang)\b/.test(f)) kws.push("cua ngang");
  if (/\b(cua\s*tren|long\s*dung)\b/.test(f)) kws.push("cua tren");
  if (/\b(2\s*chieu)\b/.test(f)) kws.push("2 chieu");
  if (/\b(qled|oled|mini\s*led|4k)\b/.test(f)) {
    const t = f.match(/\b(qled|oled|mini\s*led|4k)\b/);
    if (t) kws.push(t[1]);
  }
  return [...new Set(kws)];
}

function parseAmountTokenToVnd(numStr, unitStr) {
  const cleaned = String(numStr || "").replace(",", ".").trim();
  const n = Number(cleaned);
  if (!Number.isFinite(n) || n <= 0) return 0;
  const u = foldViSimple(unitStr || "");
  if (u.startsWith("k") || u.startsWith("nghin") || u.startsWith("ngan")) {
    return Math.round(n * 1_000);
  }
  if (u.startsWith("tr") || u.startsWith("cu") || u.startsWith("m")) {
    return Math.round(n * 1_000_000);
  }
  if (n >= 100_000) return Math.round(n);
  if (n >= 100 && n <= 9999) return Math.round(n * 1_000);
  return Math.round(n * 1_000_000);
}

function parseVietnamesePriceRange(text, allowBareNumber = false) {
  const f = foldViSimple(text);
  if (!f) return null;

  // 1. Khoảng giá rõ ràng: "7 - 12 triệu", "từ 7tr đến 12tr", "500k - 1.5tr"
  const rangeRe = /(?:tu\s*)?(\d+(?:[.,]\d+)?)\s*(trieu|tr|cu|k|nghin|ngan|m)?\s*(?:-|–|—|den|toi|~)\s*(\d+(?:[.,]\d+)?)\s*(trieu|tr|cu|k|nghin|ngan|m)\b/;
  const rm = f.match(rangeRe);
  if (rm) {
    const unit2 = rm[4];
    const unit1 = rm[2] || unit2;
    const a = parseAmountTokenToVnd(rm[1], unit1);
    const b = parseAmountTokenToVnd(rm[3], unit2);
    if (a > 0 && b > 0) {
      return { min: Math.min(a, b), max: Math.max(a, b) };
    }
  }

  // 2. Dưới X: "dưới 7 triệu", "< 10tr", "tối đa 8 triệu", "không quá 15tr", "tầm dưới 500k"
  const underRe = /(?:duoi|nho\s*hon|it\s*hon|toi\s*da|khong\s*qua|<=|<)\s*(\d+(?:[.,]\d+)?)\s*(trieu|tr|cu|k|nghin|ngan|m)?\b/;
  const um = f.match(underRe);
  if (um && (um[2] || allowBareNumber)) {
    const v = parseAmountTokenToVnd(um[1], um[2] || "tr");
    if (v > 0) return { min: 0, max: v };
  }

  // 3. Trên X: "trên 20 triệu", "> 15tr", "từ 12tr trở lên"
  const overRe = /(?:tren|lon\s*hon|tu|>=|>)\s*(\d+(?:[.,]\d+)?)\s*(trieu|tr|cu|k|nghin|ngan|m)?(?:\s*(?:tro\s*len))?\b/;
  const om = f.match(overRe);
  if (om && (/(?:tren|lon\s*hon|tro\s*len|>=|>)/.test(om[0])) && (om[2] || allowBareNumber)) {
    const v = parseAmountTokenToVnd(om[1], om[2] || "tr");
    if (v > 0) return { min: v, max: 500_000_000 };
  }

  // 4. Khoảng / tầm X: "tầm 10 triệu", "khoảng 8tr", "loanh quanh 15 triệu" -> ±20%
  const approxRe = /(?:tam|khoang|loanh\s*quanh|cỡ|co|gia)?\s*(\d+(?:[.,]\d+)?)\s*(trieu|tr|cu|k|nghin|ngan)\b/;
  const am = f.match(approxRe);
  if (am) {
    const v = parseAmountTokenToVnd(am[1], am[2]);
    if (v > 0) {
      return { min: Math.max(0, Math.round(v * 0.8)), max: Math.round(v * 1.2) };
    }
  }

  // 5. Nếu bot vừa hỏi tầm giá và khách trả lời ngắn gọn chỉ số: "10", "7-12", "từ 5 đến 15", "tầm 8"
  if (allowBareNumber) {
    const bareRange = f.match(/^(?:(?:tu|tam|khoang|gia|loanh\s*quanh)\s+)?(\d+(?:[.,]\d+)?)\s*(?:-|–|—|den|toi|~)\s*(\d+(?:[.,]\d+)?)$/);
    if (bareRange) {
      const a = parseAmountTokenToVnd(bareRange[1], "tr");
      const b = parseAmountTokenToVnd(bareRange[2], "tr");
      if (a > 0 && b > 0) return { min: Math.min(a, b), max: Math.max(a, b) };
    }
    const bareSingle = f.match(/^(?:(?:tam|khoang|gia|loanh\s*quanh)\s+)?(\d+(?:[.,]\d+)?)$/);
    if (bareSingle) {
      const n = Number(bareSingle[1].replace(",", "."));
      if (n >= 1 && n <= 200) {
        const v = Math.round(n * 1_000_000);
        return { min: Math.max(0, Math.round(v * 0.8)), max: Math.round(v * 1.2) };
      }
    }
  }
  return null;
}

function parseDmxProductCardsFromHtml(html) {
  const raw = String(html || "");
  const parts = raw.split(/(?=<a class="-m-10px relative" href=")/);
  const products = [];
  const seen = new Set();

  for (let i = 0; i < parts.length; i++) {
    if (!parts[i].startsWith('<a class="-m-10px relative"')) continue;
    const chunk = parts[i].slice(0, 4800);
    const hrefMatch = chunk.match(/href="(\/[^"]+)"/);
    const titleMatch = chunk.match(/aria-label="([^"]+)"/) || chunk.match(/title="([^"]+)"/);
    const priceMatch = chunk.match(/text-red-7[^>]*><span>([\d.]+đ)<\/span>/);
    if (!hrefMatch || !titleMatch || !priceMatch) continue;

    const relPath = hrefMatch[1];
    if (seen.has(relPath)) continue;
    seen.add(relPath);

    const price = Number(priceMatch[1].replace(/\D/g, ""));
    if (!Number.isFinite(price) || price <= 0) continue;

    const oldMatch = chunk.match(/<del[^>]*>([\d.]+đ)<\/del>/);
    const imgMatch = chunk.match(/https:\/\/cdn(?:v2)?\.tgdd\.vn\/[^"\s,]+?\.(?:jpg|jpeg|png|webp)/);
    const pctMatch = chunk.match(/-<!-- -->(\d{1,2})<!-- -->%/);
    const installment = chunk.includes("Trả chậm 0%") ? "Trả chậm 0%" : "";

    const specMatches = [...chunk.matchAll(/class="bg-gray-0 px-5px py-4px[^"]*">([^<]{2,32})<\/div>/g)]
      .map(m => decodeHtmlEntities(m[1]))
      .filter(Boolean)
      .slice(0, 3);

    products.push({
      name: decodeHtmlEntities(titleMatch[1]).slice(0, 120),
      price,
      priceText: priceMatch[1],
      oldPriceText: oldMatch ? oldMatch[1] : "",
      discountText: pctMatch ? `-${pctMatch[1]}%` : "",
      installment,
      specs: specMatches,
      imageUrl: imgMatch ? imgMatch[0] : "",
      url: `${DMX_WEB_ORIGIN}${relPath}`,
    });
  }
  return products;
}

async function fetchDmxCatalogPageProducts(path) {
  const safePath = String(path || "").startsWith("/") ? path : `/${path}`;
  const cacheUrl = `https://dmx-catalog-cache.internal${safePath}`;
  const hasEdgeCache = typeof caches !== "undefined" && caches?.default;

  if (hasEdgeCache) {
    try {
      const cached = await caches.default.match(cacheUrl);
      if (cached) {
        const data = await cached.json();
        if (Array.isArray(data)) return data;
      }
    } catch {}
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 7000);
  try {
    const res = await fetch(`${DMX_WEB_ORIGIN}${safePath}`, {
      headers: {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36",
        Accept: "text/html,application/xhtml+xml",
        "Accept-Language": "vi-VN,vi;q=0.9",
      },
      signal: controller.signal,
    });
    clearTimeout(timer);
    if (!res.ok) return [];
    const html = await res.text();
    const products = parseDmxProductCardsFromHtml(html);
    if (hasEdgeCache && products.length > 0) {
      caches.default
        .put(
          cacheUrl,
          new Response(JSON.stringify(products), {
            headers: {
              "Content-Type": "application/json",
              "Cache-Control": `public, max-age=${DMX_CATALOG_CACHE_TTL_SEC}`,
            },
          })
        )
        .catch(() => {});
    }
    return products;
  } catch (err) {
    clearTimeout(timer);
    console.error("DMX web fetch error", safePath, err);
    return [];
  }
}

function selectDmxUrlsForCategoryRange(catId, minPrice, maxPrice, searchKey = "") {
  if (searchKey) {
    return [`/tim-kiem?key=${encodeURIComponent(searchKey)}`];
  }
  const cat = DMX_CATALOG_CATEGORIES[catId];
  if (!cat) return [];
  const chosen = new Set();
  if (Array.isArray(cat.catalogUrls) && cat.catalogUrls.length > 0) {
    for (const bucket of cat.catalogUrls) {
      const overlaps =
        (!maxPrice || bucket.min < maxPrice || (minPrice === maxPrice && bucket.min <= maxPrice)) &&
        (!minPrice || bucket.max > minPrice || (minPrice === maxPrice && bucket.max >= minPrice));
      if (overlaps) chosen.add(bucket.path);
    }
  } else {
    for (const tier of cat.priceTiers) {
      const overlaps =
        (!maxPrice || tier.min <= maxPrice) &&
        (!minPrice || tier.max >= minPrice);
      if (overlaps) {
        for (const u of tier.urls) chosen.add(u);
      }
    }
  }
  if (!chosen.size) chosen.add(cat.path);
  return [...chosen].slice(0, 4);
}

async function searchDmxLiveProducts({ catId, searchKey = "", minPrice = 0, maxPrice = 0, keywords = [], offset = 0, limit = 5 }) {
  const urls = selectDmxUrlsForCategoryRange(catId, minPrice, maxPrice, searchKey);
  if (!urls.length) return { items: [], total: 0, hasMore: false, expandedRange: false };

  const cat = DMX_CATALOG_CATEGORIES[catId];
  const strictPathPrefix = cat && !searchKey && cat.path && cat.id !== "gia-dung"
    ? `${DMX_WEB_ORIGIN}${cat.path}/`
    : "";

  const batches = await Promise.all(urls.map(u => fetchDmxCatalogPageProducts(u)));
  // Trộn đều vòng tròn giữa các phân khúc giá (vd: 5-7tr, 7-10tr, 10-15tr) để 5 mẫu trải đều tầm giá khách chọn
  const merged = [];
  const seen = new Set();
  const maxLen = batches.reduce((m, list) => Math.max(m, list.length), 0);
  for (let idx = 0; idx < maxLen; idx++) {
    for (const list of batches) {
      const p = list[idx];
      if (!p || seen.has(p.url)) continue;
      if (strictPathPrefix && !String(p.url || "").startsWith(strictPathPrefix)) continue;
      seen.add(p.url);
      merged.push(p);
    }
  }

  let inRange = merged.filter(p => {
    if (minPrice > 0 && p.price < minPrice) return false;
    if (maxPrice > 0 && maxPrice < 400_000_000 && p.price > maxPrice) return false;
    return true;
  });

  let expandedRange = false;
  if (inRange.length === 0 && merged.length > 0) {
    expandedRange = true;
    const target = minPrice > 0 && maxPrice > 0 && maxPrice < 400_000_000
      ? (minPrice + maxPrice) / 2
      : maxPrice > 0 && maxPrice < 400_000_000
        ? maxPrice
        : minPrice || 0;
    inRange = [...merged].sort((a, b) => Math.abs(a.price - target) - Math.abs(b.price - target));
  }

  if (keywords && keywords.length > 0) {
    const score = p => {
      const hay = foldViSimple(`${p.name} ${(p.specs || []).join(" ")} ${p.url}`);
      let s = 0;
      for (const kw of keywords) {
        if (hay.includes(foldViSimple(kw))) s += 1;
      }
      return s;
    };
    inRange.sort((a, b) => score(b) - score(a));
  }

  const slice = inRange.slice(offset, offset + limit);
  return {
    items: slice,
    total: inRange.length,
    hasMore: offset + slice.length < inRange.length,
    expandedRange,
  };
}

function splitHistoryAndState(rawHistory) {
  const arr = Array.isArray(rawHistory) ? rawHistory : [];
  let state = {};
  const chatHistory = [];
  for (const item of arr) {
    if (item && item.role === "meta" && item.state && typeof item.state === "object") {
      state = item.state;
    } else if (item && (item.role === "user" || item.role === "model")) {
      chatHistory.push(item);
    }
  }
  return { chatHistory, state };
}

function combineHistoryAndState(chatHistory, state) {
  const trimmed = (Array.isArray(chatHistory) ? chatHistory : []).slice(-12);
  if (state && Object.keys(state).length > 0) {
    return [...trimmed, { role: "meta", state }];
  }
  return trimmed;
}

async function sendFacebookSenderAction(pageToken, recipientPsid, action = "typing_on") {
  try {
    await fetch(`${FB_GRAPH_API_BASE}/me/messages`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${pageToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        recipient: { id: recipientPsid },
        sender_action: action,
      }),
    });
  } catch {}
}

async function fetchFacebookUserName(pageToken, psid) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 2500);
  try {
    const res = await fetch(
      `${FB_GRAPH_API_BASE}/${encodeURIComponent(psid)}?fields=first_name,last_name`,
      {
        headers: { Authorization: `Bearer ${pageToken}` },
        signal: controller.signal,
      }
    );
    if (!res.ok) return "";
    const data = await res.json();
    return [data?.last_name, data?.first_name].filter(Boolean).join(" ").trim();
  } catch {
    return "";
  } finally {
    clearTimeout(timer);
  }
}

async function sendFacebookMessagePayload(pageToken, recipientPsid, messageObj) {
  const res = await fetch(`${FB_GRAPH_API_BASE}/me/messages`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${pageToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      messaging_type: "RESPONSE",
      recipient: { id: recipientPsid },
      message: {
        ...messageObj,
        metadata: FB_AI_BOT_METADATA,
      },
    }),
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) {
    console.error("Facebook send message failed", res.status, JSON.stringify(body).slice(0, 240));
    return { ok: false, messageId: "", error: body?.error?.message || `HTTP ${res.status}` };
  }
  return { ok: true, messageId: String(body?.message_id || "") };
}

async function sendFacebookTextMessage(pageToken, recipientPsid, text, quickReplies = []) {
  const msg = { text: String(text || "").slice(0, 1950) };
  if (Array.isArray(quickReplies) && quickReplies.length > 0) {
    msg.quick_replies = quickReplies.slice(0, 13);
  }
  return sendFacebookMessagePayload(pageToken, recipientPsid, msg);
}

async function sendFacebookProductCarousel(pageToken, recipientPsid, products, quickReplies = []) {
  const elements = (products || []).slice(0, 5).map((p, idx) => {
    const subParts = [`Giá: ${p.priceText}`];
    if (p.oldPriceText) subParts.push(`gốc ${p.oldPriceText}`);
    if (p.installment) subParts.push(p.installment);
    else if (p.specs?.length) subParts.push(p.specs.slice(0, 2).join(", "));
    const el = {
      title: String(p.name || "Sản phẩm ĐMX").slice(0, 80),
      subtitle: subParts.join(" • ").slice(0, 80),
      default_action: {
        type: "web_url",
        url: p.url,
        webview_height_ratio: "tall",
      },
      buttons: [
        { type: "web_url", url: p.url, title: "Xem chi tiết ĐMX" },
        { type: "postback", title: "Tư vấn mẫu này", payload: `DMX_ITEM:${idx}` },
      ],
    };
    if (isHttpsUrl(p.imageUrl)) {
      el.image_url = p.imageUrl;
    }
    return el;
  });
  const msg = {
    attachment: {
      type: "template",
      payload: {
        template_type: "generic",
        image_aspect_ratio: "square",
        elements,
      },
    },
  };
  if (Array.isArray(quickReplies) && quickReplies.length > 0) {
    msg.quick_replies = quickReplies.slice(0, 13);
  }
  return sendFacebookMessagePayload(pageToken, recipientPsid, msg);
}

function isSimpleGreetingOrMenuRequest(text) {
  const f = foldViSimple(text);
  if (!f) return false;
  if (f.length > 55) return false;
  return /^(hi|hello|alo|chao|xin chao|chao shop|chao ad|shop oi|ad oi|tu van|tu van giup|tu van voi|can tu van|ho tro|xem san pham|mua hang|co ban gi|cho minh hoi|cho em hoi|em muon mua|minh muon mua|quan tam|bat dau|start|get started)\b/.test(f);
}

async function planMessengerSalesReply({
  pageRow,
  chatHistory = [],
  state = {},
  userText = "",
  payload = "",
  imageInline = null,
  geminiKeys = [],
  customerName = "",
}) {
  const t0 = Date.now();
  const fText = foldViSimple(userText);
  const pl = String(payload || "").trim();
  const alreadyGreeted = chatHistory.some(h => h.role === "model");
  const tenST = String(pageRow.ten_sieu_thi || pageRow.ten_fanpage || "Siêu thị Điện Máy Xanh").trim();
  const xưngKhach = customerName ? `anh/chị ${customerName}` : "anh/chị";
  const xưngKhachDauCau = customerName ? `Anh/chị ${customerName}` : "Anh/chị";

  // Helper tạo phản hồi danh sách 5 sản phẩm từ dienmayxanh.com
  const buildProductListReply = async ({ catId, searchKey = "", minPrice = 0, maxPrice = 0, keywords = [], offset = 0 }) => {
    const cat = DMX_CATALOG_CATEGORIES[catId];
    const displayTopic = searchKey || cat?.label || "sản phẩm";
    const found = await searchDmxLiveProducts({ catId, searchKey, minPrice, maxPrice, keywords, offset, limit: 5 });

    if (!found.items.length) {
      return {
        text: `Dạ hiện tại trên web dienmayxanh.com chưa tìm thấy mẫu ${displayTopic} khớp tầm giá ${describePriceRange(minPrice, maxPrice)}. Anh/chị chọn tầm giá khác hoặc để lại SĐT để nhân viên siêu thị kiểm tra kho trực tiếp nhé!`,
        products: [],
        quickReplies: buildPriceTierQuickReplies(catId || "gia-dung", searchKey),
        nextState: { catId, searchKey, keywords, stage: "await_price" },
        model: "dmx-web-catalog",
        elapsedMs: Date.now() - t0,
      };
    }

    const rangeLabel = describePriceRange(minPrice, maxPrice);
    const kwLabel = keywords.length ? ` (${keywords.join(", ")})` : "";
    const intro = found.expandedRange
      ? `Dạ tầm ${rangeLabel} hiện web chưa có sẵn mẫu ${displayTopic}${kwLabel}, em gửi ${found.items.length} mẫu có giá gần nhất đang bán trên Điện Máy Xanh để ${xưngKhach} tham khảo nhé:`
      : offset > 0
        ? `Dạ em gửi thêm ${found.items.length} mẫu ${displayTopic}${kwLabel} tầm giá ${rangeLabel} nữa để ${xưngKhach} xem thêm ạ:`
        : `Dạ đây là ${found.items.length} mẫu ${displayTopic}${kwLabel} tầm giá ${rangeLabel} đang bán tại Điện Máy Xanh (giá cập nhật trực tiếp từ web). ${xưngKhachDauCau} trượt ngang xem từng mẫu và bấm "Tư vấn mẫu này" nếu ưng mẫu nào nhé:`;

    const qrs = [];
    if (found.hasMore) {
      qrs.push(
        makeQuickReply(
          "🔄 Xem 5 mẫu khác",
          `DMX_MORE:${catId || "gia-dung"}:${minPrice}:${maxPrice}:${offset + found.items.length}:${encodeURIComponent(searchKey)}`
        )
      );
    }
    qrs.push(makeQuickReply("💰 Đổi tầm giá", searchKey ? `DMX_SEARCH:${encodeURIComponent(searchKey)}` : `DMX_CAT:${catId || "tivi"}`));
    qrs.push(makeQuickReply("💳 Hỏi trả góp 0%", "DMX_INSTALLMENT"));
    qrs.push(makeQuickReply("🏠 Chọn SP khác", "DMX_MENU"));
    qrs.push(makeQuickReply("📞 Gặp nhân viên", "DMX_STAFF"));

    return {
      text: intro,
      products: found.items,
      quickReplies: qrs,
      nextState: {
        catId: catId || "gia-dung",
        searchKey,
        minPrice,
        maxPrice,
        keywords,
        offset: offset + found.items.length,
        stage: "shown_products",
        lastProducts: found.items.map(p => ({
          name: p.name,
          priceText: p.priceText,
          oldPriceText: p.oldPriceText,
          installment: p.installment,
          specs: p.specs,
          url: p.url,
        })),
      },
      model: "dmx-web-catalog",
      elapsedMs: Date.now() - t0,
    };
  };

  // 1. Yêu cầu gặp nhân viên trực tiếp
  if (pl === "DMX_STAFF" || /\b(gap nhan vien|nhan vien tu van|nguoi that|goi cho minh|goi lai cho em)\b/.test(fText)) {
    const hotlinePart = pageRow.hotline ? ` hoặc gọi nhanh Hotline/Zalo ${pageRow.hotline}` : "";
    return {
      text: `Dạ em đã chuyển yêu cầu cho nhân viên ${tenST} hỗ trợ trực tiếp cho ${xưngKhach} ạ! ${xưngKhachDauCau} có thể để lại SĐT tại đây${hotlinePart} để nhân viên liên hệ ngay nhé.`,
      products: [],
      quickReplies: [makeQuickReply("🏠 Xem sản phẩm", "DMX_MENU")],
      nextState: { ...state, stage: "staff_requested" },
      requestHumanPause: true,
      model: "dmx-flow",
      elapsedMs: Date.now() - t0,
    };
  }

  // 2. Khách bấm nút hoặc nhắn xem Chương trình khuyến mãi
  if (pl === "DMX_PROMO" || (/^(khuyen mai|uu dai|giam gia|chuong trinh khuyen mai|co khuyen mai gi|khuyen mai thang nay)/.test(fText) && !detectDmxCategoryAndSearch(userText))) {
    if (geminiKeys.length) {
      const ai = await generateFacebookAiReply({
        pageRow,
        history: chatHistory,
        userText: "Khách muốn xem các chương trình khuyến mãi hiện có của siêu thị. Hãy tóm tắt ngắn gọn các ưu đãi nổi bật trong kho kiến thức và mời khách chọn ngành hàng (Tivi, Tủ lạnh, Máy giặt, Máy lạnh...) để xem 5 mẫu giá tốt.",
        geminiKeys,
        customerName,
      });
      return {
        text: ai.text,
        products: [],
        quickReplies: buildMainCategoryQuickReplies(),
        nextState: { ...state, stage: "choose_category" },
        model: ai.model,
        elapsedMs: ai.elapsedMs,
      };
    }
    const promoText = String(pageRow.kien_thuc || "").trim()
      ? `Dạ các ưu đãi nổi bật hiện tại tại ${tenST}:\n${String(pageRow.kien_thuc).slice(0, 650)}\n\n${xưngKhachDauCau} đang quan tâm ngành hàng nào để em gửi 5 mẫu giá tốt nhất ạ?`
      : `Dạ hiện tại ${tenST} đang có nhiều chương trình giảm giá trực tiếp, trả chậm 0% và quà tặng theo từng ngành hàng ạ. ${xưngKhachDauCau} đang quan tâm sản phẩm nào để em gửi 5 mẫu tốt nhất cho mình xem nhé?`;
    return {
      text: promoText,
      products: [],
      quickReplies: buildMainCategoryQuickReplies(),
      nextState: { ...state, stage: "choose_category" },
      model: "dmx-flow",
      elapsedMs: Date.now() - t0,
    };
  }

  // 3. Khách bấm chọn tư vấn 1 mẫu cụ thể từ Carousel (DMX_ITEM:idx) hoặc nhắc "mẫu 1..5"
  let chosenItemIdx = -1;
  if (pl.startsWith("DMX_ITEM:")) {
    chosenItemIdx = Number(pl.slice(9));
  } else if (Array.isArray(state?.lastProducts) && state.lastProducts.length > 0) {
    const mIdx = fText.match(/\b(?:mau|con|cai|so)\s*(?:so\s*)?([1-5])\b/);
    if (mIdx) chosenItemIdx = Number(mIdx[1]) - 1;
  }
  if (chosenItemIdx >= 0 && Array.isArray(state?.lastProducts) && state.lastProducts[chosenItemIdx]) {
    const prod = state.lastProducts[chosenItemIdx];
    const prodContext = `Khách đang quan tâm mẫu: ${prod.name} | Giá trên web ĐMX: ${prod.priceText}${prod.oldPriceText ? ` (giá gốc ${prod.oldPriceText})` : ""} | ${prod.installment || ""} | Thông số: ${(prod.specs || []).join(", ")} | Link: ${prod.url}.`;
    let replyText = `Dạ mẫu ${prod.name} hiện có giá tham khảo ${prod.priceText}${prod.oldPriceText ? ` (giảm từ ${prod.oldPriceText})` : ""}${prod.installment ? `, hỗ trợ ${prod.installment}` : ""} ạ. ${xưngKhachDauCau} để lại SĐT/Zalo để nhân viên ${tenST} kiểm tra tồn kho thực tế và giữ suất ưu đãi tốt nhất cho mình nhé!`;
    let usedModel = "dmx-flow";
    if (geminiKeys.length) {
      try {
        const ai = await generateFacebookAiReply({
          pageRow,
          history: chatHistory,
          userText: `${prodContext}\nTin nhắn khách: "${userText || "Tư vấn mẫu này"}". Hãy tư vấn ngắn gọn ưu điểm nổi bật của mẫu này, nêu đúng giá trên web và mời khách để lại SĐT/Zalo để nhân viên siêu thị giữ giá ưu đãi và kiểm tra tồn kho.`,
          geminiKeys,
          customerName,
        });
        replyText = ai.text;
        usedModel = ai.model;
      } catch {}
    }
    return {
      text: replyText,
      products: [],
      quickReplies: [
        makeQuickReply("💳 Hỏi trả góp 0%", "DMX_INSTALLMENT"),
        makeQuickReply("🔄 Xem mẫu khác", state.catId ? `DMX_MORE:${state.catId}:${state.minPrice || 0}:${state.maxPrice || 0}:${state.offset || 5}:${encodeURIComponent(state.searchKey || "")}` : "DMX_MENU"),
        makeQuickReply("🏠 Chọn SP khác", "DMX_MENU"),
        makeQuickReply("📞 Gặp nhân viên", "DMX_STAFF"),
      ],
      nextState: { ...state, selectedProduct: prod, stage: "consulting_item" },
      model: usedModel,
      elapsedMs: Date.now() - t0,
    };
  }

  // 4. Khách bấm "Xem 5 mẫu khác" (DMX_MORE) hoặc gõ "xem thêm / mẫu khác"
  if (pl.startsWith("DMX_MORE:")) {
    const [, catId, minStr, maxStr, offStr, keyEnc] = pl.split(":");
    return buildProductListReply({
      catId,
      searchKey: keyEnc ? decodeURIComponent(keyEnc) : "",
      minPrice: Number(minStr) || 0,
      maxPrice: Number(maxStr) || 0,
      keywords: Array.isArray(state?.keywords) ? state.keywords : [],
      offset: Number(offStr) || 5,
    });
  }
  if (/^(xem them|them mau|mau khac|xem 5 mau khac|con mau nao khac)/.test(fText) && state?.catId) {
    return buildProductListReply({
      catId: state.catId,
      searchKey: state.searchKey || "",
      minPrice: Number(state.minPrice) || 0,
      maxPrice: Number(state.maxPrice) || 0,
      keywords: Array.isArray(state.keywords) ? state.keywords : [],
      offset: Number(state.offset) || 5,
    });
  }

  // 5. Khách bấm nút chọn Tầm giá (DMX_PRICE:catId:min:max:searchKey)
  if (pl.startsWith("DMX_PRICE:")) {
    const [, catId, minStr, maxStr, keyEnc] = pl.split(":");
    return buildProductListReply({
      catId,
      searchKey: keyEnc ? decodeURIComponent(keyEnc) : "",
      minPrice: Number(minStr) || 0,
      maxPrice: Number(maxStr) || 0,
      keywords: Array.isArray(state?.keywords) ? state.keywords : [],
      offset: 0,
    });
  }

  // 6. Khách bấm nút chọn sản phẩm Gia dụng con (DMX_SEARCH:<key>)
  if (pl.startsWith("DMX_SEARCH:")) {
    const searchKey = decodeURIComponent(pl.slice(11));
    return {
      text: `Dạ em có nhiều mẫu ${searchKey} chính hãng đang giảm giá ạ! ${xưngKhachDauCau} muốn tìm ${searchKey} trong tầm giá khoảng bao nhiêu để em gửi ngay 5 mẫu đẹp nhất cho mình xem nhé?`,
      products: [],
      quickReplies: buildPriceTierQuickReplies("gia-dung", searchKey),
      nextState: { catId: "gia-dung", searchKey, keywords: [], stage: "await_price" },
      model: "dmx-flow",
      elapsedMs: Date.now() - t0,
    };
  }

  // 7. Khách bấm nút chọn Ngành hàng (DMX_CAT:<catId>)
  if (pl.startsWith("DMX_CAT:")) {
    const catId = pl.slice(8);
    if (catId === "gia-dung") {
      return {
        text: `Dạ ${xưngKhach} đang muốn tìm sản phẩm gia dụng nào ạ? Chọn nhanh bên dưới hoặc nhắn trực tiếp tên món (vd: nồi cơm điện, nồi chiên không dầu, bếp từ...) nhé:`,
        products: [],
        quickReplies: buildGiaDungSubQuickReplies(),
        nextState: {
          catId: "gia-dung",
          searchKey: "",
          minPrice: Number(state?.minPrice) || 0,
          maxPrice: Number(state?.maxPrice) || 0,
          keywords: [],
          stage: "choose_gia_dung",
        },
        model: "dmx-flow",
        elapsedMs: Date.now() - t0,
      };
    }
    const cat = DMX_CATALOG_CATEGORIES[catId] || DMX_CATALOG_CATEGORIES.tivi;
    const savedMin = Number(state?.minPrice) || 0;
    const savedMax = Number(state?.maxPrice) || 0;
    if (state?.stage === "choose_category" && (savedMin > 0 || (savedMax > 0 && savedMax < 400_000_000))) {
      return buildProductListReply({
        catId: cat.id,
        searchKey: "",
        minPrice: savedMin,
        maxPrice: savedMax,
        keywords: Array.isArray(state?.keywords) ? state.keywords : [],
        offset: 0,
      });
    }
    return {
      text: `Dạ bên em đang có rất nhiều mẫu ${cat.label} chính hãng giảm giá tốt tại ${tenST} ạ! ${xưngKhachDauCau} muốn tìm ${cat.label} trong tầm giá khoảng bao nhiêu để em gửi ngay 5 mẫu phù hợp nhất cho mình xem nhé?`,
      products: [],
      quickReplies: buildPriceTierQuickReplies(cat.id),
      nextState: { catId: cat.id, searchKey: "", keywords: [], stage: "await_price" },
      model: "dmx-flow",
      elapsedMs: Date.now() - t0,
    };
  }

  // 8. Khách bấm "Chọn SP khác" (DMX_MENU)
  if (pl === "DMX_MENU") {
    return {
      text: `Dạ ${xưngKhach} đang muốn xem thêm sản phẩm nào hoặc chương trình khuyến mãi ạ? Chọn nhanh bên dưới giúp em nhé:`,
      products: [],
      quickReplies: buildMainCategoryQuickReplies(),
      nextState: { stage: "choose_category" },
      model: "dmx-flow",
      elapsedMs: Date.now() - t0,
    };
  }

  // 9. Tự động phân tích tin nhắn tự nhiên của khách (không bấm nút):
  //    Ví dụ: "tivi", "tivi tầm 10 triệu", "máy lạnh 1.5hp dưới 9tr", "7 - 12 triệu"...
  const detectedCat = detectDmxCategoryAndSearch(userText);
  const allowBarePrice = state?.stage === "await_price" || state?.stage === "shown_products";
  const detectedPrice = parseVietnamesePriceRange(userText, allowBarePrice);
  const detectedKeywords = extractProductFilterKeywords(userText);

  // 9A. Khách nhắc CẢ ngành hàng VÀ tầm giá trong 1 câu -> gửi ngay 5 sản phẩm!
  if (detectedCat && detectedPrice) {
    return buildProductListReply({
      catId: detectedCat.catId,
      searchKey: detectedCat.searchKey,
      minPrice: detectedPrice.min,
      maxPrice: detectedPrice.max,
      keywords: detectedKeywords,
      offset: 0,
    });
  }

  // 9B. Khách đang ở bước hỏi tầm giá (đã chọn Tivi/Tủ lạnh...) và giờ trả lời tầm giá -> gửi ngay 5 sản phẩm!
  if (!detectedCat && detectedPrice && (state?.catId || state?.searchKey)) {
    const mergedKw = [...new Set([...(Array.isArray(state.keywords) ? state.keywords : []), ...detectedKeywords])];
    return buildProductListReply({
      catId: state.catId,
      searchKey: state.searchKey || "",
      minPrice: detectedPrice.min,
      maxPrice: detectedPrice.max,
      keywords: mergedKw,
      offset: 0,
    });
  }

  // 9B2. Khách báo tầm giá trước khi chọn ngành hàng (vd: "5 tr đến 15 tr") -> lưu tầm giá & hỏi chọn đúng 1 ngành hàng, KHÔNG đoán bừa nhiều ngành hàng!
  if (!detectedCat && detectedPrice && !state?.catId && !state?.searchKey && !imageInline) {
    const rangeLabel = describePriceRange(detectedPrice.min, detectedPrice.max);
    return {
      text: `Dạ với tầm giá ${rangeLabel}, ${xưngKhach} đang muốn tìm mua sản phẩm nào ạ (Tivi, Tủ lạnh, Máy giặt, Máy lạnh...)? Chọn nhanh bên dưới để em gửi ngay 5 mẫu đang bán tốt nhất trên Điện Máy Xanh nhé:`,
      products: [],
      quickReplies: buildMainCategoryQuickReplies(),
      nextState: {
        minPrice: detectedPrice.min,
        maxPrice: detectedPrice.max,
        keywords: detectedKeywords,
        stage: "choose_category",
      },
      model: "dmx-flow",
      elapsedMs: Date.now() - t0,
    };
  }

  // 9C. Khách nhắn tên ngành hàng để tìm mua (vd: "tivi", "muốn mua tivi samsung 55 inch", "tủ lạnh") -> hỏi ngay tầm giá + 4 nút tầm giá!
  //     (Nếu trước đó khách đã báo tầm giá sẵn thì trả luôn 5 mẫu khớp tầm giá đó!)
  const hasPhoneInText = extractVietnamesePhones(userText).length > 0;
  const isPolicyOrSupportQuestion = /\b(tra gop|tra cham|bao hanh|sua chua|doi tra|giao hang|lap dat|dia chi|mo cua|may gio|goi lai|goi minh|so dien thoai|sdt|zalo|don hang|bi loi|hu hong|khieu nai)\b/.test(fText);
  if (detectedCat && !detectedPrice && !imageInline && !hasPhoneInText && !isPolicyOrSupportQuestion) {
    const savedMin = Number(state?.minPrice) || 0;
    const savedMax = Number(state?.maxPrice) || 0;
    if (
      state?.stage === "choose_category" &&
      (savedMin > 0 || (savedMax > 0 && savedMax < 400_000_000)) &&
      (detectedCat.catId !== "gia-dung" || detectedCat.searchKey)
    ) {
      const mergedKw = [...new Set([...(Array.isArray(state.keywords) ? state.keywords : []), ...detectedKeywords])];
      return buildProductListReply({
        catId: detectedCat.catId,
        searchKey: detectedCat.searchKey,
        minPrice: savedMin,
        maxPrice: savedMax,
        keywords: mergedKw,
        offset: 0,
      });
    }
    if (detectedCat.catId === "gia-dung" && !detectedCat.searchKey) {
      return {
        text: `Dạ ${xưngKhach} đang muốn tìm món gia dụng nào ạ (nồi cơm điện, nồi chiên, bếp từ, máy hút bụi, quạt...)? Chọn nhanh bên dưới hoặc nhắn tên món giúp em nhé:`,
        products: [],
        quickReplies: buildGiaDungSubQuickReplies(),
        nextState: { catId: "gia-dung", searchKey: "", keywords: detectedKeywords, stage: "choose_gia_dung" },
        model: "dmx-flow",
        elapsedMs: Date.now() - t0,
      };
    }
    const label = detectedCat.searchKey || DMX_CATALOG_CATEGORIES[detectedCat.catId]?.label || "sản phẩm";
    const kwHint = detectedKeywords.length ? ` (${detectedKeywords.join(", ")})` : "";
    return {
      text: `Dạ bên em đang có nhiều mẫu ${label}${kwHint} chính hãng giá tốt ạ! ${xưngKhachDauCau} muốn mua trong tầm giá khoảng bao nhiêu để em gửi ngay 5 mẫu đẹp nhất cho mình tham khảo nhé?`,
      products: [],
      quickReplies: buildPriceTierQuickReplies(detectedCat.catId, detectedCat.searchKey),
      nextState: {
        catId: detectedCat.catId,
        searchKey: detectedCat.searchKey,
        keywords: detectedKeywords,
        stage: "await_price",
      },
      model: "dmx-flow",
      elapsedMs: Date.now() - t0,
    };
  }

  // 9D. Khách nhắn chào ngắn gọn hoặc mở đầu sau tin chào Quảng cáo Facebook
  if (!imageInline && isSimpleGreetingOrMenuRequest(userText)) {
    // Vì Quảng cáo Facebook thường đã tự chào ở bước 1 -> nếu lịch sử đã có tin chào từ Page thì hỏi thẳng nhu cầu, không chào lặp!
    const text = alreadyGreeted
      ? `Dạ ${xưngKhach} đang muốn tìm mua sản phẩm nào (Tivi, Tủ lạnh, Máy giặt, Máy lạnh...) hay xem chương trình khuyến mãi để em gửi mẫu kèm giá tốt nhất ạ?`
      : `Dạ chào ${xưngKhach}! Em là trợ lý tư vấn của ${tenST}. ${xưngKhachDauCau} đang muốn mua sản phẩm nào (Tivi, Tủ lạnh, Máy giặt, Máy lạnh...) hay xem chương trình khuyến mãi ạ?`;
    return {
      text,
      products: [],
      quickReplies: buildMainCategoryQuickReplies(),
      nextState: { stage: "choose_category" },
      model: "dmx-flow",
      elapsedMs: Date.now() - t0,
    };
  }

  // 10. Các câu hỏi tự do khác / hỏi trả góp / gửi ảnh sản phẩm / để lại SĐT -> Gemini AI xử lý thông minh
  let enrichedUserText = userText;
  if (pl === "DMX_INSTALLMENT") {
    enrichedUserText = "Khách muốn hỏi chi tiết thủ tục mua trả góp 0% (cần giấy tờ gì, trả trước bao nhiêu, duyệt nhanh không).";
  }
  if (state?.selectedProduct) {
    enrichedUserText = `[Sản phẩm khách đang hỏi: ${state.selectedProduct.name}, giá ${state.selectedProduct.priceText}, link ${state.selectedProduct.url}]\n${enrichedUserText}`;
  } else if (Array.isArray(state?.lastProducts) && state.lastProducts.length > 0) {
    const summary = state.lastProducts.map((p, i) => `${i + 1}. ${p.name} (${p.priceText})`).join("; ");
    enrichedUserText = `[5 mẫu vừa gửi cho khách: ${summary}]\n${enrichedUserText}`;
  }

  const ai = await generateFacebookAiReply({
    pageRow,
    history: chatHistory,
    userText: enrichedUserText,
    imageInline,
    geminiKeys,
    customerName,
  });

  const qrs = detectedCat && detectedCat.catId !== "gia-dung"
    ? buildPriceTierQuickReplies(detectedCat.catId, detectedCat.searchKey)
    : state?.catId
      ? [makeQuickReply("🏠 Chọn SP khác", "DMX_MENU"), makeQuickReply("🎁 Khuyến mãi", "DMX_PROMO"), makeQuickReply("📞 Gặp nhân viên", "DMX_STAFF")]
      : [makeQuickReply("📺 Tivi", "DMX_CAT:tivi"), makeQuickReply("❄️ Tủ lạnh", "DMX_CAT:tu-lanh"), makeQuickReply("🌬️ Máy lạnh", "DMX_CAT:may-lanh"), makeQuickReply("🎁 Khuyến mãi", "DMX_PROMO")];

  const nextStateAfterAi = detectedCat
    ? { ...state, catId: detectedCat.catId, searchKey: detectedCat.searchKey, keywords: detectedKeywords, stage: "await_price" }
    : state;

  return {
    text: ai.text,
    products: [],
    quickReplies: qrs,
    nextState: nextStateAfterAi,
    model: ai.model,
    elapsedMs: ai.elapsedMs,
  };
}

function extractVietnamesePhones(text) {
  const matches = String(text || "").match(/(?:\+?84|0)(?:3|5|7|8|9)(?:[\s.\-]?\d){8}\b/g) || [];
  const normalized = [];
  for (const raw of matches) {
    const digits = raw.replace(/\D/g, "");
    const phone = digits.startsWith("84") && digits.length === 11 ? `0${digits.slice(2)}` : digits;
    if (phone.length === 10 && !normalized.includes(phone)) normalized.push(phone);
  }
  return normalized;
}

async function notifyOwnerLineForMessengerLead(env, pageRow, customerName, phones, userText) {
  if (!env.DB || !env.LINE_CHANNEL_ACCESS_TOKEN || Number(pageRow.bao_tin_line_khi_co_sdt || 0) !== 1) return;
  try {
    const link = await env.DB
      .prepare("SELECT line_user_id FROM dmx_line_lien_ket WHERE nguoi_dung_id = ? LIMIT 1")
      .bind(pageRow.nguoi_dung_id)
      .first();
    if (!link?.line_user_id) return;
    const pageLabel = String(pageRow.ten_fanpage || pageRow.ten_sieu_thi || pageRow.page_id);
    const khachLabel = customerName || "Khách Messenger";
    const msg = [
      `📩 KHÁCH MESSENGER ĐỂ LẠI SĐT`,
      `• Fanpage: ${pageLabel}`,
      `• Khách: ${khachLabel}`,
      `• SĐT: ${phones.join(", ")}`,
      `• Tin nhắn: "${String(userText || "").slice(0, 260)}"`,
    ].join("\n");
    await pushReport(env.LINE_CHANNEL_ACCESS_TOKEN, link.line_user_id, { text: msg });
  } catch (err) {
    console.error("LINE lead alert failed", err);
  }
}

async function subscribeFacebookPageToWebhook(pageId, pageToken) {
  if (!pageId || !pageToken) return { ok: false, error: "missing_params" };
  try {
    const res = await fetch(
      `${FB_GRAPH_API_BASE}/${encodeURIComponent(pageId)}/subscribed_apps?subscribed_fields=messages,messaging_postbacks,message_echoes`,
      {
        method: "POST",
        headers: { Authorization: `Bearer ${pageToken}` },
      }
    );
    const body = await res.json().catch(() => ({}));
    console.log("FB subscribed_apps result", pageId, res.status, JSON.stringify(body).slice(0, 220));
    return { ok: res.ok && Boolean(body?.success), status: res.status, error: body?.error?.message || "" };
  } catch (err) {
    console.error("FB subscribed_apps error", pageId, err);
    return { ok: false, error: err instanceof Error ? err.message : "network_error" };
  }
}

async function handleFacebookWebhook(request, env, ctx) {
  const url = new URL(request.url);
  if (request.method === "GET") {
    const mode = url.searchParams.get("hub.mode") || "";
    const verifyToken = url.searchParams.get("hub.verify_token") || "";
    const challenge = url.searchParams.get("hub.challenge") || "";
    if (mode !== "subscribe" || !verifyToken || !challenge) {
      return new Response("Forbidden", { status: 403 });
    }
    const envVerify = String(env.FB_VERIFY_TOKEN || "").trim();
    if (envVerify && (await timingSafeEqualSecret(verifyToken, envVerify))) {
      console.log("FB webhook GET verified via env");
      return new Response(challenge, { status: 200, headers: { "Content-Type": "text/plain; charset=utf-8" } });
    }
    if (env.DB) {
      try {
        const { results } = await env.DB
          .prepare("SELECT verify_token FROM dmx_fb_messenger_pages WHERE verify_token <> ''")
          .all();
        for (const row of results || []) {
          if (await timingSafeEqualSecret(verifyToken, String(row.verify_token || ""))) {
            console.log("FB webhook GET verified via D1");
            return new Response(challenge, { status: 200, headers: { "Content-Type": "text/plain; charset=utf-8" } });
          }
        }
      } catch (err) {
        console.error("FB verify token query error", err);
      }
    }
    console.warn("FB webhook GET verify failed");
    return new Response("Forbidden", { status: 403 });
  }

  if (request.method !== "POST") {
    return new Response("Method Not Allowed", { status: 405 });
  }

  const signature = String(request.headers.get("x-hub-signature-256") || "").trim();
  if (!/^sha256=[a-f0-9]{64}$/i.test(signature)) {
    console.warn("FB webhook POST 401: missing or malformed signature");
    return new Response("Invalid signature", { status: 401 });
  }

  const rawBody = await request.text();
  let payload;
  try {
    payload = JSON.parse(rawBody);
  } catch {
    console.warn("FB webhook POST invalid JSON");
    return new Response("Invalid JSON", { status: 400 });
  }

  const entries = Array.isArray(payload?.entry) ? payload.entry : [];
  const pageIds = [...new Set(entries.map(e => String(e?.id || "").trim()).filter(Boolean))];
  const envSecret = String(env.FB_APP_SECRET || "").trim();
  const pageSecretMap = new Map();

  if (env.DB) {
    for (const pid of pageIds.slice(0, 5)) {
      const row = await env.DB
        .prepare("SELECT app_secret_enc FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1")
        .bind(pid)
        .first()
        .catch(() => null);
      if (row?.app_secret_enc) {
        const dec = await decryptFbSecret(env, row.app_secret_enc);
        if (dec) pageSecretMap.set(pid, dec);
      }
    }
  }

  const uniquePageSecrets = [...new Set(pageSecretMap.values())];
  if (!envSecret && uniquePageSecrets.length === 0) {
    console.error("FB webhook POST 503: no app secret configured", { pageIds });
    return new Response("Facebook App Secret is not configured", { status: 503 });
  }

  const envSecretMatched = envSecret ? await verifyFacebookSignature(rawBody, signature, envSecret) : false;
  const matchedSecrets = new Set();
  for (const sec of uniquePageSecrets) {
    if (sec === envSecret && envSecretMatched) {
      matchedSecrets.add(sec);
      continue;
    }
    if (await verifyFacebookSignature(rawBody, signature, sec)) {
      matchedSecrets.add(sec);
    }
  }

  if (!envSecretMatched && matchedSecrets.size === 0) {
    console.error("FB webhook POST 401: invalid signature", { pageIds, secretCount: uniquePageSecrets.length + (envSecret ? 1 : 0) });
    return new Response("Invalid signature", { status: 401 });
  }

  // Chỉ xử lý đúng các entry thuộc Fanpage có App Secret khớp chữ ký (chống giả mạo chéo tenant trong cùng 1 payload)
  const authorizedEntries = entries.filter(e => {
    const pid = String(e?.id || "").trim();
    if (!pid) return false;
    const pageSec = pageSecretMap.get(pid);
    if (pageSec) return matchedSecrets.has(pageSec);
    return envSecretMatched;
  });

  if (authorizedEntries.length < entries.length) {
    console.warn("FB webhook dropped unauthorized cross-tenant entries", {
      total: entries.length,
      authorized: authorizedEntries.length,
    });
  }

  console.log("FB webhook POST accepted", { object: payload?.object, pageIds, entryCount: authorizedEntries.length });

  if (payload?.object !== "page" || authorizedEntries.length === 0) {
    return new Response("EVENT_RECEIVED", { status: 200 });
  }

  ctx.waitUntil(processFacebookWebhookEntries(authorizedEntries, env));
  return new Response("EVENT_RECEIVED", { status: 200 });
}

async function processFacebookWebhookEntries(entries, env) {
  if (!env.DB) return;
  for (const entry of entries || []) {
    const pageId = String(entry?.id || "").trim();
    const events = Array.isArray(entry?.messaging) ? entry.messaging : [];
    if (!pageId || !events.length) {
      console.log("FB entry skipped (no messaging events)", { pageId, keys: Object.keys(entry || {}) });
      continue;
    }

    const pageRow = await env.DB
      .prepare("SELECT * FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1")
      .bind(pageId)
      .first()
      .catch(() => null);
    if (!pageRow || !pageRow.page_access_token_enc) {
      console.warn("FB page not configured in D1", { entryPageId: pageId, hasRow: Boolean(pageRow) });
      continue;
    }

    for (const ev of events) {
      console.log("FB messaging event", {
        pageId,
        batAi: Number(pageRow.bat_ai),
        senderId: String(ev?.sender?.id || ""),
        recipientId: String(ev?.recipient?.id || ""),
        isEcho: Boolean(ev?.message?.is_echo),
        hasText: Boolean(ev?.message?.text),
        hasPostback: Boolean(ev?.postback),
      });
      await handleFacebookMessagingEvent(pageRow, ev, env).catch(err => {
        console.error("FB messaging event error", pageId, err);
      });
    }
  }
}

async function handleFacebookMessagingEvent(pageRow, event, env) {
  const db = env.DB;
  const pageId = String(pageRow.page_id);
  const isoNow = new Date().toISOString();

  // 1. Xử lý message_echoes:
  //    - Nếu metadata là của chính bot AI -> bỏ qua.
  //    - Nếu khách CHƯA từng nhắn tin nào (tin chào tự động từ Quảng cáo Facebook / Instant Reply) -> lưu ngữ cảnh, KHÔNG tạm dừng AI!
  //    - Nếu khách ĐÃ nhắn và sau đó nhân viên nhắn tay trên Meta Business Suite -> tự tạm dừng AI để không cướp lời nhân viên.
  if (event?.message?.is_echo === true) {
    const customerPsid = String(event?.recipient?.id || "").trim();
    if (!customerPsid || customerPsid === pageId) return;
    if (String(event?.message?.metadata || "") === FB_AI_BOT_METADATA) return;

    const existing = await db
      .prepare("SELECT * FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid = ? LIMIT 1")
      .bind(pageId, customerPsid)
      .first();
    const echoMid = String(event?.message?.mid || "");
    const prevBotMids = String(existing?.mid_cuoi || "").split("|").slice(1).filter(Boolean);
    if (echoMid && prevBotMids.includes(echoMid)) return;

    let rawHistory = [];
    try { rawHistory = JSON.parse(String(existing?.lich_su_json || "[]")); } catch { rawHistory = []; }
    const { chatHistory, state } = splitHistoryAndState(rawHistory);
    const hasCustomerMsg = chatHistory.some(h => h.role === "user");

    const staffText = String(event?.message?.text || "").trim();
    if (staffText) {
      const prefix = hasCustomerMsg ? "[Nhân viên]: " : "[Chào tự động]: ";
      chatHistory.push({ role: "model", text: `${prefix}${staffText.slice(0, 600)}`, ts: Date.now() });
    }

    const pauseMins = Math.max(0, Math.min(1440, Number(pageRow.phut_tam_dung_khi_nv_tra_loi ?? 60)));
    const tamDungDen = hasCustomerMsg && pauseMins > 0 ? Date.now() + pauseMins * 60_000 : Number(existing?.tam_dung_den || 0);

    await db
      .prepare(
        `INSERT INTO dmx_fb_messenger_threads (page_id, sender_psid, ten_khach, lich_su_json, tam_dung_den, mid_cuoi, da_bao_sdt, ngay_cap_nhat)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(page_id, sender_psid) DO UPDATE SET
           lich_su_json = excluded.lich_su_json,
           tam_dung_den = excluded.tam_dung_den,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      )
      .bind(
        pageId,
        customerPsid,
        String(existing?.ten_khach || ""),
        JSON.stringify(combineHistoryAndState(chatHistory, state)),
        tamDungDen,
        String(existing?.mid_cuoi || ""),
        Number(existing?.da_bao_sdt || 0),
        isoNow
      )
      .run();
    return;
  }

  // 2. Chỉ xử lý tin nhắn đến từ khách hàng (message hoặc postback) khi AI đang bật
  if (Number(pageRow.bat_ai) !== 1) return;
  const senderPsid = String(event?.sender?.id || "").trim();
  if (!senderPsid || senderPsid === pageId) return;

  const isMsg = Boolean(event?.message && !event.message.is_echo);
  const isPostback = Boolean(event?.postback);
  if (!isMsg && !isPostback) return;

  const quickReplyPayload = isMsg ? String(event.message.quick_reply?.payload || "").trim() : "";
  const postbackPayload = isPostback ? String(event.postback.payload || "").trim() : "";
  const actionPayload = quickReplyPayload || postbackPayload;

  const userText = isMsg
    ? String(event.message.text || "").trim()
    : String(event.postback.title || event.postback.payload || "").trim();

  let imageUrl = "";
  if (isMsg && Array.isArray(event.message.attachments)) {
    const imgAtt = event.message.attachments.find(a => a?.type === "image" && a?.payload?.url);
    if (imgAtt?.payload?.url) imageUrl = String(imgAtt.payload.url);
  }
  if (!userText && !imageUrl && !actionPayload) return;

  const incomingMid = String(event?.message?.mid || `pb_${event?.timestamp || Date.now()}`);
  const existing = await db
    .prepare("SELECT * FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid = ? LIMIT 1")
    .bind(pageId, senderPsid)
    .first();

  const prevMidParts = String(existing?.mid_cuoi || "").split("|");
  const prevInMid = prevMidParts[0] || "";
  if (incomingMid && prevInMid && incomingMid === prevInMid) {
    return; // Chống Meta retry gửi trùng tin
  }

  let rawHistory = [];
  try { rawHistory = JSON.parse(String(existing?.lich_su_json || "[]")); } catch { rawHistory = []; }
  const { chatHistory, state } = splitHistoryAndState(rawHistory);

  const phones = extractVietnamesePhones(userText);
  const tamDungDen = Number(existing?.tam_dung_den || 0);

  // Nếu nhân viên đang tiếp quản hội thoại -> chỉ lưu tin nhắn khách vào ngữ cảnh, không tự trả lời
  if (tamDungDen > Date.now()) {
    const recordedText = userText || "[Khách gửi hình ảnh]";
    chatHistory.push({ role: "user", text: recordedText.slice(0, 600), ts: Date.now() });
    await db
      .prepare(
        `INSERT INTO dmx_fb_messenger_threads (page_id, sender_psid, ten_khach, lich_su_json, tam_dung_den, mid_cuoi, da_bao_sdt, ngay_cap_nhat)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(page_id, sender_psid) DO UPDATE SET
           lich_su_json = excluded.lich_su_json,
           mid_cuoi = excluded.mid_cuoi,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      )
      .bind(
        pageId,
        senderPsid,
        String(existing?.ten_khach || ""),
        JSON.stringify(combineHistoryAndState(chatHistory, state)),
        tamDungDen,
        `${incomingMid}|${prevMidParts.slice(1).join("|")}`,
        Number(existing?.da_bao_sdt || 0),
        isoNow
      )
      .run();
    return;
  }

  // Đánh dấu sớm incomingMid để tránh trùng lặp nếu Meta gửi song song
  await db
    .prepare(
      `INSERT INTO dmx_fb_messenger_threads (page_id, sender_psid, ten_khach, lich_su_json, tam_dung_den, mid_cuoi, da_bao_sdt, ngay_cap_nhat)
       VALUES (?, ?, ?, ?, 0, ?, ?, ?)
       ON CONFLICT(page_id, sender_psid) DO UPDATE SET
         mid_cuoi = excluded.mid_cuoi,
         ngay_cap_nhat = excluded.ngay_cap_nhat`
    )
    .bind(
      pageId,
      senderPsid,
      String(existing?.ten_khach || ""),
      JSON.stringify(combineHistoryAndState(chatHistory, state)),
      `${incomingMid}|${prevMidParts.slice(1).join("|")}`,
      Number(existing?.da_bao_sdt || 0),
      isoNow
    )
    .run();

  const pageToken = await decryptFbSecret(env, pageRow.page_access_token_enc);
  if (!pageToken) return;

  sendFacebookSenderAction(pageToken, senderPsid, "typing_on").catch(() => {});

  let customerName = String(existing?.ten_khach || "");
  if (!customerName) {
    customerName = await fetchFacebookUserName(pageToken, senderPsid);
  }

  const [geminiKeys, imageInline] = await Promise.all([
    loadUserGeminiKeys(env, pageRow.nguoi_dung_id),
    imageUrl ? fetchFacebookImageInlineData(imageUrl) : Promise.resolve(null),
  ]);

  const plan = await planMessengerSalesReply({
    pageRow,
    chatHistory,
    state,
    userText,
    payload: actionPayload,
    imageInline,
    geminiKeys,
    customerName,
  });

  const sentMids = [];
  if (Array.isArray(plan.products) && plan.products.length > 0) {
    const s1 = await sendFacebookTextMessage(pageToken, senderPsid, plan.text);
    if (s1.ok && s1.messageId) sentMids.push(s1.messageId);
    const s2 = await sendFacebookProductCarousel(pageToken, senderPsid, plan.products, plan.quickReplies);
    if (!s2.ok && !s1.ok) return;
    if (s2.ok && s2.messageId) sentMids.push(s2.messageId);
  } else {
    const s1 = await sendFacebookTextMessage(pageToken, senderPsid, plan.text, plan.quickReplies);
    if (!s1.ok) return;
    if (s1.messageId) sentMids.push(s1.messageId);
  }

  chatHistory.push({ role: "user", text: (userText || actionPayload || "[Khách gửi hình ảnh]").slice(0, 600), ts: Date.now() });
  const botLogText = plan.products?.length
    ? `${plan.text} [${plan.products.map(p => `${p.name} - ${p.priceText}`).join(" | ")}]`
    : plan.text;
  chatHistory.push({ role: "model", text: botLogText.slice(0, 800), ts: Date.now() });

  let daBaoSdt = Number(existing?.da_bao_sdt || 0);
  if (phones.length > 0) {
    await notifyOwnerLineForMessengerLead(env, pageRow, customerName, phones, userText);
    daBaoSdt = 1;
  }

  let newTamDungDen = 0;
  if (plan.requestHumanPause) {
    const pauseMins = Math.max(0, Math.min(1440, Number(pageRow.phut_tam_dung_khi_nv_tra_loi ?? 60)));
    newTamDungDen = pauseMins > 0 ? Date.now() + pauseMins * 60_000 : 0;
  }

  const doneIso = new Date().toISOString();
  await db.batch([
    db
      .prepare(
        `UPDATE dmx_fb_messenger_threads
         SET ten_khach = ?, lich_su_json = ?, tam_dung_den = ?, mid_cuoi = ?, da_bao_sdt = ?, ngay_cap_nhat = ?
         WHERE page_id = ? AND sender_psid = ?`
      )
      .bind(
        customerName,
        JSON.stringify(combineHistoryAndState(chatHistory, plan.nextState)),
        newTamDungDen,
        `${incomingMid}|${sentMids.join("|")}`,
        daBaoSdt,
        doneIso,
        pageId,
        senderPsid
      ),
    db
      .prepare(
        `UPDATE dmx_fb_messenger_pages
         SET tong_tin_da_tra_loi = COALESCE(tong_tin_da_tra_loi, 0) + 1,
             lan_tra_loi_cuoi = ?,
             ngay_cap_nhat = ?
         WHERE page_id = ?`
      )
      .bind(doneIso, doneIso, pageId),
  ]);
}

function serializeFacebookPageRow(row, threads = []) {
  const now = Date.now();
  return {
    page_id: String(row.page_id || ""),
    ten_fanpage: String(row.ten_fanpage || ""),
    co_token: Boolean(String(row.page_access_token_enc || "").trim()),
    token_cuoi: String(row.token_cuoi || ""),
    co_app_secret: Number(row.co_app_secret || 0) === 1 || Boolean(String(row.app_secret_enc || "").trim()),
    verify_token: String(row.verify_token || ""),
    bat_ai: Number(row.bat_ai || 0) === 1,
    ten_sieu_thi: String(row.ten_sieu_thi || ""),
    dia_chi: String(row.dia_chi || ""),
    gio_mo_cua: String(row.gio_mo_cua || "08:00 - 22:00 hàng ngày"),
    hotline: String(row.hotline || ""),
    kien_thuc: String(row.kien_thuc || ""),
    giong_dieu: String(row.giong_dieu || ""),
    phut_tam_dung_khi_nv_tra_loi: Number(row.phut_tam_dung_khi_nv_tra_loi ?? 60),
    bao_tin_line_khi_co_sdt: Number(row.bao_tin_line_khi_co_sdt ?? 1) === 1,
    tong_tin_da_tra_loi: Number(row.tong_tin_da_tra_loi || 0),
    lan_tra_loi_cuoi: String(row.lan_tra_loi_cuoi || ""),
    ngay_cap_nhat: String(row.ngay_cap_nhat || ""),
    hoi_thoai_gan_day: threads.map(t => {
      let tinCuoi = "";
      try {
        const arr = JSON.parse(String(t.lich_su_json || "[]"));
        const { chatHistory } = splitHistoryAndState(arr);
        if (chatHistory.length) {
          tinCuoi = String(chatHistory[chatHistory.length - 1]?.text || "").slice(0, 120);
        }
      } catch {}
      const tamDungDen = Number(t.tam_dung_den || 0);
      return {
        sender_psid: String(t.sender_psid || ""),
        ten_khach: String(t.ten_khach || ""),
        tin_cuoi: tinCuoi,
        tam_dung_den: tamDungDen,
        dang_tam_dung: tamDungDen > now,
        da_bao_sdt: Number(t.da_bao_sdt || 0) === 1,
        ngay_cap_nhat: String(t.ngay_cap_nhat || ""),
      };
    }),
  };
}

async function handleDmxFacebookMessengerApi(request, env, url, user, ctx = null) {
  const db = getDb(env);
  const path = url.pathname;
  const method = request.method.toUpperCase();
  const origin = `${url.protocol}//${url.host}`;

  if (method === "GET" && path === "/api/dmx/fb-messenger/pages") {
    const isSuper = isRootSuperAdmin(user);
    const { results: pageRows } = isSuper
      ? await db
          .prepare(
            `SELECT p.*, u.username AS chu_tai_khoan
             FROM dmx_fb_messenger_pages p
             LEFT JOIN dmx_users u ON u.id = p.nguoi_dung_id
             ORDER BY CASE WHEN p.nguoi_dung_id = ? THEN 0 ELSE 1 END ASC, p.ngay_cap_nhat DESC`
          )
          .bind(user.id)
          .all()
      : await db
          .prepare("SELECT * FROM dmx_fb_messenger_pages WHERE nguoi_dung_id = ? ORDER BY ngay_cap_nhat DESC")
          .bind(user.id)
          .all();
    const pages = [];
    for (const row of pageRows || []) {
      const { results: threadRows } = await db
        .prepare("SELECT * FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid NOT LIKE '__test_sim__%' ORDER BY ngay_cap_nhat DESC LIMIT 12")
        .bind(row.page_id)
        .all();
      const serialized = serializeFacebookPageRow(row, threadRows || []);
      if (isSuper && row.chu_tai_khoan && String(row.nguoi_dung_id) !== String(user.id)) {
        serialized.chu_tai_khoan = String(row.chu_tai_khoan);
        if (!serialized.ten_fanpage.startsWith(`[${row.chu_tai_khoan}]`)) {
          serialized.ten_fanpage = `[${row.chu_tai_khoan}] ${serialized.ten_fanpage}`;
        }
      }
      pages.push(serialized);
    }
    return jsonResponse({
      pages,
      webhook_url: `${origin}/fb/webhook`,
      privacy_url: `${origin}/fb/privacy`,
      terms_url: `${origin}/fb/terms`,
      global_app_secret_set: Boolean(String(env.FB_APP_SECRET || "").trim()),
    });
  }

  if (method === "POST" && path === "/api/dmx/fb-messenger/pages") {
    const body = await request.json().catch(() => ({}));
    const pageId = String(body?.page_id || "").trim();
    if (!/^\d{5,30}$/.test(pageId)) {
      return jsonResponse({ loi: "Page ID Facebook không hợp lệ (chỉ gồm chữ số)." }, 400);
    }
    const existing = await db
      .prepare("SELECT * FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1")
      .bind(pageId)
      .first();
    if (existing && String(existing.nguoi_dung_id) !== user.id && !isRootSuperAdmin(user)) {
      return jsonResponse({ loi: "Fanpage này đã được gắn vào tài khoản khác." }, 403);
    }

    const rawToken = String(body?.page_access_token || "").trim();
    let tokenEnc = String(existing?.page_access_token_enc || "");
    let tokenCuoi = String(existing?.token_cuoi || "");
    if (rawToken) {
      tokenEnc = await encryptFbSecret(env, rawToken);
      tokenCuoi = rawToken.slice(-4);
    }

    const rawAppSecret = String(body?.app_secret || "").trim();
    let appSecretEnc = String(existing?.app_secret_enc || "");
    let coAppSecret = Number(existing?.co_app_secret || 0);
    if (rawAppSecret) {
      appSecretEnc = await encryptFbSecret(env, rawAppSecret);
      coAppSecret = 1;
    }

    const batAi = typeof body?.bat_ai === "boolean" ? (body.bat_ai ? 1 : 0) : Number(existing?.bat_ai ?? 0);
    if (batAi === 1 && !tokenEnc) {
      return jsonResponse({ loi: "Vui lòng nhập Page Access Token trước khi bật AI trả lời Messenger." }, 400);
    }

    const verifyToken =
      String(existing?.verify_token || "").trim() ||
      String(body?.verify_token || "").trim() ||
      `dmx_fb_${generateSaltHex(12)}`;

    const tenFanpage = String(body?.ten_fanpage ?? existing?.ten_fanpage ?? `Fanpage ${pageId}`).trim().slice(0, 120);
    const tenSieuThi = String(body?.ten_sieu_thi ?? existing?.ten_sieu_thi ?? tenFanpage).trim().slice(0, 160);
    const diaChi = String(body?.dia_chi ?? existing?.dia_chi ?? "").trim().slice(0, 300);
    const gioMoCua = String(body?.gio_mo_cua ?? existing?.gio_mo_cua ?? "08:00 - 22:00 hàng ngày").trim().slice(0, 120);
    const hotline = String(body?.hotline ?? existing?.hotline ?? "").trim().slice(0, 80);
    const kienThuc = String(body?.kien_thuc ?? existing?.kien_thuc ?? "").trim().slice(0, 12000);
    const giongDieu = String(
      body?.giong_dieu ?? existing?.giong_dieu ?? "thân thiện, lịch sự, xưng em và gọi khách là anh/chị, ngắn gọn dễ hiểu"
    )
      .trim()
      .slice(0, 400);
    const phutTamDung = Math.max(0, Math.min(1440, Number(body?.phut_tam_dung_khi_nv_tra_loi ?? existing?.phut_tam_dung_khi_nv_tra_loi ?? 60) || 0));
    const baoTinLine =
      typeof body?.bao_tin_line_khi_co_sdt === "boolean"
        ? body.bao_tin_line_khi_co_sdt
          ? 1
          : 0
        : Number(existing?.bao_tin_line_khi_co_sdt ?? 1);

    const isoNow = new Date().toISOString();
    const ownerId = existing ? String(existing.nguoi_dung_id) : user.id;

    await db
      .prepare(
        `INSERT INTO dmx_fb_messenger_pages (
           page_id, nguoi_dung_id, ten_fanpage, page_access_token_enc, token_cuoi,
           app_secret_enc, co_app_secret, verify_token, bat_ai,
           ten_sieu_thi, dia_chi, gio_mo_cua, hotline, kien_thuc, giong_dieu,
           phut_tam_dung_khi_nv_tra_loi, bao_tin_line_khi_co_sdt,
           tong_tin_da_tra_loi, lan_tra_loi_cuoi, ngay_tao, ngay_cap_nhat
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, '', ?, ?)
         ON CONFLICT(page_id) DO UPDATE SET
           ten_fanpage = excluded.ten_fanpage,
           page_access_token_enc = excluded.page_access_token_enc,
           token_cuoi = excluded.token_cuoi,
           app_secret_enc = excluded.app_secret_enc,
           co_app_secret = excluded.co_app_secret,
           verify_token = excluded.verify_token,
           bat_ai = excluded.bat_ai,
           ten_sieu_thi = excluded.ten_sieu_thi,
           dia_chi = excluded.dia_chi,
           gio_mo_cua = excluded.gio_mo_cua,
           hotline = excluded.hotline,
           kien_thuc = excluded.kien_thuc,
           giong_dieu = excluded.giong_dieu,
           phut_tam_dung_khi_nv_tra_loi = excluded.phut_tam_dung_khi_nv_tra_loi,
           bao_tin_line_khi_co_sdt = excluded.bao_tin_line_khi_co_sdt,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      )
      .bind(
        pageId,
        ownerId,
        tenFanpage,
        tokenEnc,
        tokenCuoi,
        appSecretEnc,
        coAppSecret,
        verifyToken,
        batAi,
        tenSieuThi,
        diaChi,
        gioMoCua,
        hotline,
        kienThuc,
        giongDieu,
        phutTamDung,
        baoTinLine,
        isoNow,
        isoNow
      )
      .run();

    const saved = await db
      .prepare("SELECT * FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1")
      .bind(pageId)
      .first();
    if (batAi === 1 && tokenEnc && typeof ctx?.waitUntil === "function") {
      ctx.waitUntil(
        (async () => {
          const decToken = rawToken || (await decryptFbSecret(env, tokenEnc));
          if (decToken) await subscribeFacebookPageToWebhook(pageId, decToken);
        })()
      );
    }
    return jsonResponse({
      ok: true,
      page: serializeFacebookPageRow(saved, []),
      webhook_url: `${origin}/fb/webhook`,
      privacy_url: `${origin}/fb/privacy`,
      terms_url: `${origin}/fb/terms`,
    });
  }

  if (method === "DELETE" && path === "/api/dmx/fb-messenger/pages") {
    const pageId = String(url.searchParams.get("page_id") || "").trim();
    if (!/^\d{5,30}$/.test(pageId)) {
      return jsonResponse({ loi: "Page ID không hợp lệ." }, 400);
    }
    const existing = await db
      .prepare("SELECT nguoi_dung_id FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1")
      .bind(pageId)
      .first();
    if (!existing) return jsonResponse({ loi: "Không tìm thấy Fanpage." }, 404);
    if (String(existing.nguoi_dung_id) !== user.id && !isRootSuperAdmin(user)) {
      return jsonResponse({ loi: "Bạn không có quyền xóa cấu hình Fanpage này." }, 403);
    }
    await db.batch([
      db.prepare("DELETE FROM dmx_fb_messenger_threads WHERE page_id = ?").bind(pageId),
      db.prepare("DELETE FROM dmx_fb_messenger_pages WHERE page_id = ?").bind(pageId),
    ]);
    return jsonResponse({ ok: true });
  }

  if (method === "POST" && path === "/api/dmx/fb-messenger/test") {
    const body = await request.json().catch(() => ({}));
    const cauHoi = String(body?.cau_hoi || "").trim();
    const testPayload = String(body?.payload || "").trim();
    const isResetRequested = Boolean(body?.reset) || /^(reset|lam moi|bat dau lai|chat moi|xoa lich su)$/i.test(foldViSimple(cauHoi));
    const pageId = String(body?.page_id || "").trim();
    const simPageId = pageId || "__test_default__";
    const simPsid = `__test_sim__${user.id}`;

    if (isResetRequested) {
      await db
        .prepare("DELETE FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid = ?")
        .bind(simPageId, simPsid)
        .run()
        .catch(() => {});
      if (!cauHoi || /^(reset|lam moi|bat dau lai|chat moi|xoa lich su)$/i.test(foldViSimple(cauHoi))) {
        return jsonResponse({
          ok: true,
          tra_loi: "🔄 Đã làm mới cuộc hội thoại giả lập! Bạn có thể nhập nhu cầu mới (ví dụ: \"tivi\", \"tủ lạnh\", \"khuyến mãi\"...) để thử lại từ đầu.",
          model: "dmx-flow",
          thoi_gian_ms: 0,
          san_pham: [],
          nut_nhanh: buildMainCategoryQuickReplies().map(q => q.title),
          nut_nhanh_chi_tiet: buildMainCategoryQuickReplies().map(q => ({ title: q.title, payload: q.payload })),
        });
      }
    }

    if (!cauHoi && !testPayload) {
      return jsonResponse({ loi: "Vui lòng nhập câu hỏi khách hàng để thử AI." }, 400);
    }

    let pageRow = null;
    if (pageId) {
      pageRow = isRootSuperAdmin(user)
        ? await db.prepare("SELECT * FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1").bind(pageId).first()
        : await db
            .prepare("SELECT * FROM dmx_fb_messenger_pages WHERE page_id = ? AND nguoi_dung_id = ? LIMIT 1")
            .bind(pageId, user.id)
            .first();
    }
    const effectivePage = {
      ten_fanpage: String(body?.ten_fanpage ?? pageRow?.ten_fanpage ?? "Fanpage Điện Máy Xanh"),
      ten_sieu_thi: String(body?.ten_sieu_thi ?? pageRow?.ten_sieu_thi ?? "Siêu thị Điện Máy Xanh"),
      dia_chi: String(body?.dia_chi ?? pageRow?.dia_chi ?? ""),
      gio_mo_cua: String(body?.gio_mo_cua ?? pageRow?.gio_mo_cua ?? "08:00 - 22:00 hàng ngày"),
      hotline: String(body?.hotline ?? pageRow?.hotline ?? ""),
      kien_thuc: String(body?.kien_thuc ?? pageRow?.kien_thuc ?? ""),
      giong_dieu: String(body?.giong_dieu ?? pageRow?.giong_dieu ?? ""),
    };

    // Khôi phục ngữ cảnh giả lập nhiều lượt (tự hết hạn sau 15 phút không nhắn để tránh giữ ngữ cảnh cũ)
    let chatHistory = [];
    let state = {};
    if (!isResetRequested) {
      const simThread = await db
        .prepare("SELECT lich_su_json, ngay_cap_nhat FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid = ? LIMIT 1")
        .bind(simPageId, simPsid)
        .first()
        .catch(() => null);
      if (simThread?.lich_su_json) {
        const updatedMs = Date.parse(String(simThread.ngay_cap_nhat || "")) || 0;
        if (updatedMs > 0 && Date.now() - updatedMs <= 15 * 60_000) {
          try {
            const parsed = splitHistoryAndState(JSON.parse(String(simThread.lich_su_json)));
            chatHistory = parsed.chatHistory;
            state = parsed.state;
          } catch {}
        }
      }
    }

    const geminiKeys = await loadUserGeminiKeys(env, user.id);
    const plan = await planMessengerSalesReply({
      pageRow: effectivePage,
      chatHistory,
      state,
      userText: cauHoi,
      payload: testPayload,
      imageInline: null,
      geminiKeys,
      customerName: "Minh",
    });

    chatHistory.push({ role: "user", text: (cauHoi || testPayload).slice(0, 600), ts: Date.now() });
    const botLogText = plan.products?.length
      ? `${plan.text} [${plan.products.map(p => `${p.name} - ${p.priceText}`).join(" | ")}]`
      : plan.text;
    chatHistory.push({ role: "model", text: botLogText.slice(0, 800), ts: Date.now() });

    const doneIso = new Date().toISOString();
    await db
      .prepare(
        `INSERT INTO dmx_fb_messenger_threads (page_id, sender_psid, ten_khach, lich_su_json, tam_dung_den, mid_cuoi, da_bao_sdt, ngay_cap_nhat)
         VALUES (?, ?, 'Khách giả lập', ?, 0, '', 0, ?)
         ON CONFLICT(page_id, sender_psid) DO UPDATE SET
           lich_su_json = excluded.lich_su_json,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      )
      .bind(simPageId, simPsid, JSON.stringify(combineHistoryAndState(chatHistory, plan.nextState)), doneIso)
      .run()
      .catch(() => {});

    const lines = [plan.text];
    if (Array.isArray(plan.products) && plan.products.length > 0) {
      lines.push("");
      plan.products.forEach((p, idx) => {
        const oldStr = p.oldPriceText ? ` (gốc ${p.oldPriceText})` : "";
        const insStr = p.installment ? ` • ${p.installment}` : "";
        lines.push(`${idx + 1}. ${p.name}\n   Giá: ${p.priceText}${oldStr}${insStr}\n   ${p.url}`);
      });
    }
    if (Array.isArray(plan.quickReplies) && plan.quickReplies.length > 0) {
      lines.push(`\n[Nút chọn nhanh]: ${plan.quickReplies.map(q => q.title).join(" | ")}`);
    }
    return jsonResponse({
      ok: true,
      tra_loi: lines.join("\n"),
      model: plan.model || "dmx-flow",
      thoi_gian_ms: plan.elapsedMs || 0,
      san_pham: plan.products || [],
      nut_nhanh: (plan.quickReplies || []).map(q => q.title),
      nut_nhanh_chi_tiet: (plan.quickReplies || []).map(q => ({ title: q.title, payload: q.payload })),
    });
  }

  if (method === "POST" && path === "/api/dmx/fb-messenger/thread-control") {
    const body = await request.json().catch(() => ({}));
    const pageId = String(body?.page_id || "").trim();
    const senderPsid = String(body?.sender_psid || "").trim();
    const hanhDong = String(body?.hanh_dong || "").trim().toLowerCase();
    if (!pageId || !senderPsid) {
      return jsonResponse({ loi: "Thiếu page_id hoặc sender_psid." }, 400);
    }
    const pageRow = await db
      .prepare("SELECT nguoi_dung_id FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1")
      .bind(pageId)
      .first();
    if (!pageRow || (String(pageRow.nguoi_dung_id) !== user.id && !isRootSuperAdmin(user))) {
      return jsonResponse({ loi: "Không có quyền thao tác hội thoại này." }, 403);
    }
    const isoNow = new Date().toISOString();
    if (hanhDong === "resume") {
      await db
        .prepare("UPDATE dmx_fb_messenger_threads SET tam_dung_den = 0, ngay_cap_nhat = ? WHERE page_id = ? AND sender_psid = ?")
        .bind(isoNow, pageId, senderPsid)
        .run();
    } else if (hanhDong === "pause") {
      const mins = Math.max(5, Math.min(1440, Number(body?.so_phut || 60)));
      await db
        .prepare("UPDATE dmx_fb_messenger_threads SET tam_dung_den = ?, ngay_cap_nhat = ? WHERE page_id = ? AND sender_psid = ?")
        .bind(Date.now() + mins * 60_000, isoNow, pageId, senderPsid)
        .run();
    } else if (hanhDong === "clear") {
      await db
        .prepare("DELETE FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid = ?")
        .bind(pageId, senderPsid)
        .run();
    } else {
      return jsonResponse({ loi: "Hành động không hợp lệ (resume/pause/clear)." }, 400);
    }
    return jsonResponse({ ok: true });
  }

  if (method === "POST" && path === "/api/dmx/fb-messenger/publish") {
    const body = await request.json().catch(() => ({}));
    const pageId = String(body?.page_id || "").trim();
    if (!/^\d{5,30}$/.test(pageId)) {
      return jsonResponse({ loi: "Page ID Facebook không hợp lệ." }, 400);
    }

    const pageRow = await db
      .prepare("SELECT * FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1")
      .bind(pageId)
      .first();
    if (!pageRow) {
      return jsonResponse({ loi: "Không tìm thấy Fanpage này trong cấu hình AI Messenger." }, 404);
    }
    if (String(pageRow.nguoi_dung_id) !== user.id && !isRootSuperAdmin(user)) {
      return jsonResponse({ loi: "Bạn không có quyền đăng bài lên Fanpage này." }, 403);
    }

    const pageToken = await decryptFbSecret(env, pageRow.page_access_token_enc);
    if (!pageToken) {
      return jsonResponse(
        { loi: "Fanpage này chưa lưu Page Access Token trong tab 🤖 AI Mess. Hãy dán Token và bấm Lưu trước." },
        400
      );
    }

    const message = String(body?.message || "").trim().slice(0, 20000);
    const cheDoRaw = String(body?.che_do || "draft").trim().toLowerCase();
    const cheDo = cheDoRaw === "public" || cheDoRaw === "schedule" ? cheDoRaw : "draft";
    let scheduledTs = 0;
    if (cheDo === "schedule") {
      scheduledTs = Math.floor(Number(body?.scheduled_publish_time || 0));
      const nowSec = Math.floor(Date.now() / 1000);
      if (!Number.isFinite(scheduledTs) || scheduledTs < nowSec + 600) {
        return jsonResponse({ loi: "Facebook yêu cầu thời gian hẹn giờ phải cách hiện tại ít nhất 10 phút." }, 400);
      }
      if (scheduledTs > nowSec + 30 * 86400) {
        return jsonResponse({ loi: "Facebook chỉ hỗ trợ hẹn giờ đăng tối đa 30 ngày tới." }, 400);
      }
    }

    let imageBytes = null;
    let imageMime = "image/jpeg";
    let imageExt = "jpg";
    const rawImageB64 = String(body?.image_base64 || "").trim();
    if (rawImageB64) {
      const cleanedB64 = rawImageB64.replace(/^data:image\/[a-z0-9.+-]+;base64,/i, "").replace(/\s+/g, "");
      if (cleanedB64.length > 12_000_000) {
        return jsonResponse({ loi: "Ảnh đính kèm quá lớn (tối đa 8 MB). Hãy chọn hoặc nén ảnh nhỏ hơn." }, 400);
      }
      try {
        const bin = atob(cleanedB64);
        const bytes = new Uint8Array(bin.length);
        for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
        if (bytes.byteLength > 8_500_000) {
          return jsonResponse({ loi: "Ảnh đính kèm vượt quá giới hạn 8 MB." }, 400);
        }
        if (!isAllowedImageBytes(bytes)) {
          return jsonResponse({ loi: "Định dạng ảnh không hợp lệ (chỉ hỗ trợ JPEG, PNG, WebP)." }, 400);
        }
        imageBytes = bytes;
        if (bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) {
          imageMime = "image/png";
          imageExt = "png";
        } else if (bytes.length >= 12 && bytes[8] === 0x57 && bytes[9] === 0x45 && bytes[10] === 0x42 && bytes[11] === 0x50) {
          imageMime = "image/webp";
          imageExt = "webp";
        }
      } catch {
        return jsonResponse({ loi: "Dữ liệu ảnh base64 không hợp lệ." }, 400);
      }
    }

    if (!imageBytes && !message) {
      return jsonResponse({ loi: "Vui lòng nhập nội dung bài viết hoặc chọn ảnh trước khi đăng." }, 400);
    }

    const translateGraphError = (errObj, httpStatus) => {
      const code = Number(errObj?.code || 0);
      const rawMsg = String(errObj?.message || "").trim();
      const lower = rawMsg.toLowerCase();
      if (code === 190) {
        return "Page Access Token trong tab 🤖 AI Mess đã hết hạn hoặc bị thu hồi (mã 190). Hãy tạo lại Token mới trên Meta Developers rồi cập nhật ở tab 🤖 AI Mess.";
      }
      if (
        code === 200 ||
        code === 10 ||
        lower.includes("pages_manage_posts") ||
        lower.includes("permission") ||
        lower.includes("not authorized")
      ) {
        return (
          "Token AI Messenger hiện tại chưa có quyền đăng bài lên Trang (pages_manage_posts).\n\n" +
          "Cách bật dùng chung 1 Token cho cả AI Messenger & Đăng bài:\n" +
          "1. Mở Meta Developers → Công cụ → Graph API Explorer (chọn ứng dụng của bạn).\n" +
          "2. Thêm quyền: pages_messaging, pages_manage_posts, pages_read_engagement → chọn Fanpage → Tạo Page Access Token.\n" +
          "3. Dán Token mới đó vào tab 🤖 AI Mess → bấm Lưu.\n\n" +
          (rawMsg ? `Chi tiết Meta (mã ${code || httpStatus}): ${rawMsg}` : `HTTP ${httpStatus}`)
        );
      }
      if (code === 100 && lower.includes("schedule")) {
        return "Thời gian hẹn giờ không hợp lệ (Facebook yêu cầu từ 10 phút đến 30 ngày tới).";
      }
      return rawMsg ? `Facebook từ chối đăng bài (mã ${code || httpStatus}): ${rawMsg}` : `Facebook trả về lỗi HTTP ${httpStatus}.`;
    };

    const parseFbJson = async res => {
      const text = await res.text().catch(() => "");
      let parsed = null;
      try {
        parsed = text ? JSON.parse(text) : null;
      } catch {}
      return { ok: res.ok && !parsed?.error, status: res.status, data: parsed };
    };

    let postId = "";
    try {
      if (!imageBytes) {
        // Chỉ đăng chữ -> /{page_id}/feed
        const form = new URLSearchParams();
        form.set("access_token", pageToken);
        form.set("message", message);
        if (cheDo === "draft") {
          form.set("published", "false");
          form.set("unpublished_content_type", "DRAFT");
        } else if (cheDo === "schedule") {
          form.set("published", "false");
          form.set("scheduled_publish_time", String(scheduledTs));
        }
        const fbRes = await fetch(`${FB_GRAPH_API_BASE}/${encodeURIComponent(pageId)}/feed`, {
          method: "POST",
          headers: { "Content-Type": "application/x-www-form-urlencoded" },
          body: form.toString(),
        });
        const parsed = await parseFbJson(fbRes);
        if (!parsed.ok) {
          return jsonResponse({ loi: translateGraphError(parsed.data?.error, parsed.status) }, 400);
        }
        postId = String(parsed.data?.id || "");
      } else if (cheDo === "draft") {
        // Ảnh + Bản nháp: Bước 1 tải ảnh tạm lên /{page_id}/photos (published=false, temporary=true)
        const fd = new FormData();
        fd.append("access_token", pageToken);
        fd.append("published", "false");
        fd.append("temporary", "true");
        fd.append("source", new Blob([imageBytes], { type: imageMime }), `poster.${imageExt}`);
        const step1Res = await fetch(`${FB_GRAPH_API_BASE}/${encodeURIComponent(pageId)}/photos`, {
          method: "POST",
          body: fd,
        });
        const step1 = await parseFbJson(step1Res);
        if (!step1.ok || !step1.data?.id) {
          return jsonResponse({ loi: translateGraphError(step1.data?.error, step1.status) }, 400);
        }
        // Bước 2 tạo bài viết nháp gắn media_fbid vào /{page_id}/feed
        const form = new URLSearchParams();
        form.set("access_token", pageToken);
        form.set("published", "false");
        form.set("unpublished_content_type", "DRAFT");
        form.set("attached_media[0]", JSON.stringify({ media_fbid: String(step1.data.id) }));
        if (message) form.set("message", message);
        const step2Res = await fetch(`${FB_GRAPH_API_BASE}/${encodeURIComponent(pageId)}/feed`, {
          method: "POST",
          headers: { "Content-Type": "application/x-www-form-urlencoded" },
          body: form.toString(),
        });
        const step2 = await parseFbJson(step2Res);
        if (!step2.ok) {
          return jsonResponse({ loi: translateGraphError(step2.data?.error, step2.status) }, 400);
        }
        postId = String(step2.data?.id || step1.data.id || "");
      } else {
        // Ảnh + Công khai / Hẹn giờ -> /{page_id}/photos
        const fd = new FormData();
        fd.append("access_token", pageToken);
        if (message) fd.append("caption", message);
        if (cheDo === "schedule") {
          fd.append("published", "false");
          fd.append("scheduled_publish_time", String(scheduledTs));
        }
        fd.append("source", new Blob([imageBytes], { type: imageMime }), `poster.${imageExt}`);
        const fbRes = await fetch(`${FB_GRAPH_API_BASE}/${encodeURIComponent(pageId)}/photos`, {
          method: "POST",
          body: fd,
        });
        const parsed = await parseFbJson(fbRes);
        if (!parsed.ok) {
          return jsonResponse({ loi: translateGraphError(parsed.data?.error, parsed.status) }, 400);
        }
        postId = String(parsed.data?.post_id || parsed.data?.id || "");
      }
    } catch (err) {
      return jsonResponse({ loi: `Không kết nối được Meta Graph API: ${String(err?.message || err)}` }, 502);
    }

    const postUrl =
      cheDo === "draft"
        ? `https://business.facebook.com/latest/posts/draft_posts?asset_id=${encodeURIComponent(pageId)}`
        : cheDo === "schedule"
        ? `https://business.facebook.com/latest/posts/scheduled_posts?asset_id=${encodeURIComponent(pageId)}`
        : postId
        ? `https://www.facebook.com/${encodeURIComponent(postId)}`
        : `https://www.facebook.com/${encodeURIComponent(pageId)}`;

    return jsonResponse({
      ok: true,
      post_id: postId || pageId,
      post_url: postUrl,
      la_ban_nhap: cheDo === "draft",
      la_hen_gio: cheDo === "schedule",
      ten_fanpage: String(pageRow.ten_fanpage || `Fanpage ${pageId}`),
    });
  }

  return jsonResponse({ loi: "Không tìm thấy API AI Messenger yêu cầu." }, 404);
}


// ==========================================
// CẦU NỐI HỢP NHẤT D1 & GỘP PORTAL-DB -> DMX-V2-DB (GIỮ RIÊNG 2 R2 BUCKET)
// ==========================================

const dayVersionSchemaCache = new WeakMap();
async function ensureDayDataVersionColumn(db) {
  if (!db || dayVersionSchemaCache.get(db)) return;
  try {
    await db.prepare(
      `CREATE TABLE IF NOT EXISTS dmx_du_lieu_ngay_ver (
        nguoi_dung_id TEXT NOT NULL,
        sieu_thi_id TEXT NOT NULL,
        ngay TEXT NOT NULL,
        data_version INTEGER NOT NULL DEFAULT 1,
        updated_by TEXT NOT NULL DEFAULT '',
        ngay_cap_nhat TEXT NOT NULL,
        PRIMARY KEY (nguoi_dung_id, sieu_thi_id, ngay)
      )`
    ).run();
    dayVersionSchemaCache.set(db, true);
  } catch {
    // Bỏ qua trên mock DB tối giản
  }
}

async function ensureWeb275TablesInUnifiedD1(db) {
  const ddlList = [
    `CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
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
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      key TEXT NOT NULL,
      value TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL,
      PRIMARY KEY (tenant_id, key)
    )`,
    `CREATE TABLE IF NOT EXISTS posts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      title TEXT NOT NULL,
      content TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT 'Chung',
      author_id INTEGER NOT NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS post_images (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      post_id INTEGER NOT NULL,
      r2_key TEXT NOT NULL UNIQUE,
      filename TEXT NOT NULL DEFAULT '',
      content_type TEXT NOT NULL DEFAULT 'image/webp',
      size_bytes INTEGER NOT NULL,
      created_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS staff_schedules (
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      week_key TEXT NOT NULL,
      week_label TEXT NOT NULL,
      has_dates INTEGER NOT NULL DEFAULT 1,
      day_headers_json TEXT NOT NULL,
      rows_json TEXT NOT NULL,
      raw_tsv TEXT NOT NULL DEFAULT '',
      updated_by INTEGER,
      updated_by_name TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL,
      PRIMARY KEY (tenant_id, week_key)
    )`,
    `CREATE TABLE IF NOT EXISTS pg_staff (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      name TEXT NOT NULL COLLATE NOCASE,
      department TEXT NOT NULL DEFAULT '',
      sort_order INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      updated_at INTEGER NOT NULL,
      UNIQUE(tenant_id, name)
    )`,
    `CREATE TABLE IF NOT EXISTS pg_week_shifts (
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      week_key TEXT NOT NULL,
      staff_name TEXT NOT NULL COLLATE NOCASE,
      department TEXT NOT NULL DEFAULT '',
      shifts_json TEXT NOT NULL,
      updated_by INTEGER,
      updated_by_name TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL,
      PRIMARY KEY (tenant_id, week_key, staff_name)
    )`,
    `CREATE TABLE IF NOT EXISTS checkins (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      user_id INTEGER,
      nhom TEXT NOT NULL DEFAULT 'PG',
      ho_ten TEXT NOT NULL,
      bo_phan TEXT NOT NULL DEFAULT '',
      tuyen TEXT NOT NULL DEFAULT '',
      dia_diem TEXT NOT NULL DEFAULT '',
      ghi_chu TEXT NOT NULL DEFAULT '',
      lat REAL,
      lng REAL,
      accuracy REAL DEFAULT 0,
      link_maps TEXT NOT NULL DEFAULT '',
      r2_key TEXT NOT NULL DEFAULT '',
      photo_size_bytes INTEGER NOT NULL DEFAULT 0,
      sync_drive_url TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS flyer_assignments (
      tenant_id TEXT PRIMARY KEY,
      payload_json TEXT NOT NULL DEFAULT '{}',
      updated_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS map_workspace_state (
      tenant_id TEXT PRIMARY KEY,
      payload_json TEXT NOT NULL DEFAULT '{}',
      updated_by INTEGER,
      updated_by_name TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS coupons (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      category TEXT NOT NULL,
      coupon_date TEXT NOT NULL,
      model TEXT NOT NULL,
      code TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'available',
      claimed_by INTEGER,
      claimed_by_name TEXT,
      claimed_at INTEGER,
      created_at INTEGER NOT NULL,
      UNIQUE(tenant_id, code)
    )`,
    `CREATE TABLE IF NOT EXISTS order_requests (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      order_code TEXT NOT NULL,
      order_type TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT '',
      image_r2_key TEXT NOT NULL DEFAULT '',
      image_size_bytes INTEGER NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'pending',
      created_by INTEGER NOT NULL,
      created_by_username TEXT NOT NULL DEFAULT '',
      created_by_name TEXT NOT NULL DEFAULT '',
      assignee_id INTEGER NOT NULL,
      assignee_username TEXT NOT NULL DEFAULT '',
      assignee_name TEXT NOT NULL DEFAULT '',
      handler_note TEXT NOT NULL DEFAULT '',
      handled_by INTEGER,
      handled_by_name TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL,
      handled_at INTEGER,
      updated_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS push_subscriptions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER NOT NULL,
      endpoint TEXT NOT NULL UNIQUE,
      p256dh TEXT NOT NULL,
      auth TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )`,
  ];
  for (const sql of ddlList) {
    await db.prepare(sql).run().catch(() => {});
  }
  await db.prepare("ALTER TABLE users ADD COLUMN ma_nv TEXT NOT NULL DEFAULT ''").run().catch(() => {});
  const idxList = [
    "CREATE INDEX IF NOT EXISTS idx_users_tenant_username ON users(tenant_id, username)",
    "CREATE INDEX IF NOT EXISTS idx_users_tenant_manv ON users(tenant_id, ma_nv)",
    "CREATE INDEX IF NOT EXISTS idx_posts_tenant_created ON posts(tenant_id, created_at DESC)",
    "CREATE INDEX IF NOT EXISTS idx_posts_tenant_category ON posts(tenant_id, category)",
    "CREATE INDEX IF NOT EXISTS idx_post_images_post_id ON post_images(post_id)",
    "CREATE INDEX IF NOT EXISTS idx_post_images_created_at ON post_images(created_at ASC, id ASC)",
    "CREATE INDEX IF NOT EXISTS idx_staff_schedules_tenant_updated ON staff_schedules(tenant_id, updated_at DESC)",
    "CREATE INDEX IF NOT EXISTS idx_pg_staff_tenant_order ON pg_staff(tenant_id, sort_order ASC, id ASC)",
    "CREATE INDEX IF NOT EXISTS idx_pg_week_shifts_tenant_week ON pg_week_shifts(tenant_id, week_key)",
    "CREATE INDEX IF NOT EXISTS idx_checkins_tenant_created ON checkins(tenant_id, created_at DESC)",
    "CREATE INDEX IF NOT EXISTS idx_checkins_tenant_nhom ON checkins(tenant_id, nhom, created_at DESC)",
    "CREATE INDEX IF NOT EXISTS idx_coupons_tenant_lookup ON coupons(tenant_id, status, category, coupon_date, model)",
    "CREATE INDEX IF NOT EXISTS idx_orders_tenant_created ON order_requests(tenant_id, created_at DESC, id DESC)",
  ];
  for (const idxSql of idxList) {
    await db.prepare(idxSql).run().catch(() => {});
  }
}

function verifyWebHubSyncAuth(request, env) {
  const syncSecret = String(env.DMX_SYNC_SECRET || "").trim();
  if (!syncSecret || syncSecret.length < 12) return false;
  const auth = String(request.headers.get("authorization") || "").trim();
  const token = auth.replace(/^Bearer\s+/i, "").trim();
  return Boolean(token && timingSafeEqualStr(token, syncSecret));
}

async function handleWebHubBridgeApi(request, env, url) {
  if (!verifyWebHubSyncAuth(request, env)) {
    return jsonResponse({ loi: "Khóa xác thực DMX_SYNC_SECRET không hợp lệ." }, 401);
  }
  const db = getDb(env);
  const path = url.pathname;
  const method = request.method.toUpperCase();

  try {
    await ensureBootstrapRootAdmin(env);
    await ensureDayDataVersionColumn(db);

    if (method === "GET" && path === "/api/dmx/web-hub/status") {
      const [uCnt, sCnt, dCnt] = await Promise.all([
        db.prepare("SELECT COUNT(*) AS cnt FROM dmx_users WHERE username <> ?").bind(DMX_ROOT_ADMIN).first().catch(() => ({ cnt: 0 })),
        db.prepare("SELECT COUNT(*) AS cnt FROM dmx_sieu_thi").first().catch(() => ({ cnt: 0 })),
        db.prepare("SELECT COUNT(*) AS cnt FROM dmx_du_lieu_ngay").first().catch(() => ({ cnt: 0 })),
      ]);
      return jsonResponse({
        ok: true,
        database: "dmx-v2-db",
        r2_bot_bucket_isolated: Boolean(env.R2_IMAGES),
        dmx_owners: Number(uCnt?.cnt || 0),
        stores: Number(sCnt?.cnt || 0),
        daily_rows: Number(dCnt?.cnt || 0),
      });
    }

    if (method === "POST" && path === "/api/dmx/web-hub/verify-owner") {
      const body = await request.json().catch(() => ({}));
      const username = normalizeDmxUsername(body?.username || "");
      const password = String(body?.password || "");
      if (!username || !password) {
        return jsonResponse({ ok: false }, 400);
      }
      const row = await db
        .prepare("SELECT id, username, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active FROM dmx_users WHERE username = ? LIMIT 1")
        .bind(username)
        .first();
      if (!row || Number(row.is_active) !== 1) {
        return jsonResponse({ ok: false }, 401);
      }
      const allowed = isRootSuperAdmin(row.username) || Number(row.la_admin) === 1 || Number(row.cho_dung_web) === 1;
      if (!allowed) {
        return jsonResponse({ ok: false, reason: "WEB_DISABLED" }, 403);
      }
      const valid = await verifyPassword(password, row.salt, row.password_hash);
      if (!valid) {
        return jsonResponse({ ok: false }, 401);
      }
      return jsonResponse({
        ok: true,
        owner: {
          id: row.id,
          username: row.username,
          password_hash: row.password_hash,
          salt: row.salt,
          la_admin: Number(row.la_admin) === 1,
          cho_dung_bot: isRootSuperAdmin(row.username) || Number(row.la_admin) === 1 || Number(row.cho_dung_bot) === 1,
          cho_dung_web: true,
        },
      });
    }

    if (method === "POST" && path === "/api/dmx/web-hub/import-portal-db") {
      await ensureWeb275TablesInUnifiedD1(db);
      const body = await request.json().catch(() => ({}));
      const tables = body?.tables && typeof body.tables === "object" ? body.tables : {};
      const ALLOWED_TABLES = {
        users: ["id", "tenant_id", "username", "display_name", "ma_nv", "password_hash", "salt", "role", "account_type", "can_post", "is_active", "token_version", "created_at"],
        app_settings: ["tenant_id", "key", "value", "updated_at"],
        posts: ["id", "tenant_id", "title", "content", "category", "author_id", "created_at", "updated_at"],
        post_images: ["id", "tenant_id", "post_id", "r2_key", "filename", "content_type", "size_bytes", "created_at"],
        staff_schedules: ["tenant_id", "week_key", "week_label", "has_dates", "day_headers_json", "rows_json", "raw_tsv", "updated_by", "updated_by_name", "updated_at"],
        pg_staff: ["id", "tenant_id", "name", "department", "sort_order", "is_active", "updated_at"],
        pg_week_shifts: ["tenant_id", "week_key", "staff_name", "department", "shifts_json", "updated_by", "updated_by_name", "updated_at"],
        checkins: ["id", "tenant_id", "user_id", "nhom", "ho_ten", "bo_phan", "tuyen", "dia_diem", "ghi_chu", "lat", "lng", "accuracy", "link_maps", "r2_key", "photo_size_bytes", "sync_drive_url", "created_at"],
        flyer_assignments: ["tenant_id", "payload_json", "updated_at"],
        map_workspace_state: ["tenant_id", "payload_json", "updated_by", "updated_by_name", "updated_at"],
        coupons: ["id", "tenant_id", "category", "coupon_date", "model", "code", "status", "claimed_by", "claimed_by_name", "claimed_at", "created_at"],
        order_requests: ["id", "tenant_id", "order_code", "order_type", "note", "image_r2_key", "image_size_bytes", "status", "created_by", "created_by_username", "created_by_name", "assignee_id", "assignee_username", "assignee_name", "handler_note", "handled_by", "handled_by_name", "created_at", "handled_at", "updated_at"],
        push_subscriptions: ["id", "user_id", "endpoint", "p256dh", "auth", "created_at"],
      };

      const importedCounts = {};
      for (const [tableName, allowedCols] of Object.entries(ALLOWED_TABLES)) {
        const rows = Array.isArray(tables[tableName]) ? tables[tableName] : [];
        if (!rows.length) {
          importedCounts[tableName] = 0;
          continue;
        }
        let count = 0;
        const batch = [];
        for (const r of rows) {
          if (!r || typeof r !== "object") continue;
          const cols = allowedCols.filter(c => Object.prototype.hasOwnProperty.call(r, c) && r[c] !== undefined);
          if (!cols.length) continue;
          const placeholders = cols.map(() => "?").join(", ");
          const sql = `INSERT OR REPLACE INTO ${tableName} (${cols.join(", ")}) VALUES (${placeholders})`;
          batch.push(db.prepare(sql).bind(...cols.map(c => r[c])));
          count++;
          if (batch.length >= 40) {
            await db.batch(batch.splice(0, batch.length));
          }
        }
        if (batch.length) {
          await db.batch(batch);
        }
        importedCounts[tableName] = count;
      }

      return jsonResponse({
        ok: true,
        target_db: "dmx-v2-db",
        r2_merged: false,
        imported: importedCounts,
      });
    }

    // Upload nguyên file ảnh gốc (binary không nén) cho phiên quét VPS khởi tạo từ Web 275
    if (method === "POST" && path === "/api/dmx/web-hub/bridge/upload-scan-image") {
      await ensureScanJobsTable(db);
      if (!env.R2_IMAGES) {
        return jsonResponse({ loi: "Chưa cấu hình R2 lưu ảnh tạm." }, 500);
      }
      const jobId = String(url.searchParams.get("job_id") || "").trim();
      const idx = Math.max(0, Math.floor(Number(url.searchParams.get("idx") || 0) || 0));
      if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
      if (idx >= 25) return jsonResponse({ loi: "Vượt quá giới hạn tối đa 25 ảnh cho mỗi phiên quét." }, 400);

      const job = await db
        .prepare("SELECT id, nguoi_dung_id, image_keys_json, status FROM dmx_scan_jobs WHERE id = ? LIMIT 1")
        .bind(jobId)
        .first();
      if (!job?.id) return jsonResponse({ loi: "Không tìm thấy phiên quét." }, 404);
      if (String(job.status || "") !== "uploading") {
        return jsonResponse({ loi: "Phiên quét đã gửi hoặc đã kết thúc, không thể tải thêm ảnh." }, 409);
      }

      const reqTenant = normalizeDmxUsername(request.headers.get("X-DMX-Tenant") || url.searchParams.get("tenant") || "");
      const reqIsSuper = request.headers.get("X-DMX-Super") === "1";
      if (!reqIsSuper) {
        if (!reqTenant) {
          return jsonResponse({ loi: "Thiếu định danh cụm (X-DMX-Tenant) khi tải ảnh quét." }, 403);
        }
        const ownerRow = await db
          .prepare("SELECT username FROM dmx_users WHERE id = ? LIMIT 1")
          .bind(String(job.nguoi_dung_id))
          .first()
          .catch(() => null);
        if (!ownerRow?.username || normalizeDmxUsername(ownerRow.username) !== reqTenant) {
          return jsonResponse({ loi: "Không có quyền tải ảnh lên phiên quét của cụm khác." }, 403);
        }
      }

      const contentLen = Number(request.headers.get("Content-Length") || 0);
      if (contentLen > 10 * 1024 * 1024) {
        return jsonResponse({ loi: "Ảnh vượt quá dung lượng tối đa 10MB." }, 413);
      }
      const bytes = await request.arrayBuffer();
      if (!bytes || bytes.byteLength === 0) {
        return jsonResponse({ loi: "Dữ liệu ảnh trống." }, 400);
      }
      if (bytes.byteLength > 10 * 1024 * 1024) {
        return jsonResponse({ loi: "Ảnh vượt quá dung lượng tối đa 10MB." }, 413);
      }
      if (!isAllowedImageBytes(bytes)) {
        return jsonResponse({ loi: "Định dạng ảnh không hợp lệ (chỉ hỗ trợ JPG, PNG, WebP)." }, 415);
      }

      let keys = [];
      try { keys = JSON.parse(String(job.image_keys_json || "[]")); } catch {}
      if (!Array.isArray(keys)) keys = [];

      const b = new Uint8Array(bytes);
      const isPng = b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47;
      const isWebp = b.length >= 12 && b[0] === 0x52 && b[1] === 0x49 && b[8] === 0x57 && b[9] === 0x45;
      const contentType = isPng ? "image/png" : isWebp ? "image/webp" : "image/jpeg";
      const ext = isPng ? "png" : isWebp ? "webp" : "jpg";
      const r2Key = `scan-tmp/${String(job.nguoi_dung_id)}/${jobId}/${idx}.${ext}`;
      if (!keys.includes(r2Key) && keys.length >= 25) {
        return jsonResponse({ loi: "Vượt quá giới hạn tối đa 25 ảnh cho mỗi phiên quét." }, 400);
      }
      await env.R2_IMAGES.put(r2Key, bytes, { httpMetadata: { contentType } });

      if (!keys.includes(r2Key)) keys.push(r2Key);
      const nowIso = new Date().toISOString();
      await db
        .prepare("UPDATE dmx_scan_jobs SET image_keys_json = ?, so_anh = ?, ngay_cap_nhat = ? WHERE id = ?")
        .bind(JSON.stringify(keys), keys.length, nowIso, jobId)
        .run();
      return jsonResponse({ ok: true, key: r2Key, count: keys.length, bytes: bytes.byteLength });
    }

    // Bridge truy cập dữ liệu siêu thị từ dmx-v2-db khi Pages chưa kịp chuyển binding DB từ portal-db sang dmx-v2-db
    if (method === "POST" && path === "/api/dmx/web-hub/bridge") {
      const body = await request.json().catch(() => ({}));
      const action = String(body?.action || "").trim();

      if (action === "morning_briefing_get") {
        const ngayParam = String(body?.ngay || "").trim();
        const autoParam = Boolean(body?.auto);
        const tenantParam = String(body?.tenant_id || "").trim();
        const data = await layBanTinSangHienTai(env, { ngay: ngayParam, autoGenerate: autoParam, tenantId: tenantParam });
        return jsonResponse({ ok: true, ...data });
      }

      if (action === "morning_briefing_generate") {
        const notifyPush = Boolean(body?.notify_push);
        const tenantParam = String(body?.tenant_id || "").trim();
        const enq = await enqueueAiReportJob(env, {
          loai: "morning_briefing",
          tenantId: tenantParam,
          force: true,
          notifyPush,
        });
        const vnNow = layGioVietNam();
        return jsonResponse({
          ok: true,
          queued: true,
          job: enq.job,
          ngay_hom_nay: vnNow.ngay,
        });
      }

      if (action === "ai_report_status") {
        await ensureAiReportJobsTable(db);
        const jobId = String(body?.job_id || "").trim();
        if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
        const row = await db.prepare("SELECT * FROM dmx_ai_report_jobs WHERE id = ? LIMIT 1").bind(jobId).first();
        if (!row) return jsonResponse({ ok: true, job: null });
        if (body?.only_morning && String(row.loai || "") !== "morning_briefing") {
          return jsonResponse({ loi: "Không có quyền xem phiên báo cáo này." }, 403);
        }
        if (String(row.loai || "") !== "morning_briefing" && !Boolean(body?.is_super_admin)) {
          const reqTenant = normalizeDmxUsername(body?.tenant_id || "");
          if (!reqTenant) {
            return jsonResponse({ loi: "Không có quyền xem phiên báo cáo này." }, 403);
          }
          const reqOwner = await db
            .prepare("SELECT id FROM dmx_users WHERE lower(username) = ? LIMIT 1")
            .bind(reqTenant)
            .first()
            .catch(() => null);
          const ownerIdStr = String(reqOwner?.id || "");
          if (!ownerIdStr || (String(row.nguoi_dung_id || "") !== ownerIdStr && String(row.requester_user_id || "") !== ownerIdStr)) {
            return jsonResponse({ loi: "Không có quyền xem phiên báo cáo của cụm khác." }, 403);
          }
        }
        return jsonResponse({ ok: true, job: serializeAiReportJobPublic(row) });
      }

      const tenant = normalizeDmxUsername(body?.tenant_id || "dung") || "dung";
      const isSuper = Boolean(body?.is_super_admin);

      let ownerRow = await db
        .prepare("SELECT id, username, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa FROM dmx_users WHERE lower(username) = ? LIMIT 1")
        .bind(tenant)
        .first();

      if (!ownerRow && isSuper) {
        ownerRow = await db
          .prepare("SELECT id, username, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa FROM dmx_users WHERE lower(username) = ? LIMIT 1")
          .bind(DMX_ROOT_ADMIN)
          .first();
      }

      if (!ownerRow) {
        return jsonResponse({ ok: false, empty_owner: true, stores: [], days: {} });
      }

      const virtualUser = {
        id: ownerRow.id,
        username: isSuper ? DMX_ROOT_ADMIN : ownerRow.username,
        laAdmin: isSuper || Number(ownerRow.la_admin) === 1,
        choDungBot: isSuper || Number(ownerRow.la_admin) === 1 || Number(ownerRow.cho_dung_bot) === 1,
        choDungWeb: true,
      };

      if (action === "list_stores") {
        const state = await loadUserStoresState(env, ownerRow.id, isSuper ? DMX_ROOT_ADMIN : ownerRow.username);
        const sid = String(body?.store_id || state.sieuThiDangChon || "");
        const access = await resolveStoreAccess(env, virtualUser, sid);
        const targetSid = access?.sieuThiId || state.sieuThiDangChon;
        const targetOwner = access?.ownerUserId || ownerRow.id;
        const [stRow, daysRes] = await Promise.all([
          db.prepare("SELECT id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_cap_nhat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1").bind(targetSid, targetOwner).first(),
          db.prepare(
            `SELECT d.ngay, d.du_lieu, COALESCE(v.data_version, 1) AS data_version, d.ngay_cap_nhat
             FROM dmx_du_lieu_ngay d
             LEFT JOIN dmx_du_lieu_ngay_ver v
               ON v.nguoi_dung_id = d.nguoi_dung_id AND v.sieu_thi_id = d.sieu_thi_id AND v.ngay = d.ngay
             WHERE d.nguoi_dung_id = ? AND d.sieu_thi_id = ?
             ORDER BY d.ngay DESC LIMIT 93`
          ).bind(targetOwner, targetSid).all(),
        ]);
        return jsonResponse({
          ok: true,
          owner_id: targetOwner,
          stores: state.sieuThi,
          selected_store_id: targetSid,
          store_row: stRow || null,
          day_rows: daysRes?.results || [],
        });
      }

      if (action === "all_tenant_stores") {
        let ownersList = [];
        let storeList = [];
        if (isSuper) {
          const { results: allOwners } = await db
            .prepare(
              `SELECT u.id, u.username, u.la_admin, h.sieu_thi_dang_chon
               FROM dmx_users u
               LEFT JOIN dmx_ho_so h ON h.nguoi_dung_id = u.id
               WHERE u.is_active = 1
               ORDER BY CASE WHEN lower(u.username) = ? THEN 0 WHEN lower(u.username) = ? THEN 1 ELSE 2 END ASC, lower(u.username) ASC`
            )
            .bind(tenant, DMX_ROOT_ADMIN)
            .all();
          ownersList = (allOwners || []).map((o) => ({
            id: o.id,
            username: String(o.username || "").toLowerCase(),
            la_admin: Number(o.la_admin || 0),
            sieu_thi_dang_chon: o.sieu_thi_dang_chon || "",
          }));
          const { results: allStores } = await db
            .prepare(
              `SELECT s.id, s.nguoi_dung_id, s.ma_sieu_thi, s.ten_sieu_thi, s.cai_dat, s.ngay_cap_nhat, lower(COALESCE(u.username, '')) AS owner_username
               FROM dmx_sieu_thi s
               LEFT JOIN dmx_users u ON u.id = s.nguoi_dung_id
               ORDER BY CASE WHEN lower(COALESCE(u.username, '')) = ? THEN 0 WHEN lower(COALESCE(u.username, '')) = ? THEN 1 ELSE 2 END ASC,
                        lower(COALESCE(u.username, '')) ASC, s.ngay_tao ASC`
            )
            .bind(tenant, DMX_ROOT_ADMIN)
            .all();
          storeList = allStores || [];
        } else {
          const hs = await db
            .prepare("SELECT sieu_thi_dang_chon FROM dmx_ho_so WHERE nguoi_dung_id = ? LIMIT 1")
            .bind(ownerRow.id)
            .first()
            .catch(() => null);
          ownersList = [{
            id: ownerRow.id,
            username: String(ownerRow.username || tenant).toLowerCase(),
            la_admin: Number(ownerRow.la_admin || 0),
            sieu_thi_dang_chon: hs?.sieu_thi_dang_chon || "",
          }];
          const { results: stores } = await db
            .prepare("SELECT id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_cap_nhat FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC")
            .bind(ownerRow.id)
            .all();
          storeList = (stores || []).map((s) => ({
            ...s,
            owner_username: String(ownerRow.username || tenant).toLowerCase(),
          }));
        }

        const byStoreDays = {};
        const dayLimit = 35;
        for (const st of storeList) {
          const { results: dRows } = await db
            .prepare(
              `SELECT d.ngay, d.du_lieu, COALESCE(v.data_version, 1) AS data_version, d.ngay_cap_nhat
               FROM dmx_du_lieu_ngay d
               LEFT JOIN dmx_du_lieu_ngay_ver v
                 ON v.nguoi_dung_id = d.nguoi_dung_id AND v.sieu_thi_id = d.sieu_thi_id AND v.ngay = d.ngay
               WHERE d.nguoi_dung_id = ? AND d.sieu_thi_id = ?
               ORDER BY d.ngay DESC LIMIT ?`
            )
            .bind(st.nguoi_dung_id, st.id, dayLimit)
            .all();
          byStoreDays[st.id] = dRows || [];
        }
        return jsonResponse({
          ok: true,
          owner_id: ownerRow.id,
          owners: ownersList,
          stores: storeList,
          by_store_days: byStoreDays,
        });
      }

      if (action === "write_day_or_settings") {
        const sid = String(body?.store_id || "").trim();
        const access = await resolveStoreAccess(env, virtualUser, sid);
        if (!access?.sieuThiId) return jsonResponse({ loi: "Không tìm thấy siêu thị hợp lệ." }, 404);
        const isoNow = new Date().toISOString();
        const stmts = [];
        if (body?.cai_dat && typeof body.cai_dat === "object") {
          stmts.push(
            db.prepare("UPDATE dmx_sieu_thi SET cai_dat = ?, ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?")
              .bind(JSON.stringify(body.cai_dat), isoNow, access.sieuThiId, access.ownerUserId)
          );
        }
        if (body?.ngay && /^\d{4}-\d{2}-\d{2}$/.test(body.ngay) && body?.du_lieu && typeof body.du_lieu === "object") {
          const cur = await db
            .prepare(
              `SELECT COALESCE(v.data_version, 1) AS data_version, d.ngay_cap_nhat, d.du_lieu
               FROM dmx_du_lieu_ngay d
               LEFT JOIN dmx_du_lieu_ngay_ver v
                 ON v.nguoi_dung_id = d.nguoi_dung_id AND v.sieu_thi_id = d.sieu_thi_id AND v.ngay = d.ngay
               WHERE d.nguoi_dung_id = ? AND d.sieu_thi_id = ? AND d.ngay = ? LIMIT 1`
            )
            .bind(access.ownerUserId, access.sieuThiId, body.ngay)
            .first();
          const curVer = Number(cur?.data_version || 0);
          if (body.expected_version && cur && Number(body.expected_version) !== curVer && !body.force) {
            return jsonResponse({
              ok: false,
              conflict: true,
              current_version: curVer,
              server_updated_at: cur.ngay_cap_nhat,
              latest: safeJsonParse(cur.du_lieu, {}),
            }, 409);
          }
          stmts.push(
            db.prepare(
              `INSERT INTO dmx_du_lieu_ngay (id, nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat)
               VALUES (?, ?, ?, ?, ?, ?, ?)
               ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
                 du_lieu = excluded.du_lieu,
                 ngay_cap_nhat = excluded.ngay_cap_nhat`
            ).bind(crypto.randomUUID(), access.ownerUserId, access.sieuThiId, body.ngay, JSON.stringify(body.du_lieu), isoNow, isoNow),
            db.prepare(
              `INSERT INTO dmx_du_lieu_ngay_ver (nguoi_dung_id, sieu_thi_id, ngay, data_version, updated_by, ngay_cap_nhat)
               VALUES (?, ?, ?, 1, 'web', ?)
               ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
                 data_version = dmx_du_lieu_ngay_ver.data_version + 1,
                 updated_by = 'web',
                 ngay_cap_nhat = excluded.ngay_cap_nhat`
            ).bind(access.ownerUserId, access.sieuThiId, body.ngay, isoNow)
          );
        }
        if (stmts.length) {
          if (virtualUser.choDungBot) {
            stmts.push(prepareBumpSyncMetaStmt(db, { data: true, isoNow }));
          }
          await db.batch(stmts);
        }
        const after = body?.ngay
          ? await db.prepare(
              `SELECT COALESCE(v.data_version, 1) AS data_version, d.ngay_cap_nhat
               FROM dmx_du_lieu_ngay d
               LEFT JOIN dmx_du_lieu_ngay_ver v
                 ON v.nguoi_dung_id = d.nguoi_dung_id AND v.sieu_thi_id = d.sieu_thi_id AND v.ngay = d.ngay
               WHERE d.nguoi_dung_id = ? AND d.sieu_thi_id = ? AND d.ngay = ? LIMIT 1`
            ).bind(access.ownerUserId, access.sieuThiId, body.ngay).first()
          : null;
        return jsonResponse({
          ok: true,
          data_version: Number(after?.data_version || 1),
          updated_at: after?.ngay_cap_nhat || isoNow,
        });
      }

      if (action === "sync_store_days") {
        const sid = String(body?.store_id || "").trim();
        const access = await resolveStoreAccess(env, virtualUser, sid);
        if (!access?.sieuThiId) return jsonResponse({ ok: false, error: "Không tìm thấy siêu thị hợp lệ." }, 404);
        const [stRow, daysRes] = await Promise.all([
          db
            .prepare("SELECT id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_cap_nhat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
            .bind(access.sieuThiId, access.ownerUserId)
            .first(),
          db
            .prepare(
              `SELECT d.ngay, d.du_lieu, COALESCE(v.data_version, 1) AS data_version, d.ngay_cap_nhat
               FROM dmx_du_lieu_ngay d
               LEFT JOIN dmx_du_lieu_ngay_ver v
                 ON v.nguoi_dung_id = d.nguoi_dung_id AND v.sieu_thi_id = d.sieu_thi_id AND v.ngay = d.ngay
               WHERE d.nguoi_dung_id = ? AND d.sieu_thi_id = ?
               ORDER BY d.ngay DESC LIMIT 35`
            )
            .bind(access.ownerUserId, access.sieuThiId)
            .all(),
        ]);
        return jsonResponse({
          ok: true,
          store: stRow || null,
          days: daysRes?.results || [],
        });
      }

      if (action === "clear_data") {
        const sid = String(body?.store_id || "").trim();
        const ngay = String(body?.ngay || "").trim();
        const scope = String(body?.scope || "").trim().toLowerCase();
        const validScopes = new Set(["dt_rt", "dt_lk", "td_rt", "td_lk", "nv", "all"]);
        if (!/^\d{4}-\d{2}-\d{2}$/.test(ngay) || !validScopes.has(scope)) {
          return jsonResponse({ loi: "Tham số xóa dữ liệu không hợp lệ." }, 400);
        }
        const access = await resolveStoreAccess(env, virtualUser, sid);
        if (!access?.sieuThiId) return jsonResponse({ loi: "Không tìm thấy siêu thị hợp lệ." }, 404);

        const isoNow = new Date().toISOString();
        const isMonthScope = scope === "dt_lk" || scope === "td_lk" || scope === "nv" || scope === "all";
        const monthPrefix = ngay.slice(0, 7);

        const rowsRes = isMonthScope
          ? await db
              .prepare("SELECT ngay, du_lieu FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay LIKE ?")
              .bind(access.ownerUserId, access.sieuThiId, `${monthPrefix}%`)
              .all()
          : await db
              .prepare("SELECT ngay, du_lieu FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ?")
              .bind(access.ownerUserId, access.sieuThiId, ngay)
              .all();

        const dayMap = new Map();
        for (const r of rowsRes?.results || []) {
          dayMap.set(String(r.ngay), safeJsonParse(r.du_lieu, {}) || {});
        }
        if (!dayMap.has(ngay)) {
          dayMap.set(ngay, { khoaNgay: ngay });
        }

        const clearObjByScope = (dl, dStr) => {
          const next = { ...(dl || {}), khoaNgay: dStr };
          if (scope === "dt_rt" || scope === "all") {
            next.doanhThuRealtime = {};
          }
          if (scope === "dt_lk" || scope === "all") {
            next.doanhThu = {};
          }
          if (scope === "td_rt" || scope === "all") {
            next.danhSachThiDuaRealtime = [];
            next.thiDuaNhanVienRealtime = {};
          }
          if (scope === "td_lk" || scope === "all") {
            next.danhSachThiDua = [];
            next.thiDuaNhanVien = {};
            if (next.sucKhoeBoSungNhanVien && typeof next.sucKhoeBoSungNhanVien === "object") {
              const skCopy = { ...next.sucKhoeBoSungNhanVien };
              for (const k of Object.keys(skCopy)) {
                if (skCopy[k] && typeof skCopy[k] === "object") {
                  const emp = { ...skCopy[k] };
                  delete emp.phanTramThiDuaCaNhan;
                  skCopy[k] = emp;
                }
              }
              next.sucKhoeBoSungNhanVien = skCopy;
            }
          }
          if (scope === "nv" || scope === "all") {
            next.doanhThuNhanVien = [];
            next.doanhThuNhanVienRealtime = [];
            next.sucKhoeBoSungNhanVien = {};
            next.thiDuaNhanVien = {};
            next.thiDuaNhanVienRealtime = {};
          }
          next.capNhatLuc = "";
          return next;
        };

        const stmts = [];
        for (const [dStr, rawDl] of dayMap.entries()) {
          const cleared = clearObjByScope(rawDl, dStr);
          stmts.push(
            db
              .prepare(
                `INSERT INTO dmx_du_lieu_ngay (id, nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat)
                 VALUES (?, ?, ?, ?, ?, ?, ?)
                 ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
                   du_lieu = excluded.du_lieu,
                   ngay_cap_nhat = excluded.ngay_cap_nhat`
              )
              .bind(crypto.randomUUID(), access.ownerUserId, access.sieuThiId, dStr, JSON.stringify(cleared), isoNow, isoNow),
            db
              .prepare(
                `INSERT INTO dmx_du_lieu_ngay_ver (nguoi_dung_id, sieu_thi_id, ngay, data_version, updated_by, ngay_cap_nhat)
                 VALUES (?, ?, ?, 1, 'web', ?)
                 ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
                   data_version = dmx_du_lieu_ngay_ver.data_version + 1,
                   updated_by = 'web',
                   ngay_cap_nhat = excluded.ngay_cap_nhat`
              )
              .bind(access.ownerUserId, access.sieuThiId, dStr, isoNow)
          );
        }

        if (scope === "td_lk" || scope === "all") {
          const stRow = await db
            .prepare("SELECT cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1")
            .bind(access.sieuThiId, access.ownerUserId)
            .first();
          const cd = safeJsonParse(stRow?.cai_dat, {}) || {};
          if (Array.isArray(cd.monThiDuaTheoDoiLuyKe) && cd.monThiDuaTheoDoiLuyKe.length) {
            cd.monThiDuaTheoDoiLuyKe = [];
            stmts.push(
              db
                .prepare("UPDATE dmx_sieu_thi SET cai_dat = ?, ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?")
                .bind(JSON.stringify(cd), isoNow, access.sieuThiId, access.ownerUserId)
            );
          }
        }

        stmts.push(prepareBumpSyncMetaStmt(db, { data: true, isoNow }));
        await db.batch(stmts);
        return jsonResponse({ ok: true, cleared_days: dayMap.size, scope, updated_at: isoNow });
      }

      if (action === "store_mutation") {
        const sub = String(body?.sub_action || "").trim().toLowerCase();
        const sid = String(body?.store_id || "").trim();
        const targetOwnerId = isSuper ? String(body?.owner_user_id || ownerRow.id || "").trim() : String(ownerRow.id || "").trim();
        const ma = String(body?.ma_sieu_thi || "").trim().toUpperCase();
        const ten = String(body?.ten_sieu_thi || "").trim();
        const isoNow = new Date().toISOString();

        if (sub === "rename" && sid && ma && ten) {
          await db
            .prepare("UPDATE dmx_sieu_thi SET ma_sieu_thi = ?, ten_sieu_thi = ?, ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?")
            .bind(ma, ten, isoNow, sid, targetOwnerId)
            .run();
          await db.batch([prepareBumpSyncMetaStmt(db, { data: true, isoNow })]).catch(() => {});
          return jsonResponse({ ok: true, store_id: sid, ma_sieu_thi: ma, ten_sieu_thi: ten });
        }

        if (sub === "create" && sid && ma && ten) {
          await db
            .prepare(
              `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
               VALUES (?, ?, ?, ?, '{}', ?, ?)
               ON CONFLICT(id) DO UPDATE SET
                 ma_sieu_thi = excluded.ma_sieu_thi,
                 ten_sieu_thi = excluded.ten_sieu_thi,
                 ngay_cap_nhat = excluded.ngay_cap_nhat`
            )
            .bind(sid, targetOwnerId, ma, ten, isoNow, isoNow)
            .run();
          await db.batch([prepareBumpSyncMetaStmt(db, { data: true, isoNow })]).catch(() => {});
          return jsonResponse({ ok: true, store_id: sid });
        }

        if (sub === "delete" && sid) {
          await db.batch([
            db.prepare("DELETE FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ?").bind(targetOwnerId, sid),
            db.prepare("DELETE FROM dmx_du_lieu_ngay_ver WHERE nguoi_dung_id = ? AND sieu_thi_id = ?").bind(targetOwnerId, sid),
            db.prepare("DELETE FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ?").bind(sid, targetOwnerId),
            prepareBumpSyncMetaStmt(db, { data: true, isoNow }),
          ]);
          await deleteR2Prefix(env, `bot-anh/${targetOwnerId}/${sid}/`).catch(() => {});
          return jsonResponse({ ok: true, deleted_store_id: sid });
        }

        return jsonResponse({ loi: "Tham số store_mutation không hợp lệ." }, 400);
      }

      if (action === "admin_users") {
        if (!isSuper && Number(ownerRow?.la_admin || 0) !== 1) {
          return jsonResponse({ loi: "Chỉ tài khoản Admin App DMX mới có quyền quản trị danh sách này." }, 403);
        }
        const sub = String(body?.sub_action || "list").trim().toLowerCase();
        const isoNow = new Date().toISOString();

        if (sub === "list") {
          await ensureUserGiaoViecColumn(db);
          const [{ results }, thongKeDuLieu] = await Promise.all([
            db
              .prepare("SELECT id, username, email, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, COALESCE(cho_giao_viec, 0) AS cho_giao_viec, is_active, created_at, last_sign_in_at FROM dmx_users WHERE is_active = 1 AND lower(username) <> ?")
              .bind(DMX_ROOT_ADMIN)
              .all(),
            layThongKePhatSinhDuLieuTheoUser(db),
          ]);
          const users = (results || [])
            .map(u => {
              const idStr = String(u.id);
              const ten = String(u.username || "").trim().toLowerCase();
              const tkDl = thongKeDuLieu.get(idStr);
              return {
                id: idStr,
                username: ten,
                la_admin: Number(u.la_admin) === 1,
                cho_dung_bot: isUserBotAllowed(u),
                cho_xem_thi_dua_tinh: isUserThiDuaTinhAllowed(u),
                cho_xem_don_hang_xa: isUserDonHangXaAllowed(u),
                cho_chot_tuyen_to_roi: isUserChotTuyenAllowed(u),
                cho_dung_web: isUserWebAllowed(u),
                cho_giao_viec: isUserGiaoViecAllowed(u),
                created_at: formatIsoDateVN(u.created_at),
                last_sign_in_at: formatIsoDateVN(u.last_sign_in_at),
                so_ngay_du_lieu: Number(tkDl?.dayCount || 0),
              };
            })
            .filter(u => u.username && !isRootSuperAdmin(u.username))
            .sort((a, b) => (a.la_admin !== b.la_admin ? (a.la_admin ? -1 : 1) : a.username.localeCompare(b.username, "vi")));
          return jsonResponse({ ok: true, users });
        }

        if (sub === "create") {
          const tenChuan = normalizeDmxUsername(body?.username || body?.ten_dang_nhap);
          const matKhau = String(body?.password || body?.mat_khau || "");
          if (!/^[a-z0-9][a-z0-9._-]{2,39}$/.test(tenChuan)) {
            return jsonResponse({ loi: "Tên đăng nhập gồm 3–40 ký tự: chữ thường, số, dấu chấm, gạch ngang hoặc gạch dưới." }, 400);
          }
          if (matKhau.length < 6) {
            return jsonResponse({ loi: "Mật khẩu cần có ít nhất 6 ký tự." }, 400);
          }
          if (isRootSuperAdmin(tenChuan)) {
            return jsonResponse({ loi: "Tên đăng nhập này đã được hệ thống bảo lưu." }, 409);
          }
          const exists = await db.prepare("SELECT id FROM dmx_users WHERE lower(username) = ? LIMIT 1").bind(tenChuan).first();
          if (exists?.id) {
            return jsonResponse({ loi: `Tên đăng nhập "${tenChuan}" đã tồn tại.` }, 409);
          }
          const email = `${tenChuan}${DMX_EMAIL_SUFFIX}`;
          const quyenAdmin = Boolean(body?.la_admin);
          const choDungBot = Boolean(body?.cho_dung_bot);
          const choXemThiDuaTinh = Boolean(body?.cho_xem_thi_dua_tinh);
          const choXemDonHangXa = Boolean(body?.cho_xem_don_hang_xa);
          const choChotTuyen = Boolean(body?.cho_chot_tuyen_to_roi);
          const choDungWeb = Boolean(body?.cho_dung_web);
          const newId = crypto.randomUUID();
          const storeId = crypto.randomUUID();
          const salt = generateSaltHex(16);
          const hash = await hashPassword(matKhau, salt);

          await db.batch([
            db
              .prepare(
                `INSERT INTO dmx_users (id, username, email, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version, created_at, last_sign_in_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, 1, ?, '')`
              )
              .bind(newId, tenChuan, email, hash, salt, quyenAdmin ? 1 : 0, choDungBot ? 1 : 0, choXemThiDuaTinh ? 1 : 0, choXemDonHangXa ? 1 : 0, choChotTuyen ? 1 : 0, choDungWeb ? 1 : 0, isoNow),
            db
              .prepare(
                `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
                 VALUES (?, ?, 'MAC_DINH', 'Siêu thị mặc định', '{}', ?, ?)`
              )
              .bind(storeId, newId, isoNow, isoNow),
            db
              .prepare(
                `INSERT INTO dmx_ho_so (nguoi_dung_id, ten_dang_nhap, cai_dat, sieu_thi_dang_chon, ngay_tao, ngay_cap_nhat)
                 VALUES (?, ?, '{}', ?, ?, ?)`
              )
              .bind(newId, tenChuan, storeId, isoNow, isoNow),
            prepareBumpSyncMetaStmt(db, { data: true, isoNow }),
          ]);

          if (choDungWeb) {
            await syncWebOwnerAccount(env, { username: tenChuan, passwordHash: hash, salt, isActive: true }).catch(() => {});
          }

          return jsonResponse({
            ok: true,
            user: {
              id: newId,
              username: tenChuan,
              la_admin: quyenAdmin,
              cho_dung_bot: choDungBot,
              cho_xem_thi_dua_tinh: choXemThiDuaTinh,
              cho_xem_don_hang_xa: choXemDonHangXa,
              cho_chot_tuyen_to_roi: choChotTuyen,
              cho_dung_web: choDungWeb,
            },
          });
        }

        if (sub === "update_permissions") {
          await ensureUserGiaoViecColumn(db);
          const targetId = String(body?.user_id || "").trim();
          if (!targetId) return jsonResponse({ loi: "Thiếu user_id." }, 400);
          const target = await db
            .prepare("SELECT id, username, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, COALESCE(cho_giao_viec, 0) AS cho_giao_viec FROM dmx_users WHERE id = ? LIMIT 1")
            .bind(targetId)
            .first();
          if (!target?.id || isRootSuperAdmin(target.username)) {
            return jsonResponse({ loi: "Không tìm thấy tài khoản cần cập nhật." }, 404);
          }

          const nextAdmin = typeof body?.la_admin === "boolean" ? (body.la_admin ? 1 : 0) : Number(target.la_admin || 0);
          const nextBot = typeof body?.cho_dung_bot === "boolean" ? (body.cho_dung_bot ? 1 : 0) : Number(target.cho_dung_bot || 0);
          const nextTDT = typeof body?.cho_xem_thi_dua_tinh === "boolean" ? (body.cho_xem_thi_dua_tinh ? 1 : 0) : Number(target.cho_xem_thi_dua_tinh || 0);
          const nextDHX = typeof body?.cho_xem_don_hang_xa === "boolean" ? (body.cho_xem_don_hang_xa ? 1 : 0) : Number(target.cho_xem_don_hang_xa || 0);
          const nextTTR = typeof body?.cho_chot_tuyen_to_roi === "boolean" ? (body.cho_chot_tuyen_to_roi ? 1 : 0) : Number(target.cho_chot_tuyen_to_roi || 0);
          const nextWeb = typeof body?.cho_dung_web === "boolean" ? (body.cho_dung_web ? 1 : 0) : Number(target.cho_dung_web || 0);
          const nextGV = typeof body?.cho_giao_viec === "boolean" ? (body.cho_giao_viec ? 1 : 0) : Number(target.cho_giao_viec || 0);

          await db.batch([
            db
              .prepare(
                `UPDATE dmx_users
                 SET la_admin = ?, cho_dung_bot = ?, cho_xem_thi_dua_tinh = ?, cho_xem_don_hang_xa = ?, cho_chot_tuyen_to_roi = ?, cho_dung_web = ?, cho_giao_viec = ?
                 WHERE id = ?`
              )
              .bind(nextAdmin, nextBot, nextTDT, nextDHX, nextTTR, nextWeb, nextGV, targetId),
            prepareBumpSyncMetaStmt(db, { data: true, isoNow }),
          ]);

          if (typeof body?.cho_dung_web === "boolean") {
            await syncWebOwnerAccount(env, {
              username: String(target.username || "").trim().toLowerCase(),
              passwordHash: target.password_hash,
              salt: target.salt,
              isActive: nextWeb === 1,
            }).catch(() => {});
          }

          return jsonResponse({
            ok: true,
            user: {
              id: targetId,
              username: String(target.username || "").trim().toLowerCase(),
              la_admin: nextAdmin === 1,
              cho_dung_bot: nextBot === 1,
              cho_xem_thi_dua_tinh: nextTDT === 1,
              cho_xem_don_hang_xa: nextDHX === 1,
              cho_chot_tuyen_to_roi: nextTTR === 1,
              cho_dung_web: nextWeb === 1,
              cho_giao_viec: nextGV === 1,
            },
          });
        }

        if (sub === "reset_password") {
          const targetId = String(body?.user_id || "").trim();
          const newPw = String(body?.password || "");
          if (!targetId || newPw.length < 6) {
            return jsonResponse({ loi: "Mật khẩu mới cần ít nhất 6 ký tự." }, 400);
          }
          const target = await db.prepare("SELECT id, username FROM dmx_users WHERE id = ? LIMIT 1").bind(targetId).first();
          if (!target?.id || isRootSuperAdmin(target.username)) {
            return jsonResponse({ loi: "Không tìm thấy tài khoản." }, 404);
          }
          const salt = generateSaltHex(16);
          const hash = await hashPassword(newPw, salt);
          await db
            .prepare("UPDATE dmx_users SET password_hash = ?, salt = ?, token_version = COALESCE(token_version, 1) + 1 WHERE id = ?")
            .bind(hash, salt, targetId)
            .run();
          return jsonResponse({ ok: true });
        }

        if (sub === "delete") {
          const targetId = String(body?.user_id || "").trim();
          if (!targetId) return jsonResponse({ loi: "Thiếu user_id." }, 400);
          const target = await db.prepare("SELECT id, username FROM dmx_users WHERE id = ? LIMIT 1").bind(targetId).first();
          if (!target?.id || isRootSuperAdmin(target.username)) {
            return jsonResponse({ loi: "Không thể xóa tài khoản này." }, 400);
          }
          await db.batch([
            db
              .prepare("UPDATE dmx_users SET is_active = 0, cho_dung_bot = 0, cho_dung_web = 0, token_version = COALESCE(token_version, 1) + 1 WHERE id = ?")
              .bind(targetId),
            prepareBumpSyncMetaStmt(db, { data: true, isoNow }),
          ]);
          return jsonResponse({ ok: true });
        }

        return jsonResponse({ loi: "Tham số admin_users không hợp lệ." }, 400);
      }

      if (action === "vps_scan_create") {
        await ensureScanJobsTable(db);
        const sid = String(body?.store_id || "").trim();
        const ngay = String(body?.ngay || "").trim();
        const cheDo = String(body?.che_do || "luy_ke").trim();
        const preferredModel = String(body?.preferred_model || "auto").trim();
        if (!sid || !/^\d{4}-\d{2}-\d{2}$/.test(ngay)) {
          return jsonResponse({ loi: "Thiếu thông tin siêu thị hoặc ngày báo cáo." }, 400);
        }
        const access = await resolveStoreAccess(env, virtualUser, sid);
        if (!access?.sieuThiId) return jsonResponse({ loi: "Không tìm thấy siêu thị hợp lệ." }, 404);

        const keySet = new Set();
        const addKey = (k) => {
          const clean = String(k || "").trim();
          if (clean.length >= 20) keySet.add(clean);
        };
        if (Array.isArray(body?.fallback_api_keys)) {
          for (const k of body.fallback_api_keys) addKey(k);
        }
        // Đọc Gemini API Key từ siêu thị đang chọn & các siêu thị cùng chủ tài khoản trong dmx-v2-db
        const { results: ownerStores } = await db
          .prepare("SELECT id, cai_dat FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY CASE WHEN id = ? THEN 0 ELSE 1 END ASC")
          .bind(access.ownerUserId, access.sieuThiId)
          .all();
        for (const st of ownerStores || []) {
          const cd = safeJsonParse(st.cai_dat, {}) || {};
          addKey(cd.geminiApiKey);
          addKey(cd.geminiApiKey2);
          addKey(cd.geminiApiKey3);
        }
        const apiKeys = Array.from(keySet).slice(0, 5);
        if (apiKeys.length === 0) {
          return jsonResponse({ loi: "Siêu thị chưa cấu hình Gemini API Key. Hãy nhập key trong mục LINE Bot, Fanpage & ST → Cài đặt Siêu thị." }, 400);
        }
        const jobId = crypto.randomUUID();
        const nowIso = new Date().toISOString();
        await db
          .prepare(
            `INSERT INTO dmx_scan_jobs
              (id, nguoi_dung_id, sieu_thi_id, ngay, che_do, so_anh, image_keys_json, api_keys_json, preferred_model, status, tom_tat, ket_qua_json, loi, da_xem, ngay_tao, ngay_cap_nhat)
             VALUES (?, ?, ?, ?, ?, 0, '[]', ?, ?, 'uploading', '', '', '', 0, ?, ?)`
          )
          .bind(jobId, access.ownerUserId, access.sieuThiId, ngay, cheDo, JSON.stringify(apiKeys), preferredModel, nowIso, nowIso)
          .run();
        return jsonResponse({ ok: true, job_id: jobId, owner_user_id: access.ownerUserId, store_id: access.sieuThiId, key_count: apiKeys.length });
      }

      if (action === "vps_scan_submit") {
        await ensureScanJobsTable(db);
        const jobId = String(body?.job_id || "").trim();
        if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
        const job = await db.prepare("SELECT id, so_anh FROM dmx_scan_jobs WHERE id = ? LIMIT 1").bind(jobId).first();
        if (!job?.id) return jsonResponse({ loi: "Không tìm thấy phiên quét." }, 404);
        const nowIso = new Date().toISOString();
        await db
          .prepare("UPDATE dmx_scan_jobs SET status = 'pending', ngay_cap_nhat = ? WHERE id = ?")
          .bind(nowIso, jobId)
          .run();
        return jsonResponse({ ok: true, job_id: jobId, so_anh: Number(job.so_anh || 0) });
      }

      if (action === "vps_scan_status") {
        await ensureScanJobsTable(db);
        const jobId = String(body?.job_id || "").trim();
        if (!jobId) return jsonResponse({ loi: "Thiếu job_id." }, 400);
        const job = await db
          .prepare(
            `SELECT id, nguoi_dung_id, sieu_thi_id, ngay, che_do, so_anh, status, tom_tat, loi, da_xem, ngay_tao, ngay_cap_nhat
             FROM dmx_scan_jobs WHERE id = ? LIMIT 1`
          )
          .bind(jobId)
          .first();
        if (!job?.id) return jsonResponse({ loi: "Không tìm thấy phiên quét." }, 404);
        return jsonResponse({ ok: true, job });
      }

      if (action === "ai_report_enqueue") {
        const reqSid = String(body?.store_id || "").trim();
        const access = await resolveStoreAccess(env, virtualUser, reqSid);
        if (!access) return jsonResponse({ loi: "Không tìm thấy siêu thị hợp lệ." }, 404);
        const enq = await enqueueAiReportJob(env, {
          loai: "secretary",
          nguoiDungId: access.ownerUserId,
          requesterUserId: virtualUser.id,
          sourceClient: "web",
          sieuThiId: access.sieuThiId,
          tenSieuThi: String(body?.store_name || ""),
          ngay: String(body?.ngay || "").trim(),
          fingerprint: String(body?.fingerprint || "").trim(),
          summary: body?.summary && typeof body.summary === "object" ? body.summary : null,
          extraApiKeys: Array.isArray(body?.fallback_api_keys) ? body.fallback_api_keys : [],
          preferredModel: String(body?.preferred_model || "auto"),
          force: Boolean(body?.force),
          notifyPush: true,
        });
        return jsonResponse({
          ok: true,
          queued: !enq.cached,
          cached: Boolean(enq.cached),
          job: enq.job,
        });
      }

      if (action === "ai_report_latest") {
        await ensureAiReportJobsTable(db);
        const reqSid = String(body?.store_id || "").trim();
        const access = await resolveStoreAccess(env, virtualUser, reqSid);
        if (!access) return jsonResponse({ ok: true, latest_done: null, active_job: null });
        const ngayParam = String(body?.ngay || layGioVietNam().ngay).trim();
        const activeCutoff = new Date(Date.now() - 3 * 60 * 1000).toISOString();
        const [doneRow, activeRow] = await Promise.all([
          db
            .prepare(
              `SELECT * FROM dmx_ai_report_jobs
               WHERE loai = 'secretary' AND nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ?
                 AND status = 'done' AND noi_dung <> ''
               ORDER BY ngay_cap_nhat DESC LIMIT 1`
            )
            .bind(access.ownerUserId, access.sieuThiId, ngayParam)
            .first(),
          db
            .prepare(
              `SELECT * FROM dmx_ai_report_jobs
               WHERE loai = 'secretary' AND nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ?
                 AND status IN ('pending', 'processing') AND ngay_cap_nhat >= ?
               ORDER BY ngay_tao DESC LIMIT 1`
            )
            .bind(access.ownerUserId, access.sieuThiId, ngayParam, activeCutoff)
            .first(),
        ]);
        return jsonResponse({
          ok: true,
          latest_done: serializeAiReportJobPublic(doneRow),
          active_job: serializeAiReportJobPublic(activeRow),
        });
      }

      if (action === "line_config") {
        const reqSid = String(body?.store_id || "").trim();
        const access = await resolveStoreAccess(env, virtualUser, reqSid);
        if (!access?.sieuThiId) return jsonResponse({ loi: "Không xác định được siêu thị hợp lệ." }, 404);
        const targetOwnerId = access.ownerUserId;
        const targetSid = access.sieuThiId;
        await ensureLineBindPairColumns(db);
        const [ownerInfo, linkRow, nhomRes, lichRes] = await Promise.all([
          db.prepare("SELECT id, username, la_admin, cho_dung_bot FROM dmx_users WHERE id = ? LIMIT 1").bind(targetOwnerId).first(),
          db.prepare("SELECT line_user_id, ngay_cap_nhat FROM dmx_line_lien_ket WHERE nguoi_dung_id = ? ORDER BY ngay_cap_nhat DESC LIMIT 1").bind(targetOwnerId).first(),
          db.prepare("SELECT line_group_id, ten_nhom, dang_hoat_dong, COALESCE(pair_hash, '') AS pair_hash FROM dmx_line_nhom WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC").bind(targetOwnerId).all(),
          db.prepare("SELECT id, line_group_id, sieu_thi_id, gio, cac_thu, cac_noi_dung, kieu_gui, dang_hoat_dong FROM dmx_line_lich_gui WHERE nguoi_dung_id = ? AND sieu_thi_id = ? ORDER BY gio ASC").bind(targetOwnerId, targetSid).all(),
        ]);

        const allGroups = nhomRes?.results || [];
        const oaPairSet = new Set();
        const oaNameSet = new Set();
        let oaGroupsCount = 0;
        for (const g of allGroups) {
          if (!isVpsLineGroupId(g.line_group_id) && Number(g.dang_hoat_dong) === 1) {
            oaGroupsCount += 1;
            if (g.pair_hash) oaPairSet.add(String(g.pair_hash));
            const nk = normalizePairGroupName(g.ten_nhom || "");
            if (nk) oaNameSet.add(nk);
          }
        }
        const vpsGroups = allGroups.filter((g) => isVpsLineGroupId(g.line_group_id));
        const gids = vpsGroups.map((g) => String(g.line_group_id || "")).filter(Boolean);
        const nhacMap = new Map();
        if (gids.length > 0) {
          const ph = gids.map(() => "?").join(",");
          const nhacRes = await db
            .prepare(`SELECT line_group_id, bat_nhac_phan_hoi, so_phut_cho FROM dmx_line_cau_hinh_nhac WHERE line_group_id IN (${ph})`)
            .bind(...gids)
            .all()
            .catch(() => ({ results: [] }));
          for (const r of nhacRes?.results || []) {
            nhacMap.set(String(r.line_group_id), {
              bat: Number(r.bat_nhac_phan_hoi) === 1,
              phut: Number(r.so_phut_cho || 30),
            });
          }
        }
        const rawLineUid = String(linkRow?.line_user_id || "").trim();
        const lineUidMask = rawLineUid.length > 10 ? `${rawLineUid.slice(0, 6)}…${rawLineUid.slice(-4)}` : rawLineUid;
        const botAllowed = isSuper || isUserBotAllowed(ownerInfo || ownerRow);

        return jsonResponse({
          ok: true,
          cho_dung_bot: botAllowed,
          owner_username: String(ownerInfo?.username || ownerRow?.username || "").trim(),
          da_lien_ket_line: Boolean(rawLineUid),
          line_user_id_mask: lineUidMask,
          lien_ket_luc: linkRow?.ngay_cap_nhat ? formatIsoDateVN(linkRow.ngay_cap_nhat) : "",
          oa_groups_count: oaGroupsCount,
          groups: vpsGroups.map((g) => {
            const nh = nhacMap.get(String(g.line_group_id));
            const ph = String(g.pair_hash || "").trim();
            const nk = normalizePairGroupName(g.ten_nhom || "");
            return {
              line_group_id: g.line_group_id,
              ten_nhom: g.ten_nhom,
              dang_hoat_dong: Number(g.dang_hoat_dong) === 1,
              da_gan_oa: Boolean((ph && oaPairSet.has(ph)) || (nk && oaNameSet.has(nk))),
              bat_nhac_phan_hoi: nh ? nh.bat : false,
              so_phut_cho: nh ? nh.phut : 30,
            };
          }),
          schedules: (lichRes?.results || [])
            .filter((l) => isVpsLineGroupId(l.line_group_id))
            .map((l) => ({
              id: l.id,
              line_group_id: l.line_group_id,
              sieu_thi_id: l.sieu_thi_id,
              gio: String(l.gio || "").slice(0, 5),
              cac_thu: safeJsonParse(l.cac_thu, []),
              cac_noi_dung: safeJsonParse(l.cac_noi_dung, []),
              kieu_gui: l.kieu_gui || "anh",
              dang_hoat_dong: Number(l.dang_hoat_dong) === 1,
            })),
        });
      }

      if (
        action === "line_link" ||
        action === "line_unlink" ||
        action === "line_group_code" ||
        action === "line_delete_group" ||
        action === "line_save_schedule" ||
        action === "line_delete_schedule" ||
        action === "line_reminder"
      ) {
        const reqSid = String(body?.store_id || "").trim();
        const access = await resolveStoreAccess(env, virtualUser, reqSid);
        if (!access?.sieuThiId) return jsonResponse({ loi: "Không xác định được siêu thị hợp lệ." }, 404);
        const targetOwnerId = access.ownerUserId;
        const targetSid = access.sieuThiId;
        const ownerInfo = await db.prepare("SELECT id, username, la_admin, cho_dung_bot FROM dmx_users WHERE id = ? LIMIT 1").bind(targetOwnerId).first();
        const botAllowed = isSuper || isUserBotAllowed(ownerInfo || ownerRow);
        if (!botAllowed) {
          return jsonResponse({ loi: BOT_LINE_FORBIDDEN_MSG }, 403);
        }
        const isoNow = new Date().toISOString();

        if (action === "line_link") {
          const maSach = String(body?.ma || "").replace(/\D/g, "");
          if (maSach.length !== 6) {
            return jsonResponse({ loi: "Mã liên kết LINE phải gồm đúng 6 chữ số." }, 400);
          }
          const maHash = await sha256Hex(maSach);
          const row = await db
            .prepare("SELECT line_user_id FROM dmx_line_ma_lien_ket WHERE ma_hash = ? AND het_han > ? LIMIT 1")
            .bind(maHash, isoNow)
            .first();
          if (!row?.line_user_id) {
            return jsonResponse({ loi: "Mã liên kết không đúng hoặc đã hết hạn. Hãy nhắn /lienket cho Bot OA trên LINE để lấy mã mới." }, 400);
          }
          await db.batch([
            db.prepare("DELETE FROM dmx_line_lien_ket WHERE nguoi_dung_id = ?").bind(targetOwnerId),
            db
              .prepare(
                `INSERT INTO dmx_line_lien_ket (line_user_id, nguoi_dung_id, ngay_tao, ngay_cap_nhat)
                 VALUES (?, ?, ?, ?)
                 ON CONFLICT(line_user_id) DO UPDATE SET
                   nguoi_dung_id = excluded.nguoi_dung_id,
                   ngay_cap_nhat = excluded.ngay_cap_nhat`
              )
              .bind(row.line_user_id, targetOwnerId, isoNow, isoNow),
            db.prepare("DELETE FROM dmx_line_ma_lien_ket WHERE line_user_id = ?").bind(row.line_user_id),
          ]);
          return jsonResponse({
            ok: true,
            thong_bao: `Đã liên kết tài khoản LINE với ${String(ownerInfo?.username || "DMX")} thành công!`,
          });
        }

        if (action === "line_unlink") {
          await db.prepare("DELETE FROM dmx_line_lien_ket WHERE nguoi_dung_id = ?").bind(targetOwnerId).run();
          return jsonResponse({ ok: true, thong_bao: "Đã hủy liên kết tài khoản LINE cá nhân." });
        }

        if (action === "line_group_code") {
          await ensureLineBindPairColumns(db);
          const soPhut = THOI_HAN_MA_PHUT;
          const otp = randomSixDigits();
          const maHash = await sha256Hex(otp);
          const hetHan = new Date(Date.now() + soPhut * 60_000).toISOString();
          await db.batch([
            db.prepare("DELETE FROM dmx_line_ma_gan_nhom WHERE nguoi_dung_id = ?").bind(targetOwnerId),
            db
              .prepare("INSERT INTO dmx_line_ma_gan_nhom (ma_hash, nguoi_dung_id, het_han, ngay_tao, da_gan_oa, da_gan_vps) VALUES (?, ?, ?, ?, 0, 0)")
              .bind(maHash, targetOwnerId, hetHan, isoNow),
          ]);
          return jsonResponse({ ok: true, otp, ma: otp, expires_minutes: soPhut });
        }

        if (action === "line_delete_group") {
          const groupId = String(body?.line_group_id || "").trim();
          if (!groupId) return jsonResponse({ loi: "Thiếu mã nhóm LINE cần xóa." }, 400);
          await db.batch([
            db.prepare("DELETE FROM dmx_line_lich_gui WHERE line_group_id = ? AND nguoi_dung_id = ?").bind(groupId, targetOwnerId),
            db.prepare("DELETE FROM dmx_line_cau_hinh_nhac WHERE line_group_id = ?").bind(groupId),
            db.prepare("DELETE FROM dmx_line_nhom WHERE line_group_id = ? AND nguoi_dung_id = ?").bind(groupId, targetOwnerId),
            prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
          ]);
          return jsonResponse({ ok: true });
        }

        if (action === "line_save_schedule") {
          const groupId = String(body?.line_group_id || "").trim();
          const gio = String(body?.gio || "").trim();
          const cacThu = Array.isArray(body?.cac_thu) ? body.cac_thu.map(Number).filter((n) => n >= 1 && n <= 7) : [];
          const cacNoiDung = Array.isArray(body?.cac_noi_dung) ? body.cac_noi_dung.map(String).filter(Boolean) : [];
          const kieuGui = body?.kieu_gui === "text" ? "text" : "anh";
          const dangHoatDong = body?.dang_hoat_dong !== false;
          if (!groupId || !/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/.test(gio) || !cacThu.length || !cacNoiDung.length) {
            return jsonResponse({ loi: "Vui lòng chọn nhóm LINE, giờ gửi, các thứ trong tuần và ít nhất 1 nội dung gửi." }, 400);
          }
          if (!isVpsLineGroupId(groupId)) {
            return jsonResponse({ loi: "Nhóm này thuộc Bot OA. Hãy gõ /gannhom MÃ để gắn Bot VPS gửi lịch tự động." }, 400);
          }
          const owned = await db
            .prepare("SELECT line_group_id FROM dmx_line_nhom WHERE line_group_id = ? AND nguoi_dung_id = ? LIMIT 1")
            .bind(groupId, targetOwnerId)
            .first();
          if (!owned?.line_group_id) {
            return jsonResponse({ loi: "Nhóm LINE không thuộc tài khoản siêu thị này." }, 403);
          }
          const gioFull = gio.length === 5 ? `${gio}:00` : gio;
          const editId = String(body?.id || "").trim();
          const schedId = editId || crypto.randomUUID();
          if (editId) {
            await db.batch([
              db
                .prepare(
                  `UPDATE dmx_line_lich_gui
                   SET line_group_id = ?, sieu_thi_id = ?, gio = ?, cac_thu = ?, cac_noi_dung = ?,
                       kieu_gui = ?, dang_hoat_dong = ?, lan_gui_cuoi = NULL, ngay_cap_nhat = ?
                   WHERE id = ? AND nguoi_dung_id = ?`
                )
                .bind(groupId, targetSid, gioFull, JSON.stringify(cacThu), JSON.stringify(cacNoiDung), kieuGui, dangHoatDong ? 1 : 0, isoNow, editId, targetOwnerId),
              prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
            ]);
          } else {
            await db.batch([
              db
                .prepare(
                  `INSERT INTO dmx_line_lich_gui (id, line_group_id, nguoi_dung_id, sieu_thi_id, gio, cac_thu, cac_noi_dung, kieu_gui, dang_hoat_dong, lan_gui_cuoi, ngay_tao, ngay_cap_nhat)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)`
                )
                .bind(schedId, groupId, targetOwnerId, targetSid, gioFull, JSON.stringify(cacThu), JSON.stringify(cacNoiDung), kieuGui, dangHoatDong ? 1 : 0, isoNow, isoNow),
              prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
            ]);
          }
          return jsonResponse({ ok: true, id: schedId });
        }

        if (action === "line_delete_schedule") {
          const schedId = String(body?.id || "").trim();
          if (!schedId) return jsonResponse({ loi: "Thiếu mã lịch cần xóa." }, 400);
          await db.batch([
            db.prepare("DELETE FROM dmx_line_lich_gui WHERE id = ? AND nguoi_dung_id = ?").bind(schedId, targetOwnerId),
            prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
          ]);
          return jsonResponse({ ok: true });
        }

        if (action === "line_reminder") {
          const groupId = String(body?.line_group_id || "").trim();
          const bat = Boolean(body?.bat_nhac_phan_hoi);
          const soPhut = Math.max(1, Math.min(1440, Math.round(Number(body?.so_phut_cho || 30))));
          if (!groupId || !isVpsLineGroupId(groupId)) {
            return jsonResponse({ loi: "Mã nhóm LINE VPS không hợp lệ." }, 400);
          }
          if (!isSuper) {
            const ownGrp = await db
              .prepare("SELECT line_group_id FROM dmx_line_nhom WHERE line_group_id = ? AND nguoi_dung_id = ? LIMIT 1")
              .bind(groupId, targetOwnerId)
              .first();
            if (!ownGrp?.line_group_id) {
              return jsonResponse({ loi: "Không có quyền chỉnh cấu hình nhắc cho nhóm LINE này." }, 403);
            }
          }
          await db.batch([
            db
              .prepare(
                `INSERT INTO dmx_line_cau_hinh_nhac (line_group_id, bat_nhac_phan_hoi, so_phut_cho, ngay_cap_nhat)
                 VALUES (?, ?, ?, ?)
                 ON CONFLICT(line_group_id) DO UPDATE SET
                   bat_nhac_phan_hoi = excluded.bat_nhac_phan_hoi,
                   so_phut_cho = excluded.so_phut_cho,
                   ngay_cap_nhat = excluded.ngay_cap_nhat`
              )
              .bind(groupId, bat ? 1 : 0, soPhut, isoNow),
            prepareBumpSyncMetaStmt(db, { sched: true, isoNow }),
          ]);
          return jsonResponse({ ok: true });
        }
      }

      return jsonResponse({ loi: "Action bridge không hợp lệ." }, 400);
    }

    if (path === "/api/dmx/web-hub/feedback-image") {
      if (!env.R2_IMAGES) {
        return jsonResponse({ loi: "Chưa gắn R2_IMAGES trên Worker." }, 503);
      }
      if (method === "POST") {
        const body = await request.json().catch(() => ({}));
        const key = String(body?.key || "").trim();
        if (!/^feedback\/[a-zA-Z0-9._-]+\.(jpg|png|webp|gif)$/.test(key)) {
          return jsonResponse({ loi: "Key ảnh góp ý không hợp lệ." }, 400);
        }
        const rawBytes = decodeBase64ToUint8Array(body?.bytes_base64 || "");
        const imgCheck = detectSafeFeedbackImage(rawBytes);
        if (!imgCheck.ok) {
          return jsonResponse({ loi: imgCheck.error }, 400);
        }
        await env.R2_IMAGES.put(key, rawBytes, {
          httpMetadata: { contentType: imgCheck.mime },
        });
        return jsonResponse({ ok: true, key, mime: imgCheck.mime, size: rawBytes.byteLength });
      }
      if (method === "GET") {
        let key = String(url.searchParams.get("key") || "").trim();
        if (!key) {
          const fbId = String(url.searchParams.get("id") || "").trim();
          if (fbId) {
            const db = getDb(env);
            await ensureFeedbackTable(db);
            const fbRow = await db
              .prepare("SELECT anh_r2_key FROM dmx_gop_y WHERE id = ? LIMIT 1")
              .bind(fbId)
              .first();
            key = String(fbRow?.anh_r2_key || "").trim();
          }
        }
        if (!/^feedback\/[a-zA-Z0-9._-]+\.(jpg|png|webp|gif)$/.test(key)) {
          return new Response("Invalid key", { status: 400 });
        }
        const obj = await env.R2_IMAGES.get(key);
        if (!obj) return new Response("Not found", { status: 404 });
        const headers = new Headers();
        obj.writeHttpMetadata(headers);
        if (!headers.has("Content-Type")) headers.set("Content-Type", "image/jpeg");
        headers.set("X-Content-Type-Options", "nosniff");
        headers.set("Content-Security-Policy", "default-src 'none'; sandbox");
        headers.set("Cache-Control", "private, max-age=3600");
        return new Response(obj.body, { status: 200, headers });
      }
      if (method === "DELETE") {
        const key = String(url.searchParams.get("key") || "").trim();
        if (!/^feedback\/[a-zA-Z0-9._-]+\.(jpg|png|webp|gif)$/.test(key)) {
          return jsonResponse({ loi: "Key ảnh góp ý không hợp lệ." }, 400);
        }
        await env.R2_IMAGES.delete(key).catch(() => {});
        return jsonResponse({ ok: true });
      }
    }

    if (path === "/api/dmx/web-hub/feedback") {
      const db = getDb(env);
      await ensureFeedbackTable(db);
      if (method === "GET") {
        const { results } = await db
          .prepare(
            `SELECT id, nguon, tenant_id, username, display_name, role, sieu_thi_ten, noi_dung, anh_r2_key, anh_storage, anh_mime, anh_size_bytes, da_xem, ngay_tao
             FROM dmx_gop_y
             ORDER BY ngay_tao DESC
             LIMIT 100`
          )
          .all();
        const items = (results || []).map((r) => ({
          id: String(r.id),
          nguon: String(r.nguon || "app"),
          tenant_id: String(r.tenant_id || ""),
          username: String(r.username || ""),
          display_name: String(r.display_name || r.username || ""),
          role: String(r.role || ""),
          sieu_thi_ten: String(r.sieu_thi_ten || ""),
          noi_dung: String(r.noi_dung || ""),
          anh_r2_key: String(r.anh_r2_key || ""),
          anh_storage: String(r.anh_storage || ""),
          has_image: Boolean(r.anh_r2_key),
          anh_mime: String(r.anh_mime || ""),
          anh_size_bytes: Number(r.anh_size_bytes || 0),
          da_xem: Number(r.da_xem || 0) === 1,
          ngay_tao: String(r.ngay_tao || ""),
        }));
        const unreadCount = items.filter((it) => !it.da_xem).length;
        return jsonResponse({ ok: true, items, unread_count: unreadCount });
      }
      if (method === "POST") {
        const body = await request.json().catch(() => ({}));
        const id = String(body?.id || crypto.randomUUID()).trim().slice(0, 80);
        const nguon = String(body?.nguon || "web").trim().slice(0, 20);
        const tenantId = String(body?.tenant_id || "").trim().slice(0, 80);
        const username = String(body?.username || "").trim().slice(0, 80);
        const displayName = String(body?.display_name || username || "").trim().slice(0, 120);
        const role = String(body?.role || "user").trim().slice(0, 32);
        const sieuThiTen = String(body?.sieu_thi_ten || "").trim().slice(0, 120);
        const noiDung = String(body?.noi_dung || "").trim().slice(0, 4000);
        const anhR2Key = String(body?.anh_r2_key || "").trim().slice(0, 200);
        const anhStorage = String(body?.anh_storage || "").trim().slice(0, 32);
        const anhMime = String(body?.anh_mime || "").trim().slice(0, 64);
        const anhSizeBytes = Number(body?.anh_size_bytes || 0) || 0;
        const ngayTao = String(body?.ngay_tao || new Date().toISOString()).trim().slice(0, 40);
        if (!noiDung && !anhR2Key) {
          return jsonResponse({ loi: "Thiếu nội dung góp ý." }, 400);
        }
        await db
          .prepare(
            `INSERT OR REPLACE INTO dmx_gop_y (id, nguon, tenant_id, username, display_name, role, sieu_thi_ten, noi_dung, anh_r2_key, anh_storage, anh_mime, anh_size_bytes, da_xem, ngay_tao)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)`
          )
          .bind(
            id,
            nguon,
            tenantId,
            username,
            displayName,
            role,
            sieuThiTen,
            noiDung,
            anhR2Key,
            anhStorage,
            anhMime,
            anhSizeBytes,
            ngayTao
          )
          .run();
        return jsonResponse({ ok: true, id }, 201);
      }
      if (method === "PATCH") {
        const body = await request.json().catch(() => ({}));
        if (body?.mark_all_read) {
          await db.prepare("UPDATE dmx_gop_y SET da_xem = 1 WHERE da_xem = 0").run();
          return jsonResponse({ ok: true });
        }
        const id = String(body?.id || "").trim();
        if (!id) return jsonResponse({ loi: "Thiếu mã góp ý." }, 400);
        await db.prepare("UPDATE dmx_gop_y SET da_xem = 1 WHERE id = ?").bind(id).run();
        return jsonResponse({ ok: true });
      }
      if (method === "DELETE") {
        const body = await request.json().catch(() => ({}));
        const id = String(url.searchParams.get("id") || body?.id || "").trim();
        if (!id) return jsonResponse({ loi: "Thiếu mã góp ý cần xóa." }, 400);
        const row = await db
          .prepare("SELECT anh_r2_key FROM dmx_gop_y WHERE id = ? LIMIT 1")
          .bind(id)
          .first();
        await db.prepare("DELETE FROM dmx_gop_y WHERE id = ?").bind(id).run();
        if (row?.anh_r2_key && env.R2_IMAGES) {
          await env.R2_IMAGES.delete(String(row.anh_r2_key)).catch(() => {});
        }
        return jsonResponse({ ok: true });
      }
    }

    return jsonResponse({ loi: "Không tìm thấy endpoint web-hub." }, 404);
  } catch (err) {
    console.error("WebHub bridge error", err);
    return jsonResponse({ loi: err instanceof Error ? err.message : "Lỗi cầu nối WebHub." }, 500);
  }
}

const feedbackTableReadyDbs = new WeakSet();
const MAX_FEEDBACK_IMAGE_BYTES = 5 * 1024 * 1024;

async function ensureFeedbackTable(db) {
  if (!db || feedbackTableReadyDbs.has(db)) return;
  await db.batch([
    db.prepare(
      `CREATE TABLE IF NOT EXISTS dmx_gop_y (
        id TEXT PRIMARY KEY,
        nguon TEXT NOT NULL DEFAULT 'app',
        tenant_id TEXT NOT NULL DEFAULT '',
        username TEXT NOT NULL DEFAULT '',
        display_name TEXT NOT NULL DEFAULT '',
        role TEXT NOT NULL DEFAULT '',
        sieu_thi_ten TEXT NOT NULL DEFAULT '',
        noi_dung TEXT NOT NULL DEFAULT '',
        anh_r2_key TEXT NOT NULL DEFAULT '',
        anh_storage TEXT NOT NULL DEFAULT '',
        anh_mime TEXT NOT NULL DEFAULT '',
        anh_size_bytes INTEGER NOT NULL DEFAULT 0,
        da_xem INTEGER NOT NULL DEFAULT 0,
        ngay_tao TEXT NOT NULL DEFAULT ''
      )`
    ),
    db.prepare("CREATE INDEX IF NOT EXISTS idx_dmx_gop_y_created ON dmx_gop_y(ngay_tao DESC)"),
  ]);
  feedbackTableReadyDbs.add(db);
}

function decodeBase64ToUint8Array(raw) {
  let b64 = String(raw || "").trim();
  if (!b64) return new Uint8Array(0);
  const commaIdx = b64.indexOf(",");
  if (b64.startsWith("data:") && commaIdx > 0) {
    b64 = b64.slice(commaIdx + 1);
  }
  b64 = b64.replace(/\s+/g, "");
  try {
    const bin = atob(b64);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  } catch {
    return new Uint8Array(0);
  }
}

function detectSafeFeedbackImage(bytes) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength < 12) {
    return { ok: false, error: "Ảnh đính kèm không hợp lệ." };
  }
  if (bytes.byteLength > MAX_FEEDBACK_IMAGE_BYTES) {
    return { ok: false, error: "Ảnh góp ý tối đa 5MB." };
  }
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return { ok: true, mime: "image/jpeg", ext: "jpg" };
  }
  if (bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) {
    return { ok: true, mime: "image/png", ext: "png" };
  }
  if (
    bytes[0] === 0x52 && bytes[1] === 0x49 && bytes[2] === 0x46 && bytes[3] === 0x46 &&
    bytes[8] === 0x57 && bytes[9] === 0x45 && bytes[10] === 0x42 && bytes[11] === 0x50
  ) {
    return { ok: true, mime: "image/webp", ext: "webp" };
  }
  if (bytes[0] === 0x47 && bytes[1] === 0x49 && bytes[2] === 0x46 && bytes[3] === 0x38) {
    return { ok: true, mime: "image/gif", ext: "gif" };
  }
  return { ok: false, error: "Chỉ hỗ trợ ảnh JPG, PNG, WebP hoặc GIF." };
}

async function handleDmxFeedbackApi(request, env, url, user) {
  const db = getDb(env);
  await ensureFeedbackTable(db);
  const method = request.method.toUpperCase();
  const path = url.pathname;

  // Mọi người dùng đã đăng nhập đều có thể gửi góp ý (kèm ảnh tùy chọn)
  if (method === "POST" && path === "/api/dmx/feedback") {
    const body = await request.json().catch(() => ({}));
    const noiDung = String(body?.noi_dung ?? body?.noiDung ?? "").trim().slice(0, 4000);
    const anhBase64 = String(body?.anh_base64 ?? body?.anhBase64 ?? "").trim();
    const sieuThiTen = String(body?.sieu_thi_ten ?? body?.sieuThiTen ?? "").trim().slice(0, 120);

    if (!noiDung && !anhBase64) {
      return jsonResponse({ loi: "Vui lòng nhập nội dung góp ý hoặc chọn ảnh đính kèm." }, 400);
    }

    const id = crypto.randomUUID();
    let anhR2Key = "";
    let anhStorage = "";
    let anhMime = "";
    let anhSizeBytes = 0;

    if (anhBase64) {
      if (!env.R2_IMAGES) {
        return jsonResponse({ loi: "Hệ thống chưa cấu hình lưu ảnh R2." }, 503);
      }
      const bytes = decodeBase64ToUint8Array(anhBase64);
      const check = detectSafeFeedbackImage(bytes);
      if (!check.ok) {
        return jsonResponse({ loi: check.error }, 400);
      }
      anhR2Key = `feedback/${id}.${check.ext}`;
      anhStorage = "worker_r2";
      anhMime = check.mime;
      anhSizeBytes = bytes.byteLength;
      await env.R2_IMAGES.put(anhR2Key, bytes, {
        httpMetadata: { contentType: check.mime },
      });
    }

    const isoNow = new Date().toISOString();
    const uname = normalizeDmxUsername(user?.username || "");
    await db
      .prepare(
        `INSERT INTO dmx_gop_y (id, nguon, tenant_id, username, display_name, role, sieu_thi_ten, noi_dung, anh_r2_key, anh_storage, anh_mime, anh_size_bytes, da_xem, ngay_tao)
         VALUES (?, 'app', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)`
      )
      .bind(
        id,
        uname,
        uname,
        uname.toUpperCase(),
        Number(user?.la_admin) === 1 ? "admin" : "app_user",
        sieuThiTen,
        noiDung,
        anhR2Key,
        anhStorage,
        anhMime,
        anhSizeBytes,
        isoNow
      )
      .run();

    return jsonResponse({ ok: true, id, has_image: Boolean(anhR2Key), ngay_tao: isoNow }, 201);
  }

  // CHỈ DUY NHẤT duongnt được xem danh sách, xem ảnh, đánh dấu đã xem hoặc xóa góp ý
  if (!isRootSuperAdmin(user)) {
    return jsonResponse({ loi: "Chỉ tài khoản duongnt mới có quyền xem góp ý." }, 403);
  }

  if (method === "GET" && path === "/api/dmx/feedback") {
    const { results } = await db
      .prepare(
        `SELECT id, nguon, tenant_id, username, display_name, role, sieu_thi_ten, noi_dung, anh_r2_key, anh_storage, anh_mime, anh_size_bytes, da_xem, ngay_tao
         FROM dmx_gop_y
         ORDER BY ngay_tao DESC
         LIMIT 100`
      )
      .all();
    const items = (results || []).map((r) => ({
      id: String(r.id),
      nguon: String(r.nguon || "app"),
      tenant_id: String(r.tenant_id || ""),
      username: String(r.username || ""),
      display_name: String(r.display_name || r.username || ""),
      role: String(r.role || ""),
      sieu_thi_ten: String(r.sieu_thi_ten || ""),
      noi_dung: String(r.noi_dung || ""),
      has_image: Boolean(r.anh_r2_key),
      anh_mime: String(r.anh_mime || ""),
      anh_size_bytes: Number(r.anh_size_bytes || 0),
      da_xem: Number(r.da_xem || 0) === 1,
      ngay_tao: String(r.ngay_tao || ""),
    }));
    const unreadCount = items.filter((it) => !it.da_xem).length;
    return jsonResponse({ ok: true, items, unread_count: unreadCount });
  }

  if (method === "GET" && path === "/api/dmx/feedback/image") {
    const id = String(url.searchParams.get("id") || "").trim();
    if (!id) return new Response("Missing id", { status: 400 });
    const row = await db
      .prepare("SELECT anh_r2_key, anh_storage, anh_mime FROM dmx_gop_y WHERE id = ? LIMIT 1")
      .bind(id)
      .first();
    if (!row || !row.anh_r2_key) return new Response("Not found", { status: 404 });
    if (!env.R2_IMAGES) return new Response("R2 storage is not bound", { status: 503 });
    const obj = await env.R2_IMAGES.get(String(row.anh_r2_key));
    if (!obj) return new Response("Not found", { status: 404 });
    const headers = new Headers();
    obj.writeHttpMetadata(headers);
    if (!headers.has("Content-Type")) headers.set("Content-Type", String(row.anh_mime || "image/jpeg"));
    headers.set("X-Content-Type-Options", "nosniff");
    headers.set("Content-Security-Policy", "default-src 'none'; sandbox");
    headers.set("Cache-Control", "private, max-age=3600");
    return new Response(obj.body, { status: 200, headers });
  }

  if (method === "PATCH" && path === "/api/dmx/feedback") {
    const body = await request.json().catch(() => ({}));
    if (body?.mark_all_read) {
      await db.prepare("UPDATE dmx_gop_y SET da_xem = 1 WHERE da_xem = 0").run();
      return jsonResponse({ ok: true });
    }
    const id = String(body?.id || "").trim();
    if (!id) return jsonResponse({ loi: "Thiếu mã góp ý." }, 400);
    await db.prepare("UPDATE dmx_gop_y SET da_xem = 1 WHERE id = ?").bind(id).run();
    return jsonResponse({ ok: true });
  }

  if (method === "DELETE" && path === "/api/dmx/feedback") {
    const body = await request.json().catch(() => ({}));
    const id = String(url.searchParams.get("id") || body?.id || "").trim();
    if (!id) return jsonResponse({ loi: "Thiếu mã góp ý cần xóa." }, 400);
    const row = await db
      .prepare("SELECT anh_r2_key, anh_storage FROM dmx_gop_y WHERE id = ? LIMIT 1")
      .bind(id)
      .first();
    await db.prepare("DELETE FROM dmx_gop_y WHERE id = ?").bind(id).run();
    if (row?.anh_r2_key && row?.anh_storage === "worker_r2" && env.R2_IMAGES) {
      await env.R2_IMAGES.delete(String(row.anh_r2_key)).catch(() => {});
    }
    return jsonResponse({ ok: true });
  }

  return jsonResponse({ loi: "Không tìm thấy API góp ý." }, 404);
}

const appReleaseTableReadyDbs = new WeakSet();
const MAX_APP_RELEASE_IPA_BYTES = 100 * 1024 * 1024;
const DEFAULT_APP_RELEASE_GITHUB_REPO = "thanhduongnmc24-gif/DMX-V2";
const GITHUB_RELEASE_SYNC_TTL_MS = 10 * 60 * 1000;
const GITHUB_RELEASE_REFRESH_MIN_MS = 30 * 1000;
let lastGithubReleaseSyncAt = 0;

async function ensureAppReleaseTable(db) {
  if (!db || appReleaseTableReadyDbs.has(db)) return;
  await db
    .prepare(
      `CREATE TABLE IF NOT EXISTS dmx_app_release (
        platform TEXT PRIMARY KEY,
        app_version TEXT NOT NULL DEFAULT '',
        build_number INTEGER NOT NULL DEFAULT 0,
        tag_name TEXT NOT NULL DEFAULT '',
        release_notes TEXT NOT NULL DEFAULT '',
        ipa_r2_key TEXT NOT NULL DEFAULT '',
        ipa_filename TEXT NOT NULL DEFAULT '',
        ipa_size_bytes INTEGER NOT NULL DEFAULT 0,
        release_url TEXT NOT NULL DEFAULT '',
        released_at TEXT NOT NULL DEFAULT '',
        notify_enabled INTEGER NOT NULL DEFAULT 0,
        published_build_number INTEGER NOT NULL DEFAULT 0,
        published_at TEXT NOT NULL DEFAULT ''
      )`
    )
    .run();
  for (const colSql of [
    "ALTER TABLE dmx_app_release ADD COLUMN notify_enabled INTEGER NOT NULL DEFAULT 0",
    "ALTER TABLE dmx_app_release ADD COLUMN published_build_number INTEGER NOT NULL DEFAULT 0",
    "ALTER TABLE dmx_app_release ADD COLUMN published_at TEXT NOT NULL DEFAULT ''",
  ]) {
    await db.prepare(colSql).run().catch(() => {});
  }
  appReleaseTableReadyDbs.add(db);
}

function verifyAppReleaseUploadSecret(request, env) {
  const candidates = [
    String(env.DMX_SYNC_SECRET || "").trim(),
    String(env.VPS_R2_UPLOAD_SECRET || "").trim(),
  ].filter(Boolean);
  if (!candidates.length) return false;
  const authHeader = String(request.headers.get("Authorization") || "").trim();
  const bearer = authHeader.toLowerCase().startsWith("bearer ") ? authHeader.slice(7).trim() : "";
  const supplied =
    String(request.headers.get("X-DMX-Sync-Secret") || "").trim() ||
    String(request.headers.get("X-VPS-Upload-Secret") || "").trim() ||
    bearer;
  if (!supplied) return false;
  return candidates.some((secret) => {
    if (secret.length !== supplied.length) return false;
    let diff = 0;
    for (let i = 0; i < secret.length; i++) {
      diff |= secret.charCodeAt(i) ^ supplied.charCodeAt(i);
    }
    return diff === 0;
  });
}

async function computeAppReleaseSig(secret, platform, r2Key, expSec) {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(String(secret || "")),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sigBuf = await crypto.subtle.sign("HMAC", key, enc.encode(`app-release|${platform}|${r2Key}|${expSec}`));
  return Array.from(new Uint8Array(sigBuf))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function decodeHeaderSafe(val, maxLen = 500) {
  const raw = String(val || "").trim();
  if (!raw) return "";
  try {
    return decodeURIComponent(raw).slice(0, maxLen);
  } catch {
    return raw.slice(0, maxLen);
  }
}

async function handleAppReleaseUpload(request, env, url) {
  if (!verifyAppReleaseUploadSecret(request, env)) {
    return jsonResponse({ loi: "Khóa xác thực tải lên bản phát hành không hợp lệ." }, 401);
  }
  if (!env.R2_IMAGES) {
    return jsonResponse({ loi: "Chưa gắn R2_IMAGES trên Worker." }, 503);
  }

  const platform = String(request.headers.get("X-DMX-Platform") || "ios")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_-]/g, "") || "ios";
  const appVersion = String(request.headers.get("X-DMX-App-Version") || "").trim().slice(0, 40);
  const buildNumber = Math.max(0, Number.parseInt(String(request.headers.get("X-DMX-Build-Number") || "0"), 10) || 0);
  const tagName = String(request.headers.get("X-DMX-Tag-Name") || (appVersion ? `v${appVersion}` : "")).trim().slice(0, 60);
  const releaseUrl = decodeHeaderSafe(request.headers.get("X-DMX-Release-Url"), 400);
  const releaseNotes = decodeHeaderSafe(request.headers.get("X-DMX-Release-Notes"), 1000);
  const rawFilename = decodeHeaderSafe(request.headers.get("X-DMX-Filename"), 120);
  const baseFilename = (rawFilename || `TongHopDMX-${tagName || `b${buildNumber || Date.now()}`}.ipa`)
    .replace(/[^A-Za-z0-9._-]/g, "_");
  const safeFilename = baseFilename.toLowerCase().endsWith(".ipa") ? baseFilename : `${baseFilename}.ipa`;

  if (!appVersion || buildNumber <= 0) {
    return jsonResponse({ loi: "Thiếu X-DMX-App-Version hoặc X-DMX-Build-Number hợp lệ." }, 400);
  }

  const ipaBytes = new Uint8Array(await request.arrayBuffer());
  if (ipaBytes.byteLength < 100) {
    return jsonResponse({ loi: "File IPA tải lên trống hoặc không hợp lệ." }, 400);
  }
  if (ipaBytes.byteLength > MAX_APP_RELEASE_IPA_BYTES) {
    return jsonResponse({ loi: "File IPA vượt quá giới hạn 100MB." }, 413);
  }
  // File .ipa chuẩn phải có header ZIP (PK\x03\x04)
  if (!(ipaBytes[0] === 0x50 && ipaBytes[1] === 0x4b && ipaBytes[2] === 0x03 && ipaBytes[3] === 0x04)) {
    return jsonResponse({ loi: "File tải lên không đúng định dạng IPA (ZIP)." }, 400);
  }

  const db = getDb(env);
  await ensureAppReleaseTable(db);

  const saved = await saveAppReleaseToR2AndD1({
    env,
    db,
    platform,
    appVersion,
    buildNumber,
    tagName,
    releaseNotes,
    releaseUrl,
    safeFilename,
    ipaBytes,
  });
  lastGithubReleaseSyncAt = Date.now();

  return jsonResponse({ ok: true, ...saved }, 201);
}

async function saveAppReleaseToR2AndD1({
  env,
  db,
  platform,
  appVersion,
  buildNumber,
  tagName,
  releaseNotes,
  releaseUrl,
  safeFilename,
  ipaBytes,
}) {
  const prevRow = await db
    .prepare("SELECT ipa_r2_key FROM dmx_app_release WHERE platform = ? LIMIT 1")
    .bind(platform)
    .first()
    .catch(() => null);

  const prefix = `app-releases/${platform}/`;
  const newKey = `${prefix}b${buildNumber}-${safeFilename}`;

  // 1. Tải bản mới lên R2 trước để không bao giờ bị gián đoạn khi tải
  await env.R2_IMAGES.put(newKey, ipaBytes, {
    httpMetadata: {
      contentType: "application/octet-stream",
      contentDisposition: `attachment; filename="${safeFilename}"`,
    },
    customMetadata: {
      platform,
      appVersion,
      buildNumber: String(buildNumber),
      tagName,
    },
  });

  // 2. Cập nhật metadata phiên bản mới nhất vào D1
  const isoNow = new Date().toISOString();
  await db
    .prepare(
      `INSERT INTO dmx_app_release (platform, app_version, build_number, tag_name, release_notes, ipa_r2_key, ipa_filename, ipa_size_bytes, release_url, released_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT(platform) DO UPDATE SET
         app_version = excluded.app_version,
         build_number = excluded.build_number,
         tag_name = excluded.tag_name,
         release_notes = excluded.release_notes,
         ipa_r2_key = excluded.ipa_r2_key,
         ipa_filename = excluded.ipa_filename,
         ipa_size_bytes = excluded.ipa_size_bytes,
         release_url = excluded.release_url,
         released_at = excluded.released_at`
    )
    .bind(
      platform,
      appVersion,
      buildNumber,
      tagName,
      releaseNotes,
      newKey,
      safeFilename,
      ipaBytes.byteLength,
      releaseUrl,
      isoNow
    )
    .run();

  // 3. Tự động xóa toàn bộ bản IPA cũ trên R2 (giữ lại duy nhất bản mới nhất)
  const keysToDelete = new Set();
  if (prevRow?.ipa_r2_key && String(prevRow.ipa_r2_key) !== newKey) {
    keysToDelete.add(String(prevRow.ipa_r2_key));
  }
  if (typeof env.R2_IMAGES.list === "function") {
    let cursor;
    do {
      const listed = await env.R2_IMAGES.list({ prefix, cursor }).catch(() => null);
      for (const obj of listed?.objects || []) {
        if (obj?.key && obj.key !== newKey) {
          keysToDelete.add(obj.key);
        }
      }
      cursor = listed?.truncated ? listed.cursor : undefined;
    } while (cursor);
  }
  const deletedOldKeys = [];
  for (const oldKey of keysToDelete) {
    await env.R2_IMAGES.delete(oldKey).catch(() => {});
    deletedOldKeys.push(oldKey);
  }

  return {
    platform,
    app_version: appVersion,
    build_number: buildNumber,
    tag_name: tagName,
    release_notes: releaseNotes,
    ipa_r2_key: newKey,
    ipa_filename: safeFilename,
    ipa_size_bytes: ipaBytes.byteLength,
    release_url: releaseUrl,
    deleted_old_keys: deletedOldKeys,
    released_at: isoNow,
  };
}

function parseGithubBuildNumber(rel) {
  const hay = `${rel?.name || ""}\n${rel?.body || ""}`;
  const m = hay.match(/\bbuild\s*#?\s*(\d{2,6})\b/i);
  if (m) return Number.parseInt(m[1], 10) || 0;
  const tagNums = String(rel?.tag_name || "").match(/(\d+)/g);
  if (tagNums && tagNums.length >= 3) {
    return (Number.parseInt(tagNums[0], 10) || 0) * 10000 +
      (Number.parseInt(tagNums[1], 10) || 0) * 100 +
      (Number.parseInt(tagNums[2], 10) || 0);
  }
  return 0;
}

async function syncLatestIosReleaseFromGitHub(env, db, currentRow, { forceRefresh = false } = {}) {
  const repo = String(env.APP_RELEASE_GITHUB_REPO || DEFAULT_APP_RELEASE_GITHUB_REPO).trim();
  if (!repo || !env.R2_IMAGES) return currentRow;

  const now = Date.now();
  const minInterval = forceRefresh ? GITHUB_RELEASE_REFRESH_MIN_MS : GITHUB_RELEASE_SYNC_TTL_MS;
  if (currentRow && currentRow.ipa_r2_key && now - lastGithubReleaseSyncAt < minInterval) {
    return currentRow;
  }
  lastGithubReleaseSyncAt = now;

  try {
    const headers = {
      "User-Agent": "DMX-Line-Bot-Worker/1.0",
      Accept: "application/vnd.github+json",
    };
    const ghToken = String(env.GITHUB_TOKEN || "").trim();
    if (ghToken) headers.Authorization = `Bearer ${ghToken}`;

    const relResp = await fetch(`https://api.github.com/repos/${repo}/releases/latest`, { headers });
    if (!relResp.ok) return currentRow;
    const rel = await relResp.json();
    const assets = Array.isArray(rel?.assets) ? rel.assets : [];
    const ipaAsset = assets.find((a) => String(a?.name || "").toLowerCase().endsWith(".ipa") && a?.browser_download_url);
    if (!ipaAsset) return currentRow;

    const tagName = String(rel.tag_name || "").trim().slice(0, 60);
    const appVersion = tagName.replace(/^v/i, "").trim().slice(0, 40) || "0.0.0";
    const buildNumber = parseGithubBuildNumber(rel);
    if (buildNumber <= 0) return currentRow;

    const currentBuild = Number(currentRow?.build_number || 0);
    if (currentRow?.ipa_r2_key && currentBuild >= buildNumber) {
      return currentRow;
    }

    const ipaResp = await fetch(String(ipaAsset.browser_download_url), {
      headers: { "User-Agent": "DMX-Line-Bot-Worker/1.0" },
      redirect: "follow",
    });
    if (!ipaResp.ok) return currentRow;
    const ipaBytes = new Uint8Array(await ipaResp.arrayBuffer());
    if (
      ipaBytes.byteLength < 100 ||
      ipaBytes.byteLength > MAX_APP_RELEASE_IPA_BYTES ||
      !(ipaBytes[0] === 0x50 && ipaBytes[1] === 0x4b && ipaBytes[2] === 0x03 && ipaBytes[3] === 0x04)
    ) {
      return currentRow;
    }

    const safeFilename = `TongHopDMX-${tagName || `b${buildNumber}`}.ipa`.replace(/[^A-Za-z0-9._-]/g, "_");
    const rawBody = String(rel.body || "").trim();
    const firstLine = rawBody.split(/\r?\n/).map((s) => s.trim()).find(Boolean) || String(rel.name || "").trim();
    const saved = await saveAppReleaseToR2AndD1({
      env,
      db,
      platform: "ios",
      appVersion,
      buildNumber,
      tagName,
      releaseNotes: firstLine.slice(0, 500),
      releaseUrl: String(rel.html_url || "").slice(0, 400),
      safeFilename,
      ipaBytes,
    });
    return saved;
  } catch (err) {
    console.warn("syncLatestIosReleaseFromGitHub failed:", err?.message || err);
    return currentRow;
  }
}

async function handleAppReleaseLatest(request, env, url) {
  const db = getDb(env);
  await ensureAppReleaseTable(db);
  const platform = String(url.searchParams.get("platform") || "ios")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_-]/g, "") || "ios";

  let row = await db
    .prepare(
      `SELECT platform, app_version, build_number, tag_name, release_notes, ipa_r2_key, ipa_filename, ipa_size_bytes, release_url, released_at, notify_enabled, published_build_number, published_at
       FROM dmx_app_release
       WHERE platform = ?
       LIMIT 1`
    )
    .bind(platform)
    .first();

  const isTestHost = url.hostname.endsWith(".test") || url.hostname.endsWith(".example");
  const forceRefresh = url.searchParams.get("refresh") === "1";
  if (platform === "ios" && !isTestHost && env.DISABLE_GITHUB_RELEASE_SYNC !== "1") {
    row = await syncLatestIosReleaseFromGitHub(env, db, row, { forceRefresh });
  }

  if (!row || !row.ipa_r2_key) {
    return jsonResponse({ ok: true, release: null });
  }

  const secret = String(env.JWT_SECRET || env.DMX_SYNC_SECRET || "").trim();
  const expSec = Math.floor(Date.now() / 1000) + 2 * 3600;
  const sig = secret ? await computeAppReleaseSig(secret, platform, String(row.ipa_r2_key), expSec) : "";
  const downloadUrl = sig
    ? `${url.origin}/api/dmx/app-release/download?platform=${encodeURIComponent(platform)}&key=${encodeURIComponent(String(row.ipa_r2_key))}&exp=${expSec}&sig=${sig}`
    : String(row.release_url || "");

  return jsonResponse({
    ok: true,
    release: {
      platform: String(row.platform),
      app_version: String(row.app_version || ""),
      build_number: Number(row.build_number || 0),
      tag_name: String(row.tag_name || ""),
      release_notes: String(row.release_notes || ""),
      ipa_filename: String(row.ipa_filename || "TongHopDMX.ipa"),
      ipa_size_bytes: Number(row.ipa_size_bytes || 0),
      download_url: downloadUrl,
      release_url: String(row.release_url || ""),
      released_at: String(row.released_at || ""),
      notify_enabled: Boolean(row.notify_enabled),
      published_build_number: Number(row.published_build_number || 0),
      published_at: String(row.published_at || ""),
    },
  });
}

async function handleAppReleasePublish(request, env, url, user) {
  if (!isRootSuperAdmin(user)) {
    return jsonResponse({ loi: "Chỉ tài khoản siêu cấp duongnt mới có quyền phát hành thông báo phiên bản mới." }, 403);
  }
  const db = getDb(env);
  await ensureAppReleaseTable(db);
  const body = await request.json().catch(() => ({}));
  const platform = String(body?.platform || url.searchParams.get("platform") || "ios")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_-]/g, "") || "ios";
  const notifyEnabled = body?.notify_enabled !== false;

  const existing = await db
    .prepare("SELECT platform, build_number FROM dmx_app_release WHERE platform = ? LIMIT 1")
    .bind(platform)
    .first();
  if (!existing) {
    return jsonResponse({ loi: "Chưa có bản phát hành IPA nào trên máy chủ để thông báo." }, 404);
  }

  const isoNow = new Date().toISOString();
  if (notifyEnabled) {
    await db
      .prepare(
        `UPDATE dmx_app_release
         SET notify_enabled = 1, published_build_number = build_number, published_at = ?
         WHERE platform = ?`
      )
      .bind(isoNow, platform)
      .run();
  } else {
    await db
      .prepare(
        `UPDATE dmx_app_release
         SET notify_enabled = 0, published_build_number = 0, published_at = ''
         WHERE platform = ?`
      )
      .bind(platform)
      .run();
  }

  const nextUrl = new URL(url.toString());
  nextUrl.searchParams.set("platform", platform);
  return handleAppReleaseLatest(request, env, nextUrl);
}

async function handleAppReleaseDownload(request, env, url) {
  if (!env.R2_IMAGES) {
    return new Response("R2 storage is not bound", { status: 503 });
  }
  const platform = String(url.searchParams.get("platform") || "ios")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_-]/g, "") || "ios";
  const key = String(url.searchParams.get("key") || "").trim();
  const expSec = Number.parseInt(String(url.searchParams.get("exp") || "0"), 10) || 0;
  const sig = String(url.searchParams.get("sig") || "").trim().toLowerCase();

  if (!key || !key.startsWith(`app-releases/${platform}/`) || key.includes("..") || !key.toLowerCase().endsWith(".ipa")) {
    return new Response("Invalid key", { status: 400 });
  }
  if (!expSec || expSec < Math.floor(Date.now() / 1000)) {
    return new Response("Link tải đã hết hạn, vui lòng mở lại ứng dụng để lấy link mới.", { status: 403 });
  }

  const secret = String(env.JWT_SECRET || env.DMX_SYNC_SECRET || "").trim();
  if (!secret || !sig) return new Response("Forbidden", { status: 403 });
  const expectedSig = await computeAppReleaseSig(secret, platform, key, expSec);
  if (expectedSig.length !== sig.length) return new Response("Forbidden", { status: 403 });
  let diff = 0;
  for (let i = 0; i < expectedSig.length; i++) {
    diff |= expectedSig.charCodeAt(i) ^ sig.charCodeAt(i);
  }
  if (diff !== 0) return new Response("Forbidden", { status: 403 });

  const isHead = request.method === "HEAD";
  const obj = isHead && typeof env.R2_IMAGES.head === "function"
    ? await env.R2_IMAGES.head(key)
    : await env.R2_IMAGES.get(key);
  if (!obj) return new Response("Không tìm thấy file IPA.", { status: 404 });

  const filename = key.split("/").pop().replace(/^b\d+-/, "") || "TongHopDMX.ipa";
  const headers = new Headers();
  headers.set("Content-Type", "application/octet-stream");
  headers.set("Content-Disposition", `attachment; filename="${filename}"`);
  if (typeof obj.size === "number") headers.set("Content-Length", String(obj.size));
  headers.set("X-Content-Type-Options", "nosniff");
  headers.set("Cache-Control", "no-store");
  return new Response(isHead ? null : obj.body, { status: 200, headers });
}


