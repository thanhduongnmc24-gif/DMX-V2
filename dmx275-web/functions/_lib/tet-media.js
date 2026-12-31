import { isSuperAdminUser } from './auth.js';
import { getUserTenantId } from './tenant.js';

export const DEFAULT_TET_MEDIA_SHEET_ID = '1vIgckHGji_C6EZl2VSEg1pfE75Qk9UgabW9VyIfMBkc';
export const DEFAULT_TET_MEDIA_GID = '2026123006';

export const TET_MEDIA_PROVINCES = [
  { gid: '2026123006', name: 'Quảng Ngãi' },
  { gid: '2026123001', name: 'Bình Định' },
  { gid: '2026123002', name: 'Đà Nẵng' },
  { gid: '2026123003', name: 'Gia Lai' },
  { gid: '2026123004', name: 'Kon Tum' },
  { gid: '2026123005', name: 'Quảng Nam' },
  { gid: '2026123007', name: 'Thành phố Huế' },
];

export function resolveTetMediaProvince(rawGid) {
  const clean = String(rawGid || '').trim();
  return TET_MEDIA_PROVINCES.find((p) => p.gid === clean) || TET_MEDIA_PROVINCES[0];
}

export async function ensureTetMediaSettingsTable(env) {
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

export async function getTetMediaConfig(env, tenantId) {
  await ensureTetMediaSettingsTable(env);
  const { results } = await env.DB.prepare(
    "SELECT key, value FROM app_settings WHERE tenant_id = ? AND key IN ('tet_media_enabled', 'tet_media_allowed_users', 'tet_media_sheet_id', 'tet_media_gid')"
  )
    .bind(tenantId)
    .all();

  const map = {};
  for (const r of results || []) map[r.key] = String(r.value || '');

  let allowedUsers = [];
  if (map.tet_media_allowed_users) {
    try {
      const parsed = JSON.parse(map.tet_media_allowed_users);
      if (Array.isArray(parsed)) {
        allowedUsers = parsed.map((x) => String(x || '').trim().toLowerCase()).filter(Boolean);
      }
    } catch {}
  }

  return {
    enabled: map.tet_media_enabled === '1',
    allowedUsers: Array.from(new Set(allowedUsers)),
    sheetId: map.tet_media_sheet_id || DEFAULT_TET_MEDIA_SHEET_ID,
    gid: map.tet_media_gid || DEFAULT_TET_MEDIA_GID,
  };
}

/**
 * Kiểm tra quyền truy cập & quản trị tab Truyền thông Tết (2 tầng):
 * - Tầng 1: Super Admin (duongnt) luôn có quyền và có quyền bật/tắt tính năng cho từng cụm (tenant).
 *           Admin cụm chỉ có quyền khi cụm của mình được bật (tet_media_enabled = '1').
 * - Tầng 2: Nhân viên / Manager trong cụm chỉ có quyền khi cụm được bật VÀ username nằm trong tet_media_allowed_users.
 * - Guest / PG Manager luôn bị chặn.
 */
export async function resolveTetMediaAccess(env, user) {
  if (!user) {
    return { canAccess: false, canManageStaff: false, canToggleTenant: false, tenantEnabled: false };
  }
  const role = String(user.role || '').toLowerCase();
  const acctType = String(user.account_type || '').toLowerCase();
  if (role === 'guest' || role === 'pg_manager' || acctType === 'guest' || acctType === 'pg_manager') {
    return { canAccess: false, canManageStaff: false, canToggleTenant: false, tenantEnabled: false };
  }

  const isSuper = isSuperAdminUser(user);
  const tenantId = getUserTenantId(user);
  const cfg = await getTetMediaConfig(env, tenantId);

  if (isSuper) {
    return {
      canAccess: true,
      canManageStaff: true,
      canToggleTenant: true,
      tenantEnabled: cfg.enabled,
      config: cfg,
    };
  }

  if (!cfg.enabled) {
    return {
      canAccess: false,
      canManageStaff: false,
      canToggleTenant: false,
      tenantEnabled: false,
      config: cfg,
    };
  }

  if (role === 'admin') {
    return {
      canAccess: true,
      canManageStaff: true,
      canToggleTenant: false,
      tenantEnabled: true,
      config: cfg,
    };
  }

  const uname = String(user.username || '').trim().toLowerCase();
  const allowed = Boolean(uname && cfg.allowedUsers.includes(uname));
  return {
    canAccess: allowed,
    canManageStaff: false,
    canToggleTenant: false,
    tenantEnabled: true,
    config: cfg,
  };
}

export function isValidDriveId(id) {
  return /^[a-zA-Z0-9_-]{10,80}$/.test(String(id || ''));
}

export function decodeHtmlEntities(str) {
  return String(str || '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&#x27;/gi, "'")
    .replace(/&nbsp;/g, ' ')
    .replace(/&#(\d+);/g, (_, n) => {
      const code = Number(n);
      return Number.isFinite(code) ? String.fromCharCode(code) : '';
    });
}

export function stripHtmlTags(html) {
  return decodeHtmlEntities(
    String(html || '')
      .replace(/<br\s*\/?>/gi, ' ')
      .replace(/<[^>]+>/g, '')
  )
    .replace(/[\u200B-\u200D\uFEFF]/g, '')
    .replace(/\s+/g, ' ')
    .trim();
}

export function extractDriveFolderFromCell(cellHtml) {
  const raw = String(cellHtml || '');
  let decoded = raw;
  try {
    decoded = decodeURIComponent(raw);
  } catch {}
  const m = decoded.match(/https?:\/\/drive\.google\.com\/drive\/(?:u\/\d+\/)?folders\/([a-zA-Z0-9_-]{10,80})/);
  if (!m) return { url: '', id: '' };
  return { url: `https://drive.google.com/drive/folders/${m[1]}`, id: m[1] };
}

export function parseNumericCell(rawText) {
  let cleaned = String(rawText || '')
    .replace(/[\u200B-\u200D\uFEFF]/g, '')
    .trim();
  if (!cleaned) return null;

  // Bóc số đầu chuỗi nếu người dùng gõ kèm đơn vị (vd: "4 lần", "500 tờ", "5 bài")
  const match = cleaned.match(/^-?\d+(?:[.,]\d+)*/);
  if (!match) return null;
  let token = match[0];

  // Xử lý dấu phân cách hàng nghìn (vd: 1.000, 1,500, 12.000) vs dấu thập phân (vd: 4,5)
  if (/^-?\d{1,3}(?:\.\d{3})+$/.test(token)) {
    token = token.replace(/\./g, '');
  } else if (/^-?\d{1,3}(?:,\d{3})+$/.test(token)) {
    token = token.replace(/,/g, '');
  } else {
    token = token.replace(/,/g, '.');
  }

  const num = Number(token);
  return Number.isFinite(num) ? num : null;
}

export function evalMetric(actual, target) {
  if (actual === null) return 'empty';
  if (target !== null && target === 0) return actual >= 0 ? 'pass' : 'fail';
  if (target === null || target < 0) return actual > 0 ? 'pass' : 'fail';
  return actual >= target ? 'pass' : 'fail';
}
