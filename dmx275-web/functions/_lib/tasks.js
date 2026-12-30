import { isSuperAdminUser } from './auth.js';
import { getUserTenantId } from './tenant.js';
import { ensurePushTable, sendPushToSubscription } from './webpush.js';

let tasksSchemaReady = false;

export async function ensureTasksSchema(env) {
  if (!env?.DB) return;
  if (!tasksSchemaReady) {
    await env.DB.batch([
      env.DB.prepare(
        `CREATE TABLE IF NOT EXISTS app_settings (
          tenant_id TEXT NOT NULL DEFAULT 'dung',
          key TEXT NOT NULL,
          value TEXT NOT NULL DEFAULT '',
          updated_at INTEGER NOT NULL,
          PRIMARY KEY (tenant_id, key)
        )`
      ),
      env.DB.prepare(
        `CREATE TABLE IF NOT EXISTS task_items (
          id TEXT PRIMARY KEY,
          tenant_id TEXT NOT NULL,
          title TEXT NOT NULL,
          note TEXT NOT NULL DEFAULT '',
          scope TEXT NOT NULL DEFAULT 'day',
          period_key TEXT NOT NULL,
          start_date TEXT NOT NULL DEFAULT '',
          end_date TEXT NOT NULL DEFAULT '',
          priority TEXT NOT NULL DEFAULT 'normal',
          created_by TEXT NOT NULL,
          created_by_name TEXT NOT NULL DEFAULT '',
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )`
      ),
      env.DB.prepare(
        `CREATE INDEX IF NOT EXISTS idx_task_items_tenant_scope_period
         ON task_items (tenant_id, scope, period_key, created_at DESC)`
      ),
      env.DB.prepare(
        `CREATE TABLE IF NOT EXISTS task_assignments (
          task_id TEXT NOT NULL,
          tenant_id TEXT NOT NULL,
          assignee_username TEXT NOT NULL,
          assignee_name TEXT NOT NULL DEFAULT '',
          progress INTEGER NOT NULL DEFAULT 0,
          progress_note TEXT NOT NULL DEFAULT '',
          updated_at INTEGER NOT NULL,
          PRIMARY KEY (task_id, assignee_username)
        )`
      ),
      env.DB.prepare(
        `CREATE INDEX IF NOT EXISTS idx_task_assignments_tenant_user
         ON task_assignments (tenant_id, assignee_username)`
      ),
    ]);
    try {
      await env.DB.prepare("ALTER TABLE task_items ADD COLUMN start_date TEXT NOT NULL DEFAULT ''").run();
    } catch {}
    try {
      await env.DB.prepare("ALTER TABLE task_items ADD COLUMN end_date TEXT NOT NULL DEFAULT ''").run();
    } catch {}
    tasksSchemaReady = true;
  }
}

export async function getTasksTenantConfig(env, tenantId) {
  await ensureTasksSchema(env);
  const tid = String(tenantId || 'dung').trim().toLowerCase();

  const { results } = await env.DB.prepare(
    "SELECT key, value FROM app_settings WHERE LOWER(tenant_id) = ? AND key IN ('tasks_enabled', 'tasks_allowed_users')"
  )
    .bind(tid)
    .all();

  const map = {};
  for (const r of results || []) map[r.key] = String(r.value || '');

  // Kiểm tra thêm cột cho_giao_viec trong bảng dmx_users (đồng bộ 1 D1 với App iOS & Worker)
  let workerFlagEnabled = false;
  try {
    const row = await env.DB.prepare(
      'SELECT COALESCE(cho_giao_viec, 0) AS cho_giao_viec FROM dmx_users WHERE LOWER(username) = ? AND is_active = 1 LIMIT 1'
    )
      .bind(tid)
      .first();
    if (row && Number(row.cho_giao_viec) === 1) {
      workerFlagEnabled = true;
    }
  } catch {}

  let allowedUsers = [];
  if (map.tasks_allowed_users) {
    try {
      const parsed = JSON.parse(map.tasks_allowed_users);
      if (Array.isArray(parsed)) {
        allowedUsers = parsed.map((x) => String(x || '').trim().toLowerCase()).filter(Boolean);
      }
    } catch {}
  }

  // Nếu có cấu hình rõ ràng trong app_settings ('0' hoặc '1') thì ưu tiên theo app_settings, hoặc bật nếu dmx_users.cho_giao_viec = 1
  const enabled = map.tasks_enabled === '1' || (map.tasks_enabled !== '0' && workerFlagEnabled);

  return {
    enabled,
    allowedUsers: Array.from(new Set(allowedUsers)),
  };
}

