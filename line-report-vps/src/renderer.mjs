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
function phanTramTarget(caiDat, realtime) {
  const raw = num(caiDat[realtime ? "phanTramTargetRealtime" : "phanTramTargetLuyKe"]) || 100;
  return Math.min(200, Math.max(50, raw));
}
function locMonTheoDoi(items, caiDat, realtime) {
  const key = realtime ? "monThiDuaTheoDoiRealtime" : "monThiDuaTheoDoiLuyKe";
  const rawList = Array.isArray(caiDat[key]) ? caiDat[key] : [];
  if (!rawList.length) return items;
  const set = new Set();
  for (const k of rawList) {
    const kRaw = khoaSoSanhThuan(k);
    const kLoc = khoaMonThiDua(k, caiDat);
    if (kRaw) set.add(kRaw);
    if (kLoc) set.add(kLoc);
  }
  if (!set.size) return items;
  return items.filter((item) => {
    const goc = str(item.tenNganhHangGoc).trim();
    const ten = tenHienThiMon(item, caiDat);
    return (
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
export function mergeMonthDataset(dayRows = [], storeRow = {}, { targetMonth = "", fallbackDate = "" } = {}) {
  const rows = [...(Array.isArray(dayRows) ? dayRows : [])]
    .filter((r) => r && r.ngay && r.du_lieu && typeof r.du_lieu === "object")
    .sort((a, b) => String(b.ngay).localeCompare(String(a.ngay)));

  const caiDat = obj(storeRow?.cai_dat);
  const storeDonViFallback =
    [str(storeRow?.ma_sieu_thi).trim(), str(storeRow?.ten_sieu_thi).trim()].filter(Boolean).join(" — ") ||
    "ĐIỆN MÁY XANH";

  if (!rows.length) {
    return {
      empty: true,
      ngay: "",
      updatedAt: "",
      donVi: storeDonViFallback.toUpperCase(),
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

  const donViRaw = str(mergedDl.thongTinDonVi).trim() || storeDonViFallback;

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
    caiDat,
    duLieu: mergedDl,
    monthDays,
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
          : tinhPhanTram(num(item.thucHien), num(item.target), item.phanTramHTGoc);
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
  if (pct >= 100) return { fg: "#15803D", bg: "#DCFCE7", bar: "#16A34A", label: "ĐẠT" };
  if (pct >= 75) return { fg: "#B45309", bg: "#FEF3C7", bar: "#F59E0B", label: "GẦN ĐẠT" };
  return { fg: "#B91C1C", bg: "#FEE2E2", bar: "#EF4444", label: "CHƯA ĐẠT" };
}

function healthColor(diem) {
  if (diem >= 70) return { fg: "#15803D", bg: "#DCFCE7", bar: "#16A34A", label: "KHỎE" };
  if (diem >= 45) return { fg: "#B45309", bg: "#FEF3C7", bar: "#F59E0B", label: "TRUNG BÌNH" };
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

// --- 1, 2, 3: DOANH THU & THI ĐUA (LŨY KẾ DỰ KIẾN / LŨY KẾ THỰC HIỆN / REALTIME) ---

function renderThiDuaReport(dataset, { realtime = false, duKien = false }, fontFamily) {
  const W = 1080;
  const PAD = 20;
  const CW = W - PAD * 2;
  const dl = dataset.duLieu;
  const cd = dataset.caiDat;
  const rev = obj(realtime ? dl.doanhThuRealtime : dl.doanhThu);
  const scaleTarget = phanTramTarget(cd, realtime) / 100;

  const dtThuc = num(rev.doanhThuThuc);
  const dtQD = num(rev.doanhThuQuyDoi);
  const tgThuc = num(rev.targetThuc) * scaleTarget;
  const tgQD = num(rev.targetQuyDoi) * scaleTarget;
  const ptThuc = calcPct(dtThuc, tgThuc, scaleTarget === 1 ? rev.phanTramHTThuc : 0);
  const ptQD = calcPct(dtQD, tgQD, scaleTarget === 1 ? rev.phanTramHTQuyDoi : 0);
  const dkQD = num(rev.duKienQuyDoi) || num(rev.duKienThuc);
  const tgDK = tgQD || tgThuc;
  const ptDK = tgDK > 0 ? (dkQD / tgDK) * 100 : 0;
  const ptTG = num(rev.phanTramTraGop);
  const ptQDRatio = dtThuc > 0 ? ((dtQD - dtThuc) / dtThuc) * 100 : 0;
  const { day, totalDays } = daysInMonth(dataset.ngay);
  const soNgayQua = num(rev.soNgayDaQua) || day;
  const tongNgay = num(rev.tongSoNgay) || totalDays;
  const ptTienDo = num(rev.phanTramTienDoThang) || (tongNgay > 0 ? (soNgayQua / tongNgay) * 100 : 0);

  const rawItems = locMonTheoDoi(arr(realtime ? dl.danhSachThiDuaRealtime : dl.danhSachThiDua), cd, realtime);
  const items = rawItems
    .map((it) => {
      const th = num(it.thucHien);
      const tg = num(it.target);
      const pt = calcPct(th, tg, it.phanTramHTGoc);
      const dkVal = num(it.duKienGoc) || (soNgayQua > 0 ? (th / soNgayQua) * tongNgay : th);
      const ptDuKien = num(it.phanTramDuBaoGoc) || (tg > 0 ? (dkVal / tg) * 100 : pt);
      const metric = duKien ? ptDuKien : pt;
      return {
        ten: tenHienThiMon(it, cd) || "Ngành hàng",
        th,
        tg,
        conThieu: Math.max(0, tg - th),
        pt,
        dkVal,
        ptDuKien,
        metric,
      };
    })
    .sort((a, b) => b.metric - a.metric);

  const achieved = items.filter((x) => x.metric >= 100).length;
  const modeTitle = realtime
    ? "BẢNG DOANH THU & THI ĐUA — REALTIME"
    : duKien
      ? "BẢNG TỔNG HỢP THI ĐUA — LŨY KẾ (% DỰ KIẾN)"
      : "BẢNG TỔNG HỢP THI ĐUA — LŨY KẾ (THỰC HIỆN & TARGET)";

  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: modeTitle,
    subtitle: `Tổng ${items.length} ngành hàng  •  Đạt: ${achieved}  •  Chưa đạt: ${Math.max(0, items.length - achieved)}`,
    pillText: realtime ? "REALTIME" : duKien ? "DỰ KIẾN THÁNG" : "LŨY KẾ",
    pillColor: realtime ? "#F59E0B" : "#FACC15",
    pillTextColor: "#0F172A",
  });

  let y = hdr.height + 16;
  const gap = 12;
  const kw = (CW - gap * 3) / 4;
  const kh = 104;
  let body = hdr.svg;

  // 4 KPI Cards (không hiển thị Doanh thu thực)
  body += drawKpiCard({
    x: PAD,
    y,
    w: kw,
    h: kh,
    gradId: "kpiIndigo",
    label: realtime ? "DOANH THU QUY ĐỔI (RT)" : "DOANH THU QUY ĐỔI LŨY KẾ",
    mainVal: fmtNum(dtQD),
    sub1: `Target QĐ: ${fmtNum(tgQD)}`,
    sub2: `HT QĐ: ${fmtPct(ptQD)}`,
  });
  body += drawKpiCard({
    x: PAD + kw + gap,
    y,
    w: kw,
    h: kh,
    gradId: realtime ? "kpiAmber" : ptDK >= 100 ? "kpiGreen" : "kpiAmber",
    label: realtime ? "% HT TARGET NGÀY" : "DỰ KIẾN CUỐI THÁNG",
    mainVal: realtime ? fmtPct(ptQD) : fmtNum(dkQD),
    sub1: realtime ? `DT QĐ / Target: ${fmtNum(dtQD)} / ${fmtNum(tgQD)}` : `Dự kiến đạt: ${fmtPct(ptDK)}`,
    sub2: realtime ? `% Quy đổi: ${fmtPct(num(rev.phanTramQuyDoi) || ptQDRatio)}` : `Tiến độ tháng: ${soNgayQua}/${tongNgay} ngày (${fmtPct(ptTienDo, 0)})`,
  });
  body += drawKpiCard({
    x: PAD + (kw + gap) * 2,
    y,
    w: kw,
    h: kh,
    gradId: "kpiBlue",
    label: realtime ? "KHÁCH & ĐƠN HÀNG (RT)" : "KHÁCH HÀNG & TRẢ GÓP",
    mainVal: `${fmtInt(rev.luotKhach)} khách`,
    sub1: `Số Bill: ${fmtInt(rev.soBill)}  •  PVTC: ${fmtPct(num(rev.phanTramPVTC))}`,
    sub2: `Tỷ lệ trả góp: ${fmtPct(ptTG)}`,
  });
  body += drawKpiCard({
    x: PAD + (kw + gap) * 3,
    y,
    w: kw,
    h: kh,
    gradId: achieved >= items.length && items.length > 0 ? "kpiGreen" : "kpiTeal",
    label: duKien ? "NGÀNH HÀNG ĐẠT DỰ KIẾN" : "NGÀNH HÀNG ĐẠT TARGET",
    mainVal: `${achieved}/${items.length}`,
    sub1: `Chưa đạt: ${Math.max(0, items.length - achieved)} ngành`,
    sub2: `% Quy đổi: ${fmtPct(num(rev.phanTramQuyDoi) || ptQDRatio)}`,
  });

  y += kh + 16;

  // Content area: Card grid for luyke_du_kien, or crisp Table for doanhthu_thidua_luyke & realtime
  if (items.length === 0) {
    body += `
      <rect x="${PAD}" y="${y}" width="${CW}" height="96" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>
      <text x="${W / 2}" y="${y + 54}" text-anchor="middle" font-size="16" font-weight="600" fill="#64748B">Chưa có dữ liệu bảng ngành hàng thi đua cho ngày ${esc(fmtDateVN(dataset.ngay))}</text>
    `;
    y += 112;
  } else if (duKien) {
    const cols = Math.min(4, Math.max(2, Number(cd.soCotXuatAnh) || 3));
    const cardGap = 10;
    const cardW = (CW - cardGap * (cols - 1)) / cols;
    const cardH = 112;
    const rowsCount = Math.ceil(items.length / cols);

    items.forEach((it, idx) => {
      const r = Math.floor(idx / cols);
      const c = idx % cols;
      const cx = PAD + c * (cardW + cardGap);
      const cy = y + r * (cardH + cardGap);
      const st = statusColor(it.ptDuKien);
      const lines = wrapLines(it.ten, Math.floor(cardW / 9.2), 2);
      const badgeW = 72;

      body += `
        <rect x="${cx}" y="${cy}" width="${cardW}" height="${cardH}" rx="10" fill="#FFFFFF" stroke="${it.ptDuKien >= 100 ? "#86EFAC" : "#E2E8F0"}" stroke-width="1.2"/>
        <rect x="${cx + cardW - badgeW - 10}" y="${cy + 10}" width="${badgeW}" height="24" rx="12" fill="${st.bg}"/>
        <text x="${cx + cardW - badgeW / 2 - 10}" y="${cy + 26}" text-anchor="middle" font-size="12" font-weight="700" fill="${st.fg}">${esc(fmtPct(it.ptDuKien, 0))}</text>
        <text x="${cx + 12}" y="${cy + 25}" font-size="13" font-weight="700" fill="#0F172A">${esc(lines[0])}</text>
        ${lines[1] ? `<text x="${cx + 12}" y="${cy + 42}" font-size="12.5" font-weight="700" fill="#0F172A">${esc(lines[1])}</text>` : ""}
        ${drawProgressBar(cx + 12, cy + 54, cardW - 24, 9, it.ptDuKien, st.bar)}
        <text x="${cx + 12}" y="${cy + 80}" font-size="11.5" font-weight="600" fill="#475569">TH: <tspan font-weight="700" fill="#0F172A">${esc(fmtNum(it.th))}</tspan> / TG: ${esc(fmtNum(it.tg))}</text>
        <text x="${cx + 12}" y="${cy + 98}" font-size="11.5" font-weight="600" fill="#475569">HT: ${esc(fmtPct(it.pt))}  •  DK: <tspan font-weight="700" fill="${st.fg}">${esc(fmtNum(it.dkVal))}</tspan></text>
      `;
    });
    y += rowsCount * (cardH + cardGap) + 6;
  } else {
    const headerH = 42;
    const rowH = 44;
    const tableH = headerH + items.length * rowH;
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>`;
    body += `<path d="M ${PAD + 12} ${y} H ${PAD + CW - 12} Q ${PAD + CW} ${y} ${PAD + CW} ${y + 12} V ${y + headerH} H ${PAD} V ${y + 12} Q ${PAD} ${y} ${PAD + 12} ${y} Z" fill="#1E293B"/>`;

    const cols = [
      { label: "#", x: PAD + 26, anchor: "middle" },
      { label: "NGÀNH HÀNG THI ĐUA", x: PAD + 56, anchor: "start" },
      { label: "THỰC HIỆN", x: PAD + 520, anchor: "end" },
      { label: "TARGET", x: PAD + 640, anchor: "end" },
      { label: "CÒN THIẾU", x: PAD + 760, anchor: "end" },
      { label: "% HOÀN THÀNH", x: PAD + CW - 18, anchor: "end" },
    ];
    for (const col of cols) {
      body += `<text x="${col.x}" y="${y + 26}" text-anchor="${col.anchor}" font-size="12.5" font-weight="700" fill="#F8FAFC">${esc(col.label)}</text>`;
    }

    items.forEach((it, idx) => {
      const ry = y + headerH + idx * rowH;
      const bg = idx % 2 === 1 ? "#F8FAFC" : "#FFFFFF";
      const st = statusColor(it.pt);
      body += `<rect x="${PAD + 1}" y="${ry}" width="${CW - 2}" height="${rowH - 1}" fill="${bg}"/>`;
      body += `<line x1="${PAD}" y1="${ry + rowH}" x2="${PAD + CW}" y2="${ry + rowH}" stroke="#E2E8F0" stroke-width="1"/>`;
      body += `<text x="${PAD + 26}" y="${ry + 27}" text-anchor="middle" font-size="13" font-weight="700" fill="#64748B">${idx + 1}</text>`;
      body += `<text x="${PAD + 56}" y="${ry + 27}" font-size="13.5" font-weight="700" fill="#0F172A">${esc(trunc(it.ten, 38))}</text>`;
      body += `<text x="${PAD + 520}" y="${ry + 27}" text-anchor="end" font-size="13.5" font-weight="700" fill="#0F172A">${esc(fmtNum(it.th))}</text>`;
      body += `<text x="${PAD + 640}" y="${ry + 27}" text-anchor="end" font-size="13" font-weight="600" fill="#475569">${esc(fmtNum(it.tg))}</text>`;
      body += `<text x="${PAD + 760}" y="${ry + 27}" text-anchor="end" font-size="13" font-weight="600" fill="${it.conThieu > 0 ? "#B91C1C" : "#15803D"}">${it.conThieu > 0 ? esc(fmtNum(it.conThieu)) : "0"}</text>`;
      body += drawProgressBar(PAD + 790, ry + 18, 120, 9, it.pt, st.bar);
      body += `<rect x="${PAD + 924}" y="${ry + 10}" width="98" height="24" rx="12" fill="${st.bg}"/>`;
      body += `<text x="${PAD + 973}" y="${ry + 26}" text-anchor="middle" font-size="12.5" font-weight="700" fill="${st.fg}">${esc(fmtPct(it.pt))}</text>`;
    });
    y += tableH + 16;
  }

  y += 14;
  body += drawFooter(W, y, dataset.donVi);
  const totalH = y + 18;
  return svgShell(W, totalH, body, {
    fontFamily,
    accentGrad: realtime ? ["#B45309", "#1E3A8A"] : ["#0B4FA8", "#1E3A8A"],
  });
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

function getColumnRankBadge(rankNum, totalCount) {
  if (!rankNum || rankNum < 1) return null;
  if (rankNum <= 3) return { text: `TOP ${rankNum}`, isTop: true };
  if (totalCount >= 4 && rankNum > totalCount - 3) return { text: "BOTTOM", isTop: false };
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

  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  ${realtime ? "REALTIME" : "LŨY KẾ"}  •  NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: realtime
      ? `BẢNG DOANH THU NHÂN VIÊN — REALTIME (${list.length} NV)`
      : `BẢNG XẾP HẠNG NHÂN VIÊN — LŨY KẾ (${list.length} NV • ${data.soMonThang} MÔN)`,
    subtitle: data.targetMoiNV > 0.0001
      ? `Target doanh thu/NV: ${fmtNum(data.targetMoiNV, 1)} tr  •  Đánh dấu nổi bật TOP 3 dẫn đầu & BOTTOM 3 cuối bảng`
      : `Đánh dấu nổi bật TOP 3 dẫn đầu & BOTTOM 3 cuối bảng`,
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
      const isTop3 = hang <= 3;
      const fromBottom = list.length - 1 - idx;
      const isBottom3 = !isTop3 && list.length >= 4 && fromBottom < 3;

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

  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  THÁNG ${monthLabel}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `BIỂU ĐỒ & TỔNG HỢP REALTIME THÁNG ${monthLabel}`,
    subtitle: `Số ngày có dữ liệu: ${days.length}/${totalDays} ngày  •  Bình quân/ngày: ${fmtNum(tbNgay)} QĐ`,
    pillText: `THÁNG ${monthLabel}`,
  });

  let y = hdr.height + 16;
  let body = hdr.svg;

  const gap = 12;
  const kw = (CW - gap * 2) / 3;
  const kh = 98;
  body += drawKpiCard({
    x: PAD,
    y,
    w: kw,
    h: kh,
    gradId: "kpiIndigo",
    label: "DT QUY ĐỔI LŨY KẾ THÁNG",
    mainVal: fmtNum(revLK.doanhThuQuyDoi),
    sub1: `Target QĐ: ${fmtNum(tgQDThang)}`,
  });
  body += drawKpiCard({
    x: PAD + kw + gap,
    y,
    w: kw,
    h: kh,
    gradId: "kpiTeal",
    label: "BÌNH QUÂN REALTIME / NGÀY",
    mainVal: fmtNum(tbNgay),
    sub1: `Tổng ${days.length} ngày: ${fmtNum(tongRTQD)}`,
  });
  body += drawKpiCard({
    x: PAD + (kw + gap) * 2,
    y,
    w: kw,
    h: kh,
    gradId: ptDKThang >= 100 ? "kpiGreen" : "kpiAmber",
    label: "DỰ BÁO CUỐI THÁNG (RT)",
    mainVal: fmtNum(duBaoThang),
    sub1: tgQDThang > 0 ? `Dự kiến đạt: ${fmtPct(ptDKThang)}` : `Theo tốc độ ${days.length} ngày`,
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
  return svgShell(W, y + 18, body, { fontFamily });
}

// --- 7: BIỂU ĐỒ SỨC KHỎE ĐỘI NGŨ ---

function renderTeamHealthReport(dataset, fontFamily) {
  const W = 1080;
  const PAD = 20;
  const CW = W - PAD * 2;
  const ds = computeEmployeeHealth(dataset.duLieu, dataset.caiDat);
  const khoe = ds.filter((x) => x.muc === "KHỎE").length;
  const tb = ds.filter((x) => x.muc === "TRUNG BÌNH").length;
  const yeu = ds.filter((x) => x.muc === "YẾU").length;
  const avgScore = ds.length ? ds.reduce((s, x) => s + x.diem, 0) / ds.length : 0;
  const top5Weak = [...ds].reverse().slice(0, 5);
  const targetMoiNV = ds[0]?.targetDT || 0;
  const targetNote = targetMoiNV > 0.0001 ? `  •  Target DT/NV: ${fmtNum(targetMoiNV, 1)} tr` : "";

  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `BÁO CÁO BIỂU ĐỒ SỨC KHỎE ĐỘI NGŨ (${ds.length} NV)`,
    subtitle: `Khỏe mạnh: ${khoe} NV  •  Trung bình: ${tb} NV  •  Yếu / Cần kèm cặp: ${yeu} NV${targetNote}`,
    pillText: `ĐIỂM TB ${fmtPct(avgScore)}`,
    pillColor: avgScore >= 70 ? "#4ADE80" : avgScore >= 45 ? "#FACC15" : "#FCA5A5",
  });

  let y = hdr.height + 16;
  let body = hdr.svg;

  const gap = 12;
  const kw = (CW - gap * 3) / 4;
  const kh = 96;
  body += drawKpiCard({ x: PAD, y, w: kw, h: kh, gradId: "kpiGreen", label: "KHỎE MẠNH", mainVal: `${khoe} NV`, sub1: "Điểm >= 70%" });
  body += drawKpiCard({ x: PAD + kw + gap, y, w: kw, h: kh, gradId: "kpiAmber", label: "TRUNG BÌNH", mainVal: `${tb} NV`, sub1: "Mức 45% – 69%" });
  body += drawKpiCard({ x: PAD + (kw + gap) * 2, y, w: kw, h: kh, gradId: "kpiRed", label: "YẾU / CẦN KÈM CẶP", mainVal: `${yeu} NV`, sub1: "Điểm < 45%" });
  body += drawKpiCard({ x: PAD + (kw + gap) * 3, y, w: kw, h: kh, gradId: "kpiIndigo", label: "ĐIỂM TB ĐỘI NGŨ", mainVal: fmtPct(avgScore), sub1: `Tổng ${ds.length} nhân viên` });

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
    ds.forEach((nv, idx) => {
      const ry = y + 48 + idx * barRowH;
      const st = healthColor(nv.diem);
      const isTop3 = idx < 3;
      const fromBottom = ds.length - 1 - idx;
      const isBottom3 = !isTop3 && ds.length >= 4 && fromBottom < 3;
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
  return svgShell(W, y + 18, body, { fontFamily, accentGrad: ["#1E3A8A", "#4C1D95"] });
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
 * Dựng trực tiếp ảnh JPEG sắc nét từ dữ liệu Supabase bằng Resvg + Sharp ngay trên VPS.
 */
export async function renderReportJpeg(rawType, dataset, { scale = 1.25, quality = 86 } = {}) {
  const built = renderReportSvg(rawType, dataset);
  if (!built?.svg) return null;

  const { files, family } = resolveFontConfig();
  const resvg = new Resvg(built.svg, {
    fitTo: { mode: "zoom", value: scale },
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
