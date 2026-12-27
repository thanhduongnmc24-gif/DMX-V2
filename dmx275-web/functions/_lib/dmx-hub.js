import {
  DEFAULT_DMX_WORKER_URL,
  SUPER_ADMIN_USERNAME,
  generateSaltHex,
  hashPassword,
  isGuestLikeRole,
  isSuperAdminUser,
  isSuperAdminUsername,
  jsonResponse,
  normalizeMaNVCode,
} from './auth.js';
import { DEFAULT_TENANT_ID, getUserTenantId, normalizeTenantId } from './tenant.js';

const hubSchemaCache = new WeakMap();

export function getTopBottomQuota(totalCount) {
  const n = Math.max(0, Math.floor(Number(totalCount) || 0));
  if (n <= 0) return { topCount: 0, bottomCount: 0 };
  if (n === 1) return { topCount: 1, bottomCount: 0 };
  const k = n <= 5 ? 1 : n <= 7 ? 2 : 3;
  return { topCount: k, bottomCount: k };
}

export function classifyRankTierHub(rank, total) {
  const n = Math.max(1, Number(total) || 1);
  const r = Math.min(n, Math.max(1, Number(rank) || 1));
  if (n === 1) return { tier: 'top', tierLabel: '🔥 TOP ĐẦU', topCutoff: 1, bottomStart: 2 };
  if (n === 2) {
    const isTop = r === 1;
    return {
      tier: isTop ? 'top' : 'bottom',
      tierLabel: isTop ? '🔥 TOP ĐẦU' : '🌱 NHÓM CUỐI',
      topCutoff: 1,
      bottomStart: 2,
    };
  }
  if (n <= 5) {
    const tier = r <= 1 ? 'top' : r >= n ? 'bottom' : 'middle';
    return {
      tier,
      tierLabel: tier === 'top' ? '🔥 TOP 1 ĐẦU BẢNG' : tier === 'bottom' ? '🌱 NHÓM CUỐI (BOTTOM)' : '⚖️ NHÓM GIỮA',
      topCutoff: 1,
      bottomStart: n,
    };
  }
  if (n <= 7) {
    const topCutoff = 2;
    const bottomStart = n - 1;
    const tier = r <= topCutoff ? 'top' : r >= bottomStart ? 'bottom' : 'middle';
    return {
      tier,
      tierLabel: tier === 'top' ? `🔥 TOP ${r} ĐẦU BẢNG` : tier === 'bottom' ? '🌱 NHÓM CUỐI (BOTTOM)' : '⚖️ NHÓM GIỮA',
      topCutoff,
      bottomStart,
    };
  }
  const topCutoff = 3;
  const bottomStart = n - 2;
  const tier = r <= topCutoff ? 'top' : r >= bottomStart ? 'bottom' : 'middle';
  return {
    tier,
    tierLabel: tier === 'top' ? `🔥 TOP ${r} ĐẦU BẢNG` : tier === 'bottom' ? '🌱 NHÓM CUỐI (BOTTOM)' : '⚖️ NHÓM GIỮA',
    topCutoff,
    bottomStart,
  };
}

export function safeJsonParse(raw, fallback = null) {
  if (raw && typeof raw === 'object') return raw;
  if (typeof raw !== 'string' || !raw.trim()) return fallback;
  try {
    return JSON.parse(raw);
  } catch {
    return fallback;
  }
}

function num(v) {
  const n = Number(v);
  return Number.isFinite(n) ? n : 0;
}

export function normalizeCompareKey(raw) {
  return String(raw || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[đĐ]/g, 'd')
    .toLowerCase()
    .replace(/[^a-z0-9]/g, '');
}

export function todayVietnamYmd() {
  try {
    const parts = new Intl.DateTimeFormat('en-CA', {
      timeZone: 'Asia/Ho_Chi_Minh',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
    }).formatToParts(new Date());
    const get = (t) => parts.find((p) => p.type === t)?.value || '';
    return `${get('year')}-${get('month')}-${get('day')}`;
  } catch {
    return new Date().toISOString().slice(0, 10);
  }
}

export function nowVietnamDisplay() {
  try {
    const parts = new Intl.DateTimeFormat('en-GB', {
      timeZone: 'Asia/Ho_Chi_Minh',
      day: '2-digit',
      month: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      hourCycle: 'h23',
    }).formatToParts(new Date());
    const get = (t) => parts.find((p) => p.type === t)?.value || '';
    return `${get('hour')}:${get('minute')} ${get('day')}/${get('month')}`;
  } catch {
    return new Date().toISOString().slice(11, 16);
  }
}

export async function ensureUnifiedHubSchema(env) {
  if (!env?.DB || hubSchemaCache.get(env.DB)) return;
  const statements = [
    `CREATE TABLE IF NOT EXISTS dmx_users (
      id TEXT PRIMARY KEY,
      username TEXT NOT NULL UNIQUE COLLATE NOCASE,
      email TEXT NOT NULL DEFAULT '',
      password_hash TEXT NOT NULL,
      salt TEXT NOT NULL,
      la_admin INTEGER NOT NULL DEFAULT 0,
      cho_dung_bot INTEGER NOT NULL DEFAULT 0,
      cho_xem_thi_dua_tinh INTEGER NOT NULL DEFAULT 0,
      cho_xem_don_hang_xa INTEGER NOT NULL DEFAULT 0,
      cho_chot_tuyen_to_roi INTEGER NOT NULL DEFAULT 0,
      cho_dung_web INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      token_version INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL,
      last_sign_in_at TEXT NOT NULL DEFAULT ''
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_ho_so (
      nguoi_dung_id TEXT PRIMARY KEY,
      ten_dang_nhap TEXT NOT NULL DEFAULT '',
      cai_dat TEXT NOT NULL DEFAULT '{}',
      sieu_thi_dang_chon TEXT,
      ngay_tao TEXT NOT NULL,
      ngay_cap_nhat TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_sieu_thi (
      id TEXT PRIMARY KEY,
      nguoi_dung_id TEXT NOT NULL,
      ma_sieu_thi TEXT NOT NULL,
      ten_sieu_thi TEXT NOT NULL,
      cai_dat TEXT NOT NULL DEFAULT '{}',
      ngay_tao TEXT NOT NULL,
      ngay_cap_nhat TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_du_lieu_ngay (
      id TEXT PRIMARY KEY,
      nguoi_dung_id TEXT NOT NULL,
      sieu_thi_id TEXT NOT NULL,
      ngay TEXT NOT NULL,
      du_lieu TEXT NOT NULL DEFAULT '{}',
      ngay_tao TEXT NOT NULL,
      ngay_cap_nhat TEXT NOT NULL,
      UNIQUE(nguoi_dung_id, sieu_thi_id, ngay)
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_du_lieu_ngay_ver (
      nguoi_dung_id TEXT NOT NULL,
      sieu_thi_id TEXT NOT NULL,
      ngay TEXT NOT NULL,
      data_version INTEGER NOT NULL DEFAULT 1,
      updated_by TEXT NOT NULL DEFAULT '',
      ngay_cap_nhat TEXT NOT NULL,
      PRIMARY KEY (nguoi_dung_id, sieu_thi_id, ngay)
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_line_ma_gan_nhom (
      ma_hash TEXT PRIMARY KEY,
      nguoi_dung_id TEXT NOT NULL,
      het_han TEXT NOT NULL,
      ngay_tao TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_line_nhom (
      line_group_id TEXT NOT NULL,
      nguoi_dung_id TEXT NOT NULL,
      ten_nhom TEXT NOT NULL DEFAULT 'Nhóm LINE',
      dang_hoat_dong INTEGER NOT NULL DEFAULT 1,
      ngay_tao TEXT NOT NULL,
      ngay_cap_nhat TEXT NOT NULL,
      PRIMARY KEY (line_group_id, nguoi_dung_id)
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_line_lich_gui (
      id TEXT PRIMARY KEY,
      line_group_id TEXT NOT NULL,
      nguoi_dung_id TEXT NOT NULL,
      sieu_thi_id TEXT NOT NULL,
      gio TEXT NOT NULL,
      cac_thu TEXT NOT NULL DEFAULT '[]',
      cac_noi_dung TEXT NOT NULL DEFAULT '[]',
      kieu_gui TEXT NOT NULL DEFAULT 'anh',
      dang_hoat_dong INTEGER NOT NULL DEFAULT 1,
      lan_gui_cuoi TEXT,
      ngay_tao TEXT NOT NULL,
      ngay_cap_nhat TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_line_cau_hinh_nhac (
      line_group_id TEXT PRIMARY KEY,
      bat_nhac_phan_hoi INTEGER NOT NULL DEFAULT 0,
      so_phut_cho INTEGER NOT NULL DEFAULT 30,
      ngay_cap_nhat TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_sync_meta (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      data_ver INTEGER NOT NULL DEFAULT 1,
      sched_ver INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL
    )`,
    `INSERT OR IGNORE INTO dmx_sync_meta (id, data_ver, sched_ver, updated_at)
     VALUES (1, 1, 1, '1970-01-01T00:00:00.000Z')`,
    `CREATE TABLE IF NOT EXISTS dmx_fb_messenger_pages (
      page_id TEXT PRIMARY KEY,
      nguoi_dung_id TEXT NOT NULL,
      ten_fanpage TEXT NOT NULL DEFAULT '',
      page_access_token_enc TEXT NOT NULL DEFAULT '',
      token_cuoi TEXT NOT NULL DEFAULT '',
      app_secret_enc TEXT NOT NULL DEFAULT '',
      co_app_secret INTEGER NOT NULL DEFAULT 0,
      verify_token TEXT NOT NULL DEFAULT '',
      bat_ai INTEGER NOT NULL DEFAULT 0,
      ten_sieu_thi TEXT NOT NULL DEFAULT '',
      dia_chi TEXT NOT NULL DEFAULT '',
      gio_mo_cua TEXT NOT NULL DEFAULT '08:00 - 22:00 hàng ngày',
      hotline TEXT NOT NULL DEFAULT '',
      kien_thuc TEXT NOT NULL DEFAULT '',
      giong_dieu TEXT NOT NULL DEFAULT 'thân thiện, lịch sự, xưng em và gọi khách là anh/chị, ngắn gọn dễ hiểu',
      phut_tam_dung_khi_nv_tra_loi INTEGER NOT NULL DEFAULT 60,
      bao_tin_line_khi_co_sdt INTEGER NOT NULL DEFAULT 1,
      tong_tin_da_tra_loi INTEGER NOT NULL DEFAULT 0,
      lan_tra_loi_cuoi TEXT NOT NULL DEFAULT '',
      ngay_tao TEXT NOT NULL,
      ngay_cap_nhat TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_login_attempts (
      key TEXT PRIMARY KEY,
      fail_count INTEGER NOT NULL DEFAULT 0,
      window_start INTEGER NOT NULL,
      locked_until INTEGER NOT NULL DEFAULT 0
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_line_lien_ket (
      line_user_id TEXT PRIMARY KEY,
      nguoi_dung_id TEXT NOT NULL,
      ngay_tao TEXT NOT NULL,
      ngay_cap_nhat TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_line_ma_lien_ket (
      ma_hash TEXT PRIMARY KEY,
      line_user_id TEXT NOT NULL,
      het_han TEXT NOT NULL,
      ngay_tao TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_line_anh_bao_cao (
      nguoi_dung_id TEXT NOT NULL,
      sieu_thi_id TEXT NOT NULL,
      loai TEXT NOT NULL,
      ngay TEXT NOT NULL,
      nha_cung_cap TEXT NOT NULL DEFAULT 'r2',
      duong_dan_luu_tru TEXT,
      url_ben_ngoai TEXT,
      ngay_cap_nhat TEXT NOT NULL,
      xoa_sau TEXT,
      PRIMARY KEY (nguoi_dung_id, sieu_thi_id, loai)
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_line_anh_da_gui (
      line_group_id TEXT NOT NULL,
      nguoi_dung_id TEXT NOT NULL,
      sieu_thi_id TEXT NOT NULL,
      loai TEXT NOT NULL,
      phien_ban_anh TEXT NOT NULL,
      ngay_gui TEXT NOT NULL,
      PRIMARY KEY (line_group_id, nguoi_dung_id, sieu_thi_id, loai)
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_fb_messenger_threads (
      page_id TEXT NOT NULL,
      sender_psid TEXT NOT NULL,
      ten_khach TEXT NOT NULL DEFAULT '',
      lich_su_json TEXT NOT NULL DEFAULT '[]',
      tam_dung_den INTEGER NOT NULL DEFAULT 0,
      mid_cuoi TEXT NOT NULL DEFAULT '',
      da_bao_sdt INTEGER NOT NULL DEFAULT 0,
      ngay_cap_nhat TEXT NOT NULL,
      PRIMARY KEY (page_id, sender_psid)
    )`,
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
    )`,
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
    )`,
    `CREATE TABLE IF NOT EXISTS app_settings (
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      key TEXT NOT NULL,
      value TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL,
      PRIMARY KEY (tenant_id, key)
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
      status TEXT NOT NULL DEFAULT 'available' CHECK (status IN ('available', 'claimed')),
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
      status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'done')),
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
    `CREATE TABLE IF NOT EXISTS dmx_product_catalog (
      id TEXT PRIMARY KEY,
      category_id TEXT NOT NULL DEFAULT '',
      name TEXT NOT NULL,
      search_norm TEXT NOT NULL,
      price INTEGER NOT NULL DEFAULT 0,
      old_price INTEGER NOT NULL DEFAULT 0,
      promo TEXT NOT NULL DEFAULT '',
      image_url TEXT NOT NULL DEFAULT '',
      url TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS dmx_catalog_sync_state (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      status TEXT NOT NULL DEFAULT 'idle',
      message TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL DEFAULT 0
    )`,
    'CREATE INDEX IF NOT EXISTS idx_dmx_users_username ON dmx_users(username)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_ho_so_username ON dmx_ho_so(ten_dang_nhap)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_sieu_thi_user ON dmx_sieu_thi(nguoi_dung_id, ngay_tao)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_sieu_thi_updated ON dmx_sieu_thi(ngay_cap_nhat DESC)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_du_lieu_ngay_lookup ON dmx_du_lieu_ngay(nguoi_dung_id, sieu_thi_id, ngay DESC)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_du_lieu_ngay_latest ON dmx_du_lieu_ngay(nguoi_dung_id, sieu_thi_id, ngay_cap_nhat DESC, ngay DESC)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_du_lieu_ngay_updated ON dmx_du_lieu_ngay(ngay_cap_nhat DESC)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_line_lien_ket_user ON dmx_line_lien_ket(nguoi_dung_id)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_line_nhom_user ON dmx_line_nhom(nguoi_dung_id, ngay_tao)',
    'CREATE INDEX IF NOT EXISTS idx_dmx_line_lich_gui_user ON dmx_line_lich_gui(nguoi_dung_id, sieu_thi_id, gio)',
    'CREATE INDEX IF NOT EXISTS idx_staff_schedules_tenant_updated ON staff_schedules(tenant_id, updated_at DESC)',
    'CREATE INDEX IF NOT EXISTS idx_pg_staff_tenant_order ON pg_staff(tenant_id, sort_order ASC, id ASC)',
    'CREATE INDEX IF NOT EXISTS idx_pg_week_shifts_tenant_week ON pg_week_shifts(tenant_id, week_key)',
    'CREATE INDEX IF NOT EXISTS idx_checkins_tenant_created ON checkins(tenant_id, created_at DESC)',
    'CREATE INDEX IF NOT EXISTS idx_checkins_tenant_nhom ON checkins(tenant_id, nhom, created_at DESC)',
    'CREATE INDEX IF NOT EXISTS idx_coupons_tenant_lookup ON coupons(tenant_id, status, category, coupon_date, model)',
    'CREATE INDEX IF NOT EXISTS idx_orders_tenant_created ON order_requests(tenant_id, created_at DESC, id DESC)',
  ];

  for (const sql of statements) {
    await env.DB.prepare(sql).run().catch(() => {});
  }
  hubSchemaCache.set(env.DB, true);
}

export async function bumpUnifiedSyncMeta(env, { data = false, sched = false } = {}) {
  const isoNow = new Date().toISOString();
  await env.DB.prepare(
    `INSERT INTO dmx_sync_meta (id, data_ver, sched_ver, updated_at)
     VALUES (1, 2, 2, ?)
     ON CONFLICT(id) DO UPDATE SET
       data_ver = dmx_sync_meta.data_ver + ?,
       sched_ver = dmx_sync_meta.sched_ver + ?,
       updated_at = excluded.updated_at`
  )
    .bind(isoNow, data ? 1 : 0, sched ? 1 : 0)
    .run()
    .catch(() => {});
}

export async function getTenantHubPolicies(env, tenantId) {
  await ensureUnifiedHubSchema(env);
  const tid = normalizeTenantId(tenantId, DEFAULT_TENANT_ID);
  const { results } = await env.DB.prepare(
    "SELECT key, value FROM app_settings WHERE tenant_id = ? AND key IN ('allow_staff_board_view', 'default_shell_mode')"
  )
    .bind(tid)
    .all()
    .catch(() => ({ results: [] }));
  const map = new Map((results || []).map((r) => [r.key, r.value]));
  return {
    allow_staff_board_view: map.get('allow_staff_board_view') === '1',
    default_shell_mode: map.get('default_shell_mode') || 'auto',
  };
}

export async function setTenantHubPolicy(env, tenantId, key, value) {
  await ensureUnifiedHubSchema(env);
  const tid = normalizeTenantId(tenantId, DEFAULT_TENANT_ID);
  await env.DB.prepare(
    `INSERT INTO app_settings (tenant_id, key, value, updated_at)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(tenant_id, key) DO UPDATE SET
       value = excluded.value,
       updated_at = excluded.updated_at`
  )
    .bind(tid, String(key), String(value), Date.now())
    .run();
}

async function runD1BatchChunked(db, stmts, chunkSize = 45) {
  for (let i = 0; i < stmts.length; i += chunkSize) {
    const chunk = stmts.slice(i, i + chunkSize);
    if (!chunk.length) continue;
    try {
      await db.batch(chunk);
    } catch {
      for (const s of chunk) {
        await s.run().catch(() => {});
      }
    }
  }
}

async function performWorkerBridgeSync(env, tenantId, isSuper, syncKey, syncFlagKey) {
  const syncSecret = String(env.DMX_SYNC_SECRET || '').trim();
  const workerBase = String(env.DMX_WORKER_URL || DEFAULT_DMX_WORKER_URL).trim().replace(/\/+$/, '');
  if (syncSecret.length < 12 || !workerBase || typeof fetch !== 'function') return false;

  const ctrl = typeof AbortController !== 'undefined' ? new AbortController() : null;
  const timer = ctrl ? setTimeout(() => ctrl.abort(), 12000) : null;
  try {
    const res = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${syncSecret}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({
        action: 'all_tenant_stores',
        tenant_id: tenantId,
        is_super_admin: Boolean(isSuper),
      }),
      ...(ctrl ? { signal: ctrl.signal } : {}),
    });
    if (!res.ok) return false;
    const data = await res.json().catch(() => null);
    if (!data?.ok || !Array.isArray(data.stores) || !data.stores.length) return false;

    const isoNow = new Date().toISOString();
    const salt = generateSaltHex();
    const dummyHash = await hashPassword(generateSaltHex(20), salt);

    const ownersList =
      Array.isArray(data.owners) && data.owners.length
        ? data.owners
        : data.owner_id
        ? [{ id: data.owner_id, username: tenantId, la_admin: isSuper ? 1 : 0, sieu_thi_dang_chon: '' }]
        : [];

    const existingUsersRes = await env.DB.prepare('SELECT id, lower(username) AS uname FROM dmx_users')
      .all()
      .catch(() => ({ results: [] }));
    const existingByUname = new Map((existingUsersRes.results || []).map((r) => [String(r.uname || ''), String(r.id || '')]));

    const cleanupStmts = [];
    const upsertStmts = [];

    for (const ow of ownersList) {
      const uname = String(ow.username || '').trim().toLowerCase();
      if (!ow.id || !uname) continue;
      const prevId = existingByUname.get(uname);
      if (prevId && prevId !== ow.id) {
        cleanupStmts.push(
          env.DB.prepare('DELETE FROM dmx_sieu_thi WHERE nguoi_dung_id = ? AND NOT EXISTS (SELECT 1 FROM dmx_du_lieu_ngay d WHERE d.nguoi_dung_id = ?)').bind(prevId, prevId),
          env.DB.prepare('DELETE FROM dmx_ho_so WHERE nguoi_dung_id = ? AND NOT EXISTS (SELECT 1 FROM dmx_du_lieu_ngay d WHERE d.nguoi_dung_id = ?)').bind(prevId, prevId),
          env.DB.prepare('DELETE FROM dmx_users WHERE id = ? AND NOT EXISTS (SELECT 1 FROM dmx_du_lieu_ngay d WHERE d.nguoi_dung_id = ?)').bind(prevId, prevId)
        );
      }
      upsertStmts.push(
        env.DB.prepare(
          `INSERT OR IGNORE INTO dmx_users (id, username, email, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version, created_at)
           VALUES (?, ?, '', ?, ?, ?, 1, 1, 1, 1, 1, 1, 1, ?)`
        ).bind(ow.id, uname, dummyHash, salt, Number(ow.la_admin || 0), isoNow)
      );
      if (ow.sieu_thi_dang_chon) {
        upsertStmts.push(
          env.DB.prepare(
            `INSERT INTO dmx_ho_so (nguoi_dung_id, ten_dang_nhap, cai_dat, sieu_thi_dang_chon, ngay_tao, ngay_cap_nhat)
             VALUES (?, ?, '{}', ?, ?, ?)
             ON CONFLICT(nguoi_dung_id) DO UPDATE SET
               sieu_thi_dang_chon = excluded.sieu_thi_dang_chon,
               ngay_cap_nhat = excluded.ngay_cap_nhat`
          ).bind(ow.id, uname, ow.sieu_thi_dang_chon, isoNow, isoNow)
        );
      }
    }

    for (const st of data.stores) {
      const ownerId = String(st.nguoi_dung_id || data.owner_id || '');
      if (!st.id || !ownerId) continue;
      upsertStmts.push(
        env.DB.prepare(
          `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
           VALUES (?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(id) DO UPDATE SET
             nguoi_dung_id = excluded.nguoi_dung_id,
             ma_sieu_thi = excluded.ma_sieu_thi,
             ten_sieu_thi = excluded.ten_sieu_thi,
             cai_dat = excluded.cai_dat,
             ngay_cap_nhat = excluded.ngay_cap_nhat
           WHERE excluded.ngay_cap_nhat > dmx_sieu_thi.ngay_cap_nhat`
        ).bind(st.id, ownerId, st.ma_sieu_thi || 'ST', st.ten_sieu_thi || 'Siêu thị', st.cai_dat || '{}', isoNow, st.ngay_cap_nhat || isoNow)
      );

      const dayRows = Array.isArray(data.by_store_days?.[st.id]) ? data.by_store_days[st.id] : [];
      for (const dr of dayRows) {
        upsertStmts.push(
          env.DB.prepare(
            `INSERT INTO dmx_du_lieu_ngay (id, nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat)
             VALUES (?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
               du_lieu = excluded.du_lieu,
               ngay_cap_nhat = excluded.ngay_cap_nhat
             WHERE excluded.ngay_cap_nhat > dmx_du_lieu_ngay.ngay_cap_nhat`
          ).bind(crypto.randomUUID(), ownerId, st.id, dr.ngay, dr.du_lieu || '{}', isoNow, dr.ngay_cap_nhat || isoNow),
          env.DB.prepare(
            `INSERT INTO dmx_du_lieu_ngay_ver (nguoi_dung_id, sieu_thi_id, ngay, data_version, updated_by, ngay_cap_nhat)
             VALUES (?, ?, ?, ?, 'bridge', ?)
             ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
               data_version = MAX(dmx_du_lieu_ngay_ver.data_version, excluded.data_version),
               ngay_cap_nhat = excluded.ngay_cap_nhat
             WHERE excluded.data_version > dmx_du_lieu_ngay_ver.data_version
                OR excluded.ngay_cap_nhat > dmx_du_lieu_ngay_ver.ngay_cap_nhat`
          ).bind(ownerId, st.id, dr.ngay, Number(dr.data_version || 1), dr.ngay_cap_nhat || isoNow)
        );
      }
    }

    const nowMs = Date.now();
    upsertStmts.push(
      env.DB.prepare(
        `INSERT INTO app_settings (tenant_id, key, value, updated_at) VALUES (?, ?, '1', ?)
         ON CONFLICT(tenant_id, key) DO UPDATE SET value = '1', updated_at = excluded.updated_at`
      ).bind(DEFAULT_TENANT_ID, syncFlagKey, nowMs),
      env.DB.prepare(
        `INSERT INTO app_settings (tenant_id, key, value, updated_at) VALUES (?, ?, ?, ?)
         ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
      ).bind(DEFAULT_TENANT_ID, syncKey, String(nowMs), nowMs)
    );

    if (cleanupStmts.length) await runD1BatchChunked(env.DB, cleanupStmts, 30);
    await runD1BatchChunked(env.DB, upsertStmts, 45);
    return true;
  } catch {
    return false;
  } finally {
    if (timer) clearTimeout(timer);
  }
}

