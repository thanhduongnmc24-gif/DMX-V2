import UIKit

// MARK: - Khung bản tin & giọng văn

/// 3 khung bản tin trong ngày: Đầu ca (tới 9h) · Hiện tại (9h–19h) · Kết ca (sau 19h)
enum KhungBanTin: Int, CaseIterable {
    case dauCa = 0
    case hienTai = 1
    case ketCa = 2

    var tieuDe: String {
        switch self {
        case .dauCa: return "☀️ Đầu ca"
        case .hienTai: return "⏱ Hiện tại"
        case .ketCa: return "🌙 Kết ca"
        }
    }

    var tenNgan: String {
        switch self {
        case .dauCa: return "ĐẦU CA"
        case .hienTai: return "HIỆN TẠI"
        case .ketCa: return "KẾT CA"
        }
    }

    /// Tự chọn khung theo giờ hiện tại: tới 9h = Đầu ca, 9h–19h = Hiện tại, sau 19h = Kết ca
    static func theoGio(_ luc: Date = Date()) -> KhungBanTin {
        let gio = TienIchNgay.lich.component(.hour, from: luc)
        if gio < 9 { return .dauCa }
        if gio < 19 { return .hienTai }
        return .ketCa
    }
}

enum GiongVanBanTin: Int, CaseIterable {
    case binhThuong = 0
    case cangThang = 1
    case thaoMai = 2

    var tieuDe: String {
        switch self {
        case .binhThuong: return "Bình thường"
        case .cangThang: return "Căng thẳng"
        case .thaoMai: return "Thảo mai"
        }
    }
}

// MARK: - Loại báo cáo trong mục "3. Xuất ảnh"

enum LoaiBaoCaoXuatAnh: Int, CaseIterable {
    case doanhThuThiDuaLuyKe = 0
    case luyKeDuKien = 1
    case doanhThuThiDuaRealtime = 2
    case xepHangNVLuyKe = 3
    case xepHangNVRealtime = 4
    case bieuDoSucKhoeNV = 5
    case bieuDoRealtimeThang = 6
    case chiTiet16NV = 7

    /// Danh sách loại báo cáo hiển thị trong nút Xuất ảnh nhanh
    static var danhSachNutXuatAnh: [LoaiBaoCaoXuatAnh] {
        allCases.filter { $0 != .luyKeDuKien && $0 != .chiTiet16NV }
    }

    var tieuDeNgan: String {
        switch self {
        case .doanhThuThiDuaLuyKe: return "📊 Doanh thu & Thi đua Lũy kế"
        case .luyKeDuKien: return "📈 Lũy kế — % Dự kiến cuối tháng"
        case .doanhThuThiDuaRealtime: return "⚡ Doanh thu & Thi đua Realtime"
        case .xepHangNVLuyKe: return "👥 Bảng Xếp Hạng NV (Lũy kế)"
        case .xepHangNVRealtime: return "🔥 Bảng Xếp Hạng NV (Realtime)"
        case .bieuDoSucKhoeNV: return "❤️‍🩹 Biểu Đồ Sức Khỏe 16 NV"
        case .bieuDoRealtimeThang: return "📆 Biểu Đồ Realtime Tháng"
        case .chiTiet16NV: return "👤 Gộp Chi Tiết Tất Cả NV"
        }
    }

    var moTaPhu: String {
        switch self {
        case .doanhThuThiDuaLuyKe: return "8 thẻ Doanh thu Lũy kế + Bảng ngành hàng Thực hiện & Target"
        case .luyKeDuKien: return "8 thẻ Doanh thu Lũy kế + Bảng % Dự kiến hoàn thành cuối tháng"
        case .doanhThuThiDuaRealtime: return "8 thẻ Doanh thu Realtime + Bảng ngành hàng trong ngày"
        case .xepHangNVLuyKe: return "Xếp hạng Doanh thu QĐ & số môn hoàn thành Lũy kế của NV"
        case .xepHangNVRealtime: return "Xếp hạng Doanh thu QĐ & số môn Realtime trong ngày của NV"
        case .bieuDoSucKhoeNV: return "Biểu đồ sức khỏe 16 NV & Cảnh báo Top 5 NV cần hỗ trợ"
        case .bieuDoRealtimeThang: return "Biểu đồ cột Doanh thu Realtime các ngày trong tháng"
        case .chiTiet16NV: return "Ảnh tổng hợp chi tiết các môn thi đua của toàn bộ nhân viên"
        }
    }
}

// MARK: - Bộ số liệu dùng để viết bản tin

struct SoLieuBanTin {
    var ngay: Date
    var khung: KhungBanTin
    var tenDonVi: String
    var capNhatLuc: String
    var luyKe: ThongTinDoanhThu
    var dsLuyKe: [DongThiDua]
    var homNay: ThongTinDoanhThu
    var dsHomNay: [DongThiDua]
    var nhanVien: [TongHopNhanVien]
    var homNayNV: [DoanhThuNhanVienItem]
    /// true = số Lũy kế đầu ca hôm nay chưa có, đang tính tạm từ (Lũy kế hôm qua + Realtime kết ca hôm qua)
    var tamTinh: Bool
    var soNgayTrongThang: Int
    var ngayTrongThang: Int

