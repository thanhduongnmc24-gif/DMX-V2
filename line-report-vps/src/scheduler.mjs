import { createHash } from "node:crypto";
import * as vpsApi from "./api.mjs";
const {
  isVpsR2UploadConfigured,
  vpsSyncCheerCache,
  uploadRenderedImageToR2,
  vpsBindGroup,
  vpsCheckScheduleActive,
  vpsCheckSentImage,
  vpsFetchSchedulesAndReminders,
  vpsFetchSyncCandidates,
  vpsLoadStoreDataset,
  vpsMarkScheduleSent,
  vpsMarkSentImage,
} = vpsApi;
import { createLineClient } from "./client.mjs";
let cachedGeminiScannerMod = undefined;
async function loadGeminiScannerMod() {
  if (cachedGeminiScannerMod !== undefined) return cachedGeminiScannerMod;
  try {
    cachedGeminiScannerMod = await import("./gemini-scanner.mjs");
  } catch {
    cachedGeminiScannerMod = null;
  }
  return cachedGeminiScannerMod;
}

let cachedAiReportsMod = undefined;
async function loadAiReportsMod() {
  if (cachedAiReportsMod !== undefined) return cachedAiReportsMod;
  try {
    cachedAiReportsMod = await import("./ai-reports.mjs");
  } catch {
    cachedAiReportsMod = null;
  }
  return cachedAiReportsMod;
}
import {
  buildMentionPayload,
  extractIncomingMentions,
  formatPendingSummaryDM,
  formatUnrepliedPrivateReport,
  markMentionRepliesFromReactions,
} from "./mentions.mjs";
import * as rendererMod from "./renderer.mjs";
const {
  CORE_REPORT_TYPES,
  listEmployeeHealthTypes,
  mergeMonthDataset,
  normalizeReportType,
  renderReportJpeg,
} = rendererMod;
const renderMultiReportJpegs = rendererMod.renderMultiReportJpegs || (async () => []);
import {
  appendPersonalRankCheerToStoreReport,
  buildGroupPrivateSentTeaser,
  buildStoreShiftOpeningFortune,
  detectAnonymousGroupBuzz,
  evaluateEmployeeStoreRank,
  extractGeminiKeysFromStores,
  filterMatchedStoresByArg,
  formatAmbiguousEmployeeMessage,
  formatForbiddenOtherEmployeeMessage,
  formatGroupMemberIdsDM,
  formatInvalidCommandMessage,
  formatMultiStorePersonalRevenueText,
  formatMyIdText,
  formatNoPermissionMessage,
  formatPersonalHealthCaptionText,
  formatPersonalRevenueText,
  formatStaffHelpText,
  formatUnlinkedEmployeeMessage,
  generateFunGroupReply,
  generateStaffRankCheerMessage,
  parseFunGroupCommand,
  prewarmStoreStaffCheers,
  resolveColleagueDisplayName,
  getAllowedStaffCommands,
  getUnionAllowedStaffCommands,
  isArgForbiddenForEmployee,
  matchEmployeeAcrossStores,
  matchEmployeeForSender,
  parseStaffCommand,
} from "./staff-commands.mjs";
import {
  getBinderForGroup,
  loadBotState,
  saveBotState,
  setBinderForGroup,
} from "./state-store.mjs";

const CUSTOM_TEXT_PREFIX = "dmx_text_v1:";
const TONG_QUAN_DAU_CA_TOKEN = "__TONG_QUAN_DAU_CA__";
const ALLOWED_IMAGE_HOST_SUFFIXES = [
  ".workers.dev",
  ".googleusercontent.com",
  "drive.google.com",
  "i.ibb.co",
];

const DAEMON_MODE = process.argv.includes("--daemon") || process.env.DMX_DAEMON === "1";
const MAX_TICKS = Math.max(0, Number(process.env.DMX_MAX_TICKS || 0) || 0);
const MIN_POLL_MS = MAX_TICKS > 0 ? 10 : 5_000;
const POLL_INTERVAL_MS = Math.max(MIN_POLL_MS, Number(process.env.DMX_POLL_INTERVAL_MS || 10_000) || 10_000);
const CHAT_REFRESH_MS = Math.max(30_000, Number(process.env.DMX_CHAT_REFRESH_MS || 60_000) || 60_000);
const R2_RETRY_BACKOFF_STEPS_MS = [5 * 60_000, 15 * 60_000, 30 * 60_000, 60 * 60_000];
const R2_MAX_RETRY_BACKOFF_MS = 60 * 60_000;
function getR2RetryDelayMs(failCount) {
  const idx = Math.max(0, Math.min(R2_RETRY_BACKOFF_STEPS_MS.length - 1, Number(failCount || 1) - 1));
  return R2_RETRY_BACKOFF_STEPS_MS[idx] || R2_MAX_RETRY_BACKOFF_MS;
}
const MEMBER_CACHE_TTL_MS = 5 * 60_000;
const CONTACT_CACHE_TTL_MS = 30 * 60_000;

function isAllowedImageUrl(rawUrl) {
  try {
    const parsed = new URL(String(rawUrl || ""));
    if (parsed.protocol !== "https:") return false;
    const host = parsed.hostname.toLowerCase();
    return ALLOWED_IMAGE_HOST_SUFFIXES.some((suffix) =>
      suffix.startsWith(".") ? host.endsWith(suffix) : host === suffix
    );
  } catch {
    return false;
  }
}

function isVpsLineGroupId(groupId) {
  // Bot VPS (@evex-dev/linejs) dùng chat MID bắt đầu bằng chữ thường `c...`,
  // bỏ qua mọi nhóm Bot OA (`C...` / `R...`) chỉ dùng trả lời lệnh.
  return /^c[0-9a-z_-]{3,64}$/.test(String(groupId || "").trim());
}

function reportType(value) {
  return String(value || "").split("~", 1)[0];
}

function customTextContent(value) {
  const raw = String(value || "");
  if (!raw.startsWith(CUSTOM_TEXT_PREFIX)) return null;
  return raw.slice(CUSTOM_TEXT_PREFIX.length);
}

function dinhDangSoGonVN(value, toiDa = 2) {
  return new Intl.NumberFormat("vi-VN", {
    minimumFractionDigits: 0,
    maximumFractionDigits: toiDa,
  }).format(so(value));
}

function dinhDangPhanTramGiongApp(value) {
  const n = so(value);
  const abs = Math.abs(n);
  const rounded = Math.round(n * 10) / 10;
  if (Math.abs(rounded - Math.round(rounded)) < 0.05) {
    return `${Math.round(rounded)}%`;
  }
  return `${abs < 0.001 ? 0 : Number(rounded.toFixed(1))}%`;
}

function buildTongQuanDauCaText(dataset) {
  const dl = dataset?.duLieu && typeof dataset.duLieu === "object" ? dataset.duLieu : {};
  const cd = dataset?.caiDat && typeof dataset.caiDat === "object" ? dataset.caiDat : {};
  const rev = dl.doanhThu && typeof dl.doanhThu === "object" ? dl.doanhThu : {};
  const ngayStr = hienThiNgay(dataset?.ngay || layGioVietNam().ngay);

  const scaleRaw = so(cd.phanTramTargetLuyKe) || 100;
  const scaleTarget = Math.min(200, Math.max(50, scaleRaw)) / 100;
  const dtQD = so(rev.doanhThuQuyDoi);
  const tgQD = so(rev.targetQuyDoi) * scaleTarget;
  const dkQD = so(rev.duKienQuyDoi) || so(rev.duKienThuc);
  const ptDK = tgQD > 0 ? (dkQD / tgQD) * 100 : so(rev.phanTramDuKienQuyDoi || rev.phanTramHoanThanhDuKien);
  const traGop = so(rev.phanTramTraGop);
  const khachHang = so(rev.luotKhach);
  const tongBill = so(rev.soBill);

  const rawThiDua = Array.isArray(dl.danhSachThiDua) ? dl.danhSachThiDua : [];
  const rawTheoDoi = Array.isArray(cd.monThiDuaTheoDoiLuyKe) ? cd.monThiDuaTheoDoiLuyKe : [];
  const normK = (s) => String(s || "").trim().toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9]/g, "");
  let nganhLuyKe = rawThiDua.map((item) => {
    const ten = String(item?.tenNganhHang || item?.tenNganhHangGoc || "").trim();
    const goc = String(item?.tenNganhHangGoc || ten).trim();
    const thucHien = so(item?.thucHien);
    const target = so(item?.target) * scaleTarget;
    const pt = target > 0 ? (thucHien / target) * 100 : so(item?.phanTramHoanThanh);
    return { ten, goc, thucHien, target, pt };
  }).filter((x) => x.ten && x.target > 0);

  if (rawTheoDoi.length > 0) {
    if (rawTheoDoi.includes("__khong_chon__")) {
      nganhLuyKe = [];
    } else {
      const tapChon = new Set(rawTheoDoi.map(normK).filter(Boolean));
      if (tapChon.size > 0) {
        nganhLuyKe = nganhLuyKe.filter((x) => tapChon.has(normK(x.goc)) || tapChon.has(normK(x.ten)));
      }
    }
  }

  const nhomTot = [...nganhLuyKe].filter((x) => x.thucHien > 0).sort((a, b) => b.pt - a.pt).slice(0, 5);
  const nhomKem = [...nganhLuyKe].filter((x) => x.pt < 100).sort((a, b) => a.pt - b.pt).slice(0, 5);

  const dongNhomTot = nhomTot.length
    ? nhomTot.map((x, idx) => `${idx + 1}. ${x.ten}: ${dinhDangSoGonVN(x.thucHien)}/${dinhDangSoGonVN(x.target)} (${dinhDangPhanTramGiongApp(x.pt)})`)
    : ["• Chưa có nhóm hàng có số bán và target"];
  const dongNhomKem = nhomKem.length
    ? nhomKem.map((x, idx) => `${idx + 1}. ${x.ten}: ${dinhDangSoGonVN(x.thucHien)}/${dinhDangSoGonVN(x.target)} (${dinhDangPhanTramGiongApp(x.pt)})`)
    : [nganhLuyKe.length ? "• Tất cả nhóm có target đều đã đạt" : "• Chưa có target lũy kế"];

  // Tổng hợp Top 5 nhân viên lũy kế theo DT QĐ
  const dsQuanLy = Array.isArray(cd.danhSachNhanVien) ? cd.danhSachNhanVien : [];
  const rawDTNV = Array.isArray(dl.doanhThuNhanVien) ? dl.doanhThuNhanVien : [];
  const skNV = dl.sucKhoeBoSungNhanVien && typeof dl.sucKhoeBoSungNhanVien === "object" ? dl.sucKhoeBoSungNhanVien : {};
  const dtByMa = new Map();
  for (const r of rawDTNV) {
    const ma = String(r?.maNV || "").trim().toUpperCase();
    if (!ma) continue;
    const rec = {
      maNV: String(r?.maNV || "").trim(),
      hoTen: String(r?.hoTen || "").trim(),
      dtQD: so(r?.doanhThuQD),
      soLuong: so(r?.soLuong),
    };
    const prev = dtByMa.get(ma);
    if (!prev || Math.abs(rec.dtQD) >= Math.abs(prev.dtQD)) dtByMa.set(ma, rec);
  }
  const nvList = [];
  const seenNV = new Set();
  const nguonNV = dsQuanLy.length > 0 ? dsQuanLy : Array.from(dtByMa.values());
  for (const nv of nguonNV) {
    const ma = String(nv?.maNV || "").trim().toUpperCase();
    if (!ma || seenNV.has(ma)) continue;
    seenNV.add(ma);
    const dtRec = dtByMa.get(ma);
    const sk = skNV[nv?.maNV] || skNV[ma] || {};
    const dt = dtRec && Math.abs(dtRec.dtQD) > 0.0001 ? dtRec.dtQD : so(sk.doanhThuQDSucKhoe);
    const sl = dtRec && Math.abs(dtRec.soLuong) > 0.0001 ? dtRec.soLuong : so(sk.soLuotBillBanHang);
    const hoTen = String(nv?.hoTen || dtRec?.hoTen || `NV ${ma}`).trim();
    nvList.push({ hoTen, dt, sl });
  }
  nvList.sort((a, b) => (Math.abs(b.dt - a.dt) > 0.001 ? b.dt - a.dt : a.hoTen.localeCompare(b.hoTen, "vi")));
  const huyHieu = ["🥇 TOP 1", "🥈 TOP 2", "🥉 TOP 3", "🏅 TOP 4", "🏅 TOP 5"];
  const dongTopNV = nvList.length
    ? nvList.slice(0, 5).map((nv, idx) => `${huyHieu[idx]}: ${nv.hoTen} – ${dinhDangSoGonVN(nv.dt)} QĐ · ${dinhDangSoGonVN(nv.sl)} SL`)
    : ["• Chưa có dữ liệu"];

  return [
    `📊 BÁO CÁO KINH DOANH NGÀY ${ngayStr}`,
    "━━━━━━━━━━━━━━━━━━",
    "1. 💰 TÌNH HÌNH DOANH THU",
    "",
    "🔹LŨY KẾ",
    `• DT quy đổi: ${dinhDangSoGonVN(dtQD)} / Target: ${dinhDangSoGonVN(tgQD)}`,
    `• Dự kiến cuối tháng: ${dinhDangSoGonVN(dkQD)} (${dinhDangPhanTramGiongApp(ptDK)} Target)`,
    "",
    "📌 Chỉ số chung:",
    `• Trả góp: ${dinhDangPhanTramGiongApp(traGop)}`,
    `• Khách hàng: ${dinhDangSoGonVN(khachHang)}`,
    `• Tổng Bill: ${dinhDangSoGonVN(tongBill)}`,
    "━━━━━━━━━━━━━━━━━━",
    "2. 🔥 NHÓM HÀNG BÁN TỐT",
    "(Xếp hạng theo % Target)",
    "",
    "📍 LŨY KẾ:",
    "",
    ...dongNhomTot,
    "━━━━━━━━━━━━━━━━━━",
    "3. ⚠️ NHÓM HÀNG BÁN KÉM",
    "(Lũy kế dưới Target)",
    "",
    ...dongNhomKem,
    "━━━━━━━━━━━━━━━━━━",
    "4. 🏆 TOP 5 NHÂN VIÊN BÁN TỐT",
    "",
    ...dongTopNV,
    "",
    "━━━━━━━━━━━━━━━━━━",
    "🔥 MỤC TIÊU: TĂNG TỐC DOANH THU – ĐẨY MẠNH NHÓM HÀNG – HOÀN THÀNH 100% TARGET!",
  ].join("\n");
}

function bamMa(ma) {
  return createHash("sha256").update(String(ma).trim()).digest("hex");
}

