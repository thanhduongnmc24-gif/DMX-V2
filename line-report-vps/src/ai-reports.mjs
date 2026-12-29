// Module tổng hợp Báo cáo AI trên VPS:
// 1. Báo cáo Thư ký Điều hành siêu thị (5 phần chi tiết Doanh thu, Thi đua, Nhân sự, Việc cần làm & Kế hoạch)
// 2. Bản tin Sáng 07:30 (Thời tiết 7 ngày theo địa chỉ siêu thị trong Bản đồ khu vực / mặc định Phường Cẩm Thành - Quảng Ngãi, Đối thủ cạnh tranh Quảng Ngãi & toàn quốc, Công nghệ ĐMX, Thời sự & Hot Search VN)
// Chạy hoàn toàn trên VPS (không bị treo trên điện thoại / không giới hạn timeout Workers), xong gửi kết quả lên D1 & bắn thông báo về máy người dùng.

import { vpsClaimAiReportJob, vpsCompleteAiReportJob } from "./api.mjs";

const DEFAULT_AI_MODELS = [
  "gemini-3.6-flash",
  "gemini-3.5-flash-lite",
  "gemini-3.5-flash",
  "gemini-3.7-flash",
  "gemini-flash-latest",
  "gemini-flash-lite-latest",
];

const model404Cache = new Map();
const TTL_404_MS = 24 * 3600 * 1000;

function is404Cached(key, model) {
  const k = `${key}|${model}`;
  const ts = model404Cache.get(k);
  if (!ts) return false;
  if (Date.now() - ts > TTL_404_MS) {
    model404Cache.delete(k);
    return false;
  }
  return true;
}

function mark404(key, model) {
  model404Cache.set(`${key}|${model}`, Date.now());
}

function fmtNumVN(v, maxFrac = 2) {
  const n = Number(v || 0);
  if (!Number.isFinite(n)) return "0";
  return n.toLocaleString("vi-VN", { minimumFractionDigits: 0, maximumFractionDigits: maxFrac });
}

function fmtPctVN(v, maxFrac = 1) {
  const n = Number(v || 0);
  if (!Number.isFinite(n)) return "0%";
  return `${n.toLocaleString("vi-VN", { minimumFractionDigits: 0, maximumFractionDigits: maxFrac })}%`;
}

function formatYmdVN(ymd) {
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(ymd || "").trim());
  return m ? `${m[3]}/${m[2]}/${m[1]}` : String(ymd || "hôm nay");
}

function buildOrderedModels(preferredModel) {
  const list = [];
  const pref = String(preferredModel || "auto").trim();
  if (pref && pref !== "auto" && !/2\.5|2\.0|1\.5/i.test(pref)) {
    list.push(pref);
  }
  for (const m of DEFAULT_AI_MODELS) {
    if (!list.includes(m)) list.push(m);
  }
  return list;
}

