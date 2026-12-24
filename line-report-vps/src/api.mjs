const WORKER_URL = (process.env.DMX_WORKER_URL ?? "https://dmx-line-bot.thanhduongnmc24.workers.dev").replace(/\/+$/, "");

function getVpsSecret() {
  const secret = String(process.env.VPS_R2_UPLOAD_SECRET ?? process.env.VPS_API_SECRET ?? "").trim();
  if (!secret) {
    throw new Error("Thiếu biến môi trường VPS_R2_UPLOAD_SECRET (đặt trong /etc/dmx-line-report.env).");
  }
  return secret;
}

export function isVpsR2UploadConfigured() {
  return Boolean(String(process.env.VPS_R2_UPLOAD_SECRET ?? process.env.VPS_API_SECRET ?? "").trim());
}

async function vpsJsonRequest(path, { method = "GET", query = {}, body } = {}) {
  const secret = getVpsSecret();
  const url = new URL(path, WORKER_URL);
  for (const [k, v] of Object.entries(query)) {
    if (v !== undefined && v !== null && v !== "") {
      url.searchParams.set(k, String(v));
    }
  }
  const headers = {
    Authorization: `Bearer ${secret}`,
    Accept: "application/json",
  };
  if (body !== undefined) {
    headers["Content-Type"] = "application/json; charset=utf-8";
  }
  const res = await fetch(url, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) {
    const errText = await res.text().catch(() => "");
    throw new Error(`Worker VPS API ${method} ${path} failed (${res.status}): ${errText.slice(0, 220)}`);
  }
  if (res.status === 204) return null;
  const text = await res.text();
  return text ? JSON.parse(text) : null;
}

export async function vpsPollState({ dataVer = 0, schedVer = 0, includeData = true } = {}) {
  const data = await vpsJsonRequest("/api/vps/poll", {
    query: {
      data_ver: dataVer > 0 ? dataVer : 0,
      sched_ver: schedVer > 0 ? schedVer : 0,
      include_data: includeData ? "1" : "0",
    },
  });
  return {
    dataVer: Number(data?.data_ver || 0) || 0,
    schedVer: Number(data?.sched_ver || 0) || 0,
    dataChanged: Boolean(data?.data_changed),
    schedChanged: Boolean(data?.sched_changed),
    candidates: Array.isArray(data?.candidates) ? data.candidates : null,
    schedules: Array.isArray(data?.schedules) ? data.schedules : null,
    reminders: Array.isArray(data?.reminders) ? data.reminders : null,
    groups: Array.isArray(data?.groups) ? data.groups : null,
    stores: Array.isArray(data?.stores) ? data.stores : null,
  };
}

export async function vpsFetchSchedulesAndReminders() {
  const data = await vpsJsonRequest("/api/vps/schedules-and-reminders");
  return {
    schedules: Array.isArray(data?.schedules) ? data.schedules : [],
    reminders: Array.isArray(data?.reminders) ? data.reminders : [],
    groups: Array.isArray(data?.groups) ? data.groups : [],
    stores: Array.isArray(data?.stores) ? data.stores : [],
  };
}

export async function vpsCheckScheduleActive(id) {
  const data = await vpsJsonRequest("/api/vps/schedule-active", { query: { id } });
  return Boolean(data?.active);
}

export async function vpsMarkScheduleSent(id) {
  await vpsJsonRequest("/api/vps/schedule-mark", {
    method: "POST",
    body: { id, lan_gui_cuoi: new Date().toISOString() },
  });
}

export async function vpsBindGroup({ maHash, lineGroupId, tenNhom }) {
  const data = await vpsJsonRequest("/api/vps/group-bind", {
    method: "POST",
    body: {
      ma_hash: maHash,
      line_group_id: lineGroupId,
      ten_nhom: String(tenNhom || "Nhóm LINE").slice(0, 120),
    },
  });
  if (!data?.nguoi_dung_id) {
    throw new Error("Mã gắn nhóm không đúng hoặc đã hết hạn.");
  }
  return {
    nguoiDungId: String(data.nguoi_dung_id),
    oaBound: Boolean(data.oa_bound),
  };
}

export async function vpsAutoPairGroup({ lineGroupId, tenNhom }) {
  const data = await vpsJsonRequest("/api/vps/auto-pair-group", {
    method: "POST",
    body: {
      line_group_id: lineGroupId,
      ten_nhom: String(tenNhom || "").trim().slice(0, 120),
    },
  });
  return {
    paired: Boolean(data?.paired),
    already: Boolean(data?.already),
    nguoiDungId: String(data?.nguoi_dung_id || ""),
  };
}

export async function vpsCheckSentImage({ lineGroupId, nguoiDungId, sieuThiId, loai }) {
  const data = await vpsJsonRequest("/api/vps/sent-image", {
    query: { gid: lineGroupId, uid: nguoiDungId, sid: sieuThiId, loai },
  });
  return data?.record || null;
}

