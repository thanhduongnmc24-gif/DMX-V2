import { jsonResponse, requireAuth, requireStaff } from '../../_lib/auth.js';
import { getUserTenantId } from '../../_lib/tenant.js';
import { parseGoogleSheetUrl } from '../../_lib/sticker-sheet.js';

const KEY_URL = 'sticker_event_sheet_url';
const KEY_TITLE = 'sticker_event_sheet_title';
const KEY_UPDATED_BY = 'sticker_event_sheet_updated_by';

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

async function upsertSetting(env, tenantId, key, value, now) {
  await env.DB.prepare(
    `INSERT INTO app_settings (tenant_id, key, value, updated_at)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
  )
    .bind(tenantId, key, String(value ?? ''), now)
    .run();
}

/**
 * GET /api/sticker/config
 * Cho phép: Nhân viên (user), Quản trị viên (manager), Admin (admin).
 * Chặn: Khách (guest), Quản lý PG (pg_manager).
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireStaff(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureSettingsTable(env);

  const { results } = await env.DB.prepare(
    `SELECT key, value, updated_at
     FROM app_settings
     WHERE tenant_id = ? AND key IN (?, ?, ?)`
  )
    .bind(tenantId, KEY_URL, KEY_TITLE, KEY_UPDATED_BY)
    .all();

  const map = {};
  let updatedAt = 0;
  for (const r of results || []) {
    map[r.key] = r.value;
    if (r.key === KEY_URL && r.updated_at) updatedAt = Number(r.updated_at);
  }

  const canEditLink = auth.user.role === 'admin' || auth.user.role === 'manager';

  return jsonResponse({
    ok: true,
    tenant_id: tenantId,
    sheet_url: map[KEY_URL] || '',
    sheet_title: map[KEY_TITLE] || '',
    updated_by: map[KEY_UPDATED_BY] || '',
    updated_at: updatedAt,
    can_edit_link: canEditLink,
  });
}

/**
 * PUT /api/sticker/config
 * CHỈ cho phép Admin (admin) và Quản trị viên (manager) cập nhật link Google Sheet.
 */
export async function onRequestPut(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  if (auth.user.role !== 'admin' && auth.user.role !== 'manager') {
    return jsonResponse(
      { error: 'Chỉ Admin hoặc Quản trị viên mới có quyền nhập hoặc thay đổi link Google Sheet bảng giá.' },
      403
    );
  }

  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Dữ liệu không hợp lệ.' }, 400);
  }

  const rawUrl = String(body.sheet_url ?? '').trim();
  let finalUrl = '';
  if (rawUrl) {
    const parsed = parseGoogleSheetUrl(rawUrl);
    if (!parsed.valid) {
      return jsonResponse({ error: parsed.error }, 400);
    }
    finalUrl = parsed.canonicalUrl;
  }

  const sheetTitle = String(body.sheet_title ?? '').trim().slice(0, 120);
  const tenantId = getUserTenantId(auth.user);
  const updatedBy = auth.user.display_name || auth.user.username || '';
  const now = Date.now();

  await ensureSettingsTable(env);
  await upsertSetting(env, tenantId, KEY_URL, finalUrl, now);
  await upsertSetting(env, tenantId, KEY_TITLE, sheetTitle, now);
  await upsertSetting(env, tenantId, KEY_UPDATED_BY, updatedBy, now);

  return jsonResponse({
    ok: true,
    tenant_id: tenantId,
    sheet_url: finalUrl,
    sheet_title: sheetTitle,
    updated_by: updatedBy,
    updated_at: now,
    can_edit_link: true,
  });
}
