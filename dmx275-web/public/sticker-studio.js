/*
  Cổng Thông Tin Nội Bộ DMX275 — Module In Sticker (3 mục: Event, Tự chọn, Mẫu 81)
  - In Sticker Event: Admin & Quản trị viên cấu hình link Google Sheet; Nhân viên/QTV/Admin lọc theo mục Sheet, loại KM, nhóm hàng, bắn code và chọn in.
  - Sticker Tự chọn: Y hệt mẫu chuẩn (nhập nhiều tem, tiêu đề riêng, dòng nhóm, mã vạch tuỳ chọn, in A4 Vuông / Bát giác SVG / Tròn + Lịch sử + Xuất Excel).
  - In Sticker Mẫu 81: Kéo thả/chọn nhiều file ERP Mẫu 81 (.xlsx/.xls), tách cột chuẩn (A, B, E, F, AK), gộp trùng mã, bắn code + Lịch sử + Xuất Excel.
*/
(function () {
  const { state, $, escapeHtml, showToast, apiFetch, normSearchStr } = window.DMX275Core;

  const GOOGLE_FONTS_HREF =
    'https://fonts.googleapis.com/css2?family=Be+Vietnam+Pro:wght@500;700;800;900&family=Inter:wght@500;700;800;900&family=Montserrat:wght@500;700;800;900&family=Oswald:wght@500;700&family=Playfair+Display:wght@600;700;800;900&family=Roboto:wght@500;700;900&display=swap';

  const FONT_OPTIONS = [
    { label: 'Inter (Mặc định)', value: "'Inter', sans-serif" },
    { label: 'Be Vietnam Pro', value: "'Be Vietnam Pro', sans-serif" },
    { label: 'Roboto', value: "'Roboto', sans-serif" },
    { label: 'Montserrat', value: "'Montserrat', sans-serif" },
    { label: 'Oswald', value: "'Oswald', sans-serif" },
    { label: 'Playfair Display', value: "'Playfair Display', serif" },
  ];

  const BORDER_MM = { small: 0.8, ict16: 0.8, large: 1.2, quad4: 1.3, banner3: 1.5, xlarge: 1.6, landscape: 2.0 };
  const PER_PAGE = { landscape: 1, xlarge: 2, banner3: 3, quad4: 4, large: 6, small: 15, ict16: 16 };
  const BARCODE_SPEC = {
    small: { width: 1, height: 10 },
    ict16: { width: 1, height: 10 },
    large: { width: 1.5, height: 15 },
    quad4: { width: 1.6, height: 16 },
    banner3: { width: 1.8, height: 18 },
    xlarge: { width: 2, height: 20 },
    landscape: { width: 2.5, height: 25 },
  };
  const SIZE_LABELS = {
    landscape: 'A4 ngang (1×1)',
    xlarge: 'Rất lớn (1×2)',
    banner3: 'Giá chéo (1×3)',
    quad4: 'Vừa CE (2×2)',
    large: 'Lớn (2×3)',
    small: 'Nhỏ (3×5)',
    ict16: 'Nhỏ ICT (4×4)',
  };
  const SHAPE_LABELS = {
    square: 'Hình vuông',
    octagon: 'Hình bát giác',
    circle: 'Hình tròn',
  };

  const BASE_FONT_PT = {
    landscape: { group: 40, title: 44, orig: 44, price: 160, name: 18 },
    xlarge: { group: 32, title: 36, orig: 36, price: 130, name: 14 },
    banner3: { group: 24, title: 28, orig: 28, price: 96, name: 12 },
    quad4: { group: 22, title: 24, orig: 22, price: 72, name: 10 },
    large: { group: 18, title: 20, orig: 18, price: 60, name: 8 },
    small: { group: 12, title: 14, orig: 12, price: 32, name: 6 },
    ict16: { group: 10, title: 12, orig: 10, price: 28, name: 5 },
  };

  function clampFontPt(val, fallback, minVal = 4, maxVal = 320) {
    const n = Number(val);
    if (!Number.isFinite(n) || n <= 0) return fallback;
    return Math.max(minVal, Math.min(maxVal, Math.round(n)));
  }

  function getEffectiveFontPt(cfg, sizeOverride) {
    const size = sizeOverride || cfg.size || 'large';
    const base = BASE_FONT_PT[size] || BASE_FONT_PT.large;
    const saved = (cfg.customFontPt && cfg.customFontPt[size]) || {};
    return {
      group: clampFontPt(saved.group, base.group, 4, 200),
      title: clampFontPt(saved.title, base.title, 4, 200),
      orig: clampFontPt(saved.orig, base.orig, 4, 200),
      price: clampFontPt(saved.price, base.price, 8, 320),
      name: clampFontPt(saved.name, base.name, 4, 120),
    };
  }

  function defaultConfig(mode) {
    return {
      shape: 'square',
      size: 'large',
      priceFormat: mode === 'event' ? 'full' : 'k',
      printMode: 'price',
      showOriginalPrice: true,
      showTitle: true,
      showProductName: true,
      showBarcode: true,
      filterDiscount: false,
      discountThreshold: 10,
      stickerTitle: 'GIÁ SỐC',
      showGroupName: true,
      groupNameOverride: '',
      applyDate: '01.12 - 31.12',
      subNote: '',
      mwgFieldVis: {},
      mwgFieldText: {},
      customFontPt: {},
      fontFamily: "'Inter', sans-serif",
    };
  }

  function storagePrefix() {
    const t = String(state.user?.tenant_id || 'dung').toLowerCase();
    const u = String(state.user?.username || 'staff').toLowerCase();
    return `dmx275_stk:${t}:${u}:`;
  }

  function loadLS(key, fallback) {
    try {
      const raw = localStorage.getItem(storagePrefix() + key);
      if (!raw) return fallback;
      return JSON.parse(raw);
    } catch {
      return fallback;
    }
  }

  function saveLS(key, val) {
    try {
      localStorage.setItem(storagePrefix() + key, JSON.stringify(val));
    } catch {
      // Bỏ qua nếu bộ nhớ cục bộ đầy
    }
  }

  function parseDigitsPrice(val) {
    if (typeof val === 'number' && Number.isFinite(val)) return Math.max(0, Math.round(val));
    const cleaned = String(val || '').replace(/[^\d]/g, '');
    return cleaned ? Number(cleaned) || 0 : 0;
  }

  function formatVndFull(num) {
    const n = Number(num || 0);
    if (!Number.isFinite(n) || n <= 0) return '';
    return `${Math.round(n).toLocaleString('vi-VN')}₫`;
  }

  function formatInputVnd(num) {
    const n = parseDigitsPrice(num);
    return n > 0 ? n.toLocaleString('vi-VN') : '';
  }

  function formatStickerPriceParts(value, priceFormat) {
    const v = Number(value || 0);
    const neg = v < 0;
    const abs = Math.abs(v);
    if (abs === 0) return { number: '0', unit: 'đ' };
    if (priceFormat === 'k') {
      const k = abs / 1000;
      const numStr = Number.isInteger(k)
        ? k.toLocaleString('vi-VN')
        : Number(k.toFixed(1)).toLocaleString('vi-VN');
      return { number: (neg ? '-' : '') + numStr, unit: 'K' };
    }
    const thousands = Math.floor(abs / 1000);
    if (thousands === 0) {
      return { number: (neg ? '-' : '') + Math.round(abs).toLocaleString('vi-VN'), unit: 'đ' };
    }
    return { number: (neg ? '-' : '') + thousands.toLocaleString('vi-VN'), unit: '.000' };
  }

  function cleanStickerName(raw) {
    return String(raw || '')
      .replace(/\(?\s*\bimei\b\s*\)?/gi, '')
      .replace(/\s+/g, ' ')
      .trim();
  }

  function nowSessionId(prefix) {
    const d = new Date();
    const pad = (n) => String(n).padStart(2, '0');
    return `${prefix}-${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}-${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}`;
  }

  function formatTimestampVN(ms) {
    const d = new Date(ms || Date.now());
    return d.toLocaleString('vi-VN', {
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
      day: '2-digit',
      month: '2-digit',
      year: 'numeric',
    });
  }

  function createEmptyCustomRow() {
    return {
      id: `r_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`,
      tenSP: '',
      giaGoc: '',
      giaGiam: '',
      soLuong: 1,
      title: '',
      nhomHang: '',
      maSP: '',
    };
  }

  const stk = {
    initialized: false,
    loadedKey: '',
    activeTab: 'event', // 'event' | 'custom' | 'm81'

    // Event config & sheet/excel state
    canEditLink: false,
    sheetUrl: '',
    sheetTitle: '',
    sheetUpdatedBy: '',
    sheetUpdatedAt: 0,
    eventSourceType: 'sheet', // 'sheet' | 'excel'
    eventExcelMeta: null, // { fileName, loadedAt, tabCount, itemCount }
    eventLoading: false,
    eventError: '',
    eventTabs: [],
    eventItems: [],
    eventActiveGid: 'ALL',
    eventSearch: '',
    eventScanMode: false,
    eventLoaiKM: 'ALL',
    eventNhomHang: 'ALL',
    eventOnlyPriced: false,
    eventSortDiscount: false,
    eventSelectedQty: {}, // { [item.id]: number }
    eventManualPrices: {}, // { [item.id]: { giaGoc, giaEvent } }
    eventConfig: defaultConfig('event'),
    eventHistory: [],
    eventHistorySearch: '',
    eventHistoryDate: 'all',

    // Custom state
    customRows: [createEmptyCustomRow()],
    customConfig: defaultConfig('custom'),
    customHistory: [],
    customHistorySearch: '',
    customHistoryDate: 'all',
    customShowGuide: false,

    // Mau 81 state
    m81Products: [],
    m81FileInfo: null,
    m81SelectedQty: {}, // { [maSP]: number }
    m81Search: '',
    m81ScanMode: false,
    m81Config: defaultConfig('m81'),
    m81History: [],
    m81HistorySearch: '',
    m81HistoryDate: 'all',
    m81ShowGuide: false,

    // Active print modal state
    printModalMode: null, // 'event' | 'custom' | 'm81'
    printModalProducts: [], // [{ product, quantity }]
    printModalConfig: defaultConfig('custom'),

    // Manual price modal state
    manualPriceItemId: null,

    // History detail modal state
    detailSession: null,
    detailMode: null,
  };

  function hydrateLocalStateIfNeeded() {
    const key = storagePrefix();
    if (stk.loadedKey === key) return;
    stk.loadedKey = key;

    stk.eventConfig = { ...defaultConfig('event'), ...(loadLS('event_cfg_v1', {}) || {}) };
    stk.eventHistory = loadLS('event_hist_v1', []);
    stk.eventManualPrices = loadLS('event_manual_v1', {});
    stk.eventSelectedQty = {};
    const savedEvExcel = loadLS('event_excel_v1', null);
    if (savedEvExcel && Array.isArray(savedEvExcel.items) && savedEvExcel.items.length > 0) {
      stk.eventSourceType = 'excel';
      stk.eventExcelMeta = savedEvExcel.meta || null;
      stk.eventTabs = Array.isArray(savedEvExcel.tabs) ? savedEvExcel.tabs : [];
      stk.eventItems = savedEvExcel.items;
    }

    const savedCustom = loadLS('custom_rows_v1', null);
    stk.customRows = Array.isArray(savedCustom) && savedCustom.length > 0 ? savedCustom : [createEmptyCustomRow()];
    stk.customConfig = { ...defaultConfig('custom'), ...(loadLS('custom_cfg_v1', {}) || {}) };
    stk.customHistory = loadLS('custom_hist_v1', []);

    stk.m81Products = loadLS('m81_products_v1', []);
    stk.m81FileInfo = loadLS('m81_fileinfo_v1', null);
    stk.m81SelectedQty = loadLS('m81_selected_v1', {});
    stk.m81Config = { ...defaultConfig('m81'), ...(loadLS('m81_cfg_v1', {}) || {}) };
    stk.m81History = loadLS('m81_hist_v1', []);
  }

  /* ==================== TAB SWITCHING ==================== */
  function switchStickerTab(tab) {
    if (!['event', 'custom', 'service', 'tet', 'm81'].includes(tab)) tab = 'event';
    stk.activeTab = tab;
    document.querySelectorAll('#sticker-main-tabs .stk-main-tab').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.stab === tab);
    });
    $('stk-panel-event')?.classList.toggle('hidden', tab !== 'event');
    $('stk-panel-custom')?.classList.toggle('hidden', tab !== 'custom');
    $('stk-panel-m81')?.classList.toggle('hidden', tab !== 'm81');
    $('stk-panel-service')?.classList.toggle('hidden', tab !== 'service');
    $('stk-panel-tet')?.classList.toggle('hidden', tab !== 'tet');

    if (tab === 'event') renderEventPanel();
    if (tab === 'custom') renderCustomPanel();
    if (tab === 'm81') renderM81Panel();
    if (tab === 'service' && window.DMXServiceStickers?.init) window.DMXServiceStickers.init();
    if (tab === 'tet' && window.DMXTetDecor?.init) window.DMXTetDecor.init();
  }

  /* ==================== 1. IN STICKER EVENT ==================== */
  /* ==================== BỘ PHÂN TÍCH FILE EXCEL BẢNG GIÁ EVENT (CLIENT-SIDE) ==================== */
  function evNormHeader(str) {
    return String(str || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/đ/g, 'd')
      .replace(/Đ/g, 'D')
      .toLowerCase()
      .replace(/\s+/g, ' ')
      .trim();
  }

  function evParsePriceVnd(raw) {
    if (typeof raw === 'number' && Number.isFinite(raw)) {
      return raw >= 1000 ? Math.round(raw) : 0;
    }
    const s = String(raw || '').trim();
    if (!s) return 0;
    if (/^\s*\d+(?:[.,]\d+)?\s*%\s*$/.test(s)) return 0;
    const kMatch = s.match(/^\s*(\d+(?:[.,]\d+)?)\s*k\b/i);
    if (kMatch) {
      const num = Number(kMatch[1].replace(/\./g, '').replace(',', '.'));
      if (Number.isFinite(num) && num > 0) return Math.round(num * 1000);
    }
    const cleaned = s.replace(/\s+/g, '').replace(/(vnđ|vnd|đ|₫)$/i, '');
    if (/^\d{1,3}([.,]\d{3})+$/.test(cleaned)) {
      const val = Number(cleaned.replace(/[.,]/g, ''));
      return Number.isFinite(val) && val >= 1000 ? val : 0;
    }
    if (/^\d{4,10}$/.test(cleaned)) {
      const val = Number(cleaned);
      return Number.isFinite(val) && val >= 1000 ? val : 0;
    }
    return 0;
  }

  function evExtractPricesFromPromoText(rawText, productName = '') {
    const s = String(rawText || '').trim();
    if (!s) return { price: 0, isFree: false };
    const norm = evNormHeader(s);
    if (/\bmien phi\b|\bfree\b|\b0\s*d\b/.test(norm)) {
      return { price: 0, isFree: true };
    }
    const matches = [];
    const regex = /(\d{1,3}(?:[.,]\d{3})+)\s*(?:đ|d|vnđ|vnd)?|(\d{2,4})\s*k\b/gi;
    let m;
    while ((m = regex.exec(s)) !== null) {
      let val = 0;
      if (m[1]) val = Number(m[1].replace(/[.,]/g, ''));
      else if (m[2]) val = Number(m[2]) * 1000;
      if (val >= 1000 && val <= 500000000) matches.push({ val, index: m.index });
    }
    if (matches.length === 0) return { price: 0, isFree: false };
    if (matches.length === 1) return { price: matches[0].val, isFree: false };
    const normProd = evNormHeader(productName);
    if (normProd) {
      let bestScore = -1;
      let bestPrice = matches[0].val;
      for (let i = 0; i < matches.length; i++) {
        const start = i === 0 ? 0 : matches[i - 1].index;
        const seg = evNormHeader(s.slice(start, matches[i].index));
        const words = seg.split(/\s+/).filter((w) => w.length >= 2 && !['gia', 'soc', 'hoac', 'cai', 'bo', 'suat', 'ngay'].includes(w));
        let score = 0;
        for (const w of words) {
          if (normProd.includes(w)) score++;
        }
        if (score > bestScore) {
          bestScore = score;
          bestPrice = matches[i].val;
        }
      }
      if (bestScore > 0) return { price: bestPrice, isFree: false };
    }
    return { price: matches[0].val, isFree: false };
  }

  function evCleanCode(raw) {
    const s = String(raw || '').trim();
    if (!s) return '';
    const stripped = s.replace(/\.0$/, '').replace(/[\s.]+/g, '').toUpperCase();
    if (/^[0-9A-Z_-]{5,24}$/.test(stripped) && /\d{4,}/.test(stripped)) return stripped;
    return '';
  }

  function evCleanName(raw) {
    return String(raw || '').replace(/\r?\n+/g, ' ').replace(/\s+/g, ' ').trim();
  }

  function evIsCodeHeader(h) {
    return h === 'msp' || h === 'code' || h === 'ma sp' || h === 'ma san pham' || /^ma\s*(sp|san\s*pham)\b/.test(h) || h === 'barcode';
  }

  function evIsNameHeader(h) {
    return h === 'ten sp' || h === 'ten san pham' || /^ten\s*(sp|san\s*pham)\b/.test(h);
  }

  function evDetectHeaderBlocks(row, rowIdx) {
    const norms = row.map(evNormHeader);
    const codeCols = [];
    for (let c = 0; c < norms.length; c++) {
      if (evIsCodeHeader(norms[c])) {
        let nameCol = -1;
        for (let d = 1; d <= 2; d++) {
          if (c + d < norms.length && evIsNameHeader(norms[c + d])) {
            nameCol = c + d;
            break;
          }
        }
        if (nameCol !== -1) codeCols.push({ codeCol: c, nameCol });
      }
    }
    if (!codeCols.length) return [];

    const blocks = [];
    for (let bIdx = 0; bIdx < codeCols.length; bIdx++) {
      const { codeCol, nameCol } = codeCols[bIdx];
      const prevCode = bIdx > 0 ? codeCols[bIdx - 1].codeCol : -1;
      const nextCode = bIdx + 1 < codeCols.length ? codeCols[bIdx + 1].codeCol : norms.length;
      const startCol = bIdx === 0 ? Math.max(0, codeCol - 3) : Math.max(prevCode + 2, codeCol - 3, 0);
      const endCol = bIdx + 1 < codeCols.length ? Math.max(nameCol + 1, nextCode - 2) : norms.length;

      const block = {
        headerRow: rowIdx,
        startCol,
        endCol,
        codeCol,
        nameCol,
        groupCol: -1,
        promoTypeCol: -1,
        promoDescCol: -1,
        origPriceCol: -1,
        kmPriceCol: -1,
        eventPriceCol: -1,
        pctCol: -1,
        noteCol: -1,
        hasPriceCols: false,
      };

      for (let c = startCol; c < codeCol; c++) {
        const h = norms[c];
        if (!h) {
          if (c === codeCol - 1) block.promoDescCol = c;
        } else if (h.includes('nhom hang') || h === 'nhom' || h.includes('nganh hang')) {
          block.groupCol = c;
        } else if (h.includes('loai km') || h.includes('loai san pham') || h.includes('chuong trinh')) {
          block.promoTypeCol = c;
        }
      }

      for (let c = nameCol + 1; c < endCol; c++) {
        const h = norms[c];
        if (!h) continue;
        if (
          (h.includes('gia') && (h.includes('event') || h.includes('sau cung') || h.includes('giam') || h.includes('soc'))) ||
          h === 'gia ban event'
        ) {
          if (block.eventPriceCol === -1) block.eventPriceCol = c;
        } else if (h.includes('gia') && (h.includes('km') || h.includes('khuyen mai'))) {
          if (block.kmPriceCol === -1) block.kmPriceCol = c;
        } else if (
          h.includes('gia') &&
          (h.includes('goc') || h.includes('niem yet') || h.includes('ban') || h.includes('vat') || h.includes('cuoi'))
        ) {
          if (block.origPriceCol === -1) block.origPriceCol = c;
        } else if (h.includes('%') || h.includes('ty le') || h.includes('giam them')) {
          if (block.pctCol === -1) block.pctCol = c;
        } else if (
          h.includes('ghi chu') || h === 'note' || h.includes('luu y') || h.includes('huong xu ly') || h.includes('loai tru')
        ) {
          if (block.noteCol === -1) block.noteCol = c;
        }
      }

      block.hasPriceCols =
        block.eventPriceCol !== -1 ||
        block.origPriceCol !== -1 ||
        block.kmPriceCol !== -1 ||
        block.promoDescCol !== -1 ||
        block.pctCol !== -1;

      blocks.push(block);
    }
    return blocks;
  }

  function worksheetToMatrix(ws) {
    // Dùng raw:false để giữ nguyên định dạng % và số 0 đầu mã SP, đồng thời xử lý mã số lớn dạng khoa học (E+)
    const formatted = window.XLSX.utils.sheet_to_json(ws, { header: 1, defval: '', raw: false });
    const rawRows = window.XLSX.utils.sheet_to_json(ws, { header: 1, defval: '', raw: true });
    for (let r = 0; r < formatted.length; r++) {
      const fRow = formatted[r] || [];
      const rRow = rawRows[r] || [];
      for (let c = 0; c < fRow.length; c++) {
        const fVal = String(fRow[c] ?? '');
        const rVal = rRow[c];
        if (typeof rVal === 'number' && Number.isFinite(rVal) && Math.abs(rVal) >= 1e9 && Number.isInteger(rVal) && /e\+/i.test(fVal)) {
          fRow[c] = String(Math.round(rVal));
        }
      }
    }
    return formatted;
  }

  function parseEventMatrixTab(rows, tabMeta) {
    const tabGid = String(tabMeta.gid || '0');
    const tabName = String(tabMeta.name || 'Sheet 1').trim();
    const rawHeaderBlocks = [];
    for (let r = 0; r < rows.length; r++) {
      const blocks = evDetectHeaderBlocks(rows[r] || [], r).filter((b) => {
        if (b.hasPriceCols) return true;
        const prevRowText = r > 0 ? evNormHeader((rows[r - 1] || []).join(' ')) : '';
        return !prevRowText.includes('loai tru');
      });
      if (blocks.length > 0) {
        const pricedBlocks = blocks.filter((b) => b.hasPriceCols);
        for (const b of pricedBlocks.length > 0 ? pricedBlocks : blocks) rawHeaderBlocks.push(b);
      }
    }

    const firstHeaderRow = rawHeaderBlocks.length > 0 ? rawHeaderBlocks[0].headerRow : rows.length;
    const notices = [];
    const seenNotice = new Set();
    for (let r = 0; r < Math.min(firstHeaderRow, 12); r++) {
      const line = (rows[r] || [])
        .map((cell) => String(cell || '').replace(/\r?\n+/g, ' · ').trim())
        .filter(Boolean)
        .join(' — ');
      if (line.length >= 12 && !seenNotice.has(line)) {
        seenNotice.add(line);
        notices.push(line.slice(0, 320));
      }
    }

    if (!rawHeaderBlocks.length) {
      return { gid: tabGid, name: tabName, notices, items: [], count: 0, priced_count: 0 };
    }

    const items = [];
    const dedupeMap = new Map();

    for (let bIdx = 0; bIdx < rawHeaderBlocks.length; bIdx++) {
      const block = rawHeaderBlocks[bIdx];
      const startHeaderRow = block.headerRow;
      let nextHeaderRow = rows.length;
      for (let j = bIdx + 1; j < rawHeaderBlocks.length; j++) {
        const other = rawHeaderBlocks[j];
        if (other.headerRow > startHeaderRow && other.codeCol >= block.startCol && other.codeCol < block.endCol) {
          nextHeaderRow = other.headerRow;
          break;
        }
      }

      let sectionHint = '';
      if (startHeaderRow > 0) {
        for (let back = startHeaderRow - 1; back >= Math.max(0, startHeaderRow - 3); back--) {
          const txt = (rows[back] || []).map((c) => String(c || '').trim()).filter(Boolean).join(' ');
          if (txt.length >= 6) {
            const normTxt = evNormHeader(txt);
            if (normTxt.includes('tu lanh') || normTxt.includes('tu dong')) sectionHint = 'Tủ lạnh - Tủ đông';
            else if (normTxt.includes('may lanh') || normTxt.includes('nuoc nong')) sectionHint = 'Máy lạnh - Nước nóng';
            else if (normTxt.includes('may giat') || normTxt.includes('may say')) sectionHint = 'Máy giặt - Máy sấy';
            else if (normTxt.includes('tivi') || normTxt.includes('dien tu')) sectionHint = 'Điện tử';
            break;
          }
        }
      }

      let lastPromoType = '';
      let lastGroup = '';
      let lastPromoDesc = '';

      for (let r = startHeaderRow + 1; r < nextHeaderRow; r++) {
        const row = rows[r];
        if (!row) continue;

        if (block.promoTypeCol !== -1) {
          const pt = String(row[block.promoTypeCol] || '').replace(/\r?\n+/g, ' ').trim();
          if (pt) lastPromoType = pt;
        }
        if (block.groupCol !== -1) {
          const gp = String(row[block.groupCol] || '').replace(/\r?\n+/g, ' ').trim();
          if (gp) lastGroup = gp;
        }
        if (block.promoDescCol !== -1) {
          const pd = String(row[block.promoDescCol] || '').trim();
          if (pd) lastPromoDesc = pd;
        }

        const maSP = evCleanCode(row[block.codeCol]);
        const tenSP = evCleanName(row[block.nameCol]);
        if (!maSP || !tenSP) continue;

        let giaGoc = block.origPriceCol !== -1 ? evParsePriceVnd(row[block.origPriceCol]) : 0;
        const giaKM = block.kmPriceCol !== -1 ? evParsePriceVnd(row[block.kmPriceCol]) : 0;
        const rawEventCell = block.eventPriceCol !== -1 ? String(row[block.eventPriceCol] || '').trim() : '';
        let giaEvent = rawEventCell ? evParsePriceVnd(rawEventCell) : 0;
        let giaEventText = '';
        let isFree = false;

        if (!giaEvent && block.promoDescCol !== -1) {
          const descSource = String(row[block.promoDescCol] || '').trim() || lastPromoDesc;
          if (descSource) {
            const extracted = evExtractPricesFromPromoText(descSource, tenSP);
            if (extracted.isFree) {
              isFree = true;
              giaEventText = 'Miễn phí (0đ)';
            } else if (extracted.price > 0) {
              giaEvent = extracted.price;
            }
          }
        }

        if (!giaEvent && !isFree && rawEventCell && !/^[-–—0\s]*$/.test(rawEventCell)) {
          giaEventText = rawEventCell.replace(/\r?\n+/g, ' ').trim();
        }

        const pctText = block.pctCol !== -1 ? String(row[block.pctCol] || '').replace(/\r?\n+/g, ' ').trim() : '';
        if (!giaEvent && !giaEventText && pctText && pctText.includes('%')) {
          giaEventText = `Giảm thêm ${pctText}`;
        }

        if (!giaGoc && giaKM > 0) giaGoc = giaKM;

        const noteParts = [];
        if (block.promoDescCol !== -1) {
          const pd = String(row[block.promoDescCol] || '').replace(/\r?\n+/g, ' · ').trim();
          if (pd) noteParts.push(pd);
        }
        if (block.noteCol !== -1) {
          const nt = String(row[block.noteCol] || '').replace(/\r?\n+/g, ' · ').trim();
          if (nt) noteParts.push(nt);
        }

        const item = {
          id: `${tabGid}:${maSP}`,
          tabGid,
          tabName,
          loaiKM: lastPromoType || '',
          nhomHang: lastGroup || sectionHint || lastPromoType || tabName,
          maSP,
          tenSP,
          giaGoc,
          giaKM,
          giaEvent,
          giaEventText,
          isFree,
          pctText,
          ghiChu: noteParts.join(' | ').slice(0, 260),
        };

        const dedupeKey = `${tabGid}:${maSP}`;
        const prev = dedupeMap.get(dedupeKey);
        if (!prev) {
          dedupeMap.set(dedupeKey, item);
          items.push(item);
        } else {
          if (prev.giaEvent <= 0 && item.giaEvent > 0) Object.assign(prev, item);
          else if (prev.giaGoc <= 0 && item.giaGoc > 0) prev.giaGoc = item.giaGoc;
        }
      }
    }

    const pricedCount = items.filter((it) => it.giaEvent > 0 || it.isFree).length;
    return { gid: tabGid, name: tabName, notices, items, count: items.length, priced_count: pricedCount };
  }

  async function handleEventExcelFile(file) {
    if (!file) return;
    if (typeof window.XLSX === 'undefined') {
      showToast('Chưa tải được thư viện đọc file Excel.');
      return;
    }
    stk.eventLoading = true;
    stk.eventError = '';
    renderEventPanel();

    try {
      const buf = await file.arrayBuffer();
      const wb = window.XLSX.read(buf, { type: 'array' });
      const sheetNames = wb.SheetNames || [];
      if (!sheetNames.length) {
        throw new Error('File Excel không có trang tính (sheet) nào.');
      }

      const tabsSummary = [];
      const allItems = [];
      sheetNames.forEach((sName, idx) => {
        const ws = wb.Sheets[sName];
        if (!ws) return;
        const matrix = worksheetToMatrix(ws);
        const parsed = parseEventMatrixTab(matrix, { gid: `xls_${idx}`, name: sName });
        if (parsed.count > 0 || parsed.notices.length > 0) {
          tabsSummary.push({
            gid: parsed.gid,
            name: parsed.name,
            loaded: true,
            count: parsed.count,
            priced_count: parsed.priced_count,
            notices: parsed.notices,
          });
          for (const it of parsed.items) allItems.push(it);
        }
      });

      if (!allItems.length) {
        throw new Error('Không tìm thấy cột Mã sản phẩm & Tên sản phẩm hợp lệ trong file Excel.');
      }

      stk.eventSourceType = 'excel';
      stk.eventExcelMeta = {
        fileName: file.name,
        loadedAt: Date.now(),
        tabCount: tabsSummary.length,
        itemCount: allItems.length,
      };
      stk.eventTabs = tabsSummary;
      stk.eventItems = allItems;
      stk.eventActiveGid = 'ALL';
      stk.eventLoaiKM = 'ALL';
      stk.eventNhomHang = 'ALL';
      stk.eventSelectedQty = {};
      stk.eventError = '';

      // Lưu bộ nhớ cục bộ (bỏ qua êm ái nếu file quá lớn vượt quota localStorage)
      saveLS('event_excel_v1', {
        meta: stk.eventExcelMeta,
        tabs: stk.eventTabs,
        items: stk.eventItems,
      });

      $('sticker-event-settings-modal')?.classList.add('hidden');
      showToast(`Đã nhập ${allItems.length} sản phẩm (${tabsSummary.length} mục) từ file "${file.name}".`);
    } catch (err) {
      stk.eventError = err.message || 'Không đọc được file Excel bảng giá Event.';
      showToast(stk.eventError);
    } finally {
      stk.eventLoading = false;
      renderEventPanel();
    }
  }

  async function clearEventExcelAndUseSheet() {
    stk.eventSourceType = 'sheet';
    stk.eventExcelMeta = null;
    stk.eventTabs = [];
    stk.eventItems = [];
    stk.eventActiveGid = 'ALL';
    stk.eventLoaiKM = 'ALL';
    stk.eventNhomHang = 'ALL';
    stk.eventSelectedQty = {};
    try {
      localStorage.removeItem(storagePrefix() + 'event_excel_v1');
    } catch {}
    await loadEventConfigAndData(true);
  }

  async function loadEventConfigAndData(forceReload = false) {
    stk.eventLoading = true;
    stk.eventError = '';
    renderEventConfigBox();
    renderEventTable();

    try {
      const cfg = await apiFetch('/api/sticker/config');
      stk.canEditLink = Boolean(cfg.can_edit_link);
      stk.sheetUrl = cfg.sheet_url || '';
      stk.sheetTitle = cfg.sheet_title || '';
      stk.sheetUpdatedBy = cfg.updated_by || '';
      stk.sheetUpdatedAt = Number(cfg.updated_at || 0);
      renderEventConfigBox();

      if (!forceReload && stk.eventSourceType === 'excel' && stk.eventItems.length > 0) {
        stk.eventLoading = false;
        renderEventPanel();
        return;
      }

      if (forceReload && stk.eventSourceType === 'excel') {
        stk.eventSourceType = 'sheet';
        stk.eventExcelMeta = null;
        try { localStorage.removeItem(storagePrefix() + 'event_excel_v1'); } catch {}
      }

      if (!stk.sheetUrl) {
        stk.eventTabs = [];
        stk.eventItems = [];
        stk.eventLoading = false;
        renderEventPanel();
        return;
      }

      if (!forceReload && stk.eventItems.length > 0 && stk.eventTabs.length > 0) {
        stk.eventLoading = false;
        renderEventPanel();
        return;
      }

      const data = await apiFetch('/api/sticker/event-sheet?gid=ALL');
      stk.eventSourceType = 'sheet';
      stk.eventTabs = Array.isArray(data.tabs) ? data.tabs : [];
      stk.eventItems = Array.isArray(data.items) ? data.items : [];
      if (stk.eventActiveGid !== 'ALL' && !stk.eventTabs.some((t) => t.gid === stk.eventActiveGid)) {
        stk.eventActiveGid = 'ALL';
      }
      stk.eventError = '';
    } catch (err) {
      stk.eventError = err.message || 'Không tải được dữ liệu bảng giá Event.';
    } finally {
      stk.eventLoading = false;
      renderEventPanel();
    }
  }

  async function saveEventSheetUrl() {
    if (!stk.canEditLink) {
      showToast('Chỉ Admin hoặc Quản trị viên mới có quyền lưu link Google Sheet.');
      return;
    }
    const inputEl = $('stk-event-sheet-url');
    const titleEl = $('stk-event-sheet-title');
    const btn = $('btn-stk-save-sheet');
    const rawUrl = (inputEl?.value || '').trim();
    const rawTitle = (titleEl?.value || '').trim();

    if (btn) {
      btn.disabled = true;
      btn.textContent = 'Đang lưu & tải...';
    }
    try {
      const res = await apiFetch('/api/sticker/config', {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ sheet_url: rawUrl, sheet_title: rawTitle }),
      });
      stk.sheetUrl = res.sheet_url || '';
      stk.sheetTitle = res.sheet_title || '';
      stk.sheetUpdatedBy = res.updated_by || '';
      stk.sheetUpdatedAt = Number(res.updated_at || 0);
      stk.eventSourceType = 'sheet';
      stk.eventExcelMeta = null;
      try { localStorage.removeItem(storagePrefix() + 'event_excel_v1'); } catch {}
      stk.eventActiveGid = 'ALL';
      stk.eventLoaiKM = 'ALL';
      stk.eventNhomHang = 'ALL';
      stk.eventSelectedQty = {};
      showToast(stk.sheetUrl ? 'Đã lưu link Google Sheet! Đang tải bảng giá...' : 'Đã xoá cấu hình link Google Sheet.');
      await loadEventConfigAndData(true);
    } catch (err) {
      showToast(err.message);
    } finally {
      if (btn) {
        btn.disabled = false;
        btn.textContent = '💾 Lưu link & Tải giá';
      }
    }
  }

  function getEffectiveEventPrices(item) {
    const manual = stk.eventManualPrices[item.id];
    const giaGoc = manual && manual.giaGoc > 0 ? manual.giaGoc : Number(item.giaGoc || 0);
    const giaEvent = manual && manual.giaEvent > 0 ? manual.giaEvent : Number(item.giaEvent || 0);
    const isManual = Boolean(manual && manual.giaEvent > 0);
    return { giaGoc, giaEvent, isManual };
  }

  function getFilteredEventItems() {
    let list = stk.eventItems;
    if (stk.eventActiveGid !== 'ALL') {
      list = list.filter((it) => it.tabGid === stk.eventActiveGid);
    }
    if (stk.eventLoaiKM !== 'ALL') {
      list = list.filter((it) => (it.loaiKM || '(Không phân loại)') === stk.eventLoaiKM);
    }
    if (stk.eventNhomHang !== 'ALL') {
      list = list.filter((it) => (it.nhomHang || '') === stk.eventNhomHang);
    }
    if (stk.eventOnlyPriced) {
      list = list.filter((it) => {
        const p = getEffectiveEventPrices(it);
        return p.giaEvent > 0 || it.isFree;
      });
    }
    const q = normSearchStr(stk.eventSearch);
    if (q) {
      const qStripped = q.replace(/^0+/, '');
      list = list.filter((it) => {
        const hay = normSearchStr(`${it.maSP} ${it.tenSP} ${it.nhomHang} ${it.loaiKM} ${it.ghiChu} ${it.tabName}`);
        if (hay.includes(q)) return true;
        if (qStripped && it.maSP.toLowerCase().replace(/^0+/, '').includes(qStripped)) return true;
        return false;
      });
    }

    // Sắp xếp: ưu tiên SP có giá Event lên trước (hoặc theo mức giảm lớn nhất nếu bật Giảm sốc)
    const sorted = [...list];
    if (stk.eventSortDiscount) {
      sorted.sort((a, b) => {
        const pa = getEffectiveEventPrices(a);
        const pb = getEffectiveEventPrices(b);
        const da = pa.giaGoc > pa.giaEvent && pa.giaEvent > 0 ? pa.giaGoc - pa.giaEvent : -1;
        const db = pb.giaGoc > pb.giaEvent && pb.giaEvent > 0 ? pb.giaGoc - pb.giaEvent : -1;
        return db - da;
      });
    } else {
      sorted.sort((a, b) => {
        const pa = getEffectiveEventPrices(a);
        const pb = getEffectiveEventPrices(b);
        const ha = pa.giaEvent > 0 || a.isFree ? 1 : 0;
        const hb = pb.giaEvent > 0 || b.isFree ? 1 : 0;
        return hb - ha;
      });
    }
    return sorted;
  }

  function getEventSelectedTotalQty() {
    let total = 0;
    for (const it of stk.eventItems) {
      const q = Number(stk.eventSelectedQty[it.id] || 0);
      if (q > 0) total += q;
    }
    return total;
  }

  function syncEventSettingsModalMode(mode) {
    const m = mode === 'excel' ? 'excel' : 'sheet';
    document.querySelectorAll('input[name="stk-ev-source-mode"]').forEach((r) => {
      r.checked = r.value === m;
    });
    $('stk-src-opt-sheet')?.classList.toggle('active', m === 'sheet');
    const exOpt = $('stk-src-opt-excel');
    if (exOpt) {
      exOpt.classList.toggle('active', m === 'excel');
      exOpt.classList.toggle('is-excel', m === 'excel');
    }
    $('stk-ev-pane-sheet')?.classList.toggle('hidden', m !== 'sheet');
    $('stk-ev-pane-excel')?.classList.toggle('hidden', m !== 'excel');
  }

  function renderEventConfigBox() {
    const barEl = $('stk-event-source-bar');
    const badgeEl = $('stk-event-source-badge');
    const statusEl = $('stk-event-source-status');
    const reloadBtn = $('btn-stk-ev-reload');
    const isExcel = stk.eventSourceType === 'excel' && stk.eventExcelMeta;

    if (barEl) barEl.classList.toggle('is-excel', Boolean(isExcel));
    if (badgeEl) {
      badgeEl.classList.toggle('is-excel', Boolean(isExcel));
      badgeEl.textContent = isExcel ? '📊 Đang dùng: File Excel' : '🔗 Đang dùng: Google Sheet';
    }
    if (reloadBtn) {
      reloadBtn.classList.toggle('hidden', Boolean(isExcel));
    }
    if (statusEl) {
      if (isExcel) {
        const when = stk.eventExcelMeta.loadedAt ? ` · ${formatTimestampVN(stk.eventExcelMeta.loadedAt)}` : '';
        statusEl.textContent = `${stk.eventExcelMeta.fileName} (${stk.eventTabs.length} mục · ${stk.eventItems.length} SP)${when}`;
      } else if (stk.sheetUrl) {
        const lbl = stk.sheetTitle ? `${stk.sheetTitle} · ` : '';
        const who = stk.sheetUpdatedBy ? ` · ${stk.sheetUpdatedBy}` : '';
        statusEl.textContent = `${lbl}${stk.eventTabs.length} mục · ${stk.eventItems.length} SP${who}`;
      } else {
        statusEl.textContent = 'Chưa chọn nguồn bảng giá — bấm "Cài đặt nguồn" để chọn Google Sheet hoặc File Excel.';
      }
    }

    // Đồng bộ bên trong Modal Cài đặt nguồn
    const excelRow = $('stk-ev-excel-active-row');
    const excelMetaEl = $('stk-ev-excel-meta');
    if (excelRow) excelRow.classList.toggle('hidden', !isExcel);
    if (excelMetaEl && isExcel) {
      excelMetaEl.textContent = `✅ Đang dùng file: ${stk.eventExcelMeta.fileName} (${stk.eventTabs.length} mục · ${stk.eventItems.length} SP)`;
    }

    const adminFields = $('stk-event-admin-fields');
    const staffReadonly = $('stk-event-staff-readonly');
    if (adminFields) adminFields.classList.toggle('hidden', !stk.canEditLink);
    if (staffReadonly) staffReadonly.classList.toggle('hidden', stk.canEditLink);

    if (stk.canEditLink) {
      const urlInput = $('stk-event-sheet-url');
      const titleInput = $('stk-event-sheet-title');
      if (urlInput && document.activeElement !== urlInput) urlInput.value = stk.sheetUrl;
      if (titleInput && document.activeElement !== titleInput) titleInput.value = stk.sheetTitle;
      const metaEl = $('stk-event-admin-meta');
      if (metaEl) {
        if (stk.sheetUrl) {
          const who = stk.sheetUpdatedBy ? ` · Cập nhật bởi ${stk.sheetUpdatedBy}` : '';
          const when = stk.sheetUpdatedAt ? ` (${formatTimestampVN(stk.sheetUpdatedAt)})` : '';
          metaEl.textContent = `✅ Đã lưu link Google Sheet${who}${when}`;
        } else {
          metaEl.textContent = 'Dán link Google Sheet (bật chế độ "Bất kỳ ai có đường liên kết đều xem được") rồi bấm Lưu.';
        }
      }
    } else if (staffReadonly) {
      const txtEl = $('stk-event-staff-readonly-text');
      const btnEl = $('btn-stk-ev-staff-use-sheet');
      if (txtEl) {
        txtEl.textContent = stk.sheetUrl
          ? `🔗 Đã liên kết Google Sheet chung của cụm${stk.sheetTitle ? ` (${stk.sheetTitle})` : ''}.`
          : '⚠️ Admin / Quản trị viên chưa gắn link Google Sheet chung. Bạn có thể chuyển sang tab "Dùng File Excel" ở trên để tải file riêng.';
      }
      if (btnEl) btnEl.classList.toggle('hidden', !stk.sheetUrl);
    }
  }

  function renderEventSheetTabs() {
    const wrap = $('stk-event-sheet-tabs');
    if (!wrap) return;
    if (!stk.eventTabs.length) {
      wrap.innerHTML = '';
      wrap.classList.add('hidden');
      return;
    }
    wrap.classList.remove('hidden');
    const totalCount = stk.eventItems.length;
    const totalPriced = stk.eventItems.filter((i) => getEffectiveEventPrices(i).giaEvent > 0 || i.isFree).length;

    const chips = [
      `<button type="button" class="stk-sheet-pill ${stk.eventActiveGid === 'ALL' ? 'active' : ''}" data-gid="ALL">
        <span>Tất cả mục</span>
        <span class="stk-pill-cnt">${totalCount}</span>
      </button>`,
    ];
    for (const tab of stk.eventTabs) {
      const active = stk.eventActiveGid === tab.gid ? 'active' : '';
      const sub = tab.priced_count > 0 && tab.priced_count < tab.count ? `${tab.priced_count}/${tab.count}` : String(tab.count);
      chips.push(
        `<button type="button" class="stk-sheet-pill ${active}" data-gid="${escapeHtml(tab.gid)}">
          <span>${escapeHtml(tab.name)}</span>
          <span class="stk-pill-cnt">${escapeHtml(sub)}</span>
        </button>`
      );
    }
    wrap.innerHTML = chips.join('');

    const statEl = $('stk-event-summary-line');
    if (statEl) {
      statEl.textContent = `Tổng ${totalCount} mã SP (${totalPriced} mã có giá sẵn) trong ${stk.eventTabs.length} mục Google Sheet.`;
    }

    // Hiện thông báo chính sách của tab đang chọn (nếu có)
    const noticeEl = $('stk-event-tab-notices');
    if (noticeEl) {
      const activeTab = stk.eventTabs.find((t) => t.gid === stk.eventActiveGid);
      const notices = activeTab?.notices || [];
      if (notices.length > 0) {
        noticeEl.innerHTML = notices.map((n) => `<div>📌 ${escapeHtml(n)}</div>`).join('');
        noticeEl.classList.remove('hidden');
      } else {
        noticeEl.classList.add('hidden');
        noticeEl.innerHTML = '';
      }
    }
  }

  function renderEventFilterDropdowns() {
    const scopeItems =
      stk.eventActiveGid === 'ALL'
        ? stk.eventItems
        : stk.eventItems.filter((it) => it.tabGid === stk.eventActiveGid);

    const kmSet = new Set();
    for (const it of scopeItems) {
      if (it.loaiKM) kmSet.add(it.loaiKM);
    }
    const kmSel = $('stk-ev-filter-km');
    if (kmSel) {
      const kmList = Array.from(kmSet).sort((a, b) => a.localeCompare(b, 'vi'));
      if (stk.eventLoaiKM !== 'ALL' && !kmSet.has(stk.eventLoaiKM)) stk.eventLoaiKM = 'ALL';
      kmSel.innerHTML =
        `<option value="ALL">Tất cả loại KM (${kmList.length})</option>` +
        kmList.map((k) => `<option value="${escapeHtml(k)}" ${stk.eventLoaiKM === k ? 'selected' : ''}>${escapeHtml(k)}</option>`).join('');
    }

    const nhomScope =
      stk.eventLoaiKM === 'ALL'
        ? scopeItems
        : scopeItems.filter((it) => (it.loaiKM || '(Không phân loại)') === stk.eventLoaiKM);
    const nhomSet = new Set();
    for (const it of nhomScope) {
      if (it.nhomHang) nhomSet.add(it.nhomHang);
    }
    const nhomSel = $('stk-ev-filter-nhom');
    if (nhomSel) {
      const nhomList = Array.from(nhomSet).sort((a, b) => a.localeCompare(b, 'vi'));
      if (stk.eventNhomHang !== 'ALL' && !nhomSet.has(stk.eventNhomHang)) stk.eventNhomHang = 'ALL';
      nhomSel.innerHTML =
        `<option value="ALL">Tất cả nhóm hàng (${nhomList.length})</option>` +
        nhomList.map((n) => `<option value="${escapeHtml(n)}" ${stk.eventNhomHang === n ? 'selected' : ''}>${escapeHtml(n)}</option>`).join('');
    }
  }

  function updateEventPrintButton() {
    const total = getEventSelectedTotalQty();
    const btn = $('btn-stk-ev-print');
    if (btn) {
      btn.textContent = `🖨️ IN STICKER (${total})`;
      btn.disabled = total <= 0;
    }
    const histBadge = $('stk-ev-hist-count');
    if (histBadge) {
      histBadge.textContent = stk.eventHistory.length > 0 ? `(${stk.eventHistory.length})` : '';
    }
  }

  function renderEventTable() {
    const tbody = $('stk-ev-tbody');
    const emptyEl = $('stk-ev-empty');
    const countEl = $('stk-ev-filtered-count');
    if (!tbody) return;

    if (stk.eventLoading) {
      tbody.innerHTML = '';
      if (emptyEl) {
        emptyEl.textContent = '⏳ Đang tải bảng giá từ Google Sheets...';
        emptyEl.classList.remove('hidden');
      }
      updateEventPrintButton();
      return;
    }

    if (stk.eventError) {
      tbody.innerHTML = '';
      if (emptyEl) {
        emptyEl.textContent = `⚠️ ${stk.eventError}`;
        emptyEl.classList.remove('hidden');
      }
      updateEventPrintButton();
      return;
    }

    if (!stk.sheetUrl && stk.eventSourceType !== 'excel') {
      tbody.innerHTML = '';
      if (emptyEl) {
        emptyEl.textContent = 'Chưa có bảng giá Event. Hãy bấm "📂 Nhập file Excel" hoặc "⚙️ Cài đặt" để nhập link Google Sheet.';
        emptyEl.classList.remove('hidden');
      }
      updateEventPrintButton();
      return;
    }

    const filtered = getFilteredEventItems();
    if (countEl) countEl.textContent = `Hiển thị ${filtered.length} sản phẩm`;

    // Sync select-all checkbox
    const selectAll = $('stk-ev-select-all');
    if (selectAll) {
      const selectable = filtered.filter((it) => {
        const p = getEffectiveEventPrices(it);
        return p.giaEvent > 0 || it.isFree;
      });
      selectAll.checked =
        selectable.length > 0 && selectable.every((it) => Number(stk.eventSelectedQty[it.id] || 0) > 0);
    }

    if (filtered.length === 0) {
      tbody.innerHTML = '';
      if (emptyEl) {
        const activeTab = stk.eventTabs.find((t) => t.gid === stk.eventActiveGid);
        emptyEl.textContent = activeTab && activeTab.count === 0
          ? `Mục "${activeTab.name}" chỉ có thông báo chính sách chung, không có danh sách mã sản phẩm.`
          : 'Không có sản phẩm nào phù hợp bộ lọc hiện tại.';
        emptyEl.classList.remove('hidden');
      }
      updateEventPrintButton();
      return;
    }

    if (emptyEl) emptyEl.classList.add('hidden');

    // Giới hạn render tối đa 400 dòng mỗi lần để mượt trên điện thoại
    const visible = filtered.slice(0, 400);
    const rowsHtml = visible
      .map((it) => {
        const qty = Number(stk.eventSelectedQty[it.id] || 0);
        const { giaGoc, giaEvent, isManual } = getEffectiveEventPrices(it);
        const hasPrice = giaEvent > 0 || it.isFree;
        const giamVal = giaGoc > giaEvent && giaEvent > 0 ? giaGoc - giaEvent : 0;
        const giamPct = giaGoc > 0 && giamVal > 0 ? Math.round((giamVal / giaGoc) * 100) : 0;

        const priceCellHtml = it.isFree && !isManual
          ? `<span class="stk-badge-free">0đ (Miễn phí)</span>`
          : giaEvent > 0
          ? `<button type="button" class="stk-price-edit-btn" data-ev-edit="${escapeHtml(it.id)}" title="Bấm để sửa giá tạm">${escapeHtml(formatVndFull(giaEvent))}${isManual ? ' <span class="stk-manual-tag">tay</span>' : ''}</button>`
          : `<button type="button" class="stk-price-missing-btn" data-ev-edit="${escapeHtml(it.id)}">${escapeHtml(it.giaEventText ? it.giaEventText.slice(0, 28) : '+ Nhập giá')}</button>`;

        return `
          <tr class="${qty > 0 ? 'stk-row-selected' : ''}" data-ev-row="${escapeHtml(it.id)}">
            <td class="stk-td-center">
              <input type="checkbox" class="stk-ev-chk" data-ev-id="${escapeHtml(it.id)}" ${qty > 0 ? 'checked' : ''} />
            </td>
            <td>
              <input type="number" min="0" max="999" class="stk-qty-input stk-ev-qty" data-ev-id="${escapeHtml(it.id)}" value="${qty}" />
            </td>
            <td class="stk-td-group">
              <div class="stk-group-pill">${escapeHtml(it.nhomHang || it.tabName)}</div>
              ${it.loaiKM ? `<div class="stk-sub-meta">${escapeHtml(it.loaiKM)}</div>` : ''}
              ${stk.eventActiveGid === 'ALL' ? `<div class="stk-sub-tab-tag">${escapeHtml(it.tabName)}</div>` : ''}
            </td>
            <td class="stk-td-prod">
              <div class="stk-code-line"><span class="stk-code-badge">${escapeHtml(it.maSP)}</span></div>
              <div class="stk-prod-title">${escapeHtml(it.tenSP)}</div>
              ${it.ghiChu ? `<div class="stk-prod-note">${escapeHtml(it.ghiChu)}</div>` : ''}
            </td>
            <td class="stk-td-num stk-orig-cell">${giaGoc > 0 ? escapeHtml(formatVndFull(giaGoc)) : '<span class="muted">--</span>'}</td>
            <td class="stk-td-num">${priceCellHtml}</td>
            <td class="stk-td-num ${giamVal > 0 ? 'stk-discount-cell' : 'muted'}">
              ${giamVal > 0 ? `-${escapeHtml(formatVndFull(giamVal))}<div class="stk-pct-tag">-${giamPct}%</div>` : hasPrice ? '--' : '<span class="muted">--</span>'}
            </td>
          </tr>
        `;
      })
      .join('');

    const moreHtml =
      filtered.length > 400
        ? `<tr><td colspan="7" class="stk-more-note">Đang hiển thị 400/${filtered.length} sản phẩm đầu tiên. Hãy chọn 1 mục cụ thể hoặc gõ mã/tên sản phẩm để lọc nhanh hơn.</td></tr>`
        : '';

    tbody.innerHTML = rowsHtml + moreHtml;
    updateEventPrintButton();
  }

  function renderEventPanel() {
    renderEventConfigBox();
    renderEventSheetTabs();
    renderEventFilterDropdowns();
    renderEventTable();
    renderHistorySection('event');
  }

  function openManualPriceModal(itemId) {
    const item = stk.eventItems.find((i) => i.id === itemId);
    if (!item) return;
    stk.manualPriceItemId = itemId;
    const { giaGoc, giaEvent } = getEffectiveEventPrices(item);
    $('stk-mp-name').textContent = `${item.maSP} — ${item.tenSP}`;
    $('stk-mp-note').textContent = item.giaEventText ? `Ghi chú trên Sheet: ${item.giaEventText}` : 'Nhập giá Event để in tem cho sản phẩm này.';
    $('stk-mp-orig').value = formatInputVnd(giaGoc);
    $('stk-mp-event').value = formatInputVnd(giaEvent);
    $('stk-mp-qty').value = String(Math.max(1, Number(stk.eventSelectedQty[itemId] || 1)));
    $('sticker-manual-price-modal').classList.remove('hidden');
    setTimeout(() => $('stk-mp-event')?.focus(), 40);
  }

  function handleEventScanEnter(rawCode) {
    const inputEl = $('stk-ev-search');
    const code = String(rawCode || '').trim().toUpperCase().replace(/[\s.]+/g, '');
    if (!code) return;
    const stripped = code.replace(/^0+/, '');

    // Tìm khớp mã SP trong toàn bộ sheet hoặc mục đang chọn
    const pool = stk.eventActiveGid === 'ALL'
      ? stk.eventItems
      : stk.eventItems.filter((i) => i.tabGid === stk.eventActiveGid);
    let found = pool.find((i) => i.maSP === code || i.maSP.replace(/^0+/, '') === stripped);
    if (!found && stk.eventActiveGid !== 'ALL') {
      found = stk.eventItems.find((i) => i.maSP === code || i.maSP.replace(/^0+/, '') === stripped);
    }

    if (found) {
      const p = getEffectiveEventPrices(found);
      if (p.giaEvent <= 0 && !found.isFree) {
        flashInputBorder(inputEl, true);
        if (inputEl) inputEl.value = '';
        stk.eventSearch = '';
        openManualPriceModal(found.id);
        return;
      }
      stk.eventSelectedQty[found.id] = Number(stk.eventSelectedQty[found.id] || 0) + 1;
      flashInputBorder(inputEl, true);
      showToast(`+1 tem: ${found.tenSP.slice(0, 48)} (SL: ${stk.eventSelectedQty[found.id]})`);
      if (inputEl) {
        inputEl.value = '';
        inputEl.focus();
      }
      stk.eventSearch = '';
      renderEventTable();
    } else {
      flashInputBorder(inputEl, false);
      showToast(`Không tìm thấy mã "${code}" trong bảng giá Event.`);
      if (inputEl) {
        inputEl.select();
        inputEl.focus();
      }
    }
  }

  function exportEventFilteredExcel() {
    if (typeof window.XLSX === 'undefined') {
      showToast('Chưa tải được thư viện xuất Excel.');
      return;
    }
    const list = getFilteredEventItems();
    if (!list.length) {
      showToast('Không có dữ liệu để xuất Excel.');
      return;
    }
    const rows = [
      ['Mục (Sheet)', 'Loại KM', 'Nhóm hàng', 'Mã sản phẩm', 'Tên sản phẩm', 'Giá gốc', 'Giá Event', 'Giảm giá', 'Ghi chú'],
    ];
    for (const it of list) {
      const { giaGoc, giaEvent } = getEffectiveEventPrices(it);
      const giam = giaGoc > giaEvent && giaEvent > 0 ? giaGoc - giaEvent : 0;
      rows.push([
        it.tabName,
        it.loaiKM || '',
        it.nhomHang || '',
        it.maSP,
        it.tenSP,
        giaGoc || '',
        giaEvent || (it.isFree ? 0 : it.giaEventText || ''),
        giam || '',
        it.ghiChu || '',
      ]);
    }
    const ws = window.XLSX.utils.aoa_to_sheet(rows);
    const wb = window.XLSX.utils.book_new();
    window.XLSX.utils.book_append_sheet(wb, ws, 'BangGiaEvent');
    const activeTab = stk.eventTabs.find((t) => t.gid === stk.eventActiveGid);
    const suffix = activeTab ? activeTab.name.replace(/[^\w\u00C0-\u1EF9-]+/g, '_').slice(0, 32) : 'TatCa';
    window.XLSX.writeFile(wb, `bang_gia_event_${suffix}.xlsx`);
    showToast(`Đã xuất ${list.length} sản phẩm ra Excel.`);
  }

  /* ==================== 2. STICKER TỰ CHỌN ==================== */
  function getValidCustomPrintItems() {
    const items = [];
    stk.customRows.forEach((row, idx) => {
      const tenSP = String(row.tenSP || '').trim();
      const giaGoc = parseDigitsPrice(row.giaGoc);
      const giaGiam = parseDigitsPrice(row.giaGiam);
      const qty = Math.max(0, Math.floor(Number(row.soLuong) || 0));
      if (!tenSP || qty <= 0 || (!giaGiam && !giaGoc)) return;
      const cleanCode = String(row.maSP || '').replace(/\s+/g, '').trim();
      items.push({
        product: {
          maSP: cleanCode || `TC${idx + 1}-${row.id.slice(-4)}`,
          tenSP: cleanStickerName(tenSP),
          giaGoc: giaGoc || giaGiam,
          price: giaGiam || giaGoc,
          nhomHang: String(row.nhomHang || '').trim(),
          title: String(row.title || '').trim(),
          noBarcode: !cleanCode,
        },
        quantity: qty,
      });
    });
    return items;
  }

  function updateCustomPrintButton() {
    const valid = getValidCustomPrintItems();
    const total = valid.reduce((s, x) => s + x.quantity, 0);
    const btn = $('btn-stk-custom-print');
    if (btn) {
      btn.textContent = `🖨️ IN STICKER (${total})`;
      btn.disabled = total <= 0;
    }
    const histBadge = $('stk-custom-hist-count');
    if (histBadge) {
      histBadge.textContent = stk.customHistory.length > 0 ? `(${stk.customHistory.length})` : '';
    }
  }

  function renderCustomRows() {
    const wrap = $('stk-custom-rows');
    if (!wrap) return;
    wrap.innerHTML = stk.customRows
      .map(
        (row, idx) => `
      <div class="stk-custom-card" data-cid="${escapeHtml(row.id)}">
        <div class="stk-custom-card-head">
          <strong>Tem ${idx + 1}</strong>
          <div class="stk-custom-card-actions">
            <button type="button" class="btn btn-ghost btn-sm" data-cact="dup" data-cid="${escapeHtml(row.id)}">Nhân bản</button>
            <button type="button" class="btn btn-danger-outline btn-sm" data-cact="del" data-cid="${escapeHtml(row.id)}">Xoá</button>
          </div>
        </div>
        <div class="stk-custom-grid">
          <div class="field stk-col-span-2">
            <label>Tên sản phẩm <span class="stk-req">*</span></label>
            <input type="text" data-cfield="tenSP" data-cid="${escapeHtml(row.id)}" value="${escapeHtml(row.tenSP)}" placeholder="VD: Nồi cơm điện Sharp 1.8 lít" />
          </div>
          <div class="field">
            <label>Giá gốc <span class="muted">(tuỳ chọn)</span></label>
            <input type="text" inputmode="numeric" data-cfield="giaGoc" data-cid="${escapeHtml(row.id)}" value="${escapeHtml(formatInputVnd(row.giaGoc))}" placeholder="VD: 1.190.000" />
          </div>
          <div class="field">
            <label>Giá giảm <span class="stk-req">*</span></label>
            <input type="text" inputmode="numeric" data-cfield="giaGiam" data-cid="${escapeHtml(row.id)}" value="${escapeHtml(formatInputVnd(row.giaGiam))}" placeholder="VD: 850.000" />
          </div>
          <div class="field">
            <label>Số lượng tem</label>
            <input type="number" min="0" max="999" data-cfield="soLuong" data-cid="${escapeHtml(row.id)}" value="${escapeHtml(String(row.soLuong ?? 1))}" />
          </div>
          <div class="field">
            <label>Tiêu đề riêng <span class="muted">(tuỳ chọn)</span></label>
            <input type="text" data-cfield="title" data-cid="${escapeHtml(row.id)}" value="${escapeHtml(row.title)}" placeholder="Trống = theo tiêu đề chung" />
          </div>
          <div class="field">
            <label>Dòng chữ đen trên <span class="muted">(tuỳ chọn)</span></label>
            <input type="text" data-cfield="nhomHang" data-cid="${escapeHtml(row.id)}" value="${escapeHtml(row.nhomHang)}" placeholder="VD: NỒI CƠM" />
          </div>
          <div class="field">
            <label>Mã vạch <span class="muted">(tuỳ chọn)</span></label>
            <input type="text" data-cfield="maSP" data-cid="${escapeHtml(row.id)}" value="${escapeHtml(row.maSP)}" placeholder="Trống = ẩn mã vạch" />
          </div>
        </div>
      </div>
    `
      )
      .join('');
    updateCustomPrintButton();
  }

  function renderCustomPanel() {
    $('stk-custom-guide')?.classList.toggle('hidden', !stk.customShowGuide);
    renderCustomRows();
    renderHistorySection('custom');
  }

  /* ==================== 3. IN STICKER MẪU 81 ==================== */
  function parseMau81WorkbookRows(filesArrayBuffers) {
    if (typeof window.XLSX === 'undefined') {
      throw new Error('Thư viện đọc Excel chưa sẵn sàng.');
    }
    const dedupe = new Map();

    for (const buf of filesArrayBuffers) {
      const wb = window.XLSX.read(new Uint8Array(buf), { type: 'array' });
      const firstSheet = wb.Sheets[wb.SheetNames[0]];
      if (!firstSheet) continue;
      const matrix = window.XLSX.utils.sheet_to_json(firstSheet, { header: 1, defval: '' });

      // Kiểm tra trước theo cột chuẩn ERP Mẫu 81: A(0)=ten, B(1)=model, E(4)=goc, F(5)=giam, AK(36)=ma
      let foundStandard = 0;
      for (const row of matrix) {
        if (!Array.isArray(row)) continue;
        const maRaw = String(row[36] ?? '')
          .replace(/\s+/g, ' ')
          .trim()
          .toUpperCase()
          .replace(/\.0$/, '');
        if (!maRaw || !/^[0-9A-Z]{4,}$/.test(maRaw)) continue;
        const goc = parseDigitsPrice(row[4]);
        const giam = parseDigitsPrice(row[5]);
        if (!goc && !giam) continue;
        foundStandard++;

        const existing = dedupe.get(maRaw);
        if (existing) {
          existing.soLuong += 1;
          continue;
        }
        const rawName = `${String(row[0] ?? '').trim()} ${String(row[1] ?? '').trim()}`.trim();
        const tenSP = cleanStickerName(rawName) || maRaw;
        dedupe.set(maRaw, {
          maSP: maRaw,
          tenSP,
          giaGoc: goc || giam,
          price: giam || goc,
          nhomHang: '',
          soLuong: 1,
        });
      }

      // Fallback nếu người dùng upload file Excel mẫu có dòng tiêu đề tên cột khác vị trí AK(36)
      if (foundStandard === 0) {
        let hRow = -1;
        let cMa = -1;
        let cTen = -1;
        let cModel = -1;
        let cGoc = -1;
        let cGiam = -1;
        for (let r = 0; r < Math.min(matrix.length, 15); r++) {
          const row = matrix[r];
          if (!Array.isArray(row)) continue;
          const norms = row.map((c) => normSearchStr(c));
          const iMa = norms.findIndex((h) => h === 'ma sp' || h === 'ma san pham' || h === 'msp' || h === 'code');
          const iTen = norms.findIndex((h) => h === 'ten sp' || h === 'ten san pham' || h.includes('ten san pham'));
          if (iMa !== -1 && iTen !== -1) {
            hRow = r;
            cMa = iMa;
            cTen = iTen;
            cModel = norms.findIndex((h) => h.includes('model'));
            cGoc = norms.findIndex((h) => h.includes('gia goc') || h.includes('gia ban goc') || h.includes('niem yet'));
            cGiam = norms.findIndex((h) => h.includes('gia giam') || h.includes('gia event') || h.includes('gia km') || h.includes('sau cung'));
            break;
          }
        }
        if (hRow !== -1) {
          for (let r = hRow + 1; r < matrix.length; r++) {
            const row = matrix[r];
            if (!Array.isArray(row)) continue;
            const maRaw = String(row[cMa] ?? '')
              .replace(/[\s.]+/g, '')
              .trim()
              .toUpperCase()
              .replace(/\.0$/, '');
            if (!maRaw || !/^[0-9A-Z]{4,}$/.test(maRaw)) continue;
            const goc = cGoc !== -1 ? parseDigitsPrice(row[cGoc]) : 0;
            const giam = cGiam !== -1 ? parseDigitsPrice(row[cGiam]) : 0;
            if (!goc && !giam) continue;
            const existing = dedupe.get(maRaw);
            if (existing) {
              existing.soLuong += 1;
              continue;
            }
            const tenRaw = `${String(row[cTen] ?? '').trim()} ${cModel !== -1 ? String(row[cModel] ?? '').trim() : ''}`.trim();
            dedupe.set(maRaw, {
              maSP: maRaw,
              tenSP: cleanStickerName(tenRaw) || maRaw,
              giaGoc: goc || giam,
              price: giam || goc,
              nhomHang: '',
              soLuong: 1,
            });
          }
        }
      }
    }

    return Array.from(dedupe.values());
  }

  async function handleM81Files(fileList) {
    const files = Array.from(fileList || []).filter((f) => /\.(xlsx|xls)$/i.test(f.name));
    if (!files.length) {
      showToast('Vui lòng chọn file Excel (.xlsx hoặc .xls) xuất từ ERP Mẫu 81.');
      return;
    }
    try {
      const buffers = await Promise.all(files.map((f) => f.arrayBuffer()));
      const parsed = parseMau81WorkbookRows(buffers);
      if (!parsed.length) {
        showToast('Không tìm thấy mã sản phẩm hợp lệ trong file Mẫu 81 (kiểm tra đã chọn "Xuất Excel Data only").');
        return;
      }
      stk.m81Products = parsed;
      const sel = {};
      for (const p of parsed) sel[p.maSP] = p.soLuong || 1;
      stk.m81SelectedQty = sel;
      stk.m81FileInfo = {
        fileCount: files.length,
        productCount: parsed.length,
        timestamp: formatTimestampVN(Date.now()),
        names: files.map((f) => f.name).slice(0, 5),
      };
      saveLS('m81_products_v1', stk.m81Products);
      saveLS('m81_selected_v1', stk.m81SelectedQty);
      saveLS('m81_fileinfo_v1', stk.m81FileInfo);
      showToast(`Đã nạp ${files.length} file · ${parsed.length} mã sản phẩm Mẫu 81!`);
      renderM81Panel();
    } catch (err) {
      showToast(err.message || 'Lỗi đọc file Excel Mẫu 81.');
    }
  }

  function getFilteredM81Products() {
    const q = normSearchStr(stk.m81Search);
    if (!q) return stk.m81Products;
    const stripped = q.replace(/^0+/, '');
    return stk.m81Products.filter((p) => {
      if (normSearchStr(`${p.maSP} ${p.tenSP}`).includes(q)) return true;
      if (stripped && p.maSP.toLowerCase().replace(/^0+/, '').includes(stripped)) return true;
      return false;
    });
  }

  function getM81SelectedTotalQty() {
    let total = 0;
    for (const p of stk.m81Products) {
      const q = Number(stk.m81SelectedQty[p.maSP] || 0);
      if (q > 0) total += q;
    }
    return total;
  }

  function updateM81PrintButton() {
    const total = getM81SelectedTotalQty();
    const btn = $('btn-stk-m81-print');
    if (btn) {
      btn.textContent = `🖨️ IN STICKER (${total})`;
      btn.disabled = total <= 0;
    }
    const histBadge = $('stk-m81-hist-count');
    if (histBadge) {
      histBadge.textContent = stk.m81History.length > 0 ? `(${stk.m81History.length})` : '';
    }
  }

  function handleM81ScanEnter(rawCode) {
    const inputEl = $('stk-m81-search');
    const code = String(rawCode || '').trim().toUpperCase().replace(/\s+/g, '');
    if (!code) return;
    const stripped = code.replace(/^0+/, '');
    const found = stk.m81Products.find((p) => p.maSP === code || p.maSP.replace(/^0+/, '') === stripped);
    if (found) {
      stk.m81SelectedQty[found.maSP] = Number(stk.m81SelectedQty[found.maSP] || 0) + 1;
      saveLS('m81_selected_v1', stk.m81SelectedQty);
      flashInputBorder(inputEl, true);
      showToast(`+1 tem: ${found.tenSP.slice(0, 48)} (SL: ${stk.m81SelectedQty[found.maSP]})`);
      if (inputEl) {
        inputEl.value = '';
        inputEl.focus();
      }
      stk.m81Search = '';
      renderM81Table();
    } else {
      flashInputBorder(inputEl, false);
      showToast(`Không thấy mã "${code}" trong danh sách Mẫu 81.`);
      if (inputEl) {
        inputEl.select();
        inputEl.focus();
      }
    }
  }

  function renderM81Table() {
    const infoEl = $('stk-m81-file-summary');
    const searchRow = $('stk-m81-search-row');
    const tableWrap = $('stk-m81-table-wrap');
    const tbody = $('stk-m81-tbody');
    if (!tbody) return;

    if (infoEl) {
      if (stk.m81FileInfo && stk.m81Products.length > 0) {
        infoEl.textContent = `✅ Đã tải ${stk.m81FileInfo.fileCount} file · ${stk.m81Products.length} mã sản phẩm · ${stk.m81FileInfo.timestamp}`;
        infoEl.classList.remove('hidden');
      } else {
        infoEl.classList.add('hidden');
      }
    }

    const hasData = stk.m81Products.length > 0;
    searchRow?.classList.toggle('hidden', !hasData);
    tableWrap?.classList.toggle('hidden', !hasData);
    if (!hasData) {
      tbody.innerHTML = '';
      updateM81PrintButton();
      return;
    }

    const filtered = getFilteredM81Products();
    const selAll = $('stk-m81-select-all');
    if (selAll) {
      selAll.checked =
        filtered.length > 0 && filtered.every((p) => Number(stk.m81SelectedQty[p.maSP] || 0) > 0);
    }

    tbody.innerHTML = filtered
      .map((p) => {
        const qty = Number(stk.m81SelectedQty[p.maSP] || 0);
        const giam = p.giaGoc > p.price ? p.giaGoc - p.price : 0;
        const pct = p.giaGoc > 0 && giam > 0 ? Math.round((giam / p.giaGoc) * 100) : 0;
        return `
          <tr class="${qty > 0 ? 'stk-row-selected' : ''}">
            <td class="stk-td-center">
              <input type="checkbox" class="stk-m81-chk" data-m81-code="${escapeHtml(p.maSP)}" ${qty > 0 ? 'checked' : ''} />
            </td>
            <td>
              <input type="number" min="0" max="999" class="stk-qty-input stk-m81-qty" data-m81-code="${escapeHtml(p.maSP)}" value="${qty}" />
            </td>
            <td class="stk-td-prod">
              <div class="stk-code-line"><span class="stk-code-badge">${escapeHtml(p.maSP)}</span></div>
              <div class="stk-prod-title">${escapeHtml(p.tenSP)}</div>
            </td>
            <td class="stk-td-num stk-orig-cell">${escapeHtml(formatVndFull(p.giaGoc) || '--')}</td>
            <td class="stk-td-num stk-sale-cell">${escapeHtml(formatVndFull(p.price) || '--')}</td>
            <td class="stk-td-num ${giam > 0 ? 'stk-discount-cell' : 'muted'}">
              ${giam > 0 ? `-${escapeHtml(formatVndFull(giam))}<div class="stk-pct-tag">-${pct}%</div>` : '--'}
            </td>
          </tr>
        `;
      })
      .join('');

    updateM81PrintButton();
  }

  function renderM81Panel() {
    $('stk-m81-guide')?.classList.toggle('hidden', !stk.m81ShowGuide);
    renderM81Table();
    renderHistorySection('m81');
  }

  /* ==================== 4. SHARED PRINT MODAL & OCTAGON/CIRCLE/SQUARE RENDERER ==================== */
  function openPrintCustomizer(mode, selectedProducts, overrideTitle) {
    if (!selectedProducts || selectedProducts.length === 0) {
      showToast('Chưa có sản phẩm hợp lệ nào được chọn để in.');
      return;
    }
    stk.printModalMode = mode;
    stk.printModalProducts = selectedProducts.map((entry) => ({
      product: { ...entry.product },
      quantity: Number(entry.quantity || 1),
    }));
    const baseCfg =
      mode === 'event' ? stk.eventConfig : mode === 'm81' ? stk.m81Config : stk.customConfig;
    stk.printModalConfig = { ...defaultConfig(mode), ...baseCfg };
    if (mode === 'event' && overrideTitle) {
      stk.printModalConfig.stickerTitle = overrideTitle;
    } else if (mode === 'custom') {
      const firstCustomTitle = stk.printModalProducts.find((x) => x.product?.title)?.product?.title;
      if (firstCustomTitle) {
        stk.printModalConfig.stickerTitle = firstCustomTitle;
      }
    }

    syncPrintModalControls();
    $('sticker-print-modal').classList.remove('hidden');
    renderPrintPreviewPages();
  }

  function persistActivePrintConfig() {
    const mode = stk.printModalMode;
    const cfg = { ...stk.printModalConfig };
    if (mode === 'event') {
      stk.eventConfig = cfg;
      saveLS('event_cfg_v1', cfg);
    } else if (mode === 'm81') {
      stk.m81Config = cfg;
      saveLS('m81_cfg_v1', cfg);
    } else if (mode === 'custom') {
      stk.customConfig = cfg;
      saveLS('custom_cfg_v1', cfg);
    }
  }

  function renderPrintModalItemsList() {
    const listEl = $('stk-print-items-list');
    const titleEl = $('stk-print-items-title');
    if (!listEl) return;
    const items = stk.printModalProducts || [];
    const totalQty = items.reduce((s, x) => s + Number(x.quantity || 0), 0);
    if (titleEl) {
      titleEl.textContent = `Danh sách SP lượt in này (${items.length} SP · ${totalQty} tem)`;
    }
    if (!items.length) {
      listEl.innerHTML = '<div class="muted" style="font-size:0.82rem">Chưa có sản phẩm nào.</div>';
      return;
    }
    listEl.innerHTML = items
      .map((entry, idx) => {
        const p = entry.product || {};
        const codeHtml =
          !p.noBarcode && p.maSP
            ? `<span class="stk-print-item-code">${escapeHtml(p.maSP)}</span>`
            : '';
        const priceTxt = formatVndFull(p.price) || '0₫';
        return `
          <div class="stk-print-item-row">
            <div class="stk-print-item-meta">
              <span class="stk-print-item-left">
                <span class="stk-print-item-idx">#${idx + 1}</span>
                ${codeHtml}
                <span>${escapeHtml(priceTxt)}</span>
              </span>
              <span class="stk-print-item-qty">×${Number(entry.quantity || 1)} tem</span>
            </div>
            <input
              type="text"
              class="stk-print-item-name"
              data-pidx="${idx}"
              value="${escapeHtml(p.tenSP || '')}"
              placeholder="Nhập tên sản phẩm hiển thị trên tem..."
            />
          </div>
        `;
      })
      .join('');
  }

  function syncPrintModalControls() {
    const cfg = stk.printModalConfig;
    const titleField = $('stk-cfg-title-field');
    if (titleField) titleField.classList.remove('hidden');
    const titleEl = $('stk-cfg-title');
    if (titleEl) {
      titleEl.value = cfg.stickerTitle || 'GIÁ SỐC';
      titleEl.disabled = false;
    }

    const showGroupEl = $('stk-cfg-showGroup');
    if (showGroupEl) showGroupEl.checked = cfg.showGroupName !== false;
    const groupTextEl = $('stk-cfg-groupText');
    if (groupTextEl) {
      groupTextEl.value = cfg.groupNameOverride || '';
      groupTextEl.disabled = cfg.showGroupName === false;
    }

    const fontSel = $('stk-cfg-font');
    if (fontSel) {
      if (!fontSel.options.length) {
        fontSel.innerHTML = FONT_OPTIONS.map(
          (f) => `<option value="${escapeHtml(f.value)}">${escapeHtml(f.label)}</option>`
        ).join('');
      }
      fontSel.value = cfg.fontFamily || FONT_OPTIONS[0].value;
    }

    document.querySelectorAll('input[name="stk-cfg-printMode"]').forEach((el) => {
      el.checked = el.value === cfg.printMode;
    });
    const pickerEl = $('stk-tpl-picker');
    if (pickerEl && window.DMXMwgFrames) {
      pickerEl.innerHTML = window.DMXMwgFrames.buildPickerHtml(cfg.shape || 'square');
    }
    const extraEl = $('stk-mwg-extra-fields');
    const isMwg = Boolean(window.DMXMwgFrames?.isMwgTemplate(cfg.shape));
    if (extraEl) {
      extraEl.classList.toggle('hidden', !isMwg);
      if (isMwg && window.DMXMwgFrames?.buildFieldsControlHtml) {
        extraEl.innerHTML = window.DMXMwgFrames.buildFieldsControlHtml(cfg);
      } else {
        extraEl.innerHTML = '';
      }
    }

    document.querySelectorAll('input[name="stk-cfg-size"]').forEach((el) => {
      el.checked = el.value === cfg.size;
    });
    document.querySelectorAll('input[name="stk-cfg-priceFormat"]').forEach((el) => {
      el.checked = el.value === cfg.priceFormat;
    });

    const showTitleEl = $('stk-cfg-showTitle');
    if (showTitleEl) showTitleEl.checked = cfg.showTitle !== false;
    const showOrigEl = $('stk-cfg-showOriginal');
    if (showOrigEl) showOrigEl.checked = Boolean(cfg.showOriginalPrice);
    const showNameEl = $('stk-cfg-showProductName');
    if (showNameEl) showNameEl.checked = cfg.showProductName !== false;
    const showBcEl = $('stk-cfg-showBarcode');
    if (showBcEl) showBcEl.checked = cfg.showBarcode !== false;
    const filterDiscEl = $('stk-cfg-filterDiscount');
    if (filterDiscEl) filterDiscEl.checked = Boolean(cfg.filterDiscount);
    const threshEl = $('stk-cfg-discountThreshold');
    if (threshEl) threshEl.value = String(cfg.discountThreshold ?? 10);

    const fpt = getEffectiveFontPt(cfg);
    const fontInputs = [
      ['stk-cfg-fs-group', fpt.group],
      ['stk-cfg-fs-title', fpt.title],
      ['stk-cfg-fs-orig', fpt.orig],
      ['stk-cfg-fs-price', fpt.price],
      ['stk-cfg-fs-name', fpt.name],
    ];
    for (const [inpId, val] of fontInputs) {
      const inp = $(inpId);
      if (inp) inp.value = String(val);
    }

    renderPrintModalItemsList();
  }

  function buildSingleStickerHtml(product, cfg) {
    const size = cfg.size || 'large';
    const shape = cfg.shape || 'square';
    if (window.DMXMwgFrames?.isMwgTemplate(shape)) {
      return window.DMXMwgFrames.buildMwgCardHtml(product, cfg);
    }
    const isNonSquare = shape === 'octagon' || shape === 'circle';
    const isRectSlot = size === 'xlarge' || size === 'landscape';

    const orig = Number(product.giaGoc || 0);
    const promo = Number(product.price || 0);
    const diff = orig > promo ? orig - promo : 0;
    const discountPct = orig > 0 && diff > 0 ? (diff / orig) * 100 : 0;

    let showOrig = Boolean(cfg.showOriginalPrice) && orig > promo && promo > 0;
    if (showOrig && cfg.filterDiscount) {
      const threshold = Number(cfg.discountThreshold || 0);
      if (discountPct < threshold) showOrig = false;
    }

    const displayVal = cfg.printMode === 'reduction' ? (diff > 0 ? -diff : 0) : promo;
    const mainParts = formatStickerPriceParts(displayVal, cfg.priceFormat);
    const origParts = showOrig ? formatStickerPriceParts(orig, cfg.priceFormat) : null;

    const rawTitle = (product.title || cfg.stickerTitle || 'GIÁ SỐC').trim();
    const titleText = cfg.printMode === 'reduction' ? `${rawTitle} GIẢM` : rawTitle;
    const showGroup = cfg.showGroupName !== false;
    const customGroup = String(cfg.groupNameOverride || '').trim();
    const groupText = showGroup ? (customGroup || String(product.nhomHang || '').trim()) : '';

    const fpt = getEffectiveFontPt(cfg, size);
    const fsGroup = `${fpt.group}pt`;
    const fsTitle = `${fpt.title}pt`;
    const fsOrig = `${fpt.orig}pt`;
    const fsPrice = `${fpt.price}pt`;
    const fsName = `${fpt.name}pt`;

    const cardStyles = [`font-family: ${cfg.fontFamily || "'Inter', sans-serif"}`];
    if (isNonSquare && isRectSlot) {
      cardStyles.push('margin-inline: auto');
    }
    if (shape !== 'octagon') {
      const bmm = BORDER_MM[size] || 1.2;
      cardStyles.push(`border: ${bmm}mm solid #000`, 'box-sizing: border-box');
      if (shape === 'circle') cardStyles.push('border-radius: 50%');
    }

    const octagonSvg =
      shape === 'octagon'
        ? `<svg class="stk-octagon-svg" viewBox="0 0 100 100" preserveAspectRatio="none">
             <path d="M50 2 L85 15 L98 50 L85 85 L50 98 L15 85 L2 50 L15 15 Z" fill="white" stroke="black" stroke-width="1.5" />
           </svg>`
        : '';

    const clampClass = isNonSquare ? 'stk-clamp-3' : 'stk-clamp-2';
    const showTitle = cfg.showTitle !== false;
    const showProdName = cfg.showProductName !== false;
    const showBc = cfg.showBarcode !== false;
    const barcodeHtml =
      !showBc || product.noBarcode || !product.maSP
        ? ''
        : `<svg class="stk-barcode-svg" data-barcode-value="${escapeHtml(product.maSP)}"></svg>`;

    return `
      <div class="stk-container stk-slot-${size}">
        <div class="stk-card stk-text-${size} stk-shape-${shape}" style="${cardStyles.join('; ')}">
          ${octagonSvg}
          <div class="stk-card-inner">
            <div class="stk-card-header">
              ${
                groupText
                  ? `<div class="stk-group-name" style="font-size: ${fsGroup};">${escapeHtml(groupText)}</div>`
                  : ''
              }
              ${
                showTitle
                  ? `<div class="stk-shock-label" style="font-size: ${fsTitle};">${escapeHtml(titleText)}</div>`
                  : ''
              }
              ${
                origParts
                  ? `<div class="stk-original-price" style="font-size: ${fsOrig};">${escapeHtml(origParts.number)}${escapeHtml(origParts.unit)}</div>`
                  : ''
              }
            </div>
            <div class="stk-price" style="font-size: ${fsPrice};">
              <span class="stk-price-number">${escapeHtml(mainParts.number)}</span><span class="stk-price-unit">${escapeHtml(mainParts.unit)}</span>
            </div>
            ${
              showProdName
                ? `<div class="stk-product-name ${clampClass}" style="font-size: ${fsName}; text-wrap: balance;">
                    ${escapeHtml(product.tenSP || '')}
                  </div>`
                : ''
            }
            ${barcodeHtml}
          </div>
        </div>
      </div>
    `;
  }

  function buildA4PagesHtml(selectedProducts, cfg) {
    const flat = [];
    for (const entry of selectedProducts) {
      const q = Math.max(0, Math.floor(Number(entry.quantity) || 0));
      for (let i = 0; i < q; i++) flat.push(entry.product);
    }
    const size = cfg.size || 'large';
    const perPage = PER_PAGE[size] || 6;
    const pages = [];
    for (let i = 0; i < flat.length; i += perPage) {
      const chunk = flat.slice(i, i + perPage);
      const cardsHtml = chunk.map((p) => buildSingleStickerHtml(p, cfg)).join('');
      pages.push(`<div class="stk-a4-page stk-page-${size}">${cardsHtml}</div>`);
    }
    return { html: pages.join(''), pageCount: pages.length, totalStickers: flat.length };
  }

  function hydrateBarcodesAndAutoFit(rootEl, cfg) {
    if (!rootEl) return;
    const spec = BARCODE_SPEC[cfg.size || 'large'] || BARCODE_SPEC.large;
    if (typeof window.JsBarcode === 'function') {
      rootEl.querySelectorAll('svg.stk-barcode-svg[data-barcode-value]').forEach((svg) => {
        const val = svg.getAttribute('data-barcode-value') || '';
        if (!val) return;
        try {
          window.JsBarcode(svg, val, {
            format: 'CODE128',
            displayValue: false,
            margin: 0,
            width: spec.width,
            height: spec.height,
            background: 'transparent',
            lineColor: '#000000',
          });
        } catch {
          svg.innerHTML = '';
        }
      });
    }

    // 1. Tự động co font chữ dòng 1-hàng (giá, chữ đen trên, giá gốc) nếu tràn bề rộng khung an toàn
    rootEl.querySelectorAll('.stk-price, .stk-group-name, .stk-original-price').forEach((el) => {
      let fs = parseFloat(window.getComputedStyle(el).fontSize) || 16;
      let guard = 0;
      while (el.scrollWidth > el.clientWidth + 1 && fs > 6 && guard < 220) {
        fs -= 1;
        el.style.fontSize = `${fs}px`;
        guard++;
      }
    });

    // 2. Tự động co tỷ lệ toàn cụm nội dung nếu vượt chiều cao/rộng vùng an toàn (đặc biệt hình bát giác & tròn)
    rootEl.querySelectorAll('.stk-card').forEach((card) => {
      const inner = card.querySelector('.stk-card-inner');
      if (!inner) return;
      inner.style.transform = '';
      const cs = window.getComputedStyle(card);
      const availW = card.clientWidth - (parseFloat(cs.paddingLeft) || 0) - (parseFloat(cs.paddingRight) || 0);
      const availH = card.clientHeight - (parseFloat(cs.paddingTop) || 0) - (parseFloat(cs.paddingBottom) || 0);
      if (availW <= 0 || availH <= 0) return;
      const curW = inner.scrollWidth;
      const curH = inner.scrollHeight;
      if (curH > availH + 1 || curW > availW + 1) {
        const ratio = Math.min(availH / curH, availW / curW) * 0.98;
        const clamped = Math.max(0.32, Math.min(1, ratio));
        inner.style.transformOrigin = 'center center';
        inner.style.transform = `scale(${clamped.toFixed(4)})`;
      }
    });
  }

  function renderPrintPreviewPages() {
    const previewWrap = $('stk-preview-pages');
    const metaEl = $('stk-preview-meta');
    if (!previewWrap) return;

    const cfg = stk.printModalConfig;
    const { html, pageCount, totalStickers } = buildA4PagesHtml(stk.printModalProducts, cfg);
    if (metaEl) {
      const mwgNm = window.DMXMwgFrames?.MWG_META?.[cfg.shape]?.name;
      const shapeLbl = mwgNm || SHAPE_LABELS[cfg.shape] || cfg.shape;
      metaEl.textContent = `${totalStickers} tem · ${pageCount} trang A4 · ${shapeLbl} · ${SIZE_LABELS[cfg.size] || cfg.size}`;
    }

    previewWrap.innerHTML = html;
    requestAnimationFrame(() => {
      hydrateBarcodesAndAutoFit(previewWrap, cfg);
      scalePreviewPagesToFit(previewWrap);
    });
  }

  function scalePreviewPagesToFit(previewWrap) {
    const viewport = $('stk-preview-viewport');
    if (!viewport || !previewWrap) return;
    const availW = Math.max(260, viewport.clientWidth - 32);
    previewWrap.querySelectorAll('.stk-a4-page').forEach((page) => {
      page.style.transform = '';
      page.style.marginBottom = '';
      const rawW = page.offsetWidth;
      const rawH = page.offsetHeight;
      if (rawW > availW) {
        const scale = availW / rawW;
        page.style.transformOrigin = 'top center';
        page.style.transform = `scale(${scale.toFixed(4)})`;
        const shrinkH = rawH * (1 - scale);
        page.style.marginBottom = `${Math.round(14 - shrinkH)}px`;
      }
    });
  }

  function buildStandalonePrintCss(size) {
    const isLandscape = size === 'landscape';
    return `
      @page { size: A4 ${isLandscape ? 'landscape' : 'portrait'}; margin: 0; }
      * { box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
      html, body { margin: 0; padding: 0; background: #fff; color: #1e293b; }
      .stk-a4-page {
        width: ${isLandscape ? '297mm' : '210mm'};
        height: ${isLandscape ? '210mm' : '297mm'};
        padding: 10mm;
        background: #fff;
        display: flex;
        flex-wrap: wrap;
        justify-content: center;
        align-content: ${isLandscape ? 'center' : 'flex-start'};
        align-items: ${isLandscape ? 'center' : 'flex-start'};
        gap: ${size === 'landscape' ? '0mm' : size === 'xlarge' ? '5mm' : '1mm'};
        page-break-after: always;
        break-after: page;
        overflow: hidden;
      }
      .stk-a4-page:last-child { page-break-after: auto; break-after: auto; }
      .stk-container { display: flex; justify-content: center; align-items: center; }
      .stk-slot-landscape { width: 270mm; height: 180mm; }
      .stk-slot-xlarge { width: 180mm; height: 130mm; }
      .stk-slot-large { width: 85mm; height: 85mm; }
      .stk-slot-small { width: 54mm; height: 54mm; }
      .stk-card {
        position: relative;
        width: 100%;
        height: 100%;
        padding: 4mm;
        display: flex;
        flex-direction: column;
        justify-content: center;
        align-items: center;
        background: #fff;
        color: #1e293b;
        overflow: hidden;
      }
      .stk-octagon-svg {
        position: absolute; top: 0; left: 0; width: 100%; height: 100%; z-index: 0; pointer-events: none;
      }
      .stk-card-inner {
        position: relative; z-index: 10; width: 100%;
        display: flex; flex-direction: column; justify-content: center; align-items: center;
        transform-origin: center center;
      }
      .stk-card-header { margin-bottom: 1mm; text-align: center; width: 100%; display: flex; flex-direction: column; align-items: center; }
      .stk-group-name { font-weight: 800; color: #1e293b; text-transform: uppercase; line-height: 1.25; margin-bottom: 0.42em; white-space: nowrap; overflow: hidden; max-width: 100%; }
      .stk-shock-label { font-weight: 900; color: #dc2626; text-transform: uppercase; line-height: 1.16; margin-bottom: 0.14em; max-width: 100%; overflow-wrap: break-word; }
      .stk-original-price { font-weight: 700; color: #64748b; text-decoration: line-through; line-height: 1.15; white-space: nowrap; max-width: 100%; }
      .stk-price {
        font-weight: 900; color: #1e293b; line-height: 1; margin-bottom: 1mm;
        display: flex; justify-content: center; align-items: baseline; white-space: nowrap; width: 100%;
      }
      .stk-price-unit { font-size: 50%; font-weight: 800; margin-left: 0.1em; }
      .stk-product-name {
        font-weight: 500; color: #334155; margin-bottom: 1mm; text-align: center; line-height: 1.25;
        display: -webkit-box; -webkit-box-orient: vertical; overflow: hidden;
      }
      .stk-clamp-2 { -webkit-line-clamp: 2; }
      .stk-clamp-3 { -webkit-line-clamp: 3; }
      .stk-barcode-svg { max-width: 85%; width: auto; display: block; margin-inline: auto; }
      .stk-card.stk-shape-octagon.stk-text-landscape,
      .stk-card.stk-shape-circle.stk-text-landscape { width: 180mm; height: 180mm; padding: 29mm 21mm; }
      .stk-card.stk-shape-octagon.stk-text-xlarge,
      .stk-card.stk-shape-circle.stk-text-xlarge { width: 130mm; height: 130mm; padding: 21mm 15mm; }
      .stk-card.stk-shape-octagon.stk-text-large,
      .stk-card.stk-shape-circle.stk-text-large { padding: 14mm 10mm; }
      .stk-card.stk-shape-octagon.stk-text-small,
      .stk-card.stk-shape-circle.stk-text-small { padding: 9mm 6.5mm; }
      .stk-card.stk-shape-octagon .stk-group-name,
      .stk-card.stk-shape-circle .stk-group-name { max-width: 80%; }
      .stk-card.stk-shape-octagon .stk-shock-label,
      .stk-card.stk-shape-circle .stk-shock-label { max-width: 88%; }
      .stk-card.stk-shape-octagon .stk-original-price,
      .stk-card.stk-shape-circle .stk-original-price { max-width: 88%; }
      .stk-card.stk-shape-octagon .stk-price,
      .stk-card.stk-shape-circle .stk-price { width: 100%; }
      .stk-card.stk-shape-octagon .stk-product-name,
      .stk-card.stk-shape-circle .stk-product-name { max-width: 84%; }
      .stk-card.stk-shape-octagon .stk-barcode-svg,
      .stk-card.stk-shape-circle .stk-barcode-svg { max-width: 74%; }
      .stk-card.stk-shape-octagon.stk-text-landscape .stk-barcode-svg,
      .stk-card.stk-shape-circle.stk-text-landscape .stk-barcode-svg { height: 20mm; }
      .stk-card.stk-shape-octagon.stk-text-xlarge .stk-barcode-svg,
      .stk-card.stk-shape-circle.stk-text-xlarge .stk-barcode-svg { height: 16mm; }
      .stk-card.stk-shape-octagon.stk-text-large .stk-barcode-svg,
      .stk-card.stk-shape-circle.stk-text-large .stk-barcode-svg { height: 10mm; }
      .stk-card.stk-shape-octagon.stk-text-small .stk-barcode-svg,
      .stk-card.stk-shape-circle.stk-text-small .stk-barcode-svg { height: 6.5mm; }
      .stk-text-landscape .stk-group-name { font-size: 40pt; }
      .stk-text-landscape .stk-shock-label { font-size: 44pt; }
      .stk-text-landscape .stk-original-price { font-size: 44pt; }
      .stk-text-landscape .stk-price { font-size: 160pt; }
      .stk-text-landscape .stk-product-name { font-size: 18pt; }
      .stk-text-landscape .stk-barcode-svg { height: 25mm; }
      .stk-text-xlarge .stk-group-name { font-size: 32pt; }
      .stk-text-xlarge .stk-shock-label { font-size: 36pt; }
      .stk-text-xlarge .stk-original-price { font-size: 36pt; }
      .stk-text-xlarge .stk-price { font-size: 130pt; }
      .stk-text-xlarge .stk-product-name { font-size: 14pt; }
      .stk-text-xlarge .stk-barcode-svg { height: 20mm; }
      .stk-text-large .stk-group-name { font-size: 18pt; }
      .stk-text-large .stk-shock-label { font-size: 20pt; }
      .stk-text-large .stk-original-price { font-size: 18pt; }
      .stk-text-large .stk-price { font-size: 60pt; }
      .stk-text-large .stk-product-name { font-size: 8pt; }
      .stk-text-large .stk-barcode-svg { height: 12mm; }
      .stk-text-small .stk-group-name { font-size: 12pt; }
      .stk-text-small .stk-shock-label { font-size: 14pt; }
      .stk-text-small .stk-original-price { font-size: 12pt; }
      .stk-text-small .stk-price { font-size: 32pt; }
      .stk-text-small .stk-product-name { font-size: 6pt; }
      .stk-text-small .stk-barcode-svg { height: 8mm; }
      ${window.DMXMwgFrames?.MWG_PRINT_CSS || ''}
    `;
  }

  function executeStickerPrint(selectedProducts, cfg, recordHistoryMode = null) {
    if (!selectedProducts || !selectedProducts.length) return;

    // 1. Dựng HTML & render sẵn toàn bộ mã vạch SVG ngay trên trang chính để cửa sổ in không bị thiếu mã vạch
    const sandbox = document.createElement('div');
    sandbox.style.cssText = 'position:fixed;left:-99999px;top:0;visibility:hidden;pointer-events:none;';
    const { html } = buildA4PagesHtml(selectedProducts, cfg);
    sandbox.innerHTML = html;
    document.body.appendChild(sandbox);

    const spec = BARCODE_SPEC[cfg.size || 'large'] || BARCODE_SPEC.large;
    if (typeof window.JsBarcode === 'function') {
      sandbox.querySelectorAll('svg.stk-barcode-svg[data-barcode-value]').forEach((svg) => {
        const val = svg.getAttribute('data-barcode-value') || '';
        if (!val) return;
        try {
          window.JsBarcode(svg, val, {
            format: 'CODE128',
            displayValue: false,
            margin: 0,
            width: spec.width,
            height: spec.height,
            background: 'transparent',
            lineColor: '#000000',
          });
        } catch {}
      });
    }
    const serializedPagesHtml = sandbox.innerHTML;
    sandbox.remove();

    // 2. Lưu lịch sử phiên in nếu có
    if (recordHistoryMode) {
      recordPrintSession(recordHistoryMode, selectedProducts, cfg);
    }

    // 3. Dựng tài liệu HTML độc lập cho hộp thoại in
    const docHtml = `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8" />
  <base href="${window.location.origin}/" />
  <title>In Sticker DMX275</title>
  <link rel="stylesheet" href="${GOOGLE_FONTS_HREF}" />
  <style>${buildStandalonePrintCss(cfg.size || 'large')}</style>
</head>
<body>
  ${serializedPagesHtml}
  <script>
    (async function () {
      try { if (document.fonts && document.fonts.ready) await document.fonts.ready; } catch (e) {}
      var imgs = Array.prototype.slice.call(document.images || []);
      await Promise.all(imgs.map(function (img) {
        if (img.complete) return Promise.resolve();
        return new Promise(function (res) { img.onload = res; img.onerror = res; });
      }));
      document.querySelectorAll('.stk-price, .stk-group-name, .stk-original-price').forEach(function (el) {
        var fs = parseFloat(window.getComputedStyle(el).fontSize) || 16;
        var g = 0;
        while (el.scrollWidth > el.clientWidth + 1 && fs > 6 && g < 220) {
          fs -= 1;
          el.style.fontSize = fs + 'px';
          g++;
        }
      });
      document.querySelectorAll('.stk-card').forEach(function (card) {
        var inner = card.querySelector('.stk-card-inner');
        if (!inner) return;
        inner.style.transform = '';
        var cs = window.getComputedStyle(card);
        var availW = card.clientWidth - (parseFloat(cs.paddingLeft) || 0) - (parseFloat(cs.paddingRight) || 0);
        var availH = card.clientHeight - (parseFloat(cs.paddingTop) || 0) - (parseFloat(cs.paddingBottom) || 0);
        if (availW <= 0 || availH <= 0) return;
        var curW = inner.scrollWidth;
        var curH = inner.scrollHeight;
        if (curH > availH + 1 || curW > availW + 1) {
          var ratio = Math.min(availH / curH, availW / curW) * 0.98;
          var clamped = Math.max(0.32, Math.min(1, ratio));
          inner.style.transformOrigin = 'center center';
          inner.style.transform = 'scale(' + clamped.toFixed(4) + ')';
        }
      });
      setTimeout(function () {
        window.focus();
        window.print();
      }, 150);
    })();
  <\/script>
</body>
</html>`;

    const win = window.open('', '_blank');
    if (win) {
      win.document.open();
      win.document.write(docHtml);
      win.document.close();
    } else {
      // Fallback iframe ẩn nếu trình duyệt/PWA chặn popup
      let frame = document.getElementById('stk-hidden-print-frame');
      if (frame) frame.remove();
      frame = document.createElement('iframe');
      frame.id = 'stk-hidden-print-frame';
      frame.style.cssText = 'position:fixed;right:0;bottom:0;width:0;height:0;border:0;';
      document.body.appendChild(frame);
      const fdoc = frame.contentWindow?.document;
      if (fdoc) {
        fdoc.open();
        fdoc.write(docHtml);
        fdoc.close();
      } else {
        showToast('Trình duyệt đang chặn cửa sổ in — vui lòng cho phép popup để in Sticker.');
      }
    }
  }

  /* ==================== 5. LỊCH SỬ PHIÊN IN (CHUNG 3 MỤC) ==================== */
  function getHistoryMeta(mode) {
    if (mode === 'event') {
      return {
        list: stk.eventHistory,
        setList: (v) => { stk.eventHistory = v; saveLS('event_hist_v1', v); },
        prefix: 'EV',
        search: () => stk.eventHistorySearch,
        dateFilter: () => stk.eventHistoryDate,
        statsEl: $('stk-ev-hist-stats'),
        listEl: $('stk-ev-hist-list'),
      };
    }
    if (mode === 'm81') {
      return {
        list: stk.m81History,
        setList: (v) => { stk.m81History = v; saveLS('m81_hist_v1', v); },
        prefix: 'M81',
        search: () => stk.m81HistorySearch,
        dateFilter: () => stk.m81HistoryDate,
        statsEl: $('stk-m81-hist-stats'),
        listEl: $('stk-m81-hist-list'),
      };
    }
    return {
      list: stk.customHistory,
      setList: (v) => { stk.customHistory = v; saveLS('custom_hist_v1', v); },
      prefix: 'TC',
      search: () => stk.customHistorySearch,
      dateFilter: () => stk.customHistoryDate,
      statsEl: $('stk-custom-hist-stats'),
      listEl: $('stk-custom-hist-list'),
    };
  }

  function recordPrintSession(mode, selectedProducts, cfg) {
    const meta = getHistoryMeta(mode);
    const totalStickers = selectedProducts.reduce((s, x) => s + Number(x.quantity || 0), 0);
    const session = {
      id: nowSessionId(meta.prefix),
      createdAt: Date.now(),
      config: { ...cfg },
      items: selectedProducts.map((x) => ({
        product: { ...x.product },
        quantity: Number(x.quantity || 1),
      })),
      totalProducts: selectedProducts.length,
      totalStickers,
    };
    const next = [session, ...meta.list].slice(0, 60);
    meta.setList(next);
    renderHistorySection(mode);
    if (mode === 'event') updateEventPrintButton();
    if (mode === 'custom') updateCustomPrintButton();
    if (mode === 'm81') updateM81PrintButton();
  }

  function getFilteredHistory(mode) {
    const meta = getHistoryMeta(mode);
    const q = normSearchStr(meta.search());
    const df = meta.dateFilter();
    const now = Date.now();
    const startToday = new Date();
    startToday.setHours(0, 0, 0, 0);

    return meta.list.filter((s) => {
      if (df === 'today' && s.createdAt < startToday.getTime()) return false;
      if (df === '7days' && now - s.createdAt > 7 * 86400000) return false;
      if (df === '30days' && now - s.createdAt > 30 * 86400000) return false;
      if (q) {
        const hay = normSearchStr(
          `${s.id} ${s.config?.stickerTitle || ''} ${(s.items || []).map((x) => `${x.product?.maSP || ''} ${x.product?.tenSP || ''} ${x.product?.nhomHang || ''}`).join(' ')}`
        );
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }

  function renderHistorySection(mode) {
    const meta = getHistoryMeta(mode);
    if (!meta.listEl) return;

    const totalSessions = meta.list.length;
    const totalProducts = meta.list.reduce((s, x) => s + Number(x.totalProducts || 0), 0);
    const totalStickers = meta.list.reduce((s, x) => s + Number(x.totalStickers || 0), 0);
    if (meta.statsEl) {
      meta.statsEl.innerHTML = `
        <div class="stk-stat-box"><span>Tổng số phiên in</span><strong>${totalSessions}</strong></div>
        <div class="stk-stat-box"><span>Tổng số loại SP</span><strong>${totalProducts}</strong></div>
        <div class="stk-stat-box"><span>Đã in tổng cộng</span><strong>${totalStickers} tem</strong></div>
      `;
    }

    const filtered = getFilteredHistory(mode);
    if (!filtered.length) {
      meta.listEl.innerHTML = `<div class="empty-state" style="padding:18px">Chưa có phiên in nào phù hợp.</div>`;
      return;
    }

    meta.listEl.innerHTML = filtered
      .map((s) => {
        const shapeLbl = SHAPE_LABELS[s.config?.shape] || 'Hình vuông';
        const sizeLbl = SIZE_LABELS[s.config?.size] || 'Lớn (2×3)';
        const sampleNames = (s.items || [])
          .slice(0, 3)
          .map((x) => `${x.product?.tenSP || ''} (×${x.quantity})`)
          .join(' · ');
        return `
          <div class="stk-hist-item">
            <div class="stk-hist-main">
              <div class="stk-hist-top">
                <span class="stk-code-badge">${escapeHtml(s.id)}</span>
                <span class="stk-hist-time">${escapeHtml(formatTimestampVN(s.createdAt))}</span>
              </div>
              <div class="stk-hist-meta">
                <strong>${s.totalProducts} SP · ${s.totalStickers} tem</strong> · ${escapeHtml(shapeLbl)} · ${escapeHtml(sizeLbl)} · Tiêu đề: ${escapeHtml(s.config?.stickerTitle || 'GIÁ SỐC')}
              </div>
              <div class="stk-hist-sample">${escapeHtml(sampleNames)}${(s.items || []).length > 3 ? ` … (+${s.items.length - 3} SP)` : ''}</div>
            </div>
            <div class="stk-hist-actions">
              <button type="button" class="btn btn-ghost btn-sm" data-hact="detail" data-hmode="${mode}" data-hid="${escapeHtml(s.id)}">Chi tiết</button>
              <button type="button" class="btn btn-ghost btn-sm" data-hact="load" data-hmode="${mode}" data-hid="${escapeHtml(s.id)}">Nạp lại</button>
              <button type="button" class="btn btn-primary btn-sm" data-hact="reprint" data-hmode="${mode}" data-hid="${escapeHtml(s.id)}">🖨️ In lại</button>
              <button type="button" class="btn btn-danger-outline btn-sm" data-hact="del" data-hmode="${mode}" data-hid="${escapeHtml(s.id)}">Xoá</button>
            </div>
          </div>
        `;
      })
      .join('');
  }

  function exportHistoryExcel(mode) {
    if (typeof window.XLSX === 'undefined') {
      showToast('Chưa tải được thư viện xuất Excel.');
      return;
    }
    const list = getFilteredHistory(mode);
    if (!list.length) {
      showToast('Chưa có lịch sử in để xuất Excel.');
      return;
    }
    const rows = [
      ['Mã phiên in', 'Thời gian', 'Hình dạng', 'Kích thước', 'Tiêu đề', 'Mã SP', 'Tên sản phẩm', 'Nhóm hàng', 'Giá gốc', 'Giá in', 'Số lượng tem'],
    ];
    for (const s of list) {
      const shapeLbl = SHAPE_LABELS[s.config?.shape] || 'Hình vuông';
      const sizeLbl = SIZE_LABELS[s.config?.size] || s.config?.size || '';
      const timeStr = formatTimestampVN(s.createdAt);
      for (const it of s.items || []) {
        rows.push([
          s.id,
          timeStr,
          shapeLbl,
          sizeLbl,
          it.product?.title || s.config?.stickerTitle || 'GIÁ SỐC',
          it.product?.noBarcode ? '' : it.product?.maSP || '',
          it.product?.tenSP || '',
          it.product?.nhomHang || '',
          Number(it.product?.giaGoc || 0) || '',
          Number(it.product?.price || 0) || '',
          Number(it.quantity || 0),
        ]);
      }
    }
    const ws = window.XLSX.utils.aoa_to_sheet(rows);
    const wb = window.XLSX.utils.book_new();
    window.XLSX.utils.book_append_sheet(wb, ws, 'LichSuInSticker');
    window.XLSX.writeFile(wb, `lich_su_in_sticker_${mode}.xlsx`);
    showToast(`Đã xuất lịch sử (${list.length} phiên in) ra Excel.`);
  }

  function loadSessionBackToEditor(mode, session) {
    if (!session || !Array.isArray(session.items)) return;
    if (mode === 'custom') {
      stk.customRows = session.items.map((x) => ({
        id: `r_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
        tenSP: x.product?.tenSP || '',
        giaGoc: x.product?.giaGoc && x.product.giaGoc !== x.product.price ? String(x.product.giaGoc) : '',
        giaGiam: x.product?.price ? String(x.product.price) : '',
        soLuong: Number(x.quantity || 1),
        title: x.product?.title || '',
        nhomHang: x.product?.nhomHang || '',
        maSP: x.product?.noBarcode ? '' : x.product?.maSP || '',
      }));
      if (stk.customRows.length === 0) stk.customRows = [createEmptyCustomRow()];
      saveLS('custom_rows_v1', stk.customRows);
      renderCustomRows();
      showToast(`Đã nạp lại ${stk.customRows.length} tem từ phiên ${session.id}.`);
    } else if (mode === 'm81') {
      const existingMap = new Map(stk.m81Products.map((p) => [p.maSP, p]));
      const nextSel = {};
      for (const x of session.items) {
        const ma = x.product?.maSP;
        if (!ma) continue;
        if (!existingMap.has(ma)) {
          existingMap.set(ma, {
            maSP: ma,
            tenSP: x.product?.tenSP || ma,
            giaGoc: Number(x.product?.giaGoc || 0),
            price: Number(x.product?.price || 0),
            nhomHang: x.product?.nhomHang || '',
            soLuong: Number(x.quantity || 1),
          });
        }
        nextSel[ma] = Number(x.quantity || 1);
      }
      stk.m81Products = Array.from(existingMap.values());
      stk.m81SelectedQty = nextSel;
      saveLS('m81_products_v1', stk.m81Products);
      saveLS('m81_selected_v1', stk.m81SelectedQty);
      renderM81Table();
      showToast(`Đã nạp lại phiên ${session.id} vào danh sách Mẫu 81.`);
    } else if (mode === 'event') {
      const nextSel = {};
      let matched = 0;
      for (const x of session.items) {
        const ma = x.product?.maSP;
        const found = stk.eventItems.find((i) => i.maSP === ma);
        if (found) {
          nextSel[found.id] = Number(x.quantity || 1);
          matched++;
        }
      }
      stk.eventSelectedQty = nextSel;
      renderEventTable();
      showToast(`Đã chọn lại ${matched}/${session.items.length} sản phẩm từ phiên ${session.id}.`);
    }
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  function openHistoryDetailModal(mode, sessionId) {
    const meta = getHistoryMeta(mode);
    const session = meta.list.find((s) => s.id === sessionId);
    if (!session) return;
    stk.detailMode = mode;
    stk.detailSession = session;

    $('stk-hd-title').textContent = `Chi tiết phiên in ${session.id}`;
    $('stk-hd-meta').textContent = `${formatTimestampVN(session.createdAt)} · ${SHAPE_LABELS[session.config?.shape] || 'Hình vuông'} · ${SIZE_LABELS[session.config?.size] || ''} · ${session.totalProducts} SP / ${session.totalStickers} tem`;
    $('stk-hd-tbody').innerHTML = (session.items || [])
      .map(
        (x) => `
      <tr>
        <td><span class="stk-code-badge">${escapeHtml(x.product?.noBarcode ? '(Ẩn)' : x.product?.maSP || '')}</span></td>
        <td>${escapeHtml(x.product?.tenSP || '')}</td>
        <td class="stk-td-num">${escapeHtml(formatVndFull(x.product?.giaGoc) || '--')}</td>
        <td class="stk-td-num stk-sale-cell">${escapeHtml(formatVndFull(x.product?.price) || '0₫')}</td>
        <td class="stk-td-center"><strong>${Number(x.quantity || 0)}</strong></td>
      </tr>
    `
      )
      .join('');
    $('sticker-history-detail-modal').classList.remove('hidden');
  }

  function flashInputBorder(el, ok) {
    if (!el) return;
    el.classList.remove('stk-scan-ok', 'stk-scan-miss');
    void el.offsetWidth;
    el.classList.add(ok ? 'stk-scan-ok' : 'stk-scan-miss');
    setTimeout(() => el.classList.remove('stk-scan-ok', 'stk-scan-miss'), 900);
  }

  /* ==================== BIND EVENTS ==================== */
  function bindStickerEventsOnce() {
    if (stk.initialized) return;
    stk.initialized = true;

    // 3 tab chính
    $('sticker-main-tabs')?.addEventListener('click', (e) => {
      const btn = e.target.closest('.stk-main-tab[data-stab]');
      if (!btn) return;
      switchStickerTab(btn.dataset.stab);
    });

    // --- EVENT TAB EVENTS ---
    $('btn-stk-ev-settings')?.addEventListener('click', () => {
      renderEventConfigBox();
      syncEventSettingsModalMode(stk.eventSourceType === 'excel' ? 'excel' : 'sheet');
      $('sticker-event-settings-modal')?.classList.remove('hidden');
    });
    document.querySelectorAll('input[name="stk-ev-source-mode"]').forEach((radio) => {
      radio.addEventListener('change', () => {
        if (radio.checked) syncEventSettingsModalMode(radio.value);
      });
    });
    $('btn-stk-ev-staff-use-sheet')?.addEventListener('click', async () => {
      $('sticker-event-settings-modal')?.classList.add('hidden');
      await clearEventExcelAndUseSheet();
    });
    const evExcelInput = $('stk-ev-excel-input');
    evExcelInput?.addEventListener('change', (e) => {
      const f = e.target.files?.[0];
      if (f) handleEventExcelFile(f);
      e.target.value = '';
    });
    const evDrop = $('stk-ev-excel-dropzone');
    if (evDrop) {
      evDrop.addEventListener('click', () => evExcelInput?.click());
      evDrop.addEventListener('dragover', (e) => {
        e.preventDefault();
        evDrop.classList.add('dragover');
      });
      evDrop.addEventListener('dragleave', () => evDrop.classList.remove('dragover'));
      evDrop.addEventListener('drop', (e) => {
        e.preventDefault();
        evDrop.classList.remove('dragover');
        const f = e.dataTransfer?.files?.[0];
        if (f) handleEventExcelFile(f);
      });
    }
    $('btn-stk-ev-clear-excel')?.addEventListener('click', async () => {
      await clearEventExcelAndUseSheet();
      showToast('Đã xoá file Excel tạm và chuyển về Google Sheet.');
    });
    $('btn-stk-ev-use-sheet')?.addEventListener('click', async () => {
      $('sticker-event-settings-modal')?.classList.add('hidden');
      await clearEventExcelAndUseSheet();
    });
    $('btn-stk-save-sheet')?.addEventListener('click', async () => {
      await saveEventSheetUrl();
      $('sticker-event-settings-modal')?.classList.add('hidden');
    });
    $('btn-stk-ev-reload')?.addEventListener('click', () => loadEventConfigAndData(true));
    $('btn-stk-ev-export')?.addEventListener('click', exportEventFilteredExcel);
    $('btn-stk-ev-clear-sel')?.addEventListener('click', () => {
      stk.eventSelectedQty = {};
      renderEventTable();
    });
    $('btn-stk-ev-scroll-hist')?.addEventListener('click', () => {
      $('stk-ev-history-section')?.scrollIntoView({ behavior: 'smooth' });
    });

    $('stk-event-sheet-tabs')?.addEventListener('click', (e) => {
      const btn = e.target.closest('.stk-sheet-pill[data-gid]');
      if (!btn) return;
      stk.eventActiveGid = btn.dataset.gid;
      stk.eventLoaiKM = 'ALL';
      stk.eventNhomHang = 'ALL';
      renderEventPanel();
    });

    $('stk-ev-search')?.addEventListener('input', (e) => {
      stk.eventSearch = e.target.value;
      if (!stk.eventScanMode) renderEventTable();
    });
    $('stk-ev-search')?.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' && stk.eventScanMode) {
        e.preventDefault();
        handleEventScanEnter(e.target.value);
      }
    });
    $('stk-ev-scan-mode')?.addEventListener('change', (e) => {
      stk.eventScanMode = Boolean(e.target.checked);
      const inp = $('stk-ev-search');
      if (inp) {
        inp.placeholder = stk.eventScanMode ? 'Bắn mã vạch vào đây rồi bấm Enter…' : 'Tìm mã SP, tên SP, ghi chú…';
        inp.focus();
      }
    });
    $('stk-ev-filter-km')?.addEventListener('change', (e) => {
      stk.eventLoaiKM = e.target.value;
      stk.eventNhomHang = 'ALL';
      renderEventFilterDropdowns();
      renderEventTable();
    });
    $('stk-ev-filter-nhom')?.addEventListener('change', (e) => {
      stk.eventNhomHang = e.target.value;
      renderEventTable();
    });
    $('stk-ev-only-priced')?.addEventListener('change', (e) => {
      stk.eventOnlyPriced = Boolean(e.target.checked);
      renderEventTable();
    });
    $('stk-ev-sort-discount')?.addEventListener('change', (e) => {
      stk.eventSortDiscount = Boolean(e.target.checked);
      renderEventTable();
    });

    $('stk-ev-select-all')?.addEventListener('change', (e) => {
      const checked = Boolean(e.target.checked);
      const filtered = getFilteredEventItems();
      for (const it of filtered) {
        const p = getEffectiveEventPrices(it);
        if (checked) {
          if (p.giaEvent > 0 || it.isFree) {
            stk.eventSelectedQty[it.id] = Math.max(1, Number(stk.eventSelectedQty[it.id] || 0));
          }
        } else {
          delete stk.eventSelectedQty[it.id];
        }
      }
      renderEventTable();
    });

    $('stk-ev-tbody')?.addEventListener('change', (e) => {
      const chk = e.target.closest('.stk-ev-chk');
      if (chk) {
        const id = chk.dataset.evId;
        const item = stk.eventItems.find((i) => i.id === id);
        if (!item) return;
        if (chk.checked) {
          const p = getEffectiveEventPrices(item);
          if (p.giaEvent <= 0 && !item.isFree) {
            chk.checked = false;
            openManualPriceModal(id);
            return;
          }
          stk.eventSelectedQty[id] = Math.max(1, Number(stk.eventSelectedQty[id] || 0));
        } else {
          delete stk.eventSelectedQty[id];
        }
        renderEventTable();
        return;
      }

      const qtyInp = e.target.closest('.stk-ev-qty');
      if (qtyInp) {
        const id = qtyInp.dataset.evId;
        const val = Math.max(0, Math.floor(Number(qtyInp.value) || 0));
        const item = stk.eventItems.find((i) => i.id === id);
        if (!item) return;
        if (val > 0) {
          const p = getEffectiveEventPrices(item);
          if (p.giaEvent <= 0 && !item.isFree) {
            qtyInp.value = '0';
            openManualPriceModal(id);
            return;
          }
          stk.eventSelectedQty[id] = val;
        } else {
          delete stk.eventSelectedQty[id];
        }
        renderEventTable();
      }
    });

    $('stk-ev-tbody')?.addEventListener('click', (e) => {
      const editBtn = e.target.closest('[data-ev-edit]');
      if (!editBtn) return;
      openManualPriceModal(editBtn.dataset.evEdit);
    });

    $('btn-stk-ev-print')?.addEventListener('click', () => {
      const selected = [];
      for (const it of stk.eventItems) {
        const q = Number(stk.eventSelectedQty[it.id] || 0);
        if (q <= 0) continue;
        const { giaGoc, giaEvent } = getEffectiveEventPrices(it);
        if (giaEvent <= 0 && !it.isFree) continue;
        selected.push({
          product: {
            maSP: it.maSP,
            tenSP: cleanStickerName(it.tenSP),
            giaGoc: giaGoc || giaEvent,
            price: giaEvent,
            nhomHang: it.nhomHang || it.tabName || '',
            title: '',
            noBarcode: false,
          },
          quantity: q,
        });
      }
      const activeTab = stk.eventTabs.find((t) => t.gid === stk.eventActiveGid);
      const suggestedTitle = stk.sheetTitle || (activeTab ? activeTab.name.toUpperCase() : 'GIÁ SỐC EVENT');
      openPrintCustomizer('event', selected, suggestedTitle);
    });

    // Manual price modal
    $('stk-mp-orig')?.addEventListener('input', (e) => {
      e.target.value = formatInputVnd(e.target.value);
    });
    $('stk-mp-event')?.addEventListener('input', (e) => {
      e.target.value = formatInputVnd(e.target.value);
    });
    $('stk-mp-form')?.addEventListener('submit', (e) => {
      e.preventDefault();
      const id = stk.manualPriceItemId;
      if (!id) return;
      const evPrice = parseDigitsPrice($('stk-mp-event').value);
      const origPrice = parseDigitsPrice($('stk-mp-orig').value);
      const qty = Math.max(1, Math.floor(Number($('stk-mp-qty').value) || 1));
      if (evPrice <= 0) {
        showToast('Vui lòng nhập Giá Event hợp lệ (> 0).');
        return;
      }
      stk.eventManualPrices[id] = { giaGoc: origPrice, giaEvent: evPrice };
      stk.eventSelectedQty[id] = qty;
      saveLS('event_manual_v1', stk.eventManualPrices);
      $('sticker-manual-price-modal').classList.add('hidden');
      renderEventTable();
      showToast('Đã cập nhật giá tạm & chọn in.');
    });

    // --- CUSTOM TAB EVENTS ---
    $('btn-stk-custom-guide')?.addEventListener('click', () => {
      stk.customShowGuide = !stk.customShowGuide;
      $('stk-custom-guide')?.classList.toggle('hidden', !stk.customShowGuide);
    });
    $('btn-stk-custom-scroll-hist')?.addEventListener('click', () => {
      $('stk-custom-history-section')?.scrollIntoView({ behavior: 'smooth' });
    });
    $('btn-stk-custom-add')?.addEventListener('click', () => {
      stk.customRows.push(createEmptyCustomRow());
      saveLS('custom_rows_v1', stk.customRows);
      renderCustomRows();
    });
    $('btn-stk-custom-clear')?.addEventListener('click', () => {
      if (!confirm('Xoá hết tất cả các tem đang nhập ở mục Sticker Tự chọn?')) return;
      stk.customRows = [createEmptyCustomRow()];
      saveLS('custom_rows_v1', stk.customRows);
      renderCustomRows();
    });
    $('btn-stk-custom-print')?.addEventListener('click', () => {
      openPrintCustomizer('custom', getValidCustomPrintItems());
    });

    $('stk-custom-rows')?.addEventListener('input', (e) => {
      const inp = e.target.closest('[data-cfield]');
      if (!inp) return;
      const id = inp.dataset.cid;
      const field = inp.dataset.cfield;
      const row = stk.customRows.find((r) => r.id === id);
      if (!row) return;
      if (field === 'giaGoc' || field === 'giaGiam') {
        const digits = parseDigitsPrice(inp.value);
        row[field] = digits ? String(digits) : '';
        inp.value = formatInputVnd(digits);
      } else if (field === 'soLuong') {
        row.soLuong = Math.max(0, Math.floor(Number(inp.value) || 0));
      } else {
        row[field] = inp.value;
      }
      saveLS('custom_rows_v1', stk.customRows);
      updateCustomPrintButton();
    });

    $('stk-custom-rows')?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-cact]');
      if (!btn) return;
      const id = btn.dataset.cid;
      const idx = stk.customRows.findIndex((r) => r.id === id);
      if (idx === -1) return;
      if (btn.dataset.cact === 'dup') {
        const copy = { ...stk.customRows[idx], id: `r_${Date.now()}_${Math.random().toString(36).slice(2, 6)}` };
        stk.customRows.splice(idx + 1, 0, copy);
      } else if (btn.dataset.cact === 'del') {
        if (stk.customRows.length <= 1) {
          stk.customRows = [createEmptyCustomRow()];
        } else {
          stk.customRows.splice(idx, 1);
        }
      }
      saveLS('custom_rows_v1', stk.customRows);
      renderCustomRows();
    });

    // --- MẪU 81 TAB EVENTS ---
    $('btn-stk-m81-guide')?.addEventListener('click', () => {
      stk.m81ShowGuide = !stk.m81ShowGuide;
      $('stk-m81-guide')?.classList.toggle('hidden', !stk.m81ShowGuide);
    });
    $('btn-stk-m81-scroll-hist')?.addEventListener('click', () => {
      $('stk-m81-history-section')?.scrollIntoView({ behavior: 'smooth' });
    });
    $('btn-stk-m81-clear')?.addEventListener('click', () => {
      if (!stk.m81Products.length) return;
      if (!confirm('Xoá toàn bộ dữ liệu sản phẩm Mẫu 81 đang nạp?')) return;
      stk.m81Products = [];
      stk.m81SelectedQty = {};
      stk.m81FileInfo = null;
      saveLS('m81_products_v1', []);
      saveLS('m81_selected_v1', {});
      saveLS('m81_fileinfo_v1', null);
      renderM81Table();
    });

    const m81Input = $('stk-m81-file-input');
    const m81Drop = $('stk-m81-dropzone');
    m81Input?.addEventListener('change', (e) => {
      handleM81Files(e.target.files);
      e.target.value = '';
    });
    if (m81Drop) {
      m81Drop.addEventListener('dragover', (e) => {
        e.preventDefault();
        m81Drop.classList.add('dragover');
      });
      m81Drop.addEventListener('dragleave', () => m81Drop.classList.remove('dragover'));
      m81Drop.addEventListener('drop', (e) => {
        e.preventDefault();
        m81Drop.classList.remove('dragover');
        if (e.dataTransfer?.files?.length) handleM81Files(e.dataTransfer.files);
      });
    }

    $('stk-m81-search')?.addEventListener('input', (e) => {
      stk.m81Search = e.target.value;
      if (!stk.m81ScanMode) renderM81Table();
    });
    $('stk-m81-search')?.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' && stk.m81ScanMode) {
        e.preventDefault();
        handleM81ScanEnter(e.target.value);
      }
    });
    $('stk-m81-scan-mode')?.addEventListener('change', (e) => {
      stk.m81ScanMode = Boolean(e.target.checked);
      const inp = $('stk-m81-search');
      if (inp) {
        inp.placeholder = stk.m81ScanMode ? 'Bắn mã vạch vào đây…' : 'Tìm tên hoặc mã SP…';
        inp.focus();
      }
    });

    $('stk-m81-select-all')?.addEventListener('change', (e) => {
      const checked = Boolean(e.target.checked);
      for (const p of getFilteredM81Products()) {
        if (checked) {
          stk.m81SelectedQty[p.maSP] = Math.max(1, Number(stk.m81SelectedQty[p.maSP] || p.soLuong || 1));
        } else {
          delete stk.m81SelectedQty[p.maSP];
        }
      }
      saveLS('m81_selected_v1', stk.m81SelectedQty);
      renderM81Table();
    });

    $('stk-m81-tbody')?.addEventListener('change', (e) => {
      const chk = e.target.closest('.stk-m81-chk');
      if (chk) {
        const ma = chk.dataset.m81Code;
        if (chk.checked) {
          const p = stk.m81Products.find((x) => x.maSP === ma);
          stk.m81SelectedQty[ma] = Math.max(1, Number(stk.m81SelectedQty[ma] || p?.soLuong || 1));
        } else {
          delete stk.m81SelectedQty[ma];
        }
        saveLS('m81_selected_v1', stk.m81SelectedQty);
        renderM81Table();
        return;
      }
      const qtyInp = e.target.closest('.stk-m81-qty');
      if (qtyInp) {
        const ma = qtyInp.dataset.m81Code;
        const val = Math.max(0, Math.floor(Number(qtyInp.value) || 0));
        if (val > 0) stk.m81SelectedQty[ma] = val;
        else delete stk.m81SelectedQty[ma];
        saveLS('m81_selected_v1', stk.m81SelectedQty);
        renderM81Table();
      }
    });

    $('btn-stk-m81-print')?.addEventListener('click', () => {
      const selected = [];
      for (const p of stk.m81Products) {
        const q = Number(stk.m81SelectedQty[p.maSP] || 0);
        if (q <= 0) continue;
        selected.push({
          product: {
            maSP: p.maSP,
            tenSP: p.tenSP,
            giaGoc: p.giaGoc,
            price: p.price,
            nhomHang: '',
            title: '',
            noBarcode: false,
          },
          quantity: q,
        });
      }
      openPrintCustomizer('m81', selected);
    });

    // --- PRINT MODAL CONTROLS ---
    let printItemNameTimer = null;
    $('stk-print-items-list')?.addEventListener('input', (e) => {
      const inp = e.target.closest('.stk-print-item-name[data-pidx]');
      if (!inp) return;
      e.stopPropagation();
      const idx = Number(inp.dataset.pidx);
      if (!Number.isInteger(idx) || !stk.printModalProducts[idx]) return;
      stk.printModalProducts[idx].product.tenSP = inp.value;
      if (printItemNameTimer) clearTimeout(printItemNameTimer);
      printItemNameTimer = setTimeout(() => {
        renderPrintPreviewPages();
      }, 60);
    });

    const onCfgChange = (e) => {
      if (e?.target?.closest?.('#stk-print-items-list')) return;
      if (e?.target?.closest?.('#stk-mwg-extra-fields')) return;
      const prevSize = stk.printModalConfig.size || 'large';
      const nextSize =
        document.querySelector('input[name="stk-cfg-size"]:checked')?.value || 'large';

      const editedTitle = ($('stk-cfg-title')?.value || '').trim();
      stk.printModalConfig.stickerTitle = editedTitle || 'GIÁ SỐC';
      if (e?.target?.id === 'stk-cfg-title') {
        // Khi người dùng sửa trực tiếp ô Tiêu đề chữ đỏ trong cửa sổ in -> áp dụng ngay cho toàn bộ tem đang xem trước
        for (const entry of stk.printModalProducts) {
          if (entry && entry.product) entry.product.title = '';
        }
      }
      stk.printModalConfig.showGroupName = Boolean($('stk-cfg-showGroup')?.checked);
      stk.printModalConfig.groupNameOverride = ($('stk-cfg-groupText')?.value || '').trim();
      const groupTextEl = $('stk-cfg-groupText');
      if (groupTextEl) groupTextEl.disabled = !stk.printModalConfig.showGroupName;

      stk.printModalConfig.fontFamily = $('stk-cfg-font')?.value || FONT_OPTIONS[0].value;
      stk.printModalConfig.printMode =
        document.querySelector('input[name="stk-cfg-printMode"]:checked')?.value || 'price';
      stk.printModalConfig.size = nextSize;
      if ($('stk-cfg-applyDate')) stk.printModalConfig.applyDate = ($('stk-cfg-applyDate').value || '').trim();
      if ($('stk-cfg-subNote')) stk.printModalConfig.subNote = ($('stk-cfg-subNote').value || '').trim();
      stk.printModalConfig.priceFormat =
        document.querySelector('input[name="stk-cfg-priceFormat"]:checked')?.value || 'k';
      stk.printModalConfig.showTitle = Boolean($('stk-cfg-showTitle')?.checked ?? true);
      stk.printModalConfig.showOriginalPrice = Boolean($('stk-cfg-showOriginal')?.checked);
      stk.printModalConfig.showProductName = Boolean($('stk-cfg-showProductName')?.checked ?? true);
      stk.printModalConfig.showBarcode = Boolean($('stk-cfg-showBarcode')?.checked ?? true);
      if (stk.printModalConfig.mwgFieldVis) {
        if (e?.target?.id === 'stk-cfg-showOriginal') {
          stk.printModalConfig.mwgFieldVis.orig = stk.printModalConfig.showOriginalPrice;
        }
        if (e?.target?.id === 'stk-cfg-showProductName') {
          stk.printModalConfig.mwgFieldVis.name = stk.printModalConfig.showProductName;
        }
      }
      stk.printModalConfig.filterDiscount = Boolean($('stk-cfg-filterDiscount')?.checked);
      stk.printModalConfig.discountThreshold = Math.max(
        0,
        Math.min(99, Number($('stk-cfg-discountThreshold')?.value || 10))
      );

      if (!stk.printModalConfig.customFontPt || typeof stk.printModalConfig.customFontPt !== 'object') {
        stk.printModalConfig.customFontPt = {};
      }

      if (nextSize !== prevSize) {
        // Khi đổi kích thước tem -> nạp lại cỡ chữ pt tương ứng với kích thước mới
        const fpt = getEffectiveFontPt(stk.printModalConfig, nextSize);
        if ($('stk-cfg-fs-group')) $('stk-cfg-fs-group').value = String(fpt.group);
        if ($('stk-cfg-fs-title')) $('stk-cfg-fs-title').value = String(fpt.title);
        if ($('stk-cfg-fs-orig')) $('stk-cfg-fs-orig').value = String(fpt.orig);
        if ($('stk-cfg-fs-price')) $('stk-cfg-fs-price').value = String(fpt.price);
        if ($('stk-cfg-fs-name')) $('stk-cfg-fs-name').value = String(fpt.name);
      } else {
        const targetId = e?.target?.id || '';
        if (targetId.startsWith('stk-cfg-fs-')) {
          const base = BASE_FONT_PT[nextSize] || BASE_FONT_PT.large;
          stk.printModalConfig.customFontPt[nextSize] = {
            group: clampFontPt($('stk-cfg-fs-group')?.value, base.group, 4, 200),
            title: clampFontPt($('stk-cfg-fs-title')?.value, base.title, 4, 200),
            orig: clampFontPt($('stk-cfg-fs-orig')?.value, base.orig, 4, 200),
            price: clampFontPt($('stk-cfg-fs-price')?.value, base.price, 8, 320),
            name: clampFontPt($('stk-cfg-fs-name')?.value, base.name, 4, 120),
          };
        }
      }

      persistActivePrintConfig();
      renderPrintPreviewPages();
    };

    $('stk-print-config-form')?.addEventListener('input', onCfgChange);
    $('stk-print-config-form')?.addEventListener('change', onCfgChange);

    // Bật/tắt & sửa trực tiếp từng dòng nội dung trên mẫu MWG/ĐMX
    $('stk-mwg-extra-fields')?.addEventListener('change', (e) => {
      const chk = e.target.closest('.stk-mwg-vis-chk');
      if (!chk) return;
      const key = chk.dataset.mwgKey;
      if (!key) return;
      if (!stk.printModalConfig.mwgFieldVis || typeof stk.printModalConfig.mwgFieldVis !== 'object') {
        stk.printModalConfig.mwgFieldVis = {};
      }
      const checked = Boolean(chk.checked);
      stk.printModalConfig.mwgFieldVis[key] = checked;
      if (key === 'orig') {
        stk.printModalConfig.showOriginalPrice = checked;
        if ($('stk-cfg-showOriginal')) $('stk-cfg-showOriginal').checked = checked;
      }
      if (key === 'name') {
        stk.printModalConfig.showProductName = checked;
        if ($('stk-cfg-showProductName')) $('stk-cfg-showProductName').checked = checked;
      }
      const inp = $('stk-mwg-extra-fields')?.querySelector(`.stk-mwg-txt-inp[data-mwg-key="${key}"]`);
      if (inp) inp.disabled = !checked;
      persistActivePrintConfig();
      renderPrintPreviewPages();
    });
    $('stk-mwg-extra-fields')?.addEventListener('input', (e) => {
      const inp = e.target.closest('.stk-mwg-txt-inp');
      if (!inp) return;
      const key = inp.dataset.mwgKey;
      if (!key) return;
      if (!stk.printModalConfig.mwgFieldText || typeof stk.printModalConfig.mwgFieldText !== 'object') {
        stk.printModalConfig.mwgFieldText = {};
      }
      stk.printModalConfig.mwgFieldText[key] = inp.value;
      if (key === 'date') stk.printModalConfig.applyDate = inp.value;
      if (key === 'main' && stk.printModalConfig.shape === 'oct_pmh') {
        stk.printModalConfig.subNote = inp.value;
      }
      persistActivePrintConfig();
      renderPrintPreviewPages();
    });

    // Chọn mẫu tem trực quan (Cơ bản + Bát giác ĐMX + Giá chéo + Trả chậm + BH/Bảo hành + Đặc quyền/Thu cũ)
    $('stk-tpl-picker')?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-shape-pick]');
      if (!btn) return;
      const nextShape = btn.dataset.shapePick;
      if (!nextShape) return;
      const prevShape = stk.printModalConfig.shape;
      stk.printModalConfig.shape = nextShape;
      // Tự gợi ý kích thước tối ưu khi chuyển sang nhóm mẫu khác (người dùng vẫn có thể đổi lại tự do!)
      const sugSize = window.DMXMwgFrames?.getSuggestedSize(nextShape);
      const prevSug = window.DMXMwgFrames?.getSuggestedSize(prevShape);
      if (sugSize && sugSize !== prevSug && nextShape !== prevShape) {
        stk.printModalConfig.size = sugSize;
      }
      syncPrintModalControls();
      persistActivePrintConfig();
      renderPrintPreviewPages();
    });

    $('btn-stk-reset-fonts')?.addEventListener('click', () => {
      const sz = stk.printModalConfig.size || 'large';
      if (stk.printModalConfig.customFontPt && typeof stk.printModalConfig.customFontPt === 'object') {
        delete stk.printModalConfig.customFontPt[sz];
      }
      syncPrintModalControls();
      persistActivePrintConfig();
      renderPrintPreviewPages();
    });

    $('btn-stk-do-print')?.addEventListener('click', () => {
      persistActivePrintConfig();
      executeStickerPrint(stk.printModalProducts, stk.printModalConfig, stk.printModalMode);
    });

    window.addEventListener('resize', () => {
      if (!$('sticker-print-modal')?.classList.contains('hidden')) {
        scalePreviewPagesToFit($('stk-preview-pages'));
      }
    });

    // --- HISTORY FILTERS & ACTIONS (all 3 modes) ---
    for (const [mode, prefix] of [
      ['event', 'ev'],
      ['custom', 'custom'],
      ['m81', 'm81'],
    ]) {
      $(`stk-${prefix}-hist-search`)?.addEventListener('input', (e) => {
        if (mode === 'event') stk.eventHistorySearch = e.target.value;
        else if (mode === 'm81') stk.m81HistorySearch = e.target.value;
        else stk.customHistorySearch = e.target.value;
        renderHistorySection(mode);
      });
      $(`stk-${prefix}-hist-date`)?.addEventListener('change', (e) => {
        if (mode === 'event') stk.eventHistoryDate = e.target.value;
        else if (mode === 'm81') stk.m81HistoryDate = e.target.value;
        else stk.customHistoryDate = e.target.value;
        renderHistorySection(mode);
      });
      $(`btn-stk-${prefix}-hist-export`)?.addEventListener('click', () => exportHistoryExcel(mode));
      $(`btn-stk-${prefix}-hist-clear`)?.addEventListener('click', () => {
        const meta = getHistoryMeta(mode);
        if (!meta.list.length) return;
        if (!confirm('Xoá toàn bộ lịch sử phiên in của mục này?')) return;
        meta.setList([]);
        renderHistorySection(mode);
        if (mode === 'event') updateEventPrintButton();
        if (mode === 'custom') updateCustomPrintButton();
        if (mode === 'm81') updateM81PrintButton();
      });
    }

    $('view-sticker')?.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-hact]');
      if (!btn) return;
      const act = btn.dataset.hact;
      const mode = btn.dataset.hmode;
      const id = btn.dataset.hid;
      const meta = getHistoryMeta(mode);
      const session = meta.list.find((s) => s.id === id);
      if (!session) return;

      if (act === 'detail') {
        openHistoryDetailModal(mode, id);
      } else if (act === 'load') {
        loadSessionBackToEditor(mode, session);
      } else if (act === 'reprint') {
        executeStickerPrint(session.items, session.config || defaultConfig(mode), null);
      } else if (act === 'del') {
        if (!confirm(`Xoá phiên in ${session.id}?`)) return;
        meta.setList(meta.list.filter((s) => s.id !== id));
        renderHistorySection(mode);
        if (mode === 'event') updateEventPrintButton();
        if (mode === 'custom') updateCustomPrintButton();
        if (mode === 'm81') updateM81PrintButton();
      }
    });

    $('btn-stk-hd-load')?.addEventListener('click', () => {
      if (!stk.detailSession || !stk.detailMode) return;
      $('sticker-history-detail-modal').classList.add('hidden');
      loadSessionBackToEditor(stk.detailMode, stk.detailSession);
    });
    $('btn-stk-hd-reprint')?.addEventListener('click', () => {
      if (!stk.detailSession) return;
      executeStickerPrint(stk.detailSession.items, stk.detailSession.config || defaultConfig(stk.detailMode), null);
    });
  }

  async function openStickerView() {
    if (!state.user || state.user.role === 'guest' || state.user.role === 'pg_manager') return;
    bindStickerEventsOnce();
    hydrateLocalStateIfNeeded();
    switchStickerTab(stk.activeTab);
    await loadEventConfigAndData(false);
  }

  window.DMX275Sticker = {
    openStickerView,
    switchStickerTab,
  };
})();
