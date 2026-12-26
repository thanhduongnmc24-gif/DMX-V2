import {
  DEFAULT_DMX_WORKER_URL,
  isSuperAdminUser,
  jsonResponse,
  requireAuth,
} from '../../_lib/auth.js';
import { detectSafeImageMime, validateImageFile } from '../../_lib/r2.js';
import { getUserTenantId } from '../../_lib/tenant.js';

const MAX_FEEDBACK_IMAGE_BYTES = 5 * 1024 * 1024;
const feedbackTableReadyDbs = new WeakSet();

export async function ensureFeedbackTable(db) {
  if (!db || feedbackTableReadyDbs.has(db)) return;
  await db.batch([
    db.prepare(
      `CREATE TABLE IF NOT EXISTS dmx_gop_y (
        id TEXT PRIMARY KEY,
        nguon TEXT NOT NULL DEFAULT 'web',
        tenant_id TEXT NOT NULL DEFAULT '',
        username TEXT NOT NULL DEFAULT '',
        display_name TEXT NOT NULL DEFAULT '',
        role TEXT NOT NULL DEFAULT '',
        sieu_thi_ten TEXT NOT NULL DEFAULT '',
        noi_dung TEXT NOT NULL DEFAULT '',
        anh_r2_key TEXT NOT NULL DEFAULT '',
        anh_storage TEXT NOT NULL DEFAULT '',
        anh_mime TEXT NOT NULL DEFAULT '',
        anh_size_bytes INTEGER NOT NULL DEFAULT 0,
        da_xem INTEGER NOT NULL DEFAULT 0,
        ngay_tao TEXT NOT NULL DEFAULT ''
      )`
    ),
    db.prepare('CREATE INDEX IF NOT EXISTS idx_dmx_gop_y_created ON dmx_gop_y(ngay_tao DESC)'),
  ]);
  feedbackTableReadyDbs.add(db);
}

function uint8ToBase64(bytes) {
  let bin = '';
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    bin += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(bin);
}

function decodeBase64(raw) {
  let b64 = String(raw || '').trim();
  if (!b64) return new Uint8Array(0);
  const commaIdx = b64.indexOf(',');
  if (b64.startsWith('data:') && commaIdx > 0) b64 = b64.slice(commaIdx + 1);
  b64 = b64.replace(/\s+/g, '');
  try {
    const bin = atob(b64);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  } catch {
    return new Uint8Array(0);
  }
}

function getWorkerBridgeConfig(env) {
  const base = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
    .trim()
    .replace(/\/+$/, '');
  const secret = String(env.DMX_SYNC_SECRET || '').trim();
  return { base, secret };
}

async function uploadFeedbackImageToWorker(env, key, bytes) {
  const { base, secret } = getWorkerBridgeConfig(env);
  if (!base || !secret) return false;
  try {
    const res = await fetch(`${base}/api/dmx/web-hub/feedback-image`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-DMX-Sync-Secret': secret,
      },
      body: JSON.stringify({
        key,
        bytes_base64: uint8ToBase64(bytes),
      }),
    });
    return res.ok;
  } catch {
    return false;
  }
}