/**
 * Kiểm tra quyền truy cập & quản trị tool Giao việc:
 * - Super Admin (duongnt): luôn có toàn quyền (bật/tắt theo cụm & giao việc).
 * - Admin cụm đã được cấp quyền (cho_giao_viec = 1 hoặc tasks_enabled = 1): có quyền giao việc & chọn nhân viên trong cụm.
 * - Nhân viên / Manager trong cụm đã bật: chỉ có quyền khi nằm trong danh sách tasks_allowed_users.
 * - Guest / PG Manager: luôn bị chặn.
 */
export async function resolveTasksAccess(env, user) {
  if (!user) {
    return { canAccess: false, canManageTasks: false, canManagePermissions: false, canToggleTenant: false, tenantEnabled: false };
  }
  const role = String(user.role || '').toLowerCase();
  const acctType = String(user.account_type || '').toLowerCase();
  if (role === 'guest' || role === 'pg_manager' || acctType === 'guest' || acctType === 'pg_manager') {
    return { canAccess: false, canManageTasks: false, canManagePermissions: false, canToggleTenant: false, tenantEnabled: false };
  }

  const isSuper = isSuperAdminUser(user);
  const tenantId = getUserTenantId(user);
  const cfg = await getTasksTenantConfig(env, tenantId);

  if (isSuper) {
    return {
      canAccess: true,
      canManageTasks: true,
      canManagePermissions: true,
      canToggleTenant: true,
      tenantEnabled: cfg.enabled,
      config: cfg,
    };
  }

  if (!cfg.enabled) {
    return {
      canAccess: false,
      canManageTasks: false,
      canManagePermissions: false,
      canToggleTenant: false,
      tenantEnabled: false,
      config: cfg,
    };
  }

  if (role === 'admin') {
    return {
      canAccess: true,
      canManageTasks: true,
      canManagePermissions: true,
      canToggleTenant: false,
      tenantEnabled: true,
      config: cfg,
    };
  }

  const uname = String(user.username || '').trim().toLowerCase();
  const allowed = Boolean(uname && cfg.allowedUsers.includes(uname));
  return {
    canAccess: allowed,
    canManageTasks: allowed && role === 'manager',
    canManagePermissions: false,
    canToggleTenant: false,
    tenantEnabled: true,
    config: cfg,
  };
}

export function normalizeScope(raw) {
  const s = String(raw || '').trim().toLowerCase();
  if (s === 'range' || s === 'multi') return 'range';
  if (s === 'week') return 'week';
  return 'day';
}

export function normalizeIsoDate(raw, fallback = '') {
  const s = String(raw || '').trim();
  if (/^\d{4}-\d{2}-\d{2}$/.test(s)) return s;
  return fallback || todayIsoDateVn();
}

export function shiftIsoDate(iso, deltaDays) {
  const parts = String(iso || '').split('-').map(Number);
  if (parts.length !== 3 || parts.some(Number.isNaN)) return todayIsoDateVn();
  const d = new Date(Date.UTC(parts[0], parts[1] - 1, parts[2] + deltaDays));
  return d.toISOString().slice(0, 10);
}

export function isoWeekToDateRange(wk) {
  const m = /^(\d{4})-W(\d{2})$/.exec(String(wk || '').trim());
  if (!m) {
    const today = todayIsoDateVn();
    return { start_date: today, end_date: today };
  }
  const year = Number(m[1]);
  const week = Number(m[2]);
  const jan4 = new Date(Date.UTC(year, 0, 4));
  const day = jan4.getUTCDay() || 7;
  const mon = new Date(Date.UTC(year, 0, 4 - day + 1 + (week - 1) * 7));
  const sun = new Date(mon.getTime() + 6 * 86400000);
  return {
    start_date: mon.toISOString().slice(0, 10),
    end_date: sun.toISOString().slice(0, 10),
  };
}

