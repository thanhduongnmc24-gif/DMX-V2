// Module tổng hợp Báo cáo AI trên VPS:
// 1. Báo cáo Thư ký Điều hành siêu thị (5 phần chi tiết Doanh thu, Thi đua, Nhân sự, Việc cần làm & Kế hoạch)
// 2. Bản tin Sáng 07:30 (Trọng tâm Đối thủ cạnh tranh FPT Shop, Điện Máy Chợ Lớn, CellphoneS, MediaMart, Nguyễn Kim, Viettel Store..., Công nghệ ĐMX, Thời sự & Hot Search VN)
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

  const soNgayConLai = computeDaysLeftInMonth(job?.ngay);
  const monManh = dsCoTarget.filter((x) => x.ptDK >= 100).sort((a, b) => b.ptDK - a.ptDK);
  const monSatDich = dsCoTarget.filter((x) => x.ptDK >= 85 && x.ptDK < 100).sort((a, b) => b.ptDK - a.ptDK);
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
    }))
    .filter((x) => x.hoTen)
    .sort((a, b) => b.dtQD - a.dtQD);

  const soTop = Math.min(3, nvSorted.length);
  const soBot = nvSorted.length > soTop ? Math.min(3, nvSorted.length - soTop) : 0;
  const nvTop = nvSorted.slice(0, soTop).map((nv, i) => `#${i + 1} ${nv.hoTen} (${nv.maNV}): ${fmtNumVN(nv.dtQD)} tr`);
  const nvBottom = soBot > 0
    ? nvSorted.slice(-soBot).map((nv, i) => `#${nvSorted.length - soBot + i + 1} ${nv.hoTen} (${nv.maNV}): ${fmtNumVN(nv.dtQD)} tr`)
    : [];

  return {
    dtQD,
    targetQD,
    duKienQD,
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
    soNgayConLai,
    monManh: monManh.slice(0, 6).map((m) => `${m.ten}: ${fmtNumVN(m.th)}/${fmtNumVN(m.tg)} (${fmtPctVN(m.ptDK)})`),
    monSatDich: monSatDich.slice(0, 6).map((m) => `${m.ten}: ${fmtNumVN(m.th)}/${fmtNumVN(m.tg)} (${fmtPctVN(m.ptDK)}, thiếu ${fmtNumVN(Math.max(0, m.tg - m.th))})`),
    monYeu: monYeu.slice(0, 8).map((m) => `${m.ten}: ${fmtNumVN(m.th)}/${fmtNumVN(m.tg)} (${fmtPctVN(m.ptDK)}, cần ${fmtNumVN(Math.max(0, m.tg - m.th) / soNgayConLai)}/ngày)`),
    monSao: monSao.slice(0, 6).map((m) => `${m.ten} (${fmtPctVN(m.ptDK)})`),
    tongNV: nvSorted.length,
    nvTop,
    nvBottom,
    nvCanKem: [],
  };
}