async function tryHydrateFromWorkerBridgeIfEmpty(env, tenantId, isSuper, waitUntil = null, forceSync = false) {
  const syncSecret = String(env.DMX_SYNC_SECRET || '').trim();
  if (syncSecret.length < 12 || typeof fetch !== 'function') return false;
  if (env.DISABLE_REMOTE_HUB_BRIDGE === '1') return false;

  const syncKey = `hub_bridge_sync_at:${isSuper ? '__super__' : tenantId}`;
  const syncFlagKey = 'hub_bridge_mode';

  const [dayCount, lastSyncRow, bridgeFlagRow] = await Promise.all([
    isSuper
      ? env.DB.prepare('SELECT COUNT(*) AS cnt FROM dmx_du_lieu_ngay')
          .first()
          .then((r) => Number(r?.cnt || 0))
          .catch(() => 0)
      : env.DB.prepare(
          `SELECT COUNT(*) AS cnt
           FROM dmx_du_lieu_ngay d
           JOIN dmx_users u ON u.id = d.nguoi_dung_id
           WHERE lower(u.username) = ?`
        )
          .bind(tenantId)
          .first()
          .then((r) => Number(r?.cnt || 0))
          .catch(() => 0),
    env.DB.prepare('SELECT value FROM app_settings WHERE tenant_id = ? AND key = ? LIMIT 1')
      .bind(DEFAULT_TENANT_ID, syncKey)
      .first()
      .catch(() => null),
    env.DB.prepare('SELECT value FROM app_settings WHERE tenant_id = ? AND key = ? LIMIT 1')
      .bind(DEFAULT_TENANT_ID, syncFlagKey)
      .first()
      .catch(() => null),
  ]);

  const lastSyncMs = Number(lastSyncRow?.value || 0);
  const isBridgeDb = bridgeFlagRow?.value === '1';
  // Nếu DB đã có sẵn dữ liệu thật (đã gộp sang dmx-v2-db) và chưa từng bật chế độ cầu nối thì bỏ qua
  if (dayCount > 0 && !isBridgeDb && !forceSync) return false;
  // Nếu forceSync -> đồng bộ trực tiếp ngay lập tức
  if (forceSync) {
    return performWorkerBridgeSync(env, tenantId, isSuper, syncKey, syncFlagKey);
  }
  // Nếu đang chạy cầu nối trên portal-db và mới đồng bộ < 3 phút trước thì dùng ngay danh sách siêu thị (chi tiết siêu thị đang xem sẽ đồng bộ nhanh qua syncActiveStoreFromWorker)
  if (dayCount > 0 && isBridgeDb && Date.now() - lastSyncMs < 180_000) return false;

  // Nếu D1 đã có dữ liệu sẵn và trình chạy hỗ trợ waitUntil -> trả kết quả NGAY (<100ms) và đồng bộ toàn bộ ở nền!
  if (dayCount > 0 && typeof waitUntil === 'function') {
    waitUntil(performWorkerBridgeSync(env, tenantId, isSuper, syncKey, syncFlagKey));
    return false;
  }

  return performWorkerBridgeSync(env, tenantId, isSuper, syncKey, syncFlagKey);
}

