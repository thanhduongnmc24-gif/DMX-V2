import { DEFAULT_DMX_WORKER_URL, isSuperAdminUser, jsonResponse, requireAuth } from '../../_lib/auth.js';
import { getUserTenantId, normalizeTenantId } from '../../_lib/tenant.js';

function getWorkerBridgeCfg(env) {
  const workerBase = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
    .trim()
    .replace(/\/+$/, '');
  const secret = String(env.DMX_SYNC_SECRET || '').trim();
  return { workerBase, secret };
}

function isBlockedGuest(user) {
  const role = String(user?.role || '').toLowerCase();
  const acctType = String(user?.account_type || '').toLowerCase();
  return role === 'guest' || role === 'pg_manager' || acctType === 'guest' || acctType === 'pg_manager';
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;
  if (isBlockedGuest(auth.user)) {
    return jsonResponse({ error: 'Tài khoản không có quyền xem Bản tin Sáng nội bộ.' }, 403);
  }

  const { workerBase, secret } = getWorkerBridgeCfg(env);
  if (!workerBase || secret.length < 12) {
    return jsonResponse({ error: 'Chưa cấu hình cầu nối Worker (DMX_SYNC_SECRET).' }, 503);
  }

  const url = new URL(request.url);
  const jobId = String(url.searchParams.get('job_id') || '').trim();
  const isSuper = isSuperAdminUser(auth.user);
  const reqTenant = String(url.searchParams.get('tenant') || '').trim();
  const tenantId = isSuper && reqTenant ? normalizeTenantId(reqTenant) : getUserTenantId(auth.user);

  if (jobId) {
    const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${secret}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        action: 'ai_report_status',
        job_id: jobId,
        only_morning: true,
        tenant_id: tenantId,
        is_super_admin: isSuper,
      }),
    });
    const data = await resp.json().catch(() => ({}));
    if (!resp.ok) {
      return jsonResponse({ error: data.loi || data.error || `HTTP ${resp.status}` }, resp.status);
    }
    return jsonResponse({ ok: true, job: data.job || null });
  }

  const ngay = String(url.searchParams.get('ngay') || '').trim();
  const auto = url.searchParams.get('auto') === '1';
  const reqTenant = String(url.searchParams.get('tenant') || '').trim();
  const tenantId = isSuperAdminUser(auth.user) && reqTenant ? normalizeTenantId(reqTenant) : getUserTenantId(auth.user);

  const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${secret}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      action: 'morning_briefing_get',
      ngay,
      auto,
      tenant_id: tenantId,
    }),
  });
  const data = await resp.json().catch(() => ({}));
  if (!resp.ok) {
    return jsonResponse({ error: data.loi || data.error || `Không tải được Bản tin Sáng (HTTP ${resp.status})` }, resp.status);
  }
  return jsonResponse({ ok: true, ...data });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;
  const user = auth.user;
  const isAdmin = user.role === 'admin' || isSuperAdminUser(user);
  const isManager = user.role === 'manager';
  if (!isAdmin && !isManager) {
    return jsonResponse({ error: 'Chỉ Quản lý hoặc Admin mới được yêu cầu VPS tạo lại Bản tin Sáng.' }, 403);
  }

  const { workerBase, secret } = getWorkerBridgeCfg(env);
  if (!workerBase || secret.length < 12) {
    return jsonResponse({ error: 'Chưa cấu hình cầu nối Worker (DMX_SYNC_SECRET).' }, 503);
  }

  const body = await request.json().catch(() => ({}));
  const notifyPush = Boolean(body?.notify_push && isAdmin);
  const reqTenant = String(body?.tenant_id || '').trim();
  const tenantId = isSuperAdminUser(user) && reqTenant ? normalizeTenantId(reqTenant) : getUserTenantId(user);

  const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${secret}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      action: 'morning_briefing_generate',
      notify_push: notifyPush,
      tenant_id: tenantId,
    }),
  });
  const data = await resp.json().catch(() => ({}));
  if (!resp.ok) {
    return jsonResponse({ error: data.loi || data.error || `Không gửi được yêu cầu lên VPS (HTTP ${resp.status})` }, resp.status);
  }
  return jsonResponse({ ok: true, ...data });
}
