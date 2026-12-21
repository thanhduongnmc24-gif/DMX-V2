import { chmod, mkdir, readFile, rename, writeFile } from "node:fs/promises";
import { dirname } from "node:path";

const DEFAULT_DATA_DIR = process.env.LINE_DATA_DIR || "/var/lib/dmx-line-report";
const RETENTION_MS = 48 * 3600 * 1000;

export function getStateFilePath() {
  return process.env.DMX_STATE_PATH || `${DEFAULT_DATA_DIR}/bot-state.json`;
}

function emptyState() {
  return {
    groupBinders: {},
    groupLastSeen: {},
    groupCommandLastSeen: {},
    dmCommandLastSeen: {},
    trackedMentions: [],
    selfReportChannel: null,
    renderedVersions: {},
    groupBuzzSent: {},
    groupShiftFortuneSent: {},
  };
}

export async function loadBotState(filePath = getStateFilePath()) {
  try {
    const raw = await readFile(filePath, "utf8");
    const parsed = JSON.parse(raw);
    return {
      groupBinders: parsed?.groupBinders && typeof parsed.groupBinders === "object" ? parsed.groupBinders : {},
      groupLastSeen: parsed?.groupLastSeen && typeof parsed.groupLastSeen === "object" ? parsed.groupLastSeen : {},
      groupCommandLastSeen:
        parsed?.groupCommandLastSeen && typeof parsed.groupCommandLastSeen === "object"
          ? parsed.groupCommandLastSeen
          : {},
      dmCommandLastSeen:
        parsed?.dmCommandLastSeen && typeof parsed.dmCommandLastSeen === "object"
          ? parsed.dmCommandLastSeen
          : {},
      trackedMentions: Array.isArray(parsed?.trackedMentions) ? parsed.trackedMentions : [],
      selfReportChannel:
        parsed?.selfReportChannel && typeof parsed.selfReportChannel === "object" && parsed.selfReportChannel.mid
          ? parsed.selfReportChannel
          : null,
      renderedVersions:
        parsed?.renderedVersions && typeof parsed.renderedVersions === "object" ? parsed.renderedVersions : {},
      groupBuzzSent:
        parsed?.groupBuzzSent && typeof parsed.groupBuzzSent === "object" ? parsed.groupBuzzSent : {},
      groupShiftFortuneSent:
        parsed?.groupShiftFortuneSent && typeof parsed.groupShiftFortuneSent === "object" ? parsed.groupShiftFortuneSent : {},
    };
  } catch {
    return emptyState();
  }
}

export async function saveBotState(state, filePath = getStateFilePath()) {
  const cutoff = Date.now() - RETENTION_MS;
  const cleaned = {
    groupBinders: state.groupBinders || {},
    groupLastSeen: state.groupLastSeen || {},
    groupCommandLastSeen: state.groupCommandLastSeen || {},
    dmCommandLastSeen: state.dmCommandLastSeen || {},
    trackedMentions: (state.trackedMentions || [])
      .filter((item) => item && (!item.notified || Number(item.createdAt || 0) >= cutoff))
      .slice(-200),
    selfReportChannel:
      state.selfReportChannel && state.selfReportChannel.mid ? state.selfReportChannel : null,
    renderedVersions:
      state.renderedVersions && typeof state.renderedVersions === "object" ? state.renderedVersions : {},
    groupBuzzSent:
      state.groupBuzzSent && typeof state.groupBuzzSent === "object" ? state.groupBuzzSent : {},
    groupShiftFortuneSent:
      state.groupShiftFortuneSent && typeof state.groupShiftFortuneSent === "object" ? state.groupShiftFortuneSent : {},
  };

  await mkdir(dirname(filePath), { recursive: true });
  const tmp = `${filePath}.${process.pid}.tmp`;
  await writeFile(tmp, JSON.stringify(cleaned, null, 2), { mode: 0o600 });
  await chmod(tmp, 0o600).catch(() => {});
  await rename(tmp, filePath);
}

export function getBinderForGroup(state, groupMid) {
  const key = String(groupMid || "").toLowerCase();
  if (!key) return null;
  for (const [k, v] of Object.entries(state.groupBinders || {})) {
    if (k.toLowerCase() === key && v?.binderMid) return v;
  }
  return null;
}

export function setBinderForGroup(state, groupMid, info) {
  const key = String(groupMid || "").trim();
  if (!key || !info?.binderMid) return;
  if (!state.groupBinders) state.groupBinders = {};
  state.groupBinders[key] = {
    binderMid: String(info.binderMid),
    binderName: String(info.binderName || ""),
    groupName: String(info.groupName || ""),
    nguoiDungId: String(info.nguoiDungId || ""),
    boundAt: Number(info.boundAt || Date.now()),
  };
}
