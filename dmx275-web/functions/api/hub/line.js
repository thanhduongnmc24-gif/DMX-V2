import { DEFAULT_DMX_WORKER_URL, isSuperAdminUser, jsonResponse, requireAdmin } from '../../_lib/auth.js';
import { bumpUnifiedSyncMeta, ensureTenantOwnerAndStores, safeJsonParse } from '../../_lib/dmx-hub.js';
import { getUserTenantId } from '../../_lib/tenant.js';

function isVpsGroupId(gid) {
  const s = String(gid || '').trim();
  return Boolean(s && !/^C[0-9a-f]{32}$/i.test(s));
}

async function sha256Hex(str) {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(str));
  return Array.from(new Uint8Array(buf))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function getWorkerBridgeCfg(env) {
  const workerBase = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
    .trim()
    .replace(/\/+$/, '');
  const secret = String(env.DMX_SYNC_SECRET || '').trim();
  return { workerBase, secret, ready: Boolean(workerBase && secret.length >= 12) };
}

async function callLineWorkerBridge(env, user, payload) {
  const { workerBase, secret, ready } = getWorkerBridgeCfg(env);
  if (!ready) return null;
  const isSuper = isSuperAdminUser(user);
  const tenantId = isSuper ? 'duongnt' : getUserTenantId(user);
  const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${secret}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      ...payload,
      tenant_id: tenantId,
      is_super_admin: isSuper,
    }),
  });
  const data = await resp.json().catch(() => ({}));
  return { ok: resp.ok, status: resp.status, data };
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const url = new URL(request.url);
  const storeId = url.searchParams.get('store_id') || '';

  // Ưu tiên đọc trực tiếp từ dmx-v2-db trên Worker (nguồn chuẩn của cả App iOS, Bot OA & Bot VPS)
  const bridged = await callLineWorkerBridge(env, auth.user, {
    action: 'line_config',
    store_id: storeId,
  }).catch(() => null);
  if (bridged) {
    if (!bridged.ok) {
      return jsonResponse({ error: bridged.data?.loi || bridged.data?.error || `HTTP ${bridged.status}` }, bridged.status);
    }
    return jsonResponse(bridged.data);
  }

  // Fallback cục bộ (khi chạy unit test không có DMX_SYNC_SECRET)
  const ctx = await ensureTenantOwnerAndStores(env, auth.user, storeId);
  const ownerId = ctx.activeStore.owner_user_id;
  const sid = ctx.activeStore.id;

  const [linkRow, nhomRes, lichRes] = await Promise.all([
    env.DB.prepare('SELECT line_user_id, ngay_cap_nhat FROM dmx_line_lien_ket WHERE nguoi_dung_id = ? ORDER BY ngay_cap_nhat DESC LIMIT 1')
      .bind(ownerId)
      .first()
      .catch(() => null),
    env.DB.prepare('SELECT line_group_id, ten_nhom, dang_hoat_dong FROM dmx_line_nhom WHERE nguoi_dung_id = ? ORDER BY ngay_tao ASC')
      .bind(ownerId)
      .all(),
    env.DB.prepare(
      'SELECT id, line_group_id, sieu_thi_id, gio, cac_thu, cac_noi_dung, kieu_gui, dang_hoat_dong FROM dmx_line_lich_gui WHERE nguoi_dung_id = ? AND sieu_thi_id = ? ORDER BY gio ASC'
    )
      .bind(ownerId, sid)
      .all(),
  ]);

  const vpsGroups = (nhomRes?.results || []).filter((g) => isVpsGroupId(g.line_group_id));
  const groupIds = vpsGroups.map((g) => String(g.line_group_id));
  const nhacMap = new Map();
  if (groupIds.length > 0) {
    const ph = groupIds.map(() => '?').join(',');
    const nhacRes = await env.DB.prepare(
      `SELECT line_group_id, bat_nhac_phan_hoi, so_phut_cho FROM dmx_line_cau_hinh_nhac WHERE line_group_id IN (${ph})`
    )
      .bind(...groupIds)
      .all()
      .catch(() => ({ results: [] }));
    for (const r of nhacRes?.results || []) {
      nhacMap.set(String(r.line_group_id), {
        bat_nhac_phan_hoi: Number(r.bat_nhac_phan_hoi) === 1,
        so_phut_cho: Number(r.so_phut_cho || 30),
      });
    }
  }
  const rawLineUid = String(linkRow?.line_user_id || '').trim();
  const lineUidMask = rawLineUid.length > 10 ? `${rawLineUid.slice(0, 6)}…${rawLineUid.slice(-4)}` : rawLineUid;

  return jsonResponse({
    ok: true,
    cho_dung_bot: ctx.isSuper || Number(ctx.owner?.la_admin) === 1 || Number(ctx.owner?.cho_dung_bot) === 1,
    owner_username: String(ctx.owner?.username || ''),
    da_lien_ket_line: Boolean(rawLineUid),
    line_user_id_mask: lineUidMask,
    lien_ket_luc: String(linkRow?.ngay_cap_nhat || ''),
    oa_groups_count: (nhomRes?.results || []).filter((g) => !isVpsGroupId(g.line_group_id) && Number(g.dang_hoat_dong) === 1).length,
    groups: vpsGroups.map((g) => {
      const nh = nhacMap.get(String(g.line_group_id));
      return {
        line_group_id: g.line_group_id,
        ten_nhom: g.ten_nhom,
        dang_hoat_dong: Number(g.dang_hoat_dong) === 1,
        da_gan_oa: false,
        bat_nhac_phan_hoi: nh ? nh.bat_nhac_phan_hoi : false,
        so_phut_cho: nh ? nh.so_phut_cho : 30,
      };
    }),
    schedules: (lichRes?.results || [])
      .filter((l) => isVpsGroupId(l.line_group_id))
      .map((l) => ({
        id: l.id,
        line_group_id: l.line_group_id,
        sieu_thi_id: l.sieu_thi_id,
        gio: String(l.gio || '').slice(0, 5),
        cac_thu: safeJsonParse(l.cac_thu, []),
        cac_noi_dung: safeJsonParse(l.cac_noi_dung, []),
        kieu_gui: l.kieu_gui || 'anh',
        dang_hoat_dong: Number(l.dang_hoat_dong) === 1,
      })),
  });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const body = await request.json().catch(() => ({}));
  const action = String(body?.action || '').trim().toLowerCase();

  const bridgeActionMap = {
    link_account: 'line_link',
    unlink_account: 'line_unlink',
    group_code: 'line_group_code',
    delete_group: 'line_delete_group',
    save_schedule: 'line_save_schedule',
    reminder: 'line_reminder',
  };
  if (bridgeActionMap[action]) {
    const bridged = await callLineWorkerBridge(env, auth.user, {
      ...body,
      action: bridgeActionMap[action],
    }).catch(() => null);
    if (bridged) {
      if (!bridged.ok) {
        return jsonResponse({ error: bridged.data?.loi || bridged.data?.error || `HTTP ${bridged.status}` }, bridged.status);
      }
      return jsonResponse(bridged.data);
    }
  }

  // Fallback cục bộ khi chạy unit test không có Worker bridge
  const ctx = await ensureTenantOwnerAndStores(env, auth.user, body?.store_id);
  const botAllowed = ctx.isSuper || Number(ctx.owner?.la_admin) === 1 || Number(ctx.owner?.cho_dung_bot) === 1;
  if (!botAllowed) {
    return jsonResponse({ error: 'Tài khoản Chủ siêu thị này chưa được bật quyền sử dụng LINE Bot.' }, 403);
  }

  const ownerId = ctx.activeStore.owner_user_id;
  const sid = ctx.activeStore.id;
  const isoNow = new Date().toISOString();

  if (action === 'link_account') {
    const maSach = String(body?.ma || '').replace(/\D/g, '');
    if (maSach.length !== 6) {
      return jsonResponse({ error: 'Mã liên kết LINE phải gồm đúng 6 chữ số.' }, 400);
    }
    const maHash = await sha256Hex(maSach);
    const row = await env.DB.prepare('SELECT line_user_id FROM dmx_line_ma_lien_ket WHERE ma_hash = ? AND het_han > ? LIMIT 1')
      .bind(maHash, isoNow)
      .first();
    if (!row?.line_user_id) {
      return jsonResponse({ error: 'Mã liên kết không đúng hoặc đã hết hạn. Hãy nhắn /lienket cho Bot OA để lấy mã mới.' }, 400);
    }
    await env.DB.batch([
      env.DB.prepare('DELETE FROM dmx_line_lien_ket WHERE nguoi_dung_id = ?').bind(ownerId),
      env.DB.prepare(
        `INSERT INTO dmx_line_lien_ket (line_user_id, nguoi_dung_id, ngay_tao, ngay_cap_nhat)
         VALUES (?, ?, ?, ?)
         ON CONFLICT(line_user_id) DO UPDATE SET nguoi_dung_id = excluded.nguoi_dung_id, ngay_cap_nhat = excluded.ngay_cap_nhat`
      ).bind(row.line_user_id, ownerId, isoNow, isoNow),
      env.DB.prepare('DELETE FROM dmx_line_ma_lien_ket WHERE line_user_id = ?').bind(row.line_user_id),
    ]);
    return jsonResponse({ ok: true, thong_bao: 'Đã liên kết tài khoản LINE thành công!' });
  }

  if (action === 'unlink_account') {
    await env.DB.prepare('DELETE FROM dmx_line_lien_ket WHERE nguoi_dung_id = ?').bind(ownerId).run();
    return jsonResponse({ ok: true, thong_bao: 'Đã hủy liên kết tài khoản LINE.' });
  }

  if (action === 'group_code') {
    const arr = new Uint32Array(1);
    crypto.getRandomValues(arr);
    const otp = String(100000 + (arr[0] % 900000));
    const maHash = await sha256Hex(otp);
    const hetHan = new Date(Date.now() + 10 * 60_000).toISOString();
    await env.DB.prepare('DELETE FROM dmx_line_ma_gan_nhom WHERE nguoi_dung_id = ?').bind(ownerId).run();
    await env.DB.prepare('INSERT INTO dmx_line_ma_gan_nhom (ma_hash, nguoi_dung_id, het_han, ngay_tao) VALUES (?, ?, ?, ?)')
      .bind(maHash, ownerId, hetHan, isoNow)
      .run();
    return jsonResponse({ ok: true, otp, ma: otp, expires_minutes: 10 });
  }

  if (action === 'delete_group') {
    const groupId = String(body?.line_group_id || '').trim();
    if (!groupId) return jsonResponse({ error: 'Thiếu mã nhóm LINE cần xóa.' }, 400);
    await env.DB.batch([
      env.DB.prepare('DELETE FROM dmx_line_lich_gui WHERE line_group_id = ? AND nguoi_dung_id = ?').bind(groupId, ownerId),
      env.DB.prepare('DELETE FROM dmx_line_cau_hinh_nhac WHERE line_group_id = ?').bind(groupId),
      env.DB.prepare('DELETE FROM dmx_line_nhom WHERE line_group_id = ? AND nguoi_dung_id = ?').bind(groupId, ownerId),
    ]);
    await bumpUnifiedSyncMeta(env, { sched: true });
    return jsonResponse({ ok: true });
  }

  if (action === 'save_schedule') {
    const groupId = String(body?.line_group_id || '').trim();
    const gio = String(body?.gio || '').trim();
    const cacThu = Array.isArray(body?.cac_thu) ? body.cac_thu.map(Number).filter((n) => n >= 1 && n <= 7) : [];
    const cacNoiDung = Array.isArray(body?.cac_noi_dung) ? body.cac_noi_dung.map(String).filter(Boolean) : [];
    const kieuGui = body?.kieu_gui === 'text' ? 'text' : 'anh';
    const dangHoatDong = body?.dang_hoat_dong !== false;

    if (!groupId || !/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/.test(gio) || !cacThu.length || !cacNoiDung.length) {
      return jsonResponse({ error: 'Vui lòng chọn nhóm LINE, giờ gửi, các thứ trong tuần và ít nhất 1 loại báo cáo.' }, 400);
    }
    if (!isVpsGroupId(groupId)) {
      return jsonResponse({ error: 'Nhóm này thuộc Bot OA. Hãy gõ /gannhom MÃ để gắn Bot VPS gửi lịch tự động.' }, 400);
    }

    const gioFull = gio.length === 5 ? `${gio}:00` : gio;
    const editId = String(body?.id || '').trim();
    const schedId = editId || crypto.randomUUID();
    if (editId) {
      await env.DB.prepare(
        `UPDATE dmx_line_lich_gui
         SET line_group_id = ?, sieu_thi_id = ?, gio = ?, cac_thu = ?, cac_noi_dung = ?, kieu_gui = ?, dang_hoat_dong = ?, lan_gui_cuoi = NULL, ngay_cap_nhat = ?
         WHERE id = ? AND nguoi_dung_id = ?`
      )
        .bind(groupId, sid, gioFull, JSON.stringify(cacThu), JSON.stringify(cacNoiDung), kieuGui, dangHoatDong ? 1 : 0, isoNow, editId, ownerId)
        .run();
    } else {
      await env.DB.prepare(
        `INSERT INTO dmx_line_lich_gui (id, line_group_id, nguoi_dung_id, sieu_thi_id, gio, cac_thu, cac_noi_dung, kieu_gui, dang_hoat_dong, lan_gui_cuoi, ngay_tao, ngay_cap_nhat)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)`
      )
        .bind(schedId, groupId, ownerId, sid, gioFull, JSON.stringify(cacThu), JSON.stringify(cacNoiDung), kieuGui, dangHoatDong ? 1 : 0, isoNow, isoNow)
        .run();
    }
    await bumpUnifiedSyncMeta(env, { sched: true });
    return jsonResponse({ ok: true, id: schedId });
  }

  if (action === 'reminder') {
    const groupId = String(body?.line_group_id || '').trim();
    const bat = Boolean(body?.bat_nhac_phan_hoi);
    const soPhut = Math.max(1, Math.min(1440, Math.round(Number(body?.so_phut_cho || 30))));
    if (!groupId || !isVpsGroupId(groupId)) {
      return jsonResponse({ error: 'Mã nhóm LINE VPS không hợp lệ.' }, 400);
    }
    await env.DB.prepare(
      `INSERT INTO dmx_line_cau_hinh_nhac (line_group_id, bat_nhac_phan_hoi, so_phut_cho, ngay_cap_nhat)
       VALUES (?, ?, ?, ?)
       ON CONFLICT(line_group_id) DO UPDATE SET
         bat_nhac_phan_hoi = excluded.bat_nhac_phan_hoi,
         so_phut_cho = excluded.so_phut_cho,
         ngay_cap_nhat = excluded.ngay_cap_nhat`
    )
      .bind(groupId, bat ? 1 : 0, soPhut, isoNow)
      .run();
    await bumpUnifiedSyncMeta(env, { sched: true });
    return jsonResponse({ ok: true });
  }

  return jsonResponse({ error: 'Thao tác cấu hình LINE Bot không hợp lệ.' }, 400);
}

