import { existsSync } from "node:fs";
import { Resvg } from "@resvg/resvg-js";
import sharp from "sharp";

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
    header: "#B5730A",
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
  const maNVTuThiDua = new Set();
  for (const [kNganh, inner] of Object.entries(bangThiDua)) {
    const m = obj(inner);
    const kRaw = khoaSoSanhThuan(kNganh);
    const kLoc = khoaMonThiDua(kNganh, caiDat);
    for (const kKey of new Set([kRaw, kLoc].filter(Boolean))) {
      const mergedNorm = mergeMonValueMap(bangThiDuaNormMap.get(kKey), m);
      bangThiDuaNormMap.set(kKey, mergedNorm);
      bangThiDuaTheoKhoa.set(kKey, mergedNorm);
    }
    bangThiDuaTheoKhoa.set(kNganh, mergeMonValueMap(bangThiDuaTheoKhoa.get(kNganh), m));
    for (const kNV of Object.keys(m)) {
      if (kNV && !kNV.startsWith("__") && /^\d+$/.test(kNV.trim())) {
        maNVTuThiDua.add(kNV.trim());
      }
    }
  }
  const bangThiDuaNormEntries = [...bangThiDuaNormMap.entries()];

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

  const managedSet = new Set(dsQuanLy.map((item) => str(item.maNV).trim()).filter(Boolean));
  const maNVs = new Set([
    ...managedSet,
    ...luyKe.map((item) => str(item.maNV).trim()).filter(Boolean),
    ...realtime.map((item) => str(item.maNV).trim()).filter(Boolean),
    ...maNVTuThiDua,
    ...Object.keys(sucKhoeBoSung).map((k) => k.trim()).filter(Boolean),
  ]);

  const tongDT = luyKe.reduce((sum, item) => sum + Math.max(0, num(item.doanhThuQD)), 0);
  const revSTLK = obj(duLieu?.doanhThu);
  const scaleTargetLK = phanTramTarget(caiDat, false) / 100;
  const targetSieuThiLK = (num(revSTLK.targetQuyDoi) || num(revSTLK.targetThuc)) * scaleTargetLK;
  const tongNVQuanLy = dsQuanLy.length > 0 ? dsQuanLy.length : maNVs.size;
  const targetMoiNV = tongNVQuanLy > 0 && targetSieuThiLK > 0 ? targetSieuThiLK / tongNVQuanLy : 0;

  return [...maNVs]
    .map((maNV) => {
      const nvQL = dsQuanLy.find((item) => str(item.maNV).trim() === maNV) || {};
      const nvLK = luyKe.find((item) => str(item.maNV).trim() === maNV) || {};
      const nvRT = realtime.find((item) => str(item.maNV).trim() === maNV) || {};
      const nv = Object.keys(nvLK).length ? nvLK : Object.keys(nvRT).length ? nvRT : nvQL;
      const sk = obj(sucKhoeBoSung[maNV]);

      const mon = [];
      const monMap = new Map();
      for (const { item, ten, tenGoc, kRaw, kLoc, kTenField, nguoiDuocGiao, mapMon } of cacMonPrepared) {
        if (nguoiDuocGiao.length && !nguoiDuocGiao.includes(maNV)) continue;
        const soNguoi = Math.max(1, nguoiDuocGiao.length || dsQuanLy.length || 1);
        const targetNV = num(mapMon[`__target_${maNV}__`]) || num(mapMon.__target_ca_nhan__) || (num(item.target) / soNguoi);
        const thucHien = num(mapMon[maNV]);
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

      return {
        maNV,
        hoTen: str(nvQL.hoTen).trim() || str(nv.hoTen).trim() || `NV ${maNV}`,
        isManaged: managedSet.size > 0 ? managedSet.has(maNV) : true,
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
function drawAppCumChiSoChinh({ x, y, w, totalH = 0, rev, scaleTarget, soDat, soDatDuKien = null, tongMon, realtime = false }) {
  const gap = 10;
  const rowH = totalH > 0 ? Math.max(100, Math.floor((totalH - gap) / 2)) : 100;
  const row2H = totalH > 0 ? Math.max(100, totalH - gap - rowH) : rowH;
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
    h: row2H,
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
    h: row2H,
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
    h: row2H,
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
    h: row2H,
    label: "TĂNG/GIẢM CÙNG KỲ",
    mainVal: `${dauTG}${fmtPct(tangGiam)}`,
    subVal: `TB3T: ${fmtNum(tb3T)}`,
    accentColor: "#4F46E5",
    headerTint: "#EEF2FF",
    mainColor: tgColor,
  });

  return { svg, height: rowH + gap + row2H };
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
    <text x="24" y="${y}" font-size="11.5" font-weight="600" fill="#64748B">${esc(donVi)}  •  Ảnh báo cáo tự động dựng trên VPS DMX</text>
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
  const heSoDuBao = soNgayQua > 0 ? tongNgay / soNgayQua : 1;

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
  const rightTxt = useDuKien ? `DK đạt: ${soDat}/${soMon} môn` : `Đạt: ${soDat}/${soMon} môn`;
  return `
    <rect x="${x}" y="${y}" width="${w}" height="${h}" ${rx > 0 ? `rx="${rx}"` : ""} fill="${nhom.palette.header}"/>
    <text x="${x + 12}" y="${y + Math.round(h * 0.65)}" font-size="12.5" font-weight="800" fill="#FFFFFF">${esc(trunc(leftTxt, Math.floor((w - 170) / 7.5)))}</text>
    <text x="${x + w - 12}" y="${y + Math.round(h * 0.65)}" text-anchor="end" font-size="12" font-weight="700" fill="#F8FAFC">${esc(rightTxt)}</text>
  `;
}

function fmtSignedDiff(v) {
  const n = num(v);
  if (n >= -0.005) return `+${fmtNum(Math.max(0, n))}`;
  return `-${fmtNum(Math.abs(n))}`;
}

function fmtSharePctVN(v) {
  const n = num(v);
  return `${n.toFixed(1).replace(".", ",")}%`;
}

/**
 * Tính toán bố cục phần đầu báo cáo Thi đua (Trái: Cụm 7 thẻ KPI • Phải: Bảng DOANH THU NHÂN VIÊN).
 * - Không có NV: giữ nguyên bề rộng gốc, KPI chiếm trọn chiều ngang.
 * - 1..9 NV: nới rộng ảnh lên >= 1220px, 1 bảng nhân viên đặt ngay bên phải cụm KPI.
 * - > 9 NV: nới rộng ảnh lên >= 1400px, tách 2 bảng nhân viên đặt cạnh nhau ngay bên phải cụm KPI.
 */
function resolveCompetitionHeroLayout(baseW, dataset, realtime = false) {
  const rankData = buildEmployeeRankingData(dataset, { realtime });
  const rows = Array.isArray(rankData?.rows) ? rankData.rows : [];
  if (rows.length === 0) {
    return { width: baseW, rows: [], splitTwo: false, staffPanelW: 0, heroGap: 0 };
  }
  const splitTwo = rows.length > 9;
  const targetW = splitTwo ? Math.max(baseW, 1400) : Math.max(baseW, 1220);
  const staffPanelW = splitTwo ? 660 : 450;
  return {
    width: targetW,
    rows,
    splitTwo,
    staffPanelW,
    heroGap: 14,
  };
}

/**
 * Vẽ khối Bảng Xếp Hạng Doanh Thu Nhân Viên (mẫu card trắng + thanh tiến độ xanh dương)
 * đặt bên phải cụm KPI trong ảnh Xuất Thi đua Lũy kế & Realtime.
 */
function drawEmployeeRevenueRankSection({ x, y, w, rows, splitTwo = false, minH = 0 }) {
  if (!Array.isArray(rows) || rows.length === 0) return { svg: "", height: 0 };

  const tongDTDuong = rows.reduce((s, r) => s + Math.max(0, num(r.dtQD)), 0);
  const maxDT = rows.reduce((m, r) => Math.max(m, num(r.dtQD)), 0);

  const gap = 10;
  const cards = splitTwo
    ? (() => {
        const mid = Math.ceil(rows.length / 2);
        return [
          { title: `DOANH THU NHÂN VIÊN (1–${mid})`, startRank: 1, list: rows.slice(0, mid) },
          { title: `DOANH THU NHÂN VIÊN (${mid + 1}–${rows.length})`, startRank: mid + 1, list: rows.slice(mid) },
        ];
      })()
    : [{ title: "DOANH THU NHÂN VIÊN", startRank: 1, list: rows }];

  const cardW = splitTwo ? (w - gap) / 2 : w;
  const maxRows = Math.max(...cards.map((c) => c.list.length));
  const padX = splitTwo ? 12 : 16;
  const headH = splitTwo ? 44 : 48;
  const rowH = splitTwo ? 29 : 31;
  const naturalH = headH + maxRows * rowH + 10;
  const cardH = Math.max(naturalH, minH);
  const innerW = cardW - padX * 2;
  const titleFont = splitTwo ? 13.5 : 16.5;
  const subFont = splitTwo ? 10.5 : 11.5;
  const nameFont = splitTwo ? 11.2 : 12.5;
  const valFont = splitTwo ? 10.8 : 12;
  const maxNameChars = splitTwo
    ? Math.max(15, Math.floor((innerW - 122) / (nameFont * 0.56)))
    : Math.max(20, Math.floor((innerW - 155) / (nameFont * 0.56)));

  let svg = "";
  cards.forEach((card, cIdx) => {
    const cx = x + cIdx * (cardW + gap);
    svg += `<rect x="${cx}" y="${y}" width="${cardW}" height="${cardH}" rx="12" fill="#FFFFFF" stroke="#D8E1EE" stroke-width="1.2"/>`;
    svg += `<text x="${cx + padX}" y="${y + (splitTwo ? 21 : 24)}" font-size="${titleFont}" font-weight="800" fill="#12357B">${esc(card.title)}</text>`;
    svg += `<text x="${cx + padX}" y="${y + (splitTwo ? 36 : 40)}" font-size="${subFont}" font-weight="600" fill="#64748B">DT QĐ (triệu) · % tỉ trọng · SL</text>`;

    card.list.forEach((r, idx) => {
      const rank = card.startRank + idx;
      const ry = y + headH + idx * rowH;
      const dtVal = num(r.dtQD);
      const slVal = num(r.soLuong);
      const sharePct = tongDTDuong > 0.0001 ? (Math.max(0, dtVal) / tongDTDuong) * 100 : 0;
      const barRatio = maxDT > 0.0001 ? Math.max(0, Math.min(1, dtVal / maxDT)) : 0;
      const leftLabel = `${rank}. ${trunc(r.hoTen || r.maNV, maxNameChars)}`;
      const rightLabel = `${fmtNum(dtVal)} · ${fmtSharePctVN(sharePct)} · SL ${fmtNum(slVal)}`;

      svg += `<text x="${cx + padX}" y="${ry + 13}" font-size="${nameFont}" font-weight="700" fill="#0F172A">${esc(leftLabel)}</text>`;
      svg += `<text x="${cx + cardW - padX}" y="${ry + 13}" text-anchor="end" font-size="${valFont}" font-weight="800" fill="#16479C">${esc(rightLabel)}</text>`;

      const barY = ry + 19;
      const barH = 6.5;
      svg += `<rect x="${cx + padX}" y="${barY}" width="${innerW}" height="${barH}" rx="3.25" fill="#E2E8F0"/>`;
      if (barRatio > 0.0001) {
        const fillW = Math.max(7, Math.round(innerW * barRatio));
        svg += `<rect x="${cx + padX}" y="${barY}" width="${fillW}" height="${barH}" rx="3.25" fill="#2563EB"/>`;
      }
    });
  });

  return { svg, height: cardH };
}

function drawCompetitionHeroRow({ x, y, cw, hero, rev, scaleTarget, soDat, soDatDuKien, tongMon, realtime }) {
  if (!hero.rows.length) {
    return drawAppCumChiSoChinh({
      x,
      y,
      w: cw,
      rev,
      scaleTarget,
      soDat,
      soDatDuKien,
      tongMon,
      realtime,
    });
  }
  const staffPre = drawEmployeeRevenueRankSection({
    x: 0,
    y: 0,
    w: hero.staffPanelW,
    rows: hero.rows,
    splitTwo: hero.splitTwo,
  });
  const heroH = Math.max(248, staffPre.height);
  const kpiW = cw - hero.staffPanelW - hero.heroGap;
  const kpi = drawAppCumChiSoChinh({
    x,
    y,
    w: kpiW,
    totalH: heroH,
    rev,
    scaleTarget,
    soDat,
    soDatDuKien,
    tongMon,
    realtime,
  });
  const staff = drawEmployeeRevenueRankSection({
    x: x + kpiW + hero.heroGap,
    y,
    w: hero.staffPanelW,
    rows: hero.rows,
    splitTwo: hero.splitTwo,
    minH: kpi.height,
  });
  return {
    svg: kpi.svg + staff.svg,
    height: Math.max(kpi.height, staff.height),
  };
}

function renderThiDuaBangTienDoNhom(dataset, items, groups, { realtime, duKien }, fontFamily) {
  const hero = resolveCompetitionHeroLayout(980, dataset, realtime);
  const W = hero.width;
  const PAD = 18;
  const CW = W - PAD * 2;
  const dl = dataset.duLieu;
  const cd = dataset.caiDat || {};
  const rev = obj(realtime ? dl.doanhThuRealtime : dl.doanhThu);
  const scaleTarget = phanTramTarget(cd, realtime) / 100;
  const dungDK = !realtime;
  const soDat = items.filter((d) => (dungDK ? d.daHoanThanhDuBao : d.daDat)).length;
  const soKhongDat = items.length - soDat;

  const nhanCheDo = !realtime
    ? duKien
      ? "LŨY KẾ (% DỰ KIẾN CUỐI THÁNG)"
      : "LŨY KẾ (TIẾN ĐỘ THEO NHÓM)"
    : "REALTIME (TIẾN ĐỘ THEO NHÓM)";

  const hdr = drawAppBannerHeader({
    width: W,
    kicker: `Ngày ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `BẢNG TỔNG HỢP THI ĐUA — ${nhanCheDo}`,
    subtitle: `Tổng: ${items.length} môn   •   ${dungDK ? "DK đạt" : "Đạt"}: ${soDat}   •   ${dungDK ? "DK chưa đạt" : "Chưa đạt"}: ${soKhongDat}`,
    isNeon: cd.giaoDienHienThi === "toi_neon",
  });

  let body = hdr.svg;
  let y = hdr.height + 14;

  const soDatThucTe = items.filter((d) => d.daDat).length;
  const soDatDuKienCount = items.filter((d) => d.daHoanThanhDuBao).length;
  const kpi = drawCompetitionHeroRow({
    x: PAD,
    y,
    cw: CW,
    hero,
    rev,
    scaleTarget,
    soDat: soDatThucTe,
    soDatDuKien: realtime ? null : soDatDuKienCount,
    tongMon: items.length,
    realtime,
  });
  body += kpi.svg;
  y += kpi.height + 14;

  // 6 cột: STT | Môn thi đua | Thực hiện / Target | Thừa / Thiếu | Hoàn thành | DK cuối tháng (hoặc Thừa/Thiếu LK ở Realtime)
  const extraW = Math.max(0, CW - 944);
  const colW = [
    44,
    290 + Math.round(extraW * 0.62),
    206 + Math.round(extraW * 0.16),
    128 + Math.round(extraW * 0.08),
    126 + Math.round(extraW * 0.06),
    0,
  ];
  colW[5] = CW - colW[0] - colW[1] - colW[2] - colW[3] - colW[4];
  const colX = [];
  let cx = PAD;
  for (const w of colW) {
    colX.push(cx);
    cx += w;
  }
  const progressMaxW = colW[0] + colW[1] + colW[2];
  const headerH = 42;
  const groupH = 34;

  const measureRow = (d) => {
    const maxChars = Math.max(28, Math.floor((colW[1] - (d.coSao ? 32 : 18)) / 8.2));
    const lines = wrapLines(d.ten, maxChars, 3);
    const h = Math.max(48, lines.length * 17 + 22);
    return { lines, h };
  };

  let bodyRowsH = 0;
  const renderList = [];
  if (items.length === 0) {
    bodyRowsH = 56;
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
  const clipId = "clipBangTienDo";
  body += `<defs><clipPath id="${clipId}"><rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="10"/></clipPath></defs>`;
  body += `<g clip-path="url(#${clipId})">`;

  // Header vàng ĐMX nổi bật giống hệt taoDongTieuDeBangTienDo + cột Thừa / Thiếu
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${headerH}" fill="#FFD914"/>`;
  const headers = [
    { txt: "STT", align: "middle", tx: colX[0] + colW[0] / 2 },
    { txt: "Môn thi đua", align: "start", tx: colX[1] + 10 },
    { txt: "Thực hiện / Target", align: "end", tx: colX[2] + colW[2] - 10 },
    { txt: "Thừa / Thiếu", align: "end", tx: colX[3] + colW[3] - 12 },
    { txt: "Hoàn thành", align: "middle", tx: colX[4] + colW[4] / 2 },
    { txt: !realtime ? "DK cuối tháng" : "Thừa/Thiếu LK", align: "end", tx: colX[5] + colW[5] - 14 },
  ];
  for (const h of headers) {
    body += `<text x="${h.tx}" y="${y + 26}" text-anchor="${h.align}" font-size="13.5" font-weight="800" fill="#121726">${esc(h.txt)}</text>`;
  }

  let ry = y + headerH;
  if (items.length === 0) {
    body += `<rect x="${PAD}" y="${ry}" width="${CW}" height="56" fill="#FFFFFF"/>`;
    body += `<text x="${W / 2}" y="${ry + 33}" text-anchor="middle" font-size="13.5" font-weight="600" fill="#64748B">Chưa có môn thi đua nào trong danh sách.</text>`;
  } else {
    for (const entry of renderList) {
      if (entry.kind === "group") {
        body += drawGroupHeaderBar({
          x: PAD,
          y: ry,
          w: CW,
          h: entry.h,
          nhom: entry.nhom,
          useDuKien: dungDK,
          rx: 0,
        });
        ry += entry.h;
        continue;
      }

      const { stt, item: d, palette, lines, h } = entry;
      const stHT = statusColor(d.pt);
      const stDK = statusColor(d.ptDuKien);
      body += `<rect x="${PAD}" y="${ry}" width="${CW}" height="${h}" fill="${palette.lightBg}"/>`;

      // Thanh tiến độ ngang màu nhóm chạy từ mép trái tới hết cột Thực hiện / Target
      const ratio = Math.max(0, Math.min(1, d.pt / 100));
      if (ratio > 0.001) {
        const barW = Math.max(12, Math.round(progressMaxW * ratio));
        const rRight = Math.min(8, barW / 2);
        const by = ry + 2;
        const bh = h - 4;
        body += `<path d="M ${PAD} ${by} H ${PAD + barW - rRight} Q ${PAD + barW} ${by} ${PAD + barW} ${by + rRight} V ${by + bh - rRight} Q ${PAD + barW} ${by + bh} ${PAD + barW - rRight} ${by + bh} H ${PAD} Z" fill="${palette.bar}"/>`;
      }

      // Cột 0: STT
      body += `<text x="${colX[0] + colW[0] / 2}" y="${ry + h / 2 + 4.5}" text-anchor="middle" font-size="13" font-weight="700" fill="${palette.text}" fill-opacity="0.78">${stt}</text>`;

      // Cột 1: Tên môn thi đua (+ sao đỏ SVG nếu đánh dấu sao)
      const nameColor = d.coSao ? "#DC2626" : palette.text;
      const lineStep = 17;
      const startNameY = ry + (h - (lines.length - 1) * lineStep) / 2 + 4.5;
      lines.forEach((ln, li) => {
        const textX = colX[1] + 10 + (d.coSao && li === 0 ? 16 : 0);
        if (d.coSao && li === 0) {
          body += drawSvgStar(colX[1] + 16, startNameY - 4.5, 5.5, "#DC2626");
        }
        body += `<text x="${textX}" y="${startNameY + li * lineStep}" font-size="13.5" font-weight="800" fill="${nameColor}">${esc(ln)}</text>`;
      });

      // Cột 2: Thực hiện / Target + dòng phụ Đã đạt chỉ tiêu / Còn thiếu
      const col2Right = colX[2] + colW[2] - 10;
      const topY = ry + h / 2 - 2;
      body += `<text x="${col2Right}" y="${topY}" text-anchor="end" font-size="13.5" font-weight="800" fill="${d.th < 0 ? "#DC2626" : "#1A2233"}">${esc(`${fmtNum(d.th)} / ${fmtNum(d.tg)}`)}</text>`;
      const subTxt = d.conThieu <= 0.005 ? "Đã đạt chỉ tiêu" : `Còn thiếu ${fmtNum(d.conThieu)}`;
      const subClr = d.conThieu <= 0.005 ? "#17804F" : "#B82E2E";
      body += `<text x="${col2Right}" y="${topY + 16}" text-anchor="end" font-size="11.2" font-weight="700" fill="${subClr}">${esc(subTxt)}</text>`;

      // Cột 3: Thừa / Thiếu (Thực hiện - Target: +X xanh lá / -X đỏ)
      const diffOk = d.chenhLech >= -0.005;
      const diffBg = diffOk ? "#DBFAE6" : "#FFE3E3";
      const diffFg = diffOk ? "#127D3B" : "#B82E2E";
      const diffW = colW[3] - 16;
      const diffH = 28;
      const diffX = colX[3] + 6;
      const diffY = ry + (h - diffH) / 2;
      body += `<rect x="${diffX}" y="${diffY}" width="${diffW}" height="${diffH}" rx="7" fill="${diffBg}" fill-opacity="0.82"/>`;
      body += `<text x="${diffX + diffW - 10}" y="${diffY + 19}" text-anchor="end" font-size="13.8" font-weight="800" fill="${diffFg}">${esc(fmtSignedDiff(d.chenhLech))}</text>`;

      // Cột 4: Hoàn thành (%)
      body += `<text x="${colX[4] + colW[4] / 2}" y="${ry + h / 2 + 5}" text-anchor="middle" font-size="14" font-weight="800" fill="${stHT.fg}">${esc(fmtPct(d.pt))}</text>`;

      // Cột 5: Pill DK cuối tháng (Lũy kế) hoặc Thừa/Thiếu LK sau cộng Realtime (Realtime)
      const pillW = colW[5] - 20;
      const pillH = 28;
      const pillX = colX[5] + 8;
      const pillY = ry + (h - pillH) / 2;
      if (realtime) {
        if (d.lkThuaThieuSauRT !== null && d.lkThuaThieuSauRT !== undefined) {
          const vLK = num(d.lkThuaThieuSauRT);
          const okLK = vLK >= -0.005;
          const lkFill = okLK ? "#DBFAE6" : "#FFE3E3";
          const lkFg = okLK ? "#127D3B" : "#BA1C1C";
          body += `<rect x="${pillX}" y="${pillY}" width="${pillW}" height="${pillH}" rx="7" fill="${lkFill}" fill-opacity="0.88"/>`;
          if (okLK) {
            body += `<text x="${pillX + pillW - 24}" y="${pillY + 19}" text-anchor="end" font-size="13.8" font-weight="800" fill="${lkFg}">${esc(`+${fmtNum(Math.max(0, vLK))}`)}</text>`;
            body += drawSvgCheck(pillX + pillW - 19, pillY + 8.5, 11, lkFg);
          } else {
            body += `<text x="${pillX + pillW - 10}" y="${pillY + 19}" text-anchor="end" font-size="13.8" font-weight="800" fill="${lkFg}">${esc(`-${fmtNum(Math.abs(vLK))}`)}</text>`;
          }
        } else {
          body += `<rect x="${pillX}" y="${pillY}" width="${pillW}" height="${pillH}" rx="7" fill="#E2E8F0" fill-opacity="0.65"/>`;
          body += `<text x="${pillX + pillW - 12}" y="${pillY + 19}" text-anchor="end" font-size="13.5" font-weight="700" fill="#64748B">—</text>`;
        }
      } else {
        body += `<rect x="${pillX}" y="${pillY}" width="${pillW}" height="${pillH}" rx="7" fill="${palette.bar}" fill-opacity="0.62"/>`;
        const dkRounded = `${Math.round(d.ptDuKien)}%`;
        if (d.daHoanThanhDuBao) {
          body += `<text x="${pillX + pillW - 24}" y="${pillY + 19}" text-anchor="end" font-size="14" font-weight="800" fill="${stDK.fg}">${esc(dkRounded)}</text>`;
          body += drawSvgCheck(pillX + pillW - 19, pillY + 8.5, 11, stDK.fg);
        } else {
          body += `<text x="${pillX + pillW - 10}" y="${pillY + 19}" text-anchor="end" font-size="14" font-weight="800" fill="${stDK.fg}">${esc(dkRounded)}</text>`;
        }
      }

      // Vạch ngăn trắng mảnh giữa các dòng
      body += `<line x1="${PAD}" y1="${ry + h - 0.5}" x2="${PAD + CW}" y2="${ry + h - 0.5}" stroke="#FFFFFF" stroke-opacity="0.88" stroke-width="1"/>`;
      ry += h;
    }
  }

  body += `</g>`;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="10" fill="none" stroke="#D8E0ED" stroke-width="1.2"/>`;
  y += tableH + 22;

  if (dataset.donVi) {
    body += `<text x="${W / 2}" y="${y}" text-anchor="middle" font-size="14" font-weight="800" fill="#0F3073">${esc(dataset.donVi)}</text>`;
    y += 16;
  }
  return svgShell(W, y + 6, body, { fontFamily, bgFill: "#FFFFFF" });
}

function renderThiDuaBang8Cot(dataset, items, groups, { realtime, duKien }, fontFamily) {
  const baseW = duKien ? 1040 : 940;
  const hero = resolveCompetitionHeroLayout(baseW, dataset, realtime);
  const W = hero.width;
  const PAD = 18;
  const CW = W - PAD * 2;
  const dl = dataset.duLieu;
  const cd = dataset.caiDat || {};
  const rev = obj(realtime ? dl.doanhThuRealtime : dl.doanhThu);
  const scaleTarget = phanTramTarget(cd, realtime) / 100;
  const soDat = items.filter((d) => (duKien ? d.daHoanThanhDuBao : d.daDat)).length;
  const soKhongDat = items.length - soDat;

  const nhanCheDo = !realtime
    ? duKien
      ? "LŨY KẾ (% DỰ KIẾN CUỐI THÁNG)"
      : "LŨY KẾ (THỰC HIỆN & TARGET)"
    : "REALTIME";
  const statsText = `Tổng: ${items.length} ngành hàng   •   ${duKien ? "Đạt dự kiến" : "Đạt"}: ${soDat}   •   ${duKien ? "Chưa đạt dự kiến" : "Không đạt"}: ${soKhongDat}`;

  const hdr = drawAppBannerHeader({
    width: W,
    kicker: `Ngày ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `BẢNG TỔNG HỢP THI ĐUA — ${nhanCheDo}`,
    subtitle: statsText,
    isNeon: cd.giaoDienHienThi === "toi_neon",
  });

  let body = hdr.svg;
  let y = hdr.height + 14;

  const soDatThucTe = items.filter((d) => d.daDat).length;
  const soDatDuKienCount = items.filter((d) => d.daHoanThanhDuBao).length;
  const kpi = drawCompetitionHeroRow({
    x: PAD,
    y,
    cw: CW,
    hero,
    rev,
    scaleTarget,
    soDat: soDatThucTe,
    soDatDuKien: realtime ? null : soDatDuKienCount,
    tongMon: items.length,
    realtime,
  });
  body += kpi.svg;
  y += kpi.height + 16;

  body += `<text x="${PAD}" y="${y + 4}" font-size="13" font-weight="700" fill="#475569">${esc(statsText)}</text>`;
  y += 16;

  const baseCW = baseW - PAD * 2;
  const extraW = Math.max(0, CW - baseCW);
  const colW = duKien
    ? [44, 266 + extraW, 54, 106, 106, 110, 102, 114, 102] // 9 cột
    : [46, 268 + extraW, 56, 108, 108, 114, 102, 102]; // 8 cột
  const colX = [];
  let cx = PAD;
  for (const w of colW) {
    colX.push(cx);
    cx += w;
  }

  const headerH = 44;
  const groupH = 36;
  const measureRow = (d) => {
    const maxChars = Math.max(25, Math.floor((colW[1] - (d.coSao ? 32 : 18)) / 8.2));
    const lines = wrapLines(d.ten, maxChars, 3);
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

  // Header xanh navy ĐMX + gạch vàng đáy
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${headerH}" fill="#0D2B6B"/>`;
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
    body += `<text x="${tx}" y="${y + 27}" text-anchor="${anchor}" font-size="11.5" font-weight="800" fill="${highlight ? "#FFCC00" : "#FFFFFF"}">${esc(t)}</text>`;
    if (i < colTitles.length - 1) {
      body += `<line x1="${colX[i] + colW[i]}" y1="${y}" x2="${colX[i] + colW[i]}" y2="${y + headerH - 3}" stroke="#FFFFFF" stroke-opacity="0.16" stroke-width="1"/>`;
    }
  });
  body += `<rect x="${PAD}" y="${y + headerH - 3}" width="${CW}" height="3" fill="#FFCC00"/>`;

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
  y += tableH + 20;

  if (dataset.donVi) {
    body += `<text x="${W / 2}" y="${y}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#0F3073">${esc(dataset.donVi)}</text>`;
    y += 14;
  }
  return svgShell(W, y + 6, body, { fontFamily, bgFill: "#FFFFFF" });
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
  const dl = dataset.duLieu;
  const cd = dataset.caiDat || {};
  const rev = obj(realtime ? dl.doanhThuRealtime : dl.doanhThu);
  const scaleTarget = phanTramTarget(cd, realtime) / 100;
  const soDat = items.filter((d) => (duKien ? d.daHoanThanhDuBao : d.daDat)).length;
  const soKhongDat = items.length - soDat;

  const soCot = Math.max(1, Math.min(4, Number(cd.soCotXuatAnh) || 3));
  const PAD = 18;
  const gap = 12;
  const baseCardW = soCot === 1 ? 760 : soCot === 2 ? 430 : soCot === 3 ? 330 : 275;
  const baseW = Math.max(820, PAD * 2 + soCot * baseCardW + (soCot - 1) * gap);
  const hero = resolveCompetitionHeroLayout(baseW, dataset, realtime);
  const W = hero.width;
  const CW = W - PAD * 2;
  const cardW = (CW - (soCot - 1) * gap) / soCot;
  const cardH = duKien ? 168 : 98;

  const nhanCheDo = !realtime
    ? duKien
      ? "LŨY KẾ (% DỰ KIẾN CUỐI THÁNG)"
      : "LŨY KẾ (THỰC HIỆN & TARGET)"
    : "REALTIME";
  const statsText = `Tổng: ${items.length} ngành hàng   •   ${duKien ? "Đạt dự kiến" : "Đạt"}: ${soDat}   •   ${duKien ? "Chưa đạt dự kiến" : "Không đạt"}: ${soKhongDat}`;

  const hdr = drawAppBannerHeader({
    width: W,
    kicker: `Ngày ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `BẢNG TỔNG HỢP THI ĐUA — ${nhanCheDo}`,
    subtitle: statsText,
    isNeon: cd.giaoDienHienThi === "toi_neon",
  });

  let body = hdr.svg;
  let y = hdr.height + 14;

  const soDatThucTe = items.filter((d) => d.daDat).length;
  const soDatDuKienCount = items.filter((d) => d.daHoanThanhDuBao).length;
  const kpi = drawCompetitionHeroRow({
    x: PAD,
    y,
    cw: CW,
    hero,
    rev,
    scaleTarget,
    soDat: soDatThucTe,
    soDatDuKien: realtime ? null : soDatDuKienCount,
    tongMon: items.length,
    realtime,
  });
  body += kpi.svg;
  y += kpi.height + 16;

  body += `<text x="${PAD}" y="${y + 4}" font-size="13" font-weight="700" fill="#475569">${esc(statsText)}</text>`;
  y += 16;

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

  y += 10;
  if (dataset.donVi) {
    body += `<text x="${W / 2}" y="${y}" text-anchor="middle" font-size="13.5" font-weight="800" fill="#0F3073">${esc(dataset.donVi)}</text>`;
    y += 14;
  }
  return svgShell(W, y + 6, body, { fontFamily, bgFill: "#FFFFFF" });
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
        { key: "name", lines: ["NHÂN VIÊN"], w: 258, align: "left", highlight: false },
        { key: "sl", lines: ["SỐ LƯỢNG"], w: 106, align: "right", highlight: false },
        { key: "dt", lines: ["DOANH THU", "QUY ĐỔI"], w: 172, align: "right", highlight: true },
        { key: "ptdt", lines: ["% HOÀN THÀNH", "DOANH THU"], w: 146, align: "center", highlight: true },
        { key: "vay", lines: ["DT QUY ĐỔI", "KHOẢN VAY"], w: 146, align: "right", highlight: false },
        { key: "titrong", lines: ["% TỈ TRỌNG"], w: 110, align: "right", highlight: false },
      ]
    : [
        { key: "rank", lines: ["HẠNG"], w: 58, align: "center", highlight: false },
        { key: "name", lines: ["NHÂN VIÊN"], w: 220, align: "left", highlight: false },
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
  const topBottomNote = topCount > 0 && bottomCount > 0
    ? `Đánh dấu nổi bật TOP ${topCount} dẫn đầu & BOTTOM ${bottomCount} cuối bảng`
    : topCount > 0
      ? `Đánh dấu nổi bật TOP ${topCount} dẫn đầu`
      : "Bảng tổng hợp xếp hạng nhân viên";

  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  ${realtime ? "REALTIME" : "LŨY KẾ"}  •  NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: realtime
      ? `BẢNG DOANH THU NHÂN VIÊN — REALTIME (${list.length} NV)`
      : `BẢNG XẾP HẠNG NHÂN VIÊN — LŨY KẾ (${list.length} NV • ${data.soMonThang} MÔN)`,
    subtitle: data.targetMoiNV > 0.0001
      ? `Target doanh thu/NV: ${fmtNum(data.targetMoiNV, 1)} tr  •  ${topBottomNote}`
      : topBottomNote,
    pillText: realtime ? "NV REALTIME" : "NV LŨY KẾ",
    pillColor: realtime ? "#F59E0B" : "#FACC15",
  });

  let y = hdr.height + 14;
  let body = hdr.svg;

  // Khung tóm tắt & Target doanh thu màu xanh nhạt giống hệt trên app (hopTomTat)
  const summaryH = 42;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${summaryH}" rx="10" fill="#EFF6FF" stroke="#BFDBFE" stroke-width="1.2"/>`;
  body += `<text x="${PAD + 14}" y="${y + 26}" font-size="13.5" font-weight="800" fill="#1D4ED8">${esc(summaryLine)}</text>`;
  y += summaryH + 12;

  if (list.length === 0) {
    body += `
      <rect x="${PAD}" y="${y}" width="${CW}" height="96" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>
      <text x="${W / 2}" y="${y + 54}" text-anchor="middle" font-size="16" font-weight="600" fill="#64748B">Chưa có dữ liệu doanh thu nhân viên cho ngày ${esc(fmtDateVN(dataset.ngay))}</text>
    `;
    y += 116;
  } else {
    const headerH = 50;
    const rowH = 54;
    const tableH = headerH + list.length * rowH;

    // Viền ngoài bảng + Header xanh ĐMX (#266BE9) kèm vạch vàng ĐMX (#FACC15)
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="10" fill="#FFFFFF" stroke="#CBD5E1" stroke-width="1.2"/>`;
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
        body += `<line x1="${c.x + c.w}" y1="${y}" x2="${c.x + c.w}" y2="${y + headerH - 3}" stroke="#FFFFFF" stroke-opacity="0.2" stroke-width="1"/>`;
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
          : (idx % 2 === 1 ? "#F8FAFC" : "#FFFFFF");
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
        body += `<line x1="${PAD}" y1="${ry + rowH}" x2="${PAD + CW}" y2="${ry + rowH}" stroke="#CBD5E1" stroke-width="1"/>`;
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
          body += `<line x1="${c.x}" y1="${ry}" x2="${c.x}" y2="${ry + rowH}" stroke="#E2E8F0" stroke-width="1"/>`;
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
            body += `<text x="${c.x + 10}" y="${ry + 23}" font-size="13.5" font-weight="700" fill="${textMain}">${esc(trunc(nv.hoTen, realtime ? 29 : 25))}</text>`;
            body += `<text x="${c.x + 10}" y="${ry + 41}" font-size="11.5" font-weight="600" fill="${textSub}">${esc(trunc(subLine, realtime ? 34 : 29))}</text>`;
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

    y += tableH + 16;
  }

  y += 12;
  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 18, body, {
    fontFamily,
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
  const W = 960;
  const PAD = 18;
  const CW = W - PAD * 2; // 924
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

  // Tiến độ tháng
  const revST = obj(dataset.duLieu?.doanhThu);
  const dayMatch = /^(\d{4})-(\d{2})-(\d{2})$/.exec(str(dataset.ngay));
  const fallbackDay = dayMatch ? Number(dayMatch[3]) : 1;
  const fallbackDaysInMonth = dayMatch ? new Date(Number(dayMatch[1]), Number(dayMatch[2]), 0).getDate() : 30;
  const soNgayQua = num(revST.soNgayDaQua) > 0 ? Math.round(num(revST.soNgayDaQua)) : Math.max(1, fallbackDay);
  const tongNgayThang = num(revST.tongSoNgay) > 0 ? Math.round(num(revST.tongSoNgay)) : fallbackDaysInMonth;
  const ptTienDo = num(revST.phanTramTienDoThang) > 0
    ? num(revST.phanTramTienDoThang)
    : (soNgayQua / Math.max(1, tongNgayThang)) * 100;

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
  const tbTraCham = skMeta.tbTraCham != null ? num(skMeta.tbTraCham) : null;
  const tbBanKem = skMeta.tbBanKem != null ? num(skMeta.tbBanKem) : null;

  const cmpState = (val, tb) => {
    if (tb != null && tb > 0) return val >= tb - 0.001 ? "dat" : "chua";
    return val > 0 ? "dat" : val < 0 ? "chua" : "none";
  };

  const ttDT1 = cmpState(nv.dt, tbDTQD);
  const ttDT2 = cmpState(ptTarget, tbTarget);
  const ttDT3 = cmpState(nv.soLuong, tbBill);
  const ttDT4 = cmpState(nv.tiTrong, tbQuyDoi);
  const ttDT5 = cmpState(nv.ptTraGop, tbTraCham);
  const ttDT6 = cmpState(nv.ptBanKem, tbBanKem);
  const soDatDT = [ttDT1, ttDT2, ttDT3, ttDT4, ttDT5, ttDT6].filter((s) => s === "dat").length;

  // Giờ công
  const tongGC = nv.gioCong + nv.gioCongHoTro;
  const dsCoGC = avgPool.filter((x) => x.gioCong > 0.001 || x.gioCongHoTro > 0.001);
  const tbGCTaiST = dsCoGC.length > 0 ? dsCoGC.reduce((s, x) => s + x.gioCong, 0) / dsCoGC.length : null;
  const tbGCHoTro = dsCoGC.length > 0 ? dsCoGC.reduce((s, x) => s + x.gioCongHoTro, 0) / dsCoGC.length : null;
  const ttGC1 = nv.gioCong > 0.001 ? (tbGCTaiST != null && tbGCTaiST > 0 ? (nv.gioCong >= tbGCTaiST - 0.001 ? "dat" : "chua") : "dat") : "none";
  const ttGC2 = nv.gioCongHoTro > 0.001 ? "dat" : "none";

  // Năng suất (tôn trọng cấu hình hienThiNangSuatNhanVien của App)
  const hienThiNS = dataset.caiDat?.hienThiNangSuatNhanVien !== false;
  const tbErp = skMeta.tbErp != null ? num(skMeta.tbErp) : null;
  const tbErpGC = skMeta.tbErpGC != null ? num(skMeta.tbErpGC) : null;
  const tbDtGC = skMeta.tbDtGC != null ? num(skMeta.tbDtGC) : null;
  const nsState = (val, tb) => {
    if (!hienThiNS) return "none";
    if (tb != null && tb > 0) return val >= tb - 0.001 ? "dat" : "chua";
    return val > 0 ? "dat" : "none";
  };
  const ttNS1 = nsState(nv.erp, tbErp);
  const ttNS2 = nsState(nv.erpGC, tbErpGC);
  const ttNS3 = nsState(nv.dtGC, tbDtGC);
  const soDatNS = [ttNS1, ttNS2, ttNS3].filter((s) => s === "dat").length;

  let y = 16;
  let body = "";

  // ==================== 1. HEADER ====================
  const metaLine = `${dataset.donVi}  •  Mã NV: ${nv.maNV}  •  Ngày ${fmtDateVN(dataset.ngay)}`;
  body += `<text x="${PAD}" y="${y + 13}" font-size="12" font-weight="700" fill="#64748B">${esc(trunc(metaLine, 72))}</text>`;

  const rankBadge = `Hạng ${hangNV}/${soNVXepHang} • Lũy kế`;
  const rankW = Math.max(138, rankBadge.length * 7.2 + 24);
  body += `<rect x="${W - PAD - rankW}" y="${y}" width="${rankW}" height="24" rx="7" fill="#E8F1FF" stroke="#C7DCFC"/>`;
  body += `<text x="${W - PAD - rankW / 2}" y="${y + 16}" text-anchor="middle" font-size="11.5" font-weight="800" fill="#1D4ED8">${esc(rankBadge)}</text>`;

  body += `<text x="${PAD}" y="${y + 42}" font-size="21.5" font-weight="800" fill="#0F172A">${esc(trunc(`SỨC KHỎE CHI TIẾT: ${nv.hoTen.toUpperCase()}`, 54))}</text>`;
  y += 52;

  // ==================== 1A. THANH TIẾN ĐỘ THÁNG ====================
  const tdH = 42;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tdH}" rx="10" fill="#FFFFFF" stroke="#DCE3EE"/>`;
  body += `<text x="${PAD + 14}" y="${y + 18}" font-size="12" font-weight="600" fill="#526075">Tiến độ tháng   <tspan font-weight="800" fill="#0F172A">Ngày ${soNgayQua} / ${tongNgayThang}</tspan></text>`;
  body += `<text x="${PAD + CW - 14}" y="${y + 18}" text-anchor="end" font-size="12" font-weight="800" fill="#0F172A">${esc(fmtFixed(ptTienDo, 1))}%</text>`;
  body += drawProgressBar(PAD + 14, y + 28, CW - 28, 6, ptTienDo, "#2563EB");
  y += tdH + 10;

  // ==================== 1B. KHỐI DOANH THU (LŨY KẾ) GỌN GÀNG ====================
  const dtBoxH = 148;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${dtBoxH}" rx="12" fill="#F0F7FF" stroke="#CDE0FA"/>`;
  body += `<text x="${PAD + 12}" y="${y + 20}" font-size="12" font-weight="800" fill="#1452C7">DOANH THU (LŨY KẾ)</text>`;
  body += `<rect x="${PAD + 158}" y="${y + 7}" width="38" height="19" rx="6" fill="#FFFFFF"/>`;
  body += `<text x="${PAD + 177}" y="${y + 20}" text-anchor="middle" font-size="11" font-weight="800" fill="#1452C7">${soDatDT}/6</text>`;
  if (mtQD > 0.0001) {
    body += `<text x="${PAD + CW - 12}" y="${y + 20}" text-anchor="end" font-size="11.5" font-weight="700" fill="#1452C7">Target: ${esc(fmtFixed(mtQD, 1))} tr</text>`;
  }

  const gapTile = 8;
  const dtTileW = (CW - 24 - gapTile * 2) / 3;
  const tileH = 52;
  const dtTiles = [
    {
      label: "DOANH THU QĐ",
      value: `${fmtFixed(nv.dt, 1)} tr`,
      tbText: tbDTQD != null ? `TB ${fmtFixed(tbDTQD, 1)} tr` : "TB 0 tr",
      subText: Math.abs(nv.dtVay) > 0.001 ? `Vay: ${fmtFixed(nv.dtVay, 1)} tr` : "",
      state: ttDT1,
    },
    {
      label: "% TARGET",
      value: fmtPctSK(ptTarget),
      tbText: tbTarget != null ? `TB ${fmtPctSK(tbTarget)}` : "TB 0%",
      subText: mtQD > 0.0001 ? `MT ${fmtFixed(mtQD, 1)} tr` : "",
      state: ttDT2,
    },
    {
      label: "SỐ LƯỢT BILL",
      value: fmtInt(nv.soLuong),
      tbText: tbBill != null ? `TB ${fmtInt(tbBill)}` : "TB 0",
      subText: "",
      state: ttDT3,
    },
    {
      label: "% TỈ TRỌNG / QĐ",
      value: fmtPctSK(nv.tiTrong),
      tbText: tbQuyDoi != null ? `TB ${fmtPctSK(tbQuyDoi)}` : "TB 0%",
      subText: "",
      state: ttDT4,
    },
    {
      label: "% TRẢ CHẬM",
      value: fmtPctSK(nv.ptTraGop),
      tbText: tbTraCham != null ? `TB ${fmtPctSK(tbTraCham)}` : "TB 0%",
      subText: "",
      state: ttDT5,
    },
    {
      label: "% BÁN KÈM",
      value: fmtPctSK(nv.ptBanKem),
      tbText: tbBanKem != null ? `TB ${fmtPctSK(tbBanKem)}` : "TB 0%",
      subText: "",
      state: ttDT6,
    },
  ];
  dtTiles.forEach((tile, idx) => {
    const col = idx % 3;
    const row = Math.floor(idx / 3);
    body += drawCompactMetricTile({
      x: PAD + 12 + col * (dtTileW + gapTile),
      y: y + 32 + row * (tileH + gapTile),
      w: dtTileW,
      h: tileH,
      ...tile,
      compact: false,
    });
  });
  y += dtBoxH + 10;

  // ==================== 1C. GIỜ CÔNG + NĂNG SUẤT GỌN GÀNG TRÊN CÙNG 1 HÀNG ====================
  const gcNsH = 94;
  const gcNsGap = 10;
  const gcBoxW = Math.round((CW - gcNsGap) * 0.415); // 379
  const nsBoxW = CW - gcNsGap - gcBoxW; // 535
  const nsBoxX = PAD + gcBoxW + gcNsGap;

  // Trái: Giờ công
  body += `<rect x="${PAD}" y="${y}" width="${gcBoxW}" height="${gcNsH}" rx="12" fill="#F0F5FF" stroke="#C7D9FA"/>`;
  body += `<text x="${PAD + 10}" y="${y + 20}" font-size="11.5" font-weight="800" fill="#234BC2">GIỜ CÔNG (LŨY KẾ)</text>`;
  const tongGCStr = `Tổng: ${fmtHoursSK(tongGC)}`;
  const tongGCW = Math.max(68, tongGCStr.length * 6.5 + 14);
  body += `<rect x="${PAD + gcBoxW - 10 - tongGCW}" y="${y + 7}" width="${tongGCW}" height="19" rx="6" fill="#FFFFFF"/>`;
  body += `<text x="${PAD + gcBoxW - 10 - tongGCW / 2}" y="${y + 20}" text-anchor="middle" font-size="10.5" font-weight="800" fill="#234BC2">${esc(tongGCStr)}</text>`;

  const gcTileW = (gcBoxW - 20 - 6) / 2;
  body += drawCompactMetricTile({
    x: PAD + 10,
    y: y + 32,
    w: gcTileW,
    h: tileH,
    label: "TẠI ST LÀM VIỆC",
    value: fmtHoursSK(nv.gioCong),
    tbText: tbGCTaiST != null ? `TB ${fmtFixed(tbGCTaiST, 1)}h` : "TB 0,0h",
    state: ttGC1,
    compact: true,
  });
  body += drawCompactMetricTile({
    x: PAD + 10 + gcTileW + 6,
    y: y + 32,
    w: gcTileW,
    h: tileH,
    label: "HỖ TRỢ ST KHÁC",
    value: fmtHoursSK(nv.gioCongHoTro),
    tbText: tbGCHoTro != null ? `TB ${fmtFixed(tbGCHoTro, 1)}h` : "TB 0,0h",
    state: ttGC2,
    compact: true,
  });

  // Phải: Năng suất
  body += `<rect x="${nsBoxX}" y="${y}" width="${nsBoxW}" height="${gcNsH}" rx="12" fill="#EEFBF4" stroke="#C4EBD6"/>`;
  body += `<text x="${nsBoxX + 10}" y="${y + 20}" font-size="11.5" font-weight="800" fill="#0D7A47">NĂNG SUẤT</text>`;
  body += `<rect x="${nsBoxX + 94}" y="${y + 7}" width="34" height="19" rx="6" fill="#FFFFFF"/>`;
  body += `<text x="${nsBoxX + 111}" y="${y + 20}" text-anchor="middle" font-size="10.5" font-weight="800" fill="#0D7A47">${hienThiNS ? `${soDatNS}/3` : "*"}</text>`;

  const nsTileW = (nsBoxW - 20 - 12) / 3;
  const nsTiles = [
    {
      label: "ĐIỂM ERP",
      value: hienThiNS ? fmtInt(nv.erp) : "*",
      tbText: hienThiNS ? (tbErp != null ? `TB ${fmtInt(tbErp)}` : "TB 0") : "TB *",
      state: ttNS1,
    },
    {
      label: "ĐIỂM / GIỜ",
      value: hienThiNS ? fmtInt(nv.erpGC) : "*",
      tbText: hienThiNS ? (tbErpGC != null ? `TB ${fmtInt(tbErpGC)}` : "TB 0") : "TB *",
      state: ttNS2,
    },
    {
      label: "DTQĐ / GIỜ",
      value: hienThiNS ? fmtFixed(nv.dtGC, 2) : "*",
      tbText: hienThiNS ? (tbDtGC != null ? `TB ${fmtFixed(tbDtGC, 2)}` : "TB 0") : "TB *",
      state: ttNS3,
    },
  ];
  nsTiles.forEach((tile, idx) => {
    body += drawCompactMetricTile({
      x: nsBoxX + 10 + idx * (nsTileW + 6),
      y: y + 32,
      w: nsTileW,
      h: tileH,
      ...tile,
      compact: true,
    });
  });
  y += gcNsH + 10;

  // ==================== 1D. DOANH THU QĐ TỪNG THÁNG (DƯỚI MỤC GIỜ CÔNG) ====================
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
  if (curMonthKey && nv.dtQD > 0.0001) {
    const pCur = curMonthKey.split("-");
    const curLabel = pCur.length === 2 ? `${pCur[1]}/${pCur[0]}` : curMonthKey;
    monthlyMap.set(curMonthKey, { maThang: curMonthKey, nhanThang: curLabel, dtQD: nv.dtQD });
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

  if (monthlyPoints.length > 0) {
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
    y += dtMonthH + 10;
  }

  // ==================== 2. HAI THẺ KPI THI ĐUA GRADIENT ====================
  const kpiH = 74;
  const kpiW = (CW - 10) / 2;
  const tyLeMon = nv.tongMon > 0 ? Math.round((nv.soMonDat / nv.tongMon) * 100) : 0;
  body += drawGradientSummaryCard({
    x: PAD,
    y,
    w: kpiW,
    h: kpiH,
    gradId: "kpiOrange",
    title: "MÔN THI ĐUA HOÀN THÀNH",
    value: `${nv.soMonDat}/${nv.tongMon}`,
    subtitle: `HOÀN THÀNH: ${tyLeMon}% SỐ MÔN`,
  });
  body += drawGradientSummaryCard({
    x: PAD + kpiW + 10,
    y,
    w: kpiW,
    h: kpiH,
    gradId: "kpiPurple",
    title: "% HT THI ĐUA TRUNG BÌNH",
    value: `${fmtFixed(nv.phanTramHTTB, 2)}%`,
    subtitle: `ĐẠT ${nv.soMonDat}  •  GẦN ĐẠT ${nv.soMonGanDat}  •  CHƯA ${nv.soMonChua}`,
  });
  y += kpiH + 10;

  // ==================== 3. BẢNG 8 CỘT CHI TIẾT CÁC MÔN THI ĐUA ====================
  const cols = [
    { label: "#", w: 38, align: "center" },
    { label: "MÔN THI ĐUA", w: 276, align: "left" },
    { label: "THỰC HIỆN", w: 96, align: "right" },
    { label: "TARGET", w: 96, align: "right" },
    { label: "% HT", w: 100, align: "center" },
    { label: "% HT ST", w: 88, align: "center" },
    { label: "CÒN LẠI", w: 104, align: "right" },
    { label: "TIẾN ĐỘ", w: 126, align: "center" },
  ]; // Tổng = 924
  const colX = [];
  let cx = PAD;
  for (const c of cols) {
    colX.push(cx);
    cx += c.w;
  }

  const mons = nv.mon;
  const preparedRows = mons.map((m) => {
    const fullName = `${m.ten} (${m.maThe || "DTLK"})`;
    const lines = wrapTextLines(fullName, 36, 2);
    const h = lines.length > 1 ? 50 : 40;
    return { m, lines, h };
  });
  const headerH = 38;
  const rowsTotalH = preparedRows.length > 0 ? preparedRows.reduce((s, r) => s + r.h, 0) : 52;
  const tableH = headerH + rowsTotalH;

  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="10" fill="#FFFFFF" stroke="#D6DFEC"/>`;
  body += `<path d="M ${PAD + 10} ${y} H ${PAD + CW - 10} Q ${PAD + CW} ${y} ${PAD + CW} ${y + 10} V ${y + headerH} H ${PAD} V ${y + 10} Q ${PAD} ${y} ${PAD + 10} ${y} Z" fill="#F0F4F9"/>`;
  body += `<line x1="${PAD}" y1="${y + headerH}" x2="${PAD + CW}" y2="${y + headerH}" stroke="#D5DFEC"/>`;

  cols.forEach((c, i) => {
    const xPos = c.align === "left"
      ? colX[i] + 8
      : c.align === "right"
        ? colX[i] + c.w - 8
        : colX[i] + c.w / 2;
    const anchor = c.align === "left" ? "start" : c.align === "right" ? "end" : "middle";
    body += `<text x="${xPos}" y="${y + 23}" text-anchor="${anchor}" font-size="10.5" font-weight="800" fill="#3E4C63">${esc(c.label)}</text>`;
  });

  if (preparedRows.length === 0) {
    body += `<text x="${W / 2}" y="${y + headerH + 31}" text-anchor="middle" font-size="13" font-weight="600" fill="#64748B">Chưa có dữ liệu môn thi đua cá nhân.</text>`;
  } else {
    let ry = y + headerH;
    preparedRows.forEach(({ m, lines, h }, idx) => {
      const isLast = idx === preparedRows.length - 1;
      const rowBg = m.daDat
        ? "#EDFCF2"
        : m.phanTram >= 70.0
          ? "#FFFBEB"
          : (idx % 2 === 0 ? "#FFF6F6" : "#FFECEF");

      if (isLast) {
        body += `<path d="M ${PAD + 1} ${ry} H ${PAD + CW - 1} V ${ry + h - 9} Q ${PAD + CW - 1} ${ry + h - 1} ${PAD + CW - 9} ${ry + h - 1} H ${PAD + 9} Q ${PAD + 1} ${ry + h - 1} ${PAD + 1} ${ry + h - 9} Z" fill="${rowBg}"/>`;
      } else {
        body += `<rect x="${PAD + 1}" y="${ry}" width="${CW - 2}" height="${h}" fill="${rowBg}"/>`;
        body += `<line x1="${PAD + 1}" y1="${ry + h}" x2="${PAD + CW - 1}" y2="${ry + h}" stroke="#E5EBF3"/>`;
      }

      const midY = ry + h / 2 + 4.5;

      // 0: #
      body += `<text x="${colX[0] + cols[0].w / 2}" y="${midY}" text-anchor="middle" font-size="12" font-weight="700" fill="#64748B">${idx + 1}</text>`;

      // 1: MÔN THI ĐUA
      if (lines.length === 1) {
        body += `<text x="${colX[1] + 8}" y="${midY}" font-size="12.2" font-weight="700" fill="#0F172A">${esc(lines[0])}</text>`;
      } else {
        body += `<text x="${colX[1] + 8}" y="${ry + 20}" font-size="12" font-weight="700" fill="#0F172A">${esc(lines[0])}</text>`;
        body += `<text x="${colX[1] + 8}" y="${ry + 36}" font-size="12" font-weight="700" fill="#0F172A">${esc(lines[1])}</text>`;
      }

      // 2: THỰC HIỆN
      body += `<text x="${colX[2] + cols[2].w - 8}" y="${midY}" text-anchor="end" font-size="12.2" font-weight="700" fill="#0F172A">${esc(fmtFixed(m.thucHien, 2))}</text>`;

      // 3: TARGET
      body += `<text x="${colX[3] + cols[3].w - 8}" y="${midY}" text-anchor="end" font-size="12.2" font-weight="600" fill="#64748B">${esc(fmtFixed(m.target, 2))}</text>`;

      // 4: % HT pill
      const pillBg = m.daDat ? "#D1F5DE" : m.phanTram >= 70.0 ? "#FDEBC2" : "#FAD6DC";
      const pillFg = m.daDat ? "#0D7A3D" : m.phanTram >= 70.0 ? "#B85C0A" : "#C21F29";
      const pillX = colX[4] + 8;
      const pillW = cols[4].w - 16;
      const pillY = ry + (h - 24) / 2;
      body += `<rect x="${pillX}" y="${pillY}" width="${pillW}" height="24" rx="6" fill="${pillBg}"/>`;
      body += `<text x="${pillX + pillW / 2}" y="${pillY + 16}" text-anchor="middle" font-size="11.5" font-weight="800" fill="${pillFg}">${esc(fmtFixed(m.phanTram, 2))}%</text>`;

      // 5: % HT ST
      body += `<text x="${colX[5] + cols[5].w / 2}" y="${midY}" text-anchor="middle" font-size="12" font-weight="700" fill="#64748B">${esc(fmtFixed(m.phanTramSieuThi, 2))}%</text>`;

      // 6: CÒN LẠI
      const conLaiVal = num(m.conLai);
      const isExceeded = conLaiVal <= 0.005;
      const conLaiStr = isExceeded
        ? (Math.abs(conLaiVal) > 0.005 ? `+${fmtFixed(Math.abs(conLaiVal), 2)}` : "0,00")
        : fmtFixed(conLaiVal, 2);
      const conLaiFg = isExceeded ? "#0D803D" : "#C71F29";
      body += `<text x="${colX[6] + cols[6].w - 8}" y="${midY}" text-anchor="end" font-size="12.2" font-weight="700" fill="${conLaiFg}">${esc(conLaiStr)}</text>`;

      // 7: TIẾN ĐỘ (thanh + chấm tròn đầu thanh như ảnh mẫu)
      const trackX = colX[7] + 12;
      const trackW = cols[7].w - 24;
      const trackY = ry + (h - 6) / 2;
      const barColor = m.daDat ? "#149E4D" : m.phanTram >= 70.0 ? "#F28F0D" : "#D62933";
      const clampedPct = Math.max(4, Math.min(100, num(m.phanTram)));
      const fillW = Math.round((trackW * clampedPct) / 100);
      body += `<rect x="${trackX}" y="${trackY}" width="${trackW}" height="6" rx="3" fill="#E3E8F2"/>`;
      body += `<rect x="${trackX}" y="${trackY}" width="${Math.max(6, fillW)}" height="6" rx="3" fill="${barColor}"/>`;
      body += `<circle cx="${trackX + 2}" cy="${trackY + 3}" r="4.2" fill="${barColor}"/>`;

      ry += h;
    });
  }

  y += tableH + 22;
  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 16, body, { fontFamily, bgFill: "#FFFFFF" });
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
export async function renderReportJpeg(rawType, dataset, { scale = 1.25, quality = 86 } = {}) {
  const built = renderReportSvg(rawType, dataset);
  if (!built?.svg) return null;

  const widthMatch = /width="(\d+)"/.exec(built.svg);
  const svgW = widthMatch ? Number(widthMatch[1]) : 1080;
  const effectiveScale = svgW < 960 ? Math.max(scale, 1.5) : scale;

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
  const jpegBuffer = await sharp(pngBuffer).jpeg({ quality }).toBuffer();

  return {
    buffer: jpegBuffer,
    width: rendered.width,
    height: rendered.height,
    reportType: built.type,
    title: built.title,
    text: `${built.title} ngày ${fmtDateVN(dataset.ngay)}`,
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

export async function renderMultiReportJpegs(rawType, dataset, { todayStr = vnTodayYMD(), scale = 1.5, quality = 86 } = {}) {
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
    const jpegBuffer = await sharp(rendered.asPng()).jpeg({ quality }).toBuffer();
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