export async function syncActiveStoreFromWorker(env, ctx, store, { force = false } = {}) {
  const syncSecret = String(env.DMX_SYNC_SECRET || '').trim();
  if (syncSecret.length < 12 || typeof fetch !== 'function' || env.DISABLE_REMOTE_HUB_BRIDGE === '1' || !store?.id) {
    return false;
  }

  const bridgeFlagRow = await env.DB.prepare('SELECT value FROM app_settings WHERE tenant_id = ? AND key = ? LIMIT 1')
    .bind(DEFAULT_TENANT_ID, 'hub_bridge_mode')
    .first()
    .catch(() => null);
  const isBridgeDb = bridgeFlagRow?.value === '1';
  if (!isBridgeDb && !force) return false;

  const storeSyncKey = `hub_store_sync_at:${store.id}`;
  if (!force) {
    const lastRow = await env.DB.prepare('SELECT value FROM app_settings WHERE tenant_id = ? AND key = ? LIMIT 1')
      .bind(DEFAULT_TENANT_ID, storeSyncKey)
      .first()
      .catch(() => null);
    const lastMs = Number(lastRow?.value || 0);
    // Cooldown cực ngắn (8 giây) để khi xóa/quét trên App là Web cập nhật gần như tức thì
    if (Date.now() - lastMs < 8_000) return false;
  }

  const workerBase = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
    .trim()
    .replace(/\/+$/, '');
  const ctrl = typeof AbortController !== 'undefined' ? new AbortController() : null;
  const timer = ctrl ? setTimeout(() => ctrl.abort(), 7000) : null;

  try {
    const res = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${syncSecret}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({
        action: 'sync_store_days',
        tenant_id: ctx?.tenantId || 'dung',
        is_super_admin: Boolean(ctx?.isSuper),
        store_id: store.id,
      }),
      ...(ctrl ? { signal: ctrl.signal } : {}),
    });
    if (!res.ok) return false;
    const data = await res.json().catch(() => null);
    if (!data?.ok) return false;

    const isoNow = new Date().toISOString();
    const stmts = [];
    const ownerId = String(data.store?.nguoi_dung_id || store.owner_user_id || '');
    if (data.store && ownerId) {
      const storeWhere = force ? '' : ' AND ? > ngay_cap_nhat';
      const storeBinds = [
        data.store.ma_sieu_thi || store.ma_sieu_thi,
        data.store.ten_sieu_thi || store.ten_sieu_thi,
        data.store.cai_dat || '{}',
        data.store.ngay_cap_nhat || isoNow,
        store.id,
        ownerId,
      ];
      if (!force) storeBinds.push(data.store.ngay_cap_nhat || isoNow);
      stmts.push(
        env.DB.prepare(
          `UPDATE dmx_sieu_thi
           SET ma_sieu_thi = ?, ten_sieu_thi = ?, cai_dat = ?, ngay_cap_nhat = ?
           WHERE id = ? AND nguoi_dung_id = ?${storeWhere}`
        ).bind(...storeBinds)
      );
      if (ctx) {
        const parsedCd = safeJsonParse(data.store.cai_dat, null);
        if (parsedCd && typeof parsedCd === 'object') {
          ctx.activeCaiDat = parsedCd;
        }
        if (data.store.ten_sieu_thi) store.ten_sieu_thi = data.store.ten_sieu_thi;
        if (data.store.ma_sieu_thi) store.ma_sieu_thi = data.store.ma_sieu_thi;
      }
    }

    const days = Array.isArray(data.days) ? data.days : [];
    const dayUpdateClause = force ? '' : ' WHERE excluded.ngay_cap_nhat > dmx_du_lieu_ngay.ngay_cap_nhat';
    for (const dr of days) {
      if (!dr?.ngay) continue;
      stmts.push(
        env.DB.prepare(
          `INSERT INTO dmx_du_lieu_ngay (id, nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat)
           VALUES (?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
             du_lieu = excluded.du_lieu,
             ngay_cap_nhat = excluded.ngay_cap_nhat${dayUpdateClause}`
        ).bind(crypto.randomUUID(), ownerId, store.id, dr.ngay, dr.du_lieu || '{}', isoNow, dr.ngay_cap_nhat || isoNow),
        env.DB.prepare(
          `INSERT INTO dmx_du_lieu_ngay_ver (nguoi_dung_id, sieu_thi_id, ngay, data_version, updated_by, ngay_cap_nhat)
           VALUES (?, ?, ?, ?, 'bridge', ?)
           ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
             data_version = MAX(dmx_du_lieu_ngay_ver.data_version, excluded.data_version),
             ngay_cap_nhat = excluded.ngay_cap_nhat
           ${force ? '' : 'WHERE excluded.data_version > dmx_du_lieu_ngay_ver.data_version OR excluded.ngay_cap_nhat > dmx_du_lieu_ngay_ver.ngay_cap_nhat'}`
        ).bind(ownerId, store.id, dr.ngay, Number(dr.data_version || 1), dr.ngay_cap_nhat || isoNow)
      );
    }

    const nowMs = Date.now();
    stmts.push(
      env.DB.prepare(
        `INSERT INTO app_settings (tenant_id, key, value, updated_at) VALUES (?, ?, ?, ?)
         ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
      ).bind(DEFAULT_TENANT_ID, storeSyncKey, String(nowMs), nowMs)
    );
    await runD1BatchChunked(env.DB, stmts, 40);
    return true;
  } catch {
    return false;
  } finally {
    if (timer) clearTimeout(timer);
  }
}

export async function ensureTenantOwnerAndStores(env, user, requestedStoreId = '', waitUntil = null, { forceSync = false } = {}) {
  await ensureUnifiedHubSchema(env);
  const isSuper = isSuperAdminUser(user);
  const tenantId = getUserTenantId(user);

  await tryHydrateFromWorkerBridgeIfEmpty(env, tenantId, isSuper, waitUntil, forceSync);

  let owner = await env.DB.prepare(
    'SELECT id, username, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_dung_web, is_active FROM dmx_users WHERE lower(username) = ? LIMIT 1'
  )
    .bind(tenantId)
    .first();

  const isoNow = new Date().toISOString();
  if (!owner) {
    const webAdmin = await env.DB.prepare(
      "SELECT password_hash, salt FROM users WHERE tenant_id = ? AND role = 'admin' AND lower(username) <> ? ORDER BY id ASC LIMIT 1"
    )
      .bind(tenantId, SUPER_ADMIN_USERNAME)
      .first()
      .catch(() => null);
    const salt = webAdmin?.salt || generateSaltHex();
    const pwHash = webAdmin?.password_hash || (await hashPassword(generateSaltHex(20), salt));
    const newOwnerId = crypto.randomUUID();
    const isSuperTenant = isSuperAdminUsername(tenantId) ? 1 : 0;
    await env.DB.prepare(
      `INSERT OR IGNORE INTO dmx_users (id, username, email, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version, created_at)
       VALUES (?, ?, '', ?, ?, ?, 1, ?, 1, 1, 1, 1, 1, ?)`
    )
      .bind(newOwnerId, tenantId, pwHash, salt, isSuperTenant, isSuperTenant, isoNow)
      .run();
    owner = await env.DB.prepare(
      'SELECT id, username, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_dung_web, is_active FROM dmx_users WHERE lower(username) = ? LIMIT 1'
    )
      .bind(tenantId)
      .first();
  }

  let { results: tenantStores } = await env.DB.prepare(
    'SELECT id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_cap_nhat FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC'
  )
    .bind(owner.id)
    .all();
  tenantStores = Array.isArray(tenantStores) ? tenantStores : [];

  if (!tenantStores.length) {
    const defaultSid = crypto.randomUUID();
    const defaultCode = tenantId.toUpperCase().slice(0, 16) || 'DMX275';
    await env.DB.prepare(
      `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
       VALUES (?, ?, ?, ?, '{}', ?, ?)`
    )
      .bind(defaultSid, owner.id, defaultCode, `ĐMX ${defaultCode}`, isoNow, isoNow)
      .run();
    tenantStores = [
      {
        id: defaultSid,
        nguoi_dung_id: owner.id,
        ma_sieu_thi: defaultCode,
        ten_sieu_thi: `ĐMX ${defaultCode}`,
        cai_dat: '{}',
        ngay_cap_nhat: isoNow,
      },
    ];
  }

  let accessibleStores = tenantStores.map((s) => ({
    id: String(s.id),
    owner_user_id: String(s.nguoi_dung_id),
    owner_username: tenantId,
    ma_sieu_thi: String(s.ma_sieu_thi || ''),
    ten_sieu_thi: String(s.ten_sieu_thi || ''),
    is_own_tenant: true,
    cai_dat_raw: s.cai_dat,
  }));

  if (isSuper) {
    const { results: allRows } = await env.DB.prepare(
      `SELECT s.id, s.nguoi_dung_id, s.ma_sieu_thi, s.ten_sieu_thi, s.cai_dat, COALESCE(u.username, ?) AS owner_username
       FROM dmx_sieu_thi s
       LEFT JOIN dmx_users u ON u.id = s.nguoi_dung_id
       ORDER BY CASE WHEN lower(COALESCE(u.username, '')) = ? THEN 0 ELSE 1 END ASC,
                lower(COALESCE(u.username, '')) ASC,
                s.ngay_tao ASC`
    )
      .bind(tenantId, tenantId)
      .all();
    if (allRows && allRows.length) {
      accessibleStores = allRows.map((r) => {
        const ownName = String(r.owner_username || tenantId).toLowerCase();
        return {
          id: String(r.id),
          owner_user_id: String(r.nguoi_dung_id),
          owner_username: ownName,
          ma_sieu_thi: String(r.ma_sieu_thi || ''),
          ten_sieu_thi: String(r.ten_sieu_thi || ''),
          is_own_tenant: ownName === tenantId,
          cai_dat_raw: r.cai_dat,
        };
      });
    }
  }

  const profile = await env.DB.prepare('SELECT sieu_thi_dang_chon FROM dmx_ho_so WHERE nguoi_dung_id = ? LIMIT 1')
    .bind(owner.id)
    .first()
    .catch(() => null);

  const reqSid = String(requestedStoreId || '').trim();
  const activeStore =
    (reqSid && accessibleStores.find((s) => s.id === reqSid)) ||
    (profile?.sieu_thi_dang_chon && accessibleStores.find((s) => s.id === String(profile.sieu_thi_dang_chon))) ||
    accessibleStores[0];

  return {
    tenantId,
    isSuper,
    owner,
    stores: accessibleStores.map(({ cai_dat_raw, ...pub }) => pub),
    activeStore,
    activeCaiDat: safeJsonParse(activeStore?.cai_dat_raw, {}) || {},
  };
}

export function sanitizeCaiDatForClient(caiDat, user) {
  const src = caiDat && typeof caiDat === 'object' ? { ...caiDat } : {};
  const isAdmin = user?.role === 'admin' || isSuperAdminUser(user);
  const hasKey1 = Boolean(String(src.geminiApiKey || '').trim());
  const hasKey2 = Boolean(String(src.geminiApiKey2 || '').trim());
  const hasKey3 = Boolean(String(src.geminiApiKey3 || '').trim());

  if (!isAdmin) {
    delete src.geminiApiKey;
    delete src.geminiApiKey2;
    delete src.geminiApiKey3;
    delete src.lenhBotNhanVienDuocDung;
    if (Array.isArray(src.danhSachNhanVien)) {
      src.danhSachNhanVien = src.danhSachNhanVien.map((nv) => ({
        maNV: nv?.maNV || '',
        hoTen: nv?.hoTen || '',
      }));
    }
  } else {
    // Chỉ hiển thị trạng thái đã cấu hình & 4 ký tự cuối để không rò rỉ khóa thô
    src.geminiKeyConfigured = { key1: hasKey1, key2: hasKey2, key3: hasKey3 };
    if (hasKey1) src.geminiApiKeyMask = `••••${String(src.geminiApiKey).trim().slice(-4)}`;
    if (hasKey2) src.geminiApiKey2Mask = `••••${String(src.geminiApiKey2).trim().slice(-4)}`;
    if (hasKey3) src.geminiApiKey3Mask = `••••${String(src.geminiApiKey3).trim().slice(-4)}`;
    delete src.geminiApiKey;
    delete src.geminiApiKey2;
    delete src.geminiApiKey3;
  }
  return src;
}

export async function syncStoreMutationToWorker(env, ctx, { sub_action, store_id, owner_user_id, ma_sieu_thi = '', ten_sieu_thi = '' }) {
  const workerBase = String(env?.DMX_WORKER_URL || env?.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
    .trim()
    .replace(/\/+$/, '');
  const syncSecret = String(env?.DMX_SYNC_SECRET || '').trim();
  if (!workerBase || syncSecret.length < 12 || env?.DISABLE_REMOTE_HUB_BRIDGE === '1' || typeof fetch !== 'function') return;
  try {
    await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${syncSecret}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        action: 'store_mutation',
        tenant_id: ctx?.tenantId || 'dung',
        is_super_admin: Boolean(ctx?.isSuper),
        sub_action,
        store_id,
        owner_user_id: owner_user_id || ctx?.owner?.id || '',
        ma_sieu_thi,
        ten_sieu_thi,
      }),
    });
  } catch {}
}

export async function loadStoreMonthDataset(env, ownerUserId, storeId, targetDate) {
  const ymd = /^\d{4}-\d{2}-\d{2}$/.test(String(targetDate || '')) ? String(targetDate) : todayVietnamYmd();
  const monthPrefix = ymd.slice(0, 7); // YYYY-MM

  const { results } = await env.DB.prepare(
    `SELECT d.ngay, d.du_lieu, COALESCE(v.data_version, 1) AS data_version, COALESCE(v.updated_by, '') AS updated_by, d.ngay_cap_nhat
     FROM dmx_du_lieu_ngay d
     LEFT JOIN dmx_du_lieu_ngay_ver v
       ON v.nguoi_dung_id = d.nguoi_dung_id AND v.sieu_thi_id = d.sieu_thi_id AND v.ngay = d.ngay
     WHERE d.nguoi_dung_id = ? AND d.sieu_thi_id = ?
     ORDER BY d.ngay DESC
     LIMIT 95`
  )
    .bind(ownerUserId, storeId)
    .all();

  const rows = results || [];
  const availableDates = rows.map((r) => String(r.ngay));
  let chosenRow = rows.find((r) => String(r.ngay) === ymd) || null;
  if (!chosenRow && !targetDate && rows.length > 0) {
    chosenRow = rows[0];
  }

  const effectiveDate = chosenRow ? String(chosenRow.ngay) : ymd;
  const effectiveMonth = effectiveDate.slice(0, 7) || monthPrefix;
  const monthDays = {};
  for (const r of rows) {
    const dStr = String(r.ngay || '');
    if (dStr.startsWith(effectiveMonth)) {
      const parsed = safeJsonParse(r.du_lieu, null);
      if (parsed && typeof parsed === 'object') {
        monthDays[dStr] = parsed;
      }
    }
  }

  const activeDuLieu = chosenRow ? { ...(safeJsonParse(chosenRow.du_lieu, {}) || {}) } : {};
  // Nếu ngày hiện tại chưa quét lại thiDuaNhanVien / doanhThuNhanVien / sucKhoeBoSungNhanVien,
  // tự kế thừa bản gần nhất trong cùng tháng (giống hệt VPS renderer.mjs) để không bị về 0.
  const sameMonthSorted = Object.entries(monthDays)
    .filter(([dStr]) => dStr <= effectiveDate)
    .sort((a, b) => b[0].localeCompare(a[0]));
  const isEmptyObj = (o) => !o || typeof o !== 'object' || Object.keys(o).length === 0;
  const isEmptyArr = (a) => !Array.isArray(a) || a.length === 0;
  if (isEmptyObj(activeDuLieu.thiDuaNhanVien)) {
    const hit = sameMonthSorted.find(([, d]) => !isEmptyObj(d?.thiDuaNhanVien));
    if (hit) activeDuLieu.thiDuaNhanVien = hit[1].thiDuaNhanVien;
  }
  if (isEmptyArr(activeDuLieu.doanhThuNhanVien)) {
    const hit = sameMonthSorted.find(([, d]) => !isEmptyArr(d?.doanhThuNhanVien));
    if (hit) activeDuLieu.doanhThuNhanVien = hit[1].doanhThuNhanVien;
  }
  if (isEmptyObj(activeDuLieu.sucKhoeBoSungNhanVien)) {
    const hit = sameMonthSorted.find(([, d]) => !isEmptyObj(d?.sucKhoeBoSungNhanVien));
    if (hit) activeDuLieu.sucKhoeBoSungNhanVien = hit[1].sucKhoeBoSungNhanVien;
  }
  return {
    ngay: effectiveDate,
    exists: Boolean(chosenRow),
    data_version: chosenRow ? Number(chosenRow.data_version || 1) : 0,
    updated_by: chosenRow ? String(chosenRow.updated_by || '') : '',
    updated_at: chosenRow ? String(chosenRow.ngay_cap_nhat || '') : '',
    du_lieu: activeDuLieu,
    month_days: monthDays,
    available_dates: availableDates,
  };
}

const ALLOWED_DAY_SECTIONS = new Set([
  'khoaNgay',
  'capNhatLuc',
  'thongTinDonVi',
  'doanhThu',
  'doanhThuRealtime',
  'danhSachThiDua',
  'danhSachThiDuaRealtime',
  'thiDuaNhanVien',
  'thiDuaNhanVienRealtime',
  'doanhThuNhanVien',
  'doanhThuNhanVienRealtime',
  'sucKhoeBoSungNhanVien',
  'thiDuaTinh',
  'tonKho',
]);

const MANAGER_ALLOWED_CAIDAT_KEYS = new Set([
  'kieuHienThi',
  'kieuSapXepThiDua',
  'danhSachCumTuLocBo',
  'nhomMonThiDua',
  'phanNhomMonThiDua',
  'batHienThiTheoNhomThiDua',
  'monThiDuaDanhDauSao',
  'monThiDuaTheoDoiLuyKe',
  'monThiDuaTheoDoiRealtime',
  'danhSachEventNhanVien',
  'idEventNhanVienDangChon',
  'danhSachDotThiDua',
  'idDotThiDuaDangChon',
  'chiaTargetNganhHang',
  'hienThiNangSuatNhanVien',
]);

const ADMIN_ONLY_CAIDAT_KEYS = new Set([
  'phanTramTargetLuyKe',
  'phanTramTargetRealtime',
  'mucTieuDoanhThuQDThang',
  'danhSachNhanVien',
  'lenhBotNhanVienDuocDung',
  'choPhepBaoSucKhoeTrongNhom',
  'geminiApiKey',
  'geminiApiKey2',
  'geminiApiKey3',
  'geminiModel',
  'dungGeminiQuetAnh',
  'quetAnhQuaVPS',
  'soCotXuatAnh',
]);

export async function patchStoreDayAndSettings(env, user, payload) {
  const isAdmin = user.role === 'admin' || isSuperAdminUser(user);
  const isManager = user.role === 'manager';
  if (!isAdmin && !isManager) {
    return { error: jsonResponse({ error: 'Bạn không có quyền chỉnh sửa số liệu kinh doanh của siêu thị.' }, 403) };
  }

  const ctx = await ensureTenantOwnerAndStores(env, user, payload?.store_id);
  const store = ctx.activeStore;
  if (!store) {
    return { error: jsonResponse({ error: 'Không tìm thấy siêu thị hợp lệ.' }, 404) };
  }

  const isoNow = new Date().toISOString();
  const stmts = [];
  let updatedCaiDat = null;

  // 1. Cập nhật Cài đặt siêu thị theo từng khóa được phép (không ghi đè mất Gemini API key đã lưu)
  if (payload?.cai_dat_patch && typeof payload.cai_dat_patch === 'object' && !Array.isArray(payload.cai_dat_patch)) {
    const rawRow = await env.DB.prepare('SELECT cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1')
      .bind(store.id, store.owner_user_id)
      .first();
    const currentCaiDat = safeJsonParse(rawRow?.cai_dat, {}) || {};
    for (const [k, val] of Object.entries(payload.cai_dat_patch)) {
      if (ADMIN_ONLY_CAIDAT_KEYS.has(k)) {
        if (!isAdmin) {
          return {
            error: jsonResponse(
              { error: `Chỉ Chủ siêu thị (Admin) mới được phép thay đổi mục cấu hình "${k}".` },
              403
            ),
          };
        }
        if ((k === 'geminiApiKey' || k === 'geminiApiKey2' || k === 'geminiApiKey3') && val === '__KEEP__') {
          continue;
        }
        if (k === 'danhSachNhanVien') {
          const rawList = Array.isArray(val) ? val : [];
          const normLine = (raw) =>
            String(raw || '')
              .split(/[,;|\n]+/)
              .map((p) => p.trim().replace(/^@+|@+$/g, '').trim())
              .filter(Boolean)
              .join(', ');
          const normMa = (raw) =>
            String(raw || '')
              .trim()
              .toUpperCase()
              .replace(/^ID\s*:\s*/i, '')
              .replace(/[^A-Z0-9._-]/g, '');

          const byMa = new Map();
          for (const item of rawList) {
            if (!item || typeof item !== 'object') continue;
            const maNV = normMa(item.maNV);
            const hoTen = String(item.hoTen || '').trim();
            if (!maNV || !hoTen) continue;
            const taiKhoanLine = normLine(item.taiKhoanLine);
            const prev = byMa.get(maNV);
            if (prev) {
              byMa.set(maNV, {
                maNV,
                hoTen: hoTen.length >= prev.hoTen.length ? hoTen : prev.hoTen,
                taiKhoanLine: taiKhoanLine || prev.taiKhoanLine,
              });
            } else {
              byMa.set(maNV, { maNV, hoTen, taiKhoanLine });
            }
          }

          // Kiểm tra chống trùng ID/Tên LINE giữa 2 nhân viên khác nhau (giống hệt App iOS)
          const usedLineOwner = new Map();
          for (const nv of byMa.values()) {
            if (!nv.taiKhoanLine) continue;
            const tokens = nv.taiKhoanLine
              .split(',')
              .map((t) => t.trim().toLowerCase())
              .filter(Boolean);
            for (const tk of tokens) {
              const owner = usedLineOwner.get(tk);
              if (owner && owner.maNV !== nv.maNV) {
                return {
                  error: jsonResponse(
                    {
                      error: `ID/Tên LINE "${tk}" đang được gắn cho ${owner.hoTen} (${owner.maNV}). Mỗi nhân viên cần 1 ID LINE riêng để Bot không nhầm số liệu.`,
                    },
                    400
                  ),
                };
              }
              usedLineOwner.set(tk, nv);
            }
          }

          const sortedRoster = [...byMa.values()].sort((a, b) => {
            const cmp = a.hoTen.localeCompare(b.hoTen, 'vi', { sensitivity: 'base' });
            if (cmp !== 0) return cmp;
            return a.maNV.localeCompare(b.maNV, undefined, { numeric: true });
          });
          currentCaiDat.danhSachNhanVien = sortedRoster.map((nv) =>
            nv.taiKhoanLine ? { maNV: nv.maNV, hoTen: nv.hoTen, taiKhoanLine: nv.taiKhoanLine } : { maNV: nv.maNV, hoTen: nv.hoTen }
          );

          // Tự dọn các mã NV đã xóa khỏi chiaTargetNganhHang (giống ManHinhQuanLyNhanVien.luu trên App iOS)
          if (currentCaiDat.chiaTargetNganhHang && typeof currentCaiDat.chiaTargetNganhHang === 'object') {
            const activeMaSet = new Set(sortedRoster.map((nv) => nv.maNV));
            const cleanedTargets = {};
            for (const [monKey, dsMa] of Object.entries(currentCaiDat.chiaTargetNganhHang)) {
              if (Array.isArray(dsMa)) {
                cleanedTargets[monKey] = dsMa.filter((m) => activeMaSet.has(normMa(m)));
              }
            }
            currentCaiDat.chiaTargetNganhHang = cleanedTargets;
          }
          continue;
        }
        if (k === 'lenhBotNhanVienDuocDung') {
          const VALID_BOT_CMDS = ['sk', 'dt', 'rt', 'myid', 'tongquan', 'thidua', 'bieudo', 'nhanvien', 'nvrealtime'];
          const wanted = new Set(
            (Array.isArray(val) ? val : []).map((x) => String(x || '').trim().toLowerCase()).filter(Boolean)
          );
          currentCaiDat.lenhBotNhanVienDuocDung = VALID_BOT_CMDS.filter((cmd) => wanted.has(cmd));
          continue;
        }
        if (k === 'choPhepBaoSucKhoeTrongNhom') {
          currentCaiDat.choPhepBaoSucKhoeTrongNhom = Boolean(val);
          continue;
        }
        currentCaiDat[k] = val;
      } else if (MANAGER_ALLOWED_CAIDAT_KEYS.has(k) || isAdmin) {
        currentCaiDat[k] = val;
      }
    }
    updatedCaiDat = currentCaiDat;
    stmts.push(
      env.DB.prepare('UPDATE dmx_sieu_thi SET cai_dat = ?, ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?').bind(
        JSON.stringify(currentCaiDat),
        isoNow,
        store.id,
        store.owner_user_id
      )
    );
  }

  // 2. Cập nhật Dữ liệu ngày theo phân vùng (Partitioned Merge) + Optimistic Locking chống ghi đè chéo App <-> Web
  let finalNgay = '';
  let finalDuLieu = null;
  let nextVersion = null;

  const ngay = String(payload?.ngay || '').trim();
  const hasSections = payload?.sections && typeof payload.sections === 'object' && !Array.isArray(payload.sections);
  const hasFullDuLieu = payload?.du_lieu && typeof payload.du_lieu === 'object' && !Array.isArray(payload.du_lieu);

  if (ngay && /^\d{4}-\d{2}-\d{2}$/.test(ngay) && (hasSections || hasFullDuLieu)) {
    finalNgay = ngay;
    const curRow = await env.DB.prepare(
      `SELECT d.du_lieu, d.ngay_cap_nhat, COALESCE(v.data_version, 1) AS data_version, COALESCE(v.updated_by, '') AS updated_by
       FROM dmx_du_lieu_ngay d
       LEFT JOIN dmx_du_lieu_ngay_ver v
         ON v.nguoi_dung_id = d.nguoi_dung_id AND v.sieu_thi_id = d.sieu_thi_id AND v.ngay = d.ngay
       WHERE d.nguoi_dung_id = ? AND d.sieu_thi_id = ? AND d.ngay = ?
       LIMIT 1`
    )
      .bind(store.owner_user_id, store.id, ngay)
      .first();

    const curVersion = curRow ? Number(curRow.data_version || 1) : 0;
    const curDuLieu = curRow ? safeJsonParse(curRow.du_lieu, {}) || {} : {};
    const expectedVer = payload.expected_version !== undefined && payload.expected_version !== null
      ? Number(payload.expected_version)
      : null;

    // Kiểm tra khóa lạc quan (Optimistic Lock) khi ghi đè toàn ngày hoặc bật strict_version
    if (
      curRow &&
      expectedVer !== null &&
      expectedVer !== curVersion &&
      !payload.force &&
      (hasFullDuLieu || payload.strict_version === true)
    ) {
      return {
        error: jsonResponse(
          {
            error: `Dữ liệu ngày ${ngay} vừa được cập nhật lên phiên bản v${curVersion} từ thiết bị khác. Vui lòng xem và gộp lại để tránh ghi đè mất số.`,
            conflict: true,
            current_version: curVersion,
            updated_by: curRow.updated_by || 'app',
            server_updated_at: curRow.ngay_cap_nhat,
            latest_du_lieu: curDuLieu,
          },
          409
        ),
      };
    }

    if (hasFullDuLieu && !hasSections) {
      finalDuLieu = { ...curDuLieu, ...payload.du_lieu };
    } else {
      finalDuLieu = { ...curDuLieu };
      for (const [secKey, secVal] of Object.entries(payload.sections)) {
        if (!ALLOWED_DAY_SECTIONS.has(secKey)) continue;
        if (
          (secKey === 'thiDuaNhanVien' || secKey === 'thiDuaNhanVienRealtime' || secKey === 'sucKhoeBoSungNhanVien') &&
          payload.merge_nested_maps === true &&
          secVal &&
          typeof secVal === 'object' &&
          !Array.isArray(secVal)
        ) {
          const prevMap = finalDuLieu[secKey] && typeof finalDuLieu[secKey] === 'object' ? { ...finalDuLieu[secKey] } : {};
          for (const [mk, mv] of Object.entries(secVal)) {
            prevMap[mk] =
              mv && typeof mv === 'object' && !Array.isArray(mv) && prevMap[mk] && typeof prevMap[mk] === 'object'
                ? { ...prevMap[mk], ...mv }
                : mv;
          }
          finalDuLieu[secKey] = prevMap;
        } else {
          finalDuLieu[secKey] = secVal;
        }
      }
    }

    finalDuLieu.khoaNgay = ngay;
    finalDuLieu.capNhatLuc = payload?.sections?.capNhatLuc || nowVietnamDisplay();
    if (!finalDuLieu.thongTinDonVi) {
      finalDuLieu.thongTinDonVi = store.ten_sieu_thi;
    }

    nextVersion = curVersion + 1;
    stmts.push(
      env.DB.prepare(
        `INSERT INTO dmx_du_lieu_ngay (id, nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat)
         VALUES (?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
           du_lieu = excluded.du_lieu,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      ).bind(crypto.randomUUID(), store.owner_user_id, store.id, ngay, JSON.stringify(finalDuLieu), isoNow, isoNow),
      env.DB.prepare(
        `INSERT INTO dmx_du_lieu_ngay_ver (nguoi_dung_id, sieu_thi_id, ngay, data_version, updated_by, ngay_cap_nhat)
         VALUES (?, ?, ?, 1, ?, ?)
         ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
           data_version = dmx_du_lieu_ngay_ver.data_version + 1,
           updated_by = excluded.updated_by,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      ).bind(store.owner_user_id, store.id, ngay, String(user.username || 'web'), isoNow)
    );
  }

  for (const st of stmts) {
    await st.run();
  }

  if (stmts.length > 0 && (Number(ctx.owner?.cho_dung_bot) === 1 || Number(ctx.owner?.la_admin) === 1 || ctx.isSuper)) {
    await bumpUnifiedSyncMeta(env, { data: true });
  }

  // Nếu đang chạy chế độ cầu nối (portal-db <-> dmx-v2-db) thì đồng bộ 2 chiều ngay sang Worker
  const syncSecret = String(env.DMX_SYNC_SECRET || '').trim();
  const bridgeFlagRow = await env.DB.prepare('SELECT value FROM app_settings WHERE tenant_id = ? AND key = ? LIMIT 1')
    .bind(DEFAULT_TENANT_ID, 'hub_bridge_mode')
    .first()
    .catch(() => null);
  const shouldMirror =
    syncSecret.length >= 12 &&
    env.DISABLE_REMOTE_HUB_BRIDGE !== '1' &&
    (bridgeFlagRow?.value === '1' || env.ENABLE_WORKER_MIRROR_WRITE === '1') &&
    typeof fetch === 'function';
  if (shouldMirror) {
    const workerBase = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
      .trim()
      .replace(/\/+$/, '');
    await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${syncSecret}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        action: 'write_day_or_settings',
        tenant_id: ctx.tenantId,
        is_super_admin: ctx.isSuper,
        store_id: store.id,
        cai_dat: updatedCaiDat || undefined,
        ngay: finalNgay || undefined,
        du_lieu: finalDuLieu || undefined,
        force: true,
      }),
    }).catch(() => {});
  }

  return {
    data: {
      ok: true,
      store_id: store.id,
      ngay: finalNgay || null,
      data_version: nextVersion,
      updated_at: isoNow,
      du_lieu: finalDuLieu,
      cai_dat: updatedCaiDat ? sanitizeCaiDatForClient(updatedCaiDat, user) : undefined,
    },
  };
}

export async function clearStoreData(env, user, payload) {
  const isAdmin = user.role === 'admin' || isSuperAdminUser(user);
  const isManager = user.role === 'manager';
  if (!isAdmin && !isManager) {
    return { error: jsonResponse({ error: 'Bạn không có quyền xóa dữ liệu kinh doanh của siêu thị.' }, 403) };
  }

  const ngay = String(payload?.ngay || '').trim();
  const scope = String(payload?.scope || '').trim().toLowerCase();
  const validScopes = new Set(['dt_rt', 'dt_lk', 'td_rt', 'td_lk', 'nv', 'all']);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(ngay) || !validScopes.has(scope)) {
    return { error: jsonResponse({ error: 'Tham số xóa dữ liệu không hợp lệ.' }, 400) };
  }

  const ctx = await ensureTenantOwnerAndStores(env, user, payload?.store_id);
  const store = ctx.activeStore;
  if (!store) {
    return { error: jsonResponse({ error: 'Không tìm thấy siêu thị hợp lệ.' }, 404) };
  }

  const isoNow = new Date().toISOString();
  const isMonthScope = scope === 'dt_lk' || scope === 'td_lk' || scope === 'nv' || scope === 'all';
  const monthPrefix = ngay.slice(0, 7);

  const rowsRes = isMonthScope
    ? await env.DB.prepare('SELECT ngay, du_lieu FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay LIKE ?')
        .bind(store.owner_user_id, store.id, `${monthPrefix}%`)
        .all()
    : await env.DB.prepare('SELECT ngay, du_lieu FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay = ?')
        .bind(store.owner_user_id, store.id, ngay)
        .all();

  const dayMap = new Map();
  for (const r of rowsRes?.results || []) {
    dayMap.set(String(r.ngay), safeJsonParse(r.du_lieu, {}) || {});
  }
  if (!dayMap.has(ngay)) {
    dayMap.set(ngay, { khoaNgay: ngay });
  }

  const clearObj = (dl, dStr) => {
    const next = { ...(dl || {}), khoaNgay: dStr };
    if (scope === 'dt_rt' || scope === 'all') next.doanhThuRealtime = {};
    if (scope === 'dt_lk' || scope === 'all') next.doanhThu = {};
    if (scope === 'td_rt' || scope === 'all') {
      next.danhSachThiDuaRealtime = [];
      next.thiDuaNhanVienRealtime = {};
    }
    if (scope === 'td_lk' || scope === 'all') {
      next.danhSachThiDua = [];
      next.thiDuaNhanVien = {};
      if (next.sucKhoeBoSungNhanVien && typeof next.sucKhoeBoSungNhanVien === 'object') {
        const skCopy = { ...next.sucKhoeBoSungNhanVien };
        for (const k of Object.keys(skCopy)) {
          if (skCopy[k] && typeof skCopy[k] === 'object') {
            const emp = { ...skCopy[k] };
            delete emp.phanTramThiDuaCaNhan;
            skCopy[k] = emp;
          }
        }
        next.sucKhoeBoSungNhanVien = skCopy;
      }
    }
    if (scope === 'nv' || scope === 'all') {
      next.doanhThuNhanVien = [];
      next.doanhThuNhanVienRealtime = [];
      next.sucKhoeBoSungNhanVien = {};
      next.thiDuaNhanVien = {};
      next.thiDuaNhanVienRealtime = {};
    }
    next.capNhatLuc = '';
    return next;
  };

  const stmts = [];
  for (const [dStr, rawDl] of dayMap.entries()) {
    const cleared = clearObj(rawDl, dStr);
    stmts.push(
      env.DB.prepare(
        `INSERT INTO dmx_du_lieu_ngay (id, nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat)
         VALUES (?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
           du_lieu = excluded.du_lieu,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      ).bind(crypto.randomUUID(), store.owner_user_id, store.id, dStr, JSON.stringify(cleared), isoNow, isoNow),
      env.DB.prepare(
        `INSERT INTO dmx_du_lieu_ngay_ver (nguoi_dung_id, sieu_thi_id, ngay, data_version, updated_by, ngay_cap_nhat)
         VALUES (?, ?, ?, 1, ?, ?)
         ON CONFLICT(nguoi_dung_id, sieu_thi_id, ngay) DO UPDATE SET
           data_version = dmx_du_lieu_ngay_ver.data_version + 1,
           updated_by = excluded.updated_by,
           ngay_cap_nhat = excluded.ngay_cap_nhat`
      ).bind(store.owner_user_id, store.id, dStr, String(user.username || 'web'), isoNow)
    );
  }

  if (scope === 'td_lk' || scope === 'all') {
    const rawRow = await env.DB.prepare('SELECT cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1')
      .bind(store.id, store.owner_user_id)
      .first();
    const curCd = safeJsonParse(rawRow?.cai_dat, {}) || {};
    if (Array.isArray(curCd.monThiDuaTheoDoiLuyKe) && curCd.monThiDuaTheoDoiLuyKe.length) {
      curCd.monThiDuaTheoDoiLuyKe = [];
      stmts.push(
        env.DB.prepare('UPDATE dmx_sieu_thi SET cai_dat = ?, ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?').bind(
          JSON.stringify(curCd),
          isoNow,
          store.id,
          store.owner_user_id
        )
      );
    }
  }

  await runD1BatchChunked(env.DB, stmts, 40);
  await bumpUnifiedSyncMeta(env, { data: true });

  // Đồng bộ 2 chiều ngay sang Worker (dmx-v2-db) để App iOS & Bot LINE VPS cũng xóa theo
  const syncSecret = String(env.DMX_SYNC_SECRET || '').trim();
  if (syncSecret.length >= 12 && env.DISABLE_REMOTE_HUB_BRIDGE !== '1' && typeof fetch === 'function') {
    const workerBase = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
      .trim()
      .replace(/\/+$/, '');
    await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${syncSecret}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        action: 'clear_data',
        tenant_id: ctx.tenantId,
        is_super_admin: ctx.isSuper,
        store_id: store.id,
        ngay,
        scope,
      }),
    }).catch(() => {});
  }

  const dataset = await loadStoreMonthDataset(env, store.owner_user_id, store.id, ngay);
  return {
    data: {
      ok: true,
      store_id: store.id,
      ngay,
      scope,
      cleared_days: dayMap.size,
      dataset,
    },
  };
}

