import { jsonResponse, requireManagerOrAdmin } from '../../_lib/auth.js';
import { ensureTenantOwnerAndStores, pickGeminiApiKey, safeJsonParse } from '../../_lib/dmx-hub.js';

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
  const apiKey = pickGeminiApiKey(caiDat, env);

  const summary = body?.summary && typeof body.summary === 'object' ? body.summary : {};
  const storeName = ctx.activeStore?.ten_sieu_thi || 'Siêu thị';
  const ngay = String(body?.ngay || '');

  // Nếu có Gemini API Key thì phân tích sâu bằng Gemini Flash, nếu chưa cấu hình vẫn sinh bản tin phân tích định lượng chuẩn
  if (apiKey && typeof fetch === 'function') {
    try {
      const prompt = [
        `Bạn là Chuyên gia Phân tích Điều hành Siêu thị Điện Máy Xanh. Hãy viết bản tin nhận định ngắn gọn, sắc bén (4 mục: Điểm sáng, Điểm nghẽn ngành hàng, Nhân sự cần kèm cặp & Hành động ngay trong ca) cho ${storeName} ngày ${ngay}.`,
        `Số liệu đầu vào JSON: ${JSON.stringify(summary).slice(0, 6000)}`,
        'Viết tiếng Việt rõ ràng, thực chiến, dùng gạch đầu dòng dễ đọc.',
      ].join('\n');
      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${encodeURIComponent(apiKey)}`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            contents: [{ parts: [{ text: prompt }] }],
            generationConfig: { temperature: 0.45, maxOutputTokens: 900 },
          }),
        }
      );
      if (res.ok) {
        const raw = await res.json().catch(() => null);
        const aiText = String(raw?.candidates?.[0]?.content?.parts?.[0]?.text || '').trim();
        if (aiText) {
          return jsonResponse({ ok: true, source: 'gemini', analysis: aiText });
        }
      }
    } catch {
      // Fallback sang bộ phân tích định lượng nội bộ bên dưới
    }
  }

  const dtQD = Number(summary.dtQD || 0);
  const targetQD = Number(summary.targetQD || 0);
  const ptDK = Number(summary.ptDuKien || 0);
  const monDat = Number(summary.soMonDat || 0);
  const tongMon = Number(summary.tongMon || 0);
  const topWeakSubjects = Array.isArray(summary.monYeu) ? summary.monYeu.slice(0, 4) : [];
  const weakStaff = Array.isArray(summary.nvCanKem) ? summary.nvCanKem.slice(0, 3) : [];

  const fallbackLines = [
    `📊 BẢN TIN ĐIỀU HÀNH NHANH — ${storeName.toUpperCase()} (${ngay || 'Hôm nay'})`,
    `• Tiến độ Doanh thu QĐ: Đạt ${dtQD.toLocaleString('vi-VN')} / ${targetQD.toLocaleString('vi-VN')} tr (Dự kiến cuối tháng: ${ptDK.toFixed(1)}% Target).`,
    `• Thi đua ngành hàng: Hoàn thành ${monDat}/${tongMon} nhóm hàng có target.`,
    topWeakSubjects.length
      ? `• Nhóm hàng cần tập trung đẩy số ngay trong ca: ${topWeakSubjects.join(', ')}.`
      : '• Các nhóm ngành hàng trọng tâm đang bám sát tiến độ mục tiêu.',
    weakStaff.length
      ? `• Nhân sự cần Trưởng ca kèm sát tư vấn & bán kèm: ${weakStaff.join(', ')}.`
      : '• Đội ngũ nhân viên duy trì tỷ lệ phủ đơn đồng đều.',
    '• Đề xuất hành động: Rà lại khách tham quan chưa chốt đơn, đẩy trả chậm và gắn combo phụ kiện/gia dụng để kéo % quy đổi.',
  ];

  return jsonResponse({
    ok: true,
    source: 'quantitative_engine',
    analysis: fallbackLines.join('\n'),
  });
}
