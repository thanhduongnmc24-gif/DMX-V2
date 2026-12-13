import { jsonResponse, requireStaff } from '../../_lib/auth.js';
import { getCatalogSyncState, searchCatalogDb, upsertCatalogProducts } from '../../_lib/dmx-catalog.js';

const DMX_WEB_ORIGIN = 'https://www.dienmayxanh.com';
const DMX_SEARCH_CACHE_TTL_SEC = 1800; // 30 phút

function decodeHtmlEntities(str) {
  return String(str || '')
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#x27;|&#39;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&nbsp;/g, ' ')
    .replace(/&#x([0-9a-fA-F]+);/gi, (_, h) => {
      const code = parseInt(h, 16);
      return Number.isFinite(code) ? String.fromCharCode(code) : '';
    })
    .replace(/&#(\d+);/g, (_, n) => {
      const code = Number(n);
      return Number.isFinite(code) ? String.fromCharCode(code) : '';
    })
    .replace(/\s+/g, ' ')
    .trim();
}

function stripHtmlTags(str) {
  return decodeHtmlEntities(String(str || '').replace(/<[^>]+>/g, ' '));
}

function parseVndNumber(raw) {
  const text = decodeHtmlEntities(raw);
  const match = text.match(/\d{1,3}(?:[.,]\d{3})+|\d{5,}/);
  if (!match) return 0;
  const digits = match[0].replace(/\D/g, '');
  if (!digits) return 0;
  const n = Number(digits);
  return Number.isFinite(n) && n > 0 ? n : 0;
}

function normalizeUrl(href) {
  const h = String(href || '').trim();
  if (!h) return '';
  if (h.startsWith('http://') || h.startsWith('https://')) return h;
  if (h.startsWith('//')) return `https:${h}`;
  return `${DMX_WEB_ORIGIN}${h.startsWith('/') ? h : '/' + h}`;
}

function normalizeImgUrl(src) {
  const s = String(src || '').trim();
  if (!s) return '';
  if (s.startsWith('http://') || s.startsWith('https://')) return s;
  if (s.startsWith('//')) return `https:${s}`;
  return '';
}

/**
 * Parse kết quả từ endpoint gợi ý nhanh `/aj/Common/SuggestSearch?key=...`
 * (trả về HTML <li>... hoặc JSON array tùy phiên bản web DMX).
 */
