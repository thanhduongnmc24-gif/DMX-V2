import { jsonResponse, requireAuth } from '../../_lib/auth.js';
import { getStaffPersonalPerformance } from '../../_lib/dmx-hub.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const url = new URL(request.url);
  const ngay = url.searchParams.get('ngay') || '';
  const includeAi = url.searchParams.get('include_ai') === '1';
  const onlyAi = url.searchParams.get('only_ai') === '1';
  const vibe = String(url.searchParams.get('vibe') || '').trim().toLowerCase();
  const overrideMaNV =
    (auth.user.role === 'admin' || auth.user.role === 'manager') && url.searchParams.get('ma_nv')
      ? url.searchParams.get('ma_nv')
      : '';

  const effectiveUser = overrideMaNV ? { ...auth.user, ma_nv: overrideMaNV } : auth.user;
  const res = await getStaffPersonalPerformance(env, effectiveUser, ngay, { includeAi, onlyAi, vibe });
  if (res.error) return res.error;
  return jsonResponse({ ok: true, ...res.data });
}