/* ==================== TRA CỨU CÁ NHÂN ĐA SIÊU THỊ THEO MÃ NV (USER RBAC) ==================== */

const WEB_CHEER_STYLE_LENSES = [
  'Bình luận viên bóng đá cuồng nhiệt (ví bảng xếp hạng ĐMX như giải Ngoại Hạng, đua vô địch và trụ hạng phút 90)',
  'Game thủ leo rank eSports (ví doanh số như leo rank Thách Đấu, gánh team combat tổng và tránh rớt Đồng Đoàn)',
  'Kiếm hiệp võ lâm Kim Dung phiên bản Điện Máy Xanh (đại hội võ lâm quần hùng, tuyệt kỹ chốt đơn Tivi - Tủ lạnh)',
  'Táo Quân chầu trời cuối năm (Nam Tào - Bắc Đẩu cầm sổ thiên đình soi KPI doanh thu quy đổi cực duyên)',
  'Bác sĩ chuyên khoa Sức Khỏe Doanh Số ĐMX (bắt mạch KPI, đo huyết áp quy đổi, kê toa vitamin chốt bill)',
  'Đua xe công thức 1 F1 trên đường đua siêu thị (bật DRS tăng tốc ở khúc cua cuối, coi chừng đối thủ vượt mặt)',
  'Bản tin Dự báo thời tiết siêu thị ĐMX (đỉnh bảng nắng ấm rực rỡ, giữa bảng gió lốc sát vùng áp thấp Bottom)',
  'Thần Tài - Ông Địa vi hành quầy Điện Máy (nhả vía khách chốt combo Tivi - Máy giặt - Gia dụng ầm ầm)',
  'Huấn luyện viên Gym & Thể hình KPI (gánh tạ doanh số, lên cơ bắp quy đổi, đốt mỡ các môn còn yếu)',
  'Thuyền trưởng hải tặc săn kho báu Target (cưỡi sóng lớn ra khơi, tránh vùng xoáy nước Bottom)',
  'MC Rap Việt thả nhịp gieo vần nhẹ bắt tai, vừa hài hước vừa truyền lửa máu chiến cho dân sale ĐMX',
  'Đạo diễn phim hành động bom tấn (nhiệm vụ bất khả thi trên sàn bán hàng, cắt dây bom doanh số đúng giờ vàng)',
  'Đầu bếp MasterChef Điện Máy Xanh (nêm gia vị trả góp, xào nấu đơn bán kèm thơm phức cả siêu thị)',
  'Trung tâm điều khiển tên lửa NASA (phóng tàu lên quỹ đạo Top đầu hay bị lực hút hố đen Bottom kéo tụt)',
  'Thầy phong thủy vui tính xem quẻ mở hàng (phán vận khí chốt đơn, chỉ hướng đón khách sộp tại siêu thị)',
  'Nhà leo núi chinh phục đỉnh Everest ĐMX (cắm cờ đỉnh Top đầu, cẩn thận sườn dốc trơn trượt về vùng Bottom)',
  'Cuộc thi Đường Lên Đỉnh Olympia (bấm chuông Vượt chướng ngại vật, Tăng tốc ngoạn mục về đích)',
  'Phóng viên chiến trường trực tiếp tại quầy thu ngân ĐMX (tường thuật nóng không khí chốt bill từng giờ)',
];

