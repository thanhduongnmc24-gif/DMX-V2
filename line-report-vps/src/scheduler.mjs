import { createHash } from "node:crypto";
import {
  isVpsR2UploadConfigured,
  sbRest,
  uploadRenderedImageToR2,
} from "./api.mjs";
import { createLineClient } from "./client.mjs";
import {
  buildMentionPayload,
  extractIncomingMentions,
  formatPendingSummaryDM,
  formatUnrepliedPrivateReport,
} from "./mentions.mjs";
import {
  CORE_REPORT_TYPES,
  listEmployeeHealthTypes,
  mergeMonthDataset,
  normalizeReportType,
  renderReportJpeg,
} from "./renderer.mjs";
import {
  getBinderForGroup,
  loadBotState,
  saveBotState,
  setBinderForGroup,
} from "./state-store.mjs";

const CUSTOM_TEXT_PREFIX = "dmx_text_v1:";
const ALLOWED_IMAGE_HOST_SUFFIXES = [
  ".supabase.co",
  ".workers.dev",
  ".googleusercontent.com",
  "drive.google.com",
  "i.ibb.co",
];

const DAEMON_MODE = process.argv.includes("--daemon") || process.env.DMX_DAEMON === "1";
const POLL_INTERVAL_MS = Math.max(5_000, Number(process.env.DMX_POLL_INTERVAL_MS || 10_000) || 10_000);
const CHAT_REFRESH_MS = Math.max(30_000, Number(process.env.DMX_CHAT_REFRESH_MS || 60_000) || 60_000);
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
  const data = await sbRest("dmx_line_lich_gui", {
    query: {
      select: "id,dmx_line_nhom!inner(dang_hoat_dong)",
      id: `eq.${id}`,
      dang_hoat_dong: "eq.true",
      "dmx_line_nhom.dang_hoat_dong": "eq.true",
    },
    single: true,
  });
  return Boolean(data?.id);
}

async function mark(id) {
  await sbRest("dmx_line_lich_gui", {
    method: "PATCH",
    query: { id: `eq.${id}` },
    body: { lan_gui_cuoi: new Date().toISOString() },
  });
}

async function ganNhom(ma, lineGroupId, tenNhom) {
  const maGan = await sbRest("dmx_line_ma_gan_nhom", {
    query: {
      select: "nguoi_dung_id",
      ma_hash: `eq.${bamMa(ma)}`,
      het_han: `gt.${new Date().toISOString()}`,
    },
    single: true,
  });
  if (!maGan?.nguoi_dung_id) throw new Error("Mã gắn nhóm không đúng hoặc đã hết hạn.");
  await sbRest("dmx_line_nhom", {
    method: "POST",
    query: { on_conflict: "line_group_id,nguoi_dung_id" },
    prefer: "resolution=merge-duplicates",
    body: {
      line_group_id: lineGroupId,
      nguoi_dung_id: maGan.nguoi_dung_id,
      ten_nhom: String(tenNhom || "Nhóm LINE").slice(0, 120),
      dang_hoat_dong: true,
      ngay_cap_nhat: new Date().toISOString(),
    },
  });
  await sbRest("dmx_line_ma_gan_nhom", {
    method: "DELETE",
    query: { ma_hash: `eq.${bamMa(ma)}` },
  });
  return { nguoiDungId: String(maGan.nguoi_dung_id) };
}

async function layLichDenHan() {
  const { thu, gio, ngay } = layGioVietNam();
  const data = await sbRest("dmx_line_lich_gui", {
    query: {
      select: "id,line_group_id,nguoi_dung_id,sieu_thi_id,gio,cac_thu,cac_noi_dung,kieu_gui,lan_gui_cuoi,dmx_line_nhom!inner(dang_hoat_dong,ten_nhom)",
      dang_hoat_dong: "eq.true",
      "dmx_line_nhom.dang_hoat_dong": "eq.true",
      cac_thu: `cs.{${thu}}`,
    },
  });
  const phutHienTai = soPhut(gio);
  return (data || []).filter((item) => {
    if (!isVpsLineGroupId(item.line_group_id)) return false;
    if (soPhut(item.gio) > phutHienTai) return false;
    return !item.lan_gui_cuoi || ngayVietNam(item.lan_gui_cuoi) !== ngay;
  });
}

/**
 * Đọc cấu hình nhắc phản hồi (bật/tắt & số phút chờ) từ bảng dmx_line_cau_hinh_nhac trên Supabase.
 */
