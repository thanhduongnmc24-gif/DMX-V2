import { DEFAULT_DMX_WORKER_URL, isSuperAdminUser, jsonResponse, requireManagerOrAdmin } from '../../_lib/auth.js';
import { ensureTenantOwnerAndStores, safeJsonParse } from '../../_lib/dmx-hub.js';

function getWorkerBridgeCfg(env) {
  const workerBase = String(env.DMX_WORKER_URL || env.DMX_SYNC_WORKER_URL || DEFAULT_DMX_WORKER_URL)
    .trim()
    .replace(/\/+$/, '');
  const secret = String(env.DMX_SYNC_SECRET || '').trim();
  return { workerBase, secret };
}

function collectGeminiKeys(caiDat, env) {
  const keys = [];
  const add = (k) => {
    const clean = String(k || '').trim();
    if (clean.length >= 20 && !keys.includes(clean)) keys.push(clean);
  };
  add(caiDat?.geminiApiKey);
  add(caiDat?.geminiApiKey2);
  add(caiDat?.geminiApiKey3);
  add(env?.GEMINI_API_KEY);
  return keys;
}

function fmtNumVN(v, maxFrac = 2) {
  const n = Number(v || 0);
  if (!Number.isFinite(n)) return '0';
  return n.toLocaleString('vi-VN', { minimumFractionDigits: 0, maximumFractionDigits: maxFrac });
}

function fmtPctVN(v, maxFrac = 1) {
  const n = Number(v || 0);
  if (!Number.isFinite(n)) return '0%';
  return `${n.toLocaleString('vi-VN', { minimumFractionDigits: 0, maximumFractionDigits: maxFrac })}%`;
}

