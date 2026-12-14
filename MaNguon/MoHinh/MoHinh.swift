import UIKit

// GiaoDienHienThi & BangMauBCTD đã được tách riêng sang MaNguon/ChuDeGiaoDien.swift

enum LoaiCheDoDoanhThu: Int, CaseIterable {
    case luyKe = 0
    case realtime = 1

    var tieuDe: String {
        switch self {
        case .luyKe: return "Lũy kế"
        case .realtime: return "Realtime"
        }
    }
}

enum LoaiTabMuc: Int, CaseIterable {
    case thiDua = 0
    case nhanVien = 1
    case duPhong2 = 2

    static let cacTabCumDuoi: [LoaiTabMuc] = [.thiDua, .nhanVien]

    var tieuDe: String {
        switch self {
        case .thiDua: return "Thi đua"
        case .nhanVien: return "Nhân viên"
        case .duPhong2: return "Biểu đồ"
        }
    }
}

/// 4 tab con bên trong mục "1. Xem số" (Lũy kế | Realtime | Biểu đồ | Nhân viên)
enum TabXemSo: Int, CaseIterable {
    case luyKe = 0
    case realtime = 1
    case bieuDo = 2
    case nhanVien = 3
    case tonKho = 4
    case theoDoiDot = 5

    static var allCases: [TabXemSo] { [.luyKe, .realtime, .theoDoiDot, .bieuDo] }

    var tieuDe: String {
        switch self {
        case .luyKe: return "Lũy kế"
        case .realtime: return "Realtime"
        case .theoDoiDot: return "Theo dõi"
        case .bieuDo: return "Biểu đồ"
        case .nhanVien: return "Nhân viên"
        case .tonKho: return "Tồn kho"
        }
    }

    var bieuTuong: String {
        switch self {
        case .luyKe: return "📊"
        case .realtime: return "⚡"
        case .theoDoiDot: return "🎯"
        case .bieuDo: return "📈"
        case .nhanVien: return "👥"
        case .tonKho: return "📦"
        }
    }
}

/// 3 mục con bên trong phần "Đổ số - Xem số" trên Menu điều hướng:
/// 1. Xem số  |  2. Nhập số  |  3. Xuất ảnh
enum MucConDoSo: Int, CaseIterable {
    case xemSo = 0
    case nhapSo = 1
    case xuatAnh = 2

    var tieuDe: String {
        switch self {
        case .xemSo: return "1. Xem số"
        case .nhapSo: return "2. Nhập số"
        case .xuatAnh: return "3. Xuất ảnh"
        }
    }

    var tieuDeNgan: String {
        switch self {
        case .xemSo: return "Xem số"
        case .nhapSo: return "Nhập số"
        case .xuatAnh: return "Xuất ảnh"
        }
    }

    var bieuTuongSF: String {
        switch self {
        case .xemSo: return "tablecells.fill"
        case .nhapSo: return "camera.viewfinder"
        case .xuatAnh: return "photo.on.rectangle.angled"
        }
    }
}

/// Danh sách mục chính trên Menu trượt (Sidebar Drawer):
/// Dưới "Tổng quan" có ngay nút "Báo cáo", tiếp theo là "Đổ số - Xem số" (3 mục con) và "Cài đặt".
enum MucMenuChinh: Int, CaseIterable {
    case tongQuan = 0
    case baoCao = 1
    case doSoXemSo = 2
    case caiDat = 3
    case lichDoSo = 4
    case xuatFileBaoCao = 5
    case lenhTroLy = 6
    case taiKhoanHopThu = 7
    case ketNoi = 8
    case nhiemVu = 9
    case capNhat = 10
    case hoTro = 11
    case lienHeVip = 12
    case quanTri = 13
    case trinhDuyet = 14
    case nhanVien = 15
    case guiBaoCao = 16
    case tonKho = 17
    case truyenThong = 18
    case banDoKhuVuc = 19
    case thiDuaTinh = 20
    case donHangDiaChi = 21

    static var allCases: [MucMenuChinh] {
        [.tongQuan, .doSoXemSo, .nhanVien, .tonKho, .thiDuaTinh, .donHangDiaChi, .guiBaoCao, .truyenThong, .banDoKhuVuc, .xuatFileBaoCao, .caiDat, .quanTri]
    }

    var tieuDe: String {
        switch self {
        case .tongQuan: return "Tổng quan"
        case .baoCao: return "Báo cáo"
        case .doSoXemSo: return "Đổ số - Xem số"
        case .caiDat: return "Cài đặt"
        case .lichDoSo: return "Lịch đổ số"
        case .xuatFileBaoCao: return "Xuất file báo cáo"
        case .lenhTroLy: return "Lệnh trợ lý"
        case .taiKhoanHopThu: return "Tài khoản & Hộp thư"
        case .ketNoi: return "Kết nối"
        case .nhiemVu: return "Nhiệm vụ"
        case .capNhat: return "Cập nhật"
        case .hoTro: return "Hỗ trợ"
        case .lienHeVip: return "Liên hệ & gói VIP"
        case .quanTri: return "Quản trị"
        case .trinhDuyet: return "Trình duyệt Copilot"
        case .nhanVien: return "Nhân viên"
        case .guiBaoCao: return "Gởi báo cáo"
        case .tonKho: return "Lọc dữ liệu tồn kho"
        case .truyenThong: return "Truyền thông"
        case .banDoKhuVuc: return "Bản đồ khu vực"
        case .thiDuaTinh: return "Thi đua Tỉnh (VTB)"
        case .donHangDiaChi: return "Đơn hàng theo Xã"
        }
    }