function layGioVietNam() {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
    weekday: "short",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(new Date());
  const get = (type) => parts.find((p) => p.type === type)?.value || "";
  const thuMap = { Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6, Sun: 7 };
  const gio = `${get("hour")}:${get("minute")}`;
  return { thu: thuMap[get("weekday")] || 1, gio, ngay: `${get("year")}-${get("month")}-${get("day")}` };
}

function ngayVietNam(value) {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(new Date(value));
  const get = (type) => parts.find((p) => p.type === type)?.value || "";
  return `${get("year")}-${get("month")}-${get("day")}`;
}

function soPhut(gio) {
  const [h, m] = String(gio || "00:00").slice(0, 5).split(":").map(Number);
  return h * 60 + m;
}

function hienThiNgay(khoaNgay) {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(khoaNgay || ""));
  return match ? `${match[3]}/${match[2]}/${match[1]}` : String(khoaNgay || "");
}

function so(v) {
  const n = typeof v === "number" ? v : Number(v);
  return Number.isFinite(n) ? n : 0;
}

function dinhDangSo(value, toiDa = 2) {
  return new Intl.NumberFormat("vi-VN", {
    minimumFractionDigits: 0,
    maximumFractionDigits: toiDa,
  }).format(value);
}

function dinhDangPhanTram(value) {
  return `${dinhDangSo(value, 1)}%`;
}

async function stillActive(id) {
  return await vpsCheckScheduleActive(id);
}

async function mark(id) {
  await vpsMarkScheduleSent(id);
}

async function ganNhom(ma, lineGroupId, tenNhom) {
  return await vpsBindGroup({
    maHash: bamMa(ma),
    lineGroupId,
    tenNhom,
  });
}

function locLichDenHan(allSchedules) {
  const { thu, gio, ngay } = layGioVietNam();
  const phutHienTai = soPhut(gio);
  return (Array.isArray(allSchedules) ? allSchedules : []).filter((item) => {
    if (!isVpsLineGroupId(item.line_group_id)) return false;
    const cacThu = Array.isArray(item.cac_thu) ? item.cac_thu.map(Number) : [];
    if (cacThu.length > 0 && !cacThu.includes(thu)) return false;
    if (soPhut(item.gio) > phutHienTai) return false;
    return !item.lan_gui_cuoi || ngayVietNam(item.lan_gui_cuoi) !== ngay;
  });
}

/**
 * Chuyển danh sách cấu hình nhắc phản hồi (từ Cloudflare D1) thành Map theo groupId.
 */
function buildCauHinhNhacMap(rows) {
  const map = new Map();
  for (const r of Array.isArray(rows) ? rows : []) {
    const rawGid = String(r?.line_group_id || "").trim();
    if (!isVpsLineGroupId(rawGid)) continue;
    map.set(rawGid.toLowerCase(), {
      bat: Boolean(r.bat_nhac_phan_hoi),
      soPhutCho: Math.max(1, Math.min(1440, Number(r.so_phut_cho || 30))),
    });
  }
  return map;
}

async function kiemTraAnhMoi(lineGroupId, nguoiDungId, sieuThiId, loai, phienBanAnh) {
  const data = await vpsCheckSentImage({ lineGroupId, nguoiDungId, sieuThiId, loai });
  const ngayHienTai = layGioVietNam().ngay;
  const daGuiHomNay = Boolean(data?.ngay_gui) && ngayVietNam(data.ngay_gui) === ngayHienTai;
  return !(daGuiHomNay && data?.phien_ban_anh === phienBanAnh);
}

async function danhDauAnhDaGui(lineGroupId, nguoiDungId, sieuThiId, loai, phienBanAnh) {
  await vpsMarkSentImage({ lineGroupId, nguoiDungId, sieuThiId, loai, phienBanAnh });
}

async function loadStoreDataset(userId, sieuThiId) {
  const { store: storeRow, days: dayRows, monthlyStaffDTQD } = await vpsLoadStoreDataset(userId, sieuThiId);
  const todayVN = layGioVietNam().ngay;
  const dataset = mergeMonthDataset(dayRows, storeRow || {}, {
    targetMonth: todayVN.slice(0, 7),
    fallbackDate: todayVN,
  });
  dataset.storeUpdatedAt = String(storeRow?.ngay_cap_nhat || "");
  dataset.tenSieuThi = String(dataset.tenSieuThi || storeRow?.ten_sieu_thi || dataset.donVi || "").trim();
  dataset.maSieuThi = String(storeRow?.ma_sieu_thi || dataset.maSieuThi || "").trim();
  dataset.monthlyStaffDTQD = Array.isArray(monthlyStaffDTQD) ? monthlyStaffDTQD : [];
  recordDmStaffMidsForStore(`${userId}:${sieuThiId}`, dataset, lastDataVer);
  return dataset;
}

const RENDERER_VERSION = "v21";
const R2_UPLOAD_CONCURRENCY = 4;

function buildDatasetFingerprint(dataset) {
  if (!dataset || dataset.empty) return "";
  return createHash("sha256")
    .update(
      JSON.stringify({
        rv: RENDERER_VERSION,
        ngay: dataset.ngay,
        donVi: dataset.donVi || "",
        updatedAt: dataset.updatedAt,
        storeUpdatedAt: dataset.storeUpdatedAt || "",
        kieuHienThi: dataset.caiDat?.kieuHienThi ?? "bangChiTiet",
        soCotXuatAnh: dataset.caiDat?.soCotXuatAnh ?? 3,
        batNhom: dataset.caiDat?.batHienThiTheoNhomThiDua ?? true,
        nhomMon: dataset.caiDat?.nhomMonThiDua || [],
        phanNhom: dataset.caiDat?.phanNhomMonThiDua || {},
        monSao: dataset.caiDat?.monThiDuaDanhDauSao || [],
        kieuSapXep: dataset.caiDat?.kieuSapXepThiDua ?? 0,
        giaoDien: dataset.caiDat?.giaoDienHienThi || "sang",
        locCumTu: dataset.caiDat?.danhSachCumTuLocBo || [],
        theoDoiLK: dataset.caiDat?.monThiDuaTheoDoiLuyKe || [],
        theoDoiRT: dataset.caiDat?.monThiDuaTheoDoiRealtime || [],
        ptTargetLK: dataset.caiDat?.phanTramTargetLuyKe || 100,
        ptTargetRT: dataset.caiDat?.phanTramTargetRealtime || 100,
        daysCount: dataset.monthDays?.length || 0,
        lk: dataset.duLieu?.doanhThu?.doanhThuQuyDoi || 0,
        lkTarget: dataset.duLieu?.doanhThu?.targetQuyDoi || 0,
        rt: dataset.duLieu?.doanhThuRealtime?.doanhThuQuyDoi || 0,
        rtTarget: dataset.duLieu?.doanhThuRealtime?.targetQuyDoi || 0,
        tdLK: Array.isArray(dataset.duLieu?.danhSachThiDua) ? dataset.duLieu.danhSachThiDua.length : 0,
        tdRT: Array.isArray(dataset.duLieu?.danhSachThiDuaRealtime) ? dataset.duLieu.danhSachThiDuaRealtime.length : 0,
        nvLK: Array.isArray(dataset.duLieu?.doanhThuNhanVien) ? dataset.duLieu.doanhThuNhanVien.length : 0,
        nvRT: Array.isArray(dataset.duLieu?.doanhThuNhanVienRealtime) ? dataset.duLieu.doanhThuNhanVienRealtime.length : 0,
      })
    )
    .digest("hex")
    .slice(0, 16);
}

let r2SyncInFlight = false;
let pendingR2Candidates = null;
let lastR2Candidates = null;
const r2StoreRetryState = new Map(); // storeKey -> { stamp, failCount, nextRetryAt }

async function renderAndUploadBatch(types, { userId, sieuThiId, storeKey, dataset }) {
  let uploaded = 0;
  let failed = 0;
  for (let i = 0; i < types.length; i += R2_UPLOAD_CONCURRENCY) {
    const chunk = types.slice(i, i + R2_UPLOAD_CONCURRENCY);
    const renderedItems = [];
    // Dựng tuần tự theo lô nhỏ để tránh tăng đột biến RAM, sau đó tải R2 song song
    for (const loai of chunk) {
      try {
        const rendered = await renderReportJpeg(loai, dataset);
        if (rendered?.buffer) renderedItems.push(rendered);
      } catch (err) {
        failed += 1;
        console.error(`R2_RENDER_FAILED=${storeKey}:${loai}`, err);
      }
    }
    if (renderedItems.length === 0) continue;
    const results = await Promise.allSettled(
      renderedItems.map((rendered) =>
        uploadRenderedImageToR2({
          userId,
          sieuThiId,
          loai: rendered.reportType,
          ngay: rendered.date,
          jpegBuffer: rendered.buffer,
        })
      )
    );
    results.forEach((res, idx) => {
      if (res.status === "fulfilled") {
        uploaded += 1;
      } else {
        failed += 1;
        console.error(`R2_RENDER_UPLOAD_FAILED=${storeKey}:${renderedItems[idx]?.reportType}`, res.reason);
      }
    });
  }
  return { uploaded, failed };
}

/**
 * Tự động phát hiện siêu thị vừa có dữ liệu mới trên Cloudflare D1 -> dựng toàn bộ 7 ảnh báo cáo + ảnh từng NV
 * ngay trên VPS và đẩy lên Cloudflare R2 để Bot OA trả lời lệnh luôn có ảnh mới nhất (không cần app upload).
 * Chỉ kích hoạt khi /api/vps/poll báo `data_changed = true` (tránh quét D1 khi không có dữ liệu mới).
 */
async function syncUpdatedStoresToR2(preloadedRows = null) {
  let rows = preloadedRows;
  if (!Array.isArray(rows)) {
    try {
      rows = await vpsFetchSyncCandidates();
    } catch (error) {
      console.error("R2_SYNC_STORES_FAILED", error);
      return { hadErrors: true };
    }
  }
  if (!Array.isArray(rows) || rows.length === 0) return { hadErrors: false };

  const candidates = [];
  const nowMs = Date.now();
  for (const row of rows) {
    const userId = String(row?.nguoi_dung_id || "").trim();
    const sieuThiId = String(row?.id || "").trim();
    const latestNgay = String(row?.latest_ngay || "").trim();
    if (!userId || !sieuThiId || !latestNgay) continue;
    const storeKey = `${userId}:${sieuThiId}`;

    const dayUpdatedAt = String(row?.day_updated_at || "");
    const storeUpdatedAt = String(row?.store_updated_at || "");
    const quickStamp = `${RENDERER_VERSION}|${latestNgay}|${dayUpdatedAt}|${storeUpdatedAt}`;
    if (state.renderedVersions?.[storeKey] === quickStamp) {
      r2StoreRetryState.delete(storeKey);
      continue;
    }

    const prevRetry = r2StoreRetryState.get(storeKey);
    if (prevRetry && prevRetry.stamp === quickStamp && nowMs < prevRetry.nextRetryAt) {
      continue;
    }
    if (prevRetry && prevRetry.stamp !== quickStamp) {
      r2StoreRetryState.delete(storeKey);
    }

    const priorityTs = Math.max(
      Date.parse(dayUpdatedAt) || 0,
      Date.parse(storeUpdatedAt) || 0
    );
    candidates.push({ userId, sieuThiId, storeKey, quickStamp, priorityTs });
  }

  if (candidates.length === 0) return { hadErrors: false };
  candidates.sort((a, b) => b.priorityTs - a.priorityTs);

  const priorityOrder = [
    "xep_hang_nv_luyke",
    "xep_hang_nv_realtime",
    "luyke_du_kien",
    "doanhthu_thidua_luyke",
    "doanhthu_thidua_realtime",
    "bieu_do_suc_khoe_nv",
    "bieu_do_realtime_thang",
  ];
  const coreTypes = [
    ...priorityOrder.filter((t) => CORE_REPORT_TYPES.includes(t)),
    ...CORE_REPORT_TYPES.filter((t) => !priorityOrder.includes(t)),
  ];

  let hadErrors = false;
  for (const item of candidates) {
    const { userId, sieuThiId, storeKey, quickStamp } = item;
    try {
      const dataset = await loadStoreDataset(userId, sieuThiId);
      if (dataset.empty) {
        if (!state.renderedVersions) state.renderedVersions = {};
        state.renderedVersions[storeKey] = quickStamp;
        r2StoreRetryState.delete(storeKey);
        await saveBotState(state).catch(() => {});
        continue;
      }

      const skTypes = listEmployeeHealthTypes(dataset);
      const total = coreTypes.length + skTypes.length;
      const coreRes = await renderAndUploadBatch(coreTypes, { userId, sieuThiId, storeKey, dataset });
      const skRes = await renderAndUploadBatch(skTypes, { userId, sieuThiId, storeKey, dataset });
      const uploaded = coreRes.uploaded + skRes.uploaded;
      const failed = coreRes.failed + skRes.failed;

      if (failed > 0 || uploaded === 0) {
        hadErrors = true;
        const prev = r2StoreRetryState.get(storeKey);
        const failCount = prev && prev.stamp === quickStamp ? prev.failCount + 1 : 1;
        const delayMs = getR2RetryDelayMs(failCount);
        r2StoreRetryState.set(storeKey, {
          stamp: quickStamp,
          failCount,
          nextRetryAt: Date.now() + delayMs,
        });
        console.warn(`VPS_RENDER_BACKOFF=${storeKey} fail=${failCount} nextMin=${Math.round(delayMs / 60_000)} uploaded=${uploaded}/${total} failed=${failed}`);
      } else {
        r2StoreRetryState.delete(storeKey);
        if (!state.renderedVersions) state.renderedVersions = {};
        state.renderedVersions[storeKey] = quickStamp;
        await saveBotState(state).catch(() => {});
        console.log(`VPS_RENDER_SYNCED_R2=${storeKey} count=${uploaded}/${total} ngay=${dataset.ngay}`);
        enqueueStoreCheerPrewarm({ storeKey, dataset, quickStamp });
      }
    } catch (error) {
      hadErrors = true;
      const prev = r2StoreRetryState.get(storeKey);
      const failCount = prev && prev.stamp === quickStamp ? prev.failCount + 1 : 1;
      const delayMs = getR2RetryDelayMs(failCount);
      r2StoreRetryState.set(storeKey, {
        stamp: quickStamp,
        failCount,
        nextRetryAt: Date.now() + delayMs,
      });
      console.error(`R2_SYNC_STORE_ERROR=${storeKey} fail=${failCount} nextMin=${Math.round(delayMs / 60_000)}`, error);
    }
  }
  return { hadErrors };
}

const pendingCheerPrewarmMap = new Map();
let cheerPrewarmInFlight = false;

