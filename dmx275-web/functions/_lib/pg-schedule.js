import {
  buildWeekMetaFromMonday,
  getMondayDateVN,
  getVNNowDate,
} from './staff-schedule.js';
import { DEFAULT_TENANT_ID, normalizeTenantId } from './tenant.js';

export const PG_SHIFT_TIME_MAP = {
  'SÁNG': '8h-16h',
  'CHIỀU': '15h-20h',
  'GÃY ( SÁNG VS CHIỀU)': '8h-20h',
  'OFF': '',
  'ST #': 'ST khác',
};

export function normalizePGShiftValue(raw, customGio = '') {
  const s = String(raw || '').trim();
  if (!s) return { ca: '', gio: '' };
  const gioClean = String(customGio || '').trim().slice(0, 30);
  const up = s.toUpperCase();
  if (up === 'SÁNG' || up === 'SANG') return { ca: 'SÁNG', gio: gioClean || PG_SHIFT_TIME_MAP['SÁNG'] };
  if (up === 'CHIỀU' || up === 'CHIEU') return { ca: 'CHIỀU', gio: gioClean || PG_SHIFT_TIME_MAP['CHIỀU'] };
  if (up.includes('GÃY') || up.includes('GAY')) {
    return { ca: 'GÃY ( SÁNG VS CHIỀU)', gio: gioClean || PG_SHIFT_TIME_MAP['GÃY ( SÁNG VS CHIỀU)'] };
  }
  if (up === 'OFF') return { ca: 'OFF', gio: '' };
  if (up.startsWith('ST')) return { ca: 'ST #', gio: gioClean || PG_SHIFT_TIME_MAP['ST #'] };
  return { ca: s.slice(0, 40), gio: gioClean };
}