async function discoverLiveFlashModels(apiKey) {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 10_000);
  try {
    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models?key=${encodeURIComponent(apiKey)}&pageSize=100`,
      { signal: ctrl.signal }
    );
    if (!res.ok) return [];
    const data = await res.json().catch(() => null);
    const models = Array.isArray(data?.models) ? data.models : [];
    return models
      .filter((m) => Array.isArray(m?.supportedGenerationMethods) && m.supportedGenerationMethods.includes("generateContent"))
      .map((m) => String(m?.name || "").replace(/^models\//, "").trim())
      .filter((name) => /^gemini-/i.test(name) && /flash/i.test(name) && !/2\.5|2\.0|1\.5|1\.0|tts|audio|image|embedding|aqa|vision|robotics/i.test(name))
      .sort((a, b) => b.localeCompare(a, "en", { numeric: true }))
      .slice(0, 3);
  } catch {
    return [];
  } finally {
    clearTimeout(timer);
  }
}

export async function callGeminiTextOnVps({ prompt, apiKeys = [], preferredModel = "auto", maxOutputTokens = 3200, temperature = 0.4 }) {
  const cleanKeys = (Array.isArray(apiKeys) ? apiKeys : [])
    .map((k) => String(k || "").trim())
    .filter((k) => k.length >= 20);
  if (cleanKeys.length === 0) {
    return { ok: false, error: "Chưa có Gemini API Key." };
  }

  const baseModels = buildOrderedModels(preferredModel);
  let lastError = "Không kết nối được Gemini AI.";

  for (const key of cleanKeys) {
    const queue = baseModels.filter((m) => !is404Cached(key, m));
    const tried = new Set();
    let discovered = false;

    while (queue.length > 0) {
      const model = queue.shift();
      if (!model || tried.has(model)) continue;
      tried.add(model);

      const isGemini3 = /^gemini-3/i.test(model);
      const genCfg = {
        temperature,
        maxOutputTokens,
        ...(isGemini3 ? { thinkingConfig: { thinkingLevel: "minimal" } } : {}),
      };

      const callOnce = async (cfg) => {
        const ctrl = new AbortController();
        const timer = setTimeout(() => ctrl.abort(), 25_000);
        try {
          return await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
            {
              method: "POST",
              headers: {
                "Content-Type": "application/json",
                "x-goog-api-key": key,
              },
              body: JSON.stringify({
                contents: [{ role: "user", parts: [{ text: prompt }] }],
                generationConfig: cfg,
              }),
              signal: ctrl.signal,
            }
          );
        } finally {
          clearTimeout(timer);
        }
      };

      try {
        let res = await callOnce(genCfg);
        if (res.status === 400 && genCfg.thinkingConfig) {
          const { thinkingConfig: _tc, ...plainCfg } = genCfg;
          res = await callOnce(plainCfg);
        }
        if (res.status === 404) {
          mark404(key, model);
          lastError = `Model ${model} trả 404.`;
          if (!discovered && queue.length === 0) {
            discovered = true;
            const live = await discoverLiveFlashModels(key);
            for (const lm of live) {
              if (!tried.has(lm) && !queue.includes(lm)) queue.push(lm);
            }
          }
          continue;
        }
        if (res.status === 401 || res.status === 403) {
          lastError = `API key không hợp lệ (HTTP ${res.status}).`;
          break; // đổi sang key kế tiếp
        }
        if (!res.ok) {
          const errText = await res.text().catch(() => "");
          lastError = `HTTP ${res.status} (${model}): ${errText.slice(0, 140)}`;
          continue;
        }
        const raw = await res.json().catch(() => null);
        const parts = Array.isArray(raw?.candidates?.[0]?.content?.parts) ? raw.candidates[0].content.parts : [];
        const nonThought = parts.filter((p) => p?.thought !== true);
        const useParts = nonThought.length ? nonThought : parts;
        const text = useParts
          .map((p) => (typeof p?.text === "string" ? p.text : ""))
          .join("\n")
          .trim();
        if (text.length >= 120) {
          return { ok: true, text, model };
        }
        lastError = `Gemini (${model}) trả nội dung rỗng/ngắn.`;
      } catch (err) {
        lastError = err?.name === "AbortError" ? `Timeout 25s (${model})` : (err?.message || String(err));
      }
    }
  }

  return { ok: false, error: lastError };
}

// ==========================================
// 1. BÁO CÁO THƯ KÝ ĐIỀU HÀNH SIÊU THỊ
// ==========================================

function num(v) {
  const n = Number(v);
  return Number.isFinite(n) ? n : 0;
}

function normSubjectKey(s) {
  return String(s || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "d")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "");
}

function computeDaysLeftInMonth(ymd) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(ymd || ""));
  if (!m) return 5;
  const y = Number(m[1]);
  const mo = Number(m[2]);
  const d = Number(m[3]);
  const totalDays = new Date(Date.UTC(y, mo, 0)).getUTCDate();
  return Math.max(1, totalDays - d + 1);
}

export function buildSecretarySummaryFromJob(job) {
  const pre = job?.payload?.summary;
  if (pre && typeof pre === "object" && Object.keys(pre).length > 3) {
    return pre;
  }

  const dl = job?.day_du_lieu && typeof job.day_du_lieu === "object" ? job.day_du_lieu : {};
  const cd = job?.store_cai_dat && typeof job.store_cai_dat === "object" ? job.store_cai_dat : {};
  const recent = Array.isArray(job?.recent_days) ? job.recent_days : [];

  const dtLK = dl.doanhThu || {};
  const dtRT = dl.doanhThuRealtime || {};
  const ptAdjLK = Math.max(50, Math.min(200, num(cd.phanTramTargetLuyKe) || 100));
  const ptAdjRT = Math.max(50, Math.min(200, num(cd.phanTramTargetRealtime) || 100));

  const dtQD = num(dtLK.doanhThuQuyDoi);
  const targetQD = (num(dtLK.targetQuyDoi) * ptAdjLK) / 100;
  const duKienQD = num(dtLK.duKienQuyDoi) || dtQD;
  const ptDuKien = targetQD > 0 ? (duKienQD / targetQD) * 100 : num(dtLK.phanTramHTQuyDoi);
  const dtThuc = num(dtLK.doanhThuThuc);
  const phanTramQuyDoi = dtThuc > 0 ? (dtQD / dtThuc) * 100 : 0;

  const dtRTV = num(dtRT.doanhThuQuyDoi);
  const tgRTV = (num(dtRT.targetQuyDoi) * ptAdjRT) / 100;
  const ptRTV = tgRTV > 0 ? (dtRTV / tgRTV) * 100 : num(dtRT.phanTramHTQuyDoi);

  let dsTD = Array.isArray(dl.danhSachThiDua) ? dl.danhSachThiDua : [];
  if (!dsTD.length) {
    for (const r of recent) {
      if (Array.isArray(r?.du_lieu?.danhSachThiDua) && r.du_lieu.danhSachThiDua.length) {
        dsTD = r.du_lieu.danhSachThiDua;
        break;
      }
    }
  }
  const trackedSet = new Set(Array.isArray(cd.monThiDuaTheoDoiLuyKe) ? cd.monThiDuaTheoDoiLuyKe.map((x) => normSubjectKey(x)) : []);
  if (trackedSet.size > 0) {
    dsTD = dsTD.filter((d) => trackedSet.has(normSubjectKey(d.tenNganhHangGoc || d.tenNganhHang)));
  }
  const starSet = new Set(Array.isArray(cd.monThiDuaDanhDauSao) ? cd.monThiDuaDanhDauSao.map((x) => normSubjectKey(x)) : []);

  const dsCoTarget = dsTD.filter((d) => num(d.target) > 0.0001).map((d) => {
    const ten = String(d.tenNganhHang || d.tenNganhHangGoc || "").trim();
    const th = num(d.thucHien);
    const tg = num(d.target);
    const ptDK = num(d.phanTramDuBao) || num(d.phanTramDuKien) || (tg > 0 ? (th / tg) * 100 : 0);
    return {
      ten,
      th,
      tg,
      ptDK,
      isStar: starSet.has(normSubjectKey(d.tenNganhHangGoc || ten)),
    };
  });

  const ymdMatch = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(job?.ngay || ""));
  const namHienTai = ymdMatch ? Number(ymdMatch[1]) : new Date().getUTCFullYear();
  const thangHienTai = ymdMatch ? Number(ymdMatch[2]) : new Date().getUTCMonth() + 1;
  const ngayTrongThang = ymdMatch ? Number(ymdMatch[3]) : new Date().getUTCDate();
  const tongSoNgayThang = new Date(Date.UTC(namHienTai, thangHienTai, 0)).getUTCDate();
  const soNgayDaQua = Math.min(tongSoNgayThang, Math.max(1, ngayTrongThang));
  const soNgayConLai = computeDaysLeftInMonth(job?.ngay);

  const monManh = dsCoTarget.filter((x) => x.ptDK >= 100).sort((a, b) => b.ptDK - a.ptDK);
  const monSatDich = dsCoTarget.filter((x) => x.ptDK >= 85 && x.ptDK < 100).sort((a, b) => b.ptDK - a.ptDK);
  const monBaoDong = dsCoTarget.filter((x) => x.ptDK < 50).sort((a, b) => a.ptDK - b.ptDK);
  const monYeu = dsCoTarget.filter((x) => x.ptDK < 85).sort((a, b) => a.ptDK - b.ptDK);
  const monSao = dsCoTarget.filter((x) => x.isStar);

  let dsNV = Array.isArray(dl.doanhThuNhanVien) ? dl.doanhThuNhanVien : [];
  if (!dsNV.length) {
    for (const r of recent) {
      if (Array.isArray(r?.du_lieu?.doanhThuNhanVien) && r.du_lieu.doanhThuNhanVien.length) {
        dsNV = r.du_lieu.doanhThuNhanVien;
        break;
      }
    }
  }
  const nvSorted = dsNV
    .map((x) => ({
      maNV: String(x.maNV || "").trim(),
      hoTen: String(x.hoTen || x.maNV || "").trim(),
      dtQD: num(x.doanhThuQD),
      soLuong: num(x.soLuong),
    }))
    .filter((x) => x.hoTen)
    .sort((a, b) => b.dtQD - a.dtQD);

  const targetMoiNV = nvSorted.length > 0 && targetQD > 0 ? targetQD / nvSorted.length : 0;
  const soNVDat100 = targetMoiNV > 0
    ? nvSorted.filter((nv) => nv.dtQD >= targetMoiNV - 0.001).length
    : 0;

  const fmtNvLine = (nv, rank) => {
    const ptStr = targetMoiNV > 0 ? `, ${fmtPctVN((nv.dtQD / targetMoiNV) * 100)} target` : "";
    const billStr = nv.soLuong > 0 ? `, ${fmtNumVN(nv.soLuong, 0)} bill` : "";
    return `#${rank} ${nv.hoTen} (${nv.maNV}): ${fmtNumVN(nv.dtQD)} tr${ptStr}${billStr}`;
  };

  const soTop = Math.min(3, nvSorted.length);
  const soBot = nvSorted.length > soTop ? Math.min(3, nvSorted.length - soTop) : 0;
  const nvTop = nvSorted.slice(0, soTop).map((nv, i) => fmtNvLine(nv, i + 1));
  const nvBottom = soBot > 0
    ? nvSorted.slice(-soBot).map((nv, i) => fmtNvLine(nv, nvSorted.length - soBot + i + 1))
    : [];

  return {
    thangHienTai,
    namHienTai,
    soNgayDaQua,
    tongSoNgayThang,
    soNgayConLai,
    dtQD,
    targetQD,
    duKienQD,
    ptHTHienTai: targetQD > 0 ? (dtQD / targetQD) * 100 : 0,
    ptDuKien,
    dtThuc,
    phanTramQuyDoi,
    phanTramTraGop: num(dtLK.phanTramTraGop),
    soBill: num(dtLK.soBill),
    luotKhach: num(dtLK.luotKhach),
    phanTramPVTC: num(dtLK.phanTramPVTC),
    tangGiamCungKy: num(dtLK.tangGiamCungKy),
    tb3Thang: num(dtLK.tb3Thang),
    dtRT: dtRTV,
    targetRT: tgRTV,
    ptRT: ptRTV,
    soMonDat: monManh.length,
    tongMon: dsCoTarget.length,
    monManh: monManh.slice(0, 8).map((m) => `${m.ten}: ${fmtNumVN(m.th)}/${fmtNumVN(m.tg)} (${fmtPctVN(m.ptDK)})`),
    monSatDich: monSatDich.slice(0, 8).map((m) => `${m.ten}: ${fmtNumVN(m.th)}/${fmtNumVN(m.tg)} (${fmtPctVN(m.ptDK)}, thiếu ${fmtNumVN(Math.max(0, m.tg - m.th))})`),
    monBaoDong: monBaoDong.slice(0, 8).map((m) => `${m.ten}: ${fmtNumVN(m.th)}/${fmtNumVN(m.tg)} (${fmtPctVN(m.ptDK)}, thiếu ${fmtNumVN(Math.max(0, m.tg - m.th))})`),
    monYeu: monYeu.slice(0, 8).map((m) => `${m.ten}: ${fmtNumVN(m.th)}/${fmtNumVN(m.tg)} (${fmtPctVN(m.ptDK)}, cần ${fmtNumVN(Math.max(0, m.tg - m.th) / soNgayConLai)}/ngày)`),
    monSao: monSao.slice(0, 6).map((m) => `${m.ten} (${fmtPctVN(m.ptDK)})`),
    tongNV: nvSorted.length,
    targetMoiNV,
    soNVDat100,
    nvTop,
    nvBottom,
    nvCanKem: [],
  };
}

function resolveMonthContextVN(ngayVN, summary) {
  const m = /^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(String(ngayVN || "").trim());
  const day = m ? Number(m[1]) : Number(summary?.soNgayDaQua || 1);
  const month = m ? Number(m[2]) : Number(summary?.thangHienTai || new Date().getUTCMonth() + 1);
  const year = m ? Number(m[3]) : Number(summary?.namHienTai || new Date().getUTCFullYear());
  const totalDays = Number(summary?.tongSoNgayThang) || new Date(Date.UTC(year, month, 0)).getUTCDate();
  const daysLeft = Math.max(1, Number(summary?.soNgayConLai) || (totalDays - day + 1));
  return { day, month, year, totalDays, daysLeft };
}

