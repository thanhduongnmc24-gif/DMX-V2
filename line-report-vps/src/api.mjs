const SUPABASE_URL = (process.env.SUPABASE_URL ?? "https://isxrxeaxytyiydxiwvuc.supabase.co").replace(/\/+$/, "");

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
