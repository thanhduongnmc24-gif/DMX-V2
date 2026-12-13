const DMX_WEB_ORIGIN = "https://www.dienmayxanh.com";
const WEB_URL = String(process.env.DMX275_WEB_URL || "https://dmx275.pages.dev").replace(/\/+$/, "");
const SYNC_SECRET = String(process.env.DMX275_SYNC_SECRET || "").trim();
const DELAY_BASE_MS = Math.max(3000, Number(process.env.DMX_CATALOG_DELAY_MS || 12000) || 12000);
const MAX_PAGES_PER_PATH = Math.max(1, Number(process.env.DMX_CATALOG_MAX_PAGES || 12) || 12);

function decodeHtmlEntities(str) {
  return String(str || "")
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"')
    .replace(/&#x27;|&#39;/g, "'")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&nbsp;/g, " ")
    .replace(/&#x([0-9a-fA-F]+);/gi, (_, h) => {
      const code = parseInt(h, 16);
      return Number.isFinite(code) ? String.fromCharCode(code) : "";
    })
    .replace(/&#(\d+);/g, (_, n) => {
      const code = Number(n);
      return Number.isFinite(code) ? String.fromCharCode(code) : "";
    })
    .replace(/\s+/g, " ")
    .trim();
}

function stripHtmlTags(str) {
  return decodeHtmlEntities(String(str || "").replace(/<[^>]+>/g, " "));
}

function parseVndNumber(raw) {
  const text = decodeHtmlEntities(raw);
  const match = text.match(/\d{1,3}(?:[.,]\d{3})+|\d{5,}/);
  if (!match) return 0;
  const digits = match[0].replace(/\D/g, "");
  if (!digits) return 0;
  const n = Number(digits);
  return Number.isFinite(n) && n > 0 ? n : 0;
}

function normalizeUrl(href) {
  const h = String(href || "").trim();
  if (!h) return "";
  if (h.startsWith("http://") || h.startsWith("https://")) return h;
  if (h.startsWith("//")) return `https:${h}`;
  return `${DMX_WEB_ORIGIN}${h.startsWith("/") ? h : "/" + h}`;
}

function normalizeImgUrl(src) {
  const s = String(src || "").trim();
  if (!s) return "";
  if (s.startsWith("http://") || s.startsWith("https://")) return s;
  if (s.startsWith("//")) return `https:${s}`;
  return "";
}

function parseDmxSearchHtml(html, limit = 60) {
  const raw = String(html || "");
  if (!raw) return [];
  const products = [];
  const seen = new Set();

  // 1) Format Next.js SSR mới
  const parts = raw.split(/(?=<a class="-m-10px relative" href=")/);
  for (let i = 0; i < parts.length; i++) {
    if (!parts[i].startsWith('<a class="-m-10px relative"')) continue;
    const chunk = parts[i].slice(0, 5200);
    const hrefMatch = chunk.match(/href="([^"]+)"/);
    const url = normalizeUrl(hrefMatch ? hrefMatch[1] : "");
    const titleMatch = chunk.match(/<h3[^>]*>([\s\S]*?)<\/h3>/i) || chunk.match(/data-name="([^"]+)"/i);
    const name = stripHtmlTags(titleMatch ? titleMatch[1] : "");
    if (!name) continue;
    const key = (url || name).toLowerCase();
    if (seen.has(key)) continue;

    const imgMatch =
      chunk.match(/data-src="([^"]+)"/i) ||
      chunk.match(/src="(https?:\/\/[^"]+|\/\/[^"]+)"/i);
    const imageUrl = normalizeImgUrl(imgMatch ? imgMatch[1] : "");

    const priceMatch =
      chunk.match(/<strong[^>]*class="[^"]*price[^"]*"[^>]*>([\s\S]*?)<\/strong>/i) ||
      chunk.match(/<strong[^>]*>([\s\S]*?₫[\s\S]*?)<\/strong>/i);
    const oldMatch =
      chunk.match(/<p[^>]*class="[^"]*price-old[^"]*"[^>]*>([\s\S]*?)<\/p>/i) ||
      chunk.match(/<del[^>]*>([\s\S]*?)<\/del>/i);
    const promoMatch = chunk.match(/<p[^>]*class="[^"]*item-gift[^"]*"[^>]*>([\s\S]*?)<\/p>/i);

    const price = parseVndNumber(stripHtmlTags(priceMatch ? priceMatch[1] : ""));
    const oldPrice = parseVndNumber(stripHtmlTags(oldMatch ? oldMatch[1] : ""));
    const promo = stripHtmlTags(promoMatch ? promoMatch[1] : "");

    seen.add(key);
    products.push({ name, price, oldPrice: oldPrice || price, promo, imageUrl, url });
    if (products.length >= limit) return products;
  }

  // 2) Fallback format cổ điển <li class="item
  const liParts = raw.split(/(?=<li[^>]*class="[^"]*\bitem\b)/i);
  for (let i = 0; i < liParts.length; i++) {
    if (!/^<li[^>]*class="[^"]*\bitem\b/i.test(liParts[i])) continue;
    const chunk = liParts[i].slice(0, 5200);
    const hrefMatch = chunk.match(/<a[^>]+href="([^"]+)"/i);
    const url = normalizeUrl(hrefMatch ? hrefMatch[1] : "");
    const titleMatch = chunk.match(/<h3[^>]*>([\s\S]*?)<\/h3>/i);
    const name = stripHtmlTags(titleMatch ? titleMatch[1] : "");
    if (!name) continue;
    const key = (url || name).toLowerCase();
    if (seen.has(key)) continue;

    const imgMatch = chunk.match(/data-src="([^"]+)"/i) || chunk.match(/src="(https?:\/\/[^"]+|\/\/[^"]+)"/i);
    const imageUrl = normalizeImgUrl(imgMatch ? imgMatch[1] : "");
    const priceMatch = chunk.match(/<strong[^>]*class="[^"]*price[^"]*"[^>]*>([\s\S]*?)<\/strong>/i);
    const oldMatch = chunk.match(/<p[^>]*class="[^"]*price-old[^"]*"[^>]*>([\s\S]*?)<\/p>/i);
    const promoMatch = chunk.match(/<p[^>]*class="[^"]*item-gift[^"]*"[^>]*>([\s\S]*?)<\/p>/i);

    const price = parseVndNumber(stripHtmlTags(priceMatch ? priceMatch[1] : ""));
    const oldPrice = parseVndNumber(stripHtmlTags(oldMatch ? oldMatch[1] : ""));
    const promo = stripHtmlTags(promoMatch ? promoMatch[1] : "");

    seen.add(key);
    products.push({ name, price, oldPrice: oldPrice || price, promo, imageUrl, url });
    if (products.length >= limit) return products;
  }

  return products;
}