function buildExecutiveSecretaryPrompt(storeName, ngayVN, summary) {
  const ctx = resolveMonthContextVN(ngayVN, summary);
  const thangStr = String(ctx.month).padStart(2, "0");
  return [
    `Đóng vai một Quản lý siêu thị điện máy/bán lẻ dày dạn kinh nghiệm và chuyên gia phân tích dữ liệu kinh doanh. Dựa trên dữ liệu báo cáo kinh doanh lũy kế và bảng xếp hạng nhân viên đính kèm của siêu thị **${storeName}**, hãy viết một **Báo cáo Tổng kết Kinh doanh Tháng ${thangStr}/${ctx.year}** chuyên nghiệp, sắc bén và có tính hành động cao để trình cấp trên (Quản lý khu vực) và họp rút kinh nghiệm với nhân viên.`,
    "",
    `### BỐI CẢNH THỜI ĐIỂM HIỆN TẠI (BẮT BUỘC LƯU Ý):`,
    `- Thời điểm lập báo cáo: **Ngày ${ngayVN}** — đang là **Tháng ${ctx.month}/${ctx.year}** (đã đi qua **${ctx.day}/${ctx.totalDays} ngày**, quỹ thời gian còn lại trong tháng là **${ctx.daysLeft} ngày**).`,
    `- Hãy đánh giá số liệu, sức mua ngành hàng và đề xuất kế hoạch hành động bám sát đúng đặc thù mùa vụ/thời điểm của **Tháng ${ctx.month}/${ctx.year}** tại Việt Nam và số ngày còn lại thực tế của tháng (nếu chỉ còn rất ít ngày cuối tháng thì kết hợp hành động nước rút chốt số và định hướng ngay cho tháng tiếp theo).`,
    "",
    "### YÊU CẦU CẤU TRÚC BÁO CÁO:",
    "1. **Tổng quan kết quả (Executive Summary):**",
    "   - Tóm tắt bằng bảng Markdown các chỉ số cốt lõi: Doanh thu quy đổi (thực hiện vs. target, % hoàn thành, dự kiến cuối tháng), Tăng trưởng cùng kỳ (SSG), Lượt khách, Số bill, Tỷ lệ phục vụ thành công (TLPVTC), Tỷ lệ hoàn thành môn thi đua và Quỹ thời gian còn lại.",
    "   - Đưa ra 1 câu nhận định tổng quan ngắn gọn về \"sức khỏe\" siêu thị ở thời điểm hiện tại.",
    "",
    "2. **Phân tích Ngành hàng & Thi đua:**",
    "   - Chia rõ theo từng nhóm ngành (CE, ICT, Gia dụng, Dịch vụ... dựa trên tên các môn có trong dữ liệu).",
    "   - **Điểm sáng:** Liệt kê các môn vượt target xuất sắc và đang gánh doanh thu.",
    "   - **Nhóm cận đích (85% - 99%):** Chỉ mặt đặt tên các môn chỉ cần đẩy nhẹ là về đích để ăn thưởng.",
    "   - **Nhóm báo động (<50% hoặc thiếu số tuyệt đối lớn):** Phân tích mức độ ảnh hưởng đến tổng thể.",
    "",
    "3. **Đánh giá Hiệu suất Nhân sự:**",
    "   - Thống kê số lượng nhân viên đã đạt ≥100% target cá nhân (nếu dữ liệu có cung cấp).",
    "   - **Vinh danh:** Phân tích Top 3 doanh thu và các nhân sự có % hoàn thành trung bình/số môn đạt cao nhất (độ đồng đều tốt).",
    "   - **Cần kèm cặp:** Chỉ rõ nhóm Bottom 3 doanh thu và nhóm có % hoàn thành trung bình thấp, nêu rõ chỉ số họ đang yếu (thiếu doanh thu, ít đơn hay rớt nhiều môn).",
    "",
    "4. **Kế hoạch hành động (Action Plan):**",
    `   - Dựa trên ${ctx.daysLeft} ngày còn lại của Tháng ${ctx.month}/${ctx.year} (hoặc cho tháng tiếp theo), đề xuất 3–4 hành động cụ thể, thực tế, bám sát vào các con số đang thiếu.`,
    "   - Mỗi hành động phải nêu rõ: **Làm gì – Tập trung vào nhóm hàng/nhân sự nào – Mục tiêu kỳ vọng**.",
    "",
    "### NGUYÊN TẮC BẮT BUỘC:",
    "- **Trung thực tuyệt đối với số liệu:** Chỉ sử dụng chính xác con số có trong dữ liệu JSON bên dưới. Tuyệt đối không tự bịa số liệu hay tên nhân viên. Nếu chỉ số nào không có trong dữ liệu, hãy ghi chú rõ ràng (VD: Chưa có dữ liệu).",
    "- **Tách bạch dữ kiện và nhận định:** Phân biệt rõ đâu là số liệu thực tế, đâu là đề xuất/nhận định phân tích.",
    "- **Văn phong:** Chuyên nghiệp, gãy gọn, đi thẳng vào vấn đề, dùng bảng biểu Markdown và **in đậm** các con số quan trọng để người đọc nắm bắt trong 30 giây. Không viết câu chữ sáo rỗng.",
    "",
    `DỮ LIỆU THỰC TẾ SIÊU THỊ (JSON): ${JSON.stringify(summary).slice(0, 11500)}`,
  ].join("\n");
}

function buildSecretaryQuantitativeFallback(storeName, ngayVN, summary) {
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
    `🤖 BÁO CÁO THƯ KÝ ĐIỀU HÀNH — ${storeName.toUpperCase()} (${ngayVN})`,
    "",
    "📊 1. ĐÁNH GIÁ DOANH THU & CHỈ SỐ VẬN HÀNH",
    `• Lũy kế QĐ đạt ${fmtNumVN(dtQD)} / ${fmtNumVN(targetQD)} tr — Dự kiến cuối tháng ${fmtNumVN(duKienQD)} tr (${fmtPctVN(ptDK)} Target).`,
    `• Doanh thu Thực: ${fmtNumVN(dtThuc)} tr | % Quy đổi: ${fmtPctVN(ptQD)} | Trả chậm: ${fmtPctVN(ptTraGop)} | ${fmtNumVN(soBill, 0)} Bill / ${fmtNumVN(luotKhach, 0)} Khách (TLPVTC ${fmtPctVN(pvtc)}).`,
    dtRT > 0 || tgRT > 0
      ? `• Realtime trong ngày: ${fmtNumVN(dtRT)} / ${fmtNumVN(tgRT)} tr (${fmtPctVN(ptRT)} Target ngày).`
      : "• Chưa ghi nhận số Realtime hôm nay — cần đốc thúc mở hàng sớm ngay đầu ca.",
    "",
    `🏆 2. ĐÁNH GIÁ THI ĐUA NGÀNH HÀNG (${monDat}/${tongMon} MÔN ĐẠT)`,
    monManh.length ? `• Điểm mạnh dẫn đầu: ${monManh.join(", ")}.` : "• Chưa có ngành hàng vượt 100% dự kiến.",
    monSat.length ? `• Nhóm sát đích (85–99%) cần chốt ngay: ${monSat.join(", ")}.` : "• Không có ngành hàng nằm trong vùng sát đích 85–99%.",
    monYeu.length ? `• Điểm nghẽn cần tập trung gỡ (<85%): ${monYeu.join(", ")}.` : "• Toàn bộ ngành hàng đang bám sát tiến độ kế hoạch.",
    "",
    "👥 3. ĐÁNH GIÁ ĐỘI NGŨ NHÂN VIÊN (TOP & NHÓM CẦN KÈM CẶP)",
    nvTop.length ? `• Top dẫn đầu làm nòng cốt: ${nvTop.join("; ")}.` : "• Chưa có bảng xếp hạng doanh thu nhân viên.",
    nvBot.length ? `• Nhóm cuối bảng cần kèm 1-1: ${nvBot.join("; ")}.` : "• Doanh thu nhân viên phân bổ đồng đều.",
    ...(nvCanKem.length ? [`• Cảnh báo sức khỏe đội ngũ: ${nvCanKem.join(", ")}.`] : []),
    "",
    "🎯 4. VIỆC CẦN LÀM NGAY HÔM NAY (ƯU TIÊN SỐ 1)",
    `• Giao mục tiêu chạy tối thiểu ${fmtNumVN(canNgay)} tr QĐ/ngày trong ${ngayCon} ngày còn lại để về đích Target tháng.`,
    monSao.length
      ? `• Tập trung đẩy các môn trọng tâm ⭐: ${monSao.join(", ")}.`
      : "• Ưu tiên chốt dứt điểm các ngành sát đích (85–99%) để nâng nhanh số môn đạt.",
    "• Rà soát 100% lượt khách tham quan chưa chốt đơn, đẩy mạnh tư vấn trả chậm & bán kèm Bảo hiểm/Phụ kiện để nâng % Quy đổi.",
    "",
    "🚀 5. KẾ HOẠCH PHÁT TRIỂN & VỀ ĐÍCH CUỐI THÁNG",
    "• Ghép cặp Top 1–3 hỗ trợ trực tiếp nhóm Bottom gỡ các ngành hàng đang 0 số; kiểm tra tiến độ 2 mốc 12:00 và 18:00 hàng ngày.",
  ].join("\n");
}

// ==========================================
// 2. BẢN TIN SÁNG 07:30 (RSS + GOOGLE TRENDS VN + GEMINI)
// ==========================================

const HTML_ENTITY_MAP = {
  amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " ",
  ndash: "–", mdash: "—", lsquo: "‘", rsquo: "’", ldquo: "“", rdquo: "”", hellip: "…",
  agrave: "à", aacute: "á", acirc: "â", atilde: "ã",
  Agrave: "À", Aacute: "Á", Acirc: "Â", Atilde: "Ã",
  egrave: "è", eacute: "é", ecirc: "ê",
  Egrave: "È", Eacute: "É", Ecirc: "Ê",
  igrave: "ì", iacute: "í", Igrave: "Ì", Iacute: "Í",
  ograve: "ò", oacute: "ó", ocirc: "ô", otilde: "õ",
  Ograve: "Ò", Oacute: "Ó", Ocirc: "Ô", Otilde: "Õ",
  ugrave: "ù", uacute: "ú", Ugrave: "Ù", Uacute: "Ú",
  yacute: "ý", Yacute: "Ý",
};