async function deleteFeedbackImageFromWorker(env, key) {
  const { base, secret } = getWorkerBridgeConfig(env);
  if (!base || !secret || !key) return;
  try {
    await fetch(`${base}/api/dmx/web-hub/feedback-image?key=${encodeURIComponent(key)}`, {
      method: 'DELETE',
      headers: { 'X-DMX-Sync-Secret': secret },
    });
  } catch {}
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  await ensureFeedbackTable(env.DB);

  let noiDung = '';
  let sieuThiTen = '';
  let imageBytes = null;
  let imageMime = '';
  let imageExt = '';

  const contentType = (request.headers.get('Content-Type') || '').toLowerCase();
  if (contentType.includes('multipart/form-data')) {
    const form = await request.formData().catch(() => null);
    if (!form) return jsonResponse({ error: 'Dữ liệu gửi lên không hợp lệ.' }, 400);
    noiDung = String(form.get('noi_dung') || '').trim().slice(0, 4000);
    sieuThiTen = String(form.get('sieu_thi_ten') || '').trim().slice(0, 120);
    const file = form.get('image');
    if (file && typeof file === 'object' && typeof file.arrayBuffer === 'function' && file.size > 0) {
      if (file.size > MAX_FEEDBACK_IMAGE_BYTES) {
        return jsonResponse({ error: 'Ảnh góp ý tối đa 5MB.' }, 400);
      }
      try {
        const validated = await validateImageFile(file);
        imageBytes = validated.bytes;
        imageMime = validated.contentType;
        imageExt = validated.ext === 'jpeg' ? 'jpg' : validated.ext;
      } catch (err) {
        return jsonResponse({ error: err?.message || 'Ảnh đính kèm không hợp lệ.' }, 400);
      }
    }
  } else {
    const body = await request.json().catch(() => ({}));
    noiDung = String(body?.noi_dung ?? body?.noiDung ?? '').trim().slice(0, 4000);
    sieuThiTen = String(body?.sieu_thi_ten ?? body?.sieuThiTen ?? '').trim().slice(0, 120);
    const anhBase64 = String(body?.anh_base64 ?? body?.anhBase64 ?? '').trim();
    if (anhBase64) {
      const bytes = decodeBase64(anhBase64);
      if (bytes.byteLength < 12) return jsonResponse({ error: 'Ảnh đính kèm không hợp lệ.' }, 400);
      if (bytes.byteLength > MAX_FEEDBACK_IMAGE_BYTES) {
        return jsonResponse({ error: 'Ảnh góp ý tối đa 5MB.' }, 400);
      }
      const detectedMime = detectSafeImageMime(bytes.buffer);
      const extMap = { 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp', 'image/gif': 'gif' };
      if (!detectedMime || !extMap[detectedMime]) {
        return jsonResponse({ error: 'Chỉ hỗ trợ ảnh JPG, PNG, WebP hoặc GIF.' }, 400);
      }
      imageBytes = bytes;
      imageMime = detectedMime;
      imageExt = extMap[detectedMime];
    }
  }

  if (!noiDung && !imageBytes) {
    return jsonResponse({ error: 'Vui lòng nhập lời góp ý hoặc tải ảnh đính kèm.' }, 400);
  }

  const id = crypto.randomUUID();
  let anhR2Key = '';
  let anhStorage = '';
  let anhSizeBytes = 0;

  if (imageBytes) {
    anhR2Key = `feedback/${id}.${imageExt}`;
    anhSizeBytes = imageBytes.byteLength;
    const uploadedToWorker = await uploadFeedbackImageToWorker(env, anhR2Key, imageBytes);
    if (uploadedToWorker) {
      anhStorage = 'worker_r2';
    } else if (env.BUCKET) {
      await env.BUCKET.put(anhR2Key, imageBytes, {
        httpMetadata: { contentType: imageMime },
        customMetadata: { feedbackId: id, restricted: 'duongnt' },
      });
      anhStorage = 'web_r2';
    } else {
      return jsonResponse({ error: 'Chưa cấu hình kho lưu ảnh góp ý.' }, 503);
    }
  }

  const isoNow = new Date().toISOString();
  const tenantId = getUserTenantId(auth.user);
  await env.DB.prepare(
    `INSERT INTO dmx_gop_y (id, nguon, tenant_id, username, display_name, role, sieu_thi_ten, noi_dung, anh_r2_key, anh_storage, anh_mime, anh_size_bytes, da_xem, ngay_tao)
     VALUES (?, 'web', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)`
  )
    .bind(
      id,
      tenantId,
      String(auth.user.username || ''),
      String(auth.user.display_name || auth.user.username || ''),
      String(auth.user.role || 'user'),
      sieuThiTen,
      noiDung,
      anhR2Key,
      anhStorage,
      imageMime,
      anhSizeBytes,
      isoNow
    )
    .run();

  return jsonResponse({ ok: true, id, has_image: Boolean(anhR2Key), ngay_tao: isoNow }, 201);
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  // CHỈ DUY NHẤT duongnt được xem danh sách góp ý
  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Chỉ tài khoản duongnt mới có quyền xem góp ý.' }, 403);
  }

  await ensureFeedbackTable(env.DB);
  const { results } = await env.DB.prepare(
    `SELECT id, nguon, tenant_id, username, display_name, role, sieu_thi_ten, noi_dung, anh_r2_key, anh_storage, anh_mime, anh_size_bytes, da_xem, ngay_tao
     FROM dmx_gop_y
     ORDER BY ngay_tao DESC
     LIMIT 100`
  ).all();

  const items = (results || []).map((r) => ({
    id: String(r.id),
    nguon: String(r.nguon || 'web'),
    tenant_id: String(r.tenant_id || ''),
    username: String(r.username || ''),
    display_name: String(r.display_name || r.username || ''),
    role: String(r.role || ''),
    sieu_thi_ten: String(r.sieu_thi_ten || ''),
    noi_dung: String(r.noi_dung || ''),
    has_image: Boolean(r.anh_r2_key),
    image_url: r.anh_r2_key ? `/api/feedback/image?id=${encodeURIComponent(String(r.id))}` : '',
    anh_mime: String(r.anh_mime || ''),
    anh_size_bytes: Number(r.anh_size_bytes || 0),
    da_xem: Number(r.da_xem || 0) === 1,
    ngay_tao: String(r.ngay_tao || ''),
  }));
  const unreadCount = items.filter((it) => !it.da_xem).length;
  return jsonResponse({ ok: true, items, unread_count: unreadCount });
}

export async function onRequestPatch(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Chỉ tài khoản duongnt mới có quyền cập nhật góp ý.' }, 403);
  }

  await ensureFeedbackTable(env.DB);
  const body = await request.json().catch(() => ({}));
  if (body?.mark_all_read) {
    await env.DB.prepare('UPDATE dmx_gop_y SET da_xem = 1 WHERE da_xem = 0').run();
    return jsonResponse({ ok: true });
  }
  const id = String(body?.id || '').trim();
  if (!id) return jsonResponse({ error: 'Thiếu mã góp ý.' }, 400);
  await env.DB.prepare('UPDATE dmx_gop_y SET da_xem = 1 WHERE id = ?').bind(id).run();
  return jsonResponse({ ok: true });
}

export async function onRequestDelete(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Chỉ tài khoản duongnt mới có quyền xóa góp ý.' }, 403);
  }

  await ensureFeedbackTable(env.DB);
  const url = new URL(request.url);
  const body = await request.json().catch(() => ({}));
  const id = String(url.searchParams.get('id') || body?.id || '').trim();
  if (!id) return jsonResponse({ error: 'Thiếu mã góp ý cần xóa.' }, 400);

  const row = await env.DB.prepare('SELECT anh_r2_key, anh_storage FROM dmx_gop_y WHERE id = ? LIMIT 1')
    .bind(id)
    .first();
  await env.DB.prepare('DELETE FROM dmx_gop_y WHERE id = ?').bind(id).run();

  if (row?.anh_r2_key) {
    if (row.anh_storage === 'worker_r2') {
      await deleteFeedbackImageFromWorker(env, String(row.anh_r2_key));
    } else if (env.BUCKET) {
      await env.BUCKET.delete(String(row.anh_r2_key)).catch(() => {});
    }
  }
  return jsonResponse({ ok: true });
}
