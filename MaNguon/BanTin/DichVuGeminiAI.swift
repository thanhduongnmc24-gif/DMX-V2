import UIKit

struct HangMucHanhDongAI: Codable {
    var hangMuc: String
    var mucTieuSoLieu: String
    var nguoiPhuTrach: String
    var thoiHan: String
    var mucUuTien: String
}

struct BangChuyenDeAI: Codable {
    var tenSheet: String
    var tieuDeBang: String
    var moTaNgan: String
    var cacCot: [String]
    var cacDong: [[String]]
    var ketLuanChuyenDe: String
}

struct HoSoBaoCaoOfficeAI: Codable {
    var tieuDeBaoCao: String
    var phuDeBaoCao: String
    var yeuCauNguoiDung: String
    var tomTatDieuHanh: String
    var phanTichTheoYeuCau: String
    var keHoachHanhDong: [HangMucHanhDongAI]
    var nhanXetNganhHang: [String: String]
    var nhanXetNhanVien: [String: String]
    var bangChuyenDe: BangChuyenDeAI?

    /// Tự động tổng hợp hồ sơ phân tích chuyên sâu (dùng làm nền tảng dữ liệu thật hoặc khi offline / hết hạn mức API)
    static func taoHoSoChuyenSauTuDuLieu(
        ngay: Date,
        noiDungPhanTich: String,
        yeuCauNguoiDung: String
    ) -> HoSoBaoCaoOfficeAI {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let donVi = dl.thongTinDonVi.isEmpty ? "Siêu thị Điện Máy Xanh" : dl.thongTinDonVi
        let s = KhoDuLieu.dungChung.taoSoLieuBanTin(cho: ngay, khung: KhungBanTin.theoGio())
        let duBao = KhoDuLieu.dungChung.tinhDuBaoQuyDoiTuRealtime(cho: ngay, cheDoDangXem: .luyKe)
        let bcSucKhoe = KhoDuLieu.dungChung.tinhBaoCaoSucKhoeNhanVien(den: ngay, cheDo: .luyKe)
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: .luyKe)

        let yeuCauSach = yeuCauNguoiDung.trimmingCharacters(in: .whitespacesAndNewlines)
        let tieuDe = yeuCauSach.isEmpty
            ? "BÁO CÁO ĐIỀU HÀNH KINH DOANH & THI ĐUA CHI TIẾT — \(donVi.uppercased())"
            : "BÁO CÁO PHÂN TÍCH CHUYÊN SÂU THEO YÊU CẦU — \(donVi.uppercased())"
        let phuDe = "Ngày số liệu: \(ngayStr) • Cập nhật: \(dl.capNhatLuc.isEmpty ? "Mới nhất" : dl.capNhatLuc) • Còn \(s.soNgayConLai) ngày về đích tháng"

        let dsLK = dl.danhSachThiDua.filter { $0.target > 0 }
        let soNganhDat = dsLK.filter { $0.phanTramDuBao >= 100 || $0.phanTramHT >= 100 }.count
        let nganhHutNang = dsLK.filter { $0.phanTramDuBao < 85 && $0.phanTramHT < 85 }
            .sorted { $0.phanTramDuBao < $1.phanTramDuBao }
        let nganhSatDich = dsLK.filter { ($0.phanTramDuBao >= 85 && $0.phanTramDuBao < 100) || ($0.phanTramHT >= 85 && $0.phanTramHT < 100) }
            .sorted { $0.phanTramDuBao > $1.phanTramDuBao }

        let dtLK = dl.doanhThu
        let dtRT = dl.doanhThuRealtime
        let tomTat = [
            "Lũy kế đến \(ngayStr), \(donVi) đạt Doanh thu Thực \(dtLK.doanhThuThuc.chuoiSoGonVN) tr / Target \(dtLK.targetThuc.chuoiSoGonVN) tr, Doanh thu Quy đổi \(dtLK.doanhThuQuyDoi.chuoiSoGonVN) tr / Target \(dtLK.targetQuyDoi.chuoiSoGonVN) tr (Dự kiến hoàn thành \(dtLK.phanTramHTQDDuKienHienThi.chuoiPhanTram), đạt \(soNganhDat)/\(dsLK.count) ngành hàng).",
            "Trong ngày (Realtime), Doanh thu QĐ đạt \(dtRT.doanhThuQuyDoi.chuoiSoGonVN) tr / Target ngày \(dtRT.targetQuyDoi.chuoiSoGonVN) tr (\(dtRT.phanTramHTQDDuKienHienThi.chuoiPhanTram)). Sức khỏe đội ngũ đạt trung bình \(String(format: "%.1f%%", bcSucKhoe.diemTrungBinhDoiNgu)) (\(bcSucKhoe.soNVKhoe) Khỏe • \(bcSucKhoe.soNVTrungBinh) Trung bình • \(bcSucKhoe.soNVYeu) Yếu)."
        ].joined(separator: " ")

        let phanTichYC: String
        if yeuCauSach.isEmpty {
            let tenHut = nganhHutNang.prefix(5).map { "\($0.tenNganhHang) (\($0.phanTramDuBao.chuoiPhanTram))" }.joined(separator: ", ")
            let tenYeu = bcSucKhoe.top5CanhBaoYeu.prefix(5).map { "\($0.nhanVien.hoTen) (\($0.chuoiCanhBaoYeu))" }.joined(separator: ", ")
            phanTichYC = [
                "1. Trọng tâm Ngành hàng: Khai thác tối đa nhóm sát đích (\(nganhSatDich.count) ngành) để kéo tỷ lệ hoàn thành chung; đồng thời chia nhỏ mục tiêu ngày cho nhóm đang hụt sâu: \(tenHut.isEmpty ? "Các ngành đang bám sát tiến độ" : tenHut).",
                "2. Trọng tâm Nhân sự: Kèm cặp trực tiếp nhóm nhân viên cảnh báo sức khỏe yếu liên tục (\(tenYeu.isEmpty ? "Đội ngũ duy trì ổn định" : tenYeu)), giao chỉ tiêu mở điểm tối thiểu 1–2 đơn/ca ở các mặt hàng đang bằng 0.",
                "3. Nhịp độ Realtime: Để cán đích mục tiêu tháng (\(duBao.mucTieuThang.chuoiSoGonVN) tr QĐ), trong \(s.soNgayConLai) ngày còn lại siêu thị cần duy trì bình quân tối thiểu \(max(0, (duBao.mucTieuThang - dtLK.doanhThuQuyDoi) / Double(max(1, s.soNgayConLai))).chuoiSoGonVN) tr QĐ/ngày."
            ].joined(separator: "\n")
        } else {
            let tenHut = nganhHutNang.prefix(4).map { "\($0.tenNganhHang) (thiếu \(max(0, $0.target - $0.thucHien).chuoiSoGonVN))" }.joined(separator: ", ")
            let tenTopNV = dsNV.prefix(3).map { "\($0.nhanVien.hoTen) (\($0.soMonDat)/\($0.tongMonGiao) môn)" }.joined(separator: ", ")
            let tenYeuNV = bcSucKhoe.top5CanhBaoYeu.prefix(3).map { "\($0.nhanVien.hoTen) (\($0.chuoiCanhBaoYeu))" }.joined(separator: ", ")
            phanTichYC = [
                "📌 PHÂN TÍCH TRỌNG TÂM",
                "• Phân tích dữ liệu thực tế: Lũy kế QĐ đạt \(dtLK.doanhThuQuyDoi.chuoiSoGonVN)/\(dtLK.targetQuyDoi.chuoiSoGonVN) tr (\(dtLK.phanTramHTQDDuKienHienThi.chuoiPhanTram)). Với \(s.soNgayConLai) ngày còn lại, định mức cần chạy mỗi ngày là \(max(0, (dtLK.targetQuyDoi - dtLK.doanhThuQuyDoi) / Double(max(1, s.soNgayConLai))).chuoiSoGonVN) tr QĐ/ngày.",
                "• Nhóm ngành trọng điểm cần xử lý ngay: \(tenHut.isEmpty ? "Tất cả ngành đang trong ngưỡng kiểm soát" : tenHut).",
                "• Phân bổ nhân sự thực thi: Nhân sự dẫn đầu làm nòng cốt (\(tenTopNV.isEmpty ? "Đang cập nhật" : tenTopNV)); Quản lý ca kèm sát nhóm cần hỗ trợ (\(tenYeuNV.isEmpty ? "Không có NV yếu kéo dài" : tenYeuNV))."
            ].joined(separator: "\n")
        }