    /// Số ngày còn lại để chạy tới cuối tháng (đầu ca / hiện tại: tính cả hôm nay; kết ca: không tính hôm nay)
    var soNgayConLai: Int {
        let con = (khung == .ketCa) ? (soNgayTrongThang - ngayTrongThang) : (soNgayTrongThang - ngayTrongThang + 1)
        return max(1, con)
    }

    var coSoLieuLuyKe: Bool {
        luyKe.coDuLieu || !dsLuyKe.isEmpty
    }

    var coSoLieuHomNay: Bool {
        homNay.coDuLieu || !dsHomNay.isEmpty
    }
}

// MARK: - Gói JSON để chuyển sang Copilot hoặc ứng dụng AI khác tạo file

enum GoiDuLieuXuatAI {
    static func tao(soLieu s: SoLieuBanTin, noiDungBaoCao: String, yeuCau: String) -> String {
        func doanhThu(_ d: ThongTinDoanhThu) -> [String: Any] {
            [
                "doanh_thu_thuc": d.doanhThuThuc,
                "target_thuc": d.targetThuc,
                "du_kien_thuc": d.duKienThuc,
                "phan_tram_hoan_thanh_thuc": d.phanTramHTThucHienThi,
                "doanh_thu_quy_doi": d.doanhThuQuyDoi,
                "target_quy_doi": d.targetQuyDoi,
                "du_kien_quy_doi": d.duKienQuyDoi,
                "phan_tram_hoan_thanh_quy_doi": d.phanTramHTQDDuKienHienThi,
                "phan_tram_tra_gop": d.phanTramTraGop,
                "luot_khach": d.luotKhach,
                "so_bill": d.soBill
            ]
        }
        func nganhHang(_ ds: [DongThiDua]) -> [[String: Any]] {
            ds.map {
                [
                    "ten": $0.tenNganhHang,
                    "don_vi": $0.loaiChiTieu.maBang,
                    "thuc_hien": $0.thucHien,
                    "target": $0.target,
                    "phan_tram_hien_tai": $0.phanTramHT,
                    "du_kien": $0.duKien,
                    "phan_tram_du_kien": $0.phanTramDuBao
                ]
            }
        }
        let nhanVien: [[String: Any]] = s.nhanVien.map {
            [
                "ma_nhan_vien": $0.nhanVien.maNV,
                "ho_ten": $0.nhanVien.hoTen,
                "so_mon_dat": $0.soMonDat,
                "tong_mon_giao": $0.tongMonGiao,
                "phan_tram_hoan_thanh_trung_binh": $0.phanTramHTTB,
                "so_luong": $0.soLuongDon,
                "doanh_thu_quy_doi": $0.doanhThuQD,
                "doanh_thu_khoan_vay": $0.dtQDKhoanVay,
                "phan_tram_ti_trong": $0.phanTramTiTrong
            ]
        }
        let yeuCauSach = yeuCau.trimmingCharacters(in: .whitespacesAndNewlines)
        let cauLenh = """
        Hãy dùng toàn bộ dữ liệu JSON bên dưới để tạo file Excel hoặc PowerPoint theo yêu cầu của tôi. Giữ nguyên số âm, số 0, phần trăm và tên nhân viên/ngành hàng; không tự bịa số liệu. Excel cần có bảng rõ ràng, tiêu đề, định dạng số, bộ lọc và biểu đồ phù hợp. PowerPoint cần trình bày ngắn gọn, dễ đọc, có bảng/biểu đồ và kết luận hành động. Khi hoàn tất, hãy cung cấp file để tải xuống.
        Yêu cầu riêng: \(yeuCauSach.isEmpty ? "Tự chọn bố cục chuyên nghiệp và phân tích toàn diện." : yeuCauSach)
        """
        let goi: [String: Any] = [
            "cau_lenh": cauLenh,
            "yeu_cau_nguoi_dung": yeuCauSach,
            "noi_dung_bao_cao_hien_tai": noiDungBaoCao,
            "du_lieu": [
                "ngay": TienIchNgay.khoa.string(from: s.ngay),
                "khung_bao_cao": s.khung.tenNgan,
                "don_vi": s.tenDonVi,
                "cap_nhat_luc": s.capNhatLuc,
                "luy_ke": doanhThu(s.luyKe),
                "nganh_hang_luy_ke": nganhHang(s.dsLuyKe),
                "realtime": doanhThu(s.homNay),
                "nganh_hang_realtime": nganhHang(s.dsHomNay),
                "nhan_vien": nhanVien
            ]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: goi, options: [.prettyPrinted, .sortedKeys]),
              let json = String(data: data, encoding: .utf8) else { return "{}" }
        return json
    }
}

