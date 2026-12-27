import { isSuperAdminUser, requireAuth } from '../../_lib/auth.js';
import { verifyCheckinImageSignature } from '../../_lib/sync-bridge.js';
import { getUserTenantId } from '../../_lib/tenant.js';

const SAFE_RESPONSE_MIMES = new Set([
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/gif',
  'image/avif',
]);

export async function onRequestGet(context) {
  const { request, env, params } = context;

  const keyParam = params.key;
  const r2Key = Array.isArray(keyParam) ? keyParam.join('/') : String(keyParam || '');

  // Chặn path traversal và chỉ cho phép prefix hợp lệ
  if (
    !r2Key ||
    r2Key.includes('..') ||
    r2Key.includes('\\') ||
    (!r2Key.startsWith('posts/') && !r2Key.startsWith('checkins/') && !r2Key.startsWith('orders/'))
  ) {
    return new Response('Not Found', { status: 404 });
  }

  // Cho phép App iOS DMX-V2 đọc ảnh check-in trực tiếp từ Cloudflare R2 bằng chữ ký tạm 1 giờ (chỉ cho thư mục checkins/)
  const url = new URL(request.url);
  const expParam = url.searchParams.get('exp');
  const sigParam = url.searchParams.get('sig');
  let signedAccessOk = false;
  if (r2Key.startsWith('checkins/') && expParam && sigParam) {
    signedAccessOk = await verifyCheckinImageSignature(r2Key, expParam, sigParam, env);
  }

  let requestTenantId = null;
  if (!signedAccessOk) {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;

    const tenantId = getUserTenantId(auth.user);
    requestTenantId = tenantId;
    const isGuest = auth.user.role === 'guest' || auth.user.role === 'pg_manager';

    // Tài khoản Khách (PG) tuyệt đối không được đọc ảnh bài viết/đơn nội bộ, và chỉ xem được ảnh check-in nhóm PG cùng cụm
    if (isGuest && (r2Key.startsWith('posts/') || r2Key.startsWith('orders/'))) {
      return new Response('Forbidden', { status: 403 });
    }

    if (r2Key.startsWith('checkins/')) {
      // Nếu key theo chuẩn mới checkins/<tenant>/<YYYY-MM>/..., chặn ngay nếu khác cụm
      const segs = r2Key.split('/');
      if (segs.length >= 4 && !/^\d{4}-\d{2}$/.test(segs[1]) && segs[1] !== tenantId) {
        return new Response('Forbidden', { status: 403 });
      }
      const ci = await env.DB.prepare('SELECT nhom, user_id, tenant_id FROM checkins WHERE r2_key = ? LIMIT 1')
        .bind(r2Key)
        .first()
        .catch(() => null);
      if (ci) {
        if (ci.tenant_id && ci.tenant_id !== tenantId) {
          return new Response('Forbidden', { status: 403 });
        }
        if (isGuest && ci.nhom !== 'PG' && ci.user_id !== auth.user.id) {
          return new Response('Forbidden', { status: 403 });
        }
      } else if (isGuest) {
        return new Response('Forbidden', { status: 403 });
      }
    } else if (r2Key.startsWith('posts/')) {
      const imgRow = await env.DB.prepare(
        'SELECT p.tenant_id FROM post_images pi INNER JOIN posts p ON p.id = pi.post_id WHERE pi.r2_key = ? LIMIT 1'
      )
        .bind(r2Key)
        .first()
        .catch(() => null);
      if (imgRow?.tenant_id && imgRow.tenant_id !== tenantId) {
        return new Response('Forbidden', { status: 403 });
      }
    } else if (r2Key.startsWith('orders/')) {
      const ordRow = await env.DB.prepare('SELECT tenant_id, created_by, assignee_id FROM order_requests WHERE image_r2_key = ? LIMIT 1')
        .bind(r2Key)
        .first()
        .catch(() => null);
      if (ordRow?.tenant_id && ordRow.tenant_id !== tenantId) {
        return new Response('Forbidden', { status: 403 });
      }
      const isElevated = auth.user.role === 'admin' || auth.user.role === 'manager' || isSuperAdminUser(auth.user);
      if (!isElevated) {
        if (!ordRow || (Number(ordRow.created_by) !== Number(auth.user.id) && Number(ordRow.assignee_id) !== Number(auth.user.id))) {
          return new Response('Forbidden', { status: 403 });
        }
      }
    }
  }

  const object = await env.BUCKET.get(r2Key);
  if (!object) {
    return new Response('Ảnh không tồn tại hoặc đã bị dọn dẹp tự động.', { status: 404 });
  }

  // Lớp bảo vệ dự phòng bằng customMetadata.tenantId (chống lộ kể cả khi bản ghi DB đã bị xóa mồ côi)
  if (requestTenantId && object.customMetadata?.tenantId && object.customMetadata.tenantId !== requestTenantId) {
    return new Response('Forbidden', { status: 403 });
  }

  const headers = new Headers();
  object.writeHttpMetadata(headers);
  headers.set('etag', object.httpEtag);

  // Chống Stored XSS: không bao giờ phục vụ SVG/HTML trên cùng origin
  const rawType = (headers.get('Content-Type') || '').split(';')[0].trim().toLowerCase();
  if (!SAFE_RESPONSE_MIMES.has(rawType)) {
    headers.set('Content-Type', 'application/octet-stream');
    headers.set('Content-Disposition', 'attachment');
  } else {
    headers.set('Content-Type', rawType);
  }

  headers.set('X-Content-Type-Options', 'nosniff');
  headers.set('Content-Security-Policy', "default-src 'none'; sandbox");
  headers.set('Cache-Control', 'private, max-age=86400');

  return new Response(object.body, { headers });
}
