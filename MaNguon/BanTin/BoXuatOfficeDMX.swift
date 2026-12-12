import UIKit

enum BoXuatOfficeDMX {

    /// Kiểu định dạng ô trong Excel (ánh xạ với bảng cellXfs trong xl/styles.xml)
    enum KieuOExcel: Int {
        case macDinh = 0             // Viền mảnh, chữ thường căn trái, tự xuống dòng
        case vanBanXenKe = 1         // Nền xám xanh nhạt #F8FAFC, căn trái
        case inDam = 2               // Chữ in đậm căn trái
        case bannerChinh = 3         // Nền Xanh ĐMX #1D4ED8, chữ Trắng 14pt Bold
        case bannerPhu = 4           // Nền Vàng nhạt #FEF3C2, chữ Xanh đậm 11pt Bold
        case tieuDeMuc = 5           // Nền Xanh nhạt #DBEAFE, chữ Xanh đậm 11pt Bold
        case headerBang = 6          // Nền Xanh Navy #1E40AF, chữ Trắng 11pt Bold căn giữa
        case canGiua = 7             // Căn giữa, viền mảnh
        case soThuc = 8              // Số thập phân #,##0.00 căn phải
        case soNguyen = 9            // Số nguyên #,##0 căn phải
        case phanTram = 10           // Phần trăm 0.0"%" in đậm căn phải
        case trangThaiTot = 11       // Nền Xanh lá #DCFCE7, chữ Xanh đậm #15803D Bold căn giữa
        case trangThaiKha = 12       // Nền Vàng #FEF9C3, chữ Nâu vàng #B45309 Bold căn giữa
        case trangThaiYeu = 13       // Nền Đỏ nhạt #FEE2E2, chữ Đỏ đậm #B91C1C Bold căn giữa
        case dongTongKetChu = 14     // Dòng Tổng kết: Nền Vàng #FEF3C2, viền đậm, chữ Bold
        case dongTongKetSo = 15      // Dòng Tổng kết: Nền Vàng #FEF3C2, số #,##0.00 Bold
        case dongTongKetPhanTram = 16 // Dòng Tổng kết: Nền Vàng #FEF3C2, 0.0"%" Bold
        case hopPhanTichAI = 17      // Nền tím/xanh AI #EEF2FF, chữ đậm vừa, tự xuống dòng
    }

    enum GiaTriOExcel {
        case chu(String)
        case so(Double)
        case congThuc(String, Double)
    }

    struct OExcel {
        var giaTri: GiaTriOExcel
        var kieu: KieuOExcel

        static func chu(_ s: String, kieu: KieuOExcel = .macDinh) -> OExcel {
            OExcel(giaTri: .chu(s), kieu: kieu)
        }

        static func so(_ v: Double, kieu: KieuOExcel = .soThuc) -> OExcel {
            OExcel(giaTri: .so(v), kieu: kieu)
        }

        static func nguyen(_ v: Int, kieu: KieuOExcel = .soNguyen) -> OExcel {
            OExcel(giaTri: .so(Double(v)), kieu: kieu)
        }

        static func phanTram(_ v: Double, kieu: KieuOExcel? = nil) -> OExcel {
            let k: KieuOExcel
            if let kieu {
                k = kieu
            } else if v >= 100 {
                k = .trangThaiTot
            } else if v >= 85 {
                k = .trangThaiKha
            } else {
                k = .trangThaiYeu
            }
            return OExcel(giaTri: .so(v), kieu: k)
        }

        static func congThuc(_ f: String, giaTriTam: Double = 0, kieu: KieuOExcel = .soThuc) -> OExcel {
            OExcel(giaTri: .congThuc(f, giaTriTam), kieu: kieu)
        }
    }

    struct DongExcel {
        var cacO: [OExcel]
        var chieuCao: Double?

        init(_ cacO: [OExcel], chieuCao: Double? = nil) {
            self.cacO = cacO
            self.chieuCao = chieuCao
        }
    }

    struct CauHinhSheetExcel {
        var tenSheet: String
        var doRongCot: [Double]
        var cacDong: [DongExcel]
        var cacGopO: [String]
        var dongCoDinh: Int
    }

    /// Tạo file Excel (.xlsx) thông qua AI Gemini (tự động phân tích theo yêu cầu người dùng rồi sinh file 7 Sheet chuẩn đẹp)
    static func taoFileExcelBangAIGemini(
        ngay: Date,
        noiDungPhanTich: String,
        yeuCauNguoiDung: String,
        hoanTat: @escaping (URL?, Bool, String) -> Void
    ) {
        DichVuGeminiAI.dungChung.taoHoSoBaoCaoOfficeChiTiet(
            ngay: ngay,
            noiDungPhanTich: noiDungPhanTich,
            yeuCauNguoiDung: yeuCauNguoiDung
        ) { hoSo, dungAIThat, tenModel in
            let url = xuatFileExcelXLSX(
                ngay: ngay,
                noiDungPhanTich: noiDungPhanTich,
                yeuCauNguoiDung: yeuCauNguoiDung,
                hoSoAI: hoSo
            )
            hoanTat(url, dungAIThat, tenModel)
        }
    }

    /// Tạo file PowerPoint (.pptx) thông qua AI Gemini (6 Slide trình chiếu chuyên nghiệp theo yêu cầu người dùng)
    static func taoFilePowerPointBangAIGemini(
        ngay: Date,
        noiDungPhanTich: String,
        yeuCauNguoiDung: String,
        hoanTat: @escaping (URL?, Bool, String) -> Void
    ) {
        DichVuGeminiAI.dungChung.taoHoSoBaoCaoOfficeChiTiet(
            ngay: ngay,
            noiDungPhanTich: noiDungPhanTich,
            yeuCauNguoiDung: yeuCauNguoiDung
        ) { hoSo, dungAIThat, tenModel in
            let url = xuatFilePowerPointPPTX(
                ngay: ngay,
                noiDungPhanTich: noiDungPhanTich,
                yeuCauNguoiDung: yeuCauNguoiDung,
                hoSoAI: hoSo
            )
            hoanTat(url, dungAIThat, tenModel)
        }
    }

