import { jsonResponse } from '../../_lib/auth.js';
import { requireSyncAuth } from '../../_lib/sync-bridge.js';
import { ensurePushTable, sendPushToSubscription } from '../../_lib/webpush.js';

/**
 * POST /api/sync/morning-briefing-notify
 * Được Cloudflare Worker `dmx-line-bot` gọi tự động lúc 07:30 sáng giờ Việt Nam
 * ngay sau khi tổng hợp xong Bản tin Sáng, nhằm bắn Web Push đến toàn bộ thiết bị
 * đã bật thông báo của Quản lý & Nhân viên ĐMX.
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const sync = requireSyncAuth(request, env);
  if (sync.error) return sync.error;

  if (!env.VAPID_PUBLIC_KEY || !env.VAPID_PRIVATE_KEY) {
    return jsonResponse({ ok: false, skipped: true, reason: 'missing_vapid_keys' });
  }

  let body;
  try {
    body = await request.json();
  } catch {
    body = {};
  }

  const ngay = String(body?.ngay || '').trim() || new Date().toISOString().slice(0, 10);
  const title = String(body?.tieu_de || '').trim() || '☀️ Bản tin Sáng 07:30 mới';
  const summary =
    String(body?.tom_tat || '').trim() ||
    'Tổng hợp Công nghệ ĐMX, Thời sự Thế giới - Xã hội & Top Hot Search hôm nay.';

  await ensurePushTable(env);
  const { results } = await env.DB.prepare(
    `SELECT ps.endpoint, ps.p256dh, ps.auth, ps.user_id
     FROM push_subscriptions ps
     INNER JOIN users u ON u.id = ps.user_id
     WHERE u.is_active = 1
       AND u.role != 'guest'
       AND COALESCE(u.account_type, '') NOT IN ('guest', 'pg_manager')`
  ).all();

  const subs = results || [];
  if (!subs.length) {
    return jsonResponse({ ok: true, sent: 0, total: 0 });
  }

  const payload = {
    title: title.slice(0, 100),
    body: summary.slice(0, 220),
    url: '/#hub-morning',
    tag: `dmx-morning-${ngay}`,
  };

  let sent = 0;
  let failed = 0;
  const expired = [];

  const batchSize = 15;
  for (let i = 0; i < subs.length; i += batchSize) {
    const chunk = subs.slice(i, i + batchSize);
    const settled = await Promise.allSettled(
      chunk.map((sub) => sendPushToSubscription(env, sub, payload))
    );
    settled.forEach((r, idx) => {
      const sub = chunk[idx];
      if (r.status === 'fulfilled' && r.value?.ok) {
        sent++;
      } else {
        failed++;
        const status = r.status === 'fulfilled' ? r.value?.status : 0;
        if (status === 404 || status === 410) {
          expired.push(sub.endpoint);
        }
      }
    });
  }

  if (expired.length > 0) {
    try {
      await env.DB.batch(
        expired.map((ep) => env.DB.prepare('DELETE FROM push_subscriptions WHERE endpoint = ?').bind(ep))
      );
    } catch {}
  }

  return jsonResponse({
    ok: true,
    ngay,
    sent,
    failed,
    cleaned: expired.length,
    total: subs.length,
  });
}