export async function vpsMarkSentImage({ lineGroupId, nguoiDungId, sieuThiId, loai, phienBanAnh }) {
  await vpsJsonRequest("/api/vps/sent-image", {
    method: "POST",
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

export async function vpsClaimScanJob() {
  const data = await vpsJsonRequest("/api/vps/scan-jobs/claim", { method: "POST" });
  return data?.job || null;
}

export async function vpsDownloadScanImage(r2Key) {
  const secret = getVpsSecret();
  const url = new URL("/api/vps/scan-jobs/image", WORKER_URL);
  url.searchParams.set("key", String(r2Key || ""));
  const res = await fetch(url, {
    method: "GET",
    headers: { Authorization: `Bearer ${secret}` },
  });
  if (!res.ok) {
    throw new Error(`Tải ảnh tạm thất bại (${res.status})`);
  }
  const buf = Buffer.from(await res.arrayBuffer());
  const contentType = res.headers.get("Content-Type") || "image/jpeg";
  return { buffer: buf, contentType };
}

export async function vpsCompleteScanJob({ id, status, tomTat, ketQuaJson = "", loi = "" }) {
  await vpsJsonRequest("/api/vps/scan-jobs/complete", {
    method: "POST",
    body: {
      id,
      status,
      tom_tat: tomTat,
      ket_qua_json: ketQuaJson,
      loi,
    },
  });
}

export async function vpsClaimAiReportJob() {
  const data = await vpsJsonRequest("/api/vps/ai-jobs/claim", { method: "POST", body: {} });
  return data?.job || null;
}

export async function vpsCompleteAiReportJob({
  id,
  status = "done",
  tieuDe = "",
  noiDung = "",
  tomTat = "",
  nguon = "",
  soTin = 0,
  loi = "",
}) {
  await vpsJsonRequest("/api/vps/ai-jobs/complete", {
    method: "POST",
    body: {
      id,
      status,
      tieu_de: tieuDe,
      noi_dung: noiDung,
      tom_tat: tomTat,
      nguon,
      so_tin: soTin,
      loi,
    },
  });
}

export async function vpsLoadStoreDataset(userId, sieuThiId) {
  const data = await vpsJsonRequest("/api/vps/store-dataset", {
    query: { uid: userId, sid: sieuThiId },
  });
  return {
    store: data?.store || null,
    days: Array.isArray(data?.days) ? data.days : [],
    monthlyStaffDTQD: Array.isArray(data?.monthlyStaffDTQD) ? data.monthlyStaffDTQD : [],
  };
}

export async function vpsFetchSyncCandidates() {
  const data = await vpsJsonRequest("/api/vps/sync-candidates");
  return Array.isArray(data?.candidates) ? data.candidates : [];
}

/**
 * Tải ảnh JPEG vừa dựng trên VPS lên Cloudflare R2 (thông qua Worker /api/vps/r2-upload)
 * để Bot OA trả lời lệnh (`doanhthu`, `realtime`, `suckhoe`, `sk <msnv>`...) luôn có ảnh mới nhất.
 */
export async function uploadRenderedImageToR2({ userId, sieuThiId, loai, ngay, jpegBuffer }) {
  const secret = String(process.env.VPS_R2_UPLOAD_SECRET ?? process.env.VPS_API_SECRET ?? "").trim();
  if (!secret || !jpegBuffer?.length) return { ok: false, skipped: true };
  const url = new URL("/api/vps/r2-upload", WORKER_URL);
  url.searchParams.set("uid", String(userId));
  url.searchParams.set("sid", String(sieuThiId));
  url.searchParams.set("loai", String(loai));
  url.searchParams.set("ngay", String(ngay));

  const res = await fetch(url, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${secret}`,
      "Content-Type": "image/jpeg",
    },
    body: jpegBuffer,
  });
  if (!res.ok) {
    const errText = await res.text().catch(() => "");
    throw new Error(`VPS R2 upload ${loai} failed (${res.status}): ${errText.slice(0, 180)}`);
  }
  return await res.json().catch(() => ({ ok: true }));
}

/**
 * Nhờ Cloudflare Worker (Bot OA) gửi tin nhắn riêng danh sách `MSNV | Họ tên | LINE_ID`
 * tới đúng tài khoản LINE của Admin (đã liên kết qua lệnh `lienket`).
 */
export async function vpsPushStaffIdsToAdminOA({ lineGroupId, nguoiDungId, sieuThiId, groupName, text }) {
  const data = await vpsJsonRequest("/api/vps/push-staff-ids", {
    method: "POST",
    body: {
      line_group_id: String(lineGroupId || ""),
      nguoi_dung_id: String(nguoiDungId || ""),
      sieu_thi_id: String(sieuThiId || ""),
      group_name: String(groupName || "Nhóm LINE").slice(0, 120),
      text: String(text || "").slice(0, 4800),
    },
  });
  return { pushed: Boolean(data?.pushed), reason: String(data?.reason || "") };
}

export async function vpsSyncCheerCache(items = []) {
  if (!Array.isArray(items) || items.length === 0) return { ok: true, count: 0 };
  return vpsJsonRequest("/api/vps/cheer-cache", {
    method: "POST",
    body: { items },
  });
}

export async function vpsRecordSkLookup(items = []) {
  const list = Array.isArray(items) ? items : items ? [items] : [];
  if (list.length === 0) return { ok: true, recorded: 0 };
  return vpsJsonRequest("/api/vps/sk-lookup-log", {
    method: "POST",
    body: { items: list },
  });
}
