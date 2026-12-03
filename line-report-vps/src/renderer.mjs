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

  const maNVs = new Set([
    ...dsQuanLy.map((item) => str(item.maNV).trim()).filter(Boolean),
    ...luyKe.map((item) => str(item.maNV).trim()).filter(Boolean),
    ...realtime.map((item) => str(item.maNV).trim()).filter(Boolean),
    ...maNVTuThiDua,
    ...Object.keys(sucKhoeBoSung).map((k) => k.trim()).filter(Boolean),
  ]);

  const tongDT = luyKe.reduce((sum, item) => sum + Math.max(0, num(item.doanhThuQD)), 0);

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
        const rec = { ten, kRaw, kLoc, thucHien, target: targetNV, phanTram: pt };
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
        }
      }

      mon.sort((a, b) => b.phanTram - a.phanTram);
      const cacTyLe = mon.map((m) => m.phanTram);
      const soMonDat = cacTyLe.filter((v) => v >= 100).length;
      const tbThiDua = cacTyLe.length
        ? cacTyLe.reduce((a, b) => a + Math.min(100, Math.max(0, b)), 0) / cacTyLe.length
        : 0;
      const dt = num(sk.doanhThuQDSucKhoe) || num(nv.doanhThuQD);
      const tiTrong = num(sk.phanTramQuyDoi) || (tongDT > 0 ? (Math.max(0, dt) / tongDT) * 100 : 0);
      const revSTLK = obj(duLieu?.doanhThu);
      const scaleTargetLK = phanTramTarget(caiDat, false) / 100;
      const targetSieuThiLK = (num(revSTLK.targetQuyDoi) || num(revSTLK.targetThuc)) * scaleTargetLK;
      const tongNVQuanLy = Math.max(allMa.length, arr(caiDat?.danhSachNhanVien).length);
      const targetMoiNV = tongNVQuanLy > 0 && targetSieuThiLK > 0 ? targetSieuThiLK / tongNVQuanLy : 0;
      const ptTarget = targetMoiNV > 0
        ? (dt / targetMoiNV) * 100
        : (num(sk.phanTramTarget) || num(nv.phanTramHT));
      const diemDoanhThu = Math.min(100, Math.max(0, ptTarget || tiTrong * 4));
      const diem = cacTyLe.length ? 0.65 * tbThiDua + 0.35 * diemDoanhThu : diemDoanhThu;
      const muc = diem >= 70 ? "KHỎE" : diem >= 45 ? "TRUNG BÌNH" : "YẾU";

      return {
        maNV,
        hoTen: str(nv.hoTen).trim() || str(nvQL.hoTen).trim() || `NV ${maNV}`,
        diem,
        muc,
        soMonDat,
        tongMon: mon.length,
        dt,
        dtThuc: num(nv.doanhThuThuc),
        soLuong: num(nv.soLuong),
        gioCong: num(nv.gioCong),
        gioCongHoTro: num(nv.gioCongHoTro),
        targetDT: targetMoiNV,
        ptTarget,
        tiTrong,
        ptTraGop: num(sk.phanTramTraCham) || num(nv.phanTramTraGop),
        ptBanKem: num(sk.phanTramBanKem),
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

function svgShell(width, height, body, { fontFamily, accentGrad = ["#0B4FA8", "#1E3A8A"] } = {}) {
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
  <rect width="${width}" height="${height}" fill="#F1F5F9"/>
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

// --- 4, 5: XẾP HẠNG NHÂN VIÊN (LŨY KẾ / REALTIME) ---

function renderEmployeeRankingReport(dataset, { realtime = false }, fontFamily) {
  const W = 1080;
  const PAD = 20;
  const CW = W - PAD * 2;
  const dl = dataset.duLieu;
  const list = arr(realtime ? dl.doanhThuNhanVienRealtime : dl.doanhThuNhanVien)
    .map((nv) => ({
      maNV: str(nv.maNV).trim(),
      hoTen: str(nv.hoTen).trim() || `NV ${str(nv.maNV)}`,
      dtThuc: num(nv.doanhThuThuc),
      dtQD: num(nv.doanhThuQD),
      soLuong: num(nv.soLuong),
      ptHT: num(nv.phanTramHT),
      target: num(nv.target),
      gioCong: num(nv.gioCong),
      gioCongHT: num(nv.gioCongHoTro),
      dtVay: num(nv.dtQDKhoanVay),
      ptTraGop: num(nv.phanTramTraGop),
    }))
    .sort((a, b) => b.dtQD - a.dtQD);

  const tongDTQD = list.reduce((s, x) => s + x.dtQD, 0);
  const tongDTThuc = list.reduce((s, x) => s + x.dtThuc, 0);
  const tongSL = list.reduce((s, x) => s + x.soLuong, 0);
  const tongGio = list.reduce((s, x) => s + x.gioCong, 0);
  const tongVay = list.reduce((s, x) => s + x.dtVay, 0);
  const maxDT = Math.max(1, ...list.map((x) => x.dtQD));

  const revST = obj(realtime ? dl.doanhThuRealtime : dl.doanhThu);
  const ptDieuChinhST = phanTramTarget(dataset.caiDat, realtime);
  const targetSieuThi = (num(revST.targetQuyDoi) || num(revST.targetThuc)) * (ptDieuChinhST / 100);
  const tongNV = Math.max(list.length, arr(dataset.caiDat?.danhSachNhanVien).length);
  const targetMoiNV = tongNV > 0 && targetSieuThi > 0 ? targetSieuThi / tongNV : 0;
  const targetSub = targetMoiNV > 0
    ? `Target DT/NV: ${fmtNum(targetMoiNV, 1)} tr (ST ${fmtNum(targetSieuThi)} ÷ ${tongNV} NV${Math.abs(ptDieuChinhST - 100) >= 0.5 ? ` • ${Math.round(ptDieuChinhST)}%` : ""})  •  `
    : "";

  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: realtime
      ? `BẢNG DOANH THU NHÂN VIÊN — REALTIME (${list.length} NV)`
      : `BẢNG XẾP HẠNG NHÂN VIÊN — LŨY KẾ (${list.length} NV)`,
    subtitle: realtime
      ? `${targetSub}Tổng DT QĐ: ${fmtNum(tongDTQD)}  •  Tổng SL: ${fmtInt(tongSL)}  •  DT Khoản vay: ${fmtNum(tongVay)}`
      : `${targetSub}Tổng DT QĐ: ${fmtNum(tongDTQD)}  •  Tổng đơn: ${fmtInt(tongSL)}  •  Tổng giờ công: ${fmtNum(tongGio, 1)}h`,
    pillText: realtime ? "NV REALTIME" : "NV LŨY KẾ",
    pillColor: realtime ? "#F59E0B" : "#FACC15",
  });

  let y = hdr.height + 16;
  let body = hdr.svg;

  if (list.length === 0) {
    body += `
      <rect x="${PAD}" y="${y}" width="${CW}" height="96" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>
      <text x="${W / 2}" y="${y + 54}" text-anchor="middle" font-size="16" font-weight="600" fill="#64748B">Chưa có dữ liệu doanh thu nhân viên cho ngày ${esc(fmtDateVN(dataset.ngay))}</text>
    `;
    y += 116;
  } else {
    const headerH = 42;
    const rowH = 48;
    const tableH = headerH + list.length * rowH;
    body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${tableH}" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>`;
    body += `<path d="M ${PAD + 12} ${y} H ${PAD + CW - 12} Q ${PAD + CW} ${y} ${PAD + CW} ${y + 12} V ${y + headerH} H ${PAD} V ${y + 12} Q ${PAD} ${y} ${PAD + 12} ${y} Z" fill="#1E293B"/>`;

    const headers = [
      { label: "HẠNG", x: PAD + 34, anchor: "middle" },
      { label: "NHÂN VIÊN", x: PAD + 76, anchor: "start" },
      { label: "DT QUY ĐỔI", x: PAD + 490, anchor: "end" },
      { label: "% HT DT", x: PAD + 595, anchor: "end" },
      { label: "TỈ TRỌNG", x: PAD + 795, anchor: "end" },
      { label: "SL ĐƠN", x: PAD + 905, anchor: "end" },
      { label: realtime ? "TRẢ GÓP" : "GIỜ CÔNG", x: PAD + CW - 16, anchor: "end" },
    ];
    for (const h of headers) {
      body += `<text x="${h.x}" y="${y + 26}" text-anchor="${h.anchor}" font-size="12" font-weight="700" fill="#F8FAFC">${esc(h.label)}</text>`;
    }

    const medalColors = [
      { bg: "#FEF08A", fg: "#854D0E" },
      { bg: "#E2E8F0", fg: "#334155" },
      { bg: "#FED7AA", fg: "#9A3412" },
    ];

    list.forEach((nv, idx) => {
      const ry = y + headerH + idx * rowH;
      const isTop3 = idx < 3;
      const fromBottom = list.length - 1 - idx;
      const isBottom3 = !isTop3 && list.length >= 4 && fromBottom < 3;
      const bg = isTop3
        ? (idx === 0 ? "#FCF9CE" : idx === 1 ? "#F1F8F6" : "#FCEFDC")
        : isBottom3
          ? (fromBottom === 2 ? "#FDF3F2" : fromBottom === 1 ? "#FAE6E7" : "#F9D3D2")
          : (idx % 2 === 1 ? "#F8FAFC" : "#FFFFFF");
      const share = tongDTQD > 0 ? (nv.dtQD / tongDTQD) * 100 : 0;
      const barPct = (nv.dtQD / maxDT) * 100;
      const rankBadge = idx < 3
        ? `<rect x="${PAD + 14}" y="${ry + 11}" width="40" height="26" rx="13" fill="${medalColors[idx].bg}"/>
           <text x="${PAD + 34}" y="${ry + 29}" text-anchor="middle" font-size="13" font-weight="700" fill="${medalColors[idx].fg}">#${idx + 1}</text>`
        : `<text x="${PAD + 34}" y="${ry + 29}" text-anchor="middle" font-size="13" font-weight="700" fill="#64748B">${idx + 1}</text>`;

      const ptHTDT = targetMoiNV > 0 ? (nv.dtQD / targetMoiNV) * 100 : null;
      const ptHTDTText = ptHTDT != null ? fmtPct(ptHTDT, 1) : "—";
      const ptHTDTColor = ptHTDT == null ? "#64748B" : ptHTDT >= 100 ? "#15803D" : ptHTDT >= 80 ? "#B45309" : "#B91C1C";
      const lastColText = realtime
        ? fmtPct(nv.ptTraGop)
        : nv.gioCong > 0
          ? `${fmtNum(nv.gioCong, 1)}h`
          : "—";

      body += `<rect x="${PAD + 1}" y="${ry}" width="${CW - 2}" height="${rowH - 1}" fill="${bg}"/>`;
      body += `<line x1="${PAD}" y1="${ry + rowH}" x2="${PAD + CW}" y2="${ry + rowH}" stroke="#E2E8F0" stroke-width="1"/>`;
      body += rankBadge;
      body += `<text x="${PAD + 76}" y="${ry + 22}" font-size="14" font-weight="700" fill="#0F172A">${esc(trunc(nv.hoTen, 30))}</text>`;
      body += `<text x="${PAD + 76}" y="${ry + 39}" font-size="11.5" font-weight="600" fill="#64748B">MSNV: ${esc(nv.maNV || "—")}</text>`;
      if (isTop3 || isBottom3) {
        const boxFill = isTop3 ? "#DCFCE7" : "#FEE2E2";
        const boxStroke = isTop3 ? "#16A34A" : "#DC2626";
        const boxFg = isTop3 ? "#15803D" : "#B91C1C";
        const tag = isTop3 ? "TOP" : "BOTTOM";
        body += `<rect x="${PAD + 394}" y="${ry + 5}" width="102" height="38" rx="7" fill="${boxFill}" stroke="${boxStroke}" stroke-width="1.3"/>`;
        body += `<text x="${PAD + 445}" y="${ry + 18}" text-anchor="middle" font-size="9.5" font-weight="800" fill="${boxFg}">${tag}</text>`;
        body += `<text x="${PAD + 445}" y="${ry + 36}" text-anchor="middle" font-size="13" font-weight="800" fill="${boxFg}">${esc(fmtNum(nv.dtQD))}</text>`;
        body += `<rect x="${PAD + 506}" y="${ry + 5}" width="92" height="38" rx="7" fill="${boxFill}" stroke="${boxStroke}" stroke-width="1.3"/>`;
        body += `<text x="${PAD + 552}" y="${ry + 18}" text-anchor="middle" font-size="9.5" font-weight="800" fill="${boxFg}">${tag}</text>`;
        body += `<text x="${PAD + 552}" y="${ry + 36}" text-anchor="middle" font-size="12.5" font-weight="800" fill="${boxFg}">${esc(ptHTDTText)}</text>`;
      } else {
        body += `<text x="${PAD + 490}" y="${ry + 29}" text-anchor="end" font-size="14.5" font-weight="700" fill="#1D4ED8">${esc(fmtNum(nv.dtQD))}</text>`;
        body += `<text x="${PAD + 595}" y="${ry + 29}" text-anchor="end" font-size="13.5" font-weight="700" fill="${ptHTDTColor}">${esc(ptHTDTText)}</text>`;
      }
      body += drawProgressBar(PAD + 615, ry + 19, 108, 9, barPct, idx < 3 ? "#2563EB" : "#60A5FA");
      body += `<text x="${PAD + 795}" y="${ry + 29}" text-anchor="end" font-size="12.5" font-weight="700" fill="#334155">${esc(fmtPct(share))}</text>`;
      body += `<text x="${PAD + 905}" y="${ry + 29}" text-anchor="end" font-size="13.5" font-weight="700" fill="#0F172A">${esc(fmtInt(nv.soLuong))}</text>`;
      body += `<text x="${PAD + CW - 16}" y="${ry + 29}" text-anchor="end" font-size="13" font-weight="700" fill="#334155">${esc(lastColText)}</text>`;
    });
    y += tableH + 16;
  }

  y += 14;
  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 18, body, {
    fontFamily,
    accentGrad: realtime ? ["#C2410C", "#1E3A8A"] : ["#0F766E", "#1E3A8A"],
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

  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `BÁO CÁO BIỂU ĐỒ SỨC KHỎE ĐỘI NGŨ (${ds.length} NV)`,
    subtitle: `Khỏe mạnh: ${khoe} NV  •  Trung bình: ${tb} NV  •  Yếu / Cần kèm cặp: ${yeu} NV`,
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
  body += `<text x="${PAD + 16}" y="${y + 28}" font-size="14.5" font-weight="700" fill="#0F172A">BIỂU ĐỒ SỨC KHỎE TOÀN ĐỘI NGŨ (XẾP HẠNG CAO → THẤP)</text>`;

  if (ds.length === 0) {
    body += `<text x="${W / 2}" y="${y + 72}" text-anchor="middle" font-size="14" font-weight="600" fill="#64748B">Chưa có dữ liệu nhân viên.</text>`;
  } else {
    ds.forEach((nv, idx) => {
      const ry = y + 48 + idx * barRowH;
      const st = healthColor(nv.diem);
      if (idx % 2 === 1) {
        body += `<rect x="${PAD + 2}" y="${ry - 4}" width="${CW - 4}" height="${barRowH}" fill="#F8FAFC"/>`;
      }
      body += `<text x="${PAD + 22}" y="${ry + 20}" font-size="12.5" font-weight="700" fill="#64748B">${idx + 1}.</text>`;
      body += `<text x="${PAD + 50}" y="${ry + 20}" font-size="13.5" font-weight="700" fill="#0F172A">${esc(trunc(nv.hoTen, 24))}</text>`;
      body += `<text x="${PAD + 280}" y="${ry + 20}" font-size="11.5" font-weight="600" fill="#64748B">${esc(nv.maNV)}</text>`;
      body += drawProgressBar(PAD + 365, ry + 10, 355, 13, nv.diem, st.bar);
      body += `<text x="${PAD + 736}" y="${ry + 21}" font-size="13" font-weight="700" fill="${st.fg}">${esc(fmtPct(nv.diem))}</text>`;
      body += `<text x="${PAD + 830}" y="${ry + 21}" font-size="12" font-weight="600" fill="#475569">DT: ${esc(fmtNum(nv.dt))}</text>`;
      body += `<text x="${PAD + CW - 18}" y="${ry + 21}" text-anchor="end" font-size="12" font-weight="600" fill="#475569">${nv.soMonDat}/${nv.tongMon} môn</text>`;
    });
  }
  y += chartH + 24;
  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 18, body, { fontFamily, accentGrad: ["#1E3A8A", "#4C1D95"] });
}