    /// Tạo file Excel (.xlsx) chuẩn OpenXML gồm 7 Sheet định dạng đầy đủ màu sắc, viền, độ rộng cột, công thức Excel thật & nhận xét AI Gemini
    static func xuatFileExcelXLSX(
        ngay: Date,
        noiDungPhanTich: String,
        yeuCauNguoiDung: String = "",
        hoSoAI: HoSoBaoCaoOfficeAI? = nil
    ) -> URL? {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let donVi = dl.thongTinDonVi.isEmpty ? "Siêu thị Điện Máy Xanh" : dl.thongTinDonVi
        let s = KhoDuLieu.dungChung.taoSoLieuBanTin(cho: ngay, khung: KhungBanTin.theoGio())
        let duBao = KhoDuLieu.dungChung.tinhDuBaoQuyDoiTuRealtime(cho: ngay, cheDoDangXem: .luyKe)
        let bcSucKhoe = KhoDuLieu.dungChung.tinhBaoCaoSucKhoeNhanVien(den: ngay, cheDo: .luyKe)
        let yc = yeuCauNguoiDung.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai.trimmingCharacters(in: .whitespacesAndNewlines)
            : yeuCauNguoiDung.trimmingCharacters(in: .whitespacesAndNewlines)

        let hoSo = hoSoAI ?? HoSoBaoCaoOfficeAI.taoHoSoChuyenSauTuDuLieu(
            ngay: ngay,
            noiDungPhanTich: noiDungPhanTich,
            yeuCauNguoiDung: yc
        )

        // SHEET 1: DASHBOARD ĐIỀU HÀNH & PHÂN TÍCH AI THEO YÊU CẦU NGƯỜI DÙNG
        var d1: [DongExcel] = []
        var merge1: [String] = []

        d1.append(DongExcel(taoHangGop(hoSo.tieuDeBaoCao, soCot: 8, kieu: .bannerChinh), chieuCao: 34))
        merge1.append("A1:H1")

        d1.append(DongExcel(taoHangGop(hoSo.phuDeBaoCao, soCot: 8, kieu: .bannerPhu), chieuCao: 24))
        merge1.append("A2:H2")

        let rTomTat = d1.count + 1
        d1.append(DongExcel(taoHangGop("🤖 TÓM TẮT ĐIỀU HÀNH & NHẬN ĐỊNH TRỌNG TÂM TỪ AI GEMINI", soCot: 8, kieu: .tieuDeMuc), chieuCao: 25))
        merge1.append("A\(rTomTat):H\(rTomTat)")

        let rNDTomTat = d1.count + 1
        d1.append(DongExcel(taoHangGop(hoSo.tomTatDieuHanh, soCot: 8, kieu: .hopPhanTichAI), chieuCao: 46))
        merge1.append("A\(rNDTomTat):H\(rNDTomTat)")

        let tieuDeYC = yc.isEmpty
            ? "🎯 PHÂN TÍCH CHUYÊN SÂU & ĐỊNH HƯỚNG ĐIỀU HÀNH CA TRỰC"
            : "🎯 PHÂN TÍCH TRỌNG TÂM"
        let rTieuDeYC = d1.count + 1
        d1.append(DongExcel(taoHangGop(tieuDeYC, soCot: 8, kieu: .tieuDeMuc), chieuCao: 25))
        merge1.append("A\(rTieuDeYC):H\(rTieuDeYC)")

        for dongYC in hoSo.phanTichTheoYeuCau.components(separatedBy: .newlines) where !dongYC.trimmingCharacters(in: .whitespaces).isEmpty {
            let r = d1.count + 1
            d1.append(DongExcel(taoHangGop(dongYC, soCot: 8, kieu: .hopPhanTichAI), chieuCao: 28))
            merge1.append("A\(r):H\(r)")
        }

        d1.append(DongExcel([], chieuCao: 10))

        let rMucKPI = d1.count + 1
        d1.append(DongExcel(taoHangGop("📊 BẢNG TỔNG HỢP CHỈ SỐ DOANH THU & DỰ BÁO CUỐI THÁNG", soCot: 8, kieu: .tieuDeMuc), chieuCao: 25))
        merge1.append("A\(rMucKPI):H\(rMucKPI)")

        d1.append(DongExcel([
            .chu("Hạng mục Chế độ", kieu: .headerBang),
            .chu("Doanh thu Thực (Tr)", kieu: .headerBang),
            .chu("Target Thực (Tr)", kieu: .headerBang),
            .chu("Doanh thu Quy đổi (Tr)", kieu: .headerBang),
            .chu("Target Quy đổi (Tr)", kieu: .headerBang),
            .chu("Còn thiếu QĐ (Tr)", kieu: .headerBang),
            .chu("% HT QĐ / Dự kiến", kieu: .headerBang),
            .chu("Đánh giá & Nhịp độ yêu cầu", kieu: .headerBang)
        ], chieuCao: 28))

        let rLuyKe = d1.count + 1
        let thieuQDLK = max(0, dl.doanhThu.targetQuyDoi - dl.doanhThu.doanhThuQuyDoi)
        let canMoiNgay = thieuQDLK / Double(max(1, s.soNgayConLai))
        d1.append(DongExcel([
            .chu("1. Lũy kế tháng (tới \(ngayStr))", kieu: .inDam),
            .so(dl.doanhThu.doanhThuThuc),
            .so(dl.doanhThu.targetThuc),
            .so(dl.doanhThu.doanhThuQuyDoi),
            .so(dl.doanhThu.targetQuyDoi),
            .congThuc("MAX(0,E\(rLuyKe)-D\(rLuyKe))", giaTriTam: thieuQDLK),
            .phanTram(dl.doanhThu.phanTramHTQDDuKienHienThi),
            .chu(thieuQDLK > 0 ? "Cần chạy TB \(canMoiNgay.chuoiSoGonVN) tr QĐ/ngày trong \(s.soNgayConLai) ngày còn lại" : "Đã vượt Target Quy đổi tháng", kieu: .macDinh)
        ], chieuCao: 24))

        let rRealtime = d1.count + 1
        let thieuQDRT = max(0, dl.doanhThuRealtime.targetQuyDoi - dl.doanhThuRealtime.doanhThuQuyDoi)
        d1.append(DongExcel([
            .chu("2. Realtime trong ngày (\(ngayStr))", kieu: .inDam),
            .so(dl.doanhThuRealtime.doanhThuThuc),
            .so(dl.doanhThuRealtime.targetThuc),
            .so(dl.doanhThuRealtime.doanhThuQuyDoi),
            .so(dl.doanhThuRealtime.targetQuyDoi),
            .congThuc("MAX(0,E\(rRealtime)-D\(rRealtime))", giaTriTam: thieuQDRT),
            .phanTram(dl.doanhThuRealtime.phanTramHTQDDuKienHienThi),
            .chu("Lượt khách: \(Int(dl.doanhThuRealtime.luotKhach)) • Tỷ lệ trả góp: \(dl.doanhThuRealtime.phanTramTraGop.chuoiPhanTram)", kieu: .macDinh)
        ], chieuCao: 24))

        d1.append(DongExcel([
            .chu("3. Dự báo cuối tháng (Theo nhịp Realtime)", kieu: .dongTongKetChu),
            .so(duBao.duKienThucCuoiThang, kieu: .dongTongKetSo),
            .so(dl.doanhThu.targetThuc, kieu: .dongTongKetSo),
            .so(duBao.duKienQDCuoiThang, kieu: .dongTongKetSo),
            .so(duBao.mucTieuThang, kieu: .dongTongKetSo),
            .so(max(0, duBao.mucTieuThang - duBao.duKienQDCuoiThang), kieu: .dongTongKetSo),
            .phanTram(duBao.phanTramHTQDDuKien, kieu: .dongTongKetPhanTram),
            .chu("TB mỗi ngày đạt \(duBao.trungBinhQDMoiNgay.chuoiSoGonVN) tr QĐ / Mục tiêu ngày \(duBao.mucTieuMoiNgay.chuoiSoGonVN) tr", kieu: .dongTongKetChu)
        ], chieuCao: 26))

        d1.append(DongExcel([], chieuCao: 10))

        let rMucAction = d1.count + 1
        d1.append(DongExcel(taoHangGop("🚀 KẾ HOẠCH HÀNH ĐỘNG TRỌNG TÂM (ACTION PLAN DO AI GEMINI ĐỀ XUẤT)", soCot: 8, kieu: .tieuDeMuc), chieuCao: 25))
        merge1.append("A\(rMucAction):H\(rMucAction)")

        let rHeaderAction = d1.count + 1
        d1.append(DongExcel([
            .chu("STT", kieu: .headerBang),
            .chu("Hạng mục hành động trọng tâm", kieu: .headerBang),
            .chu("Hạng mục hành động trọng tâm", kieu: .headerBang),
            .chu("Mục tiêu số liệu cụ thể", kieu: .headerBang),
            .chu("Mục tiêu số liệu cụ thể", kieu: .headerBang),
            .chu("Người / Bộ phận phụ trách", kieu: .headerBang),
            .chu("Thời hạn kiểm tra", kieu: .headerBang),
            .chu("Mức ưu tiên", kieu: .headerBang)
        ], chieuCao: 26))
        merge1.append("B\(rHeaderAction):C\(rHeaderAction)")
        merge1.append("D\(rHeaderAction):E\(rHeaderAction)")

        for (idx, hd) in hoSo.keHoachHanhDong.enumerated() {
            let r = d1.count + 1
            let kieuUT: KieuOExcel = hd.mucUuTien.uppercased().contains("KHẨN") || hd.mucUuTien.uppercased().contains("NHẤT")
                ? .trangThaiYeu
                : .trangThaiKha
            d1.append(DongExcel([
                .nguyen(idx + 1, kieu: .canGiua),
                .chu(hd.hangMuc, kieu: .inDam),
                .chu("", kieu: .inDam),
                .chu(hd.mucTieuSoLieu, kieu: .macDinh),
                .chu("", kieu: .macDinh),
                .chu(hd.nguoiPhuTrach, kieu: .canGiua),
                .chu(hd.thoiHan, kieu: .canGiua),
                .chu(hd.mucUuTien, kieu: kieuUT)
            ], chieuCao: 28))
            merge1.append("B\(r):C\(r)")
            merge1.append("D\(r):E\(r)")
        }

        d1.append(DongExcel([], chieuCao: 10))

        let rMucBanTin = d1.count + 1
        d1.append(DongExcel(taoHangGop("📰 NỘI DUNG BẢN TIN PHÂN TÍCH GỬI LINE (AI GEMINI / MẪU BÁO CÁO)", soCot: 8, kieu: .tieuDeMuc), chieuCao: 25))
        merge1.append("A\(rMucBanTin):H\(rMucBanTin)")

        let cacDongBanTin = noiDungPhanTich
            .replacingOccurrences(of: "**", with: "")
            .components(separatedBy: .newlines)
        for dong in cacDongBanTin where !dong.trimmingCharacters(in: .whitespaces).isEmpty {
            let r = d1.count + 1
            let laDauMuc = dong.hasPrefix("1)") || dong.hasPrefix("2)") || dong.hasPrefix("3)") || dong.hasPrefix("4)") || dong.hasPrefix("5)") || dong.hasPrefix("📊") || dong.hasPrefix("📈") || dong.hasPrefix("⚡")
            d1.append(DongExcel(taoHangGop(dong, soCot: 8, kieu: laDauMuc ? .inDam : .macDinh), chieuCao: 22))
            merge1.append("A\(r):H\(r)")
        }

        let sheet1 = CauHinhSheetExcel(
            tenSheet: "1_Dashboard_DieuHanh",
            doRongCot: [28, 18, 18, 20, 18, 18, 18, 42],
            cacDong: d1,
            cacGopO: merge1,
            dongCoDinh: 2
        )

        // SHEET 2: CHUYÊN ĐỀ THEO YÊU CẦU NGƯỜI DÙNG (DYNAMIC AI TABLE)
        var d2: [DongExcel] = []
        var merge2: [String] = []
        let cd = hoSo.bangChuyenDe ?? HoSoBaoCaoOfficeAI.taoHoSoChuyenSauTuDuLieu(ngay: ngay, noiDungPhanTich: noiDungPhanTich, yeuCauNguoiDung: yc).bangChuyenDe!
        let soCotCD = max(6, cd.cacCot.count)
        let cotCuoiCD = tenCotExcel(soCotCD - 1)

        d2.append(DongExcel(taoHangGop(cd.tieuDeBang, soCot: soCotCD, kieu: .bannerChinh), chieuCao: 32))
        merge2.append("A1:\(cotCuoiCD)1")

        d2.append(DongExcel(taoHangGop(cd.moTaNgan, soCot: soCotCD, kieu: .bannerPhu), chieuCao: 24))
        merge2.append("A2:\(cotCuoiCD)2")

        d2.append(DongExcel(cd.cacCot.map { .chu($0, kieu: .headerBang) }, chieuCao: 28))

        for (rIdx, dong) in cd.cacDong.enumerated() {
            let kieuNen: KieuOExcel = (rIdx % 2 == 1) ? .vanBanXenKe : .macDinh
            var oDong: [OExcel] = []
            for (cIdx, val) in dong.enumerated() {
                if cIdx == 0, let n = Int(val) {
                    oDong.append(.nguyen(n, kieu: .canGiua))
                } else if val.contains("🟢") {
                    oDong.append(.chu(val, kieu: .trangThaiTot))
                } else if val.contains("🟡") {
                    oDong.append(.chu(val, kieu: .trangThaiKha))
                } else if val.contains("🔴") || val.contains("🔥") || val.contains("🚨") {
                    oDong.append(.chu(val, kieu: .trangThaiYeu))
                } else if cIdx == 1 {
                    oDong.append(.chu(val, kieu: .inDam))
                } else {
                    oDong.append(.chu(val, kieu: kieuNen))
                }
            }
            while oDong.count < soCotCD {
                oDong.append(.chu("", kieu: kieuNen))
            }
            d2.append(DongExcel(oDong, chieuCao: 26))
        }

        d2.append(DongExcel([], chieuCao: 10))
        let rKL = d2.count + 1
        d2.append(DongExcel(taoHangGop("📌 KẾT LUẬN & CHỈ ĐẠO THỰC THI CHUYÊN ĐỀ", soCot: soCotCD, kieu: .tieuDeMuc), chieuCao: 25))
        merge2.append("A\(rKL):\(cotCuoiCD)\(rKL)")

        for dongKL in cd.ketLuanChuyenDe.components(separatedBy: .newlines) where !dongKL.trimmingCharacters(in: .whitespaces).isEmpty {
            let r = d2.count + 1
            d2.append(DongExcel(taoHangGop(dongKL, soCot: soCotCD, kieu: .hopPhanTichAI), chieuCao: 26))
            merge2.append("A\(r):\(cotCuoiCD)\(r)")
        }

        let doRongCD: [Double] = (0..<soCotCD).map { idx in
            if idx == 0 { return 7 }
            if idx == 1 { return 28 }
            if idx == 2 { return 9 }
            if idx >= soCotCD - 2 { return 34 }
            return 16
        }
        let sheet2 = CauHinhSheetExcel(
            tenSheet: "2_ChuyenDe_TheoYeuCau",
            doRongCot: doRongCD,
            cacDong: d2,
            cacGopO: merge2,
            dongCoDinh: 3
        )

        // SHEET 3: BẢNG THI ĐUA NGÀNH HÀNG — LŨY KẾ
        var d3: [DongExcel] = []
        var merge3: [String] = []
        let soCotS3 = 12
        d3.append(DongExcel(taoHangGop("BẢNG THI ĐUA NGÀNH HÀNG — LŨY KẾ THÁNG (\(donVi.uppercased()) • \(ngayStr))", soCot: soCotS3, kieu: .bannerChinh), chieuCao: 32))
        merge3.append("A1:L1")

        d3.append(DongExcel(taoHangGop("Doanh thu Thực: \(dl.doanhThu.doanhThuThuc.chuoiSoGonVN) tr • Doanh thu QĐ: \(dl.doanhThu.doanhThuQuyDoi.chuoiSoGonVN) / Target \(dl.doanhThu.targetQuyDoi.chuoiSoGonVN) tr • Dự kiến HT: \(dl.doanhThu.phanTramHTQDDuKienHienThi.chuoiPhanTram) • Còn \(s.soNgayConLai) ngày", soCot: soCotS3, kieu: .bannerPhu), chieuCao: 24))
        merge3.append("A2:L2")

        d3.append(DongExcel([
            .chu("STT", kieu: .headerBang),
            .chu("Ngành hàng thi đua", kieu: .headerBang),
            .chu("ĐVT", kieu: .headerBang),
            .chu("Thực hiện", kieu: .headerBang),
            .chu("Target tháng", kieu: .headerBang),
            .chu("Còn thiếu", kieu: .headerBang),
            .chu("% Hoàn thành", kieu: .headerBang),
            .chu("Dự kiến cuối tháng", kieu: .headerBang),
            .chu("% Dự kiến", kieu: .headerBang),
            .chu("Cần chạy/Ngày còn lại", kieu: .headerBang),
            .chu("Trạng thái", kieu: .headerBang),
            .chu("Nhận xét & Giải pháp AI Gemini", kieu: .headerBang)
        ], chieuCao: 28))

        let dongBatDauS3 = 4
        let ngayConDouble = Double(max(1, s.soNgayConLai))
        for (i, d) in dl.danhSachThiDua.enumerated() {
            let r = dongBatDauS3 + i
            let thieu = max(0, d.target - d.thucHien)
            let canNgay = thieu / ngayConDouble
            let ptDanhGia = d.phanTramDuBao > 0 ? d.phanTramDuBao : d.phanTramHT
            let nhanTT: String
            let kieuTT: KieuOExcel
            if ptDanhGia >= 100 {
                nhanTT = "🟢 Đạt (\(ptDanhGia.chuoiPhanTram))"
                kieuTT = .trangThaiTot
            } else if ptDanhGia >= 85 {
                nhanTT = "🟡 Sát đích (\(ptDanhGia.chuoiPhanTram))"
                kieuTT = .trangThaiKha
            } else {
                nhanTT = "🔴 Hụt (\(ptDanhGia.chuoiPhanTram))"
                kieuTT = .trangThaiYeu
            }
            let nxAI = hoSo.nhanXetNganhHang[d.tenNganhHang]
                ?? (ptDanhGia >= 100 ? "Duy trì nhịp bán tốt, hỗ trợ kéo doanh thu quy đổi." : "Cần đẩy tối thiểu \(canNgay.chuoiSoGonVN)/ngày trong \(s.soNgayConLai) ngày tới.")

            d3.append(DongExcel([
                .nguyen(i + 1, kieu: .canGiua),
                .chu(d.tenNganhHang, kieu: .inDam),
                .chu(d.loaiChiTieu.maBang, kieu: .canGiua),
                .so(d.thucHien),
                .so(d.target),
                .congThuc("MAX(0,E\(r)-D\(r))", giaTriTam: thieu),
                .congThuc("IF(E\(r)>0,D\(r)/E\(r)*100,0)", giaTriTam: d.phanTramHT, kieu: .phanTram),
                .so(d.duKien),
                .phanTram(d.phanTramDuBao),
                .congThuc("F\(r)/\(max(1, s.soNgayConLai))", giaTriTam: canNgay),
                .chu(nhanTT, kieu: kieuTT),
                .chu(nxAI, kieu: (i % 2 == 1) ? .vanBanXenKe : .macDinh)
            ], chieuCao: 25))
        }

        if !dl.danhSachThiDua.isEmpty {
            let rCuoi = dongBatDauS3 + dl.danhSachThiDua.count - 1
            let tongTH = dl.danhSachThiDua.map(\.thucHien).reduce(0, +)
            let tongTG = dl.danhSachThiDua.map(\.target).reduce(0, +)
            let tongThieu = dl.danhSachThiDua.map { max(0, $0.target - $0.thucHien) }.reduce(0, +)
            let tbHT = dl.danhSachThiDua.map(\.phanTramHT).reduce(0, +) / Double(dl.danhSachThiDua.count)
            let tongDK = dl.danhSachThiDua.map(\.duKien).reduce(0, +)
            let tbDK = dl.danhSachThiDua.map(\.phanTramDuBao).reduce(0, +) / Double(dl.danhSachThiDua.count)
            let soDat = dl.danhSachThiDua.filter { ($0.phanTramDuBao > 0 ? $0.phanTramDuBao : $0.phanTramHT) >= 100 }.count

            d3.append(DongExcel([
                .chu("", kieu: .dongTongKetChu),
                .chu("TỔNG CỘNG / TRUNG BÌNH (\(dl.danhSachThiDua.count) NGÀNH)", kieu: .dongTongKetChu),
                .chu("-", kieu: .dongTongKetChu),
                .congThuc("SUM(D\(dongBatDauS3):D\(rCuoi))", giaTriTam: tongTH, kieu: .dongTongKetSo),
                .congThuc("SUM(E\(dongBatDauS3):E\(rCuoi))", giaTriTam: tongTG, kieu: .dongTongKetSo),
                .congThuc("SUM(F\(dongBatDauS3):F\(rCuoi))", giaTriTam: tongThieu, kieu: .dongTongKetSo),
                .congThuc("AVERAGE(G\(dongBatDauS3):G\(rCuoi))", giaTriTam: tbHT, kieu: .dongTongKetPhanTram),
                .congThuc("SUM(H\(dongBatDauS3):H\(rCuoi))", giaTriTam: tongDK, kieu: .dongTongKetSo),
                .congThuc("AVERAGE(I\(dongBatDauS3):I\(rCuoi))", giaTriTam: tbDK, kieu: .dongTongKetPhanTram),
                .congThuc("SUM(J\(dongBatDauS3):J\(rCuoi))", giaTriTam: tongThieu / ngayConDouble, kieu: .dongTongKetSo),
                .chu("Đạt \(soDat)/\(dl.danhSachThiDua.count) ngành", kieu: .dongTongKetChu),
                .chu("Tập trung dứt điểm nhóm ngành Sát đích (85-99%) và kèm sát nhóm Hụt (<85%)", kieu: .dongTongKetChu)
            ], chieuCao: 27))
        }

        let sheet3 = CauHinhSheetExcel(
            tenSheet: "3_ThiDua_LuyKe",
            doRongCot: [7, 30, 8, 14, 14, 14, 15, 16, 15, 18, 20, 44],
            cacDong: d3,
            cacGopO: merge3,
            dongCoDinh: 3
        )

        // SHEET 4: BẢNG THI ĐUA NGÀNH HÀNG — REALTIME TRONG NGÀY
        var d4: [DongExcel] = []
        var merge4: [String] = []
        let soCotS4 = 9
        d4.append(DongExcel(taoHangGop("BẢNG THI ĐUA NGÀNH HÀNG — REALTIME TRONG NGÀY (\(ngayStr) \(dl.capNhatLuc))", soCot: soCotS4, kieu: .bannerChinh), chieuCao: 32))
        merge4.append("A1:I1")

        d4.append(DongExcel(taoHangGop("DT Thực Realtime: \(dl.doanhThuRealtime.doanhThuThuc.chuoiSoGonVN) tr • DT Quy đổi Realtime: \(dl.doanhThuRealtime.doanhThuQuyDoi.chuoiSoGonVN) / Target ngày \(dl.doanhThuRealtime.targetQuyDoi.chuoiSoGonVN) tr (\(dl.doanhThuRealtime.phanTramHTQDDuKienHienThi.chuoiPhanTram))", soCot: soCotS4, kieu: .bannerPhu), chieuCao: 24))
        merge4.append("A2:I2")

        d4.append(DongExcel([
            .chu("STT", kieu: .headerBang),
            .chu("Ngành hàng thi đua", kieu: .headerBang),
            .chu("ĐVT", kieu: .headerBang),
            .chu("Thực hiện hôm nay", kieu: .headerBang),
            .chu("Target ngày", kieu: .headerBang),
            .chu("Còn thiếu hôm nay", kieu: .headerBang),
            .chu("% Hoàn thành ngày", kieu: .headerBang),
            .chu("Trạng thái ca trực", kieu: .headerBang),
            .chu("Chỉ đạo thúc đẩy trong ca (AI Gemini)", kieu: .headerBang)
        ], chieuCao: 28))

        let dongBatDauS4 = 4
        for (i, d) in dl.danhSachThiDuaRealtime.enumerated() {
            let r = dongBatDauS4 + i
            let thieu = max(0, d.target - d.thucHien)
            let nhanTT: String
            let kieuTT: KieuOExcel
            let goiYCa: String
            if d.phanTramHT >= 100 {
                nhanTT = "🟢 Đã đạt ngày"
                kieuTT = .trangThaiTot
                goiYCa = "✅ Đã vượt mục tiêu ngày. Tiếp tục phát huy bán chéo."
            } else if d.thucHien <= 0 {
                nhanTT = "🔴 Chưa mở điểm (0)"
                kieuTT = .trangThaiYeu
                goiYCa = "🚨 Đang bằng 0! Giao Trưởng ca chỉ định NV mở điểm ngay trong 2 giờ tới (cần \(d.target.chuoiSoGonVN))."
            } else {
                nhanTT = "🟡 Đang chạy (\(d.phanTramHT.chuoiPhanTram))"
                kieuTT = .trangThaiKha
                goiYCa = "⚡ Còn thiếu \(thieu.chuoiSoGonVN) \(d.loaiChiTieu.maBang) để về đích ngày. Tập trung tư vấn khách tại quầy."
            }

            d4.append(DongExcel([
                .nguyen(i + 1, kieu: .canGiua),
                .chu(d.tenNganhHang, kieu: .inDam),
                .chu(d.loaiChiTieu.maBang, kieu: .canGiua),
                .so(d.thucHien),
                .so(d.target),
                .congThuc("MAX(0,E\(r)-D\(r))", giaTriTam: thieu),
                .congThuc("IF(E\(r)>0,D\(r)/E\(r)*100,0)", giaTriTam: d.phanTramHT, kieu: .phanTram),
                .chu(nhanTT, kieu: kieuTT),
                .chu(goiYCa, kieu: (i % 2 == 1) ? .vanBanXenKe : .macDinh)
            ], chieuCao: 25))
        }

        if !dl.danhSachThiDuaRealtime.isEmpty {
            let rCuoi = dongBatDauS4 + dl.danhSachThiDuaRealtime.count - 1
            let tongTH = dl.danhSachThiDuaRealtime.map(\.thucHien).reduce(0, +)
            let tongTG = dl.danhSachThiDuaRealtime.map(\.target).reduce(0, +)
            let tongThieu = dl.danhSachThiDuaRealtime.map { max(0, $0.target - $0.thucHien) }.reduce(0, +)
            let tbHT = dl.danhSachThiDuaRealtime.map(\.phanTramHT).reduce(0, +) / Double(dl.danhSachThiDuaRealtime.count)
            let soBang0 = dl.danhSachThiDuaRealtime.filter { $0.thucHien <= 0 && $0.target > 0 }.count

            d4.append(DongExcel([
                .chu("", kieu: .dongTongKetChu),
                .chu("TỔNG KẾT REALTIME (\(dl.danhSachThiDuaRealtime.count) NGÀNH)", kieu: .dongTongKetChu),
                .chu("-", kieu: .dongTongKetChu),
                .congThuc("SUM(D\(dongBatDauS4):D\(rCuoi))", giaTriTam: tongTH, kieu: .dongTongKetSo),
                .congThuc("SUM(E\(dongBatDauS4):E\(rCuoi))", giaTriTam: tongTG, kieu: .dongTongKetSo),
                .congThuc("SUM(F\(dongBatDauS4):F\(rCuoi))", giaTriTam: tongThieu, kieu: .dongTongKetSo),
                .congThuc("AVERAGE(G\(dongBatDauS4):G\(rCuoi))", giaTriTam: tbHT, kieu: .dongTongKetPhanTram),
                .chu("Còn \(soBang0) ngành = 0", kieu: .dongTongKetChu),
                .chu("Ưu tiên xoá các ngành = 0 trước 15:00 và chốt dứt điểm các ngành > 70%", kieu: .dongTongKetChu)
            ], chieuCao: 27))
        }

        let sheet4 = CauHinhSheetExcel(
            tenSheet: "4_ThiDua_Realtime",
            doRongCot: [7, 30, 8, 16, 15, 16, 16, 20, 44],
            cacDong: d4,
            cacGopO: merge4,
            dongCoDinh: 3
        )

        // SHEET 5: BẢNG XẾP HẠNG & ĐÁNH GIÁ CHI TIẾT 16 NHÂN VIÊN
        var d5: [DongExcel] = []
        var merge5: [String] = []
        let soCotS5 = 13
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: .luyKe)
        let mapDTLK = Dictionary(uniqueKeysWithValues: dl.doanhThuNhanVien.map { (KhoDuLieu.chuanHoaMaNV($0.maNV), $0) })
        let mapDTRT = Dictionary(uniqueKeysWithValues: dl.doanhThuNhanVienRealtime.map { (KhoDuLieu.chuanHoaMaNV($0.maNV), $0) })