const WEB_CHEER_FORMATS = [
  { key: 'vanxuoi', instruction: 'ĐỊNH DẠNG VĂN XUÔI TẤU HÀI: Viết 2-3 câu tự nhiên, duyên dáng, nhịp nhanh, pha trò cực mặn đúng chất dân sale ĐMX.' },
  { key: 'tho', instruction: 'ĐỊNH DẠNG THƠ CHẾ / LỤC BÁT HÀI HƯỚC: Viết đúng 4 dòng thơ ngắn (lục bát hoặc 4 câu 5-7 chữ gieo vần mượt, xuống dòng từng câu) lồng ghép tên, hạng và môn thi đua.' },
  { key: 'boique', instruction: 'ĐỊNH DẠNG GIEO QUẺ CHỐT ĐƠN HÔM NAY: Mở đầu bằng tên Quẻ vui (Quẻ Thượng Cát / Quẻ Nhấn Ga Vượt Đèo / Quẻ Lò Xo Bật Nóc), phán vận chốt đơn cực hài và chốt 1 "Môn hộ mệnh" cụ thể.' },
  { key: 'breaking', instruction: 'ĐỊNH DẠNG BREAKING NEWS / RADIO NỘI BỘ ĐMX: Giật tít nóng hổi kiểu thời sự trực tiếp tại quầy thu ngân rồi bình luận hài hước 1-2 câu sắc bén.' },
  { key: 'nhiemvu', instruction: 'ĐỊNH DẠNG NHIỆM VỤ MINI-QUEST TRONG CA: Giọng game nhập vai giao 1 nhiệm vụ cụ thể siêu thực tế (ưu tiên môn sắp cán đích hoặc khoảng cách bậc) kèm phần thưởng tinh thần hài hước.' },
  { key: 'danhhieu', instruction: 'ĐỊNH DẠNG PHONG DANH HIỆU & TRAO GIẢI VUI: Đặt 1 biệt danh hài hước gắn với môn tủ hoặc phong độ hiện tại rồi tung 1-2 câu truyền lửa cực chất.' },
];

const WEB_CHEER_VIBES = {
  cakhia: 'ƯU TIÊN GU CÀ KHỊA VUI NHỘN: Trêu chọc cực mặn, duyên dáng kiểu anh em thân thiết trong siêu thị (nhưng vẫn tích cực, tuyệt đối không ác ý).',
  amap: 'ƯU TIÊN GU ĐỘNG VIÊN ẤM ÁP: Vẫn giữ nét dí dỏm dễ thương nhưng thiên về tiếp lửa, vỗ vai nâng tinh thần đầy năng lượng.',
  boique: 'BẮT BUỘC DÙNG ĐỊNH DẠNG GIEO QUẺ HÔM NAY: Phán quẻ chốt đơn cực hài + chỉ đích danh 1 Môn hộ mệnh từ dữ liệu thi đua.',
  tho: 'BẮT BUỘC DÙNG ĐỊNH DẠNG THƠ CHẾ 4 CÂU / LỤC BÁT: Gieo vần mượt, xuống dòng từng câu, cực hài hước.',
  nhiemvu: 'BẮT BUỘC DÙNG ĐỊNH DẠNG NHIỆM VỤ MINI-QUEST TRONG CA: Giao mục tiêu siêu rõ từ môn sắp cán đích hoặc khoảng cách bậc.',
};

const webCheerMemHistory = new Map();
let webCheerTableReady = false;

function getVietnamTimeContextWeb(now = new Date()) {
  const vn = new Date(now.getTime() + 7 * 3600 * 1000);
  const hour = vn.getUTCHours();
  const day = vn.getUTCDate();
  const dow = vn.getUTCDay();
  const slot =
    hour >= 5 && hour < 11
      ? 'Ca sáng mở hàng (nhả vía khai trương, săn bill đầu ngày)'
      : hour >= 11 && hour < 17
        ? 'Ca trưa - chiều cao điểm (giữ nhiệt, đón sóng khách chiều)'
        : hour >= 17 && hour < 23
          ? 'Ca tối phút bù giờ (khung giờ vàng nước rút chốt sổ)'
          : 'Khung giờ đêm khuya (cú đêm soi KPI chuẩn bị ca mai)';
  const weekend = dow === 0 || dow === 6 ? 'CUỐI TUẦN (khách đông, thời điểm vàng săn đơn lớn)' : '';
  const monthPhase =
    day <= 5
      ? 'Đầu tháng (chạy đà mở bát)'
      : day >= 24
        ? 'Tuần nước rút CUỐI THÁNG (chung kết tháng, từng đơn đều quý như vàng)'
        : 'Giữa tháng (tăng tốc giữ nhịp & vá môn thi đua)';
  return [slot, weekend, monthPhase].filter(Boolean).join(' • ');
}

function pickFreshIdxWeb(total, used = []) {
  const usedSet = new Set(used);
  const avail = [];
  for (let i = 0; i < total; i++) if (!usedSet.has(i)) avail.push(i);
  if (avail.length) return avail[Math.floor(Math.random() * avail.length)];
  const lastUsed = used.length ? used[used.length - 1] : -1;
  const fresh = [];
  for (let i = 0; i < total; i++) if (i !== lastUsed || total <= 1) fresh.push(i);
  return fresh[Math.floor(Math.random() * fresh.length)];
}

function pushCycleWeb(arr, idx, cycleSize) {
  const list = Array.isArray(arr) ? arr : [];
  if (list.length >= cycleSize || list.includes(idx)) return [idx];
  return [...list, idx];
}

async function loadStaffCheerHistoryWeb(env, maKey) {
  const fallbackMem = () => {
    let h = webCheerMemHistory.get(maKey);
    if (!h) {
      h = { styles: [], formats: [], fb: [], texts: [], snapshots: {} };
      webCheerMemHistory.set(maKey, h);
    }
    return h;
  };
  if (!env?.DB || !maKey) return fallbackMem();
  try {
    if (!webCheerTableReady) {
      await env.DB.prepare(
        'CREATE TABLE IF NOT EXISTS dmx_ai_cheer_history (ma_nv TEXT PRIMARY KEY, state_json TEXT NOT NULL, updated_at TEXT NOT NULL)'
      ).run();
      webCheerTableReady = true;
    }
    const row = await env.DB.prepare('SELECT state_json FROM dmx_ai_cheer_history WHERE ma_nv = ?').bind(maKey).first();
    if (row?.state_json) {
      const parsed = JSON.parse(row.state_json);
      const h = {
        styles: Array.isArray(parsed?.styles) ? parsed.styles.slice(-18) : [],
        formats: Array.isArray(parsed?.formats) ? parsed.formats.slice(-6) : [],
        fb: Array.isArray(parsed?.fb) ? parsed.fb.slice(-8) : [],
        texts: Array.isArray(parsed?.texts) ? parsed.texts.slice(-6) : [],
        snapshots: parsed?.snapshots && typeof parsed.snapshots === 'object' ? parsed.snapshots : {},
        prepared: parsed?.prepared && typeof parsed.prepared === 'object' ? parsed.prepared : {},
      };
      webCheerMemHistory.set(maKey, h);
      return h;
    }
  } catch {}
  return fallbackMem();
}

async function saveStaffCheerHistoryWeb(env, maKey, hist) {
  webCheerMemHistory.set(maKey, hist);
  if (!env?.DB || !maKey) return;
  try {
    if (!webCheerTableReady) {
      await env.DB.prepare(
        'CREATE TABLE IF NOT EXISTS dmx_ai_cheer_history (ma_nv TEXT PRIMARY KEY, state_json TEXT NOT NULL, updated_at TEXT NOT NULL)'
      ).run();
      webCheerTableReady = true;
    }
    const payload = JSON.stringify({
      styles: (hist.styles || []).slice(-18),
      formats: (hist.formats || []).slice(-6),
      fb: (hist.fb || []).slice(-8),
      texts: (hist.texts || []).slice(-6),
      snapshots: hist.snapshots || {},
      prepared: hist.prepared && typeof hist.prepared === 'object' ? hist.prepared : {},
    });
    await env.DB.prepare(
      'INSERT INTO dmx_ai_cheer_history (ma_nv, state_json, updated_at) VALUES (?, ?, ?) ON CONFLICT(ma_nv) DO UPDATE SET state_json = excluded.state_json, updated_at = excluded.updated_at'
    )
      .bind(maKey, payload, new Date().toISOString())
      .run();
  } catch {}
}

function webShortName(hoTen) {
  const parts = String(hoTen || '').trim().split(/\s+/).filter(Boolean);
  return parts.length ? parts[parts.length - 1] : 'bạn';
}

function webSubjectHint(st) {
  const gan = st?.suc_khoe?.mon_gan_dat?.[0];
  if (gan) return ` (môn dễ ăn nhất là ${gan.tenMon} đang ${Math.round(gan.phanTramHT)}%, nhích nhẹ là cán đích 100%!)`;
  const yeu = st?.suc_khoe?.mon_yeu_nhat?.[0];
  if (yeu) return ` (nhớ ghé đánh thức môn ${yeu.tenMon} đang ngủ quên nha!)`;
  return '';
}