function decodeHtmlText(raw) {
  return String(raw || "")
    .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1")
    .replace(/<[^>]+>/g, " ")
    .replace(/&#x([0-9a-f]+);/gi, (_, hex) => {
      const cp = parseInt(hex, 16);
      return Number.isFinite(cp) ? String.fromCodePoint(cp) : "";
    })
    .replace(/&#(\d+);/g, (_, dec) => {
      const cp = parseInt(dec, 10);
      return Number.isFinite(cp) ? String.fromCodePoint(cp) : "";
    })
    .replace(/&([a-zA-Z]+);/g, (full, name) => (Object.prototype.hasOwnProperty.call(HTML_ENTITY_MAP, name) ? HTML_ENTITY_MAP[name] : full))
    .replace(/\s+/g, " ")
    .trim();
}

function getVietnamDateMeta(nowMs) {
  const safeMs = Number.isFinite(nowMs) ? nowMs : Date.now();
  const fmtParts = (ms) => {
    const parts = new Intl.DateTimeFormat("en-CA", {
      timeZone: "Asia/Ho_Chi_Minh",
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
    }).formatToParts(new Date(ms));
    const get = (t) => parts.find((p) => p.type === t)?.value || "";
    return {
      y: get("year"),
      mo: get("month"),
      d: get("day"),
      hh: get("hour"),
      mm: get("minute"),
    };
  };
  const t = fmtParts(safeMs);
  const y = fmtParts(safeMs - 24 * 3600 * 1000);
  return {
    nowMs: safeMs,
    todayYmd: `${t.y}-${t.mo}-${t.d}`,
    yesterdayYmd: `${y.y}-${y.mo}-${y.d}`,
    todayVN: `${t.d}/${t.mo}/${t.y}`,
    yesterdayVN: `${y.d}/${y.mo}/${y.y}`,
    nowTimeVN: `${t.hh}:${t.mm} ${t.d}/${t.mo}/${t.y}`,
  };
}

function formatPubDateVN(ms) {
  if (!Number.isFinite(ms)) return "";
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
    day: "2-digit",
    month: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(new Date(ms));
  const get = (t) => parts.find((p) => p.type === t)?.value || "";
  return `${get("day")}/${get("month")} ${get("hour")}:${get("minute")}`;
}

export function parseRssPubDateMs(rawPubDate) {
  const raw = String(rawPubDate || "").replace(/\u202f/g, " ").replace(/\s+/g, " ").trim();
  if (!raw) return NaN;
  // Định dạng kiểu Tuổi Trẻ: "12/19/2026 5:34:00 PM" (giờ Việt Nam +07:00)
  const usMatch = /^(\d{1,2})\/(\d{1,2})\/(\d{4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(AM|PM)$/i.exec(raw);
  if (usMatch) {
    const mo = Number(usMatch[1]);
    const day = Number(usMatch[2]);
    const yr = Number(usMatch[3]);
    let hr = Number(usMatch[4]);
    const min = Number(usMatch[5]);
    const sec = Number(usMatch[6] || 0);
    const ap = usMatch[7].toUpperCase();
    if (ap === "PM" && hr < 12) hr += 12;
    if (ap === "AM" && hr === 12) hr = 0;
    const iso = `${yr}-${String(mo).padStart(2, "0")}-${String(day).padStart(2, "0")}T${String(hr).padStart(2, "0")}:${String(min).padStart(2, "0")}:${String(sec).padStart(2, "0")}+07:00`;
    return Date.parse(iso);
  }
  // Chuẩn hóa năm 2 chữ số (vd: "Sat, 19 Dec 26 16:30:00 +0700" của Thanh Niên)
  const normalized = raw.replace(/\b(\d{1,2}\s+[A-Za-z]{3}\s+)(\d{2})(\s+\d{2}:\d{2})/, "$120$2$3");
  const parsed = Date.parse(normalized);
  return Number.isFinite(parsed) ? parsed : NaN;
}

function parseRssItems(xml, sourceLabel, maxItems = 8, nowMs = Date.now(), maxAgeHours = 36) {
  const rawItems = [];
  const itemRe = /<item\b[^>]*>([\s\S]*?)<\/item>/gi;
  const seen = new Set();
  const maxAgeMs = maxAgeHours * 3600 * 1000;
  let m;
  while ((m = itemRe.exec(String(xml || ""))) !== null) {
    const block = m[1] || "";
    const pick = (tag) => {
      const r = new RegExp(`<${tag}\\b[^>]*>([\\s\\S]*?)<\\/${tag}>`, "i").exec(block);
      return r ? decodeHtmlText(r[1]) : "";
    };
    const title = pick("title");
    if (!title) continue;
    const key = title.toLowerCase().slice(0, 80);
    if (seen.has(key)) continue;
    seen.add(key);

    const pubDateRaw = pick("pubDate");
    const pubMs = parseRssPubDateMs(pubDateRaw);
    if (Number.isFinite(pubMs)) {
      const ageMs = nowMs - pubMs;
      // Loại bỏ tuyệt đối mọi tin cũ hơn 36 giờ (hoặc tin lệch thời gian bất thường)
      if (ageMs > maxAgeMs || ageMs < -6 * 3600 * 1000) continue;
    }

    const desc = pick("description").slice(0, 220);
    const traffic = pick("ht:approx_traffic");
    const newsTitle = pick("ht:news_item_title").slice(0, 180);
    rawItems.push({
      title: title.slice(0, 180),
      desc,
      source: sourceLabel,
      pubMs: Number.isFinite(pubMs) ? pubMs : 0,
      pubVN: Number.isFinite(pubMs) ? formatPubDateVN(pubMs) : "",
      ...(traffic ? { traffic } : {}),
      ...(newsTitle ? { newsTitle } : {}),
    });
  }
  rawItems.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));
  return rawItems.slice(0, maxItems);
}

async function fetchSingleFeed(url, label, maxItems) {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 7_500);
  try {
    const res = await fetch(url, {
      headers: {
        "User-Agent": "Mozilla/5.0 (compatible; DMXMorningBriefingVPS/1.0)",
        Accept: "application/rss+xml, application/xml, text/xml;q=0.9, */*;q=0.8",
      },
      signal: ctrl.signal,
    });
    if (!res.ok) return { xml: "", serverDateMs: NaN, label, maxItems };
    const dateHdr = res.headers?.get?.("date") || "";
    const serverDateMs = dateHdr ? Date.parse(dateHdr) : NaN;
    const xml = await res.text();
    return { xml, serverDateMs, label, maxItems };
  } catch {
    return { xml: "", serverDateMs: NaN, label, maxItems };
  } finally {
    clearTimeout(timer);
  }
}

// ==========================================
// 2A. THỜI TIẾT 7 NGÀY THEO BẢN ĐỒ KHU VỰC (MẶC ĐỊNH: PHƯỜNG CẨM THÀNH, TỈNH QUẢNG NGÃI)
// ==========================================

export const DEFAULT_WEATHER_LOCATION = {
  lat: 15.126256,
  lng: 108.80275,
  label: "Phường Cẩm Thành, Tỉnh Quảng Ngãi",
  province: "Quảng Ngãi",
  isDefault: true,
};

function haversineKm(lat1, lng1, lat2, lng2) {
  const R = 6371;
  const toRad = (d) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
  return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function isGenericMapLabel(raw) {
  const s = String(raw || "").trim();
  if (!s) return true;
  if (/^điểm\s*quét\b/i.test(s)) return true;
  if (/^-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?$/.test(s)) return true;
  return false;
}

function describeWmoWeatherCodeVN(code) {
  const c = Number(code);
  if (c === 0) return { icon: "☀️", text: "Trời quang, nắng đẹp" };
  if (c === 1) return { icon: "🌤️", text: "Ít mây, hửng nắng" };
  if (c === 2) return { icon: "⛅", text: "Có mây, nắng gián đoạn" };
  if (c === 3) return { icon: "☁️", text: "Nhiều mây, âm u" };
  if (c === 45 || c === 48) return { icon: "🌫️", text: "Sương mù nhẹ" };
  if (c === 51 || c === 53 || c === 55) return { icon: "🌦️", text: "Mưa phùn nhẹ" };
  if (c === 56 || c === 57) return { icon: "🌦️", text: "Mưa phùn lạnh" };
  if (c === 61) return { icon: "🌧️", text: "Mưa nhỏ" };
  if (c === 63) return { icon: "🌧️", text: "Mưa vừa" };
  if (c === 65) return { icon: "🌧️", text: "Mưa to" };
  if (c === 66 || c === 67) return { icon: "🌧️", text: "Mưa lạnh" };
  if (c === 80) return { icon: "🌦️", text: "Mưa rào nhẹ" };
  if (c === 81) return { icon: "🌧️", text: "Mưa rào vừa" };
  if (c === 82) return { icon: "⛈️", text: "Mưa rào lớn" };
  if (c === 95) return { icon: "⛈️", text: "Mưa dông" };
  if (c === 96 || c === 99) return { icon: "⛈️", text: "Mưa dông mạnh, gió giật" };
  return { icon: "🌤️", text: "Thời tiết biến đổi" };
}

function formatDayOfWeekVN(ymd) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(ymd || ""));
  if (!m) return String(ymd || "");
  const dt = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 5, 0, 0));
  const dow = ["CN", "T2", "T3", "T4", "T5", "T6", "T7"][dt.getUTCDay()] || "";
  return `${dow} ${m[3]}/${m[2]}`;
}