        d5.append(DongExcel(taoHangGop("BẢNG XẾP HẠNG CHI TIẾT NHÂN VIÊN & ĐÁNH GIÁ AI GEMINI (\(ngayStr))", soCot: soCotS5, kieu: .bannerChinh), chieuCao: 32))
        merge5.append("A1:M1")

        d5.append(DongExcel(taoHangGop("Tổng nhân sự: \(dsNV.count) NV • Xếp hạng theo Số môn đạt & % Hoàn thành trung bình • Tích hợp đánh giá kèm cặp cá nhân", soCot: soCotS5, kieu: .bannerPhu), chieuCao: 24))
        merge5.append("A2:M2")

        d5.append(DongExcel([
            .chu("Hạng", kieu: .headerBang),
            .chu("Mã NV", kieu: .headerBang),
            .chu("Họ tên Nhân viên", kieu: .headerBang),
            .chu("Số môn Đạt", kieu: .headerBang),
            .chu("Tổng môn Giao", kieu: .headerBang),
            .chu("Tỷ lệ môn Đạt", kieu: .headerBang),
            .chu("% HT Trung bình", kieu: .headerBang),
            .chu("DT Thực Lũy kế", kieu: .headerBang),
            .chu("DT QĐ Lũy kế", kieu: .headerBang),
            .chu("DT QĐ Realtime", kieu: .headerBang),
            .chu("Số đơn LK", kieu: .headerBang),
            .chu("Xếp loại năng lực", kieu: .headerBang),
            .chu("Đánh giá & Hướng kèm cặp từ AI Gemini", kieu: .headerBang)
        ], chieuCao: 28))

        let dongBatDauS5 = 4
        for (i, nv) in dsNV.enumerated() {
            let r = dongBatDauS5 + i
            let ma = KhoDuLieu.chuanHoaMaNV(nv.nhanVien.maNV)
            let dtLK = mapDTLK[ma]
            let dtRT = mapDTRT[ma]
            let tyLeMon = nv.tongMonGiao > 0 ? (Double(nv.soMonDat) / Double(nv.tongMonGiao) * 100.0) : 0
            let xepLoai: String
            let kieuXL: KieuOExcel
            if nv.phanTramHTTB >= 85 || tyLeMon >= 60 {
                xepLoai = "🟢 Tốt (Hạng \(i + 1))"
                kieuXL = .trangThaiTot
            } else if nv.phanTramHTTB >= 60 || tyLeMon >= 35 {
                xepLoai = "🟡 Khá - TB"
                kieuXL = .trangThaiKha
            } else {
                xepLoai = "🔴 Cần kèm sát"
                kieuXL = .trangThaiYeu
            }
            let nxNV = hoSo.nhanXetNhanVien[nv.nhanVien.maNV]
                ?? hoSo.nhanXetNhanVien[nv.nhanVien.hoTen]
                ?? "Đạt \(nv.soMonDat)/\(nv.tongMonGiao) môn (TB \(nv.phanTramHTTB.chuoiPhanTram))."

            d5.append(DongExcel([
                .nguyen(i + 1, kieu: .canGiua),
                .chu(nv.nhanVien.maNV, kieu: .canGiua),
                .chu(nv.nhanVien.hoTen, kieu: .inDam),
                .nguyen(nv.soMonDat, kieu: .soNguyen),
                .nguyen(nv.tongMonGiao, kieu: .soNguyen),
                .congThuc("IF(E\(r)>0,D\(r)/E\(r)*100,0)", giaTriTam: tyLeMon, kieu: .phanTram),
                .phanTram(nv.phanTramHTTB),
                .so(dtLK?.doanhThuThuc ?? 0),
                .so(dtLK?.doanhThuQD ?? nv.doanhThuQD),
                .so(dtRT?.doanhThuQD ?? 0),
                .so(dtLK?.soLuong ?? nv.soLuongDon, kieu: .soNguyen),
                .chu(xepLoai, kieu: kieuXL),
                .chu(nxNV, kieu: (i % 2 == 1) ? .vanBanXenKe : .macDinh)
            ], chieuCao: 26))
        }