const CATEGORIES = [
  { id: "tivi", label: "Tivi", paths: ["/tivi", "/tivi-samsung", "/tivi-lg", "/tivi-sony", "/tivi-tcl", "/tivi-casper", "/tivi-hisense", "/tivi-xiaomi", "/tivi-aqua", "/tivi-coocaa"] },
  { id: "tu-lanh", label: "Tủ lạnh", paths: ["/tu-lanh", "/tu-lanh-samsung", "/tu-lanh-panasonic", "/tu-lanh-toshiba", "/tu-lanh-aqua", "/tu-lanh-lg", "/tu-lanh-sharp", "/tu-lanh-electrolux", "/tu-lanh-hitachi", "/tu-lanh-beko", "/tu-lanh-casper", "/tu-lanh-funiki", "/tu-lanh-hisense", "/tu-lanh-ngan-da-duoi", "/tu-lanh-side-by-side", "/tu-lanh-nhieu-cua"] },
  { id: "may-lanh", label: "Điều hòa", paths: ["/may-lanh", "/may-lanh-daikin", "/may-lanh-panasonic", "/may-lanh-lg", "/may-lanh-samsung", "/may-lanh-casper", "/may-lanh-aqua", "/may-lanh-toshiba", "/may-lanh-sharp", "/may-lanh-gree", "/may-lanh-funiki"] },
  { id: "may-giat", label: "Máy giặt", paths: ["/may-giat", "/may-giat-lg", "/may-giat-electrolux", "/may-giat-samsung", "/may-giat-toshiba", "/may-giat-aqua", "/may-giat-panasonic", "/may-giat-sharp", "/may-giat-casper", "/may-giat-beko", "/may-giat-hisense"] },
  { id: "dien-thoai", label: "Điện thoại", paths: ["/dien-thoai", "/dtdd-apple-iphone", "/dtdd-samsung", "/dtdd-oppo", "/dtdd-xiaomi", "/dtdd-vivo", "/dtdd-realme", "/dtdd-honor", "/dtdd-tecno"] },
  { id: "laptop", label: "Laptop", paths: ["/laptop", "/laptop-apple-macbook", "/laptop-asus", "/laptop-hp", "/laptop-lenovo", "/laptop-acer", "/laptop-dell", "/laptop-msi", "/laptop-gigabyte"] },
  { id: "gia-dung", label: "Gia dụng", paths: ["/noi-com-dien", "/bep-tu", "/quat", "/may-hut-bui", "/noi-chien-khong-dau", "/may-ep-trai-cay", "/may-xay-sinh-to", "/binh-dun-sieu-toc", "/lo-vi-song", "/ban-ui", "/may-say-toc", "/may-loc-khong-khi"] },
  { id: "may-loc-nuoc", label: "Máy lọc nước", paths: ["/may-loc-nuoc", "/may-loc-nuoc-karofi", "/may-loc-nuoc-kangaroo", "/may-loc-nuoc-sunhouse", "/may-loc-nuoc-hoa-phat", "/may-loc-nuoc-mutosi", "/may-loc-nuoc-aosmith"] },
  { id: "loa-am-thanh", label: "Loa âm thanh", paths: ["/dan-loa-dvd", "/loa-keo", "/loa-bluetooth", "/loa-thanh-soundbar", "/loa-vi-tinh", "/micro"] },
  { id: "dong-ho-thong-minh", label: "Đồng hồ", paths: ["/dong-ho-thong-minh", "/dong-ho-thong-minh-apple", "/dong-ho-thong-minh-samsung", "/dong-ho-thong-minh-huawei", "/dong-ho-thong-minh-xiaomi", "/dong-ho-thong-minh-garmin", "/dong-ho-thong-minh-amazfit"] },
];

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function fetchHtml(url) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 12000);
  try {
    const res = await fetch(url, {
      signal: controller.signal,
      headers: {
        "User-Agent":
          "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36",
        Accept: "text/html,application/xhtml+xml",
        "Accept-Language": "vi-VN,vi;q=0.9,en-US;q=0.8",
      },
    });
    if (!res.ok) return "";
    return await res.text();
  } catch {
    return "";
  } finally {
    clearTimeout(timer);
  }
}

