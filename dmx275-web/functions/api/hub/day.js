import { isGuestLikeRole, jsonResponse, requireAuth } from '../../_lib/auth.js';
import {
  ensureTenantOwnerAndStores,
  getTenantHubPolicies,
  loadStoreMonthDataset,
  patchStoreDayAndSettings,
  sanitizeCaiDatForClient,
} from '../../_lib/dmx-hub.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const user = auth.user;
  if (isGuestLikeRole(user.role)) {
    return jsonResponse({ error: 'Tài khoản PG không được phép xem dữ liệu kinh doanh siêu thị.' }, 403);
  }

  const url = new URL(request.url);
  const storeId = url.searchParams.get('store_id') || '';
  const ngay = url.searchParams.get('ngay') || '';

  const ctx = await ensureTenantOwnerAndStores(env, user, storeId);
  if (user.role === 'user') {
    const policies = await getTenantHubPolicies(env, ctx.tenantId);
    if (!policies.allow_staff_board_view) {
      return jsonResponse(
        { error: 'Chủ siêu thị đang khóa chế độ xem bảng tổng hợp chung. Bạn vẫn xem được đầy đủ thẻ cá nhân của mình.' },
        403
      );
    }
  }

  const dataset = await loadStoreMonthDataset(env, ctx.activeStore.owner_user_id, ctx.activeStore.id, ngay);
  return jsonResponse({
    ok: true,
    store: ctx.activeStore,
    cai_dat: sanitizeCaiDatForClient(ctx.activeCaiDat, user),
    dataset,
  });
}

export async function onRequestPatch(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Dữ liệu cập nhật không hợp lệ.' }, 400);
  }

  const result = await patchStoreDayAndSettings(env, auth.user, body);
  if (result.error) return result.error;
  return jsonResponse(result.data, 200);
}
