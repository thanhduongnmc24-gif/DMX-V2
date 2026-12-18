import { isGuestLikeRole, isSuperAdminUser, jsonResponse, requireAuth } from '../../_lib/auth.js';
import {
  ensureTenantOwnerAndStores,
  getStaffPersonalPerformance,
  getTenantHubPolicies,
  loadStoreMonthDataset,
  sanitizeCaiDatForClient,
  syncActiveStoreFromWorker,
} from '../../_lib/dmx-hub.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const user = auth.user;
  if (isGuestLikeRole(user.role)) {
    return jsonResponse(
      { error: 'Tài khoản PG không được phép truy cập phân hệ Kinh doanh & Điều hành siêu thị.' },
      403
    );
  }

  const url = new URL(request.url);
  const storeId = url.searchParams.get('store_id') || '';
  const ngay = url.searchParams.get('ngay') || '';
  const forceSync = url.searchParams.get('force_sync') === '1';

  const ctx = await ensureTenantOwnerAndStores(
    env,
    user,
    storeId,
    typeof context.waitUntil === 'function' ? context.waitUntil.bind(context) : null,
    { forceSync }
  );
  if (ctx.activeStore) {
    await syncActiveStoreFromWorker(env, ctx, ctx.activeStore, { force: forceSync });
  }
  const policies = await getTenantHubPolicies(env, ctx.tenantId);

  // Cấp Nhân viên (user): chỉ nhận thẻ thành tích cá nhân đa siêu thị theo MSNV (+ bảng chung chỉ đọc nếu Chủ siêu thị bật cho phép)
  if (user.role === 'user') {
    const personal = await getStaffPersonalPerformance(env, user, ngay);
    if (personal.error) return personal.error;

    let readonlyBoard = null;
    if (policies.allow_staff_board_view && ctx.activeStore) {
      const ds = await loadStoreMonthDataset(env, ctx.activeStore.owner_user_id, ctx.activeStore.id, ngay);
      readonlyBoard = {
        store: ctx.activeStore,
        cai_dat: sanitizeCaiDatForClient(ctx.activeCaiDat, user),
        ngay: ds.ngay,
        du_lieu: ds.du_lieu,
        available_dates: ds.available_dates,
      };
    }

    return jsonResponse({
      ok: true,
      mode: 'staff_personal',
      role: user.role,
      ma_nv: user.ma_nv || personal.data?.ma_nv || '',
      policies,
      personal: personal.data,
      readonly_board: readonlyBoard,
    });
  }

  // Cấp Quản trị viên (manager), Chủ siêu thị (admin) và Siêu tài khoản (duongnt)
  const dataset = await loadStoreMonthDataset(
    env,
    ctx.activeStore.owner_user_id,
    ctx.activeStore.id,
    ngay
  );

  const isSuper = isSuperAdminUser(user);
  const canViewProvinceVtb = isSuper || (user.role === 'admin' && Number(ctx.owner?.cho_xem_thi_dua_tinh) === 1);

  return jsonResponse({
    ok: true,
    mode: 'management_full',
    role: user.role,
    is_super_admin: isSuper,
    can_view_province_vtb: canViewProvinceVtb,
    tenant_id: ctx.tenantId,
    policies,
    stores: ctx.stores,
    active_store: ctx.activeStore,
    cai_dat: sanitizeCaiDatForClient(ctx.activeCaiDat, user),
    dataset,
  });
}