async function resolveCleanLocationLabel(lat, lng, rawLabel = "") {
  const cleanRaw = String(rawLabel || "").trim();
  if (cleanRaw && !isGenericMapLabel(cleanRaw)) {
    return cleanRaw;
  }
  if (haversineKm(lat, lng, DEFAULT_WEATHER_LOCATION.lat, DEFAULT_WEATHER_LOCATION.lng) <= 3.5) {
    return DEFAULT_WEATHER_LOCATION.label;
  }
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 4000);
  try {
    const res = await fetch(
      `https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${encodeURIComponent(lat)}&lon=${encodeURIComponent(lng)}&accept-language=vi&zoom=14`,
      {
        headers: { "User-Agent": "DMXMorningBriefingVPS/1.0" },
        signal: ctrl.signal,
      }
    );
    if (res.ok) {
      const data = await res.json().catch(() => null);
      const addr = data?.address || {};
      const parts = [
        addr.suburb || addr.quarter || addr.village || addr.town || addr.city_district || "",
        addr.county || addr.city || addr.town || "",
        addr.state || "",
      ]
        .map((x) => String(x || "").trim())
        .filter(Boolean);
      const uniq = [];
      for (const p of parts) {
        if (!uniq.some((u) => u.toLowerCase() === p.toLowerCase())) uniq.push(p);
      }
      if (uniq.length > 0) return uniq.join(", ");
    }
  } catch {
    // giữ dự phòng bên dưới
  } finally {
    clearTimeout(timer);
  }
  return cleanRaw || `${Number(lat).toFixed(4)}, ${Number(lng).toFixed(4)}`;
}

export async function fetchWeather7DaysOnVps(mapLocation = null) {
  const rawLat = Number(mapLocation?.lat);
  const rawLng = Number(mapLocation?.lng);
  const hasValidCoord =
    Number.isFinite(rawLat) &&
    Number.isFinite(rawLng) &&
    rawLat >= -90 &&
    rawLat <= 90 &&
    rawLng >= -180 &&
    rawLng <= 180 &&
    (Math.abs(rawLat) > 0.01 || Math.abs(rawLng) > 0.01);

  const lat = hasValidCoord ? rawLat : DEFAULT_WEATHER_LOCATION.lat;
  const lng = hasValidCoord ? rawLng : DEFAULT_WEATHER_LOCATION.lng;
  const isDefault = !hasValidCoord || Boolean(mapLocation?.isDefault);
  const label = isDefault
    ? DEFAULT_WEATHER_LOCATION.label
    : await resolveCleanLocationLabel(lat, lng, mapLocation?.label || mapLocation?.ten || "");

  const url =
    `https://api.open-meteo.com/v1/forecast?latitude=${encodeURIComponent(lat.toFixed(5))}` +
    `&longitude=${encodeURIComponent(lng.toFixed(5))}` +
    `&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,wind_speed_10m_max` +
    `&timezone=Asia%2FHo_Chi_Minh&forecast_days=7`;

  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 7_500);
  try {
    const res = await fetch(url, {
      headers: { "User-Agent": "DMXMorningBriefingVPS/1.0" },
      signal: ctrl.signal,
    });
    if (!res.ok) {
      return { ok: false, lat, lng, label, isDefault, days: [], retailHint: "" };
    }
    const data = await res.json().catch(() => null);
    const d = data?.daily || {};
    const times = Array.isArray(d.time) ? d.time : [];
    const days = times.slice(0, 7).map((ymd, i) => {
      const w = describeWmoWeatherCodeVN(d.weather_code?.[i]);
      const tMin = Number(d.temperature_2m_min?.[i]);
      const tMax = Number(d.temperature_2m_max?.[i]);
      const rainProb = Number(d.precipitation_probability_max?.[i]);
      const rainMm = Number(d.precipitation_sum?.[i]);
      const windMax = Number(d.wind_speed_10m_max?.[i]);
      return {
        ymd: String(ymd),
        dayLabel: formatDayOfWeekVN(ymd),
        icon: w.icon,
        desc: w.text,
        tMin: Number.isFinite(tMin) ? Math.round(tMin) : null,
        tMax: Number.isFinite(tMax) ? Math.round(tMax) : null,
        rainProb: Number.isFinite(rainProb) ? Math.round(rainProb) : 0,
        rainMm: Number.isFinite(rainMm) ? Number(rainMm.toFixed(1)) : 0,
        windMax: Number.isFinite(windMax) ? Math.round(windMax) : 0,
      };
    });

    const rainyDays = days.filter((x) => x.rainProb >= 60 || x.rainMm >= 3).length;
    const coldDays = days.filter((x) => x.tMin !== null && x.tMin <= 22).length;
    const hotDays = days.filter((x) => x.tMax !== null && x.tMax >= 33).length;
    let retailHint = "Thời tiết ôn hòa — đẩy đều nhóm hàng trọng tâm, gia dụng nhà bếp & điện thoại/TV.";
    if (rainyDays >= 3 && coldDays >= 2) {
      retailHint = `Mưa nhiều (${rainyDays}/7 ngày) & trời se lạnh -> Đẩy mạnh Máy sấy quần áo, Máy nước nóng, Máy hút ẩm, Máy rửa chén, Nồi lẩu điện & Đèn sưởi.`;
    } else if (rainyDays >= 3) {
      retailHint = `Mưa rào kéo dài (${rainyDays}/7 ngày) -> Ưu tiên tư vấn Máy sấy quần áo, Máy giặt sấy, Máy hút ẩm & chốt đơn giao lắp tận nhà tránh mưa.`;
    } else if (hotDays >= 3) {
      retailHint = `Nắng nóng cao điểm (${hotDays}/7 ngày >=33°C) -> Tập trung đẩy Máy lạnh, Quạt điều hòa, Tủ lạnh, Máy lọc nước & dịch vụ lắp nhanh trong ngày.`;
    } else if (coldDays >= 3) {
      retailHint = `Trời mát/se lạnh (${coldDays}/7 ngày <=22°C) -> Đẩy mạnh Máy nước nóng, Ấm siêu tốc, Nồi lẩu điện & Gia dụng nhà bếp.`;
    }

    return { ok: days.length > 0, lat, lng, label, isDefault, days, retailHint };
  } catch {
    return { ok: false, lat, lng, label, isDefault, days: [], retailHint: "" };
  } finally {
    clearTimeout(timer);
  }
}

export function formatWeather7DaysSection(weather) {
  const label = String(weather?.label || DEFAULT_WEATHER_LOCATION.label).trim();
  const days = Array.isArray(weather?.days) ? weather.days : [];
  if (!days.length) {
    return [
      `🌦️ 1. DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — ${label.toUpperCase()}`,
      `• Tạm thời chưa lấy được dữ liệu dự báo thời tiết cho ${label}.`,
    ].join("\n");
  }
  const lines = [
    `🌦️ 1. DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — ${label.toUpperCase()}`,
    ...days.map((d, idx) => {
      const tag = idx === 0 ? " (Hôm nay)" : idx === 1 ? " (Ngày mai)" : "";
      const temp = d.tMin !== null && d.tMax !== null ? `${d.tMin}–${d.tMax}°C` : "--°C";
      const rainPart =
        d.rainMm >= 0.2 || d.rainProb >= 30
          ? ` · Mưa ${d.rainProb}%${d.rainMm >= 0.2 ? ` (${d.rainMm}mm)` : ""}`
          : " · Ít khả năng mưa";
      return `• ${d.dayLabel}${tag}: ${d.icon} ${d.desc} · ${temp}${rainPart}`;
    }),
  ];
  if (weather?.retailHint) {
    lines.push(`• 💡 Gợi ý đẩy hàng theo thời tiết: ${weather.retailHint}`);
  }
  return lines.join("\n");
}

