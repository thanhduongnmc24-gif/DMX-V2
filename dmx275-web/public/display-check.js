/* ============================================================================
 * DMX275 — Kiểm tra hàng trưng bày (Upload tồn kho, Quét QR Camera, Lịch sử, Xuất Excel & Ảnh)
 * Phân quyền:
 *  - Admin / Quản trị viên: Upload file tồn kho Excel/CSV, đổi đợt, reset lượt quét, xóa đợt
 *  - Nhân viên trở lên (user / manager / admin): Quét mã QR, đối chiếu, xem lịch sử, lọc, xuất Excel & Ảnh
 *  - Khách (PG): Chặn hoàn toàn (cả menu lẫn API backend)
 * ============================================================================ */
(function () {
  const core = window.DMX275Core;
  if (!core) return;
  const { state, $, escapeHtml, showToast, apiFetch, normSearchStr } = core;

  const dcState = {
    batches: [],
    activeBatch: null,
    items: [],
    categories: [],
    history: [],
    counts: { total: 0, displayed: 0, missing: 0, total_qty: 0, displayed_qty: 0, missing_qty: 0, extra_scans: 0 },
    canManage: false,
    activeTab: 'missing', // 'missing' | 'displayed' | 'all' | 'history'
    activeCategory: '', // '' = all categories
    search: '',
    loading: false,
    uploading: false,
    uploadPanelOpen: false,
    parsedUpload: null, // { items, filename, headerInfo }
    // Scanner state
    stream: null,
    scanLoopId: null,
    scanningActive: false,
    torchOn: false,
    barcodeDetector: null,
    lastScanCode: '',
    lastScanAt: 0,
    scanBusy: false,
    sessionScannedCount: 0,
    // Export dropdown/modal state
    exportMenuOpen: false,
    imgExportKind: 'missing',
    imgRowsPerPage: 50,
    imgCurrentPage: 1,
    imgCurrentBlob: null,
    imgCurrentFilename: '',
  };

  function fmtTimeVN(ms) {
    if (!ms) return '';
    try {
      const d = new Date(Number(ms));
      const pad = (n) => String(n).padStart(2, '0');
      return `${pad(d.getDate())}/${pad(d.getMonth() + 1)} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
    } catch {
      return '';
    }
  }

  function fmtFullDateVN(ms) {
    if (!ms) return '';
    try {
      const d = new Date(Number(ms));
      const pad = (n) => String(n).padStart(2, '0');
      return `${pad(d.getDate())}/${pad(d.getMonth() + 1)}/${d.getFullYear()} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
    } catch {
      return '';
    }
  }

  function normalizeHeaderVi(raw) {
    return String(raw || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/đ/g, 'd')
      .replace(/Đ/g, 'd')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, ' ')
      .trim();
  }

  function classifyDisplayCategory(code, name, groupRaw = '', deptRaw = '') {
    const n = normalizeHeaderVi(name);
    const g = normalizeHeaderVi(groupRaw);
    const d = normalizeHeaderVi(deptRaw);
    const c = String(code || '').replace(/^0+/, '');

    if (/\b(may lanh|dieu hoa nhiet do|may dieu hoa)\b/.test(n)) return 'Máy lạnh';
    if (/\b(binh nuoc nong|may tam nong|may nuoc nong)\b/.test(n) && !/\b(nuoc nong lanh|loc nuoc|binh thuy)\b/.test(n)) return 'Máy nước nóng';
    if (g.includes('loi loc') || /\b(loi loc|loi ro|loi kangaroo|loi sunhouse|loi karofi|loi so \d|bo tien xu ly nuoc|bo loi|coc loc dau nguon)\b/.test(n) || /^1394?169|^1394169/.test(c)) return 'Lõi lọc nước';
    if (g.includes('loc nuoc') || g.includes('may nuoc nong lanh') || /\b(loc nuoc|may nuoc nong lanh|cay nuoc nong lanh)\b/.test(n) || /^111(4171|4172|4150|4899|4280)/.test(c)) return 'Máy lọc nước';

    if (
      g.includes('smartphone') ||
      d.includes('dien thoai') ||
      /^131491/.test(c) ||
      (/\b(dien thoai|iphone|motorola|redmi note|redmi a\d|xiaomi \d|oppo [arf]\d|vivo [yv]\d|realme |honor \d|galaxy [aszm]\d|samsung galaxy [aszm])\b/.test(n) &&
        !/\b(watch|fit|band|tai nghe|buds|bao da|ban phim|pad|tab )\b/.test(n))
    ) return 'Điện thoại';
    if (
      g.includes('may tinh bang') ||
      /^2440?931/.test(c) ||
      (/\b(ipad|may tinh bang|galaxy tab|redmi pad|xiaomi pad|moto pad|tablet)\b/.test(n) && !/\b(ban phim|bao da|magic keyboard)\b/.test(n))
    ) return 'Máy tính bảng';
    if (g.includes('laptop') || /^2200?42|^2242/.test(c) || /\b(macbook|laptop)\b/.test(n)) return 'Laptop';
    if (
      g.includes('smartwatch') ||
      g.includes('smartband') ||
      /^23(2391|4125)/.test(c) ||
      (/\b(smartwatch|smartband|smart band|vong tay thong minh|dong ho thong minh|apple watch|galaxy watch|fit3|watch )\b/.test(n) && !/\bday deo\b/.test(n))
    ) return 'Đồng hồ / Wearable';
    if (g.includes('tai nghe') || /^164540/.test(c) || /\btai nghe\b/.test(n)) return 'Tai nghe';
    if (g.includes('camera ip') || /^16(6479|4219)/.test(c) || /\bcamera\b/.test(n)) return 'Camera';

    if (g.includes('tivi') || /^3041094/.test(c) || (/\b(tivi|tv led|google tv|smart tv|qled|oled|tv \d)\b/.test(n) && !/\bkhung vien\b/.test(n))) return 'Tivi';
    if (g.includes('tu lanh') || /^175(51097|1097)/.test(c) || /\btu lanh\b/.test(n)) return 'Tủ lạnh';
    if (g.includes('tu dong') || g.includes('tu mat') || /^175(5893|5894|0893|0894|6421)/.test(c) || /\b(tu dong|tu mat)\b/.test(n)) return 'Tủ đông / Tủ mát';
    if (g.includes('may rua chen') || /^175(63859|3859)/.test(c) || /\b(may rua chen|may rua bat)\b/.test(n)) return 'Máy rửa chén';
    if (g.includes('may giat') || /^175(61099|1099)/.test(c) || /\bmay giat\b/.test(n)) return 'Máy giặt';
    if (g.includes('may say long ngang') || /^175(63659|3659)/.test(c) || /\bmay say (long ngang|bom nhiet|ngung tu|thong hoi|quan ao)\b/.test(n) || (/\bmay say\b/.test(n) && !/\b(say toc|say chen|say thuc pham)\b/.test(n))) return 'Máy sấy';

    if (g.includes('loa ') || g.includes('dan may') || /^304(0?880|0?875)|^16(1031|4779)|^764?1351/.test(c) || /\b(loa |loa$|micro|amply|soundbar|partybox)\b/.test(n)) return 'Loa / Âm thanh';

    if (g.includes('noi com') || /^484(4156|4157|4158)/.test(c) || /\bnoi com\b/.test(n)) return 'Nồi cơm điện';
    if (g.includes('noi chien') || /^4844099/.test(c) || /\bnoi chien\b/.test(n)) return 'Nồi chiên';
    if ((g.includes('ap suat') && !n.includes('noi com')) || /^4844151/.test(c) || /\b(noi ap suat|noi lau|noi ham|bep nuong|chao dien|noi nau cham|noi chung yen|bep lau|vi nuong)\b/.test(n)) return 'Nồi lẩu / Áp suất / Nướng';
    if (g.includes('lo vi song') || /^4840?958/.test(c) || /\blo vi song\b/.test(n)) return 'Lò vi sóng';
    if (g.includes('lo nuong') || /^4840?957/.test(c) || /\blo nuong\b/.test(n)) return 'Lò nướng';
    if (g.includes('binh dun sieu toc') || /^4844142/.test(c) || /\b(binh sieu toc|binh dun sieu toc|am sieu toc|am dun|binh dun nuoc|am sac thuoc)\b/.test(n)) return 'Bình đun siêu tốc';
    if (g.includes('binh thuy dien') || /^4844149/.test(c) || /\bbinh thuy\b/.test(n)) return 'Bình thủy điện';
    if (g.includes('bep gas') || /^484(4145|4146)|^121(44144|4144)/.test(c) || /\bbep gas\b/.test(n)) return 'Bếp gas';
    if (g.includes('bep dien') || /^4844147|^121(43779|3779|47679|7679)/.test(c) || /\b(bep tu|bep hong ngoai|bep dien)\b/.test(n)) return 'Bếp từ / Bếp điện';
    if (g.includes('hut mui') || /^121(40?955|0?955)/.test(c) || /\b(hut mui|hut khoi)\b/.test(n)) return 'Máy hút mùi';
    if (g.includes('xay sinh to') || g.includes('xay ep') || g.includes('may ep') || /^484(4153|4154|6000)/.test(c) || /\b(may xay|may ep|may lam sua hat|may vat cam|may danh trung|may pha ca phe|may nghien|may lam da|may lam kem|may lam mi)\b/.test(n)) return 'Máy xay / Máy ép';
    if ((g.includes('noi') && !n.includes('noi com') && !n.includes('noi chien')) || /^103(43265|3265)/.test(c) || /\b(bo noi|noi inox|noi nhom|noi luoc|quanh |chao |bo dao|dao |dung cu|hop thuc pham|binh giu nhiet|ca giu nhiet|noi dat|noi thuy tinh)\b/.test(n)) return 'Nồi / Chảo / Nhà bếp';

    if (g.includes('hut bui') || /^484(4155|4439|0?956)/.test(c) || /\b(robot hut bui|may hut bui|hut bui)\b/.test(n)) return 'Hút bụi / Robot';
    if (g.includes('quat dieu hoa') || /^4843799/.test(c) || /\b(may lam mat|quat dieu hoa)\b/.test(n)) return 'Quạt điều hòa';
    if (g.includes('quat suoi') || /^4844743/.test(c) || /\b(quat suoi|suoi dien|den suoi|may suoi|suoi gom|suoi dau)\b/.test(n)) return 'Quạt sưởi';
    if (g.includes('quat') || /^484(4159|4160|4161|4660)|^121(44459|4459)/.test(c) || /\bquat\b/.test(n)) return 'Quạt';
    if (g.includes('tao hut am') || /\b(may hut am|may tao do am|may tao am|tao do am|hut am|phun suong)\b/.test(n)) return 'Máy hút / Tạo ẩm';
    if (g.includes('may loc khong khi') || /^4843639/.test(c) || /\bloc khong khi\b/.test(n)) return 'Máy lọc không khí';
    if (/^4847099/.test(c)) return 'Máy hút / Tạo ẩm';
    if (g.includes('ban ui') || /^484(4140|4141|4143)/.test(c) || /\bban ui\b/.test(n)) return 'Bàn ủi';
    if (g.includes('say toc') || /^4840?967/.test(c) || /\bsay toc\b/.test(n)) return 'Máy sấy tóc';
    if (g.includes('cham soc suc khoe') || /^4845000/.test(c) || /\b(cao rau|massage|tam nuoc|ban chai dien|can dien tu|can suc khoe|may tao kieu|duoi toc|uon toc|nhiet ke|huyet ap|triet long|rua mat|soi da|may cat toc|tong do|tia long|may cham soc)\b/.test(n)) return 'Sức khỏe / Làm đẹp';

    if (g.includes('den ') || /^167060|^4844139/.test(c) || /\b(den duong|den pha|den ban|den sac|den bat muoi|den nang luong|den pin|den led|den treo|den op tran)\b/.test(n)) return 'Đèn';
    if (g.includes('xe dap') || /^131(44741|44742|4741|4742)/.test(c) || /\bxe dap\b/.test(n)) return 'Xe đạp';
    if (g.includes('o cam') || /^4844152|^16(4659|4900)|^233419|^103(43185|3185|47399|7399)/.test(c) || /\b(o cam|vot muoi|ban phim|bao da|day deo|bo lau nha|thung rac|phu kien|but cam ung|apple pencil|khung vien|day tin hieu|cap quang)\b/.test(n)) return 'Phụ kiện / Tiện ích';

    if (d.includes('dien gia dung')) return 'Gia dụng khác';
    if (d.includes('phu kien')) return 'Phụ kiện / Tiện ích';
    return 'Khác';
  }

  function getItemCategory(it) {
    if (!it) return 'Khác';
    return String(it.category || it.cat || '').trim() || classifyDisplayCategory(it.code, it.name || it.code, it.nhom_hang || '', it.nganh_hang || '');
  }

  function buildCategoriesSummary(items) {
    const map = new Map();
    for (const it of items) {
      const cat = getItemCategory(it);
      it.category = cat;
      if (!map.has(cat)) {
        map.set(cat, { name: cat, total: 0, displayed: 0, partial: 0, missing: 0, total_qty: 0, displayed_qty: 0 });
      }
      const cs = map.get(cat);
      const qty = Math.max(1, Number(it.qty || 1));
      const sq = Math.min(qty, Math.max(0, Number(it.scanned_qty || 0)));
      cs.total += 1;
      cs.total_qty += qty;
      cs.displayed_qty += sq;
      if (sq >= qty) cs.displayed += 1;
      else {
        cs.missing += 1;
        if (sq > 0) cs.partial += 1;
      }
    }
    return Array.from(map.values()).sort((a, b) => b.total - a.total || a.name.localeCompare(b.name, 'vi'));
  }

  function getCategoryFilteredItems() {
    if (!dcState.activeCategory) return dcState.items;
    return dcState.items.filter((it) => getItemCategory(it) === dcState.activeCategory);
  }

  function normalizeCode(raw) {
    let s = String(raw ?? '').trim();
    if (!s) return '';
    if (/^\d+\.0+$/.test(s)) s = s.replace(/\.0+$/, '');
    if (/^[\d\s]+$/.test(s)) s = s.replace(/\s+/g, '');
    return s.toUpperCase();
  }

  function normalizeImei(raw) {
    let s = String(raw ?? '').replace(/\s+/g, ' ').trim();
    if (!s) return '';
    if (/^\d+\.0+$/.test(s)) s = s.replace(/\.0+$/, '');
    return s.slice(0, 100);
  }

  function getItemImeis(item) {
    if (!item || typeof item !== 'object') return [];
    const out = [];
    const seen = new Set();
    const push = (val) => {
      const clean = normalizeImei(val);
      if (!clean) return;
      const key = clean.toUpperCase();
      if (!seen.has(key)) {
        seen.add(key);
        out.push(clean);
      }
    };
    if (Array.isArray(item.imeis)) {
      for (const v of item.imeis) push(v);
    }
    push(item.imei ?? item.imei_1 ?? item.IMEI_1 ?? '');
    return out;
  }

  function formatImeiLine(item, matchedImei = '') {
    const imeis = getItemImeis(item);
    if (!imeis.length) return '';
    if (matchedImei) {
      const norm = matchedImei.toUpperCase();
      const others = imeis.filter((v) => v.toUpperCase() !== norm);
      return { primary: matchedImei, others };
    }
    return { primary: imeis.join(' • '), others: [] };
  }

  function playScanFeedback(kind) {
    try {
      if (navigator.vibrate) {
        if (kind === 'displayed') navigator.vibrate(70);
        else if (kind === 'duplicate') navigator.vibrate([40, 60, 40]);
        else navigator.vibrate([120, 60, 120]);
      }
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (!AudioCtx) return;
      const ctx = new AudioCtx();
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.connect(gain);
      gain.connect(ctx.destination);
      if (kind === 'displayed') {
        osc.frequency.value = 1046; // crisp C6 beep
        gain.gain.value = 0.08;
        osc.start();
        osc.stop(ctx.currentTime + 0.11);
      } else if (kind === 'duplicate') {
        osc.frequency.value = 660;
        gain.gain.value = 0.07;
        osc.start();
        osc.stop(ctx.currentTime + 0.15);
      } else {
        osc.type = 'sawtooth';
        osc.frequency.value = 260;
        gain.gain.value = 0.07;
        osc.start();
        osc.stop(ctx.currentTime + 0.22);
      }
      osc.onended = () => { try { ctx.close(); } catch {} };
    } catch {
      // Audio feedback is optional
    }
  }

  /* ==================== EXCEL PARSING (CLIENT-SIDE WITH BUNDLED XLSX) ==================== */

  function parseHtmlTableToRows(htmlText) {
    const parser = new DOMParser();
    const doc = parser.parseFromString(htmlText, 'text/html');
    const trs = Array.from(doc.querySelectorAll('tr'));
    return trs.map((tr) =>
      Array.from(tr.querySelectorAll('th, td')).map((cell) => (cell.textContent || '').replace(/\s+/g, ' ').trim())
    ).filter((r) => r.some((c) => c.length > 0));
  }

  function parseInventoryWorkbook(arrayBuffer, filename = '') {
    let rows = [];
    let sheetName = 'Sheet1';

    // Detect MWG/ĐMX ERP HTML-table files saved with .xls extension
    const headBytes = new Uint8Array(arrayBuffer.slice(0, 512));
    const headText = new TextDecoder('utf-8', { fatal: false }).decode(headBytes).trim().toLowerCase();
    const isHtmlTable = headText.includes('<table') || headText.includes('<html') || headText.startsWith('<!doctype');

    if (isHtmlTable) {
      const fullText = new TextDecoder('utf-8', { fatal: false }).decode(arrayBuffer);
      rows = parseHtmlTableToRows(fullText);
      sheetName = 'HTML';
    } else {
      if (!window.XLSX) throw new Error('Chưa tải xong thư viện Excel (xlsx.full.min.js). Vui lòng làm mới trang.');
      let wb;
      const isCsv = /\.csv$/i.test(filename);
      if (isCsv) {
        const csvText = new TextDecoder('utf-8', { fatal: false }).decode(arrayBuffer);
        wb = window.XLSX.read(csvText, { type: 'string', raw: false });
      } else {
        wb = window.XLSX.read(new Uint8Array(arrayBuffer), { type: 'array', raw: false });
      }
      const firstSheetName = wb.SheetNames[0];
      if (!firstSheetName) throw new Error('File Excel không có sheet nào.');
      sheetName = firstSheetName;
      const sheet = wb.Sheets[firstSheetName];
      rows = window.XLSX.utils.sheet_to_json(sheet, { header: 1, defval: '', raw: false });
    }

    if (!rows.length) throw new Error('File Excel trống.');

    // Auto-detect header row in first 12 rows (handles files like TỒN_KHO_76.xlsx with Mã sản phẩm, Tên sản phẩm, IMEI_1, Ngành hàng, Nhóm hàng, Số lượng)
    let headerIdx = -1;
    let colCode = -1;
    let colName = -1;
    let colQty = -1;
    let colImei = -1;
    let colGroup = -1;
    let colDept = -1;

    for (let r = 0; r < Math.min(12, rows.length); r++) {
      const row = rows[r] || [];
      let foundCode = -1;
      let foundName = -1;
      let foundQty = -1;
      let foundImei = -1;
      let foundGroup = -1;
      let foundDept = -1;
      for (let c = 0; c < row.length; c++) {
        const h = normalizeHeaderVi(row[c]);
        if (!h) continue;
        if (foundCode === -1 && (h.includes('ma san pham') || h === 'ma sp' || h === 'barcode' || h === 'sku' || h === 'code' || h === 'ma hang')) {
          foundCode = c;
        } else if (foundName === -1 && (h.includes('ten san pham') || h === 'ten sp' || h === 'san pham' || h === 'ten hang' || h === 'name' || h === 'model')) {
          foundName = c;
        } else if (foundImei === -1 && (h === 'imei 1' || h === 'imei1' || h === 'imei' || h.includes('imei 1') || h.includes('imei1') || h.startsWith('imei') || h === 'so imei' || h === 'serial' || h === 'serial number' || h === 'so seri')) {
          foundImei = c;
        } else if (foundGroup === -1 && (h === 'nhom hang' || h.includes('nhom hang') || h === 'loai hang' || h === 'category' || h === 'group')) {
          foundGroup = c;
        } else if (foundDept === -1 && (h === 'nganh hang' || h.includes('nganh hang') || h === 'department')) {
          foundDept = c;
        } else if (foundQty === -1 && (h.includes('so luong') || h === 'sl' || h === 'ton' || h === 'qty' || h === 'sl ton')) {
          foundQty = c;
        }
      }
      if (foundCode !== -1 && foundName !== -1) {
        headerIdx = r;
        colCode = foundCode;
        colName = foundName;
        colQty = foundQty;
        colImei = foundImei;
        colGroup = foundGroup;
        colDept = foundDept;
        break;
      }
    }

    // Fallback: inspect data columns if no explicit header matched
    if (headerIdx === -1) {
      headerIdx = 0;
      const sampleRow = rows[1] || rows[0] || [];
      if (sampleRow.length >= 4 && /^\d{8,20}$/.test(normalizeCode(sampleRow[1]))) {
        colCode = 1; colName = 2; colQty = 3;
      } else {
        colCode = 0; colName = 1; colQty = 2;
      }
    }

    const itemsMap = new Map();
    let imeiCount = 0;
    for (let r = headerIdx + 1; r < rows.length; r++) {
      const row = rows[r] || [];
      const code = normalizeCode(row[colCode]);
      if (!code || code.length < 4) continue;
      // Skip accidental total/summary rows
      const normCode = normalizeHeaderVi(code);
      if (normCode === 'tong' || normCode === 'total' || normCode.includes('ma san pham')) continue;

      const name = String(row[colName] ?? '').replace(/\s+/g, ' ').trim();
      const imei = colImei !== -1 ? normalizeImei(row[colImei]) : '';
      if (imei) imeiCount += 1;
      const groupRaw = colGroup !== -1 ? String(row[colGroup] ?? '').trim() : '';
      const deptRaw = colDept !== -1 ? String(row[colDept] ?? '').trim() : '';
      const cat = classifyDisplayCategory(code, name || code, groupRaw, deptRaw);

      let qty = 1;
      if (colQty !== -1 && row[colQty] !== '' && row[colQty] !== null && row[colQty] !== undefined) {
        const parsedQty = Number(String(row[colQty]).replace(/[^\d.,-]/g, '').replace(/,/g, '.'));
        if (Number.isFinite(parsedQty) && parsedQty >= 0) qty = parsedQty;
      }

      if (itemsMap.has(code)) {
        const ex = itemsMap.get(code);
        ex.qty += qty;
        if (!ex.name && name) ex.name = name;
        if ((!ex.cat || ex.cat === 'Khác') && cat && cat !== 'Khác') ex.cat = cat;
        if (imei) {
          if (!ex.imeis) ex.imeis = [];
          const key = imei.toUpperCase();
          if (!ex.imeis.some((v) => v.toUpperCase() === key)) ex.imeis.push(imei);
        }
      } else {
        const entry = { code, name: name || code, qty };
        if (cat && cat !== 'Khác') entry.cat = cat;
        if (imei) entry.imeis = [imei];
        itemsMap.set(code, entry);
      }
    }

    const items = Array.from(itemsMap.values());
    if (!items.length) {
      throw new Error('Không đọc được dòng sản phẩm nào. Vui lòng kiểm tra cột "Mã sản phẩm" và "Tên sản phẩm".');
    }
    return {
      items,
      sheetName,
      imeiCount,
      hasImeiCol: colImei !== -1,
      totalQty: items.reduce((s, it) => s + Number(it.qty || 1), 0),
    };
  }

  /* ==================== API CALLS ==================== */

  async function loadDisplayCheck(batchId = null) {
    dcState.loading = true;
    renderHeaderAndStats();
    try {
      const q = batchId ? `?batch_id=${encodeURIComponent(batchId)}` : '';
      const data = await apiFetch(`/api/display-check${q}`);
      dcState.batches = data.batches || [];
      dcState.activeBatch = data.active_batch || null;
      dcState.items = (data.items || []).map((it) => ({ ...it, category: getItemCategory(it) }));
      dcState.categories = Array.isArray(data.categories) && data.categories.length
        ? data.categories
        : buildCategoriesSummary(dcState.items);
      if (dcState.activeCategory && !dcState.categories.some((c) => c.name === dcState.activeCategory)) {
        dcState.activeCategory = '';
      }
      dcState.history = data.history || [];
      dcState.counts = data.counts || { total: 0, displayed: 0, missing: 0, total_qty: 0, displayed_qty: 0, missing_qty: 0, extra_scans: 0 };
      dcState.canManage = Boolean(data.can_manage);
    } catch (err) {
      showToast(err.message || 'Không tải được dữ liệu kiểm tra hàng trưng bày.', true);
    } finally {
      dcState.loading = false;
      renderAll();
    }
  }

  async function uploadParsedBatch() {
    if (!dcState.parsedUpload || !dcState.parsedUpload.items?.length) {
      showToast('Vui lòng chọn file tồn kho Excel/CSV trước.', true);
      return;
    }
    const titleInput = $('dc-batch-title');
    const title = (titleInput?.value || '').trim();
    dcState.uploading = true;
    const btn = $('btn-dc-upload-save');
    if (btn) { btn.disabled = true; btn.textContent = '⏳ Đang lưu lên máy chủ...'; }
    try {
      const res = await apiFetch('/api/display-check', {
        method: 'POST',
        body: JSON.stringify({
          title,
          source_filename: dcState.parsedUpload.filename,
          items: dcState.parsedUpload.items,
        }),
      });
      dcState.parsedUpload = null;
      const fileInp = $('dc-file-input');
      if (fileInp) fileInp.value = '';
      if (titleInput) titleInput.value = '';
      const prev = $('dc-upload-preview');
      if (prev) prev.classList.add('hidden');
      dcState.uploadPanelOpen = false;
      showToast(`✅ Đã nạp ${res.total_items} mã sản phẩm (${res.total_qty} SP)!`);
      await loadDisplayCheck(res.batch_id);
    } catch (err) {
      showToast(err.message || 'Lỗi tải file tồn kho.', true);
    } finally {
      dcState.uploading = false;
      if (btn) { btn.disabled = false; btn.textContent = '⬆️ Lưu danh sách kiểm tra'; }
    }
  }

  async function submitScanCode(rawQr, action = 'scan', fromCamera = false) {
    if (!dcState.activeBatch?.id) {
      showToast('Chưa có file tồn kho nào để đối chiếu.', true);
      return null;
    }
    const clean = String(rawQr || '').trim();
    if (!clean) return null;

    try {
      const res = await apiFetch('/api/display-check/scan', {
        method: 'POST',
        body: JSON.stringify({
          batch_id: dcState.activeBatch.id,
          raw_qr: clean,
          action,
        }),
      });

      if (action === 'uncheck') {
        playScanFeedback('duplicate');
        showToast(`↩️ Đã bỏ đánh dấu mã ${res.product_code}`);
      } else if (action === 'decrement') {
        playScanFeedback('duplicate');
        showToast(`−1 thành công: ${res.item?.scanned_qty || 0}/${res.item?.qty || 1}`);
      } else if (res.status === 'needs_confirm_extra') {
        playScanFeedback('duplicate');
        if (!fromCamera) showToast(`🟡 ${res.message}`);
      } else if (res.status === 'partial') {
        playScanFeedback('displayed');
        dcState.sessionScannedCount += 1;
        if (!fromCamera) showToast(`🟡 Đã quét ${res.item?.scanned_qty}/${res.item?.qty} — còn thiếu ${res.item?.remaining_qty}!`);
      } else if (res.status === 'displayed') {
        playScanFeedback('displayed');
        dcState.sessionScannedCount += 1;
        if (!fromCamera) {
          showToast(
            res.fast_warning
              ? `✅ Đủ ${res.item?.scanned_qty}/${res.item?.qty} (⚠️ Quét sát giờ)`
              : `✅ Đủ trưng bày: ${res.item?.name || res.item?.code}`
          );
        }
      } else if (res.status === 'duplicate') {
        playScanFeedback('duplicate');
        if (!fromCamera) showToast(`🔁 Đã quét đủ rồi: ${res.item?.name || res.item?.code}`);
      } else if (res.status === 'not_in_file') {
        playScanFeedback('not_in_file');
        if (!fromCamera) showToast(`⚠️ Mã ${res.product_code} không có trong file tồn kho!`, true);
      }

      if (res.status !== 'needs_confirm_extra') {
        updateLocalStateAfterScan(res, clean);
      }
      return res;
    } catch (err) {
      playScanFeedback('not_in_file');
      showToast(err.message || 'Lỗi khi đối chiếu mã QR.', true);
      return null;
    }
  }

  function recomputeLocalCounts() {
    let displayed = 0;
    let partial = 0;
    let totalQty = 0;
    let displayedQty = 0;
    for (const it of dcState.items) {
      const qty = Math.max(1, Number(it.qty || 1));
      const sq = Math.min(qty, Math.max(0, Number(it.scanned_qty || 0)));
      it.scanned_qty = sq;
      it.remaining_qty = Math.max(0, qty - sq);
      it.displayed = sq >= qty;
      it.partial = sq > 0 && sq < qty;
      totalQty += qty;
      displayedQty += sq;
      if (it.displayed) displayed += 1;
      else if (it.partial) partial += 1;
    }
    dcState.counts.total = dcState.items.length;
    dcState.counts.displayed = displayed;
    dcState.counts.partial = partial;
    dcState.counts.missing = Math.max(0, dcState.items.length - displayed);
    dcState.counts.total_qty = totalQty;
    dcState.counts.displayed_qty = displayedQty;
    dcState.counts.missing_qty = Math.max(0, totalQty - displayedQty);
    dcState.categories = buildCategoriesSummary(dcState.items);
  }

  function updateLocalStateAfterScan(res, rawQr) {
    const now = Date.now();
    const actorName = state.user?.display_name || state.user?.username || 'Nhân viên';

    if (res.status === 'unchecked') {
      const target = dcState.items.find((it) => it.code === (res.item?.code || res.product_code));
      if (target) {
        target.scanned_qty = 0;
        target.scanned_by_name = '';
        target.scanned_at = null;
      }
      dcState.history.unshift({
        id: `tmp-${now}`,
        product_code: res.item?.code || res.product_code,
        product_name: res.item?.name || res.product_name || '',
        raw_qr: rawQr,
        status: 'unchecked',
        actor_name: actorName,
        note: '',
        created_at: now,
      });
    } else if ((res.status === 'displayed' || res.status === 'partial') && res.item) {
      const target = dcState.items.find((it) => it.code === res.item.code);
      if (target) {
        target.scanned_qty = Number(res.item.scanned_qty || 1);
        target.scanned_by_name = res.item.scanned_by_name || actorName;
        target.scanned_at = res.item.scanned_at || now;
        target.note = res.item.note || '';
      }
      dcState.history.unshift({
        id: `tmp-${now}`,
        product_code: res.item.code,
        product_name: res.item.name,
        raw_qr: rawQr,
        status: res.status,
        actor_name: actorName,
        note: res.item.note || '',
        created_at: now,
      });
    } else if (res.status === 'duplicate' && res.item) {
      dcState.history.unshift({
        id: `tmp-${now}`,
        product_code: res.item.code,
        product_name: res.item.name,
        raw_qr: rawQr,
        status: 'duplicate',
        actor_name: actorName,
        note: res.item.note || `Đã đủ ${res.item.scanned_qty}/${res.item.qty}`,
        created_at: now,
      });
    } else if (res.status === 'not_in_file') {
      dcState.counts.extra_scans += 1;
      dcState.history.unshift({
        id: `tmp-${now}`,
        product_code: res.product_code,
        product_name: '',
        raw_qr: rawQr,
        status: 'not_in_file',
        actor_name: actorName,
        note: '',
        created_at: now,
      });
    }

    recomputeLocalCounts();
    renderAll();
    updateScannerOverlayCounter();
  }

  /* ==================== LIVE CAMERA QR SCANNER (BarcodeDetector + jsQR) ==================== */

  function updateScannerOverlayCounter() {
    const el = $('dc-scan-counter');
    if (el) {
      el.textContent = `Đã trưng bày: ${dcState.counts.displayed}/${dcState.counts.total} • Phiên này: +${dcState.sessionScannedCount}`;
    }
  }

  function showScannerBanner(kind, title, sub) {
    const banner = $('dc-scan-result');
    if (!banner) return;
    banner.className = `dc-scan-result ${kind}`;
    banner.innerHTML = `<div class="dc-scan-res-title">${escapeHtml(title)}</div><div class="dc-scan-res-sub">${escapeHtml(sub || '')}</div>`;
    banner.classList.remove('hidden');
  }

  function renderScanResultHtml(res, rawQr) {
    if (!res) return null;
    if (res.status === 'needs_confirm_extra' && res.item) {
      const nextNum = Number(res.item.scanned_qty || 0) + 1;
      const imeiInfo = formatImeiLine(res.item, res.item.matched_imei || '');
      return {
        kind: 'dup',
        html: `
          <div class="dc-scan-res-status">🟡 ĐÃ QUÉT ${res.item.scanned_qty}/${res.item.qty} (Thiếu ${res.item.remaining_qty}) • ${escapeHtml(res.item.code)}</div>
          <div class="dc-scan-res-name">${escapeHtml(res.item.name || res.item.code)}</div>
          ${imeiInfo
            ? `<div class="dc-scan-res-imei"><span>IMEI_1:</span> <b>${escapeHtml(imeiInfo.primary)}</b></div>`
            : `<div class="dc-scan-res-imei is-empty">IMEI_1: Không có</div>`}
          <div class="dc-scan-res-sub">Tránh quét nhầm 1 tem 2 lần!</div>
          <button type="button" class="btn btn-primary btn-xs btn-dc-confirm-extra-dyn" data-qr="${escapeHtml(rawQr)}" style="margin-top:6px;width:100%">➕ Xác nhận chiếc thứ ${nextNum}/${res.item.qty} (khác vị trí)</button>`,
      };
    }

    if ((res.status === 'partial' || res.status === 'displayed' || res.status === 'duplicate') && res.item) {
      const it = res.item;
      const imeiInfo = formatImeiLine(it, it.matched_imei || '');
      let kind = 'ok';
      let statusLine = '';
      let extraMeta = '';

      if (res.status === 'partial') {
        kind = 'dup';
        statusLine = `🟡 ĐÃ QUÉT ${it.scanned_qty}/${it.qty} — CÒN THIẾU ${it.remaining_qty}`;
      } else if (res.status === 'displayed') {
        kind = 'ok';
        const suffix = it.qty > 1 ? ` (${it.scanned_qty}/${it.qty})` : '';
        statusLine = `✅ ĐỦ TRƯNG BÀY${suffix}`;
        if (res.fast_warning) extraMeta = '⚠️ Quét sát giờ (< 5 giây)';
      } else {
        kind = 'dup';
        statusLine = `🔁 ĐÃ QUÉT ĐỦ (${it.scanned_qty}/${it.qty})`;
        extraMeta = `Đã quét bởi ${it.scanned_by_name || 'NV'}`;
      }

      const catLabel = getItemCategory(it);
      const codeLabel = it.matched_by === 'imei'
        ? `${catLabel} • Mã SP: ${it.code} • Quét bằng IMEI_1`
        : `${catLabel} • Mã SP: ${it.code}`;

      return {
        kind,
        html: `
          <div class="dc-scan-res-status">${escapeHtml(statusLine)}</div>
          <div class="dc-scan-res-name">${escapeHtml(it.name || it.code)}</div>
          ${imeiInfo
            ? `<div class="dc-scan-res-imei"><span>IMEI_1:</span> <b>${escapeHtml(imeiInfo.primary)}</b></div>${imeiInfo.others.length ? `<div class="dc-scan-res-imei-other">IMEI khác: ${escapeHtml(imeiInfo.others.join(' • '))}</div>` : ''}`
            : `<div class="dc-scan-res-imei is-empty">IMEI_1: Không có</div>`}
          <div class="dc-scan-res-sub">${escapeHtml(codeLabel)}${extraMeta ? ` • ${escapeHtml(extraMeta)}` : ''}</div>`,
      };
    }

    return {
      kind: 'err',
      html: `
        <div class="dc-scan-res-status">⚠️ KHÔNG CÓ TRONG FILE</div>
        <div class="dc-scan-res-name">${escapeHtml(res.product_code || rawQr || '')}</div>
        <div class="dc-scan-res-sub">Đã lưu vào lịch sử để kiểm tra lại.</div>`,
    };
  }

  function applyScanResultToBanner(el, res, rawQr) {
    if (!el || !res) return;
    const rendered = renderScanResultHtml(res, rawQr);
    if (!rendered) return;
    el.className = `dc-scan-result ${rendered.kind}`;
    el.innerHTML = rendered.html;
    el.classList.remove('hidden');
    const confirmBtn = el.querySelector('.btn-dc-confirm-extra-dyn');
    confirmBtn?.addEventListener('click', async () => {
      const confirmed = await submitScanCode(rawQr, 'confirm_extra', true);
      handleScanFeedbackBanner(confirmed, rawQr);
    });
  }

  async function openScannerModal() {
    if (!dcState.activeBatch?.id) {
      showToast('Admin/Quản trị viên chưa tải file tồn kho kiểm tra.', true);
      return;
    }
    const modal = $('dc-scanner-modal');
    if (!modal) return;
    modal.classList.remove('hidden');
    dcState.sessionScannedCount = 0;
    dcState.lastScanCode = '';
    dcState.lastScanAt = 0;
    dcState.torchOn = false;
    updateScannerOverlayCounter();
    showScannerBanner('idle', 'Đưa mã QR trên tem giá vàng vào khung hình', 'Hỗ trợ cả iPhone Safari, Android & chọn ảnh tem QR');

    const statusEl = $('dc-scan-status');
    if (statusEl) statusEl.textContent = 'Đang mở camera...';

    if ('BarcodeDetector' in window) {
      try {
        dcState.barcodeDetector = new window.BarcodeDetector({
          formats: ['qr_code', 'ean_13', 'ean_8', 'code_128', 'code_39'],
        });
      } catch {
        dcState.barcodeDetector = null;
      }
    }

    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      if (statusEl) statusEl.textContent = 'Trình duyệt không hỗ trợ camera trực tiếp. Hãy bấm "Chọn ảnh tem QR" bên dưới.';
      return;
    }

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: {
          facingMode: { ideal: 'environment' },
          width: { ideal: 1280 },
          height: { ideal: 720 },
        },
        audio: false,
      });
      dcState.stream = stream;
      const video = $('dc-scan-video');
      if (video) {
        video.srcObject = stream;
        video.setAttribute('playsinline', 'true');
        await video.play();
      }
      if (statusEl) statusEl.textContent = 'Camera sẵn sàng — đưa mã QR vào giữa khung.';

      // Check torch capability
      const track = stream.getVideoTracks()[0];
      const caps = track?.getCapabilities ? track.getCapabilities() : {};
      $('btn-dc-torch')?.classList.toggle('hidden', !caps.torch);

      dcState.scanningActive = true;
      runScanLoop();
    } catch (err) {
      if (statusEl) {
        statusEl.textContent = 'Không mở được camera (cần cấp quyền Camera trên HTTPS). Bạn có thể bấm "Chọn ảnh tem QR" bên dưới.';
      }
      console.warn('Camera error:', err);
    }
  }

  function closeScannerModal() {
    dcState.scanningActive = false;
    if (dcState.scanLoopId) {
      cancelAnimationFrame(dcState.scanLoopId);
      dcState.scanLoopId = null;
    }
    if (dcState.stream) {
      dcState.stream.getTracks().forEach((t) => { try { t.stop(); } catch {} });
      dcState.stream = null;
    }
    const video = $('dc-scan-video');
    if (video) video.srcObject = null;
    $('dc-scanner-modal')?.classList.add('hidden');
  }

  async function toggleTorch() {
    if (!dcState.stream) return;
    const track = dcState.stream.getVideoTracks()[0];
    if (!track?.applyConstraints) return;
    dcState.torchOn = !dcState.torchOn;
    try {
      await track.applyConstraints({ advanced: [{ torch: dcState.torchOn }] });
      const btn = $('btn-dc-torch');
      if (btn) btn.textContent = dcState.torchOn ? '🔦 Tắt đèn' : '🔦 Đèn pin';
    } catch {
      dcState.torchOn = false;
    }
  }

  function runScanLoop() {
    if (!dcState.scanningActive) return;
    const video = $('dc-scan-video');
    const canvas = $('dc-scan-canvas');
    if (video && canvas && video.readyState >= 2 && !dcState.scanBusy) {
      const vw = video.videoWidth || 0;
      const vh = video.videoHeight || 0;
      if (vw > 0 && vh > 0) {
        decodeVideoFrame(video, canvas, vw, vh);
      }
    }
    dcState.scanLoopId = requestAnimationFrame(() => setTimeout(runScanLoop, 160));
  }

  function handleScanFeedbackBanner(res, rawQr) {
    if (!res) return;
    applyScanResultToBanner($('dc-scan-result'), res, rawQr);
    applyScanResultToBanner($('dc-last-scan-result'), res, rawQr);
  }

  async function decodeVideoFrame(video, canvas, vw, vh) {
    let rawValue = '';
    // 1. Native BarcodeDetector (ultra fast on Android Chrome)
    if (dcState.barcodeDetector) {
      try {
        const codes = await dcState.barcodeDetector.detect(video);
        if (codes && codes.length > 0 && codes[0].rawValue) {
          rawValue = String(codes[0].rawValue).trim();
        }
      } catch {
        // fallback to jsQR
      }
    }

    // 2. Bundled jsQR fallback (works on iPhone Safari & yellow ĐMX price tags!)
    if (!rawValue && window.jsQR) {
      const ctx = canvas.getContext('2d', { willReadFrequently: true });
      const maxDim = 640;
      const scale = Math.min(1, maxDim / Math.max(vw, vh));
      const dw = Math.round(vw * scale);
      const dh = Math.round(vh * scale);
      canvas.width = dw;
      canvas.height = dh;
      ctx.drawImage(video, 0, 0, dw, dh);
      const imgData = ctx.getImageData(0, 0, dw, dh);
      const hit = window.jsQR(imgData.data, dw, dh, { inversionAttempts: 'attemptBoth' });
      if (hit && hit.data) {
        rawValue = String(hit.data).trim();
      }
    }

    if (!rawValue) return;
    const now = Date.now();
    if (rawValue === dcState.lastScanCode && now - dcState.lastScanAt < 2500) return;

    dcState.lastScanCode = rawValue;
    dcState.lastScanAt = now;
    dcState.scanBusy = true;

    const res = await submitScanCode(rawValue, 'scan', true);
    handleScanFeedbackBanner(res, rawValue);
    dcState.scanBusy = false;
  }

  async function decodePhotoFileForQr(file) {
    if (!file) return;
    try {
      const url = URL.createObjectURL(file);
      const img = await new Promise((resolve, reject) => {
        const i = new Image();
        i.onload = () => resolve(i);
        i.onerror = reject;
        i.src = url;
      });
      URL.revokeObjectURL(url);

      let rawValue = '';
      if (dcState.barcodeDetector) {
        try {
          const hits = await dcState.barcodeDetector.detect(img);
          if (hits?.length && hits[0].rawValue) rawValue = String(hits[0].rawValue).trim();
        } catch {}
      }
      if (!rawValue && window.jsQR) {
        const canvas = document.createElement('canvas');
        const maxDim = 1280;
        const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
        canvas.width = Math.round(img.width * scale);
        canvas.height = Math.round(img.height * scale);
        const ctx = canvas.getContext('2d', { willReadFrequently: true });
        ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
        const data = ctx.getImageData(0, 0, canvas.width, canvas.height);
        const hit = window.jsQR(data.data, canvas.width, canvas.height, { inversionAttempts: 'attemptBoth' });
        if (hit?.data) rawValue = String(hit.data).trim();
      }

      if (!rawValue) {
        showScannerBanner('err', 'Không đọc được mã QR từ ảnh', 'Hãy chụp rõ nét & thẳng góc mã QR trên tem giá vàng.');
        showToast('Không tìm thấy mã QR trong ảnh này.', true);
        return;
      }

      const res = await submitScanCode(rawValue, 'scan', true);
      handleScanFeedbackBanner(res, rawValue);
    } catch {
      showToast('Không đọc được ảnh đã chọn.', true);
    }
  }

  /* ==================== EXPORT EXCEL (.xlsx) ==================== */

  function exportExcel(kind) {
    if (!window.XLSX) {
      showToast('Chưa tải xong thư viện Excel.', true);
      return;
    }
    if (!dcState.activeBatch) {
      showToast('Chưa có dữ liệu để xuất.', true);
      return;
    }
    const wb = window.XLSX.utils.book_new();
    const safeTitle = (dcState.activeBatch.title || 'TrungBay').replace(/[^\w\u00C0-\u024F\s-]/g, '').trim().slice(0, 32) || 'TrungBay';
    const d = new Date();
    const stamp = `${d.getFullYear()}${String(d.getMonth() + 1).padStart(2, '0')}${String(d.getDate()).padStart(2, '0')}`;

    const buildItemSheet = (rows, statusText) => {
      const aoa = [['STT', 'Mã sản phẩm', 'Tên sản phẩm', 'Phân loại', 'IMEI_1', 'SL tồn', 'Đã quét', 'Còn thiếu', 'Trạng thái', 'Người quét', 'Thời gian quét', 'Ghi chú']];
      rows.forEach((it, idx) => {
        const qty = Math.max(1, Number(it.qty || 1));
        const sq = Number(it.scanned_qty || (it.displayed ? qty : 0));
        const rem = Math.max(0, qty - sq);
        const st = it.displayed ? 'Đã đủ TB' : sq > 0 ? `Thiếu (${sq}/${qty})` : (statusText || 'Chưa trưng bày');
        const imeiStr = getItemImeis(it).join(' / ');
        aoa.push([
          idx + 1,
          it.code,
          it.name,
          getItemCategory(it),
          imeiStr,
          qty,
          sq,
          rem,
          st,
          it.scanned_by_name || '',
          it.scanned_at ? fmtFullDateVN(it.scanned_at) : '',
          it.note || '',
        ]);
      });
      const ws = window.XLSX.utils.aoa_to_sheet(aoa);
      ws['!cols'] = [{ wch: 6 }, { wch: 16 }, { wch: 44 }, { wch: 22 }, { wch: 24 }, { wch: 8 }, { wch: 9 }, { wch: 10 }, { wch: 16 }, { wch: 18 }, { wch: 20 }, { wch: 26 }];
      return ws;
    };

    const buildHistorySheet = () => {
      const byCode = new Map(dcState.items.map((it) => [it.code, it]));
      const aoa = [['STT', 'Thời gian', 'Mã quét', 'Tên sản phẩm', 'Phân loại', 'IMEI_1', 'Kết quả', 'Người thực hiện', 'Ghi chú', 'Nội dung QR gốc']];
      dcState.history.forEach((h, idx) => {
        const label = h.status === 'displayed' ? 'Đã đủ TB'
          : h.status === 'partial' ? 'Quét 1 phần (còn thiếu)'
          : h.status === 'duplicate' ? 'Quét trùng'
          : h.status === 'unchecked' ? 'Bỏ đánh dấu / -1'
          : 'Không có trong file';
        const linked = byCode.get(h.product_code);
        const catStr = linked ? getItemCategory(linked) : '';
        const imeiStr = linked ? getItemImeis(linked).join(' / ') : '';
        if (dcState.activeCategory && catStr !== dcState.activeCategory) return;
        aoa.push([idx + 1, fmtFullDateVN(h.created_at), h.product_code, h.product_name || '', catStr, imeiStr, label, h.actor_name || '', h.note || '', h.raw_qr || '']);
      });
      const ws = window.XLSX.utils.aoa_to_sheet(aoa);
      ws['!cols'] = [{ wch: 6 }, { wch: 20 }, { wch: 16 }, { wch: 40 }, { wch: 22 }, { wch: 24 }, { wch: 22 }, { wch: 18 }, { wch: 26 }, { wch: 24 }];
      return ws;
    };

    const scopedItems = getCategoryFilteredItems();
    const catSuffix = dcState.activeCategory ? '_' + dcState.activeCategory.replace(/[^\w\u00C0-\u024F-]+/g, '') : '';
    let filename = '';
    if (kind === 'missing') {
      const rows = scopedItems.filter((i) => !i.displayed);
      window.XLSX.utils.book_append_sheet(wb, buildItemSheet(rows, 'Chưa trưng bày'), 'Chua trung bay');
      filename = `ChuaTrungBay${catSuffix}_${safeTitle}_${stamp}.xlsx`;
    } else if (kind === 'displayed') {
      const rows = scopedItems.filter((i) => i.displayed);
      window.XLSX.utils.book_append_sheet(wb, buildItemSheet(rows, 'Đã trưng bày'), 'Da trung bay');
      filename = `DaTrungBay${catSuffix}_${safeTitle}_${stamp}.xlsx`;
    } else if (kind === 'history') {
      window.XLSX.utils.book_append_sheet(wb, buildHistorySheet(), 'Lich su quet');
      filename = `LichSuQuetQR${catSuffix}_${safeTitle}_${stamp}.xlsx`;
    } else {
      window.XLSX.utils.book_append_sheet(wb, buildItemSheet(scopedItems), 'Tat ca');
      window.XLSX.utils.book_append_sheet(wb, buildItemSheet(scopedItems.filter((i) => !i.displayed), 'Chưa trưng bày'), 'Chua trung bay');
      window.XLSX.utils.book_append_sheet(wb, buildItemSheet(scopedItems.filter((i) => i.displayed), 'Đã trưng bày'), 'Da trung bay');
      window.XLSX.utils.book_append_sheet(wb, buildHistorySheet(), 'Lich su quet');
      filename = `KiemTraTrungBay${catSuffix}_${safeTitle}_${stamp}.xlsx`;
    }

    window.XLSX.writeFile(wb, filename);
    showToast(`📊 Đã xuất file Excel: ${filename}`);
  }

  /* ==================== EXPORT PNG IMAGES BY CATEGORY ==================== */

  function truncateCanvasText(ctx, text, maxWidth) {
    const s = String(text || '');
    if (ctx.measureText(s).width <= maxWidth) return s;
    let out = s;
    while (out.length > 3 && ctx.measureText(out + '…').width > maxWidth) {
      out = out.slice(0, -1);
    }
    return out + '…';
  }

  function getExportRowsByKind(kind) {
    const base = getCategoryFilteredItems();
    if (kind === 'missing') return base.filter((i) => !i.displayed);
    if (kind === 'displayed') return base.filter((i) => i.displayed);
    return base;
  }

  async function renderCategoryImageBlob(kind, pageIndex, rowsPerPage) {
    const allRows = getExportRowsByKind(kind);
    const totalPages = Math.max(1, Math.ceil(allRows.length / rowsPerPage));
    const safePage = Math.max(1, Math.min(totalPages, pageIndex));
    const startIdx = (safePage - 1) * rowsPerPage;
    const drawRows = allRows.slice(startIdx, startIdx + rowsPerPage);

    const titleMap = {
      missing: 'DANH SÁCH CHƯA TRƯNG BÀY',
      displayed: 'DANH SÁCH ĐÃ TRƯNG BÀY',
      all: 'TỔNG HỢP KIỂM TRA TRƯNG BÀY',
    };
    const accentMap = {
      missing: '#DC2626',
      displayed: '#15803D',
      all: '#1659E8',
    };

    const hasAnyImei = drawRows.some((it) => getItemImeis(it).length > 0);
    const W = 1120;
    const rowH = hasAnyImei ? 48 : 38;
    const headerH = 185;
    const tableHeadH = 42;
    const footerH = 56;
    const H = headerH + tableHeadH + Math.max(1, drawRows.length) * rowH + footerH;

    const canvas = document.createElement('canvas');
    canvas.width = W;
    canvas.height = H;
    const ctx = canvas.getContext('2d');

    ctx.fillStyle = '#F8FAFC';
    ctx.fillRect(0, 0, W, H);

    const grad = ctx.createLinearGradient(0, 0, W, 0);
    grad.addColorStop(0, accentMap[kind] || '#1659E8');
    grad.addColorStop(1, '#0F172A');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, W, 102);

    ctx.fillStyle = '#FFFFFF';
    ctx.font = '800 28px "Be Vietnam Pro", Arial, sans-serif';
    const catTitlePart = dcState.activeCategory ? ` — ${dcState.activeCategory.toUpperCase()}` : '';
    const pageSuffix = totalPages > 1 ? ` (TRANG ${safePage}/${totalPages})` : '';
    ctx.fillText((titleMap[kind] || 'KIỂM TRA HÀNG TRƯNG BÀY') + catTitlePart + pageSuffix, 32, 48);

    ctx.fillStyle = 'rgba(255,255,255,0.88)';
    ctx.font = '600 16px "Be Vietnam Pro", Arial, sans-serif';
    const rangeTxt = drawRows.length ? `Dòng ${startIdx + 1}–${startIdx + drawRows.length}/${allRows.length}` : '0 dòng';
    ctx.fillText(`Đợt: ${dcState.activeBatch.title}  •  ${rangeTxt}  •  ${fmtFullDateVN(Date.now())}`, 32, 80);

    const pct = dcState.counts.total > 0 ? ((dcState.counts.displayed * 100) / dcState.counts.total).toFixed(1) : '0.0';
    const kpis = [
      { label: 'TỔNG MÃ', val: String(dcState.counts.total), color: '#1E293B' },
      { label: 'ĐÃ TRƯNG BÀY', val: String(dcState.counts.displayed), color: '#15803D' },
      { label: 'CHƯA TRƯNG BÀY', val: String(dcState.counts.missing), color: '#DC2626' },
      { label: 'TỶ LỆ HT', val: `${pct}%`, color: '#1659E8' },
    ];
    const cardW = (W - 64 - 36) / 4;
    kpis.forEach((k, i) => {
      const x = 32 + i * (cardW + 12);
      ctx.fillStyle = '#FFFFFF';
      ctx.fillRect(x, 114, cardW, 60);
      ctx.strokeStyle = '#CBD5E1';
      ctx.lineWidth = 1.5;
      ctx.strokeRect(x, 114, cardW, 60);
      ctx.fillStyle = '#64748B';
      ctx.font = '700 12px "Be Vietnam Pro", Arial, sans-serif';
      ctx.fillText(k.label, x + 14, 136);
      ctx.fillStyle = k.color;
      ctx.font = '800 24px "Be Vietnam Pro", Arial, sans-serif';
      ctx.fillText(k.val, x + 14, 164);
    });

    const ty = headerH;
    ctx.fillStyle = '#1E3A8A';
    ctx.fillRect(24, ty, W - 48, tableHeadH);
    ctx.fillStyle = '#FFFFFF';
    ctx.font = '700 15px "Be Vietnam Pro", Arial, sans-serif';
    ctx.fillText('#', 38, ty + 27);
    ctx.fillText('Mã SP', 92, ty + 27);
    ctx.fillText('Tên sản phẩm', 256, ty + 27);
    ctx.fillText('SL', 775, ty + 27);
    ctx.fillText('Trạng thái', 835, ty + 27);
    ctx.fillText('Người quét', 965, ty + 27);

    if (!drawRows.length) {
      ctx.fillStyle = '#FFFFFF';
      ctx.fillRect(24, ty + tableHeadH, W - 48, rowH);
      ctx.fillStyle = '#64748B';
      ctx.font = '600 16px "Be Vietnam Pro", Arial, sans-serif';
      ctx.fillText('Không có sản phẩm nào trong nhóm này.', 40, ty + tableHeadH + 25);
    } else {
      drawRows.forEach((it, idx) => {
        const y = ty + tableHeadH + idx * rowH;
        ctx.fillStyle = idx % 2 === 0 ? '#FFFFFF' : '#F1F5F9';
        ctx.fillRect(24, y, W - 48, rowH);
        ctx.strokeStyle = '#E2E8F0';
        ctx.beginPath();
        ctx.moveTo(24, y + rowH);
        ctx.lineTo(W - 24, y + rowH);
        ctx.stroke();

        ctx.fillStyle = '#475569';
        ctx.font = '600 14px "Be Vietnam Pro", Arial, sans-serif';
        ctx.fillText(String(startIdx + idx + 1), 38, y + 24);

        ctx.fillStyle = '#0F172A';
        ctx.font = '700 14px monospace';
        ctx.fillText(it.code, 92, y + 24);

        const imeiList = getItemImeis(it);
        ctx.fillStyle = '#0F172A';
        ctx.font = '600 14px "Be Vietnam Pro", Arial, sans-serif';
        if (imeiList.length > 0) {
          ctx.fillText(truncateCanvasText(ctx, it.name, 500), 256, y + 20);
          ctx.fillStyle = '#1D4ED8';
          ctx.font = '600 12px monospace';
          ctx.fillText(truncateCanvasText(ctx, `IMEI_1: ${imeiList.join(' • ')}`, 500), 256, y + 38);
        } else {
          ctx.fillText(truncateCanvasText(ctx, it.name, 500), 256, y + (hasAnyImei ? 29 : 24));
        }

        const textY = y + (hasAnyImei ? 29 : 24);
        const qty = Math.max(1, Number(it.qty || 1));
        const sq = Number(it.scanned_qty || (it.displayed ? qty : 0));
        ctx.fillStyle = '#0F172A';
        ctx.font = '600 14px "Be Vietnam Pro", Arial, sans-serif';
        ctx.fillText(qty > 1 ? `${sq}/${qty}` : String(qty), 772, textY);

        const stColor = it.displayed ? '#15803D' : sq > 0 ? '#B45309' : '#DC2626';
        const stText = it.displayed ? '✓ Đã TB' : sq > 0 ? `Thiếu ${qty - sq}` : '✕ Chưa TB';
        ctx.fillStyle = stColor;
        ctx.font = '700 13px "Be Vietnam Pro", Arial, sans-serif';
        ctx.fillText(stText, 835, textY);

        ctx.fillStyle = '#475569';
        ctx.font = '500 13px "Be Vietnam Pro", Arial, sans-serif';
        ctx.fillText(truncateCanvasText(ctx, it.scanned_by_name || '-', 120), 965, textY);
      });
    }

    const fy = H - 22;
    ctx.fillStyle = '#64748B';
    ctx.font = '600 13px "Be Vietnam Pro", Arial, sans-serif';
    ctx.fillText(`Trang ${safePage}/${totalPages}  •  Hiển thị ${drawRows.length}/${allRows.length} mã  •  DMX275 Kiểm tra Hàng trưng bày QR`, 32, fy);

    const blob = await new Promise((resolve) => canvas.toBlob(resolve, 'image/png'));
    const kindName = kind === 'missing' ? 'ChuaTB' : kind === 'displayed' ? 'DaTB' : 'TongHop';
    const filename = totalPages > 1
      ? `TrungBay_${kindName}_Trang${safePage}-${totalPages}.png`
      : `TrungBay_${kindName}.png`;
    return { blob, filename, totalPages, safePage, totalRows: allRows.length };
  }

  function triggerBlobDownload(blob, filename) {
    const a = document.createElement('a');
    const objUrl = URL.createObjectURL(blob);
    a.href = objUrl;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(objUrl), 3000);
  }

  async function refreshImageExportModalPreview() {
    const res = await renderCategoryImageBlob(dcState.imgExportKind, dcState.imgCurrentPage, dcState.imgRowsPerPage);
    if (!res.blob) {
      showToast('Không tạo được ảnh PNG.', true);
      return;
    }
    dcState.imgCurrentBlob = res.blob;
    dcState.imgCurrentFilename = res.filename;
    dcState.imgCurrentPage = res.safePage;

    const imgEl = $('dc-img-exp-preview');
    if (imgEl) {
      if (imgEl.dataset.objUrl) URL.revokeObjectURL(imgEl.dataset.objUrl);
      const nextUrl = URL.createObjectURL(res.blob);
      imgEl.dataset.objUrl = nextUrl;
      imgEl.src = nextUrl;
    }

    const titleMap = { missing: '🖼️ Ảnh Chưa trưng bày', displayed: '🖼️ Ảnh Đã trưng bày', all: '🖼️ Ảnh Tổng hợp' };
    if ($('dc-img-exp-title')) $('dc-img-exp-title').textContent = titleMap[dcState.imgExportKind] || '🖼️ Xuất ảnh PNG';
    if ($('dc-img-exp-meta')) {
      $('dc-img-exp-meta').textContent = `Tổng ${res.totalRows} mã • ${dcState.imgRowsPerPage} dòng/ảnh → ${res.totalPages} ảnh`;
    }
    if ($('dc-img-page-label')) $('dc-img-page-label').textContent = `Ảnh ${res.safePage} / ${res.totalPages}`;
    if ($('btn-dc-img-prev')) $('btn-dc-img-prev').disabled = res.safePage <= 1;
    if ($('btn-dc-img-next')) $('btn-dc-img-next').disabled = res.safePage >= res.totalPages;

    const dlAllBtn = $('btn-dc-img-dl-all');
    if (dlAllBtn) {
      dlAllBtn.classList.toggle('hidden', res.totalPages <= 1);
      dlAllBtn.textContent = `📦 Tải tất cả (${res.totalPages} ảnh)`;
    }
  }

  async function openImageExportModal(kind) {
    if (!dcState.activeBatch) {
      showToast('Chưa có dữ liệu để xuất ảnh.', true);
      return;
    }
    dcState.imgExportKind = kind;
    dcState.imgRowsPerPage = Number($('dc-img-rows-select')?.value || 50);
    dcState.imgCurrentPage = 1;
    if ($('dc-modal-rows-select')) $('dc-modal-rows-select').value = String(dcState.imgRowsPerPage);
    $('dc-img-export-modal')?.classList.remove('hidden');
    await refreshImageExportModalPreview();
  }

  function closeImageExportModal() {
    $('dc-img-export-modal')?.classList.add('hidden');
  }

  async function downloadAllExportImages() {
    const allRows = getExportRowsByKind(dcState.imgExportKind);
    const totalPages = Math.max(1, Math.ceil(allRows.length / dcState.imgRowsPerPage));
    const btn = $('btn-dc-img-dl-all');
    if (btn) { btn.disabled = true; btn.textContent = `⏳ Đang xuất 0/${totalPages}...`; }
    try {
      for (let p = 1; p <= totalPages; p++) {
        if (btn) btn.textContent = `⏳ Đang xuất ${p}/${totalPages}...`;
        const res = await renderCategoryImageBlob(dcState.imgExportKind, p, dcState.imgRowsPerPage);
        if (res.blob) {
          triggerBlobDownload(res.blob, res.filename);
          await new Promise((r) => setTimeout(r, 380));
        }
      }
      showToast(`📦 Đã tải xong ${totalPages} ảnh PNG!`);
    } finally {
      if (btn) {
        btn.disabled = false;
        btn.textContent = `📦 Tải tất cả (${totalPages} ảnh)`;
      }
    }
  }

  async function shareCurrentExportImage() {
    if (!dcState.imgCurrentBlob) return;
    const file = new File([dcState.imgCurrentBlob], dcState.imgCurrentFilename || 'TrungBay.png', { type: 'image/png' });
    if (navigator.canShare && navigator.canShare({ files: [file] })) {
      try {
        await navigator.share({ files: [file], title: dcState.imgCurrentFilename });
        return;
      } catch {
        // User cancelled share
        return;
      }
    }
    triggerBlobDownload(dcState.imgCurrentBlob, dcState.imgCurrentFilename);
    showToast(`💾 Đã tải ảnh: ${dcState.imgCurrentFilename}`);
  }

  /* ==================== RENDER UI ==================== */

  function renderAll() {
    renderHeaderAndStats();
    renderBatchAdminBar();
    renderTable();
  }

  function renderHeaderAndStats() {
    const sel = $('dc-batch-select');
    if (sel) {
      if (!dcState.batches.length) {
        sel.innerHTML = '<option value="">-- Chưa có file tồn kho --</option>';
      } else {
        sel.innerHTML = dcState.batches
          .map((b) => `<option value="${b.id}" ${dcState.activeBatch?.id === b.id ? 'selected' : ''}>${escapeHtml(b.title)} (${b.displayed_count}/${b.total_items})</option>`)
          .join('');
      }
    }

    const c = dcState.counts;
    const pct = c.total > 0 ? Math.round((c.displayed * 1000) / c.total) / 10 : 0;
    const setText = (id, v) => { const el = $(id); if (el) el.textContent = v; };
    setText('dc-kpi-total', String(c.total));
    setText('dc-kpi-displayed', String(c.displayed));
    setText('dc-kpi-missing', String(c.missing));
    setText('dc-kpi-pct', `${pct}%`);
    setText('dc-kpi-qty', `SL tồn: ${c.total_qty} • Đã TB: ${c.displayed_qty} • Thiếu: ${c.missing_qty}`);

    const bar = $('dc-progress-fill');
    if (bar) bar.style.width = `${Math.min(100, pct)}%`;

    // Tab counts (respect active category filter!)
    const scoped = getCategoryFilteredItems();
    const scopedDisp = scoped.filter((i) => i.displayed).length;
    const scopedMiss = Math.max(0, scoped.length - scopedDisp);
    const itemsByCode = new Map(dcState.items.map((it) => [it.code, it]));
    const scopedHist = dcState.activeCategory
      ? dcState.history.filter((h) => {
          const linked = itemsByCode.get(h.product_code);
          return linked && getItemCategory(linked) === dcState.activeCategory;
        }).length
      : dcState.history.length;
    setText('dc-tab-missing-cnt', String(scopedMiss));
    setText('dc-tab-displayed-cnt', String(scopedDisp));
    setText('dc-tab-all-cnt', String(scoped.length));
    setText('dc-tab-history-cnt', String(scopedHist));

    // Category dropdown + quick chips + active summary
    const catSel = $('dc-category-select');
    if (catSel) {
      const opts = [`<option value="">Tất cả loại (${c.total})</option>`].concat(
        dcState.categories.map((cat) =>
          `<option value="${escapeHtml(cat.name)}" ${dcState.activeCategory === cat.name ? 'selected' : ''}>${escapeHtml(cat.name)} (${cat.displayed}/${cat.total})</option>`
        )
      );
      catSel.innerHTML = opts.join('');
    }
    const chipsWrap = $('dc-category-chips');
    if (chipsWrap) {
      if (!dcState.categories.length) {
        chipsWrap.innerHTML = '';
      } else {
        const allBtn = `<button type="button" class="dc-cat-chip ${!dcState.activeCategory ? 'active' : ''}" data-cat="">Tất cả <span>${c.total}</span></button>`;
        const catBtns = dcState.categories.map((cat) => {
          const doneCls = cat.displayed >= cat.total && cat.total > 0 ? ' is-done' : '';
          return `<button type="button" class="dc-cat-chip ${dcState.activeCategory === cat.name ? 'active' : ''}${doneCls}" data-cat="${escapeHtml(cat.name)}">${escapeHtml(cat.name)} <span>${cat.displayed}/${cat.total}</span></button>`;
        });
        chipsWrap.innerHTML = allBtn + catBtns.join('');
      }
    }
    const sumEl = $('dc-category-summary');
    if (sumEl) {
      if (!dcState.activeCategory) {
        sumEl.classList.add('hidden');
        sumEl.innerHTML = '';
      } else {
        const catObj = dcState.categories.find((x) => x.name === dcState.activeCategory);
        const catPct = catObj && catObj.total > 0 ? ((catObj.displayed * 100) / catObj.total).toFixed(1) : '0.0';
        sumEl.classList.remove('hidden');
        sumEl.innerHTML = `<span>📂 Đang lọc: <b>${escapeHtml(dcState.activeCategory)}</b> • Đã TB: <b>${catObj?.displayed || 0}/${catObj?.total || 0}</b> (${catPct}%) • Còn thiếu: <b>${catObj?.missing || 0}</b></span><button type="button" class="dc-cat-clear" id="btn-dc-clear-cat">✕ Xem tất cả</button>`;
      }
    }

    document.querySelectorAll('.dc-tab-btn').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.tab === dcState.activeTab);
    });
  }

  function renderBatchAdminBar() {
    const toggleBtn = $('btn-dc-toggle-upload');
    if (toggleBtn) {
      toggleBtn.classList.toggle('hidden', !dcState.canManage);
      toggleBtn.textContent = dcState.uploadPanelOpen ? '✕ Đóng' : '📂 Nhập Excel';
    }
    const card = $('dc-admin-card');
    if (card) card.classList.toggle('hidden', !dcState.canManage || !dcState.uploadPanelOpen);
    const hasBatch = Boolean(dcState.activeBatch);
    $('btn-dc-reset-scans')?.classList.toggle('hidden', !hasBatch || !dcState.canManage);
    $('btn-dc-delete-batch')?.classList.toggle('hidden', !hasBatch || !dcState.canManage);
  }

  function renderTable() {
    const wrap = $('dc-list-wrap');
    if (!wrap) return;

    if (dcState.loading) {
      wrap.innerHTML = '<div class="empty-state">⏳ Đang tải danh sách kiểm tra hàng trưng bày...</div>';
      return;
    }

    if (!dcState.activeBatch) {
      wrap.innerHTML = `<div class="empty-state">Chưa có file tồn kho kiểm tra nào.${dcState.canManage ? '<br/>Admin / Quản trị viên hãy chọn file Excel ở khung phía trên để bắt đầu.' : '<br/>Vui lòng chờ Admin / Quản trị viên tải file tồn kho lên hệ thống.'}</div>`;
      return;
    }

    const qNorm = normSearchStr(dcState.search || '');
    const itemsByCode = new Map(dcState.items.map((it) => [it.code, it]));

    if (dcState.activeTab === 'history') {
      const hist = dcState.history.filter((h) => {
        const linked = itemsByCode.get(h.product_code);
        const catName = linked ? getItemCategory(linked) : '';
        if (dcState.activeCategory && catName !== dcState.activeCategory) return false;
        if (!qNorm) return true;
        const imeiTxt = linked ? getItemImeis(linked).join(' ') : '';
        return normSearchStr(`${h.product_code} ${h.product_name} ${catName} ${imeiTxt} ${h.actor_name} ${h.raw_qr} ${h.note}`).includes(qNorm);
      });
      if (!hist.length) {
        wrap.innerHTML = '<div class="empty-state">Chưa có lịch sử quét nào.</div>';
        return;
      }
      wrap.innerHTML = hist
        .map((h) => {
          const meta = h.status === 'displayed'
            ? { cls: 'ok', label: '✅ Đã đủ TB' }
            : h.status === 'partial'
              ? { cls: 'dup', label: '🟡 Quét 1 phần' }
              : h.status === 'duplicate'
                ? { cls: 'dup', label: '🔁 Quét trùng' }
                : h.status === 'unchecked'
                  ? { cls: 'mute', label: '↩️ Bỏ / -1' }
                  : { cls: 'err', label: '⚠️ Ngoài file' };
          const linked = itemsByCode.get(h.product_code);
          const imeis = linked ? getItemImeis(linked) : [];
          const catName = linked ? getItemCategory(linked) : '';
          return `
            <div class="dc-row dc-hist-row">
              <div class="dc-row-main">
                <div class="dc-row-top">
                  <span class="dc-code">${escapeHtml(h.product_code)}</span>
                  ${catName ? `<span class="dc-cat-pill">${escapeHtml(catName)}</span>` : ''}
                  <span class="dc-badge ${meta.cls}">${meta.label}</span>
                  <span class="dc-time">${escapeHtml(fmtTimeVN(h.created_at))}</span>
                </div>
                <div class="dc-name">${escapeHtml(h.product_name || 'Mã không có trong file tồn kho')}</div>
                ${imeis.length ? `<div class="dc-imei-line">IMEI_1: <span>${escapeHtml(imeis.join(' • '))}</span></div>` : ''}
                <div class="dc-meta">Thực hiện: <b>${escapeHtml(h.actor_name || '-')}</b>${h.note ? ` • ${escapeHtml(h.note)}` : ''}${h.raw_qr && h.raw_qr !== h.product_code ? ` • QR: ${escapeHtml(h.raw_qr.slice(0, 48))}` : ''}</div>
              </div>
            </div>`;
        })
        .join('');
      return;
    }

    let rows = getCategoryFilteredItems();
    if (dcState.activeTab === 'missing') rows = rows.filter((i) => !i.displayed);
    else if (dcState.activeTab === 'displayed') rows = rows.filter((i) => i.displayed);

    if (qNorm) {
      rows = rows.filter((i) => normSearchStr(`${i.code} ${i.name} ${getItemCategory(i)} ${getItemImeis(i).join(' ')}`).includes(qNorm));
    }

    if (!rows.length) {
      wrap.innerHTML = dcState.activeTab === 'missing'
        ? '<div class="empty-state">🎉 Tuyệt vời! Không còn mã nào chưa trưng bày khớp bộ lọc.</div>'
        : '<div class="empty-state">Chưa có sản phẩm nào phù hợp.</div>';
      return;
    }

    const cap = 250;
    const sliced = rows.slice(0, cap);
    const html = sliced
      .map((it) => {
        const qty = Math.max(1, Number(it.qty || 1));
        const sq = Number(it.scanned_qty || (it.displayed ? qty : 0));
        const isFull = sq >= qty;
        const isPartial = sq > 0 && sq < qty;
        const rowCls = isFull ? 'is-displayed' : isPartial ? 'is-partial' : 'is-missing';
        const badgeCls = isFull ? 'ok' : isPartial ? 'dup' : 'err';
        const badgeTxt = isFull
          ? (qty > 1 ? `✓ ${sq}/${qty} Đủ` : '✓ Đã TB')
          : isPartial
            ? `🟡 ${sq}/${qty} • Thiếu ${qty - sq}`
            : (qty > 1 ? `✕ 0/${qty} Chưa TB` : '✕ Chưa TB');
        const actionsHtml = isFull
          ? `<button type="button" class="btn btn-ghost btn-xs dc-toggle-btn" data-code="${escapeHtml(it.code)}" data-action="${qty > 1 ? 'decrement' : 'uncheck'}" title="${qty > 1 ? 'Giảm 1 cái' : 'Bỏ đánh dấu'}">${qty > 1 ? '−1' : '↩️'}</button>`
          : isPartial
            ? `<div style="display:flex;gap:4px">
                 <button type="button" class="btn btn-ghost btn-xs dc-toggle-btn" data-code="${escapeHtml(it.code)}" data-action="decrement" title="Giảm 1 cái">−1</button>
                 <button type="button" class="btn btn-primary btn-xs dc-toggle-btn" data-code="${escapeHtml(it.code)}" data-action="manual_check" title="Xác nhận thêm 1 cái">+1</button>
               </div>`
            : `<button type="button" class="btn btn-primary btn-xs dc-toggle-btn" data-code="${escapeHtml(it.code)}" data-action="manual_check" title="Đánh dấu đã trưng bày">${qty > 1 ? '+1' : '✓'}</button>`;
        return `
        <div class="dc-row ${rowCls}">
          <div class="dc-row-main">
            <div class="dc-row-top">
              <span class="dc-code">${escapeHtml(it.code)}</span>
              <span class="dc-cat-pill">${escapeHtml(getItemCategory(it))}</span>
              <span class="dc-qty">SL: ${escapeHtml(String(qty))}</span>
              <span class="dc-badge ${badgeCls}">${badgeTxt}</span>
            </div>
            <div class="dc-name">${escapeHtml(it.name)}</div>
            ${(() => { const ims = getItemImeis(it); return ims.length ? `<div class="dc-imei-line">IMEI_1: <span>${escapeHtml(ims.join(' • '))}</span></div>` : ''; })()}
            ${sq > 0 ? `<div class="dc-meta">Quét bởi: <b>${escapeHtml(it.scanned_by_name || '-')}</b> • ${escapeHtml(fmtTimeVN(it.scanned_at))}${it.note ? ` • ${escapeHtml(it.note)}` : ''}</div>` : ''}
          </div>
          <div class="dc-row-actions">${actionsHtml}</div>
        </div>`;
      })
      .join('');

    const moreHint = rows.length > cap
      ? `<div class="muted" style="text-align:center;padding:10px;font-size:0.82rem">Đang hiện ${cap}/${rows.length} dòng đầu — dùng ô tìm kiếm hoặc Xuất Excel để xem toàn bộ.</div>`
      : '';

    wrap.innerHTML = html + moreHint;
  }

  /* ==================== EVENT BINDINGS ==================== */

  function bindEvents() {
    $('dc-file-input')?.addEventListener('change', async (e) => {
      const file = e.target.files?.[0];
      if (!file) return;
      try {
        const buf = await file.arrayBuffer();
        const parsed = parseInventoryWorkbook(buf, file.name);
        dcState.parsedUpload = { ...parsed, filename: file.name };
        const prev = $('dc-upload-preview');
        if (prev) {
          const imeiTxt = parsed.imeiCount > 0 ? ` • ${parsed.imeiCount} IMEI_1` : '';
          prev.textContent = `✅ Đã đọc "${file.name}" (sheet ${parsed.sheetName}): ${parsed.items.length} mã SP${imeiTxt} • Tổng SL ${parsed.totalQty}`;
          prev.classList.remove('hidden');
        }
        const titleInp = $('dc-batch-title');
        if (titleInp && !titleInp.value.trim()) {
          titleInp.value = file.name.replace(/\.(xlsx?|csv)$/i, '');
        }
      } catch (err) {
        dcState.parsedUpload = null;
        showToast(err.message || 'Không đọc được file Excel.', true);
      }
    });

    $('btn-dc-toggle-upload')?.addEventListener('click', () => {
      dcState.uploadPanelOpen = !dcState.uploadPanelOpen;
      renderBatchAdminBar();
    });

    $('btn-dc-upload-save')?.addEventListener('click', uploadParsedBatch);

    $('dc-batch-select')?.addEventListener('change', (e) => {
      const id = Number(e.target.value || 0);
      if (id > 0) loadDisplayCheck(id);
    });

    $('btn-dc-refresh')?.addEventListener('click', () => loadDisplayCheck(dcState.activeBatch?.id));

    $('btn-dc-open-scanner')?.addEventListener('click', openScannerModal);
    $('btn-dc-close-scanner')?.addEventListener('click', closeScannerModal);
    $('dc-scanner-backdrop')?.addEventListener('click', closeScannerModal);
    $('btn-dc-torch')?.addEventListener('click', toggleTorch);

    $('dc-photo-qr-input')?.addEventListener('change', (e) => {
      const f = e.target.files?.[0];
      if (f) decodePhotoFileForQr(f);
      e.target.value = '';
    });

    $('btn-dc-manual-check')?.addEventListener('click', async () => {
      const inp = $('dc-manual-code');
      const val = (inp?.value || '').trim();
      if (!val) return;
      const res = await submitScanCode(val, 'scan', false);
      applyScanResultToBanner($('dc-last-scan-result'), res, val);
      if (inp) inp.value = '';
    });

    $('dc-manual-code')?.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') {
        e.preventDefault();
        $('btn-dc-manual-check')?.click();
      }
    });

    $('btn-dc-modal-manual-check')?.addEventListener('click', async () => {
      const inp = $('dc-modal-manual-code');
      const val = (inp?.value || '').trim();
      if (!val) return;
      const res = await submitScanCode(val, 'scan', true);
      handleScanFeedbackBanner(res, val);
      if (inp) inp.value = '';
    });

    $('dc-search-input')?.addEventListener('input', (e) => {
      dcState.search = e.target.value || '';
      renderTable();
    });

    $('dc-category-select')?.addEventListener('change', (e) => {
      dcState.activeCategory = e.target.value || '';
      renderHeaderAndStats();
      renderTable();
    });

    $('dc-category-chips')?.addEventListener('click', (e) => {
      const btn = e.target.closest('.dc-cat-chip');
      if (!btn) return;
      dcState.activeCategory = btn.dataset.cat || '';
      renderHeaderAndStats();
      renderTable();
      // Keep active chip scrolled nicely into view
      try { btn.scrollIntoView({ behavior: 'smooth', inline: 'center', block: 'nearest' }); } catch {}
    });

    $('dc-category-summary')?.addEventListener('click', (e) => {
      if (e.target.closest('#btn-dc-clear-cat')) {
        dcState.activeCategory = '';
        renderHeaderAndStats();
        renderTable();
      }
    });

    document.querySelectorAll('.dc-tab-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        dcState.activeTab = btn.dataset.tab || 'missing';
        renderHeaderAndStats();
        renderTable();
      });
    });

    $('dc-list-wrap')?.addEventListener('click', async (e) => {
      const btn = e.target.closest('.dc-toggle-btn');
      if (!btn) return;
      const code = btn.dataset.code;
      const action = btn.dataset.action;
      if (!code || !action) return;
      await submitScanCode(code, action, false);
    });

    // Export Excel buttons
    $('btn-dc-exp-xlsx-all')?.addEventListener('click', () => exportExcel('all'));
    $('btn-dc-exp-xlsx-missing')?.addEventListener('click', () => exportExcel('missing'));
    $('btn-dc-exp-xlsx-displayed')?.addEventListener('click', () => exportExcel('displayed'));
    $('btn-dc-exp-xlsx-history')?.addEventListener('click', () => exportExcel('history'));

    // Export PNG buttons (open paginated preview modal with selectable rows/image)
    $('btn-dc-exp-img-missing')?.addEventListener('click', () => openImageExportModal('missing'));
    $('btn-dc-exp-img-displayed')?.addEventListener('click', () => openImageExportModal('displayed'));
    $('btn-dc-exp-img-all')?.addEventListener('click', () => openImageExportModal('all'));

    $('dc-img-rows-select')?.addEventListener('change', (e) => {
      dcState.imgRowsPerPage = Number(e.target.value || 50);
    });
    $('dc-modal-rows-select')?.addEventListener('change', async (e) => {
      dcState.imgRowsPerPage = Number(e.target.value || 50);
      if ($('dc-img-rows-select')) $('dc-img-rows-select').value = String(dcState.imgRowsPerPage);
      dcState.imgCurrentPage = 1;
      await refreshImageExportModalPreview();
    });
    $('btn-dc-img-prev')?.addEventListener('click', async () => {
      if (dcState.imgCurrentPage > 1) {
        dcState.imgCurrentPage -= 1;
        await refreshImageExportModalPreview();
      }
    });
    $('btn-dc-img-next')?.addEventListener('click', async () => {
      dcState.imgCurrentPage += 1;
      await refreshImageExportModalPreview();
    });
    $('btn-dc-img-dl-one')?.addEventListener('click', () => {
      if (dcState.imgCurrentBlob) {
        triggerBlobDownload(dcState.imgCurrentBlob, dcState.imgCurrentFilename);
        showToast(`💾 Đã tải ${dcState.imgCurrentFilename}`);
      }
    });
    $('btn-dc-img-dl-all')?.addEventListener('click', downloadAllExportImages);
    $('btn-dc-img-share')?.addEventListener('click', shareCurrentExportImage);
    $('btn-dc-img-exp-close')?.addEventListener('click', closeImageExportModal);
    $('dc-img-export-backdrop')?.addEventListener('click', closeImageExportModal);

    // Admin actions
    $('btn-dc-reset-scans')?.addEventListener('click', async () => {
      if (!dcState.activeBatch?.id) return;
      if (!confirm(`Xóa toàn bộ lịch sử quét của đợt "${dcState.activeBatch.title}" để kiểm tra lại từ đầu?`)) return;
      try {
        await apiFetch('/api/display-check', {
          method: 'PATCH',
          body: JSON.stringify({ action: 'reset_scans', batch_id: dcState.activeBatch.id }),
        });
        showToast('Đã đặt lại lượt quét về 0.');
        await loadDisplayCheck(dcState.activeBatch.id);
      } catch (err) {
        showToast(err.message || 'Lỗi đặt lại dữ liệu.', true);
      }
    });

    $('btn-dc-delete-batch')?.addEventListener('click', async () => {
      if (!dcState.activeBatch?.id) return;
      if (!confirm(`Xóa hẳn file tồn kho "${dcState.activeBatch.title}" và toàn bộ lịch sử quét?`)) return;
      try {
        await apiFetch(`/api/display-check?id=${encodeURIComponent(dcState.activeBatch.id)}`, {
          method: 'DELETE',
        });
        showToast('Đã xóa đợt kiểm tra.');
        await loadDisplayCheck();
      } catch (err) {
        showToast(err.message || 'Lỗi xóa đợt kiểm tra.', true);
      }
    });
  }

  let eventsBound = false;
  window.DMX275DisplayCheck = {
    async openView() {
      if (!eventsBound) {
        bindEvents();
        eventsBound = true;
      }
      await loadDisplayCheck(dcState.activeBatch?.id);
    },
    closeScanner: closeScannerModal,
  };
})();