async function layCauHinhNhacMap() {
  const map = new Map();
  try {
    const rows = await sbRest("dmx_line_cau_hinh_nhac", {
      query: {
        select: "line_group_id,bat_nhac_phan_hoi,so_phut_cho",
        bat_nhac_phan_hoi: "eq.true",
      },
    });
    for (const r of Array.isArray(rows) ? rows : []) {
      const rawGid = String(r?.line_group_id || "").trim();
      if (!isVpsLineGroupId(rawGid)) continue;
      map.set(rawGid.toLowerCase(), {
        bat: Boolean(r.bat_nhac_phan_hoi),
        soPhutCho: Math.max(1, Math.min(1440, Number(r.so_phut_cho || 30))),
      });
    }
  } catch {
    // Không làm gián đoạn luồng gửi lịch nếu chưa có cấu hình nhắc
  }
  return map;
}

async function kiemTraAnhMoi(lineGroupId, nguoiDungId, sieuThiId, loai, phienBanAnh) {
  const data = await sbRest("dmx_line_anh_da_gui", {
    query: {
      select: "phien_ban_anh,ngay_gui",
      line_group_id: `eq.${lineGroupId}`,
      nguoi_dung_id: `eq.${nguoiDungId}`,
      sieu_thi_id: `eq.${sieuThiId}`,
      loai: `eq.${loai}`,
    },
    single: true,
  });
  const ngayHienTai = layGioVietNam().ngay;
  const daGuiHomNay = Boolean(data?.ngay_gui) && ngayVietNam(data.ngay_gui) === ngayHienTai;
  return !(daGuiHomNay && data?.phien_ban_anh === phienBanAnh);
}

async function danhDauAnhDaGui(lineGroupId, nguoiDungId, sieuThiId, loai, phienBanAnh) {
  await sbRest("dmx_line_anh_da_gui", {
    method: "POST",
    query: { on_conflict: "line_group_id,nguoi_dung_id,sieu_thi_id,loai" },
    prefer: "resolution=merge-duplicates",
    body: {
      line_group_id: lineGroupId,
      nguoi_dung_id: nguoiDungId,
      sieu_thi_id: sieuThiId,
      loai,
      phien_ban_anh: phienBanAnh,
      ngay_gui: new Date().toISOString(),
    },
  });
}

async function loadStoreDataset(userId, sieuThiId) {
  const [storeRow, dayRows] = await Promise.all([
    sbRest("dmx_sieu_thi", {
      query: {
        select: "id,nguoi_dung_id,ma_sieu_thi,ten_sieu_thi,cai_dat,ngay_cap_nhat",
        id: `eq.${sieuThiId}`,
        nguoi_dung_id: `eq.${userId}`,
        limit: "1",
      },
      single: true,
    }).catch(() => null),
    sbRest("dmx_du_lieu_ngay", {
      query: {
        select: "ngay,du_lieu,ngay_cap_nhat",
        nguoi_dung_id: `eq.${userId}`,
        sieu_thi_id: `eq.${sieuThiId}`,
        order: "ngay.desc",
        limit: "31",
      },
    }),
  ]);
  const todayVN = layGioVietNam().ngay;
  const dataset = mergeMonthDataset(dayRows, storeRow || {}, {
    targetMonth: todayVN.slice(0, 7),
    fallbackDate: todayVN,
  });
  dataset.storeUpdatedAt = String(storeRow?.ngay_cap_nhat || "");
  return dataset;
}

const RENDERER_VERSION = "v5";
const R2_UPLOAD_CONCURRENCY = 4;

