import { jsonResponse, requireAdmin } from '../../_lib/auth.js';
import { ensurePushTable, sendPushToSubscription } from '../../_lib/webpush.js';
import { getUserTenantId, normalizeTenantId } from '../../_lib/tenant.js';
import { requireSyncAuth } from '../../_lib/sync-bridge.js';

async function resolveBroadcastContext(request, env) {
  const authHeader = String(request.headers.get('Authorization') || '').trim();
  if (/^Bearer\s+/i.test(authHeader)) {
    const sync = requireSyncAuth(request, env);
    if (sync.error) return { error: sync.error };
    const url = new URL(request.url);
    const rawTenant = request.headers.get('X-DMX-Tenant') || url.searchParams.get('tenant') || '';
    const tenantId = normalizeTenantId(rawTenant);
    return {
      isBridge: true,
      tenantId,
      user: null,
    };
  }
  const auth = await requireAdmin(request, env);
  if (auth.error) return { error: auth.error };
  return {
    isBridge: false,
    tenantId: getUserTenantId(auth.user),
    user: auth.user,
  };
}

async function listTargetSubscriptions(env, tenantId, excludeUserId = null) {
  await ensurePushTable(env);
  if (excludeUserId) {
    const { results } = await env.DB.prepare(
      `SELECT ps.endpoint, ps.p256dh, ps.auth, ps.user_id
       FROM push_subscriptions ps
       INNER JOIN users u ON u.id = ps.user_id
       WHERE u.tenant_id = ?
         AND u.is_active = 1
         AND u.role != 'guest'
         AND COALESCE(u.account_type, '') NOT IN ('guest', 'pg_manager')
         AND ps.user_id != ?`
    )
      .bind(tenantId, excludeUserId)
      .all();
    return results || [];
  }

  const { results } = await env.DB.prepare(
    `SELECT ps.endpoint, ps.p256dh, ps.auth, ps.user_id
     FROM push_subscriptions ps
     INNER JOIN users u ON u.id = ps.user_id
     WHERE u.tenant_id = ?
       AND u.is_active = 1
       AND u.role != 'guest'
       AND COALESCE(u.account_type, '') NOT IN ('guest', 'pg_manager')`
  )
    .bind(tenantId)
    .all();
  return results || [];
}

/**
 * GET /api/push/broadcast
 * Admin xem số lượng tài khoản & thiết bị đang bật thông báo đẩy trong cụm.
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const ctx = await resolveBroadcastContext(request, env);
  if (ctx.error) return ctx.error;

  const tenantId = ctx.tenantId;
  const excludeId = ctx.user ? ctx.user.id : null;
  const subsOthers = await listTargetSubscriptions(env, tenantId, excludeId);
  const subsAll = await listTargetSubscriptions(env, tenantId, null);

  const uniqueOtherUsers = new Set(subsOthers.map((s) => s.user_id)).size;
  const uniqueAllUsers = new Set(subsAll.map((s) => s.user_id)).size;

  return jsonResponse({
    configured: Boolean(env.VAPID_PUBLIC_KEY && env.VAPID_PRIVATE_KEY),
    other_users: uniqueOtherUsers,
    other_devices: subsOthers.length,
    total_users: uniqueAllUsers,
    total_devices: subsAll.length,
  });
}

/**
 * POST /api/push/broadcast
 * Admin (Web 275 hoặc App DMX-V2 qua cầu nối Worker) gửi thông báo Web Push tùy chỉnh
 * đến tất cả tài khoản đã bật thông báo trong cụm.
 * Body JSON: { title?: string, message: string, includeSelf?: boolean, senderName?: string }
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const ctx = await resolveBroadcastContext(request, env);
  if (ctx.error) return ctx.error;

  if (!env.VAPID_PUBLIC_KEY || !env.VAPID_PRIVATE_KEY) {
    return jsonResponse(
      { error: 'Chưa cấu hình VAPID_PUBLIC_KEY hoặc VAPID_PRIVATE_KEY trên Cloudflare.' },
      400
    );
  }

  let body;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: 'Dữ liệu gửi lên không hợp lệ.' }, 400);
  }

  const rawTitle = String(body?.title || '').replace(/\s+/g, ' ').trim();
  const rawMessage = String(body?.message || '').trim();
  const includeSelf = ctx.isBridge ? true : Boolean(body?.includeSelf);

  if (!rawMessage) {
    return jsonResponse({ error: 'Vui lòng nhập nội dung thông báo.' }, 400);
  }
  if (rawMessage.length > 500) {
    return jsonResponse({ error: 'Nội dung thông báo tối đa 500 ký tự.' }, 400);
  }

  const tenantId = ctx.tenantId;
  const excludeId = (!includeSelf && ctx.user) ? ctx.user.id : null;
  const subs = await listTargetSubscriptions(env, tenantId, excludeId);

  if (subs.length === 0) {
    return jsonResponse(
      { error: 'Hiện chưa có tài khoản nào bật thông báo trên thiết bị trong cụm.' },
      400
    );
  }

  const senderName = ctx.isBridge
    ? String(body?.senderName || 'Quản lý').trim() || 'Quản lý'
    : (ctx.user.display_name || ctx.user.username || 'Admin');
  const finalTitle = (rawTitle || `Thông báo từ ${senderName}`).slice(0, 100);
  const payload = {
    title: finalTitle,
    body: rawMessage,
    url: '/#home',
    tag: `admin-broadcast-${Date.now()}`,
  };

  const settled = await Promise.allSettled(
    subs.map((sub) => sendPushToSubscription(env, sub, payload))
  );

  let sentDevices = 0;
  const sentUserIds = new Set();
  settled.forEach((res, idx) => {
    if (res.status === 'fulfilled' && res.value >= 200 && res.value < 300) {
      sentDevices += 1;
      sentUserIds.add(subs[idx].user_id);
    }
  });

  if (sentDevices === 0) {
    return jsonResponse(
      { error: 'Không gửi được thông báo tới thiết bị nào (có thể các thiết bị đã tắt quyền thông báo).' },
      502
    );
  }

  return jsonResponse({
    ok: true,
    sent_devices: sentDevices,
    total_devices: subs.length,
    sent_users: sentUserIds.size,
  });
}
