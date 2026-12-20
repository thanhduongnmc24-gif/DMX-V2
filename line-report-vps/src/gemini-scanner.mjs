// Module quét ảnh báo cáo bằng Gemini Flash trên VPS (chuẩn 100% như App iOS DichVuQuetAnhGemini.swift):
// - Tiền xử lý ảnh bằng sharp: xoay đúng hướng EXIF, xóa sạch watermark chữ chìm màu xám trung tính,
//   và cắt bảng ngang siêu rộng (w > h * 11.5) thành 4 dải chồng lấp giống hệt App iOS.
// - Dùng đầy đủ prompt 4 định dạng Thi đua (Bảng ngang, Bảng dọc, Lưới thẻ, Realtime) + Doanh thu hợp nhất
//   (DT thực & DT quy đổi) + Doanh thu NV + Ma trận NV + Sức khỏe 27 điểm + Giờ công NV.
// - Tự thử lại nếu JSON rỗng hoặc thiếu môn so với số "N chương trình" in trên ảnh; parse số linh hoạt (dấu phẩy hàng nghìn, %, dấu âm).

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

let sharpModPromise = null;
async function getSharp() {
  if (!sharpModPromise) {
    sharpModPromise = import("sharp")
      .then((m) => m.default || m)
      .catch(() => null);
  }
  return sharpModPromise;
}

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
  if (pref && pref !== "auto" && !/2\.5|2\.0|1\.5/i.test(pref)) {
    const idx = list.indexOf(pref);
    if (idx > 0) {
      list.splice(idx, 1);
      list.unshift(pref);
    } else if (idx < 0 && /^gemini-/i.test(pref)) {
      list.unshift(pref);
    }
  }
  return list;
}

// ==========================================
// 1. TIỀN XỬ LÝ ẢNH GIỐNG HỆT APP iOS (XÓA WATERMARK + CẮT BẢNG NGANG SIÊU RỘNG)
// ==========================================

/**
 * Xóa sạch watermark chữ chìm màu xám trung tính (độ sáng >= 205 -> 255, <= 35 -> 0, giãn tương phản nhẹ ở vùng chữ đen)
 * trong khi giữ nguyên 100% thẻ màu, badge % và thanh tiến độ (y hệt DichVuDocAnh.xoaWatermarkChuChim trên iOS).
 */
function cleanNeutralWatermarkRgba(rawBuf, channels = 4) {
  const step = Math.max(3, channels);
  for (let i = 0; i + 2 < rawBuf.length; i += step) {
    const r = rawBuf[i];
    const g = rawBuf[i + 1];
    const b = rawBuf[i + 2];
    const mx = r > g ? (r > b ? r : b) : (g > b ? g : b);
    const mn = r < g ? (r < b ? r : b) : (g < b ? g : b);
    if (mx - mn <= 22) {
      const gray = ((r * 299 + g * 587 + b * 114) / 1000) | 0;
      let outV;
      if (gray >= 205) outV = 255;
      else if (gray <= 35) outV = 0;
      else outV = (((gray - 35) * 255) / 170) | 0;
      rawBuf[i] = outV;
      rawBuf[i + 1] = outV;
      rawBuf[i + 2] = outV;
    }
  }
}

export async function preprocessImageLikeAppIOS(buffer, mimeType = "image/jpeg") {
  if (!Buffer.isBuffer(buffer) || buffer.length < 64) {
    return { buffer, mimeType: mimeType || "image/jpeg", preprocessed: false };
  }
  const sharp = await getSharp();
  if (!sharp) {
    return { buffer, mimeType: mimeType || "image/jpeg", preprocessed: false };
  }

  try {
    // 1. Chuẩn hóa xoay EXIF (rất quan trọng cho ảnh chụp từ điện thoại) + nền trắng khi có kênh alpha
    const rotated = sharp(buffer, { failOn: "none" })
      .rotate()
      .flatten({ background: { r: 255, g: 255, b: 255 } });
    const meta = await rotated.metadata();
    const w = Number(meta?.width || 0);
    const h = Number(meta?.height || 0);
    if (w <= 20 || h <= 20) {
      return { buffer, mimeType: mimeType || "image/jpeg", preprocessed: false };
    }

    let workSharp = rotated;
    let jpegQuality = 95;

    // 2. Bảng ngang siêu rộng (w > h * 11.5): cắt thành 4 dải chồng lấp 3% xếp dọc như DichVuQuetAnhGemini.swift
    if (w > h * 11.5) {
      const stripsSpec = [
        [0.0, 0.27],
        [0.24, 0.52],
        [0.49, 0.77],
        [0.74, 1.0],
      ];
      const targetW = Math.min(2200, Math.max(1600, Math.round(w * 0.28)));
      const padY = 20;
      const baseBuf = await rotated.png().toBuffer();
      const composites = [];
      let curY = padY;
      for (const [x0, x1] of stripsSpec) {
        const left = Math.max(0, Math.min(w - 1, Math.round(w * x0)));
        const cropW = Math.max(1, Math.min(w - left, Math.round(w * (x1 - x0))));
        const scale = targetW / cropW;
        const targetH = Math.max(80, Math.round(h * scale));
        const stripBuf = await sharp(baseBuf)
          .extract({ left, top: 0, width: cropW, height: h })
          .resize(targetW, targetH, { fit: "fill" })
          .png()
          .toBuffer();
        composites.push({ input: stripBuf, left: 0, top: curY });
        curY += targetH + padY;
      }
      if (composites.length > 0) {
        const stackedBuf = await sharp({
          create: {
            width: targetW,
            height: curY,
            channels: 3,
            background: { r: 255, g: 255, b: 255 },
          },
        })
          .composite(composites)
          .png()
          .toBuffer();
        workSharp = sharp(stackedBuf);
        jpegQuality = 86;
      }
    }

    // 3. Xóa watermark chữ chìm trung tính (khi <= 6MP để giữ RAM nhẹ và chạy siêu nhanh <120ms)
    const finalMeta = await workSharp.metadata().catch(() => ({ width: w, height: h }));
    const fw = Number(finalMeta?.width || w);
    const fh = Number(finalMeta?.height || h);
    if (fw > 20 && fh > 20 && fw * fh <= 6_000_000) {
      const { data, info } = await workSharp.ensureAlpha().raw().toBuffer({ resolveWithObject: true });
      cleanNeutralWatermarkRgba(data, info.channels || 4);
      const outBuf = await sharp(data, {
        raw: { width: info.width, height: info.height, channels: info.channels || 4 },
      })
        .jpeg({ quality: jpegQuality, chromaSubsampling: "4:4:4" })
        .toBuffer();
      return { buffer: outBuf, mimeType: "image/jpeg", preprocessed: true, width: info.width, height: info.height };
    }

    // Ảnh siêu lớn (> 6MP): vẫn chuẩn hóa về JPEG sắc nét (xử lý được cả HEIC/PNG/WebP) giữ nguyên độ phân giải gốc
    const outBuf = await workSharp.jpeg({ quality: 92 }).toBuffer();
    return { buffer: outBuf, mimeType: "image/jpeg", preprocessed: true, width: fw, height: fh };
  } catch {
    return { buffer, mimeType: mimeType || "image/jpeg", preprocessed: false };
  }
}

