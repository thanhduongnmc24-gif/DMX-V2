// Thư viện quản lý mã Coupon (tự tạo bảng D1, phân tích văn bản dán từ clipboard, phân loại ngành hàng theo tenant)

export const DEFAULT_COUPON_CATEGORIES = [
  'Tivi / Loa',
  'Tủ lạnh',
  'Máy giặt / Máy sấy',
  'Gia dụng',
];

export const COUPON_CATEGORIES = DEFAULT_COUPON_CATEGORIES;
export const MAX_COUPON_CATEGORIES = 20;

export async function ensureCouponsTable(env) {
  await env.DB.prepare(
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
      UNIQUE(tenant_id, code),
      FOREIGN KEY (claimed_by) REFERENCES users(id) ON DELETE SET NULL
    )`
  ).run();

  await env.DB.prepare(
    'CREATE INDEX IF NOT EXISTS idx_coupons_tenant_lookup ON coupons(tenant_id, status, category, coupon_date, model)'
  ).run();
}

export async function ensureCouponSettingsTable(env) {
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

export async function getCouponCategories(env, tenantId) {
  try {
    await ensureCouponSettingsTable(env);
    const row = await env.DB.prepare(
      "SELECT value FROM app_settings WHERE tenant_id = ? AND key = 'coupon_categories'"
    )
      .bind(tenantId)
      .first();
    if (row && row.value) {
      const parsed = JSON.parse(row.value);
      if (Array.isArray(parsed) && parsed.length > 0) {
        const cleaned = [];
        const seen = new Set();
        for (const c of parsed) {
          const s = String(c || '').trim().replace(/\s+/g, ' ').slice(0, 60);
          if (!s) continue;
          const key = s.toLowerCase();
          if (seen.has(key)) continue;
          seen.add(key);
          cleaned.push(s);
          if (cleaned.length >= MAX_COUPON_CATEGORIES) break;
        }
        if (cleaned.length > 0) return cleaned;
      }
    }
  } catch {
    // fallback to defaults
  }
  return [...DEFAULT_COUPON_CATEGORIES];
}

export async function saveCouponCategories(env, tenantId, categories) {
  await ensureCouponSettingsTable(env);
  const now = Date.now();
  await env.DB.prepare(
    `INSERT INTO app_settings (tenant_id, key, value, updated_at)
     VALUES (?, 'coupon_categories', ?, ?)
     ON CONFLICT(tenant_id, key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
  )
    .bind(tenantId, JSON.stringify(categories), now)
    .run();
}

function normalizeVietnamese(str) {
  return String(str || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/đ/g, 'd');
}

export function detectCouponCategory(modelName, categories = DEFAULT_COUPON_CATEGORIES) {
  const cats =
    Array.isArray(categories) && categories.length > 0
      ? categories
      : DEFAULT_COUPON_CATEGORIES;
  const s = normalizeVietnamese(modelName);

  // Ưu tiên khớp tên ngành hàng mới thêm (VD: "Máy lọc nước", "Máy lạnh"...) nếu tên model chứa từ khóa của ngành hàng đó
  for (let i = 4; i < cats.length; i++) {
    const tokens = normalizeVietnamese(cats[i])
      .split(/[\/,\-]+/)
      .map((t) => t.trim())
      .filter((t) => t.length >= 3);
    if (tokens.some((tok) => s.includes(tok))) {
      return cats[i];
    }
  }

  if (/(tivi|\btv\b|qned|oled|qled|mini led|soundbar|\bloa\b|karaoke|amply)/.test(s)) {
    return cats[0] || DEFAULT_COUPON_CATEGORIES[0];
  }
  if (/(tu lanh|tu dong|tu mat|side by side|inverter.*lit)/.test(s)) {
    return cats[1] || cats[0] || DEFAULT_COUPON_CATEGORIES[1];
  }
  if (/(may giat|may say|giat say|long ngang|long dung)/.test(s)) {
    return cats[2] || cats[0] || DEFAULT_COUPON_CATEGORIES[2];
  }
  return cats[3] || cats[cats.length - 1] || DEFAULT_COUPON_CATEGORIES[3];
}

function pad2(n) {
  return String(n).padStart(2, '0');
}

function normalizeDateStr(raw) {
  const m = String(raw || '').match(/(\d{1,2})\/(\d{1,2})\/(\d{4})/);
  if (!m) return 'Không rõ ngày';
  return `${pad2(m[1])}/${pad2(m[2])}/${m[3]}`;
}

/**
 * Phân tích văn bản dán từ clipboard, ví dụ:
 * Ngày 27/11/2026 : Mã Coupon 1 - dùng cho Tivi Mini LED Samsung UA65M8XHA: DMX442F8FTMH6VG
 */
export function parseCouponClipboardText(
  rawText,
  forcedCategory = 'AUTO',
  categories = DEFAULT_COUPON_CATEGORIES
) {
  const cats =
    Array.isArray(categories) && categories.length > 0
      ? categories
      : DEFAULT_COUPON_CATEGORIES;
  const lines = String(rawText || '').split(/\r?\n/);
  const items = [];
  const seenCodes = new Set();
  let duplicateInText = 0;

  // Khớp dòng có dạng: Ngày DD/MM/YYYY : ... dùng cho <Model>: <Mã Coupon>
  const lineRegex =
    /Ngày\s+(\d{1,2}\/\d{1,2}\/\d{4})\s*[:\-]?\s*.*?(?:dùng\s+cho|cho)\s+(.+?)\s*:\s*([A-Za-z0-9_-]{6,})\s*$/i;

  for (const rawLine of lines) {
    const line = rawLine.trim();
    if (!line) continue;

    const match = line.match(lineRegex);
    if (!match) continue;

    const couponDate = normalizeDateStr(match[1]);
    const model = match[2].trim().replace(/\s+/g, ' ');
    const code = match[3].trim().toUpperCase();

    if (!model || !code) continue;
    if (seenCodes.has(code)) {
      duplicateInText += 1;
      continue;
    }
    seenCodes.add(code);

    const category =
      forcedCategory && forcedCategory !== 'AUTO' && cats.includes(forcedCategory)
        ? forcedCategory
        : detectCouponCategory(model, cats);

    items.push({
      category,
      coupon_date: couponDate,
      model,
      code,
    });
  }

  return { items, duplicateInText };
}