export async function fetchLiveMorningDigestOnVps(options = {}) {
  const mapLocation = options?.mapLocation || null;
  // Lấy mốc ngày hiện tại trước khi dựng query tìm kiếm tin tức mới nhất
  const preMeta = getVietnamDateMeta(Date.now());
  const afterDate = preMeta.yesterdayYmd;
  const gnews = (q) => `https://news.google.com/rss/search?q=${encodeURIComponent(q)}&hl=vi&gl=VN&ceid=VN:vi`;
  const feedDefs = [
    // Nhóm 0: Đối thủ cạnh tranh TẠI QUẢNG NGÃI & khu vực Miền Trung (lọc 14 ngày gần nhất để bắt đúng CTKM địa phương)
    {
      group: "localCompetitors",
      label: "Đối thủ tại Quảng Ngãi",
      max: 8,
      maxAgeHours: 336,
      url: gnews('("Quảng Ngãi") ("FPT Shop" OR "Điện Máy Chợ Lớn" OR "Điện máy Nguyễn Kim" OR "MediaMart" OR "CellphoneS" OR "Viettel Store" OR "Hoàng Hà Mobile" OR "Di Động Việt" OR "Điện Máy Xanh" OR "Siêu thị điện máy") when:14d'),
    },
    {
      group: "localCompetitors",
      label: "Khuyến mãi Điện máy Quảng Ngãi / Miền Trung",
      max: 8,
      maxAgeHours: 336,
      url: gnews('("Quảng Ngãi" OR "miền Trung") ("khuyến mãi" OR "giảm giá" OR "xả kho" OR "khai trương" OR "ưu đãi" OR "siêu sale") ("điện máy" OR "gia dụng" OR "tivi" OR "tủ lạnh" OR "máy lạnh" OR "máy giặt" OR "máy sấy" OR "điện thoại" OR "FPT Shop" OR "Điện Máy Chợ Lớn" OR "Go! Quảng Ngãi" OR "Co.opmart Quảng Ngãi") when:14d'),
    },
    // Nhóm trọng tâm số 1: Đối thủ cạnh tranh trực tiếp của Điện Máy Xanh (lọc trong 7 ngày gần nhất vì CTKM chạy theo tuần/đợt)
    {
      group: "competitors",
      label: "FPT Shop / FPT Retail",
      max: 8,
      maxAgeHours: 168,
      url: gnews('("FPT Shop" OR "FPT Retail" OR "FRT" OR "F.Studio") when:7d'),
    },
    {
      group: "competitors",
      label: "FPT Shop Khuyến mãi",
      max: 6,
      maxAgeHours: 168,
      url: gnews('site:fptshop.com.vn (khuyến mãi OR giảm giá OR ưu đãi OR xả kho OR mở bán OR trả góp) when:7d'),
    },
    {
      group: "competitors",
      label: "Điện Máy Chợ Lớn",
      max: 8,
      maxAgeHours: 168,
      url: gnews('(site:dienmaycholon.com OR "Điện Máy Chợ Lớn") (khuyến mãi OR ưu đãi OR giảm giá OR rinh quà OR giải thưởng OR tặng OR trả góp OR tivi OR tủ lạnh OR máy lạnh) when:7d'),
    },
    {
      group: "competitors",
      label: "MediaMart / Nguyễn Kim / HC / Pico",
      max: 8,
      maxAgeHours: 168,
      url: gnews('("MediaMart" OR "Điện máy Nguyễn Kim" OR "Siêu thị Nguyễn Kim" OR "Điện máy HC" OR "Siêu thị điện máy Pico" OR (site:mediamart.vn (giảm OR ưu đãi OR khuyến mãi OR sale))) when:7d'),
    },
    {
      group: "competitors",
      label: "CellphoneS / Viettel Store / Hoàng Hà / Di Động Việt / Phong Vũ",
      max: 9,
      maxAgeHours: 168,
      url: gnews('("CellphoneS" OR "Viettel Store" OR "Hoàng Hà Mobile" OR "Di Động Việt" OR "Phong Vũ") (khuyến mãi OR giảm giá OR xả kho OR ưu đãi OR mở bán OR khai trương OR thu cũ) when:7d'),
    },
    {
      group: "competitors",
      label: "ĐMX / TGDĐ / MWG & Sàn TMĐT",
      max: 7,
      maxAgeHours: 168,
      url: gnews('("Điện Máy Xanh" OR "Thế Giới Di Động" OR "MWG" OR (("Shopee" OR "TikTok Shop" OR "Lazada") ("điện máy" OR "gia dụng" OR "iPhone" OR "tivi"))) when:7d'),
    },
    // Nhóm 2: Công nghệ & Gia dụng (lọc cứng 36 giờ)
    { group: "tech", label: "VnExpress Số Hóa", max: 6, maxAgeHours: 36, url: "https://vnexpress.net/rss/so-hoa.rss" },
    { group: "tech", label: "Thanh Niên Công nghệ", max: 5, maxAgeHours: 36, url: "https://thanhnien.vn/rss/cong-nghe.rss" },
    { group: "tech", label: "Tuổi Trẻ Nhịp sống số", max: 5, maxAgeHours: 36, url: "https://tuoitre.vn/rss/nhip-song-so.rss" },
    {
      group: "tech",
      label: "Tin Điện máy & Gia dụng",
      max: 8,
      maxAgeHours: 36,
      url: `https://news.google.com/rss/search?q=%C4%91i%E1%BB%87n+m%C3%A1y+xanh+OR+tivi+OR+t%E1%BB%A7+l%E1%BA%A1nh+OR+%C4%91i%E1%BB%81u+h%C3%B2a+OR+gia+d%E1%BB%A5ng+OR+%C4%91i%E1%BB%87n+tho%E1%BA%A1i+when:1d+after:${afterDate}&hl=vi&gl=VN&ceid=VN:vi`,
    },
    // Nhóm 3: Thời sự hôm qua & hôm nay (lọc cứng 36 giờ)
    { group: "world", label: "VnExpress Nổi bật", max: 6, maxAgeHours: 36, url: "https://vnexpress.net/rss/tin-noi-bat.rss" },
    { group: "world", label: "VnExpress Thế giới", max: 5, maxAgeHours: 36, url: "https://vnexpress.net/rss/the-gioi.rss" },
    { group: "world", label: "VnExpress Kinh doanh", max: 6, maxAgeHours: 36, url: "https://vnexpress.net/rss/kinh-doanh.rss" },
    { group: "world", label: "Google News VN", max: 5, maxAgeHours: 36, url: "https://news.google.com/rss?hl=vi&gl=VN&ceid=VN:vi" },
    // Nhóm 4: Top Trending & Hot Search VN
    { group: "trends", label: "Google Hot Search VN", max: 8, maxAgeHours: 36, url: "https://trends.google.com/trending/rss?geo=VN" },
    {
      group: "trends",
      label: "Xu hướng Mạng Xã Hội",
      max: 6,
      maxAgeHours: 36,
      url: `https://news.google.com/rss/search?q=(%22hot+trend%22+OR+%22xu+h%C6%B0%E1%BB%9Bng%22+OR+TikTok+OR+viral+OR+%22g%C3%A2y+s%E1%BB%91t%22)+when:1d+after:${afterDate}&hl=vi&gl=VN&ceid=VN:vi`,
    },
  ];

  const [settled, weather] = await Promise.all([
    Promise.allSettled(feedDefs.map((f) => fetchSingleFeed(f.url, f.label, f.max))),
    fetchWeather7DaysOnVps(mapLocation),
  ]);

  // Bước 1: Đồng bộ thời gian thực từ HTTP Date header của máy chủ Google/VnExpress (chống lệch đồng hồ cục bộ)
  const validServerDates = [];
  for (const r of settled) {
    if (r.status === "fulfilled" && Number.isFinite(r.value?.serverDateMs)) {
      validServerDates.push(r.value.serverDateMs);
    }
  }
  validServerDates.sort((a, b) => a - b);
  const authoritativeNowMs = validServerDates.length > 0
    ? validServerDates[Math.floor(validServerDates.length / 2)]
    : Date.now();
  const dateMeta = getVietnamDateMeta(authoritativeNowMs);

  // Bước 2: Lọc cứng theo ngưỡng tuổi từng nhóm (Quảng Ngãi: 14 ngày; Đối thủ toàn quốc: 7 ngày; Tin nóng/Xu hướng: 36 giờ) & xếp mới nhất lên đầu
  const buckets = { localCompetitors: [], competitors: [], tech: [], world: [], trends: [] };
  const seen = new Set();
  const isJunkTitle = (t) =>
    /^(đăng nhập|đăng ký|liên hệ|giỏ hàng|chính sách)\b/i.test(String(t || "").trim()) ||
    /\b(nguyễn kim vang|nguyễn kim quy|nguyễn kim thảo|truy nã|khởi tố|bắt giam)\b/i.test(String(t || ""));
  settled.forEach((res, idx) => {
    if (res.status !== "fulfilled" || !res.value?.xml) return;
    const def = feedDefs[idx];
    const grp = def.group;
    const parsed = parseRssItems(res.value.xml, res.value.label, res.value.maxItems, authoritativeNowMs, def.maxAgeHours || 36);
    for (const item of parsed) {
      if (isJunkTitle(item.title)) continue;
      const k = item.title.toLowerCase().slice(0, 75);
      if (seen.has(k)) continue;
      seen.add(k);
      buckets[grp].push(item);
    }
  });

  buckets.localCompetitors.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));
  buckets.competitors.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));
  buckets.tech.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));
  buckets.world.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));
  buckets.trends.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));

  return {
    weather,
    localCompetitors: buckets.localCompetitors.slice(0, 12),
    competitors: buckets.competitors.slice(0, 26),
    tech: buckets.tech.slice(0, 14),
    world: buckets.world.slice(0, 14),
    trends: buckets.trends.slice(0, 10),
    nearbyCompetitorNames: Array.isArray(mapLocation?.nearbyCompetitors) ? mapLocation.nearbyCompetitors.slice(0, 8) : [],
    total:
      buckets.localCompetitors.length +
      buckets.competitors.length +
      buckets.tech.length +
      buckets.world.length +
      buckets.trends.length,
    dateMeta,
  };
}

