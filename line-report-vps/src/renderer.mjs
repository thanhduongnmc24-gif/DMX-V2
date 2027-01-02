import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { Resvg } from "@resvg/resvg-js";
import sharp from "sharp";

const __rendererDir = dirname(fileURLToPath(import.meta.url));
let cachedDmxLogoDataUri = null;
function getDmxLogoDataUri() {
  if (cachedDmxLogoDataUri !== null) return cachedDmxLogoDataUri;
  try {
    const p = join(__rendererDir, "..", "assets", "logo-dmx.png");
    if (existsSync(p)) {
      cachedDmxLogoDataUri = `data:image/png;base64,${readFileSync(p).toString("base64")}`;
      return cachedDmxLogoDataUri;
    }
  } catch {
    // fallback empty
  }
  cachedDmxLogoDataUri = "";
  return cachedDmxLogoDataUri;
}

export const CORE_REPORT_TYPES = [
  "luyke_du_kien",
  "doanhthu_thidua_luyke",
  "doanhthu_thidua_realtime",
  "xep_hang_nv_luyke",
  "xep_hang_nv_realtime",
  "bieu_do_realtime_thang",
  "bieu_do_suc_khoe_nv",
];

const TYPE_ALIAS = {
  tongquan: "luyke_du_kien",
  doanhthu: "luyke_du_kien",
  luyke: "doanhthu_thidua_luyke",
  thidua: "doanhthu_thidua_luyke",
  realtime: "doanhthu_thidua_realtime",
  nhanvien: "xep_hang_nv_luyke",
  nvrealtime: "xep_hang_nv_realtime",
  bieudo: "bieu_do_realtime_thang",
  bieudorealtime: "bieu_do_realtime_thang",
  suckhoe: "bieu_do_suc_khoe_nv",
};

const TITLE_MAP = {
  luyke_du_kien: "DOANH THU & THI ĐUA LŨY KẾ (% DỰ KIẾN)",
  doanhthu_thidua_luyke: "DOANH THU & THI ĐUA LŨY KẾ",
  doanhthu_thidua_realtime: "DOANH THU & THI ĐUA REALTIME",
  xep_hang_nv_luyke: "XẾP HẠNG NHÂN VIÊN LŨY KẾ",
  xep_hang_nv_realtime: "DOANH THU NHÂN VIÊN REALTIME",
  bieu_do_realtime_thang: "BIỂU ĐỒ REALTIME THÁNG",
  bieu_do_suc_khoe_nv: "BÁO CÁO SỨC KHỎE ĐỘI NGŨ",
  cac_event_dang_chay: "CÁC EVENT ĐANG DIỄN RA",
  cac_nhom_theo_doi: "CÁC NHÓM THEO DÕI ĐANG DIỄN RA",
};

// --- Font discovery (Linux VPS Noto Sans / DejaVu Sans, Windows Segoe UI / Arial) ---
let cachedFonts = null;
function resolveFontConfig() {
  if (cachedFonts) return cachedFonts;
  const groups = [
    {
      family: "Noto Sans",
      files: [
        "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
        "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
        "/usr/share/fonts/truetype/noto/NotoSans-SemiBold.ttf",
        "/usr/share/fonts/truetype/noto/NotoSans-Medium.ttf",
      ],
    },
    {
      family: "DejaVu Sans",
      files: [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
      ],
    },
    {
      family: "Segoe UI",
      files: [
        "C:\\Windows\\Fonts\\segoeui.ttf",
        "C:\\Windows\\Fonts\\segoeuib.ttf",
        "C:\\Windows\\Fonts\\seguisb.ttf",
      ],
    },
    {
      family: "Arial",
      files: [
        "C:\\Windows\\Fonts\\arial.ttf",
        "C:\\Windows\\Fonts\\arialbd.ttf",
      ],
    },
  ];
  for (const g of groups) {
    const found = g.files.filter((p) => existsSync(p));
    if (found.length > 0) {
      cachedFonts = { family: g.family, files: found };
      return cachedFonts;
    }
  }
  cachedFonts = { family: "sans-serif", files: [] };
  return cachedFonts;
}

// --- Helpers ---
function str(v, fb = "") {
  return typeof v === "string" ? v : fb;
}
function num(v) {
  const n = typeof v === "number" ? v : Number(v);
  return Number.isFinite(n) ? n : 0;
}
function obj(v) {
  return v && typeof v === "object" && !Array.isArray(v) ? v : {};
}
function arr(v) {
  return Array.isArray(v) ? v.filter((x) => x && typeof x === "object") : [];
}
function fmtNum(v, maxFrac = 2) {
  const n = num(v);
  return new Intl.NumberFormat("vi-VN", {
    minimumFractionDigits: 0,
    maximumFractionDigits: maxFrac,
  }).format(n);
}
function fmtInt(v) {
  return new Intl.NumberFormat("vi-VN", { maximumFractionDigits: 0 }).format(Math.round(num(v)));
}
function fmtPct(v, maxFrac = 1) {
  return `${fmtNum(v, maxFrac)}%`;
}
function fmtDateVN(khoaNgay) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(khoaNgay || ""));
  return m ? `${m[3]}/${m[2]}/${m[1]}` : String(khoaNgay || "");
}
function fmtUpdatedVN(raw) {
  const s = String(raw || "").trim();
  if (!s) return "";
  if (/^\d{2}:\d{2}/.test(s) || s.includes("/")) return s;
  const d = new Date(s);
  if (Number.isNaN(d.getTime())) return s.slice(0, 16);
  const parts = new Intl.DateTimeFormat("vi-VN", {
    timeZone: "Asia/Ho_Chi_Minh",
    hour: "2-digit",
    minute: "2-digit",
    day: "2-digit",
    month: "2-digit",
    hourCycle: "h23",
  }).formatToParts(d);
  const g = (t) => parts.find((p) => p.type === t)?.value || "";
  return `${g("hour")}:${g("minute")} ${g("day")}/${g("month")}`;
}
function esc(text) {
  return String(text ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}
function trunc(text, maxChars) {
  const s = String(text || "").replace(/\s+/g, " ").trim();
  if (s.length <= maxChars) return s;
  return `${s.slice(0, Math.max(1, maxChars - 1))}…`;
}
function wrapLines(text, maxChars, maxLines = 2) {
  const words = String(text || "").replace(/\s+/g, " ").trim().split(" ").filter(Boolean);
  if (!words.length) return [""];
  const lines = [];
  let cur = "";
  for (const w of words) {
    const next = cur ? `${cur} ${w}` : w;
    if (next.length <= maxChars) {
      cur = next;
    } else {
      if (cur) lines.push(cur);
      cur = w.length > maxChars ? `${w.slice(0, maxChars - 1)}…` : w;
      if (lines.length >= maxLines - 1) break;
    }
  }
  if (cur && lines.length < maxLines) lines.push(cur);
  if (lines.length === maxLines && words.join(" ").length > lines.join(" ").length) {
    lines[maxLines - 1] = trunc(lines[maxLines - 1], maxChars);
  }
  return lines;
}
function escapeRegExp(s) {
  return String(s).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}
function apDungLocCumTu(tenGoc, caiDat) {
  const raw = str(tenGoc).trim();
  if (!raw) return "";
  const dsLoc = Array.isArray(caiDat?.danhSachCumTuLocBo) ? caiDat.danhSachCumTuLocBo : [];
  if (!dsLoc.length) return raw;
  let s = raw;
  for (const cumTu of dsLoc) {
    const sach = str(cumTu).trim();
    if (!sach) continue;
    s = s.replace(new RegExp(escapeRegExp(sach), "gi"), "");
  }
  s = s
    .replace(/^[\s|¦\-–—−•◦○●⊕⊖/\\.:;,…]+/, "")
    .replace(/[\s|¦\-–—−•◦○●⊕⊖/\\.:;,…]+$/, "")
    .replace(/\|\s*\|+/g, "|")
    .replace(/\s+/g, " ")
    .trim();
  return s || raw;
}
function tenHienThiMon(item, caiDat) {
  const goc = str(item?.tenNganhHangGoc).trim();
  const hienTai = str(item?.tenNganhHang).trim();
  if (goc) return apDungLocCumTu(goc, caiDat);
  return apDungLocCumTu(hienTai, caiDat) || hienTai;
}
function khoaSoSanhThuan(value) {
  return str(value)
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "D")
    .toUpperCase()
    .replace(/[^A-Z0-9]/g, "");
}
function khoaMonThiDua(value, caiDat = null) {
  const daLoc = caiDat ? apDungLocCumTu(value, caiDat) : str(value);
  return khoaSoSanhThuan(daLoc);
}
function mergeMonValueMap(prev, next) {
  if (!prev) return { ...next };
  const merged = { ...prev };
  for (const [k, v] of Object.entries(next)) {
    if (merged[k] === undefined || num(merged[k]) === 0) {
      merged[k] = v;
    }
  }
  return merged;
}
function tokenizeSubjectWords(s) {
  return str(s)
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "D")
    .toUpperCase()
    .replace(/^T\s*\d{1,2}\s*[-–—−]+\s*/, "")
    .replace(/[^A-Z0-9]+/g, " ")
    .trim()
    .split(" ")
    .filter((w) => w.length >= 2);
}

function resolveBangThiDuaMon(bangThiDuaTheoKhoa, bangThiDuaNormEntries, exactMatchedKeys, ten, tenGoc, kRaw, kLoc, kTenField) {
  const exact =
    (kRaw && bangThiDuaTheoKhoa.get(kRaw)) ||
    (kLoc && bangThiDuaTheoKhoa.get(kLoc)) ||
    (kTenField && bangThiDuaTheoKhoa.get(kTenField)) ||
    bangThiDuaTheoKhoa.get(tenGoc) ||
    bangThiDuaTheoKhoa.get(ten);
  if (exact) return exact;
  for (const needle of [kLoc, kRaw, kTenField]) {
    if (!needle || needle.length < 14) continue;
    const candidates = bangThiDuaNormEntries.filter(
      ([ck]) => !exactMatchedKeys.has(ck) && ck.length >= 14 && (ck.startsWith(needle) || needle.startsWith(ck))
    );
    if (candidates.length === 1) return candidates[0][1];
  }
  // Fallback: token-subset & multi-item overlap matching cho các tên môn bị rút gọn/đổi thứ tự trong ma trận NV
  // (VD: "TU LANH TU MAT" <-> "T12 - Tủ lạnh, Tủ đông, Tủ mát", hoặc "TU LANH TU DONG" <-> "TU LANH TU MAT")
  const BRAND_QUALIFIERS = new Set(["SAMSUNG", "TCL", "OPPO", "VIVO", "REALME", "HOME", "CREDIT", "NCC", "ANDROID", "APPLE", "IPHONE", "IPAD", "MACBOOK"]);
  const targetTokens = new Set(tokenizeSubjectWords(ten || tenGoc));
  if (targetTokens.size >= 2) {
    const subsetMatches = [];
    for (const [ck, val, rawKey] of bangThiDuaNormEntries) {
      if (exactMatchedKeys.has(ck)) continue;
      const candTokens = new Set(tokenizeSubjectWords(rawKey || ck));
      if (candTokens.size < 2) continue;
      // Không khớp nếu một bên có nhãn thương hiệu đặc thù mà bên kia không có (tránh "Điện tử" khớp "DIEN TU SAMSUNG")
      const brandConflict = [...BRAND_QUALIFIERS].some((b) => candTokens.has(b) !== targetTokens.has(b));
      if (brandConflict) continue;
      const candInTarget = candTokens.size >= 3 && [...candTokens].every((t) => targetTokens.has(t));
      const targetInCand = targetTokens.size >= 3 && [...targetTokens].every((t) => candTokens.has(t));
      const shared = [...candTokens].filter((t) => targetTokens.has(t)).length;
      const union = new Set([...candTokens, ...targetTokens]).size;
      const jaccard = union > 0 ? shared / union : 0;
      if (candInTarget || targetInCand || (shared >= 2 && jaccard >= 0.45)) {
        subsetMatches.push({ ck, val, score: (candInTarget || targetInCand ? 10 : 0) + shared + jaccard });
      }
    }
    if (subsetMatches.length === 1) return subsetMatches[0].val;
    if (subsetMatches.length > 1) {
      subsetMatches.sort((a, b) => b.score - a.score);
      if (subsetMatches[0].score > subsetMatches[1].score + 0.01) return subsetMatches[0].val;
    }
  }
  return {};
}
const KHOA_KHONG_CHON_MON_NAO = "__KHONG_CHON_MON_NAO__";

const DEFAULT_NHOM_MON = [
  { id: "nhom_ce", ten: "NHÓM CE – ĐIỆN MÁY", maMau: "xanh_duong" },
  { id: "nhom_ict", ten: "NHÓM ICT – ĐIỆN THOẠI, PHỤ KIỆN", maMau: "vang_cam" },
  { id: "nhom_dv", ten: "NHÓM DỊCH VỤ", maMau: "xanh_la" },
];

const GROUP_COLOR_PALETTE = {
  xanh_duong: {
    header: "#0D2B6B",
    rowBg: "#E8F1FD",
    border: "#BFD9F7",
    lightBg: "#F0F7FF",
    bar: "#CCE0FD",
    text: "#0F3073",
  },
  vang_cam: {
    header: "#FFD43B",
    headerText: "#0F172A",
    rowBg: "#FDF6E3",
    border: "#F2D99E",
    lightBg: "#FFFAED",
    bar: "#FCE894",
    text: "#9E5E05",
  },
  xanh_la: {
    header: "#17784D",
    rowBg: "#E8F7EE",
    border: "#B8E3C9",
    lightBg: "#EDFAF2",
    bar: "#C4EDD4",
    text: "#146640",
  },
  tim: {
    header: "#6D28D9",
    rowBg: "#F3EEFF",
    border: "#D1C2FA",
    lightBg: "#F7F2FF",
    bar: "#DBCFFC",
    text: "#5C21B5",
  },
  do_san_ho: {
    header: "#B91C1C",
    rowBg: "#FEF2F2",
    border: "#F5C2C2",
    lightBg: "#FFF5F5",
    bar: "#FCCCCC",
    text: "#991C1C",
  },
  xanh_ngoc: {
    header: "#0F766E",
    rowBg: "#E6F8F6",
    border: "#ADE3DE",
    lightBg: "#EDFAFA",
    bar: "#BAEBDF",
    text: "#125E59",
  },
  xam: {
    header: "#475569",
    rowBg: "#F1F5F9",
    border: "#D1DBE8",
    lightBg: "#F7FAFC",
    bar: "#DBE3ED",
    text: "#334054",
  },
};

function getGroupPalette(maMau) {
  const key = str(maMau).trim().toLowerCase();
  return GROUP_COLOR_PALETTE[key] || GROUP_COLOR_PALETTE.xam;
}

/**
 * Port chính xác 100% từ Swift `KhoDuLieu.taoKhoaLienMachKhongThang` & `chuanHoaKhoaLienMachThiDua`
 * để khớp tuyệt đối với khóa lưu trong `phanNhomMonThiDua`, `monThiDuaDanhDauSao`, `monThiDuaTheoDoi*`.
 */
function khoaLienMachThiDua(ten) {
  let s = str(ten)
    .replace(/\n/g, " ")
    .replace(/_/g, " ")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "D")
    .toUpperCase()
    .replace(/^[^A-Z0-9]+/, "")
    .trim();

  if (!s) return "";

  // Cắt tiền tố tháng ở đầu ("T12 -", "4 * T11 -", "11 T11 -", "711 -")
  s = s.replace(/^.{0,10}?(?:T|7|1|I|L)\s*(?:1[0-2]|[1-9]|I1|1I)\s*[-–—−]+\s*/, "").trim();
  for (let i = 0; i < 4; i += 1) {
    const m = /^([^-–—−]{1,12})[-–—−]+\s*/.exec(s);
    if (!m) break;
    const truoc = m[1].replace(/[-–—−\s]+$/, "").trim();
    if (/^(?:[A-Z0-9]{1,3}\s+)?[T71IL0-9\s]{1,8}$/.test(truoc)) {
      s = s.slice(m[0].length).trim();
    } else {
      break;
    }
  }
  s = s.replace(/^(?:T\d{1,2}|711|111|I11|1I1|11)\s+/, "").trim();

  let boHauTo = s
    .replace(/\bNHOM\s*(?:CE|DV|ICT|1CT|LCT|0V|BV)\b/g, " ")
    .replace(/DUNG\s*NGUYEN\s*THANH/g, " ")
    .replace(/NGUYEN\s*THANH/g, " ")
    .replace(/DUNG\s*NGUYEN/g, " ")
    .replace(/\b(54453|5445|4453|453|544)\b/g, " ")
    .replace(/CHAY\s*THEO\s*THUONG\s*HIEU/g, " ")
    .replace(/\s*(?:\(\s*#?\d+\s*\)|#\d+)\s*$/, "")
    .replace(/\s*\(\s*(DTLK|SLLK|DTRT|SLRT|DT|SL|5L|0T|OT|SI|ST|PR|PRT|PT|OR|OX|SE|RI|BT|07|D7|DI|DL|SV|S1|51|DY|D1|OI)\s*\)\s*$/, "")
    .replace(/(?:\s+|\s*[|¦_]\s*)\b(DTLK|SLLK|DTRT|SLRT|DT|SL|5L|0T|OT|SI|ST|PR|PRT|PT|OR|OX|SE|RI|BT|07|D7|DI|DL|SV|S1|51|DY|D1|OI)\b\s*$/, "");

  const laBaoHiem = boHauTo.includes("BAO HIEM") || boHauTo.includes("BAOHIEM");
  if (laBaoHiem) {
    boHauTo = boHauTo
      .replace(/THO 1CT/g, "THO ICT")
      .replace(/THO LCT/g, "THO ICT")
      .replace(/THO OMX/g, "THO DMX")
      .replace(/THO BMX/g, "THO DMX")
      .replace(/THO 0MX/g, "THO DMX");
  } else if (!boHauTo.includes("THO ICT") && !boHauTo.includes("THO 1CT") && !boHauTo.includes("THO LCT")) {
    boHauTo = boHauTo.replace(/\s+\b(CE|ICT|1CT|LCT|LER|DV|BV|OV|0V|MDA|SDA|GD)\b\s*$/, "");
  } else {
    boHauTo = boHauTo.replace(/THO 1CT/g, "THO ICT").replace(/THO LCT/g, "THO ICT");
  }
  boHauTo = boHauTo.replace(/\s+\b(?:11|I1|1I|T11)\b\s*$/, "");
  let ketQua = boHauTo.replace(/[^A-Z0-9]/g, "");
  if (ketQua === "DIENTUY" || ketQua === "DIENTU0T" || ketQua === "DIENTUOT" || ketQua === "DIENTUDT") ketQua = "DIENTU";
  else if (ketQua === "SIMOMX" || ketQua === "SIMBMX" || ketQua === "SIM0MX" || ketQua === "SIMDMXSL") ketQua = "SIMDMX";
  else if (ketQua === "5IM" || ketQua === "S1M" || ketQua === "SIMSL" || ketQua === "SIM5L") ketQua = "SIM";
  else if (ketQua === "VASSL" || ketQua === "VAS5L" || ketQua === "VA5SL") ketQua = "VAS";
  else if (ketQua === "NAPRUTSL" || ketQua === "NAPRUT5L") ketQua = "NAPRUT";
  else if (ketQua === "MAYNUOCNONGSL" || ketQua === "MAYNUOCNONG5L") ketQua = "MAYNUOCNONG";

  return ketQua || khoaSoSanhThuan(ten);
}

function resolveKieuHienThi(caiDat) {
  const raw = caiDat?.kieuHienThi;
  if (raw === 1 || raw === "1" || raw === "theGon") return "theGon";
  if (raw === 2 || raw === "2" || raw === "bangTienDoNhom") return "bangTienDoNhom";
  return "bangChiTiet";
}

function resolveKieuSapXep(caiDat) {
  const n = Number(caiDat?.kieuSapXepThiDua);
  return Number.isInteger(n) && n >= 0 && n <= 4 ? n : 0;
}

function phanTramTarget(caiDat, realtime) {
  const raw = num(caiDat[realtime ? "phanTramTargetRealtime" : "phanTramTargetLuyKe"]) || 100;
  return Math.min(200, Math.max(50, raw));
}
function locMonTheoDoi(items, caiDat, realtime) {
  const key = realtime ? "monThiDuaTheoDoiRealtime" : "monThiDuaTheoDoiLuyKe";
  const rawList = Array.isArray(caiDat[key]) ? caiDat[key] : [];
  if (!rawList.length) return items;
  if (rawList.includes(KHOA_KHONG_CHON_MON_NAO)) return [];
  const set = new Set();
  for (const k of rawList) {
    const kLM = khoaLienMachThiDua(k);
    const kRaw = khoaSoSanhThuan(k);
    const kLoc = khoaMonThiDua(k, caiDat);
    if (kLM) set.add(kLM);
    if (kRaw) set.add(kRaw);
    if (kLoc) set.add(kLoc);
  }
  if (!set.size) return items;
  return items.filter((item) => {
    const goc = str(item.tenNganhHangGoc).trim();
    const ten = tenHienThiMon(item, caiDat);
    return (
      set.has(khoaLienMachThiDua(goc || item.tenNganhHang)) ||
      set.has(khoaLienMachThiDua(ten)) ||
      set.has(khoaSoSanhThuan(goc)) ||
      set.has(khoaMonThiDua(goc, caiDat)) ||
      set.has(khoaSoSanhThuan(ten)) ||
      set.has(khoaMonThiDua(item.tenNganhHang, caiDat))
    );
  });
}
function calcPct(done, target, origPct) {
  const o = num(origPct);
  if (o !== 0) return o;
  return target > 0 ? (done / target) * 100 : 0;
}
function daysInMonth(khoaNgay) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(khoaNgay || ""));
  if (!m) return { year: 2026, month: 12, day: 1, totalDays: 31 };
  const year = Number(m[1]);
  const month = Number(m[2]);
  const day = Number(m[3]);
  const totalDays = new Date(year, month, 0).getDate();
  return { year, month, day, totalDays };
}

export function normalizeReportType(rawType) {
  const base = String(rawType || "luyke_du_kien").split("~", 1)[0].trim().toLowerCase();
  if (base.startsWith("sk_")) return base;
  return TYPE_ALIAS[base] || (TITLE_MAP[base] ? base : "luyke_du_kien");
}

/**
 * Gộp dữ liệu các ngày trong đúng 1 tháng (`targetMonth`, mặc định là tháng của bản ghi mới nhất).
 * Qua ngày 01 tháng mới, toàn bộ dữ liệu lũy kế tự động reset về 0, không gộp hay kéo số từ tháng trước.
 */
function isGenericStoreName(name) {
  const s = String(name || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/đ/gi, "d")
    .trim()
    .toLowerCase()
    .replace(/\s+/g, " ");
  return !s || s === "sieu thi mac dinh" || s === "default" || s === "dmx hub";
}

export function resolveStoreDisplayName(storeRow = {}, fallbackDonVi = "") {
  const rawName = str(storeRow?.ten_sieu_thi).trim();
  if (rawName && !isGenericStoreName(rawName)) {
    return rawName;
  }
  const scraped = str(fallbackDonVi).trim();
  if (scraped) return scraped;
  const code = str(storeRow?.ma_sieu_thi).trim();
  if (code && !isGenericStoreName(code)) return code;
  return "ĐIỆN MÁY XANH";
}

export function mergeMonthDataset(dayRows = [], storeRow = {}, { targetMonth = "", fallbackDate = "" } = {}) {
  const rows = [...(Array.isArray(dayRows) ? dayRows : [])]
    .filter((r) => r && r.ngay && r.du_lieu && typeof r.du_lieu === "object")
    .sort((a, b) => String(b.ngay).localeCompare(String(a.ngay)));

  const caiDat = obj(storeRow?.cai_dat);
  const storeDonViFallback = resolveStoreDisplayName(storeRow, "");

  if (!rows.length) {
    return {
      empty: true,
      ngay: "",
      updatedAt: "",
      donVi: storeDonViFallback.toUpperCase(),
      tenSieuThi: storeDonViFallback,
      caiDat,
      duLieu: {},
      monthDays: [],
    };
  }

  const desiredMonth = /^\d{4}-\d{2}$/.test(String(targetMonth || ""))
    ? String(targetMonth)
    : String(rows[0].ngay).slice(0, 7);
  const sameMonth = rows.filter((r) => String(r.ngay).startsWith(desiredMonth));

  if (!sameMonth.length) {
    const resetNgay = /^\d{4}-\d{2}-\d{2}$/.test(String(fallbackDate || ""))
      ? String(fallbackDate)
      : `${desiredMonth}-01`;
    return {
      empty: false,
      ngay: resetNgay,
      updatedAt: "",
      capNhatLuc: "",
      donVi: storeDonViFallback.toUpperCase(),
      tenSieuThi: storeDonViFallback,
      caiDat,
      duLieu: {},
      monthDays: [],
    };
  }

  const latest = sameMonth[0];
  const ngay = String(latest.ngay);
  const latestDl = obj(latest.du_lieu);
  const pickLatestArray = (field) => {
    for (const r of sameMonth) {
      const a = arr(r.du_lieu?.[field]);
      if (a.length > 0) return a;
    }
    return arr(latestDl[field]);
  };
  const pickLatestObj = (field) => {
    for (const r of sameMonth) {
      const o = obj(r.du_lieu?.[field]);
      if (Object.keys(o).length > 0) return o;
    }
    return obj(latestDl[field]);
  };
  const pickLatestRevenue = (field) => {
    for (const r of sameMonth) {
      const rev = obj(r.du_lieu?.[field]);
      if (num(rev.doanhThuQuyDoi) > 0 || num(rev.targetQuyDoi) > 0 || num(rev.doanhThuThuc) > 0) {
        return rev;
      }
    }
    return obj(latestDl[field]);
  };

  const mergedDl = {
    ...latestDl,
    doanhThu: pickLatestRevenue("doanhThu"),
    doanhThuRealtime: obj(latestDl.doanhThuRealtime),
    danhSachThiDua: pickLatestArray("danhSachThiDua"),
    danhSachThiDuaRealtime: arr(latestDl.danhSachThiDuaRealtime),
    doanhThuNhanVien: pickLatestArray("doanhThuNhanVien"),
    doanhThuNhanVienRealtime: arr(latestDl.doanhThuNhanVienRealtime),
    thiDuaNhanVien: pickLatestObj("thiDuaNhanVien"),
    sucKhoeBoSungNhanVien: pickLatestObj("sucKhoeBoSungNhanVien"),
  };

  // Ưu tiên tên siêu thị chứa dữ liệu (ten_sieu_thi) làm tên hiển thị / footer ảnh báo cáo;
  // chỉ dùng thongTinDonVi quét từ ảnh nếu siêu thị chưa được đặt tên (trống / "Siêu thị mặc định").
  const donViRaw = resolveStoreDisplayName(storeRow, mergedDl.thongTinDonVi);

  const monthDays = [...sameMonth]
    .sort((a, b) => String(a.ngay).localeCompare(String(b.ngay)))
    .map((r) => {
      const rt = obj(r.du_lieu?.doanhThuRealtime);
      return {
        ngay: String(r.ngay),
        dayNum: Number(String(r.ngay).slice(8, 10)) || 0,
        dtThuc: num(rt.doanhThuThuc),
        dtQD: num(rt.doanhThuQuyDoi),
        targetQD: num(rt.targetQuyDoi),
        ptQD: num(rt.phanTramQuyDoi),
        soBill: num(rt.soBill),
        luotKhach: num(rt.luotKhach),
      };
    });

  return {
    empty: false,
    ngay,
    updatedAt: String(latest.ngay_cap_nhat || latestDl.capNhatLuc || ""),
    capNhatLuc: fmtUpdatedVN(latestDl.capNhatLuc || latest.ngay_cap_nhat || ""),
    donVi: donViRaw.toUpperCase(),
    tenSieuThi: donViRaw,
    caiDat,
    duLieu: mergedDl,
    monthDays,
    allDayRows: rows,
  };
}

export function computeEmployeeHealth(duLieu, caiDat) {
  const luyKe = arr(duLieu.doanhThuNhanVien);
  const realtime = arr(duLieu.doanhThuNhanVienRealtime);
  const bangThiDua = obj(duLieu.thiDuaNhanVien);
  const sucKhoeBoSung = obj(duLieu.sucKhoeBoSungNhanVien);
  const dsQuanLy = arr(caiDat.danhSachNhanVien);
  const chiaTarget = obj(caiDat.chiaTargetNganhHang);
  const cacMon = locMonTheoDoi(arr(duLieu.danhSachThiDua), caiDat, false);

  // `thiDuaNhanVien` lưu theo dạng { khoaNganh: { maNV: soThucHien, __target_ca_nhan__: ... } }
  const bangThiDuaTheoKhoa = new Map();
  const bangThiDuaNormMap = new Map();
  const bangThiDuaRawKeyMap = new Map();
  const maNVTuThiDua = new Set();
  for (const [kNganh, inner] of Object.entries(bangThiDua)) {
    const m = obj(inner);
    const kRaw = khoaSoSanhThuan(kNganh);
    const kLoc = khoaMonThiDua(kNganh, caiDat);
    for (const kKey of new Set([kRaw, kLoc].filter(Boolean))) {
      const mergedNorm = mergeMonValueMap(bangThiDuaNormMap.get(kKey), m);
      bangThiDuaNormMap.set(kKey, mergedNorm);
      bangThiDuaTheoKhoa.set(kKey, mergedNorm);
      if (!bangThiDuaRawKeyMap.has(kKey)) bangThiDuaRawKeyMap.set(kKey, kNganh);
    }
    bangThiDuaTheoKhoa.set(kNganh, mergeMonValueMap(bangThiDuaTheoKhoa.get(kNganh), m));
    for (const kNV of Object.keys(m)) {
      if (kNV && !kNV.startsWith("__") && /^\d+$/.test(kNV.trim())) {
        maNVTuThiDua.add(kNV.trim());
      }
    }
  }
  const bangThiDuaNormEntries = [...bangThiDuaNormMap.entries()].map(([ck, val]) => [ck, val, bangThiDuaRawKeyMap.get(ck) || ck]);

  const chiaTargetTheoKhoa = new Map();
  for (const [kChia, dsMa] of Object.entries(chiaTarget)) {
    if (!Array.isArray(dsMa)) continue;
    const list = dsMa.map(String);
    chiaTargetTheoKhoa.set(kChia, list);
    for (const kKey of [khoaSoSanhThuan(kChia), khoaMonThiDua(kChia, caiDat)]) {
      if (kKey && !chiaTargetTheoKhoa.has(kKey)) chiaTargetTheoKhoa.set(kKey, list);
    }
  }

  const exactMatchedKeys = new Set();
  for (const item of cacMon) {
    const ten = tenHienThiMon(item, caiDat);
    const tenGoc = str(item.tenNganhHangGoc).trim() || ten;
    for (const kKey of [khoaSoSanhThuan(tenGoc), khoaMonThiDua(tenGoc, caiDat), khoaSoSanhThuan(ten), khoaSoSanhThuan(item.tenNganhHang)]) {
      if (kKey && bangThiDuaNormMap.has(kKey)) exactMatchedKeys.add(kKey);
    }
  }

  const cacMonPrepared = cacMon.map((item) => {
    const ten = tenHienThiMon(item, caiDat) || "Ngành hàng";
    const tenGoc = str(item.tenNganhHangGoc).trim() || ten;
    const kRaw = khoaSoSanhThuan(tenGoc) || khoaSoSanhThuan(ten);
    const kLoc = khoaMonThiDua(tenGoc, caiDat) || khoaSoSanhThuan(ten);
    const kTenField = khoaSoSanhThuan(item.tenNganhHang);
    const nguoiDuocGiao =
      chiaTargetTheoKhoa.get(tenGoc) ||
      chiaTargetTheoKhoa.get(ten) ||
      (kRaw && chiaTargetTheoKhoa.get(kRaw)) ||
      (kLoc && chiaTargetTheoKhoa.get(kLoc)) ||
      (kTenField && chiaTargetTheoKhoa.get(kTenField)) ||
      [];
    const mapMon = resolveBangThiDuaMon(
      bangThiDuaTheoKhoa,
      bangThiDuaNormEntries,
      exactMatchedKeys,
      ten,
      tenGoc,
      kRaw,
      kLoc,
      kTenField
    );
    return { item, ten, tenGoc, kRaw, kLoc, kTenField, nguoiDuocGiao, mapMon };
  });

  const normMa = (v) => str(v).trim().replace(/^0+(?=\d)/, "").toLowerCase();
  const managedSet = new Set(dsQuanLy.map((item) => normMa(item.maNV)).filter(Boolean));
  const maByNorm = new Map();
  const registerMa = (raw) => {
    const clean = str(raw).trim();
    const k = normMa(clean);
    if (!k) return;
    if (!maByNorm.has(k)) maByNorm.set(k, clean);
  };
  dsQuanLy.forEach((item) => registerMa(item.maNV));
  luyKe.forEach((item) => registerMa(item.maNV));
  realtime.forEach((item) => registerMa(item.maNV));
  maNVTuThiDua.forEach((m) => registerMa(m));
  Object.keys(sucKhoeBoSung).forEach((k) => registerMa(k));

  const tongDT = luyKe.reduce((sum, item) => sum + Math.max(0, num(item.doanhThuQD)), 0);
  const revSTLK = obj(duLieu?.doanhThu);
  const scaleTargetLK = phanTramTarget(caiDat, false) / 100;
  const targetSieuThiLK = (num(revSTLK.targetQuyDoi) || num(revSTLK.targetThuc)) * scaleTargetLK;
  const tongNVQuanLy = dsQuanLy.length > 0 ? dsQuanLy.length : maByNorm.size;
  const targetMoiNV = tongNVQuanLy > 0 && targetSieuThiLK > 0 ? targetSieuThiLK / tongNVQuanLy : 0;

  return [...maByNorm.entries()]
    .map(([maKey, maNV]) => {
      const nvQL = dsQuanLy.find((item) => normMa(item.maNV) === maKey) || {};
      const nvLK = luyKe.find((item) => normMa(item.maNV) === maKey) || {};
      const nvRT = realtime.find((item) => normMa(item.maNV) === maKey) || {};
      const nv = Object.keys(nvLK).length ? nvLK : Object.keys(nvRT).length ? nvRT : nvQL;
      const skKey = Object.keys(sucKhoeBoSung).find((k) => normMa(k) === maKey);
      const sk = obj(skKey ? sucKhoeBoSung[skKey] : null);

      const mon = [];
      const monMap = new Map();
      for (const { item, ten, tenGoc, kRaw, kLoc, kTenField, nguoiDuocGiao, mapMon } of cacMonPrepared) {
        if (nguoiDuocGiao.length && !nguoiDuocGiao.some((g) => normMa(g) === maKey)) continue;
        const soNguoi = Math.max(1, nguoiDuocGiao.length || dsQuanLy.length || 1);
        const matchMonKey = Object.keys(mapMon).find((k) => !k.startsWith("__") && normMa(k) === maKey);
        const matchTargetKey = Object.keys(mapMon).find((k) => k.startsWith("__target_") && k.endsWith("__") && normMa(k.slice(9, -2)) === maKey);
        const targetNV = num(matchTargetKey ? mapMon[matchTargetKey] : 0) || num(mapMon.__target_ca_nhan__) || (num(item.target) / soNguoi);
        const thucHien = num(matchMonKey ? mapMon[matchMonKey] : mapMon[maNV]);
        const pt = targetNV > 0 ? (thucHien / targetNV) * 100 : 0;
        const targetSTGoiY = num(item.target) > 0.0001 ? num(item.target) : num(mapMon.__target_sieu_thi__);
        const thTuMaTranNV = num(mapMon.__thuc_hien_sieu_thi__);
        const thucHienSTGoiY = thTuMaTranNV > 0.0001 ? thTuMaTranNV : num(item.thucHien);
        const phanTramSieuThi = targetSTGoiY > 0.0001
          ? (thucHienSTGoiY / targetSTGoiY) * 100
          : calcPct(num(item.thucHien), num(item.target), item.phanTramHTGoc);
        const maThe = str(item.loaiChiTieu || "DT").toUpperCase().includes("SL") ? "SLLK" : "DTLK";
        const rec = {
          ten,
          maThe,
          kRaw,
          kLoc,
          thucHien,
          target: targetNV,
          phanTram: pt,
          phanTramSieuThi,
          conLai: targetNV - thucHien,
          daDat: pt >= 99.995,
        };
        mon.push(rec);
        monMap.set(ten, rec);
        monMap.set(tenGoc, rec);
        if (kRaw) monMap.set(kRaw, rec);
        if (kLoc) monMap.set(kLoc, rec);
        if (kTenField) monMap.set(kTenField, rec);
      }

      const ptThiDuaSK = obj(sk.phanTramThiDuaCaNhan);
      for (const [tenMon, ptVal] of Object.entries(ptThiDuaSK)) {
        const kSKRaw = khoaSoSanhThuan(tenMon);
        const kSKLoc = khoaMonThiDua(tenMon, caiDat);
        let existing =
          monMap.get(tenMon) ||
          (kSKRaw ? monMap.get(kSKRaw) : undefined) ||
          (kSKLoc ? monMap.get(kSKLoc) : undefined);
        if (!existing) {
          for (const needle of [kSKLoc, kSKRaw]) {
            if (!needle || needle.length < 14) continue;
            const matches = mon.filter((r) => {
              const cand = r.kLoc || r.kRaw;
              return cand && cand.length >= 14 && (cand.startsWith(needle) || needle.startsWith(cand));
            });
            if (matches.length === 1) {
              existing = matches[0];
              break;
            }
          }
        }
        if (existing && existing.phanTram === 0 && num(ptVal) > 0) {
          existing.phanTram = num(ptVal);
          existing.daDat = existing.phanTram >= 99.995;
        }
      }

      mon.sort((a, b) => {
        if (Math.abs(b.phanTram - a.phanTram) > 0.01) return b.phanTram - a.phanTram;
        return a.ten.localeCompare(b.ten, "vi");
      });
      const cacTyLe = mon.map((m) => m.phanTram);
      const soMonDat = mon.filter((m) => m.daDat).length;
      const soMonGanDat = mon.filter((m) => !m.daDat && m.phanTram >= 70.0).length;
      const soMonChua = Math.max(0, mon.length - soMonDat - soMonGanDat);
      const phanTramHTTB = cacTyLe.length
        ? cacTyLe.reduce((a, b) => a + b, 0) / cacTyLe.length
        : 0;
      const tbThiDua = cacTyLe.length
        ? cacTyLe.reduce((a, b) => a + Math.min(100, Math.max(0, b)), 0) / cacTyLe.length
        : 0;
      const dt = num(nvLK.doanhThuQD) || num(sk.doanhThuQDSucKhoe) || num(nv.doanhThuQD);
      const tiTrong =
        num(nvLK.phanTramQuyDoi) ||
        num(sk.phanTramQuyDoi) ||
        (tongDT > 0 ? (Math.max(0, dt) / tongDT) * 100 : 0);
      const ptTarget = targetMoiNV > 0
        ? (dt / targetMoiNV) * 100
        : (num(sk.phanTramTarget) || num(nv.phanTramHT));
      const diemDoanhThu = Math.min(100, Math.max(0, ptTarget || tiTrong * 4));
      const diem = cacTyLe.length ? 0.65 * tbThiDua + 0.35 * diemDoanhThu : diemDoanhThu;
      const muc = diem >= 70 ? "KHỎE" : diem >= 45 ? "TRUNG BÌNH" : "YẾU";
      const gioCong = num(nvLK.gioCong) || num(sk.gioCongTaiST) || num(nv.gioCong);
      const gioCongHoTro = num(nvLK.gioCongHoTro) || num(sk.gioCongHoTroSTKhac) || num(nv.gioCongHoTro);
      const dtGC = num(sk.dtqdTrenGioCong) > 0.0001
        ? num(sk.dtqdTrenGioCong)
        : (dt > 0.001 && gioCong > 0.001 ? Math.round((dt / gioCong) * 100) / 100 : 0);

      const hoTenResolved =
        str(nvQL.hoTen || nvQL.ten).trim() ||
        str(nvLK.hoTen || nvLK.ten).trim() ||
        str(nvRT.hoTen || nvRT.ten).trim() ||
        str(sk.hoTen || sk.tenNhanVien).trim() ||
        `NV ${maNV}`;

      return {
        maNV,
        hoTen: hoTenResolved,
        isManaged: managedSet.size > 0 ? managedSet.has(maKey) : true,
        diem,
        muc,
        soMonDat,
        soMonGanDat,
        soMonChua,
        tongMon: mon.length,
        phanTramHTTB,
        dt,
        dtThuc: num(nv.doanhThuThuc),
        dtVay: num(nvLK.dtQDKhoanVay) || num(nv.dtQDKhoanVay),
        soLuong: num(nvLK.soLuong) || num(sk.soLuotBillBanHang) || num(nv.soLuong),
        gioCong,
        gioCongHoTro,
        targetDT: targetMoiNV,
        ptTarget,
        tiTrong,
        ptTraGop: num(sk.phanTramTraCham) || num(nv.phanTramTraGop),
        ptBanKem: num(sk.phanTramBanKem),
        erp: Math.max(0, num(sk.diemThuongERP)),
        erpGC: Math.max(0, num(sk.diemThuongTrenGioCong)),
        dtGC,
        skMeta: {
          tbDTQD: sk.tbDoanhThuQDSieuThi,
          mtQD: num(sk.mucTieuTargetQD),
          tbTarget: sk.tbPhanTramTarget,
          tbBill: sk.tbSoLuotBillBanHang,
          tbQuyDoi: sk.tbPhanTramQuyDoi,
          tbTraCham: sk.tbPhanTramTraCham,
          tbBanKem: sk.tbPhanTramBanKem,
          tbErp: sk.tbDiemThuongERP,
          tbErpGC: sk.tbDiemThuongTrenGioCong,
          tbDtGC: sk.tbDtqdTrenGioCong,
        },
        mon,
      };
    })
    .sort((a, b) => b.diem - a.diem);
}

