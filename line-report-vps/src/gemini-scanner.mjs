// Module quét ảnh báo cáo bằng Gemini Flash trên VPS (chạy ngầm, giữ nguyên chất lượng ảnh gốc,
// tự phân loại từng ảnh qua `loaiAnh`, dùng đúng API key của từng tài khoản và trả kết quả về đúng tài khoản đó).

import {
  vpsClaimScanJob,
  vpsCompleteScanJob,
  vpsDownloadScanImage,
} from "./api.mjs";

const DEFAULT_MODELS = [
  "gemini-3.6-flash",
  "gemini-3.5-flash-lite",
  "gemini-3.5-flash",
  "gemini-3.7-flash",
  "gemini-3.8-flash",
];

// Cache cặp "key|model" bị 404 trong 24h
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

function buildOrderedModels(preferredModel) {
  const list = [...DEFAULT_MODELS];
  const pref = String(preferredModel || "auto").trim();
  if (pref && pref !== "auto") {
    const idx = list.indexOf(pref);
    if (idx > 0) {
      list.splice(idx, 1);
      list.unshift(pref);
    }
  }
  return list;
}

function buildScanPrompt(cheDo) {
  const tenCheDo = cheDo === "realtime" ? "Realtime" : "Lũy kế";
  return `Bạn là hệ thống OCR chuyên dụng đọc bảng số liệu Điện Máy Xanh (ĐMX). Hãy đọc ảnh được gửi, bỏ qua hoàn toàn chữ chìm watermark nghiêng (ví dụ: "54453", "Dũng Nguyễn Thanh"), giữ nguyên dấu âm, số thập phân và phần trăm. Chế độ hiện tại: ${tenCheDo}.
QUAN TRỌNG VỀ PHÂN LOẠI ẢNH:
Bước 1: Xác định chính xác trường "loaiAnh" thuộc 1 trong 7 giá trị:
  - "doanh_thu": Màn hình Doanh thu hợp nhất / Lưới thẻ KPI doanh thu (DT quy đổi, DT dự kiến, % HT target DT, TT vs TB 3 tháng, TLPVTC lũy kế, bill/khách, trả chậm, quỹ thời gian).
  - "thi_dua": Bảng hoặc lưới thẻ các môn thi đua siêu thị (Ngành hàng, Thực hiện, Target, % HT, % Dự kiến).
  - "doanh_thu_nv": Bảng Doanh thu Nhân viên (5-6 cột: Nhân viên + id, Số lượng, Doanh thu QĐ, DT khoản vay, % Tỉ trọng).
  - "thi_dua_nv": Ma trận Thi đua theo Nhân viên (nhiều cột chương trình) hoặc bảng mở rộng 1 môn thi đua có danh sách nhân viên.
  - "suc_khoe_nv": Phiếu Sức khỏe & Thi đua cá nhân 1 nhân viên (khối Doanh thu 6 mục, Năng suất 3 mục, Thi đua lưới thẻ %).
  - "gio_cong_nv": Bảng Giờ công Nhân viên 3 cột (Nhân viên + id, Giờ công tại ST, Giờ công hỗ trợ ST khác).
  - "hon_hop": Chỉ dùng khi 1 ảnh chứa đồng thời từ 2 loại bảng trên.
Bước 2: CHỈ xuất đúng đối tượng/mảng thuộc "loaiAnh" đó (tuyệt đối KHÔNG tự suy diễn hay điền sang các mục khác).

Trả về ĐÚNG MỘT đối tượng JSON nén 1 dòng (minified, không giải thích):
{"loaiAnh":"","capNhatLuc":"","thongTinDonVi":"","doanhThu":{"doanhThuThuc":0,"targetThuc":0,"duKienThuc":0,"phanTramHTThuc":0,"doanhThuQuyDoi":0,"targetQuyDoi":0,"duKienQuyDoi":0,"phanTramHTQuyDoi":0,"phanTramTraGop":0,"luotKhach":0,"soBill":0,"phanTramPVTC":0,"tangGiamCungKy":0,"coTangGiam":false,"tb3Thang":0,"soNgayDaQua":0,"tongSoNgay":0,"phanTramTienDoThang":0},"nganhHang":[{"ten":"","loai":"DT hoặc SL","thucHien":0,"target":0,"phanTramHT":0,"duKien":0,"phanTramDuKien":0}],"nhanVien":[{"maNV":"","hoTen":"","soLuong":0,"doanhThuQD":0,"dtKhoanVay":0,"phanTramTiTrong":0,"gioCongTaiST":0,"gioCongHoTro":0}],"gioCongNhanVien":[{"maNV":"","hoTen":"","gioCongTaiST":0,"gioCongHoTro":0}],"thiDuaNhanVien":[{"tenNganhHang":"","thucHienNganhGoiY":0,"targetNganhGoiY":0,"danhSach":[{"maNV":"","hoTen":"","thucHien":0,"target":0,"laPhanTram":false}]}],"sucKhoeNhanVien":[{"maNV":"","hoTen":"","doanhThuQD":0,"tbDoanhThuQD":0,"phanTramTarget":0,"tbPhanTramTarget":0,"mucTieuTargetQD":0,"soLuotBill":0,"tbSoLuotBill":0,"phanTramQuyDoi":0,"tbPhanTramQuyDoi":0,"phanTramTraCham":0,"tbPhanTramTraCham":0,"phanTramBanKem":0,"tbPhanTramBanKem":0,"diemThuongERP":0,"tbDiemThuongERP":0,"diemThuongGioCong":0,"tbDiemThuongGioCong":0,"dtqdGioCong":0,"tbDtqdGioCong":0,"thiDua":[{"ten":"","phanTram":0}]}]}

Lưu ý chi tiết:
- Trên màn hình Doanh thu hợp nhất (lưới thẻ KPI): dấu phẩy "," là phân cách hàng nghìn (vd "8,163" = 8163, "16,106" = 16106, "11,481" = 11481, "1,354" = 1354, "12,497" = 12497, "7,784" = 7784) -> xuất JSON number KHÔNG có dấu phẩy hàng nghìn.
- "DT quy đổi" -> doanhThuQuyDoi; "DT dự kiến" -> duKienQuyDoi; "% HT target DT" -> phanTramHTQuyDoi và "target 11,481" -> targetQuyDoi; "TT vs TB 3 tháng" (+4.9% / -3.2%) -> tangGiamCungKy + coTangGiam: true và "TB3T cùng cửa sổ" -> tb3Thang; "TLPVTC lũy kế" -> phanTramPVTC và "1,354 bill / 12,497 khách" -> soBill, luotKhach; "Tỷ trọng trả chậm" -> phanTramTraGop; "Quỹ thời gian: 15/31 ngày (48%)" -> soNgayDaQua, tongSoNgay, phanTramTienDoThang.
- Giữ nguyên văn tên môn thi đua (không tự đổi tên, giữ nguyên số âm, bỏ nhãn DT/SL vào trường "loai"). Đọc đầy đủ mọi dòng từ dòng đầu tiên đến dòng cuối cùng.`;
}