function buildMorningBriefingPrompt(ngayVN, digest) {
  const meta = digest?.dateMeta || getVietnamDateMeta(Date.now());
  const weatherLabel = digest?.weather?.label || DEFAULT_WEATHER_LOCATION.label;
  const weatherSummary = digest?.weather?.ok
    ? digest.weather.days
        .map((d) => `${d.dayLabel}: ${d.desc}, ${d.tMin}–${d.tMax}°C, mưa ${d.rainProb}% (${d.rainMm}mm)`)
        .join(" | ")
    : "Chưa có dữ liệu";
  const nearbyList = Array.isArray(digest?.nearbyCompetitorNames) && digest.nearbyCompetitorNames.length
    ? digest.nearbyCompetitorNames.join(", ")
    : "";
  const fmtList = (arr) =>
    (Array.isArray(arr) ? arr : [])
      .map((it, i) => {
        const timeTag = it.pubVN ? ` · ${it.pubVN}` : "";
        const extra = [
          it.traffic ? `lượt tìm: ${it.traffic}` : "",
          it.newsTitle ? `tin liên quan: ${it.newsTitle}` : "",
          it.desc ? it.desc.slice(0, 140) : "",
        ]
          .filter(Boolean)
          .join(" | ");
        return `${i + 1}. [${it.source}${timeTag}] ${it.title}${extra ? ` — ${extra}` : ""}`;
      })
      .join("\n");

  return [
    `Bạn là **Chuyên gia Tình báo Thị trường & Đối thủ Cạnh tranh** phục vụ trực tiếp Quản lý và Nhân viên siêu thị Điện Máy Xanh (ĐMX) tại khu vực ${weatherLabel}.`,
    `⏰ THỜI GIAN THỰC HIỆN TẠI (giờ Việt Nam): ${meta.nowTimeVN} — Hôm nay là ngày ${meta.todayVN} (hôm qua là ngày ${meta.yesterdayVN}).`,
    `LƯU Ý QUAN TRỌNG: Hệ thống sẽ tự động gắn sẵn **Mục 1 (Dự báo thời tiết 7 ngày chi tiết tại ${weatherLabel})** ở ngay đầu bản tin. Vì vậy bạn CHỈ viết từ **Mục 2 đến Mục 6**, KHÔNG lặp lại bảng thời tiết 7 ngày, nhưng hãy tận dụng thông tin thời tiết bên dưới để đưa gợi ý bán hàng cực sát trong Mục 6!`,
    `QUY TẮC NGHIÊM NGẶT VỀ ĐỘ CHÍNH XÁC:`,
    `- Toàn bộ nguồn tin bên dưới đã được lấy trực tiếp lúc ${meta.nowTimeVN} và xếp mới nhất lên đầu.`,
    `- TUYỆT ĐỐI KHÔNG bịa chương trình khuyến mãi, không bịa mức giảm giá hay tên sản phẩm không có trong nguồn. Bỏ qua mọi tin lạc đề không liên quan bán lẻ/điện máy.`,
    `- BẮT BUỘC ghi ngắn gọn nguồn và ngày đăng ở cuối mỗi gạch đầu dòng (VD: "(FPT Shop · ${meta.yesterdayVN.slice(0, 5)})" hoặc "(Điện Máy Chợ Lớn · 15/12)") để quản lý kiểm chứng ngay.`,
    "",
    "Hãy biên tập **Mục 2 → Mục 6** súc tích, thực chiến (ƯU TIÊN DUNG LƯỢNG LỚN NHẤT CHO MỤC 2 & MỤC 6):",
    "",
    "⚔️ 2. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH — QUẢNG NGÃI & TOÀN QUỐC (FPT SHOP, ĐIỆN MÁY CHỢ LỚN, CELLPHONES, MEDIAMART, VIETTEL STORE, NGUYỄN KIM...)",
    "- TRỌNG TÂM SỐ 1: Nếu có tin khuyến mãi đối thủ riêng tại **Quảng Ngãi / Miền Trung** trong nguồn bên dưới -> nêu lên ĐẦU TIÊN kèm nhãn **[Quảng Ngãi]**. Nếu nguồn Quảng Ngãi trống, ghi ngắn gọn 1 dòng: \"• [Quảng Ngãi] Chưa ghi nhận bài báo CTKM riêng lẻ mới tại Quảng Ngãi trong 14 ngày qua; các chi nhánh FPT Shop, Điện Máy Chợ Lớn, Viettel Store, CellphoneS... tại Quảng Ngãi đang chạy đồng loạt các chương trình toàn quốc/Miền Trung bên dưới:\"",
    "- Chọn lọc 6–8 động thái đáng gờm nhất từ FPT Shop / FPT Retail, Điện Máy Chợ Lớn, MediaMart, Nguyễn Kim, Điện Máy HC, CellphoneS, Viettel Store, Hoàng Hà Mobile, Di Động Việt, Phong Vũ và Shopee / TikTok Shop.",
    "- Mỗi ý nêu rõ: **Tên đối thủ → Ngành hàng/sản phẩm → Mức giảm giá / quà tặng / xả kho / ưu đãi trả góp** (kèm ngày nguồn).",
    "- Điểm thêm 1–2 động thái mới nhất của ĐMX / Thế Giới Di Động / MWG (nếu có trong nguồn) để so sánh tương quan.",
    "",
    "📱 3. CÔNG NGHỆ, GIA DỤNG & SẢN PHẨM MỚI NỔI BẬT",
    "- Chọn lọc 3–4 tin mới nhất về smartphone, TV, tủ lạnh, máy giặt, điều hòa, đồ gia dụng thông minh ảnh hưởng trực tiếp sức mua tại siêu thị.",
    "",
    `🌍 4. THỜI SỰ NỔI BẬT (${meta.yesterdayVN.slice(0, 5)} – ${meta.todayVN.slice(0, 5)}) — KINH TẾ, XÃ HỘI & THẾ GIỚI`,
    "- Chọn lọc 3–4 sự kiện vĩ mô, kinh tế, tiêu dùng hoặc tin xã hội nổi bật nhất vừa xảy ra.",
    "",
    "🔥 5. TOP TRENDING & HOT SEARCH VIỆT NAM",
    "- Tóm tắt gọn 4–5 từ khóa Hot Search Google VN (kèm lượng tìm nếu có) và chủ đề đang viral trên MXH.",
    "",
    "🛡️ 6. CHIẾN THUẬT PHẢN ĐÒN ĐỐI THỦ & ĐẨY HÀNG THEO THỜI TIẾT CHO ĐỘI NGŨ ĐMX HÔM NAY",
    `- Đưa 3–4 hành động thực chiến kết hợp **CTKM đối thủ ở Mục 2** VÀ **Thời tiết 7 ngày tới tại ${weatherLabel}**:`,
    "  + Kịch bản chốt đơn & giữ khách khi khách so giá với FPT Shop / Điện Máy Chợ Lớn / CellphoneS / MediaMart / sàn TMĐT (nhấn mạnh lợi thế giao lắp tận nhà siêu tốc, bảo hành chính hãng 1 đổi 1, trả chậm 0%, combo bán kèm).",
    "  + 1 chiến dịch đẩy nhóm hàng ăn theo thời tiết 7 ngày tới (mưa lạnh → máy sấy, máy nước nóng, máy hút ẩm, nồi lẩu; nắng nóng → máy lạnh, quạt điều hòa, tủ lạnh) kèm ý tưởng bài đăng Facebook / Zalo / TikTok hôm nay.",
    "  + 1 lưu ý trọng tâm cho Quản lý khi họp đầu ca sáng nay.",
    "",
    `=== BỐI CẢNH THỜI TIẾT 7 NGÀY TẠI ${weatherLabel.toUpperCase()} ===`,
    weatherSummary,
    ...(nearbyList ? [`=== ĐỐI THỦ QUANH SIÊU THỊ (TỪ BẢN ĐỒ KHU VỰC) ===`, nearbyList] : []),
    "",
    "=== NGUỒN TIN KHUYẾN MÃI ĐỐI THỦ TẠI QUẢNG NGÃI / MIỀN TRUNG (14 NGÀY GẦN NHẤT) ===",
    fmtList(digest.localCompetitors) || "(Chưa có bài báo khuyến mãi riêng tại Quảng Ngãi trong 14 ngày gần nhất)",
    "",
    "=== NGUỒN TIN ĐỐI THỦ CẠNH TRANH TOÀN QUỐC & BÁN LẺ ĐIỆN MÁY (7 NGÀY GẦN NHẤT) ===",
    fmtList(digest.competitors) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN TIN CÔNG NGHỆ & GIA DỤNG (36 GIỜ GẦN NHẤT) ===",
    fmtList(digest.tech) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN TIN THỜI SỰ, THẾ GIỚI, KINH TẾ, XÃ HỘI (36 GIỜ GẦN NHẤT) ===",
    fmtList(digest.world) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN HOT SEARCH GOOGLE VN & XU HƯỚNG MXH (36 GIỜ GẦN NHẤT) ===",
    fmtList(digest.trends) || "(Không có dữ liệu)",
    "",
    "Yêu cầu định dạng: Bắt đầu ngay bằng tiêu đề `⚔️ 2. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH...`, tiếng Việt sắc bén thực chiến, dùng gạch đầu dòng (•), KHÔNG dùng bảng Markdown, độ dài khoảng 550–800 từ.",
  ].join("\n");
}