export function listEmployeeHealthTypes(dataset) {
  if (!dataset || dataset.empty) return [];
  const ds = computeEmployeeHealth(dataset.duLieu, dataset.caiDat);
  return ds
    .slice(0, 45)
    .map((x) => `sk_${x.maNV.toLowerCase().replace(/[^a-z0-9_-]/g, "")}`)
    .filter((k) => k.length > 3);
}

// --- Shared SVG Building Blocks ---

function statusColor(pct) {
  if (pct >= 99.995) return { fg: "#127D3B", bg: "#DBFAE6", rowBg: "#F0FDF5", bar: "#17A34A", label: "ĐẠT" };
  if (pct >= 80) return { fg: "#A15C08", bg: "#FFF2C2", rowBg: "#FFFBEB", bar: "#F59E0B", label: "KHÁ" };
  return { fg: "#BA1C1C", bg: "#FFE3E3", rowBg: "#FEF2F2", bar: "#DC2626", label: "CHƯA ĐẠT" };
}

function healthColor(diem) {
  if (diem >= 75) return { fg: "#15803D", bg: "#DCFCE7", bar: "#16A34A", label: "KHỎE" };
  if (diem >= 55) return { fg: "#B45309", bg: "#FEF3C7", bar: "#F59E0B", label: "TRUNG BÌNH" };
  return { fg: "#B91C1C", bg: "#FEE2E2", bar: "#EF4444", label: "YẾU" };
}

function svgShell(width, height, body, { fontFamily, accentGrad = ["#0B4FA8", "#1E3A8A"], bgFill = "#F1F5F9" } = {}) {
  return `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">
  <defs>
    <linearGradient id="hdrGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="${accentGrad[0]}"/>
      <stop offset="100%" stop-color="${accentGrad[1]}"/>
    </linearGradient>
    <linearGradient id="appBannerLight" x1="0" y1="0.15" x2="1" y2="0.85">
      <stop offset="0%" stop-color="#1F59F0"/>
      <stop offset="62%" stop-color="#059EE0"/>
      <stop offset="100%" stop-color="#05B38C"/>
    </linearGradient>
    <linearGradient id="appBannerNeon" x1="0" y1="0.5" x2="1" y2="0.5">
      <stop offset="0%" stop-color="#5D1B6A"/>
      <stop offset="55%" stop-color="#2B206D"/>
      <stop offset="100%" stop-color="#162166"/>
    </linearGradient>
    <linearGradient id="kpiAppGreen" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#17A34A"/><stop offset="100%" stop-color="#056E47"/>
    </linearGradient>
    <linearGradient id="kpiAppIndigo" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#4F46E5"/><stop offset="100%" stop-color="#3730A3"/>
    </linearGradient>
    <linearGradient id="kpiBlue" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#2563EB"/><stop offset="100%" stop-color="#1D4ED8"/>
    </linearGradient>
    <linearGradient id="kpiIndigo" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#4F46E5"/><stop offset="100%" stop-color="#4338CA"/>
    </linearGradient>
    <linearGradient id="kpiGreen" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#16A34A"/><stop offset="100%" stop-color="#15803D"/>
    </linearGradient>
    <linearGradient id="kpiAmber" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F59E0B"/><stop offset="100%" stop-color="#D97706"/>
    </linearGradient>
    <linearGradient id="kpiOrange" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F28F0D"/><stop offset="100%" stop-color="#DB7005"/>
    </linearGradient>
    <linearGradient id="kpiPurple" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#8C4FF2"/><stop offset="100%" stop-color="#7338E0"/>
    </linearGradient>
    <linearGradient id="kpiRed" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#EF4444"/><stop offset="100%" stop-color="#B91C1C"/>
    </linearGradient>
    <linearGradient id="kpiTeal" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#0D9488"/><stop offset="100%" stop-color="#0F766E"/>
    </linearGradient>
  </defs>
  <style>
    text { font-family: '${esc(fontFamily)}', sans-serif; }
  </style>
  <rect width="${width}" height="${height}" fill="${bgFill}"/>
  ${body}
</svg>`;
}

function drawSvgStar(cx, cy, r = 5.5, fill = "#DC2626") {
  const pts = [];
  for (let i = 0; i < 10; i += 1) {
    const rad = i % 2 === 0 ? r : r * 0.44;
    const angle = (-90 + i * 36) * (Math.PI / 180);
    pts.push(`${(cx + rad * Math.cos(angle)).toFixed(1)},${(cy + rad * Math.sin(angle)).toFixed(1)}`);
  }
  return `<polygon points="${pts.join(" ")}" fill="${fill}"/>`;
}

function drawSvgCheck(x, y, size = 10, stroke = "#127D3B") {
  const x1 = x;
  const y1 = y + size * 0.52;
  const x2 = x + size * 0.36;
  const y2 = y + size * 0.88;
  const x3 = x + size;
  const y3 = y + size * 0.14;
  return `<path d="M ${x1.toFixed(1)} ${y1.toFixed(1)} L ${x2.toFixed(1)} ${y2.toFixed(1)} L ${x3.toFixed(1)} ${y3.toFixed(1)}" fill="none" stroke="${stroke}" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>`;
}

function drawSvgDownTriangle(cx, topY, size = 7, fill = "#475569") {
  const half = size * 0.58;
  return `<polygon points="${(cx - half).toFixed(1)},${topY.toFixed(1)} ${(cx + half).toFixed(1)},${topY.toFixed(1)} ${cx.toFixed(1)},${(topY + size).toFixed(1)}" fill="${fill}"/>`;
}

function drawAppBannerHeader({ width, kicker, title, subtitle = "", isNeon = false }) {
  const h = subtitle ? 98 : 78;
  const gradId = isNeon ? "appBannerNeon" : "appBannerLight";
  const c1x = Math.round(width * 0.84);
  const c1y = Math.round(-h * 0.05);
  const c1r = Math.round(h * 0.68);
  const c2x = Math.round(width * 0.94);
  const c2y = Math.round(h * 0.68);
  const c2r = Math.round(h * 0.42);
  const maxTitleChars = Math.max(36, Math.floor((width - 36) / 11.2));
  return {
    height: h,
    svg: `
      <g>
        <rect x="0" y="0" width="${width}" height="${h}" fill="url(#${gradId})"/>
        <circle cx="${c1x}" cy="${c1y}" r="${c1r}" fill="#FFFFFF" fill-opacity="0.10"/>
        <circle cx="${c2x}" cy="${c2y}" r="${c2r}" fill="#FFFFFF" fill-opacity="0.08"/>
        <text x="18" y="27" font-size="12" font-weight="800" fill="#FFCC00">${esc(String(kicker || "").toUpperCase())}</text>
        <text x="18" y="56" font-size="19.5" font-weight="800" fill="#FFFFFF">${esc(trunc(title, maxTitleChars))}</text>
        ${subtitle ? `<text x="18" y="80" font-size="12.5" font-weight="600" fill="#E6F2FF">${esc(subtitle)}</text>` : ""}
        <rect x="0" y="${h - 4}" width="${width}" height="4" fill="#FFCC00"/>
      </g>
    `,
  };
}