function enqueueStoreCheerPrewarm({ storeKey, dataset, quickStamp }) {
  if (!storeKey || !dataset || dataset.empty) return;
  pendingCheerPrewarmMap.set(storeKey, { storeKey, dataset, quickStamp });
  drainCheerPrewarmQueue().catch(() => {});
}

async function drainCheerPrewarmQueue() {
  if (cheerPrewarmInFlight) return;
  cheerPrewarmInFlight = true;
  try {
    while (pendingCheerPrewarmMap.size > 0) {
      const [firstKey, job] = pendingCheerPrewarmMap.entries().next().value;
      pendingCheerPrewarmMap.delete(firstKey);
      try {
        const geminiKeys = extractGeminiKeysFromStores([{ dataset: job.dataset }]);
        if (!geminiKeys.length) continue;
        const preferredModel = job.dataset?.caiDat?.geminiModel || "auto";
        const storeLabel = String(job.dataset?.tenSieuThi || job.dataset?.donVi || "").trim();
        // Phát hiện cột mốc tập thể (50%/80%/100%) & biến động ẩn danh (KHÔNG nêu tên/số cá nhân) trước khi prewarm cập nhật snapshot mới
        try {
          if (!state.groupBuzzSent || typeof state.groupBuzzSent !== "object") state.groupBuzzSent = {};
          const buzzMsgs = detectAnonymousGroupBuzz({
            dataset: job.dataset,
            storeKey: job.storeKey,
            storeLabel,
            buzzState: state.groupBuzzSent,
          });
          if (buzzMsgs.length > 0) {
            const targetChats = findChatsForStoreKey(job.storeKey);
            for (const targetChat of targetChats) {
              for (const bMsg of buzzMsgs) {
                await sendGroupTextWithMentions(targetChat, bMsg).catch((e) =>
                  console.warn(`VPS_GROUP_BUZZ_SEND_FAILED=${targetChat.mid}`, e?.message || e)
                );
              }
            }
            await saveBotState(state).catch(() => {});
            console.log(`VPS_GROUP_BUZZ_SENT=${job.storeKey} msgs=${buzzMsgs.length} chats=${targetChats.length}`);
          }
        } catch (buzzErr) {
          console.warn(`VPS_GROUP_BUZZ_ERROR=${job.storeKey}`, buzzErr?.message || buzzErr);
        }

        const res = await prewarmStoreStaffCheers({
          dataset: job.dataset,
          storeLabel,
          geminiKeys,
          preferredModel,
          delayMs: 1200,
          onBatchReady: async (batch) => {
            if (isVpsR2UploadConfigured()) {
              await vpsSyncCheerCache(batch).catch(() => {});
            }
          },
        });
        if (res.preparedCount > 0) {
          console.log(`VPS_CHEER_PREWARM_DONE=${job.storeKey} prepared=${res.preparedCount} skipped=${res.skippedCount}`);
        }
      } catch (err) {
        console.warn(`VPS_CHEER_PREWARM_ERROR=${job.storeKey}`, err?.message || err);
      }
    }
  } finally {
    cheerPrewarmInFlight = false;
  }
}

async function drainR2SyncQueue() {
  if (!isVpsR2UploadConfigured() || r2SyncInFlight) return;
  r2SyncInFlight = true;
  try {
    while (pendingR2Candidates !== null) {
      const batch = pendingR2Candidates;
      pendingR2Candidates = null;
      await syncUpdatedStoresToR2(batch);
    }
  } finally {
    r2SyncInFlight = false;
  }
}

// ============================================================================
// PHIÊN LINE DUY NHẤT + CACHE THÀNH VIÊN NHÓM + GỬI TIN KÈM MENTION / DM RIÊNG
// ============================================================================

const { base, client } = await createLineClient();
const botMid = String(base.profile?.mid || "").trim();

const contactNameCache = new Map(); // mid -> { displayName, overrideName, expiresAt }
const groupMembersCache = new Map(); // chatMid -> { members: [{mid, displayName, overrideName}], expiresAt }
const warnedMissingBinder = new Set();

function extractMemberMidsFromChat(chat) {
  const mapObj = chat?.raw?.extra?.groupExtra?.memberMids;
  if (mapObj && typeof mapObj === "object") {
    return Object.keys(mapObj).filter((m) => typeof m === "string" && m.length > 0);
  }
  if (Array.isArray(chat?.memberMids)) {
    return chat.memberMids.filter((m) => typeof m === "string" && m.length > 0);
  }
  return [];
}

async function resolveContactNames(mids) {
  const now = Date.now();
  const missing = [];
  for (const rawMid of Array.isArray(mids) ? mids : []) {
    const mid = String(rawMid || "").trim();
    if (!mid) continue;
    const cached = contactNameCache.get(mid);
    if (!cached || cached.expiresAt <= now) {
      missing.push(mid);
    }
  }

  const uniqueMissing = Array.from(new Set(missing));
  for (let i = 0; i < uniqueMissing.length; i += 80) {
    const batch = uniqueMissing.slice(i, i + 80);
    let filled = false;

    // Ưu tiên getContacts (TalkService) — trả trực tiếp mảng Contact có displayName & displayNameOverridden
    if (typeof base.talk?.getContacts === "function") {
      try {
        const contacts = await base.talk.getContacts({ mids: batch });
        for (const c of Array.isArray(contacts) ? contacts : []) {
          const mid = String(c?.mid || "").trim();
          if (!mid) continue;
          contactNameCache.set(mid, {
            displayName: String(c?.displayName || "").trim(),
            overrideName: String(c?.displayNameOverridden || "").trim(),
            expiresAt: now + CONTACT_CACHE_TTL_MS,
          });
        }
        filled = true;
      } catch {
        filled = false;
      }
    }

    // Dự phòng getContactsV2
    if (!filled && typeof base.talk?.getContactsV2 === "function") {
      try {
        const res2 = await base.talk.getContactsV2({ mids: batch });
        for (const [mid, entry] of Object.entries(res2?.contacts || {})) {
          const c = entry?.contact || entry || {};
          contactNameCache.set(mid, {
            displayName: String(c?.displayName || "").trim(),
            overrideName: String(c?.displayNameOverridden || "").trim(),
            expiresAt: now + CONTACT_CACHE_TTL_MS,
          });
        }
        filled = true;
      } catch {
        filled = false;
      }
    }

    // Dự phòng getContactsV3 (RelationService)
    if (!filled && typeof base.relation?.getContactsV3 === "function") {
      try {
        const res3 = await base.relation.getContactsV3({ mids: batch });
        for (const r of Array.isArray(res3?.responses) ? res3.responses : []) {
          const mid = String(r?.targetUserMid || r?.contact?.mid || "").trim();
          const c = r?.contact || r || {};
          if (!mid) continue;
          contactNameCache.set(mid, {
            displayName: String(c?.displayName || "").trim(),
            overrideName: String(c?.displayNameOverridden || "").trim(),
            expiresAt: now + CONTACT_CACHE_TTL_MS,
          });
        }
      } catch {
        // Bỏ qua nếu không lấy được contact
      }
    }
  }

  return (mid, fallback = "") => {
    const cached = contactNameCache.get(String(mid || "").trim());
    return cached?.overrideName || cached?.displayName || fallback || `Thành viên (${String(mid || "").slice(-6)})`;
  };
}

async function getGroupMembers(chat) {
  const now = Date.now();
  const cached = groupMembersCache.get(chat.mid);
  if (cached && cached.expiresAt > now) {
    return cached.members;
  }

  let mids = extractMemberMidsFromChat(chat);
  if (mids.length === 0 && typeof client.getChat === "function") {
    try {
      const fresh = await client.getChat(chat.mid);
      mids = extractMemberMidsFromChat(fresh);
    } catch {
      // Giữ mảng rỗng nếu không lấy được
    }
  }

  if (mids.length === 0) {
    return [];
  }

  await resolveContactNames(mids);
  const members = mids.map((mid) => {
    const c = contactNameCache.get(mid);
    return {
      mid,
      displayName: c?.displayName || "",
      overrideName: c?.overrideName || "",
    };
  });

  groupMembersCache.set(chat.mid, { members, expiresAt: now + MEMBER_CACHE_TTL_MS });
  return members;
}

async function sendTextToTarget(targetMid, text, { contentMetadata = undefined } = {}) {
  const payload = contentMetadata
    ? { to: targetMid, text, contentMetadata, e2ee: true }
    : { to: targetMid, text, e2ee: true };
  try {
    return await base.talk.sendMessage(payload);
  } catch (error) {
    const errText = `${error?.data?.code || ""} ${error?.message || ""}`;
    if (!/E2EE_RETRY_PLAIN|Not support E2EE|NoE2EEKey/i.test(errText)) throw error;
    const plain = contentMetadata
      ? { to: targetMid, text, contentMetadata, e2ee: false }
      : { to: targetMid, text, e2ee: false };
    return await base.talk.sendMessage(plain);
  }
}

async function sendImageToTarget(targetMid, jpegBuffer, filename = "report.jpg") {
  const imageBlob = new Blob([jpegBuffer], { type: "image/jpeg" });
  try {
    await base.obs.uploadMediaByE2EE({
      data: imageBlob,
      oType: "image",
      to: targetMid,
      filename,
    });
  } catch (error) {
    if (error?.data?.code !== "E2EE_RETRY_PLAIN") throw error;
    await base.obs.uploadObjTalk(targetMid, "image", imageBlob, undefined, filename);
  }
}

async function sendGroupTextWithMentions(chat, rawText) {
  const text = String(rawText || "").slice(0, 5000);
  if (!text) return;
  let contentMetadata;
  let mentionCount = 0;
  if (text.includes("@")) {
    // Loại chính botMid khỏi danh sách ứng viên tag để tránh trường hợp trùng tên hiển thị (VD: "BOT") làm bot tự tag mình.
    const members = (await getGroupMembers(chat)).filter((m) => !botMid || m.mid !== botMid);
    const built = buildMentionPayload(text, members);
    contentMetadata = built.contentMetadata;
    mentionCount = built.mentionees.length;
  }
  await sendTextToTarget(chat.mid, text, { contentMetadata });
  if (mentionCount > 0) {
    console.log(`SENT_TEXT_MENTIONS=${chat.mid} count=${mentionCount}`);
  }
}

// Mặc định TẮT tự động gọi API kết bạn hàng loạt để tránh bị LINE cá nhân quét spam / tạm khóa gửi tin nhắn.
// Chỉ bật thủ công khi thật sự cần bằng LINE_AUTO_ACCEPT_FRIENDS=1.
const AUTO_ACCEPT_FRIENDS = String(process.env.LINE_AUTO_ACCEPT_FRIENDS ?? "0").trim() === "1";
const FRIEND_ACCEPT_INTERVAL_MS = 60_000;
const FRIEND_RETRY_COOLDOWN_MS = 30 * 60_000;
const FRIEND_LIST_CACHE_TTL_MS = 5 * 60_000;
let lastFriendAcceptAt = 0;
const attemptedFriendMids = new Map(); // mid -> timestamp
let cachedFriendIds = null; // Set<string> | null
let cachedFriendIdsExpiresAt = 0;

async function isLineFriendMid(mid) {
  const clean = String(mid || "").trim();
  if (!clean) return false;
  // Gửi vào nhóm (`c...`), phòng (`r...`), hoặc chính tài khoản bot không phải DM người lạ
  if (!/^u/i.test(clean) || (botMid && clean === botMid)) return true;

  if (typeof base.talk?.getAllContactIds !== "function") {
    // Trong môi trường test tối giản không mock getAllContactIds thì không chặn
    return MAX_TICKS > 0 || Boolean(process.env.DMX_TEST_OUT);
  }

  const now = Date.now();
  if (cachedFriendIds && now < cachedFriendIdsExpiresAt) {
    return cachedFriendIds.has(clean);
  }

  try {
    const ids = await base.talk.getAllContactIds({ syncReason: "INTERNAL" });
    if (Array.isArray(ids)) {
      cachedFriendIds = new Set(ids.map((id) => String(id || "").trim()).filter(Boolean));
      cachedFriendIdsExpiresAt = now + FRIEND_LIST_CACHE_TTL_MS;
      return cachedFriendIds.has(clean);
    }
  } catch (err) {
    console.warn("FETCH_FRIEND_IDS_FAILED", err?.message || err);
  }
  // An toàn mặc định: nếu không xác minh được đã kết bạn thì KHÔNG tự DM người lạ
  return false;
}

async function acceptFriendRequests() {
  if (!AUTO_ACCEPT_FRIENDS) return 0;
  const now = Date.now();
  if (now - lastFriendAcceptAt < FRIEND_ACCEPT_INTERVAL_MS) return 0;
  lastFriendAcceptAt = now;

  if (typeof base.talk?.getRecommendationIds !== "function") return 0;
  let recommended = [];
  try {
    const res = await base.talk.getRecommendationIds({ syncReason: "INTERNAL" });
    recommended = Array.isArray(res) ? res : Array.isArray(res?.mids) ? res.mids : [];
  } catch (err) {
    console.error("FETCH_FRIEND_RECOMMENDATIONS_FAILED", err?.message || err);
    return 0;
  }
  if (!recommended.length) return 0;

  let existingFriends = new Set();
  if (typeof base.talk?.getAllContactIds === "function") {
    try {
      const ids = await base.talk.getAllContactIds({ syncReason: "INTERNAL" });
      if (Array.isArray(ids)) existingFriends = new Set(ids);
    } catch {}
  }

  let acceptedCount = 0;
  for (const rawMid of recommended) {
    const mid = String(rawMid || "").trim();
    if (!mid || !mid.startsWith("u") || existingFriends.has(mid)) continue;
    const prevTry = attemptedFriendMids.get(mid) || 0;
    if (now - prevTry < FRIEND_RETRY_COOLDOWN_MS) continue;
    attemptedFriendMids.set(mid, now);

    let ok = false;
    try {
      if (typeof base.relation?.addFriendByMid === "function") {
        await base.relation.addFriendByMid({ mid });
        ok = true;
      } else if (typeof base.talk?.findAndAddContactsByMid === "function") {
        await base.talk.findAndAddContactsByMid({
          reqSeq: await base.getReqseq(),
          mid,
          type: 0,
          reference: "",
        });
        ok = true;
      }
    } catch (err) {
      console.error(`ACCEPT_FRIEND_FAILED=${mid}`, err?.message || err);
    }

    if (ok) {
      acceptedCount += 1;
      console.log(`ACCEPTED_FRIEND=${mid}`);
      if (acceptedCount >= 10) break;
      await new Promise((r) => setTimeout(r, 1_100));
    }
  }
  return acceptedCount;
}