function buildExecutiveSecretaryPrompt(storeName, ngayVN, summary) {
  const ngayCon = Math.max(1, Number(summary.soNgayConLai || 1));
  return [
    `Bạn là **Thư ký Điều hành chuyên nghiệp** báo cáo trực tiếp cho Quản lý siêu thị ${storeName} (Điện Máy Xanh) vào ngày ${ngayVN}.`,
    "Hãy đọc kỹ toàn bộ số liệu thực tế JSON bên dưới, KHÔNG bịa bất kỳ con số hay tên nhân viên nào, và tổng hợp thành một **Báo cáo Chi tiết & Kế hoạch Hành động** sắc bén, thực chiến theo đúng 5 phần:",
    "",
    "📊 1. ĐÁNH GIÁ DOANH THU & CHỈ SỐ VẬN HÀNH",
    "- Phân tích thẳng thắn tiến độ Doanh thu QĐ, Dự kiến cuối tháng vs Target, % Quy đổi, Trả chậm, Lượt khách / Bill / TLPVTC, Tăng/giảm cùng kỳ vs TB3T và nhịp Realtime trong ngày. Chỉ rõ điểm mạnh & điểm yếu.",
    "",
    "🏆 2. ĐÁNH GIÁ THI ĐUA NGÀNH HÀNG (ĐIỂM MẠNH & ĐIỂM NGHẼN)",
    "- Ghi nhận các ngành dẫn đầu (>=100%) cần giữ nhịp.",
    "- Chỉ đích danh các ngành trọng tâm ⭐ hoặc sát đích (85–99%) cần chốt ngay để nâng số môn đạt.",
    `- Cảnh báo các ngành hụt sâu (<85%) kèm số còn thiếu và định mức cần bán mỗi ngày trong ${ngayCon} ngày còn lại.`,
    "",
    "👥 3. ĐÁNH GIÁ ĐỘI NGŨ NHÂN VIÊN (TOP & NHÓM CẦN KÈM CẶP)",
    "- Biểu dương Top dẫn đầu kèm số cụ thể và vai trò làm đầu tàu.",
    "- Chỉ rõ nhóm cuối bảng / sức khỏe yếu cần Quản lý kèm 1-1 ngay (số đang hụt & các môn cần gỡ).",
    "",
    "🎯 4. VIỆC CẦN LÀM NGAY HÔM NAY (ƯU TIÊN SỐ 1)",
    "- 4–5 hành động thực chiến ngay trong ca (giao việc cho ai, đẩy nhóm hàng nào, kịch bản bán kèm / trả chậm kéo % quy đổi).",
    "",
    "🚀 5. KẾ HOẠCH PHÁT TRIỂN & VỀ ĐÍCH CUỐI THÁNG",
    `- Lộ trình hành động cho ${ngayCon} ngày còn lại: mục tiêu DT QĐ/ngày, kế hoạch nâng tỷ lệ hoàn thành thi đua lên 100%+ và kéo nhóm Bottom thoát vùng đỏ.`,
    "",
    `DỮ LIỆU THỰC TẾ SIÊU THỊ (JSON): ${JSON.stringify(summary).slice(0, 10500)}`,
    "",
    "Yêu cầu định dạng: Văn phong như thư ký báo cáo sếp, rõ ràng, không dùng bảng Markdown phức tạp, mỗi mục trình bày bằng gạch đầu dòng súc tích (khoảng 450–700 từ).",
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

export async function fetchLiveMorningDigestOnVps() {
  // Lấy mốc ngày hiện tại trước khi dựng query tìm kiếm tin tức mới nhất
  const preMeta = getVietnamDateMeta(Date.now());
  const afterDate = preMeta.yesterdayYmd;
  const gnews = (q) => `https://news.google.com/rss/search?q=${encodeURIComponent(q)}&hl=vi&gl=VN&ceid=VN:vi`;
  const feedDefs = [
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

  const settled = await Promise.allSettled(feedDefs.map((f) => fetchSingleFeed(f.url, f.label, f.max)));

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

  // Bước 2: Lọc cứng theo ngưỡng tuổi từng nhóm (Đối thủ: 7 ngày vì CTKM chạy theo đợt; Tin nóng/Xu hướng: 36 giờ) & xếp mới nhất lên đầu
  const buckets = { competitors: [], tech: [], world: [], trends: [] };
  const seen = new Set();
  const isJunkTitle = (t) => /^(đăng nhập|đăng ký|liên hệ|giỏ hàng|chính sách)\b/i.test(String(t || "").trim());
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

  buckets.competitors.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));
  buckets.tech.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));
  buckets.world.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));
  buckets.trends.sort((a, b) => (b.pubMs || 0) - (a.pubMs || 0));

  return {
    competitors: buckets.competitors.slice(0, 28),
    tech: buckets.tech.slice(0, 16),
    world: buckets.world.slice(0, 16),
    trends: buckets.trends.slice(0, 12),
    total: buckets.competitors.length + buckets.tech.length + buckets.world.length + buckets.trends.length,
    dateMeta,
  };
}

