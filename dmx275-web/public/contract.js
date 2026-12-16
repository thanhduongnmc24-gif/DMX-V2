/* ============================================================================
 * DMX275 — Mục Lập Hợp Đồng Mua Bán (Độc lập hoàn toàn, 7 tỉnh & 264 siêu thị)
 * Hỗ trợ: HĐMB + Biên bản nghiệm thu giao nhận + Biên bản thanh lý + Thư YCTT
 *         Xem trước A4, In / Lưu PDF, Xuất file Word (.doc), Lưu & Mở nháp
 * ============================================================================ */
(function () {
  const DATA = window.DMX275_CONTRACT_DATA || {
    defaultProvince: 'Quảng Ngãi',
    defaultStoreCode: '76',
    branches: [],
    stores: [],
  };

  const DRAFT_KEY = 'dmx275-hdmb-draft-v1';
  const FIELDS = [
    'hd-province', 'hd-storeCode', 'hd-number', 'hd-date',
    'hd-sbOwner', 'hd-sbAccount', 'hd-sbBank', 'hd-sbAddress',
    'hd-bName', 'hd-bAddress', 'hd-bTaxId', 'hd-bPhone',
    'hd-bAccount', 'hd-bBank', 'hd-bRepPrefix', 'hd-bRep', 'hd-bPosition',
    'hd-deliveryType', 'hd-delivery', 'hd-deliveryDays',
    'hd-mode', 'hd-handoverNumber', 'hd-handoverDate',
    'hd-liquidationNumber', 'hd-liquidationDate',
    'hd-letterMode', 'hd-letterPlace', 'hd-letterDate', 'hd-letterDeadline', 'hd-letterSwift',
    'hd-ovPre', 'hd-ovVat', 'hd-ovTotal',
  ];

  const $ = (id) => document.getElementById(id);
  const esc = (s) =>
    String(s ?? '').replace(/[&<>"']/g, (c) => ({
      '&': '&amp;',
      '<': '&lt;',
      '>': '&gt;',
      '"': '&quot;',
      "'": '&#39;',
    }[c]));

  const r2 = (x) => Math.round(x * 100 + (x < 0 ? -1e-9 : 1e-9)) / 100;

  function fmtNum(n) {
    const v = r2(n || 0);
    const a = Math.abs(v);
    const ip = Math.floor(a + 1e-9);
    const fr = Math.round((a - ip) * 100);
    let s = String(ip).replace(/\B(?=(\d{3})+(?!\d))/g, '.');
    if (fr) s += ',' + (fr < 10 ? '0' : '') + fr;
    return (v < 0 ? '-' : '') + s;
  }

  const money = (n) => fmtNum(n) + ' ₫';

  function fmtDateVN(iso) {
    const s = String(iso || '').trim();
    const m = s.match(/^(\d{4})-(\d{2})-(\d{2})$/);
    if (!m) return '..../..../........';
    return `${m[3]}/${m[2]}/${m[1]}`;
  }

  function todayISO() {
    const d = new Date();
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    return `${y}-${m}-${day}`;
  }

  function toTitleCaseVN(str) {
    return String(str || '')
      .toLowerCase()
      .split(/\s+/)
      .filter(Boolean)
      .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
      .join(' ');
  }

  const DIGITS = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];
  function triplet(n, full) {
    const a = Math.floor(n / 100);
    const b = Math.floor(n / 10) % 10;
    const c = n % 10;
    const s = [];
    if (a || full) s.push(DIGITS[a], 'trăm');
    if (b > 1) s.push(DIGITS[b], 'mươi');
    else if (b === 1) s.push('mười');
    else if (c && (a || full)) s.push('lẻ');
    if (c) {
      s.push(
        c === 1 && b > 1 ? 'mốt' :
        c === 5 && b > 0 ? 'lăm' :
        c === 4 && b > 1 ? 'tư' : DIGITS[c]
      );
    }
    return s.join(' ');
  }

  function words(n) {
    n = r2(n || 0);
    const cents = Math.round((n - Math.floor(n + 1e-9)) * 100);
    n = Math.floor(n + 1e-9);
    if (cents) return (n ? words(n) : 'Không đồng') + ' ' + triplet(cents, false) + ' xu';
    if (!n) return 'Không đồng';
    const units = ['', 'nghìn', 'triệu', 'tỷ', 'nghìn tỷ'];
    const g = [];
    const p = [];
    while (n) {
      g.push(n % 1000);
      n = Math.floor(n / 1000);
    }
    for (let i = g.length - 1; i >= 0; i--) {
      if (g[i]) p.push(triplet(g[i], i < g.length - 1), units[i]);
    }
    const s = p.filter(Boolean).join(' ');
    return s[0].toUpperCase() + s.slice(1) + ' đồng';
  }

  const newRow = () => ({ name: '', qty: 1, price: 0, discount: 0, rate: 10 });
  let rows = [newRow()];
  let initialized = false;

  // Tìm kiếm sản phẩm từ kho D1 & web Điện Máy Xanh (giống mục Báo giá)
  const SEARCH_CACHE_MS = 5 * 60 * 1000;
  const searchCache = new Map();
  const searchTimers = new Map();
  const searchAborts = new Map();
  const searchResults = new Map();

  function hideSuggest(idx) {
    const box = document.querySelector(`.hd-suggest[data-hd-suggest="${idx}"]`);
    if (box) {
      box.classList.add('hidden');
      box.innerHTML = '';
    }
  }

  function renderSuggest(idx, status, products) {
    const box = document.querySelector(`.hd-suggest[data-hd-suggest="${idx}"]`);
    if (!box) return;
    if (status === 'loading') {
      box.innerHTML = '<div class="hd-suggest-msg">⏳ Đang tìm sản phẩm ĐMX...</div>';
      box.classList.remove('hidden');
      return;
    }
    if (status === 'error') {
      box.innerHTML = '<div class="hd-suggest-msg">⚠️ Không tìm được lúc này. Bạn có thể nhập tay.</div>';
      box.classList.remove('hidden');
      return;
    }
    if (!products || !products.length) {
      box.innerHTML = '<div class="hd-suggest-msg">Không thấy sản phẩm khớp. Tiếp tục nhập tay bình thường.</div>';
      box.classList.remove('hidden');
      return;
    }
    searchResults.set(idx, products);
    box.innerHTML = products
      .map((p, pIdx) => {
        const salePrice = Number(p.price) || 0;
        const oldPrice = Number(p.oldPrice) || 0;
        const hasDiscount = oldPrice > salePrice && salePrice > 0;
        return `<button type="button" class="hd-suggest-item" data-hd-pick-row="${idx}" data-hd-pick-idx="${pIdx}">
          <span class="hd-suggest-name">${esc(p.name || '')}</span>
          <span class="hd-suggest-prices">
            <strong class="hd-suggest-sale">${money(salePrice || oldPrice)}</strong>
            ${hasDiscount ? `<span class="hd-suggest-old">${money(oldPrice)}</span>` : ''}
          </span>
        </button>`;
      })
      .join('');
    box.classList.remove('hidden');
  }

  function triggerProductSearch(idx, rawQuery) {
    const q = String(rawQuery || '').trim();
    if (searchTimers.has(idx)) {
      clearTimeout(searchTimers.get(idx));
      searchTimers.delete(idx);
    }
    if (searchAborts.has(idx)) {
      try { searchAborts.get(idx).abort(); } catch {}
      searchAborts.delete(idx);
    }
    if (q.length < 2) {
      hideSuggest(idx);
      return;
    }
    const cacheKey = q.toLowerCase();
    const cached = searchCache.get(cacheKey);
    if (cached && Date.now() - cached.ts < SEARCH_CACHE_MS) {
      renderSuggest(idx, 'done', cached.products);
      return;
    }
    const timer = setTimeout(async () => {
      renderSuggest(idx, 'loading', []);
      const controller = new AbortController();
      searchAborts.set(idx, controller);
      try {
        const res = await fetch(`/api/quotation/search?q=${encodeURIComponent(q)}&limit=10`, {
          credentials: 'same-origin',
          signal: controller.signal,
        });
        if (!res.ok) {
          renderSuggest(idx, 'error', []);
          return;
        }
        const data = await res.json();
        const products = Array.isArray(data.products) ? data.products : [];
        if (products.length > 0) {
          searchCache.set(cacheKey, { ts: Date.now(), products });
        }
        if (!rows[idx] || String(rows[idx].name || '').trim() !== q) return;
        renderSuggest(idx, 'done', products);
      } catch (err) {
        if (err && err.name === 'AbortError') return;
        renderSuggest(idx, 'error', []);
      }
    }, 250);
    searchTimers.set(idx, timer);
  }

  function pickProductForRow(rowIdx, prodIdx) {
    const list = searchResults.get(rowIdx) || [];
    const prod = list[prodIdx];
    if (!prod || !rows[rowIdx]) return;
    const salePrice = Number(prod.price) || 0;
    const oldPrice = Number(prod.oldPrice) || 0;
    rows[rowIdx].name = prod.name || rows[rowIdx].name;
    if (oldPrice > salePrice && salePrice > 0) {
      rows[rowIdx].price = oldPrice;
      rows[rowIdx].discount = oldPrice - salePrice;
    } else {
      rows[rowIdx].price = salePrice || oldPrice || 0;
      rows[rowIdx].discount = 0;
    }
    hideSuggest(rowIdx);
    renderRows();
  }

  function getBranch() {
    const prov = $('hd-province')?.value;
    return DATA.branches.find((b) => b.province === prov) || DATA.branches[0];
  }

  function calc() {
    const exact = Boolean($('hd-exact')?.checked);
    const rnd = exact ? r2 : Math.round;
    let sub = 0;
    let vat = 0;
    let total = 0;
    let err = '';
    const lineResults = [];
    const activeRates = new Set();

    rows.forEach((r) => {
      const qty = Number(r.qty) || 0;
      const price = Number(r.price) || 0;
      const discount = Number(r.discount) || 0;
      const unit = Math.max(0, price - discount);
      const t = rnd(qty * unit);
      const rate = Number(r.rate) > 0 ? Number(r.rate) : 0;
      const pre = rate ? rnd(t / (1 + rate / 100)) : t;
      sub += pre;
      vat += t - pre;
      total += t;
      if (t > 0) activeRates.add(Number(r.rate));
      lineResults.push({
        name: String(r.name || '').trim(),
        qty,
        price,
        discount,
        unit,
        rate: Number(r.rate),
        pre,
        vat: t - pre,
        total: t,
      });
    });

    sub = rnd(sub);
    vat = rnd(vat);
    total = rnd(total);

    const readOv = (id) => {
      const el = $(id);
      if (!el) return null;
      const s = el.value.trim();
      return s === '' ? null : rnd(+s);
    };
    const P = readOv('hd-ovPre');
    const V = readOv('hd-ovVat');
    const T = readOv('hd-ovTotal');

    if (P !== null || V !== null || T !== null) {
      if (T !== null) total = T;
      else if (P !== null && V !== null) total = rnd(P + V);

      if (P !== null && V !== null) {
        if (Math.abs(P + V - total) > 0.005) {
          err = `Tiền chưa thuế + tiền thuế phải bằng tổng thanh toán (${money(total)}).`;
        } else {
          sub = P;
          vat = V;
        }
      } else if (P !== null) {
        if (P > total) err = 'Tiền chưa thuế không được lớn hơn tổng thanh toán.';
        else {
          sub = P;
          vat = rnd(total - P);
        }
      } else if (V !== null) {
        if (V > total) err = 'Tiền thuế không được lớn hơn tổng thanh toán.';
        else {
          vat = V;
          sub = rnd(total - V);
        }
      } else {
        if (total < sub) err = `Tổng thanh toán nhập tay nhỏ hơn tiền chưa thuế (${money(sub)}).`;
        else vat = rnd(total - sub);
      }
    }

    let vatLabel = 'Thuế giá trị gia tăng';
    if (activeRates.size === 1) {
      const onlyRate = [...activeRates][0];
      if (onlyRate >= 0) vatLabel = `Thuế giá trị gia tăng (${onlyRate}%)`;
      else vatLabel = 'Thuế giá trị gia tăng (KCT)';
    }

    return { sub, vat, total, err, lineResults, vatLabel };
  }

  function onProvince() {
    const b = getBranch();
    if (!b) return;
    const sellerEl = $('hd-seller');
    if (sellerEl) {
      sellerEl.innerHTML =
        `<strong>BÊN BÁN (BÊN B): ${esc(b.sellerName)}</strong>` +
        `${esc(b.address)}<br>` +
        `MST: ${esc(b.taxId)} · Điện thoại: ${esc(b.phone)}<br>` +
        `Đại diện: ${esc(b.repPrefix + ' ' + b.rep)} · ${esc(b.repTitle)}<br>` +
        `<span class="hd-seller-auth">${esc(b.auth)}</span>`;
    }
    if ($('hd-sbOwner')) $('hd-sbOwner').placeholder = b.owner || '';
    if ($('hd-sbAccount')) $('hd-sbAccount').placeholder = b.account || '';
    if ($('hd-sbBank')) $('hd-sbBank').placeholder = b.bank || '';
    if ($('hd-sbAddress')) $('hd-sbAddress').placeholder = b.bankAddress || '';
    if ($('hd-letterPlace')) $('hd-letterPlace').placeholder = b.place || '';

    const listEl = $('hd-storeList');
    if (listEl) {
      listEl.innerHTML = DATA.stores
        .filter((s) => s.p === b.stProvince)
        .map((s) => `<option value="${esc(s.code)}">${esc(s.name)}</option>`)
        .join('');
    }
    syncStore();
  }

  function syncStore() {
    const inputEl = $('hd-storeCode');
    const statusEl = $('hd-storeStatus');
    if (!inputEl || !statusEl) return null;
    const code = inputEl.value.replace(/\D/g, '');
    inputEl.value = code;
    const b = getBranch();
    const hit = DATA.stores.find((s) => s.code === code && s.p === b.stProvince);
    statusEl.textContent = hit
      ? `✔ ${hit.name}`
      : code
      ? `Mã không có hoặc không thuộc ${b.province}`
      : 'Nhập mã siêu thị thuộc tỉnh đã chọn';
    statusEl.className = 'hd-status ' + (hit ? 'ok' : 'bad');
    return hit || null;
  }

  function buildDocNo(rawNum, dateIso, suffix) {
    const n = String(rawNum || '').trim();
    const y = String(dateIso || todayISO()).slice(0, 4);
    if (!n) return '';
    if (n.includes('/')) return n;
    return `${n}-${y}/KD-ĐMX/${suffix}`;
  }

  function updateNumberPreview() {
    const prevEl = $('hd-numberPreview');
    if (!prevEl) return;
    const docNo = buildDocNo($('hd-number')?.value, $('hd-date')?.value, 'HĐMB');
    prevEl.textContent = docNo || '…';
  }

  function updateTotals() {
    const c = calc();
    if ($('hd-sumSub')) $('hd-sumSub').textContent = money(c.sub);
    if ($('hd-sumVat')) $('hd-sumVat').textContent = money(c.vat);
    if ($('hd-sumTotal')) $('hd-sumTotal').textContent = money(c.total);
    if ($('hd-sumWords')) {
      $('hd-sumWords').textContent = c.err || words(c.total);
      $('hd-sumWords').classList.toggle('is-err', Boolean(c.err));
    }
  }

  function renderRows() {
    const box = $('hd-items');
    if (!box) return;
    const stepVal = $('hd-exact')?.checked ? 'any' : '1';
    box.innerHTML = rows
      .map(
        (r, i) => `
      <div class="hd-item">
        <div class="hd-itemhead">
          <strong>Hàng hóa ${i + 1}</strong>
          <button type="button" class="btn btn-ghost btn-sm" data-hd-remove="${i}" ${rows.length === 1 ? 'disabled' : ''}>Xóa</button>
        </div>
        <label class="hd-field hd-name-wrap">
          <span>Mô tả hàng hóa <small class="hd-search-tip">(gõ tên/model để tìm nhanh từ ĐMX)</small></span>
          <textarea data-hd-i="${i}" data-hd-k="name" maxlength="2000" placeholder="Gõ tên sản phẩm, model để tìm từ ĐMX hoặc nhập tay…">${esc(r.name)}</textarea>
          <div class="hd-suggest hidden" data-hd-suggest="${i}"></div>
        </label>
        <div class="hd-itemgrid">
          <label class="hd-field">
            <span>Số lượng</span>
            <input type="number" min="0.001" step="any" data-hd-i="${i}" data-hd-k="qty" value="${esc(r.qty)}">
          </label>
          <label class="hd-field">
            <span>Đơn giá có VAT (₫)</span>
            <input type="number" min="0" step="${stepVal}" data-hd-i="${i}" data-hd-k="price" value="${esc(r.price)}">
          </label>
          <label class="hd-field">
            <span>Khuyến mãi (₫)</span>
            <input type="number" min="0" step="${stepVal}" data-hd-i="${i}" data-hd-k="discount" value="${esc(r.discount)}">
          </label>
          <label class="hd-field">
            <span>Thuế suất</span>
            <select data-hd-i="${i}" data-hd-k="rate">
              ${[
                [10, '10%'],
                [8, '8%'],
                [5, '5%'],
                [0, '0%'],
                [-1, 'KCT'],
              ]
                .map(([v, t]) => `<option value="${v}" ${Number(r.rate) === v ? 'selected' : ''}>${t}</option>`)
                .join('')}
            </select>
          </label>
        </div>
      </div>`
      )
      .join('');
    updateTotals();
  }

  function toggles() {
    const delType = $('hd-deliveryType')?.value || 'store';
    const delLbl = $('hd-deliveryLabel');
    if (delLbl) delLbl.classList.toggle('hidden', delType !== 'other');

    const letterMode = $('hd-letterMode')?.value || 'no';
    const letterOnly = letterMode === 'only';
    const modeEl = $('hd-mode');
    const mode = modeEl?.value || 'contract';
    if (modeEl) modeEl.disabled = letterOnly;

    const recFields = $('hd-recordFields');
    if (recFields) recFields.classList.toggle('hidden', letterOnly || mode === 'contract');

    const liq = mode === 'liquidation' || mode === 'bundle';
    $('hd-liqNumLabel')?.classList.toggle('hidden', !liq);
    $('hd-liqDateLabel')?.classList.toggle('hidden', !liq);

    $('hd-letterFields')?.classList.toggle('hidden', letterMode === 'no');
    updateNumberPreview();
  }

  const val = (id) => ($('hd-' + id)?.value || '').trim();

  function collect() {
    const b = getBranch();
    const store = syncStore();
    return {
      branch: b,
      store,
      storeCode: val('storeCode'),
      number: val('number'),
      date: val('date') || todayISO(),
      buyer: {
        name: val('bName'),
        address: val('bAddress'),
        taxId: val('bTaxId'),
        phone: val('bPhone'),
        account: val('bAccount'),
        bank: val('bBank'),
        repPrefix: $('hd-bRepPrefix')?.value || 'Ông/bà',
        rep: val('bRep'),
        position: val('bPosition'),
      },
      rows: rows.map((r) => ({
        name: String(r.name || '').trim(),
        qty: r.qty,
        price: r.price,
        discount: r.discount || 0,
        rate: Number(r.rate),
      })),
      exact: Boolean($('hd-exact')?.checked),
      deliveryType: $('hd-deliveryType')?.value || 'store',
      delivery: val('delivery'),
      deliveryDays: val('deliveryDays'),
      sellerBank: {
        owner: val('sbOwner'),
        account: val('sbAccount'),
        bank: val('sbBank'),
        address: val('sbAddress'),
      },
      mode: $('hd-mode')?.value || 'contract',
      handoverNumber: val('handoverNumber'),
      handoverDate: val('handoverDate') || val('date') || todayISO(),
      liquidationNumber: val('liquidationNumber'),
      liquidationDate: val('liquidationDate') || val('date') || todayISO(),
      letterMode: $('hd-letterMode')?.value || 'no',
      letterPlace: val('letterPlace'),
      letterDate: val('letterDate') || val('date') || todayISO(),
      letterDeadline: val('letterDeadline'),
      letterSwift: val('letterSwift'),
    };
  }

  function setMsg(html, isErr = false) {
    const el = $('hd-msg');
    if (!el) return;
    el.innerHTML = html;
    el.className = 'hd-result' + (isErr ? ' bad' : '');
  }

  function quickCheck() {
    if (!syncStore()) {
      setMsg('Mã siêu thị chưa đúng hoặc không thuộc tỉnh đã chọn.', true);
      $('hd-storeCode')?.focus();
      return false;
    }
    if (!val('number')) {
      setMsg('Vui lòng nhập Số hợp đồng.', true);
      $('hd-number')?.focus();
      return false;
    }
    if (!val('bName')) {
      setMsg('Vui lòng nhập Tên công ty / tổ chức bên mua.', true);
      $('hd-bName')?.focus();
      return false;
    }
    if (($('hd-deliveryType')?.value || 'store') === 'other' && !val('delivery')) {
      setMsg('Vui lòng nhập Địa chỉ giao hàng.', true);
      $('hd-delivery')?.focus();
      return false;
    }
    const c = calc();
    if (c.err) {
      setMsg(esc(c.err), true);
      return false;
    }
    setMsg('');
    return true;
  }

  /* ==================== DỰNG NỘI DUNG 4 VĂN BẢN CHUẨN ==================== */
  function buildDocBlocks(data) {
    const b = data.branch;
    const storeName = data.store ? data.store.name : '';
    const c = calc();
    const totalWords = words(c.total);
    const contractNo = buildDocNo(data.number, data.date, 'HĐMB');
    const handoverNo = buildDocNo(data.handoverNumber || data.number, data.handoverDate, 'BBNT');
    const liquidationNo = buildDocNo(data.liquidationNumber || data.number, data.liquidationDate, 'BBTL');

    const sbOwner = data.sellerBank.owner || b.owner;
    const sbAccount = data.sellerBank.account || b.account;
    const sbBank = data.sellerBank.bank || b.bank;
    const sbBankShort = data.sellerBank.bank || b.bankShort || b.bank;
    const sbAddress = data.sellerBank.address || b.bankAddress;

    const buyerRepFull = data.buyer.rep
      ? `${data.buyer.repPrefix} ${data.buyer.rep}`.trim()
      : '';
    const deliveryAddr = data.deliveryType === 'other' ? data.delivery : storeName;
    const deliveryTimeStr = data.deliveryDays || '..................';

    const blocks = [];
    const pushPageBreak = () => {
      if (blocks.length > 0) blocks.push({ t: 'pagebreak' });
    };

    const includeContract =
      data.letterMode !== 'only' && (data.mode === 'contract' || data.mode === 'bundle');
    const includeHandover =
      data.letterMode !== 'only' && (data.mode === 'handover' || data.mode === 'bundle');
    const includeLiquidation =
      data.letterMode !== 'only' && (data.mode === 'liquidation' || data.mode === 'bundle');
    const includeLetter = data.letterMode === 'append' || data.letterMode === 'only';

    /* ---------- 1. HỢP ĐỒNG MUA BÁN ---------- */
    if (includeContract) {
      blocks.push(
        { t: 'h1', text: 'HỢP ĐỒNG MUA BÁN' },
        { t: 'center', text: `Số./No.: ${contractNo}` },
        { t: 'p', parts: [{ text: `Hôm nay, ngày ${fmtDateVN(data.date)} (“Ngày Ký”), chúng tôi gồm có:` }] },
        {
          t: 'kv',
          title: `BÊN MUA (BÊN A): ${data.buyer.name}`,
          rows: [
            ['Trụ sở đăng ký', data.buyer.address],
            ['Mã số thuế', data.buyer.taxId],
            ['Điện thoại – Fax', data.buyer.phone],
            ['Số tài khoản', data.buyer.account],
            ['Tại ngân hàng', data.buyer.bank],
            ['Đại diện bởi', buyerRepFull],
            ['Chức vụ', data.buyer.position],
          ],
        },
        {
          t: 'kv',
          title: `BÊN BÁN (BÊN B): ${b.sellerName}`,
          rows: [
            ['Trụ sở đăng ký', b.address],
            ['Siêu thị bán hàng', storeName],
            ['Mã số thuế', b.taxId],
            ['Điện thoại – Fax', b.phone],
            ['Số tài khoản', `${sbAccount} (VNĐ)`],
            ['Tại ngân hàng', sbBankShort],
            ['Đại diện bởi', `${b.repPrefix} ${b.rep}\nChức vụ: ${b.repTitle}\n${b.auth}`],
          ],
        },
        {
          t: 'p',
          level: 0,
          parts: [{ text: 'Sau khi bàn bạc, hai bên thống nhất ký kết Hợp Đồng Mua Bán này (“Hợp Đồng”) với các điều khoản sau:' }],
        },
        { t: 'h3', text: 'ĐIỀU 1: ĐỐI TƯỢNG HỢP ĐỒNG' },
        {
          t: 'p',
          level: 1,
          label: '1.1',
          parts: [{ text: 'Bên B đồng ý bán và Bên A đồng ý mua sản phẩm của Bên B với chủng loại, tính năng kỹ thuật và giá cả cụ thể như sau (Sau đây gọi tắt là “Sản Phẩm”):' }],
        },
        {
          t: 'table',
          head: ['STT', 'Mô tả hàng hóa', 'Số lượng', 'Đơn giá đã có VAT (VND)', 'Khuyến mãi (VND)', 'Thành tiền (VND)'],
          align: ['center', 'left', 'center', 'right', 'right', 'right'],
          rows: c.lineResults.map((r, idx) => [
            String(idx + 1).padStart(2, '0'),
            r.name,
            fmtNum(r.qty),
            fmtNum(r.price),
            fmtNum(r.discount),
            fmtNum(r.total),
          ]),
          foot: [
            ['Tổng tiền (chưa thuế)', fmtNum(c.sub)],
            [c.vatLabel, fmtNum(c.vat)],
            ['Tổng tiền (đã bao gồm VAT)', fmtNum(c.total)],
          ],
        },
        {
          t: 'p',
          parts: [
            { text: 'Tổng giá bằng chữ: ', bold: true },
            { text: `${totalWords}.` },
          ],
        },
        {
          t: 'p',
          level: 1,
          label: '1.2',
          parts: [{ text: 'Tổng tiền mà Bên A phải thanh toán cho Bên B theo quy định tại Điều 1.1 (“Giá Sản Phẩm”) là chi phí cố định không thay đổi trong suốt quá trình thực hiện Hợp Đồng và chưa bao gồm phần chi phí vật tư và/hoặc các chi phí khác phát sinh khi lắp đặt (nếu có). Các chi phí phát sinh này được quy định tại website: https://www.dienmayxanh.com/kinh-nghiem-hay/chinh-sach-giao-hang-lap-dat-1261528 vào thời điểm lắp đặt.' }],
        },
        {
          t: 'p',
          level: 1,
          label: '1.3',
          parts: [{ text: 'Giá Sản Phẩm được Bên A thanh toán cho Bên B theo quy định tại Điều 3 Hợp Đồng này. Chi phí vật tư và/hoặc chi phí khác phát sinh khi lắp đặt sẽ được thanh toán bằng tiền mặt/chuyển khoản ngay khi Bên B lắp đặt cho Bên A hoàn tất.' }],
        },
        {
          t: 'p',
          level: 1,
          label: '1.4',
          parts: [{ text: 'Trường hợp Sản Phẩm cần lắp đặt thì Bên A chịu trách nhiệm chuẩn bị các thiết bị sau và điểm chờ đấu nối cụ thể:' }],
        },
        {
          t: 'p',
          level: 2,
          label: '1.',
          parts: [{ text: 'Điểm lắp đặt cao trên 4m (tính từ sàn) thì Bên A tự chuẩn bị thang phù hợp hoặc dàn giáo.' }],
        },
        {
          t: 'p',
          level: 2,
          label: '2.',
          parts: [{ text: 'Liên quan đến thiết bị cần cấp và thoát nước, Bên A cần phải có ống âm chờ cấp vào máy và ra các thiết bị sẵn tại vị trí lắp máy (Đầu chờ nước cấp, đầu ra nóng, Bộ pha nước ra nóng lạnh, ống thoát nước, v.v.).' }],
        },
        { t: 'h3', text: 'ĐIỀU 2: THỜI GIAN VÀ ĐỊA ĐIỂM GIAO HÀNG' },
        {
          t: 'p',
          level: 1,
          label: '2.1',
          parts: [{ text: `Thời gian giao hàng: Bên B thực hiện giao Hàng hóa trong vòng ${deliveryTimeStr} kể từ ngày Bên B được Ngân hàng báo có đúng, đầy đủ Giá Sản Phẩm vào tài khoản ngân hàng của Bên B. Trường hợp ngày Ngân hàng báo có rơi vào thứ bảy, chủ nhật hoặc ngày nghỉ Lễ, Tết theo quy định pháp luật thì thời hạn bắt đầu được tính từ ngày làm việc tiếp theo hoặc theo thông báo của Bên B (tùy trường hợp).` }],
        },
        {
          t: 'p',
          level: 1,
          label: '2.2',
          parts: [{ text: `Địa điểm giao hàng: ${deliveryAddr}` }],
        },
        { t: 'h3', text: 'ĐIỀU 3: THANH TOÁN' },
        {
          t: 'p',
          level: 1,
          label: '3.1',
          parts: [{ text: 'Bên A sẽ thanh toán 100% Giá Sản Phẩm cho Bên B bằng cách chuyển khoản vào tài khoản ngân hàng của Bên B sau khi Hợp Đồng được ký kết. Thông tin tài khoản ngân hàng của Bên B:' }],
        },
        { t: 'p', level: 2, label: '-', parts: [{ text: `Chủ tài khoản: ${sbOwner}` }] },
        { t: 'p', level: 2, label: '-', parts: [{ text: `Số tài khoản: ${sbAccount}` }] },
        { t: 'p', level: 2, label: '-', parts: [{ text: `Tại ngân hàng: ${sbBank}` }] },
        { t: 'p', level: 2, label: '-', parts: [{ text: `Địa chỉ ngân hàng: ${sbAddress}` }] },
        { t: 'p', level: 1, label: '3.2', parts: [{ text: 'Xuất hóa đơn:' }] },
        {
          t: 'p',
          level: 2,
          label: '1.',
          parts: [{ text: 'Giao hàng khu vực Hồ Chí Minh: Bên B trực tiếp giao hàng và xuất hóa đơn cho Bên A' }],
        },
        {
          t: 'p',
          level: 2,
          label: '2.',
          parts: [{ text: 'Giao hàng ở tỉnh: Bên B ủy quyền cho Chi nhánh của Bên B tại các tỉnh giao hàng và xuất hóa đơn cho Bên A.' }],
        },
        { t: 'h3', text: 'ĐIỀU 4: CHÍNH SÁCH BẢO HÀNH, ĐỔI, TRẢ SẢN PHẨM VÀ HOÀN TIỀN' },
        {
          t: 'p',
          level: 1,
          label: '4.1',
          parts: [{ text: 'Sản Phẩm do Bên B cung cấp sẽ được bảo hành theo tiêu chuẩn của nhà sản xuất hoặc nhà phân phối. Sản phẩm sẽ được kích hoạt bảo hành ngay tại thời điểm Bên B xuất hóa đơn VAT cho Bên A.' }],
        },
        {
          t: 'p',
          level: 1,
          label: '4.2',
          parts: [{ text: 'Chính sách bảo hành của nhà sản xuất hoặc nhà phân phối được đính kèm theo sản phẩm hoặc có thể tham khảo tại website của nhà sản xuất hoặc nhà phân phối;' }],
        },
        {
          t: 'p',
          level: 1,
          label: '4.3',
          parts: [{ text: 'Nếu sản phẩm có áp dụng chính sản đổi trả hoặc hoàn tiền của Bên B vui lòng xem chính sách tại website https://www.dienmayxanh.com/bao-hanh-doi-tra (hoặc https://www.thegioididong.com/chinh-sach-bao-hanh-san-pham áp dụng tùy từng loại sản phẩm). Bên B bảo lưu quyền thay đổi các chính sách này tại từng thời điểm và không cần sự chấp thuận của Bên A.' }],
        },
        {
          t: 'p',
          level: 1,
          label: '4.4',
          parts: [{ text: 'Cho mục đích bảo hành hoặc khiếu nại về Sản Phẩm Bên A liên hệ số điện thoại như được công khai tại website https://www.dienmayxanh.com/ hoặc https://www.thegioididong.com/.' }],
        },
        { t: 'h3', text: 'ĐIỀU 5: NGHĨA VỤ CÁC BÊN' },
        { t: 'p', level: 1, label: '5.1', parts: [{ text: 'Nghĩa vụ của Bên A:' }] },
        { t: 'p', level: 2, label: '1.', parts: [{ text: 'Cam kết không tiết lộ cho bên thứ ba bất kỳ thông tin nào có liên quan đến việc thực hiện Hợp đồng này.' }] },
        { t: 'p', level: 2, label: '2.', parts: [{ text: 'Thanh toán cho Bên B Giá Sản Phẩm và chi phí vật tư đúng và đầy đủ theo quy định Hợp Đồng này.' }] },
        { t: 'p', level: 2, label: '3.', parts: [{ text: 'Bên A đồng ý với chính sách thu thập thông tin và xử lý dữ liệu của Bên B theo các điều khoản và điều kiện đã được quy định tại website https://www.dienmayxanh.com/ hoặc https://www.thegioididong.com/' }] },
        { t: 'p', level: 2, label: '4.', parts: [{ text: 'Thực hiện đúng các cam kết được ghi trong Hợp Đồng này.' }] },
        { t: 'p', level: 1, label: '5.2', parts: [{ text: 'Nghĩa vụ của Bên B' }] },
        { t: 'p', level: 2, label: '1.', parts: [{ text: 'Đảm bảo cung cấp Sản Phẩm mới 100%, đúng với quy cách, giá cả, thời gian giao hàng theo cam kết tại Điều 1 và Điều 2 Hợp Đồng này.' }] },
        { t: 'p', level: 2, label: '2.', parts: [{ text: 'Cam kết không tiết lộ cho bên thứ ba bất kỳ thông tin nào có liên quan đến việc thực hiện Hợp đồng này.' }] },
        { t: 'p', level: 2, label: '3.', parts: [{ text: 'Thực hiện đúng các cam kết được ghi trong Hợp Đồng này.' }] },
        { t: 'h3', text: 'ĐIỀU 6: THỜI HẠN HỢP ĐỒNG' },
        { t: 'p', level: 0, parts: [{ text: 'Hợp Đồng này tự động chấm dứt trong trường hợp sau:' }] },
        {
          t: 'p',
          level: 1,
          label: '6.1',
          parts: [{ text: 'Bên A không thực hiện nghĩa vụ thanh toán trong vòng 10 (mười) ngày làm việc kể từ Ngày Ký thì xem như Bên A không có nhu cầu mua hàng và Bên B không có nghĩa vụ giữ giá, hàng hóa cho Bên A. Khi đó, Hợp Đồng tự động chấm dứt. Trường hợp Bên A tiếp tục mua hàng thì Hai Bên phải ký lại Hợp Đồng mới; hoặc' }],
        },
        {
          t: 'p',
          level: 1,
          label: '6.2',
          parts: [{ text: 'Bên A đã thực hiện nghĩa vụ thanh toán: Hợp đồng được tự động chấm dứt sau khi Hai Bên hoàn thành các nghĩa vụ quy định tại Hợp Đồng. Riêng các điều khoản về bảo hành vẫn có hiệu lực cho đến khi hết thời hạn bảo hành theo quy định của nhà sản xuất hoặc nhà phân phối.' }],
        },
        { t: 'h3', text: 'ĐIỀU 7: CAM KẾT CHỐNG THAM NHŨNG' },
        {
          t: 'p',
          level: 1,
          label: '7.1',
          parts: [{ text: 'Các bên cam kết tuân thủ luật pháp chống tham nhũng, không tham gia bất kỳ hành vi hối lộ, gian lận, tặng quà hoặc gợi ý tặng quà dưới bất kỳ hình thức nào cho nhân viên của bên kia nhằm đạt được lợi ích quá trình thực hiện hợp đồng. Nếu phát hiện vi phạm, bên bị vi phạm có quyền chấm dứt hợp đồng ngay lập tức, và bên vi phạm phải bồi thường mọi thiệt hại phát sinh.' }],
        },
        {
          t: 'p',
          level: 1,
          label: '7.2',
          parts: [{ text: 'Bên Mua chỉ thanh toán số tiền đã được các bên thống nhất trong hợp đồng hoặc các văn bản thanh toán liên quan. Bên Mua chỉ thanh toán vào tài khoản của Bên Bán như trên và không được thanh toán vào bất kỳ tài khoản cá nhân/tổ chức nào khác.' }],
        },
        { t: 'h3', text: 'ĐIỀU 8: CAM KẾT CHUNG' },
        {
          t: 'p',
          level: 1,
          label: '8.1',
          parts: [{ text: 'Hai Bên cam kết thực hiện đúng những điều ghi trên Hợp Đồng này. Mọi sự thay đổi trong Hợp Đồng này phải lập phụ lục hợp đồng và phải có chữ ký xác nhận của cả Hai Bên. Nếu một trong Hai Bên cố ý vi phạm các điều khoản của Hợp Đồng này sẽ phải chịu trách nhiệm về các hành vi vi phạm đó.' }],
        },
        {
          t: 'p',
          level: 1,
          label: '8.2',
          parts: [{ text: 'Trong trường hợp xảy ra tranh chấp, hai bên cố gắng cùng nhau bàn bạc các biện pháp giải quyết trên tinh thần hòa giải, có thiện chí và hợp tác. Nếu vẫn không thể thống nhất cách giải quyết thì hai bên sẽ đưa vụ việc ra Tòa án có thẩm quyền giải quyết, toàn bộ chi phí xét xử do bên thua chịu.' }],
        },
        {
          t: 'p',
          level: 1,
          label: '8.3',
          parts: [{ text: 'Hợp đồng này được lập thành 02 (hai) bản, mỗi bên giữ 01 (một) bản có giá trị pháp lý như nhau.' }],
        },
        {
          t: 'sign',
          head: ['ĐẠI DIỆN BÊN A', 'ĐẠI DIỆN BÊN B'],
          lines: [
            [
              `Bởi: ${data.buyer.name}`,
              `Tên: ${data.buyer.rep}`,
              `Chức vụ: ${data.buyer.position}`,
            ],
            [
              `Bởi: ${toTitleCaseVN(b.sellerName)}`,
              `Tên: ${b.rep}`,
              `Chức vụ: ${b.repTitle}`,
            ],
          ],
        }
      );
    }

    /* ---------- 2. BIÊN BẢN NGHIỆM THU, GIAO NHẬN HÀNG HÓA ---------- */
    if (includeHandover) {
      pushPageBreak();
      blocks.push(
        { t: 'h1', text: 'BIÊN BẢN NGHIỆM THU, GIAO NHẬN HÀNG HÓA' },
        { t: 'center', text: `Số: ${handoverNo}` },
        { t: 'p', parts: [{ text: `Căn cứ Hợp đồng số: ${contractNo}` }] },
        { t: 'p', parts: [{ text: 'Căn cứ việc giao nhận hàng hóa, sản phẩm hoàn thành.' }] },
        { t: 'p', parts: [{ text: `Hôm nay, ngày ${fmtDateVN(data.handoverDate)}` }] },
        {
          t: 'kv',
          title: `BÊN A: ${data.buyer.name}`,
          rows: [
            ['Địa chỉ', data.buyer.address],
            ['Đại diện', data.buyer.rep.toUpperCase()],
            ['Chức vụ', data.buyer.position.toUpperCase()],
          ],
        },
        {
          t: 'kv',
          title: `BÊN B: ${b.sellerName}`,
          rows: [
            ['Địa chỉ', b.address],
            ['Đại diện', b.rep.toUpperCase()],
            ['Chức vụ', b.repTitle.toUpperCase()],
          ],
        },
        { t: 'p', parts: [{ text: 'Tiến hành bàn giao hàng hóa, sản phẩm/Dịch vụ như sau: Bên B giao cho bên A:' }] },
        {
          t: 'table',
          head: ['STT', 'Mô tả hàng hóa', 'Số lượng'],
          align: ['center', 'left', 'center'],
          rows: c.lineResults.map((r, idx) => [String(idx + 1), r.name, fmtNum(r.qty)]),
          foot: [],
        },
        { t: 'p', parts: [{ text: 'Hai bên xác nhận số hàng hóa, sản phẩm trên đã được giao nhận đầy đủ và đúng theo yêu cầu và sẽ lập biên bản thanh lý hợp đồng này sau khi biên bản giao nhận được lập.' }] },
        { t: 'p', parts: [{ text: 'Biên bản được làm thành 2 bản, có giá trị như nhau. Mỗi bên giữ 1 bản.' }] },
        { t: 'sign', head: ['ĐẠI DIỆN BÊN A', 'ĐẠI DIỆN BÊN B'], lines: [[], []] }
      );
    }

    /* ---------- 3. BIÊN BẢN THANH LÝ HỢP ĐỒNG ---------- */
    if (includeLiquidation) {
      pushPageBreak();
      blocks.push(
        { t: 'h1', text: 'BIÊN BẢN THANH LÝ HỢP ĐỒNG' },
        { t: 'center', text: `Số: ${liquidationNo}` },
        { t: 'p', parts: [{ text: `Căn cứ Hợp đồng số: ${contractNo}` }] },
        { t: 'p', parts: [{ text: `Căn cứ Biên bản giao nhận hàng hóa, sản phẩm/dịch vụ ngày: ${fmtDateVN(data.handoverDate)}` }] },
        { t: 'p', parts: [{ text: `Hôm nay, ngày ${fmtDateVN(data.liquidationDate)}` }] },
        {
          t: 'kv',
          title: `BÊN A: ${data.buyer.name}`,
          rows: [
            ['Địa chỉ', data.buyer.address],
            ['Mã số thuế', data.buyer.taxId],
            ['Đại diện', data.buyer.rep.toUpperCase()],
            ['Chức vụ', data.buyer.position.toUpperCase()],
          ],
        },
        {
          t: 'kv',
          title: `BÊN B: ${b.sellerName}`,
          rows: [
            ['Địa chỉ', b.address],
            ['Siêu thị bán hàng', storeName],
            ['Mã số thuế', b.taxId],
            ['Đại diện', b.rep.toUpperCase()],
            ['Chức vụ', b.repTitle.toUpperCase()],
          ],
        },
        { t: 'p', parts: [{ text: 'Hai bên thống nhất thỏa thuận nội dung thanh lý hợp đồng như sau:' }] },
        { t: 'h3', text: 'Điều 1: Nội dung giao dịch' },
        { t: 'p', level: 1, label: '-', parts: [{ text: 'Bên A đã nhận đủ số lượng hàng hóa, sản phẩm/dịch vụ theo hợp đồng đã ký' }] },
        { t: 'p', level: 1, label: '-', parts: [{ text: 'Chất lượng và Quy cách hàng hóa, sản phẩm: đảm bảo đạt yêu cầu' }] },
        { t: 'p', level: 1, label: '-', parts: [{ text: 'Bên A đã nhận hóa đơn do bên B xuất theo quy định' }] },
        { t: 'h3', text: 'Điều 2: Giá trị thanh lý:' },
        { t: 'p', level: 1, label: '-', parts: [{ text: `Tổng giá trị thanh lý: ${fmtNum(c.total)} đồng (${totalWords}).` }] },
        { t: 'p', level: 1, label: '-', parts: [{ text: 'Thời gian thanh toán: Trước khi bên B giao hàng' }] },
        { t: 'p', parts: [{ text: 'Thanh lý hợp đồng này được làm thành 2 bản, có giá trị như nhau. Mỗi bên giữ 1 bản.' }] },
        { t: 'sign', head: ['ĐẠI DIỆN BÊN A', 'ĐẠI DIỆN BÊN B'], lines: [[], []] }
      );
    }

    /* ---------- 4. THƯ YÊU CẦU THANH TOÁN ---------- */
    if (includeLetter) {
      pushPageBreak();
      const bankRows = [
        ['Chủ tài khoản', sbOwner],
        ['Số tài khoản', sbAccount],
        ['Tại ngân hàng', sbBank],
        ['Địa chỉ ngân hàng', sbAddress],
      ];
      if (data.letterSwift) bankRows.push(['SWIFT code', data.letterSwift]);
      const place = data.letterPlace || b.place || b.province;
      const deadlineStr = data.letterDeadline ? fmtDateVN(data.letterDeadline) : '..../..../........';

      blocks.push(
        {
          t: 'letterhead',
          lines: [
            b.sellerName,
            `Địa chỉ: ${b.address}`,
            `MST: ${b.taxId}`,
            b.letterPhone || `Tel: ${b.phone}`,
          ],
        },
        { t: 'right', text: `${place}, ngày ${fmtDateVN(data.letterDate)}` },
        { t: 'h1', text: 'THƯ YÊU CẦU THANH TOÁN' },
        { t: 'p', parts: [{ text: 'Kính gởi: ', bold: true }, { text: data.buyer.name }] },
        { t: 'p', parts: [{ text: `Địa chỉ: ${data.buyer.address}` }] },
        { t: 'p', parts: [{ text: `Mã số thuế: ${data.buyer.taxId}` }] },
        {
          t: 'p',
          parts: [
            { text: 'Quý Công ty vui lòng thanh toán số tiền: ' },
            { text: `${fmtNum(c.total)} đồng`, bold: true },
          ],
        },
        { t: 'p', parts: [{ text: `Bằng chữ: ${totalWords}.` }] },
        { t: 'p', parts: [{ text: 'Bằng hình thức chuyển khoản theo thông tin sau:' }] },
        { t: 'kv', title: '', rows: bankRows },
        { t: 'p', parts: [{ text: `Quý công ty vui lòng thanh toán trước ngày: ${deadlineStr} để chúng tôi tiến hành giao hàng.` }] },
        { t: 'p', parts: [{ text: 'Trân trọng!' }] },
        { t: 'sign', head: ['', b.sellerName], lines: [[], []] }
      );
    }

    return { blocks, contractNo };
  }

  function renderPaperHtml(blocks) {
    const parts = (ps) => ps.map((p) => (p.bold ? `<b>${esc(p.text)}</b>` : esc(p.text))).join('');
    const kv = (rs) =>
      `<table class="kv">${rs
        .map((r) => `<tr><td>${esc(r[0])}</td><td>:</td><td>${esc(r[1]).replace(/\n/g, '<br>')}</td></tr>`)
        .join('')}</table>`;

    return blocks
      .map((b) => {
        switch (b.t) {
          case 'h1':
            return `<h1>${esc(b.text)}</h1>`;
          case 'center':
            return `<p class="center">${esc(b.text)}</p>`;
          case 'right':
            return `<p class="right">${esc(b.text)}</p>`;
          case 'h3':
            return `<h3>${esc(b.text)}</h3>`;
          case 'pagebreak':
            return '<div class="pb"></div>';
          case 'p':
            return b.label
              ? `<p class="${b.level === 2 ? 'lb2' : 'lb'}"><span>${esc(b.label)}</span><span>${parts(b.parts)}</span></p>`
              : `<p>${parts(b.parts)}</p>`;
          case 'letterhead':
            return `<div class="lh">${b.lines
              .map((l, i) => `<p>${i ? esc(l) : '<b>' + esc(l) + '</b>'}</p>`)
              .join('')}</div>`;
          case 'kv':
            return (b.title ? `<div class="kvt">${esc(b.title)}</div>` : '') + kv(b.rows);
          case 'table': {
            const n = b.head.length;
            return (
              `<table class="grid-t"><thead><tr>${b.head.map((h) => `<th>${esc(h)}</th>`).join('')}</tr></thead><tbody>` +
              b.rows
                .map(
                  (r) =>
                    `<tr>${r
                      .map(
                        (c, i) =>
                          `<td class="${b.align[i] === 'right' ? 'r' : b.align[i] === 'center' ? 'c' : ''}">${esc(c).replace(/\n/g, '<br>')}</td>`
                      )
                      .join('')}</tr>`
                )
                .join('') +
              b.foot
                .map((f) => `<tr><td colspan="${n - 1}" class="b">${esc(f[0])}</td><td class="r b">${esc(f[1])}</td></tr>`)
                .join('') +
              `</tbody></table>`
            );
          }
          case 'sign':
            return `<table class="sign"><tr>${b.head.map((h) => `<td class="h">${esc(h)}</td>`).join('')}</tr><tr><td class="blank"></td><td></td></tr><tr>${b.lines
              .map((ls) => `<td>${ls.map(esc).join('<br>')}</td>`)
              .join('')}</tr></table>`;
          default:
            return '';
        }
      })
      .join('');
  }

  const PAPER_PRINT_CSS = `
    @page { size: A4; margin: 15mm 16mm; }
    body { margin: 0; padding: 0; background: #fff; font: 12pt/1.35 'Times New Roman', serif; color: #000; }
    h1 { font-size: 16pt; text-align: center; margin: 6px 0; }
    h3 { font-size: 12pt; margin: 12px 0 5px; }
    p { margin: 5px 0; text-align: justify; }
    .center { text-align: center; }
    .right { text-align: right; font-style: italic; }
    .lb { display: grid; grid-template-columns: 36px 1fr; }
    .lb2 { display: grid; grid-template-columns: 36px 1fr; padding-left: 24px; }
    .kvt { font-weight: bold; margin: 10px 0 3px; }
    table { width: 100%; border-collapse: collapse; margin: 8px 0; font-size: 11pt; }
    .grid-t th, .grid-t td { border: 1px solid #000; padding: 4px 5px; vertical-align: top; }
    .grid-t th { background: #f2f2f2; }
    .kv td { padding: 1px 0; vertical-align: top; font-size: 12pt; }
    .kv td:first-child { width: 135px; }
    .kv td:nth-child(2) { width: 14px; }
    .sign td { width: 50%; vertical-align: top; font-size: 12pt; }
    .sign .h { text-align: center; font-weight: bold; }
    .sign .blank { height: 95px; }
    .r { text-align: right; }
    .c { text-align: center; }
    .b { font-weight: bold; }
    .lh p { margin: 0; text-align: left; }
    .pb { page-break-before: always; break-after: page; height: 0; }
    tr, .sign { break-inside: avoid; page-break-inside: avoid; }
  `;

  function openPreview() {
    if (!quickCheck()) return;
    const { blocks } = buildDocBlocks(collect());
    const paper = $('hd-paper');
    const modal = $('contract-preview-modal');
    if (paper) paper.innerHTML = renderPaperHtml(blocks);
    if (modal) modal.classList.remove('hidden');
  }

  function closePreview() {
    $('contract-preview-modal')?.classList.add('hidden');
  }

  function printOrPdf() {
    if (!quickCheck()) return;
    const { blocks, contractNo } = buildDocBlocks(collect());
    const htmlBody = renderPaperHtml(blocks);
    const w = window.open('', '_blank', 'width=900,height=1000');
    if (!w) {
      setMsg('Trình duyệt đang chặn cửa sổ bật lên. Hãy bấm "Xem trước" rồi chọn In.', true);
      return;
    }
    w.document.open();
    w.document.write(
      `<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><title>${esc(contractNo || 'Hop-dong-mua-ban')}</title><style>${PAPER_PRINT_CSS}</style></head><body>${htmlBody}</body></html>`
    );
    w.document.close();
    w.focus();
    setTimeout(() => {
      try { w.print(); } catch {}
    }, 350);
  }

  function exportWordDoc() {
    if (!quickCheck()) return;
    const { blocks, contractNo } = buildDocBlocks(collect());
    const htmlBody = renderPaperHtml(blocks).replace(
      /<div class="pb"><\/div>/g,
      '<br clear="all" style="page-break-before:always" />'
    );
    const wordHtml =
      `<html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:w="urn:schemas-microsoft-com:office:word" xmlns="http://www.w3.org/TR/REC-html40">` +
      `<head><meta charset="utf-8"><title>${esc(contractNo)}</title>` +
      `<style>@page WordSection1{size:210mm 297mm;margin:15mm 16mm;}div.WordSection1{page:WordSection1;}${PAPER_PRINT_CSS}</style></head>` +
      `<body><div class="WordSection1">${htmlBody}</div></body></html>`;

    const blob = new Blob(['\ufeff' + wordHtml], { type: 'application/msword;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    const safeName = (contractNo || 'Hop_dong_mua_ban').replace(/[\\/:*?"<>|]+/g, '_');
    a.href = url;
    a.download = `${safeName}.doc`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 10000);
    setMsg(`✔ Đã xuất file Word <b>${esc(safeName)}.doc</b>.`);
  }

  function saveDraft() {
    try {
      const f = Object.fromEntries(FIELDS.map((id) => [id, $(id)?.value ?? '']));
      localStorage.setItem(DRAFT_KEY, JSON.stringify({ rows, exact: Boolean($('hd-exact')?.checked), f }));
      setMsg('✔ Đã lưu nháp trên thiết bị này.');
    } catch {
      setMsg('Trình duyệt đang chặn lưu nháp.', true);
    }
  }

  function openDraft() {
    try {
      const raw = localStorage.getItem(DRAFT_KEY);
      if (!raw) {
        setMsg('Chưa có bản nháp nào trên thiết bị này.', true);
        return;
      }
      if (!confirm('Mở bản nháp sẽ thay nội dung đang nhập. Tiếp tục?')) return;
      const x = JSON.parse(raw);
      if (x.f && x.f['hd-province'] && $('hd-province')) {
        $('hd-province').value = x.f['hd-province'];
        onProvince();
      }
      FIELDS.forEach((id) => {
        if (id !== 'hd-province' && x.f && typeof x.f[id] === 'string' && $(id)) {
          $(id).value = x.f[id];
        }
      });
      rows = Array.isArray(x.rows) && x.rows.length ? x.rows.slice(0, 100) : [newRow()];
      if ($('hd-exact')) $('hd-exact').checked = x.exact === true;
      renderRows();
      syncStore();
      toggles();
      setMsg('✔ Đã mở bản nháp.');
    } catch {
      setMsg('Bản nháp không đọc được.', true);
    }
  }

  function resetForm() {
    if (!confirm('Xóa thông tin bên mua và hàng hóa để làm hợp đồng mới? (Giữ tỉnh và mã siêu thị)')) return;
    [
      'hd-number', 'hd-bName', 'hd-bAddress', 'hd-bTaxId', 'hd-bPhone',
      'hd-bAccount', 'hd-bBank', 'hd-bRep', 'hd-bPosition',
      'hd-delivery', 'hd-deliveryDays', 'hd-handoverNumber', 'hd-liquidationNumber',
      'hd-letterDeadline', 'hd-letterSwift', 'hd-sbOwner', 'hd-sbAccount', 'hd-sbBank', 'hd-sbAddress',
      'hd-ovPre', 'hd-ovVat', 'hd-ovTotal',
    ].forEach((id) => {
      if ($(id)) $(id).value = '';
    });
    if ($('hd-exact')) $('hd-exact').checked = false;
    rows = [newRow()];
    renderRows();
    toggles();
    setMsg('');
  }

  function initContractUI() {
    if (initialized) return;
    const provSel = $('hd-province');
    if (!provSel) return;
    initialized = true;

    provSel.innerHTML = DATA.branches
      .map((b) => `<option value="${esc(b.province)}">${esc(b.province)}</option>`)
      .join('');

    // Mặc định Quảng Ngãi + mã siêu thị 76 (ĐML_QNG_QNG - 275 Quang Trung)
    if (DATA.branches.some((b) => b.province === DATA.defaultProvince)) {
      provSel.value = DATA.defaultProvince;
    }
    if ($('hd-storeCode') && DATA.defaultStoreCode) {
      $('hd-storeCode').value = DATA.defaultStoreCode;
    }

    const today = todayISO();
    ['hd-date', 'hd-handoverDate', 'hd-liquidationDate', 'hd-letterDate'].forEach((id) => {
      if ($(id) && !$(id).value) $(id).value = today;
    });

    rows = [newRow()];
    renderRows();
    onProvince();
    toggles();

    provSel.addEventListener('change', onProvince);
    $('hd-storeCode')?.addEventListener('input', syncStore);
    $('hd-storeCode')?.addEventListener('change', syncStore);
    ['hd-deliveryType', 'hd-mode', 'hd-letterMode'].forEach((id) =>
      $(id)?.addEventListener('change', toggles)
    );
    ['hd-number', 'hd-date'].forEach((id) =>
      $(id)?.addEventListener('input', updateNumberPreview)
    );
    $('hd-exact')?.addEventListener('change', renderRows);
    ['hd-ovPre', 'hd-ovVat', 'hd-ovTotal'].forEach((id) =>
      $(id)?.addEventListener('input', updateTotals)
    );

    const itemsBox = $('hd-items');
    itemsBox?.addEventListener('input', (e) => {
      const i = e.target.dataset.hdI;
      const k = e.target.dataset.hdK;
      if (k && rows[i]) {
        rows[i][k] = e.target.value;
        updateTotals();
        if (k === 'name') {
          triggerProductSearch(Number(i), e.target.value);
        }
      }
    });
    itemsBox?.addEventListener('change', (e) => {
      const i = e.target.dataset.hdI;
      const k = e.target.dataset.hdK;
      if (k && rows[i]) {
        rows[i][k] = e.target.value;
        updateTotals();
      }
    });
    itemsBox?.addEventListener('click', (e) => {
      const pickBtn = e.target.closest('[data-hd-pick-row]');
      if (pickBtn) {
        pickProductForRow(Number(pickBtn.dataset.hdPickRow), Number(pickBtn.dataset.hdPickIdx));
        return;
      }
      const btn = e.target.closest('[data-hd-remove]');
      if (!btn) return;
      const i = Number(btn.dataset.hdRemove);
      if (Number.isFinite(i) && rows.length > 1) {
        rows.splice(i, 1);
        renderRows();
      }
    });
    document.addEventListener('click', (e) => {
      if (!e.target.closest('.hd-name-wrap')) {
        document.querySelectorAll('.hd-suggest').forEach((el) => el.classList.add('hidden'));
      }
    });

    $('hd-addRow')?.addEventListener('click', () => {
      if (rows.length >= 100) {
        setMsg('Tối đa 100 dòng hàng hóa.', true);
        return;
      }
      rows.push(newRow());
      renderRows();
    });

    $('hd-previewBtn')?.addEventListener('click', openPreview);
    $('hd-wordBtn')?.addEventListener('click', exportWordDoc);
    $('hd-printBtn')?.addEventListener('click', printOrPdf);
    $('hd-saveDraft')?.addEventListener('click', saveDraft);
    $('hd-openDraft')?.addEventListener('click', openDraft);
    $('hd-resetBtn')?.addEventListener('click', resetForm);

    $('hd-modal-close')?.addEventListener('click', closePreview);
    $('hd-modal-backdrop')?.addEventListener('click', closePreview);
    $('hd-modal-print')?.addEventListener('click', printOrPdf);
    $('hd-modal-word')?.addEventListener('click', exportWordDoc);
  }

  window.DMX275Contract = {
    openContractView: initContractUI,
  };
})();
