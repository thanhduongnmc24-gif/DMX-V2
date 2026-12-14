/**
 * Nhận diện nhân viên theo cấu hình `taiKhoanLine` trong mục Quản lý nhân viên của App ĐMX Hub
 * và xử lý các lệnh tra cứu cá nhân trên Bot VPS (cả trong nhóm lẫn chat riêng 1:1).
 *
 * Nguyên tắc bảo mật tuyệt đối:
 * - Nhân viên chỉ được xem dữ liệu của CHÍNH MÌNH (theo tài khoản LINE đã gắn).
 * - Không bao giờ trả kết quả của nhân viên khác, kể cả khi cố tình nhập mã NV khác.
 */

import { normalizeMentionKey } from "./mentions.mjs";

const LINE_MID_REGEX = /^[uU][0-9a-f]{16,64}$/;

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

  const tailMatch = /^(.+?)\s*[-–—/]\s*(\d{3,10})\s*$/.exec(raw);
  if (tailMatch) {
    const namePart = tailMatch[1].trim();
    const maNV = tailMatch[2].trim();
    if (namePart && maNV) return { maNV, namePart, displayName: raw };
  }

  const headMatch = /^(\d{3,10})\s*[-–—/]\s*(.+)$/.exec(raw);
  if (headMatch) {
    const maNV = headMatch[1].trim();
    const namePart = headMatch[2].trim();
    if (namePart && maNV) return { maNV, namePart, displayName: raw };
  }

  return null;
}

/**
 * Tạo tin nhắn gửi riêng cho Admin (qua Bot OA hoặc dự phòng Bot VPS) với danh sách
 * `MSNV | Họ tên | LINE_ID, Tên hiển thị` sẵn sàng copy-paste thẳng vào mục
 * "Dán nhanh nhiều nhân viên" trên App ĐMX Hub.
 */
export function formatPasteReadyStaffIdsMessage({ groupName = "Nhóm LINE", members = [], danhSachNhanVien = [] } = {}) {
  const list = (Array.isArray(members) ? members : []).filter((m) => m?.mid);
  if (list.length === 0) {
    return `⚠️ Không đọc được danh sách thành viên của nhóm "${groupName}".`;
  }

  const staffByMa = new Map();
  for (const nv of Array.isArray(danhSachNhanVien) ? danhSachNhanVien : []) {
    const ma = normalizeMaNV(nv?.maNV);
    if (ma) staffByMa.set(ma, nv);
  }

  const matchedLines = [];
  const unmatchedLines = [];

  for (const m of list) {
    const rawName = String(m.overrideName || m.displayName || "").trim();
    const altName = String(m.displayName || "").trim();
    const parsed = parseMemberNameAndMsnv(rawName) || (altName !== rawName ? parseMemberNameAndMsnv(altName) : null);

    // Gộp LINE MID + Tên hiển thị (để cả Bot VPS lẫn Bot OA đều nhận diện chính xác khi nhân viên nhắn riêng)
    const idTokens = [String(m.mid).trim()];
    if (altName && !idTokens.includes(altName)) idTokens.push(altName);
    if (rawName && rawName !== altName && !idTokens.includes(rawName)) idTokens.push(rawName);
    const idField = idTokens.join(", ");

    if (parsed) {
      const existing = staffByMa.get(normalizeMaNV(parsed.maNV));
      const hoTen = String(existing?.hoTen || parsed.namePart).trim();
      matchedLines.push(`${parsed.maNV} | ${hoTen} | ${idField}`);
    } else {
      unmatchedLines.push(`• ${rawName || "Thành viên"}: ${m.mid}`);
    }
  }

  matchedLines.sort((a, b) => a.localeCompare(b, "vi"));

  const blocks = [
    `📋 DANH SÁCH ID + MSNV — ${groupName}`,
    `Copy nguyên đoạn dưới → App ĐMX Hub → Quản lý nhân viên → 📋 Dán nhanh → Lưu:`,
    "",
  ];

  if (matchedLines.length > 0) {
    blocks.push(...matchedLines);
  } else {
    blocks.push("(Chưa có thành viên nào đặt tên theo dạng Tên-MSNV hoặc Tên/MSNV)");
  }

  if (unmatchedLines.length > 0) {
    blocks.push("");
    blocks.push(`⚠️ Chưa có MSNV trong tên LINE (${unmatchedLines.length} người):`);
    blocks.push(...unmatchedLines);
  }

  return blocks.join("\n").slice(0, 4800);
}