async function postCatalogApi(payload) {
  const res = await fetch(`${WEB_URL}/api/quotation/catalog`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Sync-Secret": SYNC_SECRET,
    },
    body: JSON.stringify(payload),
  });
  const text = await res.text();
  if (!res.ok) {
    throw new Error(`API ${res.status}: ${text.slice(0, 200)}`);
  }
  try {
    return JSON.parse(text);
  } catch {
    return { ok: true };
  }
}

async function run() {
  if (!SYNC_SECRET) {
    throw new Error("Thiếu biến môi trường DMX275_SYNC_SECRET.");
  }

  console.log(`DMX_CATALOG_SYNC_START web=${WEB_URL} delayMs=${DELAY_BASE_MS}`);
  await postCatalogApi({
    action: "set_status",
    status: "running",
    message: "Bot VPS đang quét ngầm toàn bộ ngành hàng ĐMX (6h–8h sáng)...",
  });

  let totalSaved = 0;
  try {
    for (const cat of CATEGORIES) {
      const seenUrl = new Set();
      const catItems = [];
      for (const basePath of cat.paths) {
        const url = `${DMX_WEB_ORIGIN}${basePath}`;
        let html = await fetchHtml(url);
        if (!html) {
          await sleep(5000);
          html = await fetchHtml(url);
        }
        if (html) {
          const parsed = parseDmxSearchHtml(html, 120);
          for (const item of parsed) {
            const key = String(item.url || item.name).toLowerCase();
            if (seenUrl.has(key)) continue;
            seenUrl.add(key);
            catItems.push({ ...item, categoryId: cat.id });
          }
        }
        // Nghỉ lịch sự 12–15 giây giữa mỗi request để không bị ĐMX chặn
        const jitter = Math.floor(Math.random() * 3000);
        await sleep(DELAY_BASE_MS + jitter);
      }

      if (catItems.length > 0) {
        for (let i = 0; i < catItems.length; i += 80) {
          const chunk = catItems.slice(i, i + 80);
          const res = await postCatalogApi({
            action: "upsert_batch",
            categoryId: cat.id,
            products: chunk,
          });
          totalSaved += Number(res?.saved || chunk.length);
        }
      }
      console.log(`DMX_CATALOG_SYNC_CAT=${cat.id} items=${catItems.length} totalSaved=${totalSaved}`);
    }
  } finally {
    await postCatalogApi({
      action: "set_status",
      status: "idle",
      message: `Đã đồng bộ tự động lúc 6h sáng (${totalSaved} sản phẩm)`,
    }).catch((err) => {
      console.error("DMX_CATALOG_SET_IDLE_ERROR:", err?.message || err);
    });
  }

  console.log(`DMX_CATALOG_SYNC_DONE totalSaved=${totalSaved}`);
}

run().catch((err) => {
  console.error("DMX_CATALOG_SYNC_FAILED:", err?.message || err);
  process.exitCode = 1;
});