        var mapNganh: [String: String] = [:]
        let ngayCon = Double(max(1, s.soNgayConLai))
        for d in dl.danhSachThiDua {
            let thieu = max(0, d.target - d.thucHien)
            let moiNgay = thieu / ngayCon
            let pt = d.phanTramDuBao > 0 ? d.phanTramDuBao : d.phanTramHT
            if pt >= 100 {
                mapNganh[d.tenNganhHang] = "✅ Đã đạt/vượt tiến độ (\(pt.chuoiPhanTram)). Tiếp tục giữ nhịp bán kèm để bù chéo cho ngành đang thiếu."
            } else if pt >= 85 {
                mapNganh[d.tenNganhHang] = "⚡ Sát đích (\(pt.chuoiPhanTram)), còn thiếu \(thieu.chuoiSoGonVN) \(d.loaiChiTieu.maBang). Cần chốt bình quân \(moiNgay.chuoiSoGonVN)/ngày trong \(s.soNgayConLai) ngày tới."
            } else {
                mapNganh[d.tenNganhHang] = "🔥 Báo động hụt (\(pt.chuoiPhanTram)), thiếu \(thieu.chuoiSoGonVN) \(d.loaiChiTieu.maBang). Phải giao định mức \(moiNgay.chuoiSoGonVN)/ngày và kiểm tra luỹ kế mỗi 2 giờ."
            }
        }

        var mapNV: [String: String] = [:]
        let mapSK = Dictionary(uniqueKeysWithValues: bcSucKhoe.danhSachTatCa.map { ($0.nhanVien.maNV, $0) })
        for (idx, nv) in dsNV.enumerated() {
            let sk = mapSK[nv.nhanVien.maNV]
            let monYeu = nv.cacMonGiao.filter { $0.phanTramHT < 80 }.prefix(3).map(\.tenNganhHang).joined(separator: ", ")
            let mon0 = nv.cacMonGiao.filter { $0.thucHien <= 0 }.count
            if let sk, sk.laCanhBaoTop5 {
                mapNV[nv.nhanVien.maNV] = "🚨 Top \(sk.hangCanhBao ?? 5) cần kèm cặp (\(sk.chuoiCanhBaoYeu)). Đạt \(nv.soMonDat)/\(nv.tongMonGiao) môn, còn \(mon0) môn = 0. Ưu tiên gỡ ngay: \(monYeu.isEmpty ? "các môn trọng tâm" : monYeu)."
            } else if idx < 3 && nv.soMonDat > 0 {
                mapNV[nv.nhanVien.maNV] = "🏆 Top \(idx + 1) xuất sắc (\(nv.soMonDat)/\(nv.tongMonGiao) môn đạt • TB \(nv.phanTramHTTB.chuoiPhanTram)). Phát huy vai trò đầu tàu hỗ trợ đồng đội chốt đơn."
            } else if nv.phanTramHTTB >= 80 {
                mapNV[nv.nhanVien.maNV] = "🟢 Phong độ tốt (\(nv.soMonDat)/\(nv.tongMonGiao) môn đạt). Cần đẩy dứt điểm: \(monYeu.isEmpty ? "các môn sát đích 85-99%" : monYeu)."
            } else {
                mapNV[nv.nhanVien.maNV] = "🟡 Cần bứt tốc (\(nv.soMonDat)/\(nv.tongMonGiao) môn đạt • còn \(mon0) môn = 0). Tập trung mở điểm: \(monYeu.isEmpty ? "ngành hàng chủ lực" : monYeu)."
            }
        }

        var dsHanhDong: [HangMucHanhDongAI] = []
        let thieuQDThang = max(0, dtLK.targetQuyDoi - dtLK.doanhThuQuyDoi)
        dsHanhDong.append(HangMucHanhDongAI(
            hangMuc: "Đảm bảo tiến độ Doanh thu Quy đổi toàn siêu thị",
            mucTieuSoLieu: thieuQDThang > 0
                ? "Bù \(thieuQDThang.chuoiSoGonVN) tr QĐ (chạy tối thiểu \((thieuQDThang / ngayCon).chuoiSoGonVN) tr QĐ/ngày)"
                : "Duy trì vượt đích \(dtLK.phanTramHTQDDuKienHienThi.chuoiPhanTram), tối ưu tỷ lệ QĐ \(dtLK.phanTramQuyDoi.chuoiPhanTram)",
            nguoiPhuTrach: "Quản lý Siêu thị & Trưởng ca",
            thoiHan: "Theo dõi mỗi 2 giờ / Kết ca",
            mucUuTien: "CAO NHẤT"
        ))
        if !nganhSatDich.isEmpty {
            let ten = nganhSatDich.prefix(3).map(\.tenNganhHang).joined(separator: ", ")
            dsHanhDong.append(HangMucHanhDongAI(
                hangMuc: "Chốt dứt điểm \(nganhSatDich.count) ngành hàng sát đích (85%–99%)",
                mucTieuSoLieu: "Đưa \(ten) cán mốc >= 100% dự kiến ngay trong 2 ngày tới",
                nguoiPhuTrach: "Toàn bộ nhân viên tư vấn",
                thoiHan: "Trong ca hôm nay & ngày mai",
                mucUuTien: "CAO"
            ))
        }
        if !nganhHutNang.isEmpty {
            let ten = nganhHutNang.prefix(3).map { "\($0.tenNganhHang) (\($0.phanTramDuBao.chuoiPhanTram))" }.joined(separator: ", ")
            dsHanhDong.append(HangMucHanhDongAI(
                hangMuc: "Cứu các ngành hàng báo động đỏ (< 85%)",
                mucTieuSoLieu: "Tập trung tư vấn kèm & mở điểm cho: \(ten)",
                nguoiPhuTrach: "Nhóm NV dẫn đầu + Quản lý ca",
                thoiHan: "Kiểm tra lúc 12:00 & 18:00",
                mucUuTien: "KHẨN CẤP"
            ))
        }
        if !bcSucKhoe.top5CanhBaoYeu.isEmpty {
            let tenNV = bcSucKhoe.top5CanhBaoYeu.prefix(5).map(\.nhanVien.hoTen).joined(separator: ", ")
            dsHanhDong.append(HangMucHanhDongAI(
                hangMuc: "Kèm cặp 1-1 nhóm 5 Nhân viên yếu nhiều ngày liên tiếp",
                mucTieuSoLieu: "Xoá trắng các môn = 0 cho: \(tenNV)",
                nguoiPhuTrach: "Quản lý ca & NV Top 1-3",
                thoiHan: "Họp đầu ca 10 phút & rà soát cuối ca",
                mucUuTien: "CAO"
            ))
        }
        var dongChuyenDe: [[String]] = []
        let dsUuTien = dl.danhSachThiDua
            .filter { $0.target > 0 }
            .sorted { ($0.phanTramDuBao > 0 ? $0.phanTramDuBao : $0.phanTramHT) < ($1.phanTramDuBao > 0 ? $1.phanTramDuBao : $1.phanTramHT) }
        for (i, d) in dsUuTien.enumerated() {
            let thieu = max(0, d.target - d.thucHien)
            let dinhMucNgay = thieu / ngayCon
            let dsXH = KhoDuLieu.dungChung.danhSachXepHangNhanVien(cho: d, den: ngay, cheDo: .luyKe)
            let nvCanDay = dsXH.reversed().prefix(3).map { "\($0.hoTen) (\($0.thucHien.chuoiSoGonVN)/\($0.targetCaNhan.chuoiSoGonVN))" }.joined(separator: "; ")
            let nvDanDau = dsXH.first.map { "\($0.hoTen) (\($0.phanTramHT.chuoiPhanTram))" } ?? "Đang cập nhật"
            let trangThai: String
            let pt = d.phanTramDuBao > 0 ? d.phanTramDuBao : d.phanTramHT
            if pt >= 100 { trangThai = "🟢 Đạt mục tiêu" }
            else if pt >= 85 { trangThai = "🟡 Sát đích (Đẩy nhẹ)" }
            else { trangThai = "🔴 Hụt sâu (Cần bứt tốc)" }

            dongChuyenDe.append([
                String(i + 1),
                d.tenNganhHang,
                d.loaiChiTieu.maBang,
                d.thucHien.chuoiSoGonVN,
                d.target.chuoiSoGonVN,
                thieu.chuoiSoGonVN,
                pt.chuoiPhanTram,
                dinhMucNgay.chuoiSoGonVN,
                trangThai,
                nvDanDau,
                nvCanDay.isEmpty ? "Chia đều toàn đội" : nvCanDay,
                mapNganh[d.tenNganhHang] ?? ""
            ])
        }