function drawAppMetricCard({
  x,
  y,
  w,
  h,
  label,
  mainVal,
  subVal,
  accentColor,
  headerTint,
  gradId = "",
  mainColor = "#0F172A",
}) {
  const isGrad = Boolean(gradId);
  const headH = Math.round(h * 0.32);
  const yMid = y + headH + Math.round(h * 0.25);
  const yDiv = y + Math.round(h * 0.66);
  const ySub = y + Math.round(h * 0.87);
  const mainFont = w < 210 ? 19.5 : 22.5;
  const subFont = w < 210 ? 10.5 : 12;
  const labelFont = w < 210 ? 10.5 : 11.8;
  const safeSub = trunc(subVal, Math.max(18, Math.floor((w - 14) / (subFont * 0.54))));
  const safeMain = trunc(mainVal, Math.max(10, Math.floor((w - 14) / (mainFont * 0.56))));

  return `
    <rect x="${x}" y="${y}" width="${w}" height="${h}" rx="10" fill="${isGrad ? `url(#${gradId})` : "#FFFFFF"}" stroke="${isGrad ? accentColor : "#D8E1EE"}" stroke-width="1.1"/>
    <path d="M ${x + 4} ${y + 0.6} H ${x + w - 10} Q ${x + w - 0.6} ${y + 0.6} ${x + w - 0.6} ${y + 10} V ${y + headH} H ${x + 4} Z" fill="${isGrad ? "#FFFFFF" : headerTint}" fill-opacity="${isGrad ? "0.14" : "1"}"/>
    <path d="M ${x + 10} ${y + 0.6} H ${x + 4} V ${y + h - 0.6} H ${x + 10} Z" fill="none"/>
    <rect x="${x + 0.6}" y="${y + 4}" width="4" height="${h - 8}" rx="2" fill="${isGrad ? "#FFFFFF" : accentColor}" fill-opacity="${isGrad ? "0.75" : "1"}"/>
    <text x="${x + w / 2 + 1}" y="${y + Math.round(headH * 0.68)}" text-anchor="middle" font-size="${labelFont}" font-weight="800" fill="${isGrad ? "#F8FAFC" : "#475569"}">${esc(label)}</text>
    <text x="${x + w / 2 + 1}" y="${yMid}" text-anchor="middle" font-size="${mainFont}" font-weight="800" fill="${isGrad ? "#FFFFFF" : mainColor}">${esc(safeMain)}</text>
    <line x1="${x + 10}" y1="${yDiv}" x2="${x + w - 8}" y2="${yDiv}" stroke="${isGrad ? "#FFFFFF" : "#E2E8F0"}" stroke-opacity="${isGrad ? "0.28" : "1"}" stroke-width="1"/>
    <text x="${x + w / 2 + 1}" y="${ySub}" text-anchor="middle" font-size="${subFont}" font-weight="700" fill="${isGrad ? "#F1F5F9" : "#64748B"}">${esc(safeSub)}</text>
  `;
}

/**
 * Cụm 7 thẻ KPI "Chỉ Số Chính" giống 100% `CumChiSoChinhView` trên App iOS (Hàng 1: 3 thẻ, Hàng 2: 4 thẻ).
 */
function drawAppCumChiSoChinh({ x, y, w, rev, scaleTarget, soDat, soDatDuKien = null, tongMon, realtime = false }) {
  const gap = 10;
  const rowH = 100;
  const dtThuc = num(rev.doanhThuThuc);
  const dtQD = num(rev.doanhThuQuyDoi);
  const tgQD = num(rev.targetQuyDoi) * scaleTarget;
  const ptQD = calcPct(dtQD, tgQD, scaleTarget === 1 ? rev.phanTramHTQuyDoi : 0);
  const dkQD = num(rev.duKienQuyDoi) || num(rev.duKienThuc);
  const ptHTQDDK = tgQD > 0 && dkQD > 0 ? (dkQD / tgQD) * 100 : ptQD;
  const ptHTChinh = realtime ? (tgQD > 0 ? (dtQD / tgQD) * 100 : ptQD) : ptHTQDDK;

  const ptTG = num(rev.phanTramTraGop);
  const dtTG = num(rev.doanhThuTraGop);
  const luotKhach = num(rev.luotKhach);
  const soBill = num(rev.soBill);
  const ptPVTC = num(rev.phanTramPVTC);
  const ptQDRatio = num(rev.phanTramQuyDoi) || (dtThuc > 0 ? ((dtQD - dtThuc) / dtThuc) * 100 : 0);
  const tyLeTD = tongMon > 0 ? Math.round((soDat / tongMon) * 100) : 0;
  const tangGiam = num(rev.tangGiamCungKy);
  const tb3T = num(rev.tb3Thang);
  const dauTG = tangGiam > 0 ? "+" : "";
  const tgColor = tangGiam > 0 ? "#127D3B" : tangGiam < 0 ? "#BA1C1C" : "#0F172A";

  const w1 = (w - gap * 2) / 3;
  const w2 = (w - gap * 3) / 4;
  const y2 = y + rowH + gap;

  const subDTQD = tgQD > 0 && ptQD > 0
    ? `TARGET: ${fmtNum(tgQD)} (${fmtPct(ptQD)})`
    : `TARGET: ${fmtNum(tgQD)}`;
  const subHTDK = realtime
    ? `DT QĐ / TARGET: ${fmtNum(dtQD)} / ${fmtNum(tgQD)}`
    : `DTQĐ DK: ${fmtNum(dkQD)}`;

  let svg = "";
  // Hàng 1: 3 thẻ lớn
  svg += drawAppMetricCard({
    x,
    y,
    w: w1,
    h: rowH,
    label: "DT QUY ĐỔI",
    mainVal: fmtNum(dtQD),
    subVal: subDTQD,
    accentColor: "#17A34A",
    headerTint: "#E8F7EE",
    gradId: "kpiAppGreen",
  });
  svg += drawAppMetricCard({
    x: x + w1 + gap,
    y,
    w: w1,
    h: rowH,
    label: realtime ? "% HT TARGET NGÀY" : "% HT QĐ DỰ KIẾN",
    mainVal: fmtPct(ptHTChinh),
    subVal: subHTDK,
    accentColor: "#4F46E5",
    headerTint: "#EEF2FF",
    gradId: "kpiAppIndigo",
  });
  svg += drawAppMetricCard({
    x: x + (w1 + gap) * 2,
    y,
    w: w1,
    h: rowH,
    label: "THI ĐUA HOÀN THÀNH",
    mainVal: !realtime && soDatDuKien !== null ? `${soDat}/${tongMon} - ${tyLeTD}%` : `${soDat}/${tongMon}`,
    subVal: !realtime && soDatDuKien !== null
      ? `DỰ KIẾN: ${soDatDuKien}/${tongMon} - ${tongMon > 0 ? Math.round((soDatDuKien / tongMon) * 100) : 0}%`
      : `TỶ LỆ: ${tyLeTD}%`,
    accentColor: "#17A34A",
    headerTint: "#E8F7EE",
    mainColor: "#0F172A",
  });

  // Hàng 2: 4 thẻ chỉ số phụ
  svg += drawAppMetricCard({
    x,
    y: y2,
    w: w2,
    h: rowH,
    label: "% TRẢ GÓP",
    mainVal: fmtPct(ptTG),
    subVal: `DT: ${fmtNum(dtTG)}`,
    accentColor: "#F59E0B",
    headerTint: "#FEF6E4",
    mainColor: "#0F172A",
  });
  svg += drawAppMetricCard({
    x: x + w2 + gap,
    y: y2,
    w: w2,
    h: rowH,
    label: "LƯỢT KHÁCH",
    mainVal: fmtInt(luotKhach),
    subVal: `BILL: ${fmtInt(soBill)} | PVTC: ${fmtPct(ptPVTC)}`,
    accentColor: "#0284C7",
    headerTint: "#E6F4FE",
    mainColor: "#0F172A",
  });
  svg += drawAppMetricCard({
    x: x + (w2 + gap) * 2,
    y: y2,
    w: w2,
    h: rowH,
    label: "% QUY ĐỔI",
    mainVal: fmtPct(ptQDRatio),
    subVal: "MỤC TIÊU: 50%",
    accentColor: "#EAB308",
    headerTint: "#FEFCE8",
    mainColor: "#0F172A",
  });
  svg += drawAppMetricCard({
    x: x + (w2 + gap) * 3,
    y: y2,
    w: w2,
    h: rowH,
    label: "TĂNG/GIẢM CÙNG KỲ",
    mainVal: `${dauTG}${fmtPct(tangGiam)}`,
    subVal: `TB3T: ${fmtNum(tb3T)}`,
    accentColor: "#4F46E5",
    headerTint: "#EEF2FF",
    mainColor: tgColor,
  });

  return { svg, height: rowH * 2 + gap };
}

function drawHeader({ width, kicker, title, subtitle, pillText = "", pillColor = "#FACC15", pillTextColor = "#0F172A" }) {
  const h = 112;
  const pillW = pillText ? Math.max(130, pillText.length * 9 + 28) : 0;
  const maxTextW = pillW ? width - 48 - pillW - 16 : width - 48;
  const safeKicker = trunc(kicker, Math.max(32, Math.floor(maxTextW / 7.6)));
  const safeTitle = trunc(title, Math.max(24, Math.floor(maxTextW / 13.5)));
  const pill = pillText
    ? `<rect x="${width - 24 - pillW}" y="24" width="${pillW}" height="32" rx="16" fill="${pillColor}"/>
       <text x="${width - 24 - pillW / 2}" y="45" text-anchor="middle" font-size="13" font-weight="700" fill="${pillTextColor}">${esc(pillText)}</text>`
    : "";
  return {
    height: h,
    svg: `
      <rect x="0" y="0" width="${width}" height="${h}" fill="url(#hdrGrad)"/>
      <rect x="0" y="${h - 4}" width="${width}" height="4" fill="#FACC15"/>
      <text x="24" y="30" font-size="13" font-weight="700" fill="#BAE6FD">${esc(safeKicker)}</text>
      <text x="24" y="64" font-size="23" font-weight="700" fill="#FFFFFF">${esc(safeTitle)}</text>
      <text x="24" y="92" font-size="13.5" font-weight="600" fill="#E0F2FE">${esc(subtitle)}</text>
      ${pill}
    `,
  };
}

function drawKpiCard({ x, y, w, h, gradId, label, mainVal, sub1, sub2 = "" }) {
  return `
    <rect x="${x}" y="${y}" width="${w}" height="${h}" rx="12" fill="url(#${gradId})"/>
    <text x="${x + 14}" y="${y + 22}" font-size="11.5" font-weight="700" fill="#E2E8F0">${esc(label)}</text>
    <text x="${x + 14}" y="${y + 52}" font-size="24" font-weight="700" fill="#FFFFFF">${esc(mainVal)}</text>
    <text x="${x + 14}" y="${y + 74}" font-size="11.5" font-weight="600" fill="#F1F5F9">${esc(sub1)}</text>
    ${sub2 ? `<text x="${x + 14}" y="${y + 92}" font-size="11" font-weight="600" fill="#DBEAFE">${esc(sub2)}</text>` : ""}
  `;
}

function drawProgressBar(x, y, w, h, pct, color) {
  const clamped = Math.max(0, Math.min(100, num(pct)));
  const fillW = Math.round((w * clamped) / 100);
  return `
    <rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${h / 2}" fill="#E2E8F0"/>
    ${fillW > 0 ? `<rect x="${x}" y="${y}" width="${Math.max(h, fillW)}" height="${h}" rx="${h / 2}" fill="${color}"/>` : ""}
  `;
}

function drawFooter(width, y, donVi) {
  return `
    <text x="24" y="${y}" font-size="11.5" font-weight="600" fill="#64748B">${esc(donVi)}</text>
    <text x="${width - 24}" y="${y}" text-anchor="end" font-size="11.5" font-weight="600" fill="#94A3B8">DMX-V2</text>
  `;
}

// --- 1, 2, 3: DOANH THU & THI ĐUA — ĐỒNG BỘ 100% VỚI 3 CHẾ ĐỘ XUẤT ẢNH TRÊN APP iOS ---
// (Bảng 8 cột `bangChiTiet`, Thẻ tiến độ `theGon`, Bảng tiến độ nhóm `bangTienDoNhom`)

function buildThiDuaItems(dataset, { realtime = false, duKien = false }) {
  const dl = dataset.duLieu;
  const cd = dataset.caiDat || {};
  const rev = obj(realtime ? dl.doanhThuRealtime : dl.doanhThu);
  const { day, totalDays } = daysInMonth(dataset.ngay);
  const soNgayQua = num(rev.soNgayDaQua) || day;
  const tongNgay = num(rev.tongSoNgay) || totalDays;
  let pctTimeNgay = num(rev.phanTramTienDoThang);
  if (realtime && pctTimeNgay <= 0) {
    const upd = fmtUpdatedVN(dataset.capNhatLuc);
    const tm = /(\d{2}):(\d{2})/.exec(upd);
    if (tm) {
      const mins = Number(tm[1]) * 60 + Number(tm[2]);
      pctTimeNgay = Math.max(1, Math.min(100, ((mins - 8 * 60) / (14 * 60)) * 100));
    }
  }
  const heSoDuBao = realtime
    ? (pctTimeNgay > 0 ? 100 / pctTimeNgay : 1)
    : (soNgayQua > 0 ? tongNgay / soNgayQua : 1);

  const starSet = new Set(
    (Array.isArray(cd.monThiDuaDanhDauSao) ? cd.monThiDuaDanhDauSao : [])
      .map((k) => khoaLienMachThiDua(k))
      .filter(Boolean)
  );

  // Ánh xạ Thừa/Thiếu Lũy kế gốc để tính cột "Thừa/Thiếu LK" khi xuất ảnh Realtime (giống 100% App iOS & Web)
  const lkChenhLechByKey = new Map();
  if (realtime) {
    for (const lkIt of arr(dl.danhSachThiDua)) {
      const lkGoc = str(lkIt.tenNganhHangGoc).trim();
      const lkTen = tenHienThiMon(lkIt, cd) || str(lkIt.tenNganhHang).trim();
      const lkTh = num(lkIt.thucHien);
      const lkTgGoc = num(lkIt.targetGoc) > 0 ? num(lkIt.targetGoc) : num(lkIt.target);
      const lkPtDC =
        num(lkIt.phanTramDieuChinhTarget) >= 50 && num(lkIt.phanTramDieuChinhTarget) <= 200
          ? num(lkIt.phanTramDieuChinhTarget)
          : 100;
      const lkTg = num(lkIt.target) > 0 ? num(lkIt.target) : lkTgGoc * (lkPtDC / 100);
      const lkDiff = lkTh - lkTg;
      for (const k of [
        khoaLienMachThiDua(lkGoc || lkIt.tenNganhHang || lkTen),
        khoaLienMachThiDua(lkTen),
        khoaSoSanhThuan(lkGoc),
        khoaMonThiDua(lkGoc, cd),
        khoaSoSanhThuan(lkTen),
      ]) {
        if (k && !lkChenhLechByKey.has(k)) {
          lkChenhLechByKey.set(k, lkDiff);
        }
      }
    }
  }

  const rawItems = locMonTheoDoi(arr(realtime ? dl.danhSachThiDuaRealtime : dl.danhSachThiDua), cd, realtime);
  const items = rawItems.map((it, origIdx) => {
    const loaiRaw = str(it.loaiChiTieu).trim().toUpperCase();
    const laSoLuong = loaiRaw === "SL" || loaiRaw === "SOLUONG" || loaiRaw === "SLLK";
    const loaiMaBang = laSoLuong ? "SL" : "DT";
    const loaiMaThe = laSoLuong ? "SLLK" : "DTLK";

    const th = num(it.thucHien);
    const tg = num(it.target);
    const htGoc = num(it.phanTramHTGoc);
    let ptHT = 0;
    if (tg > 0.0001) {
      const htTinh = (th / tg) * 100;
      const nguong = laSoLuong && tg <= 25 ? 3.5 : 1.2;
      ptHT = Math.abs(htGoc) > 0.0001 && Math.abs(htTinh - htGoc) <= nguong ? htGoc : htTinh;
    } else {
      ptHT = htGoc;
    }

    const dbGoc = it.phanTramDuBaoGoc !== undefined && it.phanTramDuBaoGoc !== null ? num(it.phanTramDuBaoGoc) : null;
    const dkGoc = it.duKienGoc !== undefined && it.duKienGoc !== null ? num(it.duKienGoc) : null;
    let ptDuKien = 0;
    if (dbGoc !== null && Math.abs(dbGoc) > 0.0001) {
      if (Math.abs(htGoc) > 0.1 && tg > 0.0001) {
        const htMoi = (th / tg) * 100;
        ptDuKien = Math.abs(htMoi - htGoc) > 1.5 ? htMoi * (dbGoc / htGoc) : dbGoc;
      } else {
        ptDuKien = dbGoc;
      }
    } else if (dbGoc !== null && Math.abs(dbGoc) <= 0.0001 && Math.abs(th) <= 0.0001) {
      ptDuKien = 0;
    } else if (dkGoc !== null && dkGoc > 0 && tg > 0.0001) {
      ptDuKien = (dkGoc / tg) * 100;
    } else {
      ptDuKien = ptHT * heSoDuBao;
    }

    let dkVal = 0;
    if (dkGoc !== null && Math.abs(dkGoc) > 0.0001) {
      if (Math.abs(htGoc) > 0.1 && tg > 0.0001 && Math.abs((th / tg) * 100 - htGoc) > 1.5) {
        const uoc = (tg * ptDuKien) / 100;
        dkVal = laSoLuong ? Math.round(uoc) : Math.round(uoc * 100) / 100;
      } else {
        dkVal = dkGoc;
      }
    } else if (tg > 0.0001 && Math.abs(ptDuKien) > 0.0001) {
      const uoc = (tg * ptDuKien) / 100;
      dkVal = laSoLuong ? Math.round(uoc) : Math.round(uoc * 100) / 100;
    } else {
      const uoc = th * heSoDuBao;
      dkVal = laSoLuong ? Math.round(uoc) : Math.round(uoc * 100) / 100;
    }

    const goc = str(it.tenNganhHangGoc).trim();
    const ten = tenHienThiMon(it, cd) || "Ngành hàng";
    const khoa = khoaLienMachThiDua(goc || it.tenNganhHang || ten);
    const khoaTen = khoaLienMachThiDua(ten);
    const coSao = starSet.has(khoa) || starSet.has(khoaTen);

    let lkChenhLechGoc = null;
    let lkThuaThieuSauRT = null;
    if (realtime) {
      for (const candKey of [
        khoa,
        khoaTen,
        khoaSoSanhThuan(goc),
        khoaMonThiDua(goc, cd),
        khoaSoSanhThuan(ten),
      ]) {
        if (candKey && lkChenhLechByKey.has(candKey)) {
          lkChenhLechGoc = lkChenhLechByKey.get(candKey);
          lkThuaThieuSauRT = lkChenhLechGoc + th;
          break;
        }
      }
    }

    return {
      origIdx,
      ten,
      khoa,
      khoaTen,
      coSao,
      laSoLuong,
      loaiMaBang,
      loaiMaThe,
      th,
      tg,
      chenhLech: th - tg,
      conThieu: Math.max(0, tg - th),
      vuotMuc: Math.max(0, th - tg),
      lkChenhLechGoc,
      lkThuaThieuSauRT,
      pt: ptHT,
      dkVal,
      ptDuKien,
      daDat: ptHT >= 99.995,
      daHoanThanhDuBao: ptDuKien >= 99.995,
    };
  });

  const kieuSapXep = resolveKieuSapXep(cd);
  const getMetric = (x) => (duKien ? x.ptDuKien : x.pt);
  if (kieuSapXep === 0) {
    items.sort((a, b) => getMetric(b) - getMetric(a));
  } else if (kieuSapXep === 1) {
    items.sort((a, b) => getMetric(a) - getMetric(b));
  } else if (kieuSapXep === 2) {
    items.sort((a, b) => compareNameVN(a.ten, b.ten));
  } else if (kieuSapXep === 3) {
    items.sort((a, b) => compareNameVN(b.ten, a.ten));
  }

  return items;
}

function gomNhomThiDua(items, caiDat) {
  const batNhom = caiDat?.batHienThiTheoNhomThiDua !== false;
  const phanNhomRaw = obj(caiDat?.phanNhomMonThiDua);
  if (!batNhom || Object.keys(phanNhomRaw).length === 0 || items.length === 0) return [];

  const dsNhomRaw = Array.isArray(caiDat?.nhomMonThiDua) && caiDat.nhomMonThiDua.length > 0
    ? caiDat.nhomMonThiDua
    : DEFAULT_NHOM_MON;
  const dsNhom = dsNhomRaw
    .filter((n) => n && str(n.id).trim())
    .map((n) => ({
      id: str(n.id).trim(),
      ten: str(n.ten).trim() || str(n.id).trim(),
      maMau: str(n.maMau).trim() || "xam",
    }));
  const validIds = new Set(dsNhom.map((n) => n.id));

  // Chuẩn hóa bảng ánh xạ phanNhomMonThiDua theo cả khóa gốc và khóa chuẩn hóa không tháng
  const mapPhanNhom = new Map();
  for (const [k, v] of Object.entries(phanNhomRaw)) {
    const id = str(v).trim();
    if (!id || !validIds.has(id)) continue;
    mapPhanNhom.set(k, id);
    const kLM = khoaLienMachThiDua(k);
    if (kLM && !mapPhanNhom.has(kLM)) mapPhanNhom.set(kLM, id);
  }

  const resolveGroup = (item) =>
    mapPhanNhom.get(item.khoa) ||
    mapPhanNhom.get(item.khoaTen) ||
    mapPhanNhom.get(khoaSoSanhThuan(item.ten)) ||
    null;

  if (!items.some((it) => resolveGroup(it) !== null)) return [];

  const groups = [];
  const used = new Set();
  let stt = 1;
  for (const nhom of dsNhom) {
    const list = items.filter((it) => resolveGroup(it) === nhom.id);
    if (!list.length) continue;
    list.forEach((it) => used.add(it));
    groups.push({
      id: nhom.id,
      tieuDe: nhom.ten,
      maMau: nhom.maMau,
      palette: getGroupPalette(nhom.maMau),
      danhSach: list,
      sttBatDau: stt,
    });
    stt += list.length;
  }

  const conLai = items.filter((it) => !used.has(it));
  if (conLai.length) {
    groups.push({
      id: "__chua_phan_nhom__",
      tieuDe: "CHƯA PHÂN NHÓM",
      maMau: "xam",
      palette: getGroupPalette("xam"),
      danhSach: conLai,
      sttBatDau: stt,
    });
  }
  return groups;
}

function drawGroupHeaderBar({ x, y, w, h, nhom, useDuKien, rx = 0 }) {
  const soMon = nhom.danhSach.length;
  const soDat = nhom.danhSach.filter((d) => (useDuKien ? d.daHoanThanhDuBao : d.daDat)).length;
  const leftTxt = `${nhom.tieuDe.toUpperCase()} (${soMon} môn)`;
  const rightTxt = useDuKien ? `ĐK đạt: ${soDat}/${soMon} môn` : `Đạt: ${soDat}/${soMon} môn`;
  const txtClr = nhom.palette.headerText || "#FFFFFF";
  const rightClr = nhom.palette.headerText ? "#1E293B" : "#F8FAFC";
  return `
    <rect x="${x}" y="${y}" width="${w}" height="${h}" ${rx > 0 ? `rx="${rx}"` : ""} fill="${nhom.palette.header}"/>
    <text x="${x + 14}" y="${y + Math.round(h * 0.67)}" font-size="18" font-weight="800" fill="${txtClr}">${esc(trunc(leftTxt, Math.floor((w - 240) / 9.8)))}</text>
    <text x="${x + w - 14}" y="${y + Math.round(h * 0.67)}" text-anchor="end" font-size="17.5" font-weight="800" fill="${rightClr}">${esc(rightTxt)}</text>
  `;
}

function fmtSignedDiff(v) {
  const n = num(v);
  if (n >= -0.005) return `+${fmtNum(Math.max(0, n))}`;
  return `-${fmtNum(Math.abs(n))}`;
}

/**
 * Rút gọn tên nhân viên thông minh theo đúng quy tắc phân biệt:
 * 1) Mặc định lấy tên (từ cuối)
 * 2) Nếu trùng tên -> thêm tên đệm (2 từ cuối)
 * 3) Nếu vẫn trùng cả tên đệm -> thêm chữ cái đầu của họ (VD: "N. Văn Tuấn")
 * 4) Nếu vẫn trùng chữ cái đầu họ -> giữ họ đầy đủ (VD: "Nguyễn Văn Tuấn")
 */
export function formatShortEmployeeNames(rows) {
  const normKey = (s) =>
    str(s)
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/[đĐ]/g, "d")
      .toLowerCase()
      .replace(/\s+/g, " ")
      .trim();

  const parsed = (rows || []).map((r) => {
    const raw = str(r?.hoTen || r?.ten || r?.maNV || "").replace(/\s+/g, " ").trim();
    const parts = raw ? raw.split(" ") : ["NV"];
    const last = parts[parts.length - 1];
    const midLast = parts.length >= 2 ? `${parts[parts.length - 2]} ${last}` : last;
    const surInitial = parts.length >= 3 ? `${parts[0].charAt(0).toUpperCase()}. ${parts.slice(1).join(" ")}` : raw;
    return { raw, parts, last, midLast, surInitial };
  });

  const countBy = (arrVals) => {
    const m = new Map();
    for (const v of arrVals) {
      const k = normKey(v);
      m.set(k, (m.get(k) || 0) + 1);
    }
    return m;
  };

  const cLast = countBy(parsed.map((p) => p.last));
  const stage2 = parsed.map((p) => ((cLast.get(normKey(p.last)) || 0) > 1 ? p.midLast : p.last));
  const cMid = countBy(stage2);
  const stage3 = parsed.map((p, i) => {
    if ((cLast.get(normKey(p.last)) || 0) <= 1) return p.last;
    if ((cMid.get(normKey(stage2[i])) || 0) > 1) return p.surInitial;
    return p.midLast;
  });
  const cSur = countBy(stage3);
  return parsed.map((p, i) => {
    if ((cSur.get(normKey(stage3[i])) || 0) > 1) return p.raw;
    return stage3[i];
  });
}

/**
 * Chia đều N nhân viên vào 3 cột (chênh lệch giữa các cột tối đa 1 người).
 */
export function splitIntoThreeBalancedColumns(rows) {
  const list = Array.isArray(rows) ? rows : [];
  const n = list.length;
  const c1 = Math.ceil(n / 3);
  const rem = n - c1;
  const c2 = Math.ceil(rem / 2);
  return [
    list.slice(0, c1),
    list.slice(c1, c1 + c2),
    list.slice(c1 + c2),
  ];
}

function resolveDayEventActive(dataset) {
  const ngay = str(dataset?.ngay).trim();
  const events = arr(dataset?.caiDat?.danhSachEvent);
  if (!ngay || !events.length) return false;
  return events.some((ev) => {
    const start = str(ev?.ngayBatDau).slice(0, 10);
    const end = str(ev?.ngayKetThuc).slice(0, 10);
    return start && end && ngay >= start && ngay <= end;
  });
}

function drawThiDuaDashboardTop({
  width: W,
  pad: PAD,
  dataset,
  items,
  realtime,
  duKien,
  bodyW = null,
  splitHeaderAndBody = false,
}) {
  const isCompactCard = Number.isFinite(bodyW) && bodyW > 0;
  const BX = isCompactCard ? PAD + 12 : PAD;
  const CW = isCompactCard ? bodyW - 24 : W - PAD * 2;
  const dl = obj(dataset?.duLieu);
  const cd = obj(dataset?.caiDat);
  const rev = obj(realtime ? dl.doanhThuRealtime : dl.doanhThu);
  const scaleTarget = phanTramTarget(cd, realtime) / 100;
  const dungDK = !realtime;
  const isNeon = cd.giaoDienHienThi === "toi_neon";

  const soDatThucTe = items.filter((d) => d.daDat).length;
  const tyLeThucTe = items.length > 0 ? Math.round((soDatThucTe / items.length) * 100) : 0;
  const soDatDuKien = items.filter((d) => d.daHoanThanhDuBao).length;
  const tyLeDuKien = items.length > 0 ? Math.round((soDatDuKien / items.length) * 100) : 0;
  const soDat = dungDK ? soDatDuKien : soDatThucTe;
  const soChuaDat = Math.max(0, items.length - soDat);
  const tyLeMonDat = dungDK ? tyLeDuKien : tyLeThucTe;

  const dtQD = num(rev.doanhThuQuyDoi);
  const rawTargetQD = num(rev.targetQuyDoi);
  const targetQD = rawTargetQD * scaleTarget;
  const duKienQD = num(rev.duKienQuyDoi);
  const ptHTQD = targetQD > 0 ? (dtQD / targetQD) * 100 : num(rev.phanTramHTQuyDoi);
  const ptDuKienQD = targetQD > 0 && duKienQD > 0 ? (duKienQD / targetQD) * 100 : ptHTQD;
  const ptBig = realtime ? ptHTQD : duKien ? ptDuKienQD : ptHTQD;

  const luotKhach = num(rev.luotKhach);
  const soBill = num(rev.soBill);
  const ptPVTC = num(rev.phanTramPVTC) || (luotKhach > 0 ? (soBill / luotKhach) * 100 : 0);
  const tangGiam = num(rev.tangGiamCungKy);
  const coTangGiam = Boolean(rev.coTangGiam) || Math.abs(tangGiam) > 0.0001;
  const tb3Thang = num(rev.tb3Thang);
  const ssg = num(rev.ssg ?? rev.phanTramSSG);
  const coSsg = Math.abs(ssg) > 0.0001;
  const cungKy = num(rev.doanhThuCungKy ?? rev.cungKy);

  const storeTitle = str(dataset?.donVi || dataset?.tenSieuThi || "").trim() || "ĐIỆN MÁY XANH";
  const dateVN = fmtDateVN(dataset?.ngay);
  const dateShort = dateVN.length >= 5 ? dateVN.slice(0, 5) : dateVN;
  const monthVN = dateVN.length >= 10 ? dateVN.slice(3, 10) : dateVN;
  const updatedStr = fmtUpdatedVN(dataset?.capNhatLuc);
  const updatedTime = /\d{2}:\d{2}/.exec(updatedStr)?.[0] || updatedStr;

  let headerSvg = "";
  const hdrH = 92;
  const gradId = isNeon ? "appBannerNeon" : "dmxTopGrad";
  headerSvg += `<defs>
    <linearGradient id="${gradId}" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="${isNeon ? "#0F172A" : "#083A8C"}"/>
      <stop offset="65%" stop-color="${isNeon ? "#1E3A8A" : "#0E56BD"}"/>
      <stop offset="100%" stop-color="${isNeon ? "#0F172A" : "#093988"}"/>
    </linearGradient>
    <linearGradient id="kpiGreenGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#0B6B3A"/>
      <stop offset="100%" stop-color="#168A4E"/>
    </linearGradient>
    <linearGradient id="kpiBlueGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#0D52A1"/>
      <stop offset="100%" stop-color="#1570D1"/>
    </linearGradient>
    <linearGradient id="timeBarGrad" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#22A94B"/>
      <stop offset="100%" stop-color="#4ADE80"/>
    </linearGradient>
  </defs>`;

  // 1. HEADER BANNER (Tiêu đề & tên siêu thị + sọc chéo vàng + Ngày & Cập nhật)
  headerSvg += `<rect x="0" y="0" width="${W}" height="${hdrH}" fill="url(#${gradId})"/>`;
  const diagX = W - 216;
  headerSvg += `<polygon points="${diagX},0 ${diagX + 18},0 ${diagX - 8},${hdrH} ${diagX - 26},${hdrH}" fill="#FFD914"/>`;
  headerSvg += `<polygon points="${diagX + 18},0 ${W},0 ${W},${hdrH} ${diagX - 8},${hdrH}" fill="#072D6B" fill-opacity="0.72"/>`;

  const centerX = Math.round((diagX - 26) / 2);
  const modeTitle = realtime
    ? "BÁO CÁO THI ĐUA – REALTIME"
    : "BÁO CÁO THI ĐUA – LŨY KẾ";
  headerSvg += `<text x="${centerX}" y="42" text-anchor="middle" font-size="26" font-weight="900" fill="#FFFFFF">${esc(modeTitle)}</text>`;
  headerSvg += `<text x="${centerX}" y="70" text-anchor="middle" font-size="16" font-weight="700" fill="#E0F2FE">${esc(trunc(storeTitle, 52))}</text>`;

  const rx = diagX + 14;
  headerSvg += `<rect x="${rx}" y="20" width="16" height="15" rx="2.5" fill="none" stroke="#E0F2FE" stroke-width="1.6"/>`;
  headerSvg += `<line x1="${rx}" y1="25" x2="${rx + 16}" y2="25" stroke="#E0F2FE" stroke-width="1.4"/>`;
  headerSvg += `<text x="${rx + 22}" y="33" font-size="14.5" font-weight="700" fill="#FFFFFF">Ngày: ${esc(dateVN)}</text>`;

  headerSvg += `<circle cx="${rx + 8}" cy="61" r="7.5" fill="none" stroke="#E0F2FE" stroke-width="1.6"/>`;
  headerSvg += `<path d="M${rx + 8} 56.5 V61 L${rx + 11.5} 63" fill="none" stroke="#E0F2FE" stroke-width="1.5" stroke-linecap="round"/>`;
  headerSvg += `<text x="${rx + 22}" y="66" font-size="14.5" font-weight="700" fill="#E0F2FE">Cập nhật: ${esc(updatedTime || "—")}</text>`;

  const bodyStartY = isCompactCard ? hdrH + 26 : hdrH + 14;
  let y = bodyStartY;
  let s = "";

  // 2. HÀNG 1: 3 THẺ KPI LỚN
  const g1 = isCompactCard ? 10 : 12;
  const w1 = (CW - g1 * 2) / 3;
  const h1 = isCompactCard ? 124 : 132;
  const kpiBigFs = isCompactCard ? 40 : 46;
  const kpiUnitFs = isCompactCard ? 24 : 28;
  const kpiLblFs = isCompactCard ? 14.5 : 16.5;
  const kpiSubFs = isCompactCard ? 16 : 18.5;

  // Card 1: DT QUY ĐỔI
  const c1x = BX;
  s += `<rect x="${c1x}" y="${y}" width="${w1}" height="${h1}" rx="12" fill="url(#kpiGreenGrad)"/>`;
  s += `<ellipse cx="${c1x + 30}" cy="${y + 48}" rx="13" ry="5.2" fill="none" stroke="#FFFFFF" stroke-width="2.3"/>`;
  s += `<path d="M${c1x + 17} ${y + 48} v11 c0 3 5.8 5.2 13 5.2 s13 -2.2 13 -5.2 v-11" fill="none" stroke="#FFFFFF" stroke-width="2.3"/>`;
  s += `<path d="M${c1x + 17} ${y + 59} v11 c0 3 5.8 5.2 13 5.2 s13 -2.2 13 -5.2 v-11" fill="none" stroke="#FFFFFF" stroke-width="2.3"/>`;
  s += `<text x="${c1x + w1 * 0.57}" y="${y + 27}" text-anchor="middle" font-size="${kpiLblFs}" font-weight="800" fill="#D1FAE5">DT QUY ĐỔI</text>`;
  s += `<text x="${c1x + w1 * 0.57}" y="${y + (isCompactCard ? 76 : 82)}" text-anchor="middle" font-size="${kpiBigFs}" font-weight="900" fill="#FFFFFF">${esc(fmtInt(dtQD))} <tspan font-size="${kpiUnitFs}" font-weight="800">tr</tspan></text>`;
  const c1Sub = duKienQD > 0 ? `DTDK: ${fmtInt(duKienQD)} tr` : `Target: ${fmtInt(targetQD)} tr`;
  s += `<text x="${c1x + w1 * 0.57}" y="${y + (isCompactCard ? 106 : 114)}" text-anchor="middle" font-size="${kpiSubFs}" font-weight="800" fill="#FFD43B">${esc(c1Sub)}</text>`;

  // Card 2: % HT TARGET NGÀY / THÁNG
  const c2x = BX + w1 + g1;
  s += `<rect x="${c2x}" y="${y}" width="${w1}" height="${h1}" rx="12" fill="url(#kpiBlueGrad)"/>`;
  s += `<rect x="${c2x + 18}" y="${y + 64}" width="6.5" height="16" rx="1.5" fill="#FFFFFF"/>`;
  s += `<rect x="${c2x + 27}" y="${y + 54}" width="6.5" height="26" rx="1.5" fill="#FFFFFF"/>`;
  s += `<rect x="${c2x + 36}" y="${y + 42}" width="6.5" height="38" rx="1.5" fill="#FFFFFF"/>`;
  const c2Lbl = realtime ? "% HT TARGET NGÀY" : duKien ? "% HT QĐ DỰ KIẾN" : "% HT TARGET THÁNG";
  const c2Sub = realtime ? `Target ngày: ${fmtInt(targetQD)} tr` : `Target tháng: ${fmtInt(targetQD)} tr`;
  s += `<text x="${c2x + w1 * 0.57}" y="${y + 27}" text-anchor="middle" font-size="${kpiLblFs}" font-weight="800" fill="#DBEAFE">${esc(c2Lbl)}</text>`;
  s += `<text x="${c2x + w1 * 0.57}" y="${y + (isCompactCard ? 76 : 82)}" text-anchor="middle" font-size="${kpiBigFs}" font-weight="900" fill="#FFFFFF">${esc(fmtPct(ptBig, 1))}</text>`;
  s += `<text x="${c2x + w1 * 0.57}" y="${y + (isCompactCard ? 106 : 114)}" text-anchor="middle" font-size="${kpiSubFs}" font-weight="800" fill="#FFD43B">${esc(c2Sub)}</text>`;

  // Card 3: THI ĐUA HOÀN THÀNH
  const c3x = BX + (w1 + g1) * 2;
  s += `<rect x="${c3x}" y="${y}" width="${w1}" height="${h1}" rx="12" fill="#FFF9E0" stroke="#E8C97A" stroke-width="1.4"/>`;
  s += `<path d="M${c3x + 21} ${y + 42} h-5.5 c0 8 3 12 7.2 12" fill="none" stroke="#F59E0B" stroke-width="2.6" stroke-linecap="round"/>`;
  s += `<path d="M${c3x + 43} ${y + 42} h5.5 c0 8 -3 12 -7.2 12" fill="none" stroke="#F59E0B" stroke-width="2.6" stroke-linecap="round"/>`;
  s += `<path d="M${c3x + 21} ${y + 39} h22 v12 c0 7.5 -5 13 -11 13 s-11 -5.5 -11 -13 z" fill="#F59E0B"/>`;
  s += `<rect x="${c3x + 29}" y="${y + 63}" width="6" height="9" fill="#D97706"/>`;
  s += `<rect x="${c3x + 22}" y="${y + 72}" width="20" height="4.8" rx="2" fill="#D97706"/>`;
  s += `<text x="${c3x + w1 * 0.58}" y="${y + 27}" text-anchor="middle" font-size="${kpiLblFs}" font-weight="800" fill="#1E293B">THI ĐUA HOÀN THÀNH</text>`;
  s += `<text x="${c3x + w1 * 0.43}" y="${y + (isCompactCard ? 74 : 80)}" text-anchor="middle" font-size="${isCompactCard ? 33 : 38}" font-weight="900" fill="#0F172A">${soDatThucTe}/${items.length}</text>`;
  s += `<line x1="${c3x + w1 * 0.62}" y1="${y + 46}" x2="${c3x + w1 * 0.62}" y2="${y + (isCompactCard ? 80 : 86)}" stroke="#D4B45A" stroke-width="1.5"/>`;
  s += `<text x="${c3x + w1 * 0.81}" y="${y + (isCompactCard ? 69 : 74)}" text-anchor="middle" font-size="${isCompactCard ? 16.5 : 19}" font-weight="800" fill="#1E293B">Tỷ lệ: ${tyLeThucTe}%</text>`;
  s += `<text x="${c3x + w1 * 0.58}" y="${y + (isCompactCard ? 106 : 114)}" text-anchor="middle" font-size="${isCompactCard ? 15 : 17}" font-weight="800" fill="#0D52A1">Dự kiến: ${soDatDuKien}/${items.length} (${tyLeDuKien}%)</text>`;

  y += h1 + 10;

  // 3. HÀNG 2: 4 THẺ CHỈ SỐ PHỤ
  const g2 = isCompactCard ? 8 : 10;
  const w2 = (CW - g2 * 3) / 4;
  const h2 = isCompactCard ? 88 : 94;

  const ssgVal = coSsg
    ? `${ssg > 0 ? "+" : ""}${fmtPct(ssg, 1)}`
    : coTangGiam
      ? `${tangGiam > 0 ? "+" : ""}${fmtPct(tangGiam, 1)}`
      : "—";
  const ssgSub = cungKy > 0 ? `Cùng kỳ: ${fmtInt(cungKy)} tr` : tb3Thang > 0 ? `TB3T: ${fmtInt(tb3Thang)}` : "Chưa có dữ liệu";
  const ssgClr = (coSsg ? ssg : tangGiam) < 0 ? "#BA1C1C" : "#0F172A";

  const tgVal = coTangGiam ? `${tangGiam > 0 ? "+" : ""}${fmtPct(tangGiam, 1)}` : "—";
  const tgClr = tangGiam > 0 ? "#127D3B" : tangGiam < 0 ? "#BA1C1C" : "#0F172A";

  const subCards = [
    {
      bg: "#F2F8FF",
      border: "#D4E5F9",
      icon: "bars",
      label: realtime ? "SSG HÔM NAY" : "SSG LŨY KẾ",
      val: ssgVal,
      valClr: ssgClr,
      sub: ssgSub,
    },
    {
      bg: "#F2F8FF",
      border: "#D4E5F9",
      icon: "users",
      label: "LƯỢT KHÁCH",
      val: fmtInt(luotKhach),
      valClr: "#0F172A",
      sub: `BILL: ${fmtInt(soBill)}`,
    },
    {
      bg: "#FFFDF2",
      border: "#F3E4B5",
      icon: "cart",
      label: realtime ? "TLPVTC HÔM NAY" : "TLPVTC LŨY KẾ",
      val: fmtPct(ptPVTC, 1),
      valClr: "#0F172A",
      sub: `${fmtInt(soBill)} bill / ${fmtInt(luotKhach)} khách`,
    },
    {
      bg: "#F8FAFC",
      border: "#DCE5F0",
      icon: "trend",
      label: "TĂNG/GIẢM CÙNG KỲ",
      val: tgVal,
      valClr: tgClr,
      sub: tb3Thang > 0 ? `TB3T: ${fmtInt(tb3Thang)}` : "TB3T: —",
    },
  ];

  subCards.forEach((sc, idx) => {
    const sx = BX + idx * (w2 + g2);
    s += `<rect x="${sx}" y="${y}" width="${w2}" height="${h2}" rx="10" fill="${sc.bg}" stroke="${sc.border}" stroke-width="1.2"/>`;
    if (sc.icon === "bars") {
      s += `<rect x="${sx + 14}" y="${y + 28}" width="4" height="9" rx="1" fill="#0284C7"/>`;
      s += `<rect x="${sx + 20}" y="${y + 22}" width="4" height="15" rx="1" fill="#0284C7"/>`;
      s += `<rect x="${sx + 26}" y="${y + 16}" width="4" height="21" rx="1" fill="#0284C7"/>`;
    } else if (sc.icon === "users") {
      s += `<circle cx="${sx + 20}" cy="${y + 22}" r="4.2" fill="#0284C7"/>`;
      s += `<path d="M${sx + 13} ${y + 35} c0 -4.2 3.3 -6.5 7 -6.5 s7 2.3 7 6.5" fill="#0284C7"/>`;
      s += `<circle cx="${sx + 30}" cy="${y + 24}" r="3.2" fill="#38BDF8"/>`;
      s += `<path d="M${sx + 25} ${y + 35} c0 -3.2 2.2 -5 5 -5 s5 1.8 5 5" fill="#38BDF8"/>`;
    } else if (sc.icon === "cart") {
      s += `<path d="M${sx + 12} ${y + 18} h4 l3 12.5 h12.5 l2.8 -8.8 h-14.2 z" fill="#D97706"/>`;
      s += `<path d="M${sx + 12} ${y + 18} h4 l3 12.5 h12.5" fill="none" stroke="#D97706" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/>`;
      s += `<circle cx="${sx + 21}" cy="${y + 35.5}" r="2.2" fill="#D97706"/>`;
      s += `<circle cx="${sx + 30}" cy="${y + 35.5}" r="2.2" fill="#D97706"/>`;
    } else {
      s += `<path d="M${sx + 13} ${y + 34} L${sx + 20} ${y + 25} L${sx + 26} ${y + 29} L${sx + 34} ${y + 18}" fill="none" stroke="#DC2626" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>`;
      s += `<path d="M${sx + 29} ${y + 18} H${sx + 34} V${y + 23}" fill="none" stroke="#DC2626" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>`;
    }
    const tx = sx + w2 * 0.57;
    s += `<text x="${tx}" y="${y + 23}" text-anchor="middle" font-size="${isCompactCard ? 12.8 : 14.5}" font-weight="800" fill="#1E293B">${esc(sc.label)}</text>`;
    s += `<text x="${tx}" y="${y + (isCompactCard ? 55 : 59)}" text-anchor="middle" font-size="${isCompactCard ? 26 : 29}" font-weight="900" fill="${sc.valClr}">${esc(sc.val)}</text>`;
    s += `<text x="${tx}" y="${y + (isCompactCard ? 77 : 82)}" text-anchor="middle" font-size="${isCompactCard ? 13.5 : 15}" font-weight="700" fill="#475569">${esc(sc.sub)}</text>`;
  });

  y += h2 + 10;

  // 4. HÀNG 3: QUỸ GIỜ BÁN HÀNG / QUỸ THỜI GIAN TRONG THÁNG
  const hTime = 82;
  const pctTime = Math.max(
    0,
    Math.min(
      100,
      Math.round(
        num(rev.phanTramTienDoThang) ||
          (realtime
            ? (() => {
                const m = /^(\d{2}):(\d{2})/.exec(updatedTime);
                if (!m) return 50;
                const mins = Number(m[1]) * 60 + Number(m[2]);
                return ((mins - 8 * 60) / (14 * 60)) * 100;
              })()
            : num(rev.tongSoNgay) > 0
              ? (num(rev.soNgayDaQua) / num(rev.tongSoNgay)) * 100
              : 0)
      )
    )
  );

  s += `<rect x="${BX}" y="${y}" width="${CW}" height="${hTime}" rx="10" fill="#FFFFFF" stroke="#CBD5E1" stroke-width="1.2"/>`;
  s += `<rect x="${BX}" y="${y}" width="5" height="${hTime}" rx="2.5" fill="#FACC15"/>`;

  let timeTitle = "";
  let timeLeftSub = "";
  let timeRightSub = "";
  if (realtime) {
    timeTitle = "QUỸ GIỜ BÁN HÀNG TRONG NGÀY (08:00 – 22:00 = 100%)";
    const totalMins = 14 * 60;
    const remMins = Math.max(0, Math.round(totalMins * (1 - pctTime / 100)));
    const rh = Math.floor(remMins / 60);
    const rm = remMins % 60;
    timeLeftSub = `${updatedTime ? `Lúc ${updatedTime}: ` : ""}đã qua ${pctTime}% quỹ giờ – còn ${rh}h${String(rm).padStart(2, "0")} bán hàng`;
    const dkVal = duKienQD > 0 ? duKienQD : pctTime > 0 ? (dtQD * 100) / pctTime : dtQD;
    const dkPct = targetQD > 0 ? Math.round((dkVal / targetQD) * 100) : Math.round(ptHTQD);
    timeRightSub = `Dự kiến cuối ngày: ${fmtInt(dkVal)} tr (${dkPct}% target)`;
  } else {
    const soNgay = Math.round(num(rev.soNgayDaQua));
    const tongNgay = Math.round(num(rev.tongSoNgay)) || 30;
    const conNgay = Math.max(0, tongNgay - soNgay);
    timeTitle = `QUỸ THỜI GIAN TRONG THÁNG (${soNgay}/${tongNgay} ngày = 100%)`;
    timeLeftSub = `Đã qua ${pctTime}% quỹ thời gian – còn ${conNgay} ngày bán hàng`;
    const dkVal = duKienQD > 0 ? duKienQD : pctTime > 0 ? (dtQD * 100) / pctTime : dtQD;
    const dkPct = targetQD > 0 ? Math.round((dkVal / targetQD) * 100) : Math.round(ptDuKienQD);
    timeRightSub = `Dự kiến cuối tháng: ${fmtInt(dkVal)} tr (${dkPct}% target)`;
  }

  s += `<text x="${BX + 16}" y="${y + 22}" font-size="${isCompactCard ? 13.5 : 14}" font-weight="800" fill="#1E293B">${esc(timeTitle)}</text>`;
  const barX = BX + 16;
  const pillW = 114;
  const barW = CW - 32 - pillW - 12;
  const barY = y + 33;
  s += `<rect x="${barX}" y="${barY}" width="${barW}" height="15" rx="7.5" fill="#E2E8F0"/>`;
  if (pctTime > 0) {
    const fw = Math.max(15, Math.round((barW * pctTime) / 100));
    s += `<rect x="${barX}" y="${barY}" width="${fw}" height="15" rx="7.5" fill="url(#timeBarGrad)"/>`;
  }
  const pillX = barX + barW + 12;
  s += `<rect x="${pillX}" y="${barY - 6}" width="${pillW}" height="27" rx="8" fill="#EDF2F7" stroke="#CBD5E1" stroke-width="1"/>`;
  s += `<text x="${pillX + pillW / 2}" y="${barY + 12}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#0F172A">Đã qua: ${pctTime}%</text>`;

  s += `<text x="${BX + 16}" y="${y + 70}" font-size="${isCompactCard ? 12.5 : 13.5}" font-weight="600" fill="#475569">${esc(timeLeftSub)}</text>`;
  s += `<text x="${BX + CW - 14}" y="${y + 70}" text-anchor="end" font-size="${isCompactCard ? 12.8 : 13.8}" font-weight="800" fill="#0E56BD">${esc(timeRightSub)}</text>`;

  y += hTime + 10;

  // 5. HÀNG 4: BẢNG XẾP HẠNG NHÂN VIÊN 3 CỘT ĐỀU NHAU (CHIA KHUNG RÕ RÀNG)
  const empData = buildEmployeeRankingData(dataset, { realtime });
  const empRows = empData.rows || [];
  if (empRows.length > 0) {
    const shortNames = formatShortEmployeeNames(empRows);
    const enriched = empRows.map((r, i) => ({
      ...r,
      rank: i + 1,
      shortName: shortNames[i] || r.hoTen,
    }));
    const cols3 = splitIntoThreeBalancedColumns(enriched);
    const maxPerCol = Math.max(1, cols3[0].length, cols3[1].length, cols3[2].length);
    const empHdrH = 38;
    const empRowH = 31;
    const empBodyH = maxPerCol * empRowH + 8;
    const empTotalH = empHdrH + empBodyH;
    const isEvent = resolveDayEventActive(dataset);
    const tongDTNV = empData.tongDT || empRows.reduce((acc, r) => acc + num(r.dtQD), 0);
    const perStaffTarget = targetQD > 0 && empRows.length > 0 ? targetQD / empRows.length : 0;
    const maxEmpDT = Math.max(1, ...empRows.map((r) => Math.max(0, num(r.dtQD))));

    s += `<rect x="${BX}" y="${y}" width="${CW}" height="${empTotalH}" rx="10" fill="#FFFFFF" stroke="#94A3B8" stroke-width="1.5"/>`;
    s += `<path d="M${BX + 10} ${y} H${BX + CW - 10} Q${BX + CW} ${y} ${BX + CW} ${y + 10} V${y + empHdrH} H${BX} V${y + 10} Q${BX} ${y} ${BX + 10} ${y} Z" fill="#FFD43B"/>`;
    s += `<line x1="${BX}" y1="${y + empHdrH}" x2="${BX + CW}" y2="${y + empHdrH}" stroke="#94A3B8" stroke-width="1.2"/>`;

    const empTitle = realtime
      ? `DOANH THU NHÂN VIÊN TRONG NGÀY ${dateShort}`
      : `DOANH THU NHÂN VIÊN LŨY KẾ THÁNG ${monthVN}`;
    s += `<text x="${BX + 14}" y="${y + 25}" font-size="${isCompactCard ? 14.5 : 15.5}" font-weight="900" fill="#0F172A">${esc(empTitle)}</text>`;
    const empMetaRight = `Tổng: ${fmtInt(tongDTNV)} tr   |   ${empRows.length} NV`;
    if (isEvent) {
      const fullTxt = `NGÀY EVENT   |   ${empMetaRight}`;
      const starX = BX + CW - 14 - fullTxt.length * 7.6 - 10;
      s += drawSvgStar(starX, y + 20, 6, "#0F172A");
      s += `<text x="${BX + CW - 14}" y="${y + 25}" text-anchor="end" font-size="${isCompactCard ? 13.5 : 14.5}" font-weight="800" fill="#0F172A">${esc(fullTxt)}</text>`;
    } else {
      s += `<text x="${BX + CW - 14}" y="${y + 25}" text-anchor="end" font-size="${isCompactCard ? 13.5 : 14.5}" font-weight="800" fill="#0F172A">${esc(empMetaRight)}</text>`;
    }

    const colW3 = CW / 3;
    const bodyStartYEmp = y + empHdrH + 4;

    cols3.forEach((colList, ci) => {
      const colLeft = BX + ci * colW3;
      const cx = colLeft + 8;
      const innerColW = colW3 - 16;

      colList.forEach((emp, ri) => {
        const ry = bodyStartYEmp + ri * empRowH;
        const rowBg = ri % 2 === 1 ? "#F1F5F9" : "#FFFFFF";
        s += `<rect x="${colLeft + 1}" y="${ry}" width="${colW3 - 2}" height="${empRowH}" fill="${rowBg}"/>`;
        if (ri < maxPerCol - 1) {
          s += `<line x1="${colLeft + 2}" y1="${ry + empRowH}" x2="${colLeft + colW3 - 2}" y2="${ry + empRowH}" stroke="#CBD5E1" stroke-width="0.9"/>`;
        }
        const midY = ry + 20;
        if (emp.rank <= 3) {
          const badgeClr = emp.rank === 1 ? "#F59E0B" : emp.rank === 2 ? "#94A3B8" : "#D97706";
          s += `<circle cx="${cx + 10}" cy="${midY - 4.5}" r="9.5" fill="${badgeClr}"/>`;
          s += `<text x="${cx + 10}" y="${midY + 0.5}" text-anchor="middle" font-size="12" font-weight="900" fill="#FFFFFF">${emp.rank}</text>`;
        } else {
          s += `<text x="${cx + 10}" y="${midY}" text-anchor="middle" font-size="13" font-weight="700" fill="#475569">${emp.rank}</text>`;
        }

        const nameX = cx + 24;
        const nameMaxW = Math.min(isCompactCard ? 84 : 96, Math.round(innerColW * 0.30));
        s += `<text x="${nameX}" y="${midY}" font-size="${isCompactCard ? 12.8 : 13.8}" font-weight="800" fill="#0F172A">${esc(trunc(emp.shortName, Math.floor(nameMaxW / 7.2)))}</text>`;

        const barLeft = nameX + nameMaxW + 4;
        const rightZoneW = isCompactCard ? 96 : 108;
        const miniBarMaxW = Math.max(22, innerColW - (barLeft - cx) - rightZoneW);
        const dtVal = num(emp.dtQD);
        const empPct = perStaffTarget > 0
          ? Math.round((dtVal / perStaffTarget) * 100)
          : Math.round(num(emp.phanTramTiTrong));
        const fillRatio = Math.max(0, Math.min(1, dtVal / maxEmpDT));
        const barClr = (perStaffTarget > 0 ? empPct >= 100 : emp.rank <= 3) ? "#59B368" : "#F4C28E";
        if (fillRatio > 0.005) {
          const fw = Math.max(5, Math.round(miniBarMaxW * fillRatio));
          s += `<rect x="${barLeft}" y="${ry + 8}" width="${fw}" height="15" rx="3.5" fill="${barClr}"/>`;
        } else {
          s += `<rect x="${barLeft}" y="${ry + 8}" width="3" height="15" rx="1.5" fill="#CBD5E1"/>`;
        }

        const dtX = cx + innerColW - (isCompactCard ? 42 : 48);
        s += `<text x="${dtX}" y="${midY}" text-anchor="end" font-size="${isCompactCard ? 12.8 : 13.8}" font-weight="800" fill="${dtVal < 0 ? "#DC2626" : "#0F172A"}">${esc(fmtInt(dtVal))} tr</text>`;
        const pctClr = (perStaffTarget > 0 ? empPct >= 100 : empPct >= 10) ? "#15803D" : "#DC2626";
        s += `<text x="${cx + innerColW}" y="${midY}" text-anchor="end" font-size="${isCompactCard ? 12.5 : 13.5}" font-weight="800" fill="${pctClr}">${empPct}%</text>`;
      });

      if (ci > 0) {
        s += `<line x1="${colLeft}" y1="${y + empHdrH}" x2="${colLeft}" y2="${y + empTotalH}" stroke="#CBD5E1" stroke-width="1.2"/>`;
      }
    });

    // Viền ngoài vẽ sau cùng để khung luôn sắc nét
    s += `<rect x="${BX}" y="${y}" width="${CW}" height="${empTotalH}" rx="10" fill="none" stroke="#94A3B8" stroke-width="1.5"/>`;

    y += empTotalH + 10;
  }

  // 6. HÀNG 5: KẾT QUẢ THI ĐUA THEO MÔN
  s += `<text x="${BX}" y="${y + 19}" font-size="${isCompactCard ? 17.5 : 19}" font-weight="900" fill="#0F172A">KẾT QUẢ THI ĐUA THEO MÔN</text>`;
  y += 28;

  const sumH = isCompactCard ? 74 : 80;
  const donutZoneW = isCompactCard ? 156 : 178;
  const sumCardsW = CW - donutZoneW - 12;
  const sumGap = isCompactCard ? 8 : 10;
  const sumW = (sumCardsW - sumGap * 2) / 3;

  const sumCards = [
    { iconBg: "#1D63D6", sym: "target", val: `${items.length} môn`, sub: "Tổng số môn thi đua", valClr: "#0F172A" },
    { iconBg: "#229A48", sym: "check", val: `${soDat} môn`, sub: dungDK ? "ĐK đạt (≥100%)" : "Đạt (≥100%)", valClr: "#15803D" },
    { iconBg: "#DC2626", sym: "cross", val: `${soChuaDat} môn`, sub: dungDK ? "ĐK chưa đạt" : "Chưa đạt", valClr: "#DC2626" },
  ];
  sumCards.forEach((sc, idx) => {
    const sx = BX + idx * (sumW + sumGap);
    s += `<rect x="${sx}" y="${y}" width="${sumW}" height="${sumH}" rx="10" fill="#FFFFFF" stroke="#CBD5E1" stroke-width="1.2"/>`;
    const iconSize = isCompactCard ? 38 : 44;
    const iconY = y + (sumH - iconSize) / 2;
    s += `<rect x="${sx + 10}" y="${iconY}" width="${iconSize}" height="${iconSize}" rx="9" fill="${sc.iconBg}"/>`;
    const icx = sx + 10 + iconSize / 2;
    const icy = iconY + iconSize / 2;
    if (sc.sym === "target") {
      s += `<circle cx="${icx}" cy="${icy}" r="10.5" fill="none" stroke="#FFFFFF" stroke-width="2.4"/>`;
      s += `<circle cx="${icx}" cy="${icy}" r="4.8" fill="none" stroke="#FFFFFF" stroke-width="2.4"/>`;
    } else if (sc.sym === "check") {
      s += `<path d="M${icx - 8} ${icy} l5.5 5.5 l11 -11" fill="none" stroke="#FFFFFF" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round"/>`;
    } else {
      s += `<path d="M${icx - 7.5} ${icy - 7.5} l15 15 M${icx + 7.5} ${icy - 7.5} l-15 15" fill="none" stroke="#FFFFFF" stroke-width="3.2" stroke-linecap="round"/>`;
    }
    const textX = sx + 10 + iconSize + 10;
    s += `<text x="${textX}" y="${y + (isCompactCard ? 34 : 38)}" font-size="${isCompactCard ? 22 : 26}" font-weight="900" fill="${sc.valClr}">${esc(sc.val)}</text>`;
    s += `<text x="${textX}" y="${y + (isCompactCard ? 56 : 62)}" font-size="${isCompactCard ? 13.5 : 15.5}" font-weight="700" fill="#475569">${esc(sc.sub)}</text>`;
  });

  const dcx = BX + sumCardsW + (isCompactCard ? 44 : 52);
  const dcy = y + sumH / 2;
  const dr = isCompactCard ? 30 : 33;
  const circ = 2 * Math.PI * dr;
  const dash = (circ * Math.max(0, Math.min(100, tyLeMonDat))) / 100;
  s += `<circle cx="${dcx}" cy="${dcy}" r="${dr}" fill="none" stroke="#CBD5E1" stroke-width="7.5"/>`;
  if (dash > 0.5) {
    s += `<circle cx="${dcx}" cy="${dcy}" r="${dr}" fill="none" stroke="#229A48" stroke-width="7.5" stroke-dasharray="${dash.toFixed(1)} ${circ.toFixed(1)}" transform="rotate(-90 ${dcx} ${dcy})" stroke-linecap="round"/>`;
  }
  s += `<text x="${dcx}" y="${dcy + 6}" text-anchor="middle" font-size="${isCompactCard ? 16.5 : 18.5}" font-weight="900" fill="#15803D">${tyLeMonDat}%</text>`;
  s += `<text x="${dcx + (isCompactCard ? 38 : 44)}" y="${dcy - 3}" font-size="${isCompactCard ? 14 : 16}" font-weight="800" fill="#1E293B">Tỷ lệ môn</text>`;
  s += `<text x="${dcx + (isCompactCard ? 38 : 44)}" y="${dcy + 16}" font-size="${isCompactCard ? 14 : 16}" font-weight="800" fill="#1E293B">đạt</text>`;

  y += sumH + 10;

  const metricOf = (d) => (dungDK ? num(d.ptDuKien) : num(d.pt));
  const canDich = items
    .filter((d) => {
      const p = metricOf(d);
      return p >= 85 && p < 99.995;
    })
    .sort((a, b) => metricOf(b) - metricOf(a))
    .slice(0, 3);
  const nguyCo = items
    .filter((d) => metricOf(d) < 50)
    .sort((a, b) => metricOf(a) - metricOf(b))
    .slice(0, 3);

  const hlRows = Math.max(1, canDich.length, nguyCo.length);
  const hlH = 44 + hlRows * 25 + 10;
  const hlW = (CW - 12) / 2;
  const pctTag = dungDK ? "ĐK" : "HT";
  const hlTitleFs = isCompactCard ? 14.5 : 16.5;
  const hlItemFs = isCompactCard ? 14.5 : 16;

  s += `<rect x="${BX}" y="${y}" width="${hlW}" height="${hlH}" rx="10" fill="#EFF6FF" stroke="#BFDBFE" stroke-width="1.2"/>`;
  s += `<path d="M${BX + 14} ${y + 13} h14 v6 c0 4 -3.1 7 -7 7 s-7 -3 -7 -7 z" fill="#F59E0B"/>`;
  s += `<rect x="${BX + 19.5}" y="${y + 26}" width="3" height="4" fill="#D97706"/>`;
  s += `<rect x="${BX + 16}" y="${y + 29.5}" width="10" height="2.5" rx="1" fill="#D97706"/>`;
  s += `<text x="${BX + 35}" y="${y + 27}" font-size="${hlTitleFs}" font-weight="800" fill="#1D4ED8">Cận đích (${pctTag} 85–99%) – Ưu tiên bứt phá</text>`;
  if (!canDich.length) {
    s += `<text x="${BX + 35}" y="${y + 56}" font-size="${hlItemFs}" font-weight="600" fill="#475569">Không có môn nào</text>`;
  } else {
    canDich.forEach((d, idx) => {
      const ly = y + 56 + idx * 25;
      s += `<text x="${BX + 35}" y="${ly}" font-size="${hlItemFs}" font-weight="700" fill="#1E293B">${esc(trunc(d.ten, isCompactCard ? 28 : 32))}</text>`;
      s += `<text x="${BX + hlW - 14}" y="${ly}" text-anchor="end" font-size="${hlItemFs}" font-weight="800" fill="#1D4ED8">${pctTag}: ${Math.round(metricOf(d))}%</text>`;
    });
  }

  const rx2 = BX + hlW + 12;
  s += `<rect x="${rx2}" y="${y}" width="${hlW}" height="${hlH}" rx="10" fill="#FEF2F2" stroke="#FECACA" stroke-width="1.2"/>`;
  s += `<polygon points="${rx2 + 21},${y + 12} ${rx2 + 31},${y + 29} ${rx2 + 11},${y + 29}" fill="#DC2626"/>`;
  s += `<rect x="${rx2 + 20}" y="${y + 18}" width="2" height="6" rx="0.8" fill="#FFFFFF"/>`;
  s += `<circle cx="${rx2 + 21}" cy="${y + 26.2}" r="1.3" fill="#FFFFFF"/>`;
  s += `<text x="${rx2 + 36}" y="${y + 27}" font-size="${hlTitleFs}" font-weight="800" fill="#B91C1C">Nguy cơ không đạt (${pctTag} dưới 50%)</text>`;
  if (!nguyCo.length) {
    s += `<text x="${rx2 + 36}" y="${y + 56}" font-size="${hlItemFs}" font-weight="600" fill="#15803D">Không có môn nào dưới 50%</text>`;
  } else {
    nguyCo.forEach((d, idx) => {
      const ly = y + 56 + idx * 25;
      s += `<text x="${rx2 + 36}" y="${ly}" font-size="${hlItemFs}" font-weight="700" fill="#1E293B">${esc(trunc(d.ten, isCompactCard ? 28 : 32))}</text>`;
      s += `<text x="${rx2 + hlW - 14}" y="${ly}" text-anchor="end" font-size="${hlItemFs}" font-weight="800" fill="#B91C1C">${pctTag}: ${Math.round(metricOf(d))}%</text>`;
    });
  }

  y += hlH + 12;
  if (splitHeaderAndBody) {
    return {
      headerSvg,
      bodySvg: s,
      headerH: hdrH,
      bodyStartY,
      bodyH: y - bodyStartY,
      height: y,
    };
  }
  return { svg: headerSvg + s, height: y };
}

