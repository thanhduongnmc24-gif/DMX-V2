// Thư viện quản lý kho sản phẩm Điện Máy Xanh lưu trên Cloudflare D1
// Hỗ trợ tìm kiếm siêu nhanh (~30-60ms) và tự động fallback sang web ĐMX khi đang đồng bộ hoặc chưa có mã.

export const DMX_WEB_ORIGIN = 'https://www.dienmayxanh.com';

export const DMX_CATALOG_CATEGORIES = [
  {
    id: 'tivi',
    label: 'Tivi',
    paths: [
      '/tivi',
      '/tivi-samsung',
      '/tivi-lg',
      '/tivi-sony',
      '/tivi-tcl',
      '/tivi-casper',
      '/tivi-hisense',
      '/tivi-xiaomi',
      '/tivi-aqua',
      '/tivi-coocaa',
    ],
  },
  {
    id: 'tu-lanh',
    label: 'Tủ lạnh',
    paths: [
      '/tu-lanh',
      '/tu-lanh-samsung',
      '/tu-lanh-panasonic',
      '/tu-lanh-toshiba',
      '/tu-lanh-aqua',
      '/tu-lanh-lg',
      '/tu-lanh-sharp',
      '/tu-lanh-electrolux',
      '/tu-lanh-hitachi',
      '/tu-lanh-beko',
      '/tu-lanh-casper',
      '/tu-lanh-funiki',
      '/tu-lanh-hisense',
      '/tu-lanh-ngan-da-duoi',
      '/tu-lanh-side-by-side',
      '/tu-lanh-nhieu-cua',
    ],
  },
  {
    id: 'may-lanh',
    label: 'Điều hòa',
    paths: [
      '/may-lanh',
      '/may-lanh-daikin',
      '/may-lanh-panasonic',
      '/may-lanh-lg',
      '/may-lanh-samsung',
      '/may-lanh-casper',
      '/may-lanh-aqua',
      '/may-lanh-toshiba',
      '/may-lanh-sharp',
      '/may-lanh-gree',
      '/may-lanh-funiki',
    ],
  },
  {
    id: 'may-giat',
    label: 'Máy giặt',
    paths: [
      '/may-giat',
      '/may-giat-lg',
      '/may-giat-electrolux',
      '/may-giat-samsung',
      '/may-giat-toshiba',
      '/may-giat-aqua',
      '/may-giat-panasonic',
      '/may-giat-sharp',
      '/may-giat-casper',
      '/may-giat-beko',
      '/may-giat-hisense',
    ],
  },
  {
    id: 'dien-thoai',
    label: 'Điện thoại',
    paths: [
      '/dien-thoai',
      '/dtdd-apple-iphone',
      '/dtdd-samsung',
      '/dtdd-oppo',
      '/dtdd-xiaomi',
      '/dtdd-vivo',
      '/dtdd-realme',
      '/dtdd-honor',
      '/dtdd-tecno',
    ],
  },
  {
    id: 'laptop',
    label: 'Laptop',
    paths: [
      '/laptop',
      '/laptop-apple-macbook',
      '/laptop-asus',
      '/laptop-hp',
      '/laptop-lenovo',
      '/laptop-acer',
      '/laptop-dell',
      '/laptop-msi',
      '/laptop-gigabyte',
    ],
  },
  {
    id: 'gia-dung',
    label: 'Gia dụng',
    paths: [
      '/noi-com-dien',
      '/bep-tu',
      '/quat',
      '/may-hut-bui',
      '/noi-chien-khong-dau',
      '/may-ep-trai-cay',
      '/may-xay-sinh-to',
      '/binh-dun-sieu-toc',
      '/lo-vi-song',
      '/ban-ui',
      '/may-say-toc',
      '/may-loc-khong-khi',
    ],
  },
  {
    id: 'may-loc-nuoc',
    label: 'Máy lọc nước',
    paths: [
      '/may-loc-nuoc',
      '/may-loc-nuoc-karofi',
      '/may-loc-nuoc-kangaroo',
      '/may-loc-nuoc-sunhouse',
      '/may-loc-nuoc-hoa-phat',
      '/may-loc-nuoc-mutosi',
      '/may-loc-nuoc-aosmith',
    ],
  },
  {
    id: 'loa-am-thanh',
    label: 'Loa âm thanh',
    paths: [
      '/dan-loa-dvd',
      '/loa-keo',
      '/loa-bluetooth',
      '/loa-thanh-soundbar',
      '/loa-vi-tinh',
      '/micro',
    ],
  },
  {
    id: 'dong-ho-thong-minh',
    label: 'Đồng hồ',
    paths: [
      '/dong-ho-thong-minh',
      '/dong-ho-thong-minh-apple',
      '/dong-ho-thong-minh-samsung',
      '/dong-ho-thong-minh-huawei',
      '/dong-ho-thong-minh-xiaomi',
      '/dong-ho-thong-minh-garmin',
      '/dong-ho-thong-minh-amazfit',
    ],
  },
];