function extractJsonFromGeminiResponse(rawData) {
  const parts = rawData?.candidates?.[0]?.content?.parts;
  if (!Array.isArray(parts)) return null;
  const text = parts
    .map((p) => (typeof p?.text === "string" ? p.text : ""))
    .join("\n")
    .trim();
  if (!text) return null;

  const cleaned = text.replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/i, "").trim();
  try {
    return JSON.parse(cleaned);
  } catch {
    const start = cleaned.indexOf("{");
    const end = cleaned.lastIndexOf("}");
    if (start >= 0 && end > start) {
      try {
        return JSON.parse(cleaned.slice(start, end + 1));
      } catch {
        return null;
      }
    }
    return null;
  }
}

async function callGeminiSingleImage({ buffer, mimeType, cheDo, apiKeys, models }) {
  const base64 = buffer.toString("base64");
  const promptText = buildScanPrompt(cheDo);
  const bodyObj = {
    contents: [
      {
        role: "user",
        parts: [
          { inlineData: { mimeType: mimeType || "image/jpeg", data: base64 } },
          { text: promptText },
        ],
      },
    ],
    generationConfig: {
      temperature: 0,
      responseMimeType: "application/json",
      thinkingConfig: { thinkingLevel: "minimal" },
    },
  };
  const bodyStr = JSON.stringify(bodyObj);

  let lastError = "Không kết nối được Gemini Flash.";
  const pairs = [];
  for (const model of models) {
    for (const key of apiKeys) {
      if (!is404Cached(key, model)) pairs.push({ key, model });
    }
  }
  if (pairs.length === 0) {
    for (const model of models) {
      for (const key of apiKeys) pairs.push({ key, model });
    }
  }

  for (const { key, model } of pairs) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 35_000);
    try {
      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-goog-api-key": key,
          },
          body: bodyStr,
          signal: controller.signal,
        }
      );
      clearTimeout(timer);
      if (res.status === 404) {
        mark404(key, model);
        lastError = `Model ${model} trả 404.`;
        continue;
      }
      if (!res.ok) {
        const errText = await res.text().catch(() => "");
        lastError = `HTTP ${res.status} (${model}): ${errText.slice(0, 180)}`;
        continue;
      }
      const data = await res.json();
      const parsed = extractJsonFromGeminiResponse(data);
      if (parsed && typeof parsed === "object") {
        return { ok: true, parsed, model };
      }
      lastError = `Gemini (${model}) không trả JSON hợp lệ.`;
    } catch (err) {
      clearTimeout(timer);
      lastError = err?.name === "AbortError" ? `Timeout 35s (${model})` : (err?.message || String(err));
    }
  }

  return { ok: false, error: lastError };
}

