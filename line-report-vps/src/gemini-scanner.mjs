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
  - "thi_dua": Bảng hoặc lưới thẻ các môn thi đua siêu thị (CHƯƠNG TRÌNH | THỰC HIỆN | TARGET | % DỰ KIẾN HOÀN THÀNH, không có danh sách nhân viên).
  - "doanh_thu_nv": Bảng Doanh thu Nhân viên (5-6 cột: Nhân viên + mã NV, Số lượng, Doanh thu QĐ, DT khoản vay, % Tỉ trọng).
  - "thi_dua_nv": Ma trận Thi đua theo Nhân viên ("Ma trận theo Nhân viên", có cột STT + NHÂN VIÊN + hàng TỔNG + nhiều cột chương trình Nhóm DV/ICT/CE) HOẶC bảng mở rộng 1 môn thi đua có danh sách nhân viên.
  - "suc_khoe_nv": Phiếu Sức khỏe & Thi đua cá nhân 1 nhân viên (khối Doanh thu 6 mục, Năng suất 3 mục, Thi đua lưới thẻ %).
  - "gio_cong_nv": Bảng Giờ công Nhân viên 3 cột (Nhân viên + id, Giờ công tại ST, Giờ công hỗ trợ ST khác).
  - "hon_hop": Chỉ dùng khi 1 ảnh chứa đồng thời từ 2 loại bảng trên.
Bước 2: CHỈ xuất đúng đối tượng/mảng thuộc "loaiAnh" đó (tuyệt đối KHÔNG tự suy diễn hay điền sang các mục khác).

Trả về ĐÚNG MỘT đối tượng JSON nén 1 dòng (minified, không giải thích):
{"loaiAnh":"","capNhatLuc":"","thongTinDonVi":"","doanhThu":{"doanhThuThuc":0,"targetThuc":0,"duKienThuc":0,"phanTramHTThuc":0,"doanhThuQuyDoi":0,"targetQuyDoi":0,"duKienQuyDoi":0,"phanTramHTQuyDoi":0,"phanTramTraGop":0,"luotKhach":0,"soBill":0,"phanTramPVTC":0,"tangGiamCungKy":0,"coTangGiam":false,"tb3Thang":0,"soNgayDaQua":0,"tongSoNgay":0,"phanTramTienDoThang":0},"nganhHang":[{"ten":"","loai":"DT hoặc SL","thucHien":0,"target":0,"phanTramHT":0,"duKien":0,"phanTramDuKien":0}],"nhanVien":[{"maNV":"","hoTen":"","soLuong":0,"doanhThuQD":0,"dtKhoanVay":0,"phanTramTiTrong":0,"gioCongTaiST":0,"gioCongHoTro":0}],"gioCongNhanVien":[{"maNV":"","hoTen":"","gioCongTaiST":0,"gioCongHoTro":0}],"maTranThiDuaNV":{"cot":[""],"tong":[0],"hang":[["maNV","hoTen",[0]]]},"thiDuaNhanVien":[{"tenNganhHang":"","thucHienNganhGoiY":0,"targetNganhGoiY":0,"danhSach":[{"maNV":"","hoTen":"","thucHien":0,"target":0,"laPhanTram":false}]}],"sucKhoeNhanVien":[{"maNV":"","hoTen":"","doanhThuQD":0,"tbDoanhThuQD":0,"phanTramTarget":0,"tbPhanTramTarget":0,"mucTieuTargetQD":0,"soLuotBill":0,"tbSoLuotBill":0,"phanTramQuyDoi":0,"tbPhanTramQuyDoi":0,"phanTramTraCham":0,"tbPhanTramTraCham":0,"phanTramBanKem":0,"tbPhanTramBanKem":0,"diemThuongERP":0,"tbDiemThuongERP":0,"diemThuongGioCong":0,"tbDiemThuongGioCong":0,"dtqdGioCong":0,"tbDtqdGioCong":0,"thiDua":[{"ten":"","phanTram":0}]}]}

