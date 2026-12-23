import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
/**
 * Nhận diện nhân viên theo cấu hình `taiKhoanLine` trong mục Quản lý nhân viên của App ĐMX Hub,
 * hỗ trợ tra cứu ĐA SIÊU THỊ (1 nhân viên đóng góp doanh thu ở nhiều siêu thị / nhiều nhóm),
 * kiểm tra quyền lệnh (`lenhBotNhanVienDuocDung`), xử lý lệnh tương tác trên Bot VPS (nhóm & DM 1:1),
 * và gọi Gemini AI sinh lời nhắn biểu dương / cảnh báo / khích lệ hài hước theo vị trí xếp hạng.
 *
 * Nguyên tắc bảo mật tuyệt đối:
 * - Nhân viên chỉ được dùng các lệnh đã tick chọn trong mục Quản lý nhân viên.
 * - Với lệnh cá nhân (`sk`, `dt`, `rt`), nhân viên chỉ xem được số liệu của CHÍNH MÌNH (ở tất cả siêu thị được gắn).
 * - Không bao giờ lộ tên, MSNV hoặc doanh thu chi tiết của đồng nghiệp khác trong lời nhắn cá nhân.
 * - Lệnh khác không được tick -> báo "Không có quyền".
 * - Gõ text không phải lệnh -> báo "Câu lệnh sai" + gợi ý các lệnh được phép dùng.
 */

import { normalizeMentionKey } from "./mentions.mjs";

const LINE_MID_REGEX = /^[uU][0-9a-f]{16,64}$/;

export const ALL_STAFF_COMMANDS = [
  { key: "sk", label: "sk (Hồ sơ sức khỏe cá nhân)", aliases: ["sk", "suckhoe", "hoso"], scope: "personal" },
  { key: "dt", label: "dt (Doanh thu Lũy kế & Realtime cá nhân)", aliases: ["dt", "doanhthu", "luyke", "lk", "msnv"], scope: "personal" },
  { key: "rt", label: "rt (Doanh thu Realtime hôm nay cá nhân)", aliases: ["rt", "realtime"], scope: "personal" },
  { key: "myid", label: "myid (Xem mã LINE ID cá nhân)", aliases: ["myid", "id"], scope: "personal" },
  { key: "tongquan", label: "tongquan (Tổng quan siêu thị)", aliases: ["tongquan"], scope: "store", reportType: "luyke_du_kien" },
  { key: "thidua", label: "thidua (Bảng Thi đua Lũy kế siêu thị)", aliases: ["thidua"], scope: "store", reportType: "doanhthu_thidua_luyke" },
  { key: "bieudo", label: "bieudo (Biểu đồ Realtime tháng)", aliases: ["bieudo", "bieudorealtime"], scope: "store", reportType: "bieu_do_realtime_thang" },
  { key: "nhanvien", label: "nhanvien (Xếp hạng NV Lũy kế)", aliases: ["nhanvien", "nvluyke", "xephang"], scope: "store", reportType: "xep_hang_nv_luyke" },
  { key: "nvrealtime", label: "nvrealtime (Xếp hạng NV Realtime)", aliases: ["nvrealtime", "nhanvienrt"], scope: "store", reportType: "xep_hang_nv_realtime" },
];

export const DEFAULT_ALLOWED_STAFF_COMMANDS = ["sk", "dt", "rt", "myid"];

const ADMIN_ONLY_COMMANDS = new Set([
  "gannhom",
  "gannhomvps",
  "gannhomoa",
  "chuatraloi",
  "kenhbaorieng",
  "lienket",
  "taikhoan",
  "huyketnoi",
  "layid",
  "idnv",
  "dsid",
  "ping",
]);

const ALIAS_TO_COMMAND = new Map();
for (const item of ALL_STAFF_COMMANDS) {
  for (const a of item.aliases) {
    ALIAS_TO_COMMAND.set(a.toLowerCase(), item);
  }
}

export function getAllowedStaffCommands(caiDat) {
  const validKeys = new Set(ALL_STAFF_COMMANDS.map((c) => c.key));
  if (caiDat && Array.isArray(caiDat.lenhBotNhanVienDuocDung)) {
    return new Set(
      caiDat.lenhBotNhanVienDuocDung
        .map((k) => String(k || "").trim().toLowerCase())
        .filter((k) => validKeys.has(k))
    );
  }
  return new Set(DEFAULT_ALLOWED_STAFF_COMMANDS);
}

export function getUnionAllowedStaffCommands(storeEntries = []) {
  const entries = Array.isArray(storeEntries) ? storeEntries : [];
  if (entries.length === 0) {
    return new Set(DEFAULT_ALLOWED_STAFF_COMMANDS);
  }
  const union = new Set();
  for (const entry of entries) {
    const set = getAllowedStaffCommands(entry?.dataset?.caiDat ?? entry?.caiDat);
    for (const k of set) union.add(k);
  }
  return union;
}

function num(v) {
  const n = typeof v === "number" ? v : Number(v);
  return Number.isFinite(n) ? n : 0;
}

function fmtNum(value, maxDigits = 2) {
  return new Intl.NumberFormat("vi-VN", {
    minimumFractionDigits: 0,
    maximumFractionDigits: maxDigits,
  }).format(num(value));
}

function fmtPct(value) {
  const n = num(value);
  const rounded = Math.round(n * 10) / 10;
  if (Math.abs(rounded - Math.round(rounded)) < 0.05) {
    return `${Math.round(rounded)}%`;
  }
  return `${Math.abs(n) < 0.001 ? 0 : Number(rounded.toFixed(1))}%`;
}

function fmtDateVN(khoaNgay) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(khoaNgay || "").trim());
  return m ? `${m[3]}/${m[2]}/${m[1]}` : String(khoaNgay || "");
}

export function normalizeMaNV(value) {
  return String(value || "").trim().toUpperCase().replace(/\s+/g, "");
}

function normalizePureCompareKey(value) {
  return String(value || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "D")
    .toUpperCase()
    .replace(/[^A-Z0-9]/g, "");
}

export function extractLineIdentifiers(raw) {
  return String(raw || "")
    .split(/[,;\n|]+/)
    .map((part) => part.trim().replace(/^@+/, "").trim())
    .filter(Boolean);
}

export function isLineMidToken(token) {
  return LINE_MID_REGEX.test(String(token || "").trim());
}

/**
 * Tách Tên và Mã số nhân viên từ tên hiển thị LINE dạng:
 * - `xxxxx-mã số nhân viên` (VD: `Phan Hoàng Sơn-24939`, `Sơn ĐMX - 24939`)
 * - `xxxxx/mã số nhân viên` (VD: `Phan Hoàng Sơn/24939`, `Ngọc Anh / 116719`)
 * - Hoặc đảo ngược `24939 - Phan Hoàng Sơn` / `24939 / Phan Hoàng Sơn`
 */
export function parseMemberNameAndMsnv(displayName) {
  const raw = String(displayName || "").trim();
  if (!raw) return null;

  // 1. Dạng phổ biến trong nhóm: QNG-275QT-Vĩ-293044, QNG/275/Loan /201962, QNG_ĐT_Dương_281232
  const tail4 = /^(.+?)[\s]*[-–—/_\s]\s*(\d{4,10})\s*$/.exec(raw);
  if (tail4) {
    const namePart = tail4[1].trim();
    const maNV = tail4[2].trim();
    if (namePart && maNV) return { maNV, namePart, displayName: raw };
  }

  // 2. Dạng MSNV đứng đầu: 24939-Sơn hoặc 24939_Sơn
  const head4 = /^(\d{4,10})\s*[-–—/_]\s*(.+)$/.exec(raw);
  if (head4) {
    const maNV = head4[1].trim();
    const namePart = head4[2].trim();
    if (namePart && maNV) return { maNV, namePart, displayName: raw };
  }

  // 3. Dạng MSNV nằm giữa các dấu -, / hoặc _: QNG_LÂM_57930_TC, QNG/275/24939/Sơn (ưu tiên số 4-10 chữ số cuối cùng để bỏ qua mã siêu thị 3 số)
  const parts = raw.split(/\s*[-–—/_]\s*/).map((s) => s.trim()).filter(Boolean);
  for (let i = parts.length - 1; i >= 0; i--) {
    if (/^\d{4,10}$/.test(parts[i])) {
      const maNV = parts[i];
      const namePart = parts.filter((_, idx) => idx !== i).join(" / ").trim() || raw;
      return { maNV, namePart, displayName: raw };
    }
  }

  // 4. Dự phòng MSNV 3 chữ số ở cuối sau dấu -, / hoặc _
  const tail3 = /^(.+?)\s*[-–—/_]\s*(\d{3})\s*$/.exec(raw);
  if (tail3) {
    const namePart = tail3[1].trim();
    const maNV = tail3[2].trim();
    if (namePart && maNV) return { maNV, namePart, displayName: raw };
  }

  return null;
}

/**
 * Tạo tin nhắn gửi riêng cho Admin (qua Bot OA hoặc dự phòng Bot VPS) CHỈ gồm
 * `MSNV | LINE_ID` để dán vào mục "Dán nhanh nhiều nhân viên" trên App ĐMX Hub;
 * App sẽ tự khớp MSNV với danh sách nhân viên có sẵn và điền ID vào đúng người.
 */
export function formatPasteReadyStaffIdsMessage({ groupName = "Nhóm LINE", members = [] } = {}) {
  const list = (Array.isArray(members) ? members : []).filter((m) => m?.mid);
  if (list.length === 0) {
    return `⚠️ Không đọc được danh sách thành viên của nhóm "${groupName}".`;
  }

  const matchedLines = [];
  const unmatchedLines = [];

  for (const m of list) {
    const rawName = String(m.overrideName || m.displayName || "").trim();
    const altName = String(m.displayName || "").trim();
    const parsed = parseMemberNameAndMsnv(rawName) || (altName !== rawName ? parseMemberNameAndMsnv(altName) : null);
    const cleanMid = String(m.mid).trim();

    if (parsed) {
      matchedLines.push(`${parsed.maNV} | ${cleanMid}`);
    } else {
      unmatchedLines.push(`• ${rawName || "Thành viên"}: ${cleanMid}`);
    }
  }

  matchedLines.sort((a, b) => a.localeCompare(b, "vi"));

  const blocks = [
    `📋 DANH SÁCH MSNV + LINE ID — ${groupName}`,
    `Copy nguyên đoạn dưới → App ĐMX Hub → Quản lý nhân viên → 📋 Dán nhanh → Lưu (App tự khớp MSNV điền ID):`,
    "",
  ];

  if (matchedLines.length > 0) {
    blocks.push(...matchedLines);
  } else {
    blocks.push("(Chưa có thành viên nào có MSNV trong tên LINE)");
  }

  if (unmatchedLines.length > 0) {
    blocks.push("");
    blocks.push(`⚠️ Chưa tách được MSNV từ tên LINE (${unmatchedLines.length} người):`);
    blocks.push(...unmatchedLines);
  }

  return blocks.join("\n").slice(0, 4800);
}

/**
 * Khớp người gửi tin nhắn LINE với đúng 1 nhân viên trong `danhSachNhanVien` của MỘT siêu thị.
 */
export function matchEmployeeForSender({ senderMid = "", senderNames = [], danhSachNhanVien = [] } = {}) {
  const cleanMid = String(senderMid || "").trim().toLowerCase();
  const normalizedSenderNames = Array.from(
    new Set(
      (Array.isArray(senderNames) ? senderNames : [senderNames])
        .map((n) => normalizeMentionKey(String(n || "").replace(/^@+/, "")))
        .filter(Boolean)
    )
  );
  const staffList = Array.isArray(danhSachNhanVien) ? danhSachNhanVien : [];

  if (cleanMid) {
    const midMatches = [];
    for (const nv of staffList) {
      const rawLine = nv?.taiKhoanLine ?? nv?.tai_khoan_line ?? nv?.lineId ?? nv?.line_id ?? "";
      const tokens = extractLineIdentifiers(rawLine);
      if (tokens.some((t) => isLineMidToken(t) && t.toLowerCase() === cleanMid)) {
        midMatches.push(nv);
      }
    }
    if (midMatches.length === 1) {
      return { status: "matched", matchedBy: "mid", employee: midMatches[0] };
    }
    if (midMatches.length > 1) {
      return { status: "ambiguous", matchedBy: "mid", candidates: midMatches };
    }
  }

  if (normalizedSenderNames.length > 0) {
    const nameMatches = [];
    for (const nv of staffList) {
      const rawLine = nv?.taiKhoanLine ?? nv?.tai_khoan_line ?? nv?.lineId ?? nv?.line_id ?? "";
      const tokens = extractLineIdentifiers(rawLine).filter((t) => !isLineMidToken(t));
      const matched = tokens.some((t) => {
        const normToken = normalizeMentionKey(t);
        return normToken && normalizedSenderNames.includes(normToken);
      });
      if (matched) {
        nameMatches.push(nv);
      }
    }
    if (nameMatches.length === 1) {
      return { status: "matched", matchedBy: "name", employee: nameMatches[0] };
    }
    if (nameMatches.length > 1) {
      return { status: "ambiguous", matchedBy: "name", candidates: nameMatches };
    }
  }

  return { status: "unlinked" };
}

function storeEntryKey(entry) {
  const uid = String(entry?.info?.nguoiDungId ?? entry?.nguoiDungId ?? "").trim();
  const sid = String(entry?.info?.sieuThiId ?? entry?.sieuThiId ?? "").trim();
  return `${uid}:${sid}`;
}

function findSiblingEmployeeByMaNV(dataset, maTarget, cleanMid) {
  if (!maTarget || !dataset) return null;
  const dsNV = Array.isArray(dataset?.caiDat?.danhSachNhanVien) ? dataset.caiDat.danhSachNhanVien : [];
  const managed = dsNV.find((nv) => normalizeMaNV(nv?.maNV) === maTarget) || null;
  if (managed) {
    // Nếu ở siêu thị anh em đã gán cứng một LINE MID khác cho mã NV này thì không tự gộp
    const rawLine = managed?.taiKhoanLine ?? managed?.tai_khoan_line ?? managed?.lineId ?? managed?.line_id ?? "";
    const mids = extractLineIdentifiers(rawLine).filter(isLineMidToken).map((t) => t.toLowerCase());
    if (mids.length > 0 && cleanMid && !mids.includes(cleanMid)) {
      return null;
    }
  }

  const dl = dataset?.duLieu && typeof dataset.duLieu === "object" ? dataset.duLieu : {};
  const listLK = Array.isArray(dl.doanhThuNhanVien) ? dl.doanhThuNhanVien : [];
  const listRT = Array.isArray(dl.doanhThuNhanVienRealtime) ? dl.doanhThuNhanVienRealtime : [];
  const skMap = dl.sucKhoeBoSungNhanVien && typeof dl.sucKhoeBoSungNhanVien === "object" ? dl.sucKhoeBoSungNhanVien : {};

  const recLK = listLK.find((r) => normalizeMaNV(r?.maNV) === maTarget) || null;
  const recRT = listRT.find((r) => normalizeMaNV(r?.maNV) === maTarget) || null;
  const hasSK = Boolean(
    skMap[maTarget] ||
    Object.keys(skMap).some((k) => normalizeMaNV(k) === maTarget)
  );

  if (managed || recLK || recRT || hasSK) {
    return (
      managed || {
        maNV: String(recLK?.maNV || recRT?.maNV || maTarget).trim(),
        hoTen: String(recLK?.hoTen || recRT?.hoTen || "").trim(),
      }
    );
  }
  return null;
}

/**
 * Khớp nhân viên trên TẤT CẢ siêu thị đang hoạt động (hỗ trợ chính sách ĐMX: 1 nhân viên đóng góp
 * doanh thu cho nhiều siêu thị và được gắn ID ở nhiều siêu thị / nhiều nhóm).
 *
 * - Nếu bất kỳ siêu thị đơn lẻ nào bị gắn trùng 1 LINE ID cho >= 2 nhân viên khác nhau -> `ambiguous`.
 * - Nếu khớp ở nhiều siêu thị khác nhau -> gom toàn bộ danh sách siêu thị của nhân viên đó (`matches`).
 * - Ngoài ra, trong cùng 1 tài khoản quản lý (`nguoiDungId`), nếu nhân viên đã được gắn ID ở siêu thị A
 *   và cùng `maNV` đó cũng có đóng góp doanh thu / tên trong siêu thị B của cùng quản lý -> tự động gộp luôn siêu thị B.
 */
export function matchEmployeeAcrossStores({
  senderMid = "",
  senderNames = [],
  storeEntries = [],
  preferredStoreKey = "",
} = {}) {
  const cleanMid = String(senderMid || "").trim().toLowerCase();
  const dedupEntries = [];
  const seenKeys = new Set();
  for (const rawEntry of Array.isArray(storeEntries) ? storeEntries : []) {
    if (!rawEntry?.dataset) continue;
    const key = storeEntryKey(rawEntry);
    if (!key || key === ":" || seenKeys.has(key)) continue;
    seenKeys.add(key);
    dedupEntries.push(rawEntry);
  }

  const midMatched = [];
  const nameMatched = [];

  for (const entry of dedupEntries) {
    const dsNV = Array.isArray(entry.dataset?.caiDat?.danhSachNhanVien)
      ? entry.dataset.caiDat.danhSachNhanVien
      : [];
    const mr = matchEmployeeForSender({
      senderMid,
      senderNames,
      danhSachNhanVien: dsNV,
    });
    if (mr.status === "ambiguous") {
      return { status: "ambiguous", matchedBy: mr.matchedBy };
    }
    if (mr.status === "matched") {
      const wrapped = {
        storeKey: storeEntryKey(entry),
        info: entry.info || {
          nguoiDungId: entry.nguoiDungId,
          sieuThiId: entry.sieuThiId,
          tenNhom: entry.tenNhom || "",
        },
        dataset: entry.dataset,
        employee: mr.employee,
        matchedBy: mr.matchedBy,
      };
      if (mr.matchedBy === "mid") {
        midMatched.push(wrapped);
      } else {
        nameMatched.push(wrapped);
      }
    }
  }

  let selected = [];
  if (midMatched.length > 0) {
    const verifiedMaSet = new Set(midMatched.map((m) => normalizeMaNV(m.employee?.maNV)).filter(Boolean));
    selected = [...midMatched];
    for (const nm of nameMatched) {
      const ma = normalizeMaNV(nm.employee?.maNV);
      if (ma && verifiedMaSet.has(ma)) {
        selected.push(nm);
      }
    }
  } else if (nameMatched.length > 0) {
    const distinctMa = new Set(nameMatched.map((m) => normalizeMaNV(m.employee?.maNV)).filter(Boolean));
    if (distinctMa.size > 1) {
      return { status: "ambiguous", matchedBy: "name" };
    }
    selected = [...nameMatched];
  } else {
    return { status: "unlinked", matches: [] };
  }

  // Mở rộng sang siêu thị anh em thuộc CÙNG tài khoản quản lý (`nguoiDungId`) nếu nhân viên (cùng MSNV) có đóng góp số liệu tại đó
  const selectedKeys = new Set(selected.map((m) => m.storeKey));
  const verifiedOwnersAndMa = [];
  for (const m of selected) {
    const uid = String(m.info?.nguoiDungId || "").trim();
    const ma = normalizeMaNV(m.employee?.maNV);
    if (uid && ma) {
      verifiedOwnersAndMa.push({ uid, ma, baseEmployee: m.employee });
    }
  }

  for (const entry of dedupEntries) {
    const key = storeEntryKey(entry);
    if (selectedKeys.has(key)) continue;
    const uid = String(entry?.info?.nguoiDungId ?? entry?.nguoiDungId ?? "").trim();
    if (!uid) continue;
    const ownerMatch = verifiedOwnersAndMa.find((x) => x.uid === uid);
    if (!ownerMatch) continue;
    const siblingEmp = findSiblingEmployeeByMaNV(entry.dataset, ownerMatch.ma, cleanMid);
    if (siblingEmp) {
      selectedKeys.add(key);
      selected.push({
        storeKey: key,
        info: entry.info || {
          nguoiDungId: entry.nguoiDungId,
          sieuThiId: entry.sieuThiId,
          tenNhom: entry.tenNhom || "",
        },
        dataset: entry.dataset,
        employee: {
          ...siblingEmp,
          maNV: siblingEmp.maNV || ownerMatch.baseEmployee.maNV,
          hoTen: siblingEmp.hoTen || ownerMatch.baseEmployee.hoTen,
        },
        matchedBy: "same_owner_msnv",
      });
    }
  }

  if (preferredStoreKey) {
    selected.sort((a, b) => {
      const aPref = a.storeKey === preferredStoreKey ? 0 : 1;
      const bPref = b.storeKey === preferredStoreKey ? 0 : 1;
      return aPref - bPref;
    });
  }

  return {
    status: "matched",
    employee: selected[0].employee,
    matches: selected,
  };
}