        if !dsNV.isEmpty {
            let rCuoi = dongBatDauS5 + dsNV.count - 1
            let tbMonDat = Double(dsNV.map(\.soMonDat).reduce(0, +)) / Double(dsNV.count)
            let tbTongMon = Double(dsNV.map(\.tongMonGiao).reduce(0, +)) / Double(dsNV.count)
            let tbHT = dsNV.map(\.phanTramHTTB).reduce(0, +) / Double(dsNV.count)
            let tongDTThuc = dsNV.map { mapDTLK[KhoDuLieu.chuanHoaMaNV($0.nhanVien.maNV)]?.doanhThuThuc ?? 0 }.reduce(0, +)
            let tongDTQD = dsNV.map { mapDTLK[KhoDuLieu.chuanHoaMaNV($0.nhanVien.maNV)]?.doanhThuQD ?? $0.doanhThuQD }.reduce(0, +)
            let tongDTRT = dsNV.map { mapDTRT[KhoDuLieu.chuanHoaMaNV($0.nhanVien.maNV)]?.doanhThuQD ?? 0 }.reduce(0, +)
            let tongDon = dsNV.map { mapDTLK[KhoDuLieu.chuanHoaMaNV($0.nhanVien.maNV)]?.soLuong ?? $0.soLuongDon }.reduce(0, +)

            d5.append(DongExcel([
                .chu("", kieu: .dongTongKetChu),
                .chu("-", kieu: .dongTongKetChu),
                .chu("TỔNG / TRUNG BÌNH ĐỘI NGŨ (\(dsNV.count) NV)", kieu: .dongTongKetChu),
                .congThuc("AVERAGE(D\(dongBatDauS5):D\(rCuoi))", giaTriTam: tbMonDat, kieu: .dongTongKetSo),
                .congThuc("AVERAGE(E\(dongBatDauS5):E\(rCuoi))", giaTriTam: tbTongMon, kieu: .dongTongKetSo),
                .congThuc("AVERAGE(F\(dongBatDauS5):F\(rCuoi))", giaTriTam: tbTongMon > 0 ? (tbMonDat / tbTongMon * 100) : 0, kieu: .dongTongKetPhanTram),
                .congThuc("AVERAGE(G\(dongBatDauS5):G\(rCuoi))", giaTriTam: tbHT, kieu: .dongTongKetPhanTram),
                .congThuc("SUM(H\(dongBatDauS5):H\(rCuoi))", giaTriTam: tongDTThuc, kieu: .dongTongKetSo),
                .congThuc("SUM(I\(dongBatDauS5):I\(rCuoi))", giaTriTam: tongDTQD, kieu: .dongTongKetSo),
                .congThuc("SUM(J\(dongBatDauS5):J\(rCuoi))", giaTriTam: tongDTRT, kieu: .dongTongKetSo),
                .congThuc("SUM(K\(dongBatDauS5):K\(rCuoi))", giaTriTam: tongDon, kieu: .dongTongKetSo),
                .chu("Đội ngũ ĐMX", kieu: .dongTongKetChu),
                .chu("Phân công nhóm Tốt kèm cặp nhóm Cần kèm sát theo từng ngành hàng", kieu: .dongTongKetChu)
            ], chieuCao: 27))
        }

        let sheet5 = CauHinhSheetExcel(
            tenSheet: "5_XepHang_16NhanVien",
            doRongCot: [7, 12, 24, 12, 13, 14, 15, 16, 16, 16, 12, 18, 46],
            cacDong: d5,
            cacGopO: merge5,
            dongCoDinh: 3
        )

        // SHEET 6: BÁO CÁO SỨC KHỎE ĐỘI NGŨ, TOP 5 YẾU LIÊN TIẾP & MA TRẬN NHIỆT NGÀY
        var d6: [DongExcel] = []
        var merge6: [String] = []
        let cacNhanNgay = bcSucKhoe.cacNhanNgayTheoDoi
        let soCotS6 = max(9, 7 + cacNhanNgay.count)
        let cotCuoiS6 = tenCotExcel(soCotS6 - 1)

        d6.append(DongExcel(taoHangGop("BÁO CÁO SỨC KHỎE ĐỘI NGŨ & CẢNH BÁO TOP 5 NHÂN VIÊN YẾU LIÊN TIẾP (\(ngayStr))", soCot: soCotS6, kieu: .bannerChinh), chieuCao: 32))
        merge6.append("A1:\(cotCuoiS6)1")

        d6.append(DongExcel(taoHangGop("Điểm Sức khỏe TB Đội ngũ: \(String(format: "%.1f%%", bcSucKhoe.diemTrungBinhDoiNgu)) • 🟢 Khỏe (>=75%): \(bcSucKhoe.soNVKhoe) NV • 🟡 Trung bình (55-74%): \(bcSucKhoe.soNVTrungBinh) NV • 🔴 Yếu (<55%): \(bcSucKhoe.soNVYeu) NV", soCot: soCotS6, kieu: .bannerPhu), chieuCao: 24))
        merge6.append("A2:\(cotCuoiS6)2")

        let rMucTop5 = d6.count + 1
        d6.append(DongExcel(taoHangGop("🚨 CẢNH BÁO TOP 5 NHÂN VIÊN YẾU NHIỀU NGÀY LIÊN TỤC (CẦN KÈM CẶP 1-1 NGAY TRONG CA)", soCot: soCotS6, kieu: .tieuDeMuc), chieuCao: 25))
        merge6.append("A\(rMucTop5):\(cotCuoiS6)\(rMucTop5)")

        d6.append(DongExcel([
            .chu("Mức Cảnh Báo", kieu: .headerBang),
            .chu("Mã NV", kieu: .headerBang),
            .chu("Họ tên Nhân viên", kieu: .headerBang),
            .chu("Điểm Sức khỏe", kieu: .headerBang),
            .chu("Chuỗi ngày yếu", kieu: .headerBang),
            .chu("Số môn Đạt / Giao", kieu: .headerBang),
            .chu("Các ngành hàng yếu nhất cần kèm cặp", kieu: .headerBang),
            .chu("Chỉ đạo kèm cặp từ AI Gemini", kieu: .headerBang),
            .chu("Cam kết hoàn thành", kieu: .headerBang)
        ], chieuCao: 28))

        for (idx, hs) in bcSucKhoe.top5CanhBaoYeu.enumerated() {
            let monYeu = hs.cacMonYeuNhat.isEmpty ? "Cần rà soát các môn = 0" : hs.cacMonYeuNhat.joined(separator: ", ")
            let nxAI = hoSo.nhanXetNhanVien[hs.nhanVien.maNV] ?? "Kèm cặp 1-1 đầu ca, yêu cầu mở điểm ít nhất 2 môn đang bằng 0 trong hôm nay."
            d6.append(DongExcel([
                .chu("🚨 Cảnh báo #\(idx + 1)", kieu: .trangThaiYeu),
                .chu(hs.nhanVien.maNV, kieu: .canGiua),
                .chu(hs.nhanVien.hoTen, kieu: .inDam),
                .phanTram(hs.diemSucKhoe, kieu: .trangThaiYeu),
                .chu(hs.chuoiCanhBaoYeu, kieu: .trangThaiYeu),
                .chu("\(hs.tongHopHienTai.soMonDat)/\(hs.tongHopHienTai.tongMonGiao) môn", kieu: .canGiua),
                .chu(monYeu, kieu: .macDinh),
                .chu(nxAI, kieu: .macDinh),
                .chu("Kiểm tra kết ca", kieu: .canGiua)
            ], chieuCao: 26))
        }

        d6.append(DongExcel([], chieuCao: 10))

        let rMucMaTran = d6.count + 1
        d6.append(DongExcel(taoHangGop("🌡️ BẢNG MA TRẬN NHIỆT (HEATMAP) ĐIỂM SỨC KHỎE TOÀN ĐỘI NGŨ THEO NGÀY", soCot: soCotS6, kieu: .tieuDeMuc), chieuCao: 25))
        merge6.append("A\(rMucMaTran):\(cotCuoiS6)\(rMucMaTran)")

        var headerMaTran: [OExcel] = [
            .chu("Hạng", kieu: .headerBang),
            .chu("Mã NV", kieu: .headerBang),
            .chu("Họ tên Nhân viên", kieu: .headerBang),
            .chu("Điểm SK Hiện tại", kieu: .headerBang),
            .chu("Phân tầng", kieu: .headerBang),
            .chu("Xu hướng", kieu: .headerBang),
            .chu("Chuỗi yếu LT", kieu: .headerBang)
        ]
        for nhan in cacNhanNgay {
            headerMaTran.append(.chu("Ngày \(nhan)", kieu: .headerBang))
        }
        d6.append(DongExcel(headerMaTran, chieuCao: 28))

        for (idx, hs) in bcSucKhoe.danhSachTatCa.enumerated() {
            let kieuMuc: KieuOExcel
            switch hs.mucDo {
            case .khoe: kieuMuc = .trangThaiTot
            case .trungBinh: kieuMuc = .trangThaiKha
            case .yeu, .chuaCoSo: kieuMuc = .trangThaiYeu
            }
            var oDong: [OExcel] = [
                .nguyen(idx + 1, kieu: .canGiua),
                .chu(hs.nhanVien.maNV, kieu: .canGiua),
                .chu(hs.nhanVien.hoTen, kieu: .inDam),
                .phanTram(hs.diemSucKhoe, kieu: kieuMuc),
                .chu("\(hs.mucDo.kyHieu) \(hs.mucDo.nhan)", kieu: kieuMuc),
                .chu(hs.nhanXuHuong, kieu: .canGiua),
                .chu(hs.soNgayYeuLienTuc > 0 ? "\(hs.soNgayYeuLienTuc) ngày" : "0", kieu: hs.soNgayYeuLienTuc >= 2 ? .trangThaiYeu : .canGiua)
            ]
            let mapNgay = Dictionary(uniqueKeysWithValues: hs.lichSuNgay.map { ($0.nhanNgay, $0) })
            for nhan in cacNhanNgay {
                if let dNgay = mapNgay[nhan] {
                    let kNgay: KieuOExcel
                    switch dNgay.mucDo {
                    case .khoe: kNgay = .trangThaiTot
                    case .trungBinh: kNgay = .trangThaiKha
                    case .yeu: kNgay = .trangThaiYeu
                    case .chuaCoSo: kNgay = .canGiua
                    }
                    oDong.append(.phanTram(dNgay.diemSucKhoe, kieu: kNgay))
                } else {
                    oDong.append(.chu("-", kieu: .canGiua))
                }
            }
            d6.append(DongExcel(oDong, chieuCao: 24))
        }

        var doRongS6: [Double] = [14, 12, 24, 15, 18, 14, 28, 38, 16]
        while doRongS6.count < soCotS6 {
            doRongS6.append(12)
        }
        let sheet6 = CauHinhSheetExcel(
            tenSheet: "6_SucKhoe_CanhBaoNV",
            doRongCot: doRongS6,
            cacDong: d6,
            cacGopO: merge6,
            dongCoDinh: 2
        )

        // SHEET 7: LỊCH SỬ DOANH THU REALTIME THEO NGÀY TRONG THÁNG & DỰ BÁO
        var d7: [DongExcel] = []
        var merge7: [String] = []
        let soCotS7 = 8
        let dsNgayRT = KhoDuLieu.dungChung.danhSachRealtimeTheoNgayTrongThang(cho: ngay)

        d7.append(DongExcel(taoHangGop("BẢNG THEO DÕI DOANH THU REALTIME THEO NGÀY TRONG THÁNG & DỰ KIẾN CUỐI THÁNG", soCot: soCotS7, kieu: .bannerChinh), chieuCao: 32))
        merge7.append("A1:H1")

        d7.append(DongExcel(taoHangGop("Mục tiêu QĐ Tháng: \(duBao.mucTieuThang.chuoiSoGonVN) tr • Định mức chuẩn: \(duBao.mucTieuMoiNgay.chuoiSoGonVN) tr/ngày • Đã cập nhật: \(duBao.soNgayCoRealtime)/\(duBao.soNgayTrongThang) ngày", soCot: soCotS7, kieu: .bannerPhu), chieuCao: 24))
        merge7.append("A2:H2")

        d7.append(DongExcel([
            .chu("Ngày", kieu: .headerBang),
            .chu("Mã ngày", kieu: .headerBang),
            .chu("Doanh thu Thực (Tr)", kieu: .headerBang),
            .chu("Doanh thu Quy đổi (Tr)", kieu: .headerBang),
            .chu("Mục tiêu QĐ Ngày (Tr)", kieu: .headerBang),
            .chu("Chênh lệch Ngày (Tr)", kieu: .headerBang),
            .chu("% Hoàn thành Ngày", kieu: .headerBang),
            .chu("Đánh giá nhịp độ ngày", kieu: .headerBang)
        ], chieuCao: 28))