// --- 8: HỒ SƠ SỨC KHỎE 1 NHÂN VIÊN (`sk_<maNV>`) ---

function renderSingleEmployeeHealth(dataset, maNVTarget, fontFamily) {
  const W = 960;
  const PAD = 20;
  const CW = W - PAD * 2;
  const ds = computeEmployeeHealth(dataset.duLieu, dataset.caiDat);
  const needle = String(maNVTarget || "").trim().toLowerCase();
  const idx = ds.findIndex((x) => x.maNV.toLowerCase() === needle || x.maNV.toLowerCase().endsWith(needle));
  const nv = idx >= 0 ? ds[idx] : null;
  if (!nv) return null;

  const st = healthColor(nv.diem);
  const hdr = drawHeader({
    width: W,
    kicker: `${dataset.donVi}  •  NGÀY ${fmtDateVN(dataset.ngay)}${dataset.capNhatLuc ? `  •  Cập nhật: ${dataset.capNhatLuc}` : ""}`,
    title: `SỨC KHỎE NHÂN VIÊN: ${nv.hoTen.toUpperCase()}`,
    subtitle: `MSNV: ${nv.maNV}  •  Xếp hạng #${idx + 1}/${ds.length}  •  Điểm sức khỏe: ${fmtPct(nv.diem)}`,
    pillText: `${st.label} (${fmtPct(nv.diem, 0)})`,
    pillColor: st.bg,
    pillTextColor: st.fg,
  });

  let y = hdr.height + 16;
  let body = hdr.svg;
  const gap = 12;
  const kw = (CW - gap * 3) / 4;
  const kh = 96;

  body += drawKpiCard({ x: PAD, y, w: kw, h: kh, gradId: "kpiBlue", label: "DOANH THU QUY ĐỔI", mainVal: fmtNum(nv.dt), sub1: nv.dtThuc > 0 ? `DT Thực: ${fmtNum(nv.dtThuc)}` : `Xếp hạng #${idx + 1}/${ds.length} đội ngũ` });
  body += drawKpiCard({ x: PAD + kw + gap, y, w: kw, h: kh, gradId: "kpiIndigo", label: "% HT TARGET DT", mainVal: nv.ptTarget > 0 ? fmtPct(nv.ptTarget) : fmtPct(nv.tiTrong), sub1: nv.targetDT > 0 ? `Target DT: ${fmtNum(nv.targetDT, 1)} tr • Tỉ trọng ${fmtPct(nv.tiTrong)}` : `Tỉ trọng ST: ${fmtPct(nv.tiTrong)}` });
  body += drawKpiCard({ x: PAD + (kw + gap) * 2, y, w: kw, h: kh, gradId: nv.soMonDat >= nv.tongMon && nv.tongMon > 0 ? "kpiGreen" : "kpiAmber", label: "MÔN THI ĐUA ĐẠT", mainVal: `${nv.soMonDat}/${nv.tongMon}`, sub1: `Số đơn: ${fmtInt(nv.soLuong)}` });
  body += drawKpiCard({ x: PAD + (kw + gap) * 3, y, w: kw, h: kh, gradId: "kpiTeal", label: "GIỜ CÔNG / TRẢ GÓP", mainVal: nv.gioCong > 0 ? `${fmtNum(nv.gioCong, 1)}h` : fmtPct(nv.ptTraGop), sub1: `Trả góp: ${fmtPct(nv.ptTraGop)}` });

  y += kh + 16;

  const mons = nv.mon;
  const headerH = 40;
  const rowH = 40;
  const th = headerH + Math.max(1, mons.length) * rowH;
  body += `<rect x="${PAD}" y="${y}" width="${CW}" height="${th}" rx="12" fill="#FFFFFF" stroke="#CBD5E1"/>`;
  body += `<path d="M ${PAD + 12} ${y} H ${PAD + CW - 12} Q ${PAD + CW} ${y} ${PAD + CW} ${y + 12} V ${y + headerH} H ${PAD} V ${y + 12} Q ${PAD} ${y} ${PAD + 12} ${y} Z" fill="#1E293B"/>`;
  body += `<text x="${PAD + 20}" y="${y + 25}" font-size="12" font-weight="700" fill="#F8FAFC">CHƯƠNG TRÌNH THI ĐUA CÁ NHÂN</text>`;
  body += `<text x="${PAD + 540}" y="${y + 25}" text-anchor="end" font-size="12" font-weight="700" fill="#F8FAFC">THỰC HIỆN / TARGET</text>`;
  body += `<text x="${PAD + CW - 20}" y="${y + 25}" text-anchor="end" font-size="12" font-weight="700" fill="#F8FAFC">% HOÀN THÀNH</text>`;

  if (mons.length === 0) {
    body += `<text x="${W / 2}" y="${y + headerH + 26}" text-anchor="middle" font-size="13.5" font-weight="600" fill="#64748B">Chưa có dữ liệu môn thi đua cá nhân.</text>`;
  } else {
    mons.forEach((m, i) => {
      const ry = y + headerH + i * rowH;
      const ms = statusColor(m.phanTram);
      body += `<rect x="${PAD + 1}" y="${ry}" width="${CW - 2}" height="${rowH - 1}" fill="${i % 2 === 1 ? "#F8FAFC" : "#FFFFFF"}"/>`;
      body += `<line x1="${PAD}" y1="${ry + rowH}" x2="${PAD + CW}" y2="${ry + rowH}" stroke="#E2E8F0"/>`;
      body += `<text x="${PAD + 20}" y="${ry + 25}" font-size="13" font-weight="700" fill="#0F172A">${i + 1}. ${esc(trunc(m.ten, 38))}</text>`;
      body += `<text x="${PAD + 540}" y="${ry + 25}" text-anchor="end" font-size="13" font-weight="600" fill="#334155">${m.target > 0 ? `${esc(fmtNum(m.thucHien))} / ${esc(fmtNum(m.target))}` : "—"}</text>`;
      body += drawProgressBar(PAD + 570, ry + 15, 220, 10, m.phanTram, ms.bar);
      body += `<rect x="${PAD + 806}" y="${ry + 8}" width="96" height="24" rx="12" fill="${ms.bg}"/>`;
      body += `<text x="${PAD + 854}" y="${ry + 24}" text-anchor="middle" font-size="12" font-weight="700" fill="${ms.fg}">${esc(fmtPct(m.phanTram))}</text>`;
    });
  }

  y += th + 24;
  body += drawFooter(W, y, dataset.donVi);
  return svgShell(W, y + 18, body, { fontFamily, accentGrad: ["#0F766E", "#1E40AF"] });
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