Lưu ý chi tiết:
- Màn hình Doanh thu hợp nhất (lưới thẻ KPI): dấu phẩy "," là phân cách hàng nghìn (vd "8,163" = 8163, "16,106" = 16106, "11,481" = 11481, "1,354" = 1354, "12,497" = 12497, "7,784" = 7784) -> xuất JSON number KHÔNG có dấu phẩy hàng nghìn. "DT quy đổi" -> doanhThuQuyDoi; "DT dự kiến" -> duKienQuyDoi; "% HT target DT" -> phanTramHTQuyDoi và "target 11,481" -> targetQuyDoi; "TT vs TB 3 tháng" (+4.9% / -3.2%) -> tangGiamCungKy + coTangGiam: true và "TB3T cùng cửa sổ" -> tb3Thang; "TLPVTC lũy kế" -> phanTramPVTC và "1,354 bill / 12,497 khách" -> soBill, luotKhach; "Tỷ trọng trả chậm" -> phanTramTraGop; "Quỹ thời gian: 15/31 ngày (48%)" -> soNgayDaQua, tongSoNgay, phanTramTienDoThang.
- Bảng Thi đua siêu thị ("nganhHang"): giữ nguyên văn tên môn (bỏ dấu "+", sao ⭐, tách nhãn DT/SL vào "loai"), đọc đủ tất cả các dòng, giữ nguyên số âm. Cột "% DỰ KIẾN HOÀN THÀNH": số % nhỏ phía trên thanh là "phanTramHT", số % lớn in đậm bên phải là "phanTramDuKien".
- Bảng Doanh thu Nhân viên ("nhanVien"): đọc ĐỦ từ dòng đầu tiên đến dòng cuối cùng, tách đúng "maNV" (chỉ giữ số, bỏ "id:") và "hoTen", "soLuong", "doanhThuQD", "dtKhoanVay", "phanTramTiTrong".
- Ma trận Thi đua theo Nhân viên (có cột STT, NHÂN VIÊN, hàng TỔNG và 4..13 cột chương trình như Nhóm DV / Nhóm ICT / Nhóm CE): BẮT BUỘC dùng định dạng gọn "maTranThiDuaNV" (KHÔNG cần lặp vào "thiDuaNhanVien"):
  + "cot": mảng tên tất cả các cột chương trình từ trái sang phải (bỏ sao ⭐ và nhãn "(DT)"/"(SL)" ở cuối tên cột).
  + "tong": mảng số ở hàng TỔNG tương ứng đúng thứ tự từng cột trong "cot" (bỏ dấu phẩy hàng nghìn như 1,385.91 -> 1385.91).
  + "hang": mảng tất cả các hàng nhân viên từ STT 1 đến hết bảng (kể cả hàng 18..24), mỗi hàng dạng ["maNV","hoTen",[v1,v2,...]] với độ dài mảng số BẰNG ĐÚNG số cột trong "cot"; ô là dấu gạch ngang "—" hoặc trống đặt 0, GIỮ NGUYÊN SỐ ÂM (như -5.84), không lệch cột!