// ==========================================
// 2. PROMPT OCR ĐẦY ĐỦ 100% NHƯ APP iOS
// ==========================================

export function buildScanPrompt(cheDo, extraInstruction = "") {
  const tenCheDo = cheDo === "realtime" ? "Realtime" : "Lũy kế";
  const base = `Bạn là hệ thống OCR chuyên dụng đọc bảng số liệu Điện Máy Xanh (ĐMX). Hãy đọc ảnh được gửi, bỏ qua hoàn toàn chữ chìm watermark nghiêng (ví dụ: "54453", "Dũng Nguyễn Thanh"), giữ nguyên dấu âm, số thập phân và phần trăm. Chế độ gợi ý (nếu ảnh không ghi rõ): ${tenCheDo}.
Trả về ĐÚNG MỘT đối tượng JSON nén 1 dòng (minified, không xuống dòng, không thụt lề, không khoảng trắng thừa, không giải thích).
BẮT BUỘC PHÂN LOẠI CHẾ ĐỘ (LŨY KẾ vs REALTIME) VÀ LOẠI ẢNH TRƯỚC KHI ĐỌC:
- Bước 1: Đặt trường "cheDoAnh" bằng đúng 1 trong 2 giá trị DỰA TRÊN CHỮ THỰC TẾ TRONG ẢNH:
  + "realtime": Khi ảnh có BẤT KỲ dấu hiệu nào sau đây: tiêu đề chứa "Realtime" (vd: "BC Thi đua · Tháng 12/2026 · Realtime", "Doanh thu hợp nhất · Nhân viên · Realtime", "số trong ngày"), tab "Realtime" sáng xanh, thanh tiến độ ghi "THỜI GIAN LÀM VIỆC: 08:00 - 22:00", thẻ KPI ghi "DT dự kiến ngày" / "% HT target ngày" / "Target ngày ..." / "TLPVTC hôm nay" / "SSG hôm nay", hoặc bảng thi đua có cột "TARGET NGÀY" và "% HT NGÀY".
  + "luy_ke": Khi ảnh có tiêu đề chứa "Lũy kế" / "lũy kế tới hết ngày", tab "Lũy kế" sáng xanh, thanh "Quỹ thời gian: XX/31 ngày", thẻ KPI ghi "DT dự kiến" / "% HT target DT" / "TLPVTC lũy kế" / "SSG lũy kế", bảng thi đua có cột "TARGET" và "% DỰ KIẾN HOÀN THÀNH", hoặc là ảnh "Ma trận theo Nhân viên" / Giờ công NV / Sức khỏe NV.
- Bước 2: Đặt trường "loaiAnh" bằng đúng 1 trong 7 giá trị: "doanh_thu" (màn hình Doanh thu hợp nhất / lưới thẻ KPI), "thi_dua" (bảng/lưới thẻ các môn thi đua siêu thị), "doanh_thu_nv" (bảng Doanh thu Nhân viên), "thi_dua_nv" (ma trận/bảng Thi đua Nhân viên), "suc_khoe_nv" (phiếu Sức khỏe cá nhân 1 NV), "gio_cong_nv" (bảng Giờ công NV 3 cột), hoặc "hon_hop" (khi 1 ảnh chứa từ 2 loại bảng khác nhau — ví dụ có cả KPI doanh thu lẫn bảng thi đua).
- Bước 3: CHỈ xuất đúng đối tượng/mảng thuộc "loaiAnh" đó (tuyệt đối không suy diễn hay điền sang mục khác), nhưng BÊN TRONG mỗi dòng dữ liệu PHẢI giữ đầy đủ mọi cột và con số (kể cả số 0 như 0.00 và số âm):
{"cheDoAnh":"luy_ke","loaiAnh":"","capNhatLuc":"","thongTinDonVi":"","doanhThu":{"doanhThuThuc":0,"targetThuc":0,"duKienThuc":0,"phanTramHTThuc":0,"doanhThuQuyDoi":0,"targetQuyDoi":0,"duKienQuyDoi":0,"phanTramHTQuyDoi":0,"phanTramTraGop":0,"doanhThuTraGop":0,"luotKhach":0,"soBill":0,"phanTramPVTC":0,"tangGiamCungKy":0,"coTangGiam":false,"tb3Thang":0,"soNgayDaQua":0,"tongSoNgay":0,"phanTramTienDoThang":0},"nganhHang":[{"ten":"","loai":"DT hoặc SL","thucHien":0,"target":0,"phanTramHT":0,"duKien":0,"phanTramDuKien":0}],"nhanVien":[{"maNV":"","hoTen":"","soLuong":0,"doanhThuQD":0,"dtKhoanVay":0,"phanTramTiTrong":0,"gioCongTaiST":0,"gioCongHoTro":0}],"gioCongNhanVien":[{"maNV":"","hoTen":"","gioCongTaiST":0,"gioCongHoTro":0}],"maTranThiDuaNV":{"cot":[""],"tong":[0],"hang":[["maNV","hoTen",[0]]]},"thiDuaNhanVien":[{"tenNganhHang":"","thucHienNganhGoiY":0,"targetNganhGoiY":0,"danhSach":[{"maNV":"","hoTen":"","thucHien":0,"target":0,"laPhanTram":false}]}],"sucKhoeNhanVien":[{"maNV":"","hoTen":"","doanhThuQD":0,"tbDoanhThuQD":0,"phanTramTarget":0,"tbPhanTramTarget":0,"mucTieuTargetQD":0,"soLuotBill":0,"tbSoLuotBill":0,"phanTramQuyDoi":0,"tbPhanTramQuyDoi":0,"phanTramTraCham":0,"tbPhanTramTraCham":0,"phanTramBanKem":0,"tbPhanTramBanKem":0,"diemThuongERP":0,"tbDiemThuongERP":0,"diemThuongGioCong":0,"tbDiemThuongGioCong":0,"dtqdGioCong":0,"tbDtqdGioCong":0,"thiDua":[{"ten":"","phanTram":0}]}]}

Quy tắc bắt buộc khi đọc Màn hình Doanh thu hợp nhất / Lưới thẻ KPI (đối tượng "doanhThu" — hỗ trợ cả Lũy kế và Realtime):
0. Nếu ảnh là màn hình "Doanh thu hợp nhất" dạng lưới thẻ KPI (có các ô: DT quy đổi / DT thực, DT dự kiến / DT dự kiến ngày, % HT target DT / % HT target ngày, TT vs TB 3 tháng, TLPVTC lũy kế / hôm nay, Tỷ trọng trả chậm, Quỹ thời gian / Thời gian làm việc...):
   - LƯU Ý SỐ HÀNG NGHÌN: trên màn hình này dấu phẩy "," là phân cách hàng nghìn (ví dụ "8,163" = 8163, "16,106" = 16106, "11,481" = 11481, "1,354" = 1354, "12,497" = 12497, "1,356" = 1356, "7,784" = 7784). Xuất JSON number thuần KHÔNG có dấu phẩy hàng nghìn!
   - "DT quy đổi" -> "doanhThuQuyDoi" (nếu tab đang chọn "DT thực" thì đưa vào "doanhThuThuc").
   - "DT dự kiến" hoặc "DT dự kiến ngày" -> "duKienQuyDoi" (hoặc "duKienThuc" nếu là DT thực).
   - "% HT target DT" hoặc "% HT target ngày": con số % lớn (vd 140.3% hoặc 8.8%) -> "phanTramHTQuyDoi"; dòng phụ "Dự kiến · target 11,481" hoặc "Target ngày 320" -> "targetQuyDoi": 11481 hoặc 320 (hoặc "targetThuc"/"phanTramHTThuc" nếu là DT thực).
   - "TT vs TB 3 tháng": con số % có dấu +/- (ví dụ +4.9% -> 4.9, -94.5% -> -94.5) -> "tangGiamCungKy" và đặt "coTangGiam": true; dòng phụ "TB3T cùng cửa sổ: 7,784" hoặc "519" -> "tb3Thang".
   - "TLPVTC lũy kế" hoặc "TLPVTC hôm nay": con số % lớn (vd 10.8% hoặc 13.5%) -> "phanTramPVTC"; dòng phụ "1,354 bill / 12,497 khách" hoặc "183 bill / 1,356 khách" -> "soBill", "luotKhach".
   - "Tỷ trọng trả chậm": nếu có số % -> "phanTramTraGop" (nếu là "—" thì 0).
   - Lũy kế "Quỹ thời gian: 15/31 ngày" và "48%" -> "soNgayDaQua": 15, "tongSoNgay": 31, "phanTramTienDoThang": 48; Realtime "THỜI GIAN LÀM VIỆC: 08:00 - 22:00" và "17%" -> "phanTramTienDoThang": 17.
   - "Cập nhật lúc: ..." ở góc trên -> "capNhatLuc".

Quy tắc bắt buộc khi đọc Bảng Thi Đua (mảng "nganhHang"):
1. Hỗ trợ đầy đủ cả 4 định dạng ảnh Thi Đua (Bảng ngang, Bảng dọc, Lưới thẻ, Bảng Realtime):
   - ĐỊNH DẠNG A — BẢNG NGANG LŨY KẾ (Dữ liệu theo Siêu thị · các chương trình xếp ngang):
     + Hai cột đầu bên trái là [ĐƠN VỊ | SỐ CT ĐẠT], tiếp theo là toàn bộ các cột chương trình ngang (nếu ảnh rộng được cắt thành nhiều dải xếp dọc thì đọc lần lượt hết các cột từ dải trên xuống dải dưới, bỏ qua cột bị lặp ở mép nối).
     + Hàng tiêu đề trên của mỗi chương trình có dạng "<Tên môn> (DT)" hoặc "<Tên môn> (SL)" -> tách "DT"/"SL" vào "loai", tên môn vào "ten".
     + Hàng tiêu đề con bên dưới chia làm 2 cột: [THỰC HIỆN | TARGET]. Đọc con số ở dòng siêu thị (hoặc dòng TỔNG) đưa vào "thucHien" và "target", tính "phanTramHT" = (thucHien / target) * 100.
   - ĐỊNH DẠNG B — BẢNG DỌC LŨY KẾ (5 CỘT CÓ THANH TIẾN ĐỘ hoặc 6 CỘT):
     + Gồm [CHƯƠNG TRÌNH | THỰC HIỆN | TARGET | % DỰ KIẾN HOÀN THÀNH | HẠNG VÙNG].
     + Cột 1 (CHƯƠNG TRÌNH): Tách huy hiệu "DT"/"SL" vào "loai", giữ NGUYÊN VĂN tên chương trình sạch (bỏ dấu "+", ngôi sao ⭐) vào "ten".
     + Cột 2 (THỰC HIỆN): Đưa vào "thucHien".
     + Cột 3 (TARGET): Đưa vào "target" (lưu ý dấu phẩy hàng nghìn như 1,089.00 = 1089.00, 2,769.61 = 2769.61).
     + Cột 4 (% DỰ KIẾN HOÀN THÀNH): Con số % nhỏ nằm bên trái phía trên thanh tiến độ là "phanTramHT" (ví dụ 7.9%, 31.2%); con số % lớn in đậm màu đỏ/cam/xanh nằm bên phải thanh tiến độ là "phanTramDuKien" (ví dụ 22.6%, 88.7%, 300%).
     + Cột cuối (HẠNG VÙNG): Bỏ qua.
   - ĐỊNH DẠNG C — LƯỚI THẺ LŨY KẾ / REALTIME (Lưới nhiều cột thẻ — ví dụ "Lưới · 19 chương trình" hoặc "21 chương trình"):
     + Đọc LẦN LƯỢT TẤT CẢ CÁC THẺ từ hàng trên xuống hàng dưới, từ trái sang phải; KIỂM TRA LẠI TỔNG SỐ THẺ TRONG "nganhHang" PHẢI KHỚP ĐÚNG SỐ "X chương trình" GHI TRÊN TIÊU ĐỀ ẢNH (không được bỏ sót bất kỳ thẻ nào kể cả thẻ 0%, thẻ ở mép phải hoặc hàng cuối cùng!).
     + Trong mỗi thẻ: góc trên trái là tên môn (ví dụ "T12 - ..."), góc trên phải là huy hiệu "DT" hoặc "SL"; với Lũy kế con số % lớn ở giữa là "phanTramDuKien", 4 ô số ở nửa dưới gồm "THỰC HIỆN" -> "thucHien", "TARGET" -> "target", "% HT THÁNG" -> "phanTramHT", "DT DỰ KIẾN" / "SL DỰ KIẾN" -> "duKien"; với Realtime con số % lớn là "phanTramHT", "TARGET NGÀY" -> "target", "THỰC HIỆN" -> "thucHien", đặt "phanTramDuKien": 0, "duKien": 0.
   - ĐỊNH DẠNG D — BẢNG THI ĐUA THEO NGÀY / REALTIME (5 CỘT): [CHƯƠNG TRÌNH | THỰC HIỆN | TARGET NGÀY | % HT NGÀY | HẠNG VÙNG] -> đọc chính xác cột THỰC HIỆN vào "thucHien", TARGET NGÀY vào "target", con số phần trăm bên phải thanh tiến độ ở cột % HT NGÀY vào "phanTramHT", đặt "phanTramDuKien": 0 và "duKien": 0. ĐẶC BIỆT CHÚ Ý GIỮ NGUYÊN DẤU ÂM (-) của các số âm ở cả cột THỰC HIỆN và % HT NGÀY (ví dụ: thucHien: -0.94, target: 5.93, phanTramHT: -15.8).
2. Đọc ĐẦY ĐỦ TẤT CẢ các dòng/thẻ môn thi đua từ đầu đến cuối ảnh và GIỮ NGUYÊN VĂN TÊN CHƯƠNG TRÌNH IN TRÊN ẢNH (ví dụ: "T12 - Điện thoại Vivo & Realme", "T12 - CE Samsung", "T12 - Bảo hiểm NCC", "T12 - Sim + VAS", "T12 - Máy giặt, Máy sấy, Máy rửa chén"...). Tuyệt đối KHÔNG tự đổi tên, KHÔNG cắt bớt thương hiệu, KHÔNG gộp hay tách môn; giữ nguyên số âm (như -0.94, -15.8%) và dòng có Thực hiện = 0, Target = 0. Không đưa nhãn DT, SL, CE, ICT, DV hay dấu + vào trong "ten".
3. Với bảng Doanh thu Nhân viên (hỗ trợ cả bảng 6 cột [NHÂN VIÊN / NGÀNH HÀNG BI / NHÓM HÀNG BI | SỐ LƯỢNG | DOANH THU QĐ | DT QĐ KHOẢN VAY | % TỈ TRỌNG | % HIỆU QUẢ TRẢ GÓP] và bảng 5 cột): đọc ĐẦY ĐỦ TẤT CẢ các dòng nhân viên bắt đầu từ DÒNG NHÂN VIÊN ĐẦU TIÊN ngay sát dưới thanh tiêu đề bảng đến dòng cuối cùng của ảnh (tuyệt đối không bỏ sót dòng nhân viên đầu tiên hoặc các nhân viên có 0); trích đúng "maNV" (chỉ giữ số, bỏ tiền tố "id:"), "hoTen", "soLuong", "doanhThuQD", "dtKhoanVay", "phanTramTiTrong" vào mảng "nhanVien".
4. Với bảng Thi đua Nhân viên, hỗ trợ cả 2 mẫu:
   - MẪU 1 — MA TRẬN THEO NHÂN VIÊN ("Ma trận theo Nhân viên", có cột STT, NHÂN VIÊN, hàng TỔNG và nhiều cột chương trình Nhóm DV / Nhóm ICT / Nhóm CE):
     + KIỂU DỌC (mới): BẮT BUỘC xuất vào định dạng gọn "maTranThiDuaNV" (KHÔNG cần lặp vào "thiDuaNhanVien"):
       * "cot": mảng tên tất cả các cột chương trình từ trái sang phải (bỏ sao ⭐ và nhãn "(DT)"/"(SL)" ở cuối tên cột).
       * "tong": mảng số ở hàng TỔNG tương ứng đúng thứ tự từng cột trong "cot" (bỏ dấu phẩy hàng nghìn như 1,385.91 -> 1385.91).
       * "hang": mảng đầy đủ tất cả các hàng nhân viên từ STT 1 đến hết bảng (kể cả hàng 18..24), mỗi hàng dạng ["maNV","hoTen",[v1,v2,...]] với độ dài mảng số BẰNG ĐÚNG số cột trong "cot"; ô là dấu gạch ngang "—" hoặc trống đặt 0, GIỮ NGUYÊN SỐ ÂM (như -5.84, -0.54), tuyệt đối không lệch cột!
     + KIỂU NGANG (cũ): Các hàng là danh sách chương trình thi đua, các cột là từng nhân viên với 2 cột con [THỰC HIỆN | TARGET] -> xuất vào "thiDuaNhanVien".
   - MẪU 2 — BẢNG MỞ RỘNG 1 MÔN THI ĐUA (có các dòng nhân viên kèm "id: <mã NV>" ở cột 1 và cột 2 hiển thị % đóng góp): chỉ trích các hàng có cả tên nhân viên và id vào mảng "thiDuaNhanVien", đặt "laPhanTram": true, "thucHien" là con số phần trăm, kèm "thucHienNganhGoiY" và "targetNganhGoiY".
5. Nếu ảnh là PHIẾU SỨC KHỎE & THI ĐUA CÁ NHÂN NHÂN VIÊN 27 ĐIỂM (có tên nhân viên, mã NV 6 số, khối DOANH THU 6 mục, khối NĂNG SUẤT 3 mục, khối THI ĐUA gồm lưới thẻ % các môn): trả đầy đủ vào "sucKhoeNhanVien" (ví dụ: [{"maNV":"293044","hoTen":"Võ Ngọc Vĩ","doanhThuQD":97.1,"tbDoanhThuQD":228.7,"phanTramTarget":46,"tbPhanTramTarget":108,"mucTieuTargetQD":703.7,"soLuotBill":33,"tbSoLuotBill":35,"phanTramQuyDoi":64,"tbPhanTramQuyDoi":43,"phanTramTraCham":45,"tbPhanTramTraCham":53,"phanTramBanKem":100,"tbPhanTramBanKem":61,"diemThuongERP":1254937,"tbDiemThuongERP":1496937,"diemThuongGioCong":17317,"tbDiemThuongGioCong":20855,"dtqdGioCong":1.34,"tbDtqdGioCong":3.20,"thiDua":[{"ten":"Phụ kiện công nghệ","phanTram":107}]}]; các môn ở phần "Chưa có số liệu" đặt phanTram: 0).
6. Nếu ảnh là BẢNG GIỜ CÔNG NHÂN VIÊN 3 CỘT [NHÂN VIÊN | GIỜ CÔNG TẠI ST LÀM VIỆC | GIỜ CÔNG HỖ TRỢ ST KHÁC] (cột 1 có Tên nhân viên, dòng "id: <mã NV>" và dòng "ST làm việc: <mã ST>"): đọc đầy đủ tất cả các dòng nhân viên từ đầu bảng đến cuối bảng vào mảng "gioCongNhanVien": [{"maNV":"285688","hoTen":"Lê Tuấn","gioCongTaiST":190.7,"gioCongHoTro":14.0}].`;
  return extraInstruction ? `${base}\n\nLƯU Ý BỔ SUNG QUAN TRỌNG: ${extraInstruction}` : base;
}