function drawStoreFooterRibbon({ width: W, y, storeName }) {
  const fh = 38;
  const label = str(storeName).trim();
  if (!label) return { svg: "", height: 0 };
  const ribbonW = Math.min(Math.round(W * 0.56), Math.max(260, label.length * 9 + 64));
  const rx = W - ribbonW;
  let s = `<rect x="0" y="${y}" width="${W}" height="${fh}" fill="#F8FAFC"/>`;
  s += `<line x1="0" y1="${y}" x2="${W}" y2="${y}" stroke="#E2E8F0" stroke-width="1"/>`;
  s += `<polygon points="${rx + 22},${y} ${W},${y} ${W},${y + fh} ${rx},${y + fh}" fill="#0B4EA2"/>`;
  s += `<polygon points="${rx + 18},${y} ${rx + 26},${y} ${rx + 4},${y + fh} ${rx - 4},${y + fh}" fill="#1D70D8" fill-opacity="0.7"/>`;
  s += `<text x="${rx + 22 + (ribbonW - 22) / 2}" y="${y + 24.5}" text-anchor="middle" font-size="14" font-weight="800" fill="#FFFFFF">${esc(label)}</text>`;
  return { svg: s, height: fh };
}

function splitRenderEntriesIntoThreeCards(items, groups, measureRow, groupH) {
  const mkRow = (stt, d, palette) => ({
    kind: "row",
    stt,
    item: d,
    palette,
    ...measureRow(d),
  });

  if (items.length === 0) {
    return [[], [], []];
  }

  // Trường hợp chưa chia nhóm: tự chia đều thành 3 bảng
  if (!groups || groups.length === 0) {
    const cards = [[], [], []];
    let idx = 0;
    for (let c = 0; c < 3; c += 1) {
      const rem = items.length - idx;
      const take = rem > 0 ? Math.ceil(rem / (3 - c)) : 0;
      for (let k = 0; k < take; k += 1) {
        const d = items[idx];
        cards[c].push(mkRow(idx + 1, d, getGroupPalette("xam")));
        idx += 1;
      }
    }
    return cards;
  }

  // Helper tách 1 nhóm thành k phần cân bằng
  const splitGroupInto = (g, parts) => {
    const list = g.danhSach || [];
    if (parts <= 1 || list.length <= 1) {
      const out = [{ ...g, danhSach: list, sttBatDau: g.sttBatDau }];
      while (out.length < parts) out.push(null);
      return out;
    }
    const res = [];
    let offset = 0;
    for (let p = 0; p < parts; p += 1) {
      const rem = list.length - offset;
      const take = rem > 0 ? Math.ceil(rem / (parts - p)) : 0;
      const slice = list.slice(offset, offset + take);
      if (slice.length > 0) {
        res.push({
          ...g,
          ten: `${g.ten} (${p + 1}/${parts})`,
          danhSach: slice,
          sttBatDau: g.sttBatDau + offset,
        });
      } else {
        res.push(null);
      }
      offset += take;
    }
    return res;
  };

  let groupBuckets = [[], [], []];
  if (groups.length === 1) {
    const parts = splitGroupInto(groups[0], 3);
    groupBuckets = parts.map((g) => (g ? [g] : []));
  } else if (groups.length === 2) {
    const g0 = groups[0];
    const g1 = groups[1];
    if ((g0.danhSach?.length || 0) >= (g1.danhSach?.length || 0)) {
      const [a, b] = splitGroupInto(g0, 2);
      groupBuckets = [a ? [a] : [], b ? [b] : [], [g1]];
    } else {
      const [a, b] = splitGroupInto(g1, 2);
      groupBuckets = [[g0], a ? [a] : [], b ? [b] : []];
    }
  } else {
    // >= 3 nhóm: phân bổ tham lam vào 3 bảng sao cho chiều cao cân bằng nhất
    const weights = [0, 0, 0];
    groups.forEach((g) => {
      const gWeight = groupH + (g.danhSach || []).reduce((acc, d) => acc + measureRow(d).h, 0);
      let minIdx = 0;
      if (weights[1] < weights[minIdx]) minIdx = 1;
      if (weights[2] < weights[minIdx]) minIdx = 2;
      groupBuckets[minIdx].push(g);
      weights[minIdx] += gWeight;
    });
  }

  return groupBuckets.map((gList) => {
    const entries = [];
    for (const g of gList) {
      entries.push({ kind: "group", nhom: g, h: groupH });
      (g.danhSach || []).forEach((d, idx) => {
        entries.push(mkRow(g.sttBatDau + idx, d, g.palette));
      });
    }
    return entries;
  });
}

function drawCompetitionTableCard({
  x,
  y,
  w,
  cardH,
  entries,
  realtime,
  colW,
  headerH,
  clipId,
  isBento = false,
}) {
  const colX = [];
  let cx = x;
  for (const cw of colW) {
    colX.push(cx);
    cx += cw;
  }

  const hdrFont = isBento ? 15.5 : 18;
  const cellFont = isBento ? 16 : 18.5;
  const pctFont = isBento ? 16.5 : 19;
  const nameLineStep = isBento ? 21 : 24;
  const rx = isBento ? 12 : 10;

  let s = "";
  s += `<defs><clipPath id="${clipId}"><rect x="${x}" y="${y}" width="${w}" height="${cardH}" rx="${rx}"/></clipPath></defs>`;
  s += `<rect x="${x}" y="${y}" width="${w}" height="${cardH}" rx="${rx}" fill="#FFFFFF"/>`;
  s += `<g clip-path="url(#${clipId})">`;

  // Header bảng xám xanh trung tính không trùng màu nhóm hàng
  s += `<rect x="${x}" y="${y}" width="${w}" height="${headerH}" fill="${isBento ? "#DCE6F2" : "#E2E8F0"}"/>`;
  const headers = realtime
    ? [
        { txt: "STT", align: "middle", tx: colX[0] + colW[0] / 2 },
        { txt: "Môn thi đua", align: "start", tx: colX[1] + 10 },
        { txt: "Thực hiện / Target", align: "middle", tx: colX[2] + colW[2] / 2 },
        { txt: "Thừa thiếu", align: "middle", tx: colX[3] + colW[3] / 2 },
        { txt: "Hoàn thành", align: "middle", tx: colX[4] + colW[4] / 2 },
        { txt: "DK cuối ngày", align: "middle", tx: colX[5] + colW[5] / 2 },
        { txt: "Thừa thiếu lũy kế", align: "middle", tx: colX[6] + colW[6] / 2 },
      ]
    : [
        { txt: "STT", align: "middle", tx: colX[0] + colW[0] / 2 },
        { txt: "Môn thi đua", align: "start", tx: colX[1] + 12 },
        { txt: "Thực hiện / Target", align: "middle", tx: colX[2] + colW[2] / 2 },
        { txt: "Thừa thiếu", align: "middle", tx: colX[3] + colW[3] / 2 },
        { txt: "Hoàn thành", align: "middle", tx: colX[4] + colW[4] / 2 },
        { txt: "DK cuối tháng", align: "middle", tx: colX[5] + colW[5] / 2 },
      ];
  headers.forEach((h, idx) => {
    s += `<text x="${h.tx}" y="${y + Math.round(headerH * 0.63)}" text-anchor="${h.align}" font-size="${hdrFont}" font-weight="800" fill="#0F172A">${esc(h.txt)}</text>`;
    if (idx < headers.length - 1) {
      const vx = colX[idx] + colW[idx];
      s += `<line x1="${vx}" y1="${y + 4}" x2="${vx}" y2="${y + headerH - 4}" stroke="#94A3B8" stroke-opacity="0.6" stroke-width="1"/>`;
    }
  });
  s += `<rect x="${x}" y="${y + headerH - 1.5}" width="${w}" height="1.5" fill="#94A3B8"/>`;

  let ry = y + headerH;
  if (!entries || entries.length === 0) {
    s += `<rect x="${x}" y="${ry}" width="${w}" height="58" fill="#FFFFFF"/>`;
    s += `<text x="${x + w / 2}" y="${ry + 35}" text-anchor="middle" font-size="15" font-weight="600" fill="#64748B">Chưa có môn thi đua nào trong danh sách.</text>`;
  } else {
    let rowVisualIdx = 0;
    for (const entry of entries) {
      if (entry.kind === "group") {
        s += drawGroupHeaderBar({
          x,
          y: ry,
          w,
          h: entry.h,
          nhom: entry.nhom,
          useDuKien: true,
          rx: 0,
        });
        ry += entry.h;
        continue;
      }

      const { stt, item: d, lines, h } = entry;
      const stHT = statusColor(d.pt);
      const stDK = statusColor(d.ptDuKien);
      const isAchieved = d.daHoanThanhDuBao || d.daDat;
      const rowBg = isAchieved
        ? isBento ? "#E4F8EC" : "#EDFBF2"
        : rowVisualIdx % 2 === 0
          ? "#FFFFFF"
          : isBento ? "#F1F5F9" : "#F8FAFC";
      rowVisualIdx += 1;
      s += `<rect x="${x}" y="${ry}" width="${w}" height="${h}" fill="${rowBg}"/>`;
      if (isBento && isAchieved) {
        s += `<rect x="${x}" y="${ry}" width="4" height="${h}" fill="#16A34A"/>`;
      }

      // Cột 0: STT
      s += `<text x="${colX[0] + colW[0] / 2}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${cellFont}" font-weight="700" fill="#334155">${stt}</text>`;

      // Cột 1: Tên môn thi đua
      const nameColor = d.coSao ? "#DC2626" : "#0F172A";
      const startNameY = ry + (h - (lines.length - 1) * nameLineStep) / 2 + 6;
      lines.forEach((ln, li) => {
        const textX = colX[1] + (isBento ? 10 : 12) + (d.coSao && li === 0 ? 18 : 0);
        if (d.coSao && li === 0) {
          s += drawSvgStar(colX[1] + (isBento ? 16 : 19), startNameY - 5.5, isBento ? 6.2 : 7.2, "#DC2626");
        }
        s += `<text x="${textX}" y="${startNameY + li * nameLineStep}" font-size="${cellFont}" font-weight="800" fill="${nameColor}">${esc(ln)}</text>`;
      });

      // Cột 2: Thực hiện / Target
      const col2Mid = colX[2] + colW[2] / 2;
      s += `<text x="${col2Mid}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${cellFont}" font-weight="800" fill="${d.th < 0 ? "#DC2626" : "#0F172A"}">${esc(`${fmtNum(d.th)} / ${fmtNum(d.tg)}`)}</text>`;

      // Cột 3: Thừa thiếu
      const col3Mid = colX[3] + colW[3] / 2;
      const diffOk = d.chenhLech >= -0.005;
      const diffClr = diffOk ? "#15803D" : "#DC2626";
      s += `<text x="${col3Mid}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${cellFont}" font-weight="800" fill="${diffClr}">${esc(fmtSignedDiff(d.chenhLech))}</text>`;

      // Cột 4: Hoàn thành (%)
      const col4Mid = colX[4] + colW[4] / 2;
      s += `<text x="${col4Mid}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${pctFont}" font-weight="800" fill="${stHT.fg}">${esc(fmtPct(d.pt))}</text>`;

      // Cột 5: DK cuối ngày (Realtime) / DK cuối tháng (Lũy kế)
      const col5Mid = colX[5] + colW[5] / 2;
      const dkRounded = `${Math.round(d.ptDuKien)}%`;
      if (d.daHoanThanhDuBao) {
        s += `<text x="${col5Mid - 8}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${pctFont}" font-weight="800" fill="#15803D">${esc(dkRounded)}</text>`;
        s += drawSvgCheck(col5Mid + (isBento ? 24 : 31), ry + h / 2 - 6.5, isBento ? 12.5 : 14, "#15803D");
      } else {
        s += `<text x="${col5Mid}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${pctFont}" font-weight="800" fill="${stDK.fg}">${esc(dkRounded)}</text>`;
      }

      // Cột 6 (Realtime): Thừa thiếu lũy kế (không nền, không gắn chữ tr vì có thể là số lượng)
      if (realtime) {
        const col6Mid = colX[6] + colW[6] / 2;
        if (d.lkThuaThieuSauRT !== null && d.lkThuaThieuSauRT !== undefined) {
          const vLK = num(d.lkThuaThieuSauRT);
          if (vLK >= -0.005) {
            s += `<text x="${col6Mid}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${cellFont}" font-weight="800" fill="#15803D">${esc(`+${fmtNum(Math.max(0, vLK))}`)}</text>`;
          } else {
            s += `<text x="${col6Mid}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${cellFont}" font-weight="800" fill="#DC2626">${esc(`-${fmtNum(Math.abs(vLK))}`)}</text>`;
          }
        } else {
          s += `<text x="${col6Mid}" y="${ry + h / 2 + 6}" text-anchor="middle" font-size="${cellFont}" font-weight="700" fill="#64748B">—</text>`;
        }
      }

      // Vạch ngăn cột dọc + đường kẻ ngang sắc nét
      for (let ci = 0; ci < colW.length - 1; ci++) {
        const vx = colX[ci] + colW[ci];
        s += `<line x1="${vx}" y1="${ry}" x2="${vx}" y2="${ry + h}" stroke="#CBD5E1" stroke-width="${isBento ? 1.1 : 0.9}"/>`;
      }
      s += `<line x1="${x}" y1="${ry + h - 0.5}" x2="${x + w}" y2="${ry + h - 0.5}" stroke="#CBD5E1" stroke-width="${isBento ? 1.1 : 1}"/>`;
      ry += h;
    }
  }

  s += `</g>`;
  s += `<rect x="${x}" y="${y}" width="${w}" height="${cardH}" rx="${rx}" fill="none" stroke="${isBento ? "#94A3B8" : "#CBD5E1"}" stroke-width="${isBento ? 1.8 : 1.3}"/>`;
  return s;
}

function renderThiDuaBangTienDoNhom(dataset, items, groups, { realtime, duKien }, fontFamily) {
  const rawLayout = str(dataset?.caiDat?.kieuBoCucXuatAnh).trim();
  const exportLayout = rawLayout === "luoi_2x2" || rawLayout === "cot_tien_do" ? rawLayout : "doc";

  // === KIỂU 3: THANH TIẾN ĐỘ NGANG (3 môn/hàng, đầu thanh là % thực hiện, ghi rõ % Dự kiến) ===
  if (exportLayout === "cot_tien_do") {
    const W = 1200;
    const PAD = 16;
    const CW = W - PAD * 2; // 1168
    const GROUP_HDR_H = 42;
    const GROUP_PAD = 10;
    const GROUP_GAP = 10;
    const CARD_GAP = 10;
    const COLS = 3;
    const CARD_W = (CW - GROUP_PAD * 2 - CARD_GAP * (COLS - 1)) / COLS; // 376
    const CARD_H = 92;
    const dungDK = !realtime;

    const top = drawThiDuaDashboardTop({ width: W, pad: PAD, dataset, items, realtime, duKien });
    let body = `<defs>
      <linearGradient id="pbarGreen" x1="0" y1="0" x2="1" y2="0"><stop offset="0%" stop-color="#10B981"/><stop offset="100%" stop-color="#16A34A"/></linearGradient>
      <linearGradient id="pbarAmber" x1="0" y1="0" x2="1" y2="0"><stop offset="0%" stop-color="#F59E0B"/><stop offset="100%" stop-color="#EA580C"/></linearGradient>
      <linearGradient id="pbarRed" x1="0" y1="0" x2="1" y2="0"><stop offset="0%" stop-color="#EF4444"/><stop offset="100%" stop-color="#DC2626"/></linearGradient>
    </defs>`;
    body += top.svg;
    let y = top.height;

    const groupsToDraw =
      groups && groups.length > 0
        ? groups
        : [
            {
              ten: realtime ? "DANH SÁCH MÔN THI ĐUA – REALTIME" : "DANH SÁCH MÔN THI ĐUA – LŨY KẾ",
              palette: getGroupPalette("xanh_duong"),
              danhSach: items,
              sttBatDau: 1,
            },
          ];

    groupsToDraw.forEach((g, gi) => {
      const list = g.danhSach || [];
      const rowCount = Math.max(1, Math.ceil(list.length / COLS));
      const bodyH = list.length > 0
        ? GROUP_PAD * 2 + rowCount * CARD_H + Math.max(0, rowCount - 1) * CARD_GAP
        : 66;
      const boxH = GROUP_HDR_H + bodyH;
      const clipId = `clipProgGrp${gi}`;
      const datCnt = list.filter((d) => (dungDK ? d.daHoanThanhDuBao : d.daDat)).length;

      body += `<defs><clipPath id="${clipId}"><rect x="${PAD}" y="${y}" width="${CW}" height="${boxH}" rx="12"/></clipPath></defs>`;
      body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${boxH}" rx="12" fill="#FFFFFF"/>`;
      body += `<g clip-path="url(#${clipId})">`;

      // Thanh tiêu đề màu của nhóm
      const hdrBg = g.palette?.header || "#0D47A1";
      const hdrTxt = g.palette?.headerText || "#FFFFFF";
      body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${GROUP_HDR_H}" fill="${hdrBg}"/>`;
      body += `<text x="${PAD + 14}" y="${y + 27}" font-size="17" font-weight="800" fill="${hdrTxt}">${esc(`${g.ten} (${list.length} môn)`)}</text>`;
      body += `<text x="${PAD + CW - 14}" y="${y + 27}" text-anchor="end" font-size="17" font-weight="800" fill="${hdrTxt}">${esc(`${dungDK ? "Dự kiến đạt" : "Đạt"}: ${datCnt}/${list.length} môn`)}</text>`;

      if (list.length === 0) {
        body += `<text x="${W / 2}" y="${y + GROUP_HDR_H + 38}" text-anchor="middle" font-size="14" font-weight="600" fill="#64748B">Chưa có môn thi đua nào trong nhóm này.</text>`;
      } else {
        list.forEach((d, idx) => {
          const colIdx = idx % COLS;
          const rowIdx = Math.floor(idx / COLS);
          const cx = PAD + GROUP_PAD + colIdx * (CARD_W + CARD_GAP);
          const cy = y + GROUP_HDR_H + GROUP_PAD + rowIdx * (CARD_H + CARD_GAP);
          const stt = (g.sttBatDau || 1) + idx;
          const pctHT = num(d.pt);
          const pctDK = num(d.ptDuKien);
          const isAchActual = d.daDat || pctHT >= 99.995;
          const isAchCard = d.daHoanThanhDuBao || isAchActual;
          const isMidActual = !isAchActual && pctHT >= 50;

          const cardBg = isAchCard ? "#ECFDF3" : "#FFFFFF";
          const cardBorder = isAchCard ? "#86EFAC" : "#CBD5E1";
          body += `<rect x="${cx}" y="${cy}" width="${CARD_W}" height="${CARD_H}" rx="10" fill="${cardBg}" stroke="${cardBorder}" stroke-width="${isAchCard ? 1.5 : 1.3}"/>`;

          // Hàng 1: STT + sao đỏ + Tên môn | % Thực hiện được + dấu tích xanh
          const innerPad = 11;
          const titleY = cy + 22;
          const rightX = cx + CARD_W - innerPad;
          const pctHTStr = fmtPct(pctHT, 1);
          const pctHTClr = isAchActual ? "#15803D" : isMidActual ? "#B45309" : "#DC2626";
          body += `<text x="${rightX}" y="${titleY}" text-anchor="end" font-size="18" font-weight="900" fill="${pctHTClr}">${esc(pctHTStr)}</text>`;
          if (isAchActual) {
            const chkX = rightX - pctHTStr.length * 10.5 - 12;
            const chkY = titleY - 5.5;
            body += `<circle cx="${chkX}" cy="${chkY}" r="7.5" fill="#16A34A"/>`;
            body += `<path d="M${chkX - 3.4} ${chkY + 0.4} l2.4 2.4 l4.6 -5.4" fill="none" stroke="#FFFFFF" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>`;
          }

          const titleLeft = cx + innerPad;
          const maxChars = isAchActual ? 21 : 23;
          const shortName = trunc(d.ten, d.coSao ? maxChars - 2 : maxChars);
          if (d.coSao) {
            body += `<text x="${titleLeft}" y="${titleY}" font-size="15.5" font-weight="800" fill="#0F172A">${stt}. <tspan fill="#DC2626">★ </tspan>${esc(shortName)}</text>`;
          } else {
            body += `<text x="${titleLeft}" y="${titleY}" font-size="15.5" font-weight="800" fill="#0F172A">${stt}. ${esc(shortName)}</text>`;
          }

          // Hàng 2: Thanh tiến độ ngang theo % thực hiện được
          const barX = cx + innerPad;
          const barY = cy + 31;
          const barW = CARD_W - innerPad * 2;
          const barH = 12;
          const trackBg = isAchActual ? "#D1FAE5" : isMidActual ? "#FEF3C7" : "#FEE2E2";
          const barGrad = isAchActual ? "pbarGreen" : isMidActual ? "pbarAmber" : "pbarRed";
          const barStroke = isAchActual ? "rgba(22,163,74,0.30)" : isMidActual ? "rgba(217,119,6,0.30)" : "rgba(220,38,38,0.24)";
          body += `<rect x="${barX}" y="${barY}" width="${barW}" height="${barH}" rx="6" fill="${trackBg}" stroke="${barStroke}" stroke-width="1"/>`;
          const fillPct = Math.max(0, Math.min(100, pctHT));
          if (fillPct > 0.4) {
            const fw = Math.max(10, Math.round((barW * fillPct) / 100));
            body += `<rect x="${barX}" y="${barY}" width="${fw}" height="${barH}" rx="6" fill="url(#${barGrad})"/>`;
          }

          // Hàng 3: Thực hiện / Target | Thừa/thiếu
          const row3Y = cy + 61;
          body += `<text x="${titleLeft}" y="${row3Y}" font-size="13.5" font-weight="700" fill="#1E293B">${esc(`Thực hiện: ${fmtNum(d.th)} / ${fmtNum(d.tg)}`)}</text>`;
          const diffOk = d.chenhLech >= -0.005;
          body += `<text x="${rightX}" y="${row3Y}" text-anchor="end" font-size="14" font-weight="800" fill="${diffOk ? "#15803D" : "#DC2626"}">${esc(fmtSignedDiff(d.chenhLech))}</text>`;

          // Hàng 4: Ghi rõ % Dự kiến | Thừa thiếu lũy kế (Realtime, không gắn chữ tr)
          const row4Y = cy + 81;
          const dkClr = pctDK >= 99.995 ? "#15803D" : pctDK >= 50 ? "#B45309" : "#DC2626";
          const dkLbl = realtime
            ? `Dự kiến: ${Math.round(pctDK)}%${d.daHoanThanhDuBao ? " ✓" : ""}`
            : `Dự kiến cuối tháng: ${Math.round(pctDK)}%${d.daHoanThanhDuBao ? " ✓" : ""}`;
          let lkFullText = "";
          let lkClr = "#15803D";
          if (realtime && d.lkThuaThieuSauRT !== null && d.lkThuaThieuSauRT !== undefined) {
            const vLK = num(d.lkThuaThieuSauRT);
            const lkStr = vLK >= -0.005 ? `+${fmtNum(Math.max(0, vLK))}` : `-${fmtNum(Math.abs(vLK))}`;
            lkClr = vLK >= -0.005 ? "#15803D" : "#DC2626";
            lkFullText = `Thừa thiếu lũy kế: ${lkStr}`;
          }
          let r4Fs = realtime && lkFullText ? 12.5 : 13.5;
          if (realtime && lkFullText) {
            const innerW = rightX - titleLeft;
            while (r4Fs > 10.5 && (dkLbl.length + lkFullText.length) * (r4Fs * 0.57) > innerW - 8) {
              r4Fs -= 0.5;
            }
          }
          body += `<text x="${titleLeft}" y="${row4Y}" font-size="${r4Fs}" font-weight="800" fill="${dkClr}">${esc(dkLbl)}</text>`;
          if (lkFullText) {
            body += `<text x="${rightX}" y="${row4Y}" text-anchor="end" font-size="${r4Fs}" font-weight="800" fill="${lkClr}">${esc(lkFullText)}</text>`;
          }
        });
      }

      body += `</g>`;
      body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${boxH}" rx="12" fill="none" stroke="#94A3B8" stroke-width="1.5"/>`;
      y += boxH + GROUP_GAP;
    });

    return svgShell(W, y + 6, body, { fontFamily, bgFill: "#DFE7F2" });
  }

  // === KIỂU 2: LƯỚI 2x2 (Trên-Trái: Doanh thu & NV | Trên-Phải: Bảng 1 | Dưới-Trái: Bảng 2 | Dưới-Phải: Bảng 3) ===
  if (exportLayout === "luoi_2x2") {
    const W = 1980;
    const PAD = 18;
    const CARD_GAP = 16;
    const cardW = (W - PAD * 2 - CARD_GAP) / 2; // 964

    const top = drawThiDuaDashboardTop({
      width: W,
      pad: PAD,
      dataset,
      items,
      realtime,
      duKien,
      bodyW: cardW,
      splitHeaderAndBody: true,
    });

    const headerH = 48;
    const groupH = 40;
    const colW = realtime
      ? [40, 236, 152, 112, 108, 128, 188] // sum = 964
      : [42, 326, 188, 136, 128, 144]; // sum = 964

    const measureRow = (d) => {
      const maxChars = realtime ? (d.coSao ? 18 : 20) : (d.coSao ? 25 : 28);
      const lines = wrapLines(d.ten, maxChars, 3);
      const h = Math.max(48, lines.length * 21 + 18);
      return { lines, h };
    };

    const cardEntries = splitRenderEntriesIntoThreeCards(items, groups, measureRow, groupH);
    const measureCardH = (entries) => {
      if (!entries || entries.length === 0) return headerH + 58;
      return headerH + entries.reduce((acc, e) => acc + e.h, 0);
    };

    const row1Y = top.headerH + 14;
    const topLeftNaturalH = top.bodyH + 22;
    const topRightNaturalH = measureCardH(cardEntries[0]);
    const row1H = Math.max(topLeftNaturalH, topRightNaturalH);

    const row2Y = row1Y + row1H + CARD_GAP;
    const botLeftNaturalH = measureCardH(cardEntries[1]);
    const botRightNaturalH = measureCardH(cardEntries[2]);
    const row2H = Math.max(botLeftNaturalH, botRightNaturalH);

    let body = top.headerSvg;
    // Khung trắng Top-Left chứa doanh thu + quỹ giờ + nhân viên + tổng hợp thi đua
    body += `<rect x="${PAD}" y="${row1Y}" width="${cardW}" height="${row1H}" rx="12" fill="#FFFFFF" stroke="#94A3B8" stroke-width="1.8"/>`;
    body += top.bodySvg;

    // Top-Right: Bảng 1
    body += drawCompetitionTableCard({
      x: PAD + cardW + CARD_GAP,
      y: row1Y,
      w: cardW,
      cardH: row1H,
      entries: cardEntries[0],
      realtime,
      colW,
      headerH,
      clipId: "clipBentoCard0",
      isBento: true,
    });

    // Bottom-Left: Bảng 2
    body += drawCompetitionTableCard({
      x: PAD,
      y: row2Y,
      w: cardW,
      cardH: row2H,
      entries: cardEntries[1],
      realtime,
      colW,
      headerH,
      clipId: "clipBentoCard1",
      isBento: true,
    });

    // Bottom-Right: Bảng 3
    body += drawCompetitionTableCard({
      x: PAD + cardW + CARD_GAP,
      y: row2Y,
      w: cardW,
      cardH: row2H,
      entries: cardEntries[2],
      realtime,
      colW,
      headerH,
      clipId: "clipBentoCard2",
      isBento: true,
    });

    const totalH = row2Y + row2H + 18;
    return svgShell(W, totalH, body, { fontFamily, bgFill: "#DFE7F2" });
  }

  // === KIỂU 1: ẢNH DỌC TRUYỀN THỐNG (W = 1100) ===
  const W = 1100;
  const PAD = 18;
  const CW = W - PAD * 2; // 1064

  const top = drawThiDuaDashboardTop({ width: W, pad: PAD, dataset, items, realtime, duKien });
  let body = top.svg;
  let y = top.height;

  const colW = realtime
    ? [46, 286, 168, 126, 122, 138, 178] // sum = 1064
    : [48, 366, 206, 152, 138, 154]; // sum = 1064
  const headerH = 54;
  const groupH = 46;

  const measureRow = (d) => {
    const maxChars = realtime ? (d.coSao ? 20 : 22) : (d.coSao ? 27 : 30);
    const lines = wrapLines(d.ten, maxChars, 3);
    const h = Math.max(56, lines.length * 24 + 20);
    return { lines, h };
  };

  let bodyRowsH = 0;
  const renderList = [];
  if (items.length === 0) {
    bodyRowsH = 58;
  } else if (groups.length === 0) {
    items.forEach((d, idx) => {
      const m = measureRow(d);
      renderList.push({ kind: "row", stt: idx + 1, item: d, palette: getGroupPalette("xam"), ...m });
      bodyRowsH += m.h;
    });
  } else {
    for (const g of groups) {
      renderList.push({ kind: "group", nhom: g, h: groupH });
      bodyRowsH += groupH;
      g.danhSach.forEach((d, idx) => {
        const m = measureRow(d);
        renderList.push({ kind: "row", stt: g.sttBatDau + idx, item: d, palette: g.palette, ...m });
        bodyRowsH += m.h;
      });
    }
  }

  const tableH = headerH + bodyRowsH;
  body += drawCompetitionTableCard({
    x: PAD,
    y,
    w: CW,
    cardH: tableH,
    entries: renderList,
    realtime,
    colW,
    headerH,
    clipId: "clipBangTienDo",
    isBento: false,
  });

  y += tableH + 18;
  return svgShell(W, y, body, { fontFamily, bgFill: "#F8FAFC" });
}

