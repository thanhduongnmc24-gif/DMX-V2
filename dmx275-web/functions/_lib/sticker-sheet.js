/**
 * Bộ phân tích Google Sheets Bảng giá Event cho DMX275 In Sticker.
 * Hỗ trợ:
 *  - Kiểm tra an toàn URL Google Sheets (chống SSRF).
 *  - Tự động phát hiện danh sách tất cả các tab (sheet) qua /htmlview.
 *  - Phân tích CSV RFC-4180 đa dòng (ô có dấu xuống dòng bên trong ngoặc kép).
 *  - Nhận diện thông minh nhiều dạng bảng trong cùng 1 Google Sheet:
 *      + Bảng tiêu chuẩn (Mã sản phẩm / Mã sp / MSP / Code + Tên sản phẩm + Giá gốc + Giá Event)
 *      + Nhiều bảng nằm ngang cạnh nhau (VD: Gia dụng, Phụ Kiện, hoặc lưới 4 cột Event)
 *      + Nhiều bảng xếp dọc trong cùng 1 tab (VD: Điện lạnh gồm Máy lạnh + Tủ lạnh + Máy giặt)
 *      + Bảng mô tả giá sốc dạng chữ (VD: "Sản phẩm kéo traffic và Giá sốc" có giá nằm trong cột mô tả bên trái Mã SP)
 */

const MAX_AUTO_TABS = 16;

export function parseGoogleSheetUrl(rawUrl) {
  const input = String(rawUrl || '').trim();
  if (!input) {
    return { valid: false, error: 'Vui lòng nhập đường link Google Sheets.' };
  }
  let parsedUrl;
  try {
    parsedUrl = new URL(input);
  } catch {
    return { valid: false, error: 'Đường link không đúng định dạng URL.' };
  }
  if (parsedUrl.protocol !== 'https:' || parsedUrl.hostname !== 'docs.google.com') {
    return {
      valid: false,
      error: 'Chỉ chấp nhận đường link Google Sheets (https://docs.google.com/spreadsheets/d/...).',
    };
  }
  const m = parsedUrl.pathname.match(/\/spreadsheets\/d\/([A-Za-z0-9_-]{15,120})/);
  if (!m) {
    return {
      valid: false,
      error: 'Không tìm thấy mã bảng tính Google Sheets trong đường link.',
    };
  }
  const spreadsheetId = m[1];
  let gid = parsedUrl.searchParams.get('gid') || '';
  if (!gid && parsedUrl.hash) {
    const hm = parsedUrl.hash.match(/gid=(\d+)/);
    if (hm) gid = hm[1];
  }
  if (gid && !/^\d+$/.test(gid)) gid = '';

  const canonicalUrl = gid
    ? `https://docs.google.com/spreadsheets/d/${spreadsheetId}/edit?gid=${gid}#gid=${gid}`
    : `https://docs.google.com/spreadsheets/d/${spreadsheetId}/edit`;

  return {
    valid: true,
    spreadsheetId,
    gid: gid || '',
    canonicalUrl,
  };
}

export function normHeaderText(str) {
  return String(str || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/đ/g, 'd')
    .replace(/Đ/g, 'D')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}

export function parseCsvRows(csvText) {
  const text = String(csvText || '').replace(/^\uFEFF/, '');
  const rows = [];
  let row = [];
  let field = '';
  let inQuotes = false;

  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    if (inQuotes) {
      if (ch === '"') {
        if (text[i + 1] === '"') {
          field += '"';
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field += ch;
      }
    } else if (ch === '"') {
      inQuotes = true;
    } else if (ch === ',') {
      row.push(field);
      field = '';
    } else if (ch === '\r') {
      if (text[i + 1] === '\n') i++;
      row.push(field);
      rows.push(row);
      row = [];
      field = '';
    } else if (ch === '\n') {
      row.push(field);
      rows.push(row);
      row = [];
      field = '';
    } else {
      field += ch;
    }
  }
  if (field.length > 0 || row.length > 0) {
    row.push(field);
    rows.push(row);
  }
  return rows;
}

