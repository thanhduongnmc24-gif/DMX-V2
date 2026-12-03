const SUPABASE_URL = (process.env.SUPABASE_URL ?? "https://isxrxeaxytyiydxiwvuc.supabase.co").replace(/\/+$/, "");
const WORKER_URL = (process.env.DMX_WORKER_URL ?? "https://dmx-line-bot.thanhduongnmc24.workers.dev").replace(/\/+$/, "");

function getSupabaseSecretKey() {
  const key = String(process.env.SUPABASE_SECRET_KEY ?? process.env.SUPABASE_SERVICE_ROLE_KEY ?? "").trim();
  if (!key) {
    throw new Error("Thiếu biến môi trường SUPABASE_SECRET_KEY (đặt trong /etc/dmx-line-report.env).");
  }
  return key;
}

function supabaseHeaders(extra = {}) {
  const key = getSupabaseSecretKey();
  const headers = {
    apikey: key,
    ...extra,
  };
  // Khóa sb_secret_... mới của Supabase KHÔNG được truyền trong Authorization: Bearer (sẽ trả 401).
  // Chỉ giữ Authorization: Bearer cho khóa legacy JWT trong giai đoạn chuyển đổi.
  if (!key.startsWith("sb_secret_")) {
    headers.Authorization = `Bearer ${key}`;
  }
  return headers;
}

export async function sbRest(path, { method = "GET", query = {}, body, prefer, single = false } = {}) {
  const url = new URL(`/rest/v1/${path}`, SUPABASE_URL);
  for (const [k, v] of Object.entries(query)) {
    if (v !== undefined && v !== null && v !== "") url.searchParams.set(k, String(v));
  }
  const extra = {
    "Content-Type": "application/json",
    Accept: single ? "application/vnd.pgrst.object+json" : "application/json",
  };
  if (prefer) extra.Prefer = prefer;
  const res = await fetch(url, {
    method,
    headers: supabaseHeaders(extra),
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  if (single && res.status === 406) return null;
  if (!res.ok) {
    const text = await res.text().catch(() => "");
    throw new Error(`Supabase REST ${method} ${path} failed (${res.status}): ${text}`);
  }
  if (res.status === 204) return null;
  const text = await res.text();
  return text ? JSON.parse(text) : null;
}

export async function sbStorageSign(bucket, objectPath, expiresIn = 1800) {
  const encodedPath = String(objectPath || "").split("/").map(encodeURIComponent).join("/");
  const url = new URL(`/storage/v1/object/sign/${bucket}/${encodedPath}`, SUPABASE_URL);
  const res = await fetch(url, {
    method: "POST",
    headers: supabaseHeaders({ "Content-Type": "application/json" }),
    body: JSON.stringify({ expiresIn }),
  });
  if (!res.ok) return "";
  const data = await res.json().catch(() => ({}));
  const raw = data?.signedURL || data?.signedUrl || "";
  if (!raw) return "";
  if (raw.startsWith("http")) return raw;
  return `${SUPABASE_URL}/storage/v1${raw.startsWith("/") ? "" : "/"}${raw}`;
}

export function isVpsR2UploadConfigured() {
  return Boolean(String(process.env.VPS_R2_UPLOAD_SECRET || "").trim());
}

/**
 * Tải ảnh JPEG vừa dựng trên VPS lên Cloudflare R2 (thông qua Worker /api/vps/r2-upload)
 * để Bot OA trả lời lệnh (`doanhthu`, `realtime`, `suckhoe`, `sk <msnv>`...) luôn có ảnh mới nhất.
 */
export async function uploadRenderedImageToR2({ userId, sieuThiId, loai, ngay, jpegBuffer }) {
  const secret = String(process.env.VPS_R2_UPLOAD_SECRET || "").trim();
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