async function acceptInvitations() {
  try {
    const all = await base.talk.getAllChatMids({
      request: { withMemberChats: true, withInvitedChats: true },
      syncReason: "INTERNAL",
    });
    for (const chatMid of all?.invitedChatMids || []) {
      try {
        await base.talk.acceptChatInvitation({
          request: { reqSeq: await base.getReqseq(), chatMid },
        });
        console.log(`ACCEPTED_GROUP=${chatMid}`);
      } catch (err) {
        console.error(`ACCEPT_GROUP_FAILED=${chatMid}`, err?.message || err);
      }
    }
  } catch (err) {
    console.error("LIST_INVITED_GROUPS_FAILED", err?.message || err);
  }
  await acceptFriendRequests();
}

// ============================================================================
// VÒNG LẶP XỬ LÝ: QUÉT NHÓM (GẮN NHÓM + THEO DÕI @TAG) + GỬI LỊCH + BÁO RIÊNG
// ============================================================================

const state = await loadBotState();
let cachedChats = [];
let lastChatsRefreshAt = 0;
let tickCount = 0;
let lastDataVer = 0;
let lastSchedVer = 0;
let cachedSchedules = [];
let cachedReminders = [];
let cachedGroups = [];
let cachedStores = [];
let currentGroupStoreMap = new Map();
const warnedEmptyMessageBox = new Set();
const autoPairAttemptedAt = new Map(); // groupMidLower -> timestamp
const AUTO_PAIR_RETRY_MS = 30 * 60_000;
const commandDatasetCache = new Map(); // storeKey -> { dataset, expiresAt, dataVer }
const dmStaffMidsByStore = new Map(); // storeKey -> { mids: string[], dataVer: number }
const COMMAND_DATASET_TTL_MS = 60 * 60_000; // 60m safety TTL; dataVer change invalidates immediately
const COMMAND_DATASET_LEGACY_TTL_MS = 5 * 60_000;

function extractStaffLineMidsFromDataset(dataset) {
  const mids = [];
  const seen = new Set();
  const dsNV = Array.isArray(dataset?.caiDat?.danhSachNhanVien) ? dataset.caiDat.danhSachNhanVien : [];
  for (const nv of dsNV) {
    const rawLine = String(nv?.taiKhoanLine ?? nv?.tai_khoan_line ?? nv?.lineId ?? "");
    for (const part of rawLine.split(/[,;\n|]+/)) {
      const tok = part.trim().replace(/^@+/, "");
      if (/^u[0-9a-f]{16,64}$/i.test(tok) && (!botMid || tok !== botMid) && !seen.has(tok)) {
        seen.add(tok);
        mids.push(tok);
      }
    }
  }
  return mids;
}

function recordDmStaffMidsForStore(storeKey, dataset, dataVer = lastDataVer) {
  if (!storeKey || !dataset) return;
  dmStaffMidsByStore.set(storeKey, {
    mids: extractStaffLineMidsFromDataset(dataset),
    dataVer,
  });
}

function buildGroupStoreMap(groups, schedules) {
  const map = new Map();
  for (const g of Array.isArray(groups) ? groups : []) {
    const gid = String(g?.line_group_id || "").trim();
    const uid = String(g?.nguoi_dung_id || "").trim();
    const sid = String(g?.sieu_thi_id || "").trim();
    if (!isVpsLineGroupId(gid) || !uid || !sid) continue;
    map.set(gid.toLowerCase(), {
      nguoiDungId: uid,
      sieuThiId: sid,
      tenNhom: String(g?.ten_nhom || "").trim(),
      oaLinked: Boolean(g?.oa_linked),
    });
  }
  // Dự phòng từ lịch gửi nếu Worker chưa cập nhật trả về `groups`
  for (const s of Array.isArray(schedules) ? schedules : []) {
    const gid = String(s?.line_group_id || "").trim();
    const uid = String(s?.nguoi_dung_id || "").trim();
    const sid = String(s?.sieu_thi_id || "").trim();
    if (!isVpsLineGroupId(gid) || !uid || !sid) continue;
    const key = gid.toLowerCase();
    if (!map.has(key)) {
      map.set(key, {
        nguoiDungId: uid,
        sieuThiId: sid,
        tenNhom: String(s?.dmx_line_nhom?.ten_nhom || "").trim(),
        oaLinked: false,
      });
    }
  }
  return map;
}

async function loadDatasetForStaffCommand(userId, sieuThiId) {
  const storeKey = `${userId}:${sieuThiId}`;
  const now = Date.now();
  const cached = commandDatasetCache.get(storeKey);
  if (cached && cached.expiresAt > now && cached.dataVer === lastDataVer) {
    return cached.dataset;
  }
  const dataset = await loadStoreDataset(userId, sieuThiId);
  const ttl = lastDataVer > 0 ? COMMAND_DATASET_TTL_MS : COMMAND_DATASET_LEGACY_TTL_MS;
  commandDatasetCache.set(storeKey, {
    dataset,
    expiresAt: now + ttl,
    dataVer: lastDataVer,
  });
  return dataset;
}

function collectKnownStoreInfos(groupStoreMap = currentGroupStoreMap, priorityStoreInfo = null) {
  const unique = [];
  const seen = new Set();
  const pushInfo = (uidRaw, sidRaw, tenNhomRaw = "") => {
    const uid = String(uidRaw || "").trim();
    const sid = String(sidRaw || "").trim();
    if (!uid || !sid) return;
    const key = `${uid}:${sid}`;
    if (seen.has(key)) return;
    seen.add(key);
    unique.push({
      nguoiDungId: uid,
      sieuThiId: sid,
      tenNhom: String(tenNhomRaw || "").trim(),
    });
  };

  if (priorityStoreInfo) {
    pushInfo(priorityStoreInfo.nguoiDungId, priorityStoreInfo.sieuThiId, priorityStoreInfo.tenNhom);
  }
  if (groupStoreMap && typeof groupStoreMap.values === "function") {
    for (const info of groupStoreMap.values()) {
      pushInfo(info?.nguoiDungId, info?.sieuThiId, info?.tenNhom);
    }
  }
  for (const st of Array.isArray(cachedStores) ? cachedStores : []) {
    pushInfo(st?.nguoi_dung_id ?? st?.nguoiDungId, st?.sieu_thi_id ?? st?.id ?? st?.sieuThiId, st?.ten_sieu_thi ?? st?.tenNhom);
  }
  for (const cand of Array.isArray(pendingR2Candidates) ? pendingR2Candidates : []) {
    pushInfo(cand?.nguoi_dung_id, cand?.id ?? cand?.sieu_thi_id, cand?.ten_sieu_thi);
  }
  return unique;
}

async function loadAllKnownStoreEntries(storeInfos = [], preloadedDataset = null, preloadedInfo = null) {
  const entries = [];
  const preKey = preloadedInfo?.nguoiDungId && preloadedInfo?.sieuThiId
    ? `${preloadedInfo.nguoiDungId}:${preloadedInfo.sieuThiId}`
    : "";
  for (const info of Array.isArray(storeInfos) ? storeInfos : []) {
    const key = `${info.nguoiDungId}:${info.sieuThiId}`;
    if (preloadedDataset && key === preKey) {
      entries.push({ info, dataset: preloadedDataset });
      continue;
    }
    try {
      const ds = await loadDatasetForStaffCommand(info.nguoiDungId, info.sieuThiId);
      if (ds) entries.push({ info, dataset: ds });
    } catch (err) {
      console.error(`STAFF_CMD_DATASET_FAILED=${key}`, err);
    }
  }
  return entries;
}

function resolveStaffReplyTarget(senderMid, sourceGroupMid) {
  const mid = String(senderMid || "").trim();
  if (!mid) return "";
  if (botMid && mid === botMid) {
    return resolvePrivateReportTarget(mid, sourceGroupMid) || sourceGroupMid;
  }
  return mid;
}

function findChatsForStoreKey(storeKey) {
  if (!storeKey || !Array.isArray(cachedChats) || cachedChats.length === 0) return [];
  const matched = [];
  for (const c of cachedChats) {
    const info = currentGroupStoreMap.get(String(c.mid || "").toLowerCase());
    if (!info) continue;
    const key = `${info.nguoiDungId}:${info.sieuThiId}`;
    if (key === storeKey) matched.push(c);
  }
  return matched;
}

async function handleFunGroupCommand({ chat, senderMid, funCmd, groupStoreInfo, allLoadedStores = null }) {
  try {
    const resolveName = await resolveContactNames([senderMid]);
    let senderName = resolveName(senderMid, "").trim();

    let dataset = null;
    if (groupStoreInfo?.nguoiDungId && groupStoreInfo?.sieuThiId) {
      dataset = await loadDatasetForStaffCommand(groupStoreInfo.nguoiDungId, groupStoreInfo.sieuThiId).catch(() => null);
    } else if (Array.isArray(allLoadedStores) && allLoadedStores.length > 0) {
      dataset = allLoadedStores[0]?.dataset || null;
    }

    // Ưu tiên tên thật trong danh sách nhân viên nếu khớp MID
    if (dataset && senderMid) {
      const dsNV = Array.isArray(dataset?.caiDat?.danhSachNhanVien) ? dataset.caiDat.danhSachNhanVien : [];
      const found = dsNV.find((nv) => {
        const raw = String(nv?.taiKhoanLine ?? nv?.tai_khoan_line ?? nv?.lineId ?? "");
        return raw.toLowerCase().includes(senderMid.toLowerCase());
      });
      if (found?.hoTen) senderName = String(found.hoTen).trim();
    }
    if (!senderName) senderName = "chiến binh";

    const storeLabel = String(dataset?.tenSieuThi || dataset?.donVi || groupStoreInfo?.tenNhom || "").trim();
    const scopeKey = chat?.mid || senderMid || storeLabel;

    let replyText = "";
    if (funCmd.kind === "quesieuthi") {
      replyText = buildStoreShiftOpeningFortune({ dataset, storeLabel, scopeKey });
    } else {
      const targetName = funCmd.targetRaw ? resolveColleagueDisplayName(funCmd.targetRaw, dataset) : "";
      const geminiKeys = dataset ? extractGeminiKeysFromStores([{ dataset }]) : [];
      const preferredModel = dataset?.caiDat?.geminiModel || "auto";
      replyText = await generateFunGroupReply({
        kind: funCmd.kind,
        senderName,
        targetName,
        storeLabel,
        geminiKeys,
        preferredModel,
      });
    }

    if (!replyText) return;
    if (chat) {
      await sendGroupTextWithMentions(chat, replyText);
    } else {
      await sendTextToTarget(senderMid, replyText);
    }
    console.log(`STAFF_FUN_CMD_SENT=${chat?.mid || "DM"} kind=${funCmd.kind} sender=${senderMid} target=${funCmd.targetRaw || "-"}`);
  } catch (err) {
    console.warn(`STAFF_FUN_CMD_ERROR=${chat?.mid || "DM"} kind=${funCmd?.kind}`, err?.message || err);
  }
}

async function checkAndSendShiftOpeningFortunes(groupStoreMap, chatByMid, stateChangedRef) {
  const vnNow = new Date(Date.now() + 7 * 3600 * 1000);
  const vnHour = vnNow.getUTCHours();
  const vnMin = vnNow.getUTCMinutes();
  const totalMins = vnHour * 60 + vnMin;

  // Mỗi ngày chỉ gieo quẻ mở hàng 1 lần duy nhất vào buổi sáng (08:15 - 09:30 giờ VN)
  if (totalMins < 8 * 60 + 15 || totalMins > 9 * 60 + 30) {
    return;
  }

  const vnDateKey = vnNow.toISOString().slice(0, 10);
  if (!state.groupShiftFortuneSent || typeof state.groupShiftFortuneSent !== "object") {
    state.groupShiftFortuneSent = {};
  }

  // Dọn mốc cũ hơn 7 ngày để file state luôn gọn nhẹ
  const cutoffMs = Date.now() - 7 * 24 * 3600 * 1000;
  for (const [k, ts] of Object.entries(state.groupShiftFortuneSent)) {
    if (Number(ts || 0) < cutoffMs) {
      delete state.groupShiftFortuneSent[k];
      stateChangedRef.dirty = true;
    }
  }

  for (const [groupKeyLower, info] of groupStoreMap.entries()) {
    if (!info?.nguoiDungId || !info?.sieuThiId) continue;
    const chat = chatByMid.get(groupKeyLower);
    if (!chat) continue;
    const dedupeKey = `${groupKeyLower}|${vnDateKey}`;
    if (state.groupShiftFortuneSent[dedupeKey]) continue;

    try {
      const storeLabel = String(info?.tenNhom || chat.name || "Siêu thị ĐMX").trim();
      const fortuneMsg = buildStoreShiftOpeningFortune({
        storeLabel,
        scopeKey: chat.mid,
      });
      await sendGroupTextWithMentions(chat, fortuneMsg);
      state.groupShiftFortuneSent[dedupeKey] = Date.now();
      stateChangedRef.dirty = true;
      console.log(`VPS_DAILY_FORTUNE_SENT=${chat.mid} date=${vnDateKey}`);
    } catch (err) {
      console.warn(`VPS_DAILY_FORTUNE_ERROR=${chat.mid}`, err?.message || err);
    }
  }
}

