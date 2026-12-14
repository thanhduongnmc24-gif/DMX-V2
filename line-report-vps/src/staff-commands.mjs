/**
 * Nhận diện nhân viên theo cấu hình `taiKhoanLine` trong mục Quản lý nhân viên của App ĐMX Hub,
 * kiểm tra quyền lệnh (`lenhBotNhanVienDuocDung`) và xử lý lệnh tương tác trên Bot VPS (nhóm & DM 1:1).
 *
 * Nguyên tắc bảo mật tuyệt đối:
 * - Nhân viên chỉ được dùng các lệnh đã tick chọn trong mục Quản lý nhân viên.
 * - Với lệnh cá nhân (`sk`, `dt`, `rt`), nhân viên chỉ xem được số liệu của CHÍNH MÌNH.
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

  // 1. Dạng phổ biến trong nhóm: QNG-275QT-Vĩ-293044, QNG/275/Loan /201962, QNG/275/Sơn/24939
  const tail4 = /^(.+?)[\s]*[-–—/\s]\s*(\d{4,10})\s*$/.exec(raw);
  if (tail4) {
    const namePart = tail4[1].trim();
    const maNV = tail4[2].trim();
    if (namePart && maNV) return { maNV, namePart, displayName: raw };
  }

  // 2. Dạng MSNV đứng đầu: 24939-Sơn hoặc 24939/Sơn
  const head4 = /^(\d{4,10})\s*[-–—/]\s*(.+)$/.exec(raw);
  if (head4) {
    const maNV = head4[1].trim();
    const namePart = head4[2].trim();
    if (namePart && maNV) return { maNV, namePart, displayName: raw };
  }

  // 3. Dạng MSNV nằm giữa các dấu - hoặc /: QNG/275/24939/Sơn (ưu tiên số 4-10 chữ số cuối cùng để bỏ qua mã siêu thị 3 số)
  const parts = raw.split(/\s*[-–—/]\s*/).map((s) => s.trim()).filter(Boolean);
  for (let i = parts.length - 1; i >= 0; i--) {
    if (/^\d{4,10}$/.test(parts[i])) {
      const maNV = parts[i];
      const namePart = parts.filter((_, idx) => idx !== i).join(" / ").trim() || raw;
      return { maNV, namePart, displayName: raw };
    }
  }

  // 4. Dự phòng MSNV 3 chữ số ở cuối sau dấu - hoặc /
  const tail3 = /^(.+?)\s*[-–—/]\s*(\d{3})\s*$/.exec(raw);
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
 * Khớp người gửi tin nhắn LINE với đúng 1 nhân viên trong `danhSachNhanVien`.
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

export function isArgForbiddenForEmployee(arg, employee) {
  const cleanArg = String(arg || "").trim();
  if (!cleanArg) return false;

  const ownMa = normalizeMaNV(employee?.maNV);
  const argMa = normalizeMaNV(cleanArg);
  if (ownMa && argMa === ownMa) return false;

  const ownName = normalizeMentionKey(employee?.hoTen || "");
  const argName = normalizeMentionKey(cleanArg);
  if (ownName && argName === ownName) return false;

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
  return "⚠️ Tài khoản LINE của bạn đang bị gắn trùng cho nhiều nhân viên trong App ĐMX Hub. Vui lòng báo Quản lý kiểm tra lại mục Quản lý nhân viên.";
}

export function formatForbiddenOtherEmployeeMessage(employee) {
  const ma = String(employee?.maNV || "").trim();
  const ten = String(employee?.hoTen || "").trim();
  return `⛔ Bạn không có quyền xem dữ liệu của nhân viên khác. Bạn chỉ được xem kết quả của chính mình (${ma}${ten ? ` - ${ten}` : ""}).`;
}

export function formatStaffHelpText(employee = null, allowedSet = new Set(DEFAULT_ALLOWED_STAFF_COMMANDS)) {
  const header = employee
    ? `📋 LỆNH ĐƯỢC PHÉP DÙNG — ${employee.hoTen} (${employee.maNV})`
    : "📋 LỆNH TRA CỨU CÁ NHÂN (BOT VPS & BOT OA)";
  return [
    header,
    ...formatSuggestedCommandsLines(allowedSet),
    "🔒 Bạn có thể nhắn riêng cho Bot OA hoặc Bot VPS đều được.",
  ].join("\n");
}

export function formatMyIdText({ senderMid, senderDisplayName, employee = null }) {
  const lines = [
    "🆔 THÔNG TIN LINE CỦA BẠN (BOT VPS)",
    `• LINE ID: ${senderMid || "(Không xác định)"}`,
  ];
  if (senderDisplayName) {
    lines.push(`• Tên hiển thị: ${senderDisplayName}`);
  }
  if (employee) {
    lines.push(`• Đang gắn với NV: ${employee.maNV} - ${employee.hoTen}`);
  } else {
    lines.push("• Trạng thái: Chưa gắn nhân viên (copy LINE ID gửi Quản lý nhập vào Quản lý nhân viên).");
  }
  return lines.join("\n");
}

export function formatGroupMemberIdsDM(groupName, members = [], danhSachNhanVien = []) {
  return formatPasteReadyStaffIdsMessage({ groupName, members, danhSachNhanVien });
}