export function normalizeSearchText(input) {
  return String(input || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/đ/g, 'd')
    .replace(/Đ/g, 'd')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

export function buildProductId(item) {
  const url = String(item?.url || '').trim().toLowerCase();
  if (url) {
    const clean = url.replace(/^https?:\/\/[^/]+/, '').split('?')[0].split('#')[0];
    if (clean && clean !== '/') return clean.slice(0, 180);
  }
  const norm = normalizeSearchText(item?.name || '');
  return `name:${norm.slice(0, 160)}`;
}

let catalogSchemaEnsured = false;

export async function ensureCatalogSchema(db) {
  if (!db || catalogSchemaEnsured) return;
  await db.batch([
    db.prepare(`
      CREATE TABLE IF NOT EXISTS dmx_product_catalog (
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
      )
    `),
    db.prepare(`
      CREATE TABLE IF NOT EXISTS dmx_catalog_sync_state (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        status TEXT NOT NULL DEFAULT 'idle',
        message TEXT NOT NULL DEFAULT '',
        updated_at INTEGER NOT NULL DEFAULT 0
      )
    `),
    db.prepare('CREATE INDEX IF NOT EXISTS idx_dmx_catalog_norm ON dmx_product_catalog(search_norm)'),
    db.prepare('CREATE INDEX IF NOT EXISTS idx_dmx_catalog_cat ON dmx_product_catalog(category_id)'),
    db.prepare("DELETE FROM dmx_product_catalog WHERE name LIKE '%&#%' OR (price > 10000000 AND price % 100 = 20) OR (old_price > 10000000 AND old_price % 100 = 20)"),
  ]);
  catalogSchemaEnsured = true;
}

export async function getCatalogSyncState(db) {
  if (!db) return { status: 'idle', message: '', updated_at: 0 };
  await ensureCatalogSchema(db);
  const row = await db
    .prepare('SELECT status, message, updated_at FROM dmx_catalog_sync_state WHERE id = 1')
    .first();
  if (!row) return { status: 'idle', message: '', updated_at: 0 };
  const rawStatus = String(row.status || 'idle');
  const updatedAt = Number(row.updated_at || 0);
  // Tự nhả trạng thái running nếu quá 3 phút không có đợt cập nhật mới (tránh treo khi đóng/refresh trang giữa chừng)
  const isStaleRunning = rawStatus === 'running' && Date.now() - updatedAt > 3 * 60 * 1000;
  return {
    status: isStaleRunning ? 'idle' : rawStatus,
    message: isStaleRunning ? '' : String(row.message || ''),
    updated_at: updatedAt,
  };
}

export async function setCatalogSyncState(db, { status = 'idle', message = '' } = {}) {
  if (!db) return;
  await ensureCatalogSchema(db);
  const now = Date.now();
  await db
    .prepare(`
      INSERT INTO dmx_catalog_sync_state (id, status, message, updated_at)
      VALUES (1, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        status = excluded.status,
        message = excluded.message,
        updated_at = excluded.updated_at
    `)
    .bind(String(status || 'idle'), String(message || ''), now)
    .run();
}

export async function upsertCatalogProducts(db, products, categoryId = '') {
  if (!db || !Array.isArray(products) || products.length === 0) return 0;
  await ensureCatalogSchema(db);

  const now = Date.now();
  const dedup = new Map();
  for (const raw of products) {
    const name = String(raw?.name || '').trim();
    if (!name) continue;
    const id = buildProductId(raw);
    const searchNorm = normalizeSearchText(`${name} ${raw?.url || ''}`);
    if (!searchNorm) continue;
    dedup.set(id, {
      id,
      category_id: String(raw?.categoryId || categoryId || '').trim(),
      name,
      search_norm: searchNorm,
      price: Math.max(0, Math.round(Number(raw?.price || 0) || 0)),
      old_price: Math.max(0, Math.round(Number(raw?.oldPrice || raw?.old_price || 0) || 0)),
      promo: String(raw?.promo || '').trim().slice(0, 220),
      image_url: String(raw?.imageUrl || raw?.image_url || '').trim(),
      url: String(raw?.url || '').trim(),
    });
  }

  const rows = Array.from(dedup.values());
  if (rows.length === 0) return 0;

  const stmt = db.prepare(`
    INSERT INTO dmx_product_catalog (id, category_id, name, search_norm, price, old_price, promo, image_url, url, updated_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(id) DO UPDATE SET
      category_id = CASE WHEN excluded.category_id != '' THEN excluded.category_id ELSE dmx_product_catalog.category_id END,
      name = excluded.name,
      search_norm = excluded.search_norm,
      price = CASE WHEN excluded.price > 0 THEN excluded.price ELSE dmx_product_catalog.price END,
      old_price = CASE WHEN excluded.old_price > 0 THEN excluded.old_price ELSE dmx_product_catalog.old_price END,
      promo = CASE WHEN excluded.promo != '' THEN excluded.promo ELSE dmx_product_catalog.promo END,
      image_url = CASE WHEN excluded.image_url != '' THEN excluded.image_url ELSE dmx_product_catalog.image_url END,
      url = CASE WHEN excluded.url != '' THEN excluded.url ELSE dmx_product_catalog.url END,
      updated_at = excluded.updated_at
  `);

  const CHUNK = 40;
  for (let i = 0; i < rows.length; i += CHUNK) {
    const batch = rows.slice(i, i + CHUNK).map((r) =>
      stmt.bind(r.id, r.category_id, r.name, r.search_norm, r.price, r.old_price, r.promo, r.image_url, r.url, now)
    );
    await db.batch(batch);
  }
  return rows.length;
}

export async function searchCatalogDb(db, query, limit = 5) {
  if (!db) return [];
  await ensureCatalogSchema(db);
  const norm = normalizeSearchText(query);
  if (!norm) return [];

  const tokens = norm.split(/\s+/).filter(Boolean).slice(0, 6);
  if (tokens.length === 0) return [];

  const whereClauses = tokens.map(() => 'search_norm LIKE ?').join(' AND ');
  const binds = tokens.map((t) => `%${t}%`);
  const fetchLimit = Math.max(limit * 4, 20);

  const sql = `
    SELECT id, category_id, name, search_norm, price, old_price, promo, image_url, url, updated_at
    FROM dmx_product_catalog
    WHERE ${whereClauses}
    ORDER BY
      CASE WHEN price > 0 THEN 0 ELSE 1 END ASC,
      updated_at DESC
    LIMIT ?
  `;

  const res = await db.prepare(sql).bind(...binds, fetchLimit).all();
  const list = Array.isArray(res?.results) ? res.results : [];

  // Chấm điểm ưu tiên khớp sát cụm từ hoặc khớp từ đầu
  const scored = list.map((r) => {
    let score = 0;
    const sn = String(r.search_norm || '');
    if (sn.includes(norm)) score += 50;
    if (sn.startsWith(norm)) score += 30;
    if (Number(r.price) > 0) score += 10;
    score -= Math.min(20, Math.floor(sn.length / 10));
    return { row: r, score };
  });
  scored.sort((a, b) => b.score - a.score);

  return scored.slice(0, limit).map(({ row }) => ({
    name: row.name,
    price: Number(row.price || 0),
    oldPrice: Number(row.old_price || 0),
    promo: row.promo || '',
    imageUrl: row.image_url || '',
    url: row.url || '',
    categoryId: row.category_id || '',
    source: 'catalog',
  }));
}

export async function getCatalogSummary(db) {
  if (!db) return { total_products: 0, by_category: {} };
  await ensureCatalogSchema(db);
  const totalRow = await db.prepare('SELECT COUNT(*) AS cnt FROM dmx_product_catalog').first();
  const catRows = await db
    .prepare('SELECT category_id, COUNT(*) AS cnt, MAX(updated_at) AS last_at FROM dmx_product_catalog GROUP BY category_id')
    .all();
  const byCategory = {};
  for (const r of Array.isArray(catRows?.results) ? catRows.results : []) {
    const cid = String(r.category_id || '').trim() || 'other';
    byCategory[cid] = { count: Number(r.cnt || 0), updated_at: Number(r.last_at || 0) };
  }
  return {
    total_products: Number(totalRow?.cnt || 0),
    by_category: byCategory,
  };
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function fetchDmxPageHtmlOnce(urlPath, timeoutMs = 7500) {
  const url = urlPath.startsWith('http') ? urlPath : `${DMX_WEB_ORIGIN}${urlPath}`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(url, {
      signal: controller.signal,
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
        Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'vi-VN,vi;q=0.9,en-US;q=0.8',
      },
    });
    if (!res.ok) return '';
    return await res.text();
  } catch {
    return '';
  } finally {
    clearTimeout(timer);
  }
}