async function handleStaffInteractiveCommand({
  chat = null,
  senderMid,
  parsedCmd,
  groupStoreInfo,
  preloadedDataset = null,
  allLoadedStores = null,
}) {
  if (!senderMid || !parsedCmd) return;
  const sourceGroupMid = chat?.mid || "";
  const replyTarget = resolveStaffReplyTarget(senderMid, sourceGroupMid);
  if (!replyTarget) return;

  const getName = await resolveContactNames([senderMid]);
  const cachedContact = contactNameCache.get(senderMid);
  const senderDisplayName = getName(senderMid, "");
  const senderNames = [cachedContact?.overrideName, cachedContact?.displayName, senderDisplayName].filter(Boolean);

  // 1. Lệnh /layid, /idnv, /dsid — chỉ chủ gắn nhóm (Admin) dùng trong nhóm -> tách Tên-MSNV / Tên/MSNV,
  // ưu tiên nhờ Bot OA gửi tin nhắn riêng cho Admin (sẵn sàng copy-paste vào App), dự phòng gửi qua DM Bot VPS.
  if (parsedCmd.kind === "list_member_ids") {
    if (!chat) return;
    const binder = getBinderForGroup(state, chat.mid);
    if (!binder?.binderMid || senderMid !== binder.binderMid) return;

    let dsNV = [];
    if (groupStoreInfo?.nguoiDungId && groupStoreInfo?.sieuThiId) {
      try {
        const ds = await loadDatasetForStaffCommand(groupStoreInfo.nguoiDungId, groupStoreInfo.sieuThiId);
        dsNV = Array.isArray(ds?.caiDat?.danhSachNhanVien) ? ds.caiDat.danhSachNhanVien : [];
      } catch {
        dsNV = [];
      }
    }

    const members = (await getGroupMembers(chat)).filter((m) => !botMid || m.mid !== botMid);
    const dmText = formatGroupMemberIdsDM(chat.name, members, dsNV);

    let pushedViaOA = false;
    if (
      groupStoreInfo?.nguoiDungId &&
      typeof vpsApi.vpsPushStaffIdsToAdminOA === "function"
    ) {
      try {
        const res = await vpsApi.vpsPushStaffIdsToAdminOA({
          lineGroupId: chat.mid,
          nguoiDungId: groupStoreInfo.nguoiDungId,
          sieuThiId: groupStoreInfo.sieuThiId || "",
          groupName: chat.name,
          text: dmText,
        });
        pushedViaOA = Boolean(res?.pushed);
      } catch (err) {
        console.warn(`STAFF_LAYID_OA_PUSH_FAILED=${chat.mid}`, err?.message || err);
      }
    }

    if (pushedViaOA) {
      console.log(`STAFF_LAYID_PUSHED_VIA_OA=${chat.mid} members=${members.length}`);
      return;
    }

    const dmTarget = resolvePrivateReportTarget(binder.binderMid, chat.mid) || replyTarget;
    await sendTextToTarget(dmTarget, dmText).catch((err) =>
      console.error(`STAFF_IDNV_DM_FAILED=${dmTarget}`, err)
    );
    console.log(`STAFF_LAYID_DM_VPS=${chat.mid} to=${dmTarget} members=${members.length}`);
    return;
  }

  // Nạp TẤT CẢ siêu thị đang hoạt động để hỗ trợ nhân viên đóng góp doanh thu ở nhiều siêu thị / nhiều nhóm
  const preferredStoreKey =
    groupStoreInfo?.nguoiDungId && groupStoreInfo?.sieuThiId
      ? `${groupStoreInfo.nguoiDungId}:${groupStoreInfo.sieuThiId}`
      : "";
  const storeEntries =
    Array.isArray(allLoadedStores) && allLoadedStores.length > 0
      ? allLoadedStores
      : await loadAllKnownStoreEntries(
          collectKnownStoreInfos(currentGroupStoreMap, groupStoreInfo),
          preloadedDataset,
          groupStoreInfo
        );

  const matchResult = matchEmployeeAcrossStores({
    senderMid,
    senderNames,
    storeEntries,
    preferredStoreKey,
  });

  const primaryDataset =
    (preferredStoreKey && storeEntries.find((e) => `${e.info?.nguoiDungId}:${e.info?.sieuThiId}` === preferredStoreKey)?.dataset) ||
    storeEntries[0]?.dataset ||
    preloadedDataset ||
    null;

  let hintedNotFriendInGroup = false;
  const sendPrivateOrHint = async (text, jpegBuffer = null, imageFilename = "report.jpg") => {
    // Chống LINE khóa spam: khi nhân viên gõ lệnh trong nhóm, tuyệt đối KHÔNG tự nhắn riêng (DM) nếu chưa kết bạn với Bot VPS.
    if (chat && replyTarget !== chat.mid && /^u/i.test(replyTarget)) {
      const friendOk = await isLineFriendMid(replyTarget);
      if (!friendOk) {
        console.log(`STAFF_DM_SKIPPED_NOT_FRIEND=${replyTarget} cmd=${parsedCmd.cmd}`);
        if (!hintedNotFriendInGroup) {
          hintedNotFriendInGroup = true;
          const mentionLabel = senderDisplayName ? `@${senderDisplayName}` : "Bạn";
          await sendGroupTextWithMentions(
            chat,
            `📩 ${mentionLabel} chưa kết bạn với Bot VPS nên Bot không tự nhắn riêng (tránh bị LINE khóa spam). Hãy kết bạn rồi nhắn riêng cho Bot, hoặc dùng Bot OA trong nhóm (gõ: sk <Mã NV>).`
          ).catch(() => {});
        }
        return false;
      }
    }

    try {
      if (jpegBuffer) {
        await sendImageToTarget(replyTarget, jpegBuffer, imageFilename);
      }
      if (text) {
        await sendTextToTarget(replyTarget, text);
      }
      return true;
    } catch (err) {
      console.error(`STAFF_DM_FAILED=${replyTarget} cmd=${parsedCmd.cmd}`, err);
      // Tuyệt đối KHÔNG gửi số liệu cá nhân ra nhóm công khai nếu DM lỗi; chỉ nhắc nhân viên kết bạn với Bot.
      if (chat && replyTarget !== chat.mid && !hintedNotFriendInGroup) {
        hintedNotFriendInGroup = true;
        const mentionLabel = senderDisplayName ? `@${senderDisplayName}` : "Bạn";
        await sendGroupTextWithMentions(
          chat,
          `📩 ${mentionLabel} hãy kết bạn / mở chat riêng với tài khoản Bot VPS để nhận kết quả cá nhân (Bot không gửi số liệu cá nhân ra nhóm).`
        ).catch(() => {});
      }
      return false;
    }
  };

  const matchedStores = matchResult.status === "matched" ? matchResult.matches : [];
  const allowedSet =
    matchedStores.length > 0
      ? getUnionAllowedStaffCommands(matchedStores)
      : getAllowedStaffCommands(primaryDataset?.caiDat);

  // 2. Lệnh /menu hoặc /help -> hiển thị các lệnh được phép & danh sách siêu thị đang gắn
  if (parsedCmd.kind === "help") {
    const msg = formatStaffHelpText(
      matchResult.status === "matched" ? matchResult.employee : null,
      allowedSet,
      matchedStores
    );
    await sendPrivateOrHint(msg);
    return;
  }

  // 3. Nội dung không phải lệnh -> báo "Câu lệnh sai" kèm danh sách lệnh gợi ý được phép dùng
  if (parsedCmd.kind === "invalid") {
    await sendPrivateOrHint(formatInvalidCommandMessage(allowedSet));
    console.log(`STAFF_CMD_INVALID=${sourceGroupMid || "DM"} sender=${senderMid}`);
    return;
  }

  // 4. Lệnh quản trị (không dành cho nhân viên) -> báo "Không có quyền"
  if (parsedCmd.kind === "admin_only") {
    if (chat) {
      const binder = getBinderForGroup(state, chat.mid);
      if (senderMid === botMid || (binder?.binderMid && senderMid === binder.binderMid)) return;
    }
    await sendPrivateOrHint(formatNoPermissionMessage(allowedSet));
    console.log(`STAFF_CMD_NO_PERM_ADMIN=${sourceGroupMid || "DM"} sender=${senderMid} cmd=${parsedCmd.cmd}`);
    return;
  }

  // 5. Kiểm tra lệnh có được Admin tick chọn trong Quản lý nhân viên hay không
  if (parsedCmd.kind === "command" && !allowedSet.has(parsedCmd.permKey)) {
    await sendPrivateOrHint(formatNoPermissionMessage(allowedSet));
    console.log(`STAFF_CMD_NO_PERM=${sourceGroupMid || "DM"} sender=${senderMid} perm=${parsedCmd.permKey}`);
    return;
  }

  // 6. Lệnh myid (nếu được phép) -> trả mã LINE ID + toàn bộ siêu thị đang gắn
  if (parsedCmd.kind === "command" && parsedCmd.permKey === "myid") {
    const msg = formatMyIdText({
      senderMid,
      senderDisplayName,
      employee: matchResult.status === "matched" ? matchResult.employee : null,
      matchedStores,
    });
    await sendPrivateOrHint(msg);
    console.log(`STAFF_CMD_MYID=${sourceGroupMid || "DM"} sender=${senderMid} matched=${matchResult.status} stores=${matchedStores.length}`);
    return;
  }

  if (storeEntries.length === 0 && (!groupStoreInfo?.nguoiDungId || !groupStoreInfo?.sieuThiId)) {
    return;
  }

  if (matchResult.status === "unlinked") {
    await sendPrivateOrHint(formatUnlinkedEmployeeMessage({ senderMid, senderDisplayName }));
    console.log(`STAFF_CMD_UNLINKED=${sourceGroupMid || "DM"} sender=${senderMid} cmd=${parsedCmd.cmd}`);
    return;
  }
  if (matchResult.status === "ambiguous") {
    await sendPrivateOrHint(formatAmbiguousEmployeeMessage());
    console.warn(`STAFF_CMD_AMBIGUOUS=${sourceGroupMid || "DM"} sender=${senderMid} cmd=${parsedCmd.cmd}`);
    return;
  }

  const employee = matchResult.employee;

  // Chặn tuyệt đối trường hợp nhân viên cố tình gõ mã NV / tên của người khác trên lệnh cá nhân
  if (parsedCmd.scope === "personal" && isArgForbiddenForEmployee(parsedCmd.arg, employee, matchedStores)) {
    await sendPrivateOrHint(formatForbiddenOtherEmployeeMessage(employee));
    console.log(`STAFF_CMD_FORBIDDEN_OTHER=${sourceGroupMid || "DM"} sender=${senderMid} own=${employee.maNV} arg=${parsedCmd.arg}`);
    return;
  }

  // Lọc các siêu thị mà nhân viên này được cấp quyền chạy lệnh tương ứng
  let permittedStores = matchedStores.filter((m) =>
    getAllowedStaffCommands(m.dataset?.caiDat).has(parsedCmd.permKey)
  );
  if (permittedStores.length === 0) {
    await sendPrivateOrHint(formatNoPermissionMessage(allowedSet));
    return;
  }

  if (parsedCmd.arg) {
    const argFiltered = filterMatchedStoresByArg(permittedStores, parsedCmd.arg, employee);
    if (argFiltered.length > 0) {
      permittedStores = argFiltered;
    }
  } else if (parsedCmd.scope === "store" && chat && preferredStoreKey) {
    // Gõ lệnh báo cáo siêu thị trong nhóm cụ thể -> ưu tiên trả báo cáo của siêu thị gắn với nhóm đó
    const inGroupStore = permittedStores.filter((m) => m.storeKey === preferredStoreKey);
    if (inGroupStore.length > 0) {
      permittedStores = inGroupStore;
    }
  }

  const validStores = permittedStores.filter((m) => m.dataset && !m.dataset.empty);
  if (validStores.length === 0) {
    await sendPrivateOrHint("⚠️ Siêu thị hiện chưa có dữ liệu báo cáo trên hệ thống. Vui lòng thử lại sau khi Quản lý đồng bộ.");
    return;
  }

  // Gom Gemini API Keys từ các siêu thị thuộc cùng tài khoản quản lý để sinh câu khích lệ / biểu dương hài hước
  const ownerIds = new Set(validStores.map((m) => String(m.info?.nguoiDungId || "")).filter(Boolean));
  const siblingOwnerStores = storeEntries.filter((e) => ownerIds.has(String(e.info?.nguoiDungId || "")));
  const geminiKeys = extractGeminiKeysFromStores([...validStores, ...siblingOwnerStores]);
  const preferredModel = validStores.find((m) => m.dataset?.caiDat?.geminiModel)?.dataset?.caiDat?.geminiModel || "auto";

  const storeEvaluations = validStores.map((m, idx) => {
    const ev = evaluateEmployeeStoreRank(m.dataset, m.employee || employee);
    if (!ev.tenSieuThi) {
      ev.tenSieuThi = String(m.dataset?.tenSieuThi || m.dataset?.donVi || m.info?.tenNhom || `Siêu thị ${idx + 1}`).trim();
    }
    return ev;
  });

  if (parsedCmd.permKey === "sk") {
    const primaryGroupStore = preferredStoreKey
      ? validStores.find((m) => m.storeKey === preferredStoreKey)
      : null;
    const allowGroupSkReply = Boolean(
      chat?.mid &&
        (primaryGroupStore
          ? primaryGroupStore.dataset?.caiDat?.choPhepBaoSucKhoeTrongNhom
          : typeof primaryDataset?.caiDat?.choPhepBaoSucKhoeTrongNhom === "boolean"
            ? primaryDataset.caiDat.choPhepBaoSucKhoeTrongNhom
            : validStores.some((m) => Boolean(m.dataset?.caiDat?.choPhepBaoSucKhoeTrongNhom)))
    );
    const skReplyTarget = allowGroupSkReply ? chat.mid : replyTarget;
    const sendSkResult = allowGroupSkReply
      ? async (text, jpegBuffer = null, imageFilename = "report.jpg") => {
          try {
            if (jpegBuffer) {
              await sendImageToTarget(chat.mid, jpegBuffer, imageFilename);
            }
            if (text) {
              await sendTextToTarget(chat.mid, text);
            }
            return true;
          } catch (err) {
            console.error(`STAFF_GROUP_SK_FAILED=${chat.mid} nv=${employee.maNV}`, err);
            return false;
          }
        }
      : sendPrivateOrHint;

    const cheerText = await generateStaffRankCheerMessage({
      employee,
      storeEntries: validStores,
      storeEvaluations,
      commandKey: "sk",
      geminiKeys,
      preferredModel,
    });

    const renderedItems = [];
    for (let i = 0; i < validStores.length; i++) {
      const m = validStores[i];
      const emp = m.employee || employee;
      const reportKey = `sk_${String(emp.maNV || "").trim().toLowerCase().replace(/[^a-z0-9_-]/g, "")}`;
      let rendered = null;
      try {
        rendered = await renderReportJpeg(reportKey, m.dataset);
      } catch (err) {
        console.error(`STAFF_CMD_RENDER_SK_FAILED=${m.storeKey}:${reportKey}`, err);
      }
      renderedItems.push({ storeEntry: m, evalInfo: storeEvaluations[i], reportKey, rendered });
    }

    const withBuffer = renderedItems.filter((x) => x.rendered?.buffer);
    if (validStores.length === 1) {
      const only = renderedItems[0];
      let sentOk = false;
      if (only.rendered?.buffer) {
        const caption = formatPersonalHealthCaptionText(storeEvaluations, { cheerText });
        sentOk = await sendSkResult(caption, only.rendered.buffer, `${only.reportKey}.jpg`);
        console.log(`STAFF_CMD_SENT_SK=${sourceGroupMid || "DM"} nv=${employee.maNV} to=${skReplyTarget}`);
      } else {
        const fallbackText = formatMultiStorePersonalRevenueText(validStores, { realtimeOnly: false, cheerText });
        sentOk = await sendSkResult(fallbackText);
        console.log(`STAFF_CMD_SENT_SK_TEXT_FALLBACK=${sourceGroupMid || "DM"} nv=${employee.maNV} to=${skReplyTarget}`);
      }
      if (sentOk && isVpsR2UploadConfigured() && typeof vpsApi.vpsRecordSkLookup === "function") {
        vpsApi.vpsRecordSkLookup([{
          nguoiDungId: validStores[0]?.info?.nguoiDungId,
          sieuThiId: validStores[0]?.info?.sieuThiId,
          maNV: employee.maNV,
          hoTen: employee.hoTen,
          nguon: chat ? "vps_group" : "vps_dm",
        }]).catch(() => {});
      }
      if (!allowGroupSkReply && sentOk && chat && replyTarget !== chat.mid) {
        const teaser = buildGroupPrivateSentTeaser(employee.hoTen, { scopeKey: chat.mid });
        await sendGroupTextWithMentions(chat, teaser).catch(() => {});
      }
      return;
    }

    // Đa siêu thị: gửi ảnh sức khỏe của TỪNG siêu thị + tin tổng hợp thứ hạng & lời nhắn hài hước Gemini
    if (withBuffer.length > 0) {
      let anySent = false;
      for (let i = 0; i < withBuffer.length; i++) {
        const item = withBuffer[i];
        const isLast = i === withBuffer.length - 1;
        const textAfter = isLast ? formatPersonalHealthCaptionText(storeEvaluations, { cheerText }) : "";
        const sent = await sendSkResult(textAfter, item.rendered.buffer, `${item.reportKey}_${i + 1}.jpg`);
        if (!sent) break;
        anySent = true;
      }
      if (anySent && isVpsR2UploadConfigured() && typeof vpsApi.vpsRecordSkLookup === "function") {
        vpsApi.vpsRecordSkLookup(
          validStores.map((m) => ({
            nguoiDungId: m?.info?.nguoiDungId,
            sieuThiId: m?.info?.sieuThiId,
            maNV: (m.employee || employee).maNV,
            hoTen: (m.employee || employee).hoTen,
            nguon: chat ? "vps_group" : "vps_dm",
          }))
        ).catch(() => {});
      }
      if (!allowGroupSkReply && anySent && chat && replyTarget !== chat.mid) {
        const teaser = buildGroupPrivateSentTeaser(employee.hoTen, { scopeKey: chat.mid });
        await sendGroupTextWithMentions(chat, teaser).catch(() => {});
      }
      console.log(`STAFF_CMD_SENT_MULTI_SK=${sourceGroupMid || "DM"} nv=${employee.maNV} stores=${validStores.length} images=${withBuffer.length} to=${skReplyTarget}`);
    } else {
      const fallbackText = formatMultiStorePersonalRevenueText(validStores, { realtimeOnly: false, cheerText });
      const sentOk = await sendSkResult(fallbackText);
      if (!allowGroupSkReply && sentOk && chat && replyTarget !== chat.mid) {
        const teaser = buildGroupPrivateSentTeaser(employee.hoTen, { scopeKey: chat.mid });
        await sendGroupTextWithMentions(chat, teaser).catch(() => {});
      }
      console.log(`STAFF_CMD_SENT_MULTI_SK_TEXT_FALLBACK=${sourceGroupMid || "DM"} nv=${employee.maNV} stores=${validStores.length} to=${skReplyTarget}`);
    }
    return;
  }

  if (parsedCmd.permKey === "rt") {
    const cheerText = await generateStaffRankCheerMessage({
      employee,
      storeEntries: validStores,
      storeEvaluations,
      commandKey: "rt",
      geminiKeys,
      preferredModel,
    });
    const text = formatMultiStorePersonalRevenueText(validStores, { realtimeOnly: true, cheerText });
    const sentOk = await sendPrivateOrHint(text);
    if (sentOk && chat && replyTarget !== chat.mid) {
      const teaser = buildGroupPrivateSentTeaser(employee.hoTen, { scopeKey: chat.mid });
      await sendGroupTextWithMentions(chat, teaser).catch(() => {});
    }
    console.log(`STAFF_CMD_SENT_RT=${sourceGroupMid || "DM"} nv=${employee.maNV} stores=${validStores.length} to=${replyTarget}`);
    return;
  }

  if (parsedCmd.permKey === "dt") {
    const cheerText = await generateStaffRankCheerMessage({
      employee,
      storeEntries: validStores,
      storeEvaluations,
      commandKey: "dt",
      geminiKeys,
      preferredModel,
    });
    const text = formatMultiStorePersonalRevenueText(validStores, { realtimeOnly: false, cheerText });
    const sentOk = await sendPrivateOrHint(text);
    if (sentOk && chat && replyTarget !== chat.mid) {
      const teaser = buildGroupPrivateSentTeaser(employee.hoTen, { scopeKey: chat.mid });
      await sendGroupTextWithMentions(chat, teaser).catch(() => {});
    }
    console.log(`STAFF_CMD_SENT_DT=${sourceGroupMid || "DM"} nv=${employee.maNV} stores=${validStores.length} to=${replyTarget}`);
    return;
  }

  // Các lệnh toàn siêu thị (CHỈ chạy khi Admin đã tick chọn cấp quyền trong Quản lý nhân viên)
  if (parsedCmd.scope === "store" && parsedCmd.reportType) {
    const isRankingCmd = parsedCmd.permKey === "nhanvien" || parsedCmd.permKey === "nvrealtime";
    let cheerText = "";
    if (isRankingCmd) {
      cheerText = await generateStaffRankCheerMessage({
        employee,
        storeEntries: validStores,
        storeEvaluations,
        commandKey: parsedCmd.permKey,
        geminiKeys,
        preferredModel,
      });
    }

    let sentCount = 0;
    for (let i = 0; i < validStores.length; i++) {
      const m = validStores[i];
      const ev = storeEvaluations[i];
      let rendered = null;
      try {
        rendered = await renderReportJpeg(parsedCmd.reportType, m.dataset);
      } catch (err) {
        console.error(`STAFF_CMD_RENDER_STORE_FAILED=${m.storeKey}:${parsedCmd.reportType}`, err);
      }
      if (rendered?.buffer) {
        const storePrefix = validStores.length > 1 && ev.tenSieuThi ? `[${ev.tenSieuThi}] ` : "";
        const baseTitle = `${storePrefix}${String(rendered.text || `📊 Báo cáo ${parsedCmd.permKey}`).trim()}`;
        const isLast = i === validStores.length - 1;
        const caption = isRankingCmd
          ? appendPersonalRankCheerToStoreReport(baseTitle, ev, {
              realtime: parsedCmd.permKey === "nvrealtime",
              cheerText: isLast ? cheerText : "",
            })
          : baseTitle;
        const ok = await sendPrivateOrHint(caption, rendered.buffer, `${parsedCmd.reportType}.jpg`);
        if (!ok) break;
        sentCount += 1;
      }
    }

    if (sentCount > 0) {
      console.log(`STAFF_CMD_SENT_STORE=${sourceGroupMid || "DM"} nv=${employee.maNV} perm=${parsedCmd.permKey} stores=${sentCount}`);
    } else {
      await sendPrivateOrHint("⚠️ Hiện chưa dựng được ảnh báo cáo cho lệnh này. Vui lòng thử lại sau.");
    }
  }
}