/**
 * Phân tích tin nhắn của nhân viên trên Bot VPS:
 * - Trong nhóm (`allowNoSlash = false`): chỉ xử lý tin nhắn bắt đầu bằng `/` (tránh bắt nhầm chat thường).
 * - Trong chat riêng 1:1 (`allowNoSlash = true`): xử lý MỌI tin nhắn; nếu không phải lệnh hợp lệ -> trả `kind: "invalid"`.
 */
export function parseStaffCommand(rawText, { allowNoSlash = false } = {}) {
  const text = String(rawText || "").trim();
  if (!text) return null;
  if (!allowNoSlash && !text.startsWith("/")) return null;

  if (text === "/") {
    return { kind: "help", cmd: "menu", arg: "" };
  }

  const match = allowNoSlash
    ? /^\/?([a-zA-Z0-9_]+)(?:\s+([\s\S]+))?$/.exec(text)
    : /^\/([a-zA-Z0-9_]+)(?:\s+([\s\S]+))?$/.exec(text);

  if (!match) {
    return { kind: "invalid", cmd: "", arg: text };
  }

  const cmd = match[1].toLowerCase();
  const arg = String(match[2] || "").trim();

  if (cmd === "idnv" || cmd === "dsid" || cmd === "layid") {
    return { kind: "list_member_ids", cmd, arg };
  }
  if (cmd === "menu" || cmd === "help" || cmd === "lenh" || cmd === "trogiup") {
    return { kind: "help", cmd, arg };
  }

  const staffCmd = ALIAS_TO_COMMAND.get(cmd);
  if (staffCmd) {
    return {
      kind: "command",
      permKey: staffCmd.key,
      scope: staffCmd.scope,
      reportType: staffCmd.reportType || "",
      cmd,
      arg,
    };
  }

  if (ADMIN_ONLY_COMMANDS.has(cmd)) {
    return { kind: "admin_only", cmd, arg };
  }

  return { kind: "invalid", cmd, arg: text };
}

function getStoreLabelFromEntry(entry) {
  return String(
    entry?.dataset?.tenSieuThi ||
    entry?.tenSieuThi ||
    entry?.dataset?.donVi ||
    entry?.info?.tenNhom ||
    ""
  ).trim();
}

/**
 * Nếu nhân viên thuộc nhiều siêu thị và truyền tham số là tên/mã siêu thị của chính họ (VD: `/dt 275`),
 * lọc về đúng siêu thị đó. Tuyệt đối KHÔNG khớp nếu `arg` là mã nhân viên 5-10 chữ số không nằm trong tên siêu thị.
 */
export function filterMatchedStoresByArg(matches = [], arg = "", employee = null) {
  const list = Array.isArray(matches) ? matches : [];
  const cleanArg = String(arg || "").trim();
  if (!cleanArg || list.length <= 1) return list;

  const ownMa = normalizeMaNV(employee?.maNV || list[0]?.employee?.maNV);
  if (ownMa && normalizeMaNV(cleanArg) === ownMa) return list;

  const ownName = normalizeMentionKey(employee?.hoTen || list[0]?.employee?.hoTen || "");
  if (ownName && normalizeMentionKey(cleanArg) === ownName) return list;

  const argKey = normalizePureCompareKey(cleanArg);
  if (!argKey || argKey.length < 2) return [];

  return list.filter((m) => {
    const tenST = normalizePureCompareKey(getStoreLabelFromEntry(m));
    const maST = normalizePureCompareKey(m?.dataset?.maSieuThi || m?.maSieuThi || "");
    if (maST && (maST === argKey || maST.includes(argKey))) return true;
    if (tenST && tenST.includes(argKey)) return true;
    return false;
  });
}

export function isArgForbiddenForEmployee(arg, employee, matchedStores = []) {
  const cleanArg = String(arg || "").trim();
  if (!cleanArg) return false;

  const ownMa = normalizeMaNV(employee?.maNV);
  const argMa = normalizeMaNV(cleanArg);
  if (ownMa && argMa === ownMa) return false;

  const ownName = normalizeMentionKey(employee?.hoTen || "");
  const argName = normalizeMentionKey(cleanArg);
  if (ownName && argName === ownName) return false;

  if (Array.isArray(matchedStores) && matchedStores.length > 1) {
    const filtered = filterMatchedStoresByArg(matchedStores, cleanArg, employee);
    if (filtered.length > 0) return false;
  }

  return true;
}

export function formatSuggestedCommandsLines(allowedSet) {
  const allowed = ALL_STAFF_COMMANDS.filter((c) => allowedSet.has(c.key));
  if (allowed.length === 0) {
    return ["• (Hiện Quản lý chưa bật lệnh nào cho nhân viên)"];
  }
  return allowed.map((c) => `• ${c.label}`);
}

export function formatNoPermissionMessage(allowedSet) {
  return [
    "⛔ Bạn không có quyền sử dụng lệnh này.",
    "",
    "📋 Các lệnh bạn được phép dùng:",
    ...formatSuggestedCommandsLines(allowedSet),
  ].join("\n");
}

export function formatInvalidCommandMessage(allowedSet) {
  return [
    "❌ Câu lệnh sai. Vui lòng nhập đúng một trong các lệnh gợi ý sau:",
    ...formatSuggestedCommandsLines(allowedSet),
  ].join("\n");
}

export function formatUnlinkedEmployeeMessage({ senderMid, senderDisplayName }) {
  const lines = [
    "🔒 Tài khoản LINE của bạn chưa được gắn với nhân viên nào trong App ĐMX Hub.",
  ];
  if (senderDisplayName) {
    lines.push(`👤 Tên LINE: ${senderDisplayName}`);
  }
  if (senderMid) {
    lines.push(`🆔 LINE ID (Bot VPS): ${senderMid}`);
  }
  lines.push("👉 Gửi mã LINE ID trên cho Quản lý nhập vào mục Quản lý nhân viên để tra cứu kết quả cá nhân.");
  return lines.join("\n");
}

export function formatAmbiguousEmployeeMessage() {
  return "⚠️ Tài khoản LINE của bạn đang bị gắn trùng cho nhiều nhân viên khác nhau trong cùng một siêu thị trên App ĐMX Hub. Vui lòng báo Quản lý kiểm tra lại mục Quản lý nhân viên.";
}

export function formatForbiddenOtherEmployeeMessage(employee) {
  const ma = String(employee?.maNV || "").trim();
  const ten = String(employee?.hoTen || "").trim();
  return `⛔ Bạn không có quyền xem dữ liệu của nhân viên khác. Bạn chỉ được xem kết quả của chính mình (${ma}${ten ? ` - ${ten}` : ""}).`;
}

export function formatStaffHelpText(
  employee = null,
  allowedSet = new Set(DEFAULT_ALLOWED_STAFF_COMMANDS),
  matchedStores = []
) {
  const header = employee
    ? `📋 LỆNH ĐƯỢC PHÉP DÙNG — ${employee.hoTen} (${employee.maNV})`
    : "📋 LỆNH TRA CỨU CÁ NHÂN (BOT VPS & BOT OA)";
  const lines = [header];
  if (Array.isArray(matchedStores) && matchedStores.length > 1) {
    const storeNames = matchedStores
      .map((m, i) => getStoreLabelFromEntry(m) || `Siêu thị ${i + 1}`)
      .join(", ");
    lines.push(`🏪 Đang liên kết ${matchedStores.length} siêu thị: ${storeNames}`);
  }
  lines.push(...formatSuggestedCommandsLines(allowedSet));
  lines.push("🔒 Bạn có thể nhắn riêng cho Bot OA hoặc Bot VPS đều được.");
  return lines.join("\n");
}

export function formatMyIdText({ senderMid, senderDisplayName, employee = null, matchedStores = [] }) {
  const lines = [
    "🆔 THÔNG TIN LINE CỦA BẠN (BOT VPS)",
    `• LINE ID: ${senderMid || "(Không xác định)"}`,
  ];
  if (senderDisplayName) {
    lines.push(`• Tên hiển thị: ${senderDisplayName}`);
  }
  if (Array.isArray(matchedStores) && matchedStores.length > 1) {
    lines.push(`• Đang gắn tại ${matchedStores.length} siêu thị:`);
    matchedStores.forEach((m, idx) => {
      const stName = getStoreLabelFromEntry(m) || `Siêu thị ${idx + 1}`;
      const emp = m.employee || employee;
      lines.push(`  ${idx + 1}. ${stName}: ${emp?.maNV || ""} - ${emp?.hoTen || ""}`);
    });
  } else if (employee) {
    const singleStore = Array.isArray(matchedStores) && matchedStores.length === 1
      ? getStoreLabelFromEntry(matchedStores[0])
      : "";
    lines.push(
      `• Đang gắn với NV: ${employee.maNV} - ${employee.hoTen}${singleStore ? ` (${singleStore})` : ""}`
    );
  } else {
    lines.push("• Trạng thái: Chưa gắn nhân viên (copy LINE ID gửi Quản lý nhập vào Quản lý nhân viên).");
  }
  return lines.join("\n");
}

export function formatGroupMemberIdsDM(groupName, members = [], danhSachNhanVien = []) {
  return formatPasteReadyStaffIdsMessage({ groupName, members, danhSachNhanVien });
}

// ============================================================================
// TÍNH XẾP HẠNG CÁ NHÂN (TOP ĐẦU / TOP GIỮA / TOP CUỐI - BOTTOM) & SỨC KHỎE
// ============================================================================

/**
 * Phân nhóm thứ hạng đồng bộ quy tắc TOP 3 & BOTTOM 3 của App ĐMX Hub,
 * tự co giãn hợp lý khi siêu thị có ít nhân sự.
 */
export function classifyRankTier(rank, total) {
  const n = Math.max(1, Number(total) || 1);
  const r = Math.min(n, Math.max(1, Number(rank) || 1));

  if (n === 1) {
    return { tier: "top", tierLabel: "🔥 TOP ĐẦU", topCutoff: 1, bottomStart: 2 };
  }
  if (n === 2) {
    const isTop = r === 1;
    return {
      tier: isTop ? "top" : "bottom",
      tierLabel: isTop ? "🔥 TOP ĐẦU" : "🌱 NHÓM CUỐI",
      topCutoff: 1,
      bottomStart: 2,
    };
  }
  if (n <= 5) {
    const topCutoff = 1;
    const bottomStart = n;
    const tier = r <= topCutoff ? "top" : r >= bottomStart ? "bottom" : "middle";
    return {
      tier,
      tierLabel: tier === "top" ? "🔥 TOP 1 ĐẦU BẢNG" : tier === "bottom" ? "🌱 NHÓM CUỐI (BOTTOM)" : "⚖️ NHÓM GIỮA",
      topCutoff,
      bottomStart,
    };
  }
  if (n <= 7) {
    const topCutoff = 2;
    const bottomStart = n - 1;
    const tier = r <= topCutoff ? "top" : r >= bottomStart ? "bottom" : "middle";
    return {
      tier,
      tierLabel: tier === "top" ? `🔥 TOP ${r} ĐẦU BẢNG` : tier === "bottom" ? "🌱 NHÓM CUỐI (BOTTOM)" : "⚖️ NHÓM GIỮA",
      topCutoff,
      bottomStart,
    };
  }

  // Chuẩn ĐMX (>= 8 NV): Top 3 đầu = TOP, 3 cuối = BOTTOM, khoảng giữa = MIDDLE
  const topCutoff = 3;
  const bottomStart = n - 2;
  const tier = r <= topCutoff ? "top" : r >= bottomStart ? "bottom" : "middle";
  return {
    tier,
    tierLabel: tier === "top" ? `🔥 TOP ${r} ĐẦU BẢNG` : tier === "bottom" ? "🌱 NHÓM CUỐI (BOTTOM)" : "⚖️ NHÓM GIỮA",
    topCutoff,
    bottomStart,
  };
}

function deduplicateRevenueRecords(rawList) {
  const map = new Map();
  for (const raw of Array.isArray(rawList) ? rawList : []) {
    if (!raw || typeof raw !== "object") continue;
    const ma = normalizeMaNV(raw.maNV);
    if (!ma) continue;
    const item = {
      maNV: String(raw.maNV || ma).trim(),
      hoTen: String(raw.hoTen || "").trim(),
      doanhThuQD: num(raw.doanhThuQD),
      doanhThuThuc: num(raw.doanhThuThuc),
      target: num(raw.target),
      phanTramHT: num(raw.phanTramHT),
      soLuong: num(raw.soLuong),
      phanTramTraGop: num(raw.phanTramTraGop),
      gioCong: num(raw.gioCong),
      gioCongHoTro: num(raw.gioCongHoTro),
      nangSuat: num(raw.nangSuat),
      phanTramQuyDoi: num(raw.phanTramQuyDoi),
    };
    const prev = map.get(ma);
    if (!prev) {
      map.set(ma, item);
    } else {
      const scorePrev = Math.abs(prev.doanhThuQD) * 1000 + Math.abs(prev.soLuong) * 10;
      const scoreNext = Math.abs(item.doanhThuQD) * 1000 + Math.abs(item.soLuong) * 10;
      const primary = scoreNext >= scorePrev ? { ...item } : { ...prev };
      const secondary = scoreNext >= scorePrev ? prev : item;
      for (const field of [
        "doanhThuQD",
        "doanhThuThuc",
        "target",
        "phanTramHT",
        "soLuong",
        "phanTramTraGop",
        "gioCong",
        "gioCongHoTro",
        "nangSuat",
        "phanTramQuyDoi",
      ]) {
        if (Math.abs(primary[field]) < 0.0001 && Math.abs(secondary[field]) > 0.0001) {
          primary[field] = secondary[field];
        }
      }
      if (!primary.hoTen) primary.hoTen = secondary.hoTen;
      map.set(ma, primary);
    }
  }
  return map;
}

function getSkRecordForMa(skMap, rawMa, normMa) {
  if (!skMap || typeof skMap !== "object") return {};
  if (rawMa && skMap[rawMa] && typeof skMap[rawMa] === "object") return skMap[rawMa];
  if (normMa && skMap[normMa] && typeof skMap[normMa] === "object") return skMap[normMa];
  for (const [k, v] of Object.entries(skMap)) {
    if (normalizeMaNV(k) === normMa && v && typeof v === "object") return v;
  }
  return {};
}

function computeOwnCompetitionSummary(dl, caiDat, maTarget, sk) {
  const bangThiDua = dl?.thiDuaNhanVien && typeof dl.thiDuaNhanVien === "object" ? dl.thiDuaNhanVien : {};
  const dsThiDua = Array.isArray(dl?.danhSachThiDua) ? dl.danhSachThiDua : [];
  const dsQuanLy = Array.isArray(caiDat?.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];
  const chiaTarget = caiDat?.chiaTargetNganhHang && typeof caiDat.chiaTargetNganhHang === "object"
    ? caiDat.chiaTargetNganhHang
    : {};

  const monDetails = new Map();
  const soNguoiMacDinh = Math.max(1, dsQuanLy.length || 1);

  for (const item of dsThiDua) {
    const ten = String(item?.tenNganhHang || item?.tenNganhHangGoc || "").trim();
    if (!ten) continue;
    const kPure = normalizePureCompareKey(item?.tenNganhHangGoc || ten);
    let mapMon = bangThiDua[ten] || bangThiDua[item?.tenNganhHangGoc];
    if (!mapMon) {
      for (const [k, v] of Object.entries(bangThiDua)) {
        if (normalizePureCompareKey(k) === kPure) {
          mapMon = v;
          break;
        }
      }
    }
    let assigned = chiaTarget[ten] || chiaTarget[item?.tenNganhHangGoc];
    if (!Array.isArray(assigned)) {
      for (const [k, v] of Object.entries(chiaTarget)) {
        if (Array.isArray(v) && normalizePureCompareKey(k) === kPure) {
          assigned = v;
          break;
        }
      }
    }
    if (Array.isArray(assigned) && assigned.length > 0) {
      const hasMe = assigned.some((m) => normalizeMaNV(m) === maTarget);
      if (!hasMe) continue;
    }
    const soNguoi = Array.isArray(assigned) && assigned.length > 0 ? assigned.length : soNguoiMacDinh;
    if (mapMon && typeof mapMon === "object") {
      let thucHien = num(mapMon[maTarget]);
      if (thucHien === 0) {
        for (const [kNV, val] of Object.entries(mapMon)) {
          if (!kNV.startsWith("__") && normalizeMaNV(kNV) === maTarget) {
            thucHien = num(val);
            break;
          }
        }
      }
      const targetCaNhan =
        num(mapMon[`__target_${maTarget}__`]) ||
        num(mapMon.__target_ca_nhan__) ||
        (num(item?.target) > 0 ? num(item.target) / soNguoi : 0);
      if (targetCaNhan > 0) {
        const pt = (thucHien / targetCaNhan) * 100;
        monDetails.set(ten, {
          ten,
          pt,
          thucHien,
          target: targetCaNhan,
          thieu: Math.max(0, targetCaNhan - thucHien),
          loai: String(item?.loaiChiTieu || "DT").toUpperCase(),
        });
      }
    }
  }

  const ptThiDuaSK = sk?.phanTramThiDuaCaNhan && typeof sk.phanTramThiDuaCaNhan === "object"
    ? sk.phanTramThiDuaCaNhan
    : {};
  for (const [tenMon, ptVal] of Object.entries(ptThiDuaSK)) {
    const cleanTen = String(tenMon || "").trim();
    if (!cleanTen) continue;
    const prev = monDetails.get(cleanTen);
    if (!prev || prev.pt === 0) {
      monDetails.set(cleanTen, {
        ten: cleanTen,
        pt: num(ptVal),
        thucHien: prev?.thucHien || 0,
        target: prev?.target || 0,
        thieu: prev?.thieu || 0,
        loai: prev?.loai || "DT",
      });
    }
  }

  const entries = [...monDetails.values()];
  const rates = entries.map((e) => e.pt);
  const soMonDat = rates.filter((v) => v >= 100).length;
  const tongMon = rates.length;
  const tbThiDua = tongMon > 0
    ? rates.reduce((acc, v) => acc + Math.min(100, Math.max(0, v)), 0) / tongMon
    : 0;
  const monManhNhat = entries
    .filter((e) => e.pt >= 100)
    .sort((a, b) => b.pt - a.pt)
    .slice(0, 2);
  const monGanDat = entries
    .filter((e) => e.pt >= 65 && e.pt < 100)
    .sort((a, b) => b.pt - a.pt)
    .slice(0, 2);
  const ganDatSet = new Set(monGanDat.map((e) => e.ten));
  const monYeuChiTiet = entries
    .filter((e) => e.pt < 80 && !ganDatSet.has(e.ten))
    .sort((a, b) => a.pt - b.pt)
    .slice(0, 2);
  const monYeuNhat = (monYeuChiTiet.length > 0 ? monYeuChiTiet : entries.filter((e) => e.pt < 80).sort((a, b) => a.pt - b.pt).slice(0, 2))
    .map((e) => e.ten);

  return { soMonDat, tongMon, tbThiDua, monYeuNhat, monManhNhat, monGanDat, monYeuChiTiet };
}

