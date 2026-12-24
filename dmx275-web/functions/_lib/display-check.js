import { DEFAULT_TENANT_ID } from './tenant.js';

const schemaCache = new WeakMap();

export async function ensureDisplayCheckSchema(env) {
  if (!env?.DB) return;
  if (schemaCache.get(env.DB)) return;

  const stmts = [
    `CREATE TABLE IF NOT EXISTS display_check_batches (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      title TEXT NOT NULL,
      source_filename TEXT NOT NULL DEFAULT '',
      total_items INTEGER NOT NULL DEFAULT 0,
      total_qty INTEGER NOT NULL DEFAULT 0,
      items_json TEXT NOT NULL DEFAULT '[]',
      is_active INTEGER NOT NULL DEFAULT 1,
      uploaded_by INTEGER,
      uploaded_by_name TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS display_check_records (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      batch_id INTEGER NOT NULL,
      product_code TEXT NOT NULL,
      product_name TEXT NOT NULL DEFAULT '',
      raw_qr TEXT NOT NULL DEFAULT '',
      scanned_qty INTEGER NOT NULL DEFAULT 1,
      scanned_by INTEGER,
      scanned_by_name TEXT NOT NULL DEFAULT '',
      scanned_at INTEGER NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      UNIQUE(tenant_id, batch_id, product_code)
    )`,
    `CREATE TABLE IF NOT EXISTS display_check_history (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      batch_id INTEGER NOT NULL,
      product_code TEXT NOT NULL,
      product_name TEXT NOT NULL DEFAULT '',
      raw_qr TEXT NOT NULL DEFAULT '',
      status TEXT NOT NULL DEFAULT 'displayed',
      actor_id INTEGER,
      actor_name TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL
    )`,
    'CREATE INDEX IF NOT EXISTS idx_dc_batches_tenant ON display_check_batches(tenant_id, is_active DESC, created_at DESC)',
    'CREATE INDEX IF NOT EXISTS idx_dc_records_batch ON display_check_records(tenant_id, batch_id)',
    'CREATE INDEX IF NOT EXISTS idx_dc_history_batch ON display_check_history(tenant_id, batch_id, created_at DESC, id DESC)',
  ];

  for (const sql of stmts) {
    await env.DB.prepare(sql).run().catch(() => {});
  }
  // Safe zero-downtime column upgrade for existing D1 tables
  try {
    const { results: cols } = await env.DB.prepare('PRAGMA table_info(display_check_records)').all();
    const names = new Set((cols || []).map((c) => c.name));
    if (names.size > 0 && !names.has('scanned_qty')) {
      await env.DB.prepare('ALTER TABLE display_check_records ADD COLUMN scanned_qty INTEGER NOT NULL DEFAULT 1').run().catch(() => {});
    }
  } catch {
    // ignore on minimal mock DB
  }
  schemaCache.set(env.DB, true);
}

export function normalizeHeaderVi(raw) {
  return String(raw || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/đ/g, 'd')
    .replace(/Đ/g, 'd')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

export function normalizeProductCode(raw) {
  let s = String(raw ?? '').trim();
  if (!s) return '';
  // Handle Excel float formatting like "4844153000240.0"
  if (/^\d+\.0+$/.test(s)) {
    s = s.replace(/\.0+$/, '');
  }
  // Remove internal whitespace around pure digits
  if (/^[\d\s]+$/.test(s)) {
    s = s.replace(/\s+/g, '');
  }
  return s.toUpperCase().slice(0, 64);
}

/**
 * Parse raw inventory items from uploaded Excel/CSV objects OR 2D rows array.
 * Handles formats like `| 0 | Mã sản phẩm | Tên sản phẩm | Số lượng |` cleanly.
 */
export function normalizeInventoryItems(inputItems) {
  if (!Array.isArray(inputItems)) return [];
  const map = new Map();
  for (const raw of inputItems) {
    if (!raw || typeof raw !== 'object') continue;
    const code = normalizeProductCode(raw.code ?? raw.ma_sp ?? raw['Mã sản phẩm'] ?? '');
    if (!code) continue;
    const name = String(raw.name ?? raw.ten_sp ?? raw['Tên sản phẩm'] ?? '').replace(/\s+/g, ' ').trim();
    const rawQty = Number(String(raw.qty ?? raw.so_luong ?? raw['Số lượng'] ?? 1).replace(/,/g, '.'));
    const qty = Number.isFinite(rawQty) && rawQty >= 0 ? rawQty : 1;

    if (map.has(code)) {
      const existing = map.get(code);
      existing.qty += qty;
      if (!existing.name && name) existing.name = name;
    } else {
      map.set(code, { code, name: name || code, qty });
    }
  }
  return Array.from(map.values());
}

/**
 * Smart QR / barcode matcher for ĐMX yellow price tags.
 * Matches exact code, stripped leading zeros, embedded 8-20 digit codes, or URL query params.
 */
export function matchScannedCode(rawQr, itemsByCode) {
  const raw = String(rawQr || '').trim();
  if (!raw) return { matched: false, code: '', item: null };

  const candidates = [];
  const push = (val) => {
    const c = normalizeProductCode(val);
    if (c && !candidates.includes(c)) candidates.push(c);
  };

  push(raw);

  // If QR is a URL or structured string, extract numeric product codes (ĐMX barcodes are usually 12-13 digits)
  const digitRuns = raw.match(/\d{8,20}/g) || [];
  for (const d of digitRuns) push(d);

  // Also check whitespace / delimiter separated tokens
  for (const tok of raw.split(/[\s,;:|/?&=]+/)) {
    if (tok.length >= 6) push(tok);
  }

  for (const cand of candidates) {
    if (itemsByCode.has(cand)) {
      return { matched: true, code: cand, item: itemsByCode.get(cand) };
    }
  }

  // Fallback: compare ignoring leading zeros for pure-digit codes
  const normalizedNoZero = new Map();
  for (const [k, v] of itemsByCode.entries()) {
    if (/^\d+$/.test(k)) {
      normalizedNoZero.set(k.replace(/^0+/, '') || '0', v);
    }
  }
  for (const cand of candidates) {
    if (/^\d+$/.test(cand)) {
      const key = cand.replace(/^0+/, '') || '0';
      if (normalizedNoZero.has(key)) {
        const hit = normalizedNoZero.get(key);
        return { matched: true, code: hit.code, item: hit };
      }
    }
  }

  // Fallback display code when unmatched
  const preferred = digitRuns.sort((a, b) => Math.abs(a.length - 13) - Math.abs(b.length - 13))[0] || candidates[0] || raw.slice(0, 64);
  return { matched: false, code: normalizeProductCode(preferred) || raw.slice(0, 64), item: null };
}

export function safeParseItemsJson(raw) {
  try {
    const arr = JSON.parse(String(raw || '[]'));
    return Array.isArray(arr) ? arr : [];
  } catch {
    return [];
  }
}

export function isManagerOrAdminUser(user) {
  return Boolean(user && (user.role === 'admin' || user.role === 'manager'));
}