function buildFallbackWebCheer(cards, hist, vibe = '') {
  const st = cards[0];
  if (!st) return '';
  const ten = webShortName(st.ho_ten);
  const rank = st.luy_ke.rank;
  const total = st.total_staff;
  const store = st.ten_sieu_thi;
  const topCut = st.luy_ke.top_cutoff;
  const botStart = st.luy_ke.bottom_start;
  const toTop = Math.max(1, rank - topCut);
  const aboveBot = Math.max(1, botStart - rank);
  const escSteps = Math.max(1, rank - (botStart - 1));
  const hint = webSubjectHint(st);
  const dRank = Number(st.delta?.rank_delta || 0);
  const deltaPrefix = dRank >= 2 ? `🚀 Bứt tốc kinh hoàng: ${ten} vừa nhảy vọt +${dRank} bậc! ` : '';

  if (vibe === 'tho') {
    if (st.luy_ke.tier === 'top') {
      return `📜 Thơ tặng ${ten} (Hạng ${rank}/${total} tại ${store}):\nĐứng trên đỉnh bảng gió vi vu,\nChốt đơn tới tấp khách mê tít mù.\nGiữ vững ngai vàng đừng lơ là,\nCuối tháng đếm thưởng cười ha ha! 👑🔥`;
    }
    if (st.luy_ke.tier === 'middle') {
      return `📜 Thơ cảnh báo vui gửi ${ten} (Hạng ${rank}/${total} tại ${store}):\nGiữa bảng lơ lửng tưởng là êm,\nSau lưng Bottom sát gót thêm ${aboveBot} bậc!\nNhích nhẹ ${toTop} bậc leo lên đỉnh,\nChốt bill rực rỡ hết phần thiên hạ! ⚡😆`;
    }
    return `📜 Thơ tiếp sức cho ${ten} (Hạng ${rank}/${total} tại ${store}):\nNén đà một chút chẳng hề chi,\nLò xo bật mạnh sợ điều gì!\nVượt ${escSteps} bậc thôi là thoát hiểm,\nMở bát đơn to sáng rực kỳ! 💪😄`;
  }

  if (vibe === 'boique') {
    if (st.luy_ke.tier === 'top') {
      return `🔮 Quẻ Thượng Cát gọi tên ${ten} (Hạng ${rank}/${total} tại ${store}): Vận chốt đơn đang đỏ rực như son!${hint} Cứ giữ vững tay lái đừng để đội sau vượt mặt nhé! ✨🏆`;
    }
    if (st.luy_ke.tier === 'middle') {
      return `🔮 Quẻ Nhấn Ga Vượt Đèo cho ${ten} (Hạng ${rank}/${total} tại ${store}): Trên cách Top ${topCut} chỉ ${toTop} bậc, dưới sát Bottom (hạng ${botStart}) đúng ${aboveBot} bậc!${hint} Chốt ngay 1-2 đơn đẹp để bay lên ghế VIP! 🏎️🔥`;
    }
    return `🔮 Quẻ Lò Xo Bật Nóc cho ${ten} (Hạng ${rank}/${total} tại ${store}): Đáy bảng hôm nay là bệ phóng ngày mai! Vượt ${escSteps} bậc là rời vùng đèn đỏ${hint}, Thần Tài đang dẫn khách tới quầy rồi đó! ✨🍀`;
  }

  let bank;
  if (st.luy_ke.tier === 'top') {
    bank = [
      `${deltaPrefix}🏆 Đỉnh nóc kịch trần luôn ${ten} ơi! Đang chễm chệ Hạng ${rank}/${total} tại ${store} — khách vừa qua cửa từ là đơn tự chốt, giữ chặt ngai vàng kẻo anh em phía sau phục kích nha!${hint} 👑😂`,
      `🔮 Quẻ Thượng Cát gọi tên ${ten} (Hạng ${rank}/${total} tại ${store}): Vận chốt đơn đỏ rực như son!${hint} Cứ đà này cuối tháng lại phải sắm thêm ví đựng thưởng rồi! ✨💰`,
      `📜 Thơ tặng ${ten} (Hạng ${rank}/${total} tại ${store}):\nĐứng trên đỉnh bảng gió vi vu,\nChốt đơn tới tấp khách mê tít mù.\nGiữ vững ngai vàng đừng lơ là,\nCuối tháng đếm thưởng cười ha ha! 👑🔥`,
      `${deltaPrefix}🔥 Khét lẹt bảng vàng ${store}! Hạng ${rank}/${total} gọi tên chiến thần ${ten} — năng lượng chốt bill ở tầm vũ trụ, tiếp tục nới rộng khoảng cách với nhóm sau nha! 🚀🥳`,
      `🎯 Nhiệm vụ VIP của ${ten} (Hạng ${rank}/${total} tại ${store}): Bảo vệ ngai vàng Top đầu và hốt trọn các môn thi đua${hint} để lên hàng huyền thoại siêu thị! 🌟🏆`,
      `Bác sĩ ĐMX khám hồ sơ của ${ten} (Hạng ${rank}/${total} tại ${store}) xong phán: "Quá khỏe, đề nghị chia bớt vía mở hàng cho đồng đội!". Giữ vững phong độ nha idol! 🩺✨`,
    ];
  } else if (st.luy_ke.tier === 'middle') {
    bank = [
      `${deltaPrefix}⚡ Báo động vui cho ${ten} tại ${store} (Hạng ${rank}/${total}): chỉ cần rướn thêm ${toTop} bậc là chen chân vào Top ${topCut}, nhưng lơ là một nhịp là nhóm Bottom (từ hạng ${botStart}, cách đúng ${aboveBot} bậc) kéo tụt ngay đó nha!${hint} 🏎️😂`,
      `🔮 Quẻ Nhấn Ga Vượt Đèo cho ${ten} (Hạng ${rank}/${total} tại ${store}): Ngước lên Top ${topCut} chỉ cách ${toTop} bậc, mà ngoái xuống vạch đỏ Bottom (hạng ${botStart}) chỉ còn ${aboveBot} bậc!${hint} Chốt ngay 1-2 đơn đẹp lên đỉnh nào! 🔥😆`,
      `📜 Thơ cảnh báo vui gửi ${ten} (Hạng ${rank}/${total} tại ${store}):\nGiữa bảng lơ lửng tưởng là êm,\nSau lưng Bottom sát gót thêm ${aboveBot} bậc!\nNhích nhẹ ${toTop} bậc leo lên đỉnh,\nChốt bill rực rỡ hết phần thiên hạ! ⚡😄`,
      `🎯 Mini-Quest ca này của ${ten} (Hạng ${rank}/${total} tại ${store}): Vượt ${toTop} bậc xông vào Top ${topCut} trước khi nhóm Bottom (cách ${aboveBot} bậc) kịp níu áo!${hint} Bật chế độ săn bill thôi! 🎮🔥`,
      `⚖️ Alo ${ten} ơi, đứng Hạng ${rank}/${total} ở ${store} giống như đứng trên thang cuốn trôi ngược vậy — đứng yên là tụt ${aboveBot} bậc xuống nhóm Bottom liền! Guồng chân vượt ${toTop} bậc giành ghế VIP Top ${topCut} ngay thôi! 🏃‍♂️💨`,
      `Bác sĩ KPI bắt mạch ${ten} (Hạng ${rank}/${total} tại ${store}): đứng hóng gió giữa bảng nguy hiểm lắm vì Bottom đang phả hơi nóng cách có ${aboveBot} bậc! Kê toa chốt gấp combo trả góp leo ${toTop} bậc lên Top đầu nha! 🩺😆`,
    ];
  } else {
    bank = [
      `🌱 Hạng ${rank}/${total} tại ${store} chỉ là bước lấy đà nén lò xo thôi ${ten} ơi! Lò xo nén càng chặt bật càng cao — vượt nhẹ ${escSteps} bậc là thoát vùng đèn đỏ${hint}, mở hàng một bill bự lật kèo ngoạn mục nhé! 🚀😊`,
      `🔮 Quẻ Lò Xo Bật Nóc cho ${ten} (Hạng ${rank}/${total} tại ${store}): Đáy bảng hôm nay là bệ phóng ngày mai! Vượt ${escSteps} bậc là chia tay nhóm cuối${hint}, Thần Tài đang dẫn khách sộp tới quầy rồi đó! ✨🍀`,
      `📜 Thơ tiếp sức cho ${ten} (Hạng ${rank}/${total} tại ${store}):\nNén đà một chút chẳng hề chi,\nLò xo bật mạnh sợ điều gì!\nVượt ${escSteps} bậc thôi là thoát hiểm,\nMở bát đơn to sáng rực kỳ! 💪😄`,
      `🎯 Nhiệm vụ Lật Kèo của ${ten} (Hạng ${rank}/${total} tại ${store}): Bỏ túi 1-2 bill ngon${hint} để nhảy vọt ${escSteps} bậc rời khỏi nhóm cuối! Phim hay luôn chờ cú comeback phút chót! ⚽🌟`,
      `💪 Bình tĩnh tự tin lên ${ten} nha! Đang tạm ở Hạng ${rank}/${total} tại ${store} nhưng trận đấu còn dài, đều tay từng đơn gia dụng cộng một kèo trả góp là bay vèo khỏi nhóm cuối ngay thôi! 🔥✨`,
      `Bác sĩ tinh thần ĐMX gửi 1000 viên vitamin may mắn tới ${ten} (Hạng ${rank}/${total} tại ${store})! Chốt ngọt 1-2 bill hôm nay là bứt ${escSteps} bậc thoát hiểm cái rẹt, cố lên chiến binh! 🩺🚀`,
    ];
  }
  const idx = pickFreshIdxWeb(bank.length, hist?.fb || []);
  if (hist) {
    hist.fb = [...(hist.fb || []), idx].slice(-8);
  }
  return bank[idx];
}

function resolveEffectiveStaffMaNV(user) {
  const explicit = normalizeMaNVCode(user?.ma_nv);
  if (explicit) return explicit;
  const fromUser = String(user?.username || '').match(/\d{3,10}/);
  if (fromUser) return fromUser[0];
  const fromDisp = String(user?.display_name || '').match(/\d{3,10}/);
  return fromDisp ? fromDisp[0] : '';
}

function evaluateEmployeeInStore(storeRow, dayRows, targetMaNV, targetDate) {
  const caiDat = safeJsonParse(storeRow.cai_dat, {}) || {};
  const dsQuanLy = Array.isArray(caiDat.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];
  const chosenRow =
    (targetDate && dayRows.find((r) => String(r.ngay) === targetDate)) ||
    dayRows[0] ||
    null;
  if (!chosenRow && !dsQuanLy.some((x) => normalizeMaNVCode(x?.maNV) === targetMaNV)) {
    return null;
  }

  const duLieu = chosenRow ? safeJsonParse(chosenRow.du_lieu, {}) || {} : {};
  const dtLKList = Array.isArray(duLieu.doanhThuNhanVien) ? duLieu.doanhThuNhanVien : [];
  const dtRTList = Array.isArray(duLieu.doanhThuNhanVienRealtime) ? duLieu.doanhThuNhanVienRealtime : [];

  const inRoster = dsQuanLy.find((x) => normalizeMaNVCode(x?.maNV) === targetMaNV);
  const inLK = dtLKList.find((x) => normalizeMaNVCode(x?.maNV) === targetMaNV);
  const inRT = dtRTList.find((x) => normalizeMaNVCode(x?.maNV) === targetMaNV);
  if (!inRoster && !inLK && !inRT) return null;

  // Xây danh sách toàn siêu thị để tính thứ hạng chuẩn
  const allMap = new Map();
  for (const nv of dsQuanLy) {
    const k = normalizeMaNVCode(nv?.maNV);
    if (!k) continue;
    allMap.set(k, { maNV: k, hoTen: String(nv?.hoTen || k), dtLK: 0, slLK: 0, gioST: 0, gioHT: 0, dtRT: 0, slRT: 0 });
  }
  for (const r of dtLKList) {
    const k = normalizeMaNVCode(r?.maNV);
    if (!k) continue;
    const prev = allMap.get(k) || { maNV: k, hoTen: String(r?.hoTen || k), dtLK: 0, slLK: 0, gioST: 0, gioHT: 0, dtRT: 0, slRT: 0 };
    prev.hoTen = prev.hoTen || String(r?.hoTen || k);
    prev.dtLK += num(r?.doanhThuQD);
    prev.slLK += num(r?.soLuong);
    prev.gioST = Math.max(prev.gioST, num(r?.gioCong));
    prev.gioHT = Math.max(prev.gioHT, num(r?.gioCongHoTro));
    allMap.set(k, prev);
  }
  for (const r of dtRTList) {
    const k = normalizeMaNVCode(r?.maNV);
    if (!k) continue;
    const prev = allMap.get(k) || { maNV: k, hoTen: String(r?.hoTen || k), dtLK: 0, slLK: 0, gioST: 0, gioHT: 0, dtRT: 0, slRT: 0 };
    prev.hoTen = prev.hoTen || String(r?.hoTen || k);
    prev.dtRT += num(r?.doanhThuQD);
    prev.slRT += num(r?.soLuong);
    allMap.set(k, prev);
  }

  const allStaff = Array.from(allMap.values());
  const totalStaff = Math.max(1, allStaff.length);
  const sortedLK = [...allStaff].sort((a, b) => (Math.abs(b.dtLK - a.dtLK) > 0.001 ? b.dtLK - a.dtLK : a.hoTen.localeCompare(b.hoTen, 'vi')));
  const sortedRT = [...allStaff].sort((a, b) => (Math.abs(b.dtRT - a.dtRT) > 0.001 ? b.dtRT - a.dtRT : a.hoTen.localeCompare(b.hoTen, 'vi')));

  const rankLK = Math.max(1, sortedLK.findIndex((x) => x.maNV === targetMaNV) + 1);
  const rankRT = Math.max(1, sortedRT.findIndex((x) => x.maNV === targetMaNV) + 1);
  const me = allMap.get(targetMaNV);
  const tierLK = classifyRankTierHub(rankLK, totalStaff);
  const tierRT = classifyRankTierHub(rankRT, totalStaff);
  const quota = getTopBottomQuota(totalStaff);

  const ptTargetLK = num(caiDat.phanTramTargetLuyKe) > 0 ? num(caiDat.phanTramTargetLuyKe) : 100;
  const ptTargetRT = num(caiDat.phanTramTargetRealtime) > 0 ? num(caiDat.phanTramTargetRealtime) : 100;
  const stTargetLK = (num(duLieu?.doanhThu?.targetQuyDoi) || num(duLieu?.doanhThu?.targetThuc)) * (ptTargetLK / 100);
  const stTargetRT = (num(duLieu?.doanhThuRealtime?.targetQuyDoi) || num(duLieu?.doanhThuRealtime?.targetThuc)) * (ptTargetRT / 100);
  const targetMoiNVLK = totalStaff > 0 && stTargetLK > 0 ? stTargetLK / totalStaff : 0;
  const targetMoiNVRT = totalStaff > 0 && stTargetRT > 0 ? stTargetRT / totalStaff : 0;

  // Điểm các môn thi đua cá nhân (chỉ lấy dữ liệu của đúng nhân viên này)
  const stripMonthPrefix = (s) =>
    String(s || '')
      .replace(/^[★⭐+\s]+/, '')
      .replace(/^t\d{1,2}\s*[-–—:.\s]+/i, '')
      .replace(/\s*\((?:DT|SL)\)\s*$/i, '')
      .trim();
  const cacMon = Array.isArray(duLieu.danhSachThiDua) ? duLieu.danhSachThiDua.filter((m) => num(m?.target) > 0) : [];
  const bangTDNV = duLieu.thiDuaNhanVien && typeof duLieu.thiDuaNhanVien === 'object' ? duLieu.thiDuaNhanVien : {};
  const bangEntries = Object.entries(bangTDNV).map(([k, v]) => ({
    kFull: normalizeCompareKey(k),
    kClean: normalizeCompareKey(stripMonthPrefix(k)),
    val: v,
  }));
  const subjects = [];
  let soMonDat = 0;
  for (const mon of cacMon) {
    const tenMon = String(mon.tenNganhHang || mon.tenNganhHangGoc || '').trim();
    if (!tenMon) continue;
    const goc = String(mon.tenNganhHangGoc || tenMon).trim();
    const cands = new Set(
      [
        normalizeCompareKey(goc),
        normalizeCompareKey(tenMon),
        normalizeCompareKey(stripMonthPrefix(goc)),
        normalizeCompareKey(stripMonthPrefix(tenMon)),
      ].filter(Boolean)
    );
    let mapMon = null;
    for (const e of bangEntries) {
      if (cands.has(e.kFull) || cands.has(e.kClean)) {
        mapMon = e.val;
        break;
      }
    }
    if (!mapMon) {
      for (const e of bangEntries) {
        const ek = e.kClean || e.kFull;
        if (ek.length < 6) continue;
        if ([...cands].some((ck) => ck.length >= 6 && (ek.includes(ck) || ck.includes(ek)))) {
          mapMon = e.val;
          break;
        }
      }
    }
    const targetCaNhan = totalStaff > 0 ? num(mon.target) / totalStaff : 0;
    let rawVal = mapMon ? (mapMon[targetMaNV] ?? mapMon[String(targetMaNV).toLowerCase()]) : undefined;
    if (rawVal === undefined && mapMon && typeof mapMon === 'object') {
      const fk = Object.keys(mapMon).find((k) => !k.startsWith('__') && normalizeMaNVCode(k) === targetMaNV);
      if (fk) rawVal = mapMon[fk];
    }
    const thucHienCaNhan = rawVal && typeof rawVal === 'object' ? num(rawVal.thucHien ?? rawVal.value) : num(rawVal);
    const ptHT = targetCaNhan > 0.0001 ? (thucHienCaNhan / targetCaNhan) * 100 : 0;
    if (ptHT >= 99.995) soMonDat++;
    subjects.push({
      tenMon,
      loaiChiTieu: mon.loaiChiTieu || 'DT',
      thucHien: Math.round(thucHienCaNhan * 100) / 100,
      target: Math.round(targetCaNhan * 100) / 100,
      phanTramHT: Math.round(ptHT * 10) / 10,
      daDat: ptHT >= 99.995,
    });
  }

  const diemTBMon = subjects.length > 0 ? subjects.reduce((s, m) => s + Math.min(150, m.phanTramHT), 0) / subjects.length : 0;
  const ptHTDTLK = targetMoiNVLK > 0.0001 ? (me.dtLK / targetMoiNVLK) * 100 : 0;
  const diemSucKhoe = subjects.length > 0 && targetMoiNVLK > 0.0001
    ? Math.round((ptHTDTLK * 0.55 + diemTBMon * 0.45) * 10) / 10
    : Math.round((targetMoiNVLK > 0.0001 ? ptHTDTLK : diemTBMon) * 10) / 10;

  const monManhNhat = subjects
    .filter((m) => m.phanTramHT >= 100)
    .sort((a, b) => b.phanTramHT - a.phanTramHT)
    .slice(0, 2);
  const monGanDat = subjects
    .filter((m) => m.phanTramHT >= 65 && m.phanTramHT < 100)
    .sort((a, b) => b.phanTramHT - a.phanTramHT)
    .slice(0, 2)
    .map((m) => ({ ...m, thieu: Math.max(0, Math.round((m.target - m.thucHien) * 100) / 100) }));
  const ganDatNames = new Set(monGanDat.map((m) => m.tenMon));
  const monYeuNhat = subjects
    .filter((m) => m.phanTramHT < 80 && !ganDatNames.has(m.tenMon))
    .sort((a, b) => a.phanTramHT - b.phanTramHT)
    .slice(0, 2);

  // Tính biến động hạng & DT so với ngày trước đó (nếu có trong dayRows)
  let delta = { rank_delta: 0, dt_delta: 0, prev_ngay: '' };
  const prevRow = dayRows.find((r) => chosenRow && String(r.ngay) !== String(chosenRow.ngay));
  if (prevRow) {
    try {
      const prevDL = safeJsonParse(prevRow.du_lieu, {}) || {};
      const prevList = Array.isArray(prevDL.doanhThuNhanVien) ? prevDL.doanhThuNhanVien : [];
      const prevMap = new Map();
      for (const nv of dsQuanLy) {
        const k = normalizeMaNVCode(nv?.maNV);
        if (k) prevMap.set(k, { maNV: k, hoTen: String(nv?.hoTen || k), dtLK: 0 });
      }
      for (const r of prevList) {
        const k = normalizeMaNVCode(r?.maNV);
        if (!k) continue;
        const p = prevMap.get(k) || { maNV: k, hoTen: String(r?.hoTen || k), dtLK: 0 };
        p.dtLK += num(r?.doanhThuQD);
        prevMap.set(k, p);
      }
      const prevMe = prevMap.get(targetMaNV);
      if (prevMe) {
        const prevSorted = Array.from(prevMap.values()).sort((a, b) =>
          Math.abs(b.dtLK - a.dtLK) > 0.001 ? b.dtLK - a.dtLK : a.hoTen.localeCompare(b.hoTen, 'vi')
        );
        const prevRank = Math.max(1, prevSorted.findIndex((x) => x.maNV === targetMaNV) + 1);
        delta = {
          rank_delta: prevRank - rankLK,
          dt_delta: Math.round((me.dtLK - prevMe.dtLK) * 10) / 10,
          prev_ngay: String(prevRow.ngay || ''),
        };
      }
    } catch {}
  }

  const cardObj = {
    store_id: String(storeRow.id),
    ma_sieu_thi: String(storeRow.ma_sieu_thi || ''),
    ten_sieu_thi: String(storeRow.ten_sieu_thi || ''),
    ngay: chosenRow ? String(chosenRow.ngay) : targetDate || todayVietnamYmd(),
    cap_nhat_luc: String(duLieu.capNhatLuc || ''),
    ho_ten: me.hoTen,
    ma_nv: targetMaNV,
    total_staff: totalStaff,
    quota,
    luy_ke: {
      rank: rankLK,
      tier: tierLK.tier,
      tier_label: tierLK.tierLabel,
      top_cutoff: tierLK.topCutoff,
      bottom_start: tierLK.bottomStart,
      doanh_thu_qd: Math.round(me.dtLK * 100) / 100,
      target_nv: Math.round(targetMoiNVLK * 100) / 100,
      phan_tram_ht: Math.round(ptHTDTLK * 10) / 10,
      so_luong: me.slLK,
      gio_cong_st: me.gioST,
      gio_cong_ht: me.gioHT,
    },
    realtime: {
      rank: rankRT,
      tier: tierRT.tier,
      tier_label: tierRT.tierLabel,
      doanh_thu_qd: Math.round(me.dtRT * 100) / 100,
      target_nv: Math.round(targetMoiNVRT * 100) / 100,
      phan_tram_ht: targetMoiNVRT > 0.0001 ? Math.round((me.dtRT / targetMoiNVRT) * 1000) / 10 : 0,
      so_luong: me.slRT,
    },
    suc_khoe: {
      diem: diemSucKhoe,
      muc: diemSucKhoe >= 95 ? 'KHỎE' : diemSucKhoe >= 75 ? 'TRUNG BÌNH' : 'CẦN BỨT TỐC',
      so_mon_dat: soMonDat,
      tong_mon: subjects.length,
      mon_manh_nhat: monManhNhat,
      mon_gan_dat: monGanDat,
      mon_yeu_nhat: monYeuNhat,
      subjects,
    },
    delta,
    ai_cheer: '',
  };
  cardObj.ai_cheer = buildFallbackWebCheer([cardObj], null, '');
  return cardObj;
}