/**
 * Đánh giá toàn diện số liệu, thứ hạng (Lũy kế & Realtime) và sức khỏe của 1 nhân viên tại 1 siêu thị.
 * Đảm bảo cô lập dữ liệu cá nhân: tuyệt đối không xuất tên, MSNV hay doanh thu của đồng nghiệp khác.
 */
export function evaluateEmployeeStoreRank(dataset, employee) {
  const dl = dataset?.duLieu && typeof dataset.duLieu === "object" ? dataset.duLieu : {};
  const caiDat = dataset?.caiDat && typeof dataset.caiDat === "object" ? dataset.caiDat : {};
  const maTarget = normalizeMaNV(employee?.maNV);
  const hoTen = String(employee?.hoTen || `NV ${maTarget}`).trim();
  const ngayRaw = String(dataset?.ngay || "").trim();
  const ngayStr = fmtDateVN(ngayRaw);
  const tenST = String(dataset?.tenSieuThi || dataset?.donVi || "").trim();

  const dtLKByMa = deduplicateRevenueRecords(dl.doanhThuNhanVien);
  const dtRTByMa = deduplicateRevenueRecords(dl.doanhThuNhanVienRealtime);
  const skMap = dl.sucKhoeBoSungNhanVien && typeof dl.sucKhoeBoSungNhanVien === "object"
    ? dl.sucKhoeBoSungNhanVien
    : {};
  const dsQuanLy = Array.isArray(caiDat.danhSachNhanVien) ? caiDat.danhSachNhanVien : [];

  const poolMap = new Map();
  if (dsQuanLy.length > 0) {
    for (const nv of dsQuanLy) {
      const ma = normalizeMaNV(nv?.maNV);
      if (!ma || poolMap.has(ma)) continue;
      poolMap.set(ma, { ma, rawMa: String(nv?.maNV || ma).trim(), hoTen: String(nv?.hoTen || `NV ${ma}`).trim() });
    }
  } else {
    for (const [ma, rec] of dtLKByMa.entries()) {
      if (!poolMap.has(ma)) poolMap.set(ma, { ma, rawMa: rec.maNV, hoTen: rec.hoTen || `NV ${ma}` });
    }
    for (const [ma, rec] of dtRTByMa.entries()) {
      if (!poolMap.has(ma)) poolMap.set(ma, { ma, rawMa: rec.maNV, hoTen: rec.hoTen || `NV ${ma}` });
    }
    for (const k of Object.keys(skMap)) {
      const ma = normalizeMaNV(k);
      if (ma && !poolMap.has(ma)) poolMap.set(ma, { ma, rawMa: k, hoTen: `NV ${ma}` });
    }
  }
  if (maTarget && !poolMap.has(maTarget)) {
    poolMap.set(maTarget, { ma: maTarget, rawMa: String(employee?.maNV || maTarget).trim(), hoTen });
  }

  const poolRows = [];
  for (const p of poolMap.values()) {
    const rLK = dtLKByMa.get(p.ma) || null;
    const rRT = dtRTByMa.get(p.ma) || null;
    const sk = getSkRecordForMa(skMap, p.rawMa, p.ma);
    const dtQDLK = rLK && Math.abs(rLK.doanhThuQD) > 0.0001 ? rLK.doanhThuQD : num(sk.doanhThuQDSucKhoe);
    const slLK = rLK && Math.abs(rLK.soLuong) > 0.0001 ? rLK.soLuong : num(sk.soLuotBillBanHang);
    const dtQDRT = rRT ? rRT.doanhThuQD : 0;
    const slRT = rRT ? rRT.soLuong : 0;
    poolRows.push({
      ma: p.ma,
      hoTen: p.hoTen || rLK?.hoTen || rRT?.hoTen || `NV ${p.ma}`,
      dtQDLK,
      slLK,
      dtQDRT,
      slRT,
    });
  }

  const totalStaff = Math.max(1, poolRows.length);
  const tongDTQDLK = poolRows.reduce((s, r) => s + Math.max(0, r.dtQDLK), 0);

  // Sắp xếp Lũy kế: DT QĐ giảm dần -> số bill -> tên A-Z
  const sortedLK = [...poolRows].sort((a, b) => {
    if (Math.abs(b.dtQDLK - a.dtQDLK) > 0.001) return b.dtQDLK - a.dtQDLK;
    if (b.slLK !== a.slLK) return b.slLK - a.slLK;
    return a.hoTen.localeCompare(b.hoTen, "vi");
  });
  const idxLK = Math.max(0, sortedLK.findIndex((r) => r.ma === maTarget));
  const rankLK = idxLK + 1;
  const tierInfoLK = classifyRankTier(rankLK, totalStaff);

  // Sắp xếp Realtime: DT QĐ RT giảm dần -> số bill RT -> tên A-Z
  const hasAnyRealtime = poolRows.some((r) => Math.abs(r.dtQDRT) > 0.001 || r.slRT > 0);
  const sortedRT = [...poolRows].sort((a, b) => {
    if (Math.abs(b.dtQDRT - a.dtQDRT) > 0.001) return b.dtQDRT - a.dtQDRT;
    if (b.slRT !== a.slRT) return b.slRT - a.slRT;
    return a.hoTen.localeCompare(b.hoTen, "vi");
  });
  const idxRT = Math.max(0, sortedRT.findIndex((r) => r.ma === maTarget));
  const rankRT = idxRT + 1;
  const tierInfoRT = classifyRankTier(rankRT, totalStaff);

  // Số liệu riêng của nhân viên đang tra cứu
  const recLK = dtLKByMa.get(maTarget) || null;
  const recRT = dtRTByMa.get(maTarget) || null;
  const sk = getSkRecordForMa(skMap, employee?.maNV, maTarget);

  const dtQDLK = recLK && Math.abs(recLK.doanhThuQD) > 0.0001 ? recLK.doanhThuQD : num(sk.doanhThuQDSucKhoe);
  const dtThucLK = recLK ? recLK.doanhThuThuc : 0;
  const revST = dl?.doanhThu && typeof dl.doanhThu === "object" ? dl.doanhThu : {};
  const ptTargetCfg = Math.min(200, Math.max(50, num(caiDat.phanTramTargetLuyKe) || 100));
  const storeTargetLK = (num(revST.targetQuyDoi) || num(revST.targetThuc)) * (ptTargetCfg / 100);
  const defaultTargetPerNV = totalStaff > 0 && storeTargetLK > 0 ? storeTargetLK / totalStaff : 0;
  const targetLK = recLK && recLK.target > 0
    ? recLK.target
    : (num(sk.mucTieuTargetQD) > 0 ? num(sk.mucTieuTargetQD) : 0);
  const effectiveTargetLK = targetLK > 0 ? targetLK : defaultTargetPerNV;
  const ptHTLK = targetLK > 0
    ? (dtQDLK / targetLK) * 100
    : (num(recLK?.phanTramHT) || num(sk.phanTramTarget) || (effectiveTargetLK > 0 ? (dtQDLK / effectiveTargetLK) * 100 : 0));
  const slLK = recLK && Math.abs(recLK.soLuong) > 0.0001 ? recLK.soLuong : num(sk.soLuotBillBanHang);
  const ptTraGop = num(recLK?.phanTramTraGop) || num(sk.phanTramTraGop) || num(sk.phanTramTraCham);
  const gioCong = num(recLK?.gioCong) || num(sk.gioCong) || num(sk.gioCongTaiST);
  const gioCongHoTro = num(recLK?.gioCongHoTro) || num(sk.gioCongHoTroSTKhac);
  const tongGioCong = gioCong + gioCongHoTro;
  const nangSuat = num(recLK?.nangSuat) || num(sk.dtqdGioCong) || (gioCong > 0 && dtQDLK > 0 ? dtQDLK / gioCong : 0);

  const dtQDRT = recRT ? recRT.doanhThuQD : 0;
  const dtThucRT = recRT ? recRT.doanhThuThuc : 0;
  const targetRT = recRT ? recRT.target : 0;
  const ptHTRT = targetRT > 0 ? (dtQDRT / targetRT) * 100 : num(recRT?.phanTramHT);
  const slRT = recRT ? recRT.soLuong : 0;

  // Khoảng cách bậc & chênh lệch làm tròn an toàn (không bao giờ lộ con số chính xác của đồng nghiệp)
  const ranksToTopLK = rankLK > tierInfoLK.topCutoff ? rankLK - tierInfoLK.topCutoff : 0;
  const topAnchorDTLK = sortedLK[Math.max(0, tierInfoLK.topCutoff - 1)]?.dtQDLK || 0;
  const approxGapToTopLK =
    ranksToTopLK > 0 && dtQDLK > 0.001 && topAnchorDTLK > dtQDLK
      ? Math.max(1, Math.ceil(topAnchorDTLK - dtQDLK))
      : 0;

  const ranksAboveBottomLK = rankLK < tierInfoLK.bottomStart ? tierInfoLK.bottomStart - rankLK : 0;
  const ranksToEscapeBottomLK =
    tierInfoLK.tier === "bottom" && tierInfoLK.bottomStart > 1
      ? rankLK - (tierInfoLK.bottomStart - 1)
      : 0;

  const ranksToTopRT = rankRT > tierInfoRT.topCutoff ? rankRT - tierInfoRT.topCutoff : 0;
  const ranksAboveBottomRT = rankRT < tierInfoRT.bottomStart ? tierInfoRT.bottomStart - rankRT : 0;
  const ranksToEscapeBottomRT =
    tierInfoRT.tier === "bottom" && tierInfoRT.bottomStart > 1
      ? rankRT - (tierInfoRT.bottomStart - 1)
      : 0;

  // Điểm sức khỏe cá nhân
  const comp = computeOwnCompetitionSummary(dl, caiDat, maTarget, sk);
  const tiTrong = num(sk.phanTramQuyDoi) || num(recLK?.phanTramQuyDoi) || (tongDTQDLK > 0 ? (Math.max(0, dtQDLK) / tongDTQDLK) * 100 : 0);
  const diemDT = Math.min(100, Math.max(0, ptHTLK || tiTrong * 4));
  const diemSucKhoe = comp.tongMon > 0 ? 0.65 * comp.tbThiDua + 0.35 * diemDT : diemDT;
  const mucSucKhoe = diemSucKhoe >= 70 ? "KHỎE" : diemSucKhoe >= 45 ? "TRUNG BÌNH" : "YẾU";

  return {
    maNV: String(employee?.maNV || maTarget).trim(),
    maTarget,
    hoTen,
    tenSieuThi: tenST,
    ngayRaw,
    ngayStr,
    hasLKRecord: Boolean(recLK || dtQDLK !== 0 || slLK !== 0),
    hasRTRecord: Boolean(recRT),
    hasAnyRealtime,
    dtQDLK,
    dtThucLK,
    targetLK,
    ptHTLK,
    slLK,
    ptTraGop,
    gioCong,
    gioCongHoTro,
    tongGioCong,
    nangSuat,
    dtQDRT,
    dtThucRT,
    targetRT,
    ptHTRT,
    slRT,
    rankLK,
    totalStaff,
    tierLK: tierInfoLK.tier,
    tierLabelLK: tierInfoLK.tierLabel,
    topCutoffLK: tierInfoLK.topCutoff,
    bottomStartLK: tierInfoLK.bottomStart,
    ranksToTopLK,
    approxGapToTopLK,
    ranksAboveBottomLK,
    ranksToEscapeBottomLK,
    rankRT,
    tierRT: tierInfoRT.tier,
    tierLabelRT: tierInfoRT.tierLabel,
    ranksToTopRT,
    ranksAboveBottomRT,
    ranksToEscapeBottomRT,
    diemSucKhoe,
    mucSucKhoe,
    soMonDat: comp.soMonDat,
    tongMon: comp.tongMon,
    monYeuNhat: comp.monYeuNhat,
    monManhNhat: comp.monManhNhat,
    monGanDat: comp.monGanDat,
    monYeuChiTiet: comp.monYeuChiTiet,
  };
}

function formatRankStatusLine(ev, { realtime = false } = {}) {
  if (realtime) {
    if (!ev.hasAnyRealtime) {
      return `🏆 Xếp hạng LK tham chiếu: Hạng ${ev.rankLK}/${ev.totalStaff} (${ev.tierLabelLK})`;
    }
    let extra = "";
    if (ev.tierRT === "middle") {
      extra = ` • cách Top đầu ${ev.ranksToTopRT} bậc, cách Bottom ${ev.ranksAboveBottomRT} bậc`;
    }
    return `🏆 Xếp hạng Realtime: Hạng ${ev.rankRT}/${ev.totalStaff} (${ev.tierLabelRT}${extra})`;
  }
  let extra = "";
  if (ev.tierLK === "middle") {
    extra = ` • cách Top đầu ${ev.ranksToTopLK} bậc, cách Bottom ${ev.ranksAboveBottomLK} bậc`;
  }
  const skPart = ev.diemSucKhoe > 0 ? ` • SK: ${fmtPct(ev.diemSucKhoe)} (${ev.mucSucKhoe})` : "";
  return `🏆 Xếp hạng LK: Hạng ${ev.rankLK}/${ev.totalStaff} (${ev.tierLabelLK}${extra})${skPart}`;
}