        let bangCD = BangChuyenDeAI(
            tenSheet: "2_ChuyenDe_TheoYeuCau",
            tieuDeBang: "CHUYÊN ĐỀ: PHÂN BỔ MỤC TIÊU BÙ HỤT MỖI NGÀY & GIAO TRÁCH NHIỆM NHÂN SỰ (\(ngayStr))",
            moTaNgan: "Bảng tính chi tiết lượng còn thiếu, định mức cần chạy mỗi ngày trong \(s.soNgayConLai) ngày còn lại và danh sách nhân sự cần kèm cặp theo từng ngành hàng.",
            cacCot: [
                "STT", "Ngành hàng", "ĐVT", "Thực hiện", "Target tháng", "Còn thiếu",
                "% Dự kiến", "Định mức/Ngày còn lại", "Mức độ ưu tiên",
                "NV Dẫn đầu", "NV Cần đẩy mạnh (Thực hiện/Target)", "Giải pháp & Hành động cụ thể"
            ],
            cacDong: dongChuyenDe,
            ketLuanChuyenDe: phanTichYC
        )

        return HoSoBaoCaoOfficeAI(
            tieuDeBaoCao: tieuDe,
            phuDeBaoCao: phuDe,
            yeuCauNguoiDung: yeuCauSach,
            tomTatDieuHanh: tomTat,
            phanTichTheoYeuCau: phanTichYC,
            keHoachHanhDong: dsHanhDong,
            nhanXetNganhHang: mapNganh,
            nhanXetNhanVien: mapNV,
            bangChuyenDe: bangCD
        )
    }
}

// MARK: - Dịch vụ Google Gemini AI (Free-tier Flash model, tích hợp sẵn key mặc định)

final class DichVuGeminiAI {
    static let dungChung = DichVuGeminiAI()

    /// Không nhúng sẵn API Key mặc định vào mã nguồn (người dùng tự nhập Key cá nhân trong Cài đặt).
    static let khoaMacDinh = ""

    /// Ưu tiên Gemini 3.5 / 3.6 Flash ổn định trên Free Tier, dự phòng 3.5 Flash-Lite, 3.7 Flash và 2.5 Flash.
    static let cacModelMienPhi: [(ma: String, ten: String)] = [
        ("gemini-3.5-flash", "Gemini 3.5 Flash"),
        ("gemini-3.6-flash", "Gemini 3.6 Flash"),
        ("gemini-3.5-flash-lite", "Gemini 3.5 Flash-Lite"),
        ("gemini-3.7-flash", "Gemini 3.7 Flash"),
        ("gemini-2.5-flash", "Gemini 2.5 Flash")
    ]

    /// Các gợi ý yêu cầu nhanh để người dùng bấm 1 chạm khi xuất báo cáo / Excel / PowerPoint
    static let cacGoiYYeuCauNhanh: [(nhan: String, noiDung: String)] = [
        ("🎯 Soi ngành hụt & chia chỉ tiêu ngày", "Phân tích sâu các ngành hàng đang dưới 85% dự kiến, tính định mức cần bán mỗi ngày còn lại và chỉ rõ nhân viên nào phải chịu trách nhiệm đẩy từng ngành."),
        ("❤️‍🩹 Kèm cặp Top 5 NV yếu liên tiếp", "Tập trung phân tích Top 5 nhân viên có sức khỏe yếu nhiều ngày liên tục, liệt kê các môn đang bằng 0 của từng bạn và lập kế hoạch kèm cặp 1-1 trong ca."),
        ("📈 Kịch bản bứt tốc về đích tháng", "Đánh giá khả năng hoàn thành Target Doanh thu Quy đổi cuối tháng dựa trên xu hướng Realtime các ngày qua, đề xuất kịch bản bứt tốc khung giờ vàng."),
        ("🏆 Vinh danh Top đầu & đẩy Trả góp", "Tuyên dương các nhân viên và ngành hàng dẫn đầu, đồng thời phân tích giải pháp nâng tỷ lệ Trả góp và Doanh thu Quy đổi toàn siêu thị.")
    ]

    private let khoaLuuYeuCauTuyChinh = "dmx.gemini.yeuCauTuyChinhNguoiDung.v2"

    private init() {}

    /// Yêu cầu tùy chỉnh của người dùng (đồng bộ giữa màn hình Báo cáo AI, mục Xuất ảnh và Menu xuất file)
    var yeuCauTuyChinhHienTai: String {
        get {
            UserDefaults.standard.string(forKey: khoaLuuYeuCauTuyChinh) ?? ""
        }
        set {
            UserDefaults.standard.set(newValue, forKey: khoaLuuYeuCauTuyChinh)
        }
    }

    var apiKeyHienTai: String {
        KhoDuLieu.dungChung.caiDat.geminiApiKeyHieuLuc
    }

    var modelHienTai: String {
        "gemini-3.5-flash"
    }

    /// Kiểm tra API Key trực tiếp với máy chủ Google Gemini (tự động thử model dự phòng miễn phí nếu model đầu bận)
    func kiemTraVaDungThuKey(
        apiKey: String? = nil,
        model: String? = nil,
        hoanTat: @escaping (Result<(modelThanhCong: String, phanHoiMau: String), Error>) -> Void
    ) {
        let key = (apiKey ?? apiKeyHienTai).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            let err = NSError(domain: "GeminiAI", code: 400, userInfo: [NSLocalizedDescriptionKey: "Vui lòng nhập Google Gemini API Key."])
            DispatchQueue.main.async { hoanTat(.failure(err)) }
            return
        }

        let modelUuTien = "gemini-3.5-flash"
        var danhSachThu: [String] = [modelUuTien]
        for m in Self.cacModelMienPhi.map(\.ma) where !danhSachThu.contains(m) {
            danhSachThu.append(m)
        }

