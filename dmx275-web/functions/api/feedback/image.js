import { DEFAULT_DMX_WORKER_URL, isSuperAdminUser, requireAuth } from '../../_lib/auth.js';
import { ensureFeedbackTable } from './index.js';

const SAFE_RESPONSE_MIMES = new Set(['image/jpeg', 'image/png', 'image/webp', 'image/gif']);

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  // CHỈ DUY NHẤT duongnt được xem ảnh góp ý
  if (!isSuperAdminUser(auth.user)) {
    return new Response('Forbidden', { status: 403 });
  }

  const url = new URL(request.url);
  const id = String(url.searchParams.get('id') || '').trim();
  if (!id) return new Response('Missing id', { status: 400 });

  await ensureFeedbackTable(env.DB);
  const row = await env.DB.prepare(
    'SELECT anh_r2_key, anh_storage, anh_mime FROM dmx_gop_y WHERE id = ? LIMIT 1'
  )
    .bind(id)
    .first();

  const key = String(row?.anh_r2_key || '');
  const storage = row ? String(row.anh_storage || 'web_r2') : 'worker_r2';

  if (storage === 'worker_r2' || !row) {
    const base = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
      .trim()
      .replace(/\/+$/, '');
    const secret = String(env.DMX_SYNC_SECRET || '').trim();
    if (!base || !secret) {
      return new Response(row ? 'Worker bridge not configured' : 'Not Found', { status: row ? 503 : 404 });
    }
    const queryParam = key ? `key=${encodeURIComponent(key)}` : `id=${encodeURIComponent(id)}`;
    const res = await fetch(`${base}/api/dmx/web-hub/feedback-image?${queryParam}`, {
      method: 'GET',
      headers: { 'X-DMX-Sync-Secret': secret },
    });
    if (!res.ok) return new Response('Not Found', { status: res.status === 404 ? 404 : 502 });
    const rawType = (res.headers.get('Content-Type') || row?.anh_mime || 'image/jpeg')
      .split(';')[0]
      .trim()
      .toLowerCase();
    const headers = new Headers();
    headers.set('Content-Type', SAFE_RESPONSE_MIMES.has(rawType) ? rawType : 'application/octet-stream');
    headers.set('X-Content-Type-Options', 'nosniff');
    headers.set('Content-Security-Policy', "default-src 'none'; sandbox");
    headers.set('Cache-Control', 'private, max-age=3600');
    return new Response(res.body, { status: 200, headers });
  }

  if (!key) {
    return new Response('Not Found', { status: 404 });
  }

  if (!env.BUCKET) {
    return new Response('R2 storage not bound', { status: 503 });
  }
  const object = await env.BUCKET.get(key);
  if (!object) return new Response('Not Found', { status: 404 });

  const headers = new Headers();
  object.writeHttpMetadata(headers);
  const rawType = (headers.get('Content-Type') || row.anh_mime || 'image/jpeg')
    .split(';')[0]
    .trim()
    .toLowerCase();
  headers.set('Content-Type', SAFE_RESPONSE_MIMES.has(rawType) ? rawType : 'application/octet-stream');
  headers.set('X-Content-Type-Options', 'nosniff');
  headers.set('Content-Security-Policy', "default-src 'none'; sandbox");
  headers.set('Cache-Control', 'private, max-age=3600');
  return new Response(object.body, { status: 200, headers });
}