export function formatPersonalRevenueText(dataset, employee, { realtimeOnly = false, cheerText = "" } = {}) {
  const ev = evaluateEmployeeStoreRank(dataset, employee);
  const cleanCheer = String(cheerText || "").trim();

  if (realtimeOnly) {
    const lines = [
      `⚡ DOANH THU REALTIME CÁ NHÂN${ev.ngayStr ? ` (${ev.ngayStr})` : ""}`,
      `👤 ${ev.hoTen} (${ev.maNV})${ev.tenSieuThi ? ` • ${ev.tenSieuThi}` : ""}`,
      formatRankStatusLine(ev, { realtime: true }),
      "━━━━━━━━━━━━━━━━━━",
    ];
    if (!ev.hasRTRecord) {
      lines.push("• Chưa có dữ liệu Realtime hôm nay cho bạn.");
    } else {
      lines.push(`• DT Quy đổi: ${fmtNum(ev.dtQDRT)}${ev.targetRT > 0 ? ` / Target ${fmtNum(ev.targetRT)} (${fmtPct(ev.ptHTRT)})` : ""}`);
      if (ev.dtThucRT > 0) lines.push(`• DT Thực: ${fmtNum(ev.dtThucRT)}`);
      lines.push(`• Số lượng / Bill: ${fmtNum(ev.slRT, 0)}`);
    }
    if (cleanCheer) {
      lines.push("━━━━━━━━━━━━━━━━━━");
      lines.push(`🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
    }
    return lines.join("\n");
  }

  const lines = [
    `📊 KẾT QUẢ CÁ NHÂN${ev.ngayStr ? ` (${ev.ngayStr})` : ""}`,
    `👤 ${ev.hoTen} (${ev.maNV})${ev.tenSieuThi ? ` • ${ev.tenSieuThi}` : ""}`,
    formatRankStatusLine(ev, { realtime: false }),
    "━━━━━━━━━━━━━━━━━━",
    "🔹 LŨY KẾ THÁNG:",
  ];

  if (!ev.hasLKRecord) {
    lines.push("• Chưa có dữ liệu lũy kế cho bạn.");
  } else {
    lines.push(`• DT Quy đổi: ${fmtNum(ev.dtQDLK)}${ev.targetLK > 0 ? ` / Target ${fmtNum(ev.targetLK)} (${fmtPct(ev.ptHTLK)})` : ""}`);
    if (ev.dtThucLK > 0) lines.push(`• DT Thực: ${fmtNum(ev.dtThucLK)}`);
    lines.push(`• Số lượng / Bill: ${fmtNum(ev.slLK, 0)}`);
    if (ev.ptTraGop > 0) lines.push(`• Tỷ lệ Trả góp: ${fmtPct(ev.ptTraGop)}`);
    if (ev.gioCong > 0 || ev.gioCongHoTro > 0) {
      const gcParts = [];
      if (ev.gioCong > 0) gcParts.push(`${fmtNum(ev.gioCong, 1)}h tại ST`);
      if (ev.gioCongHoTro > 0) gcParts.push(`${fmtNum(ev.gioCongHoTro, 1)}h hỗ trợ`);
      lines.push(`• Giờ công: ${gcParts.join(" + ")}${ev.nangSuat > 0 ? ` • Năng suất: ${fmtNum(ev.nangSuat)}` : ""}`);
    }
    if (ev.tongMon > 0) {
      lines.push(`• Thi đua ngành hàng: ${ev.soMonDat}/${ev.tongMon} môn đạt`);
    }
  }

  lines.push("");
  lines.push("⚡ REALTIME HÔM NAY:");
  if (!ev.hasRTRecord) {
    lines.push("• Chưa có số Realtime hôm nay.");
  } else {
    lines.push(`• DT Quy đổi: ${fmtNum(ev.dtQDRT)}${ev.targetRT > 0 ? ` / Target ${fmtNum(ev.targetRT)} (${fmtPct(ev.ptHTRT)})` : ""}`);
    if (ev.dtThucRT > 0) lines.push(`• DT Thực: ${fmtNum(ev.dtThucRT)}`);
    lines.push(`• Số lượng / Bill: ${fmtNum(ev.slRT, 0)}`);
  }

  if (cleanCheer) {
    lines.push("━━━━━━━━━━━━━━━━━━");
    lines.push(`🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
  }

  lines.push("━━━━━━━━━━━━━━━━━━");
  lines.push("💡 Gõ menu để xem các lệnh bạn được phép dùng.");
  return lines.join("\n");
}

/**
 * Định dạng kết quả cá nhân tổng hợp ĐA SIÊU THỊ khi nhân viên đóng góp doanh thu ở >= 2 siêu thị
 * (hoặc tự động dùng định dạng 1 siêu thị nếu mảng chỉ có 1 phần tử).
 */
export function formatMultiStorePersonalRevenueText(
  storeEntries = [],
  { realtimeOnly = false, cheerText = "" } = {}
) {
  const list = Array.isArray(storeEntries) ? storeEntries : [];
  if (list.length === 0) {
    return "⚠️ Hiện chưa có dữ liệu siêu thị cho tài khoản của bạn.";
  }
  if (list.length === 1) {
    return formatPersonalRevenueText(list[0].dataset, list[0].employee, { realtimeOnly, cheerText });
  }

  const evals = list.map((m, idx) => {
    const ev = evaluateEmployeeStoreRank(m.dataset, m.employee);
    if (!ev.tenSieuThi) {
      ev.tenSieuThi = getStoreLabelFromEntry(m) || `Siêu thị ${idx + 1}`;
    }
    return ev;
  });

  const primaryEmp = evals[0];
  const tongDTLK = evals.reduce((s, e) => s + e.dtQDLK, 0);
  const tongDTThucLK = evals.reduce((s, e) => s + e.dtThucLK, 0);
  const tongBillLK = evals.reduce((s, e) => s + e.slLK, 0);
  const tongGioCong = evals.reduce((s, e) => s + e.tongGioCong, 0);
  const tongDTRT = evals.reduce((s, e) => s + e.dtQDRT, 0);
  const tongDTThucRT = evals.reduce((s, e) => s + e.dtThucRT, 0);
  const tongBillRT = evals.reduce((s, e) => s + e.slRT, 0);
  const cleanCheer = String(cheerText || "").trim();

  if (realtimeOnly) {
    const lines = [
      `⚡ REALTIME CÁ NHÂN ĐA SIÊU THỊ (${evals.length} siêu thị)`,
      `👤 ${primaryEmp.hoTen} (${primaryEmp.maNV})`,
      "━━━━━━━━━━━━━━━━━━",
      `🌐 TỔNG REALTIME ${evals.length} SIÊU THỊ:`,
      `• Tổng DT Quy đổi RT: ${fmtNum(tongDTRT)}${tongDTThucRT > 0 ? ` • DT Thực: ${fmtNum(tongDTThucRT)}` : ""}`,
      `• Tổng Số lượng / Bill RT: ${fmtNum(tongBillRT, 0)}`,
      "━━━━━━━━━━━━━━━━━━",
    ];
    evals.forEach((ev, idx) => {
      lines.push(`🏪 ${idx + 1}. ${ev.tenSieuThi}${ev.ngayStr ? ` (${ev.ngayStr})` : ""}`);
      lines.push(`   ${formatRankStatusLine(ev, { realtime: true })}`);
      if (!ev.hasRTRecord) {
        lines.push("   • Chưa có dữ liệu Realtime hôm nay.");
      } else {
        lines.push(
          `   • DT QĐ: ${fmtNum(ev.dtQDRT)}${ev.targetRT > 0 ? ` / Target ${fmtNum(ev.targetRT)} (${fmtPct(ev.ptHTRT)})` : ""} • ${fmtNum(ev.slRT, 0)} bill`
        );
      }
      if (idx < evals.length - 1) lines.push("");
    });
    if (cleanCheer) {
      lines.push("━━━━━━━━━━━━━━━━━━");
      lines.push(`🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
    }
    return lines.join("\n").slice(0, 4900);
  }

  const lines = [
    `📊 KẾT QUẢ CÁ NHÂN ĐA SIÊU THỊ (${evals.length} siêu thị)`,
    `👤 ${primaryEmp.hoTen} (${primaryEmp.maNV})`,
    "━━━━━━━━━━━━━━━━━━",
    `🌐 TỔNG ĐÓNG GÓP ${evals.length} SIÊU THỊ:`,
    `• Tổng DT Quy đổi LK: ${fmtNum(tongDTLK)}${tongDTThucLK > 0 ? ` • DT Thực: ${fmtNum(tongDTThucLK)}` : ""}`,
    `• Tổng Số lượng / Bill LK: ${fmtNum(tongBillLK, 0)}${tongGioCong > 0 ? ` • Tổng Giờ công: ${fmtNum(tongGioCong, 1)}h` : ""}`,
    `• Tổng Realtime hôm nay: ${fmtNum(tongDTRT)} (${fmtNum(tongBillRT, 0)} bill)`,
    "━━━━━━━━━━━━━━━━━━",
  ];

  evals.forEach((ev, idx) => {
    lines.push(`🏪 ${idx + 1}. ${ev.tenSieuThi}${ev.ngayStr ? ` (${ev.ngayStr})` : ""}`);
    lines.push(`   ${formatRankStatusLine(ev, { realtime: false })}`);
    if (!ev.hasLKRecord) {
      lines.push("   • Lũy kế: Chưa có dữ liệu.");
    } else {
      const lkExtras = [`${fmtNum(ev.slLK, 0)} bill`];
      if (ev.ptTraGop > 0) lkExtras.push(`TG ${fmtPct(ev.ptTraGop)}`);
      if (ev.tongGioCong > 0) lkExtras.push(`${fmtNum(ev.tongGioCong, 1)}h`);
      if (ev.tongMon > 0) lkExtras.push(`Thi đua ${ev.soMonDat}/${ev.tongMon} môn`);
      lines.push(
        `   • Lũy kế: DT QĐ ${fmtNum(ev.dtQDLK)}${ev.targetLK > 0 ? ` / ${fmtNum(ev.targetLK)} (${fmtPct(ev.ptHTLK)})` : ""} • ${lkExtras.join(" • ")}`
      );
    }
    if (!ev.hasRTRecord) {
      lines.push("   • Realtime: Chưa có số hôm nay.");
    } else {
      lines.push(
        `   • Realtime: DT QĐ ${fmtNum(ev.dtQDRT)}${ev.targetRT > 0 ? ` / ${fmtNum(ev.targetRT)} (${fmtPct(ev.ptHTRT)})` : ""} • ${fmtNum(ev.slRT, 0)} bill`
      );
    }
    if (idx < evals.length - 1) lines.push("");
  });

  if (cleanCheer) {
    lines.push("━━━━━━━━━━━━━━━━━━");
    lines.push(`🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
  }
  lines.push("━━━━━━━━━━━━━━━━━━");
  lines.push("💡 Gõ sk để xem ảnh Hồ sơ sức khỏe từng siêu thị hoặc menu để xem lệnh.");
  return lines.join("\n").slice(0, 4900);
}

export function formatPersonalHealthCaptionText(storeEvaluations = [], { cheerText = "" } = {}) {
  const evals = Array.isArray(storeEvaluations) ? storeEvaluations : [];
  const cleanCheer = String(cheerText || "").trim();
  if (evals.length === 0) return cleanCheer;

  if (evals.length === 1) {
    const ev = evals[0];
    const lines = [
      `📋 Hồ sơ sức khỏe cá nhân: ${ev.hoTen} (${ev.maNV})${ev.tenSieuThi ? ` • ${ev.tenSieuThi}` : ""}`,
      formatRankStatusLine(ev, { realtime: false }),
    ];
    if (cleanCheer) {
      lines.push(`🎭 Góc AI Truyền Lửa:\n${maybeAppendFunCommandHint(cleanCheer, `dm:${ev.maNV || "anon"}`, { probability: 0.2 })}`);
    }
    return lines.join("\n").slice(0, 4900);
  }

  const first = evals[0];
  const lines = [
    `📋 HỒ SƠ SỨC KHỎE ĐA SIÊU THỊ (${evals.length} siêu thị) — ${first.hoTen} (${first.maNV})`,
  ];
  evals.forEach((ev, idx) => {
    lines.push(
      `🏪 ${idx + 1}. ${ev.tenSieuThi || `Siêu thị ${idx + 1}`}: Hạng ${ev.rankLK}/${ev.totalStaff} (${ev.tierLabelLK}) • SK ${fmtPct(ev.diemSucKhoe)} (${ev.mucSucKhoe})`
    );
  });
  if (cleanCheer) {
    lines.push("━━━━━━━━━━━━━━━━━━");
    lines.push(`🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
  }
  return lines.join("\n").slice(0, 4900);
}

export function appendPersonalRankCheerToStoreReport(
  baseText,
  ev,
  { realtime = false, cheerText = "" } = {}
) {
  const title = String(baseText || "").trim();
  if (!ev) return title;
  const rankLine = formatRankStatusLine(ev, { realtime });
  const cleanCheer = String(cheerText || "").trim();
  const blocks = [title, `📍 Vị trí của ${ev.hoTen} (${ev.maNV}): ${rankLine}`];
  if (cleanCheer) {
    blocks.push(`🎭 Góc AI Truyền Lửa:\n${cleanCheer}`);
  }
  return blocks.filter(Boolean).join("\n").slice(0, 4900);
}

// ============================================================================
// GEMINI AI: SINH CÂU BIỂU DƯƠNG / KHUYÊN VƯƠN TOP + CẢNH BÁO BOTTOM / KHÍCH LỆ
// HÀI HƯỚC, ĐA DẠNG PHONG CÁCH MỖI LẦN TRA CỨU
// ============================================================================

const CHEER_GEMINI_MODELS = [
  { model: "gemini-3.5-flash", thinking: { thinkingLevel: "minimal" } },
  { model: "gemini-3.6-flash", thinking: { thinkingLevel: "minimal" } },
  { model: "gemini-3.5-flash-lite", thinking: { thinkingLevel: "minimal" } },
  { model: "gemini-2.5-flash", thinking: { thinkingBudget: 0 } },
];

const cheerModel404Cache = new Map();
const CHEER_404_TTL_MS = 12 * 3600 * 1000;

// Lưu bền vững trên đĩa VPS (JSON) để chống lặp ý/câu chữ & theo dõi biến động hạng/chuỗi phong độ (~1.6KB/NV, 500 NV chỉ ~0.8MB)
const DEFAULT_CHEER_DATA_DIR = process.env.LINE_DATA_DIR || "/var/lib/dmx-line-report";
const MAX_STORED_CHEER_EMPLOYEES = 1000;
const recentStaffCheerHistory = new Map();
let loadedCheerHistoryPath = "";

export function getCheerHistoryFilePath() {
  return process.env.DMX_CHEER_HISTORY_PATH || `${DEFAULT_CHEER_DATA_DIR}/staff-cheer-history.json`;
}

export function resetCheerHistoryCacheForTest() {
  recentStaffCheerHistory.clear();
  loadedCheerHistoryPath = "";
}

function ensureCheerHistoryLoaded() {
  const filePath = getCheerHistoryFilePath();
  if (loadedCheerHistoryPath === filePath) return;
  recentStaffCheerHistory.clear();
  loadedCheerHistoryPath = filePath;
  try {
    if (!existsSync(filePath)) return;
    const raw = readFileSync(filePath, "utf8");
    const parsed = JSON.parse(raw);
    const items = parsed?.employees && typeof parsed.employees === "object" ? parsed.employees : parsed;
    if (items && typeof items === "object") {
      for (const [k, v] of Object.entries(items)) {
        if (!v || typeof v !== "object") continue;
        recentStaffCheerHistory.set(k, {
          styleIndices: Array.isArray(v.styleIndices) ? v.styleIndices.slice(-18) : [],
          formatIndices: Array.isArray(v.formatIndices) ? v.formatIndices.slice(-6) : [],
          hookIndices: Array.isArray(v.hookIndices) ? v.hookIndices.slice(-6) : [],
          fallbackIndices: Array.isArray(v.fallbackIndices) ? v.fallbackIndices.slice(-8) : [],
          texts: Array.isArray(v.texts) ? v.texts.slice(-6) : [],
          snapshots: v.snapshots && typeof v.snapshots === "object" ? v.snapshots : {},
          prepared: v.prepared && typeof v.prepared === "object" ? v.prepared : {},
          updatedAt: Number(v.updatedAt || Date.now()),
        });
      }
    }
  } catch {
    // Bỏ qua lỗi đọc file cũ hoặc test môi trường read-only
  }
}

function persistCheerHistoryToDisk() {
  const filePath = getCheerHistoryFilePath();
  try {
    if (recentStaffCheerHistory.size > MAX_STORED_CHEER_EMPLOYEES) {
      const sorted = [...recentStaffCheerHistory.entries()].sort(
        (a, b) => Number(a[1]?.updatedAt || 0) - Number(b[1]?.updatedAt || 0)
      );
      const dropCount = recentStaffCheerHistory.size - MAX_STORED_CHEER_EMPLOYEES;
      for (let i = 0; i < dropCount; i++) {
        recentStaffCheerHistory.delete(sorted[i][0]);
      }
    }
    const employees = {};
    for (const [k, v] of recentStaffCheerHistory.entries()) {
      employees[k] = {
        styleIndices: (v.styleIndices || []).slice(-18),
        formatIndices: (v.formatIndices || []).slice(-6),
        hookIndices: (v.hookIndices || []).slice(-6),
        fallbackIndices: (v.fallbackIndices || []).slice(-8),
        texts: (v.texts || []).slice(-6),
        snapshots: v.snapshots || {},
        prepared: v.prepared && typeof v.prepared === "object" ? v.prepared : {},
        updatedAt: Number(v.updatedAt || Date.now()),
      };
    }
    mkdirSync(dirname(filePath), { recursive: true });
    const tmp = `${filePath}.${process.pid}.tmp`;
    writeFileSync(tmp, JSON.stringify({ version: 2, updatedAt: Date.now(), employees }), { mode: 0o600 });
    renameSync(tmp, filePath);
  } catch {
    // Không làm gián đoạn trải nghiệm bot nếu ổ đĩa tạm không ghi được
  }
}

const COMEDY_STYLE_LENSES = [
  "Bình luận viên bóng đá cuồng nhiệt (ví bảng xếp hạng ĐMX như giải Ngoại Hạng, đua cúp vô địch và cuộc chiến trụ hạng nghẹt thở phút 90)",
  "Game thủ leo rank eSports (ví doanh số như leo rank Thách Đấu / Cao Thủ, gánh team combat tổng và tránh chuỗi thua rớt xuống Đồng Đoàn)",
  "Kiếm hiệp võ lâm Kim Dung phiên bản Điện Máy Xanh (đại hội võ lâm quần hùng, tuyệt kỹ chốt đơn Tivi - Tủ lạnh, trấn phái bang chủ)",
  "Táo Quân chầu trời cuối năm (Nam Tào - Bắc Đẩu cầm sổ thiên đình soi KPI doanh thu quy đổi với giọng cà khịa duyên dáng)",
  "Bác sĩ chuyên khoa 'Sức Khỏe Doanh Số' ĐMX (bắt mạch KPI, đo huyết áp quy đổi, kê toa vitamin chốt bill & trả chậm)",
  "Đua xe công thức 1 F1 trên đường đua siêu thị (bật DRS tăng tốc ở khúc cua cuối, coi chừng đối thủ sau lưng hít khói hoặc vượt mặt)",
  "Bản tin Dự báo thời tiết siêu thị Điện Máy Xanh (đỉnh bảng nắng đẹp rực rỡ, khu vực giữa bảng gió giật cấp 8 sát vùng áp thấp Bottom)",
  "Thần Tài - Ông Địa vi hành quầy Điện Máy (nhả vía khách chốt combo Tivi - Máy giặt - Gia dụng ầm ầm)",
  "Huấn luyện viên Gym & Thể hình KPI (gánh tạ doanh số, lên cơ bắp quy đổi, đốt mỡ các môn thi đua còn yếu)",
  "Thuyền trưởng hải tặc săn kho báu Target (cưỡi sóng lớn ra khơi, đừng để tàu trôi dạt vào vùng xoáy nước Bottom)",
  "MC Rap Việt thả nhịp gieo vần nhẹ nhàng, bắt tai, vừa hài hước vừa truyền lửa máu chiến cho dân sale ĐMX",
  "Đạo diễn phim hành động bom tấn (nhiệm vụ bất khả thi trên sàn bán hàng, cắt dây bom doanh số đúng giờ vàng)",
  "Đầu bếp MasterChef Điện Máy Xanh (nêm gia vị trả góp, xào nấu đơn bán kèm thơm phức cả siêu thị)",
  "Trung tâm điều khiển tên lửa NASA (phóng tàu vũ trụ lên quỹ đạo Top đầu hay bị lực hút hố đen Bottom kéo tụt)",
  "Thầy phong thủy vui tính xem quẻ mở hàng (phán vận khí chốt đơn, chỉ hướng đứng đón khách sộp tại siêu thị)",
  "Nhà leo núi chinh phục đỉnh Everest ĐMX (cắm cờ đỉnh tuyết Top đầu, cẩn thận sườn dốc trơn trượt về thung lũng Bottom)",
  "Cuộc thi Đường Lên Đỉnh Olympia (bấm chuông Vượt chướng ngại vật, Tăng tốc ngoạn mục về đích)",
  "Phóng viên chiến trường trực tiếp tại quầy thu ngân ĐMX (tường thuật nóng không khí chốt bill từng giờ)",
];

const CHEER_FORMAT_STYLES = [
  {
    key: "vanxuoi",
    instruction: "ĐỊNH DẠNG VĂN XUÔI TẤU HÀI: Viết 2-3 câu tự nhiên, duyên dáng, nhịp nhanh, pha trò cực mặn đúng chất anh em ĐMX.",
  },
  {
    key: "tho",
    instruction: "ĐỊNH DẠNG THƠ CHẾ / LỤC BÁT HÀI HƯỚC: Viết đúng 4 dòng thơ ngắn (lục bát hoặc 4 câu 5-7 chữ gieo vần cực mượt, xuống dòng từng câu) lồng ghép tên, hạng và môn thi đua, đọc lên là cả siêu thị phải cười khoái chí.",
  },
  {
    key: "boique",
    instruction: "ĐỊNH DẠNG GIEO QUẺ CHỐT ĐƠN HÔM NAY: Mở đầu bằng tên Quẻ vui (vd: Quẻ Thượng Cát / Quẻ Nhấn Ga Vượt Đèo / Quẻ Lò Xo Bật Nóc), phán vận doanh số cực hài và chốt bằng 1 'Môn hộ mệnh' cụ thể từ dữ liệu thi đua.",
  },
  {
    key: "breaking",
    instruction: "ĐỊNH DẠNG BẢN TIN BREAKING NEWS / RADIO NỘI BỘ ĐMX: Giật tít nóng hổi kiểu thời sự trực tiếp tại quầy thu ngân rồi bình luận hài hước 1-2 câu cực sắc bén.",
  },
  {
    key: "nhiemvu",
    instruction: "ĐỊNH DẠNG NHIỆM VỤ MINI-QUEST TRONG CA: Giọng game nhập vai giao 1 nhiệm vụ cụ thể siêu thực tế (ưu tiên môn sắp cán đích hoặc mục tiêu bậc/doanh thu) kèm phần thưởng tinh thần hài hước.",
  },
  {
    key: "danhhieu",
    instruction: "ĐỊNH DẠNG PHONG DANH HIỆU & TRAO GIẢI VUI: Đặt 1 biệt danh hài hước gắn với môn tủ hoặc phong độ hiện tại của nhân viên, rồi tung 1-2 câu truyền lửa cực chất.",
  },
];

const OPENING_HOOK_STYLES = [
  "Mở đầu bằng một câu cảm thán gọi tên nhân viên thật bất ngờ và hài hước",
  "Mở đầu bằng một hình ảnh so sánh / ẩn dụ lầy lội ngay câu đầu tiên",
  "Mở đầu bằng cách đọc vang vị trí xếp hạng như bản tin nóng gay cấn",
  "Mở đầu bằng một câu hỏi tu từ dí dỏm khiến nhân viên bật cười",
  "Mở đầu bằng lời phán vui như bắt mạch / xem quẻ doanh số chuẩn không cần chỉnh",
  "Mở đầu bằng âm thanh tượng thanh sôi động (Ting ting, Báo động đỏ, Loa loa, Hú hú...)",
];

function getVietnamTimeContext(now = new Date()) {
  const vnMs = now.getTime() + 7 * 3600 * 1000;
  const vn = new Date(vnMs);
  const hour = vn.getUTCHours();
  const day = vn.getUTCDate();
  const dow = vn.getUTCDay();
  const slot =
    hour >= 5 && hour < 11
      ? "Ca sáng mở hàng (khung giờ nhả vía khai trương, săn bill đầu ngày)"
      : hour >= 11 && hour < 17
        ? "Ca trưa - chiều cao điểm (khung giờ giữ nhiệt, đón sóng khách chiều)"
        : hour >= 17 && hour < 23
          ? "Ca tối phút bù giờ (khung giờ vàng nước rút chốt sổ cuối ngày)"
          : "Khung giờ đêm khuya (cú đêm chăm chỉ soi KPI chuẩn bị cho ca mai)";
  const weekend = dow === 0 || dow === 6 ? "Đang là CUỐI TUẦN (khách đông, thời điểm vàng săn đơn lớn & trả góp)" : "";
  const monthPhase =
    day <= 5
      ? "Đầu tháng (giai đoạn chạy đà mở bát, tạo lợi thế sớm)"
      : day >= 24
        ? "Tuần nước rút CUỐI THÁNG (chung kết tháng, từng đơn hàng đều quý như vàng)"
        : "Giữa tháng (giai đoạn tăng tốc giữ nhịp và vá các môn thi đua còn thiếu)";
  return [slot, weekend, monthPhase].filter(Boolean).join(" • ");
}

export function extractGeminiKeysFromStores(storeEntries = [], extraKey = "") {
  const keys = [];
  const pushKey = (raw) => {
    const k = String(raw || "").trim();
    if (k && k.length >= 20 && !keys.includes(k)) keys.push(k);
  };
  for (const entry of Array.isArray(storeEntries) ? storeEntries : []) {
    const cd = entry?.dataset?.caiDat ?? entry?.caiDat ?? {};
    pushKey(cd.geminiApiKey);
    pushKey(cd.geminiApiKey2);
    pushKey(cd.geminiApiKey3);
  }
  pushKey(extraKey);
  if (typeof process !== "undefined" && process?.env?.GEMINI_API_KEY) {
    pushKey(process.env.GEMINI_API_KEY);
  }
  return keys;
}

function getShortGivenName(hoTen) {
  const parts = String(hoTen || "").trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "bạn";
  if (parts.length === 1) return parts[0];
  return parts[parts.length - 1];
}

function pickFreshIndex(total, usedIndices = []) {
  const used = new Set(usedIndices);
  const candidates = [];
  for (let i = 0; i < total; i++) {
    if (!used.has(i)) candidates.push(i);
  }
  if (candidates.length > 0) {
    return candidates[Math.floor(Math.random() * candidates.length)];
  }
  // Đã đi hết trọn vòng (vd đủ cả 18 nhân vật) -> mở vòng mới, vẫn tránh lặp ngay phần tử cuối cùng vừa dùng
  const lastUsed = usedIndices.length > 0 ? usedIndices[usedIndices.length - 1] : -1;
  const freshCycle = [];
  for (let i = 0; i < total; i++) {
    if (i !== lastUsed || total <= 1) freshCycle.push(i);
  }
  return freshCycle[Math.floor(Math.random() * freshCycle.length)];
}

function pushCycleIndex(arr, idx, cycleSize) {
  const list = Array.isArray(arr) ? arr : [];
  if (list.length >= cycleSize || list.includes(idx)) {
    return [idx];
  }
  return [...list, idx];
}

function computeCheerDataStamp(evals, realtime = false) {
  return (Array.isArray(evals) ? evals : [])
    .map((ev) => {
      const useRT = realtime && ev.hasAnyRealtime;
      const r = useRT ? ev.rankRT : ev.rankLK;
      const dt = Math.round(Number(useRT ? ev.dtQDRT : ev.dtQDLK || 0) * 10) / 10;
      return `${ev.tenSieuThi || ""}|${ev.ngayRaw || ev.ngayStr || ""}|${useRT ? "rt" : "lk"}|${r}|${dt}|${ev.soMonDat || 0}`;
    })
    .join(";");
}

function getEmployeeHistoryState(maKey) {
  ensureCheerHistoryLoaded();
  const key = maKey || "ANON";
  let st = recentStaffCheerHistory.get(key);
  if (!st) {
    st = {
      styleIndices: [],
      formatIndices: [],
      hookIndices: [],
      fallbackIndices: [],
      texts: [],
      snapshots: {},
      prepared: {},
      updatedAt: Date.now(),
    };
    recentStaffCheerHistory.set(key, st);
  }
  if (!Array.isArray(st.styleIndices)) st.styleIndices = [];
  if (!Array.isArray(st.formatIndices)) st.formatIndices = [];
  if (!Array.isArray(st.hookIndices)) st.hookIndices = [];
  if (!Array.isArray(st.fallbackIndices)) st.fallbackIndices = [];
  if (!Array.isArray(st.texts)) st.texts = [];
  if (!st.snapshots || typeof st.snapshots !== "object") st.snapshots = {};
  if (!st.prepared || typeof st.prepared !== "object") st.prepared = {};
  return st;
}

function computeStoreDeltas(evals, historyState, realtime = false) {
  const deltas = [];
  for (const ev of evals) {
    const storeKey = ev.tenSieuThi || "DEFAULT";
    const prev = historyState.snapshots?.[storeKey] || null;
    const useRT = realtime && ev.hasAnyRealtime;
    const curRank = useRT ? ev.rankRT : ev.rankLK;
    const curTier = useRT ? ev.tierRT : ev.tierLK;
    const curDt = useRT ? ev.dtQDRT : ev.dtQDLK;
    const curMon = Number(ev.soMonDat || 0);
    const curNgay = String(ev.ngayRaw || ev.ngayStr || "");

    let rankDelta = 0;
    let dtDelta = 0;
    let monDelta = 0;
    let escapedBottom = false;
    let enteredTop = false;
    let topStreak = curTier === "top" ? 1 : 0;

    if (prev) {
      const prevRank = useRT ? Number(prev.rankRT || 0) : Number(prev.rankLK || 0);
      const prevTier = useRT ? prev.tierRT : prev.tierLK;
      const prevDt = useRT ? Number(prev.dtQDRT || 0) : Number(prev.dtQDLK || 0);
      if (prevRank > 0 && curRank > 0) rankDelta = prevRank - curRank;
      if (curDt > prevDt + 0.5) dtDelta = Math.round((curDt - prevDt) * 10) / 10;
      if (!useRT && curMon > Number(prev.soMonDat || 0)) monDelta = curMon - Number(prev.soMonDat || 0);
      escapedBottom = prevTier === "bottom" && curTier !== "bottom";
      enteredTop = prevTier !== "top" && curTier === "top";
      if (curTier === "top") {
        const prevStreak = Number(prev.topStreak || 0);
        topStreak = prev.ngay && curNgay && prev.ngay !== curNgay ? prevStreak + 1 : Math.max(1, prevStreak);
      }
    }

    deltas.push({ storeKey, rankDelta, dtDelta, monDelta, escapedBottom, enteredTop, topStreak });
  }
  return deltas;
}

function updateSnapshotsInHistory(historyState, evals, deltas) {
  if (!historyState.snapshots) historyState.snapshots = {};
  evals.forEach((ev, idx) => {
    const d = deltas[idx] || {};
    const storeKey = ev.tenSieuThi || "DEFAULT";
    historyState.snapshots[storeKey] = {
      rankLK: ev.rankLK,
      rankRT: ev.rankRT,
      tierLK: ev.tierLK,
      tierRT: ev.tierRT,
      dtQDLK: Math.round(Number(ev.dtQDLK || 0) * 100) / 100,
      dtQDRT: Math.round(Number(ev.dtQDRT || 0) * 100) / 100,
      soMonDat: Number(ev.soMonDat || 0),
      ngay: String(ev.ngayRaw || ev.ngayStr || ""),
      topStreak: Number(d.topStreak || 0),
      updatedAt: Date.now(),
    };
  });
}

function recordEmployeeCheerHistory(
  maKey,
  { styleIdx = -1, formatIdx = -1, hookIdx = -1, fallbackIdx = -1, text = "", evals = null, deltas = null }
) {
  const st = getEmployeeHistoryState(maKey);
  if (styleIdx >= 0) {
    st.styleIndices = pushCycleIndex(st.styleIndices, styleIdx, COMEDY_STYLE_LENSES.length);
  }
  if (formatIdx >= 0) {
    st.formatIndices = pushCycleIndex(st.formatIndices, formatIdx, CHEER_FORMAT_STYLES.length);
  }
  if (hookIdx >= 0) {
    st.hookIndices = pushCycleIndex(st.hookIndices, hookIdx, OPENING_HOOK_STYLES.length);
  }
  if (fallbackIdx >= 0) {
    st.fallbackIndices = pushCycleIndex(st.fallbackIndices, fallbackIdx, 8);
  }
  const clean = String(text || "").trim();
  if (clean) {
    st.texts.push(clean);
    if (st.texts.length > 6) st.texts.shift();
  }
  if (Array.isArray(evals) && Array.isArray(deltas)) {
    updateSnapshotsInHistory(st, evals, deltas);
  }
  st.updatedAt = Date.now();
  persistCheerHistoryToDisk();
}

function formatSubjectHint(ev) {
  const ganDat = Array.isArray(ev?.monGanDat) && ev.monGanDat[0];
  if (ganDat) {
    return ` (môn dễ ăn nhất là ${ganDat.ten} đang ${Math.round(ganDat.pt)}%, nhích nhẹ là cán đích 100%!)`;
  }
  const yeu = Array.isArray(ev?.monYeuNhat) && ev.monYeuNhat[0];
  if (yeu) return ` (nhớ ghé đánh thức môn ${yeu} đang ngủ quên nha!)`;
  return "";
}

function buildFallbackHumorousCheer(evals, { realtime = false, historyState, deltas = [] }) {
  const first = evals[0];
  const ten = getShortGivenName(first.hoTen);

  if (evals.length > 1) {
    const summaries = evals.map((ev) => {
      const r = realtime && ev.hasAnyRealtime ? ev.rankRT : ev.rankLK;
      const tier = realtime && ev.hasAnyRealtime ? ev.tierRT : ev.tierLK;
      const st = ev.tenSieuThi || "Siêu thị";
      if (tier === "top") return `${st} đang chễm chệ Hạng ${r}/${ev.totalStaff} (Top đầu)`;
      if (tier === "middle") return `${st} đang lơ lửng Hạng ${r}/${ev.totalStaff} (cách Top đầu ${realtime && ev.hasAnyRealtime ? ev.ranksToTopRT : ev.ranksToTopLK} bậc, sát nhóm Bottom ${realtime && ev.hasAnyRealtime ? ev.ranksAboveBottomRT : ev.ranksAboveBottomLK} bậc)`;
      return `${st} đang tạm đứng Hạng ${r}/${ev.totalStaff} (nhóm cuối)`;
    });

    const hasTop = evals.some((e) => (realtime && e.hasAnyRealtime ? e.tierRT : e.tierLK) === "top");
    const hasMid = evals.some((e) => (realtime && e.hasAnyRealtime ? e.tierRT : e.tierLK) === "middle");
    const hasBot = evals.some((e) => (realtime && e.hasAnyRealtime ? e.tierRT : e.tierLK) === "bottom");

    const multiTemplates = [
      `Phân thân chi thuật chuẩn dân Điện Máy Xanh đây rồi ${ten} ơi: ${summaries.join("; ")}! ${
        hasMid
          ? "Chỗ nào đang lưng chừng giữa bảng thì bật tăng áp leo thẳng lên Top đầu ngay nha, chứ nhóm Bottom đang phả hơi nóng sát gót chân rồi đó!"
          : hasBot
            ? "Mang ngay vía chốt đơn thần sầu phủ đều sang mọi mặt trận để lật kèo bay vọt khỏi vùng đèn đỏ nào! 🚀🔥"
            : "Đi tới siêu thị nào cũng gánh team còng lưng thế này thì cuối tháng đếm thưởng mỏi tay nha chiến thần! 🏆😂"
      }`,
      `Bản tin đa mặt trận gọi tên ${ten}: ${summaries.join(" • ")}! ${
        hasTop && (hasMid || hasBot)
          ? `Bên kia đã làm trùm Top đầu rồi thì truyền ngay 200% công lực sang kéo nốt mặt trận còn lại lên đỉnh bảng, đừng để trượt chân rơi vào hố Bottom nhé! ⚡😄`
          : hasMid
            ? `Đứng giữa bảng nghe thì mát nhưng hố tử thần Bottom ngay sát vách rồi đó ${ten}, chốt liền vài combo Tivi - Tủ lạnh để bay thẳng lên Top đầu cho an toàn tuyệt đối! 🎯🔥`
            : `Lò xo nén ở nhiều sân càng bật cao gấp bội, mở hàng vài đơn lớn là bảng xếp hạng đảo chiều ngay thôi ${ten} ơi! 💪✨`
      }`,
      `Radar ĐMX bắt sóng "người nhện đa siêu thị" ${ten}: ${summaries.join(" | ")}! ${
        hasMid
          ? "Cảnh báo vui là đứng lơ lửng nhóm giữa rất dễ trượt vỏ chuối lọt xuống Bottom nha, mau nhấn ga vượt qua mấy bậc trước mặt để xông thẳng vào Top đầu nào! 🏎️💨"
          : hasBot
            ? "Đáy bảng chỉ là bàn đạp lấy đà thôi, tung tuyệt chiêu tư vấn trả góp + bán kèm lật kèo ngoạn mục cho anh em lác mắt luôn nhé! 🌟😆"
            : "Phong độ đỉnh của chóp trên mọi nẻo đường siêu thị, giữ chắc ngai vàng đừng cho ai soán ngôi nha! 👑🎉"
      }`,
      `Táo Quân ĐMX soi sổ thấy ${ten} chinh chiến tận ${evals.length} siêu thị: ${summaries.join("; ")}! ${
        hasMid || hasBot
          ? "Nơi nào chưa lên Top đầu thì tranh thủ ca tới săn ngay khách sộp bứt tốc lên đỉnh, quyết không để vùng nguy hiểm Bottom níu áo nha! 🐉🔥"
          : "Sân nào cũng rực sáng trên đỉnh bảng thế này thì đúng chuẩn idol giới chốt đơn Điện Máy Xanh rồi! 🥳👏"
      }`,
    ];
    const idx = pickFreshIndex(multiTemplates.length, historyState.fallbackIndices);
    const chosen = multiTemplates[idx];
    recordEmployeeCheerHistory(first.maTarget, { fallbackIdx: idx, text: chosen, evals, deltas });
    return chosen;
  }

  const ev = first;
  const d0 = deltas[0] || {};
  const useRT = realtime && ev.hasAnyRealtime;
  const rank = useRT ? ev.rankRT : ev.rankLK;
  const total = ev.totalStaff;
  const tier = useRT ? ev.tierRT : ev.tierLK;
  const ranksToTop = useRT ? ev.ranksToTopRT : ev.ranksToTopLK;
  const ranksAboveBot = useRT ? ev.ranksAboveBottomRT : ev.ranksAboveBottomLK;
  const gapHint = !useRT && ev.approxGapToTopLK > 0 ? ` (chỉ cần bồi thêm tầm ~${fmtNum(ev.approxGapToTopLK, 0)} tr QĐ)` : "";
  const stLabel = ev.tenSieuThi ? ` tại ${ev.tenSieuThi}` : "";
  const subjHint = formatSubjectHint(ev);
  const deltaPrefix = d0.escapedBottom
    ? `🎉 CHẤN ĐỘNG! ${ten} vừa thoát khỏi vùng đèn đỏ Bottom ngoạn mục! `
    : d0.rankDelta >= 2
      ? `🚀 Bứt tốc kinh hoàng: ${ten} vừa nhảy vọt +${d0.rankDelta} bậc! `
      : "";

  if (tier === "top") {
    const topBank = [
      `${deltaPrefix}Ối giồi ôi chiến thần ${ten} đang chễm chệ Hạng ${rank}/${total}${stLabel}! Đề nghị siêu thị trải thảm đỏ và kiểm tra lại lưng của ${ten} xem gánh team có mỏi không, nhớ giữ chặt ngai vàng kẻo anh em phía sau đang mài dao phục kích nha!${subjHint} 👑😂`,
      `${deltaPrefix}Loa loa! Đỉnh bảng${stLabel} gọi tên "thánh chốt đơn" ${ten} ở vị trí Hạng ${rank}/${total}! Khách bước vào gặp ${ten} chắc chưa kịp hỏi giá đã gật đầu quẹt thẻ rồi, tiếp tục giữ lửa bá chủ bảng vàng nhé! 🔥🏆`,
      `🔮 Quẻ Thượng Cát gọi tên ${ten} (Hạng ${rank}/${total}${stLabel}): Vận chốt đơn đang đỏ rực như son! Khách hỏi Tivi là dính luôn combo gia dụng, cứ giữ vững tay lái đừng cho đội sau hít khói vượt mặt nhé! ✨😆`,
      `📜 Thơ tặng ${ten} (Hạng ${rank}/${total}${stLabel}):\nĐứng trên đỉnh bảng gió vi vu,\nChốt đơn tới tấp khách mê tít mù.\nGiữ vững ngai vàng đừng lơ là,\nCuối tháng đếm thưởng cười ha ha! 👑🔥`,
      `${deltaPrefix}VAR xác nhận ${ten} đang bay cao ở Hạng ${rank}/${total}${stLabel} không một vết xước! Phong độ tầm này thì Tivi, Tủ lạnh trong kho cứ gọi là bốc hơi vèo vèo, cẩn thận kẻo đội bám đuổi phía dưới bật chế độ lật kèo phút 90 nha! ⚽🥳`,
      `Bác sĩ ĐMX khám hồ sơ của ${ten} (Hạng ${rank}/${total}${stLabel}) xong phán một câu: "Quá khỏe, đề nghị chia bớt vía mở hàng cho đồng đội!". Giữ vững tay lái ở nhóm Top đầu đến hết tháng nhé idol! 🩺✨`,
      `Thần Tài vừa ghé${stLabel} phải ngả mũ trước ${ten} — Hạng ${rank}/${total} đỉnh của chóp! Cứ đà chốt bill mượt như lụa thế này thì cuối tháng mỏi tay đếm thưởng thôi người anh em ơi! 💰😆`,
      `🎯 Nhiệm vụ VIP của ${ten} (Hạng ${rank}/${total}${stLabel}): Bảo vệ ngai vàng Top đầu và dọn nốt các môn thi đua còn lại${subjHint} để lên thẳng hàng huyền thoại siêu thị nha! 🚀🌟`,
    ];
    const idx = pickFreshIndex(topBank.length, historyState.fallbackIndices);
    const chosen = topBank[idx];
    recordEmployeeCheerHistory(ev.maTarget, { fallbackIdx: idx, text: chosen, evals, deltas });
    return chosen;
  }

  if (tier === "middle") {
    const midBank = [
      `${deltaPrefix}Báo động vui cho ${ten}: đứng Hạng ${rank}/${total}${stLabel} nhìn tưởng êm nhưng thực ra chỉ còn cách "hố tử thần Bottom" đúng ${ranksAboveBot} bậc thôi đó! Thay vì đứng hóng gió lưng chừng đèo dễ trượt vỏ chuối xuống đáy, nhích thêm ${ranksToTop} bậc${gapHint} xông thẳng lên Top đầu ngồi cho sang nha!${subjHint} ⚡😂`,
      `🔮 Quẻ Nhấn Ga Vượt Đèo cho ${ten} (Hạng ${rank}/${total}${stLabel}): Phía trên cách Top đầu có ${ranksToTop} bậc${gapHint}, mà sau lưng vùng áp thấp Bottom chỉ cách ${ranksAboveBot} bậc! Chốt ngay 1-2 đơn đẹp${subjHint} là phi thẳng lên ghế VIP! 🏎️🔥`,
      `📜 Thơ cảnh báo vui gửi ${ten} (Hạng ${rank}/${total}${stLabel}):\nGiữa bảng lơ lửng tưởng là êm,\nSau lưng Bottom sát gót thêm ${ranksAboveBot} bậc!\nNhích nhẹ ${ranksToTop} bậc leo lên đỉnh,\nChốt bill rực rỡ hết phần thiên hạ! ⚡😆`,
      `🎯 Mini-Quest ca này của ${ten} (Hạng ${rank}/${total}${stLabel}): Vượt ${ranksToTop} bậc${gapHint} vào Top đầu trước khi nhóm Bottom (chỉ cách ${ranksAboveBot} bậc) kịp kéo áo!${subjHint} Bật chế độ săn khách sộp thôi! 🎮🔥`,
      `Nam Tào soi sổ báo ${ten} đang lơ lửng ở Hạng ${rank}/${total}${stLabel} — leo Top đầu chỉ cách ${ranksToTop} bậc${gapHint} mà sẩy chân ${ranksAboveBot} bậc là lọt thẳng vào nhóm Bottom cầm đèn đỏ! Bật ngay DRS chốt liền 2 đơn ngon bay lên bục vinh quang nhé! 🏎️🔥`,
      `Bác sĩ KPI bắt mạch ${ten} (Hạng ${rank}/${total}${stLabel}): sức đang có mà cứ đứng dạo mát giữa bảng là cực kỳ nguy hiểm vì nhóm Bottom đang phả hơi nóng cách gót chân có ${ranksAboveBot} bậc! Kê đơn chốt gấp combo trả góp để leo ${ranksToTop} bậc lên hội Top đầu nha! 🩺😆`,
      `Alo alo ${ten} ơi, đứng ở Hạng ${rank}/${total}${stLabel} giống y như đứng giữa cầu thang cuốn đang trôi ngược vậy — đứng yên là tự tụt ${ranksAboveBot} bậc xuống khóm Bottom liền! Guồng chân chạy nước rút vượt ${ranksToTop} bậc${gapHint} giành ghế VIP Top đầu ngay thôi! 🏃‍♂️💨`,
      `Bình luận viên ĐMX xin cảnh báo: ${ten} đang giữ Hạng ${rank}/${total}${stLabel}, cách nhóm tranh vô địch Top đầu ${ranksToTop} bậc nhưng nhóm cầm đèn đỏ Bottom đã áp sát chỉ còn ${ranksAboveBot} bậc! Tung cú sút xa chốt đơn lớn bứt hẳn lên Top đầu cho an toàn tuyệt đối nào! ⚽🚀`,
    ];
    const idx = pickFreshIndex(midBank.length, historyState.fallbackIndices);
    const chosen = midBank[idx];
    recordEmployeeCheerHistory(ev.maTarget, { fallbackIdx: idx, text: chosen, evals, deltas });
    return chosen;
  }

  const escapeSteps = Math.max(1, useRT ? ev.ranksToEscapeBottomRT : ev.ranksToEscapeBottomLK);
  const bottomBank = [
    `Đừng lo nha ${ten} ơi, Hạng ${rank}/${total}${stLabel} hiện tại chỉ là thế "lò xo nén sát đất chờ bật tung nóc" thôi! Chỉ cần bứt lên ${escapeSteps} bậc là thoát ngay vùng đèn đỏ${subjHint}, ra quầy nở nụ cười tỏa nắng lụm liền đơn mở màn lật kèo nào! 🌱🚀`,
    `🔮 Quẻ Lò Xo Bật Nóc cho ${ten} (Hạng ${rank}/${total}${stLabel}): Đáy bảng hôm nay là bệ phóng ngày mai! Vượt nhẹ ${escapeSteps} bậc là rời vùng đèn đỏ${subjHint}, Thần Tài đang dẫn khách sộp tới quầy của bạn rồi đó! ✨🍀`,
    `📜 Thơ tiếp sức cho ${ten} (Hạng ${rank}/${total}${stLabel}):\nNén đà một chút chẳng hề chi,\nLò xo bật mạnh sợ điều gì!\nVượt ${escapeSteps} bậc thôi là thoát hiểm,\nMở bát đơn to sáng rực kỳ! 💪😄`,
    `🎯 Nhiệm vụ Lật Kèo của ${ten} (Hạng ${rank}/${total}${stLabel}): Bỏ túi 1-2 bill ngon${subjHint} để nhảy vọt ${escapeSteps} bậc rời khỏi nhóm cuối! Phim hay luôn chờ cú comeback phút chót cho cả siêu thị trầm trồ! ⚽🌟`,
    `Bác sĩ tinh thần ĐMX gửi 1000 viên vitamin may mắn tới ${ten} (Hạng ${rank}/${total}${stLabel})! Ai làm sale cũng có lúc nén đà, quan trọng là giữ cái đầu lạnh và trái tim nóng — chốt ngọt 1-2 bill hôm nay là vượt ${escapeSteps} bậc chia tay khu vực Bottom cái rẹt! 🩺🔥`,
    `Gió đổi chiều bất cứ lúc nào trên sàn Điện Máy Xanh nha ${ten}! Hạng ${rank}/${total}${stLabel} hôm nay chỉ là bước chạy đà lùi 1 bước để tiến 5 bước — nhắm trúng khách tiềm năng chốt gọn vài đơn là bay khỏi nhóm cuối ngay tắp lự! ⛵🔥`,
    `Gửi ngàn cái vỗ vai tiếp sức cho chiến binh ${ten} (Hạng ${rank}/${total}${stLabel})! Đường đua vẫn còn rộng mở, chỉ cách vùng an toàn ${escapeSteps} bậc thôi, bật mood vui vẻ đón khách là vía đơn to tự khắc tìm tới liền! 🎯😊`,
    `Cao thủ võ lâm thường giấu nghề ở hiệp đầu rồi mới tung tuyệt chiêu hiệp sau — ${ten} đang ở Hạng ${rank}/${total}${stLabel} chuẩn bị xuất chiêu lật bàn cờ phải không nào? Bứt phá ${escapeSteps} bậc rời nhóm cuối cho anh em mắt tròn mắt dẹt nhé! 🥋🚀`,
  ];
  const idx = pickFreshIndex(bottomBank.length, historyState.fallbackIndices);
  const chosen = bottomBank[idx];
  recordEmployeeCheerHistory(ev.maTarget, { fallbackIdx: idx, text: chosen, evals, deltas });
  return chosen;
}

function buildStaffCheerPrompts(
  evals,
  { commandKey = "dt", realtime = false, styleLens, formatStyle, hookStyle, recentTexts = [], deltas = [], timeContext = "" }
) {
  const first = evals[0];
  const tenGoi = getShortGivenName(first.hoTen);

  const systemInstruction = [
    `Bạn là "Trợ lý AI Truyền Lửa & Tấu Hài" cực kỳ duyên dáng, mặn mà và thông minh của nội bộ siêu thị Điện Máy Xanh (ĐMX).`,
    `Nhiệm vụ: Dựa trên vị trí xếp hạng, biến động gần đây và chi tiết các môn thi đua của CHÍNH nhân viên đang tra cứu, hãy viết ĐÚNG MỘT lời nhắn ngắn gọn (khoảng 45-105 từ, tối đa 460 ký tự), tiếng Việt tự nhiên, cực kỳ hài hước, dí dỏm đậm chất dân sale Điện Máy Xanh (Tivi, Tủ lạnh, Máy giặt, Máy lạnh, Gia dụng, Trả góp, Bán kèm, Quy đổi...), có 2-4 emoji sinh động.`,
    `QUY TẮC BẮT BUỘC THEO VỊ TRÍ XẾP HẠNG:`,
    `1. Nếu thuộc NHÓM TOP ĐẦU (TOP): Phải BIỂU DƯƠNG nồng nhiệt, khen ngợi cực hài hước đẳng cấp "chiến thần gánh team", nhắc vui giữ vững ngôi cao kẻo đồng đội phía sau phục kích. Nếu có môn tủ đạt cao hãy phong biệt danh vui; nếu còn môn sắp đạt hãy nhắc nhẹ hốt trọn cho hoàn hảo.`,
    `2. Nếu thuộc NHÓM Ở GIỮA (MIDDLE): BẮT BUỘC phải có đủ CẢ 2 Ý trong lời nhắn hài hước: (a) Khuyên nhủ & xúi họ bứt tốc vươn lên Top đầu (nêu khoảng cách bậc/doanh thu hoặc gợi ý đẩy môn sắp cán đích), VÀ (b) CẢNH BÁO hài hước nhưng giật mình rằng họ đang đứng chênh vênh sát mép vực, sắp trượt chân rơi vào nhóm Bottom tới nơi rồi (dựa vào số bậc ít ỏi còn cách nhóm Bottom)!`,
    `3. Nếu thuộc NHÓM CUỐI BẢNG (BOTTOM): Phải KHÍCH LỆ, động viên tinh thần thật ấm áp mà vẫn cực hài hước, duyên dáng, truyền năng lượng tích cực để họ "bật lò xo lật kèo từ đáy bảng" (TUYỆT ĐỐI không chê bai nặng lời, không làm tổn thương hay nản lòng). Nếu có môn gần đạt hoặc môn mạnh, hãy bám vào đó để tiếp thêm tự tin!`,
    `4. TẬN DỤNG DỮ LIỆU THI ĐUA MÔN & BIẾN ĐỘNG: Nếu có biến động hạng/doanh thu (vừa tăng bậc, vừa thoát Bottom, chuỗi Top nhiều ngày) hãy khen/chọc ngay chi tiết đó. Nếu có "Môn sắp cán đích (65%-99%)" hãy ưu tiên gợi ý đẩy môn đó làm kèo dễ ăn nhất; nếu có "Môn tủ (>=100%)" hãy khen trúng phóc; nếu có "Môn đang ngủ quên" hãy nhắc vui nhẹ nhàng.`,
    `5. Nếu nhân viên đóng góp ở NHIỀU SIÊU THỊ: Kết hợp khéo léo vị thế ở các siêu thị đó theo đúng quy tắc từng nhóm.`,
    `6. Không dùng dấu ** Markdown hay tiêu đề thừa, trả về trực tiếp lời nhắn (được phép xuống dòng nếu viết thơ 4 câu).`,
  ].join("\n");

  const storeBlocks = evals.map((ev, idx) => {
    const d = deltas[idx] || {};
    const useRT = realtime && ev.hasAnyRealtime;
    const rank = useRT ? ev.rankRT : ev.rankLK;
    const tier = useRT ? ev.tierRT : ev.tierLK;
    const ranksToTop = useRT ? ev.ranksToTopRT : ev.ranksToTopLK;
    const ranksAboveBot = useRT ? ev.ranksAboveBottomRT : ev.ranksAboveBottomLK;
    const escapeSteps = useRT ? ev.ranksToEscapeBottomRT : ev.ranksToEscapeBottomLK;

    const details = [
      `- Siêu thị ${idx + 1}: ${ev.tenSieuThi || `Siêu thị #${idx + 1}`}`,
      `  + Chế độ tra cứu: ${useRT ? "Realtime hôm nay" : "Lũy kế tháng"} (lệnh: ${commandKey})`,
      `  + Vị trí xếp hạng: Hạng ${rank}/${ev.totalStaff} -> Phân loại: ${
        tier === "top" ? "TOP ĐẦU (cần BIỂU DƯƠNG hài hước)" : tier === "middle" ? "TOP Ở GIỮA (cần KHUYÊN VƯƠN LÊN TOP ĐẦU + CẢNH BÁO SẮP RƠI VÀO NHÓM BOTTOM)" : "TOP CUỐI / BOTTOM (cần KHÍCH LỆ động viên hài hước)"
      }`,
      `  + Doanh thu Quy đổi: ${fmtNum(useRT ? ev.dtQDRT : ev.dtQDLK)} tr${!useRT && ev.ptHTLK > 0 ? ` (Đạt ${fmtPct(ev.ptHTLK)} target)` : ""}${ev.ptTraGop > 0 ? `, Trả góp: ${fmtPct(ev.ptTraGop)}` : ""}`,
      `  + Điểm sức khỏe: ${fmtPct(ev.diemSucKhoe)} (${ev.mucSucKhoe})${ev.tongMon > 0 ? `, Thi đua đạt ${ev.soMonDat}/${ev.tongMon} môn` : ""}`,
    ];

    if (Array.isArray(ev.monManhNhat) && ev.monManhNhat.length > 0) {
      details.push(`  + Môn tủ / Sở trường (>=100%): ${ev.monManhNhat.map((m) => `${m.ten} (${Math.round(m.pt)}%)`).join(", ")}`);
    }
    if (Array.isArray(ev.monGanDat) && ev.monGanDat.length > 0) {
      details.push(
        `  + Môn SẮP CÁN ĐÍCH (kèo dễ ăn nhất, ưu tiên gợi ý đẩy): ${ev.monGanDat
          .map((m) => `${m.ten} (${Math.round(m.pt)}%${m.thieu > 0 ? `, thiếu ${fmtNum(m.thieu, m.loai === "SL" ? 0 : 1)} ${m.loai === "SL" ? "cái" : "tr"}` : ""})`)
          .join(", ")}`
      );
    }
    if (Array.isArray(ev.monYeuChiTiet) && ev.monYeuChiTiet.length > 0) {
      details.push(`  + Môn đang ngủ quên / còn yếu: ${ev.monYeuChiTiet.map((m) => `${m.ten} (${Math.round(m.pt)}%)`).join(", ")}`);
    } else if (Array.isArray(ev.monYeuNhat) && ev.monYeuNhat.length > 0) {
      details.push(`  + Môn có thể đẩy thêm: ${ev.monYeuNhat.join(", ")}`);
    }

    const deltaNotes = [];
    if (d.escapedBottom) deltaNotes.push("VỪA THOÁT KHỎI NHÓM BOTTOM ngoạn mục!");
    if (d.enteredTop) deltaNotes.push("VỪA LỌT VÀO TOP ĐẦU!");
    if (d.rankDelta > 0) deltaNotes.push(`vừa nhảy vọt tăng +${d.rankDelta} bậc so với lần tra trước`);
    else if (d.rankDelta < 0) deltaNotes.push(`vừa tụt ${Math.abs(d.rankDelta)} bậc so với lần tra trước`);
    if (d.dtDelta > 0) deltaNotes.push(`vừa chốt thêm +${d.dtDelta} tr QĐ`);
    if (d.monDelta > 0) deltaNotes.push(`vừa cán đích thêm +${d.monDelta} môn thi đua`);
    if (d.topStreak >= 2) deltaNotes.push(`đang giữ chuỗi ${d.topStreak} ngày liên tiếp ở Top đầu`);
    if (deltaNotes.length > 0) {
      details.push(`  + Diễn biến nóng gần nhất: ${deltaNotes.join("; ")}`);
    }

    if (tier === "middle") {
      details.push(
        `  + Khoảng cách leo Top đầu: còn cách nhóm Top đầu ${ranksToTop} bậc${!useRT && ev.approxGapToTopLK > 0 ? ` (tầm ~${ev.approxGapToTopLK} tr QĐ)` : ""}`
      );
      details.push(
        `  + Cảnh báo sát Bottom: chỉ còn cách nhóm Bottom đúng ${ranksAboveBot} bậc nữa thôi!`
      );
    } else if (tier === "bottom") {
      details.push(`  + Khoảng cách thoát nhóm Bottom: chỉ cần vượt ${Math.max(1, escapeSteps)} bậc để ra khỏi vùng đèn đỏ.`);
    }
    return details.join("\n");
  });

  const userLines = [
    `Nhân viên đang tra cứu: ${first.hoTen} (gọi thân mật là "${tenGoi}").`,
    `Bối cảnh thời điểm hiện tại: ${timeContext || getVietnamTimeContext()}.`,
    `Dữ liệu xếp hạng, biến động & thi đua môn thực tế:`,
    ...storeBlocks,
    ``,
    `YÊU CẦU SÁNG TẠO LẦN NÀY (mã ngẫu nhiên #${Math.floor(100000 + Math.random() * 900000)}):`,
    `- Hóa thân theo phong cách hài hước: ${styleLens}.`,
    `- ${formatStyle?.instruction || CHEER_FORMAT_STYLES[0].instruction}`,
    `- Cách mở câu: ${hookStyle}.`,
  ];

  if (recentTexts.length > 0) {
    userLines.push(
      `- CÁC CÂU ĐÃ GỬI TRƯỚC ĐÓ CHO NHÂN VIÊN NÀY (TUYỆT ĐỐI KHÔNG LẶP LẠI Ý TƯỞNG, HÌNH ẢNH VÍ VON HAY CÁCH DIỄN ĐẠT TƯƠNG TỰ):`,
      ...recentTexts.map((t, i) => `  [${i + 1}] "${t}"`)
    );
  }

  return {
    systemInstruction,
    userPrompt: userLines.join("\n"),
  };
}

/**
 * Sinh câu trả lời hài hước bằng Gemini dựa trên vị trí xếp hạng (Top đầu / Top giữa / Top cuối),
 * chi tiết các môn thi đua, biến động hạng & bối cảnh thời gian, lưu lịch sử JSON trên VPS chống lặp.
 */
const PREPARED_CHEER_TTL_MS = 12 * 3600 * 1000;
const cheerRefillInFlight = new Set();

async function callGeminiForCheer({
  evals,
  commandKey,
  realtime,
  historyState,
  deltas,
  keys,
  preferredModel = "auto",
  fetchImpl = globalThis.fetch,
}) {
  const styleIdx = pickFreshIndex(COMEDY_STYLE_LENSES.length, historyState.styleIndices);
  const formatIdx = pickFreshIndex(CHEER_FORMAT_STYLES.length, historyState.formatIndices);
  const hookIdx = pickFreshIndex(OPENING_HOOK_STYLES.length, historyState.hookIndices);
  const { systemInstruction, userPrompt } = buildStaffCheerPrompts(evals, {
    commandKey,
    realtime,
    styleLens: COMEDY_STYLE_LENSES[styleIdx],
    formatStyle: CHEER_FORMAT_STYLES[formatIdx],
    hookStyle: OPENING_HOOK_STYLES[hookIdx],
    recentTexts: historyState.texts.slice(-4),
    deltas,
    timeContext: getVietnamTimeContext(),
  });

  const orderedModels = [...CHEER_GEMINI_MODELS];
  const cleanPref = String(preferredModel || "auto").trim();
  if (cleanPref && cleanPref !== "auto") {
    const existingIdx = orderedModels.findIndex((m) => m.model === cleanPref);
    if (existingIdx > 0) {
      const [item] = orderedModels.splice(existingIdx, 1);
      orderedModels.unshift(item);
    } else if (existingIdx < 0) {
      orderedModels.unshift({
        model: cleanPref,
        thinking: cleanPref.startsWith("gemini-2.5") ? { thinkingBudget: 0 } : { thinkingLevel: "minimal" },
      });
    }
  }

  for (let mIdx = 0; mIdx < orderedModels.length; mIdx++) {
    const { model, thinking } = orderedModels[mIdx];
    for (let kIdx = 0; kIdx < Math.min(3, keys.length); kIdx++) {
      const apiKey = keys[(mIdx + kIdx + styleIdx) % keys.length];
      const cacheKey404 = `${apiKey}|${model}`;
      const ts404 = cheerModel404Cache.get(cacheKey404);
      if (ts404 && Date.now() - ts404 < CHEER_404_TTL_MS) continue;

      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 6500);
      try {
        const res = await fetchImpl(
          `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
          {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              "x-goog-api-key": apiKey,
            },
            body: JSON.stringify({
              systemInstruction: { parts: [{ text: systemInstruction }] },
              contents: [{ role: "user", parts: [{ text: userPrompt }] }],
              generationConfig: {
                temperature: 1.0,
                topP: 0.95,
                maxOutputTokens: 380,
                thinkingConfig: thinking,
              },
            }),
            signal: controller.signal,
          }
        );
        clearTimeout(timer);

        if (res.status === 404) {
          cheerModel404Cache.set(cacheKey404, Date.now());
          break;
        }
        if (!res.ok) {
          if (res.status >= 500) break;
          continue;
        }
        const data = await res.json();
        const parts = data?.candidates?.[0]?.content?.parts || [];
        const nonThought = parts.filter((p) => p && p.thought !== true && typeof p.text === "string");
        const reply = (nonThought.length > 0 ? nonThought : parts)
          .map((p) => (typeof p?.text === "string" ? p.text : ""))
          .join(" ")
          .replace(/\*\*/g, "")
          .replace(/^["'“”]+|["'“”]+$/g, "")
          .replace(/[ \t]+/g, " ")
          .replace(/\n{3,}/g, "\n\n")
          .trim();

        if (reply && reply.length >= 20) {
          return { text: reply.slice(0, 680), styleIdx, formatIdx, hookIdx };
        }
      } catch {
        clearTimeout(timer);
        break;
      }
    }
  }
  return null;
}

function scheduleBackgroundCheerRefill({ maKey, mode, evals, commandKey, realtime, keys, preferredModel, dataStamp }) {
  const lockKey = `${maKey}|${mode}`;
  if (cheerRefillInFlight.has(lockKey) || !keys.length) return;
  cheerRefillInFlight.add(lockKey);
  Promise.resolve()
    .then(async () => {
      const st = getEmployeeHistoryState(maKey);
      const deltas = computeStoreDeltas(evals, st, realtime);
      const res = await callGeminiForCheer({
        evals,
        commandKey,
        realtime,
        historyState: st,
        deltas,
        keys,
        preferredModel,
        fetchImpl: globalThis.fetch,
      });
      if (res?.text) {
        st.prepared[mode] = {
          text: res.text,
          styleIdx: res.styleIdx,
          formatIdx: res.formatIdx,
          hookIdx: res.hookIdx,
          dataStamp,
          createdAt: Date.now(),
        };
        st.updatedAt = Date.now();
        persistCheerHistoryToDisk();
      }
    })
    .catch(() => {})
    .finally(() => {
      cheerRefillInFlight.delete(lockKey);
    });
}

export async function generateStaffRankCheerMessage({
  employee,
  storeEntries = [],
  storeEvaluations = null,
  commandKey = "dt",
  geminiKeys = [],
  preferredModel = "auto",
  fetchImpl = globalThis.fetch,
  usePreparedCache = true,
  backgroundRefill = true,
} = {}) {
  const realtime = commandKey === "rt" || commandKey === "nvrealtime";
  const mode = realtime ? "rt" : "lk";
  const evals = Array.isArray(storeEvaluations) && storeEvaluations.length > 0
    ? storeEvaluations
    : (Array.isArray(storeEntries) ? storeEntries : []).map((m, idx) => {
        const ev = evaluateEmployeeStoreRank(m.dataset, m.employee || employee);
        if (!ev.tenSieuThi) ev.tenSieuThi = getStoreLabelFromEntry(m) || `Siêu thị ${idx + 1}`;
        return ev;
      });

  if (evals.length === 0) return "";

  const maKey = evals[0].maTarget || normalizeMaNV(employee?.maNV);
  const historyState = getEmployeeHistoryState(maKey);
  const deltas = computeStoreDeltas(evals, historyState, realtime);
  const dataStamp = computeCheerDataStamp(evals, realtime);
  const keys = Array.isArray(geminiKeys) && geminiKeys.length > 0
    ? geminiKeys
    : extractGeminiKeysFromStores(storeEntries);

  // 1. Ưu tiên trả NGAY (~0ms) từ câu đã sinh sẵn khi có dữ liệu mới
  if (usePreparedCache && historyState.prepared?.[mode]?.text) {
    const prep = historyState.prepared[mode];
    const ageMs = Date.now() - Number(prep.createdAt || 0);
    const stampOk = !prep.dataStamp || prep.dataStamp === dataStamp;
    if (stampOk && ageMs >= 0 && ageMs < PREPARED_CHEER_TTL_MS) {
      delete historyState.prepared[mode];
      recordEmployeeCheerHistory(maKey, {
        styleIdx: Number.isInteger(prep.styleIdx) ? prep.styleIdx : -1,
        formatIdx: Number.isInteger(prep.formatIdx) ? prep.formatIdx : -1,
        hookIdx: Number.isInteger(prep.hookIdx) ? prep.hookIdx : -1,
        text: prep.text,
        evals,
        deltas,
      });
      // Âm thầm nạp sẵn câu mới cho lần tra kế tiếp (chỉ chạy khi dùng fetch thật)
      if (backgroundRefill && keys.length > 0 && fetchImpl === globalThis.fetch) {
        scheduleBackgroundCheerRefill({ maKey, mode, evals, commandKey, realtime, keys, preferredModel, dataStamp });
      }
      return prep.text;
    }
  }

  if (keys.length === 0 || typeof fetchImpl !== "function") {
    return buildFallbackHumorousCheer(evals, { realtime, historyState, deltas });
  }

  const generated = await callGeminiForCheer({
    evals,
    commandKey,
    realtime,
    historyState,
    deltas,
    keys,
    preferredModel,
    fetchImpl,
  });

  if (generated?.text) {
    recordEmployeeCheerHistory(maKey, {
      styleIdx: generated.styleIdx,
      formatIdx: generated.formatIdx,
      hookIdx: generated.hookIdx,
      text: generated.text,
      evals,
      deltas,
    });
    if (backgroundRefill && fetchImpl === globalThis.fetch) {
      scheduleBackgroundCheerRefill({ maKey, mode, evals, commandKey, realtime, keys, preferredModel, dataStamp });
    }
    return generated.text;
  }

  return buildFallbackHumorousCheer(evals, { realtime, historyState, deltas });
}

/**
 * Tiền sinh (pre-warm) sẵn lời AI Truyền Lửa cho toàn bộ nhân viên trong siêu thị
 * ngay khi phát hiện có dữ liệu mới, chạy chậm rãi từng người (tránh 429) để khi NV gõ lệnh trả lời ~0ms.
 */
export async function prewarmStoreStaffCheers({
  dataset,
  storeLabel = "",
  geminiKeys = [],
  preferredModel = "auto",
  delayMs = 1200,
  fetchImpl = globalThis.fetch,
  onBatchReady = null,
} = {}) {
  const keys = Array.isArray(geminiKeys) && geminiKeys.length > 0
    ? geminiKeys
    : extractGeminiKeysFromStores([{ dataset }]);
  if (!dataset || dataset.empty || keys.length === 0 || typeof fetchImpl !== "function") {
    return { preparedCount: 0, skippedCount: 0, syncedItems: [] };
  }

  const dl = dataset?.duLieu && typeof dataset.duLieu === "object" ? dataset.duLieu : {};
  const cd = dataset?.caiDat && typeof dataset.caiDat === "object" ? dataset.caiDat : {};
  const rosterMap = new Map();
  const addEmp = (rawMa, rawName) => {
    const ma = normalizeMaNV(rawMa);
    if (!ma || rosterMap.has(ma)) return;
    rosterMap.set(ma, { maNV: String(rawMa || ma).trim(), hoTen: String(rawName || `NV ${ma}`).trim() });
  };
  for (const nv of Array.isArray(cd.danhSachNhanVien) ? cd.danhSachNhanVien : []) addEmp(nv?.maNV, nv?.hoTen);
  for (const r of Array.isArray(dl.doanhThuNhanVien) ? dl.doanhThuNhanVien : []) addEmp(r?.maNV, r?.hoTen);
  for (const r of Array.isArray(dl.doanhThuNhanVienRealtime) ? dl.doanhThuNhanVienRealtime : []) addEmp(r?.maNV, r?.hoTen);

  const staffList = [...rosterMap.values()];
  let preparedCount = 0;
  let skippedCount = 0;
  const syncedItems = [];

  for (const emp of staffList) {
    const ev = evaluateEmployeeStoreRank(dataset, emp);
    if (!ev.tenSieuThi) ev.tenSieuThi = storeLabel || String(dataset?.tenSieuThi || dataset?.donVi || "").trim();
    const maKey = ev.maTarget || normalizeMaNV(emp.maNV);
    if (!maKey) continue;

    const st = getEmployeeHistoryState(maKey);
    const modes = ev.hasAnyRealtime ? ["lk", "rt"] : ["lk"];
    let empUpdated = false;

    for (const mode of modes) {
      const realtime = mode === "rt";
      const dataStamp = computeCheerDataStamp([ev], realtime);
      const existing = st.prepared?.[mode];
      if (existing?.text && existing.dataStamp === dataStamp && Date.now() - Number(existing.createdAt || 0) < PREPARED_CHEER_TTL_MS) {
        skippedCount++;
        continue;
      }

      const deltas = computeStoreDeltas([ev], st, realtime);
      const generated = await callGeminiForCheer({
        evals: [ev],
        commandKey: realtime ? "rt" : "dt",
        realtime,
        historyState: st,
        deltas,
        keys,
        preferredModel,
        fetchImpl,
      });

      if (generated?.text) {
        st.prepared[mode] = {
          text: generated.text,
          styleIdx: generated.styleIdx,
          formatIdx: generated.formatIdx,
          hookIdx: generated.hookIdx,
          dataStamp,
          createdAt: Date.now(),
        };
        st.updatedAt = Date.now();
        preparedCount++;
        empUpdated = true;
      }

      if (delayMs > 0) {
        await new Promise((r) => setTimeout(r, delayMs));
      }
    }

    if (empUpdated) {
      persistCheerHistoryToDisk();
      syncedItems.push({
        ma_nv: maKey,
        state: {
          styles: (st.styleIndices || []).slice(-18),
          formats: (st.formatIndices || []).slice(-6),
          hooks: (st.hookIndices || []).slice(-6),
          fb: (st.fallbackIndices || []).slice(-8),
          texts: (st.texts || []).slice(-6),
          snapshots: st.snapshots || {},
          prepared: st.prepared || {},
        },
      });
      if (typeof onBatchReady === "function" && syncedItems.length >= 10) {
        const batch = syncedItems.splice(0, syncedItems.length);
        await onBatchReady(batch).catch(() => {});
      }
    }
  }

  if (typeof onBatchReady === "function" && syncedItems.length > 0) {
    const batch = syncedItems.splice(0, syncedItems.length);
    await onBatchReady(batch).catch(() => {});
  }

  return { preparedCount, skippedCount, syncedItems };
}

// ============================================================================
// KHUẤY ĐỘNG NHÓM LINE BẢO MẬT (ZERO SỐ LIỆU CÁ NHÂN):
// 1. Câu mồi tấu hài khi gửi DM riêng
// 2. Bắn tin ẩn danh gây tò mò & cột mốc tập thể siêu thị
// 3. Gieo quẻ mở hàng & Mục tiêu chung đầu ca
// 4. Lệnh giải trí boique / nhavia (tự chơi hoặc bói giúp / nhả vía giúp đồng nghiệp)
// ============================================================================

const funPromoLastSentMap = new Map();
const FUN_PROMO_COOLDOWN_MS = 2 * 3600 * 1000;
const FUN_PROMO_LINES = [
  '💡 Mẹo vui: Thử gõ "boique [tên]" hoặc "nhavia [tên]" ngay trong nhóm để gieo quẻ, nhả vía chốt đơn giúp đồng nghiệp nha!',
  '🎲 Lâu lâu đổi gió: Gõ "boique" hoặc "nhavia cho [tên đồng nghiệp]" trong nhóm cho ca làm việc thêm xôm tụ nhé cả nhà!',
  '✨ Bật mí: Nhóm mình có lệnh vui "nhavia [tên]" và "boique [tên]" — ai đang cần vía đơn to cứ nhờ đồng đội nhả vía hộ liền!',
];

export function maybeAppendFunCommandHint(text, scopeKey = "global", { probability = 0.25, cooldownMs = FUN_PROMO_COOLDOWN_MS, force = false } = {}) {
  const clean = String(text || "").trim();
  if (!clean) return clean;
  const key = String(scopeKey || "global");
  const now = Date.now();
  const last = Number(funPromoLastSentMap.get(key) || 0);
  if (!force) {
    if (now - last < cooldownMs) return clean;
    if (Math.random() > probability) return clean;
  }
  funPromoLastSentMap.set(key, now);
  const line = FUN_PROMO_LINES[Math.floor(Math.random() * FUN_PROMO_LINES.length)];
  return `${clean}\n\n${line}`;
}

export function resetFunPromoCooldownForTest() {
  funPromoLastSentMap.clear();
}

const GROUP_TEASER_LINES = [
  "🕵️‍♂️ Nghe phong phanh mật thư ca này có biến động thú vị lắm, mở tin riêng xem liền kẻo nguội nha! 🔥",
  "🤭 Tèo vừa nhét bí kíp chốt đơn vào hộp thư riêng rồi đó, đọc xong nhớ ra quầy nở nụ cười tỏa nắng nhé! ✨",
  "⚡ Bồ câu đưa thư vừa hạ cánh tin nhắn riêng, mở xem hôm nay Tèo hóa thân vai gì chọc bạn nè! 🎭",
  "🔮 Mật thư KPI đã cập bến hộp thư riêng an toàn tuyệt đối — mở ra hít hà năng lượng chốt bill ngay thôi! 🚀",
  "🎬 Đã chuyển phát nhanh hồ sơ riêng tư, bảo mật 100% — đọc xong nhớ bật chế độ săn khách sộp nha! 😄",
  "💌 Tin riêng đã tới tay! Chuyện nội bộ chỉ hai ta biết, còn chuyện chốt đơn to thì để cả siêu thị trầm trồ nhé! 🏆",
  "🚀 Đã thả dù mật thư xuống hộp thư riêng thành công! Mở xem Tèo phán quẻ ca này thế nào liền đi nè! ✨",
  "🎯 Hồ sơ bí mật đã gửi riêng gọn gàng — nạp nhanh vitamin hài hước rồi ra quầy hốt đơn thôi chiến binh! 💪",
];

export function buildGroupPrivateSentTeaser(empName = "", { scopeKey = "" } = {}) {
  const ten = getShortGivenName(empName);
  const teaser = GROUP_TEASER_LINES[Math.floor(Math.random() * GROUP_TEASER_LINES.length)];
  const base = `📩 Đã gửi mật thư KPI + Góc AI Truyền Lửa cho ${ten} qua tin nhắn riêng!\n${teaser}`;
  return maybeAppendFunCommandHint(base, scopeKey, { probability: 0.25 });
}

function stripVietnameseTonesFun(str) {
  return String(str || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/đ/g, "d")
    .replace(/Đ/g, "D")
    .toLowerCase();
}

function cleanTargetColleagueArg(rawArg) {
  let s = String(rawArg || "").trim();
  if (!s) return "";
  s = s.replace(/^[@,:\-–—]+/, "").trim();
  // Gỡ các từ nối tự nhiên: "cho Ánh", "giúp Ánh", "hộ Ánh", "tới Ánh", "gửi Ánh"
  s = s.replace(/^(?:cho|giup|giúp|ho|hộ|toi|tới|gui|gửi|dum|dùm|gium|giùm)\s+/i, "").trim();
  s = s.replace(/^@+/, "").trim();
  return s.slice(0, 40);
}

/**
 * Nhận diện lệnh vui trong nhóm & DM (không cần dấu `/` cũng nhận):
 * - boique / bói quẻ / gieoque / gieo quẻ / xemque / xem quẻ [+ tên đồng nghiệp]
 * - nhavia / nhả vía / xinvia / xin vía / truyenvia / truyền vía [+ tên đồng nghiệp]
 * - quesieuthi / quẻ siêu thị / muctieuca / mục tiêu ca
 */
export function parseFunGroupCommand(rawText) {
  const raw = String(rawText || "").trim();
  if (!raw) return null;
  const noSlash = raw.replace(/^\/+/, "").trim();
  const norm = stripVietnameseTonesFun(noSlash);

  const matchBoi = /^(?:boi\s*que|gieo\s*que|xem\s*que)(?:\s+([\s\S]+))?$/i.exec(norm);
  if (matchBoi) {
    const origRest = noSlash.replace(/^(?:b[oóòỏõọ]i\s*qu[eẻèéẽẹ]|gieo\s*qu[eẻèéẽẹ]|xem\s*qu[eẻèéẽẹ]|boique|gieoque|xemque)/i, "").trim();
    return { kind: "boique", targetRaw: cleanTargetColleagueArg(origRest) };
  }

  const matchVia = /^(?:nha\s*via|xin\s*via|truyen\s*via)(?:\s+([\s\S]+))?$/i.exec(norm);
  if (matchVia) {
    const origRest = noSlash.replace(/^(?:nh[aảàáãạ]\s*v[iíìỉĩị]a|xin\s*v[iíìỉĩị]a|truy[eềếểễệ]n\s*v[iíìỉĩị]a|nhavia|xinvia|truyenvia)/i, "").trim();
    return { kind: "nhavia", targetRaw: cleanTargetColleagueArg(origRest) };
  }

  if (/^(?:que\s*sieu\s*thi|muc\s*tieu\s*ca|que\s*dau\s*ca)$/i.test(norm)) {
    return { kind: "quesieuthi", targetRaw: "" };
  }

  return null;
}

export function resolveColleagueDisplayName(targetRaw, dataset = null) {
  const clean = cleanTargetColleagueArg(targetRaw);
  if (!clean) return "";
  const normTarget = stripVietnameseTonesFun(clean);
  const roster = Array.isArray(dataset?.caiDat?.danhSachNhanVien) ? dataset.caiDat.danhSachNhanVien : [];
  for (const nv of roster) {
    const hoTen = String(nv?.hoTen || "").trim();
    if (!hoTen) continue;
    const normFull = stripVietnameseTonesFun(hoTen);
    const normShort = stripVietnameseTonesFun(getShortGivenName(hoTen));
    if (normFull === normTarget || normShort === normTarget) {
      return getShortGivenName(hoTen);
    }
  }
  return clean;
}

function buildFallbackFunReply({ kind, senderName, targetName, storeLabel }) {
  const sender = getShortGivenName(senderName || "chiến binh");
  const isForOther = Boolean(targetName && stripVietnameseTonesFun(targetName) !== stripVietnameseTonesFun(sender));
  const target = isForOther ? targetName : sender;
  const stPart = storeLabel ? ` tại ${storeLabel}` : "";

  if (kind === "boique") {
    const selfBank = [
      `🔮 Quẻ Thượng Cát cho ${sender}${stPart}: Hôm nay vận chốt đơn đỏ rực! Khách ghé quầy hỏi chơi chơi nhưng lát sau quẹt thẻ combo Tivi + Gia dụng thiệt luôn. Vật phẩm hộ mệnh: nụ cười tươi như hoa hướng dương! ✨😆`,
      `🔮 Quẻ Thần Tài Gõ Cửa gọi tên ${sender}: Giờ vàng sắp tới cực hợp tư vấn Trả góp 0% — khách vừa nghe bạn phân tích là gật đầu cái rụp! Cứ đứng gần lối vào đón khách sộp nha! 💰🔥`,
      `🔮 Quẻ Đại Cát ĐMX phán cho ${sender}: Hôm nay vía bán kèm cực vượng, bán 1 món chính dễ dính thêm 2 món phụ kiện/gia dụng! Nhớ giữ cái đầu lạnh và giọng tư vấn thật ngọt nhé! 🎯✨`,
      `🔮 Quẻ Gió Đông Thổi Đơn cho ${sender}: Quẻ báo hôm nay có quý nhân đi mua Tủ lạnh hoặc Máy giặt ghé đúng ca bạn trực! Chuẩn bị sẵn tâm thế chốt bill to nha! 🚀😄`,
      `🔮 Quẻ Lò Xo Bật Nóc cho ${sender}: Đầu ca hơi êm nhưng càng về cuối ca vía chốt đơn càng nổ giòn tan như bắp rang bơ! Ai hỏi gì cũng cười tươi tiếp chiêu là dính đơn liền! 🌟🔥`,
    ];
    const otherBank = [
      `🔮 ${sender} vừa đốt 3 nén nhang điện tử gieo quẻ giùm ${target}${stPart} nè! Quẻ báo: ĐẠI CÁT HÚT KHÁCH SỘP — sắp có khách vào chốt gọn đơn điện máy to kèm trả góp, ${target} chuẩn bị máy tính bấm bill mỏi tay đi nha! ✨😆`,
      `🔮 Loa loa! ${sender} vừa lắc ống xăm ra Quẻ Thượng Cát gửi tặng ${target}: Hôm nay ${target} có vía "nói câu nào khách chốt câu đó", đặc biệt hợp kèo Tivi & Gia dụng! Nhớ cảm ơn thầy bói ${sender} bằng 1 ly trà sữa cuối ca nha! 🧋🔥`,
      `🔮 ${sender} vừa bấm độn xem quẻ cho ${target}${stPart}: Vận khí chốt đơn của ${target} đang lên đỉnh, khách hỏi giá xong tự giác rút ví luôn! Môn hộ mệnh hôm nay: mời khéo thêm đồ gia dụng bán kèm nhé! 🎯✨`,
      `🔮 Thầy phong thủy ${sender} vừa rút Quẻ Thần Tài cho ${target}: Sắp có luồng khách VIP bước thẳng tới quầy của ${target}! Đứng ngay vị trí đẹp, bật nụ cười 10 điểm là đơn tự bay vào túi! 💰🚀`,
      `🔮 ${sender} gieo quẻ hộ ${target} ra ngay Quẻ Bùng Nổ: Ca này ${target} đánh đâu thắng đó, chốt đơn mượt như lụa! Hôm nay mà về đích rực rỡ thì nhớ chia vía lại cho ${sender} nha! 🌟😄`,
    ];
    const pool = isForOther ? otherBank : selfBank;
    return pool[Math.floor(Math.random() * pool.length)];
  }

  // kind === "nhavia"
  const selfViaBank = [
    `✨⚡ Tèo vừa truyền thẳng 200% luồng VÍA CHỐT ĐƠN SIÊU CẤP cho ${sender}${stPart}! Nhận vía xong là từ giờ tới cuối ca khách gặp ${sender} tự động hỏi mua combo lớn, trả góp duyệt trong 3 nốt nhạc nha! 🚀🔥`,
    `🍀💰 BÙM! Cơn mưa vía Thần Tài vừa đổ thẳng xuống quầy của ${sender}! Khách đi ngang lỡ nhìn vào mắt ${sender} là tự nhiên muốn sắm liền Tivi mới + Máy giặt xịn luôn! ✨😆`,
    `🔥🎯 Nạp đầy bình VÍA MỞ HÀNG cho ${sender}${stPart}! Chúc ${sender} ca này tư vấn mượt như nhung, chốt bill giòn tan liên thanh không kịp thở luôn nha! 💪🌟`,
    `⚡👑 Tèo vừa triệu hồi VÍA BÁN KÈM ĐỈNH CAO gửi riêng cho ${sender}: 1 khách vào là chốt hẳn combo, 2 khách vào là bay luôn kho gia dụng! Ra quầy hốt lộc liền thôi! 🎉🔥`,
  ];
  const otherViaBank = [
    `✨⚡ BÙM! ${sender} vừa vận 200% nội công truyền thẳng luồng VÍA CHỐT ĐƠN SIÊU CẤP sang cho ${target}${stPart}! Nhận vía nóng hổi này xong là ${target} chuẩn bị chốt bill liên thanh tới cuối ca nha! 🚀🔥`,
    `🍀💰 ${sender} vừa hào phóng chia nửa gia tài VÍA THẦN TÀI sang cho ${target}! Chúc ${target} đón toàn khách sộp dễ tính, hỏi 1 câu chốt luôn combo điện máy + trả góp 0% nhé! ✨😆`,
    `🔥👏 Tình đồng đội quá đỉnh: ${sender} vừa bắn tia laser NHẢ VÍA MỞ HÀNG tới thẳng quầy của ${target}${stPart}! ${target} hứng trọn vía này rồi bung lụa chốt đơn rực rỡ cho cả nhóm vỗ tay nào! 🎯🌟`,
    `⚡🎉 Loa loa! ${sender} vừa gửi gói chuyển phát nhanh 1000kg VÍA CHỐT BILL cho ${target}! Từ phút này trở đi khách bước qua cửa từ là tự động đi tìm ${target} để mua hàng nha! 💰🚀`,
  ];
  const pool = isForOther ? otherViaBank : selfViaBank;
  return pool[Math.floor(Math.random() * pool.length)];
}

export async function generateFunGroupReply({
  kind = "boique",
  senderName = "",
  targetName = "",
  storeLabel = "",
  geminiKeys = [],
  preferredModel = "auto",
  fetchImpl = globalThis.fetch,
} = {}) {
  const sender = getShortGivenName(senderName || "chiến binh");
  const isForOther = Boolean(targetName && stripVietnameseTonesFun(targetName) !== stripVietnameseTonesFun(sender));
  const target = isForOther ? targetName : sender;

  if (!Array.isArray(geminiKeys) || geminiKeys.length === 0 || typeof fetchImpl !== "function") {
    return buildFallbackFunReply({ kind, senderName: sender, targetName: target, storeLabel });
  }

  const actionDesc =
    kind === "boique"
      ? isForOther
        ? `${sender} đang gieo quẻ bán hàng giùm đồng nghiệp tên ${target}`
        : `${sender} đang tự gieo quẻ bán hàng hôm nay cho chính mình`
      : isForOther
        ? `${sender} đang nhả vía / truyền vía chốt đơn siêu mạnh sang cho đồng nghiệp tên ${target}`
        : `${sender} đang xin vía chốt đơn đầu ca cho chính mình`;

  const systemInstruction = [
    `Bạn là "Trợ lý Tấu Hài & Nhả Vía" cực duyên dáng của nhóm nội bộ siêu thị Điện Máy Xanh (ĐMX).`,
    `Nhiệm vụ: Viết ĐÚNG MỘT tin nhắn ngắn gọn (2-3 câu, 40-80 từ), cực kỳ hài hước, vui nhộn, tích cực, đậm chất dân bán hàng Điện Máy Xanh (Tivi, Tủ lạnh, Máy giặt, Gia dụng, Trả góp 0%, Bán kèm...), có 2-4 emoji.`,
    `TUYỆT ĐỐI BẢO MẬT: Không nhắc tới bất kỳ con số doanh thu, xếp hạng, Top/Bottom hay KPI thật nào (đây là trò giải trí khuấy động nhóm).`,
    `Không dùng dấu ** Markdown hay tiêu đề thừa, trả về trực tiếp lời nhắn.`,
  ].join("\n");

  const userPrompt = [
    `Tình huống (#${Math.floor(100000 + Math.random() * 900000)}): ${actionDesc}${storeLabel ? ` tại ${storeLabel}` : ""}.`,
    `Bối cảnh thời gian: ${getVietnamTimeContext()}.`,
    kind === "boique"
      ? `Yêu cầu: Đặt 1 tên Quẻ thật hài hước (vd: Quẻ Thượng Cát Hút Khách Sộp, Quẻ Combo Nổ Đơn...), phán vận bán hàng siêu duyên và gợi ý 1 "vật phẩm/hành động hộ mệnh" vui nhộn (nếu làm hộ đồng nghiệp thì chọc nhẹ tình đồng đội giữa ${sender} và ${target}).`
      : `Yêu cầu: Tạo hiệu ứng truyền vía/nhả vía cực sung, hài hước kiểu kiếm hiệp/Thần Tài/game để cả nhóm đọc xong phải bật cười và muốn thả tim (nếu ${sender} nhả vía cho ${target} thì khen vui tình đồng đội).`,
  ].join("\n");

  const models = [
    ...(preferredModel && preferredModel !== "auto" ? [{ model: preferredModel, thinking: { thinkingLevel: "minimal" } }] : []),
    ...CHEER_GEMINI_MODELS,
  ];
  for (let i = 0; i < Math.min(2, models.length); i++) {
    const { model, thinking } = models[i];
    const apiKey = geminiKeys[i % geminiKeys.length];
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 4500);
    try {
      const res = await fetchImpl(
        `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
          body: JSON.stringify({
            systemInstruction: { parts: [{ text: systemInstruction }] },
            contents: [{ role: "user", parts: [{ text: userPrompt }] }],
            generationConfig: { temperature: 1.05, topP: 0.95, maxOutputTokens: 260, thinkingConfig: thinking },
          }),
          signal: controller.signal,
        }
      );
      clearTimeout(timer);
      if (!res.ok) continue;
      const data = await res.json();
      const parts = data?.candidates?.[0]?.content?.parts || [];
      const nonThought = parts.filter((p) => p && p.thought !== true && typeof p.text === "string");
      const text = (nonThought.length ? nonThought : parts)
        .map((p) => (typeof p?.text === "string" ? p.text : ""))
        .join(" ")
        .replace(/\*\*/g, "")
        .replace(/^["'“”]+|["'“”]+$/g, "")
        .replace(/[ \t]+/g, " ")
        .trim();
      if (text && text.length >= 20) return text.slice(0, 500);
    } catch {
      clearTimeout(timer);
    }
  }
  return buildFallbackFunReply({ kind, senderName: sender, targetName: target, storeLabel });
}

const STORE_DAILY_FORTUNE_18_STYLES = [
  (ten) => `⚽ BLV BÓNG ĐÁ GIEO QUẺ — ${ten}: Quẻ "Hattrick Mở Bát"! Hôm nay đội hình ra sân với sơ đồ 4-3-3 tấn công tổng lực: 4 nụ cười tươi, 3 câu tư vấn ngọt, 3 phát chốt combo gọn ơ! Còi khai cuộc vang lên, bung lụa thôi anh em! 🔥`,
  (ten) => `🐉 TÁO QUÂN BÁO MỘNG — ${ten}: Táo Điện Máy vừa cưỡi cá chép xuống truyền Quẻ "Thượng Cát Đỏ Rực"! Hôm nay vía khách sộp bay rợp trời, ai mở miệng mời khéo là khách gật đầu rụp rụp, quầy thu ngân cứ gọi là nổ bill liên thanh! ✨`,
  (ten) => `⚔️ KIẾM HIỆP CHỐT ĐƠN — ${ten}: Quẻ "Độc Cô Cầu Bại"! Toàn bộ cao thủ môn phái ${ten} hôm nay nội công sung mãn, xuất chiêu Tư Vấn Nhẹ Nhàng là thu phục mọi khách hàng khó tính nhất trong vòng 3 nốt nhạc! 🥋🔥`,
  (ten) => `🔮 THẦY PHONG THỦY PHÁN QUẺ — ${ten}: Quẻ "Thần Tài Gõ Cửa"! Hôm nay hướng tốt nhất là hướng về phía cửa đón khách, vật phẩm hộ mệnh là nụ cười 10 điểm và câu chào thật giòn — đảm bảo khách bước vào là tự động muốn sắm đồ mới! 💰✨`,
  (ten) => `👨‍🍳 MASTERCHEF ĐIỆN MÁY — ${ten}: Quẻ "Combo Thơm Phức"! Hôm nay bếp trưởng ${ten} nêm nếm cực chuẩn: 1 phần tư vấn có tâm + 2 muỗng hài hước + chút gia vị trả góp 0%, ra lò toàn siêu phẩm đơn to làm khách mê tít! 🍳🚀`,
  (ten) => `🚀 TRẠM NASA PHÓNG TÊN LỬA — ${ten}: Quẻ "Cất Cánh Thẳng Đứng"! Hệ thống tên lửa ${ten} đã nạp đầy nhiên liệu năng lượng tích cực, đếm ngược 3-2-1 phóng thẳng lên quỹ đạo chốt đơn không phanh! 🌌🔥`,
  (ten) => `🦈 SHARK TANK THƯƠNG VỤ — ${ten}: Quẻ "Chốt Deal Triệu Đô"! Hôm nay khách ghé ${ten} toàn các "cá mập" dễ thương, chỉ cần anh em trình bày mượt là khách rút thẻ đầu tư ngay combo xịn sò không cần suy nghĩ! 💼✨`,
  (ten) => `🎤 MC GAMESHOW KHAI MÀN — ${ten}: Quẻ "Vòng Quay May Mắn"! Xin chào đại gia đình ${ten}, hôm nay ô may mắn quay trúng ngay giải "Khách Đông – Đơn Mượt – Cười Hết Cỡ"! Chơi hết mình nhận lộc đầy tay nhé cả nhà! 🎉😆`,
  (ten) => `📖 CỔ TÍCH THỜI HIỆN ĐẠI — ${ten}: Quẻ "Ông Bụt Ghé Thăm"! Hôm nay ở xứ sở ${ten}, cứ mỗi lần anh em nở nụ cười tiếp khách là phép màu xuất hiện: khách hỏi 1 món lại hứng lên chốt luôn 2 món cho có đôi có cặp! 🌟✨`,
  (ten) => `🎙️ PHÓNG VIÊN CHIẾN TRƯỜNG — ${ten}: Quẻ "Sóng Thần Chốt Bill"! Tin nóng trực tiếp từ ${ten}: bầu không khí đang hừng hực khí thế, dự báo hôm nay quầy thanh toán sẽ hoạt động hết công suất từ sáng tới tối! 📡🔥`,
  (ten) => `🌤️ DỰ BÁO THỜI TIẾT NỘI BỘ — ${ten}: Quẻ "Gió Đông Thổi Lộc"! Bản tin dự báo tại ${ten} hôm nay: nắng đẹp rực rỡ, có mưa rào khách sộp rải rác khắp các quầy hàng, đề nghị anh em chuẩn bị sẵn tinh thần hốt lộc! ☀️💰`,
  (ten) => `🔔 ĐƯỜNG LÊN ĐỈNH OLYMPIA — ${ten}: Quẻ "Tăng Tốc Ngoạn Mục"! Cả đội ${ten} bước vào vòng Khởi Động cực mượt, sẵn sàng bấm chuông Vượt Chướng Ngại Vật và Về Đích với nụ cười rạng rỡ nhất! 🏆⚡`,
  (ten) => `⚡ ANIME SIÊU ANH HÙNG — ${ten}: Quẻ "Bật Mode Siêu Xayda"! Hào quang chốt đơn của toàn đội ${ten} hôm nay sáng chói lòa, độ thân thiện max cấp 100, khách đi ngang lỡ nhìn vào là muốn ghé liền! 💥😄`,
  (ten) => `🎵 RAPPER BẮN FLOW — ${ten}: Quẻ "Nhịp Điệu Nổ Đơn"! Yo yo anh em ${ten} ơi — sáng ra cười tươi đón khách tới chơi, tư vấn mượt mà đơn bay phấp phới, cuối ngày đếm lộc vui quên lối về luôn nha! 🎧🔥`,
  (ten) => `🩺 BÁC SĨ BẮT MẠCH VẬN KHÍ — ${ten}: Quẻ "Mạch Đập Cực Sung"! Bác sĩ vừa đo nhịp tim cả nhà ${ten}: huyết áp chốt đơn cực ổn định, năng lượng dồi dào 200%, kê đơn duy nhất hôm nay là "cười nhiều + tư vấn thật nhiệt"! 💊✨`,
  (ten) => `🕵️ THÁM TỬ SHERLOCK PHÁ ÁN — ${ten}: Quẻ "Manh Mối Khách VIP"! Sherlock soi kính lúp thấy rõ dấu vết của những vị khách cực dễ tính đang tiến thẳng về phía ${ten}, anh em chỉ việc đón tiếp thật chu đáo là phá án chốt bill ngọt xớt! 🔍🎯`,
  (ten) => `🏛️ ĐẤU TRƯỜNG LA MÃ — ${ten}: Quẻ "Chiến Binh Bất Bại"! Cổng đấu trường ${ten} đã mở, các chiến binh áo xanh bước ra với khiên Nhiệt Tình và kiếm Chuyên Nghiệp — hôm nay chắc chắn thắng lớn rực rỡ! 🛡️🔥`,
  (ten) => `🏎️ ĐƯỜNG ĐUA CÔNG THỨC 1 — ${ten}: Quẻ "Đạp Ga Về Đích"! Đèn xanh đã bật tại đường đua ${ten}, cả đội vào cua cực ngọt, giữ tốc độ ổn định và tăng tốc ngoạn mục đón những đơn hàng chất lượng nhất trong ngày! 🏁🚀`,
];

/**
 * Gieo quẻ mở hàng 1 lần/ngày cho cả siêu thị:
 * - TUYỆT ĐỐI không chứa bất kỳ số liệu/target/ngành hàng nào của siêu thị.
 * - Xoay vòng đủ 18 kiểu (18 nhân vật) không lặp lại trong 18 ngày liên tiếp (lưu trên VPS JSON).
 * - Mỗi ngày chỉ gieo đúng 1 quẻ cố định cho mỗi siêu thị/nhóm (gọi lại trong cùng ngày trả đúng quẻ hôm nay).
 */
export function buildStoreShiftOpeningFortune({ dataset = null, storeLabel = "", scopeKey = "", now = new Date() } = {}) {
  const tenST = (storeLabel || String(dataset?.tenSieuThi || dataset?.donVi || "Siêu thị ĐMX").trim()).toUpperCase();
  const vnNow = new Date(now.getTime() + 7 * 3600 * 1000);
  const vnDateKey = vnNow.toISOString().slice(0, 10);
  const histKey = `__STORE_FORTUNE__:${String(scopeKey || tenST).trim().toLowerCase()}`;
  const st = getEmployeeHistoryState(histKey);

  // Mỗi ngày chỉ gieo đúng 1 quẻ cho mỗi siêu thị/nhóm
  if (st.prepared?.dailyFortune?.date === vnDateKey && st.prepared?.dailyFortune?.text) {
    return st.prepared.dailyFortune.text;
  }

  const styleIdx = pickFreshIndex(STORE_DAILY_FORTUNE_18_STYLES.length, st.styleIndices);
  st.styleIndices = pushCycleIndex(st.styleIndices, styleIdx, STORE_DAILY_FORTUNE_18_STYLES.length);

  const dmy = `${String(vnNow.getUTCDate()).padStart(2, "0")}/${String(vnNow.getUTCMonth() + 1).padStart(2, "0")}`;
  const body = STORE_DAILY_FORTUNE_18_STYLES[styleIdx](tenST);
  const msg = maybeAppendFunCommandHint(`☀️ QUẺ MỞ HÀNG NGÀY ${dmy} — ${tenST}
${body}`, scopeKey || tenST, {
    probability: 0.35,
  });

  st.prepared.dailyFortune = { date: vnDateKey, styleIdx, text: msg };
  st.updatedAt = Date.now();
  persistCheerHistoryToDisk();
  return msg;
}

/**
 * Phát hiện biến động ẩn danh gây tò mò trong giờ mở cửa (08:00-22:30 giờ VN)
 * (Đã bỏ hoàn toàn phần báo mốc target ngày; TUYỆT ĐỐI không nêu tên, MSNV hay số tiền cá nhân).
 */
export function detectAnonymousGroupBuzz({ dataset, storeKey = "", storeLabel = "", buzzState = {}, now = new Date() } = {}) {
  if (!dataset || dataset.empty) return [];
  const vnNow = new Date(now.getTime() + 7 * 3600 * 1000);
  const vnMins = vnNow.getUTCHours() * 60 + vnNow.getUTCMinutes();
  // Chỉ bắn biến động ẩn danh trong khung giờ siêu thị đang mở cửa (08:00 - 22:30 giờ VN)
  if (vnMins < 8 * 60 || vnMins > 22 * 60 + 30) return [];

  const cd = dataset?.caiDat && typeof dataset.caiDat === "object" ? dataset.caiDat : {};
  const tenST = storeLabel || String(dataset?.tenSieuThi || dataset?.donVi || "Siêu thị ĐMX").trim();
  const messages = [];

  if (!buzzState[storeKey]) buzzState[storeKey] = {};
  const sb = buzzState[storeKey];

  // Biến động ẩn danh gây tò mò (so với snapshot trước đó trong VPS JSON, cooldown 90 phút/siêu thị)
  const lastAnonTs = Number(sb.lastAnonBuzzAt || 0);
  if (Date.now() - lastAnonTs >= 90 * 60 * 1000) {
    ensureCheerHistoryLoaded();
    const roster = Array.isArray(cd.danhSachNhanVien) ? cd.danhSachNhanVien : [];
    let maxRankJump = 0;
    let escapedBottomCount = 0;
    let newMonCount = 0;

    for (const nv of roster) {
      const ma = normalizeMaNV(nv?.maNV);
      if (!ma) continue;
      const prevSnap = recentStaffCheerHistory.get(ma)?.snapshots?.[tenST];
      if (!prevSnap) continue;
      const ev = evaluateEmployeeStoreRank(dataset, nv);
      const jump = Number(prevSnap.rankLK || 0) > 0 ? Number(prevSnap.rankLK) - Number(ev.rankLK) : 0;
      if (jump > maxRankJump) maxRankJump = jump;
      if (prevSnap.tierLK === "bottom" && ev.tierLK !== "bottom") escapedBottomCount++;
      if (Number(ev.soMonDat || 0) > Number(prevSnap.soMonDat || 0)) newMonCount++;
    }

    if (escapedBottomCount > 0) {
      sb.lastAnonBuzzAt = Date.now();
      messages.push(
        maybeAppendFunCommandHint(
          `🌱 LỘI NGƯỢC DÒNG NGOẠN MỤC tại ${tenST}: Vừa có chiến binh nhà mình âm thầm bật lò xo thoát khỏi vùng đèn đỏ thành công! Tèo giữ bí mật danh tính nhưng đề nghị cả nhóm thả tim chúc mừng ngay nhé! 🚀👏`,
          storeKey,
          { probability: 0.3 }
        )
      );
    } else if (maxRankJump >= 3) {
      sb.lastAnonBuzzAt = Date.now();
      messages.push(
        maybeAppendFunCommandHint(
          `🚨 ĐỊA CHẤN NỘI BỘ tại ${tenST}: Vừa có 1 chiến binh âm thầm nhảy vọt +${maxRankJump} bậc trên bảng vàng! Không tiện nêu tên nhưng cả nhà thử đoán xem cao thủ nào đang giấu nghề nha! 🔥😆`,
          storeKey,
          { probability: 0.3 }
        )
      );
    } else if (newMonCount >= 2) {
      sb.lastAnonBuzzAt = Date.now();
      messages.push(
        maybeAppendFunCommandHint(
          `🎯 TING TING tại ${tenST}: Vừa có thêm ${newMonCount} lượt cán đích 100% môn thi đua mới từ anh em trong đội! Không khí siêu thị đang nóng dần lên rồi đó cả nhà ơi! 🔥✨`,
          storeKey,
          { probability: 0.3 }
        )
      );
    }
  }

  return messages;
}