async function refreshChatsIfNeeded(force = false) {
  const now = Date.now();
  if (!force && cachedChats.length > 0 && now - lastChatsRefreshAt < CHAT_REFRESH_MS) {
    return cachedChats;
  }
  await acceptInvitations();
  cachedChats = await client.fetchJoinedChats();
  lastChatsRefreshAt = now;
  return cachedChats;
}

function sortMessagesOldestFirst(messages) {
  return [...(Array.isArray(messages) ? messages : [])].sort((a, b) => {
    const ta = Number(a?.raw?.createdTime ?? a?.createdTime ?? 0);
    const tb = Number(b?.raw?.createdTime ?? b?.createdTime ?? 0);
    if (ta !== tb) return ta - tb;
    return String(a?.raw?.id ?? a?.id ?? "").localeCompare(String(b?.raw?.id ?? b?.id ?? ""));
  });
}

function resolvePrivateReportTarget(binderMid, sourceGroupMid = "") {
  const mid = String(binderMid || "").trim();
  if (!mid) return "";
  if (botMid && mid === botMid) {
    const channelMid = String(state.selfReportChannel?.mid || "").trim();
    if (!channelMid) return "";
    if (sourceGroupMid && channelMid.toLowerCase() === String(sourceGroupMid).toLowerCase()) {
      return "";
    }
    return channelMid;
  }
  return mid;
}

async function scanChatMessages(chat, reminderConfig, groupStoreInfo, stateChangedRef) {
  const isMonitored = Boolean(reminderConfig?.bat);
  const isLinkedGroup = Boolean(groupStoreInfo || getBinderForGroup(state, chat.mid));
  const hasActiveMentions = isMonitored && state.trackedMentions.some((r) => r && !r.notified && r.groupMid === chat.mid);
  const limit = hasActiveMentions ? 40 : (isMonitored || isLinkedGroup ? 20 : 10);
  const rawMessages = await chat.fetchMessages(limit);
  const messages = sortMessagesOldestFirst(rawMessages);
  if (messages.length === 0) return;

  const existingBinder = getBinderForGroup(state, chat.mid);

  // 0. Lệnh /kenhbaorieng (chỉ chính tài khoản Bot VPS gõ trong 1 nhóm riêng) -> đặt nơi nhận báo cáo chưa trả lời khi tự gắn nhóm bằng chính nick VPS
  for (const message of messages) {
    if (!message.isMyMessage) continue;
    const text = String(message.text || "").trim();
    if (!/^\/?kenhbaorieng$/i.test(text)) continue;
    const msgId = String(message?.raw?.id ?? message?.id ?? "");
    if (msgId && state.selfReportChannel?.messageId === msgId) continue;
    state.selfReportChannel = {
      mid: chat.mid,
      name: chat.name,
      messageId: msgId,
      setAt: Date.now(),
    };
    warnedMissingBinder.clear();
    stateChangedRef.dirty = true;
    await sendTextToTarget(
      chat.mid,
      `✅ Đã đặt "${chat.name}" làm kênh nhận báo cáo riêng cho tài khoản Bot VPS.\nKhi có người bị @tag trong các nhóm khác chưa trả lời, Bot sẽ chỉ báo tại đây.`
    );
    console.log(`SELF_REPORT_CHANNEL=${chat.mid}`);
  }

  // 1. Kiểm tra lệnh /gannhom <6 chữ số> (cho phép cả nick cá nhân lẫn chính nick Bot VPS dùng để gắn nhóm/test)
  for (const message of messages) {
    const text = String(message.text || "").trim();
    const match = text.match(/^\/?gannhom(?:vps)?\s+(\d{6})$/i);
    if (!match) continue;
    const senderMid = String(message.from?.id || message.raw?.from || (message.isMyMessage ? botMid : "")).trim();
    const isSelfBinder = Boolean(message.isMyMessage || (botMid && senderMid === botMid));
    try {
      const { nguoiDungId, oaBound } = await ganNhom(match[1], chat.mid, chat.name);
      if (oaBound && groupStoreInfo) {
        groupStoreInfo.oaLinked = true;
      }
      const getName = senderMid ? await resolveContactNames([senderMid]) : () => "";
      const binderName = senderMid ? getName(senderMid) : "";
      if (senderMid) {
        setBinderForGroup(state, chat.mid, {
          binderMid: senderMid,
          binderName,
          groupName: chat.name,
          nguoiDungId,
          boundAt: Date.now(),
        });
        warnedMissingBinder.delete(chat.mid.toLowerCase());
        stateChangedRef.dirty = true;
      }
      await sendTextToTarget(
        chat.mid,
        oaBound
          ? `✅ Đã gắn nhóm “${chat.name}” thành công cho cả Bot VPS (lịch gửi ảnh & nhắc @tag) và Bot OA (tra cứu lệnh & SK cá nhân).`
          : "Gắn nhóm thành công"
      );
      const dmTarget = resolvePrivateReportTarget(senderMid, chat.mid);
      if (dmTarget && (!/^u/i.test(dmTarget) || (await isLineFriendMid(dmTarget)))) {
        await sendTextToTarget(
          dmTarget,
          `✅ Bạn đã gắn nhóm "${chat.name}" thành công.\nKhi bật nhắc phản hồi trên app DMX, báo cáo người bị @tag chưa trả lời sẽ chỉ gửi riêng tại đây cho bạn (gõ /chuatraloi trong nhóm để xem ngay bất cứ lúc nào).`
        ).catch(() => {});
      }
      console.log(`LINKED_GROUP=${chat.mid} BINDER=${senderMid} SELF=${isSelfBinder}`);
    } catch {
      // Nếu nhóm đã gắn từ trước và chưa có binderMid, nhưng tin /gannhom cũ vẫn còn trong lịch sử gần đây -> tự phục hồi binderMid!
      if (!existingBinder && senderMid && !getBinderForGroup(state, chat.mid)) {
        const getName = await resolveContactNames([senderMid]);
        setBinderForGroup(state, chat.mid, {
          binderMid: senderMid,
          binderName: getName(senderMid),
          groupName: chat.name,
          boundAt: Date.now(),
        });
        stateChangedRef.dirty = true;
        console.log(`RECOVERED_BINDER=${chat.mid} BINDER=${senderMid}`);
      }
    }
  }

  // 1b. Xử lý các lệnh tương tác cá nhân của nhân viên (/sk, /dt, /rt, /myid, /menu, /idnv) trên mọi nhóm đã gắn Bot VPS
  if (isLinkedGroup) {
    if (!state.groupCommandLastSeen) state.groupCommandLastSeen = {};
    const cmdLastSeen = state.groupCommandLastSeen[chat.mid];
    if (!cmdLastSeen) {
      const newest = messages[messages.length - 1];
      state.groupCommandLastSeen[chat.mid] = {
        createdTime: Number(newest?.raw?.createdTime ?? newest?.createdTime ?? Date.now()),
        messageId: String(newest?.raw?.id ?? newest?.id ?? ""),
      };
      stateChangedRef.dirty = true;
    } else {
      let cmdNewestTime = Number(cmdLastSeen.createdTime || 0);
      let cmdNewestId = String(cmdLastSeen.messageId || "");
      for (const message of messages) {
        const msgId = String(message?.raw?.id ?? message?.id ?? "");
        const msgTime = Number(message?.raw?.createdTime ?? message?.createdTime ?? 0);
        const isNewer = msgTime > cmdNewestTime || (msgTime === cmdNewestTime && msgId && msgId !== cmdNewestId);
        if (!isNewer) continue;
        cmdNewestTime = msgTime;
        cmdNewestId = msgId;

        const text = String(message.text || "").trim();
        const funCmd = parseFunGroupCommand(text);
        if (funCmd) {
          if (groupStoreInfo?.oaLinked) continue;
          const senderMid = String(message.from?.id || message.raw?.from || (message.isMyMessage ? botMid : "")).trim();
          if (!senderMid || senderMid === botMid || message.isMyMessage) continue;
          await handleFunGroupCommand({ chat, senderMid, funCmd, groupStoreInfo });
          continue;
        }
        const parsedCmd = parseStaffCommand(text);
        if (!parsedCmd) continue;
        // Phần C: Khi nhóm đã có Bot OA liên kết song song, Bot VPS nhường toàn bộ lệnh tra cứu (sk/dt/rt/menu...) cho Bot OA để không trả trùng; chỉ giữ lại /layid để hỗ trợ Admin lấy ID thành viên nhóm.
        if (groupStoreInfo?.oaLinked && parsedCmd.kind !== "list_member_ids") {
          continue;
        }
        const senderMid = String(message.from?.id || message.raw?.from || (message.isMyMessage ? botMid : "")).trim();
        if (!senderMid) continue;
        await handleStaffInteractiveCommand({ chat, senderMid, parsedCmd, groupStoreInfo });
      }
      if (cmdNewestTime !== cmdLastSeen.createdTime || cmdNewestId !== cmdLastSeen.messageId) {
        state.groupCommandLastSeen[chat.mid] = { createdTime: cmdNewestTime, messageId: cmdNewestId };
        stateChangedRef.dirty = true;
      }
    }
  }

  // 2. Theo dõi ai được @tag & ai đã trả lời (chỉ chạy khi nhóm có bật nhắc phản hồi trong App DMX)
  if (!isMonitored) return;

  const groupKey = chat.mid;
  const lastSeen = state.groupLastSeen[groupKey];

  // Lần đầu tiên thấy nhóm -> đặt mốc tại tin nhắn mới nhất để không báo lại các tag cũ từ mấy ngày trước
  if (!lastSeen) {
    const newest = messages[messages.length - 1];
    state.groupLastSeen[groupKey] = {
      createdTime: Number(newest?.raw?.createdTime ?? newest?.createdTime ?? Date.now()),
      messageId: String(newest?.raw?.id ?? newest?.id ?? ""),
    };
    stateChangedRef.dirty = true;
    return;
  }

  // Quét reaction (like, tim, haha...) trên toàn bộ tin nhắn gần đây (kể cả tin cũ đã đọc ở tick trước)
  if (markMentionRepliesFromReactions(state.trackedMentions, groupKey, messages, botMid)) {
    stateChangedRef.dirty = true;
  }

  let newestTime = Number(lastSeen.createdTime || 0);
  let newestId = String(lastSeen.messageId || "");
  let groupMemberMids = null;

  for (const message of messages) {
    const msgId = String(message?.raw?.id ?? message?.id ?? "");
    const msgTime = Number(message?.raw?.createdTime ?? message?.createdTime ?? 0);
    const isNewer = msgTime > newestTime || (msgTime === newestTime && msgId && msgId !== newestId);
    if (!isNewer) continue;

    newestTime = msgTime;
    newestId = msgId;

    const senderMid = String(message.from?.id || message.raw?.from || (message.isMyMessage ? botMid : "")).trim();
    const text = String(message.text || "").trim();

    // A. Bất kỳ tin nhắn mới nào của thành viên trong nhóm -> tự gạch tên người đó khỏi các tin đang chờ phản hồi
    if (senderMid && !message.isMyMessage) {
      for (const rec of state.trackedMentions) {
        if (rec.notified || rec.groupMid !== groupKey) continue;
        if (msgTime < rec.createdAt) continue;
        if (!rec.targetMids.includes(senderMid)) continue;
        if (!rec.repliedMids.includes(senderMid)) {
          rec.repliedMids.push(senderMid);
          if (rec.targetMids.every((m) => rec.repliedMids.includes(m))) {
            rec.notified = true;
          }
          stateChangedRef.dirty = true;
        }
      }
    }

    // B. Lệnh /chuatraloi -> CHỈ trả tin nhắn riêng cho tài khoản đã gắn nhóm (hoặc kênh /kenhbaorieng nếu gắn bằng nick VPS)
    if (/^\/chuatraloi$/i.test(text)) {
      const binder = getBinderForGroup(state, groupKey);
      if (binder?.binderMid && senderMid === binder.binderMid) {
        const dmTarget = resolvePrivateReportTarget(binder.binderMid, groupKey);
        if (dmTarget) {
          const activeRecs = state.trackedMentions.filter((r) => !r.notified && r.groupMid === groupKey);
          const allMids = activeRecs.flatMap((r) => r.targetMids || []);
          const resolveName = await resolveContactNames(allMids);
          const dm = formatPendingSummaryDM(activeRecs, {
            groupName: chat.name,
            resolveName,
          });
          await sendTextToTarget(dmTarget, dm).catch((err) =>
            console.error(`PENDING_DM_FAILED=${dmTarget}`, err)
          );
        }
      }
      continue;
    }

    // C. Kiểm tra tin nhắn có tag @Tên hoặc @all hay không (kể cả tin do chính bot gửi có @all / @Tên!)
    if (groupMemberMids === null) {
      const members = await getGroupMembers(chat);
      groupMemberMids = members.map((m) => m.mid);
    }
    const extracted = extractIncomingMentions(message, groupMemberMids, botMid);
    if (extracted.targetMids.length > 0) {
      const trackId = `${groupKey}:${extracted.messageId || extracted.createdAt}`;
      const alreadyTracked = state.trackedMentions.some((r) => r.id === trackId);
      if (!alreadyTracked) {
        const midsToResolve = [extracted.senderMid, ...extracted.targetMids].filter(Boolean);
        const resolveName = await resolveContactNames(midsToResolve);
        const targetNames = {};
        for (const mid of extracted.targetMids) {
          targetNames[mid] = resolveName(mid);
        }
        const waitMinutes = Number(reminderConfig.soPhutCho || 30);
        state.trackedMentions.push({
          id: trackId,
          groupMid: groupKey,
          groupName: chat.name,
          messageId: extracted.messageId,
          senderMid: extracted.senderMid,
          senderName: extracted.senderMid === botMid ? "Bot DMX" : resolveName(extracted.senderMid, "Thành viên"),
          text: extracted.text.slice(0, 1000),
          isAll: extracted.isAll,
          targetMids: extracted.targetMids,
          targetNames,
          repliedMids: [],
          createdAt: extracted.createdAt,
          dueAt: extracted.createdAt + waitMinutes * 60_000,
          waitMinutes,
          notified: false,
        });
        stateChangedRef.dirty = true;
        console.log(`TRACKED_MENTION=${trackId} targets=${extracted.targetMids.length} wait=${waitMinutes}m`);
      }
    }
  }

  // Quét lại reaction một lần nữa để tính luôn các cảm xúc đã thả trên tin mới vừa được ghi nhận trong cùng tick
  if (markMentionRepliesFromReactions(state.trackedMentions, groupKey, messages, botMid)) {
    stateChangedRef.dirty = true;
  }

  if (newestTime !== lastSeen.createdTime || newestId !== lastSeen.messageId) {
    state.groupLastSeen[groupKey] = { createdTime: newestTime, messageId: newestId };
    stateChangedRef.dirty = true;
  }
}