function renderThiDuaBang8Cot(dataset, items, groups, { realtime, duKien }, fontFamily) {
  const W = duKien ? 1040 : 940;
  const PAD = 18;
  const CW = W - PAD * 2; // 1004 when duKien (9 cols), 904 otherwise (8 cols)
  const top = drawThiDuaDashboardTop({ width: W, pad: PAD, dataset, items, realtime, duKien });
  let body = top.svg;
  let y = top.height;

  const colW = duKien
    ? [44, 266, 54, 106, 106, 110, 102, 114, 102] // 9 cột (có đủ THỪA/THIẾU + DT/SL DỰ KIẾN + % DỰ KIẾN)
    : [46, 268, 56, 108, 108, 114, 102, 102]; // 8 cột
  const colX = [];
  let cx = PAD;
  for (const w of colW) {
    colX.push(cx);
    cx += w;
  }

  const headerH = 44;
  const groupH = 36;
  const measureRow = (d) => {
    const lines = wrapLines(d.ten, d.coSao ? 25 : 28, 3);
    const h = Math.max(48, lines.length * 18 + 20);
    return { lines, h };
  };

  let bodyRowsH = 0;
  const renderList = [];
  if (items.length === 0) {
    bodyRowsH = 56;
  } else if (groups.length === 0) {
    items.forEach((d, idx) => {
      const m = measureRow(d);
      renderList.push({ kind: "row", stt: idx + 1, item: d, palette: null, ...m });
      bodyRowsH += m.h;
    });
  } else {
    for (const g of groups) {
      renderList.push({ kind: "group", nhom: g, h: groupH });
      bodyRowsH += groupH;
      g.danhSach.forEach((d, idx) => {
        const m = measureRow(d);
        renderList.push({ kind: "row", stt: g.sttBatDau + idx, item: d, palette: g.palette, ...m });
        bodyRowsH += m.h;
      });
    }
  }

  const tableH = headerH + bodyRowsH;
  const clipId = "clipBang8Cot";
  body += `<defs><clipPath id="${clipId}"><rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="9"/></clipPath></defs>`;
  body += `<g clip-path="url(#${clipId})">`;

  // Header xám xanh sáng trung tính (#E2E8F0) để không trùng bất kỳ màu nhóm hàng nào
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${headerH}" fill="#E2E8F0"/>`;
  const colTitles = duKien
    ? ["STT", "NGÀNH HÀNG", "ĐVT", "THỰC HIỆN", "TARGET", "THỪA/THIẾU", "% HT THÁNG", "DT/SL DỰ KIẾN", "% DỰ KIẾN"]
    : [
        "STT",
        "NGÀNH HÀNG",
        "ĐVT",
        "THỰC HIỆN",
        "TARGET",
        "THỪA/THIẾU",
        !realtime ? "% HT THÁNG" : "% HT NGÀY",
        !realtime ? "% DỰ KIẾN" : "THỪA/THIẾU LK",
      ];

  colTitles.forEach((t, i) => {
    const highlight = (duKien && i === 8) || (!duKien && i === 6);
    const tx = i === 1 ? colX[i] + 10 : colX[i] + colW[i] / 2;
    const anchor = i === 1 ? "start" : "middle";
    body += `<text x="${tx}" y="${y + 27}" text-anchor="${anchor}" font-size="11.5" font-weight="800" fill="${highlight ? "#0B4DBB" : "#0F172A"}">${esc(t)}</text>`;
    if (i < colTitles.length - 1) {
      body += `<line x1="${colX[i] + colW[i]}" y1="${y}" x2="${colX[i] + colW[i]}" y2="${y + headerH - 2}" stroke="#94A3B8" stroke-opacity="0.55" stroke-width="1"/>`;
    }
  });
  body += `<rect x="${PAD}" y="${y + headerH - 2}" width="${CW}" height="2" fill="#94A3B8"/>`;

  let ry = y + headerH;
  if (items.length === 0) {
    body += `<rect x="${PAD}" y="${ry}" width="${CW}" height="56" fill="#FFFFFF"/>`;
    body += `<text x="${W / 2}" y="${ry + 33}" text-anchor="middle" font-size="13.5" font-weight="600" fill="#64748B">Chưa có ngành hàng thi đua nào trong danh sách.</text>`;
  } else {
    for (const entry of renderList) {
      if (entry.kind === "group") {
        body += drawGroupHeaderBar({
          x: PAD,
          y: ry,
          w: CW,
          h: entry.h,
          nhom: entry.nhom,
          useDuKien: duKien,
          rx: 0,
        });
        ry += entry.h;
        continue;
      }

      const { stt, item: d, palette, lines, h } = entry;
      const stHT = statusColor(d.pt);
      const stDK = statusColor(d.ptDuKien);
      const stChinh = duKien ? stDK : stHT;
      const rowFill = palette ? palette.rowBg : stChinh.rowBg;
      const borderColor = palette ? palette.border : "#CBD5E1";

      body += `<rect x="${PAD}" y="${ry}" width="${CW}" height="${h}" fill="${rowFill}"/>`;

      const rtColLast =
        d.lkThuaThieuSauRT !== null && d.lkThuaThieuSauRT !== undefined
          ? fmtSignedDiff(d.lkThuaThieuSauRT)
          : "—";

      const vals = duKien
        ? [
            String(stt),
            d.ten,
            d.loaiMaBang,
            fmtNum(d.th),
            fmtNum(d.tg),
            fmtSignedDiff(d.chenhLech),
            fmtPct(d.pt),
            fmtNum(d.dkVal),
            fmtPct(d.ptDuKien),
          ]
        : [
            String(stt),
            d.ten,
            d.loaiMaBang,
            fmtNum(d.th),
            fmtNum(d.tg),
            fmtSignedDiff(d.chenhLech),
            fmtPct(d.pt),
            realtime ? rtColLast : fmtPct(d.ptDuKien),
          ];

      for (let i = 0; i < vals.length; i += 1) {
        if (i > 0) {
          body += `<line x1="${colX[i]}" y1="${ry}" x2="${colX[i]}" y2="${ry + h}" stroke="#D8E1EE" stroke-width="0.8"/>`;
        }
        const midY = ry + h / 2 + 5;
        const isPctBadge = duKien ? i === 6 || i === 8 : i === 6 || (!realtime && i === 7);
        const isRtLkBadge = !duKien && realtime && i === 7;

        if (isPctBadge) {
          const st = (duKien ? i === 8 : i === 7) ? stDK : stHT;
          const bw = colW[i] - 12;
          const bh = 28;
          const bx = colX[i] + 6;
          const by = ry + (h - bh) / 2;
          body += `<rect x="${bx}" y="${by}" width="${bw}" height="${bh}" rx="6" fill="${st.bg}"/>`;
          body += `<text x="${bx + bw / 2}" y="${by + 19}" text-anchor="middle" font-size="13.5" font-weight="800" fill="${st.fg}">${esc(vals[i])}</text>`;
        } else if (isRtLkBadge) {
          const hasLK = d.lkThuaThieuSauRT !== null && d.lkThuaThieuSauRT !== undefined;
          if (hasLK) {
            const okLK = num(d.lkThuaThieuSauRT) >= -0.005;
            const bw = colW[i] - 12;
            const bh = 28;
            const bx = colX[i] + 6;
            const by = ry + (h - bh) / 2;
            body += `<rect x="${bx}" y="${by}" width="${bw}" height="${bh}" rx="6" fill="${okLK ? "#DBFAE6" : "#FFE3E3"}"/>`;
            body += `<text x="${bx + bw / 2}" y="${by + 19}" text-anchor="middle" font-size="13.5" font-weight="800" fill="${okLK ? "#127D3B" : "#BA1C1C"}">${esc(vals[i])}</text>`;
          } else {
            body += `<text x="${colX[i] + colW[i] / 2}" y="${midY}" text-anchor="middle" font-size="13.5" font-weight="700" fill="#64748B">—</text>`;
          }
        } else if (i === 1) {
          const lineStep = 18;
          const startY = ry + (h - (lines.length - 1) * lineStep) / 2 + 5;
          const clr = d.coSao ? "#DC2626" : "#0F172A";
          lines.forEach((ln, li) => {
            const tx = colX[1] + 10 + (d.coSao && li === 0 ? 16 : 0);
            if (d.coSao && li === 0) {
              body += drawSvgStar(colX[1] + 16, startY - 4.5, 5.5, "#DC2626");
            }
            body += `<text x="${tx}" y="${startY + li * lineStep}" font-size="14" font-weight="700" fill="${clr}">${esc(ln)}</text>`;
          });
        } else if (i === 0) {
          body += `<text x="${colX[0] + colW[0] / 2}" y="${midY}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#3730A3">${esc(vals[i])}</text>`;
        } else if (i === 2) {
          body += `<text x="${colX[2] + colW[2] / 2}" y="${midY}" text-anchor="middle" font-size="13" font-weight="700" fill="#64748B">${esc(vals[i])}</text>`;
        } else if (i === 5) {
          const diffClr = d.chenhLech >= -0.005 ? "#127D3B" : "#BA1C1C";
          body += `<text x="${colX[i] + colW[i] - 10}" y="${midY}" text-anchor="end" font-size="14" font-weight="800" fill="${diffClr}">${esc(vals[i])}</text>`;
        } else {
          let clr = "#0F172A";
          if (i === 3 && d.th < 0) clr = "#BA1C1C";
          else if (duKien && i === 7) clr = stDK.fg;
          body += `<text x="${colX[i] + colW[i] - 10}" y="${midY}" text-anchor="end" font-size="14" font-weight="700" fill="${clr}">${esc(vals[i])}</text>`;
        }
      }
      body += `<line x1="${PAD}" y1="${ry + h - 0.5}" x2="${PAD + CW}" y2="${ry + h - 0.5}" stroke="${borderColor}" stroke-width="0.9"/>`;
      ry += h;
    }
  }

  body += `</g>`;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="9" fill="none" stroke="#CBD5E1" stroke-width="1.2"/>`;
  y += tableH + 18;
  return svgShell(W, y, body, { fontFamily, bgFill: "#F8FAFC" });
}

function drawTheGonCard({ x, y, w, h, item: d, duKien, palette }) {
  const ptMain = duKien ? d.ptDuKien : d.pt;
  const st = statusColor(ptMain);
  const bg = palette ? palette.rowBg : duKien ? "#FFFFFF" : st.rowBg;
  const stroke = palette ? palette.border : st.bar;
  const strokeOpacity = palette ? "1" : "0.45";
  const pad = 11;
  const innerX = x + (palette ? pad + 3 : pad);
  const innerW = w - (palette ? pad * 2 + 3 : pad * 2);

  let s = `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="11" fill="${bg}" stroke="${stroke}" stroke-opacity="${strokeOpacity}" stroke-width="1.2"/>`;
  if (palette) {
    s += `<rect x="${x + 0.6}" y="${y + 4}" width="4" height="${h - 8}" rx="2" fill="${palette.header}"/>`;
  }

  const nameClr = d.coSao ? "#DC2626" : "#0F172A";
  const rightBadgeW = duKien ? 34 : 76;
  const nameMaxChars = Math.max(14, Math.floor((innerW - rightBadgeW - 8 - (d.coSao ? 14 : 0)) / 7.8));
  const lines = wrapLines(d.ten, nameMaxChars, 2);
  lines.forEach((ln, li) => {
    const tx = innerX + (d.coSao && li === 0 ? 15 : 0);
    if (d.coSao && li === 0) {
      s += drawSvgStar(innerX + 6, y + 19, 5.2, "#DC2626");
    }
    s += `<text x="${tx}" y="${y + 23 + li * 17}" font-size="14" font-weight="800" fill="${nameClr}">${esc(ln)}</text>`;
  });

  if (duKien) {
    // Badge đơn vị (DT / SL) góc trên phải
    s += `<rect x="${x + w - pad - 30}" y="${y + 10}" width="30" height="20" rx="5" fill="#E2E8F0"/>`;
    s += `<text x="${x + w - pad - 15}" y="${y + 24}" text-anchor="middle" font-size="10.5" font-weight="800" fill="#475569">${esc(d.loaiMaBang)}</text>`;

    // Dòng Hero: % dự kiến to bên trái + "DỰ KIẾN HOÀN THÀNH" bên phải
    const heroY = y + 69;
    s += `<text x="${innerX}" y="${heroY}" font-size="22" font-weight="800" fill="${st.fg}">${esc(fmtPct(d.ptDuKien))}</text>`;
    s += `<text x="${x + w - pad}" y="${heroY - 11}" text-anchor="end" font-size="9.5" font-weight="700" fill="#64748B">DỰ KIẾN</text>`;
    s += `<text x="${x + w - pad}" y="${heroY + 1}" text-anchor="end" font-size="9.5" font-weight="700" fill="#64748B">HOÀN THÀNH</text>`;

    // Thanh tiến độ (thang 0..125%, mũi tên ▼ ở % HT thực tế, vạch trắng ở mốc 100%)
    const barY = y + 86;
    const barH = 6;
    const fillRatio = Math.max(0, Math.min(1, d.ptDuKien / 125));
    const fillW = Math.round(innerW * fillRatio);
    const actualRatio = Math.max(0, Math.min(1, d.pt / 125));
    const triX = Math.max(innerX + 5, Math.min(innerX + innerW - 5, innerX + innerW * actualRatio));
    const targetTickX = innerX + innerW / 1.25;

    s += drawSvgDownTriangle(triX, barY - 8, 6.5, "#475569");
    s += `<rect x="${innerX}" y="${barY}" width="${innerW}" height="${barH}" rx="3" fill="#CBD5E1"/>`;
    if (fillW > 0) {
      s += `<rect x="${innerX}" y="${barY}" width="${Math.max(barH, fillW)}" height="${barH}" rx="3" fill="${st.bar}"/>`;
    }
    s += `<rect x="${targetTickX.toFixed(1)}" y="${barY}" width="1.6" height="${barH}" fill="#FFFFFF"/>`;

    // Lưới 3x2 chỉ số (Hàng 1: THỰC HIỆN | TARGET | THỪA/THIẾU; Hàng 2: % HT THÁNG | DT/SL DỰ KIẾN)
    const gY1 = barY + 20;
    const gY2 = gY1 + 30;
    const c2X = innerX + Math.round(innerW * 0.34);
    const c3RightX = x + w - pad;
    const midX = innerX + Math.round(innerW / 2) + 4;
    const dkLabel = d.laSoLuong ? "SL DỰ KIẾN" : "DT DỰ KIẾN";
    const dkValClr = d.daHoanThanhDuBao ? "#127D3B" : "#0F172A";
    const diffClr = d.chenhLech >= -0.005 ? "#127D3B" : "#BA1C1C";

    s += `<text x="${innerX}" y="${gY1}" font-size="9.5" font-weight="700" fill="#64748B">THỰC HIỆN</text>`;
    s += `<text x="${innerX}" y="${gY1 + 15}" font-size="13" font-weight="800" fill="${d.th < 0 ? "#BA1C1C" : "#0F172A"}">${esc(fmtNum(d.th))}</text>`;

    s += `<text x="${c2X}" y="${gY1}" font-size="9.5" font-weight="700" fill="#64748B">TARGET</text>`;
    s += `<text x="${c2X}" y="${gY1 + 15}" font-size="13" font-weight="800" fill="#0F172A">${esc(fmtNum(d.tg))}</text>`;

    s += `<text x="${c3RightX}" y="${gY1}" text-anchor="end" font-size="9.5" font-weight="700" fill="#64748B">THỪA/THIẾU</text>`;
    s += `<text x="${c3RightX}" y="${gY1 + 15}" text-anchor="end" font-size="13" font-weight="800" fill="${diffClr}">${esc(fmtSignedDiff(d.chenhLech))}</text>`;

    s += `<text x="${innerX}" y="${gY2}" font-size="9.8" font-weight="700" fill="#64748B">% HT THÁNG</text>`;
    s += `<text x="${innerX}" y="${gY2 + 15}" font-size="13" font-weight="800" fill="#0F172A">${esc(fmtPct(d.pt))}</text>`;

    s += `<text x="${midX}" y="${gY2}" font-size="9.8" font-weight="700" fill="#64748B">${esc(dkLabel)}</text>`;
    s += `<text x="${midX}" y="${gY2 + 15}" font-size="13" font-weight="800" fill="${dkValClr}">${esc(fmtNum(d.dkVal))}</text>`;
  } else {
    // Pill % góc trên phải
    const pillW = 70;
    s += `<rect x="${x + w - pad - pillW}" y="${y + 10}" width="${pillW}" height="23" rx="6" fill="${st.bg}"/>`;
    s += `<text x="${x + w - pad - pillW / 2}" y="${y + 26}" text-anchor="middle" font-size="13" font-weight="800" fill="${st.fg}">${esc(fmtPct(d.pt))}</text>`;

    // Dòng số liệu TH / TG + Thừa/Thiếu (+X / -X)
    const valY = y + h - 22;
    const leftVal = `${fmtNum(d.th)}`;
    const leftSub = ` / ${fmtNum(d.tg)} ${d.loaiMaThe}`;
    const rightTxt = d.conThieu > 0.005 ? `Còn: ${fmtNum(d.conThieu)}` : `Vượt: ${fmtNum(d.vuotMuc)}`;
    const rightClr = d.conThieu > 0.005 ? "#BA1C1C" : "#127D3B";

    s += `<text x="${innerX}" y="${valY}" font-size="13.5" font-weight="800" fill="${d.th < 0 ? "#BA1C1C" : "#0F172A"}">${esc(leftVal)}<tspan dx="3" font-weight="600" fill="#64748B">${esc(leftSub.trim())}</tspan></text>`;
    s += `<text x="${x + w - pad}" y="${valY}" text-anchor="end" font-size="13" font-weight="700" fill="${rightClr}">${esc(rightTxt)}</text>`;

    // Thanh tiến độ đáy thẻ
    const barY = y + h - 11;
    const fillW = Math.round(innerW * Math.max(0, Math.min(1, d.pt / 100)));
    s += `<rect x="${innerX}" y="${barY}" width="${innerW}" height="5" rx="2.5" fill="#CBD5E1"/>`;
    if (fillW > 0) {
      s += `<rect x="${innerX}" y="${barY}" width="${Math.max(5, fillW)}" height="5" rx="2.5" fill="${st.bar}"/>`;
    }
  }

  return s;
}

