import { jsonResponse, requireManagerOrAdmin } from '../../_lib/auth.js';
import { ensureTenantOwnerAndStores, safeJsonParse } from '../../_lib/dmx-hub.js';

const GEMINI_SECRETARY_MODELS = [
  'gemini-3.6-flash',
  'gemini-3.5-flash-lite',
  'gemini-3.5-flash',
  'gemini-3.7-flash',
  'gemini-flash-latest',
];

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

function buildExecutiveSecretaryPrompt(storeName, ngay, summary) {
  const ngayCon = Math.max(1, Number(summary.soNgayConLai || 1));
  return [
    `Bạn là **Thư ký Điều hành chuyên nghiệp** báo cáo trực tiếp cho Quản lý siêu thị ${storeName} (Điện Máy Xanh) vào ngày ${ngay || 'hôm nay'}.`,
    'Hãy đọc kỹ toàn bộ số liệu thực tế JSON bên dưới, KHÔNG bịa bất kỳ con số hay tên nhân viên nào, và tổng hợp thành một **Báo cáo Chi tiết & Kế hoạch Hành động** sắc bén, thực chiến theo đúng 5 phần:',
    '',
    '📊 1. ĐÁNH GIÁ DOANH THU & CHỈ SỐ VẬN HÀNH',
    '- Phân tích thẳng thắn tiến độ Doanh thu QĐ, Dự kiến cuối tháng vs Target, % Quy đổi, Trả chậm, Lượt khách / Bill / TLPVTC, Tăng/giảm cùng kỳ vs TB3T và nhịp Realtime trong ngày. Chỉ rõ điểm mạnh & điểm yếu.',
    '',
    '🏆 2. ĐÁNH GIÁ THI ĐUA NGÀNH HÀNG (ĐIỂM MẠNH & ĐIỂM NGHẼN)',
    '- Ghi nhận các ngành dẫn đầu (>=100%) cần giữ nhịp.',
    '- Chỉ đích danh các ngành trọng tâm ⭐ hoặc sát đích (85–99%) cần chốt ngay để nâng số môn đạt.',
    `- Cảnh báo các ngành hụt sâu (<85%) kèm số còn thiếu và định mức cần bán mỗi ngày trong ${ngayCon} ngày còn lại.`,
    '',
    '👥 3. ĐÁNH GIÁ ĐỘI NGŨ NHÂN VIÊN (TOP & NHÓM CẦN KÈM CẶP)',
    '- Biểu dương Top dẫn đầu kèm số cụ thể và vai trò làm đầu tàu.',
    '- Chỉ rõ nhóm cuối bảng / sức khỏe yếu cần Quản lý kèm 1-1 ngay (số đang hụt & số môn đạt thấp).',
    '',
    '🎯 4. VIỆC CẦN LÀM NGAY HÔM NAY (ƯU TIÊN SỐ 1)',
    '- 4–5 hành động thực chiến ngay trong ca (giao việc cho ai, đẩy nhóm hàng nào, kịch bản bán kèm / trả chậm kéo % quy đổi).',
    '',
    '🚀 5. KẾ HOẠCH PHÁT TRIỂN & VỀ ĐÍCH CUỐI THÁNG',
    `- Lộ trình hành động cho ${ngayCon} ngày còn lại: mục tiêu DT QĐ/ngày, kế hoạch nâng tỷ lệ hoàn thành thi đua lên 100%+ và kéo nhóm Bottom thoát vùng đỏ.`,
    '',
    `DỮ LIỆU THỰC TẾ SIÊU THỊ (JSON): ${JSON.stringify(summary).slice(0, 9500)}`,
    '',
    'Yêu cầu định dạng: Văn phong như thư ký báo cáo sếp, rõ ràng, không dùng bảng Markdown phức tạp, mỗi mục trình bày bằng gạch đầu dòng súc tích (khoảng 450–700 từ).',
  ].join('\n');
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
    monManh.length
      ? `• Điểm mạnh dẫn đầu: ${monManh.join(', ')}.`
      : '• Chưa có ngành hàng vượt 100% dự kiến.',
    monSat.length
      ? `• Nhóm sát đích (85–99%) cần chốt ngay: ${monSat.join(', ')}.`
      : '• Không có ngành hàng nằm trong vùng sát đích 85–99%.',
    monYeu.length
      ? `• Điểm nghẽn cần tập trung gỡ (<85%): ${monYeu.join(', ')}.`
      : '• Toàn bộ ngành hàng đang bám sát tiến độ kế hoạch.',
    '',
    '👥 3. ĐÁNH GIÁ ĐỘI NGŨ NHÂN VIÊN (TOP & NHÓM CẦN KÈM CẶP)',
    nvTop.length
      ? `• Top dẫn đầu làm nòng cốt: ${nvTop.join('; ')}.`
      : '• Chưa có bảng xếp hạng doanh thu nhân viên.',
    nvBot.length
      ? `• Nhóm cuối bảng cần kèm 1-1: ${nvBot.join('; ')}.`
      : '• Doanh thu nhân viên phân bổ đồng đều.',
    ...(nvCanKem.length ? [`• Cảnh báo sức khỏe đội ngũ: ${nvCanKem.join(', ')}.`] : []),
    '',
    '🎯 4. VIỆC CẦN LÀM NGAY HÔM NAY (ƯU TIÊN SỐ 1)',
    `• Giao mục tiêu chạy tối thiểu ${fmtNumVN(canNgay)} tr QĐ/ngày trong ${ngayCon} ngày còn lại để về đích Target tháng.`,
    monSao.length
      ? `• Tập trung đẩy các môn trọng tâm ⭐: ${monSao.join(', ')}.`
      : '• Ưu tiên chốt dứt điểm các ngành sát đích (85–99%) để nâng nhanh số môn đạt.',
    '• Rà soát 100% lượt khách tham quan chưa chốt đơn, đẩy mạnh tư vấn trả chậm & bán kèm Bảo hiểm/Phụ kiện để nâng % Quy đổi.',
    '',
    '🚀 5. KẾ HOẠCH PHÁT TRIỂN & VỀ ĐÍCH CUỐI THÁNG',
    '• Ghép cặp Top 1–3 hỗ trợ trực tiếp nhóm Bottom gỡ các ngành hàng đang 0 số; kiểm tra tiến độ 2 mốc 12:00 và 18:00 hàng ngày.',
  ].join('\n');
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const body = await request.json().catch(() => ({}));
  const ctx = await ensureTenantOwnerAndStores(env, auth.user, body?.store_id);
  const rawStore = await env.DB.prepare('SELECT cai_dat FROM dmx_sieu_thi WHERE id = ? AND nguoi_dung_id = ? LIMIT 1')
    .bind(ctx.activeStore.id, ctx.activeStore.owner_user_id)
    .first();
  const caiDat = safeJsonParse(rawStore?.cai_dat, {}) || {};
  const apiKeys = collectGeminiKeys(caiDat, env);

  const summary = body?.summary && typeof body.summary === 'object' ? body.summary : {};
  const storeName = ctx.activeStore?.ten_sieu_thi || 'Siêu thị';
  const ngay = String(body?.ngay || '');

  const prefModel = String(caiDat?.geminiModel || '').trim();
  const models = [];
  if (prefModel && prefModel !== 'auto' && !/2\.5|2\.0|1\.5/i.test(prefModel)) {
    models.push(prefModel);
  }
  for (const m of GEMINI_SECRETARY_MODELS) {
    if (!models.includes(m)) models.push(m);
  }

  if (apiKeys.length > 0 && typeof fetch === 'function') {
    const prompt = buildExecutiveSecretaryPrompt(storeName, ngay, summary);
    for (const apiKey of apiKeys) {
      for (const model of models) {
        const isGemini3 = /^gemini-3/i.test(model);
        const genCfg = {
          temperature: 0.4,
          maxOutputTokens: 2500,
          ...(isGemini3 ? { thinkingConfig: { thinkingLevel: 'minimal' } } : {}),
        };
        try {
          let res = await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`,
            {
              method: 'POST',
              headers: { 'Content-Type': 'application/json' },
              body: JSON.stringify({
                contents: [{ parts: [{ text: prompt }] }],
                generationConfig: genCfg,
              }),
            }
          );
          if (res.status === 400 && genCfg.thinkingConfig) {
            const { thinkingConfig, ...plainCfg } = genCfg;
            res = await fetch(
              `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`,
              {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                  contents: [{ parts: [{ text: prompt }] }],
                  generationConfig: plainCfg,
                }),
              }
            );
          }
          if (res.ok) {
            const raw = await res.json().catch(() => null);
            const parts = Array.isArray(raw?.candidates?.[0]?.content?.parts) ? raw.candidates[0].content.parts : [];
            const nonThought = parts.filter((p) => p?.thought !== true);
            const useParts = nonThought.length ? nonThought : parts;
            const aiText = useParts
              .map((p) => (typeof p?.text === 'string' ? p.text : ''))
              .join('\n')
              .trim();
            if (aiText) {
              return jsonResponse({
                ok: true,
                source: `Gemini AI (${model})`,
                model,
                analysis: aiText,
              });
            }
          }
          if (res.status === 401 || res.status === 403) break;
        } catch {
          // Thử model / key kế tiếp
        }
      }
    }
  }

  return jsonResponse({
    ok: true,
    source: apiKeys.length ? 'Phân tích nội bộ (Gemini đang bận)' : 'Phân tích nội bộ (chưa nhập Gemini Key)',
    analysis: buildQuantitativeFallback(storeName, ngay, summary),
  });
}