function filterByLoaiAnh(parsed) {
  if (!parsed || typeof parsed !== "object") return {};
  const loai = String(parsed.loaiAnh || "").trim().toLowerCase();
  const out = {
    loaiAnh: loai,
    capNhatLuc: typeof parsed.capNhatLuc === "string" ? parsed.capNhatLuc : "",
    thongTinDonVi: typeof parsed.thongTinDonVi === "string" ? parsed.thongTinDonVi : "",
  };
  const allow = (target) => !loai || loai === "hon_hop" || loai === target;
  if (allow("doanh_thu") && parsed.doanhThu && typeof parsed.doanhThu === "object") out.doanhThu = parsed.doanhThu;
  if (allow("thi_dua") && Array.isArray(parsed.nganhHang) && parsed.nganhHang.length) out.nganhHang = parsed.nganhHang;
  if (allow("doanh_thu_nv") && Array.isArray(parsed.nhanVien) && parsed.nhanVien.length) out.nhanVien = parsed.nhanVien;
  if (allow("gio_cong_nv") && Array.isArray(parsed.gioCongNhanVien) && parsed.gioCongNhanVien.length) out.gioCongNhanVien = parsed.gioCongNhanVien;
  if (allow("thi_dua_nv") && Array.isArray(parsed.thiDuaNhanVien) && parsed.thiDuaNhanVien.length) out.thiDuaNhanVien = parsed.thiDuaNhanVien;
  if (allow("suc_khoe_nv") && Array.isArray(parsed.sucKhoeNhanVien) && parsed.sucKhoeNhanVien.length) out.sucKhoeNhanVien = parsed.sucKhoeNhanVien;
  return out;
}

function mergeParsedImages(results) {
  const merged = {
    capNhatLuc: "",
    thongTinDonVi: "",
    doanhThu: {},
    nganhHang: [],
    nhanVien: [],
    gioCongNhanVien: [],
    thiDuaNhanVien: [],
    sucKhoeNhanVien: [],
    soAnhDoanhThu: 0,
    soAnhThiDua: 0,
    soAnhDoanhThuNV: 0,
    soAnhGioCongNV: 0,
    soAnhThiDuaNV: 0,
    soAnhSucKhoeNV: 0,
  };

  for (const raw of results) {
    const item = filterByLoaiAnh(raw);
    if (!merged.capNhatLuc && item.capNhatLuc) merged.capNhatLuc = item.capNhatLuc;
    if (!merged.thongTinDonVi && item.thongTinDonVi) merged.thongTinDonVi = item.thongTinDonVi;

    if (item.doanhThu && typeof item.doanhThu === "object") {
      let hasVal = false;
      for (const [k, v] of Object.entries(item.doanhThu)) {
        if (typeof v === "boolean") {
          if (v) { merged.doanhThu[k] = true; hasVal = true; }
        } else {
          const n = Number(v);
          if (Number.isFinite(n) && Math.abs(n) > 0.0001) {
            merged.doanhThu[k] = n;
            hasVal = true;
          }
        }
      }
      if (hasVal) merged.soAnhDoanhThu += 1;
    }

    if (Array.isArray(item.nganhHang) && item.nganhHang.length) {
      merged.nganhHang.push(...item.nganhHang);
      merged.soAnhThiDua += 1;
    }
    if (Array.isArray(item.nhanVien) && item.nhanVien.length) {
      merged.nhanVien.push(...item.nhanVien);
      merged.soAnhDoanhThuNV += 1;
    }
    if (Array.isArray(item.gioCongNhanVien) && item.gioCongNhanVien.length) {
      merged.gioCongNhanVien.push(...item.gioCongNhanVien);
      merged.soAnhGioCongNV += 1;
    }
    if (Array.isArray(item.thiDuaNhanVien) && item.thiDuaNhanVien.length) {
      merged.thiDuaNhanVien.push(...item.thiDuaNhanVien);
      merged.soAnhThiDuaNV += 1;
    }
    if (Array.isArray(item.sucKhoeNhanVien) && item.sucKhoeNhanVien.length) {
      merged.sucKhoeNhanVien.push(...item.sucKhoeNhanVien);
      merged.soAnhSucKhoeNV += 1;
    }
  }

  return merged;
}