async function fetchDmxPageHtml(urlPath, timeoutMs = 7500) {
  let html = await fetchDmxPageHtmlOnce(urlPath, timeoutMs);
  if (!html) {
    await sleep(1200);
    html = await fetchDmxPageHtmlOnce(urlPath, timeoutMs);
  }
  return html;
}

export async function syncCategoryLiveFromDmx(
  db,
  categoryId,
  parseDmxSearchHtml,
  { offset = 0, batchSize = 4 } = {}
) {
  const cat = DMX_CATALOG_CATEGORIES.find((c) => c.id === categoryId);
  if (!cat) {
    throw new Error(`Ngành hàng không hợp lệ: ${categoryId}`);
  }
  const safeOffset = Math.max(0, Math.floor(Number(offset) || 0));
  const safeBatch = Math.max(1, Math.min(6, Math.floor(Number(batchSize) || 4)));
  const slicePaths = cat.paths.slice(safeOffset, safeOffset + safeBatch);

  const collected = [];
  for (let i = 0; i < slicePaths.length; i++) {
    if (i > 0) await sleep(750);
    const html = await fetchDmxPageHtml(slicePaths[i], 7500);
    if (!html) continue;
    const parsed = parseDmxSearchHtml(html, 120);
    for (const item of parsed) {
      collected.push({ ...item, categoryId: cat.id });
    }
  }
  const saved = await upsertCatalogProducts(db, collected, cat.id);
  const nextOffset = safeOffset + slicePaths.length;
  const done = nextOffset >= cat.paths.length;
  return {
    category: cat,
    fetched: collected.length,
    saved,
    offset: safeOffset,
    nextOffset,
    totalPaths: cat.paths.length,
    done,
  };
}