extension KhoDuLieu {
    /// Gom số liệu cho bản tin. Đầu ca chưa có số hôm nay → tự dựng "Đầu ca tạm tính".
    func taoSoLieuBanTin(cho ngay: Date, khung: KhungBanTin) -> SoLieuBanTin {
        let lich = TienIchNgay.lich
        let dl = duLieu(cho: ngay)
        let soNgay = soNgayTrongThang(cho: ngay)
        let ngayTrongThang = lich.component(.day, from: ngay)

        var luyKe = dl.doanhThu
        var dsLuyKe = danhSachMatHangThang(den: ngay, cheDo: .luyKe)
        var tamTinh = false

        if khung == .dauCa, ngayTrongThang > 1, lich.isDateInToday(ngay) {
            let khoaHomNay = TienIchNgay.khoa.string(from: ngay)
            let homNay = cacNgay[khoaHomNay]
            let homNayDaCo = (homNay?.doanhThu.coDuLieu ?? false) || !(homNay?.danhSachThiDua.isEmpty ?? true)
            if !homNayDaCo, let homQua = lich.date(byAdding: .day, value: -1, to: ngay) {
                let khoaQua = TienIchNgay.khoa.string(from: homQua)
                if let q = cacNgay[khoaQua], q.doanhThu.coDuLieu, q.doanhThuRealtime.coDuLieu {
                    let daQua = Double(max(1, ngayTrongThang - 1))
                    let tong = Double(soNgay)

                    var lk = q.doanhThu
                    lk.doanhThuThuc += q.doanhThuRealtime.doanhThuThuc
                    lk.doanhThuQuyDoi += q.doanhThuRealtime.doanhThuQuyDoi
                    if lk.phanTramHTThuc > 0, lk.targetThuc > 0 {
                        lk.phanTramHTThuc = lk.doanhThuThuc / lk.targetThuc * 100.0
                    }
                    lk.duKienThuc = lk.doanhThuThuc / daQua * tong
                    lk.duKienQuyDoi = lk.doanhThuQuyDoi / daQua * tong
                    if lk.targetQuyDoi > 0 {
                        lk.phanTramHTQuyDoi = lk.duKienQuyDoi / lk.targetQuyDoi * 100.0
                    }
                    lk.soNgayDaQua = Int(daQua)
                    lk.tongSoNgay = soNgay
                    lk.phanTramTienDoThang = daQua / tong * 100.0

                    var dsTam: [DongThiDua] = []
                    for d in q.danhSachThiDua {
                        let khoa = KhoDuLieu.chuanHoaKhoaSoSanh(d.tenNganhHang)
                        var them: Double = 0
                        for r in q.danhSachThiDuaRealtime where KhoDuLieu.chuanHoaKhoaSoSanh(r.tenNganhHang) == khoa {
                            them = r.thucHien
                            break
                        }
                        let thucHien = d.thucHien + them
                        let duKien = thucHien / daQua * tong
                        let phanTramHT: Double? = d.target > 0 ? (thucHien / d.target * 100.0) : nil
                        let phanTramDuBao: Double? = d.target > 0 ? (duKien / d.target * 100.0) : nil
                        let dong = DongThiDua(
                            tenNganhHangGoc: d.tenNganhHangGoc,
                            tenNganhHang: d.tenNganhHang,
                            loaiChiTieu: d.loaiChiTieu,
                            thucHien: thucHien,
                            target: d.target,
                            phanTramHTGoc: phanTramHT,
                            phanTramDuBaoGoc: phanTramDuBao,
                            duKienGoc: duKien
                        )
                        dsTam.append(dong)
                    }
                    luyKe = lk
                    dsLuyKe = dsTam
                    tamTinh = true
                }
            }
        }

        return SoLieuBanTin(
            ngay: ngay,
            khung: khung,
            tenDonVi: KhoDuLieu.dungChung.tenDonViHienThi(cho: dl),
            capNhatLuc: dl.capNhatLuc,
            luyKe: luyKe,
            dsLuyKe: dsLuyKe,
            homNay: dl.doanhThuRealtime,
            dsHomNay: dl.danhSachThiDuaRealtime,
            nhanVien: tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: .luyKe),
            homNayNV: dl.doanhThuNhanVienRealtime,
            tamTinh: tamTinh,
            soNgayTrongThang: soNgay,
            ngayTrongThang: ngayTrongThang
        )
    }
}

// MARK: - Bộ sinh số ngẫu nhiên theo hạt giống

struct BoSinhNgauNhien: RandomNumberGenerator {
    private var trangThai: UInt64

    init(hatGiong: String) {
        var h: UInt64 = 1469598103934665603
        for byte in hatGiong.utf8 {
            h ^= UInt64(byte)
            h = h &* 1099511628211
        }
        trangThai = h
    }