const DM_FRESH_INIT_WINDOW_MS = 120_000;

async function scanDirectMessages(groupStoreMap, stateChangedRef) {
  if (typeof base.talk?.getRecentMessagesV2 !== "function") return;
  const uniqueStores = collectKnownStoreInfos(groupStoreMap);
  if (uniqueStores.length === 0) return;

  // Chỉ nạp store chưa có trong dmStaffMidsByStore (lần đầu khởi động); mọi thay đổi dataVer đã tự cập nhật qua syncUpdatedStoresToR2
  // -> 0 lượt đọc D1 khi rảnh, thay vì nạp lại toàn bộ siêu thị mỗi 60 giây!
  let loadedStores = null;
  const ensureLoadedStores = async () => {
    if (loadedStores === null) {
      loadedStores = await loadAllKnownStoreEntries(uniqueStores);
    }
    return loadedStores;
  };

  const candidateUserMids = new Set();
  for (const info of uniqueStores) {
    const key = `${info.nguoiDungId}:${info.sieuThiId}`;
    let entry = dmStaffMidsByStore.get(key);
    if (!entry) {
      const ds = await loadDatasetForStaffCommand(info.nguoiDungId, info.sieuThiId).catch(() => null);
      if (ds) {
        recordDmStaffMidsForStore(key, ds, lastDataVer);
        entry = dmStaffMidsByStore.get(key);
      }
    }
    if (entry?.mids) {
      for (const tok of entry.mids) candidateUserMids.add(tok);
    }
  }

  // Bổ sung các hộp chat riêng 1:1 gần nhất (kể cả nhân viên chưa gắn MID nhưng đã gắn theo Tên LINE)
  if (typeof base.talk?.getMessageBoxCompactWrapUpListV2 === "function") {
    try {
      const wrap = await base.talk.getMessageBoxCompactWrapUpListV2({ start: 0, messageBoxCountLimit: 40 });
      const list = Array.isArray(wrap?.messageBoxWrapUpList) ? wrap.messageBoxWrapUpList : [];
      for (const item of list) {
        const mid = String(item?.messageBox?.id || "").trim();
        if (/^u[0-9a-f]{16,64}$/i.test(mid) && (!botMid || mid !== botMid)) {
          candidateUserMids.add(mid);
        }
      }
    } catch {
      // Không chặn luồng nếu phiên LINE không hỗ trợ wrapUpList
    }
  }

  if (candidateUserMids.size === 0) return;
  if (!state.dmCommandLastSeen) state.dmCommandLastSeen = {};

  for (const userMid of candidateUserMids) {
    let rawMessages = [];
    try {
      rawMessages = await base.talk.getRecentMessagesV2({ messageBoxId: userMid, messagesCount: 6 });
    } catch {
      continue;
    }
    const messages = sortMessagesOldestFirst(rawMessages);
    if (messages.length === 0) continue;

    const lastSeen = state.dmCommandLastSeen[userMid];
    const now = Date.now();
    let newestTime = Number(lastSeen?.createdTime || 0);
    let newestId = String(lastSeen?.messageId || "");

    if (!lastSeen) {
      const cutoff = now - DM_FRESH_INIT_WINDOW_MS;
      const older = messages.filter((m) => Number(m?.raw?.createdTime ?? m?.createdTime ?? 0) < cutoff);
      const anchor = older.length > 0 ? older[older.length - 1] : null;
      if (anchor) {
        newestTime = Number(anchor?.raw?.createdTime ?? anchor?.createdTime ?? 0);
        newestId = String(anchor?.raw?.id ?? anchor?.id ?? "");
      } else {
        newestTime = cutoff - 1;
        newestId = "";
      }
      state.dmCommandLastSeen[userMid] = { createdTime: newestTime, messageId: newestId };
      stateChangedRef.dirty = true;
    }

    let updated = false;
    for (const message of messages) {
      const msgId = String(message?.raw?.id ?? message?.id ?? "");
      const msgTime = Number(message?.raw?.createdTime ?? message?.createdTime ?? 0);
      const isNewer = msgTime > newestTime || (msgTime === newestTime && msgId && msgId !== newestId);
      if (!isNewer) continue;
      newestTime = msgTime;
      newestId = msgId;
      updated = true;

      const senderMid = String(message?.from?.id || message?.raw?.from || message?.from || "").trim();
      if (!senderMid || senderMid === botMid || message?.isMyMessage) continue;

      const text = String(message?.text ?? message?.raw?.text ?? "").trim();
      const funCmd = parseFunGroupCommand(text);
      if (funCmd) {
        const allStores = await ensureLoadedStores();
        await handleFunGroupCommand({
          chat: null,
          senderMid,
          funCmd,
          groupStoreInfo: allStores[0]?.info || null,
          allLoadedStores: allStores,
        });
        continue;
      }
      const parsedCmd = parseStaffCommand(text, { allowNoSlash: true });
      if (!parsedCmd) continue;
      if (parsedCmd.kind === "list_member_ids") parsedCmd.kind = "admin_only";

      const allStores = await ensureLoadedStores();
      await handleStaffInteractiveCommand({
        chat: null,
        senderMid,
        parsedCmd,
        groupStoreInfo: allStores[0]?.info || null,
        allLoadedStores: allStores,
      });
    }

    if (updated) {
      state.dmCommandLastSeen[userMid] = { createdTime: newestTime, messageId: newestId };
      stateChangedRef.dirty = true;
    }
  }
}

async function processDueMentionReports(chatByMid, stateChangedRef) {
  const now = Date.now();
  for (const rec of state.trackedMentions) {
    if (rec.notified) continue;
    if (now < Number(rec.dueAt || 0)) continue;

    const repliedSet = new Set(rec.repliedMids || []);
    const missingMids = (rec.targetMids || []).filter((mid) => !repliedSet.has(mid));
    if (missingMids.length === 0) {
      rec.notified = true;
      stateChangedRef.dirty = true;
      continue;
    }

    const binder = getBinderForGroup(state, rec.groupMid);
    const dmTarget = resolvePrivateReportTarget(binder?.binderMid, rec.groupMid);
    if (!dmTarget) {
      const warnKey = String(rec.groupMid || "").toLowerCase();
      if (!warnedMissingBinder.has(warnKey)) {
        warnedMissingBinder.add(warnKey);
        const hint = binder?.binderMid === botMid
          ? "Tạo 1 nhóm riêng chỉ có mình bạn rồi gõ /kenhbaorieng để nhận báo cáo riêng cho nick Bot VPS"
          : "Gửi lại /gannhom <mã> trong nhóm để xác định tài khoản nhận báo riêng";
        console.warn(`MENTION_NO_BINDER=${rec.groupMid} (${hint})`);
      }
      continue;
    }

    const resolveName = await resolveContactNames([rec.senderMid, ...missingMids].filter(Boolean));
    const missingNames = missingMids.map((mid) => resolveName(mid, rec.targetNames?.[mid]));
    const chat = chatByMid.get(String(rec.groupMid || "").toLowerCase());
    const dmText = formatUnrepliedPrivateReport(rec, {
      groupName: chat?.name || rec.groupName,
      senderName: rec.senderName || resolveName(rec.senderMid, "Thành viên"),
      missingNames,
    });

    try {
      await sendTextToTarget(dmTarget, dmText);
      rec.notified = true;
      stateChangedRef.dirty = true;
      console.log(`MENTION_DM_SENT=${rec.id} to=${dmTarget} missing=${missingNames.length}`);
    } catch (error) {
      console.error(`MENTION_DM_FAILED=${rec.id} to=${dmTarget}`, error);
    }
  }
}

