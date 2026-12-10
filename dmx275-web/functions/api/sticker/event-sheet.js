import { jsonResponse, requireStaff } from '../../_lib/auth.js';
import { getUserTenantId } from '../../_lib/tenant.js';
import { fetchGoogleSheetEventData } from '../../_lib/sticker-sheet.js';

const KEY_URL = 'sticker_event_sheet_url';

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

/**
 * GET /api/sticker/event-sheet?gid=ALL|<gid>
 * Cho phép: Nhân viên (user), Quản trị viên (manager), Admin (admin).
 * Chặn: Khách (guest), Quản lý PG (pg_manager).
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireStaff(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureSettingsTable(env);

  const row = await env.DB.prepare(
    'SELECT value FROM app_settings WHERE tenant_id = ? AND key = ?'
  )
    .bind(tenantId, KEY_URL)
    .first();

  const sheetUrl = String(row?.value || '').trim();
  if (!sheetUrl) {
    return jsonResponse({
      ok: true,
      configured: false,
      tenant_id: tenantId,
      sheet_url: '',
      tabs: [],
      items: [],
    });
  }

  const url = new URL(request.url);
  const gid = (url.searchParams.get('gid') || 'ALL').trim();

  try {
    const data = await fetchGoogleSheetEventData(sheetUrl, {
      gid,
      fetchFn: context.fetchFn || fetch,
    });
    return jsonResponse({
      ok: true,
      configured: true,
      tenant_id: tenantId,
      ...data,
    });
  } catch (err) {
    return jsonResponse(
      { error: err.message || 'Không tải được dữ liệu từ Google Sheets.' },
      502
    );
  }
}