function renderThiDuaTheGon(dataset, items, groups, { realtime, duKien }, fontFamily) {
  const cd = dataset.caiDat || {};
  const soCot = Math.max(1, Math.min(4, Number(cd.soCotXuatAnh) || 3));
  const PAD = 18;
  const gap = 12;
  const baseCardW = soCot === 1 ? 760 : soCot === 2 ? 430 : soCot === 3 ? 330 : 275;
  const W = Math.max(820, PAD * 2 + soCot * baseCardW + (soCot - 1) * gap);
  const CW = W - PAD * 2;
  const cardW = (CW - (soCot - 1) * gap) / soCot;
  const cardH = duKien ? 168 : 98;

  const top = drawThiDuaDashboardTop({ width: W, pad: PAD, dataset, items, realtime, duKien });
  let body = top.svg;
  let y = top.height;

  const drawGrid = (list, palette) => {
    const rows = Math.ceil(list.length / soCot);
    for (let r = 0; r < rows; r += 1) {
      for (let c = 0; c < soCot; c += 1) {
        const idx = r * soCot + c;
        if (idx >= list.length) break;
        const cx = PAD + c * (cardW + gap);
        body += drawTheGonCard({
          x: cx,
          y,
          w: cardW,
          h: cardH,
          item: list[idx],
          duKien,
          palette,
        });
      }
      y += cardH + (r < rows - 1 ? gap : 0);
    }
  };

  if (items.length === 0) {
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="80" rx="10" fill="#F8FAFC" stroke="#CBD5E1"/>`;
    body += `<text x="${W / 2}" y="${y + 45}" text-anchor="middle" font-size="14" font-weight="600" fill="#64748B">Chưa có ngành hàng thi đua nào trong danh sách.</text>`;
    y += 90;
  } else if (groups.length === 0) {
    drawGrid(items, null);
    y += 12;
  } else {
    groups.forEach((g, gIdx) => {
      body += drawGroupHeaderBar({
        x: PAD,
        y,
        w: CW,
        h: 36,
        nhom: g,
        useDuKien: duKien,
        rx: 8,
      });
      y += 44;
      drawGrid(g.danhSach, g.palette);
      y += gIdx < groups.length - 1 ? 16 : 12;
    });
  }

  y += 18;
  return svgShell(W, y, body, { fontFamily, bgFill: "#F8FAFC" });
}

function renderThiDuaReport(dataset, { realtime = false, duKien = false }, fontFamily) {
  const cd = dataset.caiDat || {};
  const kieu = resolveKieuHienThi(cd);
  const effectiveDuKien = !realtime && duKien;
  const items = buildThiDuaItems(dataset, { realtime, duKien: effectiveDuKien });
  const groups = gomNhomThiDua(items, cd);

  if (kieu === "bangTienDoNhom") {
    return renderThiDuaBangTienDoNhom(dataset, items, groups, { realtime, duKien: effectiveDuKien }, fontFamily);
  }
  if (kieu === "theGon") {
    return renderThiDuaTheGon(dataset, items, groups, { realtime, duKien: effectiveDuKien }, fontFamily);
  }
  return renderThiDuaBang8Cot(dataset, items, groups, { realtime, duKien: effectiveDuKien }, fontFamily);
}

// --- 4, 5: XẾP HẠNG NHÂN VIÊN (LŨY KẾ / REALTIME — ĐỒNG BỘ MẪU TAB NHÂN VIÊN TRÊN APP) ---

function normMaNV(v) {
  return String(v || "").replace(/[^0-9a-zA-Z]/g, "").trim();
}

function compareNameVN(a, b) {
  return String(a || "").localeCompare(String(b || ""), "vi");
}

function buildEmployeeRankingData(dataset, { realtime = false } = {}) {
  const dl = obj(dataset?.duLieu);
  const caiDat = obj(dataset?.caiDat);
  const dsQuanLy = arr(caiDat.danhSachNhanVien);
  const rawDTList = arr(realtime ? dl.doanhThuNhanVienRealtime : dl.doanhThuNhanVien);
  const sucKhoeMap = realtime ? {} : obj(dl.sucKhoeBoSungNhanVien);
  const cacMon = locMonTheoDoi(arr(realtime ? dl.danhSachThiDuaRealtime : dl.danhSachThiDua), caiDat, realtime);

  // Tận dụng kết quả computeEmployeeHealth cho Lũy kế (số môn đạt, tổng môn, % HT TB, giờ công, sức khỏe bổ sung)
  const healthList = realtime ? [] : computeEmployeeHealth(dl, caiDat);
  const healthByMa = new Map(healthList.map((h) => [normMaNV(h.maNV), h]));

  // Khử trùng danh sách doanh thu cá nhân (ưu tiên bản ghi có số liệu lớn hơn, bổ khuyết cột thiếu)
  const dtByMa = new Map();
  for (const raw of rawDTList) {
    const ma = normMaNV(raw.maNV);
    if (!ma) continue;
    const item = {
      maNV: str(raw.maNV).trim() || ma,
      hoTen: str(raw.hoTen).trim(),
      dtQD: num(raw.doanhThuQD),
      soLuong: num(raw.soLuong),
      dtVay: num(raw.dtQDKhoanVay),
      phanTramQuyDoi: num(raw.phanTramQuyDoi),
      gioCong: num(raw.gioCong),
      gioCongHoTro: num(raw.gioCongHoTro),
      ptTraGop: num(raw.phanTramTraGop),
    };
    const prev = dtByMa.get(ma);
    if (!prev) {
      dtByMa.set(ma, item);
    } else {
      const scorePrev = Math.abs(prev.dtQD) * 1000 + Math.abs(prev.soLuong) * 10 + Math.abs(prev.phanTramQuyDoi);
      const scoreNext = Math.abs(item.dtQD) * 1000 + Math.abs(item.soLuong) * 10 + Math.abs(item.phanTramQuyDoi);
      const primary = scoreNext >= scorePrev ? { ...item } : { ...prev };
      const secondary = scoreNext >= scorePrev ? prev : item;
      if (Math.abs(primary.dtQD) < 0.0001 && Math.abs(secondary.dtQD) > 0.0001) primary.dtQD = secondary.dtQD;
      if (Math.abs(primary.soLuong) < 0.0001 && Math.abs(secondary.soLuong) > 0.0001) primary.soLuong = secondary.soLuong;
      if (Math.abs(primary.dtVay) < 0.0001 && Math.abs(secondary.dtVay) > 0.0001) primary.dtVay = secondary.dtVay;
      if (Math.abs(primary.phanTramQuyDoi) < 0.0001 && Math.abs(secondary.phanTramQuyDoi) > 0.0001) primary.phanTramQuyDoi = secondary.phanTramQuyDoi;
      if (primary.gioCong <= 0.0001 && secondary.gioCong > 0.0001) primary.gioCong = secondary.gioCong;
      if (primary.gioCongHoTro <= 0.0001 && secondary.gioCongHoTro > 0.0001) primary.gioCongHoTro = secondary.gioCongHoTro;
      if (!primary.hoTen) primary.hoTen = secondary.hoTen;
      dtByMa.set(ma, primary);
    }
  }

  // Giống App: lấy đúng danh sách NV quản lý (nếu chưa cài danh sách NV mới lấy theo bảng doanh thu đã quét)
  const baseEmployees = [];
  const seenMa = new Set();
  if (dsQuanLy.length > 0) {
    for (const nv of dsQuanLy) {
      const ma = normMaNV(nv.maNV);
      if (!ma || seenMa.has(ma)) continue;
      seenMa.add(ma);
      baseEmployees.push({
        maNV: str(nv.maNV).trim() || ma,
        hoTen: str(nv.hoTen).trim() || `NV ${ma}`,
      });
    }
  } else {
    for (const [ma, dt] of dtByMa.entries()) {
      if (seenMa.has(ma)) continue;
      seenMa.add(ma);
      baseEmployees.push({
        maNV: dt.maNV,
        hoTen: dt.hoTen || `NV ${ma}`,
      });
    }
  }

  let rows = baseEmployees.map((emp) => {
    const maKey = normMaNV(emp.maNV);
    const dtRec = dtByMa.get(maKey);
    const hRec = healthByMa.get(maKey);
    const sk = obj(sucKhoeMap[emp.maNV] || sucKhoeMap[maKey]);
    const dtQD = dtRec && Math.abs(dtRec.dtQD) > 0.0001
      ? dtRec.dtQD
      : (!realtime ? (num(sk.doanhThuQDSucKhoe) || num(hRec?.dt)) : 0);
    const soLuong = dtRec && Math.abs(dtRec.soLuong) > 0.0001
      ? dtRec.soLuong
      : (!realtime ? (num(sk.soLuotBillBanHang) || num(hRec?.soLuong)) : 0);
    const dtVay = num(dtRec?.dtVay) || (!realtime ? num(hRec?.dtVay) : 0);
    const gioCongTaiST = !realtime ? (num(dtRec?.gioCong) || num(sk.gioCongTaiST) || num(hRec?.gioCong)) : 0;
    const gioCongHoTro = !realtime ? (num(dtRec?.gioCongHoTro) || num(sk.gioCongHoTroSTKhac) || num(hRec?.gioCongHoTro)) : 0;
    const rawTiTrong = num(dtRec?.phanTramQuyDoi) || (!realtime ? num(sk.phanTramQuyDoi) : 0);
    const soMonDat = !realtime ? num(hRec?.soMonDat) : 0;
    const tongMonGiao = !realtime ? num(hRec?.tongMon) : 0;
    const phanTramHTTB = !realtime ? num(hRec?.phanTramHTTB) : 0;
    return {
      maNV: emp.maNV,
      maKey,
      hoTen: emp.hoTen || dtRec?.hoTen || `NV ${emp.maNV}`,
      dtQD,
      soLuong,
      dtVay,
      gioCongTaiST,
      gioCongHoTro,
      rawTiTrong,
      phanTramTiTrong: rawTiTrong,
      soMonDat,
      tongMonGiao,
      phanTramHTTB,
    };
  });

  // Nếu bảng doanh thu chưa có sẵn cột % tỉ trọng -> tự tính theo tỷ lệ DT QĐ / Tổng DT QĐ
  const tongDTQD = rows.reduce((s, x) => s + x.dtQD, 0);
  const tongDTDuong = rows.reduce((s, x) => s + Math.max(0, x.dtQD), 0);
  rows = rows.map((r) => ({
    ...r,
    phanTramTiTrong:
      Math.abs(r.rawTiTrong) > 0.0001
        ? r.rawTiTrong
        : (tongDTDuong > 0 ? (r.dtQD / tongDTDuong) * 100 : 0),
  }));

  // Sắp xếp chuẩn mặc định trên App (KieuSapXepNhanVien.doanhThuQD: DT QĐ giảm dần -> số môn đạt -> tên A-Z)
  rows.sort((a, b) => {
    if (Math.abs(a.dtQD - b.dtQD) > 0.001) return b.dtQD - a.dtQD;
    if (a.soMonDat !== b.soMonDat) return b.soMonDat - a.soMonDat;
    return compareNameVN(a.hoTen, b.hoTen);
  });

  // Thứ hạng riêng theo từng cột để gắn badge TOP 1/2/3 & BOTTOM y hệt capNhatThuHangTheoCot trên App
  const rankDTByMa = new Map();
  rows.forEach((r, idx) => rankDTByMa.set(r.maKey, idx + 1));

  const sxPTTB = [...rows].sort((a, b) => {
    if (Math.abs(a.phanTramHTTB - b.phanTramHTTB) > 0.001) return b.phanTramHTTB - a.phanTramHTTB;
    if (a.soMonDat !== b.soMonDat) return b.soMonDat - a.soMonDat;
    return compareNameVN(a.hoTen, b.hoTen);
  });
  const rankPTTBByMa = new Map();
  sxPTTB.forEach((r, idx) => rankPTTBByMa.set(r.maKey, idx + 1));

  // Target doanh thu mỗi NV (y hệt KhoDuLieu.targetDoanhThuMoiNhanVien)
  const revST = obj(realtime ? dl.doanhThuRealtime : dl.doanhThu);
  const ptDieuChinhST = phanTramTarget(caiDat, realtime);
  const targetSieuThi = (num(revST.targetQuyDoi) || num(revST.targetThuc)) * (ptDieuChinhST / 100);
  const tongNV = rows.length > 0 ? rows.length : dsQuanLy.length;
  const targetMoiNV = tongNV > 0 && targetSieuThi > 0 ? targetSieuThi / tongNV : 0;

  return {
    rows,
    soMonThang: cacMon.length,
    tongDTQD,
    tongSL: rows.reduce((s, x) => s + x.soLuong, 0),
    tongVay: rows.reduce((s, x) => s + x.dtVay, 0),
    tongGioST: rows.reduce((s, x) => s + x.gioCongTaiST, 0),
    tongGioHT: rows.reduce((s, x) => s + x.gioCongHoTro, 0),
    tbHT: rows.length > 0 ? rows.reduce((s, x) => s + x.phanTramHTTB, 0) / rows.length : 0,
    targetSieuThi,
    targetMoiNV,
    rankDTByMa,
    rankPTTBByMa,
  };
}

export function getTopBottomQuota(totalCount) {
  const n = Math.max(0, Math.floor(Number(totalCount) || 0));
  if (n <= 0) return { topCount: 0, bottomCount: 0 };
  if (n === 1) return { topCount: 1, bottomCount: 0 };
  const k = n <= 5 ? 1 : n <= 7 ? 2 : 3;
  return { topCount: k, bottomCount: k };
}

function getColumnRankBadge(rankNum, totalCount) {
  if (!rankNum || rankNum < 1) return null;
  const { topCount, bottomCount } = getTopBottomQuota(totalCount);
  if (topCount > 0 && rankNum <= topCount) return { text: `TOP ${rankNum}`, isTop: true };
  if (bottomCount > 0 && rankNum > totalCount - bottomCount) return { text: "BOTTOM", isTop: false };
  return null;
}

function drawValueWithBadgeCell({ x, y, w, h, valueText, valueColor, badge }) {
  const cy = y + h / 2 + 5;
  if (!badge) {
    return `<text x="${x + w - 10}" y="${cy}" text-anchor="end" font-size="13.5" font-weight="700" fill="${valueColor}">${esc(valueText)}</text>`;
  }
  const pillW = badge.isTop ? 40 : 50;
  const pillH = 18;
  const pillX = x + 6;
  const pillY = y + (h - pillH) / 2;
  const pillFill = badge.isTop ? "#108A54" : "#DC2626";
  return `
    <rect x="${pillX}" y="${pillY}" width="${pillW}" height="${pillH}" rx="9" fill="${pillFill}"/>
    <text x="${pillX + pillW / 2}" y="${pillY + 12.5}" text-anchor="middle" font-size="8.8" font-weight="800" fill="#FFFFFF">${esc(badge.text)}</text>
    <text x="${x + w - 8}" y="${cy}" text-anchor="end" font-size="13" font-weight="700" fill="${valueColor}">${esc(valueText)}</text>
  `;
}

function drawPctTargetPill({ x, y, w, h, ptHTDT }) {
  const cy = y + h / 2 + 4.5;
  if (ptHTDT == null) {
    return `<text x="${x + w / 2}" y="${cy}" text-anchor="middle" font-size="13" font-weight="700" fill="#64748B">--</text>`;
  }
  const pillW = Math.min(w - 14, 90);
  const pillH = 26;
  const pillX = x + (w - pillW) / 2;
  const pillY = y + (h - pillH) / 2;
  const bg = ptHTDT >= 100 ? "#DCFCE7" : ptHTDT >= 80 ? "#FEF3C7" : "#FEE2E2";
  const fg = ptHTDT >= 100 ? "#14803D" : ptHTDT >= 80 ? "#B85C0A" : "#C72424";
  return `
    <rect x="${pillX}" y="${pillY}" width="${pillW}" height="${pillH}" rx="7" fill="${bg}"/>
    <text x="${pillX + pillW / 2}" y="${pillY + 17}" text-anchor="middle" font-size="12.5" font-weight="800" fill="${fg}">${esc(fmtPct(ptHTDT, 1))}</text>
  `;
}

function renderEmployeeRankingReport(dataset, { realtime = false }, fontFamily) {
  const data = buildEmployeeRankingData(dataset, { realtime });
  const list = data.rows;
  const PAD = 20;

  // Cấu trúc cột đồng bộ 100% với BangNhanVienView trên app iOS
  const cols = realtime
    ? [
        { key: "rank", lines: ["HẠNG"], w: 62, align: "center", highlight: false },
        { key: "name", lines: ["NHÂN VIÊN"], w: 286, align: "left", highlight: false },
        { key: "sl", lines: ["SỐ LƯỢNG"], w: 106, align: "right", highlight: false },
        { key: "dt", lines: ["DOANH THU", "QUY ĐỔI"], w: 172, align: "right", highlight: true },
        { key: "ptdt", lines: ["% HOÀN THÀNH", "DOANH THU"], w: 146, align: "center", highlight: true },
        { key: "vay", lines: ["DT QUY ĐỔI", "KHOẢN VAY"], w: 146, align: "right", highlight: false },
        { key: "titrong", lines: ["% TỈ TRỌNG"], w: 110, align: "right", highlight: false },
      ]
    : [
        { key: "rank", lines: ["HẠNG"], w: 58, align: "center", highlight: false },
        { key: "name", lines: ["NHÂN VIÊN"], w: 264, align: "left", highlight: false },
        { key: "titrong", lines: ["% TỈ TRỌNG"], w: 88, align: "right", highlight: false },
        { key: "dt", lines: ["DOANH THU", "QUY ĐỔI"], w: 146, align: "right", highlight: true },
        { key: "ptdt", lines: ["% HOÀN THÀNH", "DOANH THU"], w: 116, align: "center", highlight: true },
        { key: "pttb", lines: ["% HOÀN THÀNH", "TRUNG BÌNH"], w: 138, align: "center", highlight: false },
        { key: "sl", lines: ["SỐ LƯỢNG"], w: 84, align: "right", highlight: false },
        { key: "mon", lines: ["SỐ MÔN ĐẠT"], w: 116, align: "center", highlight: true },
        { key: "giost", lines: ["GIỜ CÔNG", "TẠI SIÊU THỊ"], w: 104, align: "right", highlight: true },
        { key: "gioht", lines: ["GIỜ CÔNG", "HỖ TRỢ"], w: 104, align: "right", highlight: true },
        { key: "vay", lines: ["DOANH THU", "KHOẢN VAY"], w: 106, align: "right", highlight: false },
      ];

  const CW = cols.reduce((s, c) => s + c.w, 0);
  const W = CW + PAD * 2;
  let curX = PAD;
  const colPositions = cols.map((c) => {
    const out = { ...c, x: curX };
    curX += c.w;
    return out;
  });

  const targetLabel = data.targetMoiNV > 0.0001
    ? `Target doanh thu: ${fmtNum(data.targetMoiNV, 1)} tr`
    : "Target doanh thu: --";

  const summaryLine = realtime
    ? `${targetLabel}   •   Tổng DT QĐ (Realtime): ${fmtNum(data.tongDTQD)}   •   Tổng SL: ${fmtInt(data.tongSL)}   •   DT QĐ Vay: ${fmtNum(data.tongVay)}`
    : `${targetLabel}   •   Tổng DT QĐ: ${fmtNum(data.tongDTQD)}   •   Tổng đơn: ${fmtInt(data.tongSL)}   •   Giờ công ST: ${fmtNum(data.tongGioST, 1)}h (HT: ${fmtNum(data.tongGioHT, 1)}h)   •   % HT TB: ${fmtPct(data.tbHT, 1)}`;

  const { topCount, bottomCount } = getTopBottomQuota(list.length);

  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  ${realtime ? "REALTIME" : "LŨY KẾ"}  •  NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: realtime
      ? `BẢNG DOANH THU NHÂN VIÊN — REALTIME (${list.length} NV)`
      : `BẢNG XẾP HẠNG NHÂN VIÊN — LŨY KẾ (${list.length} NV • ${data.soMonThang} MÔN)`,
    subtitle: data.targetMoiNV > 0.0001
      ? `Target doanh thu/NV: ${fmtNum(data.targetMoiNV, 1)} tr`
      : "",
    pillText: realtime ? "NV REALTIME" : "NV LŨY KẾ",
    pillColor: realtime ? "#F59E0B" : "#FACC15",
  });

  let y = hdr.height + 14;
  let body = hdr.svg;

  // Khung tóm tắt & Target doanh thu màu xanh nhạt giống hệt trên app (hopTomTat)
  const summaryH = 42;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${summaryH}" rx="10" fill="#EFF6FF" stroke="#93C5FD" stroke-width="1.4"/>`;
  body += `<text x="${PAD + 14}" y="${y + 26}" font-size="13.5" font-weight="800" fill="#1D4ED8">${esc(summaryLine)}</text>`;
  y += summaryH + 12;

  if (list.length === 0) {
    body += `
      <rect x="${PAD}" y="${y}" width="${CW}" height="96" rx="12" fill="#FFFFFF" stroke="#94A3B8" stroke-width="1.6"/>
      <text x="${W / 2}" y="${y + 54}" text-anchor="middle" font-size="16" font-weight="600" fill="#64748B">Chưa có dữ liệu doanh thu nhân viên cho ngày ${esc(fmtDateVN(dataset.ngay))}</text>
    `;
    y += 116;
  } else {
    const headerH = 50;
    const rowH = 58;
    const tableH = headerH + list.length * rowH;

    // Nền bảng + Header xanh ĐMX (#266BE9) kèm vạch vàng ĐMX (#FACC15)
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="10" fill="#FFFFFF"/>`;
    body += `<path d="M ${PAD + 10} ${y} H ${PAD + CW - 10} Q ${PAD + CW} ${y} ${PAD + CW} ${y + 10} V ${y + headerH} H ${PAD} V ${y + 10} Q ${PAD} ${y} ${PAD + 10} ${y} Z" fill="#266BE9"/>`;
    body += `<rect x="${PAD}" y="${y + headerH - 3}" width="${CW}" height="3" fill="#FACC15"/>`;

    colPositions.forEach((c, idx) => {
      const fill = c.highlight ? "#FACC15" : "#FFFFFF";
      const anchor = c.align === "left" ? "start" : c.align === "center" ? "middle" : "end";
      const tx = c.align === "left" ? c.x + 10 : c.align === "center" ? c.x + c.w / 2 : c.x + c.w - 10;
      if (c.lines.length === 1) {
        body += `<text x="${tx}" y="${y + 29}" text-anchor="${anchor}" font-size="11.2" font-weight="800" fill="${fill}">${esc(c.lines[0])}</text>`;
      } else {
        body += `<text x="${tx}" y="${y + 20}" text-anchor="${anchor}" font-size="10.8" font-weight="800" fill="${fill}">${esc(c.lines[0])}</text>`;
        body += `<text x="${tx}" y="${y + 35}" text-anchor="${anchor}" font-size="10.8" font-weight="800" fill="${fill}">${esc(c.lines[1])}</text>`;
      }
      if (idx < colPositions.length - 1) {
        body += `<line x1="${c.x + c.w}" y1="${y}" x2="${c.x + c.w}" y2="${y + headerH - 3}" stroke="#FFFFFF" stroke-opacity="0.32" stroke-width="1.1"/>`;
      }
    });

    const topAccentColors = ["#F59E0B", "#10B981", "#EB590D"];
    const topBgColors = ["#FCF9CE", "#F1F8F6", "#FCEFDC"];
    const topBadgeStyle = [
      { bg: "#FEF08A", fg: "#854D0E" },
      { bg: "#D1FAE5", fg: "#065F46" },
      { bg: "#FED7AA", fg: "#9A3412" },
    ];
    const bottomAccentColors = ["#B91C1C", "#EF4444", "#F87171"]; // fromBottom: 0 (cuối), 1 (áp chót), 2 (thứ 3 từ dưới lên)
    const bottomBgColors = ["#F9D3D2", "#FAE6E7", "#FDF3F2"];
    const bottomBadgeStyle = [
      { bg: "#DC2626", fg: "#FFFFFF" },
      { bg: "#FECACA", fg: "#991B1B" },
      { bg: "#FEE2E2", fg: "#991B1B" },
    ];

    list.forEach((nv, idx) => {
      const ry = y + headerH + idx * rowH;
      const hang = idx + 1;
      const isTop3 = topCount > 0 && hang <= topCount;
      const fromBottom = list.length - 1 - idx;
      const isBottom3 = !isTop3 && bottomCount > 0 && fromBottom < bottomCount;

      const bg = isTop3
        ? topBgColors[idx]
        : isBottom3
          ? bottomBgColors[fromBottom]
          : (idx % 2 === 1 ? "#F1F5F9" : "#FFFFFF");
      const leftBarColor = isTop3
        ? topAccentColors[idx]
        : isBottom3
          ? bottomAccentColors[fromBottom]
          : "#93C5FD";

      const isLastRow = idx === list.length - 1;
      if (isLastRow) {
        body += `<path d="M ${PAD + 1} ${ry} H ${PAD + CW - 1} V ${ry + rowH - 10} Q ${PAD + CW - 1} ${ry + rowH - 1} ${PAD + CW - 10} ${ry + rowH - 1} H ${PAD + 10} Q ${PAD + 1} ${ry + rowH - 1} ${PAD + 1} ${ry + rowH - 10} Z" fill="${bg}"/>`;
      } else {
        body += `<rect x="${PAD + 1}" y="${ry}" width="${CW - 2}" height="${rowH}" fill="${bg}"/>`;
        body += `<line x1="${PAD}" y1="${ry + rowH}" x2="${PAD + CW}" y2="${ry + rowH}" stroke="#CBD5E1" stroke-width="1.15"/>`;
      }
      // Vạch màu nhấn bên trái cho TOP 3 & BOTTOM 3 giống hệt App
      body += `<rect x="${PAD + 1}" y="${ry}" width="5" height="${isLastRow ? rowH - 1 : rowH}" fill="${leftBarColor}"/>`;

      const badgeDT = getColumnRankBadge(data.rankDTByMa.get(nv.maKey), list.length);
      const badgePTTB = !realtime && nv.tongMonGiao > 0
        ? getColumnRankBadge(data.rankPTTBByMa.get(nv.maKey), list.length)
        : null;
      const ptHTDT = data.targetMoiNV > 0.0001 ? (nv.dtQD / data.targetMoiNV) * 100 : null;
      const textMain = "#0F172A";
      const textSub = "#475569";

      colPositions.forEach((c, cIdx) => {
        if (cIdx > 0) {
          body += `<line x1="${c.x}" y1="${ry}" x2="${c.x}" y2="${ry + rowH}" stroke="#CBD5E1" stroke-width="1.1"/>`;
        }
        const cy = ry + rowH / 2 + 5;

        switch (c.key) {
          case "rank": {
            if (isTop3) {
              const st = topBadgeStyle[idx];
              body += `<rect x="${c.x + 11}" y="${ry + 14}" width="${c.w - 22}" height="26" rx="13" fill="${st.bg}"/>`;
              body += `<text x="${c.x + c.w / 2}" y="${ry + 31.5}" text-anchor="middle" font-size="13" font-weight="800" fill="${st.fg}">#${hang}</text>`;
            } else if (isBottom3) {
              const st = bottomBadgeStyle[fromBottom];
              body += `<rect x="${c.x + 11}" y="${ry + 14}" width="${c.w - 22}" height="26" rx="13" fill="${st.bg}"/>`;
              body += `<text x="${c.x + c.w / 2}" y="${ry + 31.5}" text-anchor="middle" font-size="13" font-weight="800" fill="${st.fg}">#${hang}</text>`;
            } else {
              body += `<text x="${c.x + c.w / 2}" y="${cy}" text-anchor="middle" font-size="13.5" font-weight="700" fill="#64748B">${hang}</text>`;
            }
            break;
          }
          case "name": {
            const hasGio = !realtime && (nv.gioCongTaiST > 0.001 || nv.gioCongHoTro > 0.001);
            const subLine = hasGio
              ? `id: ${nv.maNV} • ${fmtNum(nv.gioCongTaiST, 1)}h (+${fmtNum(nv.gioCongHoTro, 1)}h)`
              : `id: ${nv.maNV || "—"}`;
            body += `<text x="${c.x + 10}" y="${ry + 25}" font-size="17" font-weight="800" fill="${textMain}">${esc(trunc(nv.hoTen, realtime ? 27 : 24))}</text>`;
            body += `<text x="${c.x + 10}" y="${ry + 45}" font-size="11.5" font-weight="600" fill="${textSub}">${esc(trunc(subLine, realtime ? 34 : 30))}</text>`;
            break;
          }
          case "titrong": {
            const color = nv.phanTramTiTrong < 0 ? "#DC2626" : textMain;
            body += `<text x="${c.x + c.w - 10}" y="${cy}" text-anchor="end" font-size="13" font-weight="700" fill="${color}">${esc(fmtPct(nv.phanTramTiTrong, 1))}</text>`;
            break;
          }
          case "dt": {
            const dtColor = nv.dtQD < 0 ? "#DC2626" : "#14803D";
            body += drawValueWithBadgeCell({
              x: c.x,
              y: ry,
              w: c.w,
              h: rowH,
              valueText: fmtNum(nv.dtQD, 2),
              valueColor: dtColor,
              badge: badgeDT,
            });
            break;
          }
          case "ptdt": {
            body += drawPctTargetPill({ x: c.x, y: ry, w: c.w, h: rowH, ptHTDT });
            break;
          }
          case "pttb": {
            if (nv.tongMonGiao > 0) {
              body += drawValueWithBadgeCell({
                x: c.x,
                y: ry,
                w: c.w,
                h: rowH,
                valueText: fmtPct(nv.phanTramHTTB, 1),
                valueColor: textMain,
                badge: badgePTTB,
              });
            } else {
              body += `<text x="${c.x + c.w / 2}" y="${cy}" text-anchor="middle" font-size="13" font-weight="700" fill="#64748B">--</text>`;
            }
            break;
          }
          case "sl": {
            const slColor = nv.soLuong < 0 ? "#DC2626" : (realtime ? textMain : textSub);
            body += `<text x="${c.x + c.w - 10}" y="${cy}" text-anchor="end" font-size="13.5" font-weight="700" fill="${slColor}">${esc(fmtInt(nv.soLuong))}</text>`;
            break;
          }
          case "mon": {
            const pillW = Math.min(c.w - 14, 98);
            const pillH = 26;
            const pillX = c.x + (c.w - pillW) / 2;
            const pillY = ry + (rowH - pillH) / 2;
            const ok = nv.soMonDat > 0;
            body += `<rect x="${pillX}" y="${pillY}" width="${pillW}" height="${pillH}" rx="7" fill="${ok ? "#DCFCE7" : "#FEE2E2"}"/>`;
            body += `<text x="${pillX + pillW / 2}" y="${pillY + 17}" text-anchor="middle" font-size="12" font-weight="800" fill="${ok ? "#14803D" : "#C72424"}">${nv.soMonDat}/${nv.tongMonGiao} môn</text>`;
            break;
          }
          case "giost": {
            const txt = nv.gioCongTaiST > 0.001 ? `${fmtNum(nv.gioCongTaiST, 1)}h` : "0,0h";
            body += `<text x="${c.x + c.w - 10}" y="${cy}" text-anchor="end" font-size="13" font-weight="700" fill="${nv.gioCongTaiST > 0.001 ? "#1D4ED8" : "#64748B"}">${esc(txt)}</text>`;
            break;
          }
          case "gioht": {
            const txt = nv.gioCongHoTro > 0.001 ? `${fmtNum(nv.gioCongHoTro, 1)}h` : "0,0h";
            body += `<text x="${c.x + c.w - 10}" y="${cy}" text-anchor="end" font-size="13" font-weight="700" fill="${nv.gioCongHoTro > 0.001 ? "#0F766E" : "#64748B"}">${esc(txt)}</text>`;
            break;
          }
          case "vay": {
            const txt = nv.dtVay > 0 ? fmtNum(nv.dtVay, 2) : "0";
            body += `<text x="${c.x + c.w - 10}" y="${cy}" text-anchor="end" font-size="13" font-weight="700" fill="${textSub}">${esc(txt)}</text>`;
            break;
          }
        }
      });
    });

    // Viền ngoài bảng vẽ sau cùng để khung luôn sắc nét
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="10" fill="none" stroke="#94A3B8" stroke-width="1.8"/>`;

    y += tableH + 16;
  }

  y += 12;
  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 18, body, {
    fontFamily,
    bgFill: "#DFE7F2",
    accentGrad: realtime ? ["#C2410C", "#1E3A8A"] : ["#1D4ED8", "#0F4C81"],
  });
}

// --- 6: BIỂU ĐỒ REALTIME THÁNG ---

function renderMonthlyRealtimeChart(dataset, fontFamily) {
  const W = 1080;
  const PAD = 20;
  const CW = W - PAD * 2;
  const dl = dataset.duLieu;
  const revLK = obj(dl.doanhThu);
  const { year, month, totalDays } = daysInMonth(dataset.ngay);
  const monthLabel = `${String(month).padStart(2, "0")}/${year}`;

  const days = dataset.monthDays.filter((d) => d.dtQD > 0 || d.soBill > 0);
  const tongRTQD = days.reduce((s, d) => s + d.dtQD, 0);
  const tbNgay = days.length > 0 ? tongRTQD / days.length : 0;
  const duBaoThang = tbNgay * totalDays;
  const tgQDThang = num(revLK.targetQuyDoi);
  const ptDKThang = tgQDThang > 0 ? (duBaoThang / tgQDThang) * 100 : 0;

  const isNeon = dataset.caiDat?.giaoDienHienThi === "toi_neon";
  const hdr = drawAppBannerHeader({
    width: W,
    kicker: `THÁNG ${monthLabel}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `BIỂU ĐỒ & TỔNG HỢP REALTIME THÁNG ${monthLabel}`,
    subtitle: `Số ngày có dữ liệu: ${days.length}/${totalDays} ngày  •  Bình quân/ngày: ${fmtNum(tbNgay)} QĐ`,
    isNeon,
  });

  let y = hdr.height + 16;
  let body = hdr.svg;

  const gap = 12;
  const kw = (CW - gap * 2) / 3;
  const kh = 100;
  body += drawAppMetricCard({
    x: PAD,
    y,
    w: kw,
    h: kh,
    label: "DT QUY ĐỔI LŨY KẾ THÁNG",
    mainVal: fmtNum(revLK.doanhThuQuyDoi),
    subVal: `TARGET QĐ: ${fmtNum(tgQDThang)}`,
    accentColor: "#17A34A",
    headerTint: "#E8F7EE",
    gradId: "kpiAppGreen",
  });
  body += drawAppMetricCard({
    x: PAD + kw + gap,
    y,
    w: kw,
    h: kh,
    label: "BÌNH QUÂN REALTIME / NGÀY",
    mainVal: fmtNum(tbNgay),
    subVal: `TỔNG ${days.length} NGÀY: ${fmtNum(tongRTQD)}`,
    accentColor: "#0284C7",
    headerTint: "#E6F4FE",
    mainColor: "#0F172A",
  });
  body += drawAppMetricCard({
    x: PAD + (kw + gap) * 2,
    y,
    w: kw,
    h: kh,
    label: "DỰ BÁO CUỐI THÁNG (RT)",
    mainVal: fmtNum(duBaoThang),
    subVal: tgQDThang > 0 ? `DỰ KIẾN ĐẠT: ${fmtPct(ptDKThang)}` : `THEO TỐC ĐỘ ${days.length} NGÀY`,
    accentColor: ptDKThang >= 100 ? "#17A34A" : "#F59E0B",
    headerTint: ptDKThang >= 100 ? "#E8F7EE" : "#FEF6E4",
    gradId: ptDKThang >= 100 ? "kpiAppIndigo" : "",
    mainColor: ptDKThang >= 100 ? "#127D3B" : "#B45309",
  });

  y += kh + 16;

  // Bar Chart Box
  const chartBoxH = 290;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${chartBoxH}" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>`;
  body += `<text x="${PAD + 16}" y="${y + 28}" font-size="14" font-weight="700" fill="#0F172A">DOANH THU QUY ĐỔI REALTIME THEO NGÀY</text>`;

  const plotX = PAD + 58;
  const plotY = y + 52;
  const plotW = CW - 80;
  const plotH = 192;

  if (days.length === 0) {
    body += `<text x="${W / 2}" y="${plotY + plotH / 2}" text-anchor="middle" font-size="15" font-weight="600" fill="#64748B">Chưa có chuỗi dữ liệu realtime các ngày trong tháng ${esc(monthLabel)}</text>`;
  } else {
    const maxVal = Math.max(10, ...days.map((d) => Math.max(d.dtQD, d.targetQD))) * 1.15;
    // Grid lines
    for (let i = 0; i <= 4; i++) {
      const gy = plotY + plotH - (plotH * i) / 4;
      const gVal = (maxVal * i) / 4;
      body += `<line x1="${plotX}" y1="${gy}" x2="${plotX + plotW}" y2="${gy}" stroke="#E2E8F0" stroke-width="1"/>`;
      body += `<text x="${plotX - 8}" y="${gy + 4}" text-anchor="end" font-size="11" font-weight="600" fill="#64748B">${esc(fmtNum(gVal, 0))}</text>`;
    }
    // Avg dashed line
    if (tbNgay > 0) {
      const avgY = plotY + plotH - (plotH * tbNgay) / maxVal;
      body += `<line x1="${plotX}" y1="${avgY}" x2="${plotX + plotW}" y2="${avgY}" stroke="#F59E0B" stroke-width="1.8" stroke-dasharray="6,4"/>`;
      body += `<text x="${plotX + plotW}" y="${avgY - 6}" text-anchor="end" font-size="11" font-weight="700" fill="#D97706">TB: ${esc(fmtNum(tbNgay))}</text>`;
    }

    const slotW = plotW / Math.max(days.length, 1);
    const barW = Math.min(44, Math.max(14, slotW * 0.62));
    days.forEach((d, idx) => {
      const bh = Math.max(3, (plotH * d.dtQD) / maxVal);
      const bx = plotX + idx * slotW + (slotW - barW) / 2;
      const by = plotY + plotH - bh;
      const fill = d.dtQD >= tbNgay ? "#16A34A" : "#2563EB";
      body += `<rect x="${bx}" y="${by}" width="${barW}" height="${bh}" rx="4" fill="${fill}"/>`;
      body += `<text x="${bx + barW / 2}" y="${by - 6}" text-anchor="middle" font-size="10.5" font-weight="700" fill="#0F172A">${esc(fmtNum(d.dtQD, 0))}</text>`;
      body += `<text x="${bx + barW / 2}" y="${plotY + plotH + 18}" text-anchor="middle" font-size="11" font-weight="700" fill="#475569">${String(d.dayNum).padStart(2, "0")}/${String(month).padStart(2, "0")}</text>`;
    });
  }

  y += chartBoxH + 16;

  // Compact table of recent days (up to 15 newest rows)
  const tableDays = [...days].reverse().slice(0, 15);
  if (tableDays.length > 0) {
    const headerH = 38;
    const rowH = 36;
    const th = headerH + tableDays.length * rowH;
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${th}" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>`;
    body += `<path d="M ${PAD + 12} ${y} H ${PAD + CW - 12} Q ${PAD + CW} ${y} ${PAD + CW} ${y + 12} V ${y + headerH} H ${PAD} V ${y + 12} Q ${PAD} ${y} ${PAD + 12} ${y} Z" fill="#1E293B"/>`;
    const cols = [
      { label: "NGÀY", x: PAD + 24, anchor: "start" },
      { label: "DT QUY ĐỔI (RT)", x: PAD + 440, anchor: "end" },
      { label: "SO VỚI TB", x: PAD + 660, anchor: "end" },
      { label: "SỐ BILL", x: PAD + 850, anchor: "end" },
      { label: "LƯỢT KHÁCH", x: PAD + CW - 20, anchor: "end" },
    ];
    for (const c of cols) {
      body += `<text x="${c.x}" y="${y + 24}" text-anchor="${c.anchor}" font-size="12" font-weight="700" fill="#F8FAFC">${esc(c.label)}</text>`;
    }
    tableDays.forEach((d, idx) => {
      const ry = y + headerH + idx * rowH;
      const diffPct = tbNgay > 0 ? ((d.dtQD - tbNgay) / tbNgay) * 100 : 0;
      body += `<rect x="${PAD + 1}" y="${ry}" width="${CW - 2}" height="${rowH - 1}" fill="${idx % 2 === 1 ? "#F8FAFC" : "#FFFFFF"}"/>`;
      body += `<line x1="${PAD}" y1="${ry + rowH}" x2="${PAD + CW}" y2="${ry + rowH}" stroke="#E2E8F0"/>`;
      body += `<text x="${PAD + 24}" y="${ry + 23}" font-size="13" font-weight="700" fill="#0F172A">${esc(fmtDateVN(d.ngay))}</text>`;
      body += `<text x="${PAD + 440}" y="${ry + 23}" text-anchor="end" font-size="13.5" font-weight="700" fill="#1D4ED8">${esc(fmtNum(d.dtQD))}</text>`;
      body += `<text x="${PAD + 660}" y="${ry + 23}" text-anchor="end" font-size="12.5" font-weight="700" fill="${diffPct >= 0 ? "#15803D" : "#B91C1C"}">${diffPct >= 0 ? "+" : ""}${esc(fmtPct(diffPct, 0))}</text>`;
      body += `<text x="${PAD + 850}" y="${ry + 23}" text-anchor="end" font-size="13" font-weight="600" fill="#334155">${esc(fmtInt(d.soBill))}</text>`;
      body += `<text x="${PAD + CW - 20}" y="${ry + 23}" text-anchor="end" font-size="13" font-weight="600" fill="#334155">${esc(fmtInt(d.luotKhach))}</text>`;
    });
    y += th + 16;
  }

  y += 14;
  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 18, body, { fontFamily, bgFill: "#FFFFFF" });
}

// --- 7: BIỂU ĐỒ SỨC KHỎE ĐỘI NGŨ ---

function renderTeamHealthReport(dataset, fontFamily) {
  const W = 1080;
  const PAD = 20;
  const CW = W - PAD * 2;
  const ds = computeEmployeeHealth(dataset.duLieu, dataset.caiDat);
  const khoe = ds.filter((x) => x.diem >= 75).length;
  const tb = ds.filter((x) => x.diem >= 55 && x.diem < 75).length;
  const yeu = ds.filter((x) => x.diem < 55).length;
  const avgScore = ds.length ? ds.reduce((s, x) => s + x.diem, 0) / ds.length : 0;
  const top5Weak = [...ds].reverse().slice(0, 5);
  const targetMoiNV = ds[0]?.targetDT || 0;
  const targetNote = targetMoiNV > 0.0001 ? `  •  Target DT/NV: ${fmtNum(targetMoiNV, 1)} tr` : "";
  const isNeon = dataset.caiDat?.giaoDienHienThi === "toi_neon";

  const hdr = drawAppBannerHeader({
    width: W,
    kicker: `NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `BÁO CÁO BIỂU ĐỒ SỨC KHỎE ĐỘI NGŨ (${ds.length} NV)`,
    subtitle: `Khỏe mạnh: ${khoe} NV  •  Trung bình: ${tb} NV  •  Yếu / Cần kèm cặp: ${yeu} NV${targetNote}`,
    isNeon,
  });

  let y = hdr.height + 16;
  let body = hdr.svg;

  const gap = 12;
  const kw = (CW - gap * 3) / 4;
  const kh = 100;
  body += drawAppMetricCard({ x: PAD, y, w: kw, h: kh, label: "KHỎE MẠNH", mainVal: `${khoe} NV`, subVal: "CHUẨN >= 75%", accentColor: "#17A34A", headerTint: "#E8F7EE", mainColor: "#127D3B" });
  body += drawAppMetricCard({ x: PAD + kw + gap, y, w: kw, h: kh, label: "TRUNG BÌNH", mainVal: `${tb} NV`, subVal: "MỨC 55% - 74%", accentColor: "#F59E0B", headerTint: "#FEF6E4", mainColor: "#B45309" });
  body += drawAppMetricCard({ x: PAD + (kw + gap) * 2, y, w: kw, h: kh, label: "YẾU / BÁO ĐỘNG", mainVal: `${yeu} NV`, subVal: "CẦN KÈM CẶP (<55%)", accentColor: "#DC2626", headerTint: "#FEF2F2", mainColor: "#BA1C1C" });
  body += drawAppMetricCard({ x: PAD + (kw + gap) * 3, y, w: kw, h: kh, label: "ĐIỂM ĐỘI NGŨ", mainVal: fmtPct(avgScore), subVal: `TỔNG ${ds.length} NHÂN VIÊN`, accentColor: "#4F46E5", headerTint: "#EEF2FF", gradId: "kpiAppIndigo" });

  y += kh + 16;

  // Top 5 Weak Alert Box
  if (top5Weak.length > 0) {
    const rowH = 38;
    const boxH = 54 + top5Weak.length * rowH + 10;
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${boxH}" rx="12" fill="#FEF2F2" stroke="#FCA5A5" stroke-width="1.5"/>`;
    body += `<text x="${PAD + 16}" y="${y + 28}" font-size="14.5" font-weight="700" fill="#B91C1C">CẢNH BÁO TOP ${top5Weak.length} NHÂN VIÊN ĐIỂM THẤP NHẤT CẦN KÈM CẶP</text>`;
    body += `<text x="${PAD + 16}" y="${y + 46}" font-size="12" font-weight="600" fill="#7F1D1D">Sắp xếp theo điểm sức khỏe từ thấp lên cao:</text>`;
    top5Weak.forEach((nv, idx) => {
      const ry = y + 56 + idx * rowH;
      const st = healthColor(nv.diem);
      body += `<rect x="${PAD + 14}" y="${ry}" width="${CW - 28}" height="${rowH - 6}" rx="8" fill="#FFFFFF" stroke="#FECACA"/>`;
      body += `<text x="${PAD + 28}" y="${ry + 21}" font-size="13" font-weight="700" fill="#991B1B">#${idx + 1}. ${esc(trunc(nv.hoTen, 30))} (${esc(nv.maNV)})</text>`;
      body += `<text x="${PAD + 500}" y="${ry + 21}" font-size="12.5" font-weight="600" fill="#475569">Thi đua: ${nv.soMonDat}/${nv.tongMon} môn  •  DT QĐ: ${esc(fmtNum(nv.dt))}</text>`;
      body += `<rect x="${PAD + CW - 172}" y="${ry + 4}" width="144" height="24" rx="12" fill="${st.bg}"/>`;
      body += `<text x="${PAD + CW - 100}" y="${ry + 20}" text-anchor="middle" font-size="11.5" font-weight="700" fill="${st.fg}">${esc(fmtPct(nv.diem))} • ${esc(st.label)}</text>`;
    });
    y += boxH + 16;
  }

  // Full Team Horizontal Bar Chart
  const barRowH = 40;
  const chartH = 48 + Math.max(1, ds.length) * barRowH + 12;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${chartH}" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>`;
  body += `<text x="${PAD + 16}" y="${y + 28}" font-size="14.5" font-weight="700" fill="#0F172A">BIỂU ĐỒ SỨC KHỎE TOÀN ĐỘI NGŨ (XẾP HẠNG CAO ĐẾN THẤP)</text>`;

  if (ds.length === 0) {
    body += `<text x="${W / 2}" y="${y + 72}" text-anchor="middle" font-size="14" font-weight="600" fill="#64748B">Chưa có dữ liệu nhân viên.</text>`;
  } else {
    const { topCount, bottomCount } = getTopBottomQuota(ds.length);
    ds.forEach((nv, idx) => {
      const ry = y + 48 + idx * barRowH;
      const st = healthColor(nv.diem);
      const isTop3 = topCount > 0 && idx < topCount;
      const fromBottom = ds.length - 1 - idx;
      const isBottom3 = !isTop3 && bottomCount > 0 && fromBottom < bottomCount;
      const rowBg = isTop3
        ? (idx === 0 ? "#FCF9CE" : idx === 1 ? "#F1F8F6" : "#FCEFDC")
        : isBottom3
          ? (fromBottom === 2 ? "#FDF3F2" : fromBottom === 1 ? "#FAE6E7" : "#F9D3D2")
          : (idx % 2 === 1 ? "#F8FAFC" : "#FFFFFF");
      const leftBar = isTop3
        ? (idx === 0 ? "#F59E0B" : idx === 1 ? "#10B981" : "#EB590D")
        : isBottom3
          ? (fromBottom === 2 ? "#F87171" : fromBottom === 1 ? "#EF4444" : "#B91C1C")
          : "#93C5FD";
      body += `<rect x="${PAD + 2}" y="${ry - 4}" width="${CW - 4}" height="${barRowH}" fill="${rowBg}"/>`;
      body += `<rect x="${PAD + 2}" y="${ry - 4}" width="4" height="${barRowH}" fill="${leftBar}"/>`;
      body += `<text x="${PAD + 22}" y="${ry + 20}" font-size="12.5" font-weight="700" fill="${isBottom3 ? "#B91C1C" : "#64748B"}">${idx + 1}.</text>`;
      body += `<text x="${PAD + 50}" y="${ry + 20}" font-size="13.5" font-weight="700" fill="#0F172A">${esc(trunc(nv.hoTen, 22))}</text>`;
      if (isTop3 || isBottom3) {
        const pillFill = isTop3 ? "#108A54" : "#DC2626";
        const pillText = isTop3 ? `TOP ${idx + 1}` : "BOTTOM";
        const pillW = isTop3 ? 40 : 48;
        body += `<rect x="${PAD + 258}" y="${ry + 7}" width="${pillW}" height="18" rx="9" fill="${pillFill}"/>`;
        body += `<text x="${PAD + 258 + pillW / 2}" y="${ry + 19.5}" text-anchor="middle" font-size="8.5" font-weight="800" fill="#FFFFFF">${pillText}</text>`;
      } else {
        body += `<text x="${PAD + 260}" y="${ry + 20}" font-size="11.5" font-weight="600" fill="#64748B">${esc(nv.maNV)}</text>`;
      }
      body += drawProgressBar(PAD + 332, ry + 10, 310, 13, nv.diem, st.bar);
      body += `<text x="${PAD + 656}" y="${ry + 21}" font-size="13" font-weight="700" fill="${st.fg}">${esc(fmtPct(nv.diem))}</text>`;
      const dtPctTxt = nv.targetDT > 0.0001 ? ` (${fmtPct(nv.ptTarget, 0)})` : "";
      body += `<text x="${PAD + 748}" y="${ry + 21}" font-size="12" font-weight="600" fill="#334155">DT: ${esc(fmtNum(nv.dt))}${esc(dtPctTxt)}</text>`;
      body += `<text x="${PAD + CW - 18}" y="${ry + 21}" text-anchor="end" font-size="12" font-weight="600" fill="#475569">${nv.soMonDat}/${nv.tongMon} môn</text>`;
    });
  }
  y += chartH + 24;
  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 18, body, { fontFamily, bgFill: "#FFFFFF" });
}

// --- 8: HỒ SƠ SỨC KHỎE CHI TIẾT 1 NHÂN VIÊN (`sk_<maNV>`) — CHUẨN BỐ CỤC APP DMX GỌN GÀNG ---

function fmtFixed(value, digits = 2) {
  return new Intl.NumberFormat("vi-VN", {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  }).format(num(value));
}

function fmtPctSK(value) {
  const v = num(value);
  if (Math.abs(v - Math.round(v)) >= 0.05) return `${fmtFixed(v, 1)}%`;
  return `${Math.round(v)}%`;
}

function fmtHoursSK(value) {
  const v = num(value);
  if (Math.abs(v - Math.round(v)) >= 0.05) return `${fmtFixed(v, 1)}h`;
  return `${Math.round(v)}h`;
}

function wrapTextLines(text, maxChars = 34, maxLines = 2) {
  const words = str(text).trim().split(/\s+/).filter(Boolean);
  if (words.length === 0) return [""];
  const lines = [];
  let cur = "";
  for (const w of words) {
    const next = cur ? `${cur} ${w}` : w;
    if (next.length <= maxChars || !cur) {
      cur = next;
    } else {
      lines.push(cur);
      cur = w;
      if (lines.length === maxLines - 1) break;
    }
  }
  if (cur) {
    if (lines.length === maxLines - 1) {
      const usedCount = lines.join(" ").split(/\s+/).filter(Boolean).length;
      const rest = words.slice(usedCount).join(" ");
      lines.push(trunc(rest, maxChars + 2));
    } else {
      lines.push(trunc(cur, maxChars + 2));
    }
  }
  return lines.slice(0, maxLines);
}