    var bieuTuongSF: String {
        switch self {
        case .tongQuan: return "house.fill"
        case .baoCao: return "doc.text.magnifyingglass"
        case .doSoXemSo: return "tablecells.fill"
        case .caiDat: return "gearshape.fill"
        case .lichDoSo: return "calendar.badge.clock"
        case .xuatFileBaoCao: return "doc.on.clipboard.fill"
        case .lenhTroLy: return "terminal.fill"
        case .taiKhoanHopThu: return "person.crop.circle"
        case .ketNoi: return "icloud.and.arrow.up"
        case .nhiemVu: return "checklist"
        case .capNhat: return "arrow.up.square"
        case .hoTro: return "questionmark.circle"
        case .lienHeVip: return "phone.fill"
        case .quanTri: return "crown.fill"
        case .trinhDuyet: return "globe"
        case .nhanVien: return "person.3.fill"
        case .guiBaoCao: return "paperplane.fill"
        case .tonKho: return "shippingbox.fill"
        case .truyenThong: return "megaphone.fill"
        case .banDoKhuVuc: return "map.fill"
        case .thiDuaTinh: return "chart.bar.doc.horizontal.fill"
        case .donHangDiaChi: return "mappin.and.ellipse"
        }
    }

    var nhanDoPhai: String? {
        nil
    }

    var coMenuCon: Bool {
        false
    }
}

enum KieuSapXepNhanVien: Int, CaseIterable {
    case tenAZ = 0
    case soMonHoanThanh = 1
    case doanhThuQD = 2
    case phanTramTB = 3
    case gioCong = 4

    var nhan: String {
        switch self {
        case .tenAZ: return "🔤 Tên nhân viên (A → Z)"
        case .soMonHoanThanh: return "🏆 Số môn hoàn thành (Cao → Thấp)"
        case .doanhThuQD: return "🎯 Doanh thu QĐ (Cao → Thấp)"
        case .phanTramTB: return "📈 % HT thi đua TB (Cao → Thấp)"
        case .gioCong: return "⏱️ Giờ công tại ST (Cao → Thấp)"
        }
    }

    var nhanNgan: String {
        switch self {
        case .tenAZ: return "Tên A-Z"
        case .soMonHoanThanh: return "Số môn HT"
        case .doanhThuQD: return "DT QĐ"
        case .phanTramTB: return "% HT TB"
        case .gioCong: return "Giờ công"
        }
    }
}

struct NhanVienQuanLy: Codable, Hashable, Identifiable {
    private static let localeVN = Locale(identifier: "vi_VN")

    var maNV: String
    var hoTen: String
    /// ID LINE (MID `u...`) hoặc Tên hiển thị LINE để Bot VPS nhận diện đúng nhân viên khi tương tác.
    var taiKhoanLine: String = ""
    var id: String { maNV }

    enum CodingKeys: String, CodingKey {
        case maNV
        case hoTen
        case taiKhoanLine
    }

    init(maNV: String, hoTen: String, taiKhoanLine: String = "") {
        self.maNV = maNV
        self.hoTen = hoTen
        self.taiKhoanLine = Self.chuanHoaTaiKhoanLine(taiKhoanLine)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maNV = (try? c.decode(String.self, forKey: .maNV)) ?? ""
        hoTen = (try? c.decode(String.self, forKey: .hoTen)) ?? ""
        let rawLine = (try? c.decodeIfPresent(String.self, forKey: .taiKhoanLine)) ?? ""
        taiKhoanLine = Self.chuanHoaTaiKhoanLine(rawLine)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(maNV, forKey: .maNV)
        try c.encode(hoTen, forKey: .hoTen)
        let cleaned = Self.chuanHoaTaiKhoanLine(taiKhoanLine)
        if !cleaned.isEmpty {
            try c.encode(cleaned, forKey: .taiKhoanLine)
        }
    }