export async function getStaffPersonalPerformance(env, user, requestedDate = '', { includeAi = false, onlyAi = false, vibe = '' } = {}) {
  if (isGuestLikeRole(user?.role)) {
    return { error: jsonResponse({ error: 'Tài khoản PG không được truy cập dữ liệu kinh doanh nhân viên.' }, 403) };
  }
  const ctx = await ensureTenantOwnerAndStores(env, user);
  const targetMaNV = resolveEffectiveStaffMaNV(user);
  if (!targetMaNV) {
    return {
      data: {
        linked: false,
        ma_nv: '',
        message: 'Tài khoản của bạn chưa được Quản lý gắn Mã NV (MSNV). Vui lòng báo Quản lý cập nhật Mã NV trong mục Quản trị để xem doanh thu & sức khỏe cá nhân.',
        stores: [],
      },
    };
  }

  const { results: storeRows } = await env.DB.prepare(
    'SELECT id, ma_sieu_thi, ten_sieu_thi, cai_dat FROM dmx_sieu_thi WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC'
  )
    .bind(ctx.owner.id)
    .all();

  const storesList = Array.isArray(storeRows) ? storeRows : [];
  const hasReqDate = /^\d{4}-\d{2}-\d{2}$/.test(String(requestedDate || ''));

  // Tải song song tối đa 3 ngày gần nhất thay vì 31 ngày để phản hồi < 150ms
  const matchedStores = (
    await Promise.all(
      storesList.map(async (st) => {
        let dRows = [];
        if (hasReqDate) {
          const exact = await env.DB.prepare(
            'SELECT ngay, du_lieu FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? AND ngay <= ? ORDER BY ngay DESC LIMIT 3'
          )
            .bind(ctx.owner.id, st.id, requestedDate)
            .all();
          dRows = exact?.results || [];
        }
        if (!dRows.length) {
          const latest = await env.DB.prepare(
            'SELECT ngay, du_lieu FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ? ORDER BY ngay DESC LIMIT 3'
          )
            .bind(ctx.owner.id, st.id)
            .all();
          dRows = latest?.results || [];
        }
        return evaluateEmployeeInStore(st, dRows, targetMaNV, requestedDate);
      })
    )
  ).filter(Boolean);

  if (onlyAi) {
    let liveCheer = '';
    const hist = await loadStaffCheerHistoryWeb(env, targetMaNV);
    if (matchedStores.length > 0 && typeof fetch === 'function') {
      const firstStoreRaw = storesList.find((s) => String(s.id) === matchedStores[0].store_id);
      const firstCaiDat = safeJsonParse(firstStoreRaw?.cai_dat, {}) || {};
      const keys = await resolveGeminiApiKeys(env, firstCaiDat, ctx.owner.id);
      if (keys.length) {
        liveCheer = await tryGenerateGeminiPersonalCheer(keys, matchedStores, { env, maNV: targetMaNV, hist, vibe }).catch(() => '');
      }
    }
    const finalCheer = liveCheer || buildFallbackWebCheer(matchedStores, hist, vibe);
    if (!liveCheer && matchedStores.length > 0) {
      await saveStaffCheerHistoryWeb(env, targetMaNV, hist);
    }
    return {
      data: {
        linked: true,
        ma_nv: targetMaNV,
        ai_cheer: finalCheer,
        ai_live: Boolean(liveCheer),
        vibe: vibe || 'auto',
      },
    };
  }

  // Mặc định trả số liệu ngay lập tức: ưu tiên lấy câu AI đã tiền sinh sẵn trong D1 (0ms!), chưa có mới để ai_pending=true
  let hasGeminiKey = false;
  let usedPreparedCheer = false;
  if (matchedStores.length > 0) {
    const hist = await loadStaffCheerHistoryWeb(env, targetMaNV);
    const prep = !vibe ? hist?.prepared?.lk : null;
    if (prep?.text && Date.now() - Number(prep.createdAt || 0) < 12 * 3600 * 1000) {
      matchedStores[0].ai_cheer = prep.text;
      usedPreparedCheer = true;
      delete hist.prepared.lk;
      if (Number.isInteger(prep.styleIdx)) hist.styles = pushCycleWeb(hist.styles, prep.styleIdx, WEB_CHEER_STYLE_LENSES.length);
      if (Number.isInteger(prep.formatIdx)) hist.formats = pushCycleWeb(hist.formats, prep.formatIdx, WEB_CHEER_FORMATS.length);
      hist.texts = [...(hist.texts || []), prep.text].slice(-6);
      await saveStaffCheerHistoryWeb(env, targetMaNV, hist);
    } else {
      const firstStoreRaw = storesList.find((s) => String(s.id) === matchedStores[0].store_id);
      const firstCaiDat = safeJsonParse(firstStoreRaw?.cai_dat, {}) || {};
      const keys = await resolveGeminiApiKeys(env, firstCaiDat, ctx.owner.id);
      hasGeminiKey = keys.length > 0;
      if (includeAi && hasGeminiKey && typeof fetch === 'function') {
        const liveCheer = await tryGenerateGeminiPersonalCheer(keys, matchedStores, { env, maNV: targetMaNV, hist, vibe }).catch(() => '');
        if (liveCheer) {
          matchedStores[0].ai_cheer = liveCheer;
          usedPreparedCheer = true;
        }
      }
    }
  }

  const tongDTLK = matchedStores.reduce((s, x) => s + num(x.luy_ke.doanh_thu_qd), 0);
  const tongDTRT = matchedStores.reduce((s, x) => s + num(x.realtime.doanh_thu_qd), 0);

  return {
    data: {
      linked: true,
      ma_nv: targetMaNV,
      store_count: matchedStores.length,
      tong_doanh_thu_luy_ke: Math.round(tongDTLK * 100) / 100,
      tong_doanh_thu_realtime: Math.round(tongDTRT * 100) / 100,
      ai_pending: hasGeminiKey && !includeAi && !usedPreparedCheer,
      stores: matchedStores,
    },
  };
}

/* ==================== GEMINI AI: QUÉT ẢNH OCR & PHÂN TÍCH BẢN TIN ==================== */

export function pickGeminiApiKey(caiDat, env) {
  const candidates = [
    caiDat?.geminiApiKey,
    caiDat?.geminiApiKey2,
    caiDat?.geminiApiKey3,
    env?.GEMINI_API_KEY,
  ]
    .map((k) => String(k || '').trim())
    .filter((k) => k.length >= 20);
  return candidates[0] || '';
}

async function resolveGeminiApiKeys(env, caiDat, ownerUserId = '') {
  const seen = new Set();
  const out = [];
  const pushKey = (k) => {
    const clean = String(k || '').trim();
    if (clean.length >= 20 && !seen.has(clean)) {
      seen.add(clean);
      out.push(clean);
    }
  };
  pushKey(caiDat?.geminiApiKey);
  pushKey(caiDat?.geminiApiKey2);
  pushKey(caiDat?.geminiApiKey3);
  pushKey(env?.GEMINI_API_KEY);

  // Chỉ nạp thêm các Key dự phòng từ các siêu thị thuộc CHÍNH tài khoản chủ sở hữu (không lấy chéo key cụm khác)
  const cleanOwnerId = String(ownerUserId || '').trim();
  if (out.length < 4 && cleanOwnerId && env?.DB) {
    try {
      const { results } = await env.DB.prepare(
        `SELECT cai_dat FROM dmx_sieu_thi
         WHERE nguoi_dung_id = ?
         ORDER BY ngay_cap_nhat DESC
         LIMIT 5`
      )
        .bind(cleanOwnerId)
        .all();
      for (const row of results || []) {
        const cd = safeJsonParse(row?.cai_dat, {}) || {};
        pushKey(cd.geminiApiKey);
        pushKey(cd.geminiApiKey2);
        pushKey(cd.geminiApiKey3);
        if (out.length >= 5) break;
      }
    } catch {}
  }
  return out;
}