export function parseDmxSuggestHtml(rawText, limit = 5) {
  const text = String(rawText || '').trim();
  if (!text) return [];

  // Trường hợp JSON
  if (text.startsWith('[') || text.startsWith('{')) {
    try {
      const parsed = JSON.parse(text);
      const list = Array.isArray(parsed)
        ? parsed
        : Array.isArray(parsed?.products)
        ? parsed.products
        : Array.isArray(parsed?.data)
        ? parsed.data
        : [];
      const out = [];
      for (const item of list) {
        if (!item || typeof item !== 'object') continue;
        const name = decodeHtmlEntities(item.name || item.productName || item.title || '').slice(0, 140);
        const price = parseVndNumber(item.price ?? item.salePrice ?? item.currentPrice);
        const oldPrice = parseVndNumber(item.oldPrice ?? item.originalPrice ?? item.listPrice) || price;
        if (!name) continue;
        out.push({
          name,
          price,
          oldPrice: oldPrice >= price ? oldPrice : price,
          promo: decodeHtmlEntities(item.promo || item.gift || item.promotion || '').slice(0, 120),
          imageUrl: normalizeImgUrl(item.image || item.imageUrl || item.avatar || ''),
          url: normalizeUrl(item.url || item.href || ''),
        });
        if (out.length >= limit) break;
      }
      if (out.length > 0) return out;
    } catch {
      // fallback HTML parsing
    }
  }

  // Trường hợp HTML <li>...</li>
  const products = [];
  const seen = new Set();
  const liRegex = /<li\b[^>]*>([\s\S]*?)<\/li>/gi;
  let m;
  while ((m = liRegex.exec(text)) !== null) {
    const chunk = m[1];
    const hrefMatch = chunk.match(/href="([^"]+)"/i);
    if (!hrefMatch) continue;
    const href = hrefMatch[1];
    // Bỏ qua các mục tiêu đề / gợi ý từ khóa không phải sản phẩm
    if (!href || href.startsWith('javascript:') || href.includes('/tim-kiem') || href === '#') continue;

    const h3Match = chunk.match(/<h3[^>]*>([\s\S]*?)<\/h3>/i);
    const titleMatch = chunk.match(/(?:aria-label|title|alt)="([^"]{3,160})"/i);
    const name = stripHtmlTags(h3Match ? h3Match[1] : titleMatch ? titleMatch[1] : '').slice(0, 140);
    if (!name || name.length < 3) continue;

    const priceMatch =
      chunk.match(/<strong[^>]*class="[^"]*price[^"]*"[^>]*>([\s\S]*?)<\/strong>/i) ||
      chunk.match(/<strong[^>]*>([\d.\s]+(?:đ|₫))<\/strong>/i) ||
      chunk.match(/([\d.]{5,}(?:đ|₫))/i);
    const price = priceMatch ? parseVndNumber(priceMatch[1]) : 0;
    if (price <= 0) continue;

    const oldMatch =
      chunk.match(/<span[^>]*class="[^"]*(?:price-old|old)[^"]*"[^>]*>([\s\S]*?)<\/span>/i) ||
      chunk.match(/<del[^>]*>([\s\S]*?)<\/del>/i) ||
      chunk.match(/<p[^>]*class="[^"]*price-old[^"]*"[^>]*>([\s\S]*?)<\/p>/i);
    const oldPrice = oldMatch ? parseVndNumber(oldMatch[1]) : 0;

    const giftMatch =
      chunk.match(/Quà\s+([\d.]+(?:đ|₫))/i) ||
      chunk.match(/class="[^"]*(?:gift|promo|item-gift)[^"]*"[^>]*>([\s\S]*?)<\/(?:p|div|span)>/i);
    let promo = '';
    if (giftMatch) {
      promo = giftMatch[0].toLowerCase().startsWith('quà')
        ? `Quà ${giftMatch[1]}`
        : stripHtmlTags(giftMatch[1]).slice(0, 100);
    }

    const imgMatch =
      chunk.match(/(?:data-src|src)="(https?:\/\/cdn(?:v2)?\.tgdd\.vn\/[^"]+)"/i) ||
      chunk.match(/(?:data-src|src)="(\/\/cdn(?:v2)?\.tgdd\.vn\/[^"]+)"/i);

    const key = name.toLowerCase();
    if (seen.has(key)) continue;
    seen.add(key);

    products.push({
      name,
      price,
      oldPrice: oldPrice >= price ? oldPrice : price,
      promo,
      imageUrl: imgMatch ? normalizeImgUrl(imgMatch[1]) : '',
      url: normalizeUrl(href),
    });

    if (products.length >= limit) break;
  }

  return products;
}

/**
 * Parse kết quả từ trang tìm kiếm SSR `/tim-kiem?key=...`
 * Hỗ trợ cả giao diện Next.js mới (`<a class="-m-10px relative"`) lẫn giao diện cổ điển (`<li class="item`).
 */