export function resolveTaskDateRange(row) {
  const rawStart = String(row?.start_date || '').trim();
  const rawEnd = String(row?.end_date || '').trim();
  if (/^\d{4}-\d{2}-\d{2}$/.test(rawStart)) {
    const end = /^\d{4}-\d{2}-\d{2}$/.test(rawEnd) && rawEnd >= rawStart ? rawEnd : rawStart;
    return { start_date: rawStart, end_date: end };
  }
  const pk = String(row?.period_key || '').trim();
  if (/^\d{4}-\d{2}-\d{2}$/.test(pk)) {
    return { start_date: pk, end_date: pk };
  }
  if (/^\d{4}-W\d{2}$/.test(pk)) {
    return isoWeekToDateRange(pk);
  }
  const today = todayIsoDateVn();
  return { start_date: today, end_date: today };
}

export function normalizePeriodKey(scope, raw) {
  const s = String(raw || '').trim();
  if (scope === 'week') {
    if (/^\d{4}-W\d{2}$/.test(s)) return s;
    return currentIsoWeekKey();
  }
  if (/^\d{4}-\d{2}-\d{2}$/.test(s)) return s;
  return todayIsoDateVn();
}

export function todayIsoDateVn() {
  const now = new Date();
  const vn = new Date(now.getTime() + 7 * 3600 * 1000);
  return vn.toISOString().slice(0, 10);
}

export function currentIsoWeekKey() {
  const now = new Date();
  const vn = new Date(now.getTime() + 7 * 3600 * 1000);
  const d = new Date(Date.UTC(vn.getUTCFullYear(), vn.getUTCMonth(), vn.getUTCDate()));
  const dayNum = d.getUTCDay() || 7;
  d.setUTCDate(d.getUTCDate() + 4 - dayNum);
  const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
  const weekNo = Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
  return `${d.getUTCFullYear()}-W${String(weekNo).padStart(2, '0')}`;
}

/**
 * Gửi thông báo Web Push trực tiếp tới danh sách username trong cụm (hoặc duongnt nếu là người giao).
 * Chạy an toàn trong waitUntil(), tự dọn subscription hết hạn (404/410).
 */
export async function notifyTaskUsers(env, tenantId, targetUsernames, { title, body, url = '/#tasks', tag = 'dmx275-task' }) {
  try {
    if (!env?.DB || !env.VAPID_PUBLIC_KEY || !env.VAPID_PRIVATE_KEY) return;
    const targets = Array.from(
      new Set(
        (targetUsernames || [])
          .map((u) => String(u || '').trim().toLowerCase())
          .filter(Boolean)
      )
    );
    if (!targets.length) return;

    await ensurePushTable(env);
    const tid = String(tenantId || 'dung').trim().toLowerCase();
    const placeholders = targets.map(() => '?').join(', ');
    const { results: subs } = await env.DB.prepare(
      `SELECT DISTINCT ps.endpoint, ps.p256dh, ps.auth
       FROM push_subscriptions ps
       INNER JOIN users u ON u.id = ps.user_id
       WHERE u.is_active = 1
         AND LOWER(u.username) IN (${placeholders})
         AND (LOWER(u.tenant_id) = ? OR LOWER(u.username) = 'duongnt')`
    )
      .bind(...targets, tid)
      .all();

    if (!subs || !subs.length) return;
    const payload = {
      title: String(title || 'Thông báo Giao việc DMX275').slice(0, 120),
      body: String(body || '').slice(0, 260),
      url,
      tag,
    };

    await Promise.allSettled(
      subs.map(async (sub) => {
        const res = await sendPushToSubscription(env, sub, payload);
        if (res && (res.status === 404 || res.status === 410)) {
          await env.DB.prepare('DELETE FROM push_subscriptions WHERE endpoint = ?').bind(sub.endpoint).run().catch(() => {});
        }
      })
    );
  } catch {}
}