        let dongBatDauS7 = 4
        var soDongRT = 0
        for item in dsNgayRT where item.coDuLieu || item.khoaNgay <= dl.khoaNgay {
            let r = dongBatDauS7 + soDongRT
            soDongRT += 1
            let mtNgay = item.doanhThu.targetQuyDoi > 0 ? item.doanhThu.targetQuyDoi : duBao.mucTieuMoiNgay
            let chenh = item.doanhThuQuyDoi - mtNgay
            let ptNgay = mtNgay > 0 ? (item.doanhThuQuyDoi / mtNgay * 100.0) : item.doanhThu.phanTramHTQDDuKienHienThi
            let danhGia: String
            let kieuDG: KieuOExcel
            if !item.coDuLieu {
                danhGia = "⚪ Chưa nhập số Realtime"
                kieuDG = .canGiua
            } else if ptNgay >= 100 {
                danhGia = "🟢 Vượt định mức ngày (+\(max(0, chenh).chuoiSoGonVN) tr)"
                kieuDG = .trangThaiTot
            } else if ptNgay >= 85 {
                danhGia = "🟡 Bám sát định mức (\(ptNgay.chuoiPhanTram))"
                kieuDG = .trangThaiKha
            } else {
                danhGia = "🔴 Hụt định mức ngày (\(chenh.chuoiSoGonVN) tr)"
                kieuDG = .trangThaiYeu
            }

            d7.append(DongExcel([
                .chu("Ngày \(String(format: "%02d", item.ngayTrongThang))", kieu: .canGiua),
                .chu(item.khoaNgay, kieu: .canGiua),
                .so(item.doanhThuThuc),
                .so(item.doanhThuQuyDoi),
                .so(mtNgay),
                .congThuc("D\(r)-E\(r)", giaTriTam: chenh),
                .congThuc("IF(E\(r)>0,D\(r)/E\(r)*100,0)", giaTriTam: ptNgay, kieu: .phanTram),
                .chu(danhGia, kieu: kieuDG)
            ], chieuCao: 24))
        }

        if soDongRT > 0 {
            let rCuoi = dongBatDauS7 + soDongRT - 1
            d7.append(DongExcel([
                .chu("TỔNG", kieu: .dongTongKetChu),
                .chu("\(duBao.soNgayCoRealtime) ngày có số", kieu: .dongTongKetChu),
                .congThuc("SUM(C\(dongBatDauS7):C\(rCuoi))", giaTriTam: duBao.tongDTThucRealtime, kieu: .dongTongKetSo),
                .congThuc("SUM(D\(dongBatDauS7):D\(rCuoi))", giaTriTam: duBao.tongDTQDRealtime, kieu: .dongTongKetSo),
                .congThuc("SUM(E\(dongBatDauS7):E\(rCuoi))", giaTriTam: duBao.mucTieuMoiNgay * Double(soDongRT), kieu: .dongTongKetSo),
                .congThuc("SUM(F\(dongBatDauS7):F\(rCuoi))", giaTriTam: duBao.tongDTQDRealtime - duBao.mucTieuMoiNgay * Double(soDongRT), kieu: .dongTongKetSo),
                .phanTram(duBao.phanTramHTQDDuKien, kieu: .dongTongKetPhanTram),
                .chu("Tổng lũy kế từ các ngày có Realtime", kieu: .dongTongKetChu)
            ], chieuCao: 26))

            d7.append(DongExcel([
                .chu("TB / NGÀY", kieu: .dongTongKetChu),
                .chu("Bình quân ngày", kieu: .dongTongKetChu),
                .so(duBao.trungBinhThucMoiNgay, kieu: .dongTongKetSo),
                .so(duBao.trungBinhQDMoiNgay, kieu: .dongTongKetSo),
                .so(duBao.mucTieuMoiNgay, kieu: .dongTongKetSo),
                .so(duBao.trungBinhQDMoiNgay - duBao.mucTieuMoiNgay, kieu: .dongTongKetSo),
                .phanTram(duBao.phanTramHTQDDuKien, kieu: .dongTongKetPhanTram),
                .chu("Nhịp độ bình quân thực tế mỗi ngày", kieu: .dongTongKetChu)
            ], chieuCao: 26))

            d7.append(DongExcel([
                .chu("DK CUỐI THÁNG", kieu: .dongTongKetChu),
                .chu("\(duBao.soNgayTrongThang) ngày tháng", kieu: .dongTongKetChu),
                .so(duBao.duKienThucCuoiThang, kieu: .dongTongKetSo),
                .so(duBao.duKienQDCuoiThang, kieu: .dongTongKetSo),
                .so(duBao.mucTieuThang, kieu: .dongTongKetSo),
                .so(duBao.duKienQDCuoiThang - duBao.mucTieuThang, kieu: .dongTongKetSo),
                .phanTram(duBao.phanTramHTQDDuKien, kieu: .dongTongKetPhanTram),
                .chu("Dự kiến hoàn thành cuối tháng theo tốc độ hiện tại", kieu: .dongTongKetChu)
            ], chieuCao: 26))
        }

        let sheet7 = CauHinhSheetExcel(
            tenSheet: "7_LichSu_RealtimeThang",
            doRongCot: [12, 14, 18, 20, 18, 18, 18, 36],
            cacDong: d7,
            cacGopO: merge7,
            dongCoDinh: 3
        )

        let tatCaSheet = [sheet1, sheet2, sheet3, sheet4, sheet5, sheet6, sheet7]