export async function ensurePGAndCheckinTables(env) {
  await env.DB.batch([
    env.DB.prepare(
      `CREATE TABLE IF NOT EXISTS pg_staff (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tenant_id TEXT NOT NULL DEFAULT 'dung',
        name TEXT NOT NULL COLLATE NOCASE,
        department TEXT NOT NULL DEFAULT '',
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        updated_at INTEGER NOT NULL,
        UNIQUE(tenant_id, name)
      )`
    ),
    env.DB.prepare(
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
      )`
    ),
    env.DB.prepare(
      `CREATE TABLE IF NOT EXISTS checkins (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tenant_id TEXT NOT NULL DEFAULT 'dung',
        user_id INTEGER,
        nhom TEXT NOT NULL DEFAULT 'PG' CHECK (nhom IN ('PG', 'NV')),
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
      )`
    ),
    env.DB.prepare(
      `CREATE TABLE IF NOT EXISTS flyer_assignments (
        tenant_id TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL DEFAULT '{}',
        updated_at INTEGER NOT NULL
      )`
    ),
  ]);
}

export function getTwoPGWeekMetas(nowVN = getVNNowDate()) {
  const curMon = getMondayDateVN(nowVN, 0);
  const nextMon = getMondayDateVN(nowVN, 1);
  const cur = buildWeekMetaFromMonday(curMon);
  const next = buildWeekMetaFromMonday(nextMon);
  return {
    current: {
      kind: 'current',
      badge: 'Tuần hiện tại',
      ...cur,
    },
    next: {
      kind: 'next',
      badge: 'Tuần tiếp theo',
      ...next,
    },
  };
}

export async function getPGTwoWeeksData(env, tenantId = DEFAULT_TENANT_ID) {
  await ensurePGAndCheckinTables(env);
  const tid = normalizeTenantId(tenantId);
  const metas = getTwoPGWeekMetas();
  const weekKeys = [metas.current.week_key, metas.next.week_key];

  const [{ results: staffRows }, { results: shiftRows }] = await Promise.all([
    env.DB.prepare(
      `SELECT id, name, department, sort_order, updated_at
       FROM pg_staff
       WHERE tenant_id = ? AND is_active = 1
       ORDER BY sort_order ASC, id ASC`
    )
      .bind(tid)
      .all(),
    env.DB.prepare(
      `SELECT week_key, staff_name, department, shifts_json, updated_by_name, updated_at
       FROM pg_week_shifts
       WHERE tenant_id = ? AND week_key IN (?, ?)`
    )
      .bind(tid, weekKeys[0], weekKeys[1])
      .all(),
  ]);

  const staff = staffRows || [];
  const shiftMap = new Map();
  for (const r of shiftRows || []) {
    const k = `${r.week_key}|${String(r.staff_name || '').trim().toLowerCase()}`;
    let parsedDays = [];
    try {
      parsedDays = JSON.parse(r.shifts_json || '[]');
    } catch {
      parsedDays = [];
    }
    shiftMap.set(k, {
      days: parsedDays,
      updated_by_name: r.updated_by_name || '',
      updated_at: r.updated_at || 0,
    });
  }

  const buildWeekBlock = (meta) => {
    const rows = staff.map((p) => {
      const rec = shiftMap.get(`${meta.week_key}|${String(p.name || '').trim().toLowerCase()}`);
      const days = [];
      for (let d = 0; d < 7; d++) {
        const raw = rec?.days?.[d];
        if (raw && typeof raw === 'object') {
          const norm = normalizePGShiftValue(raw.ca || '');
          days.push({ ca: norm.ca, gio: raw.gio || norm.gio });
        } else {
          days.push({ ca: '', gio: '' });
        }
      }
      return {
        id: p.id,
        ten: p.name,
        nganh: p.department || '',
        days,
        updated_by_name: rec?.updated_by_name || '',
        updated_at: rec?.updated_at || 0,
      };
    });

    return {
      kind: meta.kind,
      badge: meta.badge,
      weekKey: meta.week_key,
      label: meta.week_label,
      khoangNgay: meta.khoang_ngay,
      ngayHeaders: meta.day_headers,
      rows,
    };
  };

  return {
    staff: staff.map((s) => ({ id: s.id, ten: s.name, boPhan: s.department || '' })),
    weeks: [buildWeekBlock(metas.current), buildWeekBlock(metas.next)],
  };
}


const PG_LOCK_SETTING_KEY = 'pg_registration_lock';

async function ensureAppSettingsTable(env) {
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

export async function getPGRegistrationLock(env, tenantId = DEFAULT_TENANT_ID) {
  await ensureAppSettingsTable(env);
  const tid = normalizeTenantId(tenantId);
  const row = await env.DB.prepare('SELECT value, updated_at FROM app_settings WHERE tenant_id = ? AND key = ?')
    .bind(tid, PG_LOCK_SETTING_KEY)
    .first();
  if (!row || !row.value) {
    return { locked: false, locked_by: null, locked_by_name: '', locked_at: 0 };
  }
  try {
    const parsed = JSON.parse(row.value);
    return {
      locked: Boolean(parsed.locked),
      locked_by: parsed.locked_by || null,
      locked_by_name: String(parsed.locked_by_name || ''),
      locked_at: Number(parsed.locked_at || row.updated_at || 0),
    };
  } catch {
    return { locked: false, locked_by: null, locked_by_name: '', locked_at: 0 };
  }
}

export async function setPGRegistrationLock(env, locked, user, tenantId = DEFAULT_TENANT_ID) {
  await ensureAppSettingsTable(env);
  const tid = normalizeTenantId(tenantId || user?.tenant_id);
  const now = Date.now();
  const actorName = user?.display_name || user?.username || 'Quản lý PG';
  const payload = {
    locked: Boolean(locked),
    locked_by: user?.id || null,
    locked_by_name: actorName,
    locked_at: now,
  };
  await env.DB.prepare(
    `INSERT INTO app_settings (tenant_id, key, value, updated_at)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
  )
    .bind(tid, PG_LOCK_SETTING_KEY, JSON.stringify(payload), now)
    .run();
  return payload;
}
