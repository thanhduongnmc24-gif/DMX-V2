import { DEFAULT_TENANT_ID } from './tenant.js';

const schemaCache = new WeakMap();

export async function ensureDisplayCheckSchema(env) {
  if (!env?.DB) return;
  if (schemaCache.get(env.DB)) return;

  const stmts = [
    `CREATE TABLE IF NOT EXISTS display_check_batches (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      title TEXT NOT NULL,
      source_filename TEXT NOT NULL DEFAULT '',
      total_items INTEGER NOT NULL DEFAULT 0,
      total_qty INTEGER NOT NULL DEFAULT 0,
      items_json TEXT NOT NULL DEFAULT '[]',
      is_active INTEGER NOT NULL DEFAULT 1,
      uploaded_by INTEGER,
      uploaded_by_name TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS display_check_records (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      batch_id INTEGER NOT NULL,
      product_code TEXT NOT NULL,
      product_name TEXT NOT NULL DEFAULT '',
      raw_qr TEXT NOT NULL DEFAULT '',
      scanned_qty INTEGER NOT NULL DEFAULT 1,
      scanned_by INTEGER,
      scanned_by_name TEXT NOT NULL DEFAULT '',
      scanned_at INTEGER NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      UNIQUE(tenant_id, batch_id, product_code)
    )`,
    `CREATE TABLE IF NOT EXISTS display_check_history (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT '${DEFAULT_TENANT_ID}',
      batch_id INTEGER NOT NULL,
      product_code TEXT NOT NULL,
      product_name TEXT NOT NULL DEFAULT '',
      raw_qr TEXT NOT NULL DEFAULT '',
      status TEXT NOT NULL DEFAULT 'displayed',
      actor_id INTEGER,
      actor_name TEXT NOT NULL DEFAULT '',
      note TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL
    )`,
    'CREATE INDEX IF NOT EXISTS idx_dc_batches_tenant ON display_check_batches(tenant_id, is_active DESC, created_at DESC)',
    'CREATE INDEX IF NOT EXISTS idx_dc_records_batch ON display_check_records(tenant_id, batch_id)',
    'CREATE INDEX IF NOT EXISTS idx_dc_history_batch ON display_check_history(tenant_id, batch_id, created_at DESC, id DESC)',
  ];

  for (const sql of stmts) {
    await env.DB.prepare(sql).run().catch(() => {});
  }
  // Safe zero-downtime column upgrade for existing D1 tables
  try {
    const { results: cols } = await env.DB.prepare('PRAGMA table_info(display_check_records)').all();
    const names = new Set((cols || []).map((c) => c.name));
    if (names.size > 0 && !names.has('scanned_qty')) {
      await env.DB.prepare('ALTER TABLE display_check_records ADD COLUMN scanned_qty INTEGER NOT NULL DEFAULT 1').run().catch(() => {});
    }
  } catch {
    // ignore on minimal mock DB
  }
  schemaCache.set(env.DB, true);
}

