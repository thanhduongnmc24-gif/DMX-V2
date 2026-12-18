import { isSuperAdminUser, jsonResponse, requireAdmin, requireManagerOrAdmin } from '../../_lib/auth.js';
import {
  bumpUnifiedSyncMeta,
  ensureTenantOwnerAndStores,
  getTenantHubPolicies,
  setTenantHubPolicy,
  syncStoreMutationToWorker,
} from '../../_lib/dmx-hub.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const ctx = await ensureTenantOwnerAndStores(env, auth.user);
  const policies = await getTenantHubPolicies(env, ctx.tenantId);
  return jsonResponse({
    ok: true,
    stores: ctx.stores,
    active_store_id: ctx.activeStore?.id || '',
    policies,
  });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const body = await request.json().catch(() => ({}));
  const action = String(body?.action || '').trim().toLowerCase();

  // Chuyển siêu thị đang chọn: cho phép cả Manager và Admin
  if (action === 'select') {
    const auth = await requireManagerOrAdmin(request, env);
    if (auth.error) return auth.error;
    const sid = String(body?.store_id || '').trim();
    const ctx = await ensureTenantOwnerAndStores(env, auth.user, sid);
    const chosen = ctx.stores.find((s) => s.id === sid);
    if (!chosen) {
      return jsonResponse({ error: 'Siêu thị không tồn tại hoặc không thuộc quyền quản lý.' }, 404);
    }
    const isoNow = new Date().toISOString();
    await env.DB.prepare(
      `INSERT INTO dmx_ho_so (nguoi_dung_id, ten_dang_nhap, cai_dat, sieu_thi_dang_chon, ngay_tao, ngay_cap_nhat)
       VALUES (?, ?, '{}', ?, ?, ?)
       ON CONFLICT(nguoi_dung_id) DO UPDATE SET
         sieu_thi_dang_chon = excluded.sieu_thi_dang_chon,
         ngay_cap_nhat = excluded.ngay_cap_nhat`
    )
      .bind(ctx.owner.id, ctx.tenantId, chosen.id, isoNow, isoNow)
      .run();
    return jsonResponse({ ok: true, active_store_id: chosen.id, stores: ctx.stores });
  }

  // Các thao tác thêm/sửa/xóa siêu thị hoặc đổi chính sách xem bảng của Nhân viên: CHỈ Admin / duongnt
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;
  const ctx = await ensureTenantOwnerAndStores(env, auth.user);
  const isoNow = new Date().toISOString();

  if (action === 'set_policy') {
    if (typeof body.allow_staff_board_view === 'boolean' || body.allow_staff_board_view === 0 || body.allow_staff_board_view === 1) {
      await setTenantHubPolicy(env, ctx.tenantId, 'allow_staff_board_view', body.allow_staff_board_view ? '1' : '0');
    }
    const policies = await getTenantHubPolicies(env, ctx.tenantId);
    return jsonResponse({ ok: true, policies });
  }

  if (action === 'create') {
    const ma = String(body?.ma_sieu_thi || '').trim().toUpperCase();
    const ten = String(body?.ten_sieu_thi || '').trim();
    if (!/^[A-Z0-9._-]{1,30}$/.test(ma) || !ten || ten.length > 120) {
      return jsonResponse({ error: 'Mã siêu thị chỉ gồm chữ, số, dấu chấm/gạch ngang (1–30 ký tự) và tên tối đa 120 ký tự.' }, 400);
    }
    const newId = crypto.randomUUID();
    await env.DB.prepare(
      `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
       VALUES (?, ?, ?, ?, '{}', ?, ?)`
    )
      .bind(newId, ctx.owner.id, ma, ten, isoNow, isoNow)
      .run();
    await bumpUnifiedSyncMeta(env, { data: true });
    await syncStoreMutationToWorker(env, ctx, {
      sub_action: 'create',
      store_id: newId,
      owner_user_id: ctx.owner.id,
      ma_sieu_thi: ma,
      ten_sieu_thi: ten,
    });
    const refreshed = await ensureTenantOwnerAndStores(env, auth.user, newId);
    return jsonResponse({ ok: true, store_id: newId, stores: refreshed.stores }, 201);
  }

  if (action === 'rename') {
    const sid = String(body?.store_id || '').trim();
    const target = ctx.stores.find((s) => s.id === sid);
    if (!target || (!target.is_own_tenant && !isSuperAdminUser(auth.user))) {
      return jsonResponse({ error: 'Không tìm thấy siêu thị cần đổi tên.' }, 404);
    }
    const ma = String(body?.ma_sieu_thi || target.ma_sieu_thi).trim().toUpperCase();
    const ten = String(body?.ten_sieu_thi || target.ten_sieu_thi).trim();
    if (!/^[A-Z0-9._-]{1,30}$/.test(ma) || !ten) {
      return jsonResponse({ error: 'Mã hoặc tên siêu thị không hợp lệ.' }, 400);
    }
    await env.DB.prepare(
      'UPDATE dmx_sieu_thi SET ma_sieu_thi = ?, ten_sieu_thi = ?, ngay_cap_nhat = ? WHERE id = ? AND nguoi_dung_id = ?'
    )
      .bind(ma, ten, isoNow, target.id, target.owner_user_id)
      .run();
    await bumpUnifiedSyncMeta(env, { data: true });
    await syncStoreMutationToWorker(env, ctx, {
      sub_action: 'rename',
      store_id: target.id,
      owner_user_id: target.owner_user_id,
      ma_sieu_thi: ma,
      ten_sieu_thi: ten,
    });
    const refreshed = await ensureTenantOwnerAndStores(env, auth.user, target.id);
    return jsonResponse({ ok: true, stores: refreshed.stores });
  }

  if (action === 'delete') {
    const sid = String(body?.store_id || '').trim();
    const target = ctx.stores.find((s) => s.id === sid);
    if (!target || (!target.is_own_tenant && !isSuperAdminUser(auth.user))) {
      return jsonResponse({ error: 'Không tìm thấy siêu thị cần xóa.' }, 404);
    }
    const sameOwnerStores = ctx.stores.filter((s) => s.owner_user_id === target.owner_user_id);
    if (sameOwnerStores.length <= 1) {
      return jsonResponse({ error: 'Phải giữ lại ít nhất 1 siêu thị trong tài khoản.' }, 400);
    }
    await env.DB.prepare('DELETE FROM dmx_du_lieu_ngay WHERE nguoi_dung_id = ? AND sieu_thi_id = ?')
      .bind(target.owner_user_id, target.id)
      .run();
    await env.DB.prepare('DELETE FROM dmx_du_lieu_ngay_ver WHERE nguoi_dung_id = ? AND sieu_thi_id = ?')
      .bind(target.owner_user_id, target.id)
      .run()
      .catch(() => {});
    await env.DB.prepare('DELETE FROM dmx_line_lich_gui WHERE nguoi_dung_id = ? AND sieu_thi_id = ?')
      .bind(target.owner_user_id, target.id)
      .run()
      .catch(() => {});
    await env.DB.prepare('DELETE FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ?')
      .bind(target.id, target.owner_user_id)
      .run();
    await bumpUnifiedSyncMeta(env, { data: true, sched: true });
    const refreshed = await ensureTenantOwnerAndStores(env, auth.user);
    return jsonResponse({ ok: true, stores: refreshed.stores, active_store_id: refreshed.activeStore?.id || '' });
  }

  return jsonResponse({ error: 'Thao tác siêu thị không hợp lệ.' }, 400);
}