function buildQuantitativeFallback(storeName, ngay, summary) {
  const dtQD = Number(summary.dtQD || 0);
  const targetQD = Number(summary.targetQD || 0);
  const duKienQD = Number(summary.duKienQD || 0);
  const ptDK = Number(summary.ptDuKien || 0);
  const dtThuc = Number(summary.dtThuc || 0);
  const ptQD = Number(summary.phanTramQuyDoi || 0);
  const ptTraGop = Number(summary.phanTramTraGop || 0);
  const soBill = Number(summary.soBill || 0);
  const luotKhach = Number(summary.luotKhach || 0);
  const pvtc = Number(summary.phanTramPVTC || 0);
  const dtRT = Number(summary.dtRT || 0);
  const tgRT = Number(summary.targetRT || 0);
  const ptRT = Number(summary.ptRT || 0);
  const monDat = Number(summary.soMonDat || 0);
  const tongMon = Number(summary.tongMon || 0);
  const ngayCon = Math.max(1, Number(summary.soNgayConLai || 1));
  const thieuQD = Math.max(0, targetQD - dtQD);
  const canNgay = thieuQD / ngayCon;

  const monManh = Array.isArray(summary.monManh) ? summary.monManh.slice(0, 4) : [];
  const monSat = Array.isArray(summary.monSatDich) ? summary.monSatDich.slice(0, 4) : [];
  const monYeu = Array.isArray(summary.monYeu) ? summary.monYeu.slice(0, 5) : [];
  const monSao = Array.isArray(summary.monSao) ? summary.monSao.slice(0, 4) : [];
  const nvTop = Array.isArray(summary.nvTop) ? summary.nvTop.slice(0, 3) : [];
  const nvBot = Array.isArray(summary.nvBottom) ? summary.nvBottom.slice(0, 3) : [];
  const nvCanKem = Array.isArray(summary.nvCanKem) ? summary.nvCanKem.slice(0, 4) : [];

  return [
    `🤖 BÁO CÁO THƯ KÝ ĐIỀU HÀNH — ${storeName.toUpperCase()} (${ngay || 'Hôm nay'})`,
    '',
    '📊 1. ĐÁNH GIÁ DOANH THU & CHỈ SỐ VẬN HÀNH',
    `• Lũy kế QĐ đạt ${fmtNumVN(dtQD)} / ${fmtNumVN(targetQD)} tr — Dự kiến cuối tháng ${fmtNumVN(duKienQD)} tr (${fmtPctVN(ptDK)} Target).`,
    `• Doanh thu Thực: ${fmtNumVN(dtThuc)} tr | % Quy đổi: ${fmtPctVN(ptQD)} | Trả chậm: ${fmtPctVN(ptTraGop)} | ${fmtNumVN(soBill, 0)} Bill / ${fmtNumVN(luotKhach, 0)} Khách (TLPVTC ${fmtPctVN(pvtc)}).`,
    dtRT > 0 || tgRT > 0
      ? `• Realtime trong ngày: ${fmtNumVN(dtRT)} / ${fmtNumVN(tgRT)} tr (${fmtPctVN(ptRT)} Target ngày).`
      : '• Chưa ghi nhận số Realtime hôm nay — cần đốc thúc mở hàng sớm ngay đầu ca.',
    '',
    `🏆 2. ĐÁNH GIÁ THI ĐUA NGÀNH HÀNG (${monDat}/${tongMon} MÔN ĐẠT)`,
    monManh.length ? `• Điểm mạnh dẫn đầu: ${monManh.join(', ')}.` : '• Chưa có ngành hàng vượt 100% dự kiến.',
    monSat.length ? `• Nhóm sát đích (85–99%) cần chốt ngay: ${monSat.join(', ')}.` : '• Không có ngành hàng nằm trong vùng sát đích 85–99%.',
    monYeu.length ? `• Điểm nghẽn cần tập trung gỡ (<85%): ${monYeu.join(', ')}.` : '• Toàn bộ ngành hàng đang bám sát tiến độ kế hoạch.',
    '',
    '👥 3. ĐÁNH GIÁ ĐỘI NGŨ NHÂN VIÊN (TOP & NHÓM CẦN KÈM CẶP)',
    nvTop.length ? `• Top dẫn đầu làm nòng cốt: ${nvTop.join('; ')}.` : '• Chưa có bảng xếp hạng doanh thu nhân viên.',
    nvBot.length ? `• Nhóm cuối bảng cần kèm 1-1: ${nvBot.join('; ')}.` : '• Doanh thu nhân viên phân bổ đồng đều.',
    ...(nvCanKem.length ? [`• Cảnh báo sức khỏe đội ngũ: ${nvCanKem.join(', ')}.`] : []),
    '',
    '🎯 4. VIỆC CẦN LÀM NGAY HÔM NAY (ƯU TIÊN SỐ 1)',
    `• Giao mục tiêu chạy tối thiểu ${fmtNumVN(canNgay)} tr QĐ/ngày trong ${ngayCon} ngày còn lại để về đích Target tháng.`,
    monSao.length ? `• Tập trung đẩy các môn trọng tâm ⭐: ${monSao.join(', ')}.` : '• Ưu tiên chốt dứt điểm các ngành sát đích (85–99%) để nâng nhanh số môn đạt.',
    '• Rà soát 100% lượt khách tham quan chưa chốt đơn, đẩy mạnh tư vấn trả chậm & bán kèm Bảo hiểm/Phụ kiện để nâng % Quy đổi.',
    '',
    '🚀 5. KẾ HOẠCH PHÁT TRIỂN & VỀ ĐÍCH CUỐI THÁNG',
    '• Ghép cặp Top 1–3 hỗ trợ trực tiếp nhóm Bottom gỡ các ngành hàng đang 0 số; kiểm tra tiến độ 2 mốc 12:00 và 18:00 hàng ngày.',
  ].join('\n');
}