async function tryGenerateGeminiPersonalCheer(apiKeysInput, cards, { env = null, maNV = '', hist = null, vibe = '' } = {}) {
  const keys = Array.isArray(apiKeysInput) ? apiKeysInput.filter(Boolean) : [apiKeysInput].filter(Boolean);
  if (!keys.length || !Array.isArray(cards) || !cards.length) return '';

  const c0 = cards[0];
  const tenGoi = webShortName(c0.ho_ten);
  const h = hist || { styles: [], formats: [], fb: [], texts: [], snapshots: {} };

  const styleIdx = pickFreshIdxWeb(WEB_CHEER_STYLE_LENSES.length, h.styles);
  const forcedFmtIdx =
    vibe === 'tho'
      ? WEB_CHEER_FORMATS.findIndex((f) => f.key === 'tho')
      : vibe === 'boique'
        ? WEB_CHEER_FORMATS.findIndex((f) => f.key === 'boique')
        : vibe === 'nhiemvu'
          ? WEB_CHEER_FORMATS.findIndex((f) => f.key === 'nhiemvu')
          : -1;
  const formatIdx = forcedFmtIdx >= 0 ? forcedFmtIdx : pickFreshIdxWeb(WEB_CHEER_FORMATS.length, h.formats);
  const vibeNote = WEB_CHEER_VIBES[vibe] || '';

  const systemInstruction = [
    'Bạn là "Trợ lý AI Truyền Lửa & Tấu Hài" cực kỳ duyên dáng, mặn mà và thông minh của nội bộ siêu thị Điện Máy Xanh (ĐMX).',
    'Nhiệm vụ: Dựa trên vị trí xếp hạng, biến động gần đây và chi tiết các môn thi đua của CHÍNH nhân viên, viết ĐÚNG MỘT lời nhắn ngắn gọn (45-105 từ, tối đa 460 ký tự), tiếng Việt tự nhiên, cực hài hước đậm chất dân sale ĐMX, có 2-4 emoji sinh động.',
    'QUY TẮC BẮT BUỘC:',
    '1. TOP ĐẦU (top): BIỂU DƯƠNG nồng nhiệt, khen cực hài đẳng cấp chiến thần chốt đơn, nhắc vui giữ vững ngôi cao kẻo đồng đội phía sau phục kích.',
    '2. TOP GIỮA (middle): BẮT BUỘC có đủ 2 vế hài hước: (a) Khuyên bứt tốc lên Top đầu (nêu khoảng cách bậc hoặc gợi ý đẩy môn sắp cán đích), VÀ (b) CẢNH BÁO giật mình cực duyên rằng họ đang sát mép vực rơi xuống nhóm Bottom.',
    '3. NHÓM CUỐI (bottom): KHÍCH LỆ ấm áp mà cực hài hước, truyền lửa tích cực để họ bật lò xo lật kèo (TUYỆT ĐỐI không chê bai hay làm nản lòng).',
    '4. TẬN DỤNG DỮ LIỆU MÔN THI ĐUA & BIẾN ĐỘNG: Nếu có Môn sắp cán đích (65%-99%) hãy ưu tiên gợi ý đẩy môn đó vì dễ ăn nhất; có Môn tủ (>=100%) thì phong biệt danh vui; có Môn yếu thì nhắc vui nhẹ; có biến động hạng/DT thì khen/chọc trúng phóc.',
    '5. Nếu nhân viên đóng góp ở NHIỀU SIÊU THỊ: kết hợp khéo léo vị thế ở các siêu thị.',
    '6. Không dùng dấu ** Markdown hay tiêu đề thừa, trả về trực tiếp lời nhắn (được phép xuống dòng nếu viết thơ 4 câu).',
  ].join('\n');

  const storeBlocks = cards.map((c, idx) => {
    const snap = h.snapshots?.[c.ten_sieu_thi] || null;
    const rankDelta =
      c.delta?.rank_delta || (snap?.rankLK ? Number(snap.rankLK) - Number(c.luy_ke.rank) : 0);
    const dtDelta =
      c.delta?.dt_delta || (snap?.dtQDLK ? Math.round((c.luy_ke.doanh_thu_qd - Number(snap.dtQDLK)) * 10) / 10 : 0);
    const toTop = Math.max(0, c.luy_ke.rank - c.luy_ke.top_cutoff);
    const aboveBot = Math.max(0, c.luy_ke.bottom_start - c.luy_ke.rank);
    const escSteps = Math.max(1, c.luy_ke.rank - (c.luy_ke.bottom_start - 1));

    const lines = [
      `- Siêu thị ${idx + 1}: ${c.ten_sieu_thi} (Ngày ${c.ngay})`,
      `  + Hạng Lũy kế: ${c.luy_ke.rank}/${c.total_staff} (${c.luy_ke.tier_label}) • Hạng Realtime hôm nay: ${c.realtime.rank}/${c.total_staff} (${c.realtime.doanh_thu_qd} tr, ${c.realtime.so_luong} đơn)`,
      `  + DT QĐ Lũy kế: ${c.luy_ke.doanh_thu_qd} tr (${c.luy_ke.phan_tram_ht}% target) • Điểm SK: ${c.suc_khoe.diem}% (${c.suc_khoe.muc}), đạt ${c.suc_khoe.so_mon_dat}/${c.suc_khoe.tong_mon} môn`,
    ];
    if (c.suc_khoe.mon_manh_nhat?.length) {
      lines.push(`  + Môn tủ / Sở trường (>=100%): ${c.suc_khoe.mon_manh_nhat.map((m) => `${m.tenMon} (${Math.round(m.phanTramHT)}%)`).join(', ')}`);
    }
    if (c.suc_khoe.mon_gan_dat?.length) {
      lines.push(
        `  + Môn SẮP CÁN ĐÍCH (kèo dễ ăn nhất, ưu tiên gợi ý đẩy): ${c.suc_khoe.mon_gan_dat
          .map((m) => `${m.tenMon} (${Math.round(m.phanTramHT)}%${m.thieu > 0 ? `, thiếu ${m.thieu} ${m.loaiChiTieu === 'SL' ? 'cái' : 'tr'}` : ''})`)
          .join(', ')}`
      );
    }
    if (c.suc_khoe.mon_yeu_nhat?.length) {
      lines.push(`  + Môn đang ngủ quên / còn yếu: ${c.suc_khoe.mon_yeu_nhat.map((m) => `${m.tenMon} (${Math.round(m.phanTramHT)}%)`).join(', ')}`);
    }
    const deltaNotes = [];
    if (rankDelta > 0) deltaNotes.push(`vừa nhảy vọt +${rankDelta} bậc`);
    else if (rankDelta < 0) deltaNotes.push(`vừa tụt ${Math.abs(rankDelta)} bậc`);
    if (dtDelta > 0.5) deltaNotes.push(`vừa tăng thêm +${dtDelta} tr QĐ`);
    if (deltaNotes.length) lines.push(`  + Biến động gần đây: ${deltaNotes.join('; ')}`);

    if (c.luy_ke.tier === 'middle') {
      lines.push(`  + Cách Top ${c.luy_ke.top_cutoff} đầu bảng ${toTop} bậc; chỉ còn cách nhóm Bottom (hạng ${c.luy_ke.bottom_start}) đúng ${aboveBot} bậc!`);
    } else if (c.luy_ke.tier === 'bottom') {
      lines.push(`  + Chỉ cần vượt ${escSteps} bậc là thoát vùng đèn đỏ Bottom.`);
    }
    return lines.join('\n');
  });

  const userLines = [
    `Nhân viên: ${c0.ho_ten} (gọi thân mật là "${tenGoi}", MSNV ${c0.ma_nv}), đóng góp tại ${cards.length} siêu thị.`,
    `Bối cảnh thời điểm: ${getVietnamTimeContextWeb()}.`,
    ...storeBlocks,
    '',
    `YÊU CẦU SÁNG TẠO LẦN NÀY (#${Math.floor(100000 + Math.random() * 900000)}):`,
    `- Phong cách hóa thân: ${WEB_CHEER_STYLE_LENSES[styleIdx]}.`,
    `- ${WEB_CHEER_FORMATS[formatIdx].instruction}`,
  ];
  if (vibeNote) userLines.push(`- ${vibeNote}`);
  if (h.texts?.length) {
    userLines.push(
      'CÁC CÂU ĐÃ GỬI TRƯỚC ĐÓ (TUYỆT ĐỐI KHÔNG LẶP LẠI Ý TƯỞNG HAY CÁCH VÍ VON):',
      ...h.texts.slice(-4).map((t, i) => `[${i + 1}] "${t}"`)
    );
  }

  const ctrl = typeof AbortController !== 'undefined' ? new AbortController() : null;
  const timer = ctrl ? setTimeout(() => ctrl.abort(), 8500) : null;
  const briefModels = ['gemini-3.6-flash', 'gemini-3.5-flash-lite', 'gemini-3.5-flash'];
  try {
    for (let mIdx = 0; mIdx < briefModels.length; mIdx++) {
      const model = briefModels[mIdx];
      for (let kIdx = 0; kIdx < Math.min(2, keys.length); kIdx++) {
        const apiKey = keys[(mIdx + kIdx + styleIdx) % keys.length];
        const res = await fetch(
          `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(apiKey)}`,
          {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              systemInstruction: { parts: [{ text: systemInstruction }] },
              contents: [{ role: 'user', parts: [{ text: userLines.join('\n') }] }],
              generationConfig: { temperature: 1.0, topP: 0.95, maxOutputTokens: 380, thinkingConfig: { thinkingLevel: 'minimal' } },
            }),
            ...(ctrl ? { signal: ctrl.signal } : {}),
          }
        );
        if (res.status === 404) break;
        if (!res.ok) continue;
        const raw = await res.json().catch(() => null);
        const parts = raw?.candidates?.[0]?.content?.parts || [];
        const nonThought = parts.filter((p) => p?.thought !== true);
        const text = (nonThought.length ? nonThought : parts)
          .map((p) => p?.text || '')
          .join('')
          .replace(/\*\*/g, '')
          .replace(/^["'“”]+|["'“”]+$/g, '')
          .replace(/[ \t]+/g, ' ')
          .replace(/\n{3,}/g, '\n\n')
          .trim();
        if (text && text.length >= 20) {
          const clipped = text.slice(0, 680);
          h.styles = pushCycleWeb(h.styles, styleIdx, WEB_CHEER_STYLE_LENSES.length);
          h.formats = pushCycleWeb(h.formats, formatIdx, WEB_CHEER_FORMATS.length);
          h.texts = [...(h.texts || []), clipped].slice(-6);
          if (!h.snapshots) h.snapshots = {};
          for (const c of cards) {
            h.snapshots[c.ten_sieu_thi] = {
              rankLK: c.luy_ke.rank,
              rankRT: c.realtime.rank,
              tierLK: c.luy_ke.tier,
              dtQDLK: c.luy_ke.doanh_thu_qd,
              soMonDat: c.suc_khoe.so_mon_dat,
              ngay: c.ngay,
            };
          }
          await saveStaffCheerHistoryWeb(env, maNV || c0.ma_nv, h);
          return clipped;
        }
      }
    }
    return '';
  } finally {
    if (timer) clearTimeout(timer);
  }
}

function buildWebOcrPrompt(cheDo) {
  const tenCheDo = cheDo === 'realtime' ? 'Realtime' : 'Lũy kế';
  return `Bạn là hệ thống OCR chuyên dụng đọc bảng số liệu Điện Máy Xanh (ĐMX). Đọc ảnh được gửi, bỏ qua chữ chìm watermark, giữ nguyên số âm và số thập phân. Chế độ gợi ý: ${tenCheDo}.
Phân loại "cheDoAnh" ("luy_ke" hoặc "realtime") dựa trên tiêu đề/cột trong ảnh, và "loaiAnh" thuộc 1 trong 7 giá trị: "doanh_thu", "thi_dua", "doanh_thu_nv", "thi_dua_nv", "suc_khoe_nv", "gio_cong_nv", "hon_hop".
Trả về ĐÚNG MỘT đối tượng JSON hợp lệ (không giải thích):
{"cheDoAnh":"luy_ke","loaiAnh":"","capNhatLuc":"","thongTinDonVi":"","doanhThu":{"doanhThuThuc":0,"targetThuc":0,"duKienThuc":0,"phanTramHTThuc":0,"doanhThuQuyDoi":0,"targetQuyDoi":0,"duKienQuyDoi":0,"phanTramHTQuyDoi":0,"phanTramTraGop":0,"luotKhach":0,"soBill":0,"phanTramPVTC":0,"tangGiamCungKy":0,"coTangGiam":false,"tb3Thang":0,"soNgayDaQua":0,"tongSoNgay":0,"phanTramTienDoThang":0},"nganhHang":[{"ten":"","loai":"DT","thucHien":0,"target":0,"phanTramHT":0,"duKien":0,"phanTramDuKien":0}],"nhanVien":[{"maNV":"","hoTen":"","soLuong":0,"doanhThuQD":0,"dtKhoanVay":0,"phanTramTiTrong":0,"gioCongTaiST":0,"gioCongHoTro":0}],"gioCongNhanVien":[{"maNV":"","hoTen":"","gioCongTaiST":0,"gioCongHoTro":0}],"maTranThiDuaNV":{"cot":[],"tong":[],"hang":[]}}`;
}

function extractGeminiJson(rawData) {
  const parts = rawData?.candidates?.[0]?.content?.parts;
  if (!Array.isArray(parts)) return null;
  const txt = parts
    .filter((p) => p?.thought !== true)
    .map((p) => (typeof p?.text === 'string' ? p.text : ''))
    .join('\n')
    .trim();
  const cleaned = txt.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/i, '').trim();
  const s = cleaned.indexOf('{');
  const e = cleaned.lastIndexOf('}');
  if (s < 0 || e <= s) return null;
  try {
    return JSON.parse(cleaned.slice(s, e + 1));
  } catch {
    return null;
  }
}

async function discoverLiveGeminiFlashModels(apiKey) {
  try {
    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models?key=${encodeURIComponent(apiKey)}&pageSize=100`
    );
    if (!res.ok) return [];
    const data = await res.json().catch(() => null);
    const list = Array.isArray(data?.models) ? data.models : [];
    const names = list
      .filter((m) => Array.isArray(m?.supportedGenerationMethods) && m.supportedGenerationMethods.includes('generateContent'))
      .map((m) => String(m?.name || '').replace(/^models\//, '').trim())
      .filter(
        (n) =>
          /^gemini-/i.test(n) &&
          /flash/i.test(n) &&
          !/2\.5|2\.0|1\.5|1\.0|tts|audio|image|embedding|aqa|vision|robotics/i.test(n)
      );
    // Ưu tiên bản số cao nhất (3.8 > 3.7 > 3.6 > 3.5 > 3.1 > 3.0 > flash-latest)
    names.sort((a, b) => b.localeCompare(a, 'en', { numeric: true }));
    return names;
  } catch {
    return [];
  }
}

export async function scanSingleImageWithGemini(env, user, { store_id, che_do = 'luy_ke', mime_type = 'image/jpeg', image_base64 = '', model: requestedModel = '' }) {
  const isAdmin = user.role === 'admin' || isSuperAdminUser(user);
  const isManager = user.role === 'manager';
  if (!isAdmin && !isManager) {
    return { error: jsonResponse({ error: 'Chỉ Quản lý hoặc Quản trị viên mới được quét ảnh OCR báo cáo.' }, 403) };
  }
  const cleanB64 = String(image_base64 || '').replace(/^data:image\/[a-zA-Z0-9.+-]+;base64,/, '').trim();
  if (!cleanB64 || cleanB64.length > 10 * 1024 * 1024) {
    return { error: jsonResponse({ error: 'Dữ liệu ảnh quét OCR trống hoặc vượt quá giới hạn cho phép.' }, 400) };
  }

  const ctx = await ensureTenantOwnerAndStores(env, user, store_id);
  const rawStore = await env.DB.prepare('SELECT cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1')
    .bind(ctx.activeStore.id, ctx.activeStore.owner_user_id)
    .first();
  const caiDat = safeJsonParse(rawStore?.cai_dat, {}) || {};
  const keys = await resolveGeminiApiKeys(env, caiDat, ctx.activeStore.owner_user_id);

  if (!keys.length) {
    return {
      error: jsonResponse(
        { error: 'Chưa cấu hình Gemini API Key cho siêu thị này. Hãy vào mục "LINE Bot, Fanpage & ST" → Cài đặt Siêu thị để nhập Gemini API Key.' },
        400
      ),
    };
  }

  const isSafeModelName = (m) => /^[a-z0-9._-]{3,80}$/i.test(String(m || '').trim());
  const reqM = isSafeModelName(requestedModel) ? String(requestedModel).trim() : '';
  const savedM = isSafeModelName(caiDat.geminiModel) ? String(caiDat.geminiModel).trim() : '';
  const baseModels = [
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
    'gemini-3.5-flash',
    'gemini-3.7-flash',
    'gemini-3.8-flash',
    'gemini-3.1-flash-lite-preview',
    'gemini-3-flash-preview',
    'gemini-flash-lite-latest',
    'gemini-flash-latest',
  ];
  const initialModels = [];
  for (const m of [reqM && reqM !== 'auto' ? reqM : '', savedM && !/2\.5|2\.0|1\.5/i.test(savedM) ? savedM : '', ...baseModels]) {
    if (m && isSafeModelName(m) && !initialModels.includes(m)) initialModels.push(m);
  }

  let lastErr = 'Không đọc được kết quả JSON từ ảnh.';
  let sawQuota429 = false;
  for (const key of keys) {
    const tried = new Set();
    let queue = [...initialModels];
    let discovered = false;

    for (let qi = 0; qi < queue.length; qi++) {
      const model = queue[qi];
      if (!model || !isSafeModelName(model) || tried.has(model)) continue;
      tried.add(model);

      const isGemini3 = /^gemini-3/i.test(model);
      const genCfg = {
        temperature: 0,
        maxOutputTokens: 32768,
        responseMimeType: 'application/json',
        ...(isGemini3 ? { thinkingConfig: { thinkingLevel: 'minimal' } } : {}),
      };
      try {
        let res = await fetch(
          `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
          {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': key,
            },
            body: JSON.stringify({
              contents: [
                {
                  parts: [
                    { text: buildWebOcrPrompt(che_do) },
                    { inlineData: { mimeType: mime_type || 'image/jpeg', data: cleanB64 } },
                  ],
                },
              ],
              generationConfig: genCfg,
            }),
          }
        );
        // Nếu model không hỗ trợ thinkingConfig (HTTP 400), thử lại 1 lần không kèm thinkingConfig
        if (res.status === 400 && genCfg.thinkingConfig) {
          const { thinkingConfig, ...plainCfg } = genCfg;
          res = await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
            {
              method: 'POST',
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': key,
              },
              body: JSON.stringify({
                contents: [
                  {
                    parts: [
                      { text: buildWebOcrPrompt(che_do) },
                      { inlineData: { mimeType: mime_type || 'image/jpeg', data: cleanB64 } },
                    ],
                  },
                ],
                generationConfig: plainCfg,
              }),
            }
          );
        }
        if (!res.ok) {
          const errBody = await res.json().catch(() => null);
          const errDetail = errBody?.error?.message ? ` (${String(errBody.error.message).slice(0, 140)})` : '';
          lastErr = `${model}: HTTP ${res.status}${errDetail}`;
          if (res.status === 429) sawQuota429 = true;
          // Nếu lỗi API Key không hợp lệ (401/403/API_KEY_INVALID), chuyển sang key tiếp theo ngay
          if (res.status === 401 || res.status === 403 || /API_KEY_INVALID|API key not valid/i.test(errDetail)) {
            break;
          }
          // Nếu gặp 404, tự động gọi ListModels 1 lần để lấy danh sách model Flash đang sống thực tế của chính key này
          if (res.status === 404 && !discovered) {
            discovered = true;
            const liveModels = await discoverLiveGeminiFlashModels(key);
            for (const lm of liveModels) {
              if (isSafeModelName(lm) && !tried.has(lm) && !queue.includes(lm)) queue.push(lm);
            }
          }
          continue;
        }
        const raw = await res.json().catch(() => null);
        const parsed = extractGeminiJson(raw);
        if (parsed && typeof parsed === 'object') {
          return { data: { ok: true, model, result: parsed } };
        }
      } catch (e) {
        lastErr = `${model}: ${e?.message || 'Lỗi kết nối Gemini API.'}`;
      }
    }
  }
  if (sawQuota429) {
    return {
      error: jsonResponse(
        {
          error:
            'Gemini API đang chạm giới hạn tần suất (HTTP 429). Vui lòng thử lại sau ít phút hoặc dùng chế độ quét ảnh nền qua VPS.',
        },
        429
      ),
    };
  }
  return { error: jsonResponse({ error: `Quét ảnh OCR thất bại: ${lastErr}` }, 502) };
}