- Nếu là bảng mở rộng 1 môn thi đua có % đóng góp của nhân viên thì mới dùng "thiDuaNhanVien".`;
}

function repairTruncatedJson(raw) {
  const lastBrace = raw.lastIndexOf("}");
  if (lastBrace < 0) return null;
  let s = raw.slice(0, lastBrace + 1);
  let sq = 0;
  let cu = 0;
  let inStr = false;
  let esc = false;
  for (let i = 0; i < s.length; i++) {
    const ch = s[i];
    if (esc) { esc = false; continue; }
    if (ch === "\\") { esc = true; continue; }
    if (ch === "\"") { inStr = !inStr; continue; }
    if (!inStr) {
      if (ch === "[") sq++;
      else if (ch === "]") sq = Math.max(0, sq - 1);
      else if (ch === "{") cu++;
      else if (ch === "}") cu = Math.max(0, cu - 1);
    }
  }
  if (sq > 0) s += "]".repeat(sq);
  if (cu > 0) s += "}".repeat(cu);
  return s;
}

function extractJsonFromGeminiResponse(rawData) {
  const parts = rawData?.candidates?.[0]?.content?.parts;
  if (!Array.isArray(parts)) return null;
  const nonThought = parts.filter((p) => p?.thought !== true);
  const useParts = nonThought.length ? nonThought : parts;
  const text = useParts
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
        const repaired = repairTruncatedJson(cleaned.slice(start));
        if (repaired) {
          try {
            return JSON.parse(repaired);
          } catch {
            return null;
          }
        }
        return null;
      }
    }
    return null;
  }
}

function parseNumLoose(v) {
  if (typeof v === "number") return Number.isFinite(v) ? v : 0;
  if (typeof v !== "string") return 0;
  let s = v.replace(/[%\s]/g, "").replace(/[−–—﹣－]/g, "-").trim();
  if (!s || s === "-") return 0;
  if (s.includes(",") && s.includes(".")) {
    s = s.lastIndexOf(",") > s.lastIndexOf(".")
      ? s.replace(/\./g, "").replace(",", ".")
      : s.replace(/,/g, "");
  } else if (s.includes(",")) {
    s = /^-?\d{1,3}(,\d{3})+$/.test(s) ? s.replace(/,/g, "") : s.replace(",", ".");
  }
  const n = Number(s);
  return Number.isFinite(n) ? n : 0;
}

function expandMaTranThiDuaNV(maTran) {
  if (!maTran || typeof maTran !== "object") return [];
  const cot = Array.isArray(maTran.cot) ? maTran.cot : [];
  const tong = Array.isArray(maTran.tong) ? maTran.tong : [];
  const hang = Array.isArray(maTran.hang) ? maTran.hang : [];
  if (!cot.length || !hang.length) return [];

  const blocks = [];
  for (let c = 0; c < cot.length; c++) {
    const tenNganhHang = String(cot[c] || "").replace(/^[★⭐+\s]+/, "").replace(/\s*\((?:DT|SL)\)\s*$/i, "").trim();
    if (!tenNganhHang) continue;
    const thucHienNganhGoiY = c < tong.length ? parseNumLoose(tong[c]) : 0;
    const danhSach = [];
    for (const row of hang) {
      if (!Array.isArray(row) || row.length < 3) continue;
      const maNV = String(row[0] ?? "").replace(/^id:\s*/i, "").trim();
      const hoTen = String(row[1] ?? "").trim();
      const vals = Array.isArray(row[2]) ? row[2] : [];
      if (!maNV && !hoTen) continue;
      const val = c < vals.length ? parseNumLoose(vals[c]) : 0;
      danhSach.push({
        maNV,
        hoTen,
        thucHien: val,
        target: 0,
        laPhanTram: false,
      });
    }
    if (danhSach.length) {
      blocks.push({
        tenNganhHang,
        thucHienNganhGoiY,
        targetNganhGoiY: 0,
        danhSach,
      });
    }
  }
  return blocks;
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
      maxOutputTokens: 32768,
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
    const timer = setTimeout(() => controller.abort(), 45_000);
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
      lastError = err?.name === "AbortError" ? `Timeout 45s (${model})` : (err?.message || String(err));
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

  // Mở rộng ma trận gọn maTranThiDuaNV thành thiDuaNhanVien (ưu tiên maTranThiDuaNV nếu có)
  const expandedMatrix = expandMaTranThiDuaNV(parsed.maTranThiDuaNV);
  const rawThiDuaNV = Array.isArray(parsed.thiDuaNhanVien) ? parsed.thiDuaNhanVien : [];
  const thiDuaNVBlocks = expandedMatrix.length ? expandedMatrix : rawThiDuaNV;
  const hasThiDuaNV = thiDuaNVBlocks.length > 0;
  const isPureEmployeeType = loai === "doanh_thu_nv" || loai === "thi_dua_nv" || loai === "gio_cong_nv" || loai === "suc_khoe_nv";

  // Không bao giờ bỏ thiDuaNhanVien nếu Gemini trả về đúng cấu trúc ma trận dù lỡ gắn nhầm loaiAnh="thi_dua"
  if (hasThiDuaNV) {
    out.thiDuaNhanVien = thiDuaNVBlocks;
  }
  // Chỉ giữ doanhThu khi không phải ảnh thuần nhân viên
  if (!isPureEmployeeType && parsed.doanhThu && typeof parsed.doanhThu === "object") {
    out.doanhThu = parsed.doanhThu;
  }
  // Chỉ giữ nganhHang khi có dữ liệu và không bị lẫn từ ảnh ma trận thuần thi_dua_nv
  if (Array.isArray(parsed.nganhHang) && parsed.nganhHang.length && !(loai === "thi_dua_nv" && hasThiDuaNV)) {
    out.nganhHang = parsed.nganhHang;
  }
  if (Array.isArray(parsed.nhanVien) && parsed.nhanVien.length) {
    out.nhanVien = parsed.nhanVien;
  }
  if (Array.isArray(parsed.gioCongNhanVien) && parsed.gioCongNhanVien.length) {
    out.gioCongNhanVien = parsed.gioCongNhanVien;
  }
  if (Array.isArray(parsed.sucKhoeNhanVien) && parsed.sucKhoeNhanVien.length) {
    out.sucKhoeNhanVien = parsed.sucKhoeNhanVien;
  }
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