function drawCompactMetricTile({ x, y, w, h, label, value, tbText, subText = "", state = "none", compact = false }) {
  const accent = state === "dat" ? "#10A35E" : state === "chua" ? "#DC2626" : "#CBD5E1";
  const tbBg = state === "dat" ? "#D6F7E5" : state === "chua" ? "#FDE0E0" : "#EEF2F7";
  const tbFg = state === "dat" ? "#0D7A47" : state === "chua" ? "#BD1F1F" : "#64748B";
  const valFg = state === "none" ? "#64748B" : "#0F172A";
  const padL = compact ? 10 : 12;
  const padR = compact ? 8 : 10;

  let svg = `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="8" fill="#FFFFFF" stroke="#E2E8F0"/>`;
  svg += `<rect x="${x + 0.5}" y="${y + 1}" width="3.5" height="${h - 2}" rx="1.75" fill="${accent}"/>`;

  // Row 1: Title left + optional subText pill right
  const subW = subText ? Math.min(w * 0.45, subText.length * 5.6 + 12) : 0;
  const maxLabelChars = Math.max(10, Math.floor((w - padL - padR - subW - (subW ? 6 : 0)) / (compact ? 5.8 : 6.4)));
  svg += `<text x="${x + padL}" y="${y + 16}" font-size="${compact ? 9.5 : 10.5}" font-weight="700" fill="#526075">${esc(trunc(label, maxLabelChars))}</text>`;

  if (subText) {
    const sx = x + w - padR - subW;
    svg += `<rect x="${sx}" y="${y + 5}" width="${subW}" height="15" rx="4" fill="#F1F5F9"/>`;
    svg += `<text x="${sx + subW / 2}" y="${y + 15.5}" text-anchor="middle" font-size="9" font-weight="600" fill="#475569">${esc(subText)}</text>`;
  }

  // Row 2: TB pill left (with crisp vector up/down arrow) + Big value right
  const hasArrow = state === "dat" || state === "chua";
  const tbFont = compact ? 9 : 10;
  const tbTextW = tbText.length * (compact ? 5.1 : 5.5) + (hasArrow ? 14 : 0) + 8;
  const tbW = Math.min(w * (compact ? 0.54 : 0.50), tbTextW);
  const tbX = x + padL;
  const tbY = y + h - 23;
  svg += `<rect x="${tbX}" y="${tbY}" width="${tbW}" height="18" rx="4.5" fill="${tbBg}"/>`;
  if (hasArrow) {
    const ax = tbX + 8;
    const ay = tbY + 9;
    const pts = state === "dat"
      ? `${ax},${ay - 3.5} ${ax - 3.2},${ay + 2.8} ${ax + 3.2},${ay + 2.8}`
      : `${ax},${ay + 3.5} ${ax - 3.2},${ay - 2.8} ${ax + 3.2},${ay - 2.8}`;
    svg += `<polygon points="${pts}" fill="${tbFg}"/>`;
    svg += `<text x="${tbX + 15}" y="${tbY + 12.5}" font-size="${tbFont}" font-weight="700" fill="${tbFg}">${esc(tbText)}</text>`;
  } else {
    svg += `<text x="${tbX + tbW / 2}" y="${tbY + 12.5}" text-anchor="middle" font-size="${tbFont}" font-weight="700" fill="${tbFg}">${esc(tbText)}</text>`;
  }

  const valFont = compact ? 15 : 17.5;
  svg += `<text x="${x + w - padR}" y="${y + h - 8.5}" text-anchor="end" font-size="${valFont}" font-weight="800" fill="${valFg}">${esc(value)}</text>`;
  return svg;
}

function drawGradientSummaryCard({ x, y, w, h, gradId, title, value, subtitle }) {
  const topH = Math.round(h * 0.30);
  const divY = Math.round(h * 0.72);
  let svg = `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="10" fill="url(#${gradId})"/>`;
  svg += `<rect x="${x}" y="${y}" width="4" height="${h}" rx="2" fill="#FFFFFF" fill-opacity="0.7"/>`;
  svg += `<rect x="${x + 4}" y="${y}" width="${w - 4}" height="${topH}" rx="2" fill="#FFFFFF" fill-opacity="0.12"/>`;
  svg += `<line x1="${x + 8}" y1="${y + divY}" x2="${x + w - 8}" y2="${y + divY}" stroke="#FFFFFF" stroke-opacity="0.28" stroke-width="1"/>`;
  svg += `<text x="${x + w / 2}" y="${y + 17}" text-anchor="middle" font-size="11.5" font-weight="700" fill="#FFFFFF" fill-opacity="0.96">${esc(title)}</text>`;
  svg += `<text x="${x + w / 2}" y="${y + divY - 6}" text-anchor="middle" font-size="24" font-weight="800" fill="#FFFFFF">${esc(value)}</text>`;
  svg += `<text x="${x + w / 2}" y="${y + h - 6}" text-anchor="middle" font-size="10.5" font-weight="700" fill="#FFFFFF" fill-opacity="0.92">${esc(subtitle)}</text>`;
  return svg;
}

function renderSingleEmployeeHealth(dataset, maNVTarget, fontFamily) {
  const W = 940;
  const PAD = 18;
  const CW = W - PAD * 2; // 904
  const ds = computeEmployeeHealth(dataset.duLieu, dataset.caiDat);
  const needle = String(maNVTarget || "").trim().toLowerCase();
  const nv = ds.find((x) => x.maNV.toLowerCase() === needle || x.maNV.toLowerCase().endsWith(needle));
  if (!nv) return null;

  // Nhóm nhân viên quản lý xếp hạng theo DT QĐ giảm dần (khớp tuyệt đối với App)
  const managedPool = ds.filter((x) => x.isManaged);
  const rankPool = (nv.isManaged && managedPool.length > 0 ? managedPool : ds)
    .slice()
    .sort((a, b) => (b.dt !== a.dt ? b.dt - a.dt : b.phanTramHTTB - a.phanTramHTTB));
  const hangNV = Math.max(1, rankPool.findIndex((x) => x.maNV === nv.maNV) + 1);
  const soNVXepHang = Math.max(1, rankPool.length);
  const { topCount, bottomCount } = getTopBottomQuota(soNVXepHang);
  const tierTag = topCount > 0 && hangNV <= topCount
    ? `TOP ${hangNV}`
    : bottomCount > 0 && hangNV > soNVXepHang - bottomCount
      ? "CẦN ĐẨY SỐ"
      : `HẠNG #${hangNV}/${soNVXepHang}`;

  const mucSK = nv.diem >= 95 ? "KHỎE" : nv.diem >= 75 ? "TRUNG BÌNH" : "CẦN BỨT TỐC";
  const skColor = nv.diem >= 95 ? "#15803D" : nv.diem >= 75 ? "#B45309" : "#DC2626";
  const skAccent = nv.diem >= 95 ? "#16A34A" : nv.diem >= 75 ? "#D97706" : "#DC2626";

  // Tính trung bình siêu thị từ nhóm NV có dữ liệu (khớp công thức App)
  const avgPool = managedPool.length > 0 ? managedPool : ds;
  const dsCoDT = avgPool.filter((x) => Math.abs(x.dt) > 0.001 || Math.abs(x.soLuong) > 0.001);
  const tbDTQDTuBang = dsCoDT.length > 0 ? dsCoDT.reduce((s, x) => s + x.dt, 0) / dsCoDT.length : null;
  const tbBillTuBang = dsCoDT.length > 0 ? dsCoDT.reduce((s, x) => s + x.soLuong, 0) / dsCoDT.length : null;
  const tbQuyDoiTuBang = dsCoDT.length > 0 ? dsCoDT.reduce((s, x) => s + x.tiTrong, 0) / dsCoDT.length : null;

  const skMeta = nv.skMeta || {};
  const tbDTQD = skMeta.tbDTQD != null ? num(skMeta.tbDTQD) : tbDTQDTuBang;
  const mtQD = nv.targetDT > 0.0001 ? nv.targetDT : (skMeta.mtQD > 40 ? skMeta.mtQD : 0);
  const ptTarget = mtQD > 0.0001 ? (nv.dt / mtQD) * 100 : nv.ptTarget;
  const tbTarget = mtQD > 0.0001 && tbDTQDTuBang != null && tbDTQDTuBang > 0
    ? (tbDTQDTuBang / mtQD) * 100
    : (skMeta.tbTarget != null ? num(skMeta.tbTarget) : null);
  const tbBill = skMeta.tbBill != null ? num(skMeta.tbBill) : tbBillTuBang;
  const tbQuyDoi = skMeta.tbQuyDoi != null ? num(skMeta.tbQuyDoi) : tbQuyDoiTuBang;

  const cmpState = (val, tb) => {
    if (tb != null && tb > 0) return val >= tb - 0.001 ? "dat" : "chua";
    return val > 0 ? "dat" : val < 0 ? "chua" : "none";
  };

  // Giờ công
  const tongGC = nv.gioCong + nv.gioCongHoTro;
  const dsCoGC = avgPool.filter((x) => x.gioCong > 0.001 || x.gioCongHoTro > 0.001);
  const tbGCTaiST = dsCoGC.length > 0 ? dsCoGC.reduce((s, x) => s + x.gioCong, 0) / dsCoGC.length : null;
  const showGioCong = nv.gioCong > 0.001 || (tbGCTaiST != null && tbGCTaiST > 0.001);

  let body = "";

  // ==================== 1. BANNER GRADIENT XANH ĐMX + VẠCH VÀNG ====================
  const bannerH = 104;
  body += `<defs>
    <linearGradient id="skBannerGrad" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#0B3B8C"/>
      <stop offset="100%" stop-color="#1E56C5"/>
    </linearGradient>
    <linearGradient id="skDtGreenGrad" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#16A34A"/>
      <stop offset="100%" stop-color="#0F683B"/>
    </linearGradient>
  </defs>`;
  body += `<rect x="0" y="0" width="${W}" height="${bannerH}" fill="url(#skBannerGrad)"/>`;
  body += `<rect x="0" y="${bannerH - 4}" width="${W}" height="4" fill="#FFD914"/>`;

  const storeUpper = String(dataset.donVi || "ĐIỆN MÁY XANH").toUpperCase();
  const capNhatStr = str(dataset.capNhatLuc).trim();
  const kickerLine = `${storeUpper}  •  Ngày ${fmtDateVN(dataset.ngay)}${capNhatStr ? `  •  Cập nhật: ${capNhatStr}` : ""}`;
  body += `<text x="${PAD + 4}" y="27" font-size="13" font-weight="700" fill="#BFDBFE">${esc(trunc(kickerLine, 84))}</text>`;
  body += `<text x="${PAD + 4}" y="60" font-size="24" font-weight="800" fill="#FFFFFF">${esc(trunc(`HỒ SƠ SỨC KHỎE: ${nv.hoTen.toUpperCase()}`, 56))}</text>`;
  const subLine = `MSNV: ${nv.maNV}   •   ${tierTag}   •   Chế độ: Lũy kế   •   Xếp loại: ${mucSK}`;
  body += `<text x="${PAD + 4}" y="86" font-size="13.5" font-weight="600" fill="#FEF08A">${esc(subLine)}</text>`;

  let y = bannerH + 14;

  // ==================== 2. 6 THẺ KPI ĐỒNG KÍCH THƯỚC (LƯỚI 3x2, CÓ MÀU NỀN, GỘP DT QĐ & TARGET) ====================
  const kGap = 10;
  const kW = (CW - kGap * 2) / 3;
  const kH = 110;

  const skBg = nv.diem >= 95 ? "#ECFDF5" : nv.diem >= 75 ? "#FFFBEB" : "#FEF2F2";
  const skBorder = nv.diem >= 95 ? "#86EFAC" : nv.diem >= 75 ? "#FDE68A" : "#FECACA";
  const dtUp = cmpState(nv.dt, tbDTQD) !== "chua";
  const billUp = cmpState(nv.soLuong, tbBill) !== "chua";
  const ttUp = cmpState(nv.tiTrong, tbQuyDoi) !== "chua";
  const gioUp = tbGCTaiST != null && tbGCTaiST > 0 ? nv.gioCong >= tbGCTaiST - 0.001 : true;
  const ptTargetStr = mtQD > 0.0001 ? fmtPctSK(ptTarget) : "--";

  const drawCardVectorIcon = (kind, ix, iy, color) => {
    switch (kind) {
      case "revenue":
        return `<g transform="translate(${ix},${iy})"><circle cx="6.5" cy="6.5" r="5.5" fill="none" stroke="${color}" stroke-width="1.5"/><path d="M6.5 3.2v6.6M4.8 4.8c0-.7.7-1.1 1.7-1.1s1.7.4 1.7 1.1c0 .8-.7 1.1-1.7 1.3-1 .2-1.7.6-1.7 1.3 0 .8.7 1.2 1.7 1.2s1.7-.4 1.7-1.2" fill="none" stroke="${color}" stroke-width="1.2" stroke-linecap="round"/></g>`;
      case "health":
        return `<g transform="translate(${ix},${iy})"><path d="M6.5 11.4S1.5 8.2 1.5 4.6C1.5 2.8 2.9 1.5 4.5 1.5c1 0 1.7.5 2 1.2.3-.7 1-1.2 2-1.2 1.6 0 3 1.3 3 3.1 0 3.6-5 6.8-5 6.8z" fill="${color}"/></g>`;
      case "trophy":
        return `<g transform="translate(${ix},${iy})"><path d="M3.2 2h6.6v3.2c0 2-1.4 3.4-3.3 3.4S3.2 7.2 3.2 5.2V2z" fill="none" stroke="${color}" stroke-width="1.4"/><path d="M3.2 3.2H1.6v1.2c0 1.2.7 2 1.6 2M9.8 3.2h1.6v1.2c0 1.2-.7 2-1.6 2M6.5 8.6v2.2M4.3 11.2h4.4" fill="none" stroke="${color}" stroke-width="1.3" stroke-linecap="round"/></g>`;
      case "bill":
        return `<g transform="translate(${ix},${iy})"><rect x="2.2" y="1.4" width="8.6" height="10.2" rx="1.4" fill="none" stroke="${color}" stroke-width="1.4"/><line x1="4.2" y1="4.5" x2="8.8" y2="4.5" stroke="${color}" stroke-width="1.2" stroke-linecap="round"/><line x1="4.2" y1="7" x2="8.8" y2="7" stroke="${color}" stroke-width="1.2" stroke-linecap="round"/><line x1="4.2" y1="9.4" x2="7.2" y2="9.4" stroke="${color}" stroke-width="1.2" stroke-linecap="round"/></g>`;
      case "ratio":
        return `<g transform="translate(${ix},${iy})"><rect x="1.8" y="7" width="2.2" height="4.5" rx="0.6" fill="${color}"/><rect x="5.4" y="4.5" width="2.2" height="7" rx="0.6" fill="${color}"/><rect x="9" y="2" width="2.2" height="9.5" rx="0.6" fill="${color}"/></g>`;
      case "clock":
        return `<g transform="translate(${ix},${iy})"><circle cx="6.5" cy="6.5" r="5.3" fill="none" stroke="${color}" stroke-width="1.4"/><path d="M6.5 3.6v3.2l2.2 1.3" fill="none" stroke="${color}" stroke-width="1.4" stroke-linecap="round"/></g>`;
      case "rank":
      default:
        return `<g transform="translate(${ix},${iy})"><polygon points="6.5,1.2 8.1,4.6 11.8,5.1 9.1,7.6 9.8,11.3 6.5,9.5 3.2,11.3 3.9,7.6 1.2,5.1 4.9,4.6" fill="${color}"/></g>`;
    }
  };

  const sixCards = [
    {
      icon: "revenue",
      label: "DT QĐ & TARGET",
      val: mtQD > 0.0001 ? `${fmtFixed(nv.dt, 1)} tr · ${ptTargetStr}` : `${fmtFixed(nv.dt, 1)} tr`,
      subPrefix: mtQD > 0.0001 ? `MT ${fmtFixed(mtQD, 1)} tr · ` : "",
      tbDir: dtUp ? "up" : "down",
      tbText: `TB ${tbDTQD != null ? fmtFixed(tbDTQD, 1) : "0"} tr`,
      solidGreen: true,
      border: "#16A34A",
      accent: "#16A34A",
      valColor: "#FFFFFF",
    },
    {
      icon: "health",
      label: "ĐIỂM SỨC KHỎE",
      val: `${fmtFixed(nv.diem, 2)}%`,
      sub: `Mức: ${mucSK}`,
      bg: skBg,
      border: skBorder,
      accent: skAccent,
      valColor: skColor,
    },
    {
      icon: "trophy",
      label: "MÔN THI ĐUA ĐẠT",
      val: `${nv.soMonDat}/${nv.tongMon}`,
      sub: `TB % HT môn: ${fmtFixed(nv.phanTramHTTB, 2)}%`,
      bg: "#EFF6FF",
      border: "#BFDBFE",
      accent: "#2563EB",
      valColor: "#1D4ED8",
    },
    {
      icon: "bill",
      label: "SỐ LƯỢT BILL",
      val: fmtInt(nv.soLuong),
      tbDir: billUp ? "up" : "down",
      tbText: `TB ${tbBill != null ? fmtInt(tbBill) : "0"} bill`,
      bg: "#FFF7ED",
      border: "#FED7AA",
      accent: "#EA580C",
      valColor: "#9A3412",
    },
    {
      icon: "ratio",
      label: "% TỈ TRỌNG / QĐ",
      val: fmtPctSK(nv.tiTrong),
      tbDir: ttUp ? "up" : "down",
      tbText: `TB ${tbQuyDoi != null ? fmtPctSK(tbQuyDoi) : "0%"}`,
      bg: "#F5F3FF",
      border: "#DDD6FE",
      accent: "#7C3AED",
      valColor: "#5B21B6",
    },
    showGioCong
      ? {
          icon: "clock",
          label: "GIỜ CÔNG TẠI ST",
          val: `${fmtFixed(nv.gioCong, 1)} giờ`,
          tbDir: gioUp ? "up" : "down",
          tbText: nv.gioCongHoTro > 0.001
            ? `TB ${tbGCTaiST != null ? fmtFixed(tbGCTaiST, 1) : "0,0"}h · HT +${fmtHoursSK(nv.gioCongHoTro)}`
            : `TB ${tbGCTaiST != null ? fmtFixed(tbGCTaiST, 1) : "0,0"}h`,
          bg: "#ECFEFF",
          border: "#A5F3FC",
          accent: "#0891B2",
          valColor: "#0E7490",
        }
      : {
          icon: "rank",
          label: "XẾP HẠNG SIÊU THỊ",
          val: `#${hangNV}/${soNVXepHang}`,
          sub: tierTag,
          bg: "#ECFEFF",
          border: "#A5F3FC",
          accent: "#0891B2",
          valColor: "#0E7490",
        },
  ];

  sixCards.forEach((item, idx) => {
    const col = idx % 3;
    const row = Math.floor(idx / 3);
    const x = PAD + col * (kW + kGap);
    const cy = y + row * (kH + kGap);
    const fillAttr = item.solidGreen ? "url(#skDtGreenGrad)" : item.bg;
    body += `<rect x="${x}" y="${cy}" width="${kW}" height="${kH}" rx="11" fill="${fillAttr}" stroke="${item.border}" stroke-width="1.2"/>`;
    if (!item.solidGreen) {
      body += `<rect x="${x + 0.5}" y="${cy + 1}" width="4.5" height="${kH - 2}" rx="2" fill="${item.accent}"/>`;
    }
    const lblColor = item.solidGreen ? "#F0FDF4" : "#475569";
    const subColor = item.solidGreen ? "#F0FDF4" : "#475569";
    const iconColor = item.solidGreen ? "#FEF08A" : item.accent;
    const valFontSize = item.val.length > 13 ? 22 : item.val.length > 10 ? 25 : 28;

    // Hàng tiêu đề gồm icon SVG vector + chữ căn giữa
    const approxLblW = item.label.length * 6.8;
    const groupW = 17 + approxLblW;
    const startX = x + (kW - groupW) / 2;
    body += drawCardVectorIcon(item.icon, Math.round(startX), cy + 12, iconColor);
    body += `<text x="${Math.round(startX + 17)}" y="${cy + 23}" font-size="12" font-weight="800" fill="${lblColor}">${esc(item.label)}</text>`;

    body += `<text x="${x + kW / 2}" y="${cy + 65}" text-anchor="middle" font-size="${valFontSize}" font-weight="800" fill="${item.valColor}">${esc(item.val)}</text>`;

    if (item.tbText) {
      const prefix = item.subPrefix || "";
      const fullTxt = trunc(`${prefix}${item.tbText}`, 30);
      const arrowColor = item.solidGreen
        ? (item.tbDir === "up" ? "#BBF7D0" : "#FECACA")
        : (item.tbDir === "up" ? "#15803D" : "#DC2626");
      const approxSubW = fullTxt.length * 6.1;
      const subStartX = x + (kW - (12 + approxSubW)) / 2;
      const ax = Math.round(subStartX + 4);
      const ay = cy + 89;
      const pts = item.tbDir === "up"
        ? `${ax},${ay - 3.5} ${ax - 3.5},${ay + 2.8} ${ax + 3.5},${ay + 2.8}`
        : `${ax},${ay + 3.5} ${ax - 3.5},${ay - 2.8} ${ax + 3.5},${ay - 2.8}`;
      body += `<polygon points="${pts}" fill="${arrowColor}"/>`;
      body += `<text x="${Math.round(subStartX + 12)}" y="${cy + 93}" font-size="11.5" font-weight="700" fill="${subColor}">${esc(fullTxt)}</text>`;
    } else {
      body += `<text x="${x + kW / 2}" y="${cy + 93}" text-anchor="middle" font-size="11.5" font-weight="700" fill="${subColor}">${esc(trunc(item.sub || "", 32))}</text>`;
    }
  });
  y += kH * 2 + kGap + 14;

  // ==================== 5. BẢNG TIẾN ĐỘ TỪNG MÔN THI ĐUA CÁ NHÂN (HEADER VÀNG ĐMX) ====================
  const mons = Array.isArray(nv.mon) ? nv.mon : [];
  const tblHeadH = 44;
  const rowH = 56;
  const bodyH = Math.max(1, mons.length) * rowH;
  const tableH = tblHeadH + bodyH;

  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>`;
  body += `<path d="M ${PAD + 12} ${y} H ${PAD + CW - 12} Q ${PAD + CW} ${y} ${PAD + CW} ${y + 12} V ${y + tblHeadH} H ${PAD} V ${y + 12} Q ${PAD} ${y} ${PAD + 12} ${y} Z" fill="#FFD914"/>`;

  body += `<text x="${PAD + 24}" y="${y + 27}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#0F172A">STT</text>`;
  body += `<text x="${PAD + 56}" y="${y + 27}" font-size="13.5" font-weight="800" fill="#0F172A">Môn thi đua cá nhân</text>`;
  body += `<text x="${PAD + CW - 156}" y="${y + 27}" text-anchor="end" font-size="13.5" font-weight="800" fill="#0F172A">Thực hiện / Target NV</text>`;
  body += `<text x="${PAD + CW - 18}" y="${y + 27}" text-anchor="end" font-size="13.5" font-weight="800" fill="#0F172A">% Hoàn thành</text>`;

  if (mons.length === 0) {
    body += `<text x="${W / 2}" y="${y + tblHeadH + 34}" text-anchor="middle" font-size="14" font-weight="600" fill="#64748B">Chưa có dữ liệu môn thi đua chi tiết cho nhân viên này.</text>`;
  } else {
    let ry = y + tblHeadH;
    const progMaxW = CW - 142;
    mons.forEach((m, idx) => {
      const pct = num(m.phanTram);
      const ok = Boolean(m.daDat) || pct >= 99.995;
      const diff = num(m.thucHien) - num(m.target);
      const isLast = idx === mons.length - 1;
      const rowBg = idx % 2 === 0 ? "#FFFFFF" : "#FBFDFF";

      if (isLast) {
        body += `<path d="M ${PAD + 1} ${ry} H ${PAD + CW - 1} V ${ry + rowH - 11} Q ${PAD + CW - 1} ${ry + rowH - 1} ${PAD + CW - 11} ${ry + rowH - 1} H ${PAD + 11} Q ${PAD + 1} ${ry + rowH - 1} ${PAD + 1} ${ry + rowH - 11} Z" fill="${rowBg}"/>`;
      } else {
        body += `<rect x="${PAD + 1}" y="${ry}" width="${CW - 2}" height="${rowH}" fill="${rowBg}"/>`;
      }

      // Thanh tiến độ nền màu
      const ratio = Math.max(0, Math.min(1, pct / 100));
      if (ratio > 0.002) {
        const bw = Math.max(14, Math.round(progMaxW * ratio));
        const barBg = ok ? "#BBF7D0" : pct >= 70 ? "#FDE68A" : pct >= 40 ? "#BFDBFE" : "#FECACA";
        body += `<rect x="${PAD + 2}" y="${ry + 4}" width="${bw}" height="${rowH - 8}" rx="7" fill="${barBg}"/>`;
      }

      // STT
      body += `<text x="${PAD + 24}" y="${ry + 33}" text-anchor="middle" font-size="13.5" font-weight="700" fill="#475569">${idx + 1}</text>`;

      // Tên môn + loại chỉ tiêu
      const isSL = String(m.maThe || "").toUpperCase().includes("SL");
      body += `<text x="${PAD + 56}" y="${ry + 25}" font-size="14.5" font-weight="800" fill="#0F172A">${esc(trunc(m.ten, 44))}</text>`;
      body += `<text x="${PAD + 56}" y="${ry + 44}" font-size="12" font-weight="600" fill="#64748B">${isSL ? "Số lượng (SL)" : "Doanh thu (DT)"}</text>`;

      // Thực hiện / Target NV + trạng thái đạt/thiếu
      body += `<text x="${PAD + CW - 156}" y="${ry + 25}" text-anchor="end" font-size="15.5" font-weight="800" fill="#0F172A">${esc(`${fmtFixed(m.thucHien, 2)} / ${fmtFixed(m.target, 2)}`)}</text>`;
      const diffTxt = diff >= -0.005 ? "Đã đạt target" : `Còn thiếu ${fmtFixed(Math.abs(diff), 2)}`;
      const diffFg = diff >= -0.005 ? "#15803D" : "#DC2626";
      body += `<text x="${PAD + CW - 156}" y="${ry + 44}" text-anchor="end" font-size="12" font-weight="700" fill="${diffFg}">${esc(diffTxt)}</text>`;

      // Pill % Hoàn thành (dùng SVG checkmark khi đạt, không dùng ký tự ✓ dễ lỗi font)
      const pillBg = ok ? "#DCFCE7" : pct >= 70 ? "#FEF3C7" : "#FEE2E2";
      const pillFg = ok ? "#14532D" : pct >= 70 ? "#92400E" : "#991B1B";
      const pillLabel = `${fmtFixed(pct, 1)}%`;
      const pillW = Math.max(88, pillLabel.length * 7.8 + (ok ? 30 : 20));
      const pillX = PAD + CW - 14 - pillW;
      const pillY = ry + (rowH - 28) / 2;
      body += `<rect x="${pillX}" y="${pillY}" width="${pillW}" height="28" rx="14" fill="${pillBg}"/>`;
      if (ok) {
        body += `<text x="${pillX + pillW / 2 - 7}" y="${pillY + 18.5}" text-anchor="middle" font-size="13.5" font-weight="800" fill="${pillFg}">${esc(pillLabel)}</text>`;
        const cx = pillX + pillW - 18;
        const cy2 = pillY + 14;
        body += `<polyline points="${cx - 4},${cy2} ${cx - 1},${cy2 + 3.2} ${cx + 4.5},${cy2 - 3.2}" fill="none" stroke="${pillFg}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>`;
      } else {
        body += `<text x="${pillX + pillW / 2}" y="${pillY + 18.5}" text-anchor="middle" font-size="13.5" font-weight="800" fill="${pillFg}">${esc(pillLabel)}</text>`;
      }

      if (!isLast) {
        body += `<line x1="${PAD + 1}" y1="${ry + rowH}" x2="${PAD + CW - 1}" y2="${ry + rowH}" stroke="#E2E8F0"/>`;
      }
      ry += rowH;
    });
  }

  y += tableH + 12;

  // ==================== 6. DOANH THU QĐ TỪNG THÁNG (NẾU CÓ) ====================
  const normMaNVChart = String(nv.maNV || "").trim().toUpperCase().replace(/^0+(?=\d)/, "");
  const curMonthKey = String(dataset.ngay || "").slice(0, 7);
  const monthlyMap = new Map();
  if (Array.isArray(dataset.monthlyStaffDTQD)) {
    for (const m of dataset.monthlyStaffDTQD) {
      const mk = String(m?.maThang || "").trim();
      if (!mk) continue;
      const nvMap = m?.nhanVien && typeof m.nhanVien === "object" ? m.nhanVien : {};
      const val = Number(nvMap[normMaNVChart] || nvMap[String(nv.maNV || "").trim()] || 0);
      if (val > 0.0001) {
        monthlyMap.set(mk, { maThang: mk, nhanThang: String(m.nhanThang || mk), dtQD: val });
      }
    }
  }
  if (curMonthKey && nv.dt > 0.0001) {
    const pCur = curMonthKey.split("-");
    const curLabel = pCur.length === 2 ? `${pCur[1]}/${pCur[0]}` : curMonthKey;
    monthlyMap.set(curMonthKey, { maThang: curMonthKey, nhanThang: curLabel, dtQD: nv.dt });
  }
  const skBoSungMap = dataset?.duLieu?.sucKhoeBoSungNhanVien || {};
  let skManualMonths = null;
  for (const [kMa, skObj] of Object.entries(skBoSungMap)) {
    const kNorm = String(kMa || "").trim().toUpperCase().replace(/^0+(?=\d)/, "");
    if (kNorm === normMaNVChart && skObj && typeof skObj.doanhThuQDTungThang === "object") {
      skManualMonths = skObj.doanhThuQDTungThang;
      break;
    }
  }
  if (skManualMonths) {
    for (const [label, rawVal] of Object.entries(skManualMonths)) {
      const val = Number(rawVal || 0);
      if (!(val > 0.0001)) continue;
      const m = String(label || "").trim().match(/^(\d{1,2})\/(\d{4})$/);
      if (!m) continue;
      const mk = `${m[2]}-${m[1].padStart(2, "0")}`;
      if (curMonthKey && mk > curMonthKey) continue;
      monthlyMap.set(mk, { maThang: mk, nhanThang: `${m[1].padStart(2, "0")}/${m[2]}`, dtQD: val });
    }
  }
  const monthlyPoints = Array.from(monthlyMap.values())
    .sort((a, b) => a.maThang.localeCompare(b.maThang))
    .slice(-6);

  if (monthlyPoints.length > 1) {
    const dtMonthH = 152;
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${dtMonthH}" rx="12" fill="#F8FAFF" stroke="#CFE0FA"/>`;
    body += `<text x="${PAD + 14}" y="${y + 22}" font-size="12" font-weight="800" fill="#1D4ED8">DOANH THU QĐ TỪNG THÁNG</text>`;
    body += `<text x="${PAD + CW - 14}" y="${y + 22}" text-anchor="end" font-size="11" font-weight="600" fill="#64748B">Đơn vị: triệu đồng</text>`;

    const maxDT = Math.max(1, ...monthlyPoints.map((pt) => pt.dtQD));
    const chartLeft = PAD + 18;
    const chartW = CW - 36;
    const slotW = chartW / monthlyPoints.length;
    const barW = Math.min(62, Math.max(30, Math.round(slotW * 0.44)));
    const barBaseY = y + dtMonthH - 26;
    const maxBarH = 74;

    monthlyPoints.forEach((pt, idx) => {
      const cx = chartLeft + slotW * (idx + 0.5);
      const bh = Math.max(10, Math.round((pt.dtQD / maxDT) * maxBarH));
      const bx = Math.round(cx - barW / 2);
      const by = barBaseY - bh;
      const isLast = idx === monthlyPoints.length - 1;
      const fillCol = isLast ? "#1D63ED" : "#3B82F6";
      body += `<rect x="${bx}" y="${by}" width="${barW}" height="${bh}" rx="6" fill="${fillCol}"/>`;
      body += `<text x="${cx}" y="${by - 6}" text-anchor="middle" font-size="12" font-weight="800" fill="#0F172A">${esc(fmtFixed(pt.dtQD, 1))}</text>`;
      body += `<text x="${cx}" y="${barBaseY + 16}" text-anchor="middle" font-size="11" font-weight="${isLast ? "800" : "600"}" fill="${isLast ? "#1D4ED8" : "#64748B"}">${esc(pt.nhanThang)}</text>`;
    });
    y += dtMonthH + 14;
  } else {
    y += 10;
  }

  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 16, body, { fontFamily, bgFill: "#F4F6F9" });
}

export function renderReportSvg(rawType, dataset) {
  const type = normalizeReportType(rawType);
  const { family } = resolveFontConfig();

  if (type.startsWith("sk_")) {
    const maNV = type.slice(3);
    const svg = renderSingleEmployeeHealth(dataset, maNV, family);
    return svg ? { type, title: `SỨC KHỎE NHÂN VIÊN ${maNV.toUpperCase()}`, svg } : null;
  }

  let svg;
  switch (type) {
    case "luyke_du_kien":
      svg = renderThiDuaReport(dataset, { realtime: false, duKien: true }, family);
      break;
    case "doanhthu_thidua_luyke":
      svg = renderThiDuaReport(dataset, { realtime: false, duKien: false }, family);
      break;
    case "doanhthu_thidua_realtime":
      svg = renderThiDuaReport(dataset, { realtime: true, duKien: false }, family);
      break;
    case "xep_hang_nv_luyke":
      svg = renderEmployeeRankingReport(dataset, { realtime: false }, family);
      break;
    case "xep_hang_nv_realtime":
      svg = renderEmployeeRankingReport(dataset, { realtime: true }, family);
      break;
    case "bieu_do_realtime_thang":
      svg = renderMonthlyRealtimeChart(dataset, family);
      break;
    case "bieu_do_suc_khoe_nv":
      svg = renderTeamHealthReport(dataset, family);
      break;
    default:
      svg = renderThiDuaReport(dataset, { realtime: false, duKien: true }, family);
  }

  return {
    type,
    title: TITLE_MAP[type] || "BÁO CÁO DMX",
    svg,
  };
}

/**
 * Dựng trực tiếp ảnh JPEG sắc nét từ dữ liệu Cloudflare D1 bằng Resvg + Sharp ngay trên VPS.
 */
export async function renderReportJpeg(rawType, dataset, { scale = 2.2, quality = 92 } = {}) {
  const built = renderReportSvg(rawType, dataset);
  if (!built?.svg) return null;

  const effectiveScale = scale;

  const { files, family } = resolveFontConfig();
  const resvg = new Resvg(built.svg, {
    fitTo: { mode: "zoom", value: effectiveScale },
    font: {
      fontFiles: files,
      loadSystemFonts: files.length === 0,
      defaultFontFamily: family,
    },
  });
  const rendered = resvg.render();
  const pngBuffer = rendered.asPng();
  let jpegBuffer = await sharp(pngBuffer)
    .jpeg({ quality, chromaSubsampling: "4:4:4", mozjpeg: true })
    .toBuffer();
  // Đảm bảo luôn < 980KB (ngưỡng previewImageUrl 1MB của LINE) mà vẫn giữ nguyên độ nét 4:4:4
  if (jpegBuffer.length > 980 * 1024) {
    jpegBuffer = await sharp(pngBuffer)
      .jpeg({ quality: 84, chromaSubsampling: "4:4:4", mozjpeg: true })
      .toBuffer();
  }

  const storeLabel = String(dataset?.donVi || dataset?.tenSieuThi || "").trim();
  const storePart = storeLabel ? ` ${storeLabel}` : "";
  return {
    buffer: jpegBuffer,
    width: rendered.width,
    height: rendered.height,
    reportType: built.type,
    title: built.title,
    text: `${built.title}${storePart} ngày ${fmtDateVN(dataset.ngay)}`,
    date: dataset.ngay,
    updatedAt: dataset.updatedAt,
  };
}