export function parsePriceVnd(raw) {
  if (typeof raw === 'number' && Number.isFinite(raw)) {
    return raw > 0 ? Math.round(raw) : 0;
  }
  const s = String(raw || '').trim();
  if (!s) return 0;

  // Bỏ qua chuỗi tỷ lệ % thuần túy (VD: "30%", "10%")
  if (/^\s*\d+(?:[.,]\d+)?\s*%\s*$/.test(s)) return 0;

  // Dạng rút gọn K (VD: "49K", "190k", "1.190K")
  const kMatch = s.match(/^\s*(\d+(?:[.,]\d+)?)\s*k\b/i);
  if (kMatch) {
    const num = Number(kMatch[1].replace(/\./g, '').replace(',', '.'));
    if (Number.isFinite(num) && num > 0) return Math.round(num * 1000);
  }

  // Số thuần / số có dấu phân cách nghìn (. hoặc ,) kèm đ/vnđ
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

export function extractPricesFromPromoText(rawText, productName = '') {
  const s = String(rawText || '').trim();
  if (!s) return { price: 0, isFree: false };

  const norm = normHeaderText(s);
  if (/\bmien phi\b|\bfree\b|\b0\s*d\b/.test(norm)) {
    return { price: 0, isFree: true };
  }

  // Tìm tất cả số tiền dạng 10.000đ, 550.000đ, 1,190,000đ, 10,990,000đ, 190K
  const matches = [];
  const regex = /(\d{1,3}(?:[.,]\d{3})+)\s*(?:đ|d|vnđ|vnd)?|(\d{2,4})\s*k\b/gi;
  let m;
  while ((m = regex.exec(s)) !== null) {
    let val = 0;
    if (m[1]) {
      val = Number(m[1].replace(/[.,]/g, ''));
    } else if (m[2]) {
      val = Number(m[2]) * 1000;
    }
    if (val >= 1000 && val <= 500000000) {
      matches.push({ val, index: m.index });
    }
  }

  if (matches.length === 0) return { price: 0, isFree: false };
  if (matches.length === 1) return { price: matches[0].val, isFree: false };

  // Nếu có nhiều mức giá trong cùng 1 ô gộp (VD: "Nồi lẩu giá sốc 550.000đ hoặc Nồi áp suất 1,190,000đ")
  // ghép đoạn văn bản trước mỗi giá với tên sản phẩm để chọn đúng giá tương ứng
  const normProd = normHeaderText(productName);
  if (normProd) {
    let bestScore = -1;
    let bestPrice = matches[0].val;
    for (let i = 0; i < matches.length; i++) {
      const start = i === 0 ? 0 : matches[i - 1].index;
      const seg = normHeaderText(s.slice(start, matches[i].index));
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

export function cleanProductCode(raw) {
  const s = String(raw || '').trim();
  if (!s) return '';
  // Cho phép mã số ERP có dấu chấm ngăn cách (VD: 163.346.000.848 -> 163346000848)
  const stripped = s.replace(/\.0$/, '').replace(/[\s.]+/g, '').toUpperCase();
  if (/^[0-9A-Z_-]{5,24}$/.test(stripped) && /\d{4,}/.test(stripped)) {
    return stripped;
  }
  return '';
}

export function cleanDisplayProductName(raw) {
  return String(raw || '')
    .replace(/\r?\n+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function unescapeJsString(raw) {
  return String(raw || '')
    .replace(/\\u([0-9a-fA-F]{4})/g, (_, hex) => String.fromCharCode(parseInt(hex, 16)))
    .replace(/\\x([0-9a-fA-F]{2})/g, (_, hex) => String.fromCharCode(parseInt(hex, 16)))
    .replace(/\\"/g, '"')
    .replace(/\\'/g, "'")
    .replace(/\\\//g, '/')
    .replace(/\\\\/g, '\\')
    .trim();
}

export function extractTabsFromHtmlView(html) {
  const text = String(html || '');
  const tabs = [];
  const seen = new Set();
  const re = /items\.push\(\{name:\s*"((?:\\.|[^"\\])*)"[^}]*?gid:\s*"(\d+)"/g;
  let m;
  while ((m = re.exec(text)) !== null) {
    const gid = m[2];
    const name = unescapeJsString(m[1]);
    if (!gid || seen.has(gid)) continue;
    seen.add(gid);
    tabs.push({ gid, name: name || `Sheet ${gid}` });
  }
  return tabs;
}

function isCodeHeader(h) {
  return (
    h === 'msp' ||
    h === 'code' ||
    h === 'ma sp' ||
    h === 'ma san pham' ||
    /^ma\s*(sp|san\s*pham)\b/.test(h) ||
    h === 'barcode'
  );
}

function isNameHeader(h) {
  return h === 'ten sp' || h === 'ten san pham' || /^ten\s*(sp|san\s*pham)\b/.test(h);
}

function detectHeaderBlocksInRow(row, rowIdx) {
  const norms = row.map(normHeaderText);
  const codeCols = [];
  for (let c = 0; c < norms.length; c++) {
    if (isCodeHeader(norms[c])) {
      // Kiểm tra tên sản phẩm gần kề (thường ở c + 1 hoặc c + 2)
      let nameCol = -1;
      for (let d = 1; d <= 2; d++) {
        if (c + d < norms.length && isNameHeader(norms[c + d])) {
          nameCol = c + d;
          break;
        }
      }
      if (nameCol !== -1) {
        codeCols.push({ codeCol: c, nameCol });
      }
    }
  }
  if (codeCols.length === 0) return [];

  const blocks = [];
  for (let bIdx = 0; bIdx < codeCols.length; bIdx++) {
    const { codeCol, nameCol } = codeCols[bIdx];
    const prevCode = bIdx > 0 ? codeCols[bIdx - 1].codeCol : -1;
    const nextCode = bIdx + 1 < codeCols.length ? codeCols[bIdx + 1].codeCol : norms.length;

    // Xác định phạm vi cột thuộc block này
    const startCol = bIdx === 0 ? Math.max(0, codeCol - 3) : Math.max(prevCode + 2, codeCol - 3, 0);
    // Dừng trước cột group/loại KM của block kế tiếp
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
      headerTitle: '',
      hasPriceCols: false,
    };

    // Tìm các cột bên trái codeCol (nhóm hàng, loại KM, loại SP, cột mô tả giá sốc)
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

    // Tìm các cột bên phải nameCol (giá gốc, giá KM, giá Event, % giảm, ghi chú)
    for (let c = nameCol + 1; c < endCol; c++) {
      const h = norms[c];
      if (!h) continue;
      if (
        (h.includes('gia') && (h.includes('event') || h.includes('sau cung') || h.includes('giam') || h.includes('soc'))) ||
        h === 'gia ban event'
      ) {
        if (block.eventPriceCol === -1) {
          block.eventPriceCol = c;
          block.headerTitle = String(row[c] || '').replace(/\r?\n+/g, ' ').trim();
        }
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
        h.includes('ghi chu') ||
        h === 'note' ||
        h.includes('luu y') ||
        h.includes('huong xu ly') ||
        h.includes('loai tru')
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

export function parseEventSheetTab(csvText, tabMeta = { gid: '0', name: 'Bảng giá Event' }) {
  const rows = parseCsvRows(csvText);
  const tabGid = String(tabMeta.gid || '0');
  const tabName = String(tabMeta.name || 'Bảng giá Event').trim();

  // 1. Tìm tất cả các dòng tiêu đề bảng (có thể xuất hiện nhiều lần theo chiều dọc như tab Điện lạnh)
  // Bỏ qua các bảng phụ "DANH SÁCH SẢN PHẨM LOẠI TRỪ" (không có cột giá) để không cắt ngang bảng giá bên cạnh (VD: Gia dụng)
  const rawHeaderBlocks = [];
  for (let r = 0; r < rows.length; r++) {
    const blocks = detectHeaderBlocksInRow(rows[r], r).filter((b) => {
      if (b.hasPriceCols) return true;
      const prevRowText = r > 0 ? normHeaderText((rows[r - 1] || []).join(' ')) : '';
      return !prevRowText.includes('loai tru');
    });
    if (blocks.length > 0) {
      const pricedBlocks = blocks.filter((b) => b.hasPriceCols);
      const chosen = pricedBlocks.length > 0 ? pricedBlocks : blocks;
      for (const b of chosen) rawHeaderBlocks.push(b);
    }
  }

  // Thu thập ghi chú chính sách ở phần đầu sheet (trước bảng đầu tiên)
  const firstHeaderRow = rawHeaderBlocks.length > 0 ? rawHeaderBlocks[0].headerRow : rows.length;
  const notices = [];
  const seenNotice = new Set();
  for (let r = 0; r < Math.min(firstHeaderRow, 12); r++) {
    const line = rows[r]
      .map((cell) => String(cell || '').replace(/\r?\n+/g, ' · ').trim())
      .filter(Boolean)
      .join(' — ');
    if (line.length >= 12 && !seenNotice.has(line)) {
      seenNotice.add(line);
      notices.push(line.slice(0, 320));
    }
  }

  if (rawHeaderBlocks.length === 0) {
    return {
      gid: tabGid,
      name: tabName,
      notices,
      items: [],
      priced_count: 0,
    };
  }

  const items = [];
  const dedupeMap = new Map();

  for (let bIdx = 0; bIdx < rawHeaderBlocks.length; bIdx++) {
    const block = rawHeaderBlocks[bIdx];
    const startHeaderRow = block.headerRow;

    // Chỉ kết thúc block khi gặp 1 header block mới trùng vùng cột (codeCol nằm trong [startCol, endCol))
    let nextHeaderRow = rows.length;
    for (let j = bIdx + 1; j < rawHeaderBlocks.length; j++) {
      const other = rawHeaderBlocks[j];
      if (other.headerRow > startHeaderRow && other.codeCol >= block.startCol && other.codeCol < block.endCol) {
        nextHeaderRow = other.headerRow;
        break;
      }
    }

    // Trích phụ đề section ngay phía trên dòng header nếu tab có nhiều bảng dọc (VD: Tủ lạnh / Máy lạnh)
    let sectionHint = '';
    if (startHeaderRow > 0) {
      for (let back = startHeaderRow - 1; back >= Math.max(0, startHeaderRow - 3); back--) {
        const txt = rows[back].map((c) => String(c || '').trim()).filter(Boolean).join(' ');
        if (txt.length >= 6) {
          const normTxt = normHeaderText(txt);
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

      const maSP = cleanProductCode(row[block.codeCol]);
      const tenSP = cleanDisplayProductName(row[block.nameCol]);
      if (!maSP || !tenSP) continue;

      let giaGoc = block.origPriceCol !== -1 ? parsePriceVnd(row[block.origPriceCol]) : 0;
      const giaKM = block.kmPriceCol !== -1 ? parsePriceVnd(row[block.kmPriceCol]) : 0;
      const rawEventCell = block.eventPriceCol !== -1 ? String(row[block.eventPriceCol] || '').trim() : '';
      let giaEvent = rawEventCell ? parsePriceVnd(rawEventCell) : 0;
      let giaEventText = '';
      let isFree = false;

      // Trường hợp sheet "Sản phẩm kéo traffic và Giá sốc": giá nằm trong cột mô tả (promoDescCol)
      if (!giaEvent && block.promoDescCol !== -1) {
        const descSource = String(row[block.promoDescCol] || '').trim() || lastPromoDesc;
        if (descSource) {
          const extracted = extractPricesFromPromoText(descSource, tenSP);
          if (extracted.isFree) {
            isFree = true;
            giaEventText = 'Miễn phí (0đ)';
          } else if (extracted.price > 0) {
            giaEvent = extracted.price;
          }
        }
      }

      // Nếu cột Giá Event là chữ (VD: "ST tư vấn giá, KM...")
      if (!giaEvent && !isFree && rawEventCell && !/^[-–—0\s]*$/.test(rawEventCell)) {
        giaEventText = rawEventCell.replace(/\r?\n+/g, ' ').trim();
      }

      // Nếu có cột % giảm thêm mà không có cột giá Event (VD: khối phải tab Phụ Kiện)
      const pctText = block.pctCol !== -1 ? String(row[block.pctCol] || '').replace(/\r?\n+/g, ' ').trim() : '';
      if (!giaEvent && !giaEventText && pctText && pctText.includes('%')) {
        giaEventText = `Giảm thêm ${pctText}`;
      }

      // Nếu không có giá gốc nhưng có giá KM hệ thống -> dùng giá KM làm giá gốc so sánh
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

      const nhomHang = lastGroup || sectionHint || lastPromoType || tabName;
      const loaiKM = lastPromoType || '';

      const item = {
        id: `${tabGid}:${maSP}`,
        tabGid,
        tabName,
        loaiKM,
        nhomHang,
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
        // Ưu tiên bản ghi có giá Event > 0 hơn bản ghi không có giá
        if (prev.giaEvent <= 0 && item.giaEvent > 0) {
          Object.assign(prev, item);
        } else if (prev.giaGoc <= 0 && item.giaGoc > 0) {
          prev.giaGoc = item.giaGoc;
        }
      }
    }
  }

  const pricedCount = items.filter((it) => it.giaEvent > 0 || it.isFree).length;
  return {
    gid: tabGid,
    name: tabName,
    notices,
    items,
    priced_count: pricedCount,
  };
}

export async function fetchGoogleSheetEventData(sheetUrl, options = {}) {
  const fetchFn = options.fetchFn || fetch;
  const parsed = parseGoogleSheetUrl(sheetUrl);
  if (!parsed.valid) {
    throw new Error(parsed.error);
  }

  const { spreadsheetId, gid: urlGid } = parsed;
  const requestedGid = String(options.gid || '').trim();

  // 1. Lấy danh sách toàn bộ tab từ htmlview
  let discoveredTabs = [];
  try {
    const htmlRes = await fetchFn(
      `https://docs.google.com/spreadsheets/d/${spreadsheetId}/htmlview`,
      {
        headers: {
          'User-Agent': 'Mozilla/5.0 (compatible; DMX275-StickerBot/1.0)',
          Accept: 'text/html,application/xhtml+xml',
        },
        redirect: 'follow',
      }
    );
    if (htmlRes.ok) {
      const html = await htmlRes.text();
      discoveredTabs = extractTabsFromHtmlView(html);
    }
  } catch {
    // Bỏ qua nếu htmlview không khả dụng, fallback xuống gid mặc định
  }

  if (discoveredTabs.length === 0) {
    discoveredTabs = [{ gid: urlGid || '0', name: 'Bảng giá Event' }];
  }

  // Xác định các tab cần tải CSV
  let tabsToFetch = discoveredTabs;
  if (requestedGid && requestedGid !== 'ALL') {
    const found = discoveredTabs.find((t) => t.gid === requestedGid);
    tabsToFetch = found ? [found] : [{ gid: requestedGid, name: `Sheet ${requestedGid}` }];
  } else if (discoveredTabs.length > MAX_AUTO_TABS) {
    // Ưu tiên tab trong URL lên đầu, giới hạn tối đa MAX_AUTO_TABS để phản hồi nhanh
    const primary = discoveredTabs.find((t) => t.gid === urlGid);
    const rest = discoveredTabs.filter((t) => t.gid !== urlGid);
    tabsToFetch = primary ? [primary, ...rest.slice(0, MAX_AUTO_TABS - 1)] : discoveredTabs.slice(0, MAX_AUTO_TABS);
  }

  const fetchedResults = await Promise.all(
    tabsToFetch.map(async (tab) => {
      const csvUrl = `https://docs.google.com/spreadsheets/d/${spreadsheetId}/export?format=csv&gid=${encodeURIComponent(tab.gid)}`;
      try {
        const res = await fetchFn(csvUrl, {
          headers: {
            'User-Agent': 'Mozilla/5.0 (compatible; DMX275-StickerBot/1.0)',
            Accept: 'text/csv,text/plain,*/*',
          },
          redirect: 'follow',
        });
        if (!res.ok) {
          return {
            gid: tab.gid,
            name: tab.name,
            notices: [],
            items: [],
            priced_count: 0,
            error: `HTTP ${res.status}`,
          };
        }
        const csvText = await res.text();
        // Kiểm tra xem Google có trả về trang đăng nhập HTML thay vì CSV không
        if (/^\s*<!doctype html|^\s*<html/i.test(csvText)) {
          return {
            gid: tab.gid,
            name: tab.name,
            notices: [],
            items: [],
            priced_count: 0,
            error: 'Google Sheet chưa bật chia sẻ công khai (Bất kỳ ai có đường liên kết đều xem được).',
          };
        }
        return parseEventSheetTab(csvText, tab);
      } catch (err) {
        return {
          gid: tab.gid,
          name: tab.name,
          notices: [],
          items: [],
          priced_count: 0,
          error: err.message || 'Lỗi kết nối Google Sheets',
        };
      }
    })
  );

  // Kiểm tra nếu tất cả tab đều bị lỗi quyền truy cập
  const privateErr = fetchedResults.find((r) => r.error && r.error.includes('chia sẻ công khai'));
  if (privateErr && fetchedResults.every((r) => r.items.length === 0)) {
    throw new Error(privateErr.error);
  }

  const byGid = new Map(fetchedResults.map((r) => [r.gid, r]));
  const tabsSummary = discoveredTabs.map((t) => {
    const parsedTab = byGid.get(t.gid);
    return {
      gid: t.gid,
      name: t.name,
      loaded: Boolean(parsedTab),
      count: parsedTab ? parsedTab.items.length : 0,
      priced_count: parsedTab ? parsedTab.priced_count : 0,
      notices: parsedTab ? parsedTab.notices : [],
      error: parsedTab?.error || '',
    };
  });

  const allItems = [];
  for (const res of fetchedResults) {
    for (const item of res.items) {
      allItems.push(item);
    }
  }

  return {
    spreadsheet_id: spreadsheetId,
    sheet_url: parsed.canonicalUrl,
    default_gid: urlGid || discoveredTabs[0]?.gid || '0',
    tabs: tabsSummary,
    items: allItems,
    fetched_at: Date.now(),
  };
}