        let cauLenhThu = "Bạn là trợ lý phân tích kinh doanh Điện Máy Xanh. Hãy trả lời ngắn gọn 1 câu tiếng Việt xác nhận kết nối API Gemini thành công và sẵn sàng tạo báo cáo."
        goiTiepModel(danhSachModel: danhSachThu, chiSo: 0, apiKey: key, prompt: cauLenhThu) { kq in
            DispatchQueue.main.async {
                switch kq {
                case .success(let ketQua):
                    let modelOK = ketQua.0
                    let text = ketQua.1
                    hoanTat(.success((modelOK, text)))
                case .failure(let loi):
                    hoanTat(.failure(loi))
                }
            }
        }
    }

    /// Thư ký AI Điều hành: tự động tổng hợp Doanh thu (Lũy kế + Realtime), Thi đua ngành hàng,
    /// Đội ngũ nhân sự (Top/Bottom & Sức khỏe) thành bản báo cáo chi tiết 5 phần cho Quản lý siêu thị.
    func taoBaoCaoThuKyDieuHanh(
        ngay: Date,
        hoanTat: @escaping (Result<(noiDung: String, nguon: String), Error>) -> Void
    ) {
        let kho = KhoDuLieu.dungChung
        let caiDat = kho.caiDat
        let dlGoc = kho.duLieu(cho: ngay)
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let tenSieuThiDMX = DichVuDongBo.dungChung.sieuThiDangChon?.tenSieuThi ?? ""
        let donVi = dlGoc.thongTinDonVi.isEmpty ? tenSieuThiDMX : dlGoc.thongTinDonVi
        let tenSieuThi = donVi.isEmpty ? "Siêu thị Điện Máy Xanh" : donVi

        let dtLK = dlGoc.doanhThu.apDungPhanTramTarget(caiDat.phanTramTarget(cho: .luyKe), cheDo: .luyKe)
        let dtRT = dlGoc.doanhThuRealtime.apDungPhanTramTarget(caiDat.phanTramTarget(cho: .realtime), cheDo: .realtime)
        let s = kho.taoSoLieuBanTin(cho: ngay, khung: KhungBanTin.theoGio())

        // Lấy danh sách thi đua Lũy kế (lọc theo môn theo dõi nếu có)
        var dsLK = dlGoc.danhSachThiDua
        if dsLK.isEmpty {
            let thang = String(dlGoc.khoaNgay.prefix(7))
            let lichSu = kho.layBanSaoAnToan().cacNgay
            if let khoaGanNhat = lichSu.keys.filter({ $0.hasPrefix(thang) && $0 <= dlGoc.khoaNgay && lichSu[$0]?.danhSachThiDua.isEmpty == false }).max(),
               let dGanNhat = TienIchNgay.khoa.date(from: khoaGanNhat) {
                dsLK = kho.duLieu(cho: dGanNhat).danhSachThiDua
            }
        }
        let tapTheoDoi = Set(caiDat.khoaMonTheoDoi(cho: .luyKe))
        if !tapTheoDoi.isEmpty {
            dsLK = dsLK.filter { dong in
                let k = KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
                return tapTheoDoi.contains(k)
            }
        }
        let dsCoTarget = dsLK.filter { $0.target > 0.0001 }
        let soMonDat = dsCoTarget.filter { $0.daHoanThanhDuBao }.count
        let ngayCon = max(1, s.soNgayConLai)

        let nhomManh = dsCoTarget
            .filter { $0.phanTramDuBao >= 100 }
            .sorted { $0.phanTramDuBao > $1.phanTramDuBao }
        let nhomSatDich = dsCoTarget
            .filter { $0.phanTramDuBao >= 85 && $0.phanTramDuBao < 100 }
            .sorted { $0.phanTramDuBao > $1.phanTramDuBao }
        let nhomYeu = dsCoTarget
            .filter { $0.phanTramDuBao < 85 }
            .sorted { $0.phanTramDuBao < $1.phanTramDuBao }
        let nhomSao = dsCoTarget.filter { dong in
            let k = KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
            return caiDat.coDanhDauSao(khoa: k)
        }

        let dsNV = kho.tongHopNhanVien(den: ngay, sapXep: .doanhThuQD, cheDo: .luyKe)
        let (soTop, soBottom) = KhoDuLieu.soLuongTopBottom(tongNV: dsNV.count)
        let tgNV = kho.targetDoanhThuMoiNhanVien(cho: ngay, cheDo: .luyKe, soNhanVien: dsNV.isEmpty ? nil : dsNV.count).targetMoiNV
        let bcSK = kho.tinhBaoCaoSucKhoeNhanVien(den: ngay, cheDo: .luyKe)

        let topNV = Array(dsNV.prefix(max(1, soTop)))
        let botNV = dsNV.count > soTop ? Array(dsNV.suffix(min(soBottom, dsNV.count - soTop))) : []

        let banDuPhong = taoBanBaoCaoThuKyNoiBo(
            tenSieuThi: tenSieuThi,
            ngayStr: ngayStr,
            ngayCon: ngayCon,
            dtLK: dtLK,
            dtRT: dtRT,
            soMonDat: soMonDat,
            tongMon: dsCoTarget.count,
            nhomManh: nhomManh,
            nhomSatDich: nhomSatDich,
            nhomYeu: nhomYeu,
            nhomSao: nhomSao,
            dsNV: dsNV,
            topNV: topNV,
            botNV: botNV,
            tgMoiNV: tgNV,
            bcSK: bcSK
        )

        let danhSachKey = caiDat.danhSachGeminiApiKeyHieuLuc
        guard !danhSachKey.isEmpty else {
            DispatchQueue.main.async {
                hoanTat(.success((noiDung: banDuPhong, nguon: "Phân tích nội bộ (chưa nhập Gemini Key)")))
            }
            return
        }

        // Xây dựng gói dữ liệu định lượng chính xác gửi Gemini Flash 3.x
        let dongNhomManh = nhomManh.prefix(6).map {
            "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)): \($0.thucHien.chuoiSoGonVN)/\($0.target.chuoiSoGonVN) (DK \($0.phanTramDuBao.chuoiPhanTram))"
        }.joined(separator: "; ")
        let dongNhomSat = nhomSatDich.prefix(6).map {
            let thieu = max(0, $0.target - $0.thucHien)
            return "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)): \($0.thucHien.chuoiSoGonVN)/\($0.target.chuoiSoGonVN) (DK \($0.phanTramDuBao.chuoiPhanTram), thiếu \(thieu.chuoiSoGonVN))"
        }.joined(separator: "; ")
        let dongNhomYeu = nhomYeu.prefix(8).map {
            let thieu = max(0, $0.target - $0.thucHien)
            let canNgay = thieu / Double(ngayCon)
            return "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)): \($0.thucHien.chuoiSoGonVN)/\($0.target.chuoiSoGonVN) (DK \($0.phanTramDuBao.chuoiPhanTram), thiếu \(thieu.chuoiSoGonVN), cần \(canNgay.chuoiSoGonVN)/ngày)"
        }.joined(separator: "; ")
        let dongNhomSao = nhomSao.prefix(8).map {
            "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)) (DK \($0.phanTramDuBao.chuoiPhanTram))"
        }.joined(separator: "; ")
        let dongTopNV = topNV.enumerated().map { idx, nv in
            let pt = tgNV > 0.0001 ? String(format: "%.1f%%", (nv.doanhThuQD / tgNV) * 100.0) : "--"
            return "#\(idx + 1) \(nv.nhanVien.hoTen) (\(nv.nhanVien.maNV)): \(nv.doanhThuQD.chuoiSoGonVN) tr (\(pt) target), đạt \(nv.soMonDat)/\(nv.tongMonGiao) môn"
        }.joined(separator: "; ")
        let dongBotNV = botNV.enumerated().map { idx, nv in
            let hang = dsNV.count - botNV.count + idx + 1
            let pt = tgNV > 0.0001 ? String(format: "%.1f%%", (nv.doanhThuQD / tgNV) * 100.0) : "--"
            let mon0 = nv.cacMonGiao.filter { $0.thucHien <= 0.0001 }.prefix(4).map(\.tenNganhHang).joined(separator: ", ")
            return "#\(hang) \(nv.nhanVien.hoTen) (\(nv.nhanVien.maNV)): \(nv.doanhThuQD.chuoiSoGonVN) tr (\(pt) target), đạt \(nv.soMonDat)/\(nv.tongMonGiao) môn\(mon0.isEmpty ? "" : ", đang 0 số ở: \(mon0)")"
        }.joined(separator: "; ")
        let dongSKYeu = bcSK.top5CanhBaoYeu.prefix(5).map {
            "\($0.nhanVien.hoTen) (\($0.chuoiCanhBaoYeu), SK \(String(format: "%.0f%%", $0.diemSucKhoe)))"
        }.joined(separator: "; ")

        let prompt = """
        Bạn là **Thư ký Điều hành chuyên nghiệp** báo cáo trực tiếp cho Quản lý siêu thị \(tenSieuThi) (Điện Máy Xanh) vào ngày \(ngayStr).
        Hãy đọc kỹ toàn bộ dữ liệu thực tế dưới đây, KHÔNG bịa bất kỳ con số hay tên nhân viên nào, và viết một **Báo cáo Tổng hợp & Kế hoạch Hành động chi tiết, thực chiến, súc tích, dễ quét nhanh** theo đúng 5 phần sau:

        📊 1. ĐÁNH GIÁ DOANH THU & CHỈ SỐ VẬN HÀNH
        - Đánh giá thẳng thắn tiến độ Doanh thu QĐ, Dự kiến cuối tháng vs Target, % Quy đổi, Trả chậm, Lượt khách/Bill/TLPVTC, Tăng/giảm cùng kỳ vs TB3T, và nhịp Realtime trong ngày. Chỉ rõ đang mạnh ở đâu và hụt ở đâu.

        🏆 2. ĐÁNH GIÁ THI ĐUA NGÀNH HÀNG (ĐIỂM MẠNH & ĐIỂM NGHẼN)
        - Nêu rõ các ngành hàng dẫn đầu cần giữ phong độ.
        - Chỉ đích danh các ngành hàng trọng điểm ⭐ / sát đích (85–99%) cần chốt ngay để tăng số môn đạt.
        - Cảnh báo các ngành hàng bán kém (<85%) kèm số còn thiếu & định mức cần bán mỗi ngày trong \(ngayCon) ngày còn lại.

        👥 3. ĐÁNH GIÁ ĐỘI NGŨ NHÂN VIÊN (TOP & NHÓM CẦN KÈM CẶP)
        - Biểu dương Top dẫn đầu kèm số cụ thể và gợi ý tận dụng làm đầu tàu chia sẻ kinh nghiệm.
        - Chỉ thẳng từng nhân viên nhóm cuối bảng / sức khỏe yếu cần Quản lý kèm 1-1 ngay (nêu rõ số đang thiếu và môn đang bằng 0).

        🎯 4. VIỆC CẦN LÀM NGAY HÔM NAY (ƯU TIÊN SỐ 1)
        - Đề xuất 4–5 hành động cụ thể ngay trong ca (ai phụ trách, đẩy nhóm hàng nào, kịch bản tư vấn trả chậm/bán kèm phụ kiện-bảo hiểm để tăng % quy đổi).

        🚀 5. KẾ HOẠCH PHÁT TRIỂN & VỀ ĐÍCH CUỐI THÁNG
        - Lộ trình hành động \(min(7, ngayCon))–\(ngayCon) ngày tới: mục tiêu doanh thu QĐ/ngày, mục tiêu nâng số môn đạt lên 100%, và cách kéo nhóm Bottom thoát vùng đỏ.

        DỮ LIỆU THỰC TẾ CỦA SIÊU THỊ (\(tenSieuThi) — Ngày \(ngayStr), còn \(ngayCon) ngày cuối tháng):
        - Lũy kế: DT QĐ = \(dtLK.doanhThuQuyDoi.chuoiSoGonVN) tr / Target = \(dtLK.targetQuyDoi.chuoiSoGonVN) tr | Dự kiến cuối tháng = \(dtLK.duKienQuyDoi.chuoiSoGonVN) tr (\(dtLK.phanTramHTQDDuKienHienThi.chuoiPhanTram) Target) | DT Thực = \(dtLK.doanhThuThuc.chuoiSoGonVN) tr | % Quy đổi = \(dtLK.phanTramQuyDoi.chuoiPhanTramVN) | Trả chậm = \(dtLK.phanTramTraGop.chuoiPhanTram) | Khách = \(dtLK.luotKhach.chuoiSoNguyenVN) / Bill = \(dtLK.soBill.chuoiSoNguyenVN) (TLPVTC \(dtLK.phanTramPVTC.chuoiPhanTram)) | Tăng/giảm cùng kỳ = \(dtLK.tangGiamCungKy.chuoiPhanTram) (TB3T: \(dtLK.tb3Thang.chuoiSoGonVN))
        - Realtime hôm nay: DT QĐ = \(dtRT.doanhThuQuyDoi.chuoiSoGonVN) tr / Target ngày = \(dtRT.targetQuyDoi.chuoiSoGonVN) tr (\(dtRT.phanTramHTQuyDoiHienThi(cheDo: .realtime).chuoiPhanTram)) | Trả chậm = \(dtRT.phanTramTraGop.chuoiPhanTram) | Bill/Khách = \(dtRT.soBill.chuoiSoNguyenVN)/\(dtRT.luotKhach.chuoiSoNguyenVN)
        - Thi đua ngành hàng: Đạt \(soMonDat)/\(dsCoTarget.count) môn có target.
        - Ngành hàng trọng tâm ⭐: \(dongNhomSao.isEmpty ? "Chưa gắn sao" : dongNhomSao)
        - Ngành hàng dẫn đầu (>=100%): \(dongNhomManh.isEmpty ? "Chưa có" : dongNhomManh)
        - Ngành hàng sát đích (85–99%): \(dongNhomSat.isEmpty ? "Không có" : dongNhomSat)
        - Ngành hàng hụt sâu (<85%): \(dongNhomYeu.isEmpty ? "Không có" : dongNhomYeu)
        - Đội ngũ nhân sự: Tổng \(dsNV.count) NV (Target TB/NV: \(tgNV.chuoiSoGonVN) tr). Sức khỏe: \(bcSK.soNVKhoe) Khỏe · \(bcSK.soNVTrungBinh) TB · \(bcSK.soNVYeu) Yếu (TB \(String(format: "%.1f%%", bcSK.diemTrungBinhDoiNgu))).
        - Top đầu NV: \(dongTopNV.isEmpty ? "Chưa có dữ liệu" : dongTopNV)
        - Nhóm cuối bảng NV: \(dongBotNV.isEmpty ? "Chưa có dữ liệu" : dongBotNV)
        - Cảnh báo sức khỏe NV yếu: \(dongSKYeu.isEmpty ? "Không có" : dongSKYeu)

        Yêu cầu định dạng: Văn phong chuyên nghiệp như thư ký báo cáo sếp, không dùng bảng Markdown phức tạp, dùng tiêu đề rõ ràng và gạch đầu dòng gọn gàng, độ dài khoảng 450–700 từ.
        """

        let prefModel = CaiDatDMX.chuanHoaModelQuetAnh(caiDat.geminiModel)
        var danhSachModel: [String] = []
        if prefModel != "auto" { danhSachModel.append(prefModel) }
        for m in ["gemini-3.6-flash", "gemini-3.5-flash-lite", "gemini-3.5-flash", "gemini-3.7-flash", "gemini-flash-latest"] where !danhSachModel.contains(m) {
            danhSachModel.append(m)
        }

        func thuKey(chiSoKey: Int) {
            guard chiSoKey < danhSachKey.count else {
                DispatchQueue.main.async {
                    hoanTat(.success((noiDung: banDuPhong, nguon: "Phân tích nội bộ (Gemini đang bận)")))
                }
                return
            }
            let key = danhSachKey[chiSoKey]
            self.goiTiepModel(danhSachModel: danhSachModel, chiSo: 0, apiKey: key, prompt: prompt, maxTokens: 3072) { kq in
                switch kq {
                case .success(let (modelOK, text)):
                    DispatchQueue.main.async {
                        hoanTat(.success((noiDung: text, nguon: "Gemini AI (\(modelOK))")))
                    }
                case .failure:
                    thuKey(chiSoKey: chiSoKey + 1)
                }
            }
        }

        thuKey(chiSoKey: 0)
    }

    private func taoBanBaoCaoThuKyNoiBo(
        tenSieuThi: String,
        ngayStr: String,
        ngayCon: Int,
        dtLK: ThongTinDoanhThu,
        dtRT: ThongTinDoanhThu,
        soMonDat: Int,
        tongMon: Int,
        nhomManh: [DongThiDua],
        nhomSatDich: [DongThiDua],
        nhomYeu: [DongThiDua],
        nhomSao: [DongThiDua],
        dsNV: [TongHopNhanVien],
        topNV: [TongHopNhanVien],
        botNV: [TongHopNhanVien],
        tgMoiNV: Double,
        bcSK: BaoCaoSucKhoeDoiNgu
    ) -> String {
        let thieuQD = max(0, dtLK.targetQuyDoi - dtLK.doanhThuQuyDoi)
        let canMoiNgay = thieuQD / Double(max(1, ngayCon))
        var lines: [String] = [
            "🤖 BÁO CÁO THƯ KÝ ĐIỀU HÀNH — \(tenSieuThi.uppercased()) (\(ngayStr))",
            "",
            "📊 1. ĐÁNH GIÁ DOANH THU & CHỈ SỐ VẬN HÀNH",
            "• Lũy kế QĐ đạt \(dtLK.doanhThuQuyDoi.chuoiSoGonVN) / \(dtLK.targetQuyDoi.chuoiSoGonVN) tr — Dự kiến cuối tháng \(dtLK.duKienQuyDoi.chuoiSoGonVN) tr (\(dtLK.phanTramHTQDDuKienHienThi.chuoiPhanTram) Target).",
            "• % Quy đổi đạt \(dtLK.phanTramQuyDoi.chuoiPhanTramVN) | Trả chậm \(dtLK.phanTramTraGop.chuoiPhanTram) | \(dtLK.soBill.chuoiSoNguyenVN) Bill / \(dtLK.luotKhach.chuoiSoNguyenVN) Khách (TLPVTC \(dtLK.phanTramPVTC.chuoiPhanTram)).",
            dtRT.coDuLieu
                ? "• Nhịp Realtime hôm nay: \(dtRT.doanhThuQuyDoi.chuoiSoGonVN) / \(dtRT.targetQuyDoi.chuoiSoGonVN) tr (\(dtRT.phanTramHTQuyDoiHienThi(cheDo: .realtime).chuoiPhanTram))."
                : "• Chưa có số Realtime trong ngày — cần đẩy mở hàng sớm ngay đầu ca.",
            "",
            "🏆 2. ĐÁNH GIÁ THI ĐUA NGÀNH HÀNG (\(soMonDat)/\(tongMon) MÔN ĐẠT)",
            nhomManh.isEmpty
                ? "• Chưa có nhóm hàng vượt 100% dự kiến."
                : "• Điểm mạnh dẫn đầu: \(nhomManh.prefix(4).map { "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)) (\($0.phanTramDuBao.chuoiPhanTram))" }.joined(separator: ", ")).",
            nhomSatDich.isEmpty
                ? "• Không có nhóm sát đích (85–99%)."
                : "• Sát đích cần chốt ngay: \(nhomSatDich.prefix(4).map { "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)) (\($0.phanTramDuBao.chuoiPhanTram), thiếu \(max(0, $0.target - $0.thucHien).chuoiSoGonVN))" }.joined(separator: ", ")).",
            nhomYeu.isEmpty
                ? "• Không có ngành hàng báo động đỏ (<85%)."
                : "• Điểm nghẽn cần cứu (<85%): \(nhomYeu.prefix(5).map { "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)) (\($0.phanTramDuBao.chuoiPhanTram), cần \((max(0, $0.target - $0.thucHien) / Double(ngayCon)).chuoiSoGonVN)/ngày)" }.joined(separator: ", ")).",
            "",
            "👥 3. ĐÁNH GIÁ ĐỘI NGŨ NHÂN VIÊN (\(dsNV.count) NV · SK TB \(String(format: "%.1f%%", bcSK.diemTrungBinhDoiNgu)))",
            topNV.isEmpty
                ? "• Chưa có bảng doanh thu nhân viên."
                : "• Top dẫn đầu: \(topNV.enumerated().map { "#\($0.offset + 1) \($0.element.nhanVien.hoTen) (\($0.element.doanhThuQD.chuoiSoGonVN) tr)" }.joined(separator: ", ")).",
            botNV.isEmpty
                ? "• Đội ngũ đồng đều."
                : "• Nhóm cuối cần kèm cặp 1-1: \(botNV.map { "\($0.nhanVien.hoTen) (\($0.doanhThuQD.chuoiSoGonVN) tr, \($0.soMonDat)/\($0.tongMonGiao) môn)" }.joined(separator: ", ")).",
            "",
            "🎯 4. VIỆC CẦN LÀM NGAY HÔM NAY",
            "• Giao định mức chạy tối thiểu \(canMoiNgay.chuoiSoGonVN) tr QĐ/ngày trong \(ngayCon) ngày còn lại để cán đích Target tháng.",
            nhomSao.isEmpty
                ? "• Ưu tiên kéo các ngành sát đích (85–99%) cán mốc 100% trước để nâng tổng điểm thi đua."
                : "• Bám sát các môn trọng tâm ⭐: \(nhomSao.prefix(4).map { KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang) }.joined(separator: ", ")).",
            "• Kiểm tra kịch bản tư vấn trả chậm & bán kèm Bảo hiểm / Phụ kiện trên 100% đơn hàng để nâng % Quy đổi.",
            "",
            "🚀 5. KẾ HOẠCH PHÁT TRIỂN & VỀ ĐÍCH CUỐI THÁNG",
            "• Ghép cặp Top 1–3 hỗ trợ trực tiếp nhóm cuối bảng gỡ các môn đang 0 số; rà soát tiến độ 2 khung giờ 12:00 và 18:00 mỗi ngày."
        ]
        if tgMoiNV > 0.0001 {
            lines.append("• Target bình quân mỗi nhân viên: \(tgMoiNV.chuoiSoGonVN) tr QĐ — bám sát từng ca để không rơi nhóm Bottom.")
        }
        return lines.joined(separator: "\n")
    }

    /// Gọi Google Gemini AI để phân tích dữ liệu thật của siêu thị và sinh báo cáo theo đúng mẫu ảnh chụp + yêu cầu riêng của người dùng
    func phanTichBaoCao(
        soLieu: SoLieuBanTin,
        giong: GiongVanBanTin,
        nhomTapTrung: Set<String> = [],
        nvTapTrung: Set<String> = [],
        loaiBaoCao: LoaiBaoCaoXuatAnh? = nil,
        yeuCauRieng: String? = nil,
        hoanTat: @escaping (Result<String, Error>) -> Void
    ) {
        let key = apiKeyHienTai
        let modelUuTien = modelHienTai
        var danhSachThu: [String] = [modelUuTien]
        for m in Self.cacModelMienPhi.map(\.ma) where !danhSachThu.contains(m) {
            danhSachThu.append(m)
        }

        let yc = (yeuCauRieng ?? yeuCauTuyChinhHienTai).trimmingCharacters(in: .whitespacesAndNewlines)
        let prompt = taoPromptPhanTich(
            soLieu: soLieu,
            giong: giong,
            nhomTapTrung: nhomTapTrung,
            nvTapTrung: nvTapTrung,
            loaiBaoCao: loaiBaoCao,
            yeuCauRieng: yc
        )

        goiTiepModel(danhSachModel: danhSachThu, chiSo: 0, apiKey: key, prompt: prompt, maxTokens: 8192) { kq in
            DispatchQueue.main.async {
                switch kq {
                case .success(let ketQua):
                    let vanBan = ketQua.1
                    hoanTat(.success(vanBan))
                case .failure(let loi):
                    hoanTat(.failure(loi))
                }
            }
        }
    }

    /// Gọi Google Gemini AI sinh Hồ sơ Báo cáo Office (Excel .xlsx & PowerPoint .pptx) chuyên sâu theo yêu cầu riêng của người dùng
    func taoHoSoBaoCaoOfficeChiTiet(
        ngay: Date,
        noiDungPhanTich: String,
        yeuCauNguoiDung: String,
        hoanTat: @escaping (HoSoBaoCaoOfficeAI, Bool, String) -> Void
    ) {
        let hoSoCoSo = HoSoBaoCaoOfficeAI.taoHoSoChuyenSauTuDuLieu(
            ngay: ngay,
            noiDungPhanTich: noiDungPhanTich,
            yeuCauNguoiDung: yeuCauNguoiDung
        )

        let key = apiKeyHienTai.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            DispatchQueue.main.async {
                hoanTat(hoSoCoSo, false, "Offline")
            }
            return
        }

        let modelUuTien = modelHienTai
        var danhSachThu: [String] = [modelUuTien]
        for m in Self.cacModelMienPhi.map(\.ma) where !danhSachThu.contains(m) {
            danhSachThu.append(m)
        }

        let prompt = taoPromptJSONBaoCaoOffice(
            ngay: ngay,
            hoSoCoSo: hoSoCoSo,
            noiDungPhanTich: noiDungPhanTich,
            yeuCauNguoiDung: yeuCauNguoiDung
        )

        goiTiepModel(
            danhSachModel: danhSachThu,
            chiSo: 0,
            apiKey: key,
            prompt: prompt,
            maxTokens: 8192,
            epKieuJSON: true
        ) { kq in
            DispatchQueue.main.async {
                switch kq {
                case .success(let (modelOK, jsonText)):
                    let hopNhat = Self.gopHoSoTuJSONGemini(jsonText: jsonText, vao: hoSoCoSo)
                    hoanTat(hopNhat, true, modelOK)
                case .failure:
                    hoanTat(hoSoCoSo, false, "Mẫu thông minh")
                }
            }
        }
    }

    private func taoPromptJSONBaoCaoOffice(
        ngay: Date,
        hoSoCoSo: HoSoBaoCaoOfficeAI,
        noiDungPhanTich: String,
        yeuCauNguoiDung: String
    ) -> String {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let donVi = dl.thongTinDonVi.isEmpty ? "Siêu thị ĐMX" : dl.thongTinDonVi
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: .luyKe)
        let bcSK = KhoDuLieu.dungChung.tinhBaoCaoSucKhoeNhanVien(den: ngay, cheDo: .luyKe)

        let tomTatNganh = dl.danhSachThiDua.prefix(25).map { d in
            let thieu = max(0, d.target - d.thucHien)
            return "- \(d.tenNganhHang) (\(d.loaiChiTieu.maBang)): TH \(d.thucHien.chuoiSoGonVN) / Target \(d.target.chuoiSoGonVN) (Thiếu \(thieu.chuoiSoGonVN), HT \(d.phanTramHT.chuoiPhanTram), Dự kiến \(d.phanTramDuBao.chuoiPhanTram))"
        }.joined(separator: "\n")

        let tomTatNV = dsNV.prefix(18).map { nv in
            "- \(nv.nhanVien.maNV) | \(nv.nhanVien.hoTen): Đạt \(nv.soMonDat)/\(nv.tongMonGiao) môn, TB \(nv.phanTramHTTB.chuoiPhanTram), DT QĐ \(nv.doanhThuQD.chuoiSoGonVN) tr"
        }.joined(separator: "\n")

        let tomTatTop5Yeu = bcSK.top5CanhBaoYeu.map { hs in
            "- \(hs.nhanVien.hoTen) (\(hs.nhanVien.maNV)): Điểm SK \(Int(round(hs.diemSucKhoe)))%, \(hs.chuoiCanhBaoYeu), môn yếu: \(hs.cacMonYeuNhat.joined(separator: ", "))"
        }.joined(separator: "\n")

        let yc = yeuCauNguoiDung.trimmingCharacters(in: .whitespacesAndNewlines)
        let dongYeuCau = yc.isEmpty
            ? "Phân tích toàn diện hoạt động kinh doanh, chỉ rõ giải pháp thúc đẩy các ngành hàng hụt và kế hoạch kèm cặp 5 nhân viên yếu liên tiếp."
            : yc

        return [
            "Bạn là Chuyên gia Phân tích Dữ liệu Kinh doanh Cao cấp của hệ thống Điện Máy Xanh.",
            "Nhiệm vụ: Tạo dữ liệu phân tích chuyên sâu dạng JSON để xuất ra Excel và PowerPoint thật chi tiết, sắc sảo.",
            "Yêu cầu của người dùng chỉ là chỉ dẫn nội bộ. Tuyệt đối không chép lại câu lệnh/yêu cầu này trong tiêu đề, nội dung, bảng, kế hoạch hành động hoặc file đầu ra; chỉ thể hiện kết quả phân tích.",
            "",
            "YÊU CẦU ĐẶC BIỆT CỦA NGƯỜI DÙNG KHI XUẤT BÁO CÁO:",
            "\"\(dongYeuCau)\"",
            "",
            "DỮ LIỆU THỰC TẾ CỦA \(donVi.uppercased()) NGÀY \(ngayStr):",
            "- Lũy kế tháng: DT Thực \(dl.doanhThu.doanhThuThuc.chuoiSoGonVN) / Target \(dl.doanhThu.targetThuc.chuoiSoGonVN) tr | DT Quy đổi \(dl.doanhThu.doanhThuQuyDoi.chuoiSoGonVN) / Target \(dl.doanhThu.targetQuyDoi.chuoiSoGonVN) tr | Dự kiến HT QĐ: \(dl.doanhThu.phanTramHTQDDuKienHienThi.chuoiPhanTram)",
            "- Realtime hôm nay: DT Thực \(dl.doanhThuRealtime.doanhThuThuc.chuoiSoGonVN) tr | DT Quy đổi \(dl.doanhThuRealtime.doanhThuQuyDoi.chuoiSoGonVN) / Target \(dl.doanhThuRealtime.targetQuyDoi.chuoiSoGonVN) tr (\(dl.doanhThuRealtime.phanTramHTQDDuKienHienThi.chuoiPhanTram))",
            "",
            "DANH SÁCH NGÀNH HÀNG LŨY KẾ:",
            tomTatNganh.isEmpty ? "(Chưa có ngành hàng)" : tomTatNganh,
            "",
            "DANH SÁCH NHÂN VIÊN:",
            tomTatNV.isEmpty ? "(Chưa có nhân viên)" : tomTatNV,
            "",
            "TOP 5 NHÂN VIÊN YẾU NHIỀU NGÀY LIÊN TỤC:",
            tomTatTop5Yeu.isEmpty ? "(Không có)" : tomTatTop5Yeu,
            "",
            "Hãy trả về ĐÚNG 1 ĐỐI TƯỢNG JSON HỢP LỆ (không bọc trong markdown hay giải thích ngoài JSON) theo cấu trúc sau:",
            "{",
            "  \"tieuDeBaoCao\": \"Tiêu đề báo cáo chuyên nghiệp, không nhắc tới câu lệnh hay yêu cầu người dùng\",",
            "  \"tomTatDieuHanh\": \"Đoạn tóm tắt điều hành sâu sắc (3-4 câu) nêu bật bức tranh doanh thu, điểm sáng và điểm nghẽn lớn nhất\",",
            "  \"phanTichTheoYeuCau\": \"Bài phân tích chi tiết (chia các ý rõ ràng), chỉ chứa kết quả và khuyến nghị\",",
            "  \"keHoachHanhDong\": [",
            "    {\"hangMuc\": \"Tên đầu việc cụ thể\", \"mucTieuSoLieu\": \"Con số mục tiêu rõ ràng\", \"nguoiPhuTrach\": \"Bộ phận/Cá nhân\", \"thoiHan\": \"Mốc thời gian\", \"mucUuTien\": \"KHẨN CẤP / CAO / TRỌNG TÂM\"}",
            "  ],",
            "  \"nhanXetNganhHang\": {",
            "    \"Tên ngành hàng chính xác\": \"Nhận xét ngắn gọn + hành động chốt số cụ thể cho ngành này\"",
            "  },",
            "  \"nhanXetNhanVien\": {",
            "    \"Mã NV\": \"Đánh giá năng lực + chỉ đạo kèm cặp cụ thể cho nhân viên này\"",
            "  },",
            "  \"bangChuyenDe\": {",
            "    \"tenSheet\": \"2_ChuyenDe_TheoYeuCau\",",
            "    \"tieuDeBang\": \"Tiêu đề bảng phân tích chuyên đề theo đúng yêu cầu của người dùng\",",
            "    \"moTaNgan\": \"Mô tả ý nghĩa bảng chuyên đề\",",
            "    \"cacCot\": [\"Cột 1\", \"Cột 2\", \"Cột 3\", \"Cột 4\", \"Cột 5\", \"Cột 6\"],",
            "    \"cacDong\": [[\"Giá trị 1\", \"Giá trị 2\", \"Giá trị 3\", \"Giá trị 4\", \"Giá trị 5\", \"Giá trị 6\"]],",
            "    \"ketLuanChuyenDe\": \"Kết luận & chỉ đạo chốt lại cho bảng chuyên đề này\"",
            "  }",
            "}"
        ].joined(separator: "\n")
    }

    private static func gopHoSoTuJSONGemini(jsonText: String, vao goc: HoSoBaoCaoOfficeAI) -> HoSoBaoCaoOfficeAI {
        var ketQua = goc
        var chuoi = jsonText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let dau = chuoi.firstIndex(of: "{"), let cuoi = chuoi.lastIndex(of: "}") {
            chuoi = String(chuoi[dau...cuoi])
        }
        guard let data = chuoi.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return ketQua
        }

        if let td = dict["tieuDeBaoCao"] as? String, !td.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ketQua.tieuDeBaoCao = td.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let tt = dict["tomTatDieuHanh"] as? String, !tt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ketQua.tomTatDieuHanh = tt.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let pt = dict["phanTichTheoYeuCau"] as? String, !pt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ketQua.phanTichTheoYeuCau = pt.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let arrHD = dict["keHoachHanhDong"] as? [[String: Any]], !arrHD.isEmpty {
            var dsMoi: [HangMucHanhDongAI] = []
            for item in arrHD {
                let hm = (item["hangMuc"] as? String) ?? ""
                let mt = (item["mucTieuSoLieu"] as? String) ?? ""
                let npt = (item["nguoiPhuTrach"] as? String) ?? "Toàn siêu thị"
                let th = (item["thoiHan"] as? String) ?? "Trong ca"
                let ut = (item["mucUuTien"] as? String) ?? "CAO"
                if !hm.isEmpty {
                    dsMoi.append(HangMucHanhDongAI(hangMuc: hm, mucTieuSoLieu: mt, nguoiPhuTrach: npt, thoiHan: th, mucUuTien: ut))
                }
            }
            if !dsMoi.isEmpty {
                ketQua.keHoachHanhDong = dsMoi
            }
        }
        if let mapNH = dict["nhanXetNganhHang"] as? [String: String] {
            for (k, v) in mapNH where !v.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ketQua.nhanXetNganhHang[k] = v.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        if let mapNV = dict["nhanXetNhanVien"] as? [String: String] {
            for (k, v) in mapNV where !v.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ketQua.nhanXetNhanVien[k] = v.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        if let cdObj = dict["bangChuyenDe"] as? [String: Any],
           let cacCot = cdObj["cacCot"] as? [String],
           let cacDongAny = cdObj["cacDong"] as? [[Any]],
           !cacCot.isEmpty,
           !cacDongAny.isEmpty {
            let cacDong: [[String]] = cacDongAny.map { dong in
                dong.map { String(describing: $0) }
            }
            let tieuDeBang = (cdObj["tieuDeBang"] as? String) ?? ketQua.bangChuyenDe?.tieuDeBang ?? "BẢNG PHÂN TÍCH CHUYÊN ĐỀ AI GEMINI"
            let moTaNgan = (cdObj["moTaNgan"] as? String) ?? ketQua.bangChuyenDe?.moTaNgan ?? ""
            let ketLuan = (cdObj["ketLuanChuyenDe"] as? String) ?? ketQua.phanTichTheoYeuCau
            ketQua.bangChuyenDe = BangChuyenDeAI(
                tenSheet: "2_ChuyenDe_TheoYeuCau",
                tieuDeBang: tieuDeBang,
                moTaNgan: moTaNgan,
                cacCot: cacCot,
                cacDong: cacDong,
                ketLuanChuyenDe: ketLuan
            )
        }
        // Phòng trường hợp model vẫn lặp nguyên chỉ dẫn: loại câu lệnh trước khi
        // dữ liệu được chuyển thành ô Excel hoặc textbox PowerPoint.
        let chiDan = goc.yeuCauNguoiDung.trimmingCharacters(in: .whitespacesAndNewlines)
        if !chiDan.isEmpty {
            func sach(_ value: String) -> String {
                value.replacingOccurrences(of: chiDan, with: "", options: [.caseInsensitive])
                    .replacingOccurrences(of: "\"\"", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            ketQua.tieuDeBaoCao = sach(ketQua.tieuDeBaoCao)
            ketQua.tomTatDieuHanh = sach(ketQua.tomTatDieuHanh)
            ketQua.phanTichTheoYeuCau = sach(ketQua.phanTichTheoYeuCau)
            ketQua.keHoachHanhDong = ketQua.keHoachHanhDong.map {
                HangMucHanhDongAI(hangMuc: sach($0.hangMuc), mucTieuSoLieu: sach($0.mucTieuSoLieu), nguoiPhuTrach: $0.nguoiPhuTrach, thoiHan: $0.thoiHan, mucUuTien: $0.mucUuTien)
            }
            ketQua.nhanXetNganhHang = ketQua.nhanXetNganhHang.mapValues(sach)
            ketQua.nhanXetNhanVien = ketQua.nhanXetNhanVien.mapValues(sach)
            if var bang = ketQua.bangChuyenDe {
                bang.tieuDeBang = sach(bang.tieuDeBang)
                bang.moTaNgan = sach(bang.moTaNgan)
                bang.cacDong = bang.cacDong.map { $0.map(sach) }
                bang.ketLuanChuyenDe = sach(bang.ketLuanChuyenDe)
                ketQua.bangChuyenDe = bang
            }
        }
        return ketQua
    }

    private func taoPromptPhanTich(
        soLieu: SoLieuBanTin,
        giong: GiongVanBanTin,
        nhomTapTrung: Set<String>,
        nvTapTrung: Set<String>,
        loaiBaoCao: LoaiBaoCaoXuatAnh?,
        yeuCauRieng: String = ""
    ) -> String {
        let banMau = BoVietBanTin(soLieu: soLieu, giong: giong).vietTheoMauAnhChup(
            nhomTapTrung: nhomTapTrung,
            nvTapTrung: nvTapTrung
        )
        let moTaGiong: String
        switch giong {
        case .binhThuong:
            moTaGiong = "Chuyên nghiệp, rõ ràng, khích lệ tinh thần đội ngũ siêu thị."
        case .cangThang:
            moTaGiong = "Quyết liệt, thẳng thắn, tập trung đốc thúc tiến độ và yêu cầu cam kết hành động."
        case .thaoMai:
            moTaGiong = "Thân thiện, ngọt ngào, truyền cảm hứng tích cực nhưng vẫn bám sát con số mục tiêu."
        }

        let yeuCauLoai: String
        if let loai = loaiBaoCao {
            let tomTatRieng = BoVietBanTin.taoNoiDungBaoCao(loai: loai, ngay: soLieu.ngay, giong: giong)
            yeuCauLoai = "\nBỐI CẢNH XUẤT ẢNH: Người dùng đang chọn xuất ảnh \"\(loai.tieuDeNgan)\".\nDữ liệu chi tiết của phần này:\n\(tomTatRieng)\n"
        } else {
            yeuCauLoai = ""
        }

        let doanYeuCauNguoiDung: String
        let ycSach = yeuCauRieng.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ycSach.isEmpty {
            doanYeuCauNguoiDung = "\n🎯 YÊU CẦU RIÊNG CỦA NGƯỜI DÙNG CẦN ĐƯA VÀO BÁO CÁO:\n\"\(ycSach)\"\nHãy đảm bảo phân tích sâu và làm nổi bật nội dung theo đúng yêu cầu riêng này trong bài báo cáo.\n"
        } else {
            doanYeuCauNguoiDung = ""
        }

        return [
            "Bạn là Quản lý Siêu thị Điện Máy Xanh chuyên phân tích số liệu thi đua kinh doanh để gửi lên nhóm LINE.",
            "Hãy dựa trên số liệu thực tế dưới đây để viết một bản thông báo tình hình kinh doanh súc tích, chính xác tuyệt đối về con số, có đánh số 1) 2) 3) 4) 5) và giữ định dạng **in đậm** cho các chỉ số quan trọng giống hệt cấu trúc mẫu.",
            "Giọng văn yêu cầu: \(moTaGiong)",
            yeuCauLoai,
            doanYeuCauNguoiDung,
            "DỮ LIỆU & BẢN MẪU CHUẨN CỦA SIÊU THỊ:",
            banMau,
            "",
            "Chỉ trả về nội dung bài báo cáo hoàn chỉnh để copy gửi LINE (không thêm lời giải thích mở đầu hay kết thúc ngoài bản tin)."
        ].joined(separator: "\n")
    }

    private func goiTiepModel(
        danhSachModel: [String],
        chiSo: Int,
        apiKey: String,
        prompt: String,
        maxTokens: Int = 2048,
        epKieuJSON: Bool = false,
        hoanTat: @escaping (Result<(String, String), Error>) -> Void
    ) {
        guard chiSo < danhSachModel.count else {
            let err = NSError(
                domain: "GeminiAI",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Không thể kết nối tới các model Gemini miễn phí. Vui lòng kiểm tra lại kết nối mạng hoặc API Key."]
            )
            hoanTat(.failure(err))
            return
        }

        let model = danhSachModel[chiSo]
        let urlStr = "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(apiKey)"
        guard let url = URL(string: urlStr) else {
            goiTiepModel(danhSachModel: danhSachModel, chiSo: chiSo + 1, apiKey: apiKey, prompt: prompt, maxTokens: maxTokens, epKieuJSON: epKieuJSON, hoanTat: hoanTat)
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 32)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var genConfig: [String: Any] = [
            "temperature": 0.4,
            "maxOutputTokens": maxTokens
        ]
        if model == "gemini-3.5-flash" || model == "gemini-3.6-flash" || model == "gemini-3.5-flash-lite" {
            genConfig["thinkingConfig"] = ["thinkingLevel": "minimal"]
        } else if model.hasPrefix("gemini-3") {
            genConfig["thinkingConfig"] = ["thinkingLevel": "low"]
        } else if model.hasPrefix("gemini-2.5") {
            genConfig["thinkingConfig"] = ["thinkingBudget": 0]
        }
        if epKieuJSON {
            genConfig["responseMimeType"] = "application/json"
        }

        let payload: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": prompt]
                    ]
                ]
            ],
            "generationConfig": genConfig
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
            guard let self = self else { return }
            if let error = error {
                if chiSo + 1 < danhSachModel.count {
                    self.goiTiepModel(danhSachModel: danhSachModel, chiSo: chiSo + 1, apiKey: apiKey, prompt: prompt, maxTokens: maxTokens, epKieuJSON: epKieuJSON, hoanTat: hoanTat)
                } else {
                    hoanTat(.failure(error))
                }
                return
            }

            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let data = data else {
                self.goiTiepModel(danhSachModel: danhSachModel, chiSo: chiSo + 1, apiKey: apiKey, prompt: prompt, maxTokens: maxTokens, epKieuJSON: epKieuJSON, hoanTat: hoanTat)
                return
            }

            if statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let candidates = json["candidates"] as? [[String: Any]],
               let first = candidates.first,
               let content = first["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]] {
                let nonThought = parts.filter { ($0["thought"] as? Bool) != true }
                let useParts = nonThought.isEmpty ? parts : nonThought
                let gopText = useParts.compactMap { $0["text"] as? String }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !gopText.isEmpty {
                    hoanTat(.success((model, gopText)))
                    return
                }
            }

            if (statusCode == 400 || statusCode == 404 || statusCode == 429 || statusCode == 503) && (chiSo + 1 < danhSachModel.count) {
                self.goiTiepModel(danhSachModel: danhSachModel, chiSo: chiSo + 1, apiKey: apiKey, prompt: prompt, maxTokens: maxTokens, epKieuJSON: epKieuJSON, hoanTat: hoanTat)
                return
            }

            var thongDiepLoi = "Mã phản hồi HTTP \(statusCode)"
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errObj = json["error"] as? [String: Any],
               let msg = errObj["message"] as? String {
                thongDiepLoi = msg
            }
            let err = NSError(domain: "GeminiAI", code: statusCode, userInfo: [NSLocalizedDescriptionKey: thongDiepLoi])
            hoanTat(.failure(err))
        }.resume()
    }
}

// MARK: - Bộ tạo gói ZIP & Xuất file Excel (.xlsx) 7 Sheet / PowerPoint (.pptx) 6 Slide Chuẩn Thiết Kế Chuyên Gia Gemini