export function parseDmxSearchHtml(html, limit = 5) {
  const raw = String(html || '');
  if (!raw) return [];

  const products = [];
  const seen = new Set();

  // 1) Format Next.js SSR mới (đang chạy ổn định trên dienmayxanh.com)
  const parts = raw.split(/(?=<a class="-m-10px relative" href=")/);
  for (let i = 0; i < parts.length; i++) {
    if (!parts[i].startsWith('<a class="-m-10px relative"')) continue;
    const chunk = parts[i].slice(0, 5200);
    const hrefMatch = chunk.match(/href="(\/[^"]+)"/);
    const titleMatch = chunk.match(/aria-label="([^"]+)"/) || chunk.match(/title="([^"]+)"/);
    const priceMatch =
      chunk.match(/text-red-7[^>]*><span>([\d.]+(?:đ|₫|&#x20AB;))<\/span>/i) ||
      chunk.match(/text-red-7[^>]*>([\d.]+(?:đ|₫|&#x20AB;))</i) ||
      chunk.match(/<strong[^>]*>([\d.]+(?:\s*(?:đ|₫|&#x20AB;)))/i);
    if (!hrefMatch || !titleMatch || !priceMatch) continue;

    const relPath = hrefMatch[1];
    if (seen.has(relPath)) continue;
    seen.add(relPath);

    const price = parseVndNumber(priceMatch[1]);
    if (price <= 0) continue;

    const oldMatch = chunk.match(/<del[^>]*>([\d.]+(?:đ|₫|&#x20AB;))<\/del>/i);
    const oldPrice = oldMatch ? parseVndNumber(oldMatch[1]) : 0;
    const imgMatch = chunk.match(/https:\/\/cdn(?:v2)?\.tgdd\.vn\/[^"\s,]+?\.(?:jpg|jpeg|png|webp)/i);

    const promoParts = [];
    const giftMatch = chunk.match(/Quà\s+([\d.]+(?:đ|₫))/i);
    if (giftMatch) promoParts.push(`Quà ${giftMatch[1]}`);
    if (chunk.includes('Trả chậm 0%')) promoParts.push('Trả chậm 0%');

    products.push({
      name: decodeHtmlEntities(titleMatch[1]).slice(0, 140),
      price,
      oldPrice: oldPrice >= price ? oldPrice : price,
      promo: promoParts.join(' · ').slice(0, 120),
      imageUrl: imgMatch ? imgMatch[0] : '',
      url: normalizeUrl(relPath),
    });

    if (products.length >= limit) return products;
  }

  // 2) Fallback: Format cổ điển <li class="item ...">
  if (products.length < limit) {
    const liParts = raw.split(/(?=<li\s+class="item\b)/i);
    for (let i = 0; i < liParts.length; i++) {
      if (!/^<li\s+class="item\b/i.test(liParts[i])) continue;
      const chunk = liParts[i].slice(0, 5500);
      const hrefMatch = chunk.match(/href="(\/[^"]+)"/);
      const nameMatch =
        chunk.match(/data-name="([^"]+)"/i) ||
        chunk.match(/<h3[^>]*>([\s\S]*?)<\/h3>/i) ||
        chunk.match(/title="([^"]+)"/i);
      const priceMatch =
        chunk.match(/data-price="(\d+)"/i) ||
        chunk.match(/<strong[^>]*class="price"[^>]*>([\s\S]*?)<\/strong>/i);

      if (!nameMatch || !priceMatch) continue;
      const name = stripHtmlTags(nameMatch[1]).slice(0, 140);
      const price = parseVndNumber(priceMatch[1]);
      if (!name || price <= 0) continue;

      const dedupeKey = hrefMatch ? hrefMatch[1] : name.toLowerCase();
      if (seen.has(dedupeKey)) continue;
      seen.add(dedupeKey);

      const oldMatch =
        chunk.match(/<p[^>]*class="price-old[^"]*"[^>]*>([\s\S]*?)<\/p>/i) ||
        chunk.match(/<del[^>]*>([\s\S]*?)<\/del>/i);
      const oldPrice = oldMatch ? parseVndNumber(oldMatch[1]) : 0;

      const giftMatch =
        chunk.match(/<p[^>]*class="item-gift"[^>]*>([\s\S]*?)<\/p>/i) ||
        chunk.match(/Quà\s+([\d.]+(?:đ|₫))/i);
      const promo = giftMatch
        ? giftMatch[0].toLowerCase().startsWith('quà')
          ? `Quà ${giftMatch[1]}`
          : stripHtmlTags(giftMatch[1]).slice(0, 120)
        : '';

      const imgMatch =
        chunk.match(/(?:data-src|src)="(https?:\/\/cdn(?:v2)?\.tgdd\.vn\/[^"]+)"/i) ||
        chunk.match(/(?:data-src|src)="(\/\/cdn(?:v2)?\.tgdd\.vn\/[^"]+)"/i);

      products.push({
        name,
        price,
        oldPrice: oldPrice >= price ? oldPrice : price,
        promo,
        imageUrl: imgMatch ? normalizeImgUrl(imgMatch[1]) : '',
        url: hrefMatch ? normalizeUrl(hrefMatch[1]) : '',
      });

      if (products.length >= limit) break;
    }
  }

  return products;
}

async function fetchWithTimeout(url, headers, timeoutMs) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(url, { headers, signal: controller.signal });
    clearTimeout(timer);
    if (!res.ok) return '';
    return await res.text();
  } catch {
    clearTimeout(timer);
    return '';
  }
}

async function searchDienMayXanh(query, limit = 5, context = null) {
  const q = String(query || '').trim();
  if (q.length < 2) return [];

  const cacheKey = `https://dmx275-quote-search.internal/q?k=${encodeURIComponent(q.toLowerCase())}&l=${limit}`;
  const hasEdgeCache = typeof caches !== 'undefined' && caches?.default;

  if (hasEdgeCache) {
    try {
      const cached = await caches.default.match(cacheKey);
      if (cached) {
        const data = await cached.json();
        if (Array.isArray(data)) return data;
      }
    } catch {}
  }

  const baseHeaders = {
    'User-Agent':
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
    'Accept-Language': 'vi-VN,vi;q=0.9,en;q=0.8',
    Referer: `${DMX_WEB_ORIGIN}/`,
  };

  const encoded = encodeURIComponent(q);
  const merged = [];
  const seen = new Set();

  const pushUnique = (list) => {
    for (const item of list) {
      if (!item || !item.name) continue;
      const k = (item.url || item.name).toLowerCase();
      if (seen.has(k)) continue;
      seen.add(k);
      merged.push(item);
      if (merged.length >= limit) break;
    }
  };

  // Bước 1 (Fast-first): Gọi SuggestSearch trước (~200-400ms), có kết quả là trả về ngay
  const suggestRaw = await fetchWithTimeout(
    `${DMX_WEB_ORIGIN}/aj/Common/SuggestSearch?key=${encoded}`,
    { ...baseHeaders, Accept: 'text/html,application/json,*/*', 'X-Requested-With': 'XMLHttpRequest' },
    2800
  );
  if (suggestRaw) pushUnique(parseDmxSuggestHtml(suggestRaw, limit));

  // Chỉ fallback sang trang HTML /tim-kiem khi SuggestSearch không trả về kết quả
  if (merged.length === 0) {
    const searchHtml = await fetchWithTimeout(
      `${DMX_WEB_ORIGIN}/tim-kiem?key=${encoded}`,
      { ...baseHeaders, Accept: 'text/html,application/xhtml+xml' },
      4500
    );
    if (searchHtml) pushUnique(parseDmxSearchHtml(searchHtml, limit));
  }

  const results = merged.slice(0, limit).map((item) => ({ ...item, source: 'live' }));

  if (hasEdgeCache && results.length > 0) {
    const cachePut = caches.default
      .put(
        cacheKey,
        new Response(JSON.stringify(results), {
          headers: {
            'Content-Type': 'application/json; charset=utf-8',
            'Cache-Control': `public, max-age=${DMX_SEARCH_CACHE_TTL_SEC}`,
          },
        })
      )
      .catch(() => {});
    if (context?.waitUntil) {
      context.waitUntil(cachePut);
    }
  }

  return results;
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireStaff(request, env);
  if (auth.error) return auth.error;

  const url = new URL(request.url);
  const q = (url.searchParams.get('q') || '').trim();
  const mode = (url.searchParams.get('mode') || '').trim().toLowerCase();
  const limitRaw = Number(url.searchParams.get('limit') || 8);
  const limit = Math.max(1, Math.min(12, Number.isFinite(limitRaw) ? Math.floor(limitRaw) : 8));

  if (q.length < 2) {
    return jsonResponse({ query: q, products: [], source: 'empty' });
  }

  // Kiểm tra trạng thái đồng bộ: trong lúc Admin/VPS đang cập nhật kho, ưu tiên lấy trực tiếp từ ĐMX
  let isSyncRunning = false;
  if (env?.DB && mode !== 'live') {
    try {
      const syncState = await getCatalogSyncState(env.DB);
      const isFresh = Date.now() - (syncState.updated_at || 0) < 2.5 * 3600 * 1000;
      isSyncRunning = syncState.status === 'running' && isFresh;
    } catch {}
  }

  if (env?.DB && mode !== 'live' && !isSyncRunning) {
    try {
      const dbProducts = await searchCatalogDb(env.DB, q, limit);
      if (dbProducts.length > 0) {
        return jsonResponse({ query: q, products: dbProducts, source: 'catalog' });
      }
    } catch {}
  }

  const products = await searchDienMayXanh(q, limit, context);

  // Tự học vào kho D1 cho những lần tìm sau
  if (env?.DB && products.length > 0) {
    const savePromise = upsertCatalogProducts(env.DB, products, '').catch(() => {});
    if (context?.waitUntil) {
      context.waitUntil(savePromise);
    }
  }

  return jsonResponse({
    query: q,
    products,
    source: isSyncRunning ? 'live_during_sync' : 'live',
  });
}