/**
 * GET /api/hub/ai-briefing
 * - ?job_id=... -> Kiểm tra trạng thái job báo cáo AI trên VPS.
 * - ?store_id=...&ngay=... -> Đọc báo cáo Thư ký AI mới nhất (đã chạy xong trên VPS) + job đang chạy nếu có.
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const { workerBase, secret } = getWorkerBridgeCfg(env);
  if (!workerBase || secret.length < 12) {
    return jsonResponse({ ok: true, latest_done: null, active_job: null, job: null });
  }

  const url = new URL(request.url);
  const jobId = String(url.searchParams.get('job_id') || '').trim();
  const isSuper = isSuperAdminUser(auth.user);
  const tenantId = isSuper ? 'duongnt' : String(auth.user.tenant_id || auth.user.username || 'dung').trim().toLowerCase();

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

  const storeId = String(url.searchParams.get('store_id') || '').trim();
  const ngay = String(url.searchParams.get('ngay') || '').trim();
  const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${secret}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      action: 'ai_report_latest',
      tenant_id: tenantId,
      is_super_admin: isSuper,
      store_id: storeId,
      ngay,
    }),
  });
  const data = await resp.json().catch(() => ({}));
  if (!resp.ok) {
    return jsonResponse({ ok: true, latest_done: null, active_job: null });
  }
  return jsonResponse({
    ok: true,
    latest_done: data.latest_done || null,
    active_job: data.active_job || null,
  });
}

/**
 * POST /api/hub/ai-briefing
 * Đẩy yêu cầu tổng hợp Báo cáo Thư ký Điều hành sang hàng đợi VPS (trả về ngay <300ms, KHÔNG bị treo quay vòng vòng).
 * Khi VPS tổng hợp xong sẽ tự lưu D1 & bắn thông báo Web Push về máy người dùng.
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const body = await request.json().catch(() => ({}));
  const ctx = await ensureTenantOwnerAndStores(env, auth.user, body?.store_id);
  const rawStore = await env.DB.prepare('SELECT cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1')
    .bind(ctx.activeStore.id, ctx.activeStore.owner_user_id)
    .first()
    .catch(() => null);
  const caiDat = safeJsonParse(rawStore?.cai_dat, {}) || {};
  const apiKeys = collectGeminiKeys(caiDat, env);

  const summary = body?.summary && typeof body.summary === 'object' ? body.summary : {};
  const storeName = ctx.activeStore?.ten_sieu_thi || 'Siêu thị';
  const ngay = String(body?.ngay || '');
  const fingerprint = String(body?.fingerprint || '').trim();
  const force = Boolean(body?.force);

  const { workerBase, secret } = getWorkerBridgeCfg(env);
  if (workerBase && secret.length >= 12) {
    const isSuper = isSuperAdminUser(auth.user);
    const tenantId = isSuper ? 'duongnt' : String(auth.user.tenant_id || auth.user.username || 'dung').trim().toLowerCase();
    const resp = await fetch(`${workerBase}/api/dmx/web-hub/bridge`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${secret}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        action: 'ai_report_enqueue',
        tenant_id: tenantId,
        is_super_admin: isSuper,
        store_id: ctx.activeStore.id,
        store_name: storeName,
        ngay,
        fingerprint,
        summary,
        fallback_api_keys: apiKeys,
        preferred_model: String(caiDat?.geminiModel || 'auto'),
        force,
      }),
    });
    const data = await resp.json().catch(() => ({}));
    if (resp.ok && data?.ok) {
      const job = data.job || null;
      return jsonResponse({
        ok: true,
        queued: Boolean(data.queued),
        cached: Boolean(data.cached),
        job,
        analysis: job?.status === 'done' ? job.noi_dung : '',
        source: job?.status === 'done' ? (job.nguon || 'VPS AI') : 'VPS Queue',
      });
    }
  }

  // Dự phòng cục bộ khi chạy môi trường chưa nối Worker/VPS
  return jsonResponse({
    ok: true,
    queued: false,
    cached: true,
    source: 'Phân tích nội bộ (chưa kết nối hàng đợi VPS)',
    analysis: buildQuantitativeFallback(storeName, ngay, summary),
  });
}