    mutating func next() -> UInt64 {
        trangThai = trangThai &+ 0x9E3779B97F4A7C15
        var z = trangThai
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

// MARK: - Bộ viết bài Phân tích (theo đúng mẫu đính kèm & cho từng loại ảnh xuất)

final class BoVietBanTin {
    private var rng: BoSinhNgauNhien
    private let s: SoLieuBanTin
    private let giong: GiongVanBanTin

    private struct LoiDan {
        var mo: String
        var viec: String
        var duoiTapTrung: String
        var ket: String
    }

    /// Việc cụ thể theo nhóm hàng: (từ khóa, việc làm)
    private static let bangViec: [([String], String)] = [
        (["sim"], "mời 100% khách mua máy lấy sim, để sẵn bộ sim + bảng giá gói cước ngay quầy thu ngân"),
        (["bao hiem"], "chào bảo hiểm cho mọi đơn máy từ 3 triệu, nói rõ quyền lợi rơi vỡ – vào nước trong 1 câu"),
        (["phu kien", "cap", "sac", "tai nghe", "op", "dan"], "giao máy là đưa combo phụ kiện ra bàn: ốp + dán + sạc, báo giá combo thay vì từng món"),
        (["tra cham", "tra gop", "vay", "the tin dung", "vi tra sau", "homecredit", "fecredit"], "khách chê giá hoặc phân vân thì mời ngay trả chậm 0%, tính sẵn số tiền mỗi tháng để khách dễ gật"),
        (["laptop", "tablet", "dong ho", "camera", "may doc sach"], "mời khách trải nghiệm máy trưng bày, demo tính năng chính trong 2 phút"),
        (["iphone"], "chủ động gợi ý đổi máy cũ lên iPhone, báo giá thu cũ ngay tại quầy"),
        (["vas", "nap", "rut", "tai khoan"], "mời khách nạp/rút tiền, mở tài khoản ngay lúc chờ thanh toán"),
        (["dien thoai"], "đón khách ở khu điện thoại, so sánh 2 mẫu cùng tầm giá để khách chốt nhanh"),
        (["tivi", "tu lanh", "may giat", "may lanh", "gia dung", "loc nuoc"], "tư vấn gói trả chậm 0% + ưu đãi lắp đặt miễn phí trong ngày để chốt đơn nhanh")
    ]

    init(soLieu: SoLieuBanTin, giong: GiongVanBanTin, bienThe: Int = 0) {
        self.s = soLieu
        self.giong = giong
        let khoa = TienIchNgay.khoa.string(from: soLieu.ngay)
        self.rng = BoSinhNgauNhien(hatGiong: "\(khoa)|\(soLieu.khung.rawValue)|\(giong.rawValue)|\(soLieu.tenDonVi)|\(bienThe)")
    }

    func viet() -> String {
        return vietTheoMauAnhChup(nhomTapTrung: [], nvTapTrung: [])
    }

    /// Viết bản tin đúng chuẩn mẫu ảnh chụp đính kèm (1..5 có đánh số, in đậm đầu mục, lọc theo chip Nhóm hàng & Nhân viên tập trung)
    func vietTheoMauAnhChup(nhomTapTrung: Set<String> = [], nvTapTrung: Set<String> = []) -> String {
        let dfNgay = DateFormatter()
        dfNgay.dateFormat = "dd/MM/yyyy"
        let ngayStr = dfNgay.string(from: s.ngay)

        let dfGio = DateFormatter()
        dfGio.dateFormat = "HH:mm"
        let gioStr = s.capNhatLuc.isEmpty ? dfGio.string(from: Date()) : s.capNhatLuc
        let donViStr = s.tenDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "ĐMX"
            : s.tenDonVi.trimmingCharacters(in: .whitespacesAndNewlines)

        let lk = s.luyKe
        let rt = s.homNay
        let dungQD = lk.targetQuyDoi > 0 || lk.doanhThuQuyDoi > 0
        let dtLK = dungQD ? lk.doanhThuQuyDoi : lk.doanhThuThuc
        let tgLK = dungQD ? lk.targetQuyDoi : lk.targetThuc
        let ptHTLK: Double = {
            if tgLK > 0 { return dtLK / tgLK * 100.0 }
            return lk.phanTramHTQDDuKienHienThi
        }()
        let dtRT = (rt.doanhThuQuyDoi > 0) ? rt.doanhThuQuyDoi : rt.doanhThuThuc

        let dsLK = dongCoTarget(s.dsLuyKe)
        let dsRT = dongCoTarget(s.dsHomNay)
        let nguonNganh = !dsLK.isEmpty ? dsLK : dsRT

        // 2) Nhóm hàng bán tốt (đạt >= 100% dự kiến hoặc có % hoàn thành cao nhất)
        let nhomTot = nguonNganh
            .sorted { $0.phanTramDuBao > $1.phanTramDuBao }
            .filter { $0.phanTramDuBao >= 95.0 || $0.phanTramHT >= 85.0 }
            .prefix(6)

        // 3) Nhóm hàng tập trung — gần đạt target (còn thiếu ít) hoặc do người dùng chọn chip
        let nhomGanDat: [DongThiDua] = {
            if !nhomTapTrung.isEmpty {
                let daChon = nguonNganh.filter { nhomTapTrung.contains($0.tenNganhHang) }
                if !daChon.isEmpty { return Array(daChon.prefix(6)) }
            }
            let gan = nguonNganh
                .filter { $0.phanTramHT < 100.0 && $0.target > $0.thucHien }
                .sorted { $0.phanTramHT > $1.phanTramHT }
            return Array(gan.prefix(5))
        }()

        // 4) Ghi nhận nhân viên bán tốt
        let dsNVLuyKe = KhoDuLieu.dungChung.duLieu(cho: s.ngay).doanhThuNhanVien
        let dsNVRealtime = s.homNayNV
        var dongNVTot: [String] = []

        let topNVLK = dsNVLuyKe.filter { $0.doanhThuQD > 0 }.sorted { $0.doanhThuQD > $1.doanhThuQD }.prefix(4)
        for nv in topNVLK {
            let tenRutGon = rutGonHoTenNV(nv.hoTen, maNV: nv.maNV)
            let dtThuc = nv.doanhThuThuc > 0 ? " (DT thực \(Int(nv.doanhThuThuc.rounded())) tr)" : ""
            dongNVTot.append("- **\(tenRutGon)**: Doanh thu QĐ lũy kế **\(Int(nv.doanhThuQD.rounded())) triệu**\(dtThuc).")
        }

        if dongNVTot.isEmpty {
            let topNVThiDua = s.nhanVien
                .filter { $0.tongMonGiao > 0 }
                .sorted { ($0.soMonDat, $0.phanTramHTTB) > ($1.soMonDat, $1.phanTramHTTB) }
                .prefix(4)
            for nv in topNVThiDua {
                let tenRutGon = rutGonHoTenNV(nv.nhanVien.hoTen, maNV: nv.nhanVien.maNV)
                dongNVTot.append("- **\(tenRutGon)**: Hoàn thành **\(nv.soMonDat)/\(nv.tongMonGiao) môn** thi đua (TB **\(nv.phanTramHTTB.chuoiPhanTram)**).")
            }
        }

        let topNVRT = dsNVRealtime.filter { $0.doanhThuQD > 0 }.sorted { $0.doanhThuQD > $1.doanhThuQD }.prefix(2)
        for nv in topNVRT {
            let tenRutGon = rutGonHoTenNV(nv.hoTen, maNV: nv.maNV)
            dongNVTot.append("- **\(tenRutGon)** (Realtime hôm nay): **\(nv.doanhThuQD.chuoiSoGonVN) triệu** QĐ.")
        }

        var L: [String] = []
        L.append("THÔNG BÁO TÌNH HÌNH KINH DOANH ĐẾN NGÀY \(ngayStr) — \(donViStr) lúc \(gioStr)")
        L.append("")

        if giong == .cangThang {
            L.append("⚠️ Anh chị em chú ý đọc kỹ số liệu và tập trung đẩy số ngay trong ca:")
            L.append("")
        } else if giong == .thaoMai {
            L.append("🌸 Cả nhà iu ơi, mình cùng điểm qua tình hình kinh doanh của siêu thị để cùng về đích thật rực rỡ nha ♥")
            L.append("")
        }

        // Mục 1
        L.append("1) **Doanh thu hiện tại so với lũy kế / target**:")
        if s.coSoLieuLuyKe {
            L.append("- Doanh thu lũy kế: **\(dtLK.chuoiSoNguyenVN) triệu**")
            L.append("- Target: **\(tgLK.chuoiSoNguyenVN) triệu**")
            L.append("- % hoàn thành: **\(String(format: "%.0f%%", ptHTLK))** (Dự kiến cuối tháng: **\(lk.phanTramHTQDDuKienHienThi.chuoiPhanTram)**)")
        } else {
            L.append("- Doanh thu lũy kế: Chưa nhập ảnh Doanh thu lũy kế hôm nay")
        }
        if dtRT > 0 {
            let tgNgay = rt.targetQuyDoi > 0 ? " / target ngày **\(rt.targetQuyDoi.chuoiSoGonVN) triệu** (**\(rt.phanTramHTQDDuKienHienThi.chuoiPhanTram)**)" : ""
            L.append("- Doanh thu Realtime: **\(dtRT.chuoiSoGonVN) triệu**\(tgNgay)")
        } else {
            L.append("- Doanh thu Realtime: **0 triệu** (cần cập nhật đơn phát sinh trong ca)")
        }
        L.append("")

        // Mục 2
        L.append("2) **Nhóm hàng bán tốt** (lũy kế đến hôm qua):")
        if !nhomTot.isEmpty {
            for d in nhomTot {
                let dvt = d.loaiChiTieu == .soLuong ? "cái" : "triệu"
                L.append("- **\(d.tenNganhHang)**: lũy kế **\(d.thucHien.chuoiSoGonVN)** / target **\(d.target.chuoiSoGonVN) \(dvt)** — đạt **\(String(format: "%.0f%%", d.phanTramHT))** (dự kiến **\(String(format: "%.0f%%", d.phanTramDuBao))**)")
            }
        } else if !nguonNganh.isEmpty {
            for d in nguonNganh.sorted(by: { $0.phanTramHT > $1.phanTramHT }).prefix(4) {
                L.append("- **\(d.tenNganhHang)**: thực hiện **\(d.thucHien.chuoiSoGonVN)** / target **\(d.target.chuoiSoGonVN)** (**\(String(format: "%.0f%%", d.phanTramHT))**)")
            }
        } else {
            L.append("- Chưa có dữ liệu bảng ngành hàng thi đua. Vui lòng vào mục **Nhập số** để quét ảnh.")
        }
        L.append("")

        // Mục 3
        L.append("3) **Nhóm hàng tập trung — gần đạt target** (còn thiếu ít):")
        if !nhomGanDat.isEmpty {
            for d in nhomGanDat {
                let thieu = max(0, d.target - d.thucHien)
                L.append("- **\(d.tenNganhHang)**: đạt **\(String(format: "%.0f%%", d.phanTramHT))** (\(d.thucHien.chuoiSoGonVN)/\(d.target.chuoiSoGonVN)), chỉ còn thiếu **\(thieu.chuoiSoGonVN)** để cán mốc 100%")
            }
        } else {
            L.append("- Các nhóm ngành trọng tâm đang bám sát tiến độ, tiếp tục duy trì tư vấn combo phụ kiện, trả chậm và bảo hiểm.")
        }
        L.append("")

        // Mục 4
        L.append("4) **Ghi nhận nhân viên bán tốt**:")
        if !dongNVTot.isEmpty {
            L.append(contentsOf: dongNVTot)
        } else {
            L.append("- Ghi nhận tinh thần chủ động đón khách và tư vấn nhiệt tình của tập thể nhân viên trong ca.")
        }
        L.append("")

        // Mục 5
        L.append("5) **Trọng tâm tập trung trong ca**:")
        if !nhomTapTrung.isEmpty {
            for tenNhom in nhomTapTrung.sorted() {
                let goiY = vietHoaDau(hanhDong(cho: tenNhom))
                L.append("- Tập trung đẩy **\(tenNhom)**: \(goiY).")
            }
        } else if let dau = nhomGanDat.first {
            L.append("- Ưu tiên chốt dứt điểm các nhóm sát đích (**\(dau.tenNganhHang)**): \(hanhDong(cho: dau.tenNganhHang)).")
        }

        if !nvTapTrung.isEmpty {
            let dsTen = nvTapTrung.sorted().joined(separator: ", ")
            L.append("- Nhân sự trọng tâm cần bứt tốc trong ca: **\(dsTen)** — chủ động bám sát mục tiêu cá nhân và báo đơn ngay khi phát sinh.")
        } else {
            let nvCanHoTro = s.nhanVien
                .filter { $0.tongMonGiao > 0 && $0.phanTramHTTB < 90 }
                .sorted { $0.phanTramHTTB < $1.phanTramHTTB }
                .prefix(3)
            if !nvCanHoTro.isEmpty {
                let dsTen = nvCanHoTro.map { ten($0.nhanVien.hoTen) }.joined(separator: ", ")
                L.append("- Nhắc nhở các bạn **\(dsTen)** tập trung khai thác các môn còn 0 và tận dụng tối đa lượt khách vào quầy.")
            }
        }

        switch giong {
        case .cangThang:
            L.append("- Yêu cầu 100% nhân sự bám sát chỉ tiêu, không để môn thi đua bằng 0, cuối ca Quản lý rà soát trực tiếp từng bạn!")
        case .thaoMai:
            L.append("- Cả nhà mình cùng cố gắng thêm một chút nữa để chiều tối nay bảng số xanh mướt hết nha, yêu cả nhà nhiều ♥")
        case .binhThuong:
            L.append("- Toàn siêu thị chủ động đón khách trong 5 giây, tư vấn kèm Phụ kiện + Sim + Bảo hiểm để hoàn thành vượt mức Target hôm nay!")
        }

        return L.joined(separator: "\n")
    }

    private func rutGonHoTenNV(_ hoTen: String, maNV: String) -> String {
        let sach = hoTen.trimmingCharacters(in: .whitespacesAndNewlines)
        if maNV.isEmpty || sach.contains(maNV) {
            return sach
        }
        return "\(maNV) - \(sach)"
    }

    /// Tạo nội dung phân tích tương ứng cho từng nút trong mục "3. Xuất ảnh"
    static func taoNoiDungBaoCao(loai: LoaiBaoCaoXuatAnh, ngay: Date, giong: GiongVanBanTin = .binhThuong) -> String {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let s = KhoDuLieu.dungChung.taoSoLieuBanTin(cho: ngay, khung: KhungBanTin.theoGio())
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let donVi = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)

        switch loai {
        case .doanhThuThiDuaLuyKe:
            return BoVietBanTin(soLieu: s, giong: giong).vietTheoMauAnhChup()

        case .luyKeDuKien:
            let dt = dl.doanhThu
            let ds = dl.danhSachThiDua.filter { $0.target > 0 }
            let dat = ds.filter { $0.phanTramDuBao >= 100 }.sorted { $0.phanTramDuBao > $1.phanTramDuBao }
            let gan = ds.filter { $0.phanTramDuBao >= 85 && $0.phanTramDuBao < 100 }.sorted { $0.phanTramDuBao > $1.phanTramDuBao }
            let yeu = ds.filter { $0.phanTramDuBao < 85 }.sorted { $0.phanTramDuBao < $1.phanTramDuBao }

            var L: [String] = [
                "📈 BÁO CÁO LŨY KẾ & % DỰ KIẾN CUỐI THÁNG — \(donVi) (\(ngayStr))",
                "",
                "1) Tổng quan Doanh thu Lũy kế:",
                "• Doanh thu Thực: \(dt.doanhThuThuc.chuoiSoGonVN) / Target \(dt.targetThuc.chuoiSoGonVN) triệu",
                "• Doanh thu Quy đổi: \(dt.doanhThuQuyDoi.chuoiSoGonVN) / Target \(dt.targetQuyDoi.chuoiSoGonVN) triệu",
                "• Dự kiến hoàn thành cuối tháng: \(dt.phanTramHTQDDuKienHienThi.chuoiPhanTram) (Số ngành đạt dự kiến: \(dat.count)/\(ds.count) ngành)",
                ""
            ]
            if !dat.isEmpty {
                L.append("2) Nhóm ngành vượt / đạt dự kiến tốt (>= 100%):")
                for d in dat.prefix(5) {
                    L.append("- \(d.tenNganhHang): TH \(d.thucHien.chuoiSoGonVN)/\(d.target.chuoiSoGonVN) → Dự kiến \(d.phanTramDuBao.chuoiPhanTram)")
                }
                L.append("")
            }
            if !gan.isEmpty {
                L.append("3) Nhóm ngành sát đích (85% – 99%):")
                for d in gan.prefix(5) {
                    L.append("- \(d.tenNganhHang): Dự kiến \(d.phanTramDuBao.chuoiPhanTram) (cần đẩy nhẹ mỗi ngày)")
                }
                L.append("")
            }
            if !yeu.isEmpty {
                L.append("4) Nhóm ngành cần tập trung bứt tốc (< 85%):")
                for d in yeu.prefix(5) {
                    L.append("- \(d.tenNganhHang): Dự kiến \(d.phanTramDuBao.chuoiPhanTram) (TH \(d.thucHien.chuoiSoGonVN)/\(d.target.chuoiSoGonVN))")
                }
            }
            return L.joined(separator: "\n")

        case .doanhThuThiDuaRealtime:
            let rt = dl.doanhThuRealtime
            let ds = dl.danhSachThiDuaRealtime.filter { $0.target > 0 }
            let dat = ds.filter { $0.phanTramHT >= 100 }
            let coSo = ds.filter { $0.thucHien > 0 && $0.phanTramHT < 100 }.sorted { $0.phanTramHT > $1.phanTramHT }
            let bangKhong = ds.filter { $0.thucHien <= 0 }

            var L: [String] = [
                "⚡ BÁO CÁO NHANH REALTIME TRONG NGÀY — \(donVi) (\(ngayStr) \(dl.capNhatLuc))",
                "",
                "1) Doanh thu Realtime trong ngày:",
                "• Doanh thu Thực: \(rt.doanhThuThuc.chuoiSoGonVN) triệu",
                "• Doanh thu Quy đổi: \(rt.doanhThuQuyDoi.chuoiSoGonVN) / Target ngày \(rt.targetQuyDoi.chuoiSoGonVN) triệu (\(rt.phanTramHTQDDuKienHienThi.chuoiPhanTram))",
                "• Số ngành đạt target ngày: \(dat.count)/\(ds.count) ngành",
                ""
            ]
            if !dat.isEmpty {
                L.append("2) Ngành hàng đã hoàn thành target ngày:")
                for d in dat.prefix(5) {
                    L.append("- \(d.tenNganhHang): \(d.thucHien.chuoiSoGonVN)/\(d.target.chuoiSoGonVN) (\(d.phanTramHT.chuoiPhanTram))")
                }
                L.append("")
            }
            if !coSo.isEmpty {
                L.append("3) Ngành hàng đang chạy số — cần chốt thêm:")
                for d in coSo.prefix(5) {
                    let thieu = max(0, d.target - d.thucHien)
                    L.append("- \(d.tenNganhHang): \(d.thucHien.chuoiSoGonVN)/\(d.target.chuoiSoGonVN) (\(d.phanTramHT.chuoiPhanTram)) — còn thiếu \(thieu.chuoiSoGonVN)")
                }
                L.append("")
            }
            if !bangKhong.isEmpty {
                L.append("4) Ngành hàng đang bằng 0 (ưu tiên mở điểm ngay trong ca):")
                L.append("- " + bangKhong.prefix(8).map(\.tenNganhHang).joined(separator: ", "))
            }
            return L.joined(separator: "\n")

        case .xepHangNVLuyKe, .xepHangNVRealtime:
            let cheDo: LoaiCheDoDoanhThu = (loai == .xepHangNVLuyKe) ? .luyKe : .realtime
            let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: cheDo)
            let dsDT = dl.doanhThuNhanVien(theo: cheDo).sorted { $0.doanhThuQD > $1.doanhThuQD }

            var L: [String] = [
                "👥 BẢNG XẾP HẠNG NHÂN VIÊN (\(cheDo.tieuDe.uppercased())) — \(donVi) (\(ngayStr))",
                ""
            ]
            if !dsDT.isEmpty {
                L.append("1) Top Doanh thu Quy đổi (\(cheDo.tieuDe)):")
                for (i, nv) in dsDT.prefix(6).enumerated() {
                    L.append("  \(i + 1). \(nv.hoTen): \(nv.doanhThuQD.chuoiSoGonVN) triệu QĐ (Thực: \(nv.doanhThuThuc.chuoiSoGonVN) tr • QĐ: \(nv.phanTramQuyDoi.chuoiPhanTram))")
                }
                L.append("")
            }
            if !dsNV.isEmpty {
                L.append("2) Xếp hạng hoàn thành môn Thi đua (\(cheDo.tieuDe)):")
                for (i, nv) in dsNV.prefix(6).enumerated() {
                    L.append("  \(i + 1). \(nv.nhanVien.hoTen): \(nv.soMonDat)/\(nv.tongMonGiao) môn đạt • TB \(nv.phanTramHTTB.chuoiPhanTram)")
                }
                let yeu = dsNV.suffix(3)
                if !yeu.isEmpty {
                    L.append("")
                    L.append("3) Nhân sự cần tập trung đẩy thêm các môn còn thiếu:")
                    for nv in yeu {
                        L.append("- \(nv.nhanVien.hoTen): đạt \(nv.soMonDat)/\(nv.tongMonGiao) môn (TB \(nv.phanTramHTTB.chuoiPhanTram))")
                    }
                }
            }
            return L.joined(separator: "\n")

        case .bieuDoSucKhoeNV:
            let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: .luyKe)
            let topManh = dsNV.prefix(3)
            let topYeu = dsNV.sorted { $0.phanTramHTTB < $1.phanTramHTTB }.prefix(5)

            var L: [String] = [
                "❤️‍🩹 BÁO CÁO BIỂU ĐỒ SỨC KHỎE NHÂN VIÊN — \(donVi) (\(ngayStr))",
                "",
                "1) Nhân sự dẫn đầu phong trào thi đua:"
            ]
            for nv in topManh {
                L.append("- \(nv.nhanVien.hoTen): \(nv.soMonDat)/\(nv.tongMonGiao) môn đạt • TB \(nv.phanTramHTTB.chuoiPhanTram)")
            }
            L.append("")
            L.append("2) Top 5 nhân sự cần kèm cặp & hỗ trợ đẩy số ngay trong ca:")
            for nv in topYeu {
                let monKhong = nv.cacMonGiao.filter { $0.thucHien <= 0 }.count
                L.append("- \(nv.nhanVien.hoTen): TB \(nv.phanTramHTTB.chuoiPhanTram) (\(nv.soMonDat)/\(nv.tongMonGiao) môn đạt, còn \(monKhong) môn = 0)")
            }
            L.append("")
            L.append("3) Trọng tâm hành động: Quản lý ca phân công kèm cặp trực tiếp các môn = 0 trong hôm nay.")
            return L.joined(separator: "\n")

        case .bieuDoRealtimeThang:
            let dsNgay = KhoDuLieu.dungChung.danhSachRealtimeTheoNgayTrongThang(cho: ngay).filter(\.coDuLieu)
            let tongQD = dsNgay.map(\.doanhThuQuyDoi).reduce(0, +)
            let tongThuc = dsNgay.map(\.doanhThuThuc).reduce(0, +)
            let tbQD = dsNgay.isEmpty ? 0 : tongQD / Double(dsNgay.count)
            let caoNhat = dsNgay.max(by: { $0.doanhThuQuyDoi < $1.doanhThuQuyDoi })

            var L: [String] = [
                "📆 TỔNG HỢP BIỂU ĐỒ DOANH THU REALTIME THÁNG — \(donVi) (đến \(ngayStr))",
                "",
                "• Số ngày đã cập nhật Realtime: \(dsNgay.count) ngày",
                "• Tổng Doanh thu Thực các ngày: \(tongThuc.chuoiSoGonVN) triệu",
                "• Tổng Doanh thu Quy đổi các ngày: \(tongQD.chuoiSoGonVN) triệu (Trung bình: \(tbQD.chuoiSoGonVN) triệu/ngày)"
            ]
            if let maxD = caoNhat {
                L.append("• Ngày cao điểm nhất: Ngày \(maxD.ngayTrongThang) đạt \(maxD.doanhThuQuyDoi.chuoiSoGonVN) triệu QĐ (\(maxD.doanhThu.phanTramHTQDDuKienHienThi.chuoiPhanTram))")
            }
            L.append("• Cả siêu thị tiếp tục duy trì nhịp độ chốt đơn đều đặn ở tất cả các khung giờ!")
            return L.joined(separator: "\n")

        case .chiTiet16NV:
            let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: .luyKe)
            var L: [String] = [
                "👤 TỔNG HỢP CHI TIẾT THI ĐUA CÁ NHÂN (\(dsNV.count) NHÂN VIÊN) — \(ngayStr)",
                ""
            ]
            for (i, nv) in dsNV.enumerated() {
                let monYeu = nv.cacMonGiao.filter { $0.phanTramHT < 80 }.prefix(2).map(\.tenNganhHang).joined(separator: ", ")
                let ghiChuYeu = monYeu.isEmpty ? "Đều các môn" : "Cần đẩy: \(monYeu)"
                L.append("\(i + 1). \(nv.nhanVien.hoTen): \(nv.soMonDat)/\(nv.tongMonGiao) môn đạt (TB \(nv.phanTramHTTB.chuoiPhanTram)) — \(ghiChuYeu)")
            }
            return L.joined(separator: "\n")
        }
    }

    // MARK: Tiện ích

    private func chon(_ cacMau: [String]) -> String {
        cacMau.randomElement(using: &rng) ?? ""
    }

    private func ten(_ hoTen: String) -> String {
        hoTen.split(separator: " ").last.map { String($0) } ?? hoTen
    }

    private func vietHoaDau(_ chu: String) -> String {
        guard let dau = chu.first else { return chu }
        return String(dau).uppercased() + chu.dropFirst()
    }

    private func khongDau(_ chu: String) -> String {
        KhoDuLieu.chuanHoaKhoaSoSanh(chu).lowercased()
    }

    private func hanhDong(cho nhom: String) -> String {
        let g = " " + khongDau(nhom) + " "
        for (cacKhoa, viec) in Self.bangViec {
            for khoa in cacKhoa {
                let trung = khoa.count <= 3 ? g.contains(" " + khoa + " ") : g.contains(khoa)
                if trung { return viec }
            }
        }
        return "đưa \(nhom) vào lời chào đầu tiên với mỗi khách, mục tiêu ít nhất 1 đơn trong ca"
    }

    private func dongCoTarget(_ ds: [DongThiDua]) -> [DongThiDua] {
        ds.filter { $0.target > 0.0001 }
    }
}


// MARK: - Hồ sơ Báo cáo Chi tiết AI Gemini (Dùng để tạo file Excel .xlsx & PowerPoint .pptx chuẩn chuyên gia)
