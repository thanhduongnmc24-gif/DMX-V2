import { isSuperAdminUser, jsonResponse, requireAdmin } from '../../_lib/auth.js';
import { ensureTenantOwnerAndStores } from '../../_lib/dmx-hub.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const ctx = await ensureTenantOwnerAndStores(env, auth.user);
  const { results } = await env.DB.prepare(
    `SELECT page_id, ten_fanpage, token_cuoi, co_app_secret, verify_token, bat_ai, ten_sieu_thi, dia_chi,
            gio_mo_cua, hotline, kien_thuc, giong_dieu, phut_tam_dung_khi_nv_tra_loi, bao_tin_line_khi_co_sdt,
            tong_tin_da_tra_loi, lan_tra_loi_cuoi, ngay_cap_nhat
     FROM dmx_fb_messenger_pages
     WHERE nguoi_dung_id = ?
     ORDER BY ngay_cap_nhat DESC`
  )
    .bind(ctx.activeStore.owner_user_id)
    .all();

  return jsonResponse({
    ok: true,
    pages: (results || []).map((p) => ({
      ...p,
      bat_ai: Number(p.bat_ai) === 1,
      co_app_secret: Number(p.co_app_secret) === 1,
      bao_tin_line_khi_co_sdt: Number(p.bao_tin_line_khi_co_sdt) === 1,
    })),
  });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const body = await request.json().catch(() => ({}));
  const pageId = String(body?.page_id || '').trim();
  if (!/^[A-Za-z0-9._-]{4,64}$/.test(pageId)) {
    return jsonResponse({ error: 'Page ID Fanpage không hợp lệ.' }, 400);
  }

  const ctx = await ensureTenantOwnerAndStores(env, auth.user);
  const ownerId = ctx.activeStore.owner_user_id;
  const isoNow = new Date().toISOString();

  const existing = await env.DB.prepare('SELECT * FROM dmx_fb_messenger_pages WHERE page_id = ? LIMIT 1')
    .bind(pageId)
    .first();
  if (existing && String(existing.nguoi_dung_id) !== String(ownerId) && !isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Fanpage này đang thuộc quản lý của tài khoản khác.' }, 403);
  }

  const tenFanpage = String(body?.ten_fanpage ?? existing?.ten_fanpage ?? '').trim();
  const tenSieuThi = String(body?.ten_sieu_thi ?? existing?.ten_sieu_thi ?? ctx.activeStore.ten_sieu_thi).trim();
  const diaChi = String(body?.dia_chi ?? existing?.dia_chi ?? '').trim();
  const gioMoCua = String(body?.gio_mo_cua ?? existing?.gio_mo_cua ?? '08:00 - 22:00 hàng ngày').trim();
  const hotline = String(body?.hotline ?? existing?.hotline ?? '').trim();
  const kienThuc = String(body?.kien_thuc ?? existing?.kien_thuc ?? '').trim();
  const giongDieu = String(
    body?.giong_dieu ??
      existing?.giong_dieu ??
      'thân thiện, lịch sự, xưng em và gọi khách là anh/chị, ngắn gọn dễ hiểu'
  ).trim();
  const verifyToken = String(body?.verify_token ?? existing?.verify_token ?? '').trim();
  const batAi = body?.bat_ai !== undefined ? (body.bat_ai ? 1 : 0) : Number(existing?.bat_ai ?? 1);
  const phutTamDung = Math.max(5, Math.min(1440, Number(body?.phut_tam_dung_khi_nv_tra_loi ?? existing?.phut_tam_dung_khi_nv_tra_loi ?? 60)));
  const baoTinLine = body?.bao_tin_line_khi_co_sdt !== undefined ? (body.bao_tin_line_khi_co_sdt ? 1 : 0) : Number(existing?.bao_tin_line_khi_co_sdt ?? 1);

  if (existing) {
    await env.DB.prepare(
      `UPDATE dmx_fb_messenger_pages
       SET ten_fanpage = ?, verify_token = ?, bat_ai = ?, ten_sieu_thi = ?, dia_chi = ?, gio_mo_cua = ?, hotline = ?,
           kien_thuc = ?, giong_dieu = ?, phut_tam_dung_khi_nv_tra_loi = ?, bao_tin_line_khi_co_sdt = ?, ngay_cap_nhat = ?
       WHERE page_id = ?`
    )
      .bind(
        tenFanpage,
        verifyToken,
        batAi,
        tenSieuThi,
        diaChi,
        gioMoCua,
        hotline,
        kienThuc,
        giongDieu,
        phutTamDung,
        baoTinLine,
        isoNow,
        pageId
      )
      .run();
  } else {
    await env.DB.prepare(
      `INSERT INTO dmx_fb_messenger_pages (
        page_id, nguoi_dung_id, ten_fanpage, verify_token, bat_ai, ten_sieu_thi, dia_chi,
        gio_mo_cua, hotline, kien_thuc, giong_dieu, phut_tam_dung_khi_nv_tra_loi, bao_tin_line_khi_co_sdt,
        ngay_tao, ngay_cap_nhat
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
    )
      .bind(
        pageId,
        ownerId,
        tenFanpage,
        verifyToken,
        batAi,
        tenSieuThi,
        diaChi,
        gioMoCua,
        hotline,
        kienThuc,
        giongDieu,
        phutTamDung,
        baoTinLine,
        isoNow,
        isoNow
      )
      .run();
  }

  return jsonResponse({ ok: true, page_id: pageId });
}

export async function onRequestDelete(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const url = new URL(request.url);
  const pageId = String(url.searchParams.get('page_id') || '').trim();
  if (!pageId) return jsonResponse({ error: 'Thiếu page_id cần xóa.' }, 400);

  const ctx = await ensureTenantOwnerAndStores(env, auth.user);
  if (isSuperAdminUser(auth.user)) {
    await env.DB.prepare('DELETE FROM dmx_fb_messenger_pages WHERE page_id = ?').bind(pageId).run();
  } else {
    await env.DB.prepare('DELETE FROM dmx_fb_messenger_pages WHERE page_id = ? AND nguoi_dung_id = ?')
      .bind(pageId, ctx.activeStore.owner_user_id)
      .run();
  }
  return jsonResponse({ ok: true });
}