// ============================================================================
// RENDER ẢNH CÁC EVENT & CÁC NHÓM THEO DÕI ĐANG DIỄN RA TRONG NGÀY HIỆN TẠI
// ============================================================================

function vnTodayYMD() {
  const now = new Date(Date.now() + 7 * 3600 * 1000);
  return now.toISOString().slice(0, 10);
}

function escapeXmlSimple(v) {
  return String(v ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

function daysBetweenInclusive(startYmd, endYmd) {
  const a = Date.parse(`${startYmd}T00:00:00Z`);
  const b = Date.parse(`${endYmd}T00:00:00Z`);
  if (!Number.isFinite(a) || !Number.isFinite(b)) return 1;
  return Math.max(1, Math.round((b - a) / 86400000) + 1);
}

function fmtShortNumVN(val, isQty = false) {
  const n = Number(val) || 0;
  if (Math.abs(n - Math.round(n)) < 0.005) return String(Math.round(n));
  return n.toFixed(isQty ? 1 : 2).replace(".", ",");
}

function fmtYmdVN(ymd) {
  const parts = String(ymd || "").split("-");
  return parts.length === 3 ? `${parts[2]}/${parts[1]}/${parts[0]}` : String(ymd || "");
}

function normKeySimple(raw) {
  return String(raw || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/đ/g, "d")
    .replace(/Đ/g, "D")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "");
}

function renderEventSvgForBot(dataset, ev, todayStr, family) {
  const bd = String(ev.ngayBatDau || "");
  const kt = String(ev.ngayKetThuc || "");
  const allRows = Array.isArray(dataset.allDayRows) ? dataset.allDayRows : [];
  const inRange = allRows.filter((r) => String(r.ngay) >= bd && String(r.ngay) <= kt);

  const tongSoNgay = daysBetweenInclusive(bd, kt);
  const soNgayConLai = todayStr > kt ? 0 : daysBetweenInclusive(todayStr < bd ? bd : todayStr, kt);

  const dsNVQuanLy = Array.isArray(dataset.caiDat?.danhSachNhanVien) ? dataset.caiDat.danhSachNhanVien : [];
  const targetRieng = (ev.targetTheoNhanVien && typeof ev.targetTheoNhanVien === "object") ? ev.targetTheoNhanVien : {};
  const targetMacDinh = Number(ev.targetDoanhThuNV) || 0;

  const byMa = new Map();
  for (const nv of dsNVQuanLy) {
    const ma = String(nv?.maNV || "").trim();
    if (!ma) continue;
    byMa.set(ma, {
      maNV: ma,
      hoTen: String(nv?.hoTen || ma).trim(),
      daDat: 0,
      soNgayCoSoNV: 0,
      target: Number(targetRieng[ma]) || targetMacDinh,
    });
  }

  let soNgayCoSo = 0;
  for (const row of inRange) {
    const listRT = Array.isArray(row?.du_lieu?.doanhThuNhanVienRealtime) ? row.du_lieu.doanhThuNhanVienRealtime : [];
    if (listRT.length > 0) soNgayCoSo += 1;
    const seenDay = new Set();
    for (const item of listRT) {
      const ma = String(item?.maNV || "").trim();
      if (!ma) continue;
      const val = Number(item?.doanhThuQuyDoi ?? item?.doanhThuThuc ?? 0) || 0;
      if (!byMa.has(ma)) {
        byMa.set(ma, {
          maNV: ma,
          hoTen: String(item?.hoTen || ma).trim(),
          daDat: 0,
          soNgayCoSoNV: 0,
          target: Number(targetRieng[ma]) || targetMacDinh,
        });
      }
      const rec = byMa.get(ma);
      rec.daDat += val;
      if (Math.abs(val) > 0.0001 && !seenDay.has(ma)) {
        rec.soNgayCoSoNV += 1;
        seenDay.add(ma);
      }
    }
  }

  const rows = [...byMa.values()]
    .map((r) => {
      const pt = r.target > 0 ? (r.daDat / r.target) * 100 : 0;
      const thieu = Math.max(0, r.target - r.daDat);
      const canNgay = (r.target > 0 && thieu > 0.0001 && soNgayConLai > 0) ? thieu / soNgayConLai : 0;
      return { ...r, pt, thieu, canNgay };
    })
    .sort((a, b) => (Math.abs(b.daDat - a.daDat) > 0.0001 ? b.daDat - a.daDat : a.hoTen.localeCompare(b.hoTen, "vi")));

  if (!rows.length) return null;

  const tongDaDat = rows.reduce((s, r) => s + r.daDat, 0);
  const tongTarget = Number(ev.targetTongEvent) > 0
    ? Number(ev.targetTongEvent)
    : rows.reduce((s, r) => s + r.target, 0);
  const tongPT = tongTarget > 0 ? (tongDaDat / tongTarget) * 100 : 0;
  const tongThieu = Math.max(0, tongTarget - tongDaDat);
  const tongCanNgay = (tongTarget > 0 && tongThieu > 0.0001 && soNgayConLai > 0) ? tongThieu / soNgayConLai : 0;
  const soDat = rows.filter((r) => r.target > 0 && r.pt >= 100).length;

  const W = 780;
  const pad = 14;
  const cardW = W - pad * 2;
  const bannerH = 82;
  const topCardH = bannerH + 76;
  const headerH = 44;
  const rowH = 52;
  const footerRowH = 46;
  const tableH = headerH + rows.length * rowH + footerRowH;
  const storeFooterH = dataset?.donVi ? 28 : 0;
  const H = pad + topCardH + 12 + tableH + storeFooterH + pad;
  const ten = `BẢNG XẾP HẠNG DOANH THU EVENT: ${String(ev.tenEvent || "EVENT NHÂN VIÊN").toUpperCase()}`;
  const trangThai = soNgayConLai === 0 ? "Đã kết thúc" : `Còn ${soNgayConLai} ngày`;
  const sub = `${fmtYmdVN(bd)} - ${fmtYmdVN(kt)} • ${trangThai} • Có số Realtime ${soNgayCoSo}/${tongSoNgay} ngày`;

  const kpiW = (cardW - 32 - 20) / 3;
  const kpis = [
    ["TARGET TỔNG", `${fmtShortNumVN(tongTarget)} tr QĐ`, "#0F172A", "#F8FAFC", "#DCE3EE"],
    ["TỔNG DT EVENT", `${fmtShortNumVN(tongDaDat)} tr QĐ`, "#15803D", "#ECFDF5", "#BBF7D0"],
    ["ĐẠT TARGET", `${soDat}/${rows.length} NV`, "#B45309", "#FFFBEB", "#FDE68A"],
  ];

  const kpiSvg = kpis.map((k, i) => {
    const x = pad + 16 + i * (kpiW + 10);
    const y = pad + bannerH + 10;
    return `
      <rect x="${x}" y="${y}" width="${kpiW}" height="56" rx="10" fill="${k[3]}" stroke="${k[4]}" stroke-width="1"/>
      <text x="${x + kpiW / 2}" y="${y + 20}" text-anchor="middle" font-size="11" font-weight="700" fill="#64748B">${escapeXmlSimple(k[0])}</text>
      <text x="${x + kpiW / 2}" y="${y + 44}" text-anchor="middle" font-size="17.5" font-weight="800" fill="${k[2]}">${escapeXmlSimple(k[1])}</text>
    `;
  }).join("");

  const tblY = pad + topCardH + 12;
  const cols = [
    { x: pad + 8, w: 54, align: "middle" },
    { x: pad + 68, w: 238, align: "start" },
    { x: pad + 312, w: 96, align: "end" },
    { x: pad + 414, w: 102, align: "end" },
    { x: pad + 522, w: 96, align: "middle" },
    { x: pad + 624, w: 118, align: "end" },
  ];
  const anchorX = (c) => c.align === "start" ? c.x : (c.align === "middle" ? c.x + c.w / 2 : c.x + c.w);

  // Bảng màu TOP 3 & BOTTOM 3 đồng bộ 100% với BXH Nhân viên & App iOS
  const topAccentColors = ["#F59E0B", "#10B981", "#EB590D"];
  const topBgColors = ["#FCF9CE", "#F1F8F6", "#FCEFDC"];
  const topBadgeStyle = [
    { bg: "#FEF08A", fg: "#854D0E" },
    { bg: "#D1FAE5", fg: "#065F46" },
    { bg: "#FED7AA", fg: "#9A3412" },
  ];
  const bottomAccentColors = ["#B91C1C", "#EF4444", "#F87171"]; // fromBottom: 0 (cuối), 1 (áp chót), 2 (thứ 3 từ dưới lên)
  const bottomBgColors = ["#F9D3D2", "#FAE6E7", "#FDF3F2"];
  const bottomBadgeStyle = [
    { bg: "#DC2626", fg: "#FFFFFF" },
    { bg: "#FECACA", fg: "#991B1B" },
    { bg: "#FEE2E2", fg: "#991B1B" },
  ];

  const { topCount, bottomCount } = getTopBottomQuota(rows.length);
  const rowSvgs = rows.map((r, idx) => {
    const ry = tblY + headerH + idx * rowH;
    const hang = idx + 1;
    const isTop3 = topCount > 0 && hang <= topCount;
    const fromBottom = rows.length - 1 - idx;
    const isBottom3 = !isTop3 && bottomCount > 0 && fromBottom < bottomCount;

    const bg = isTop3
      ? topBgColors[idx]
      : isBottom3
        ? bottomBgColors[fromBottom]
        : (idx % 2 === 1 ? "#F8FAFC" : "#FFFFFF");
    const leftBarColor = isTop3
      ? topAccentColors[idx]
      : isBottom3
        ? bottomAccentColors[fromBottom]
        : "#93C5FD";

    let rankCell = "";
    if (isTop3) {
      const st = topBadgeStyle[idx];
      rankCell = `
        <rect x="${cols[0].x + 6}" y="${ry + 13}" width="${cols[0].w - 12}" height="26" rx="13" fill="${st.bg}"/>
        <text x="${anchorX(cols[0])}" y="${ry + 30.5}" text-anchor="middle" font-size="13" font-weight="800" fill="${st.fg}">#${hang}</text>
      `;
    } else if (isBottom3) {
      const st = bottomBadgeStyle[fromBottom];
      rankCell = `
        <rect x="${cols[0].x + 6}" y="${ry + 13}" width="${cols[0].w - 12}" height="26" rx="13" fill="${st.bg}"/>
        <text x="${anchorX(cols[0])}" y="${ry + 30.5}" text-anchor="middle" font-size="13" font-weight="800" fill="${st.fg}">#${hang}</text>
      `;
    } else {
      rankCell = `<text x="${anchorX(cols[0])}" y="${ry + 31}" text-anchor="middle" font-size="13.5" font-weight="700" fill="#64748B">${hang}</text>`;
    }

    const ptStr = r.target > 0 ? `${r.pt.toFixed(1)}%` : "--";
    const ptPillBg = r.target <= 0 ? "#F1F5F9" : (r.pt >= 100 ? "#DCFCE7" : (r.pt >= 80 ? "#FEF3C7" : "#FEE2E2"));
    const ptPillFg = r.target <= 0 ? "#64748B" : (r.pt >= 100 ? "#15803D" : (r.pt >= 80 ? "#B45309" : "#DC2626"));
    const dtColor = r.daDat > 0.0001 ? "#15803D" : "#475569";
    const canStr = r.target <= 0 ? "--" : (r.thieu <= 0.0001 ? "Đạt" : (soNgayConLai > 0 ? `${fmtShortNumVN(r.canNgay)}/ng` : `Thiếu ${fmtShortNumVN(r.thieu)}`));
    const canColor = r.target <= 0 ? "#64748B" : (r.thieu <= 0.0001 ? "#15803D" : (r.pt >= 80 ? "#B45309" : "#DC2626"));
    const subNV = `id: ${r.maNV} • ${r.soNgayCoSoNV}/${soNgayCoSo} ngày`;

    return `
      <rect x="${pad}" y="${ry}" width="${cardW}" height="${rowH}" fill="${bg}"/>
      <rect x="${pad}" y="${ry}" width="5" height="${rowH}" fill="${leftBarColor}"/>
      <line x1="${pad}" y1="${ry + rowH}" x2="${pad + cardW}" y2="${ry + rowH}" stroke="#E2E8F0" stroke-width="1"/>
      ${rankCell}
      <text x="${anchorX(cols[1])}" y="${ry + 23}" text-anchor="${cols[1].align}" font-size="14" font-weight="700" fill="#0F172A">${escapeXmlSimple(r.hoTen)}</text>
      <text x="${anchorX(cols[1])}" y="${ry + 41}" text-anchor="${cols[1].align}" font-size="11.5" font-weight="600" fill="#64748B">${escapeXmlSimple(subNV)}</text>
      <text x="${anchorX(cols[2])}" y="${ry + 31}" text-anchor="${cols[2].align}" font-size="13.5" font-weight="700" fill="#0F172A">${escapeXmlSimple(r.target > 0 ? fmtShortNumVN(r.target) : "--")}</text>
      <text x="${anchorX(cols[3])}" y="${ry + 31}" text-anchor="${cols[3].align}" font-size="14.5" font-weight="800" fill="${dtColor}">${escapeXmlSimple(fmtShortNumVN(r.daDat))}</text>
      <rect x="${cols[4].x + 10}" y="${ry + 13}" width="${cols[4].w - 20}" height="26" rx="8" fill="${ptPillBg}"/>
      <text x="${anchorX(cols[4])}" y="${ry + 30.5}" text-anchor="middle" font-size="12.5" font-weight="800" fill="${ptPillFg}">${escapeXmlSimple(ptStr)}</text>
      <text x="${anchorX(cols[5])}" y="${ry + 31}" text-anchor="${cols[5].align}" font-size="13.5" font-weight="800" fill="${canColor}">${escapeXmlSimple(canStr)}</text>
    `;
  }).join("");

  const footY = tblY + headerH + rows.length * rowH;
  const tongCanStr = tongTarget <= 0 ? "--" : (tongThieu <= 0.0001 ? "Đạt" : (soNgayConLai > 0 ? `${fmtShortNumVN(tongCanNgay)}/ng` : `Thiếu ${fmtShortNumVN(tongThieu)}`));
  const footerSvg = `
    <rect x="${pad}" y="${footY}" width="${cardW}" height="${footerRowH}" fill="#EFF6FF"/>
    <line x1="${pad}" y1="${footY}" x2="${pad + cardW}" y2="${footY}" stroke="#BFDBFE" stroke-width="1.5"/>
    <text x="${anchorX(cols[1])}" y="${footY + 28}" text-anchor="${cols[1].align}" font-size="13.5" font-weight="800" fill="#0F172A">TỔNG SIÊU THỊ (${rows.length} NV)</text>
    <text x="${anchorX(cols[2])}" y="${footY + 28}" text-anchor="${cols[2].align}" font-size="13.5" font-weight="800" fill="#0F172A">${escapeXmlSimple(fmtShortNumVN(tongTarget))}</text>
    <text x="${anchorX(cols[3])}" y="${footY + 28}" text-anchor="${cols[3].align}" font-size="14.5" font-weight="800" fill="#15803D">${escapeXmlSimple(fmtShortNumVN(tongDaDat))}</text>
    <text x="${anchorX(cols[4])}" y="${footY + 28}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#1D4ED8">${escapeXmlSimple(tongTarget > 0 ? `${tongPT.toFixed(1)}%` : "--")}</text>
    <text x="${anchorX(cols[5])}" y="${footY + 28}" text-anchor="${cols[5].align}" font-size="13.5" font-weight="800" fill="#B45309">${escapeXmlSimple(tongCanStr)}</text>
  `;

  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" font-family="${escapeXmlSimple(family)}, sans-serif">
    <rect width="${W}" height="${H}" fill="#F4F6FA"/>
    <clipPath id="clipTop"><rect x="${pad}" y="${pad}" width="${cardW}" height="${topCardH}" rx="14"/></clipPath>
    <g clip-path="url(#clipTop)">
      <rect x="${pad}" y="${pad}" width="${cardW}" height="${topCardH}" fill="#FFFFFF"/>
      <rect x="${pad}" y="${pad}" width="${cardW}" height="${bannerH}" fill="#0D2B6B"/>
      <rect x="${pad}" y="${pad + bannerH - 4}" width="${cardW}" height="4" fill="#FFD914"/>
      <g transform="translate(${pad + 16}, ${pad + 17})">
        <path d="M5 2h14v6c0 3.9-3.1 7-7 7s-7-3.1-7-7V2z" fill="#FFD914"/>
        <path d="M5 4H2v2.5C2 8.4 3.4 10 5.3 10.2M19 4h3v2.5c0 1.9-1.4 3.5-3.3 3.7" fill="none" stroke="#FFD914" stroke-width="2" stroke-linecap="round"/>
        <rect x="10.5" y="14.5" width="3" height="4" fill="#FFD914"/>
        <rect x="7" y="18.5" width="10" height="2.6" rx="1.2" fill="#FFD914"/>
      </g>
      <text x="${pad + 46}" y="${pad + 36}" font-size="18.5" font-weight="800" fill="#FFD914">${escapeXmlSimple(ten)}</text>
      <g transform="translate(${pad + 17}, ${pad + 51})">
        <rect x="1" y="2.5" width="13" height="12" rx="2" fill="none" stroke="#93C5FD" stroke-width="1.6"/>
        <line x1="1" y1="6.5" x2="14" y2="6.5" stroke="#93C5FD" stroke-width="1.4"/>
        <line x1="4.5" y1="0.8" x2="4.5" y2="3.8" stroke="#93C5FD" stroke-width="1.6" stroke-linecap="round"/>
        <line x1="10.5" y1="0.8" x2="10.5" y2="3.8" stroke="#93C5FD" stroke-width="1.6" stroke-linecap="round"/>
      </g>
      <text x="${pad + 37}" y="${pad + 64}" font-size="13" font-weight="600" fill="#E2E8F0">${escapeXmlSimple(sub)}</text>
    </g>
    <rect x="${pad}" y="${pad}" width="${cardW}" height="${topCardH}" rx="14" fill="none" stroke="#DCE3EE" stroke-width="1"/>
    ${kpiSvg}
    <clipPath id="clipTbl"><rect x="${pad}" y="${tblY}" width="${cardW}" height="${tableH}" rx="14"/></clipPath>
    <g clip-path="url(#clipTbl)">
      <rect x="${pad}" y="${tblY}" width="${cardW}" height="${headerH}" fill="#0D2B6B"/>
      <text x="${anchorX(cols[0])}" y="${tblY + 27}" text-anchor="${cols[0].align}" font-size="12" font-weight="800" fill="#FFFFFF">HẠNG</text>
      <text x="${anchorX(cols[1])}" y="${tblY + 27}" text-anchor="${cols[1].align}" font-size="12" font-weight="800" fill="#FFFFFF">NHÂN VIÊN</text>
      <text x="${anchorX(cols[2])}" y="${tblY + 27}" text-anchor="${cols[2].align}" font-size="12" font-weight="800" fill="#FFD914">TARGET</text>
      <text x="${anchorX(cols[3])}" y="${tblY + 27}" text-anchor="${cols[3].align}" font-size="12" font-weight="800" fill="#FFFFFF">TỔNG DT</text>
      <text x="${anchorX(cols[4])}" y="${tblY + 27}" text-anchor="${cols[4].align}" font-size="12" font-weight="800" fill="#FFD914">% HT</text>
      <text x="${anchorX(cols[5])}" y="${tblY + 27}" text-anchor="${cols[5].align}" font-size="12" font-weight="800" fill="#FFD914">CẦN/NGÀY</text>
      ${rowSvgs}
      ${footerSvg}
    </g>
    <rect x="${pad}" y="${tblY}" width="${cardW}" height="${tableH}" rx="14" fill="none" stroke="#DCE3EE" stroke-width="1"/>
    ${dataset?.donVi ? `<text x="${W / 2}" y="${tblY + tableH + 22}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#0F3073">${escapeXmlSimple(dataset.donVi)}</text>` : ""}
  </svg>`;
}

function renderDotTheoDoiSvgForBot(dataset, dot, todayStr, family) {
  const bd = String(dot.ngayBatDau || "");
  const kt = String(dot.ngayKetThuc || "");
  const dsMon = Array.isArray(dot.danhSachMon) ? dot.danhSachMon : [];
  if (!dsMon.length) return null;

  const allRows = Array.isArray(dataset.allDayRows) ? dataset.allDayRows : [];
  const inRange = allRows.filter((r) => String(r.ngay) >= bd && String(r.ngay) <= kt);

  const tongSoNgay = daysBetweenInclusive(bd, kt);
  const soNgayConLai = todayStr > kt ? 0 : daysBetweenInclusive(todayStr < bd ? bd : todayStr, kt);

  const tongTheoKhoa = new Map();
  let soNgayCoSo = 0;
  for (const row of inRange) {
    const listRT = Array.isArray(row?.du_lieu?.danhSachThiDuaRealtime) ? row.du_lieu.danhSachThiDuaRealtime : [];
    if (listRT.length > 0) soNgayCoSo += 1;
    for (const item of listRT) {
      const k1 = normKeySimple(item?.tenNganhHangGoc || item?.tenNganhHang || "");
      const k2 = normKeySimple(item?.tenNganhHang || "");
      const val = Number(item?.thucHien ?? 0) || 0;
      if (k1) tongTheoKhoa.set(k1, (tongTheoKhoa.get(k1) || 0) + val);
      if (k2 && k2 !== k1) tongTheoKhoa.set(k2, (tongTheoKhoa.get(k2) || 0) + val);
    }
  }

  const rows = dsMon.map((m) => {
    const k = normKeySimple(m.khoaMon || m.tenMon);
    const daDat = tongTheoKhoa.get(k) || 0;
    const target = Number(m.targetRieng) || 0;
    const pt = target > 0 ? (daDat / target) * 100 : 0;
    const thieu = Math.max(0, target - daDat);
    const canNgay = (target > 0 && thieu > 0.0001 && soNgayConLai > 0) ? thieu / soNgayConLai : 0;
    const isDT = String(m.loaiChiTieu || "").toLowerCase().includes("doanhthu") || String(m.loaiChiTieu || "").toUpperCase() === "DT";
    return {
      ten: `${String(m.tenMon || "").trim()} (${isDT ? "DT" : "SL"})`,
      isQty: !isDT,
      daDat,
      target,
      pt,
      thieu,
      canNgay,
    };
  });

  const soDat = rows.filter((r) => r.target > 0 && r.pt >= 100).length;
  const coTarget = rows.filter((r) => r.target > 0);
  const tbPT = coTarget.length ? coTarget.reduce((s, r) => s + r.pt, 0) / coTarget.length : 0;

  const W = 720;
  const pad = 14;
  const cardW = W - pad * 2; // 692
  const bannerH = 82;
  const topCardH = bannerH + 76;
  const headerH = 42;
  const colW = [44, 254, 168, 98, 128]; // sum = 692
  const colX = [];
  let cx = pad;
  for (const w of colW) {
    colX.push(cx);
    cx += w;
  }
  const progressMaxW = colW[0] + colW[1] + colW[2]; // 466

  const preparedRows = rows.map((r) => {
    const lines = wrapLines(r.ten, 26, 2);
    const h = Math.max(50, lines.length * 17 + 22);
    return { ...r, lines, h };
  });
  const totalRowsH = preparedRows.reduce((s, r) => s + r.h, 0);
  const tableH = headerH + totalRowsH;
  const storeFooterH = dataset?.donVi ? 28 : 0;
  const H = pad + topCardH + 12 + tableH + storeFooterH + pad;
  const ten = String(dot.tenDot || "ĐỢT THI ĐUA").toUpperCase();
  const trangThai = soNgayConLai === 0 ? "Đã kết thúc" : `Còn ${soNgayConLai} ngày`;
  const sub = `${fmtYmdVN(bd)} - ${fmtYmdVN(kt)} • ${trangThai} • Có số Realtime ${soNgayCoSo}/${tongSoNgay} ngày`;

  const kpiW = (cardW - 32 - 20) / 3;
  const kpis = [
    ["MÔN THEO DÕI", `${rows.length} môn`, "#0F172A"],
    ["ĐẠT MỤC TIÊU", `${soDat}/${rows.length}`, "#15803D"],
    ["TB % HT", `${tbPT.toFixed(1)}%`, "#1D4ED8"],
  ];

  const kpiSvg = kpis.map((k, i) => {
    const x = pad + 16 + i * (kpiW + 10);
    const y = pad + bannerH + 10;
    return `
      <rect x="${x}" y="${y}" width="${kpiW}" height="56" rx="10" fill="#F8FAFC" stroke="#DCE3EE" stroke-width="1"/>
      <text x="${x + kpiW / 2}" y="${y + 20}" text-anchor="middle" font-size="11" font-weight="700" fill="#64748B">${escapeXmlSimple(k[0])}</text>
      <text x="${x + kpiW / 2}" y="${y + 44}" text-anchor="middle" font-size="18" font-weight="800" fill="${k[2]}">${escapeXmlSimple(k[1])}</text>
    `;
  }).join("");

  const tblY = pad + topCardH + 12;
  let ry = tblY + headerH;
  const rowSvgs = preparedRows.map((r, idx) => {
    const h = r.h;
    const rowY = ry;
    ry += h;

    const ratio = r.target > 0 ? Math.max(0, Math.min(1, r.pt / 100)) : 0;
    let barSvg = "";
    if (ratio > 0.001) {
      const barW = Math.max(12, Math.round(progressMaxW * ratio));
      const rRight = Math.min(8, barW / 2);
      const by = rowY + 2;
      const bh = h - 4;
      barSvg = `<path d="M ${pad} ${by} H ${pad + barW - rRight} Q ${pad + barW} ${by} ${pad + barW} ${by + rRight} V ${by + bh - rRight} Q ${pad + barW} ${by + bh} ${pad + barW - rRight} ${by + bh} H ${pad} Z" fill="#DBEAFE"/>`;
    }

    const lineStep = 17;
    const startNameY = rowY + (h - (r.lines.length - 1) * lineStep) / 2 + 4.5;
    const nameSvg = r.lines.map((ln, li) => (
      `<text x="${colX[1] + 8}" y="${startNameY + li * lineStep}" font-size="13.5" font-weight="800" fill="#1E3A8A">${escapeXmlSimple(ln)}</text>`
    )).join("");

    const col2Right = colX[2] + colW[2] - 10;
    const topY = rowY + h / 2 - 2;
    const thTgTxt = `${fmtShortNumVN(r.daDat, r.isQty)} / ${r.target > 0 ? fmtShortNumVN(r.target, r.isQty) : "--"}`;
    const subTxt = r.target <= 0
      ? "Chưa đặt target"
      : (r.thieu <= 0.0001 ? "Đã đạt" : `Thiếu ${fmtShortNumVN(r.thieu, r.isQty)}`);
    const subClr = r.target <= 0 ? "#64748B" : (r.thieu <= 0.0001 ? "#17804F" : "#B82E2E");

    const ptStr = r.target > 0 ? `${Math.round(r.pt)}%` : "--";
    const ptColor = r.target <= 0 ? "#64748B" : (r.pt >= 100 ? "#15803D" : (r.pt >= 80 ? "#B45309" : "#B91C1C"));

    const pillW = colW[4] - 18;
    const pillH = 28;
    const pillX = colX[4] + 8;
    const pillY = rowY + (h - pillH) / 2;
    const isDat = r.target > 0 && r.thieu <= 0.0001;
    const canStr = r.target <= 0
      ? "--"
      : (isDat ? "Đạt" : (soNgayConLai > 0 ? `${fmtShortNumVN(r.canNgay, r.isQty)}/ng` : `Thiếu ${fmtShortNumVN(r.thieu, r.isQty)}`));
    const canColor = r.target <= 0 ? "#64748B" : (isDat ? "#15803D" : (r.pt >= 80 ? "#B45309" : "#B91C1C"));
    const pillContent = isDat
      ? `<text x="${pillX + pillW - 22}" y="${pillY + 19}" text-anchor="end" font-size="13.5" font-weight="800" fill="${canColor}">${escapeXmlSimple(canStr)}</text>${drawSvgCheck(pillX + pillW - 17, pillY + 8.5, 11, canColor)}`
      : `<text x="${pillX + pillW - 10}" y="${pillY + 19}" text-anchor="end" font-size="13.5" font-weight="800" fill="${canColor}">${escapeXmlSimple(canStr)}</text>`;

    return `
      <rect x="${pad}" y="${rowY}" width="${cardW}" height="${h}" fill="#EFF6FF"/>
      ${barSvg}
      <text x="${colX[0] + colW[0] / 2}" y="${rowY + h / 2 + 4.5}" text-anchor="middle" font-size="13" font-weight="700" fill="#1E3A8A" fill-opacity="0.78">${idx + 1}</text>
      ${nameSvg}
      <text x="${col2Right}" y="${topY}" text-anchor="end" font-size="13.5" font-weight="800" fill="#1A2233">${escapeXmlSimple(thTgTxt)}</text>
      <text x="${col2Right}" y="${topY + 16}" text-anchor="end" font-size="11.2" font-weight="700" fill="${subClr}">${escapeXmlSimple(subTxt)}</text>
      <text x="${colX[3] + colW[3] / 2}" y="${rowY + h / 2 + 5}" text-anchor="middle" font-size="14" font-weight="800" fill="${ptColor}">${escapeXmlSimple(ptStr)}</text>
      <rect x="${pillX}" y="${pillY}" width="${pillW}" height="${pillH}" rx="7" fill="#DBEAFE" fill-opacity="0.72"/>
      ${pillContent}
      <line x1="${pad}" y1="${rowY + h - 0.5}" x2="${pad + cardW}" y2="${rowY + h - 0.5}" stroke="#FFFFFF" stroke-opacity="0.88" stroke-width="1"/>
    `;
  }).join("");

  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" font-family="${escapeXmlSimple(family)}, sans-serif">
    <rect width="${W}" height="${H}" fill="#F4F6FA"/>
    <clipPath id="clipTopD"><rect x="${pad}" y="${pad}" width="${cardW}" height="${topCardH}" rx="14"/></clipPath>
    <g clip-path="url(#clipTopD)">
      <rect x="${pad}" y="${pad}" width="${cardW}" height="${topCardH}" fill="#FFFFFF"/>
      <rect x="${pad}" y="${pad}" width="${cardW}" height="${bannerH}" fill="#0D2B6B"/>
      <rect x="${pad}" y="${pad + bannerH - 4}" width="${cardW}" height="4" fill="#FFD914"/>
      <g transform="translate(${pad + 16}, ${pad + 17})">
        <circle cx="11" cy="11" r="10" fill="#EF4444"/>
        <circle cx="11" cy="11" r="6.8" fill="#FFFFFF"/>
        <circle cx="11" cy="11" r="3.6" fill="#EF4444"/>
        <circle cx="11" cy="11" r="1.4" fill="#FFD914"/>
      </g>
      <text x="${pad + 45}" y="${pad + 36}" font-size="21" font-weight="800" fill="#FFD914">${escapeXmlSimple(ten)}</text>
      <g transform="translate(${pad + 17}, ${pad + 51})">
        <rect x="1" y="2.5" width="13" height="12" rx="2" fill="none" stroke="#93C5FD" stroke-width="1.6"/>
        <line x1="1" y1="6.5" x2="14" y2="6.5" stroke="#93C5FD" stroke-width="1.4"/>
        <line x1="4.5" y1="0.8" x2="4.5" y2="3.8" stroke="#93C5FD" stroke-width="1.6" stroke-linecap="round"/>
        <line x1="10.5" y1="0.8" x2="10.5" y2="3.8" stroke="#93C5FD" stroke-width="1.6" stroke-linecap="round"/>
      </g>
      <text x="${pad + 37}" y="${pad + 64}" font-size="13" font-weight="600" fill="#E2E8F0">${escapeXmlSimple(sub)}</text>
    </g>
    <rect x="${pad}" y="${pad}" width="${cardW}" height="${topCardH}" rx="14" fill="none" stroke="#DCE3EE" stroke-width="1"/>
    ${kpiSvg}
    <clipPath id="clipTblD"><rect x="${pad}" y="${tblY}" width="${cardW}" height="${tableH}" rx="10"/></clipPath>
    <g clip-path="url(#clipTblD)">
      <rect x="${pad}" y="${tblY}" width="${cardW}" height="${headerH}" fill="#FFD914"/>
      <text x="${colX[0] + colW[0] / 2}" y="${tblY + 26}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#121726">STT</text>
      <text x="${colX[1] + 8}" y="${tblY + 26}" text-anchor="start" font-size="13.5" font-weight="800" fill="#121726">Môn theo dõi</text>
      <text x="${colX[2] + colW[2] - 10}" y="${tblY + 26}" text-anchor="end" font-size="13.5" font-weight="800" fill="#121726">TH / Target</text>
      <text x="${colX[3] + colW[3] / 2}" y="${tblY + 26}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#121726">% HT</text>
      <text x="${colX[4] + colW[4] - 10}" y="${tblY + 26}" text-anchor="end" font-size="13.5" font-weight="800" fill="#121726">Cần/ngày</text>
      ${rowSvgs}
    </g>
    <rect x="${pad}" y="${tblY}" width="${cardW}" height="${tableH}" rx="10" fill="none" stroke="#D8E0ED" stroke-width="1.2"/>
    ${dataset?.donVi ? `<text x="${W / 2}" y="${tblY + tableH + 22}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#0F3073">${escapeXmlSimple(dataset.donVi)}</text>` : ""}
  </svg>`;
}

export async function renderMultiReportJpegs(rawType, dataset, { todayStr = vnTodayYMD(), scale = 2.5, quality = 95 } = {}) {
  const type = normalizeReportType(rawType);
  const { files, family } = resolveFontConfig();
  const items = [];

  if (type === "cac_event_dang_chay") {
    const events = Array.isArray(dataset?.caiDat?.danhSachEventNhanVien) ? dataset.caiDat.danhSachEventNhanVien : [];
    for (const ev of events) {
      const bd = String(ev?.ngayBatDau || "");
      const kt = String(ev?.ngayKetThuc || "");
      if (!bd || !kt || todayStr < bd || todayStr > kt) continue;
      const svg = renderEventSvgForBot(dataset, ev, todayStr, family);
      if (svg) items.push({ key: `event_${ev.id || normKeySimple(ev.tenEvent)}`, title: ev.tenEvent || "Event", svg });
    }
  } else if (type === "cac_nhom_theo_doi") {
    const dots = Array.isArray(dataset?.caiDat?.danhSachDotThiDua) ? dataset.caiDat.danhSachDotThiDua : [];
    for (const dot of dots) {
      const bd = String(dot?.ngayBatDau || "");
      const kt = String(dot?.ngayKetThuc || "");
      if (!bd || !kt || todayStr < bd || todayStr > kt) continue;
      const svg = renderDotTheoDoiSvgForBot(dataset, dot, todayStr, family);
      if (svg) items.push({ key: `dot_${dot.id || normKeySimple(dot.tenDot)}`, title: dot.tenDot || "Theo dõi", svg });
    }
  }

  const results = [];
  for (const item of items) {
    const resvg = new Resvg(item.svg, {
      fitTo: { mode: "zoom", value: scale },
      font: {
        fontFiles: files,
        loadSystemFonts: files.length === 0,
        defaultFontFamily: family,
      },
    });
    const rendered = resvg.render();
    const jpegBuffer = await sharp(rendered.asPng())
      .jpeg({ quality, chromaSubsampling: "4:4:4", mozjpeg: true })
      .toBuffer();
    results.push({
      buffer: jpegBuffer,
      width: rendered.width,
      height: rendered.height,
      reportType: item.key,
      title: item.title,
      date: todayStr,
      updatedAt: dataset.updatedAt,
    });
  }
  return results;
}
