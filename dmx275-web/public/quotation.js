/* ============================================================================
 * DMX275 — Tab Báo giá (Chỉ dành cho Nhân viên trở lên: user, manager, admin)
 * Tìm sản phẩm trực tiếp trên dienmayxanh.com, ký tay, xuất ảnh PNG & Excel có logo
 * ============================================================================ */
(function () {
  const core = window.DMX275Core;
  if (!core) return;
  const { state, $, escapeHtml, showToast } = core;

  const LS_COMPANY_KEY = 'dmx275_quo_company_v1';
  const LS_BRANCH_KEY = 'dmx275_quo_branch_v3';
  const LS_NOTES_KEY = 'dmx275_quo_notes_v2';
  const LS_BANK_KEY = 'dmx275_quo_bank_v3';
  const LS_SIGN_PREFIX = 'dmx275_quo_sig_';
  const LS_SIGNER_PREFIX = 'dmx275_quo_signer_';

  const DEFAULT_COMPANY_NAME = 'CHI NHÁNH CÔNG TY CỔ PHẦN ĐẦU TƯ ĐIỆN MÁY XANH';

  const DEFAULT_NOTES = [
    '1. Giá đã bao gồm VAT 10%',
    '2. Bảng giá có hiệu lực trong 07 ngày hoặc hết chương trình khuyến mãi của công ty',
    '3.Hàng mới 100%, Miễn phí giao hàng trong vòng 50Km',
    '4. Thanh toán bằng chuyển khoản ( Nhận được chuyển khoản sẽ giao hàng ngay trong ngày)',
    '5. Thanh toán bằng tiền mặt ngay sau khi giao hàng xong.',
  ];

  const DEFAULT_BANK = [
    'Chủ tài khoản: CÔNG TY CỔ PHẦN ĐẦU TƯ ĐIỆN MÁY XANH',
    'Số tài khoản: 239239239',
    'Ngân hàng: Ngân hàng Quốc Tế – VIB CN Sài Gòn',
    'Nội dung: Thanh toán hóa đơn số ...',
    'Mã ngân hàng: 79314001',
    'SwiftCode (nước ngoài): VNIBVNVX',
  ];

  let nextItemUid = 1;

  function todayIsoDate() {
    const d = new Date();
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    return `${y}-${m}-${day}`;
  }

  function addDaysIso(isoStr, days) {
    const parts = String(isoStr || todayIsoDate()).split('-').map(Number);
    const d = new Date(parts[0] || 2026, (parts[1] || 1) - 1, (parts[2] || 1) + days);
    return `${String(d.getDate()).padStart(2, '0')}/${String(d.getMonth() + 1).padStart(2, '0')}/${d.getFullYear()}`;
  }

  function formatIsoToDmy(isoStr) {
    const parts = String(isoStr || todayIsoDate()).split('-');
    if (parts.length !== 3) return isoStr || '';
    return `${parts[2]}/${parts[1]}/${parts[0]}`;
  }

  function formatIsoToViPill(isoStr) {
    const parts = String(isoStr || todayIsoDate()).split('-').map(Number);
    if (parts.length !== 3 || !parts[0]) return isoStr || '';
    return `ngày ${parts[2]} thg ${parts[1]}, ${parts[0]}`;
  }

  function getDefaultBranchName() {
    return 'Số: 661 - Quang Trung, Phường Cẩm Thành, Tỉnh Quảng Ngãi, Việt Nam';
  }

  function getDefaultSignerName() {
    return String(state.user?.display_name || state.user?.username || '').trim();
  }

  function loadLinesFromLS(key, fallback) {
    try {
      const raw = localStorage.getItem(key);
      if (raw) {
        const arr = JSON.parse(raw);
        if (Array.isArray(arr) && arr.length > 0) return arr.map((s) => String(s));
      }
    } catch {}
    return [...fallback];
  }

  function saveLinesToLS(key, lines) {
    try {
      localStorage.setItem(key, JSON.stringify(lines));
    } catch {}
  }

  function makeBlankItem() {
    return {
      uid: nextItemUid++,
      name: '',
      origPrice: 0,
      price: 0,
      qty: 1,
      promo: '',
    };
  }

  const quoState = {
    initialized: false,
    company: '',
    branch: '',
    customerName: '',
    customerPhone: '',
    customerEmail: '',
    customerAddress: '',
    quoteDate: todayIsoDate(),
    items: [makeBlankItem()],
    notes: [...DEFAULT_NOTES],
    bank: [...DEFAULT_BANK],
    editingNotes: false,
    editingBank: false,
    signerName: '',
    signatureDataUrl: '',
    previewBlob: null,
    previewUrl: '',
  };

  // Quản lý debounce, cache & abort tìm kiếm theo từng dòng sản phẩm
  const searchTimers = new Map();
  const searchAborts = new Map();
  const searchResultsMap = new Map();
  const searchCache = new Map(); // key: query lower -> { ts, products, source }
  const SEARCH_CLIENT_CACHE_MS = 5 * 60 * 1000;

  /* ==================== ĐỊNH DẠNG TIỀN & ĐỌC SỐ TIẾNG VIỆT ==================== */
  function parseMoney(raw) {
    const digits = String(raw ?? '').replace(/\D/g, '');
    if (!digits) return 0;
    const n = Number(digits);
    return Number.isFinite(n) ? Math.min(n, 999999999999) : 0;
  }

  function formatMoney(n) {
    const val = Math.max(0, Math.round(Number(n) || 0));
    return val.toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  }

  function readThreeDigits(num, showZeroHundred) {
    const digits = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín'];
    const tram = Math.floor(num / 100);
    const chuc = Math.floor((num % 100) / 10);
    const donvi = num % 10;
    let out = '';

    if (tram > 0 || showZeroHundred) {
      out += `${digits[tram]} trăm`;
      if (chuc === 0 && donvi > 0) out += ' lẻ';
    }
    if (chuc > 1) {
      out += (out ? ' ' : '') + `${digits[chuc]} mươi`;
      if (donvi === 1) out += ' mốt';
      else if (donvi === 4) out += ' tư';
      else if (donvi === 5) out += ' lăm';
      else if (donvi > 0) out += ` ${digits[donvi]}`;
    } else if (chuc === 1) {
      out += (out ? ' ' : '') + 'mười';
      if (donvi === 5) out += ' lăm';
      else if (donvi > 0) out += ` ${digits[donvi]}`;
    } else if (donvi > 0) {
      out += (out ? ' ' : '') + digits[donvi];
    }
    return out;
  }

  function numberToVietnameseWords(amount) {
    const n = Math.max(0, Math.round(Number(amount) || 0));
    if (n === 0) return 'Không đồng.';
    const units = ['', 'nghìn', 'triệu', 'tỷ', 'nghìn tỷ'];
    const groups = [];
    let rem = n;
    while (rem > 0) {
      groups.push(rem % 1000);
      rem = Math.floor(rem / 1000);
    }
    const parts = [];
    for (let i = groups.length - 1; i >= 0; i--) {
      const g = groups[i];
      if (g === 0) continue;
      const showZeroHundred = i < groups.length - 1;
      const txt = readThreeDigits(g, showZeroHundred);
      const unit = units[i] || '';
      parts.push(unit ? `${txt} ${unit}` : txt);
    }
    const joined = parts.join(' ').replace(/\s+/g, ' ').trim();
    if (!joined) return 'Không đồng.';
    return `${joined.charAt(0).toUpperCase()}${joined.slice(1)} đồng.`;
  }

  function calcTotal() {
    return quoState.items.reduce((sum, it) => {
      const price = Math.max(0, Number(it.price) || 0);
      const qty = Math.max(1, Number(it.qty) || 1);
      return sum + price * qty;
    }, 0);
  }

  /* ==================== KHỞI TẠO & ĐỒNG BỘ DỮ LIỆU ==================== */
  function hydrateUserDefaults() {
    const uid = state.user?.id || state.user?.username || 'default';
    let savedCompany = '';
    let savedBranch = '';
    try {
      savedCompany = localStorage.getItem(LS_COMPANY_KEY) || '';
      savedBranch = localStorage.getItem(LS_BRANCH_KEY) || '';
    } catch {}
    quoState.company = savedCompany || DEFAULT_COMPANY_NAME;
    quoState.branch = savedBranch || getDefaultBranchName();
    quoState.notes = loadLinesFromLS(LS_NOTES_KEY, DEFAULT_NOTES);
    quoState.bank = loadLinesFromLS(LS_BANK_KEY, DEFAULT_BANK);

    let savedSigner = '';
    let savedSig = '';
    try {
      savedSigner = localStorage.getItem(LS_SIGNER_PREFIX + uid) || '';
      savedSig = localStorage.getItem(LS_SIGN_PREFIX + uid) || '';
    } catch {}
    quoState.signerName = savedSigner || getDefaultSignerName();
    quoState.signatureDataUrl = savedSig;
  }

  function renderHeaderFields() {
    const companyEl = $('quo-company');
    if (companyEl) companyEl.value = quoState.company;

    const branchEl = $('quo-branch');
    if (branchEl) branchEl.value = quoState.branch;

    const custEl = $('quo-customer-name');
    if (custEl) custEl.value = quoState.customerName;

    const phoneEl = $('quo-customer-phone');
    if (phoneEl) phoneEl.value = quoState.customerPhone;

    const emailEl = $('quo-customer-email');
    if (emailEl) emailEl.value = quoState.customerEmail;

    const addrEl = $('quo-customer-address');
    if (addrEl) addrEl.value = quoState.customerAddress;

    const dateEl = $('quo-date');
    if (dateEl) dateEl.value = quoState.quoteDate;

    const dateDisp = $('quo-date-display');
    if (dateDisp) dateDisp.textContent = formatIsoToViPill(quoState.quoteDate);

    const signerEl = $('quo-signer-name');
    if (signerEl) signerEl.value = quoState.signerName;

    renderSignaturePreview();
  }

  function renderTotalBar() {
    const total = calcTotal();
    const totalEl = $('quo-total-amount');
    if (totalEl) totalEl.textContent = `${formatMoney(total)} đ`;
    const wordsEl = $('quo-total-words');
    if (wordsEl) wordsEl.textContent = `Bằng chữ: ${numberToVietnameseWords(total)}`;
  }

  function renderSignaturePreview() {
    const box = $('quo-sign-preview');
    if (!box) return;
    if (quoState.signatureDataUrl) {
      box.innerHTML = `<img src="${quoState.signatureDataUrl}" alt="Chữ ký đại diện cửa hàng" class="quo-sign-img" />`;
      box.classList.add('has-sig');
    } else {
      box.innerHTML = `<span class="quo-sign-placeholder">Chưa có chữ ký</span>`;
      box.classList.remove('has-sig');
    }
  }

  function renderNotesCard() {
    const countEl = $('quo-notes-count');
    if (countEl) countEl.textContent = `${quoState.notes.length} dòng`;
    const listEl = $('quo-notes-display');
    const editWrap = $('quo-notes-editor');
    const btnEdit = $('btn-quo-edit-notes');
    if (!listEl || !editWrap) return;

    if (quoState.editingNotes) {
      listEl.classList.add('hidden');
      editWrap.classList.remove('hidden');
      if (btnEdit) btnEdit.classList.add('hidden');
      const ta = $('quo-notes-textarea');
      if (ta) {
        ta.value = quoState.notes.join('\n');
        ta.focus();
      }
    } else {
      editWrap.classList.add('hidden');
      listEl.classList.remove('hidden');
      if (btnEdit) btnEdit.classList.remove('hidden');
      listEl.innerHTML = quoState.notes
        .map((line) => `<div class="quo-info-line">${escapeHtml(line)}</div>`)
        .join('');
    }
  }

  function renderBankCard() {
    const countEl = $('quo-bank-count');
    if (countEl) countEl.textContent = `${quoState.bank.length} dòng`;
    const listEl = $('quo-bank-display');
    const editWrap = $('quo-bank-editor');
    const btnEdit = $('btn-quo-edit-bank');
    if (!listEl || !editWrap) return;

    if (quoState.editingBank) {
      listEl.classList.add('hidden');
      editWrap.classList.remove('hidden');
      if (btnEdit) btnEdit.classList.add('hidden');
      const ta = $('quo-bank-textarea');
      if (ta) {
        ta.value = quoState.bank.join('\n');
        ta.focus();
      }
    } else {
      editWrap.classList.add('hidden');
      listEl.classList.remove('hidden');
      if (btnEdit) btnEdit.classList.remove('hidden');
      listEl.innerHTML = quoState.bank
        .map((line) => `<div class="quo-info-line">${escapeHtml(line)}</div>`)
        .join('');
    }
  }

  /* ==================== DANH SÁCH SẢN PHẨM + GỢI Ý TRỰC TIẾP ĐMX ==================== */
  function renderItemsList() {
    const container = $('quo-items-list');
    if (!container) return;

    container.innerHTML = quoState.items
      .map((item, idx) => {
        const lineTotal = (Number(item.price) || 0) * Math.max(1, Number(item.qty) || 1);
        const canRemove = quoState.items.length > 1;
        return `
          <div class="quo-item-card" data-uid="${item.uid}">
            <div class="quo-item-top">
              <span class="quo-item-num">${idx + 1}.</span>
              <div class="quo-item-search-wrap">
                <input
                  type="text"
                  class="quo-input quo-item-name"
                  data-field="name"
                  data-uid="${item.uid}"
                  value="${escapeHtml(item.name)}"
                  placeholder="Tên sản phẩm (gõ để tìm trên Điện máy XANH)..."
                  autocomplete="off"
                />
                <div class="quo-suggest-box hidden" id="quo-suggest-${item.uid}"></div>
              </div>
              ${
                canRemove
                  ? `<button type="button" class="quo-item-del" data-del-uid="${item.uid}" title="Xóa sản phẩm">&times;</button>`
                  : ''
              }
            </div>

            <div class="quo-item-grid">
              <div class="quo-mini-field">
                <label>Giá gốc</label>
                <input
                  type="text"
                  inputmode="numeric"
                  class="quo-input quo-num-input"
                  data-field="origPrice"
                  data-uid="${item.uid}"
                  value="${formatMoney(item.origPrice)}"
                  placeholder="0"
                />
              </div>
              <div class="quo-mini-field">
                <label>Đơn giá</label>
                <input
                  type="text"
                  inputmode="numeric"
                  class="quo-input quo-num-input"
                  data-field="price"
                  data-uid="${item.uid}"
                  value="${formatMoney(item.price)}"
                  placeholder="0"
                />
              </div>
              <div class="quo-mini-field">
                <label>SL</label>
                <input
                  type="number"
                  min="1"
                  max="9999"
                  inputmode="numeric"
                  class="quo-input"
                  data-field="qty"
                  data-uid="${item.uid}"
                  value="${Math.max(1, Number(item.qty) || 1)}"
                />
              </div>
              <div class="quo-mini-field">
                <label>Khuyến mãi</label>
                <input
                  type="text"
                  class="quo-input"
                  data-field="promo"
                  data-uid="${item.uid}"
                  value="${escapeHtml(item.promo)}"
                  placeholder="(nếu có)"
                />
              </div>
            </div>

            <div class="quo-item-subtotal">
              Thành tiền: <strong data-subtotal-uid="${item.uid}">${formatMoney(lineTotal)} đ</strong>
            </div>
          </div>
        `;
      })
      .join('');

    renderTotalBar();
  }

  function updateItemSubtotalDom(uid) {
    const item = quoState.items.find((x) => x.uid === uid);
    if (!item) return;
    const el = document.querySelector(`[data-subtotal-uid="${uid}"]`);
    if (el) {
      const sub = (Number(item.price) || 0) * Math.max(1, Number(item.qty) || 1);
      el.textContent = `${formatMoney(sub)} đ`;
    }
    renderTotalBar();
  }

  function hideSuggestBox(uid) {
    const box = $(`quo-suggest-${uid}`);
    if (box) box.classList.add('hidden');
  }

  function hideAllSuggestBoxes() {
    document.querySelectorAll('.quo-suggest-box').forEach((el) => el.classList.add('hidden'));
  }

  function renderSuggestBox(uid, status, products, source = '') {
    const box = $(`quo-suggest-${uid}`);
    if (!box) return;

    if (status === 'loading') {
      box.innerHTML = `<div class="quo-suggest-status">⏳ Đang tìm sản phẩm...</div>`;
      box.classList.remove('hidden');
      return;
    }

    const liveFooterBtn = `
      <button type="button" class="quo-suggest-item" data-live-search-uid="${uid}" style="justify-content:center; border-top:1px solid rgba(96, 165, 250, 0.25); background:rgba(37, 99, 235, 0.14); color:#7dd3fc; font-weight:700;">
        🌐 Tìm thêm trực tiếp trên dienmayxanh.com
      </button>
    `;

    if (status === 'error') {
      box.innerHTML = `<div class="quo-suggest-status">Không tải được gợi ý — bạn có thể tự nhập tên &amp; giá.</div>${liveFooterBtn}`;
      box.classList.remove('hidden');
      return;
    }

    if (!products || products.length === 0) {
      box.innerHTML = `<div class="quo-suggest-status">Không thấy sản phẩm khớp trong kho — bấm bên dưới để tìm trực tiếp trên ĐMX.</div>${liveFooterBtn}`;
      box.classList.remove('hidden');
      return;
    }

    searchResultsMap.set(uid, products);
    box.innerHTML =
      products
        .slice(0, 8)
        .map((p, idx) => {
          const hasOld = p.oldPrice && p.oldPrice > p.price;
          return `
            <button type="button" class="quo-suggest-item" data-pick-uid="${uid}" data-pick-idx="${idx}">
              ${
                p.imageUrl
                  ? `<img class="quo-suggest-thumb" src="${escapeHtml(p.imageUrl)}" alt="" loading="lazy" onerror="this.style.display='none'" />`
                  : `<div class="quo-suggest-thumb quo-suggest-thumb-ph">📦</div>`
              }
              <div class="quo-suggest-body">
                <div class="quo-suggest-name">${escapeHtml(p.name)}</div>
                <div class="quo-suggest-prices">
                  <span class="quo-suggest-price">${formatMoney(p.price)} đ</span>
                  ${hasOld ? `<span class="quo-suggest-old">${formatMoney(p.oldPrice)} đ</span>` : ''}
                  ${p.promo ? `<span class="quo-suggest-promo">${escapeHtml(p.promo)}</span>` : ''}
                </div>
              </div>
            </button>
          `;
        })
        .join('') + (source === 'live' || source === 'live_during_sync' ? '' : liveFooterBtn);
    box.classList.remove('hidden');
  }

  function triggerLiveProductSearch(uid, query, forceLive = false) {
    if (searchTimers.has(uid)) {
      clearTimeout(searchTimers.get(uid));
      searchTimers.delete(uid);
    }
    if (searchAborts.has(uid)) {
      try {
        searchAborts.get(uid).abort();
      } catch {}
      searchAborts.delete(uid);
    }

    const q = String(query || '').trim();
    if (q.length < 2) {
      hideSuggestBox(uid);
      return;
    }

    const cacheKey = q.toLowerCase();
    if (!forceLive) {
      const cached = searchCache.get(cacheKey);
      if (cached && Date.now() - cached.ts < SEARCH_CLIENT_CACHE_MS) {
        renderSuggestBox(uid, 'done', cached.products, cached.source);
        return;
      }
    }

    const runFetch = async () => {
      renderSuggestBox(uid, 'loading', []);
      const controller = new AbortController();
      searchAborts.set(uid, controller);
      try {
        const modeParam = forceLive ? '&mode=live' : '';
        const res = await fetch(`/api/quotation/search?q=${encodeURIComponent(q)}&limit=8${modeParam}`, {
          credentials: 'same-origin',
          signal: controller.signal,
        });
        if (!res.ok) {
          renderSuggestBox(uid, 'error', []);
          return;
        }
        const data = await res.json();
        const products = Array.isArray(data.products) ? data.products : [];
        const src = data.source || (forceLive ? 'live' : 'catalog');
        if (products.length > 0) {
          searchCache.set(cacheKey, { ts: Date.now(), products, source: src });
        }
        // Đảm bảo input vẫn còn khớp từ khóa người dùng đang gõ
        const item = quoState.items.find((x) => x.uid === uid);
        if (!item || item.name.trim() !== q) return;
        renderSuggestBox(uid, 'done', products, src);
      } catch (err) {
        if (err && err.name === 'AbortError') return;
        renderSuggestBox(uid, 'error', []);
      }
    };

    if (forceLive) {
      runFetch();
      return;
    }

    const timer = setTimeout(runFetch, 200);
    searchTimers.set(uid, timer);
  }

  function pickSuggestedProduct(uid, idx) {
    const list = searchResultsMap.get(uid) || [];
    const prod = list[idx];
    const item = quoState.items.find((x) => x.uid === uid);
    if (!prod || !item) return;

    item.name = prod.name || item.name;
    item.price = Number(prod.price) || 0;
    item.origPrice = Number(prod.oldPrice) || item.price;
    if (prod.promo) item.promo = prod.promo;

    // Cập nhật trực tiếp DOM của card này để giữ mượt, không mất vị trí cuộn
    const card = document.querySelector(`.quo-item-card[data-uid="${uid}"]`);
    if (card) {
      const nameIn = card.querySelector('[data-field="name"]');
      const origIn = card.querySelector('[data-field="origPrice"]');
      const priceIn = card.querySelector('[data-field="price"]');
      const promoIn = card.querySelector('[data-field="promo"]');
      if (nameIn) nameIn.value = item.name;
      if (origIn) origIn.value = formatMoney(item.origPrice);
      if (priceIn) priceIn.value = formatMoney(item.price);
      if (promoIn) promoIn.value = item.promo;
    }
    hideSuggestBox(uid);
    updateItemSubtotalDom(uid);
  }

  /* ==================== KÝ TAY (CANVAS SIGNATURE PAD) ==================== */
  let sigDrawing = false;
  let sigHasInk = false;
  let sigLastPt = null;

  function setupSignatureCanvas() {
    const canvas = $('quo-sign-canvas');
    if (!canvas) return;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const rect = canvas.getBoundingClientRect();
    const w = Math.max(280, Math.round(rect.width || 340));
    const h = 210;
    canvas.width = w * dpr;
    canvas.height = h * dpr;
    const ctx = canvas.getContext('2d');
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = '#0f172a';
    ctx.lineWidth = 2.6;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    sigHasInk = false;
  }

  function getCanvasPoint(canvas, ev) {
    const rect = canvas.getBoundingClientRect();
    return {
      x: ev.clientX - rect.left,
      y: ev.clientY - rect.top,
    };
  }

  function openSignatureModal() {
    const modal = $('quo-sign-modal');
    if (!modal) return;
    modal.classList.remove('hidden');
    requestAnimationFrame(() => setupSignatureCanvas());
  }

  function closeSignatureModal() {
    $('quo-sign-modal')?.classList.add('hidden');
  }

  function saveSignatureFromCanvas() {
    const canvas = $('quo-sign-canvas');
    if (!canvas || !sigHasInk) {
      showToast('Anh/chị vui lòng ký tên vào khung trắng trước khi lưu.', 'error');
      return;
    }
    const dataUrl = canvas.toDataURL('image/png');
    quoState.signatureDataUrl = dataUrl;
    const uid = state.user?.id || state.user?.username || 'default';
    try {
      localStorage.setItem(LS_SIGN_PREFIX + uid, dataUrl);
    } catch {}
    renderSignaturePreview();
    closeSignatureModal();
    showToast('Đã lưu chữ ký tay!');
  }

  function removeSignatureBackgroundCanvas(img) {
    const maxW = 700;
    const maxH = 300;
    const scale = Math.min(maxW / (img.width || 1), maxH / (img.height || 1), 1);
    const w = Math.max(1, Math.round(img.width * scale));
    const h = Math.max(1, Math.round(img.height * scale));

    const canvas = document.createElement('canvas');
    canvas.width = w;
    canvas.height = h;
    const ctx = canvas.getContext('2d');
    ctx.drawImage(img, 0, 0, w, h);

    const imgData = ctx.getImageData(0, 0, w, h);
    const data = imgData.data;
    const totalPixels = w * h;

    // Kiểm tra xem ảnh đã có sẵn nền trong suốt (PNG đã tách nền) hay chưa
    let transparentCount = 0;
    for (let i = 3; i < data.length; i += 4) {
      if (data[i] < 20) transparentCount++;
    }
    const alreadyTransparent = transparentCount / totalPixels > 0.15;
    let removedBg = false;

    if (!alreadyTransparent) {
      // Lấy mẫu màu nền từ viền 4 cạnh ảnh
      let sumR = 0, sumG = 0, sumB = 0, cnt = 0;
      const samplePixel = (x, y) => {
        const idx = (y * w + x) * 4;
        if (data[idx + 3] < 200) return;
        sumR += data[idx];
        sumG += data[idx + 1];
        sumB += data[idx + 2];
        cnt++;
      };
      const stepX = Math.max(1, Math.floor(w / 24));
      const stepY = Math.max(1, Math.floor(h / 16));
      for (let x = 0; x < w; x += stepX) {
        samplePixel(x, 0);
        samplePixel(x, h - 1);
      }
      for (let y = 0; y < h; y += stepY) {
        samplePixel(0, y);
        samplePixel(w - 1, y);
      }

      if (cnt > 0) {
        const bgR = sumR / cnt;
        const bgG = sumG / cnt;
        const bgB = sumB / cnt;
        const bgLum = 0.299 * bgR + 0.587 * bgG + 0.114 * bgB;

        // Chỉ tách nền nếu nền là màu sáng (giấy trắng / xám nhạt)
        if (bgLum >= 140) {
          for (let i = 0; i < data.length; i += 4) {
            const a = data[i + 3];
            if (a < 15) continue;
            const r = data[i];
            const g = data[i + 1];
            const b = data[i + 2];
            const lum = 0.299 * r + 0.587 * g + 0.114 * b;
            const dist = Math.hypot(r - bgR, g - bgG, b - bgB);
            const dark = Math.max(0, bgLum - lum);

            if (dist < 40 && dark < 30) {
              data[i + 3] = 0;
            } else if (dist < 78 && dark < 58) {
              const t = Math.max((dist - 40) / 38, (dark - 30) / 28);
              data[i + 3] = Math.round(a * Math.max(0, Math.min(1, t)));
            }
          }
          ctx.putImageData(imgData, 0, 0);
          removedBg = true;
        }
      }
    }

    // Tự động cắt gọn phần viền trong suốt thừa quanh chữ ký
    const finalData = ctx.getImageData(0, 0, w, h).data;
    let minX = w, minY = h, maxX = -1, maxY = -1;
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        if (finalData[(y * w + x) * 4 + 3] > 24) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }

    if (maxX > minX && maxY > minY) {
      const pad = 8;
      const cw = maxX - minX + 1 + pad * 2;
      const ch = maxY - minY + 1 + pad * 2;
      const out = document.createElement('canvas');
      out.width = cw;
      out.height = ch;
      out.getContext('2d').drawImage(canvas, minX, minY, maxX - minX + 1, maxY - minY + 1, pad, pad, maxX - minX + 1, maxY - minY + 1);
      return { dataUrl: out.toDataURL('image/png'), removedBg: removedBg || alreadyTransparent };
    }

    return { dataUrl: canvas.toDataURL('image/png'), removedBg };
  }

  async function handleSignatureImageUpload(file) {
    if (!file || !String(file.type || '').startsWith('image/')) {
      showToast('Vui lòng chọn đúng tệp hình ảnh chữ ký.', 'error');
      return;
    }
    const objUrl = URL.createObjectURL(file);
    try {
      const img = await loadImageAsset(objUrl);
      if (!img) {
        showToast('Không đọc được ảnh chữ ký.', 'error');
        return;
      }
      const { dataUrl, removedBg } = removeSignatureBackgroundCanvas(img);
      quoState.signatureDataUrl = dataUrl;
      const uid = state.user?.id || state.user?.username || 'default';
      try {
        localStorage.setItem(LS_SIGN_PREFIX + uid, dataUrl);
      } catch {}
      renderSignaturePreview();
      showToast(removedBg ? 'Đã tải ảnh chữ ký và tự động tách nền!' : 'Đã tải ảnh chữ ký!');
    } catch (err) {
      showToast('Tải ảnh chữ ký thất bại: ' + (err?.message || 'lỗi không xác định'), 'error');
    } finally {
      URL.revokeObjectURL(objUrl);
    }
  }

  /* ==================== TẢI ẢNH LOGO TĨNH ==================== */
  function loadImageAsset(src) {
    return new Promise((resolve) => {
      if (!src) return resolve(null);
      const img = new Image();
      img.crossOrigin = 'anonymous';
      img.onload = () => resolve(img);
      img.onerror = () => resolve(null);
      img.src = src;
    });
  }

  async function fetchBinaryAsset(url) {
    try {
      const res = await fetch(url, { credentials: 'same-origin' });
      if (!res.ok) return null;
      const buf = await res.arrayBuffer();
      return new Uint8Array(buf);
    } catch {
      return null;
    }
  }

  function dataUrlToUint8Array(dataUrl) {
    if (!dataUrl || !dataUrl.includes(',')) return null;
    try {
      const b64 = dataUrl.split(',')[1];
      const bin = atob(b64);
      const out = new Uint8Array(bin.length);
      for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
      return out;
    } catch {
      return null;
    }
  }

  /* ==================== XUẤT ẢNH BÁO GIÁ PNG (THEO MẪU ĐÍNH KÈM) ==================== */
  function wrapCanvasText(ctx, text, maxWidth) {
    const raw = String(text || '');
    if (!raw) return [''];
    const paragraphs = raw.split('\n');
    const lines = [];
    for (const p of paragraphs) {
      const words = p.split(/\s+/);
      let current = '';
      for (const w of words) {
        const test = current ? `${current} ${w}` : w;
        if (ctx.measureText(test).width > maxWidth && current) {
          lines.push(current);
          current = w;
        } else {
          current = test;
        }
      }
      lines.push(current);
    }
    return lines;
  }

  function getActiveQuotationItems() {
    const valid = quoState.items.filter((it) => it.name.trim() || Number(it.price) > 0 || Number(it.origPrice) > 0);
    return valid.length > 0 ? valid : quoState.items;
  }

  async function renderQuotationCanvasBlob() {
    const [logoDmx, logoTgdd, sigImg] = await Promise.all([
      loadImageAsset('/assets/logo-dmx.png'),
      loadImageAsset('/assets/logo-tgdd.jpg'),
      quoState.signatureDataUrl ? loadImageAsset(quoState.signatureDataUrl) : Promise.resolve(null),
    ]);

    const items = getActiveQuotationItems();
    const total = calcTotal();
    const totalWords = numberToVietnameseWords(total);
    const branch = quoState.branch.trim() || getDefaultBranchName();
    const customer = quoState.customerName.trim() || 'Quý khách hàng';
    const dmy = formatIsoToDmy(quoState.quoteDate);
    const validUntil = addDaysIso(quoState.quoteDate, 7);

    // Kích thước A4 nét cao (width 1240px)
    const W = 1240;
    const PAD = 56;
    const innerW = W - PAD * 2;

    // Đo trước chiều cao động để không bao giờ bị cắt mất chữ
    const measureCanvas = document.createElement('canvas');
    measureCanvas.width = W;
    measureCanvas.height = 100;
    const mctx = measureCanvas.getContext('2d');

    const QUO_FONT = '"Segoe UI", -apple-system, BlinkMacSystemFont, "Roboto", "Helvetica Neue", Arial, sans-serif';
    const DMX_BLUE = '#0b4ea2';
    const DMX_GOLD = '#ffd400';
    const DMX_RED = '#c81e1e';

    const colWidths = [430, 145, 145, 70, 175, 163]; // tổng = 1128 = innerW
    mctx.font = `600 18px ${QUO_FONT}`;
    const itemLayouts = items.map((it) => {
      const nameLines = wrapCanvasText(mctx, it.name.trim() || '(Chưa nhập tên sản phẩm)', colWidths[0] - 20);
      mctx.font = `400 16px ${QUO_FONT}`;
      const promoLines = wrapCanvasText(mctx, it.promo.trim() || '-', colWidths[5] - 18);
      mctx.font = `600 18px ${QUO_FONT}`;
      const maxLines = Math.max(nameLines.length, promoLines.length, 1);
      const rowH = Math.max(54, maxLines * 24 + 22);
      return { it, nameLines, promoLines, rowH };
    });

    mctx.font = `400 17px ${QUO_FONT}`;
    const noteLinesWrapped = [];
    for (const line of quoState.notes) {
      noteLinesWrapped.push(...wrapCanvasText(mctx, line, innerW - 10));
    }
    const bankLinesWrapped = [];
    for (const line of quoState.bank) {
      bankLinesWrapped.push(...wrapCanvasText(mctx, line, innerW - 10));
    }

    const extraCustLines =
      (quoState.customerPhone.trim() ? 1 : 0) +
      (quoState.customerEmail.trim() ? 1 : 0) +
      (quoState.customerAddress.trim() ? 1 : 0);

    const tableBodyH = itemLayouts.reduce((s, r) => s + r.rowH, 0);
    const estH =
      230 + // header + logo + title
      96 +
      extraCustLines * 26 + // customer info
      58 + // intro line
      58 + // table header
      tableBodyH +
      56 + // total row
      44 + // words
      40 +
      noteLinesWrapped.length * 25 +
      44 +
      bankLinesWrapped.length * 25 +
      230; // footer + signature

    const H = Math.max(1200, estH);
    const canvas = document.createElement('canvas');
    canvas.width = W;
    canvas.height = H;
    const ctx = canvas.getContext('2d');

    // Nền trắng sạch
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, W, H);

    // Đường kẻ thương hiệu ĐMX xanh + vàng trên cùng
    let y = 36;
    ctx.fillStyle = DMX_BLUE;
    ctx.fillRect(PAD, y, innerW, 5);
    ctx.fillStyle = DMX_GOLD;
    ctx.fillRect(PAD, y + 5, innerW, 2);
    y += 18;

    // Logo TGDD + DMX bên phải
    const logoH = 44;
    let logoRightX = W - PAD;
    if (logoDmx) {
      const dw = Math.round((logoDmx.width / logoDmx.height) * logoH);
      ctx.drawImage(logoDmx, logoRightX - dw, y, dw, logoH);
      logoRightX -= dw + 8;
    }
    if (logoTgdd) {
      const tw = Math.round((logoTgdd.width / logoTgdd.height) * logoH);
      ctx.drawImage(logoTgdd, logoRightX - tw, y, tw, logoH);
    }

    // Thông tin công ty bên trái
    const companyTitle = quoState.company.trim() || DEFAULT_COMPANY_NAME;
    ctx.fillStyle = DMX_BLUE;
    ctx.font = `700 20px ${QUO_FONT}`;
    ctx.fillText(companyTitle, PAD, y + 20);
    ctx.font = `600 16px ${QUO_FONT}`;
    ctx.fillStyle = '#1e293b';
    ctx.fillText(`Địa Chỉ: ${branch}`, PAD, y + 45);
    ctx.font = `400 15.5px ${QUO_FONT}`;
    ctx.fillStyle = '#475569';
    ctx.fillText('Mã số thuế: 0303217354-097', PAD, y + 68);
    ctx.fillText('Điện thoại: 1900232461', PAD, y + 90);

    // Tiêu đề đỏ BẢNG BÁO GIÁ bên phải
    ctx.fillStyle = DMX_RED;
    ctx.font = `700 30px ${QUO_FONT}`;
    ctx.textAlign = 'right';
    ctx.fillText('BẢNG BÁO GIÁ', W - PAD, y + 88);
    ctx.textAlign = 'left';

    y += 108;

    // Thanh xanh thương hiệu "Kính gửi Quý khách" bên trái + Ngày báo giá bên phải
    const leftBarW = Math.round(innerW * 0.64);
    ctx.fillStyle = DMX_BLUE;
    ctx.fillRect(PAD, y, leftBarW, 38);
    ctx.fillStyle = '#ffffff';
    ctx.font = `700 19px ${QUO_FONT}`;
    ctx.fillText('Kính gửi Quý khách', PAD + 14, y + 26);

    ctx.fillStyle = '#0f172a';
    ctx.font = `700 17px ${QUO_FONT}`;
    ctx.fillText('Ngày báo giá:', PAD + leftBarW + 24, y + 25);
    ctx.textAlign = 'right';
    ctx.fillText(dmy, W - PAD, y + 25);
    ctx.textAlign = 'left';

    y += 46;

    // Thông tin khách hàng + Hiệu lực đến
    ctx.fillStyle = '#0f172a';
    ctx.font = `700 18px ${QUO_FONT}`;
    ctx.fillText(`Anh/Chị / Đơn vị : ${customer}`, PAD + 4, y + 20);
    ctx.font = `600 17px ${QUO_FONT}`;
    ctx.fillText('Hiệu lực đến:', PAD + leftBarW + 24, y + 20);
    ctx.textAlign = 'right';
    ctx.fillText(validUntil, W - PAD, y + 20);
    ctx.textAlign = 'left';
    y += 28;

    if (quoState.customerPhone.trim()) {
      ctx.font = `600 16px ${QUO_FONT}`;
      ctx.fillText(`Điện thoại         : ${quoState.customerPhone.trim()}`, PAD + 4, y + 18);
      y += 26;
    }
    if (quoState.customerEmail.trim()) {
      ctx.font = `600 16px ${QUO_FONT}`;
      ctx.fillText(`Email                 : ${quoState.customerEmail.trim()}`, PAD + 4, y + 18);
      y += 26;
    }
    if (quoState.customerAddress.trim()) {
      ctx.font = `600 16px ${QUO_FONT}`;
      ctx.fillText(`Địa chỉ              : ${quoState.customerAddress.trim()}`, PAD + 4, y + 18);
      y += 26;
    }

    y += 16;
    ctx.fillStyle = '#334155';
    ctx.font = `400 16.5px ${QUO_FONT}`;
    ctx.fillText(
      'Theo yêu cầu của Quý khách, chúng tôi xin báo đến Quý khách giá cả về sản phẩm mà Quý khách quan tâm, cụ thể như sau:',
      PAD,
      y + 16
    );
    y += 32;

    // Bảng sản phẩm — Header xanh ĐMX đồng nhất chữ trắng sạch đẹp
    const headers = ['Tên Sản Phẩm', 'Giá gốc', 'Đơn giá', 'SL', 'Thành Tiền\n(Đã có VAT)', 'Khuyến Mãi\n(Nếu Có)'];
    const headerH = 56;
    let cx = PAD;
    ctx.fillStyle = DMX_BLUE;
    ctx.fillRect(PAD, y, innerW, headerH);
    ctx.strokeStyle = DMX_BLUE;
    ctx.lineWidth = 1.2;
    ctx.strokeRect(PAD, y, innerW, headerH);

    ctx.strokeStyle = 'rgba(255, 255, 255, 0.28)';
    ctx.fillStyle = '#ffffff';
    ctx.font = `700 16.5px ${QUO_FONT}`;
    ctx.textAlign = 'center';
    for (let i = 0; i < headers.length; i++) {
      const cw = colWidths[i];
      if (i > 0) {
        ctx.beginPath();
        ctx.moveTo(cx, y);
        ctx.lineTo(cx, y + headerH);
        ctx.stroke();
      }
      const hLines = headers[i].split('\n');
      if (hLines.length === 1) {
        ctx.fillText(hLines[0], cx + cw / 2, y + 34);
      } else {
        ctx.fillText(hLines[0], cx + cw / 2, y + 24);
        ctx.fillText(hLines[1], cx + cw / 2, y + 45);
      }
      cx += cw;
    }
    y += headerH;

    // Các dòng sản phẩm
    for (let idx = 0; idx < itemLayouts.length; idx++) {
      const { it, nameLines, promoLines, rowH } = itemLayouts[idx];
      const sub = (Number(it.price) || 0) * Math.max(1, Number(it.qty) || 1);

      ctx.fillStyle = idx % 2 === 1 ? '#f8fafc' : '#ffffff';
      ctx.fillRect(PAD, y, innerW, rowH);
      ctx.strokeStyle = '#cbd5e1';
      ctx.lineWidth = 1;
      ctx.strokeRect(PAD, y, innerW, rowH);

      cx = PAD;
      for (let i = 0; i < colWidths.length; i++) {
        if (i > 0) {
          ctx.beginPath();
          ctx.moveTo(cx, y);
          ctx.lineTo(cx, y + rowH);
          ctx.stroke();
        }
        cx += colWidths[i];
      }

      // Cột 0: Tên SP
      ctx.fillStyle = '#0f172a';
      ctx.font = `600 17.5px ${QUO_FONT}`;
      ctx.textAlign = 'left';
      const nameStartY = y + (rowH - nameLines.length * 24) / 2 + 18;
      nameLines.forEach((ln, li) => {
        ctx.fillText(ln, PAD + 10, nameStartY + li * 24);
      });

      const midY = y + rowH / 2 + 6;
      // Cột 1: Giá gốc
      ctx.textAlign = 'right';
      ctx.fillStyle = '#1e293b';
      ctx.font = `600 17px ${QUO_FONT}`;
      ctx.fillText(it.origPrice > 0 ? formatMoney(it.origPrice) : '-', PAD + colWidths[0] + colWidths[1] - 10, midY);

      // Cột 2: Đơn giá
      ctx.fillStyle = '#0f172a';
      ctx.font = `700 17px ${QUO_FONT}`;
      ctx.fillText(formatMoney(it.price), PAD + colWidths[0] + colWidths[1] + colWidths[2] - 10, midY);

      // Cột 3: SL
      ctx.textAlign = 'center';
      ctx.fillText(
        String(Math.max(1, Number(it.qty) || 1)),
        PAD + colWidths[0] + colWidths[1] + colWidths[2] + colWidths[3] / 2,
        midY
      );

      // Cột 4: Thành tiền
      ctx.textAlign = 'right';
      ctx.fillStyle = DMX_RED;
      ctx.font = `700 17.5px ${QUO_FONT}`;
      ctx.fillText(
        formatMoney(sub),
        PAD + colWidths[0] + colWidths[1] + colWidths[2] + colWidths[3] + colWidths[4] - 10,
        midY
      );

      // Cột 5: Khuyến mãi
      ctx.textAlign = 'left';
      ctx.fillStyle = '#0f172a';
      ctx.font = `600 16.5px ${QUO_FONT}`;
      const promoStartY = y + (rowH - promoLines.length * 22) / 2 + 16;
      const promoX = PAD + colWidths[0] + colWidths[1] + colWidths[2] + colWidths[3] + colWidths[4] + 10;
      promoLines.forEach((ln, li) => {
        ctx.fillText(ln, promoX, promoStartY + li * 22);
      });

      y += rowH;
    }

    // Dòng TỔNG TIỀN (VAT)
    const totalRowH = 52;
    ctx.fillStyle = '#eff6ff';
    ctx.fillRect(PAD, y, innerW, totalRowH);
    ctx.strokeStyle = DMX_BLUE;
    ctx.lineWidth = 1.4;
    ctx.strokeRect(PAD, y, innerW, totalRowH);

    const totalColStart = PAD + colWidths[0] + colWidths[1] + colWidths[2] + colWidths[3];
    ctx.strokeStyle = '#cbd5e1';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(totalColStart, y);
    ctx.lineTo(totalColStart, y + totalRowH);
    ctx.moveTo(totalColStart + colWidths[4], y);
    ctx.lineTo(totalColStart + colWidths[4], y + totalRowH);
    ctx.stroke();

    ctx.fillStyle = DMX_BLUE;
    ctx.font = `700 19px ${QUO_FONT}`;
    ctx.textAlign = 'left';
    ctx.fillText('TỔNG TIỀN (ĐÃ BAO GỒM VAT)', PAD + 14, y + 33);

    ctx.fillStyle = DMX_RED;
    ctx.font = `700 21px ${QUO_FONT}`;
    ctx.textAlign = 'right';
    ctx.fillText(`${formatMoney(total)} đ`, totalColStart + colWidths[4] - 10, y + 33);
    ctx.textAlign = 'left';
    y += totalRowH + 10;

    // Bằng chữ
    ctx.fillStyle = '#334155';
    ctx.font = `italic 600 16.5px ${QUO_FONT}`;
    ctx.fillText(`Bằng chữ: ${totalWords}`, PAD, y + 20);
    y += 42;

    // Ghi chú
    ctx.fillStyle = DMX_BLUE;
    ctx.font = `700 18px ${QUO_FONT}`;
    ctx.fillText('Ghi Chú:', PAD, y + 18);
    y += 28;
    ctx.font = `400 16.5px ${QUO_FONT}`;
    ctx.fillStyle = '#1e293b';
    for (const ln of noteLinesWrapped) {
      ctx.fillText(ln, PAD + 6, y + 16);
      y += 25;
    }

    y += 14;
    // Thông tin chuyển khoản
    ctx.fillStyle = DMX_BLUE;
    ctx.font = `700 18px ${QUO_FONT}`;
    ctx.fillText('Thông Tin Chuyển Khoản:', PAD, y + 18);
    y += 28;
    ctx.font = `600 16.5px ${QUO_FONT}`;
    ctx.fillStyle = '#1e293b';
    for (const ln of bankLinesWrapped) {
      ctx.fillText(ln, PAD + 6, y + 16);
      y += 25;
    }

    y += 24;
    // Câu cảm ơn & Đại diện cửa hàng
    ctx.fillStyle = '#0f172a';
    ctx.font = `700 17px ${QUO_FONT}`;
    ctx.fillText('Cảm ơn Quý khách đã cộng tác với Thế Giới Di Động và Điện máy XANH!', PAD, y + 18);
    y += 42;

    const sigCenterX = PAD + 190;
    ctx.textAlign = 'center';
    ctx.fillStyle = DMX_BLUE;
    ctx.font = `700 18px ${QUO_FONT}`;
    ctx.fillText('ĐẠI DIỆN CỬA HÀNG', sigCenterX, y + 18);
    ctx.font = `italic 400 15px ${QUO_FONT}`;
    ctx.fillStyle = '#475569';
    ctx.fillText('(KÝ TÊN VÀ ĐÓNG DẤU)', sigCenterX, y + 40);

    if (sigImg) {
      const maxSigW = 240;
      const maxSigH = 105;
      const scale = Math.min(maxSigW / sigImg.width, maxSigH / sigImg.height, 1);
      const sw = Math.round(sigImg.width * scale);
      const sh = Math.round(sigImg.height * scale);
      ctx.drawImage(sigImg, sigCenterX - sw / 2, y + 50, sw, sh);
    }

    const signerLabel = quoState.signerName.trim();
    if (signerLabel) {
      ctx.fillStyle = '#0f172a';
      ctx.font = `700 18px ${QUO_FONT}`;
      ctx.fillText(signerLabel, sigCenterX, y + 174);
    }
    ctx.textAlign = 'left';

    return new Promise((resolve) => {
      canvas.toBlob((blob) => resolve(blob), 'image/png', 0.96);
    });
  }

  async function openQuotationPreview() {
    const modal = $('quo-preview-modal');
    const imgEl = $('quo-preview-img');
    const loadingEl = $('quo-preview-loading');
    if (!modal || !imgEl) return;

    modal.classList.remove('hidden');
    if (loadingEl) loadingEl.classList.remove('hidden');
    imgEl.classList.add('hidden');

    if (quoState.previewUrl) {
      URL.revokeObjectURL(quoState.previewUrl);
      quoState.previewUrl = '';
    }

    const blob = await renderQuotationCanvasBlob();
    if (!blob) {
      showToast('Không tạo được ảnh báo giá.', 'error');
      modal.classList.add('hidden');
      return;
    }

    quoState.previewBlob = blob;
    quoState.previewUrl = URL.createObjectURL(blob);
    imgEl.src = quoState.previewUrl;
    imgEl.classList.remove('hidden');
    if (loadingEl) loadingEl.classList.add('hidden');
  }

  function makeSafeFileName(ext) {
    const cust = (quoState.customerName.trim() || 'KhachHang')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[đĐ]/g, 'd')
      .replace(/[^a-zA-Z0-9_-]+/g, '_')
      .replace(/^_+|_+$/g, '')
      .slice(0, 32);
    const d = quoState.quoteDate.replace(/-/g, '');
    return `Bao_Gia_${cust || 'DMX'}_${d}.${ext}`;
  }

  async function shareQuotationImage() {
    if (!quoState.previewBlob) return;
    const filename = makeSafeFileName('png');
    const file = new File([quoState.previewBlob], filename, { type: 'image/png' });
    if (navigator.share && (!navigator.canShare || navigator.canShare({ files: [file] }))) {
      try {
        await navigator.share({
          title: `Bảng báo giá - ${quoState.customerName.trim() || 'Điện máy XANH'}`,
          files: [file],
        });
        return;
      } catch (err) {
        if (err && err.name === 'AbortError') return;
      }
    }
    downloadBlob(quoState.previewBlob, filename);
    showToast('Đã tải ảnh báo giá về máy!');
  }

  function downloadBlob(blob, filename) {
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    setTimeout(() => {
      document.body.removeChild(a);
      URL.revokeObjectURL(url);
    }, 300);
  }

  /* ==================== XUẤT FILE EXCEL .XLSX CÓ LOGO + CHỮ KÝ (OOXML THUẦN JS) ==================== */
  const CRC32_TABLE = (() => {
    const t = new Uint32Array(256);
    for (let i = 0; i < 256; i++) {
      let c = i;
      for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      t[i] = c >>> 0;
    }
    return t;
  })();

  function crc32(bytes) {
    let c = 0xffffffff;
    for (let i = 0; i < bytes.length; i++) {
      c = CRC32_TABLE[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
    }
    return (c ^ 0xffffffff) >>> 0;
  }

  function buildZipStore(entries) {
    const enc = new TextEncoder();
    const localParts = [];
    const centralParts = [];
    let offset = 0;

    for (const entry of entries) {
      const nameBytes = enc.encode(entry.name);
      const dataBytes = typeof entry.data === 'string' ? enc.encode(entry.data) : entry.data;
      const crc = crc32(dataBytes);
      const size = dataBytes.length;

      // Local file header (30 bytes + name)
      const lh = new Uint8Array(30 + nameBytes.length);
      const lv = new DataView(lh.buffer);
      lv.setUint32(0, 0x04034b50, true);
      lv.setUint16(4, 20, true);
      lv.setUint16(6, 0x0800, true); // UTF-8
      lv.setUint16(8, 0, true); // STORE
      lv.setUint16(10, 0, true);
      lv.setUint16(12, 0x5621, true);
      lv.setUint32(14, crc, true);
      lv.setUint32(18, size, true);
      lv.setUint32(22, size, true);
      lv.setUint16(26, nameBytes.length, true);
      lv.setUint16(28, 0, true);
      lh.set(nameBytes, 30);

      localParts.push(lh, dataBytes);

      // Central directory header (46 bytes + name)
      const ch = new Uint8Array(46 + nameBytes.length);
      const cv = new DataView(ch.buffer);
      cv.setUint32(0, 0x02014b50, true);
      cv.setUint16(4, 20, true);
      cv.setUint16(6, 20, true);
      cv.setUint16(8, 0x0800, true);
      cv.setUint16(10, 0, true);
      cv.setUint16(12, 0, true);
      cv.setUint16(14, 0x5621, true);
      cv.setUint32(16, crc, true);
      cv.setUint32(20, size, true);
      cv.setUint32(24, size, true);
      cv.setUint16(28, nameBytes.length, true);
      cv.setUint16(30, 0, true);
      cv.setUint16(32, 0, true);
      cv.setUint16(34, 0, true);
      cv.setUint16(36, 0, true);
      cv.setUint32(38, 0, true);
      cv.setUint32(42, offset, true);
      ch.set(nameBytes, 46);

      centralParts.push(ch);
      offset += lh.length + dataBytes.length;
    }

    const centralSize = centralParts.reduce((s, p) => s + p.length, 0);
    const eocd = new Uint8Array(22);
    const ev = new DataView(eocd.buffer);
    ev.setUint32(0, 0x06054b50, true);
    ev.setUint16(4, 0, true);
    ev.setUint16(6, 0, true);
    ev.setUint16(8, entries.length, true);
    ev.setUint16(10, entries.length, true);
    ev.setUint32(12, centralSize, true);
    ev.setUint32(16, offset, true);
    ev.setUint16(20, 0, true);

    const totalLen = offset + centralSize + 22;
    const out = new Uint8Array(totalLen);
    let pos = 0;
    for (const p of localParts) {
      out.set(p, pos);
      pos += p.length;
    }
    for (const p of centralParts) {
      out.set(p, pos);
      pos += p.length;
    }
    out.set(eocd, pos);
    return out;
  }

  function xmlEsc(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function buildQuotationXlsxBytes(payload) {
    const {
      branch,
      customerName,
      customerPhone,
      customerEmail,
      customerAddress,
      quoteDate,
      items,
      notes,
      bank,
      signerName,
      logoDmxBytes,
      logoTgddBytes,
      sigPngBytes,
    } = payload;

    const dmy = formatIsoToDmy(quoteDate);
    const validUntil = addDaysIso(quoteDate, 7);
    const total = items.reduce((s, it) => s + (Number(it.price) || 0) * Math.max(1, Number(it.qty) || 1), 0);
    const totalWords = numberToVietnameseWords(total);

    // Style indices (styles.xml):
    // 0: default (Arial 10)
    // 1: Company Title Bold 12
    // 2: Bold 10 left
    // 3: Red Bold 14 right ("BẢNG BÁO GIÁ")
    // 4: Black fill White Bold 13 left ("Kính gởi Quý khách")
    // 5: Bold 10 right (Date values)
    // 6: Table Header (Blue #0066CC, Yellow #FFFF00 Bold 11, center, wrap, border)
    // 7: Product Name cell (11, left, wrap, border)
    // 8: Money cell (11, right, #,##0, border)
    // 9: Qty cell (11, center, #,##0, border)
    // 10: Promo cell (10, left, wrap, border)
    // 11: Total label (Bold 12, left, light blue fill #EFF6FF, border)
    // 12: Total money (Bold 12, red #DC2626, right, #,##0, light blue fill, border)
    // 13: Italic 10 left (Bằng chữ)
    // 14: Normal 10 left wrap (Ghi chú / CK)
    // 15: Center Bold 11 (ĐẠI DIỆN CỬA HÀNG / Tên người ký)
    // 16: Center Italic 10 (KÝ TÊN VÀ ĐÓNG DẤU)
    // 17: Top thick black border bar
    // 18: Total empty trailing cell (light blue fill, border)

    const cellStr = (ref, val, s = 0) =>
      `<c r="${ref}" t="inlineStr" s="${s}"><is><t xml:space="preserve">${xmlEsc(val)}</t></is></c>`;
    const cellNum = (ref, num, s = 0) => `<c r="${ref}" s="${s}"><v>${Number(num) || 0}</v></c>`;
    const cellFormula = (ref, f, val, s = 0) =>
      `<c r="${ref}" s="${s}"><f>${xmlEsc(f)}</f><v>${Number(val) || 0}</v></c>`;

    const rows = [];
    const merges = [];

    // Row 1: Top black bar across B1:G1
    rows.push(`<row r="1" ht="8" customHeight="1">${['B', 'C', 'D', 'E', 'F', 'G'].map((c) => `<c r="${c}1" s="17"/>`).join('')}</row>`);
    // Row 2: Company Name
    rows.push(`<row r="2" ht="22" customHeight="1">${cellStr('B2', opts.company || DEFAULT_COMPANY_NAME, 1)}</row>`);
    merges.push('B2:D2');
    // Row 3: Branch / Address
    rows.push(`<row r="3" ht="18" customHeight="1">${cellStr('B3', `Địa Chỉ: ${branch}`, 2)}</row>`);
    merges.push('B3:D3');
    // Row 4: Tax code + Phone + Red Title
    rows.push(
      `<row r="4" ht="24" customHeight="1">${cellStr('B4', 'Mã số thuế: 0303217354-097  |  Điện thoại: 1900232461', 2)}${cellStr('F4', 'BẢNG BÁO GIÁ', 3)}</row>`
    );
    merges.push('B4:D4', 'F4:G4');
    // Row 5: Black header bar + Ngày báo giá
    rows.push(
      `<row r="5" ht="24" customHeight="1">${cellStr('B5', 'Kính gởi Quý khách', 4)}${['C', 'D', 'E']
        .map((c) => `<c r="${c}5" s="4"/>`)
        .join('')}${cellStr('F5', 'Ngày báo giá:', 2)}${cellStr('G5', dmy, 5)}</row>`
    );
    merges.push('B5:E5');
    // Row 6: Customer Name + Hiệu lực đến
    rows.push(
      `<row r="6" ht="19" customHeight="1">${cellStr('B6', `Anh/Chị / Đơn vị : ${customerName || 'Quý khách hàng'}`, 2)}${cellStr('F6', 'Hiệu lực đến:', 2)}${cellStr('G6', validUntil, 5)}</row>`
    );
    merges.push('B6:E6');
    // Row 7: Phone
    rows.push(`<row r="7" ht="18" customHeight="1">${cellStr('B7', `Điện thoại         : ${customerPhone || ''}`, 2)}</row>`);
    merges.push('B7:E7');
    // Row 8: Email
    rows.push(`<row r="8" ht="18" customHeight="1">${cellStr('B8', `Email                 : ${customerEmail || ''}`, 2)}</row>`);
    merges.push('B8:E8');
    // Row 9: Address
    rows.push(`<row r="9" ht="18" customHeight="1">${cellStr('B9', `Địa chỉ              : ${customerAddress || ''}`, 2)}</row>`);
    merges.push('B9:G9');
    // Row 10: Intro sentence
    rows.push(
      `<row r="10" ht="22" customHeight="1">${cellStr(
        'B10',
        'Theo yêu cầu của Quý khách, chúng tôi xin báo đến Quý khách giá cả về sản phẩm mà Quý khách quan tâm, cụ thể như sau:',
        14
      )}</row>`
    );
    merges.push('B10:G10');

    // Row 11: Table Header (B11:G11)
    rows.push(
      `<row r="11" ht="34" customHeight="1">${cellStr('B11', 'Tên Sản Phẩm', 6)}${cellStr('C11', 'Giá gốc', 6)}${cellStr(
        'D11',
        'Đơn giá',
        6
      )}${cellStr('E11', 'SL', 6)}${cellStr('F11', 'Thành Tiền\nĐã Có VAT', 6)}${cellStr('G11', 'Khuyến Mãi\n(Nếu Có)', 6)}</row>`
    );

    const firstItemRow = 12;
    let curRow = firstItemRow;
    for (const it of items) {
      const qty = Math.max(1, Number(it.qty) || 1);
      const price = Math.max(0, Number(it.price) || 0);
      const orig = Math.max(0, Number(it.origPrice) || 0);
      const sub = price * qty;
      const estLines = Math.max(1, Math.ceil((it.name || '').length / 42), Math.ceil((it.promo || '').length / 22));
      const rowH = Math.max(26, estLines * 18 + 8);
      rows.push(
        `<row r="${curRow}" ht="${rowH}" customHeight="1">` +
          cellStr(`B${curRow}`, it.name || '', 7) +
          cellNum(`C${curRow}`, orig, 8) +
          cellNum(`D${curRow}`, price, 8) +
          cellNum(`E${curRow}`, qty, 9) +
          cellFormula(`F${curRow}`, `D${curRow}*E${curRow}`, sub, 8) +
          cellStr(`G${curRow}`, it.promo || '', 10) +
          `</row>`
      );
      curRow++;
    }
    const lastItemRow = curRow - 1;

    // Total Row
    const totalRow = curRow;
    rows.push(
      `<row r="${totalRow}" ht="28" customHeight="1">` +
        cellStr(`B${totalRow}`, 'TỔNG TIỀN (VAT)', 11) +
        `<c r="C${totalRow}" s="11"/><c r="D${totalRow}" s="11"/><c r="E${totalRow}" s="11"/>` +
        cellFormula(`F${totalRow}`, `SUM(F${firstItemRow}:F${lastItemRow})`, total, 12) +
        `<c r="G${totalRow}" s="18"/>` +
        `</row>`
    );
    merges.push(`B${totalRow}:E${totalRow}`);
    curRow++;

    // Bằng chữ
    rows.push(`<row r="${curRow}" ht="20" customHeight="1">${cellStr(`B${curRow}`, `Bằng chữ: ${totalWords}`, 13)}</row>`);
    merges.push(`B${curRow}:G${curRow}`);
    curRow += 2;

    // Ghi chú
    rows.push(`<row r="${curRow}" ht="20" customHeight="1">${cellStr(`B${curRow}`, 'Ghi Chú:', 2)}</row>`);
    curRow++;
    for (const ln of notes) {
      rows.push(`<row r="${curRow}" ht="18" customHeight="1">${cellStr(`B${curRow}`, ln, 14)}</row>`);
      merges.push(`B${curRow}:G${curRow}`);
      curRow++;
    }
    curRow++;

    // Thông tin chuyển khoản
    rows.push(`<row r="${curRow}" ht="20" customHeight="1">${cellStr(`B${curRow}`, 'Thông Tin Chuyển Khoản:', 2)}</row>`);
    curRow++;
    for (const ln of bank) {
      rows.push(`<row r="${curRow}" ht="18" customHeight="1">${cellStr(`B${curRow}`, ln, 14)}</row>`);
      merges.push(`B${curRow}:G${curRow}`);
      curRow++;
    }
    curRow++;

    // Cảm ơn & Đại diện cửa hàng
    rows.push(
      `<row r="${curRow}" ht="20" customHeight="1">${cellStr(
        `B${curRow}`,
        'Cảm ơn Quý khách đã cộng tác với Thế Giới Di Động và Điện máy XANH',
        2
      )}</row>`
    );
    merges.push(`B${curRow}:G${curRow}`);
    curRow++;

    const sigTitleRow = curRow;
    rows.push(`<row r="${curRow}" ht="20" customHeight="1">${cellStr(`B${curRow}`, 'ĐẠI DIỆN CỬA HÀNG', 15)}</row>`);
    curRow++;
    rows.push(`<row r="${curRow}" ht="18" customHeight="1">${cellStr(`B${curRow}`, '(KÝ TÊN VÀ ĐÓNG DẤU)', 16)}</row>`);
    curRow++;

    // Chừa 4 dòng trống cho chữ ký tay
    const sigAnchorRow0 = curRow - 1; // 0-indexed row for drawing
    for (let k = 0; k < 4; k++) {
      rows.push(`<row r="${curRow}" ht="20" customHeight="1"/>`);
      curRow++;
    }
    if (signerName) {
      rows.push(`<row r="${curRow}" ht="22" customHeight="1">${cellStr(`B${curRow}`, signerName, 15)}</row>`);
    }

    // Chuẩn bị media & drawing (Logo TGDD, Logo DMX, và Chữ ký tay nếu có)
    const mediaEntries = [];
    const drawingRels = [];
    const drawingAnchors = [];
    let picId = 1;

    if (logoTgddBytes && logoTgddBytes.length > 0) {
      const rId = `rId${picId}`;
      mediaEntries.push({ name: 'xl/media/logo-tgdd.jpg', data: logoTgddBytes });
      drawingRels.push(
        `<Relationship Id="${rId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/logo-tgdd.jpg"/>`
      );
      drawingAnchors.push(`
        <xdr:oneCellAnchor>
          <xdr:from><xdr:col>5</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>1</xdr:row><xdr:rowOff>30000</xdr:rowOff></xdr:from>
          <xdr:ext cx="1280000" cy="340000"/>
          <xdr:pic>
            <xdr:nvPicPr><xdr:cNvPr id="${picId}" name="Logo TGDD"/><xdr:cNvPicPr><a:picLocks noChangeAspect="1"/></xdr:cNvPicPr></xdr:nvPicPr>
            <xdr:blipFill><a:blip r:embed="${rId}"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>
            <xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr>
          </xdr:pic>
          <xdr:clientData/>
        </xdr:oneCellAnchor>`);
      picId++;
    }

    if (logoDmxBytes && logoDmxBytes.length > 0) {
      const rId = `rId${picId}`;
      mediaEntries.push({ name: 'xl/media/logo-dmx.png', data: logoDmxBytes });
      drawingRels.push(
        `<Relationship Id="${rId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/logo-dmx.png"/>`
      );
      drawingAnchors.push(`
        <xdr:oneCellAnchor>
          <xdr:from><xdr:col>6</xdr:col><xdr:colOff>180000</xdr:colOff><xdr:row>1</xdr:row><xdr:rowOff>30000</xdr:rowOff></xdr:from>
          <xdr:ext cx="1450000" cy="340000"/>
          <xdr:pic>
            <xdr:nvPicPr><xdr:cNvPr id="${picId}" name="Logo DMX"/><xdr:cNvPicPr><a:picLocks noChangeAspect="1"/></xdr:cNvPicPr></xdr:nvPicPr>
            <xdr:blipFill><a:blip r:embed="${rId}"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>
            <xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr>
          </xdr:pic>
          <xdr:clientData/>
        </xdr:oneCellAnchor>`);
      picId++;
    }

    if (sigPngBytes && sigPngBytes.length > 0) {
      const rId = `rId${picId}`;
      mediaEntries.push({ name: 'xl/media/signature.png', data: sigPngBytes });
      drawingRels.push(
        `<Relationship Id="${rId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/signature.png"/>`
      );
      drawingAnchors.push(`
        <xdr:oneCellAnchor>
          <xdr:from><xdr:col>1</xdr:col><xdr:colOff>720000</xdr:colOff><xdr:row>${sigAnchorRow0}</xdr:row><xdr:rowOff>20000</xdr:rowOff></xdr:from>
          <xdr:ext cx="1600000" cy="760000"/>
          <xdr:pic>
            <xdr:nvPicPr><xdr:cNvPr id="${picId}" name="Chu Ky"/><xdr:cNvPicPr><a:picLocks noChangeAspect="1"/></xdr:cNvPicPr></xdr:nvPicPr>
            <xdr:blipFill><a:blip r:embed="${rId}"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>
            <xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr>
          </xdr:pic>
          <xdr:clientData/>
        </xdr:oneCellAnchor>`);
      picId++;
    }

    const hasDrawing = drawingAnchors.length > 0;

    const sheetXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">` +
      `<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>` +
      `<sheetViews><sheetView workbookViewId="0"/></sheetViews>` +
      `<cols>` +
      `<col min="1" max="1" width="2" customWidth="1"/>` +
      `<col min="2" max="2" width="46" customWidth="1"/>` +
      `<col min="3" max="3" width="14" customWidth="1"/>` +
      `<col min="4" max="4" width="14" customWidth="1"/>` +
      `<col min="5" max="5" width="7" customWidth="1"/>` +
      `<col min="6" max="6" width="18" customWidth="1"/>` +
      `<col min="7" max="7" width="24" customWidth="1"/>` +
      `</cols>` +
      `<sheetData>${rows.join('')}</sheetData>` +
      `<mergeCells count="${merges.length}">${merges.map((m) => `<mergeCell ref="${m}"/>`).join('')}</mergeCells>` +
      `<pageMargins left="0.4" right="0.4" top="0.5" bottom="0.5" header="0.2" footer="0.2"/>` +
      `<pageSetup paperSize="9" orientation="portrait" fitToWidth="1" fitToHeight="1"/>` +
      (hasDrawing ? `<drawing r:id="rId1"/>` : '') +
      `</worksheet>`;

    const stylesXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">` +
      `<numFmts count="1"><numFmt numFmtId="164" formatCode="#,##0"/></numFmts>` +
      `<fonts count="10">` +
      `<font><sz val="10"/><name val="Arial"/></font>` + // 0
      `<font><b/><sz val="12"/><name val="Arial"/></font>` + // 1
      `<font><b/><sz val="10"/><name val="Arial"/></font>` + // 2
      `<font><b/><sz val="14"/><color rgb="FFFF0000"/><name val="Arial"/></font>` + // 3
      `<font><b/><sz val="13"/><color rgb="FFFFFFFF"/><name val="Arial"/></font>` + // 4
      `<font><b/><sz val="11"/><color rgb="FFFFFF00"/><name val="Arial"/></font>` + // 5
      `<font><sz val="11"/><name val="Arial"/></font>` + // 6
      `<font><b/><sz val="12"/><name val="Arial"/></font>` + // 7
      `<font><b/><sz val="12"/><color rgb="FFDC2626"/><name val="Arial"/></font>` + // 8
      `<font><i/><sz val="10"/><name val="Arial"/></font>` + // 9
      `</fonts>` +
      `<fills count="5">` +
      `<fill><patternFill patternType="none"/></fill>` + // 0
      `<fill><patternFill patternType="gray125"/></fill>` + // 1
      `<fill><patternFill patternType="solid"><fgColor rgb="FF000000"/><bgColor indexed="64"/></patternFill></fill>` + // 2 black
      `<fill><patternFill patternType="solid"><fgColor rgb="FF0066CC"/><bgColor indexed="64"/></patternFill></fill>` + // 3 blue
      `<fill><patternFill patternType="solid"><fgColor rgb="FFEFF6FF"/><bgColor indexed="64"/></patternFill></fill>` + // 4 soft blue
      `</fills>` +
      `<borders count="3">` +
      `<border><left/><right/><top/><bottom/><diagonal/></border>` + // 0
      `<border><left style="thin"><color rgb="FF334155"/></left><right style="thin"><color rgb="FF334155"/></right><top style="thin"><color rgb="FF334155"/></top><bottom style="thin"><color rgb="FF334155"/></bottom><diagonal/></border>` + // 1 thin box
      `<border><left/><right/><top/><bottom style="thick"><color rgb="FF000000"/></bottom><diagonal/></border>` + // 2 top rule
      `</borders>` +
      `<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>` +
      `<cellXfs count="19">` +
      `<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>` + // 0
      `<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>` + // 1 Company Title
      `<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>` + // 2 Bold 10
      `<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>` + // 3 Red Title
      `<xf numFmtId="0" fontId="4" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="left" vertical="center" indent="1"/></xf>` + // 4 Black bar
      `<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>` + // 5 Bold right
      `<xf numFmtId="0" fontId="5" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf>` + // 6 Table Header
      `<xf numFmtId="0" fontId="6" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center" wrapText="1"/></xf>` + // 7 Prod name
      `<xf numFmtId="164" fontId="6" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>` + // 8 Money
      `<xf numFmtId="164" fontId="6" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>` + // 9 Qty
      `<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center" wrapText="1"/></xf>` + // 10 Promo
      `<xf numFmtId="0" fontId="7" fillId="4" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="center"/></xf>` + // 11 Total Label
      `<xf numFmtId="164" fontId="8" fillId="4" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>` + // 12 Total Money
      `<xf numFmtId="0" fontId="9" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1"><alignment horizontal="left" vertical="center" wrapText="1"/></xf>` + // 13 Italic words
      `<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment horizontal="left" vertical="center" wrapText="1"/></xf>` + // 14 Normal wrap
      `<xf numFmtId="0" fontId="7" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>` + // 15 Center Bold
      `<xf numFmtId="0" fontId="9" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>` + // 16 Center Italic
      `<xf numFmtId="0" fontId="0" fillId="0" borderId="2" xfId="0" applyBorder="1"/>` + // 17 Top rule
      `<xf numFmtId="0" fontId="0" fillId="4" borderId="1" xfId="0" applyFill="1" applyBorder="1"/>` + // 18 Total trailing
      `</cellXfs>` +
      `</styleSheet>`;

    const contentTypesXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">` +
      `<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>` +
      `<Default Extension="xml" ContentType="application/xml"/>` +
      `<Default Extension="png" ContentType="image/png"/>` +
      `<Default Extension="jpg" ContentType="image/jpeg"/>` +
      `<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>` +
      `<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>` +
      `<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>` +
      (hasDrawing
        ? `<Override PartName="/xl/drawings/drawing1.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/>`
        : '') +
      `</Types>`;

    const rootRelsXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">` +
      `<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>` +
      `</Relationships>`;

    const workbookXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">` +
      `<sheets><sheet name="Bao Gia" sheetId="1" r:id="rId1"/></sheets>` +
      `</workbook>`;

    const workbookRelsXml =
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
      `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">` +
      `<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>` +
      `<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>` +
      `</Relationships>`;

    const zipEntries = [
      { name: '[Content_Types].xml', data: contentTypesXml },
      { name: '_rels/.rels', data: rootRelsXml },
      { name: 'xl/workbook.xml', data: workbookXml },
      { name: 'xl/_rels/workbook.xml.rels', data: workbookRelsXml },
      { name: 'xl/styles.xml', data: stylesXml },
      { name: 'xl/worksheets/sheet1.xml', data: sheetXml },
    ];

    if (hasDrawing) {
      const sheetRelsXml =
        `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
        `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">` +
        `<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/drawing" Target="../drawings/drawing1.xml"/>` +
        `</Relationships>`;

      const drawingXml =
        `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
        `<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" ` +
        `xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" ` +
        `xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">` +
        drawingAnchors.join('') +
        `</xdr:wsDr>`;

      const drawingRelsXml =
        `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>` +
        `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">` +
        drawingRels.join('') +
        `</Relationships>`;

      zipEntries.push(
        { name: 'xl/worksheets/_rels/sheet1.xml.rels', data: sheetRelsXml },
        { name: 'xl/drawings/drawing1.xml', data: drawingXml },
        { name: 'xl/drawings/_rels/drawing1.xml.rels', data: drawingRelsXml },
        ...mediaEntries
      );
    }

    return buildZipStore(zipEntries);
  }

  async function exportQuotationExcel() {
    const btn = $('btn-quo-export-xlsx');
    if (btn) btn.disabled = true;
    try {
      const [logoDmxBytes, logoTgddBytes] = await Promise.all([
        fetchBinaryAsset('/assets/logo-dmx.png'),
        fetchBinaryAsset('/assets/logo-tgdd.jpg'),
      ]);
      const sigPngBytes = quoState.signatureDataUrl ? dataUrlToUint8Array(quoState.signatureDataUrl) : null;

      const bytes = buildQuotationXlsxBytes({
        company: quoState.company.trim() || DEFAULT_COMPANY_NAME,
        branch: quoState.branch.trim() || getDefaultBranchName(),
        customerName: quoState.customerName.trim(),
        customerPhone: quoState.customerPhone.trim(),
        customerEmail: quoState.customerEmail.trim(),
        customerAddress: quoState.customerAddress.trim(),
        quoteDate: quoState.quoteDate,
        items: getActiveQuotationItems(),
        notes: quoState.notes,
        bank: quoState.bank,
        signerName: quoState.signerName.trim(),
        logoDmxBytes,
        logoTgddBytes,
        sigPngBytes,
      });

      const filename = makeSafeFileName('xlsx');
      const mime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      const blob = new Blob([bytes], { type: mime });
      downloadBlob(blob, filename);
      showToast('Đã xuất file Excel báo giá (có logo)!');
    } catch (err) {
      showToast('Xuất file Excel thất bại: ' + (err?.message || 'lỗi không xác định'), 'error');
    } finally {
      if (btn) btn.disabled = false;
    }
  }

  /* ==================== GẮN SỰ KIỆN DOM ==================== */
  function bindEventsOnce() {
    if (quoState.initialized) return;
    quoState.initialized = true;

    // Tên công ty + nút reset
    $('quo-company')?.addEventListener('input', (e) => {
      quoState.company = e.target.value;
      try {
        localStorage.setItem(LS_COMPANY_KEY, quoState.company);
      } catch {}
    });

    $('btn-quo-reset-company')?.addEventListener('click', () => {
      quoState.company = DEFAULT_COMPANY_NAME;
      try {
        localStorage.removeItem(LS_COMPANY_KEY);
      } catch {}
      const el = $('quo-company');
      if (el) el.value = quoState.company;
      showToast('Đã khôi phục tên công ty mặc định.');
    });

    // Chi nhánh + nút reset
    $('quo-branch')?.addEventListener('input', (e) => {
      quoState.branch = e.target.value;
      try {
        localStorage.setItem(LS_BRANCH_KEY, quoState.branch);
      } catch {}
    });

    $('btn-quo-reset-branch')?.addEventListener('click', () => {
      quoState.branch = getDefaultBranchName();
      try {
        localStorage.removeItem(LS_BRANCH_KEY);
      } catch {}
      const el = $('quo-branch');
      if (el) el.value = quoState.branch;
      showToast('Đã khôi phục tên chi nhánh mặc định.');
    });

    // Khách hàng + mở rộng thông tin phụ
    $('quo-customer-name')?.addEventListener('input', (e) => {
      quoState.customerName = e.target.value;
    });
    $('quo-customer-phone')?.addEventListener('input', (e) => {
      quoState.customerPhone = e.target.value;
    });
    $('quo-customer-email')?.addEventListener('input', (e) => {
      quoState.customerEmail = e.target.value;
    });
    $('quo-customer-address')?.addEventListener('input', (e) => {
      quoState.customerAddress = e.target.value;
    });
    $('btn-quo-toggle-cust-extra')?.addEventListener('click', () => {
      const box = $('quo-customer-extra');
      const btn = $('btn-quo-toggle-cust-extra');
      if (!box) return;
      const hidden = box.classList.toggle('hidden');
      if (btn) btn.textContent = hidden ? '+ SĐT / Email / Địa chỉ KH (tuỳ chọn)' : '− Ẩn thông tin phụ KH';
    });

    // Ngày báo giá
    $('quo-date')?.addEventListener('change', (e) => {
      quoState.quoteDate = e.target.value || todayIsoDate();
      const disp = $('quo-date-display');
      if (disp) disp.textContent = formatIsoToViPill(quoState.quoteDate);
    });

    // Làm báo giá mới
    $('btn-quo-reset-all')?.addEventListener('click', () => {
      quoState.customerName = '';
      quoState.customerPhone = '';
      quoState.customerEmail = '';
      quoState.customerAddress = '';
      quoState.quoteDate = todayIsoDate();
      quoState.items = [makeBlankItem()];
      renderHeaderFields();
      renderItemsList();
      showToast('Đã tạo bảng báo giá mới.');
    });

    // Thêm sản phẩm
    $('btn-quo-add-item')?.addEventListener('click', () => {
      quoState.items.push(makeBlankItem());
      renderItemsList();
      const last = quoState.items[quoState.items.length - 1];
      document.querySelector(`.quo-item-name[data-uid="${last.uid}"]`)?.focus();
    });

    // Sự kiện delegation trong danh sách sản phẩm
    const itemsBox = $('quo-items-list');
    itemsBox?.addEventListener('input', (e) => {
      const target = e.target;
      const uid = Number(target.dataset?.uid || 0);
      const field = target.dataset?.field;
      if (!uid || !field) return;
      const item = quoState.items.find((x) => x.uid === uid);
      if (!item) return;

      if (field === 'name') {
        item.name = target.value;
        triggerLiveProductSearch(uid, target.value);
      } else if (field === 'origPrice' || field === 'price') {
        const val = parseMoney(target.value);
        item[field] = val;
        target.value = formatMoney(val);
        updateItemSubtotalDom(uid);
      } else if (field === 'qty') {
        const q = Math.max(1, Math.min(9999, parseInt(target.value, 10) || 1));
        item.qty = q;
        updateItemSubtotalDom(uid);
      } else if (field === 'promo') {
        item.promo = target.value;
      }
    });

    itemsBox?.addEventListener('click', (e) => {
      const liveBtn = e.target.closest('[data-live-search-uid]');
      if (liveBtn) {
        const uid = Number(liveBtn.dataset.liveSearchUid);
        const item = quoState.items.find((x) => x.uid === uid);
        if (item && item.name.trim().length >= 2) {
          triggerLiveProductSearch(uid, item.name, true);
        }
        return;
      }
      const pickBtn = e.target.closest('[data-pick-uid]');
      if (pickBtn) {
        pickSuggestedProduct(Number(pickBtn.dataset.pickUid), Number(pickBtn.dataset.pickIdx));
        return;
      }
      const delBtn = e.target.closest('[data-del-uid]');
      if (delBtn) {
        const uid = Number(delBtn.dataset.delUid);
        if (quoState.items.length > 1) {
          quoState.items = quoState.items.filter((x) => x.uid !== uid);
          renderItemsList();
        }
      }
    });

    // Đóng dropdown gợi ý khi bấm ra ngoài
    document.addEventListener('click', (e) => {
      if (!e.target.closest('.quo-item-search-wrap')) {
        hideAllSuggestBoxes();
      }
    });

    // Ghi chú: Sửa / Lưu / Hủy / Mặc định
    $('btn-quo-edit-notes')?.addEventListener('click', () => {
      quoState.editingNotes = true;
      renderNotesCard();
    });
    $('btn-quo-save-notes')?.addEventListener('click', () => {
      const lines = String($('quo-notes-textarea')?.value || '')
        .split('\n')
        .map((s) => s.trim())
        .filter(Boolean);
      quoState.notes = lines.length > 0 ? lines : [...DEFAULT_NOTES];
      saveLinesToLS(LS_NOTES_KEY, quoState.notes);
      quoState.editingNotes = false;
      renderNotesCard();
      showToast('Đã lưu ghi chú báo giá.');
    });
    $('btn-quo-cancel-notes')?.addEventListener('click', () => {
      quoState.editingNotes = false;
      renderNotesCard();
    });
    $('btn-quo-default-notes')?.addEventListener('click', () => {
      const ta = $('quo-notes-textarea');
      if (ta) ta.value = DEFAULT_NOTES.join('\n');
    });

    // Thông tin chuyển khoản: Sửa / Lưu / Hủy / Mặc định
    $('btn-quo-edit-bank')?.addEventListener('click', () => {
      quoState.editingBank = true;
      renderBankCard();
    });
    $('btn-quo-save-bank')?.addEventListener('click', () => {
      const lines = String($('quo-bank-textarea')?.value || '')
        .split('\n')
        .map((s) => s.trim())
        .filter(Boolean);
      quoState.bank = lines.length > 0 ? lines : [...DEFAULT_BANK];
      saveLinesToLS(LS_BANK_KEY, quoState.bank);
      quoState.editingBank = false;
      renderBankCard();
      showToast('Đã lưu thông tin chuyển khoản.');
    });
    $('btn-quo-cancel-bank')?.addEventListener('click', () => {
      quoState.editingBank = false;
      renderBankCard();
    });
    $('btn-quo-default-bank')?.addEventListener('click', () => {
      const ta = $('quo-bank-textarea');
      if (ta) ta.value = DEFAULT_BANK.join('\n');
    });

    // Người ký & Chữ ký tay
    $('quo-signer-name')?.addEventListener('input', (e) => {
      quoState.signerName = e.target.value;
      const uid = state.user?.id || state.user?.username || 'default';
      try {
        localStorage.setItem(LS_SIGNER_PREFIX + uid, quoState.signerName);
      } catch {}
    });

    $('btn-quo-clear-sign')?.addEventListener('click', () => {
      quoState.signatureDataUrl = '';
      const uid = state.user?.id || state.user?.username || 'default';
      try {
        localStorage.removeItem(LS_SIGN_PREFIX + uid);
      } catch {}
      renderSignaturePreview();
      showToast('Đã bỏ chữ ký.');
    });

    $('btn-quo-upload-sign')?.addEventListener('click', () => {
      $('quo-sign-file-input')?.click();
    });

    $('quo-sign-file-input')?.addEventListener('change', (e) => {
      const input = e.target;
      const file = input?.files?.[0];
      if (file) {
        handleSignatureImageUpload(file);
      }
      if (input) input.value = '';
    });

    $('btn-quo-open-sign')?.addEventListener('click', openSignatureModal);
    $('btn-quo-sign-clear-pad')?.addEventListener('click', setupSignatureCanvas);
    $('btn-quo-sign-save')?.addEventListener('click', saveSignatureFromCanvas);

    // Canvas vẽ chữ ký (Pointer Events hỗ trợ cả iPhone/Android cảm ứng và chuột PC)
    const sigCanvas = $('quo-sign-canvas');
    if (sigCanvas) {
      sigCanvas.addEventListener('pointerdown', (e) => {
        e.preventDefault();
        sigCanvas.setPointerCapture?.(e.pointerId);
        sigDrawing = true;
        sigHasInk = true;
        sigLastPt = getCanvasPoint(sigCanvas, e);
        const ctx = sigCanvas.getContext('2d');
        ctx.beginPath();
        ctx.arc(sigLastPt.x, sigLastPt.y, 1.3, 0, Math.PI * 2);
        ctx.fillStyle = '#0f172a';
        ctx.fill();
      });

      sigCanvas.addEventListener('pointermove', (e) => {
        if (!sigDrawing || !sigLastPt) return;
        e.preventDefault();
        const pt = getCanvasPoint(sigCanvas, e);
        const ctx = sigCanvas.getContext('2d');
        ctx.beginPath();
        ctx.moveTo(sigLastPt.x, sigLastPt.y);
        ctx.lineTo(pt.x, pt.y);
        ctx.stroke();
        sigLastPt = pt;
      });

      const stopDraw = () => {
        sigDrawing = false;
        sigLastPt = null;
      };
      sigCanvas.addEventListener('pointerup', stopDraw);
      sigCanvas.addEventListener('pointercancel', stopDraw);
    }

    // Nút Xem ảnh báo giá & Xuất Excel
    $('btn-quo-preview-img')?.addEventListener('click', openQuotationPreview);
    $('btn-quo-export-xlsx')?.addEventListener('click', exportQuotationExcel);
    $('btn-quo-share-img')?.addEventListener('click', shareQuotationImage);
    $('btn-quo-download-img')?.addEventListener('click', () => {
      if (!quoState.previewBlob) return;
      downloadBlob(quoState.previewBlob, makeSafeFileName('png'));
      showToast('Đã tải ảnh báo giá PNG!');
    });
  }

  /* ==================== KHO SẢN PHẨM ĐMX (ADMIN CẬP NHẬT TAY) ==================== */
  let adminCatalogLoaded = false;
  let adminCatalogSyncing = false;
  let adminCatalogExpanded = false;
  let adminCatalogData = null;
  const adminSelectedCats = new Set(['tivi', 'tu-lanh', 'may-lanh', 'may-giat', 'dien-thoai']);

  function ensureAdminCatalogPanel() {
    const isAdmin = state.user?.role === 'admin';
    let panel = $('quo-admin-catalog-panel');
    if (!isAdmin) {
      if (panel) panel.classList.add('hidden');
      return;
    }

    const itemsList = $('quo-items-list');
    if (!itemsList || !itemsList.parentElement) return;

    if (!panel) {
      panel = document.createElement('div');
      panel.id = 'quo-admin-catalog-panel';
      panel.className = 'quo-catalog-panel';
      itemsList.parentElement.insertBefore(panel, itemsList);
    }
    panel.classList.remove('hidden');

    if (!adminCatalogLoaded && !adminCatalogSyncing) {
      loadAdminCatalogStatus();
    } else {
      renderAdminCatalogPanel();
    }
  }

  async function loadAdminCatalogStatus() {
    try {
      const res = await fetch('/api/quotation/catalog', { credentials: 'same-origin' });
      if (!res.ok) return;
      adminCatalogData = await res.json();
      adminCatalogLoaded = true;
      renderAdminCatalogPanel();
    } catch {}
  }

  function renderAdminCatalogPanel() {
    const panel = $('quo-admin-catalog-panel');
    if (!panel) return;
    const total = Number(adminCatalogData?.total_products || 0);
    const updatedAt = Number(adminCatalogData?.updated_at || 0);
    const updatedStr = updatedAt
      ? new Date(updatedAt).toLocaleString('vi-VN', { hour: '2-digit', minute: '2-digit', day: '2-digit', month: '2-digit' })
      : 'Chưa đồng bộ';
    const cats = Array.isArray(adminCatalogData?.categories) ? adminCatalogData.categories : [];
    const statusText = adminCatalogData?.status === 'running'
      ? `⏳ ${adminCatalogData?.message || 'Đang cập nhật (web đang tìm trực tiếp từ ĐMX)...'}`
      : `⚡ Kho sản phẩm ĐMX: ${total} SP • Cập nhật: ${updatedStr}`;

    panel.innerHTML = `
      <button type="button" id="btn-quo-toggle-catalog" class="quo-catalog-toggle">
        <span>${escapeHtml(statusText)}</span>
        <span class="quo-catalog-toggle-hint">${adminCatalogExpanded ? 'Thu gọn ▴' : 'Cập nhật SP ▾'}</span>
      </button>
      <div class="quo-catalog-body ${adminCatalogExpanded ? '' : 'hidden'}">
        <div class="quo-catalog-toolbar">
          <span class="quo-catalog-sub">Chọn ngành hàng cần tải mới từ dienmayxanh.com:</span>
          <button type="button" id="btn-quo-sync-catalog" class="quo-catalog-sync-btn" ${adminCatalogSyncing ? 'disabled' : ''}>
            ${adminCatalogSyncing ? '⏳ Đang cập nhật...' : '🔄 Cập nhật ngành hàng đã chọn'}
          </button>
        </div>
        <div id="quo-cat-chips" class="quo-catalog-chips">
          ${cats
            .map((c) => {
              const active = adminSelectedCats.has(c.id);
              return `<button type="button" data-cat-id="${escapeHtml(c.id)}" class="quo-catalog-chip ${active ? 'active' : ''}">${escapeHtml(c.label)} (${c.count || 0})</button>`;
            })
            .join('')}
        </div>
        <div id="quo-sync-progress" class="quo-catalog-progress"></div>
      </div>
    `;

    $('btn-quo-toggle-catalog')?.addEventListener('click', () => {
      adminCatalogExpanded = !adminCatalogExpanded;
      renderAdminCatalogPanel();
    });

    panel.querySelectorAll('[data-cat-id]').forEach((btn) => {
      btn.addEventListener('click', () => {
        if (adminCatalogSyncing) return;
        const cid = btn.getAttribute('data-cat-id');
        if (!cid) return;
        if (adminSelectedCats.has(cid)) adminSelectedCats.delete(cid);
        else adminSelectedCats.add(cid);
        renderAdminCatalogPanel();
      });
    });

    const syncBtn = $('btn-quo-sync-catalog');
    if (syncBtn) {
      syncBtn.addEventListener('click', runAdminManualCatalogSync);
    }
  }

  async function runAdminManualCatalogSync() {
    if (adminCatalogSyncing) return;
    const selected = Array.from(adminSelectedCats);
    if (selected.length === 0) {
      showToast('Hãy chọn ít nhất 1 ngành hàng để cập nhật.', 'error');
      return;
    }

    adminCatalogSyncing = true;
    renderAdminCatalogPanel();
    const prog = $('quo-sync-progress');
    let totalSaved = 0;

    try {
      for (let i = 0; i < selected.length; i++) {
        const cid = selected[i];
        const label = adminCatalogData?.categories?.find((c) => c.id === cid)?.label || cid;
        let offset = 0;
        let done = false;
        while (!done) {
          if (prog) {
            prog.textContent = `⏳ (${i + 1}/${selected.length}) Đang tải ${label} (từ nhóm ${offset + 1})... Trong lúc này tìm kiếm lấy trực tiếp từ ĐMX.`;
          }
          const res = await fetch('/api/quotation/catalog', {
            method: 'POST',
            credentials: 'same-origin',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ action: 'sync_category', categoryId: cid, offset, batchSize: 4 }),
          });
          const data = await res.json().catch(() => ({}));
          if (!res.ok || !data.ok) {
            break;
          }
          totalSaved += Number(data.saved || 0);
          offset = Number(data.nextOffset || offset + 4);
          done = Boolean(data.done);
          if (prog && data.totalPaths) {
            prog.textContent = `⏳ (${i + 1}/${selected.length}) ${label}: đã quét ${Math.min(offset, data.totalPaths)}/${data.totalPaths} nhóm con (${totalSaved} SP)...`;
          }
        }
      }
      searchCache.clear();
      showToast(`Đã cập nhật xong ${selected.length} ngành hàng (${totalSaved} lượt lưu sản phẩm)!`);
    } catch (err) {
      showToast('Cập nhật ngành hàng gặp lỗi: ' + (err?.message || 'lỗi mạng'), 'error');
    } finally {
      await fetch('/api/quotation/catalog', {
        method: 'POST',
        credentials: 'same-origin',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: 'set_status', status: 'idle', message: `Đã cập nhật (${totalSaved} SP)` }),
      }).catch(() => {});
      adminCatalogSyncing = false;
      await loadAdminCatalogStatus();
      renderAdminCatalogPanel();
    }
  }

  async function openQuotationView() {
    if (!state.user || state.user.role === 'guest' || state.user.role === 'pg_manager') {
      showToast('Mục Báo giá chỉ dành cho cấp Nhân viên trở lên.', 'error');
      return;
    }
    bindEventsOnce();
    hydrateUserDefaults();
    renderHeaderFields();
    ensureAdminCatalogPanel();
    renderItemsList();
    renderNotesCard();
    renderBankCard();
  }

  window.DMX275Quotation = {
    openQuotationView,
    numberToVietnameseWords,
    buildQuotationXlsxBytes,
  };
})();