export async function onRequestDelete(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const url = new URL(request.url);
  const id = String(url.searchParams.get('id') || '').trim();
  const storeId = url.searchParams.get('store_id') || '';
  if (!id) return jsonResponse({ error: 'Thiếu mã lịch cần xóa.' }, 400);

  const bridged = await callLineWorkerBridge(env, auth.user, {
    action: 'line_delete_schedule',
    id,
    store_id: storeId,
  }).catch(() => null);
  if (bridged) {
    if (!bridged.ok) {
      return jsonResponse({ error: bridged.data?.loi || bridged.data?.error || `HTTP ${bridged.status}` }, bridged.status);
    }
    return jsonResponse(bridged.data);
  }

  const ctx = await ensureTenantOwnerAndStores(env, auth.user, storeId);
  if (isSuperAdminUser(auth.user)) {
    await env.DB.prepare('DELETE FROM dmx_line_lich_gui WHERE id = ?').bind(id).run();
  } else {
    await env.DB.prepare('DELETE FROM dmx_line_lich_gui WHERE id = ? AND nguoi_dung_id = ?')
      .bind(id, ctx.activeStore.owner_user_id)
      .run();
  }
  await bumpUnifiedSyncMeta(env, { sched: true });
  return jsonResponse({ ok: true });
}
