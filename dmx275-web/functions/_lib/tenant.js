export const DEFAULT_TENANT_ID = 'dung';

const tenantSchemaCache = new WeakMap();

/**
 * Chuẩn hóa mã cụm vệ tinh (tenant_id) tương ứng tên tài khoản trên App DMX-V2.
 * Mọi dữ liệu cũ trước khi tách đa cụm mặc định thuộc cụm 'dung'.
 */
export function parseOptionalTenantId(raw) {
  const s = String(raw || '')
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9._-]/g, '');
  if (!s) return '';
  const cleaned = s.replace(/^\.+|\.+$/g, '').slice(0, 48);
  if (!cleaned || !/^[a-z0-9][a-z0-9._-]{0,47}$/.test(cleaned)) return '';
  return cleaned;
}

export function normalizeTenantId(raw, fallback = DEFAULT_TENANT_ID) {
  return parseOptionalTenantId(raw) || fallback;
}

export function getSyncTenantId(request) {
  try {
    const url = new URL(request.url);
    const fromQuery = url.searchParams.get('tenant') || url.searchParams.get('w');
    if (fromQuery) return normalizeTenantId(fromQuery);
  } catch {
    // ignore malformed URL
  }
  const fromHeader = request?.headers?.get?.('X-DMX-Tenant');
  return normalizeTenantId(fromHeader);
}

export function getUserTenantId(user) {
  return normalizeTenantId(user?.tenant_id);
}

async function ensureColumn(env, table, columnDef) {
  try {
    const colName = columnDef.trim().split(/\s+/)[0];
    const { results } = await env.DB.prepare(`PRAGMA table_info(${table})`).all();
    const names = new Set((results || []).map((c) => c.name));
    if (names.size > 0 && !names.has(colName)) {
      await env.DB.prepare(`ALTER TABLE ${table} ADD COLUMN ${columnDef}`).run().catch(() => {});
    }
  } catch {
    // Bỏ qua nếu bảng chưa tồn tại hoặc mock DB trong unit test
  }
}

/**
 * Đảm bảo các bảng cơ bản có cột tenant_id (chạy 1 lần / isolate, không phá hủy dữ liệu).
 */
export async function ensureTenantColumns(env) {
  if (!env?.DB) return;
  if (tenantSchemaCache.get(env.DB)) return;

  const tables = [
    'users',
    'posts',
    'post_images',
    'pg_staff',
    'pg_week_shifts',
    'staff_schedules',
    'checkins',
    'flyer_assignments',
    'map_workspace_state',
    'coupons',
    'order_requests',
    'app_settings',
  ];

  for (const t of tables) {
    await ensureColumn(env, t, `tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}'`);
  }

  tenantSchemaCache.set(env.DB, true);
}