export function normalizeHeaderVi(raw) {
  return String(raw || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/đ/g, 'd')
    .replace(/Đ/g, 'd')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

export function normalizeProductCode(raw) {
  let s = String(raw ?? '').trim();
  if (!s) return '';
  // Handle Excel float formatting like "4844153000240.0"
  if (/^\d+\.0+$/.test(s)) {
    s = s.replace(/\.0+$/, '');
  }
  // Remove internal whitespace around pure digits
  if (/^[\d\s]+$/.test(s)) {
    s = s.replace(/\s+/g, '');
  }
  return s.toUpperCase().slice(0, 64);
}

export function normalizeImei(raw) {
  let s = String(raw ?? '').replace(/\s+/g, ' ').trim();
  if (!s) return '';
  // Handle Excel float formatting like "351120228107885.0"
  if (/^\d+\.0+$/.test(s)) {
    s = s.replace(/\.0+$/, '');
  }
  return s.slice(0, 100);
}

function normalizeImeiKey(raw) {
  return normalizeImei(raw).toUpperCase();
}

function normalizeImeiCompact(raw) {
  return normalizeImei(raw).toUpperCase().replace(/[^A-Z0-9]/g, '');
}

export function getItemImeis(item) {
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

export function classifyDisplayCategory(code, name, groupRaw = '', deptRaw = '') {
  const n = normalizeHeaderVi(name);
  const g = normalizeHeaderVi(groupRaw);
  const d = normalizeHeaderVi(deptRaw);
  const c = String(code || '').replace(/^0+/, '');

  // Priority 1: Specific product types (handles "Mô hình máy lạnh", "Mô hình bình nước nóng", "Mô hình máy lọc nước" cleanly)
  if (/\b(may lanh|dieu hoa nhiet do|may dieu hoa)\b/.test(n)) return 'Máy lạnh';
  if (/\b(binh nuoc nong|may tam nong|may nuoc nong)\b/.test(n) && !/\b(nuoc nong lanh|loc nuoc|binh thuy)\b/.test(n)) return 'Máy nước nóng';
  if (g.includes('loi loc') || /\b(loi loc|loi ro|loi kangaroo|loi sunhouse|loi karofi|loi so \d|bo tien xu ly nuoc|bo loi|coc loc dau nguon)\b/.test(n) || /^1394?169|^1394169/.test(c)) return 'Lõi lọc nước';
  if (g.includes('loc nuoc') || g.includes('may nuoc nong lanh') || /\b(loc nuoc|may nuoc nong lanh|cay nuoc nong lanh)\b/.test(n) || /^111(4171|4172|4150|4899|4280)/.test(c)) return 'Máy lọc nước';

  // ICT / Mobile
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

  // Major appliances
  if (g.includes('tivi') || /^3041094/.test(c) || (/\b(tivi|tv led|google tv|smart tv|qled|oled|tv \d)\b/.test(n) && !/\bkhung vien\b/.test(n))) return 'Tivi';
  if (g.includes('tu lanh') || /^175(51097|1097)/.test(c) || /\btu lanh\b/.test(n)) return 'Tủ lạnh';
  if (g.includes('tu dong') || g.includes('tu mat') || /^175(5893|5894|0893|0894|6421)/.test(c) || /\b(tu dong|tu mat)\b/.test(n)) return 'Tủ đông / Tủ mát';
  if (g.includes('may rua chen') || /^175(63859|3859)/.test(c) || /\b(may rua chen|may rua bat)\b/.test(n)) return 'Máy rửa chén';
  if (g.includes('may giat') || /^175(61099|1099)/.test(c) || /\bmay giat\b/.test(n)) return 'Máy giặt';
  if (g.includes('may say long ngang') || /^175(63659|3659)/.test(c) || /\bmay say (long ngang|bom nhiet|ngung tu|thong hoi|quan ao)\b/.test(n) || (/\bmay say\b/.test(n) && !/\b(say toc|say chen|say thuc pham)\b/.test(n))) return 'Máy sấy';

  // Audio
  if (g.includes('loa ') || g.includes('dan may') || /^304(0?880|0?875)|^16(1031|4779)|^764?1351/.test(c) || /\b(loa |loa$|micro|amply|soundbar|partybox)\b/.test(n)) return 'Loa / Âm thanh';

  // Kitchen appliances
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

  // Home care & climate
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

  // Lighting, bike, accessories
  if (g.includes('den ') || /^167060|^4844139/.test(c) || /\b(den duong|den pha|den ban|den sac|den bat muoi|den nang luong|den pin|den led|den treo|den op tran)\b/.test(n)) return 'Đèn';
  if (g.includes('xe dap') || /^131(44741|44742|4741|4742)/.test(c) || /\bxe dap\b/.test(n)) return 'Xe đạp';
  if (g.includes('o cam') || /^4844152|^16(4659|4900)|^233419|^103(43185|3185|47399|7399)/.test(c) || /\b(o cam|vot muoi|ban phim|bao da|day deo|bo lau nha|thung rac|phu kien|but cam ung|apple pencil|khung vien|day tin hieu|cap quang)\b/.test(n)) return 'Phụ kiện / Tiện ích';

  if (d.includes('dien gia dung')) return 'Gia dụng khác';
  if (d.includes('phu kien')) return 'Phụ kiện / Tiện ích';
  return 'Khác';
}

/**
 * Parse raw inventory items from uploaded Excel/CSV objects OR 2D rows array.
 * Handles formats like `TỒN_KHO_76.xlsx` (Mã sản phẩm, Tên sản phẩm, IMEI_1, Nhóm hàng, Ngành hàng, Số lượng) cleanly.
 */
export function normalizeInventoryItems(inputItems) {
  if (!Array.isArray(inputItems)) return [];
  const map = new Map();
  for (const raw of inputItems) {
    if (!raw || typeof raw !== 'object') continue;
    const code = normalizeProductCode(raw.code ?? raw.ma_sp ?? raw['Mã sản phẩm'] ?? '');
    if (!code) continue;
    const name = String(raw.name ?? raw.ten_sp ?? raw['Tên sản phẩm'] ?? '').replace(/\s+/g, ' ').trim();
    const rawQty = Number(String(raw.qty ?? raw.so_luong ?? raw['Số lượng'] ?? 1).replace(/,/g, '.'));
    const qty = Number.isFinite(rawQty) && rawQty >= 0 ? rawQty : 1;
    const incomingImeis = getItemImeis(raw);
    const rawCat = String(raw.cat ?? raw.category ?? '').replace(/\s+/g, ' ').trim().slice(0, 48);
    const rawGroup = String(raw.nhom_hang ?? raw.group ?? raw['Nhóm hàng'] ?? '').replace(/\s+/g, ' ').trim();
    const rawDept = String(raw.nganh_hang ?? raw.dept ?? raw['Ngành hàng'] ?? '').replace(/\s+/g, ' ').trim();
    const cat = rawCat || classifyDisplayCategory(code, name || code, rawGroup, rawDept);

    if (map.has(code)) {
      const existing = map.get(code);
      existing.qty += qty;
      if (!existing.name && name) existing.name = name;
      if ((!existing.cat || existing.cat === 'Khác') && cat && cat !== 'Khác') existing.cat = cat;
      if (incomingImeis.length) {
        const seen = new Set(existing.imeis.map((v) => v.toUpperCase()));
        for (const im of incomingImeis) {
          const k = im.toUpperCase();
          if (!seen.has(k)) {
            seen.add(k);
            existing.imeis.push(im);
          }
        }
      }
    } else {
      map.set(code, { code, name: name || code, qty, cat, imeis: [...incomingImeis] });
    }
  }
  return Array.from(map.values()).map((it) => {
    const out = { code: it.code, name: it.name, qty: it.qty };
    if (it.cat && it.cat !== 'Khác') out.cat = it.cat;
    if (it.imeis && it.imeis.length > 0) out.imeis = it.imeis;
    return out;
  });
}

function findImeiInRawQr(rawUpper, rawCompact, itemImeis) {
  if (!itemImeis || !itemImeis.length) return '';
  for (const im of itemImeis) {
    const k = normalizeImeiKey(im);
    if (k && k.length >= 4 && rawUpper.includes(k)) return im;
  }
  if (rawCompact.length >= 6) {
    for (const im of itemImeis) {
      const ck = normalizeImeiCompact(im);
      if (ck && ck.length >= 6 && rawCompact.includes(ck)) return im;
    }
  }
  return '';
}

/**
 * Smart QR / barcode matcher for ĐMX yellow price tags & device IMEI_1 labels.
 * Matches exact product code, exact IMEI_1, stripped leading zeros, embedded 8-20 digit codes,
 * URL query params, or alphanumeric-compact IMEI_1.
 */
export function matchScannedCode(rawQr, itemsByCode) {
  const raw = String(rawQr || '').trim();
  if (!raw) return { matched: false, code: '', item: null, matchedBy: null, matchedImei: '' };

  const rawUpper = normalizeImeiKey(raw);
  const rawCompact = normalizeImeiCompact(raw);

  const candidates = [];
  const push = (val) => {
    const c = normalizeProductCode(val);
    if (c && !candidates.includes(c)) candidates.push(c);
  };

  push(raw);

  // If QR is a URL or structured string, extract numeric product codes (ĐMX barcodes are usually 12-13 digits)
  const digitRuns = raw.match(/\d{8,20}/g) || [];
  for (const d of digitRuns) push(d);

  // Also check whitespace / delimiter separated tokens
  for (const tok of raw.split(/[\s,;:|/?&=]+/)) {
    if (tok.length >= 6) push(tok);
  }

  // 1. Exact product code match (direct candidate)
  for (const cand of candidates) {
    if (itemsByCode.has(cand)) {
      const hit = itemsByCode.get(cand);
      const matchedImei = findImeiInRawQr(rawUpper, rawCompact, getItemImeis(hit));
      return { matched: true, code: cand, item: hit, matchedBy: 'code', matchedImei };
    }
  }

  // 2. Build IMEI_1 lookup (exact uppercase & compact alphanumeric for chars like '/', '-', '%', spaces)
  const imeiExactMap = new Map();
  const imeiCompactMap = new Map();
  for (const [k, v] of itemsByCode.entries()) {
    const imeis = getItemImeis(v);
    for (const im of imeis) {
      const ek = normalizeImeiKey(im);
      if (ek && !imeiExactMap.has(ek)) imeiExactMap.set(ek, { code: k, item: v, imei: im });
      const ck = normalizeImeiCompact(im);
      if (ck && ck.length >= 6 && !imeiCompactMap.has(ck)) imeiCompactMap.set(ck, { code: k, item: v, imei: im });
    }
  }

  const imeiCandidates = [rawUpper, ...raw.split(/[\s,;:|?&=\r\n]+/).map((t) => normalizeImeiKey(t)).filter((t) => t.length >= 5)];
  for (const cand of imeiCandidates) {
    if (imeiExactMap.has(cand)) {
      const hit = imeiExactMap.get(cand);
      return { matched: true, code: hit.code, item: hit.item, matchedBy: 'imei', matchedImei: hit.imei };
    }
  }

  // 3. Fallback: product code ignoring leading zeros for pure-digit codes
  const normalizedNoZero = new Map();
  for (const [k, v] of itemsByCode.entries()) {
    if (/^\d+$/.test(k)) {
      normalizedNoZero.set(k.replace(/^0+/, '') || '0', v);
    }
  }
  for (const cand of candidates) {
    if (/^\d+$/.test(cand)) {
      const key = cand.replace(/^0+/, '') || '0';
      if (normalizedNoZero.has(key)) {
        const hit = normalizedNoZero.get(key);
        const matchedImei = findImeiInRawQr(rawUpper, rawCompact, getItemImeis(hit));
        return { matched: true, code: hit.code, item: hit, matchedBy: 'code', matchedImei };
      }
    }
  }

  // 4. Fallback: compact alphanumeric IMEI_1 match (handles '-', '/', '%', spaces differences)
  if (rawCompact.length >= 6 && imeiCompactMap.has(rawCompact)) {
    const hit = imeiCompactMap.get(rawCompact);
    return { matched: true, code: hit.code, item: hit.item, matchedBy: 'imei', matchedImei: hit.imei };
  }
  for (const tok of raw.split(/[\s,;:|?&=\r\n]+/)) {
    const ct = normalizeImeiCompact(tok);
    if (ct.length >= 6 && imeiCompactMap.has(ct)) {
      const hit = imeiCompactMap.get(ct);
      return { matched: true, code: hit.code, item: hit.item, matchedBy: 'imei', matchedImei: hit.imei };
    }
  }
  for (const d of digitRuns) {
    if (d.length >= 8 && imeiCompactMap.has(d)) {
      const hit = imeiCompactMap.get(d);
      return { matched: true, code: hit.code, item: hit.item, matchedBy: 'imei', matchedImei: hit.imei };
    }
  }

  // Fallback display code when unmatched
  const preferred = digitRuns.sort((a, b) => Math.abs(a.length - 13) - Math.abs(b.length - 13))[0] || candidates[0] || raw.slice(0, 64);
  return { matched: false, code: normalizeProductCode(preferred) || raw.slice(0, 64), item: null, matchedBy: null, matchedImei: '' };
}

export function safeParseItemsJson(raw) {
  try {
    const arr = JSON.parse(String(raw || '[]'));
    return Array.isArray(arr) ? arr : [];
  } catch {
    return [];
  }
}

export function isManagerOrAdminUser(user) {
  return Boolean(user && (user.role === 'admin' || user.role === 'manager'));
}
