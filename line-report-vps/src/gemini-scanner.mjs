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
  return `Bạn là hệ thống OCR chuyên dụng đọc bảng số liệu Điện Máy Xanh (ĐMX). Hãy đọc ảnh được gửi, bỏ qua hoàn toàn chữ chìm watermark nghiêng (ví dụ: "54453", "Dũng Nguyễn Thanh"), giữ nguyên dấu âm, số thập phân và phần trăm. Chế độ gợi ý (khi ảnh không ghi rõ): ${tenCheDo}.
QUAN TRỌNG VỀ PHÂN LOẠI ẢNH VÀ CHẾ ĐỘ (LŨY KẾ vs REALTIME):
Bước 1: Xác định chính xác trường "cheDoAnh" thuộc 1 trong 2 giá trị DỰA TRÊN CHỮ THỰC TẾ TRONG ẢNH:
  - "realtime": Khi ảnh có BẤT KỲ dấu hiệu nào sau đây:
    + Tiêu đề chứa chữ "Realtime" (vd: "BC Thi đua · Tháng 12/2026 · Realtime", "Doanh thu hợp nhất · Nhân viên · Realtime", "số trong ngày"), HOẶC tab "Realtime" đang được chọn sáng màu xanh.
    + Thanh tiến độ ghi "THỜI GIAN LÀM VIỆC: 08:00 - 22:00".
    + Thẻ KPI ghi "DT dự kiến ngày", "% HT target ngày", "Target ngày ...", "TLPVTC hôm nay", "SSG hôm nay".
    + Bảng thi đua có cột "TARGET NGÀY" và "% HT NGÀY".
  - "luy_ke": Khi ảnh có BẤT KỲ dấu hiệu nào sau đây:
    + Tiêu đề chứa chữ "Lũy kế" (vd: "BC Thi đua · Tháng 12/2026 · Lũy kế", "Doanh thu hợp nhất · Nhân viên · Lũy kế", "lũy kế tới hết ngày"), HOẶC tab "Lũy kế" đang được chọn sáng màu xanh.
    + Thanh tiến độ ghi "Quỹ thời gian: XX/31 ngày".
    + Thẻ KPI ghi "DT dự kiến", "% HT target DT", "TLPVTC lũy kế", "SSG lũy kế".
    + Bảng thi đua có cột "TARGET" và "% DỰ KIẾN HOÀN THÀNH", HOẶC ảnh là "Ma trận theo Nhân viên", Giờ công NV, Sức khỏe NV.
Bước 2: Xác định chính xác trường "loaiAnh" thuộc 1 trong 7 giá trị:
  - "doanh_thu": Màn hình Doanh thu hợp nhất / Lưới thẻ KPI doanh thu (DT quy đổi, DT dự kiến / DT dự kiến ngày, % HT target DT / % HT target ngày, TT vs TB 3 tháng, TLPVTC lũy kế / hôm nay, bill/khách, trả chậm, quỹ thời gian / thời gian làm việc).
  - "thi_dua": Bảng hoặc lưới thẻ các môn thi đua siêu thị (Lũy kế: CHƯƠNG TRÌNH | THỰC HIỆN | TARGET | % DỰ KIẾN HOÀN THÀNH; Realtime: CHƯƠNG TRÌNH | THỰC HIỆN | TARGET NGÀY | % HT NGÀY; không có danh sách nhân viên).
  - "doanh_thu_nv": Bảng Doanh thu Nhân viên (5-6 cột: Nhân viên + mã NV, Số lượng, Doanh thu QĐ, DT khoản vay, % Tỉ trọng — cả Lũy kế lẫn Realtime).
  - "thi_dua_nv": Ma trận Thi đua theo Nhân viên ("Ma trận theo Nhân viên", có cột STT + NHÂN VIÊN + hàng TỔNG + nhiều cột chương trình Nhóm DV/ICT/CE) HOẶC bảng mở rộng 1 môn thi đua có danh sách nhân viên.
  - "suc_khoe_nv": Phiếu Sức khỏe & Thi đua cá nhân 1 nhân viên (khối Doanh thu 6 mục, Năng suất 3 mục, Thi đua lưới thẻ %).
  - "gio_cong_nv": Bảng Giờ công Nhân viên 3 cột (Nhân viên + id, Giờ công tại ST, Giờ công hỗ trợ ST khác).
  - "hon_hop": Chỉ dùng khi 1 ảnh chứa đồng thời từ 2 loại bảng trên.
Bước 3: CHỈ xuất đúng đối tượng/mảng thuộc "loaiAnh" đó (tuyệt đối KHÔNG tự suy diễn hay điền sang các mục khác).

Trả về ĐÚNG MỘT đối tượng JSON nén 1 dòng (minified, không giải thích):
{"cheDoAnh":"luy_ke","loaiAnh":"","capNhatLuc":"","thongTinDonVi":"","doanhThu":{"doanhThuThuc":0,"targetThuc":0,"duKienThuc":0,"phanTramHTThuc":0,"doanhThuQuyDoi":0,"targetQuyDoi":0,"duKienQuyDoi":0,"phanTramHTQuyDoi":0,"phanTramTraGop":0,"luotKhach":0,"soBill":0,"phanTramPVTC":0,"tangGiamCungKy":0,"coTangGiam":false,"tb3Thang":0,"soNgayDaQua":0,"tongSoNgay":0,"phanTramTienDoThang":0},"nganhHang":[{"ten":"","loai":"DT hoặc SL","thucHien":0,"target":0,"phanTramHT":0,"duKien":0,"phanTramDuKien":0}],"nhanVien":[{"maNV":"","hoTen":"","soLuong":0,"doanhThuQD":0,"dtKhoanVay":0,"phanTramTiTrong":0,"gioCongTaiST":0,"gioCongHoTro":0}],"gioCongNhanVien":[{"maNV":"","hoTen":"","gioCongTaiST":0,"gioCongHoTro":0}],"maTranThiDuaNV":{"cot":[""],"tong":[0],"hang":[["maNV","hoTen",[0]]]},"thiDuaNhanVien":[{"tenNganhHang":"","thucHienNganhGoiY":0,"targetNganhGoiY":0,"danhSach":[{"maNV":"","hoTen":"","thucHien":0,"target":0,"laPhanTram":false}]}],"sucKhoeNhanVien":[{"maNV":"","hoTen":"","doanhThuQD":0,"tbDoanhThuQD":0,"phanTramTarget":0,"tbPhanTramTarget":0,"mucTieuTargetQD":0,"soLuotBill":0,"tbSoLuotBill":0,"phanTramQuyDoi":0,"tbPhanTramQuyDoi":0,"phanTramTraCham":0,"tbPhanTramTraCham":0,"phanTramBanKem":0,"tbPhanTramBanKem":0,"diemThuongERP":0,"tbDiemThuongERP":0,"diemThuongGioCong":0,"tbDiemThuongGioCong":0,"dtqdGioCong":0,"tbDtqdGioCong":0,"thiDua":[{"ten":"","phanTram":0}]}]}

Lưu ý chi tiết:
- Màn hình Doanh thu hợp nhất (lưới thẻ KPI — cả Lũy kế lẫn Realtime): dấu phẩy "," là phân cách hàng nghìn (vd "8,163" = 8163, "16,106" = 16106, "11,481" = 11481, "1,354" = 1354, "12,497" = 12497, "1,356" = 1356, "7,784" = 7784) -> xuất JSON number KHÔNG có dấu phẩy hàng nghìn.
  + "DT quy đổi" -> doanhThuQuyDoi; "DT dự kiến" hoặc "DT dự kiến ngày" -> duKienQuyDoi;
  + "% HT target DT" hoặc "% HT target ngày" -> phanTramHTQuyDoi, và dòng phụ "target 11,481" hoặc "Target ngày 320" -> targetQuyDoi;
  + "TT vs TB 3 tháng" (+4.9% / -94.5%) -> tangGiamCungKy + coTangGiam: true và "TB3T cùng cửa sổ" -> tb3Thang;
  + "TLPVTC lũy kế" hoặc "TLPVTC hôm nay" -> phanTramPVTC và "1,354 bill / 12,497 khách" hoặc "183 bill / 1,356 khách" -> soBill, luotKhach;
  + "Tỷ trọng trả chậm" -> phanTramTraGop;
  + Lũy kế "Quỹ thời gian: 15/31 ngày (48%)" -> soNgayDaQua: 15, tongSoNgay: 31, phanTramTienDoThang: 48; Realtime "THỜI GIAN LÀM VIỆC: 08:00 - 22:00 (17%)" -> phanTramTienDoThang: 17.
- Bảng Thi đua siêu thị ("nganhHang"): giữ nguyên văn tên môn (bỏ dấu "+", sao ⭐, tách nhãn DT/SL vào "loai"), đọc ĐỦ TẤT CẢ các dòng kể cả dòng có 0.00 và 0%, giữ nguyên số âm.
  + Nếu là Lũy kế (cột "% DỰ KIẾN HOÀN THÀNH"): số % nhỏ phía trên thanh là "phanTramHT", số % lớn in đậm bên phải là "phanTramDuKien".
  + Nếu là Realtime (cột "TARGET NGÀY" và "% HT NGÀY"): cột TARGET NGÀY -> "target", số % bên phải thanh tiến độ ở cột "% HT NGÀY" -> "phanTramHT", đặt "phanTramDuKien": 0, "duKien": 0.
- Bảng Doanh thu Nhân viên ("nhanVien" — cả Lũy kế lẫn Realtime): đọc ĐỦ từ dòng đầu tiên đến dòng cuối cùng (kể cả nhân viên có 0), tách đúng "maNV" (chỉ giữ số, bỏ "id:") và "hoTen", "soLuong", "doanhThuQD", "dtKhoanVay", "phanTramTiTrong".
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

function normalizeCheDoAnh(rawCheDo, fallbackCheDo) {
  const s = String(rawCheDo || "").trim().toLowerCase();
  if (s === "realtime" || s === "rt" || s.includes("real") || s.includes("ngay") || s.includes("ngày")) return "realtime";
  if (s === "luy_ke" || s === "luyke" || s === "lk" || s.includes("luy") || s.includes("lũy")) return "luy_ke";
  return fallbackCheDo === "realtime" ? "realtime" : "luy_ke";
}

function filterByLoaiAnh(parsed, fallbackCheDo) {
  if (!parsed || typeof parsed !== "object") return {};
  const loai = String(parsed.loaiAnh || "").trim().toLowerCase();
  const cheDoAnh = normalizeCheDoAnh(parsed.cheDoAnh, fallbackCheDo);
  const out = {
    cheDoAnh,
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

function createEmptyBucket() {
  return {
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
}

function bucketHasData(b) {
  return (
    b.soAnhDoanhThu > 0 ||
    b.soAnhThiDua > 0 ||
    b.soAnhDoanhThuNV > 0 ||
    b.soAnhGioCongNV > 0 ||
    b.soAnhThiDuaNV > 0 ||
    b.soAnhSucKhoeNV > 0
  );
}

function appendItemToBucket(bucket, item) {
  if (!bucket.capNhatLuc && item.capNhatLuc) bucket.capNhatLuc = item.capNhatLuc;
  if (!bucket.thongTinDonVi && item.thongTinDonVi) bucket.thongTinDonVi = item.thongTinDonVi;

  if (item.doanhThu && typeof item.doanhThu === "object") {
    let hasVal = false;
    for (const [k, v] of Object.entries(item.doanhThu)) {
      if (typeof v === "boolean") {
        if (v) { bucket.doanhThu[k] = true; hasVal = true; }
      } else {
        const n = Number(v);
        if (Number.isFinite(n) && Math.abs(n) > 0.0001) {
          bucket.doanhThu[k] = n;
          hasVal = true;
        }
      }
    }
    if (hasVal) bucket.soAnhDoanhThu += 1;
  }

  if (Array.isArray(item.nganhHang) && item.nganhHang.length) {
    bucket.nganhHang.push(...item.nganhHang);
    bucket.soAnhThiDua += 1;
  }
  if (Array.isArray(item.nhanVien) && item.nhanVien.length) {
    bucket.nhanVien.push(...item.nhanVien);
    bucket.soAnhDoanhThuNV += 1;
  }
  if (Array.isArray(item.gioCongNhanVien) && item.gioCongNhanVien.length) {
    bucket.gioCongNhanVien.push(...item.gioCongNhanVien);
    bucket.soAnhGioCongNV += 1;
  }
  if (Array.isArray(item.thiDuaNhanVien) && item.thiDuaNhanVien.length) {
    bucket.thiDuaNhanVien.push(...item.thiDuaNhanVien);
    bucket.soAnhThiDuaNV += 1;
  }
  if (Array.isArray(item.sucKhoeNhanVien) && item.sucKhoeNhanVien.length) {
    bucket.sucKhoeNhanVien.push(...item.sucKhoeNhanVien);
    bucket.soAnhSucKhoeNV += 1;
  }
}

function mergeParsedImages(results, fallbackCheDo = "luy_ke") {
  const luyKe = createEmptyBucket();
  const realtime = createEmptyBucket();

  for (const raw of results) {
    const item = filterByLoaiAnh(raw, fallbackCheDo);
    const target = item.cheDoAnh === "realtime" ? realtime : luyKe;
    appendItemToBucket(target, item);
  }

  // Giữ trường top-level tương thích ngược với bản app cũ (ưu tiên nhóm có dữ liệu theo fallbackCheDo)
  const primary = fallbackCheDo === "realtime"
    ? (bucketHasData(realtime) ? realtime : luyKe)
    : (bucketHasData(luyKe) ? luyKe : realtime);

  return {
    ...primary,
    luyKe: bucketHasData(luyKe) ? luyKe : null,
    realtime: bucketHasData(realtime) ? realtime : null,
  };
}

function buildBucketLines(bucket, label) {
  if (!bucket || !bucketHasData(bucket)) return [];
  const out = [`[${label}]`];
  if (bucket.soAnhDoanhThu > 0) out.push(`• Doanh thu (${bucket.soAnhDoanhThu} ảnh)`);
  if (bucket.soAnhThiDua > 0) out.push(`• Thi đua (${bucket.soAnhThiDua} ảnh): ${bucket.nganhHang.length} dòng ngành hàng`);
  if (bucket.soAnhDoanhThuNV > 0) out.push(`• Doanh thu NV (${bucket.soAnhDoanhThuNV} ảnh): ${bucket.nhanVien.length} dòng NV`);
  if (bucket.soAnhThiDuaNV > 0) out.push(`• Thi đua NV (${bucket.soAnhThiDuaNV} ảnh): ${bucket.thiDuaNhanVien.length} khối`);
  if (bucket.soAnhSucKhoeNV > 0) out.push(`• Sức khỏe cá nhân (${bucket.soAnhSucKhoeNV} ảnh): ${bucket.sucKhoeNhanVien.length} phiếu`);
  if (bucket.soAnhGioCongNV > 0) out.push(`• Giờ công NV (${bucket.soAnhGioCongNV} ảnh): ${bucket.gioCongNhanVien.length} NV`);
  return out;
}

function buildSummaryText(merged, totalImages, okImages, cheDo) {
  const lines = [`VPS đã quét xong ${okImages}/${totalImages} ảnh:`];
  const lkLines = buildBucketLines(merged.luyKe, "Lũy kế");
  const rtLines = buildBucketLines(merged.realtime, "Realtime");
  if (lkLines.length) lines.push(...lkLines);
  if (rtLines.length) lines.push(...rtLines);
  if (lines.length === 1) {
    const tenCheDo = cheDo === "realtime" ? "Realtime" : "Lũy kế";
    lines.push(`• Chưa nhận diện được bảng số liệu hợp lệ (${tenCheDo}).`);
  }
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

    const merged = mergeParsedImages(parsedList, job.che_do);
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
