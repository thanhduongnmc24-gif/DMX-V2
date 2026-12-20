import { isSuperAdminUser, jsonResponse, requireAuth } from '../../_lib/auth.js';
import { ensureTenantOwnerAndStores } from '../../_lib/dmx-hub.js';
import { getUserTenantId } from '../../_lib/tenant.js';

const MAX_VTB_CACHE_BYTES = 12 * 1024 * 1024; // 12 MB JSON

function vtbR2Key(tenantId, cheDo) {
  const safeTenant = String(tenantId || 'dung').replace(/[^a-z0-9._-]/gi, '').toLowerCase() || 'dung';
  const safeMode = cheDo === 'realtime' ? 'realtime' : 'luyKe';
  return `vtb-cache/${safeTenant}/${safeMode}.json`;
}

async function authorizeVtb(request, env) {
  const auth = await requireAuth(request, env);
  if (auth.error) return { error: auth.error };

  const user = auth.user;
  const isSuper = isSuperAdminUser(user);
  const ctx = await ensureTenantOwnerAndStores(env, user);
  const canView = isSuper || (user.role === 'admin' && Number(ctx.owner?.cho_xem_thi_dua_tinh) === 1);
  if (!canView) {
    return { error: jsonResponse({ error: 'Tài khoản chưa được cấp quyền xem Thi đua Tỉnh.' }, 403) };
  }
  const tenantId = getUserTenantId(user);
  return { user, tenantId };
}

async function readR2Json(bucket, key) {
  if (!bucket) return null;
  try {
    const obj = await bucket.get(key);
    if (!obj) return null;
    const txt = await obj.text();
    if (!txt) return null;
    const parsed = JSON.parse(txt);
    return parsed && typeof parsed === 'object' ? parsed : null;
  } catch {
    return null;
  }
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const check = await authorizeVtb(request, env);
  if (check.error) return check.error;

  const { tenantId } = check;
  const bucket = env.BUCKET || null;
  if (!bucket) {
    return jsonResponse({ ok: true, tenant_id: tenantId, luyKe: null, realtime: null, storage: 'none' }, 200);
  }

  const [luyKe, realtime] = await Promise.all([
    readR2Json(bucket, vtbR2Key(tenantId, 'luyKe')),
    readR2Json(bucket, vtbR2Key(tenantId, 'realtime')),
  ]);

  return new Response(
    JSON.stringify({
      ok: true,
      tenant_id: tenantId,
      luyKe,
      realtime,
    }),
    {
      status: 200,
      headers: {
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'no-store',
      },
    }
  );
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const check = await authorizeVtb(request, env);
  if (check.error) return check.error;

  const { user, tenantId } = check;
  const bucket = env.BUCKET || null;
  if (!bucket) {
    return jsonResponse({ ok: false, error: 'Máy chủ chưa gắn kho lưu trữ R2 (BUCKET).' }, 503);
  }

  const rawText = await request.text();
  if (!rawText || rawText.length > MAX_VTB_CACHE_BYTES) {
    return jsonResponse({ error: 'Dữ liệu file Thi đua Tỉnh quá lớn hoặc bị rỗng (tối đa 12MB).' }, 400);
  }

  let body = null;
  try {
    body = JSON.parse(rawText);
  } catch {
    return jsonResponse({ error: 'Dữ liệu JSON không hợp lệ.' }, 400);
  }

  const cheDo = body?.cheDo === 'realtime' ? 'realtime' : body?.cheDo === 'luyKe' ? 'luyKe' : '';
  const data = body?.data;
  if (!cheDo || !data || typeof data !== 'object') {
    return jsonResponse({ error: 'Thiếu cheDo (luyKe/realtime) hoặc dữ liệu file đã phân tích.' }, 400);
  }

  const savedAt = Number(data.savedAt) > 0 ? Number(data.savedAt) : Date.now();
  const payloadObj = {
    ...data,
    cheDo,
    savedAt,
    savedBy: String(user.username || ''),
  };
  const serialized = JSON.stringify(payloadObj);
  if (serialized.length > MAX_VTB_CACHE_BYTES) {
    return jsonResponse({ error: 'Dữ liệu lưu vượt quá giới hạn 12MB.' }, 413);
  }

  const key = vtbR2Key(tenantId, cheDo);
  await bucket.put(key, serialized, {
    httpMetadata: {
      contentType: 'application/json; charset=utf-8',
      cacheControl: 'no-store',
    },
  });

  return jsonResponse({
    ok: true,
    tenant_id: tenantId,
    cheDo,
    savedAt,
    tenFile: String(payloadObj.tenFile || ''),
  });
}

export async function onRequestDelete(context) {
  const { request, env } = context;
  const check = await authorizeVtb(request, env);
  if (check.error) return check.error;

  const { tenantId } = check;
  const bucket = env.BUCKET || null;
  const url = new URL(request.url);
  const cheDo = String(url.searchParams.get('cheDo') || 'all').trim();

  const keys = [];
  if (cheDo === 'luyKe' || cheDo === 'all') keys.push(vtbR2Key(tenantId, 'luyKe'));
  if (cheDo === 'realtime' || cheDo === 'all') keys.push(vtbR2Key(tenantId, 'realtime'));

  if (bucket && keys.length) {
    await Promise.all(keys.map((k) => bucket.delete(k).catch(() => {})));
  }

  return jsonResponse({ ok: true, tenant_id: tenantId, deleted: cheDo });
}
