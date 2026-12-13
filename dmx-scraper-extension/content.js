/* ============================================================================
 * DMX Product Scraper — Content Script
 * Chạy trực tiếp trên dienmayxanh.com để tự bấm "Xem thêm" và bóc tách sản phẩm
 * ============================================================================ */
(() => {
  if (window.__DMX_SCRAPER_INSTALLED__) return;
  window.__DMX_SCRAPER_INSTALLED__ = true;

  let stopRequested = false;

  function sleep(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
  }

  function parseVndNumber(raw) {
    const text = String(raw || '').replace(/\s+/g, ' ').trim();
    const match = text.match(/\d{1,3}(?:[.,]\d{3})+|\d{5,}/);
    if (!match) return 0;
    const digits = match[0].replace(/\D/g, '');
    const n = Number(digits);
    return Number.isFinite(n) && n > 0 ? n : 0;
  }

  function normalizeUrl(href) {
    const h = String(href || '').trim();
    if (!h) return '';
    if (h.startsWith('http://') || h.startsWith('https://')) return h;
    if (h.startsWith('//')) return `https:${h}`;
    return `${location.origin}${h.startsWith('/') ? h : '/' + h}`;
  }

  function extractProductsFromDom() {
    const products = [];
    const seen = new Set();

    const addItem = (item) => {
      const name = String(item.name || '').replace(/\s+/g, ' ').trim();
      if (!name) return;
      const url = normalizeUrl(item.url || '');
      const key = (url || name).toLowerCase();
      if (seen.has(key)) return;
      seen.add(key);

      const price = Math.max(0, Number(item.price || 0) || 0);
      const oldPriceRaw = Math.max(0, Number(item.oldPrice || 0) || 0);
      const oldPrice = oldPriceRaw >= price ? oldPriceRaw : price;
      const discountPct = oldPrice > price && oldPrice > 0 ? Math.round(((oldPrice - price) / oldPrice) * 100) : 0;

      products.push({
        name,
        price,
        oldPrice,
        discountPct,
        promo: String(item.promo || '').replace(/\s+/g, ' ').trim(),
        url,
        imageUrl: normalizeUrl(item.imageUrl || ''),
      });
    };

    // 1) Giao diện Next.js mới trên dienmayxanh.com
    const nextCards = document.querySelectorAll('a.-m-10px.relative[href], a[class*="-m-10px"][href]');
    nextCards.forEach((card) => {
      const href = card.getAttribute('href') || '';
      if (!href.startsWith('/') || href.length < 3) return;
      const name =
        card.getAttribute('aria-label') ||
        card.getAttribute('title') ||
        card.querySelector('h3')?.textContent ||
        '';
      if (!name.trim()) return;

      const priceEl =
        card.querySelector('[class*="text-red-7"] span') ||
        card.querySelector('[class*="text-red-7"]') ||
        card.querySelector('strong');
      const price = parseVndNumber(priceEl?.textContent || '');
      const oldEl = card.querySelector('del') || card.querySelector('[class*="line-through"]');
      const oldPrice = parseVndNumber(oldEl?.textContent || '');

      const imgEl = card.querySelector('img');
      const imageUrl = imgEl?.getAttribute('data-src') || imgEl?.getAttribute('src') || '';

      const promoParts = [];
      const textAll = card.textContent || '';
      const giftMatch = textAll.match(/Quà\s+[\d.,]+(?:đ|₫)?/i);
      if (giftMatch) promoParts.push(giftMatch[0].trim());
      if (/Trả chậm 0%/i.test(textAll)) promoParts.push('Trả chậm 0%');
      const extraPromo = card.querySelector('.item-gift')?.textContent?.trim();
      if (extraPromo && !promoParts.includes(extraPromo)) promoParts.push(extraPromo);

      addItem({
        name,
        price,
        oldPrice,
        promo: promoParts.join(' · '),
        url: href,
        imageUrl,
      });
    });

    // 2) Fallback: Giao diện cổ điển <li class="item">
    const classicItems = document.querySelectorAll('li.item, div.item[data-id]');
    classicItems.forEach((li) => {
      const linkEl = li.querySelector('a[href]');
      const href = linkEl?.getAttribute('href') || '';
      const name =
        linkEl?.getAttribute('data-name') ||
        li.querySelector('h3')?.textContent ||
        linkEl?.getAttribute('title') ||
        '';
      if (!name.trim()) return;

      const dataPrice = li.getAttribute('data-price') || linkEl?.getAttribute('data-price') || '';
      const priceEl = li.querySelector('strong.price');
      const price = parseVndNumber(dataPrice || priceEl?.textContent || '');
      const oldEl = li.querySelector('p.price-old, del, .price-old');
      const oldPrice = parseVndNumber(oldEl?.textContent || '');
      const imgEl = li.querySelector('img');
      const imageUrl = imgEl?.getAttribute('data-src') || imgEl?.getAttribute('src') || '';
      const promo = li.querySelector('.item-gift')?.textContent?.trim() || '';

      addItem({
        name,
        price,
        oldPrice,
        promo,
        url: href,
        imageUrl,
      });
    });

    return products;
  }

  function findLoadMoreButton() {
    const candidates = Array.from(document.querySelectorAll('button, a'));
    for (const el of candidates) {
      const style = window.getComputedStyle(el);
      if (style.display === 'none' || style.visibility === 'hidden' || el.offsetParent === null) continue;
      const text = (el.textContent || '').replace(/\s+/g, ' ').trim();
      if (/^Xem thêm\s+\d+/i.test(text) || /^Xem thêm\b/i.test(text)) {
        // Bỏ qua nút Xem thêm bài viết/bình luận nhỏ không phải danh sách sản phẩm
        if (/bài viết|đánh giá|bình luận|hỏi đáp|tin tức|chi tiết/i.test(text)) continue;
        return el;
      }
    }
    return null;
  }

  async function autoLoadMoreAndScrape({ maxClicks = 30, delayMs = 1800 } = {}) {
    stopRequested = false;
    let clicks = 0;
    let noGrowthStreak = 0;
    let lastCount = extractProductsFromDom().length;

    const reportProgress = (statusText) => {
      chrome.runtime
        .sendMessage({
          type: 'DMX_SCRAPE_PROGRESS',
          clicks,
          count: lastCount,
          statusText,
        })
        .catch(() => {});
    };

    reportProgress(`Bắt đầu... đang có ${lastCount} sản phẩm trên trang.`);

    while (!stopRequested) {
      if (maxClicks > 0 && clicks >= maxClicks) {
        reportProgress(`Đã đạt giới hạn ${maxClicks} lần bấm Xem thêm.`);
        break;
      }
      const btn = findLoadMoreButton();
      if (!btn) {
        reportProgress(`Đã tải hết toàn bộ sản phẩm trên trang (${lastCount} SP).`);
        break;
      }

      btn.scrollIntoView({ behavior: 'smooth', block: 'center' });
      await sleep(300);
      btn.click();
      clicks += 1;
      reportProgress(`Đã bấm "Xem thêm" lần ${clicks} — đang chờ tải sản phẩm...`);

      // Đợi DOM cập nhật thêm sản phẩm (tối đa delayMs + 2500ms)
      let waited = 0;
      const maxWait = Math.max(1500, delayMs) + 2500;
      let grew = false;
      while (waited < maxWait && !stopRequested) {
        await sleep(450);
        waited += 450;
        const currentCount = extractProductsFromDom().length;
        if (currentCount > lastCount) {
          lastCount = currentCount;
          grew = true;
          break;
        }
      }

      if (grew) {
        noGrowthStreak = 0;
        reportProgress(`Lần ${clicks}: đã tải được ${lastCount} sản phẩm...`);
        await sleep(Math.max(400, delayMs - 500));
      } else {
        noGrowthStreak += 1;
        if (noGrowthStreak >= 2) {
          reportProgress(`Không còn sản phẩm mới sau ${clicks} lần bấm (${lastCount} SP).`);
          break;
        }
      }
    }

    const products = extractProductsFromDom();
    return {
      stopped: stopRequested,
      clicks,
      pageTitle: document.title || 'DienMayXanh',
      pageUrl: location.href,
      products,
    };
  }

  chrome.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
    if (!msg || typeof msg !== 'object') return;
    if (msg.type === 'DMX_SCRAPE_NOW') {
      const products = extractProductsFromDom();
      sendResponse({
        ok: true,
        pageTitle: document.title || 'DienMayXanh',
        pageUrl: location.href,
        products,
      });
      return true;
    }
    if (msg.type === 'DMX_SCRAPE_AUTO') {
      autoLoadMoreAndScrape({
        maxClicks: Number(msg.maxClicks ?? 30),
        delayMs: Number(msg.delayMs ?? 1800),
      })
        .then((res) => sendResponse({ ok: true, ...res }))
        .catch((err) => sendResponse({ ok: false, error: err?.message || 'Lỗi không xác định' }));
      return true;
    }
    if (msg.type === 'DMX_SCRAPE_STOP') {
      stopRequested = true;
      sendResponse({ ok: true });
      return true;
    }
  });
})();