export function formatPersonalRevenueText(dataset, employee, { realtimeOnly = false } = {}) {
  const dl = dataset?.duLieu && typeof dataset.duLieu === "object" ? dataset.duLieu : {};
  const maTarget = normalizeMaNV(employee?.maNV);
  const hoTen = String(employee?.hoTen || `NV ${maTarget}`).trim();
  const ngayStr = fmtDateVN(dataset?.ngay || "");
  const tenST = String(dataset?.tenSieuThi || "").trim();

  const listLK = Array.isArray(dl.doanhThuNhanVien) ? dl.doanhThuNhanVien : [];
  const listRT = Array.isArray(dl.doanhThuNhanVienRealtime) ? dl.doanhThuNhanVienRealtime : [];
  const skMap = dl.sucKhoeBoSungNhanVien && typeof dl.sucKhoeBoSungNhanVien === "object" ? dl.sucKhoeBoSungNhanVien : {};

  const recLK = listLK.find((r) => normalizeMaNV(r?.maNV) === maTarget) || null;
  const recRT = listRT.find((r) => normalizeMaNV(r?.maNV) === maTarget) || null;
  const sk = skMap[employee?.maNV] || skMap[maTarget] || {};

  const dtQDLK = recLK && Math.abs(num(recLK.doanhThuQD)) > 0.0001 ? num(recLK.doanhThuQD) : num(sk.doanhThuQDSucKhoe);
  const dtThucLK = recLK ? num(recLK.doanhThuThuc) : 0;
  const targetLK = recLK ? num(recLK.target) : 0;
  const ptHTLK = targetLK > 0 ? (dtQDLK / targetLK) * 100 : num(recLK?.phanTramHT);
  const slLK = recLK && Math.abs(num(recLK.soLuong)) > 0.0001 ? num(recLK.soLuong) : num(sk.soLuotBillBanHang);
  const ptTraGop = num(recLK?.phanTramTraGop) || num(sk.phanTramTraGop);
  const gioCong = num(recLK?.gioCong) || num(sk.gioCong);
  const nangSuat = num(recLK?.nangSuat) || (gioCong > 0 && dtQDLK > 0 ? dtQDLK / gioCong : 0);

  const dtQDRT = recRT ? num(recRT.doanhThuQD) : 0;
  const dtThucRT = recRT ? num(recRT.doanhThuThuc) : 0;
  const targetRT = recRT ? num(recRT.target) : 0;
  const ptHTRT = targetRT > 0 ? (dtQDRT / targetRT) * 100 : num(recRT?.phanTramHT);
  const slRT = recRT ? num(recRT.soLuong) : 0;

  if (realtimeOnly) {
    const lines = [
      `⚡ DOANH THU REALTIME CÁ NHÂN${ngayStr ? ` (${ngayStr})` : ""}`,
      `👤 ${hoTen} (${employee?.maNV || maTarget})${tenST ? ` • ${tenST}` : ""}`,
      "━━━━━━━━━━━━━━━━━━",
    ];
    if (!recRT) {
      lines.push("• Chưa có dữ liệu Realtime hôm nay cho bạn.");
    } else {
      lines.push(`• DT Quy đổi: ${fmtNum(dtQDRT)}${targetRT > 0 ? ` / Target ${fmtNum(targetRT)} (${fmtPct(ptHTRT)})` : ""}`);
      if (dtThucRT > 0) lines.push(`• DT Thực: ${fmtNum(dtThucRT)}`);
      lines.push(`• Số lượng / Bill: ${fmtNum(slRT, 0)}`);
    }
    return lines.join("\n");
  }

  const lines = [
    `📊 KẾT QUẢ CÁ NHÂN${ngayStr ? ` (${ngayStr})` : ""}`,
    `👤 ${hoTen} (${employee?.maNV || maTarget})${tenST ? ` • ${tenST}` : ""}`,
    "━━━━━━━━━━━━━━━━━━",
    "🔹 LŨY KẾ THÁNG:",
  ];

  if (!recLK && dtQDLK === 0 && slLK === 0) {
    lines.push("• Chưa có dữ liệu lũy kế cho bạn.");
  } else {
    lines.push(`• DT Quy đổi: ${fmtNum(dtQDLK)}${targetLK > 0 ? ` / Target ${fmtNum(targetLK)} (${fmtPct(ptHTLK)})` : ""}`);
    if (dtThucLK > 0) lines.push(`• DT Thực: ${fmtNum(dtThucLK)}`);
    lines.push(`• Số lượng / Bill: ${fmtNum(slLK, 0)}`);
    if (ptTraGop > 0) lines.push(`• Tỷ lệ Trả góp: ${fmtPct(ptTraGop)}`);
    if (gioCong > 0) lines.push(`• Giờ công: ${fmtNum(gioCong, 1)}h${nangSuat > 0 ? ` • Năng suất: ${fmtNum(nangSuat)}` : ""}`);
  }

  lines.push("");
  lines.push("⚡ REALTIME HÔM NAY:");
  if (!recRT) {
    lines.push("• Chưa có số Realtime hôm nay.");
  } else {
    lines.push(`• DT Quy đổi: ${fmtNum(dtQDRT)}${targetRT > 0 ? ` / Target ${fmtNum(targetRT)} (${fmtPct(ptHTRT)})` : ""}`);
    if (dtThucRT > 0) lines.push(`• DT Thực: ${fmtNum(dtThucRT)}`);
    lines.push(`• Số lượng / Bill: ${fmtNum(slRT, 0)}`);
  }

  lines.push("━━━━━━━━━━━━━━━━━━");
  lines.push("💡 Gõ menu để xem các lệnh bạn được phép dùng.");
  return lines.join("\n");
}