function buildDatasetFingerprint(dataset) {
  if (!dataset || dataset.empty) return "";
  return createHash("sha256")
    .update(
      JSON.stringify({
        rv: RENDERER_VERSION,
        ngay: dataset.ngay,
        updatedAt: dataset.updatedAt,
        storeUpdatedAt: dataset.storeUpdatedAt || "",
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

async function renderAndUploadBatch(types, { userId, sieuThiId, storeKey, dataset }) {
  let uploaded = 0;
  for (let i = 0; i < types.length; i += R2_UPLOAD_CONCURRENCY) {
    const chunk = types.slice(i, i + R2_UPLOAD_CONCURRENCY);
    const renderedItems = [];
    // Dựng tuần tự theo lô nhỏ để tránh tăng đột biến RAM, sau đó tải R2 song song
    for (const loai of chunk) {
      try {
        const rendered = await renderReportJpeg(loai, dataset);
        if (rendered?.buffer) renderedItems.push(rendered);
      } catch (err) {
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
        console.error(`R2_RENDER_UPLOAD_FAILED=${storeKey}:${renderedItems[idx]?.reportType}`, res.reason);
      }
    });
  }
  return uploaded;
}

/**
 * Tự động phát hiện siêu thị vừa có dữ liệu mới trên Supabase -> dựng toàn bộ 7 ảnh báo cáo + ảnh từng NV
 * ngay trên VPS và đẩy lên Cloudflare R2 để Bot OA trả lời lệnh luôn có ảnh mới nhất (không cần app upload).
 * Chạy bất đồng bộ nền mỗi 10s (single-flight), ưu tiên siêu thị vừa quét gần nhất & dựng 7 ảnh chính trước
 * để Bot OA nhận ảnh mới chỉ sau ~5-15 giây thay vì chờ 60-80 giây.
 */
async function syncUpdatedStoresToR2({ fullSweep = false } = {}) {
  if (!isVpsR2UploadConfigured() || r2SyncInFlight) return;
  r2SyncInFlight = true;
  try {
    let stores;
    let recentDays;
    try {
      [stores, recentDays] = await Promise.all([
        sbRest("dmx_sieu_thi", {
          query: {
            select: "id,nguoi_dung_id,ma_sieu_thi,ten_sieu_thi,ngay_cap_nhat",
            order: "ngay_cap_nhat.desc",
            limit: "100",
          },
        }),
        sbRest("dmx_du_lieu_ngay", {
          query: {
            select: "nguoi_dung_id,sieu_thi_id,ngay,ngay_cap_nhat",
            order: "ngay_cap_nhat.desc",
            limit: "60",
          },
        }),
      ]);
    } catch (error) {
      console.error("R2_SYNC_STORES_FAILED", error);
      return;
    }
    if (!Array.isArray(stores) || stores.length === 0) return;

    const latestDayByStore = new Map();
    for (const row of Array.isArray(recentDays) ? recentDays : []) {
      const uid = String(row?.nguoi_dung_id || "").trim();
      const sid = String(row?.sieu_thi_id || "").trim();
      if (!uid || !sid || !row?.ngay) continue;
      const key = `${uid}:${sid}`;
      if (!latestDayByStore.has(key)) {
        latestDayByStore.set(key, {
          ngay: String(row.ngay),
          ngay_cap_nhat: String(row.ngay_cap_nhat || ""),
        });
      }
    }

    const candidates = [];
    for (const store of stores) {
      const userId = String(store?.nguoi_dung_id || "").trim();
      const sieuThiId = String(store?.id || "").trim();
      if (!userId || !sieuThiId) continue;
      const storeKey = `${userId}:${sieuThiId}`;

      let latestDay = latestDayByStore.get(storeKey) || null;
      if (!latestDay && fullSweep) {
        try {
          latestDay = await sbRest("dmx_du_lieu_ngay", {
            query: {
              select: "ngay,ngay_cap_nhat",
              nguoi_dung_id: `eq.${userId}`,
              sieu_thi_id: `eq.${sieuThiId}`,
              order: "ngay_cap_nhat.desc",
              limit: "1",
            },
            single: true,
          });
        } catch (error) {
          console.error(`R2_SYNC_LATEST_DAY_ERROR=${storeKey}`, error);
          continue;
        }
      }
      if (!latestDay?.ngay) continue;

      const quickStamp = `${RENDERER_VERSION}|${latestDay.ngay}|${latestDay.ngay_cap_nhat || ""}|${store.ngay_cap_nhat || ""}`;
      if (state.renderedVersions?.[storeKey] === quickStamp) continue;

      const priorityTs = Math.max(
        Date.parse(latestDay.ngay_cap_nhat || "") || 0,
        Date.parse(store.ngay_cap_nhat || "") || 0
      );
      candidates.push({ userId, sieuThiId, storeKey, quickStamp, priorityTs });
    }

    if (candidates.length === 0) return;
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

    for (const item of candidates) {
      const { userId, sieuThiId, storeKey, quickStamp } = item;
      try {
        const dataset = await loadStoreDataset(userId, sieuThiId);
        if (dataset.empty) continue;

        const skTypes = listEmployeeHealthTypes(dataset);
        const total = coreTypes.length + skTypes.length;
        const uploadedCore = await renderAndUploadBatch(coreTypes, { userId, sieuThiId, storeKey, dataset });
        const uploadedSk = await renderAndUploadBatch(skTypes, { userId, sieuThiId, storeKey, dataset });
        const uploaded = uploadedCore + uploadedSk;

        if (uploaded > 0) {
          if (!state.renderedVersions) state.renderedVersions = {};
          state.renderedVersions[storeKey] = quickStamp;
          await saveBotState(state).catch(() => {});
          console.log(`VPS_RENDER_SYNCED_R2=${storeKey} count=${uploaded}/${total} ngay=${dataset.ngay}`);
        }
      } catch (error) {
        console.error(`R2_SYNC_STORE_ERROR=${storeKey}`, error);
      }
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

async function acceptInvitations() {
  const all = await base.talk.getAllChatMids({
    request: { withMemberChats: true, withInvitedChats: true },
    syncReason: "INTERNAL",
  });
  for (const chatMid of all.invitedChatMids || []) {
    await base.talk.acceptChatInvitation({
      request: { reqSeq: await base.getReqseq(), chatMid },
    });
    console.log(`ACCEPTED_GROUP=${chatMid}`);
  }
}

// ============================================================================
// VÒNG LẶP XỬ LÝ: QUÉT NHÓM (GẮN NHÓM + THEO DÕI @TAG) + GỬI LỊCH + BÁO RIÊNG
// ============================================================================

const state = await loadBotState();
let cachedChats = [];
let lastChatsRefreshAt = 0;
let tickCount = 0;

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

async function scanChatMessages(chat, reminderConfig, stateChangedRef) {
  const isMonitored = Boolean(reminderConfig?.bat);
  const limit = isMonitored ? 20 : 10;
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
      const { nguoiDungId } = await ganNhom(match[1], chat.mid, chat.name);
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
      await sendTextToTarget(chat.mid, "Gắn nhóm thành công");
      const dmTarget = resolvePrivateReportTarget(senderMid, chat.mid);
      if (dmTarget) {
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

  if (newestTime !== lastSeen.createdTime || newestId !== lastSeen.messageId) {
    state.groupLastSeen[groupKey] = { createdTime: newestTime, messageId: newestId };
    stateChangedRef.dirty = true;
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
  const reminderConfigs = await layCauHinhNhacMap();
  const chatByMid = new Map(chats.map((chat) => [chat.mid.toLowerCase(), chat]));

  // 1. Quét tin nhắn mọi nhóm mỗi 10s để nhận /gannhom, /chuatraloi và theo dõi @tag tức thì
  for (const chat of chats) {
    const cfg = reminderConfigs.get(chat.mid.toLowerCase());
    try {
      await scanChatMessages(chat, cfg, stateChangedRef);
    } catch (error) {
      console.error(`GROUP_SCAN_FAILED=${chat.mid}`, error);
    }
  }

  // 2. Gửi báo cáo riêng (DM) cho tài khoản gắn nhóm đối với các tin @tag đã quá hạn chưa có người trả lời
  await processDueMentionReports(chatByMid, stateChangedRef);

  // 3. Kiểm tra & gửi các lịch hẹn báo cáo ảnh (dựng trực tiếp trên VPS!) hoặc văn bản (hỗ trợ @all & @Tên)
  const dueList = await layLichDenHan();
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
            if (customText && customText.trim()) {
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
            throw new Error("Chưa có dữ liệu DMX trên Supabase để dựng ảnh báo cáo trên VPS.");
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
        if (success) await mark(schedule.id);
        console.log(`SENT_SCHEDULE=${schedule.id}`);
      } catch (error) {
        console.error(`SCHEDULE_FAILED=${schedule.id}`, error);
      }
    }
  }

  // 4. Tự động dựng & cập nhật ảnh mới nhất lên Cloudflare R2 cho Bot OA mỗi 10s (chạy nền không chặn vòng quét LINE)
  if (DAEMON_MODE) {
    const fullSweep = tickCount === 1 || tickCount % 12 === 0;
    syncUpdatedStoresToR2({ fullSweep }).catch((err) => console.error("R2_SYNC_UNCAUGHT", err));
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
  const delay = Math.max(1_000, POLL_INTERVAL_MS - elapsed);
  if (!stopping) {
    await new Promise((resolve) => setTimeout(resolve, delay));
  }
}

await saveBotState(state).catch(() => {});
process.exit(0);