// ==========================================
// 3. PARSE JSON, SỐ LIỆU & CHUẨN HÓA GIỐNG APP iOS
// ==========================================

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

export function parseNumLoose(v) {
  if (typeof v === "number") return Number.isFinite(v) ? v : 0;
  if (typeof v !== "string") return 0;
  let s = v.replace(/[%\s+]/g, "").replace(/[−–—﹣－]/g, "-").trim();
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

function cleanSubjectName(raw) {
  return String(raw || "")
    .replace(/\r?\n/g, " ")
    .replace(/^[★⭐+\-•\s]+/, "")
    .replace(/\s*\((?:DT|SL)\)\s*$/i, "")
    .replace(/\s+/g, " ")
    .trim();
}

function compactSubjectKey(raw) {
  return String(raw || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[đĐ]/g, "D")
    .toUpperCase()
    .replace(/^T\d{1,2}\s*[-–—−]?\s*/, "")
    .replace(/[^A-Z0-9]+/g, "");
}

function cleanMaNV(raw) {
  return String(raw ?? "").replace(/^id:\s*/i, "").replace(/[^0-9A-Za-z]/g, "").trim();
}

function expandMaTranThiDuaNV(maTran) {
  if (!maTran || typeof maTran !== "object") return [];
  const cot = Array.isArray(maTran.cot) ? maTran.cot : [];
  const tong = Array.isArray(maTran.tong) ? maTran.tong : [];
  const hang = Array.isArray(maTran.hang) ? maTran.hang : [];
  if (!cot.length || !hang.length) return [];

  const blocks = [];
  for (let c = 0; c < cot.length; c++) {
    const tenNganhHang = cleanSubjectName(cot[c]);
    if (!tenNganhHang) continue;
    const thucHienNganhGoiY = c < tong.length ? parseNumLoose(tong[c]) : 0;
    const danhSach = [];
    for (const row of hang) {
      if (!Array.isArray(row) || row.length < 3) continue;
      const maNV = cleanMaNV(row[0]);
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

const REVENUE_NUMERIC_KEYS = [
  "doanhThuThuc", "targetThuc", "duKienThuc", "phanTramHTThuc",
  "doanhThuQuyDoi", "targetQuyDoi", "duKienQuyDoi", "phanTramHTQuyDoi",
  "phanTramTraGop", "doanhThuTraGop", "luotKhach", "soBill", "phanTramPVTC",
  "tangGiamCungKy", "tb3Thang", "soNgayDaQua", "tongSoNgay", "phanTramTienDoThang",
];

function sanitizeDoanhThuObj(rawDt) {
  if (!rawDt || typeof rawDt !== "object") return null;
  const out = {};
  let hasAny = false;
  for (const k of REVENUE_NUMERIC_KEYS) {
    if (rawDt[k] === undefined || rawDt[k] === null || rawDt[k] === "") continue;
    const n = parseNumLoose(rawDt[k]);
    if (Math.abs(n) > 0.0001) {
      out[k] = (k === "soNgayDaQua" || k === "tongSoNgay") ? Math.round(n) : n;
      hasAny = true;
    }
  }
  if (rawDt.coTangGiam === true || Math.abs(Number(out.tangGiamCungKy || 0)) > 0.0001) {
    out.coTangGiam = true;
    hasAny = true;
  }
  return hasAny ? out : null;
}

function sanitizeNganhHangList(rawArr, cheDoAnh) {
  if (!Array.isArray(rawArr) || !rawArr.length) return [];
  const byKey = new Map();
  const order = [];
  for (const item of rawArr) {
    if (!item || typeof item !== "object") continue;
    const ten = cleanSubjectName(item.ten || item.tenNganhHang);
    const ck = compactSubjectKey(ten);
    if (!ten || !ck) continue;

    const upTen = ten.toUpperCase();
    const isCardSL = upTen.includes("VPBANK") && upTen.includes("EVO");
    const loai = String(item.loai || item.loaiChiTieu || "DT").toUpperCase().includes("SL") || isCardSL ? "SL" : "DT";

    let th = parseNumLoose(item.thucHien);
    const tg = parseNumLoose(item.target);
    let ht = parseNumLoose(item.phanTramHT);
    if (ht < -0.05 && th > 0) th = -Math.abs(th);
    else if (th < -0.0001 && ht > 0) ht = -Math.abs(ht);
    if (Math.abs(ht) <= 0.0001 && tg > 0 && Math.abs(th) > 0.0001) {
      ht = Math.round((th / tg) * 1000) / 10;
    }

    const rawDb = parseNumLoose(item.phanTramDuKien);
    let dk = parseNumLoose(item.duKien);
    let phanTramDuKien = rawDb;
    if (cheDoAnh === "realtime" || Math.abs(rawDb) <= 0.0001) {
      phanTramDuKien = cheDoAnh === "realtime" ? 0 : ht;
      if (cheDoAnh === "realtime") dk = 0;
    } else if (dk <= 0 && tg > 0) {
      const est = tg * (rawDb / 100);
      dk = loai === "SL" ? Math.round(est) : Math.round(est * 100) / 100;
    }

    const row = {
      ten,
      loai,
      thucHien: th,
      target: tg,
      phanTramHT: ht,
      duKien: dk,
      phanTramDuKien,
    };

    if (!byKey.has(ck)) {
      order.push(ck);
      byKey.set(ck, row);
    } else {
      const prev = byKey.get(ck);
      const merged = { ...prev };
      if (row.ten.length >= prev.ten.length) merged.ten = row.ten;
      merged.loai = row.loai;
      if (Math.abs(row.thucHien) > 0.0001 || (Math.abs(prev.thucHien) <= 0.0001 && row.target > 0)) {
        merged.thucHien = row.thucHien;
      }
      if (row.target > 0) merged.target = row.target;
      if (Math.abs(row.phanTramHT) > 0.0001) merged.phanTramHT = row.phanTramHT;
      if (row.duKien > 0) merged.duKien = row.duKien;
      if (Math.abs(row.phanTramDuKien) > 0.0001) merged.phanTramDuKien = row.phanTramDuKien;
      byKey.set(ck, merged);
    }
  }
  return order.map((k) => byKey.get(k));
}

function sanitizeNhanVienList(rawArr) {
  if (!Array.isArray(rawArr) || !rawArr.length) return [];
  return rawArr
    .map((x) => {
      if (!x || typeof x !== "object") return null;
      const maNV = cleanMaNV(x.maNV);
      const hoTen = String(x.hoTen || "").trim();
      if (!maNV && !hoTen) return null;
      return {
        maNV,
        hoTen,
        soLuong: parseNumLoose(x.soLuong),
        doanhThuQD: parseNumLoose(x.doanhThuQD),
        dtKhoanVay: parseNumLoose(x.dtKhoanVay ?? x.dtQDKhoanVay),
        phanTramTiTrong: parseNumLoose(x.phanTramTiTrong ?? x.phanTramQuyDoi),
        gioCongTaiST: parseNumLoose(x.gioCongTaiST ?? x.gioCong),
        gioCongHoTro: parseNumLoose(x.gioCongHoTro),
      };
    })
    .filter(Boolean);
}

function sanitizeGioCongList(rawArr) {
  if (!Array.isArray(rawArr) || !rawArr.length) return [];
  return rawArr
    .map((x) => {
      if (!x || typeof x !== "object") return null;
      const maNV = cleanMaNV(x.maNV);
      const hoTen = String(x.hoTen || "").trim();
      if (!maNV && !hoTen) return null;
      return {
        maNV,
        hoTen,
        gioCongTaiST: parseNumLoose(x.gioCongTaiST ?? x.gioCong),
        gioCongHoTro: parseNumLoose(x.gioCongHoTro),
      };
    })
    .filter(Boolean);
}

function sanitizeSucKhoeList(rawArr) {
  if (!Array.isArray(rawArr) || !rawArr.length) return [];
  const skNumKeys = [
    "doanhThuQD", "tbDoanhThuQD", "phanTramTarget", "tbPhanTramTarget", "mucTieuTargetQD",
    "soLuotBill", "tbSoLuotBill", "phanTramQuyDoi", "tbPhanTramQuyDoi",
    "phanTramTraCham", "tbPhanTramTraCham", "phanTramBanKem", "tbPhanTramBanKem",
    "diemThuongERP", "tbDiemThuongERP", "diemThuongGioCong", "tbDiemThuongGioCong",
    "dtqdGioCong", "tbDtqdGioCong",
  ];
  return rawArr
    .map((x) => {
      if (!x || typeof x !== "object") return null;
      const maNV = cleanMaNV(x.maNV);
      const hoTen = String(x.hoTen || "").trim();
      if (!maNV && !hoTen) return null;
      const out = { maNV, hoTen };
      for (const k of skNumKeys) {
        out[k] = parseNumLoose(x[k]);
      }
      out.thiDua = Array.isArray(x.thiDua)
        ? x.thiDua
            .map((t) => ({ ten: cleanSubjectName(t?.ten), phanTram: parseNumLoose(t?.phanTram) }))
            .filter((t) => t.ten)
        : [];
      return out;
    })
    .filter(Boolean);
}

function extractDeclaredSubjectCount(parsed) {
  const haystack = `${String(parsed?.thongTinDonVi || "")} ${String(parsed?.capNhatLuc || "")}`;
  const m = /(\d{1,2})\s*chương\s*trình/i.exec(haystack);
  if (!m) return 0;
  const n = Number(m[1]);
  return Number.isFinite(n) && n >= 2 && n <= 45 ? n : 0;
}

function parsedHasData(parsed, fallbackCheDo) {
  const item = filterByLoaiAnh(parsed, fallbackCheDo);
  return Boolean(
    item.doanhThu ||
    (item.nganhHang && item.nganhHang.length) ||
    (item.nhanVien && item.nhanVien.length) ||
    (item.gioCongNhanVien && item.gioCongNhanVien.length) ||
    (item.thiDuaNhanVien && item.thiDuaNhanVien.length) ||
    (item.sucKhoeNhanVien && item.sucKhoeNhanVien.length)
  );
}

async function callGeminiOnce({ base64, mimeType, promptText, key, model, thinkingLevel = "minimal" }) {
  const isGemini3 = /^gemini-3/i.test(model);
  const genCfg = {
    temperature: 0,
    maxOutputTokens: 32768,
    responseMimeType: "application/json",
    ...(isGemini3 && thinkingLevel ? { thinkingConfig: { thinkingLevel } } : {}),
  };
  const bodyObj = {
    contents: [
      {
        role: "user",
        parts: [
          { text: promptText },
          { inlineData: { mimeType: mimeType || "image/jpeg", data: base64 } },
        ],
      },
    ],
    generationConfig: genCfg,
  };

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 45_000);
  try {
    let res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": key,
        },
        body: JSON.stringify(bodyObj),
        signal: controller.signal,
      }
    );
    if (res.status === 400 && genCfg.thinkingConfig) {
      const { thinkingConfig: _tc, ...plainCfg } = genCfg;
      res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-goog-api-key": key,
          },
          body: JSON.stringify({ ...bodyObj, generationConfig: plainCfg }),
          signal: controller.signal,
        }
      );
    }
    return res;
  } finally {
    clearTimeout(timer);
  }
}