function buildSummaryText(merged, totalImages, okImages, cheDo) {
  const tenCheDo = cheDo === "realtime" ? "Realtime" : "Lũy kế";
  const lines = [`VPS đã quét xong ${okImages}/${totalImages} ảnh (${tenCheDo}):`];
  if (merged.soAnhDoanhThu > 0) lines.push(`• Doanh thu (${merged.soAnhDoanhThu} ảnh)`);
  if (merged.soAnhThiDua > 0) lines.push(`• Thi đua (${merged.soAnhThiDua} ảnh): ${merged.nganhHang.length} dòng ngành hàng`);
  if (merged.soAnhDoanhThuNV > 0) lines.push(`• Doanh thu NV (${merged.soAnhDoanhThuNV} ảnh): ${merged.nhanVien.length} dòng NV`);
  if (merged.soAnhThiDuaNV > 0) lines.push(`• Thi đua NV (${merged.soAnhThiDuaNV} ảnh): ${merged.thiDuaNhanVien.length} khối`);
  if (merged.soAnhSucKhoeNV > 0) lines.push(`• Sức khỏe cá nhân (${merged.soAnhSucKhoeNV} ảnh): ${merged.sucKhoeNhanVien.length} phiếu`);
  if (merged.soAnhGioCongNV > 0) lines.push(`• Giờ công NV (${merged.soAnhGioCongNV} ảnh): ${merged.gioCongNhanVien.length} NV`);
  if (lines.length === 1) lines.push("• Chưa nhận diện được bảng số liệu hợp lệ trong ảnh.");
  return lines.join("\n");
}

let isProcessingScanJob = false;

export async function processNextVpsScanJob() {
  if (isProcessingScanJob) return false;
  isProcessingScanJob = true;
  try {
    const job = await vpsClaimScanJob();
    if (!job || !job.id) return false;

    console.log(`VPS_SCAN_JOB_CLAIMED id=${job.id} uid=${job.nguoi_dung_id} images=${job.image_keys.length} cheDo=${job.che_do}`);
    const apiKeys = Array.isArray(job.api_keys) ? job.api_keys.filter(Boolean) : [];
    const imageKeys = Array.isArray(job.image_keys) ? job.image_keys.filter(Boolean) : [];

    if (apiKeys.length === 0) {
      await vpsCompleteScanJob({
        id: job.id,
        status: "error",
        tomTat: "Tài khoản chưa cấu hình Gemini API Key.",
        loi: "Thiếu Gemini API Key của tài khoản.",
      });
      return true;
    }

    if (imageKeys.length === 0) {
      await vpsCompleteScanJob({
        id: job.id,
        status: "error",
        tomTat: "Không có ảnh nào trong phiên quét.",
        loi: "Danh sách ảnh trống.",
      });
      return true;
    }

    const models = buildOrderedModels(job.preferred_model);
    const parsedList = [];
    let lastErr = "";

    // Chạy song song tối đa 3 ảnh một lúc (tránh dính rate-limit 429 khi 1 key)
    const concurrency = Math.min(3, Math.max(1, apiKeys.length));
    let cursor = 0;

    async function worker() {
      while (cursor < imageKeys.length) {
        const myIdx = cursor++;
        const r2Key = imageKeys[myIdx];
        try {
          const { buffer, contentType } = await vpsDownloadScanImage(r2Key);
          const rotatedKeys = apiKeys.length > 1
            ? [...apiKeys.slice(myIdx % apiKeys.length), ...apiKeys.slice(0, myIdx % apiKeys.length)]
            : apiKeys;
          const res = await callGeminiSingleImage({
            buffer,
            mimeType: contentType,
            cheDo: job.che_do,
            apiKeys: rotatedKeys,
            models,
          });
          if (res.ok && res.parsed) {
            parsedList.push(res.parsed);
          } else {
            lastErr = res.error || "Không đọc được ảnh.";
          }
        } catch (err) {
          lastErr = err?.message || String(err);
        }
      }
    }

    await Promise.all(Array.from({ length: concurrency }, () => worker()));

    if (parsedList.length === 0) {
      await vpsCompleteScanJob({
        id: job.id,
        status: "error",
        tomTat: `Quét thất bại 0/${imageKeys.length} ảnh trên VPS.`,
        loi: lastErr || "Gemini Flash không nhận diện được dữ liệu trong ảnh.",
      });
      console.log(`VPS_SCAN_JOB_ERROR id=${job.id} err=${lastErr}`);
      return true;
    }

    const merged = mergeParsedImages(parsedList);
    const tomTat = buildSummaryText(merged, imageKeys.length, parsedList.length, job.che_do);
    await vpsCompleteScanJob({
      id: job.id,
      status: "done",
      tomTat,
      ketQuaJson: JSON.stringify(merged),
      loi: "",
    });
    console.log(`VPS_SCAN_JOB_DONE id=${job.id} ok=${parsedList.length}/${imageKeys.length}`);
    return true;
  } catch (err) {
    console.error("VPS_SCAN_JOB_LOOP_ERROR:", err?.message || err);
    return false;
  } finally {
    isProcessingScanJob = false;
  }
}
