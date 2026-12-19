import { jsonResponse } from '../../_lib/auth.js';
import { requireSyncAuth } from '../../_lib/sync-bridge.js';
import { ensurePushTable, sendPushToSubscription } from '../../_lib/webpush.js';
import { normalizeTenantId } from '../../_lib/tenant.js';

/**
 * POST /api/sync/morning-briefing-notify
 * Được Cloudflare Worker `dmx-line-bot` gọi ngay khi VPS tổng hợp xong:
 * - scope = 'all' (mặc định): Bản tin Sáng 07:30 -> bắn Web Push tới toàn bộ Quản lý & Nhân viên đã bật thông báo.
 * - scope = 'tenant': Báo cáo Thư ký Điều hành AI -> bắn Web Push tới Quản lý / Admin của đúng cụm siêu thị đó.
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

  const scope = String(body?.scope || 'all').trim().toLowerCase();
  const ngay = String(body?.ngay || '').trim() || new Date().toISOString().slice(0, 10);
  const title =
    String(body?.tieu_de || '').trim() ||
    (scope === 'tenant' ? '🤖 Trợ lý AI có báo cáo mới' : '☀️ Bản tin Sáng 07:30 mới');
  const summary =
    String(body?.tom_tat || '').trim() ||
    (scope === 'tenant'
      ? 'VPS vừa tổng hợp xong báo cáo Doanh thu, Thi đua, Nhân sự & Kế hoạch. Chạm để xem chi tiết.'
      : 'Tổng hợp Công nghệ ĐMX, Thời sự Thế giới - Xã hội & Top Hot Search hôm nay.');
  const targetUrl = String(body?.url || (scope === 'tenant' ? '/#hub-overview' : '/#hub-morning')).trim();
  const tag = String(body?.tag || (scope === 'tenant' ? `dmx-ai-sec-${ngay}` : `dmx-morning-${ngay}`)).trim();

  const excludeSet = new Set(
    (Array.isArray(body?.exclude_usernames) ? body.exclude_usernames : [])
      .map((u) => String(u || '').trim().toLowerCase())
      .filter(Boolean)
  );

  await ensurePushTable(env);
  let subs = [];
  if (scope === 'tenant') {
    const rawTenant = String(body?.tenant_username || body?.tenant_id || '').trim();
    const tenantId = normalizeTenantId(rawTenant);
    if (!tenantId) {
      return jsonResponse({ ok: true, sent: 0, total: 0, skipped: 'missing_tenant' });
    }
    const { results } = await env.DB.prepare(
      `SELECT ps.endpoint, ps.p256dh, ps.auth, ps.user_id, u.username
       FROM push_subscriptions ps
       INNER JOIN users u ON u.id = ps.user_id
       WHERE u.is_active = 1
         AND u.role IN ('admin', 'manager')
         AND (lower(COALESCE(u.tenant_id, '')) = ? OR lower(COALESCE(u.username, '')) = ?)`
    )
      .bind(tenantId, tenantId)
      .all();
    subs = results || [];
  } else {
    const { results } = await env.DB.prepare(
      `SELECT ps.endpoint, ps.p256dh, ps.auth, ps.user_id, u.username
       FROM push_subscriptions ps
       INNER JOIN users u ON u.id = ps.user_id
       WHERE u.is_active = 1
         AND u.role != 'guest'
         AND COALESCE(u.account_type, '') NOT IN ('guest', 'pg_manager')`
    ).all();
    subs = results || [];
  }

  // Nếu người dùng vừa dùng App iOS vừa dùng Web -> chỉ nhận thông báo trên App iOS, bỏ qua Web Push!
  if (excludeSet.size > 0) {
    subs = subs.filter((s) => !excludeSet.has(String(s.username || '').trim().toLowerCase()));
  }

  if (!subs.length) {
    return jsonResponse({ ok: true, scope, sent: 0, total: 0 });
  }

  const payload = {
    title: title.slice(0, 100),
    body: summary.slice(0, 220),
    url: targetUrl,
    tag,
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
    scope,
    ngay,
    sent,
    failed,
    cleaned: expired.length,
    total: subs.length,
  });
}