function buildMorningDigestFallback(ngayVN, digest) {
  const meta = digest?.dateMeta || getVietnamDateMeta(Date.now());
  const sec = (arr, limit, isTrend = false) =>
    (Array.isArray(arr) ? arr : []).slice(0, limit).map((it) => {
      const timeTag = it.pubVN ? ` · ${it.pubVN}` : "";
      if (isTrend && it.traffic) {
        return `• ${it.title} (${it.traffic})${it.newsTitle ? ` — ${it.newsTitle}` : ""} (${it.source}${timeTag})`;
      }
      return `• ${it.title} (${it.source}${timeTag})`;
    });
  const weatherBlock = formatWeather7DaysSection(digest?.weather);
  const localLines = sec(digest.localCompetitors, 4);
  const compLines = sec(digest.competitors, 7);
  return [
    `☀️ BẢN TIN SÁNG 07:30 — NGÀY ${meta.todayVN || ngayVN}`,
    `📅 Tổng hợp theo giờ thực tế: ${meta.nowTimeVN} (Đối thủ Quảng Ngãi 14 ngày · Toàn quốc 7 ngày · Tin nóng ${meta.yesterdayVN} – ${meta.todayVN})`,
    "",
    weatherBlock,
    "",
    "⚔️ 2. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH — QUẢNG NGÃI & TOÀN QUỐC",
    ...(localLines.length
      ? localLines.map((l) => l.replace(/^• /, "• [Quảng Ngãi] "))
      : ["• [Quảng Ngãi] Chưa ghi nhận bài báo khuyến mãi riêng lẻ mới tại Quảng Ngãi trong 14 ngày qua; áp dụng các CTKM toàn quốc bên dưới:"]),
    ...(compLines.length ? compLines : ["• Đang cập nhật chương trình khuyến mãi & động thái đối thủ bán lẻ."]),
    "",
    "📱 3. CÔNG NGHỆ, GIA DỤNG & SẢN PHẨM MỚI",
    ...(sec(digest.tech, 4).length ? sec(digest.tech, 4) : ["• Đang cập nhật tin công nghệ & điện máy mới nhất."]),
    "",
    "🌍 4. THỜI SỰ NỔI BẬT — KINH TẾ, XÃ HỘI & THẾ GIỚI",
    ...(sec(digest.world, 4).length ? sec(digest.world, 4) : ["• Đang cập nhật điểm tin thời sự nổi bật."]),
    "",
    "🔥 5. TOP TRENDING & HOT SEARCH VIỆT NAM",
    ...(sec(digest.trends, 5, true).length ? sec(digest.trends, 5, true) : ["• Đang cập nhật từ khóa tìm kiếm nổi bật tại Việt Nam."]),
    "",
    "🛡️ 6. CHIẾN THUẬT PHẢN ĐÒN ĐỐI THỦ & ĐẨY HÀNG THEO THỜI TIẾT",
    `• ${digest?.weather?.retailHint || "Bám sát thời tiết 7 ngày tới để chọn nhóm hàng gia dụng/điện lạnh chủ lực trong ca."}`,
    "• Phổ biến ngay đầu ca các đợt giảm giá/xả kho của FPT Shop, Điện Máy Chợ Lớn, CellphoneS, MediaMart để nhân viên chủ động tư vấn giá trị giao lắp nhanh, bảo hành tận nhà và trả chậm 0% tại ĐMX.",
  ].join("\n");
}

function extractBriefPreview(noiDung, fallbackText) {
  const lines = String(noiDung || "")
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter((l) => l.startsWith("•") || l.startsWith("-"))
    .map((l) => l.replace(/^[•\-*\s]+/, "").replace(/\*\*/g, "").trim())
    .filter(Boolean);
  if (lines.length > 0) {
    const joined = lines.slice(0, 2).join(" • ");
    return joined.length > 180 ? `${joined.slice(0, 177)}...` : joined;
  }
  return fallbackText;
}

// ==========================================
// 3. ĐIỀU PHỐI XỬ LÝ JOB TRÊN HÀNG ĐỢI VPS
// ==========================================

export async function processNextVpsAiReportJob({ claimFn = vpsClaimAiReportJob, completeFn = vpsCompleteAiReportJob } = {}) {
  let processed = 0;
  for (let loop = 0; loop < 2; loop++) {
    const job = await claimFn();
    if (!job || !job.id) break;
    processed++;

    const ngayVN = formatYmdVN(job.ngay);
    try {
      if (job.loai === "morning_briefing") {
        const mapLocation = job?.payload?.map_location || null;
        const digest = await fetchLiveMorningDigestOnVps({ mapLocation });
        const meta = digest.dateMeta || getVietnamDateMeta(Date.now());
        const displayNgayVN = meta.todayVN || ngayVN;
        const weatherBlock = formatWeather7DaysSection(digest.weather);
        let noiDung = "";
        let nguon = "VPS RSS Digest";

        if (digest.total > 0 && Array.isArray(job.api_keys) && job.api_keys.length > 0) {
          const prompt = buildMorningBriefingPrompt(displayNgayVN, digest);
          const aiRes = await callGeminiTextOnVps({
            prompt,
            apiKeys: job.api_keys,
            preferredModel: job.preferred_model || "auto",
            maxOutputTokens: 3600,
            temperature: 0.45,
          });
          if (aiRes.ok && aiRes.text) {
            const stampLine = `📅 Tổng hợp theo giờ thực tế: ${meta.nowTimeVN} (Đối thủ Quảng Ngãi 14 ngày · Toàn quốc 7 ngày · Tin nóng ${meta.yesterdayVN} – ${meta.todayVN})`;
            const cleanedAi = aiRes.text.replace(/^📅[^\n]*\n+/u, "").trim();
            const hasWeatherHeader = /🌦️\s*1\.\s*DỰ BÁO THỜI TIẾT/i.test(cleanedAi);
            noiDung = hasWeatherHeader
              ? `${stampLine}\n\n${cleanedAi}`
              : `${stampLine}\n\n${weatherBlock}\n\n${cleanedAi}`;
            nguon = `VPS Gemini (${aiRes.model})`;
          }
        }

        if (!noiDung) {
          noiDung = buildMorningDigestFallback(displayNgayVN, digest);
        }

        const tieuDe = `☀️ Bản tin Sáng 07:30 — ${displayNgayVN}`;
        const tomTat = extractBriefPreview(
          noiDung,
          `Thời tiết 7 ngày (${digest.weather?.label || DEFAULT_WEATHER_LOCATION.label}), Đối thủ Quảng Ngãi & toàn quốc ngày ${displayNgayVN}.`
        );
        await completeFn({
          id: job.id,
          status: "done",
          tieuDe,
          noiDung,
          tomTat,
          nguon,
          soTin: digest.total,
        });
        console.log(`VPS_AI_REPORT_DONE id=${job.id} loai=morning_briefing nguon="${nguon}" soTin=${digest.total}`);
      } else {
        const rawTenST = String(job.ten_sieu_thi || "").trim();
        const normTenST = rawTenST.normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/đ/gi, "d").toLowerCase().replace(/\s+/g, " ");
        const isGenericTenST = !normTenST || normTenST === "sieu thi mac dinh" || normTenST === "default";
        const storeName = (!isGenericTenST ? rawTenST : "") || String(job.day_du_lieu?.thongTinDonVi || rawTenST || "Siêu thị ĐMX").trim();
        const summary = buildSecretarySummaryFromJob(job);
        let noiDung = "";
        let nguon = "VPS Phân tích định lượng";

        if (Array.isArray(job.api_keys) && job.api_keys.length > 0) {
          const prompt = buildExecutiveSecretaryPrompt(storeName, ngayVN, summary);
          const aiRes = await callGeminiTextOnVps({
            prompt,
            apiKeys: job.api_keys,
            preferredModel: job.preferred_model || "auto",
            maxOutputTokens: 4000,
            temperature: 0.4,
          });
          if (aiRes.ok && aiRes.text) {
            noiDung = aiRes.text;
            nguon = `VPS Gemini (${aiRes.model})`;
          }
        }

        if (!noiDung) {
          noiDung = buildSecretaryQuantitativeFallback(storeName, ngayVN, summary);
        }

        const tieuDe = `🤖 Trợ lý AI đã phân tích xong — ${storeName}`;
        const tomTat = extractBriefPreview(
          noiDung,
          `Đã tổng hợp Doanh thu, Thi đua, Nhân sự & Kế hoạch ngày ${ngayVN} cho ${storeName}.`
        );
        await completeFn({
          id: job.id,
          status: "done",
          tieuDe,
          noiDung,
          tomTat,
          nguon,
        });
        console.log(`VPS_AI_REPORT_DONE id=${job.id} loai=secretary store="${storeName}" nguon="${nguon}"`);
      }
    } catch (err) {
      const msg = err?.message || String(err);
      console.error(`VPS_AI_REPORT_ERROR id=${job.id} loai=${job.loai}:`, msg);
      await completeFn({
        id: job.id,
        status: "error",
        loi: msg,
      }).catch(() => {});
    }
  }
  return { processed };
}