/**
 * Khớp người gửi tin nhắn LINE với đúng 1 nhân viên trong `danhSachNhanVien`.
 * - Ưu tiên 1: khớp chính xác LINE ID (`u...` cho Bot VPS hoặc `U...` cho Bot OA) -> an toàn tuyệt đối.
 * - Ưu tiên 2: khớp tên hiển thị / biệt danh LINE (không phân biệt dấu & hoa thường).
 * - Nếu có >= 2 nhân viên trùng cấu hình -> trả về `ambiguous` (từ chối trả số liệu).
 * - Nếu không khớp ai -> trả về `unlinked` (không đoán bừa theo `hoTen`).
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

  // 1. Ưu tiên khớp chính xác LINE ID (`u...` / `U...`)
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

  // 2. Dự phòng khớp tên hiển thị LINE / biệt danh LINE đã khai báo trong `taiKhoanLine`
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
 * Phân tích lệnh tương tác nhân viên trên Bot VPS.
 * - Trong nhóm: bắt buộc có dấu `/` ở đầu để không bắt nhầm chat thường (`allowNoSlash = false`).
 * - Trong chat riêng 1:1: chấp nhận cả có `/` lẫn không có `/` (`allowNoSlash = true`).
 */
export function parseStaffCommand(rawText, { allowNoSlash = false } = {}) {
  const text = String(rawText || "").trim();
  if (!text) return null;
  if (!allowNoSlash && !text.startsWith("/")) return null;
  const match = allowNoSlash
    ? /^\/?([a-zA-Z0-9_]+)(?:\s+([\s\S]+))?$/.exec(text)
    : /^\/([a-zA-Z0-9_]+)(?:\s+([\s\S]+))?$/.exec(text);
  if (!match) return null;

  const cmd = match[1].toLowerCase();
  const arg = String(match[2] || "").trim();

  if (cmd === "myid" || cmd === "id") {
    return { kind: "myid", cmd, arg };
  }
  if (cmd === "idnv" || cmd === "dsid" || cmd === "layid") {
    return { kind: "list_member_ids", cmd, arg };
  }
  if (cmd === "menu" || cmd === "help" || cmd === "lenh") {
    return { kind: "help", cmd, arg };
  }
  if (cmd === "sk" || cmd === "suckhoe" || cmd === "hoso") {
    return { kind: "personal_health", cmd, arg };
  }
  if (cmd === "dt" || cmd === "doanhthu" || cmd === "luyke" || cmd === "lk" || cmd === "msnv") {
    return { kind: "personal_revenue", cmd, arg };
  }
  if (cmd === "rt" || cmd === "realtime") {
    return { kind: "personal_realtime", cmd, arg };
  }
  return null;
}

/**
 * Kiểm tra nếu nhân viên truyền tham số (VD: `/sk 116719`) thì tham số đó có phải của người khác hay không.
 * - Không truyền tham số -> hợp lệ (mặc định xem của chính mình).
 * - Truyền đúng mã NV của chính mình -> hợp lệ.
 * - Truyền mã NV hoặc tên người khác -> BỊ CHẶN!
 */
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
  return `⛔ Bạn chỉ được xem kết quả của chính mình (${ma}${ten ? ` - ${ten}` : ""}), không thể tra cứu số liệu của nhân viên khác.`;
}

export function formatStaffHelpText(employee = null) {
  const header = employee
    ? `📋 LỆNH TRA CỨU CÁ NHÂN — ${employee.hoTen} (${employee.maNV})`
    : "📋 LỆNH TRA CỨU CÁ NHÂN (BOT VPS & BOT OA)";
  return [
    header,
    "• /sk hoặc suckhoe — Xem ảnh hồ sơ sức khỏe cá nhân",
    "• /dt hoặc doanhthu — Xem doanh thu Lũy kế & Realtime cá nhân",
    "• /rt hoặc realtime — Xem doanh thu Realtime hôm nay của bạn",
    "• /myid — Lấy mã LINE ID để gắn vào Quản lý nhân viên",
    "🔒 Bạn có thể nhắn riêng cho Bot OA hoặc Bot VPS đều được. Kết quả chỉ trả riêng cho chính bạn.",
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

/**
 * Tạo báo cáo văn bản cá nhân CHỈ chứa số liệu của đúng `employee` (tuyệt đối không kèm số liệu NV khác).
 */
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
  lines.push("💡 Gõ sk để xem ảnh Hồ sơ sức khỏe chi tiết của riêng bạn.");
  return lines.join("\n");
}