        var contentTypesLines = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\">",
            "<Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>",
            "<Default Extension=\"xml\" ContentType=\"application/xml\"/>",
            "<Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>",
            "<Override PartName=\"/xl/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml\"/>"
        ]
        for idx in 1...tatCaSheet.count {
            contentTypesLines.append("<Override PartName=\"/xl/worksheets/sheet\(idx).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>")
        }
        contentTypesLines.append("</Types>")
        let contentTypes = contentTypesLines.joined(separator: "\n")

        let relsRoot = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
            "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/>",
            "</Relationships>"
        ].joined(separator: "\n")

        var workbookLines = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\">",
            "<sheets>"
        ]
        for (idx, sh) in tatCaSheet.enumerated() {
            let sId = idx + 1
            workbookLines.append("<sheet name=\"\(thoatXML(sh.tenSheet))\" sheetId=\"\(sId)\" r:id=\"rId\(sId)\"/>")
        }
        workbookLines.append("</sheets>")
        workbookLines.append("</workbook>")
        let workbookXML = workbookLines.joined(separator: "\n")

        var wbRelsLines = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
        ]
        for idx in 1...tatCaSheet.count {
            wbRelsLines.append("<Relationship Id=\"rId\(idx)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\(idx).xml\"/>")
        }
        wbRelsLines.append("<Relationship Id=\"rId\(tatCaSheet.count + 1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/>")
        wbRelsLines.append("</Relationships>")
        let workbookRels = wbRelsLines.joined(separator: "\n")

        let stylesXML = taoStylesXMLChuyenNghiep()

        var cacTep: [(String, Data)] = [
            ("[Content_Types].xml", Data(contentTypes.utf8)),
            ("_rels/.rels", Data(relsRoot.utf8)),
            ("xl/workbook.xml", Data(workbookXML.utf8)),
            ("xl/_rels/workbook.xml.rels", Data(workbookRels.utf8)),
            ("xl/styles.xml", Data(stylesXML.utf8))
        ]
        for (idx, sh) in tatCaSheet.enumerated() {
            let xml = taoSheetXMLNangCao(sh)
            cacTep.append(("xl/worksheets/sheet\(idx + 1).xml", Data(xml.utf8)))
        }

        let duLieuZip = dongGoiZipStore(cacTep: cacTep)
        let tenTep = "BaoCao-DMX-ChiTiet-\(dl.khoaNgay).xlsx"
        let duongDan = FileManager.default.temporaryDirectory.appendingPathComponent(tenTep)
        do {
            try duLieuZip.write(to: duongDan, options: .atomic)
            return duongDan
        } catch {
            return nil
        }
    }

    // MARK: - Xuất File PowerPoint (.pptx) 6 Slide Thiết Kế Đồ Họa Chuyên Nghiệp

    static func xuatFilePowerPointPPTX(
        ngay: Date,
        noiDungPhanTich: String,
        yeuCauNguoiDung: String = "",
        hoSoAI: HoSoBaoCaoOfficeAI? = nil
    ) -> URL? {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let donVi = dl.thongTinDonVi.isEmpty ? "Siêu thị Điện Máy Xanh" : dl.thongTinDonVi
        let s = KhoDuLieu.dungChung.taoSoLieuBanTin(cho: ngay, khung: KhungBanTin.theoGio())
        let duBao = KhoDuLieu.dungChung.tinhDuBaoQuyDoiTuRealtime(cho: ngay, cheDoDangXem: .luyKe)
        let bcSK = KhoDuLieu.dungChung.tinhBaoCaoSucKhoeNhanVien(den: ngay, cheDo: .luyKe)
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: .luyKe)

        let yc = yeuCauNguoiDung.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai.trimmingCharacters(in: .whitespacesAndNewlines)
            : yeuCauNguoiDung.trimmingCharacters(in: .whitespacesAndNewlines)

        let hoSo = hoSoAI ?? HoSoBaoCaoOfficeAI.taoHoSoChuyenSauTuDuLieu(
            ngay: ngay,
            noiDungPhanTich: noiDungPhanTich,
            yeuCauNguoiDung: yc
        )

        let soNganhLK = dl.danhSachThiDua.filter { $0.target > 0 }.count
        let soDatLK = dl.danhSachThiDua.filter { $0.target > 0 && ($0.phanTramDuBao >= 100 || $0.phanTramHT >= 100) }.count

        let theKPI1: [(tieuDe: String, giaTri: String, phu: String, mauVien: String, mauNen: String)] = [
            ("DOANH THU THỰC LŨY KẾ", "\(dl.doanhThu.doanhThuThuc.chuoiSoGonVN) tr", "Target: \(dl.doanhThu.targetThuc.chuoiSoGonVN) tr", "1D4ED8", "EFF6FF"),
            ("DOANH THU QUY ĐỔI LK", "\(dl.doanhThu.doanhThuQuyDoi.chuoiSoGonVN) tr", "Target: \(dl.doanhThu.targetQuyDoi.chuoiSoGonVN) tr", "1E40AF", "DBEAFE"),
            ("% HT QĐ DỰ KIẾN THÁNG", dl.doanhThu.phanTramHTQDDuKienHienThi.chuoiPhanTram, "Còn \(s.soNgayConLai) ngày về đích", dl.doanhThu.phanTramHTQDDuKienHienThi >= 100 ? "15803D" : "B45309", dl.doanhThu.phanTramHTQDDuKienHienThi >= 100 ? "DCFCE7" : "FEF3C2"),
            ("THI ĐUA & SỨC KHỎE NV", "\(soDatLK)/\(soNganhLK) Ngành", "SK Đội ngũ: \(String(format: "%.0f%%", bcSK.diemTrungBinhDoiNgu))", "0F766E", "CCFBF1")
        ]

        let bangSlide1: [[String]] = [
            ["Hạng mục Báo cáo", "Doanh thu Thực", "Doanh thu Quy đổi", "Target Quy đổi", "% Hoàn thành", "Nhận định điều hành"],
            ["Lũy kế tháng (\(ngayStr))", "\(dl.doanhThu.doanhThuThuc.chuoiSoGonVN) tr", "\(dl.doanhThu.doanhThuQuyDoi.chuoiSoGonVN) tr", "\(dl.doanhThu.targetQuyDoi.chuoiSoGonVN) tr", dl.doanhThu.phanTramHTQDDuKienHienThi.chuoiPhanTram, hoSo.tomTatDieuHanh],
            ["Realtime trong ngày", "\(dl.doanhThuRealtime.doanhThuThuc.chuoiSoGonVN) tr", "\(dl.doanhThuRealtime.doanhThuQuyDoi.chuoiSoGonVN) tr", "\(dl.doanhThuRealtime.targetQuyDoi.chuoiSoGonVN) tr", dl.doanhThuRealtime.phanTramHTQDDuKienHienThi.chuoiPhanTram, "Lượt khách: \(Int(dl.doanhThuRealtime.luotKhach)) • Trả góp: \(dl.doanhThuRealtime.phanTramTraGop.chuoiPhanTram)"],
            ["Dự báo cuối tháng", "\(duBao.duKienThucCuoiThang.chuoiSoGonVN) tr", "\(duBao.duKienQDCuoiThang.chuoiSoGonVN) tr", "\(duBao.mucTieuThang.chuoiSoGonVN) tr", duBao.phanTramHTQDDuKien.chuoiPhanTram, "TB ngày: \(duBao.trungBinhQDMoiNgay.chuoiSoGonVN) tr / Định mức: \(duBao.mucTieuMoiNgay.chuoiSoGonVN) tr"]
        ]
        let slide1XML = taoSlideChuyenNghiepXML(
            tieuDe: hoSo.tieuDeBaoCao,
            phuDe: hoSo.phuDeBaoCao,
            theKPI: theKPI1,
            tieuDeBang: "BẢNG TỔNG HỢP CHỈ SỐ DOANH THU & DỰ BÁO ĐIỀU HÀNH",
            doRongCotBang: [1900000, 1400000, 1500000, 1500000, 1300000, 3677600],
            cacDongBang: bangSlide1,
            tieuDeHopAI: "🤖 NHẬN ĐỊNH TRỌNG TÂM TỪ AI GEMINI",
            noiDungHopAI: hoSo.phanTichTheoYeuCau
        )

        var bangSlide2: [[String]] = [
            ["STT", "Hạng mục hành động trọng tâm", "Mục tiêu số liệu cụ thể", "Người phụ trách", "Thời hạn", "Ưu tiên"]
        ]
        for (idx, hd) in hoSo.keHoachHanhDong.prefix(6).enumerated() {
            bangSlide2.append([
                String(idx + 1),
                hd.hangMuc,
                hd.mucTieuSoLieu,
                hd.nguoiPhuTrach,
                hd.thoiHan,
                hd.mucUuTien
            ])
        }
        let slide2XML = taoSlideChuyenNghiepXML(
            tieuDe: "KẾ HOẠCH HÀNH ĐỘNG & CHUYÊN ĐỀ THEO YÊU CẦU NGƯỜI DÙNG",
            phuDe: "Phân công mục tiêu cụ thể theo ca trực — \(donVi) (\(ngayStr))",
            theKPI: [],
            tieuDeBang: "BẢNG PHÂN CÔNG HÀNH ĐỘNG TRỌNG TÂM (ACTION PLAN)",
            doRongCotBang: [650000, 3100000, 3300000, 1800000, 1327600, 1100000],
            cacDongBang: bangSlide2,
            tieuDeHopAI: "📌 CHI TIẾT BẢN TIN ĐIỀU HÀNH GỬI LINE",
            noiDungHopAI: noiDungPhanTich.replacingOccurrences(of: "**", with: "")
        )

        var bangSlide3: [[String]] = [
            ["STT", "Ngành hàng", "Thực hiện", "Target", "Còn thiếu", "% Dự kiến", "Định mức/Ngày", "Giải pháp AI Gemini"]
        ]
        let ngayCon = Double(max(1, s.soNgayConLai))
        for (idx, d) in dl.danhSachThiDua.prefix(10).enumerated() {
            let thieu = max(0, d.target - d.thucHien)
            let pt = d.phanTramDuBao > 0 ? d.phanTramDuBao : d.phanTramHT
            let nx = hoSo.nhanXetNganhHang[d.tenNganhHang] ?? (pt >= 100 ? "Đạt tiến độ tốt" : "Cần đẩy \((thieu / ngayCon).chuoiSoGonVN)/ngày")
            bangSlide3.append([
                String(idx + 1),
                d.tenNganhHang,
                d.thucHien.chuoiSoGonVN,
                d.target.chuoiSoGonVN,
                thieu.chuoiSoGonVN,
                pt.chuoiPhanTram,
                (thieu / ngayCon).chuoiSoGonVN,
                nx
            ])
        }
        let slide3XML = taoSlideChuyenNghiepXML(
            tieuDe: "THI ĐUA NGÀNH HÀNG — LŨY KẾ & ĐỊNH MỨC \(s.soNgayConLai) NGÀY CUỐI THÁNG",
            phuDe: "Tổng số ngành đạt dự kiến: \(soDatLK)/\(soNganhLK) ngành • Đơn vị: \(donVi) (\(ngayStr))",
            theKPI: [],
            tieuDeBang: "BẢNG CHI TIẾT TIẾN ĐỘ NGÀNH HÀNG LŨY KẾ & GIẢI PHÁP BÙ HỤT",
            doRongCotBang: [600000, 2300000, 1100000, 1100000, 1100000, 1150000, 1250000, 2677600],
            cacDongBang: bangSlide3,
            tieuDeHopAI: "💡 CHỈ ĐẠO BỨT TỐC NGÀNH HÀNG TỪ AI GEMINI",
            noiDungHopAI: hoSo.tomTatDieuHanh
        )

        var bangSlide4: [[String]] = [
            ["STT", "Ngành hàng", "ĐVT", "Thực hiện ngày", "Target ngày", "Còn thiếu", "% HT Ngày", "Trạng thái & Hành động ca"]
        ]
        for (idx, d) in dl.danhSachThiDuaRealtime.prefix(10).enumerated() {
            let thieu = max(0, d.target - d.thucHien)
            let tt = d.phanTramHT >= 100 ? "🟢 Đã đạt ngày" : (d.thucHien <= 0 ? "🔴 Đang = 0 (Mở điểm ngay)" : "🟡 Thiếu \(thieu.chuoiSoGonVN)")
            bangSlide4.append([
                String(idx + 1),
                d.tenNganhHang,
                d.loaiChiTieu.maBang,
                d.thucHien.chuoiSoGonVN,
                d.target.chuoiSoGonVN,
                thieu.chuoiSoGonVN,
                d.phanTramHT.chuoiPhanTram,
                tt
            ])
        }
        let soBang0RT = dl.danhSachThiDuaRealtime.filter { $0.thucHien <= 0 && $0.target > 0 }.count
        let slide4XML = taoSlideChuyenNghiepXML(
            tieuDe: "THI ĐUA NGÀNH HÀNG — REALTIME TRONG NGÀY (\(ngayStr))",
            phuDe: "DT Thực: \(dl.doanhThuRealtime.doanhThuThuc.chuoiSoGonVN) tr • DT QĐ: \(dl.doanhThuRealtime.doanhThuQuyDoi.chuoiSoGonVN)/\(dl.doanhThuRealtime.targetQuyDoi.chuoiSoGonVN) tr (\(dl.doanhThuRealtime.phanTramHTQDDuKienHienThi.chuoiPhanTram)) • Còn \(soBang0RT) ngành = 0",
            theKPI: [],
            tieuDeBang: "BẢNG THEO DÕI TIẾN ĐỘ REALTIME TRONG CA TRỰC",
            doRongCotBang: [600000, 2600000, 750000, 1300000, 1300000, 1250000, 1250000, 2227600],
            cacDongBang: bangSlide4,
            tieuDeHopAI: "⚡ TRỌNG TÂM CA TRỰC HÔM NAY",
            noiDungHopAI: "Ưu tiên mở điểm ngay cho \(soBang0RT) ngành hàng đang bằng 0 và đẩy dứt điểm các ngành đã đạt trên 70% mục tiêu ngày."
        )

        var bangSlide5: [[String]] = [
            ["Hạng", "Mã NV", "Họ tên Nhân viên", "Môn Đạt", "% HT TB", "DT QĐ Lũy kế", "Xếp loại", "Đánh giá & Hướng kèm cặp AI"]
        ]
        for (idx, nv) in dsNV.prefix(10).enumerated() {
            let xl = nv.phanTramHTTB >= 85 ? "🟢 Tốt" : (nv.phanTramHTTB >= 60 ? "🟡 Khá" : "🔴 Cần kèm")
            let nx = hoSo.nhanXetNhanVien[nv.nhanVien.maNV] ?? "Đạt \(nv.soMonDat)/\(nv.tongMonGiao) môn (TB \(nv.phanTramHTTB.chuoiPhanTram))"
            bangSlide5.append([
                String(idx + 1),
                nv.nhanVien.maNV,
                nv.nhanVien.hoTen,
                "\(nv.soMonDat)/\(nv.tongMonGiao)",
                nv.phanTramHTTB.chuoiPhanTram,
                "\(nv.doanhThuQD.chuoiSoGonVN) tr",
                xl,
                nx
            ])
        }
        let slide5XML = taoSlideChuyenNghiepXML(
            tieuDe: "BẢNG XẾP HẠNG NHÂN VIÊN & ĐÁNH GIÁ KÈM CẶP CÁ NHÂN",
            phuDe: "Tổng hợp \(dsNV.count) nhân viên siêu thị \(donVi) đến ngày \(ngayStr)",
            theKPI: [],
            tieuDeBang: "BẢNG XẾP HẠNG HIỆU SUẤT THI ĐUA & DOANH THU QUY ĐỔI NHÂN VIÊN",
            doRongCotBang: [650000, 1050000, 2100000, 1000000, 1100000, 1300000, 1150000, 2927600],
            cacDongBang: bangSlide5,
            tieuDeHopAI: "🏆 GHI NHẬN TOP ĐẦU & PHÂN CÔNG HỖ TRỢ ĐỒNG ĐỘI",
            noiDungHopAI: "Biểu dương Top 3 nhân sự dẫn đầu bảng tổng sắp; giao nhiệm vụ kèm cặp trực tiếp các bạn nhóm cuối bảng mở điểm các mặt hàng đang bằng 0."
        )

        var bangSlide6: [[String]] = [
            ["Cảnh báo", "Mã NV", "Họ tên Nhân viên", "Điểm SK", "Chuỗi ngày yếu", "Môn Đạt", "Các ngành hàng yếu nhất cần gỡ ngay"]
        ]
        for (idx, hs) in bcSK.top5CanhBaoYeu.enumerated() {
            bangSlide6.append([
                "🚨 Top \(idx + 1)",
                hs.nhanVien.maNV,
                hs.nhanVien.hoTen,
                "\(Int(round(hs.diemSucKhoe)))%",
                hs.chuoiCanhBaoYeu,
                "\(hs.tongHopHienTai.soMonDat)/\(hs.tongHopHienTai.tongMonGiao)",
                hs.cacMonYeuNhat.isEmpty ? "Cần xoá các môn = 0" : hs.cacMonYeuNhat.joined(separator: ", ")
            ])
        }
        if bangSlide6.count == 1 {
            for (idx, hs) in bcSK.danhSachTatCa.prefix(6).enumerated() {
                bangSlide6.append([
                    "\(hs.mucDo.kyHieu) #\(idx + 1)",
                    hs.nhanVien.maNV,
                    hs.nhanVien.hoTen,
                    "\(Int(round(hs.diemSucKhoe)))%",
                    hs.nhanXuHuong,
                    "\(hs.tongHopHienTai.soMonDat)/\(hs.tongHopHienTai.tongMonGiao)",
                    hs.cacMonYeuNhat.joined(separator: ", ")
                ])
            }
        }
        let theKPISK: [(tieuDe: String, giaTri: String, phu: String, mauVien: String, mauNen: String)] = [
            ("ĐIỂM SỨC KHỎE TB ĐỘI", String(format: "%.1f%%", bcSK.diemTrungBinhDoiNgu), "Theo dõi \(bcSK.soNgayDaTheoDoi) ngày", "1D4ED8", "EFF6FF"),
            ("NHÂN SỰ KHỎE (>=75%)", "\(bcSK.soNVKhoe) NV", "Duy trì phong độ tốt", "15803D", "DCFCE7"),
            ("TRUNG BÌNH (55–74%)", "\(bcSK.soNVTrungBinh) NV", "Cần bứt tốc thêm", "B45309", "FEF3C2"),
            ("BÁO ĐỘNG YẾU (<55%)", "\(bcSK.soNVYeu) NV", "Kèm cặp 1-1 mỗi ca", "B91C1C", "FEE2E2")
        ]
        let slide6XML = taoSlideChuyenNghiepXML(
            tieuDe: "BÁO CÁO SỨC KHỎE ĐỘI NGŨ & CẢNH BÁO 5 NHÂN VIÊN YẾU LIÊN TIẾP",
            phuDe: "Phân tích chuỗi lịch sử nhiều ngày liên tục để phát hiện nhân sự cần hỗ trợ kịp thời (\(ngayStr))",
            theKPI: theKPISK,
            tieuDeBang: "DANH SÁCH CẢNH BÁO TOP 5 NHÂN VIÊN YẾU LIÊN TIẾP & NGÀNH HÀNG CẦN KÈM CẶP",
            doRongCotBang: [1100000, 1050000, 2100000, 1000000, 1950000, 1000000, 3077600],
            cacDongBang: bangSlide6,
            tieuDeHopAI: "❤️‍🩹 PHƯƠNG ÁN KÈM CẶP NHÂN SỰ YẾU LIÊN TIẾP",
            noiDungHopAI: "Quản lý ca họp nhanh 5 phút đầu ca với nhóm cảnh báo đỏ, giao chỉ tiêu mở điểm từng ngành hàng yếu nhất và kiểm tra tiến độ lúc 12:00 & 17:00."
        )

        let cacSlideXML = [slide1XML, slide2XML, slide3XML, slide4XML, slide5XML, slide6XML]

        var contentTypesLines = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\">",
            "<Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>",
            "<Default Extension=\"xml\" ContentType=\"application/xml\"/>",
            "<Override PartName=\"/ppt/presentation.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml\"/>",
            "<Override PartName=\"/ppt/slideMasters/slideMaster1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml\"/>",
            "<Override PartName=\"/ppt/slideLayouts/slideLayout1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml\"/>"
        ]
        for idx in 1...cacSlideXML.count {
            contentTypesLines.append("<Override PartName=\"/ppt/slides/slide\(idx).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.presentationml.slide+xml\"/>")
        }
        contentTypesLines.append("</Types>")
        let contentTypes = contentTypesLines.joined(separator: "\n")

        let relsRoot = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
            "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"ppt/presentation.xml\"/>",
            "</Relationships>"
        ].joined(separator: "\n")

        var sldIdLines: [String] = []
        var presRelsLines: [String] = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
            "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster\" Target=\"slideMasters/slideMaster1.xml\"/>"
        ]
        for idx in 1...cacSlideXML.count {
            sldIdLines.append("<p:sldId id=\"\(255 + idx)\" r:id=\"rId\(idx + 1)\"/>")
            presRelsLines.append("<Relationship Id=\"rId\(idx + 1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide\" Target=\"slides/slide\(idx).xml\"/>")
        }
        presRelsLines.append("</Relationships>")

        let presentationXML = ([
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<p:presentation xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\" xmlns:p=\"http://schemas.openxmlformats.org/presentationml/2006/main\">",
            "<p:sldMasterIdLst><p:sldMasterId id=\"2147483648\" r:id=\"rId1\"/></p:sldMasterIdLst>",
            "<p:sldIdLst>"
        ] + sldIdLines + [
            "</p:sldIdLst>",
            "<p:sldSz cx=\"12192000\" cy=\"6858000\"/>",
            "<p:notesSz cx=\"6858000\" cy=\"9144000\"/>",
            "</p:presentation>"
        ]).joined(separator: "\n")

        let slideMasterXML = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<p:sldMaster xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\" xmlns:p=\"http://schemas.openxmlformats.org/presentationml/2006/main\">",
            "<p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id=\"1\" name=\"\"/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>",
            "<p:clrMap bg1=\"lt1\" tx1=\"dk1\" bg2=\"lt2\" tx2=\"dk2\" accent1=\"accent1\" accent2=\"accent2\" accent3=\"accent3\" accent4=\"accent4\" accent5=\"accent5\" accent6=\"accent6\" hlink=\"hlink\" folHlink=\"folHlink\"/>",
            "<p:sldLayoutIdLst><p:sldLayoutId id=\"2147483649\" r:id=\"rId1\"/></p:sldLayoutIdLst>",
            "</p:sldMaster>"
        ].joined(separator: "\n")

        let slideMasterRels = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
            "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout\" Target=\"../slideLayouts/slideLayout1.xml\"/>",
            "</Relationships>"
        ].joined(separator: "\n")

        let slideLayoutXML = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<p:sldLayout xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\" xmlns:p=\"http://schemas.openxmlformats.org/presentationml/2006/main\" type=\"blank\">",
            "<p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id=\"1\" name=\"\"/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>",
            "</p:sldLayout>"
        ].joined(separator: "\n")

        let slideLayoutRels = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
            "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster\" Target=\"../slideMasters/slideMaster1.xml\"/>",
            "</Relationships>"
        ].joined(separator: "\n")

        let slideRels = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">",
            "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout\" Target=\"../slideLayouts/slideLayout1.xml\"/>",
            "</Relationships>"
        ].joined(separator: "\n")

        var cacTep: [(String, Data)] = [
            ("[Content_Types].xml", Data(contentTypes.utf8)),
            ("_rels/.rels", Data(relsRoot.utf8)),
            ("ppt/presentation.xml", Data(presentationXML.utf8)),
            ("ppt/_rels/presentation.xml.rels", Data(presRelsLines.joined(separator: "\n").utf8)),
            ("ppt/slideMasters/slideMaster1.xml", Data(slideMasterXML.utf8)),
            ("ppt/slideMasters/_rels/slideMaster1.xml.rels", Data(slideMasterRels.utf8)),
            ("ppt/slideLayouts/slideLayout1.xml", Data(slideLayoutXML.utf8)),
            ("ppt/slideLayouts/_rels/slideLayout1.xml.rels", Data(slideLayoutRels.utf8))
        ]
        for (idx, sXML) in cacSlideXML.enumerated() {
            let sNum = idx + 1
            cacTep.append(("ppt/slides/slide\(sNum).xml", Data(sXML.utf8)))
            cacTep.append(("ppt/slides/_rels/slide\(sNum).xml.rels", Data(slideRels.utf8)))
        }

        let duLieuZip = dongGoiZipStore(cacTep: cacTep)
        let tenTep = "BaoCao-Slide-DMX-ChiTiet-\(dl.khoaNgay).pptx"
        let duongDan = FileManager.default.temporaryDirectory.appendingPathComponent(tenTep)
        do {
            try duLieuZip.write(to: duongDan, options: .atomic)
            return duongDan
        } catch {
            return nil
        }
    }

    // MARK: - Helpers sinh XML nâng cao cho Excel (.xlsx) & PowerPoint (.pptx)

    private static func taoHangGop(_ chu: String, soCot: Int, kieu: KieuOExcel) -> [OExcel] {
        var mang: [OExcel] = [.chu(chu, kieu: kieu)]
        if soCot > 1 {
            for _ in 1..<soCot {
                mang.append(.chu("", kieu: kieu))
            }
        }
        return mang
    }

    private static func thoatXML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private static func tenCotExcel(_ chiSo: Int) -> String {
        var n = chiSo + 1
        var ketQua = ""
        while n > 0 {
            let du = (n - 1) % 26
            ketQua = String(UnicodeScalar(65 + du)!) + ketQua
            n = (n - 1) / 26
        }
        return ketQua
    }

    private static func taoStylesXMLChuyenNghiep() -> String {
        return [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<styleSheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\">",
            "<numFmts count=\"3\">",
            "<numFmt numFmtId=\"164\" formatCode=\"#,##0.00\"/>",
            "<numFmt numFmtId=\"165\" formatCode=\"#,##0\"/>",
            "<numFmt numFmtId=\"166\" formatCode=\"0.0&quot;%&quot;\"/>",
            "</numFmts>",
            "<fonts count=\"8\">",
            "<font><sz val=\"10.5\"/><color rgb=\"FF0F172A\"/><name val=\"Arial\"/></font>",
            "<font><b/><sz val=\"10.5\"/><color rgb=\"FF0F172A\"/><name val=\"Arial\"/></font>",
            "<font><b/><sz val=\"13.5\"/><color rgb=\"FFFFFFFF\"/><name val=\"Arial\"/></font>",
            "<font><b/><sz val=\"10.5\"/><color rgb=\"FFFFFFFF\"/><name val=\"Arial\"/></font>",
            "<font><b/><sz val=\"11\"/><color rgb=\"FF1E3A8A\"/><name val=\"Arial\"/></font>",
            "<font><b/><sz val=\"10.5\"/><color rgb=\"FF15803D\"/><name val=\"Arial\"/></font>",
            "<font><b/><sz val=\"10.5\"/><color rgb=\"FFB45309\"/><name val=\"Arial\"/></font>",
            "<font><b/><sz val=\"10.5\"/><color rgb=\"FFB91C1C\"/><name val=\"Arial\"/></font>",
            "</fonts>",
            "<fills count=\"11\">",
            "<fill><patternFill patternType=\"none\"/></fill>",
            "<fill><patternFill patternType=\"gray125\"/></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FF1D4ED8\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FF1E40AF\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FFFEF3C2\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FFDBEAFE\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FFDCFCE7\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FFFEF9C3\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FFFEE2E2\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FFF8FAFC\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "<fill><patternFill patternType=\"solid\"><fgColor rgb=\"FFEEF2FF\"/><bgColor indexed=\"64\"/></patternFill></fill>",
            "</fills>",
            "<borders count=\"3\">",
            "<border><left/><right/><top/><bottom/><diagonal/></border>",
            "<border>",
            "<left style=\"thin\"><color rgb=\"FFCBD5E1\"/></left>",
            "<right style=\"thin\"><color rgb=\"FFCBD5E1\"/></right>",
            "<top style=\"thin\"><color rgb=\"FFCBD5E1\"/></top>",
            "<bottom style=\"thin\"><color rgb=\"FFCBD5E1\"/></bottom>",
            "<diagonal/>",
            "</border>",
            "<border>",
            "<left style=\"thin\"><color rgb=\"FF94A3B8\"/></left>",
            "<right style=\"thin\"><color rgb=\"FF94A3B8\"/></right>",
            "<top style=\"medium\"><color rgb=\"FF1D4ED8\"/></top>",
            "<bottom style=\"medium\"><color rgb=\"FF1D4ED8\"/></bottom>",
            "<diagonal/>",
            "</border>",
            "</borders>",
            "<cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs>",
            "<cellXfs count=\"18\">",
            "<xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"0\" fillId=\"9\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"1\" fillId=\"0\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"2\" fillId=\"2\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"4\" fillId=\"4\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"4\" fillId=\"5\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"3\" fillId=\"3\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"center\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"center\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"164\" fontId=\"0\" fillId=\"0\" borderId=\"1\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"right\" vertical=\"center\"/></xf>",
            "<xf numFmtId=\"165\" fontId=\"0\" fillId=\"0\" borderId=\"1\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"right\" vertical=\"center\"/></xf>",
            "<xf numFmtId=\"166\" fontId=\"1\" fillId=\"0\" borderId=\"1\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"right\" vertical=\"center\"/></xf>",
            "<xf numFmtId=\"166\" fontId=\"5\" fillId=\"6\" borderId=\"1\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"center\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"166\" fontId=\"6\" fillId=\"7\" borderId=\"1\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"center\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"166\" fontId=\"7\" fillId=\"8\" borderId=\"1\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"center\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"1\" fillId=\"4\" borderId=\"2\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "<xf numFmtId=\"164\" fontId=\"1\" fillId=\"4\" borderId=\"2\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"right\" vertical=\"center\"/></xf>",
            "<xf numFmtId=\"166\" fontId=\"1\" fillId=\"4\" borderId=\"2\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"right\" vertical=\"center\"/></xf>",
            "<xf numFmtId=\"0\" fontId=\"1\" fillId=\"10\" borderId=\"1\" xfId=\"0\" applyFont=\"1\" applyFill=\"1\" applyBorder=\"1\" applyAlignment=\"1\"><alignment horizontal=\"left\" vertical=\"center\" wrapText=\"1\"/></xf>",
            "</cellXfs>",
            "</styleSheet>"
        ].joined(separator: "\n")
    }

    private static func taoSheetXMLNangCao(_ cauHinh: CauHinhSheetExcel) -> String {
        var xml = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n"
        xml += "<worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\">"

        if cauHinh.dongCoDinh > 0 {
            let cellDau = "A\(cauHinh.dongCoDinh + 1)"
            xml += "<sheetViews><sheetView workbookViewId=\"0\" showGridLines=\"1\"><pane ySplit=\"\(cauHinh.dongCoDinh)\" topLeftCell=\"\(cellDau)\" activePane=\"bottomLeft\" state=\"frozen\"/></sheetView></sheetViews>"
        } else {
            xml += "<sheetViews><sheetView workbookViewId=\"0\" showGridLines=\"1\"/></sheetViews>"
        }

        if !cauHinh.doRongCot.isEmpty {
            xml += "<cols>"
            for (idx, w) in cauHinh.doRongCot.enumerated() {
                let c = idx + 1
                xml += "<col min=\"\(c)\" max=\"\(c)\" width=\"\(String(format: "%.1f", w))\" customWidth=\"1\"/>"
            }
            xml += "</cols>"
        }

        xml += "<sheetData>"
        for (rIdx, dong) in cauHinh.cacDong.enumerated() {
            let soDong = rIdx + 1
            if let h = dong.chieuCao {
                xml += "<row r=\"\(soDong)\" ht=\"\(String(format: "%.1f", h))\" customHeight=\"1\">"
            } else {
                xml += "<row r=\"\(soDong)\">"
            }
            for (cIdx, o) in dong.cacO.enumerated() {
                let ref = "\(tenCotExcel(cIdx))\(soDong)"
                let sAttr = " s=\"\(o.kieu.rawValue)\""
                switch o.giaTri {
                case .chu(let str):
                    xml += "<c r=\"\(ref)\" t=\"inlineStr\"\(sAttr)><is><t>\(thoatXML(str))</t></is></c>"
                case .so(let val):
                    let vSafe = val.isFinite ? val : 0
                    xml += "<c r=\"\(ref)\" t=\"n\"\(sAttr)><v>\(String(format: "%.4f", vSafe))</v></c>"
                case .congThuc(let f, let valTam):
                    let vSafe = valTam.isFinite ? valTam : 0
                    xml += "<c r=\"\(ref)\" t=\"n\"\(sAttr)><f>\(thoatXML(f))</f><v>\(String(format: "%.4f", vSafe))</v></c>"
                }
            }
            xml += "</row>"
        }
        xml += "</sheetData>"

        if !cauHinh.cacGopO.isEmpty {
            xml += "<mergeCells count=\"\(cauHinh.cacGopO.count)\">"
            for m in cauHinh.cacGopO {
                xml += "<mergeCell ref=\"\(m)\"/>"
            }
            xml += "</mergeCells>"
        }

        xml += "</worksheet>"
        return xml
    }

    private static func taoSlideChuyenNghiepXML(
        tieuDe: String,
        phuDe: String,
        theKPI: [(tieuDe: String, giaTri: String, phu: String, mauVien: String, mauNen: String)],
        tieuDeBang: String,
        doRongCotBang: [Int],
        cacDongBang: [[String]],
        tieuDeHopAI: String,
        noiDungHopAI: String
    ) -> String {
        var shapesXML = ""
        var shapeId = 2

        shapesXML += taoHinhChuNhatPPTX(
            id: shapeId, ten: "BgSlide",
            x: 0, y: 0, cx: 12192000, cy: 6858000,
            mauNen: "F8FAFC", mauVien: nil,
            cacDoan: []
        )
        shapeId += 1

        shapesXML += taoHinhChuNhatPPTX(
            id: shapeId, ten: "HeaderBanner",
            x: 0, y: 0, cx: 12192000, cy: 880000,
            mauNen: "1D4ED8", mauVien: nil,
            cacDoan: [
                (tieuDe, 1900, true, "FFFFFF"),
                (phuDe, 1100, false, "FEF3C2")
            ]
        )
        shapeId += 1

        shapesXML += taoHinhChuNhatPPTX(
            id: shapeId, ten: "GoldAccent",
            x: 0, y: 880000, cx: 12192000, cy: 48000,
            mauNen: "FACC15", mauVien: nil,
            cacDoan: []
        )
        shapeId += 1

        var yHienTai = 1020000

        if !theKPI.isEmpty {
            let leX = 457200
            let khoangCach = 160000
            let soThe = min(4, theKPI.count)
            let rongThe = (11277600 - khoangCach * (soThe - 1)) / soThe
            let caoThe = 820000

            for (idx, the) in theKPI.prefix(4).enumerated() {
                let xThe = leX + idx * (rongThe + khoangCach)
                shapesXML += taoHinhChuNhatPPTX(
                    id: shapeId, ten: "KPICard_\(idx + 1)",
                    x: xThe, y: yHienTai, cx: rongThe, cy: caoThe,
                    mauNen: the.mauNen, mauVien: the.mauVien, boGoc: true,
                    cacDoan: [
                        (the.tieuDe, 950, true, "475569"),
                        (the.giaTri, 1750, true, the.mauVien),
                        (the.phu, 950, false, "334155")
                    ]
                )
                shapeId += 1
            }
            yHienTai += caoThe + 120000
        }

        let caoHopAI = 1280000
        let caoBangToiDa = max(1800000, 6858000 - yHienTai - caoHopAI - 260000)

        shapesXML += taoBangDrawingMLPPTX(
            id: shapeId,
            ten: "DataTable",
            x: 457200,
            y: yHienTai,
            cx: 11277600,
            cy: caoBangToiDa,
            doRongCot: doRongCotBang,
            cacDong: cacDongBang
        )
        shapeId += 1

        let yHopAI = 6858000 - caoHopAI - 120000
        let cacDongAI = noiDungHopAI
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(5)
        var doanAI: [(String, Int, Bool, String)] = [
            (tieuDeHopAI, 1150, true, "1E3A8A")
        ]
        for d in cacDongAI {
            let rutGon = d.count > 195 ? String(d.prefix(192)) + "..." : d
            doanAI.append((rutGon, 1000, false, "0F172A"))
        }

        shapesXML += taoHinhChuNhatPPTX(
            id: shapeId, ten: "AIInsightBox",
            x: 457200, y: yHopAI, cx: 11277600, cy: caoHopAI,
            mauNen: "EFF6FF", mauVien: "93C5FD", boGoc: true,
            cacDoan: doanAI
        )

        return [
            "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>",
            "<p:sld xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\" xmlns:p=\"http://schemas.openxmlformats.org/presentationml/2006/main\">",
            "<p:cSld><p:spTree>",
            "<p:nvGrpSpPr><p:cNvPr id=\"1\" name=\"\"/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>",
            "<p:grpSpPr><a:xfrm><a:off x=\"0\" y=\"0\"/><a:ext cx=\"0\" cy=\"0\"/><a:chOff x=\"0\" y=\"0\"/><a:chExt cx=\"0\" cy=\"0\"/></a:xfrm></p:grpSpPr>",
            shapesXML,
            "</p:spTree></p:cSld>",
            "</p:sld>"
        ].joined(separator: "\n")
    }

    private static func taoHinhChuNhatPPTX(
        id: Int,
        ten: String,
        x: Int,
        y: Int,
        cx: Int,
        cy: Int,
        mauNen: String,
        mauVien: String?,
        boGoc: Bool = false,
        cacDoan: [(chu: String, coChu: Int, inDam: Bool, mauChu: String)]
    ) -> String {
        let prst = boGoc ? "roundRect" : "rect"
        let vienXML: String
        if let v = mauVien {
            vienXML = "<a:ln w=\"15875\"><a:solidFill><a:srgbClr val=\"\(v)\"/></a:solidFill></a:ln>"
        } else {
            vienXML = "<a:ln><a:noFill/></a:ln>"
        }

        var doanXML = ""
        if cacDoan.isEmpty {
            doanXML = "<a:p><a:endParaRPr lang=\"vi-VN\"/></a:p>"
        } else {
            for d in cacDoan {
                let bAttr = d.inDam ? " b=\"1\"" : ""
                doanXML += "<a:p><a:r><a:rPr lang=\"vi-VN\" sz=\"\(d.coChu)\"\(bAttr)><a:solidFill><a:srgbClr val=\"\(d.mauChu)\"/></a:solidFill></a:rPr><a:t>\(thoatXML(d.chu))</a:t></a:r></a:p>"
            }
        }

        return [
            "<p:sp>",
            "<p:nvSpPr><p:cNvPr id=\"\(id)\" name=\"\(thoatXML(ten))\"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr>",
            "<p:spPr>",
            "<a:xfrm><a:off x=\"\(x)\" y=\"\(y)\"/><a:ext cx=\"\(cx)\" cy=\"\(cy)\"/></a:xfrm>",
            "<a:prstGeom prst=\"\(prst)\"><a:avLst/></a:prstGeom>",
            "<a:solidFill><a:srgbClr val=\"\(mauNen)\"/></a:solidFill>",
            vienXML,
            "</p:spPr>",
            "<p:txBody><a:bodyPr wrap=\"square\" lIns=\"110000\" tIns=\"75000\" rIns=\"110000\" bIns=\"75000\" anchor=\"ctr\"/><a:lstStyle/>\(doanXML)</p:txBody>",
            "</p:sp>"
        ].joined(separator: "")
    }

    private static func taoBangDrawingMLPPTX(
        id: Int,
        ten: String,
        x: Int,
        y: Int,
        cx: Int,
        cy: Int,
        doRongCot: [Int],
        cacDong: [[String]]
    ) -> String {
        guard !cacDong.isEmpty, !doRongCot.isEmpty else { return "" }
        let soCot = doRongCot.count
        let caoDong = max(260000, cy / max(1, cacDong.count))

        var gridCols = ""
        for w in doRongCot {
            gridCols += "<a:gridCol w=\"\(w)\"/>"
        }

        var rowsXML = ""
        for (rIdx, dong) in cacDong.enumerated() {
            let laHeader = (rIdx == 0)
            rowsXML += "<a:tr h=\"\(caoDong)\">"
            for cIdx in 0..<soCot {
                let text = (cIdx < dong.count) ? dong[cIdx] : ""
                let mauNenO: String
                let mauChuO: String
                let inDamO: Bool
                if laHeader {
                    mauNenO = "1E40AF"
                    mauChuO = "FFFFFF"
                    inDamO = true
                } else if text.contains("🟢") {
                    mauNenO = "DCFCE7"
                    mauChuO = "15803D"
                    inDamO = true
                } else if text.contains("🟡") {
                    mauNenO = "FEF9C3"
                    mauChuO = "B45309"
                    inDamO = true
                } else if text.contains("🔴") || text.contains("🚨") || text.contains("KHẨN") {
                    mauNenO = "FEE2E2"
                    mauChuO = "B91C1C"
                    inDamO = true
                } else {
                    mauNenO = (rIdx % 2 == 1) ? "FFFFFF" : "F1F5F9"
                    mauChuO = "0F172A"
                    inDamO = (cIdx <= 1)
                }

                let bAttr = inDamO ? " b=\"1\"" : ""
                let coChu = laHeader ? 1050 : 980
                let align = (laHeader || cIdx == 0) ? "ctr" : "l"

                rowsXML += [
                    "<a:tc>",
                    "<a:txBody><a:bodyPr wrap=\"square\" lIns=\"65000\" tIns=\"35000\" rIns=\"65000\" bIns=\"35000\"/><a:lstStyle/>",
                    "<a:p><a:pPr algn=\"\(align)\"/><a:r><a:rPr lang=\"vi-VN\" sz=\"\(coChu)\"\(bAttr)><a:solidFill><a:srgbClr val=\"\(mauChuO)\"/></a:solidFill></a:rPr><a:t>\(thoatXML(text))</a:t></a:r></a:p>",
                    "</a:txBody>",
                    "<a:tcPr anchor=\"ctr\">",
                    "<a:lnL w=\"9525\"><a:solidFill><a:srgbClr val=\"CBD5E1\"/></a:solidFill></a:lnL>",
                    "<a:lnR w=\"9525\"><a:solidFill><a:srgbClr val=\"CBD5E1\"/></a:solidFill></a:lnR>",
                    "<a:lnT w=\"9525\"><a:solidFill><a:srgbClr val=\"CBD5E1\"/></a:solidFill></a:lnT>",
                    "<a:lnB w=\"9525\"><a:solidFill><a:srgbClr val=\"CBD5E1\"/></a:solidFill></a:lnB>",
                    "<a:solidFill><a:srgbClr val=\"\(mauNenO)\"/></a:solidFill>",
                    "</a:tcPr>",
                    "</a:tc>"
                ].joined(separator: "")
            }
            rowsXML += "</a:tr>"
        }

        return [
            "<p:graphicFrame>",
            "<p:nvGraphicFramePr><p:cNvPr id=\"\(id)\" name=\"\(thoatXML(ten))\"/><p:cNvGraphicFramePr><a:graphicFrameLocks noGrp=\"1\"/></p:cNvGraphicFramePr><p:nvPr/></p:nvGraphicFramePr>",
            "<p:xfrm><a:off x=\"\(x)\" y=\"\(y)\"/><a:ext cx=\"\(cx)\" cy=\"\(cy)\"/></p:xfrm>",
            "<a:graphic><a:graphicData uri=\"http://schemas.openxmlformats.org/drawingml/2006/table\">",
            "<a:tbl><a:tblPr firstRow=\"1\" bandRow=\"1\"/><a:tblGrid>\(gridCols)</a:tblGrid>\(rowsXML)</a:tbl>",
            "</a:graphicData></a:graphic>",
            "</p:graphicFrame>"
        ].joined(separator: "")
    }

    // MARK: - Bộ đóng gói ZIP (Store mode + CRC32 IEEE 802.3)

    private static let bangCRC32: [UInt32] = {
        (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 {
                c = (c & 1 != 0) ? (0xEDB88320 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
    }()

    private static func tinhCRC32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            let idx = Int((crc ^ UInt32(byte)) & 0xFF)
            crc = (crc >> 8) ^ bangCRC32[idx]
        }
        return crc ^ 0xFFFFFFFF
    }

    private static func ghiUInt16LE(_ v: UInt16, vao data: inout Data) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func ghiUInt32LE(_ v: UInt32, vao data: inout Data) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func dongGoiZipStore(cacTep: [(String, Data)]) -> Data {
        var zipData = Data()
        var centralDir = Data()

        for (ten, noiDung) in cacTep {
            let tenBytes = Data(ten.utf8)
            let crc = tinhCRC32(noiDung)
            let kichThuoc = UInt32(noiDung.count)
            let viTriOffset = UInt32(zipData.count)

            ghiUInt32LE(0x04034B50, vao: &zipData)
            ghiUInt16LE(20, vao: &zipData)
            ghiUInt16LE(0, vao: &zipData)
            ghiUInt16LE(0, vao: &zipData)
            ghiUInt16LE(0, vao: &zipData)
            ghiUInt16LE(0x5421, vao: &zipData)
            ghiUInt32LE(crc, vao: &zipData)
            ghiUInt32LE(kichThuoc, vao: &zipData)
            ghiUInt32LE(kichThuoc, vao: &zipData)
            ghiUInt16LE(UInt16(tenBytes.count), vao: &zipData)
            ghiUInt16LE(0, vao: &zipData)
            zipData.append(tenBytes)
            zipData.append(noiDung)

            ghiUInt32LE(0x02014B50, vao: &centralDir)
            ghiUInt16LE(20, vao: &centralDir)
            ghiUInt16LE(20, vao: &centralDir)
            ghiUInt16LE(0, vao: &centralDir)
            ghiUInt16LE(0, vao: &centralDir)
            ghiUInt16LE(0, vao: &centralDir)
            ghiUInt16LE(0x5421, vao: &centralDir)
            ghiUInt32LE(crc, vao: &centralDir)
            ghiUInt32LE(kichThuoc, vao: &centralDir)
            ghiUInt32LE(kichThuoc, vao: &centralDir)
            ghiUInt16LE(UInt16(tenBytes.count), vao: &centralDir)
            ghiUInt16LE(0, vao: &centralDir)
            ghiUInt16LE(0, vao: &centralDir)
            ghiUInt16LE(0, vao: &centralDir)
            ghiUInt16LE(0, vao: &centralDir)
            ghiUInt32LE(0, vao: &centralDir)
            ghiUInt32LE(viTriOffset, vao: &centralDir)
            centralDir.append(tenBytes)
        }

        let cdOffset = UInt32(zipData.count)
        let cdSize = UInt32(centralDir.count)
        zipData.append(centralDir)

        ghiUInt32LE(0x06054B50, vao: &zipData)
        ghiUInt16LE(0, vao: &zipData)
        ghiUInt16LE(0, vao: &zipData)
        ghiUInt16LE(UInt16(cacTep.count), vao: &zipData)
        ghiUInt16LE(UInt16(cacTep.count), vao: &zipData)
        ghiUInt32LE(cdSize, vao: &zipData)
        ghiUInt32LE(cdOffset, vao: &zipData)
        ghiUInt16LE(0, vao: &zipData)

        return zipData
    }
}