async function callGeminiSingleImage({ buffer, mimeType, cheDo, apiKeys, models }) {
  const prep = await preprocessImageLikeAppIOS(buffer, mimeType);
  const base64 = prep.buffer.toString("base64");
  const finalMime = prep.mimeType || "image/jpeg";
  const promptText = buildScanPrompt(cheDo);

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

  for (let pIdx = 0; pIdx < pairs.length; pIdx++) {
    const { key, model } = pairs[pIdx];
    try {
      const res = await callGeminiOnce({
        base64,
        mimeType: finalMime,
        promptText,
        key,
        model,
        thinkingLevel: "minimal",
      });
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
      if (!parsed || typeof parsed !== "object") {
        lastError = `Gemini (${model}) không trả JSON hợp lệ.`;
        continue;
      }
      // Giống App iOS (DichVuQuetAnhGemini.swift:716): JSON rỗng dữ liệu -> thử tiếp model/key kế tiếp!
      if (!parsedHasData(parsed, cheDo)) {
        lastError = `Gemini (${model}) không tìm thấy bảng số liệu hợp lệ trong ảnh.`;
        continue;
      }

      // Kiểm tra chống thiếu môn: nếu tiêu đề ảnh ghi rõ "N chương trình" (vd "19 chương trình") mà đọc thiếu -> quét bù 1 lần và gộp!
      const declaredCount = extractDeclaredSubjectCount(parsed);
      const scannedCount = Array.isArray(parsed.nganhHang) ? parsed.nganhHang.length : 0;
      if (declaredCount > 0 && scannedCount > 0 && scannedCount < declaredCount) {
        const retryPair = pairs[pIdx + 1] || pairs[pIdx];
        try {
          const retryPrompt = buildScanPrompt(
            cheDo,
            `Tiêu đề ảnh ghi rõ có ĐÚNG ${declaredCount} chương trình, lần đọc trước chỉ thấy ${scannedCount} chương trình. Hãy rà soát kỹ từng hàng/thẻ từ góc trên trái đến góc dưới phải và xuất ĐẦY ĐỦ CẢ ${declaredCount} chương trình (không bỏ sót bất kỳ thẻ 0% hoặc thẻ ở mép ảnh nào)!`
          );
          const retryRes = await callGeminiOnce({
            base64,
            mimeType: finalMime,
            promptText: retryPrompt,
            key: retryPair.key,
            model: retryPair.model,
            thinkingLevel: "low",
          });
          if (retryRes.ok) {
            const retryData = await retryRes.json().catch(() => null);
            const retryParsed = extractJsonFromGeminiResponse(retryData);
            if (retryParsed && Array.isArray(retryParsed.nganhHang) && retryParsed.nganhHang.length > 0) {
              const combined = [...parsed.nganhHang, ...retryParsed.nganhHang];
              parsed.nganhHang = combined;
              if (!sanitizeDoanhThuObj(parsed.doanhThu) && sanitizeDoanhThuObj(retryParsed.doanhThu)) {
                parsed.doanhThu = retryParsed.doanhThu;
              }
            }
          }
        } catch {
          // giữ kết quả lần 1 nếu lượt quét bù bị lỗi mạng
        }
      }

      return { ok: true, parsed, model };
    } catch (err) {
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

export function filterByLoaiAnh(parsed, fallbackCheDo) {
  if (!parsed || typeof parsed !== "object") return {};
  const loai = String(parsed.loaiAnh || "").trim().toLowerCase();
  const cheDoAnh = normalizeCheDoAnh(parsed.cheDoAnh, fallbackCheDo);
  const out = {
    cheDoAnh,
    loaiAnh: loai,
    capNhatLuc: typeof parsed.capNhatLuc === "string" ? parsed.capNhatLuc.trim() : "",
    thongTinDonVi: typeof parsed.thongTinDonVi === "string" ? parsed.thongTinDonVi.trim() : "",
  };

  // Mở rộng ma trận gọn maTranThiDuaNV thành thiDuaNhanVien (ưu tiên maTranThiDuaNV nếu có)
  const expandedMatrix = expandMaTranThiDuaNV(parsed.maTranThiDuaNV);
  const rawThiDuaNV = Array.isArray(parsed.thiDuaNhanVien) ? parsed.thiDuaNhanVien : [];
  const thiDuaNVBlocks = expandedMatrix.length
    ? expandedMatrix
    : rawThiDuaNV
        .map((blk) => {
          const tenNganhHang = cleanSubjectName(blk?.tenNganhHang);
          const danhSach = (Array.isArray(blk?.danhSach) ? blk.danhSach : [])
            .map((nv) => {
              const maNV = cleanMaNV(nv?.maNV);
              const hoTen = String(nv?.hoTen || "").trim();
              if (!maNV && !hoTen) return null;
              return {
                maNV,
                hoTen,
                thucHien: parseNumLoose(nv?.thucHien),
                target: parseNumLoose(nv?.target),
                laPhanTram: Boolean(nv?.laPhanTram || (typeof nv?.thucHien === "string" && nv.thucHien.includes("%"))),
              };
            })
            .filter(Boolean);
          if (!tenNganhHang || !danhSach.length) return null;
          return {
            tenNganhHang,
            thucHienNganhGoiY: parseNumLoose(blk?.thucHienNganhGoiY),
            targetNganhGoiY: parseNumLoose(blk?.targetNganhGoiY),
            danhSach,
          };
        })
        .filter(Boolean);
  const hasThiDuaNV = thiDuaNVBlocks.length > 0;
  const isPureEmployeeType = loai === "doanh_thu_nv" || loai === "thi_dua_nv" || loai === "gio_cong_nv" || loai === "suc_khoe_nv";

  if (hasThiDuaNV) {
    out.thiDuaNhanVien = thiDuaNVBlocks;
  }

  // Chỉ giữ doanhThu khi không phải ảnh thuần nhân viên (và parse bằng parseNumLoose chống mất số có dấu phẩy/%)
  if (!isPureEmployeeType) {
    const cleanDt = sanitizeDoanhThuObj(parsed.doanhThu);
    if (cleanDt) out.doanhThu = cleanDt;
  }

  // Chỉ giữ nganhHang khi có dữ liệu và không bị lẫn từ ảnh ma trận thuần thi_dua_nv
  if (!(loai === "thi_dua_nv" && hasThiDuaNV)) {
    const cleanNH = sanitizeNganhHangList(parsed.nganhHang, cheDoAnh);
    if (cleanNH.length) out.nganhHang = cleanNH;
  }

  const cleanGC = sanitizeGioCongList(parsed.gioCongNhanVien);
  if (cleanGC.length) out.gioCongNhanVien = cleanGC;

  const cleanNV = sanitizeNhanVienList(parsed.nhanVien);
  if (cleanNV.length) {
    // Giống App iOS: nếu bảng nhân viên chỉ chứa giờ công (DT=0, SL=0) -> đưa vào gioCongNhanVien
    const onlyGioCong = cleanNV.every(
      (r) => Math.abs(r.doanhThuQD) < 0.0001 && Math.abs(r.soLuong) < 0.0001 && (r.gioCongTaiST > 0.0001 || r.gioCongHoTro > 0.0001)
    );
    if (onlyGioCong) {
      out.gioCongNhanVien = [...(out.gioCongNhanVien || []), ...cleanNV.map((r) => ({
        maNV: r.maNV,
        hoTen: r.hoTen,
        gioCongTaiST: r.gioCongTaiST,
        gioCongHoTro: r.gioCongHoTro,
      }))];
    } else {
      out.nhanVien = cleanNV;
    }
  }

  const cleanSK = sanitizeSucKhoeList(parsed.sucKhoeNhanVien);
  if (cleanSK.length) {
    out.sucKhoeNhanVien = cleanSK;
    // Giống App iOS (lines 1286-1299): phiếu sức khỏe cá nhân cũng đồng bộ DT QĐ & Bill vào doanhThuNhanVien
    const extraNvFromSk = cleanSK
      .filter((s) => s.doanhThuQD > 0 || s.soLuotBill > 0)
      .map((s) => ({
        maNV: s.maNV,
        hoTen: s.hoTen,
        soLuong: s.soLuotBill,
        doanhThuQD: s.doanhThuQD,
        dtKhoanVay: 0,
        phanTramTiTrong: s.phanTramQuyDoi,
        gioCongTaiST: 0,
        gioCongHoTro: 0,
      }));
    if (extraNvFromSk.length && (!out.nhanVien || !out.nhanVien.length)) {
      out.nhanVien = extraNvFromSk;
    }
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
        const n = parseNumLoose(v);
        if (Math.abs(n) > 0.0001) {
          bucket.doanhThu[k] = (k === "soNgayDaQua" || k === "tongSoNgay") ? Math.round(n) : n;
          hasVal = true;
        }
      }
    }
    if (hasVal) bucket.soAnhDoanhThu += 1;
  }

  if (Array.isArray(item.nganhHang) && item.nganhHang.length) {
    bucket.nganhHang = sanitizeNganhHangList([...bucket.nganhHang, ...item.nganhHang], item.cheDoAnh);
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

export function mergeParsedImages(results, fallbackCheDo = "luy_ke") {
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
