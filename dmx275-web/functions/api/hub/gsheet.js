import { isSuperAdminUser, jsonResponse, requireAuth } from '../../_lib/auth.js';
import { ensureTenantOwnerAndStores } from '../../_lib/dmx-hub.js';

function extractGoogleSheetId(rawUrl) {
  const s = String(rawUrl || '').trim();
  if (!s) return '';
  try {
    const u = new URL(s);
    if (u.protocol !== 'https:') return '';
    if (u.hostname !== 'docs.google.com') return '';
    const m = /\/spreadsheets\/d\/([a-zA-Z0-9_-]{15,120})/.exec(u.pathname);
    return m ? m[1] : '';
  } catch {
    return '';
  }
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const user = auth.user;
  const isSuper = isSuperAdminUser(user);
  const ctx = await ensureTenantOwnerAndStores(env, user);
  const canView = isSuper || (user.role === 'admin' && Number(ctx.owner?.cho_xem_thi_dua_tinh) === 1);
  if (!canView) {
    return jsonResponse({ error: 'Tài khoản chưa được cấp quyền xem Thi đua Tỉnh.' }, 403);
  }

  const body = await request.json().catch(() => ({}));
  const sheetId = extractGoogleSheetId(body?.url);
  if (!sheetId) {
    return jsonResponse(
      { error: 'Link Google Sheet không hợp lệ. Hãy dán đúng link dạng https://docs.google.com/spreadsheets/d/...' },
      400
    );
  }

  const exportUrl = `https://docs.google.com/spreadsheets/d/${sheetId}/export?format=xlsx`;
  const resp = await fetch(exportUrl, {
    redirect: 'follow',
    headers: { 'User-Agent': 'DMX-Hub-VTB/1.0' },
  });
  if (!resp.ok) {
    return jsonResponse(
      {
        error: `Không tải được Google Sheet (HTTP ${resp.status}). Kiểm tra quyền chia sẻ "Bất kỳ ai có đường liên kết đều có thể xem".`,
      },
      502
    );
  }

  const ct = String(resp.headers.get('content-type') || '').toLowerCase();
  if (ct.includes('text/html')) {
    return jsonResponse(
      {
        error: 'Google Sheet đang ở chế độ riêng tư. Hãy bật chia sẻ "Bất kỳ ai có đường liên kết đều có thể xem".',
      },
      403
    );
  }

  const buf = await resp.arrayBuffer();
  return new Response(buf, {
    status: 200,
    headers: {
      'Content-Type': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'Cache-Control': 'no-store',
    },
  });
}