async function runSingleTick() {
  tickCount += 1;
  const stateChangedRef = { dirty: false };

  const chats = await refreshChatsIfNeeded(tickCount === 1);
  const wantR2Sync = DAEMON_MODE && isVpsR2UploadConfigured();
  // Không reset lastDataVer = 0 nữa! Chỉ xếp hàng thử lại riêng những siêu thị đã hết hạn backoff (dùng danh sách cached)
  if (wantR2Sync && lastR2Candidates && pendingR2Candidates === null && r2StoreRetryState.size > 0) {
    const nowMs = Date.now();
    let hasDueRetry = false;
    for (const info of r2StoreRetryState.values()) {
      if (nowMs >= info.nextRetryAt) {
        hasDueRetry = true;
        break;
      }
    }
    if (hasDueRetry) {
      pendingR2Candidates = lastR2Candidates;
    }
  }

  let usedCombinedPoll = false;
  if (typeof vpsApi.vpsPollState === "function") {
    usedCombinedPoll = true;
    const poll = await vpsApi.vpsPollState({
      dataVer: lastDataVer,
      schedVer: lastSchedVer,
      includeData: wantR2Sync,
    });
    if (poll.schedChanged) {
      cachedSchedules = poll.schedules || [];
      cachedReminders = poll.reminders || [];
      cachedGroups = poll.groups || [];
      if (Array.isArray(poll.stores)) cachedStores = poll.stores;
      lastSchedVer = poll.schedVer;
    }
    if (Array.isArray(poll.candidates) && poll.candidates.length > 0) {
      cachedStores = poll.candidates.map((c) => ({
        nguoi_dung_id: c.nguoi_dung_id,
        sieu_thi_id: c.id,
        ma_sieu_thi: c.ma_sieu_thi,
        ten_sieu_thi: c.ten_sieu_thi,
      }));
    }
    if (poll.dataChanged && wantR2Sync) {
      lastDataVer = poll.dataVer;
      lastR2Candidates = Array.isArray(poll.candidates) ? poll.candidates : [];
      pendingR2Candidates = lastR2Candidates;
      commandDatasetCache.clear();
    } else if (poll.dataVer > 0 && poll.dataVer !== lastDataVer) {
      lastDataVer = poll.dataVer;
      commandDatasetCache.clear();
    }
  } else {
    const fetched = await vpsFetchSchedulesAndReminders();
    cachedSchedules = fetched.schedules;
    cachedReminders = fetched.reminders;
    cachedGroups = fetched.groups || [];
    cachedStores = fetched.stores || [];
  }

  const allSchedules = cachedSchedules;
  const reminderConfigs = buildCauHinhNhacMap(cachedReminders);
  const groupStoreMap = buildGroupStoreMap(cachedGroups, allSchedules);
  currentGroupStoreMap = groupStoreMap;
  const chatByMid = new Map(chats.map((chat) => [chat.mid.toLowerCase(), chat]));

  // 1. Quét tin nhắn mọi nhóm mỗi 10s để nhận /gannhom, lệnh cá nhân nhân viên (/sk, /dt, /rt, /myid), /chuatraloi và theo dõi @tag tức thì
  for (const chat of chats) {
    const groupKeyLower = chat.mid.toLowerCase();
    const cfg = reminderConfigs.get(groupKeyLower);
    const groupStoreInfo = groupStoreMap.get(groupKeyLower) || null;
    // Tự động ghép Bot VPS cho nhóm CŨ đã gắn Bot OA từ trước (không cần gắn lại, không làm xáo trộn)
    if (
      !groupStoreInfo &&
      isVpsLineGroupId(chat.mid) &&
      String(chat.name || "").trim() &&
      typeof vpsApi.vpsAutoPairGroup === "function"
    ) {
      const lastTry = autoPairAttemptedAt.get(groupKeyLower) || 0;
      if (Date.now() - lastTry >= AUTO_PAIR_RETRY_MS) {
        autoPairAttemptedAt.set(groupKeyLower, Date.now());
        const pairRes = await vpsApi.vpsAutoPairGroup({ lineGroupId: chat.mid, tenNhom: chat.name }).catch(() => null);
        if (pairRes?.paired) {
          autoPairAttemptedAt.delete(groupKeyLower);
          console.log(`AUTO_PAIRED_VPS_GROUP=${chat.mid} name=${chat.name}`);
        }
      }
    }
    try {
      await scanChatMessages(chat, cfg, groupStoreInfo, stateChangedRef);
      warnedEmptyMessageBox.delete(chat.mid);
    } catch (error) {
      const msg = String(error?.message || error || "");
      if (/Message box not found/i.test(msg)) {
        if (!warnedEmptyMessageBox.has(chat.mid)) {
          warnedEmptyMessageBox.add(chat.mid);
          console.warn(`GROUP_SCAN_EMPTY_BOX=${chat.mid} (nhóm chưa có tin nhắn)`);
        }
      } else {
        console.error(`GROUP_SCAN_FAILED=${chat.mid}`, error);
      }
    }
  }

  // 1b. Quét tin nhắn riêng 1:1 gửi trực tiếp cho Bot VPS từ nhân viên
  try {
    await scanDirectMessages(groupStoreMap, stateChangedRef);
  } catch (error) {
    console.error("DM_SCAN_FAILED", error);
  }

  // 0. Xử lý các job quét ảnh Gemini đang chờ trên hàng đợi VPS (nếu có)
  try {
    const scannerMod = await loadGeminiScannerMod();
    if (scannerMod?.processNextVpsScanJob) {
      await scannerMod.processNextVpsScanJob();
    }
  } catch (err) {
    console.error("VPS_SCAN_JOB_TICK_ERROR:", err?.message || err);
  }

  // 0b. Xử lý các job Báo cáo AI (Thư ký Điều hành & Bản tin Sáng 07:30) trên hàng đợi VPS
  try {
    const aiReportsMod = await loadAiReportsMod();
    if (aiReportsMod?.processNextVpsAiReportJob) {
      await aiReportsMod.processNextVpsAiReportJob();
    }
  } catch (err) {
    console.error("VPS_AI_REPORT_TICK_ERROR:", err?.message || err);
  }

  // 2. Gửi báo cáo riêng (DM) cho tài khoản gắn nhóm đối với các tin @tag đã quá hạn chưa có người trả lời
  await processDueMentionReports(chatByMid, stateChangedRef);

  // 3. Kiểm tra & gửi các lịch hẹn báo cáo ảnh (dựng trực tiếp trên VPS!) hoặc văn bản (hỗ trợ @all & @Tên)
  const dueList = locLichDenHan(allSchedules);
  if (!Array.isArray(dueList) || dueList.length === 0) {
    if (!DAEMON_MODE) console.log("NO_DUE_REPORTS");
  } else {
    const datasetCache = new Map();
    for (const schedule of dueList) {
      try {
        if (!await stillActive(schedule.id)) continue;
        const groupKey = String(schedule.line_group_id || "").toLowerCase();
        let chat = chatByMid.get(groupKey);
        if (!chat) {
          const freshChats = await refreshChatsIfNeeded(true);
          for (const c of freshChats) chatByMid.set(c.mid.toLowerCase(), c);
          chat = chatByMid.get(groupKey);
        }
        const relation = Array.isArray(schedule.dmx_line_nhom)
          ? schedule.dmx_line_nhom[0]
          : schedule.dmx_line_nhom;
        const savedGroupName = String(relation?.ten_nhom || "").trim();
        if (!chat) throw new Error(`Tài khoản BOT chưa ở trong nhóm "${savedGroupName || schedule.line_group_id}"`);

        let success = true;
        for (const rawType of schedule.cac_noi_dung || []) {
          if (!await stillActive(schedule.id)) { success = false; break; }
          if (schedule.kieu_gui === "text") {
            const customText = customTextContent(rawType);
            if (customText && customText.trim() === TONG_QUAN_DAU_CA_TOKEN) {
              const storeCacheKey = `${schedule.nguoi_dung_id}:${schedule.sieu_thi_id}`;
              let dataset = datasetCache.get(storeCacheKey);
              if (!dataset) {
                dataset = await loadStoreDataset(schedule.nguoi_dung_id, schedule.sieu_thi_id);
                datasetCache.set(storeCacheKey, dataset);
              }
              const reportText = buildTongQuanDauCaText(dataset);
              await sendGroupTextWithMentions(chat, reportText);
            } else if (customText && customText.trim()) {
              await sendGroupTextWithMentions(chat, customText);
            }
            continue;
          }

          const type = normalizeReportType(reportType(rawType));
          const storeCacheKey = `${schedule.nguoi_dung_id}:${schedule.sieu_thi_id}`;
          let dataset = datasetCache.get(storeCacheKey);
          if (!dataset) {
            dataset = await loadStoreDataset(schedule.nguoi_dung_id, schedule.sieu_thi_id);
            datasetCache.set(storeCacheKey, dataset);
          }
          if (dataset.empty) {
            throw new Error("Chưa có dữ liệu DMX trên Cloudflare D1 để dựng ảnh báo cáo trên VPS.");
          }

          if (type === "cac_event_dang_chay" || type === "cac_nhom_theo_doi") {
            const multiList = await renderMultiReportJpegs(type, dataset);
            for (const rendered of multiList) {
              if (!await stillActive(schedule.id)) { success = false; break; }
              const itemType = rendered.reportType;
              const itemVer = [itemType, rendered.date, buildDatasetFingerprint(dataset)].join("|");
              const canGuiItem = await kiemTraAnhMoi(
                schedule.line_group_id,
                schedule.nguoi_dung_id,
                schedule.sieu_thi_id,
                itemType,
                itemVer
              );
              if (!canGuiItem) continue;
              const imageBlob = new Blob([rendered.buffer], { type: "image/jpeg" });
              try {
                await base.obs.uploadMediaByE2EE({
                  data: imageBlob, oType: "image", to: chat.mid, filename: `${itemType}.jpg`,
                });
              } catch (error) {
                if (error?.data?.code !== "E2EE_RETRY_PLAIN") throw error;
                await base.obs.uploadObjTalk(chat.mid, "image", imageBlob, undefined, `${itemType}.jpg`);
              }
              await danhDauAnhDaGui(
                schedule.line_group_id,
                schedule.nguoi_dung_id,
                schedule.sieu_thi_id,
                itemType,
                itemVer
              );
            }
            continue;
          }

          const version = [type, dataset.ngay, buildDatasetFingerprint(dataset)].join("|");
          const canGui = await kiemTraAnhMoi(
            schedule.line_group_id,
            schedule.nguoi_dung_id,
            schedule.sieu_thi_id,
            type,
            version
          );
          if (!canGui) continue;

          const rendered = await renderReportJpeg(type, dataset);
          if (!rendered?.buffer) {
            throw new Error(`Không dựng được ảnh báo cáo loại "${type}" trên VPS.`);
          }

          const imageBlob = new Blob([rendered.buffer], { type: "image/jpeg" });
          try {
            await base.obs.uploadMediaByE2EE({
              data: imageBlob, oType: "image", to: chat.mid, filename: `${type}.jpg`,
            });
          } catch (error) {
            if (error?.data?.code !== "E2EE_RETRY_PLAIN") throw error;
            await base.obs.uploadObjTalk(chat.mid, "image", imageBlob, undefined, `${type}.jpg`);
          }

          await danhDauAnhDaGui(
            schedule.line_group_id,
            schedule.nguoi_dung_id,
            schedule.sieu_thi_id,
            type,
            version
          );

          // Đồng bộ luôn bản ảnh mới nhất lên R2 cho Bot OA (không làm chậm luồng gửi nếu lỗi mạng tạm)
          if (isVpsR2UploadConfigured()) {
            uploadRenderedImageToR2({
              userId: schedule.nguoi_dung_id,
              sieuThiId: schedule.sieu_thi_id,
              loai: rendered.reportType,
              ngay: rendered.date,
              jpegBuffer: rendered.buffer,
            }).catch((err) => console.error(`R2_MIRROR_FAILED=${type}`, err));
          }

          const title = String(rendered.text || "").trim();
          if (title) await sendGroupTextWithMentions(chat, title);
          console.log(`VPS_RENDERED_AND_SENT=${schedule.id} type=${type} bytes=${rendered.buffer.length}`);
        }
        if (success) {
          await mark(schedule.id);
          schedule.lan_gui_cuoi = new Date().toISOString();
        }
        console.log(`SENT_SCHEDULE=${schedule.id}`);
      } catch (error) {
        console.error(`SCHEDULE_FAILED=${schedule.id}`, error);
      }
    }
  }

  // 3b. Quẻ mở hàng đầu ca sáng (08:15-09:30) & chiều (13:30-14:30) cho nhóm — chỉ chạy ở chế độ daemon, chỉ dữ liệu tập thể, 100% bảo mật
  if (DAEMON_MODE || process.env.DMX_ENABLE_SHIFT_FORTUNE === "1") {
    try {
      await checkAndSendShiftOpeningFortunes(groupStoreMap, chatByMid, stateChangedRef);
    } catch (err) {
      console.warn("VPS_SHIFT_FORTUNE_TICK_ERROR", err?.message || err);
    }
  }

  // 4. Tự động dựng & cập nhật ảnh mới nhất lên Cloudflare R2 cho Bot OA (chỉ chạy khi data_ver đổi -> 0 tốn D1 read lúc rảnh)
  if (wantR2Sync) {
    if (usedCombinedPoll) {
      if (pendingR2Candidates !== null) {
        drainR2SyncQueue().catch((err) => console.error("R2_SYNC_UNCAUGHT", err));
      }
    } else if (!r2SyncInFlight) {
      r2SyncInFlight = true;
      syncUpdatedStoresToR2()
        .catch((err) => console.error("R2_SYNC_UNCAUGHT", err))
        .finally(() => {
          r2SyncInFlight = false;
        });
    }
  }

  if (stateChangedRef.dirty) {
    await saveBotState(state).catch((err) => console.error("STATE_SAVE_FAILED", err));
  }
}

if (!DAEMON_MODE) {
  await runSingleTick();
  process.exit(0);
}

console.log(`DMX_LINE_DAEMON_STARTED intervalMs=${POLL_INTERVAL_MS}`);
let stopping = false;
let consecutiveErrors = 0;

function handleShutdown(signal) {
  console.log(`DMX_LINE_DAEMON_STOPPING signal=${signal}`);
  stopping = true;
}
process.on("SIGINT", handleShutdown);
process.on("SIGTERM", handleShutdown);

while (!stopping) {
  const startedAt = Date.now();
  try {
    await runSingleTick();
    consecutiveErrors = 0;
  } catch (error) {
    consecutiveErrors += 1;
    console.error(`DAEMON_TICK_ERROR count=${consecutiveErrors}`, error);
    if (consecutiveErrors >= 5) {
      await saveBotState(state).catch(() => {});
      console.error("DAEMON_FATAL_EXIT too many consecutive errors — systemd will restart cleanly.");
      process.exit(1);
    }
  }
  const elapsed = Date.now() - startedAt;
  const delay = Math.max(MIN_POLL_MS > 1_000 ? 1_000 : MIN_POLL_MS, POLL_INTERVAL_MS - elapsed);
  if (MAX_TICKS > 0 && tickCount >= MAX_TICKS) {
    break;
  }
  if (!stopping) {
    await new Promise((resolve) => setTimeout(resolve, delay));
  }
}

await saveBotState(state).catch(() => {});
process.exit(0);