    static func chuanHoaTaiKhoanLine(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let parts = trimmed
            .components(separatedBy: CharacterSet(charactersIn: ",;|\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "@")) }
            .filter { !$0.isEmpty }
        return parts.joined(separator: ", ")
    }

    static func soSanhAZ(_ a: NhanVienQuanLy, _ b: NhanVienQuanLy) -> Bool {
        let tenA = a.hoTen.trimmingCharacters(in: .whitespacesAndNewlines)
        let tenB = b.hoTen.trimmingCharacters(in: .whitespacesAndNewlines)
        let kq = tenA.compare(tenB, options: [.caseInsensitive], range: nil, locale: localeVN)
        if kq != .orderedSame {
            return kq == .orderedAscending
        }
        return a.maNV.compare(b.maNV, options: [.numeric]) == .orderedAscending
    }

    static func sapXepAZ(_ danhSach: [NhanVienQuanLy]) -> [NhanVienQuanLy] {
        var mapDuyNhat: [String: NhanVienQuanLy] = [:]
        for nv in danhSach {
            let ma = KhoDuLieu.chuanHoaMaNV(nv.maNV)
            let ten = nv.hoTen.trimmingCharacters(in: .whitespacesAndNewlines)
            let lineId = chuanHoaTaiKhoanLine(nv.taiKhoanLine)
            let khoa = !ma.isEmpty ? ma : ten.uppercased()
            guard !khoa.isEmpty else { continue }
            if let cu = mapDuyNhat[khoa] {
                let tenChon = ten.count > cu.hoTen.count ? ten : cu.hoTen
                let lineChon = !lineId.isEmpty ? lineId : cu.taiKhoanLine
                mapDuyNhat[khoa] = NhanVienQuanLy(
                    maNV: !ma.isEmpty ? ma : cu.maNV,
                    hoTen: tenChon,
                    taiKhoanLine: lineChon
                )
            } else {
                mapDuyNhat[khoa] = NhanVienQuanLy(
                    maNV: !ma.isEmpty ? ma : nv.maNV,
                    hoTen: ten,
                    taiKhoanLine: lineId
                )
            }
        }
        return Array(mapDuyNhat.values).sorted(by: soSanhAZ)
    }
}

struct DoanhThuNhanVienItem: Codable, Hashable {
    var maNV: String
    var hoTen: String
    var soLuong: Double = 0
    var doanhThuThuc: Double = 0
    var doanhThuQD: Double = 0
    var target: Double = 0
    var dtQDKhoanVay: Double = 0
    var dtTraThangQD: Double = 0
    var dtTraGop: Double = 0
    var phanTramHT: Double = 0
    var phanTramQuyDoi: Double = 0
    var phanTramTraGop: Double = 0
    var gioCong: Double = 0
    var gioCongHoTro: Double = 0
    var soNgayNghi: Double = 0
    var nangSuat: Double = 0

    init(
        maNV: String,
        hoTen: String,
        soLuong: Double = 0,
        doanhThuThuc: Double = 0,
        doanhThuQD: Double = 0,
        target: Double = 0,
        dtQDKhoanVay: Double = 0,
        dtTraThangQD: Double = 0,
        dtTraGop: Double = 0,
        phanTramHT: Double = 0,
        phanTramQuyDoi: Double = 0,
        phanTramTraGop: Double = 0,
        gioCong: Double = 0,
        gioCongHoTro: Double = 0,
        soNgayNghi: Double = 0,
        nangSuat: Double = 0
    ) {
        self.maNV = maNV
        self.hoTen = hoTen
        self.soLuong = soLuong
        self.doanhThuThuc = doanhThuThuc
        self.doanhThuQD = doanhThuQD
        self.target = target
        self.dtQDKhoanVay = dtQDKhoanVay
        self.dtTraThangQD = dtTraThangQD
        self.dtTraGop = dtTraGop
        self.phanTramHT = phanTramHT
        self.phanTramQuyDoi = phanTramQuyDoi
        self.phanTramTraGop = phanTramTraGop
        self.gioCong = gioCong
        self.gioCongHoTro = gioCongHoTro
        self.soNgayNghi = soNgayNghi
        self.nangSuat = nangSuat
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maNV = (try? c.decode(String.self, forKey: .maNV)) ?? ""
        hoTen = (try? c.decode(String.self, forKey: .hoTen)) ?? ""
        soLuong = (try? c.decode(Double.self, forKey: .soLuong)) ?? 0
        doanhThuThuc = (try? c.decode(Double.self, forKey: .doanhThuThuc)) ?? 0
        doanhThuQD = (try? c.decode(Double.self, forKey: .doanhThuQD)) ?? 0
        target = (try? c.decode(Double.self, forKey: .target)) ?? 0
        dtQDKhoanVay = (try? c.decode(Double.self, forKey: .dtQDKhoanVay)) ?? 0
        dtTraThangQD = (try? c.decode(Double.self, forKey: .dtTraThangQD)) ?? 0
        dtTraGop = (try? c.decode(Double.self, forKey: .dtTraGop)) ?? 0
        phanTramHT = (try? c.decode(Double.self, forKey: .phanTramHT)) ?? 0
        phanTramQuyDoi = (try? c.decode(Double.self, forKey: .phanTramQuyDoi)) ?? 0
        phanTramTraGop = (try? c.decode(Double.self, forKey: .phanTramTraGop)) ?? 0
        gioCong = (try? c.decode(Double.self, forKey: .gioCong)) ?? 0
        gioCongHoTro = (try? c.decode(Double.self, forKey: .gioCongHoTro)) ?? 0
        soNgayNghi = (try? c.decode(Double.self, forKey: .soNgayNghi)) ?? 0
        nangSuat = (try? c.decode(Double.self, forKey: .nangSuat)) ?? 0
    }
}

struct DongXepHangNhanVienNganh: Hashable {
    var maNV: String
    var hoTen: String
    var thucHien: Double
    var targetCaNhan: Double
    var phanTramHT: Double
    var chenhLech: Double { thucHien - targetCaNhan }
    var daDat: Bool { phanTramHT >= 99.995 }
}

struct MonThiDuaNhanVien: Hashable {
    var khoaNganh: String
    var tenNganhHang: String
    var loaiChiTieu: LoaiChiTieuThiDua
    var thucHien: Double
    var targetCaNhan: Double
    var phanTramHT: Double
    var phanTramSieuThi: Double
    var conLai: Double { targetCaNhan - thucHien }
    var daDat: Bool { phanTramHT >= 99.995 }
}

struct TongHopNhanVien: Hashable {
    var nhanVien: NhanVienQuanLy
    var soMonDat: Int
    var tongMonGiao: Int
    var phanTramHTTB: Double
    var doanhThuQD: Double
    var soLuongDon: Double
    var dtQDKhoanVay: Double
    var dtTraThangQD: Double
    var phanTramTiTrong: Double = 0
    var gioCongTaiST: Double = 0
    var gioCongHoTro: Double = 0
    var cacMonGiao: [MonThiDuaNhanVien]
    var doanhThuCaNhan: DoanhThuNhanVienItem?

    var tongGioCong: Double {
        gioCongTaiST + gioCongHoTro
    }
}

/// Khung dữ liệu thông số Sức khỏe cá nhân Nhân viên (mẫu 27 điểm: Doanh thu 6, Năng suất 3, Hiệu quả khai thác 9, Đơn giá 8, Thi đua 1).
/// Các trường Optional cho phép hiển thị khung chờ bổ sung khi chưa có số liệu, và tự động hiển thị ngay khi được cập nhật/bổ sung.
struct DuLieuSucKhoeBoSungNV: Codable, Hashable {
    // 0. Thông tin chung trên phiếu sức khỏe 27 điểm
    var diemDat27: Int?
    var tongDiem27: Int?
    var phanTramHoanThanhChung: Double?
    var soNgayDaQuaThang: Int?
    var tongSoNgayThang: Int?

    // 1. Khối Doanh thu bổ sung (Đủ 6 mục: Doanh thu QĐ, % Target, Số lượt bill bán hàng, % Quy đổi, % Trả chậm, % Bán kèm)
    var doanhThuQDSucKhoe: Double?
    var tbDoanhThuQDSieuThi: Double?
    var mucTieuTargetQD: Double?
    var phanTramTarget: Double?
    var tbPhanTramTarget: Double?
    var soLuotBillBanHang: Double?
    var tbSoLuotBillBanHang: Double?
    var phanTramQuyDoi: Double?
    var tbPhanTramQuyDoi: Double?
    var phanTramTraCham: Double?
    var tbPhanTramTraCham: Double?
    var phanTramBanKem: Double?
    var tbPhanTramBanKem: Double?

    // 2. Khối Năng suất (3/3: Điểm thưởng ERP, Điểm thưởng / Giờ công, DTQĐ / Giờ công) & Giờ công lũy kế (2 mục)
    var diemThuongERP: Double?
    var tbDiemThuongERP: Double?
    var diemThuongTrenGioCong: Double?
    var tbDiemThuongTrenGioCong: Double?
    var dtqdTrenGioCong: Double?
    var tbDtqdTrenGioCong: Double?
    var gioCongTaiST: Double?
    var gioCongHoTroSTKhac: Double?

    // 2b. Khối Thi đua cá nhân (% hoàn thành từng môn từ phiếu sức khỏe NV)
    var phanTramThiDuaCaNhan: [String: Double]?

    // 3. Khối Hiệu quả khai thác (0/9) - Lưu theo khóa danh mục chuẩn
    var hieuQuaKhaiThac: [String: Double] = [:]

    // 4. Khối Đơn giá (4/8) - Lưu giá trị cá nhân và TB siêu thị (đơn vị: triệu đồng)
    var donGiaCaNhan: [String: Double] = [:]
    var donGiaTrungBinhST: [String: Double] = [:]

    // 5. Tỷ trọng ngành hàng (%)
    var tyTrongNganhHang: [String: Double] = [:]

    // 6. Doanh thu QĐ từng tháng ("MM/yyyy": triệu đồng)
    var doanhThuQDTungThang: [String: Double] = [:]

    static let danhSachMucHieuQuaTrai: [(khoa: String, nhan: String)] = [
        ("phu_kien", "% Phụ kiện"),
        ("may_loc_nuoc", "% Máy lọc nước"),
        ("sim", "% Sim"),
        ("vas", "% VAS"),
        ("bao_hiem_dmx", "% Bảo hiểm ĐMX")
    ]

    static let danhSachMucHieuQuaPhai: [(khoa: String, nhan: String)] = [
        ("camera", "% Camera"),
        ("bao_hiem_tong", "% Bảo hiểm tổng"),
        ("sac_du_phong", "% Sạc dự phòng"),
        ("gia_dung", "% Gia dụng")
    ]

    static var tatCaMucHieuQua: [(khoa: String, nhan: String)] {
        danhSachMucHieuQuaTrai + danhSachMucHieuQuaPhai
    }

    static let danhSachMucDonGia: [(khoa: String, nhan: String)] = [
        ("tb_spc", "TB SẢN PHẨM CHÍNH"),
        ("tivi", "TIVI"),
        ("tu_lanh", "TỦ LẠNH"),
        ("may_giat", "MÁY GIẶT"),
        ("may_lanh", "MÁY LẠNH"),
        ("mln", "MLN"),
        ("dien_thoai", "ĐIỆN THOẠI"),
        ("laptop", "LAPTOP")
    ]

    static let danhSachNhomTyTrongNganhHang: [(khoa: String, nhan: String)] = [
        ("apple", "Apple"),
        ("tu_lanh_dong_mat", "Tủ lạnh, đông, mát"),
        ("dien_tu", "Điện tử"),
        ("gia_dung", "Gia dụng"),
        ("vien_thong_di_dong", "Viễn thông di động"),
        ("laptop", "Laptop"),
        ("may_lanh_nuoc_nong", "Máy lạnh & Máy nước nóng"),
        ("khac", "Khác")
    ]

    var coDuLieu: Bool {
        doanhThuQDSucKhoe != nil ||
        tbDoanhThuQDSieuThi != nil ||
        mucTieuTargetQD != nil ||
        phanTramTarget != nil ||
        soLuotBillBanHang != nil ||
        phanTramQuyDoi != nil ||
        phanTramTraCham != nil ||
        phanTramBanKem != nil ||
        diemThuongERP != nil ||
        diemThuongTrenGioCong != nil ||
        dtqdTrenGioCong != nil ||
        gioCongTaiST != nil ||
        gioCongHoTroSTKhac != nil ||
        !(phanTramThiDuaCaNhan ?? [:]).isEmpty ||
        !hieuQuaKhaiThac.isEmpty ||
        !donGiaCaNhan.isEmpty
    }

    func gop(voi moi: DuLieuSucKhoeBoSungNV) -> DuLieuSucKhoeBoSungNV {
        var kq = self
        if let v = moi.diemDat27 { kq.diemDat27 = v }
        if let v = moi.tongDiem27 { kq.tongDiem27 = v }
        if let v = moi.phanTramHoanThanhChung { kq.phanTramHoanThanhChung = v }
        if let v = moi.soNgayDaQuaThang { kq.soNgayDaQuaThang = v }
        if let v = moi.tongSoNgayThang { kq.tongSoNgayThang = v }
        if let v = moi.doanhThuQDSucKhoe { kq.doanhThuQDSucKhoe = v }
        if let v = moi.tbDoanhThuQDSieuThi { kq.tbDoanhThuQDSieuThi = v }
        if let v = moi.mucTieuTargetQD { kq.mucTieuTargetQD = v }
        if let v = moi.phanTramTarget { kq.phanTramTarget = v }
        if let v = moi.tbPhanTramTarget { kq.tbPhanTramTarget = v }
        if let v = moi.soLuotBillBanHang { kq.soLuotBillBanHang = v }
        if let v = moi.tbSoLuotBillBanHang { kq.tbSoLuotBillBanHang = v }
        if let v = moi.phanTramQuyDoi { kq.phanTramQuyDoi = v }
        if let v = moi.tbPhanTramQuyDoi { kq.tbPhanTramQuyDoi = v }
        if let v = moi.phanTramTraCham { kq.phanTramTraCham = v }
        if let v = moi.tbPhanTramTraCham { kq.tbPhanTramTraCham = v }
        if let v = moi.phanTramBanKem { kq.phanTramBanKem = v }
        if let v = moi.tbPhanTramBanKem { kq.tbPhanTramBanKem = v }
        if let v = moi.diemThuongERP { kq.diemThuongERP = v }
        if let v = moi.tbDiemThuongERP { kq.tbDiemThuongERP = v }
        if let v = moi.diemThuongTrenGioCong { kq.diemThuongTrenGioCong = v }
        if let v = moi.tbDiemThuongTrenGioCong { kq.tbDiemThuongTrenGioCong = v }
        if let v = moi.dtqdTrenGioCong { kq.dtqdTrenGioCong = v }
        if let v = moi.tbDtqdTrenGioCong { kq.tbDtqdTrenGioCong = v }
        if let v = moi.gioCongTaiST { kq.gioCongTaiST = v }
        if let v = moi.gioCongHoTroSTKhac { kq.gioCongHoTroSTKhac = v }
        if let ptMoi = moi.phanTramThiDuaCaNhan, !ptMoi.isEmpty {
            var gopPT = kq.phanTramThiDuaCaNhan ?? [:]
            for (k, v) in ptMoi { gopPT[k] = v }
            kq.phanTramThiDuaCaNhan = gopPT
        }
        for (k, v) in moi.hieuQuaKhaiThac { kq.hieuQuaKhaiThac[k] = v }
        for (k, v) in moi.donGiaCaNhan { kq.donGiaCaNhan[k] = v }
        for (k, v) in moi.donGiaTrungBinhST { kq.donGiaTrungBinhST[k] = v }
        for (k, v) in moi.tyTrongNganhHang { kq.tyTrongNganhHang[k] = v }
        for (k, v) in moi.doanhThuQDTungThang { kq.doanhThuQDTungThang[k] = v }
        return kq
    }
}

enum LoaiBieuDoThang: Int, CaseIterable {
    case realtime = 0
    case sucKhoeNhanVien = 1

    var tieuDe: String {
        switch self {
        case .realtime: return "📊 Biểu đồ Realtime"
        case .sucKhoeNhanVien: return "❤️‍🩹 Biểu đồ sức khỏe NV"
        }
    }
}

enum MucDoSucKhoeNV: Int, Codable, Hashable {
    case khoe = 0
    case trungBinh = 1
    case yeu = 2
    case chuaCoSo = 3

    var nhan: String {
        switch self {
        case .khoe: return "Khỏe mạnh"
        case .trungBinh: return "Trung bình"
        case .yeu: return "Yếu"
        case .chuaCoSo: return "Chưa có số"
        }
    }

    var kyHieu: String {
        switch self {
        case .khoe: return "🟢"
        case .trungBinh: return "🟡"
        case .yeu: return "🔴"
        case .chuaCoSo: return "⚪"
        }
    }
}

struct DiemSucKhoeNgayNV: Hashable {
    var khoaNgay: String
    var ngayTrongThang: Int
    var nhanNgay: String
    var diemSucKhoe: Double
    var mucDo: MucDoSucKhoeNV
    var soMonDat: Int
    var tongMonGiao: Int
    var phanTramHTTB: Double
    var doanhThuQD: Double
}

struct HoSoSucKhoeNhanVien: Hashable {
    var nhanVien: NhanVienQuanLy
    var tongHopHienTai: TongHopNhanVien
    var diemSucKhoe: Double
    var mucDo: MucDoSucKhoeNV
    var soNgayYeuLienTuc: Int
    var chuoiYeuDaiNhat: Int
    var tongSoNgayYeu: Int
    var tongSoNgayCoSo: Int
    var lichSuNgay: [DiemSucKhoeNgayNV]
    var cacMonYeuNhat: [String]
    var xuHuongDiem: Double
    var laCanhBaoTop5: Bool
    var hangCanhBao: Int?

    var nhanXuHuong: String {
        if xuHuongDiem >= 3.0 { return "📈 Tăng" }
        if xuHuongDiem <= -3.0 { return "📉 Giảm" }
        return "➖ Đi ngang"
    }

    var chuoiCanhBaoYeu: String {
        if soNgayYeuLienTuc >= 2 {
            return "🔥 Yếu \(soNgayYeuLienTuc) ngày liên tục"
        } else if soNgayYeuLienTuc == 1 {
            return "⚠️ Yếu \(tongSoNgayYeu > 1 ? "\(tongSoNgayYeu) ngày (đang yếu)" : "1 ngày gần nhất")"
        } else if tongSoNgayYeu > 0 {
            return "⚠️ Đã yếu \(tongSoNgayYeu)/\(max(1, tongSoNgayCoSo)) ngày"
        } else {
            return "⚠️ Điểm SK thấp (\(Int(round(diemSucKhoe)))%)"
        }
    }
}

struct BaoCaoSucKhoeDoiNgu: Hashable {
    var ngayBaoCao: Date
    var cheDo: LoaiCheDoDoanhThu
    var soNgayDaTheoDoi: Int
    var cacNhanNgayTheoDoi: [String]
    var soNVKhoe: Int
    var soNVTrungBinh: Int
    var soNVYeu: Int
    var diemTrungBinhDoiNgu: Double
    var top5CanhBaoYeu: [HoSoSucKhoeNhanVien]
    var danhSachTatCa: [HoSoSucKhoeNhanVien]
}

enum KieuHienThiBaoCao: Int, Codable, CaseIterable {
    case bangChiTiet = 0
    case theGon = 1
    case bangTienDoNhom = 2

    var tieuDe: String {
        switch self {
        case .bangChiTiet: return "Bảng 8 cột"
        case .theGon: return "Thẻ tiến độ"
        case .bangTienDoNhom: return "Bảng tiến độ"
        }
    }

    var maWeb: String {
        switch self {
        case .bangChiTiet: return "bangChiTiet"
        case .theGon: return "theGon"
        case .bangTienDoNhom: return "bangTienDoNhom"
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let rawInt = try? container.decode(Int.self), let val = KieuHienThiBaoCao(rawValue: rawInt) {
            self = val
        } else if let rawStr = try? container.decode(String.self) {
            switch rawStr {
            case "theGon": self = .theGon
            case "bangTienDoNhom": self = .bangTienDoNhom
            default: self = .bangChiTiet
            }
        } else {
            self = .bangChiTiet
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(maWeb)
    }
}

enum LoaiChiTieuThiDua: String, Codable, CaseIterable {
    case soLuong = "SL"
    case doanhThu = "DT"

    var maBang: String {
        switch self {
        case .soLuong: return "SL"
        case .doanhThu: return "DT"
        }
    }

    var maThe: String {
        switch self {
        case .soLuong: return "SLLK"
        case .doanhThu: return "DTLK"
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self))?.uppercased() ?? "DT"
        if raw.contains("SL") {
            self = .soLuong
        } else {
            self = .doanhThu
        }
    }
}

struct ThongTinDoanhThu: Codable, Hashable {
    var doanhThuThuc: Double = 0
    var targetThuc: Double = 0
    var duKienThuc: Double = 0
    var phanTramHTThuc: Double = 0

    var doanhThuQuyDoi: Double = 0
    var targetQuyDoi: Double = 0
    var duKienQuyDoi: Double = 0
    var phanTramHTQuyDoi: Double = 0

    var phanTramTraGop: Double = 0
    var doanhThuTraGop: Double = 0

    var luotKhach: Double = 0
    var soBill: Double = 0
    var phanTramPVTC: Double = 0

    var tangGiamCungKy: Double = 0
    var coTangGiam: Bool = false
    var tb3Thang: Double = 0

    var soNgayDaQua: Int = 0
    var tongSoNgay: Int = 0
    var phanTramTienDoThang: Double = 0

    init(
        doanhThuThuc: Double = 0,
        targetThuc: Double = 0,
        duKienThuc: Double = 0,
        phanTramHTThuc: Double = 0,
        doanhThuQuyDoi: Double = 0,
        targetQuyDoi: Double = 0,
        duKienQuyDoi: Double = 0,
        phanTramHTQuyDoi: Double = 0,
        phanTramTraGop: Double = 0,
        doanhThuTraGop: Double = 0,
        luotKhach: Double = 0,
        soBill: Double = 0,
        phanTramPVTC: Double = 0,
        tangGiamCungKy: Double = 0,
        coTangGiam: Bool = false,
        tb3Thang: Double = 0,
        soNgayDaQua: Int = 0,
        tongSoNgay: Int = 0,
        phanTramTienDoThang: Double = 0
    ) {
        self.doanhThuThuc = doanhThuThuc
        self.targetThuc = targetThuc
        self.duKienThuc = duKienThuc
        self.phanTramHTThuc = phanTramHTThuc
        self.doanhThuQuyDoi = doanhThuQuyDoi
        self.targetQuyDoi = targetQuyDoi
        self.duKienQuyDoi = duKienQuyDoi
        self.phanTramHTQuyDoi = phanTramHTQuyDoi
        self.phanTramTraGop = phanTramTraGop
        self.doanhThuTraGop = doanhThuTraGop
        self.luotKhach = luotKhach
        self.soBill = soBill
        self.phanTramPVTC = phanTramPVTC
        self.tangGiamCungKy = tangGiamCungKy
        self.coTangGiam = coTangGiam
        self.tb3Thang = tb3Thang
        self.soNgayDaQua = soNgayDaQua
        self.tongSoNgay = tongSoNgay
        self.phanTramTienDoThang = phanTramTienDoThang
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        doanhThuThuc = (try? c.decode(Double.self, forKey: .doanhThuThuc)) ?? 0
        targetThuc = (try? c.decode(Double.self, forKey: .targetThuc)) ?? 0
        duKienThuc = (try? c.decode(Double.self, forKey: .duKienThuc)) ?? 0
        phanTramHTThuc = (try? c.decode(Double.self, forKey: .phanTramHTThuc)) ?? 0
        doanhThuQuyDoi = (try? c.decode(Double.self, forKey: .doanhThuQuyDoi)) ?? 0
        targetQuyDoi = (try? c.decode(Double.self, forKey: .targetQuyDoi)) ?? 0
        duKienQuyDoi = (try? c.decode(Double.self, forKey: .duKienQuyDoi)) ?? 0
        phanTramHTQuyDoi = (try? c.decode(Double.self, forKey: .phanTramHTQuyDoi)) ?? 0
        phanTramTraGop = (try? c.decode(Double.self, forKey: .phanTramTraGop)) ?? 0
        doanhThuTraGop = (try? c.decode(Double.self, forKey: .doanhThuTraGop)) ?? 0
        luotKhach = (try? c.decode(Double.self, forKey: .luotKhach)) ?? 0
        soBill = (try? c.decode(Double.self, forKey: .soBill)) ?? 0
        phanTramPVTC = (try? c.decode(Double.self, forKey: .phanTramPVTC)) ?? 0
        tangGiamCungKy = (try? c.decode(Double.self, forKey: .tangGiamCungKy)) ?? 0
        coTangGiam = (try? c.decode(Bool.self, forKey: .coTangGiam)) ?? (tangGiamCungKy != 0)
        tb3Thang = (try? c.decode(Double.self, forKey: .tb3Thang)) ?? 0
        soNgayDaQua = (try? c.decode(Int.self, forKey: .soNgayDaQua)) ?? 0
        tongSoNgay = (try? c.decode(Int.self, forKey: .tongSoNgay)) ?? 0
        phanTramTienDoThang = (try? c.decode(Double.self, forKey: .phanTramTienDoThang)) ?? 0
    }

    var coDuLieu: Bool {
        doanhThuThuc > 0 || targetThuc > 0 || doanhThuQuyDoi > 0 || targetQuyDoi > 0 || luotKhach > 0 || phanTramTraGop > 0
    }

    /// Chỉ điều chỉnh target để hiển thị/báo cáo. Target quét gốc trong dữ liệu ngày không bị thay đổi.
    func apDungPhanTramTarget(_ phanTram: Double, cheDo: LoaiCheDoDoanhThu) -> ThongTinDoanhThu {
        let tyLe = min(2.0, max(0.5, phanTram / 100.0))
        guard abs(tyLe - 1.0) > 0.0001 else { return self }
        var kq = self
        if kq.targetThuc > 0 { kq.targetThuc *= tyLe }
        if kq.targetQuyDoi > 0 { kq.targetQuyDoi *= tyLe }
        kq.phanTramHTThuc = kq.targetThuc > 0 ? (kq.doanhThuThuc / kq.targetThuc) * 100.0 : 0
        // Realtime hiển thị "% HT target ngày", vì vậy phải lấy doanh thu hiện tại
        // chia target ngày. Chỉ lũy kế mới dùng doanh thu dự kiến cuối tháng.
        let coSoQD = cheDo == .realtime
            ? kq.doanhThuQuyDoi
            : (kq.duKienQuyDoi > 0 ? kq.duKienQuyDoi : kq.doanhThuQuyDoi)
        kq.phanTramHTQuyDoi = kq.targetQuyDoi > 0 ? (coSoQD / kq.targetQuyDoi) * 100.0 : 0
        return kq
    }

    /// % Quy đổi = (DT Quy đổi - DT Thực) / DT Thực * 100
    var phanTramQuyDoi: Double {
        guard doanhThuThuc > 0, doanhThuQuyDoi > 0 else { return 0 }
        return ((doanhThuQuyDoi - doanhThuThuc) / doanhThuThuc) * 100.0
    }

    /// % Hoàn thành Doanh thu thực
    var phanTramHTThucHienThi: Double {
        if phanTramHTThuc > 0 { return phanTramHTThuc }
        if targetThuc > 0, doanhThuThuc > 0 {
            return (doanhThuThuc / targetThuc) * 100.0
        }
        return 0
    }

    /// % Hoàn thành QĐ dự kiến (hiển thị trực tiếp con số quét được từ ảnh)
    var phanTramHTQDDuKienHienThi: Double {
        if phanTramHTQuyDoi > 0 { return phanTramHTQuyDoi }
        if duKienQuyDoi > 0, targetQuyDoi > 0 {
            return (duKienQuyDoi / targetQuyDoi) * 100.0
        }
        if targetQuyDoi > 0, doanhThuQuyDoi > 0 {
            return (doanhThuQuyDoi / targetQuyDoi) * 100.0
        }
        if phanTramHTThuc > 0 { return phanTramHTThuc }
        if targetThuc > 0, doanhThuThuc > 0 {
            return (doanhThuThuc / targetThuc) * 100.0
        }
        return 0
    }

    /// Realtime luôn là doanh thu hiện tại / target ngày. Không được lấy dự kiến
    /// cuối tháng vì có thể làm tỷ lệ nhảy lên hàng nghìn phần trăm.
    func phanTramHTQuyDoiHienThi(cheDo: LoaiCheDoDoanhThu) -> Double {
        if cheDo == .realtime {
            guard targetQuyDoi > 0 else { return 0 }
            return (doanhThuQuyDoi / targetQuyDoi) * 100.0
        }
        return phanTramHTQDDuKienHienThi
    }

    /// Gộp dữ liệu từ ảnh mới quét (ví dụ quét ảnh DT thực rồi quét tiếp ảnh DT quy đổi)
    func gop(voi moi: ThongTinDoanhThu, laRealtime: Bool = false) -> ThongTinDoanhThu {
        var kq = self
        if moi.doanhThuThuc > 0 { kq.doanhThuThuc = moi.doanhThuThuc }
        if moi.targetThuc > 0 { kq.targetThuc = moi.targetThuc }
        if moi.duKienThuc > 0 { kq.duKienThuc = moi.duKienThuc }
        if moi.phanTramHTThuc > 0 { kq.phanTramHTThuc = moi.phanTramHTThuc }

        if moi.doanhThuQuyDoi > 0 { kq.doanhThuQuyDoi = moi.doanhThuQuyDoi }
        if moi.targetQuyDoi > 0 { kq.targetQuyDoi = moi.targetQuyDoi }
        if moi.duKienQuyDoi > 0 { kq.duKienQuyDoi = moi.duKienQuyDoi }
        if moi.phanTramHTQuyDoi > 0 { kq.phanTramHTQuyDoi = moi.phanTramHTQuyDoi }

        if moi.phanTramTraGop > 0 { kq.phanTramTraGop = moi.phanTramTraGop }
        if moi.doanhThuTraGop > 0 { kq.doanhThuTraGop = moi.doanhThuTraGop }

        if moi.luotKhach > 0 { kq.luotKhach = moi.luotKhach }
        if moi.soBill > 0 { kq.soBill = moi.soBill }
        if moi.phanTramPVTC > 0 { kq.phanTramPVTC = moi.phanTramPVTC }

        if moi.coTangGiam || moi.tangGiamCungKy != 0 {
            kq.tangGiamCungKy = moi.tangGiamCungKy
            kq.coTangGiam = true
        }
        if moi.tb3Thang > 0 { kq.tb3Thang = moi.tb3Thang }

        if moi.soNgayDaQua > 0 { kq.soNgayDaQua = moi.soNgayDaQua }
        if moi.tongSoNgay > 0 { kq.tongSoNgay = moi.tongSoNgay }
        if moi.phanTramTienDoThang > 0 { kq.phanTramTienDoThang = moi.phanTramTienDoThang }
        return kq
    }
}