function buildMorningBriefingPrompt(ngayVN, digest) {
  const meta = digest?.dateMeta || getVietnamDateMeta(Date.now());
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
    `Bạn là **Chuyên gia Tình báo Thị trường & Đối thủ Cạnh tranh** phục vụ trực tiếp Quản lý và Nhân viên siêu thị Điện Máy Xanh (ĐMX).`,
    `⏰ THỜI GIAN THỰC HIỆN TẠI (giờ Việt Nam): ${meta.nowTimeVN} — Hôm nay là ngày ${meta.todayVN} (hôm qua là ngày ${meta.yesterdayVN}).`,
    `QUY TẮC NGHIÊM NGẶT VỀ ĐỘ CHÍNH XÁC:`,
    `- Toàn bộ nguồn tin bên dưới đã được lấy trực tiếp lúc ${meta.nowTimeVN} (tin đối thủ lọc trong 7 ngày gần nhất vì CTKM chạy theo đợt; tin thời sự & xu hướng lọc cứng 24–36 giờ gần nhất) và xếp mới nhất lên đầu.`,
    `- TUYỆT ĐỐI KHÔNG bịa chương trình khuyến mãi, không bịa mức giảm giá hay tên sản phẩm không có trong nguồn. Bỏ qua mọi tin lạc đề không liên quan bán lẻ/điện máy.`,
    `- BẮT BUỘC ghi ngắn gọn nguồn và ngày giờ đăng ở cuối mỗi gạch đầu dòng (VD: "(FPT Shop · ${meta.yesterdayVN.slice(0, 5)})" hoặc "(Điện Máy Chợ Lớn · 15/12)") để quản lý kiểm chứng ngay.`,
    "",
    "Hãy biên tập thành **Bản tin Sáng 07:30 — Trọng tâm Đối thủ Cạnh tranh & Thị trường** súc tích, thực chiến, đọc xong trong 2–3 phút theo đúng 5 phần sau (ƯU TIÊN DUNG LƯỢNG LỚN NHẤT CHO MỤC 1 & MỤC 5):",
    "",
    "⚔️ 1. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH (FPT SHOP, ĐIỆN MÁY CHỢ LỚN, CELLPHONES, MEDIAMART, VIETTEL STORE, NGUYỄN KIM...)",
    "- Đây là TRỌNG TÂM SỐ 1: Chọn lọc 6–8 động thái đáng gờm nhất từ các chuỗi đối thủ (FPT Shop / FPT Retail, Điện Máy Chợ Lớn, MediaMart, Nguyễn Kim, Điện Máy HC, CellphoneS, Viettel Store, Hoàng Hà Mobile, Di Động Việt, Phong Vũ, Shopee / TikTok Shop).",
    "- Mỗi ý nêu rõ: **Tên đối thủ → Ngành hàng/sản phẩm đang đánh mạnh → Mức giảm giá / quà tặng / ưu đãi thẻ - trả góp / xả kho / khai trương** (kèm ngày đăng).",
    "- Điểm thêm 1–2 động thái mới nhất của chính ĐMX / Thế Giới Di Động / MWG (nếu có trong nguồn) để quản lý so sánh tương quan.",
    "",
    "📱 2. CÔNG NGHỆ, GIA DỤNG & SẢN PHẨM MỚI NỔI BẬT",
    "- Chọn lọc 3–4 tin mới nhất về smartphone, TV, tủ lạnh, máy giặt, điều hòa, đồ gia dụng thông minh ảnh hưởng trực tiếp sức mua tại siêu thị.",
    "",
    `🌍 3. THỜI SỰ NỔI BẬT (${meta.yesterdayVN.slice(0, 5)} – ${meta.todayVN.slice(0, 5)}) — KINH TẾ, XÃ HỘI & THẾ GIỚI`,
    "- Chọn lọc 3–4 sự kiện vĩ mô, kinh tế, tiêu dùng, thời tiết hoặc tin xã hội nổi bật nhất vừa xảy ra.",
    "",
    "🔥 4. TOP TRENDING & HOT SEARCH VIỆT NAM",
    "- Tóm tắt gọn 4–5 từ khóa Hot Search Google VN (kèm lượng tìm nếu có) và chủ đề đang viral trên MXH.",
    "",
    "🛡️ 5. CHIẾN THUẬT PHẢN ĐÒN & TƯ VẤN TẠI QUẦY CHO ĐỘI NGŨ ĐMX HÔM NAY",
    "- Đưa 3–4 hành động thực chiến **đối ứng trực tiếp các chương trình đối thủ ở Mục 1**:",
    "  + Kịch bản giữ khách & chốt đơn khi khách so giá với FPT Shop / Điện Máy Chợ Lớn / CellphoneS / MediaMart / sàn TMĐT (xoáy vào lợi thế ĐMX: giao lắp siêu tốc tận nhà, bảo hành chính hãng 1 đổi 1, trả chậm 0%, combo bán kèm).",
    "  + 1 ý tưởng bài đăng Facebook / Zalo / TikTok chạy ngay hôm nay để cạnh tranh trực diện nhóm hàng đối thủ đang xả kho/giảm sâu.",
    "  + 1 lưu ý trọng tâm cho Quản lý khi họp đầu ca sáng nay.",
    "",
    "=== NGUỒN TIN ĐỐI THỦ CẠNH TRANH & BÁN LẺ ĐIỆN MÁY (MỚI NHẤT TRƯỚC — ƯU TIÊN SỐ 1) ===",
    fmtList(digest.competitors) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN TIN CÔNG NGHỆ & GIA DỤNG (MỚI NHẤT TRƯỚC) ===",
    fmtList(digest.tech) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN TIN THỜI SỰ, THẾ GIỚI, KINH TẾ, XÃ HỘI (MỚI NHẤT TRƯỚC) ===",
    fmtList(digest.world) || "(Không có dữ liệu)",
    "",
    "=== NGUỒN HOT SEARCH GOOGLE VN & XU HƯỚNG MXH (MỚI NHẤT TRƯỚC) ===",
    fmtList(digest.trends) || "(Không có dữ liệu)",
    "",
    "Yêu cầu định dạng: Tiếng Việt sắc bén, thực chiến cho quản lý bán lẻ, dùng gạch đầu dòng (•), KHÔNG dùng bảng Markdown, độ dài khoảng 600–850 từ.",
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
  return [
    `☀️ BẢN TIN SÁNG 07:30 — NGÀY ${meta.todayVN || ngayVN}`,
    `📅 Tổng hợp theo giờ thực tế: ${meta.nowTimeVN} (Đối thủ 7 ngày gần nhất · Tin nóng ${meta.yesterdayVN} – ${meta.todayVN})`,
    "",
    "⚔️ 1. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH (FPT SHOP, ĐM CHỢ LỚN, CELLPHONES, MEDIAMART...)",
    ...(sec(digest.competitors, 8).length ? sec(digest.competitors, 8) : ["• Đang cập nhật chương trình khuyến mãi & động thái đối thủ bán lẻ."]),
    "",
    "📱 2. CÔNG NGHỆ, GIA DỤNG & SẢN PHẨM MỚI",
    ...(sec(digest.tech, 4).length ? sec(digest.tech, 4) : ["• Đang cập nhật tin công nghệ & điện máy mới nhất."]),
    "",
    "🌍 3. THỜI SỰ NỔI BẬT — KINH TẾ, XÃ HỘI & THẾ GIỚI",
    ...(sec(digest.world, 4).length ? sec(digest.world, 4) : ["• Đang cập nhật điểm tin thời sự nổi bật."]),
    "",
    "🔥 4. TOP TRENDING & HOT SEARCH VIỆT NAM",
    ...(sec(digest.trends, 5, true).length ? sec(digest.trends, 5, true) : ["• Đang cập nhật từ khóa tìm kiếm nổi bật tại Việt Nam."]),
    "",
    "🛡️ 5. CHIẾN THUẬT PHẢN ĐÒN CHO ĐỘI NGŨ ĐMX HÔM NAY",
    "• Phổ biến ngay đầu ca các đợt giảm giá/xả kho của FPT Shop, Điện Máy Chợ Lớn, CellphoneS, MediaMart để nhân viên chủ động tư vấn giá trị giao lắp nhanh, bảo hành tận nhà và trả chậm 0% tại ĐMX.",
    "• Đẩy bài đăng Facebook/Zalo/TikTok đánh trực diện nhóm hàng đối thủ đang chạy khuyến mãi mạnh trong tuần này.",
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
        const digest = await fetchLiveMorningDigestOnVps();
        const meta = digest.dateMeta || getVietnamDateMeta(Date.now());
        const displayNgayVN = meta.todayVN || ngayVN;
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
            const stampLine = `📅 Tổng hợp theo giờ thực tế: ${meta.nowTimeVN} (Đối thủ 7 ngày gần nhất · Tin nóng ${meta.yesterdayVN} – ${meta.todayVN})`;
            noiDung = aiRes.text.includes("Tổng hợp theo giờ thực tế:")
              ? aiRes.text
              : `${stampLine}\n\n${aiRes.text}`;
            nguon = `VPS Gemini (${aiRes.model})`;
          }
        }

        if (!noiDung) {
          noiDung = buildMorningDigestFallback(displayNgayVN, digest);
        }

        const tieuDe = `☀️ Bản tin Sáng 07:30 — ${displayNgayVN}`;
        const tomTat = extractBriefPreview(
          noiDung,
          `Theo dõi đối thủ FPT Shop, Điện Máy Chợ Lớn, CellphoneS, MediaMart, Công nghệ ĐMX & Hot Trend ngày ${displayNgayVN}.`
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
            maxOutputTokens: 2800,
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
