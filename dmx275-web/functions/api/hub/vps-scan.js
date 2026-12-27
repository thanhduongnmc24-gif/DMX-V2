import { DEFAULT_DMX_WORKER_URL, isSuperAdminUser, jsonResponse, requireAuth } from '../../_lib/auth.js';
import { ensureTenantOwnerAndStores, syncActiveStoreFromWorker } from '../../_lib/dmx-hub.js';

function getWorkerBridgeCfg(env) {
  const workerBase = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
    .trim()
    .replace(/\/+$/, '');
  const secret = String(env.DMX_SYNC_SECRET || '').trim();
  return { workerBase, secret };
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const user = auth.user;
  const isAdmin = user.role === 'admin' || isSuperAdminUser(user);
  const isManager = user.role === 'manager';
  if (!isAdmin && !isManager) {
    return jsonResponse({ error: 'Bạn không có quyền quét ảnh báo cáo của siêu thị.' }, 403);
  }

  const { workerBase, secret } = getWorkerBridgeCfg(env);
  if (!workerBase || secret.length < 12) {
    return jsonResponse({ error: 'Chưa cấu hình cầu nối VPS Worker (DMX_SYNC_SECRET).' }, 503);
  }

  const url = new URL(request.url);
  const stepQuery = String(url.searchParams.get('step') || '').trim().toLowerCase();
  const ct = String(request.headers.get('Content-Type') || '').toLowerCase();

  const isSuper = isSuperAdminUser(user);
  const tenantId = isSuper ? 'duongnt' : String(user.tenant_id || user.username || 'dung').trim().toLowerCase();

  // Bước 2: Gửi nguyên binary ảnh gốc (không nén, giữ nguyên Content-Type gốc) lên R2 của Worker cho VPS tải về đọc
  if (stepQuery === 'upload' || ct.startsWith('image/')) {
    const jobId = String(url.searchParams.get('job_id') || '').trim();
    const idx = Math.max(0, Math.floor(Number(url.searchParams.get('idx') || 0) || 0));
    if (!jobId) return jsonResponse({ error: 'Thiếu job_id.' }, 400);
    if (idx >= 25) return jsonResponse({ error: 'Vượt quá giới hạn tối đa 25 ảnh.' }, 400);

    const contentLen = Number(request.headers.get('Content-Length') || 0);
    if (contentLen > 10 * 1024 * 1024) {
      return jsonResponse({ error: 'Ảnh vượt quá giới hạn 10MB.' }, 413);
    }
    const bytes = await request.arrayBuffer();
    if (!bytes || bytes.byteLength === 0) {
      return jsonResponse({ error: 'Ảnh gốc bị trống.' }, 400);
    }
    if (bytes.byteLength > 10 * 1024 * 1024) {
      return jsonResponse({ error: 'Ảnh vượt quá giới hạn 10MB.' }, 413);
    }

    const resp = await fetch(
      `${workerBase}/api/dmx/web-hub/bridge/upload-scan-image?job_id=${encodeURIComponent(jobId)}&idx=${idx}`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${secret}`,
          'Content-Type': request.headers.get('Content-Type') || 'image/jpeg',
          'X-DMX-Tenant': tenantId,
          'X-DMX-Super': isSuper ? '1' : '0',
        },
        body: bytes,
      }
    );
    const data = await resp.json().catch(() => ({}));
    if (!resp.ok) {
      return jsonResponse({ error: data.loi || data.error || `Lỗi gửi ảnh gốc lên VPS (HTTP ${resp.status})` }, resp.status);
    }
    return jsonResponse({ ok: true, ...data });
  }

  // Bước 1 (create) & Bước 3 (submit)
  const body = await request.json().catch(() => ({}));
  const step = String(body?.step || stepQuery || '').trim().toLowerCase();

  if (step === 'create') {
    const storeId = String(body?.store_id || '').trim();
    const ngay = String(body?.ngay || '').trim();
    const cheDo = String(body?.che_do || 'luy_ke').trim();
    const preferredModel = String(body?.preferred_model || 'auto').trim();

    // Thu thập thêm Gemini API key đang lưu tại D1 cục bộ của Web (nếu có) làm nguồn dự phòng
    const fallbackKeys = [];
    try {
      const ctx = await ensureTenantOwnerAndStores(env, user, storeId);
      const cd = ctx?.activeCaiDat || {};
      if (cd.geminiApiKey) fallbackKeys.push(String(cd.geminiApiKey).trim());
      if (cd.geminiApiKey2) fallbackKeys.push(String(cd.geminiApiKey2).trim());
      if (cd.geminiApiKey3) fallbackKeys.push(String(cd.geminiApiKey3).trim());
      if (env.GEMINI_API_KEY) fallbackKeys.push(String(env.GEMINI_API_KEY).trim());
    } catch {}

    const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${secret}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        action: 'vps_scan_create',
        tenant_id: tenantId,
        is_super_admin: isSuper,
        store_id: storeId,
        ngay,
        che_do: cheDo,
        preferred_model: preferredModel,
        fallback_api_keys: fallbackKeys.filter(Boolean),
      }),
    });
    const data = await resp.json().catch(() => ({}));
    if (!resp.ok) {
      return jsonResponse({ error: data.loi || data.error || `Không tạo được phiên quét VPS (HTTP ${resp.status})` }, resp.status);
    }
    return jsonResponse({ ok: true, ...data });
  }

  if (step === 'submit') {
    const jobId = String(body?.job_id || '').trim();
    if (!jobId) return jsonResponse({ error: 'Thiếu job_id.' }, 400);
    const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${secret}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        action: 'vps_scan_submit',
        tenant_id: tenantId,
        is_super_admin: isSuper,
        job_id: jobId,
      }),
    });
    const data = await resp.json().catch(() => ({}));
    if (!resp.ok) {
      return jsonResponse({ error: data.loi || data.error || `Lỗi gửi phiên quét VPS (HTTP ${resp.status})` }, resp.status);
    }
    return jsonResponse({ ok: true, ...data });
  }

  return jsonResponse({ error: 'Bước xử lý quét ảnh VPS không hợp lệ.' }, 400);
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const user = auth.user;
  const isAdmin = user.role === 'admin' || isSuperAdminUser(user);
  const isManager = user.role === 'manager';
  if (!isAdmin && !isManager) {
    return jsonResponse({ error: 'Bạn không có quyền xem trạng thái quét ảnh siêu thị.' }, 403);
  }

  const { workerBase, secret } = getWorkerBridgeCfg(env);
  if (!workerBase || secret.length < 12) {
    return jsonResponse({ error: 'Chưa cấu hình cầu nối VPS Worker.' }, 503);
  }

  const url = new URL(request.url);
  const jobId = String(url.searchParams.get('job_id') || '').trim();
  const storeId = String(url.searchParams.get('store_id') || '').trim();
  if (!jobId) return jsonResponse({ error: 'Thiếu job_id.' }, 400);

  const isSuper = isSuperAdminUser(user);
  const tenantId = isSuper ? 'duongnt' : String(user.tenant_id || user.username || 'dung').trim().toLowerCase();

  const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${secret}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      action: 'vps_scan_status',
      tenant_id: tenantId,
      is_super_admin: isSuper,
      job_id: jobId,
    }),
  });
  const data = await resp.json().catch(() => ({}));
  if (!resp.ok) {
    return jsonResponse({ error: data.loi || data.error || `Lỗi kiểm tra trạng thái VPS (HTTP ${resp.status})` }, resp.status);
  }

  let synced = false;
  if (data?.job?.status === 'done' && (storeId || data.job.sieu_thi_id)) {
    try {
      const targetSid = storeId || String(data.job.sieu_thi_id);
      const ctx = await ensureTenantOwnerAndStores(env, user, targetSid);
      if (ctx?.activeStore) {
        synced = await syncActiveStoreFromWorker(env, ctx, ctx.activeStore, { force: true });
      }
    } catch {}
  }

  return jsonResponse({ ok: true, job: data.job || null, synced });
}
