/**
 * Xử lý tạo & đọc metadata MENTION đúng chuẩn LINE (@evex-dev/linejs v3.6.5):
 * - Tag cả nhóm (@all): { S, E, A: "1" }
 * - Tag đích danh thành viên (@Tên): { S, E, M: "<userMid>" }
 */

export function normalizeMentionKey(value) {
  return String(value || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "d")
    .toLowerCase()
    .replace(/\s+/g, " ")
    .trim();
}

function isWordBoundaryBefore(text, index) {
  if (index <= 0) return true;
  const prev = text[index - 1];
  return /[\s([{\-–—:;,/•|"'«“]/.test(prev);
}

function isWordBoundaryAfter(text, endIndex) {
  if (endIndex >= text.length) return true;
  const next = text[endIndex];
  return /[\s.,!?:;)\]}'"»”\-–—/\n\r]/.test(next);
}

/**
 * Quét văn bản để tìm `@all` và `@<Tên hiển thị thành viên>` trong nhóm LINE,
 * trả về danh sách MENTIONEES kèm `contentMetadata` (chỉ có khi tìm thấy ít nhất 1 tag hợp lệ).
 *
 * @param {string} rawText
 * @param {Array<{ mid: string, displayName: string, overrideName?: string }>} members
 */
export function buildMentionPayload(rawText, members = []) {
  const text = String(rawText || "");
  if (!text.includes("@")) {
    return { text, mentionees: [], contentMetadata: undefined };
  }

  // Chuẩn bị danh sách tên ứng viên theo độ dài giảm dần (ưu tiên khớp tên dài hơn trước)
  const candidates = [];
  for (const m of Array.isArray(members) ? members : []) {
    const mid = String(m?.mid || "").trim();
    if (!mid) continue;
    const names = [m.overrideName, m.displayName]
      .map((s) => String(s || "").trim())
      .filter((s) => s.length >= 1);
    const seen = new Set();
    for (const label of names) {
      const norm = normalizeMentionKey(label);
      if (!norm || seen.has(norm)) continue;
      seen.add(norm);
      candidates.push({
        mid,
        label,
        lower: label.toLowerCase(),
        norm,
      });
    }
  }
  candidates.sort((a, b) => b.label.length - a.label.length);

  const mentionees = [];
  let cursor = 0;

  while (cursor < text.length) {
    const atIdx = text.indexOf("@", cursor);
    if (atIdx === -1) break;

    if (!isWordBoundaryBefore(text, atIdx)) {
      cursor = atIdx + 1;
      continue;
    }

    const rest = text.slice(atIdx + 1);

    // 1. Kiểm tra @all (không phân biệt hoa thường)
    const allMatch = /^(all)(?=$|[\s.,!?:;)\]}'"»”\-–—/\n\r])/i.exec(rest);
    if (allMatch) {
      const endIdx = atIdx + 1 + allMatch[1].length;
      mentionees.push({
        S: String(atIdx),
        E: String(endIdx),
        A: "1",
      });
      cursor = endIdx;
      continue;
    }

    // 2. Kiểm tra khớp tên thành viên trong nhóm (@Tên)
    let matched = null;
    const restLower = rest.toLowerCase();

    // Ưu tiên khớp chính xác (có dấu, không phân biệt hoa thường)
    for (const c of candidates) {
      if (restLower.startsWith(c.lower) && isWordBoundaryAfter(text, atIdx + 1 + c.label.length)) {
        matched = { mid: c.mid, length: c.label.length };
        break;
      }
    }

    // Dự phòng: khớp không phân biệt dấu tiếng Việt (VD: @Nguyen Van A khớp "Nguyễn Văn A")
    if (!matched) {
      for (const c of candidates) {
        if (rest.length < c.label.length) continue;
        // Thử cắt đúng độ dài hoặc mở rộng nhẹ nếu tổ hợp dấu tạo chênh lệch độ dài
        const sliceSame = rest.slice(0, c.label.length);
        if (
          normalizeMentionKey(sliceSame) === c.norm &&
          isWordBoundaryAfter(text, atIdx + 1 + sliceSame.length)
        ) {
          matched = { mid: c.mid, length: sliceSame.length };
          break;
        }
      }
    }

    if (matched) {
      const endIdx = atIdx + 1 + matched.length;
      mentionees.push({
        S: String(atIdx),
        E: String(endIdx),
        M: matched.mid,
      });
      cursor = endIdx;
      continue;
    }

    cursor = atIdx + 1;
  }

  if (mentionees.length === 0) {
    return { text, mentionees: [], contentMetadata: undefined };
  }

  // Giới hạn tối đa 50 mentionees/tin theo quy định LINE
  const capped = mentionees.slice(0, 50);
  return {
    text,
    mentionees: capped,
    contentMetadata: {
      MENTION: JSON.stringify({ MENTIONEES: capped }),
    },
  };
}

/**
 * Đọc danh sách user MID được tag từ một tin nhắn đến trong nhóm LINE.
 * Hỗ trợ cả tag cá nhân (M) và tag cả nhóm (@all -> A:"1").
 */
export function extractIncomingMentions(message, groupMemberMids = [], botMid = "") {
  const raw = message?.raw || message || {};
  const meta = raw.contentMetadata || message?.contentMetadata || {};
  const senderMid = String(message?.from?.id || raw.from || "").trim();
  const messageId = String(raw.id || message?.id || "").trim();
  const createdAtRaw = Number(raw.createdTime ?? message?.createdTime ?? 0);
  const createdAt = Number.isFinite(createdAtRaw) && createdAtRaw > 0 ? createdAtRaw : Date.now();
  const text = String(message?.text ?? raw.text ?? "");

  let rawList = [];
  if (typeof meta?.MENTION === "string" && meta.MENTION.trim()) {
    try {
      const parsed = JSON.parse(meta.MENTION);
      if (Array.isArray(parsed?.MENTIONEES)) {
        rawList = parsed.MENTIONEES;
      }
    } catch {
      rawList = [];
    }
  }

  let isAll = false;
  const targets = new Set();

  for (const item of rawList) {
    if (!item || typeof item !== "object") continue;
    if (item.A) {
      isAll = true;
    } else if (typeof item.M === "string" && item.M.trim()) {
      const mid = item.M.trim();
      if (mid !== senderMid && mid !== botMid) {
        targets.add(mid);
      }
    }
  }

  if (isAll) {
    for (const m of Array.isArray(groupMemberMids) ? groupMemberMids : []) {
      const mid = String(m || "").trim();
      if (mid && mid !== senderMid && mid !== botMid) {
        targets.add(mid);
      }
    }
  }

  return {
    messageId,
    senderMid,
    createdAt,
    text,
    isAll,
    targetMids: Array.from(targets).slice(0, 80),
  };
}

function formatGioPhutVN(ms) {
  const parts = new Intl.DateTimeFormat("vi-VN", {
    timeZone: "Asia/Ho_Chi_Minh",
    hour: "2-digit",
    minute: "2-digit",
    day: "2-digit",
    month: "2-digit",
    hourCycle: "h23",
  }).formatToParts(new Date(ms));
  const get = (t) => parts.find((p) => p.type === t)?.value || "";
  return `${get("hour")}:${get("minute")} ${get("day")}/${get("month")}`;
}

/**
 * Tạo nội dung tin nhắn riêng gửi DUY NHẤT cho tài khoản đã gắn nhóm,
 * kèm nội dung tin nhắn gốc và danh sách người được tag nhưng chưa trả lời.
 */
export function formatUnrepliedPrivateReport(record, { groupName, senderName, missingNames }) {
  const total = Array.isArray(record.targetMids) ? record.targetMids.length : missingNames.length;
  const replied = Math.max(0, total - missingNames.length);
  const waitMin = Number(record.waitMinutes || 30);
  const preview = String(record.text || "").trim().replace(/\s+/g, " ").slice(0, 350);
  const tagKind = record.isAll ? " (@all)" : "";

  const lines = [
    `⏰ BÁO CÁO CHƯA TRẢ LỜI (sau ${waitMin} phút)`,
    `👥 Nhóm: ${groupName || record.groupName || "Nhóm LINE"}`,
    `👤 Người tag${tagKind}: ${senderName || record.senderName || "Thành viên"} (${formatGioPhutVN(record.createdAt)})`,
    `📝 Nội dung tin nhắn:`,
    `"${preview || "(Không có văn bản)"}"`,
    ``,
    `📊 Đã phản hồi: ${replied}/${total} người`,
    `⚠️ Chưa trả lời (${missingNames.length} người):`,
    ...missingNames.map((n) => `• ${n}`),
  ];

  return lines.join("\n").slice(0, 4800);
}

/**
 * Tạo bản tổng hợp gửi riêng cho chủ gắn nhóm khi gõ lệnh /chuatraloi.
 */
export function formatPendingSummaryDM(records, { groupName, resolveName }) {
  if (!records.length) {
    return `✅ Nhóm "${groupName}": hiện không có tin nhắn nào bị tag mà chưa có người trả lời.`;
  }
  const blocks = [`📋 DANH SÁCH CHƯA TRẢ LỜI — ${groupName}`];
  for (const rec of records.slice(0, 8)) {
    const repliedSet = new Set(rec.repliedMids || []);
    const missing = (rec.targetMids || []).filter((mid) => !repliedSet.has(mid));
    if (!missing.length) continue;
    const names = missing.map((mid) => resolveName(mid, rec.targetNames?.[mid]));
    const preview = String(rec.text || "").trim().replace(/\s+/g, " ").slice(0, 140);
    blocks.push(
      `\n🕒 ${formatGioPhutVN(rec.createdAt)} • ${rec.senderName || "Thành viên"}${rec.isAll ? " (@all)" : ""}\n` +
      `📝 "${preview}"\n` +
      `⚠️ Chưa trả lời (${names.length}/${rec.targetMids.length}): ${names.join(", ")}`
    );
  }
  return blocks.join("\n").slice(0, 4800);
}
