import UIKit

struct DongThiDua: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var tenNganhHangGoc: String
    var tenNganhHang: String
    var loaiChiTieu: LoaiChiTieuThiDua
    var thucHien: Double
    var target: Double
    var targetGoc: Double?
    var phanTramDieuChinhTarget: Double?
    var phanTramHTGoc: Double?
    var phanTramDuBaoGoc: Double?
    var duKienGoc: Double?

    /// Target gốc trước khi điều chỉnh % (tương thích ngược với dữ liệu cũ chưa lưu targetGoc)
    var targetGocHieuLuc: Double {
        if let g = targetGoc, g > 0.0001 { return g }
        return target
    }

    /// Tỷ lệ % điều chỉnh target hiện tại (50...200, mặc định 100%)
    var phanTramDieuChinhTargetHieuLuc: Double {
        if let pt = phanTramDieuChinhTarget, pt >= 50, pt <= 200 { return pt }
        if let g = targetGoc, g > 0.0001 {
            return min(200, max(50, ((target / g) * 100.0).rounded()))
        }
        return 100
    }

    enum CodingKeys: String, CodingKey {
        case id
        case tenNganhHangGoc
        case tenNganhHang
        case loaiChiTieu
        case thucHien
        case target
        case targetGoc
        case phanTramDieuChinhTarget
        case phanTramHTGoc
        case phanTramDuBaoGoc
        case duKienGoc
    }

    init(
        id: UUID = UUID(),
        tenNganhHangGoc: String? = nil,
        tenNganhHang: String,
        loaiChiTieu: LoaiChiTieuThiDua,
        thucHien: Double,
        target: Double,
        targetGoc: Double? = nil,
        phanTramDieuChinhTarget: Double? = nil,
        phanTramHTGoc: Double? = nil,
        phanTramDuBaoGoc: Double? = nil,
        duKienGoc: Double? = nil
    ) {
        self.id = id
        let goc = KhoDuLieu.chuanHoaTenMonThiDuaChuan(tenNganhHangGoc ?? tenNganhHang)
        self.tenNganhHangGoc = goc
        self.tenNganhHang = KhoDuLieu.apDungLocTuCaiDat(goc)
        self.loaiChiTieu = loaiChiTieu
        self.thucHien = thucHien
        self.target = target
        self.targetGoc = targetGoc
        self.phanTramDieuChinhTarget = phanTramDieuChinhTarget
        self.phanTramHTGoc = phanTramHTGoc
        self.phanTramDuBaoGoc = phanTramDuBaoGoc
        self.duKienGoc = duKienGoc
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let uuid = try? c.decode(UUID.self, forKey: .id) {
            id = uuid
        } else if let str = try? c.decode(String.self, forKey: .id), let uuid = UUID(uuidString: str) {
            id = uuid
        } else {
            id = UUID()
        }
        let ten = (try? c.decode(String.self, forKey: .tenNganhHang)) ?? ""
        let gocThuc = (try? c.decode(String.self, forKey: .tenNganhHangGoc)) ?? ten
        let gocSach = KhoDuLieu.chuanHoaTenMonThiDuaChuan(gocThuc.isEmpty ? ten : gocThuc)
        tenNganhHangGoc = gocSach.isEmpty ? gocThuc : gocSach
        let tenSach = KhoDuLieu.chuanHoaTenMonThiDuaChuan(ten.isEmpty ? tenNganhHangGoc : ten)
        tenNganhHang = tenSach.isEmpty ? tenNganhHangGoc : tenSach
        loaiChiTieu = (try? c.decode(LoaiChiTieuThiDua.self, forKey: .loaiChiTieu)) ?? .doanhThu
        thucHien = (try? c.decode(Double.self, forKey: .thucHien)) ?? 0
        target = (try? c.decode(Double.self, forKey: .target)) ?? 0
        targetGoc = try? c.decode(Double.self, forKey: .targetGoc)
        phanTramDieuChinhTarget = try? c.decode(Double.self, forKey: .phanTramDieuChinhTarget)
        phanTramHTGoc = try? c.decode(Double.self, forKey: .phanTramHTGoc)
        phanTramDuBaoGoc = try? c.decode(Double.self, forKey: .phanTramDuBaoGoc)
        duKienGoc = try? c.decode(Double.self, forKey: .duKienGoc)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id.uuidString.lowercased(), forKey: .id)
        try c.encode(tenNganhHangGoc, forKey: .tenNganhHangGoc)
        try c.encode(tenNganhHang, forKey: .tenNganhHang)
        try c.encode(loaiChiTieu, forKey: .loaiChiTieu)
        try c.encode(thucHien, forKey: .thucHien)
        try c.encode(target, forKey: .target)
        try c.encodeIfPresent(targetGoc, forKey: .targetGoc)
        try c.encodeIfPresent(phanTramDieuChinhTarget, forKey: .phanTramDieuChinhTarget)
        try c.encodeIfPresent(phanTramHTGoc, forKey: .phanTramHTGoc)
        try c.encodeIfPresent(phanTramDuBaoGoc, forKey: .phanTramDuBaoGoc)
        try c.encodeIfPresent(duKienGoc, forKey: .duKienGoc)
    }

    var chenhLech: Double {
        thucHien - target
    }

    var conThieu: Double {
        max(0, target - thucHien)
    }

    var vuotMuc: Double {
        max(0, thucHien - target)
    }

    var phanTramHT: Double {
        if target > 0.0001 {
            let htTinh = (thucHien / target) * 100.0
            let nguong: Double = (loaiChiTieu == .soLuong && target <= 25) ? 3.5 : 1.2
            if let goc = phanTramHTGoc, abs(goc) > 0.0001, abs(htTinh - goc) <= nguong {
                return goc
            }
            return htTinh
        }
        return phanTramHTGoc ?? 0
    }

    /// Doanh thu / Số lượng dự kiến cuối tháng (ưu tiên con số quét trực tiếp từ ô DT DỰ KIẾN / SL DỰ KIẾN trên ảnh Lũy kế)
    var duKien: Double {
        if let dk = duKienGoc, abs(dk) > 0.0001 {
            if let htGoc = phanTramHTGoc, abs(htGoc) > 0.1, target > 0.0001 {
                let htMoi = (thucHien / target) * 100.0
                if abs(htMoi - htGoc) > 1.5 {
                    let uoc = (target * phanTramDuBao) / 100.0
                    return loaiChiTieu == .soLuong ? uoc.rounded() : ((uoc * 100).rounded() / 100)
                }
            }
            return dk
        }
        if target > 0.0001, abs(phanTramDuBao) > 0.0001 {
            let uoc = (target * phanTramDuBao) / 100.0
            return loaiChiTieu == .soLuong ? uoc.rounded() : ((uoc * 100).rounded() / 100)
        }
        let uoc = thucHien * TienIchNgay.heSoDuBaoThang()
        return loaiChiTieu == .soLuong ? uoc.rounded() : ((uoc * 100).rounded() / 100)
    }

    var chenhLechDuKien: Double {
        duKien - target
    }

    var conThieuDuKien: Double {
        max(0, target - duKien)
    }

    var vuotMucDuKien: Double {
        max(0, duKien - target)
    }

    var phanTramDuBao: Double {
        if let goc = phanTramDuBaoGoc, abs(goc) > 0.0001 {
            if let htGoc = phanTramHTGoc, abs(htGoc) > 0.1, target > 0.0001 {
                let htMoi = (thucHien / target) * 100.0
                if abs(htMoi - htGoc) > 1.5 {
                    let tyLe = goc / htGoc
                    return htMoi * tyLe
                }
            }
            return goc
        }
        if let goc = phanTramDuBaoGoc, abs(goc) <= 0.0001, abs(thucHien) <= 0.0001 {
            return 0
        }
        if let dk = duKienGoc, dk > 0, target > 0.0001 {
            return (dk / target) * 100.0
        }
        return phanTramHT * TienIchNgay.heSoDuBaoThang()
    }

    var daDat: Bool {
        phanTramHT >= 99.995
    }

    var daHoanThanhDuBao: Bool {
        phanTramDuBao >= 99.995
    }
}

enum PhuongPhapQuetThiDua: Int, Codable, CaseIterable {
    case bangNgang = 0 // Phương pháp 1: Bảng ngang (ĐƠN VỊ | SỐ CT ĐẠT | 39 cột chương trình ngang THỰC HIỆN | TARGET)
    case bangDoc = 1   // Phương pháp 2: Bảng dọc (CHƯƠNG TRÌNH | THỰC HIỆN | TARGET | % DỰ KIẾN HOÀN THÀNH | HẠNG VÙNG)
    case luoi = 2      // Phương pháp 3: Lưới thẻ (Lưới 6 cột × 7 hàng hoặc lưới 2 cột thẻ thi đua)
    case gemini = 3    // Phương pháp 4: Quét ảnh với AI Gemini Flash

    // Giữ bí danh tương thích ngược
    static var phuongPhap1: PhuongPhapQuetThiDua { .bangNgang }
    static var phuongPhap2: PhuongPhapQuetThiDua { .bangDoc }
    static var phuongPhap3: PhuongPhapQuetThiDua { .gemini }

    var tieuDe: String {
        switch self {
        case .bangNgang:
            return "Bảng ngang"
        case .bangDoc:
            return "Bảng dọc"
        case .luoi:
            return "Lưới"
        case .gemini:
            return "Gemini"
        }
    }

    var tieuDeDayDu: String {
        switch self {
        case .bangNgang:
            return "1. Bảng ngang (Dữ liệu theo Siêu thị)"
        case .bangDoc:
            return "2. Bảng dọc (Bảng 5-6 cột có thanh tiến độ)"
        case .luoi:
            return "3. Lưới (Thẻ 6 cột / 2 cột)"
        case .gemini:
            return "4. Gemini (AI Gemini Flash)"
        }
    }

    var bieuTuong: String {
        switch self {
        case .bangNgang: return "📊"
        case .bangDoc: return "📋"
        case .luoi: return "🎴"
        case .gemini: return "✨"
        }
    }
}

enum MauNhomThiDua: String, Codable, CaseIterable {
    case xanhDuong = "xanh_duong"
    case vangCam = "vang_cam"
    case xanhLa = "xanh_la"
    case tim = "tim"
    case doSanHo = "do_san_ho"
    case xanhNgoc = "xanh_ngoc"
    case xam = "xam"

    var tenHienThi: String {
        switch self {
        case .xanhDuong: return "Xanh dương"
        case .vangCam: return "Vàng cam"
        case .xanhLa: return "Xanh lá"
        case .tim: return "Tím"
        case .doSanHo: return "Đỏ san hô"
        case .xanhNgoc: return "Xanh ngọc"
        case .xam: return "Xám"
        }
    }

    static var danhSachChon: [MauNhomThiDua] {
        [.xanhDuong, .vangCam, .xanhLa, .tim, .doSanHo, .xanhNgoc]
    }
}

struct NhomMonThiDua: Codable, Hashable, Identifiable {
    var id: String
    var ten: String
    var maMau: MauNhomThiDua

    static let macDinh: [NhomMonThiDua] = [
        NhomMonThiDua(id: "nhom_ce", ten: "NHÓM CE – ĐIỆN MÁY", maMau: .xanhDuong),
        NhomMonThiDua(id: "nhom_ict", ten: "NHÓM ICT – ĐIỆN THOẠI, PHỤ KIỆN", maMau: .vangCam),
        NhomMonThiDua(id: "nhom_dv", ten: "NHÓM DỊCH VỤ", maMau: .xanhLa)
    ]

    /// Gợi ý mã nhóm mặc định cho các môn thi đua phổ biến tại Điện Máy Xanh.
    static func goiYNhomMacDinh(choTenMon ten: String) -> String? {
        let s = ten.lowercased()
            .replacingOccurrences(of: "đ", with: "d")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))

        let tuKhoaDV = [
            "bao hiem", "sim", "vas", "vay tien", "mo the", "tra cham", "tra gop",
            "vi tra sau", "home credit", "fe credit", "hd saison", "thu ho",
            "dich vu", "tai chinh", "bao hanh"
        ]
        if tuKhoaDV.contains(where: { s.contains($0) }) {
            return "nhom_dv"
        }

        let tuKhoaICT = [
            "laptop", "dien thoai", "smartphone", "vivo", "realme", "iphone",
            "oppo", "xiaomi", "redmi", "dong ho", "smartwatch", "tablet",
            "may tinh bang", "loa", "phu kien", "tai nghe", "sac ", "cap ",
            "chuot", "ban phim", "may in", "man hinh may tinh", "ict"
        ]
        if tuKhoaICT.contains(where: { s.contains($0) }) {
            return "nhom_ict"
        }

        let tuKhoaCE = [
            "den nlmt", "nang luong mat troi", "hut bui", "loc kk", "loc khong khi",
            "hut am", "tao am", "tu lanh", "tu dong", "tu mat", "may loc nuoc",
            "loc nuoc", "ce samsung", "dien tu", "tivi", "tv ", "may lanh",
            "dieu hoa", "may giat", "may say", "may rua chen", "gia dung",
            "noi ", "bep ", "quat", "ban ui", "may nuoc nong", "lo vi song",
            "dien may", "ce "
        ]
        if tuKhoaCE.contains(where: { s.contains($0) }) {
            return "nhom_ce"
        }
        return nil
    }
}


struct MonTheoDoiThiDua: Codable, Hashable, Identifiable {
    var id: String { khoaMon }
    /// Khóa chuẩn hóa ngành hàng (KhoDuLieu.chuanHoaKhoaLienMachThiDua)
    var khoaMon: String
    /// Tên hiển thị của môn thi đua
    var tenMon: String
    /// Loại chỉ tiêu: SL hoặc DT
    var loaiChiTieu: LoaiChiTieuThiDua = .soLuong
    /// Target riêng của môn trong đợt theo dõi (khác target tháng)
    var targetRieng: Double = 0

    enum CodingKeys: String, CodingKey {
        case khoaMon
        case tenMon
        case loaiChiTieu
        case targetRieng
    }

    init(
        khoaMon: String,
        tenMon: String,
        loaiChiTieu: LoaiChiTieuThiDua = .soLuong,
        targetRieng: Double = 0
    ) {
        self.khoaMon = khoaMon
        self.tenMon = tenMon
        self.loaiChiTieu = loaiChiTieu
        self.targetRieng = max(0, targetRieng)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        khoaMon = (try? c.decode(String.self, forKey: .khoaMon)) ?? ""
        tenMon = (try? c.decode(String.self, forKey: .tenMon)) ?? ""
        loaiChiTieu = (try? c.decode(LoaiChiTieuThiDua.self, forKey: .loaiChiTieu)) ?? .soLuong
        targetRieng = max(0, (try? c.decode(Double.self, forKey: .targetRieng)) ?? 0)
    }
}

struct DotThiDuaKhoangNgay: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var tenDot: String
    /// Định dạng yyyy-MM-dd
    var ngayBatDau: String
    /// Định dạng yyyy-MM-dd
    var ngayKetThuc: String
    /// Danh sách các môn theo dõi kèm target riêng từng môn
    var danhSachMon: [MonTheoDoiThiDua] = []
    var ngayTao: Date = Date()

    enum CodingKeys: String, CodingKey {
        case id
        case tenDot
        case ngayBatDau
        case ngayKetThuc
        case danhSachMon
        case ngayTao
    }

    init(
        id: String = UUID().uuidString,
        tenDot: String,
        ngayBatDau: String,
        ngayKetThuc: String,
        danhSachMon: [MonTheoDoiThiDua] = [],
        ngayTao: Date = Date()
    ) {
        self.id = id
        self.tenDot = tenDot
        self.ngayBatDau = ngayBatDau
        self.ngayKetThuc = ngayKetThuc
        self.danhSachMon = danhSachMon
        self.ngayTao = ngayTao
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        tenDot = (try? c.decode(String.self, forKey: .tenDot)) ?? "Đợt thi đua"
        ngayBatDau = (try? c.decode(String.self, forKey: .ngayBatDau)) ?? TienIchNgay.khoa.string(from: Date())
        ngayKetThuc = (try? c.decode(String.self, forKey: .ngayKetThuc)) ?? ngayBatDau
        danhSachMon = (try? c.decode([MonTheoDoiThiDua].self, forKey: .danhSachMon)) ?? []
        ngayTao = (try? c.decode(Date.self, forKey: .ngayTao)) ?? Date()
    }
}

struct DongKetQuaThiDuaKhoangNgay {
    let mon: MonTheoDoiThiDua
    let daDat: Double
    let target: Double
    let conThieu: Double
    let phanTramHT: Double
    let canChayMoiNgay: Double
    let soNgayConLai: Int
    let soNgayCoSo: Int
    let daKetThuc: Bool
}

struct KetQuaThiDuaKhoangNgay {
    let dot: DotThiDuaKhoangNgay
    let tongSoNgay: Int
    let soNgayCoSoRealtime: Int
    let soNgayConLai: Int
    let daKetThuc: Bool
    let cacDong: [DongKetQuaThiDuaKhoangNgay]

    var soMonDat: Int {
        cacDong.filter { $0.target > 0 && $0.daDat >= $0.target - 0.0001 }.count
    }

    var tbPhanTramHT: Double {
        let coTarget = cacDong.filter { $0.target > 0 }
        guard !coTarget.isEmpty else { return 0 }
        return coTarget.map(\.phanTramHT).reduce(0, +) / Double(coTarget.count)
    }
}

struct DotEventNhanVien: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var tenEvent: String
    /// Định dạng yyyy-MM-dd
    var ngayBatDau: String
    /// Định dạng yyyy-MM-dd
    var ngayKetThuc: String
    /// Target doanh thu QĐ mặc định/trung bình mỗi nhân viên (đơn vị: triệu)
    var targetDoanhThuNV: Double = 0
    /// Target tổng doanh thu QĐ toàn siêu thị trong đợt Event (đơn vị: triệu)
    var targetTongEvent: Double = 0
    /// Target riêng từng nhân viên theo mã NV [maNV: triệu]
    var targetTheoNhanVien: [String: Double] = [:]
    var ngayTao: Date = Date()

    enum CodingKeys: String, CodingKey {
        case id
        case tenEvent
        case ngayBatDau
        case ngayKetThuc
        case targetDoanhThuNV
        case targetTongEvent
        case targetTheoNhanVien
        case ngayTao
    }

    init(
        id: String = UUID().uuidString,
        tenEvent: String,
        ngayBatDau: String,
        ngayKetThuc: String,
        targetDoanhThuNV: Double = 0,
        targetTongEvent: Double = 0,
        targetTheoNhanVien: [String: Double] = [:],
        ngayTao: Date = Date()
    ) {
        self.id = id
        self.tenEvent = tenEvent
        self.ngayBatDau = ngayBatDau
        self.ngayKetThuc = ngayKetThuc
        self.targetDoanhThuNV = max(0, targetDoanhThuNV)
        self.targetTongEvent = max(0, targetTongEvent)
        self.targetTheoNhanVien = targetTheoNhanVien
        self.ngayTao = ngayTao
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        tenEvent = (try? c.decode(String.self, forKey: .tenEvent)) ?? "Event"
        ngayBatDau = (try? c.decode(String.self, forKey: .ngayBatDau)) ?? TienIchNgay.khoa.string(from: Date())
        ngayKetThuc = (try? c.decode(String.self, forKey: .ngayKetThuc)) ?? ngayBatDau
        targetDoanhThuNV = max(0, (try? c.decode(Double.self, forKey: .targetDoanhThuNV)) ?? 0)
        targetTongEvent = max(0, (try? c.decode(Double.self, forKey: .targetTongEvent)) ?? 0)
        targetTheoNhanVien = (try? c.decode([String: Double].self, forKey: .targetTheoNhanVien)) ?? [:]
        ngayTao = (try? c.decode(Date.self, forKey: .ngayTao)) ?? Date()
    }

    func targetCuaNhanVien(maNV: String) -> Double {
        let maChuan = KhoDuLieu.chuanHoaMaNV(maNV)
        if let rieng = targetTheoNhanVien[maChuan] {
            return max(0, rieng)
        }
        if let riengGoc = targetTheoNhanVien[maNV] {
            return max(0, riengGoc)
        }
        return max(0, targetDoanhThuNV)
    }

    var dateBatDau: Date? { TienIchNgay.khoa.date(from: ngayBatDau) }
    var dateKetThuc: Date? { TienIchNgay.khoa.date(from: ngayKetThuc) }

    var danhSachNgay: [Date] {
        guard let d1 = dateBatDau, let d2 = dateKetThuc else { return [] }
        let lich = TienIchNgay.lich
        let bd = lich.startOfDay(for: min(d1, d2))
        let kt = lich.startOfDay(for: max(d1, d2))
        var kq: [Date] = []
        var cur = bd
        var dem = 0
        while cur <= kt && dem < 62 {
            kq.append(cur)
            guard let tiep = lich.date(byAdding: .day, value: 1, to: cur) else { break }
            cur = tiep
            dem += 1
        }
        return kq
    }

    var soNgay: Int { max(1, danhSachNgay.count) }

    var chuoiKhoangNgay: String {
        guard let d1 = dateBatDau, let d2 = dateKetThuc else {
            return "\(ngayBatDau) - \(ngayKetThuc)"
        }
        let lich = TienIchNgay.lich
        let bd = min(d1, d2)
        let kt = max(d1, d2)
        let y1 = lich.component(.year, from: bd)
        let y2 = lich.component(.year, from: kt)
        let m1 = lich.component(.month, from: bd)
        let day1 = lich.component(.day, from: bd)
        let m2 = lich.component(.month, from: kt)
        let day2 = lich.component(.day, from: kt)
        if y1 == y2 {
            return String(format: "%02d/%02d → %02d/%02d/%04d", day1, m1, day2, m2, y2)
        }
        return String(format: "%02d/%02d/%04d → %02d/%02d/%04d", day1, m1, y1, day2, m2, y2)
    }
}

struct NgayTrongEventNV: Hashable {
    var khoaNgay: String
    var ngay: Date
    var nhanNgan: String
    var thuNgan: String
}

struct DongXepHangEventNhanVien: Hashable {
    var nhanVien: NhanVienQuanLy
    var doanhThuTheoNgay: [String: Double]
    var tongDoanhThu: Double
    var soNgayCoSo: Int
    var targetEvent: Double
    var soNgayConLai: Int

    var phanTramHT: Double {
        guard targetEvent > 0.0001 else { return 0 }
        return (tongDoanhThu / targetEvent) * 100.0
    }

    var conThieu: Double {
        guard targetEvent > 0.0001 else { return 0 }
        return max(0, targetEvent - tongDoanhThu)
    }

    var canChayMoiNgay: Double {
        guard targetEvent > 0.0001, conThieu > 0.0001 else { return 0 }
        if soNgayConLai > 0 {
            return conThieu / Double(soNgayConLai)
        }
        return conThieu
    }
}

struct MucLenhBotNhanVien: Hashable {
    let maLenh: String
    let tenHienThi: String
    let moTa: String
}

struct CaiDatDMX: Codable {
    static let khoaKhongChonMonThiDua = "__KHONG_CHON_MON_NAO__"
    static let geminiKeyMacDinh = ""
    static let geminiModelMacDinh = "auto"
    static let khoaUserDefaultsModelGemini = "dmx.caiDat.geminiModelUuTien"
    static let khoaUserDefaultsQuetQuaVPS = "dmx.caiDat.quetAnhQuaVPS"
    static let danhSachModelQuetAnh: [(id: String, ten: String)] = [
        ("auto", "Tự động (3.6 Flash → 3.5 Lite)"),
        ("gemini-3.6-flash", "Gemini 3.6 Flash"),
        ("gemini-3.5-flash-lite", "Gemini 3.5 Flash-Lite (Nhanh nhất)"),
        ("gemini-3.5-flash", "Gemini 3.5 Flash"),
        ("gemini-3.7-flash", "Gemini 3.7 Flash"),
        ("gemini-3.8-flash", "Gemini 3.8 Flash")
    ]

    static func chuanHoaModelQuetAnh(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if danhSachModelQuetAnh.contains(where: { $0.id == s }) {
            return s
        }
        return geminiModelMacDinh
    }

    static func tenHienThiModelQuetAnh(_ id: String) -> String {
        let chuan = chuanHoaModelQuetAnh(id)
        return danhSachModelQuetAnh.first(where: { $0.id == chuan })?.ten ?? "Tự động (3.6 Flash → 3.5 Lite)"
    }

    var kieuHienThi: KieuHienThiBaoCao = .bangTienDoNhom
    var phuongPhapQuetThiDua: PhuongPhapQuetThiDua = .bangDoc
    var danhSachCumTuLocBo: [String] = []
    var soCotXuatAnh: Int = 3
    var danhSachNhanVien: [NhanVienQuanLy] = CaiDatDMX.nhanVienMau
    /// Danh sách mã lệnh Bot (OA & VPS) nhân viên được phép dùng (tick chọn trong Quản lý nhân viên).
    var lenhBotNhanVienDuocDung: [String] = CaiDatDMX.lenhBotNhanVienMacDinh
    /// Cho phép Bot (OA & VPS) trả kết quả sức khỏe nhân viên (`sk`) trực tiếp trong nhóm LINE thay vì chỉ gửi riêng (DM).
    var choPhepBaoSucKhoeTrongNhom: Bool = false
    var chiaTargetNganhHang: [String: [String]] = [:]
    var mucTieuDoanhThuQDThang: [String: Double] = [:]
    var phanTramTargetLuyKe: Double = 100
    var phanTramTargetRealtime: Double = 100
    /// Rỗng nghĩa là theo dõi tất cả. Giá trị được lưu bằng khóa tên chuẩn, không làm mất dữ liệu quét gốc.
    var monThiDuaTheoDoiLuyKe: [String] = []
    var monThiDuaTheoDoiRealtime: [String] = []
    var nhomMonThiDua: [NhomMonThiDua] = NhomMonThiDua.macDinh
    var phanNhomMonThiDua: [String: String] = [:]
    var batHienThiTheoNhomThiDua: Bool = true
    var monThiDuaDanhDauSao: [String] = []
    var geminiApiKey: String = CaiDatDMX.geminiKeyMacDinh
    var geminiApiKey2: String = ""
    var geminiApiKey3: String = ""
    var geminiModel: String = CaiDatDMX.geminiModelMacDinh
    var quetAnhQuaVPS: Bool = false
    var dungGeminiQuetAnh: Bool = false
    var hienThiNangSuatNhanVien: Bool = true
    var kieuSapXepThiDua: Int = 0
    var giaoDienHienThi: String = "sang"
    /// Kiểu bố cục xuất ảnh báo cáo thi đua: "doc" (Kiểu 1: Ảnh dọc) hoặc "luoi_2x2" (Kiểu 2: Lưới 2×2).
    var kieuBoCucXuatAnh: String = "doc"
    var danhSachEventNhanVien: [DotEventNhanVien] = []
    var idEventNhanVienDangChon: String? = nil
    var danhSachDotThiDua: [DotThiDuaKhoangNgay] = []
    var idDotThiDuaDangChon: String? = nil

    enum CodingKeys: String, CodingKey {
        case kieuHienThi
        case phuongPhapQuetThiDua
        case danhSachCumTuLocBo
        case soCotXuatAnh
        case danhSachNhanVien
        case lenhBotNhanVienDuocDung
        case choPhepBaoSucKhoeTrongNhom
        case chiaTargetNganhHang
        case mucTieuDoanhThuQDThang
        case phanTramTargetLuyKe
        case phanTramTargetRealtime
        case monThiDuaTheoDoiLuyKe
        case monThiDuaTheoDoiRealtime
        case nhomMonThiDua
        case phanNhomMonThiDua
        case batHienThiTheoNhomThiDua
        case monThiDuaDanhDauSao
        case geminiApiKey
        case geminiApiKey2
        case geminiApiKey3
        case geminiModel
        case quetAnhQuaVPS
        case dungGeminiQuetAnh
        case hienThiNangSuatNhanVien
        case kieuSapXepThiDua
        case giaoDienHienThi
        case kieuBoCucXuatAnh
        case danhSachEventNhanVien
        case idEventNhanVienDangChon
        case danhSachDotThiDua
        case idDotThiDuaDangChon
    }

    static let tatCaLenhBotNhanVien: [MucLenhBotNhanVien] = [
        .init(maLenh: "sk", tenHienThi: "sk — Hồ sơ sức khỏe cá nhân", moTa: "Lệnh: sk, suckhoe • Chỉ xem ảnh sức khỏe của chính mình"),
        .init(maLenh: "dt", tenHienThi: "dt — Doanh thu Lũy kế & Realtime", moTa: "Lệnh: dt, doanhthu, luyke, msnv • Chỉ xem số của chính mình"),
        .init(maLenh: "rt", tenHienThi: "rt — Doanh thu Realtime hôm nay", moTa: "Lệnh: rt, realtime • Chỉ xem số Realtime của chính mình"),
        .init(maLenh: "myid", tenHienThi: "myid — Xem mã LINE ID cá nhân", moTa: "Lệnh: myid, id • Xem mã LINE ID & trạng thái gắn NV"),
        .init(maLenh: "tongquan", tenHienThi: "tongquan — Tổng quan siêu thị", moTa: "Lệnh: tongquan • Báo cáo tổng quan Lũy kế dự kiến toàn ST"),
        .init(maLenh: "thidua", tenHienThi: "thidua — Bảng Thi đua siêu thị", moTa: "Lệnh: thidua • Báo cáo Thi đua Lũy kế toàn ST"),
        .init(maLenh: "bieudo", tenHienThi: "bieudo — Biểu đồ Realtime tháng", moTa: "Lệnh: bieudo • Biểu đồ Realtime theo ngày trong tháng"),
        .init(maLenh: "nhanvien", tenHienThi: "nhanvien — Xếp hạng NV Lũy kế", moTa: "Lệnh: nhanvien, xephang • Bảng xếp hạng toàn bộ nhân viên"),
        .init(maLenh: "nvrealtime", tenHienThi: "nvrealtime — Xếp hạng NV Realtime", moTa: "Lệnh: nvrealtime • Bảng xếp hạng Realtime toàn bộ nhân viên"),
    ]

    static let lenhBotNhanVienMacDinh: [String] = ["sk", "dt", "rt", "myid"]

    static let nhanVienMau: [NhanVienQuanLy] = [
        .init(maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga"),
        .init(maNV: "34922", hoTen: "Đỗ Thị Chanh"),
        .init(maNV: "186532", hoTen: "Đỗ Thị Mỹ Linh"),
        .init(maNV: "285681", hoTen: "Hồ Ngọc Châu Ánh"),
        .init(maNV: "207241", hoTen: "Huỳnh Tấn Thành"),
        .init(maNV: "280417", hoTen: "Huỳnh Thành Đạt"),
        .init(maNV: "23997", hoTen: "Lê Thị Kim Phượng"),
        .init(maNV: "285688", hoTen: "Lê Tuấn"),
        .init(maNV: "194649", hoTen: "Nguyễn Hoàn Điện"),
        .init(maNV: "39665", hoTen: "Nguyễn Hữu Kha"),
        .init(maNV: "23986", hoTen: "Nguyễn Ngọc Đẩu"),
        .init(maNV: "201962", hoTen: "Nguyễn Thị Kim Loan"),
        .init(maNV: "65255", hoTen: "Nguyễn Thị Thu Thảo"),
        .init(maNV: "24939", hoTen: "Phan Hoàng Sơn"),
        .init(maNV: "65257", hoTen: "Phan Thương Vĩnh"),
        .init(maNV: "261423", hoTen: "Trần Nam Tùng"),
        .init(maNV: "293044", hoTen: "Võ Ngọc Vĩ")
    ]

    init(
        kieuHienThi: KieuHienThiBaoCao = .bangTienDoNhom,
        phuongPhapQuetThiDua: PhuongPhapQuetThiDua = .bangDoc,
        danhSachCumTuLocBo: [String] = [],
        soCotXuatAnh: Int = 3,
        danhSachNhanVien: [NhanVienQuanLy] = CaiDatDMX.nhanVienMau,
        lenhBotNhanVienDuocDung: [String] = CaiDatDMX.lenhBotNhanVienMacDinh,
        choPhepBaoSucKhoeTrongNhom: Bool = false,
        chiaTargetNganhHang: [String: [String]] = [:],
        mucTieuDoanhThuQDThang: [String: Double] = [:],
        phanTramTargetLuyKe: Double = 100,
        phanTramTargetRealtime: Double = 100,
        monThiDuaTheoDoiLuyKe: [String] = [],
        monThiDuaTheoDoiRealtime: [String] = [],
        nhomMonThiDua: [NhomMonThiDua] = NhomMonThiDua.macDinh,
        phanNhomMonThiDua: [String: String] = [:],
        batHienThiTheoNhomThiDua: Bool = true,
        monThiDuaDanhDauSao: [String] = [],
        geminiApiKey: String = CaiDatDMX.geminiKeyMacDinh,
        geminiApiKey2: String = "",
        geminiApiKey3: String = "",
        geminiModel: String = CaiDatDMX.geminiModelMacDinh,
        quetAnhQuaVPS: Bool = false,
        dungGeminiQuetAnh: Bool = false,
        hienThiNangSuatNhanVien: Bool = true,
        kieuSapXepThiDua: Int = 0,
        giaoDienHienThi: String = "sang",
        kieuBoCucXuatAnh: String = "doc",
        danhSachEventNhanVien: [DotEventNhanVien] = [],
        idEventNhanVienDangChon: String? = nil,
        danhSachDotThiDua: [DotThiDuaKhoangNgay] = [],
        idDotThiDuaDangChon: String? = nil
    ) {
        self.kieuHienThi = kieuHienThi
        self.phuongPhapQuetThiDua = phuongPhapQuetThiDua
        self.danhSachCumTuLocBo = danhSachCumTuLocBo
        self.soCotXuatAnh = soCotXuatAnh
        var dsNV = danhSachNhanVien.isEmpty ? Self.nhanVienMau : danhSachNhanVien
        for i in dsNV.indices {
            if dsNV[i].maNV == "65257" && dsNV[i].hoTen.count < 14 {
                dsNV[i].hoTen = "Phan Thương Vĩnh"
            }
        }
        if !dsNV.contains(where: { $0.maNV == "65257" }) {
            dsNV.append(.init(maNV: "65257", hoTen: "Phan Thương Vĩnh"))
        }
        self.danhSachNhanVien = NhanVienQuanLy.sapXepAZ(dsNV)
        self.lenhBotNhanVienDuocDung = lenhBotNhanVienDuocDung
        self.choPhepBaoSucKhoeTrongNhom = choPhepBaoSucKhoeTrongNhom
        self.chiaTargetNganhHang = chiaTargetNganhHang
        self.mucTieuDoanhThuQDThang = mucTieuDoanhThuQDThang
        self.phanTramTargetLuyKe = min(200, max(50, phanTramTargetLuyKe))
        self.phanTramTargetRealtime = min(200, max(50, phanTramTargetRealtime))
        self.monThiDuaTheoDoiLuyKe = monThiDuaTheoDoiLuyKe
        self.monThiDuaTheoDoiRealtime = monThiDuaTheoDoiRealtime
        self.nhomMonThiDua = nhomMonThiDua.isEmpty ? NhomMonThiDua.macDinh : nhomMonThiDua
        self.phanNhomMonThiDua = phanNhomMonThiDua
        self.batHienThiTheoNhomThiDua = batHienThiTheoNhomThiDua
        self.monThiDuaDanhDauSao = monThiDuaDanhDauSao
        self.geminiApiKey = geminiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Self.geminiKeyMacDinh : geminiApiKey
        self.geminiApiKey2 = geminiApiKey2.trimmingCharacters(in: .whitespacesAndNewlines)
        self.geminiApiKey3 = geminiApiKey3.trimmingCharacters(in: .whitespacesAndNewlines)
        self.geminiModel = Self.chuanHoaModelQuetAnh(geminiModel)
        self.quetAnhQuaVPS = quetAnhQuaVPS
        self.dungGeminiQuetAnh = dungGeminiQuetAnh
        self.hienThiNangSuatNhanVien = hienThiNangSuatNhanVien
        self.kieuSapXepThiDua = kieuSapXepThiDua
        self.giaoDienHienThi = giaoDienHienThi
        self.kieuBoCucXuatAnh = (kieuBoCucXuatAnh == "luoi_2x2" || kieuBoCucXuatAnh == "cot_tien_do") ? kieuBoCucXuatAnh : "doc"
        self.danhSachEventNhanVien = danhSachEventNhanVien
        self.idEventNhanVienDangChon = idEventNhanVienDangChon
        self.danhSachDotThiDua = danhSachDotThiDua
        self.idDotThiDuaDangChon = idDotThiDuaDangChon
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        _ = try? c.decode(KieuHienThiBaoCao.self, forKey: .kieuHienThi)
        kieuHienThi = .bangTienDoNhom
        if UserDefaults.standard.object(forKey: "dmx.caiDat.phuongPhapQuetThiDua.v2") != nil,
           let luuPP = PhuongPhapQuetThiDua(rawValue: UserDefaults.standard.integer(forKey: "dmx.caiDat.phuongPhapQuetThiDua.v2")) {
            phuongPhapQuetThiDua = luuPP
        } else if let pp = try? c.decode(PhuongPhapQuetThiDua.self, forKey: .phuongPhapQuetThiDua) {
            phuongPhapQuetThiDua = pp
        } else {
            phuongPhapQuetThiDua = .bangDoc
        }
        danhSachCumTuLocBo = (try? c.decode([String].self, forKey: .danhSachCumTuLocBo)) ?? []
        let cot = (try? c.decode(Int.self, forKey: .soCotXuatAnh)) ?? 3
        soCotXuatAnh = (cot >= 1 && cot <= 4) ? cot : 3
        var dsNV = (try? c.decode([NhanVienQuanLy].self, forKey: .danhSachNhanVien)) ?? []
        if dsNV.isEmpty { dsNV = Self.nhanVienMau }
        for i in dsNV.indices {
            if dsNV[i].maNV == "65257" && dsNV[i].hoTen.count < 14 {
                dsNV[i].hoTen = "Phan Thương Vĩnh"
            }
        }
        danhSachNhanVien = NhanVienQuanLy.sapXepAZ(dsNV)
        if let dsLenh = try? c.decodeIfPresent([String].self, forKey: .lenhBotNhanVienDuocDung) {
            let hopLe = Set(Self.tatCaLenhBotNhanVien.map(\.maLenh))
            lenhBotNhanVienDuocDung = dsLenh.filter { hopLe.contains($0) }
        } else {
            lenhBotNhanVienDuocDung = Self.lenhBotNhanVienMacDinh
        }
        choPhepBaoSucKhoeTrongNhom = (try? c.decode(Bool.self, forKey: .choPhepBaoSucKhoeTrongNhom)) ?? false
        chiaTargetNganhHang = (try? c.decode([String: [String]].self, forKey: .chiaTargetNganhHang)) ?? [:]
        mucTieuDoanhThuQDThang = (try? c.decode([String: Double].self, forKey: .mucTieuDoanhThuQDThang)) ?? [:]
        phanTramTargetLuyKe = min(200, max(50, (try? c.decode(Double.self, forKey: .phanTramTargetLuyKe)) ?? 100))
        phanTramTargetRealtime = min(200, max(50, (try? c.decode(Double.self, forKey: .phanTramTargetRealtime)) ?? 100))
        monThiDuaTheoDoiLuyKe = (try? c.decode([String].self, forKey: .monThiDuaTheoDoiLuyKe)) ?? []
        monThiDuaTheoDoiRealtime = (try? c.decode([String].self, forKey: .monThiDuaTheoDoiRealtime)) ?? []
        let nhomDoc = (try? c.decode([NhomMonThiDua].self, forKey: .nhomMonThiDua)) ?? []
        nhomMonThiDua = nhomDoc.isEmpty ? NhomMonThiDua.macDinh : nhomDoc
        phanNhomMonThiDua = (try? c.decode([String: String].self, forKey: .phanNhomMonThiDua)) ?? [:]
        batHienThiTheoNhomThiDua = (try? c.decode(Bool.self, forKey: .batHienThiTheoNhomThiDua)) ?? true
        monThiDuaDanhDauSao = (try? c.decode([String].self, forKey: .monThiDuaDanhDauSao)) ?? []
        let rawKey = (try? c.decode(String.self, forKey: .geminiApiKey))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let luuKeyUD = UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !luuKeyUD.isEmpty && luuKeyUD != Self.geminiKeyMacDinh {
            geminiApiKey = luuKeyUD
        } else if !rawKey.isEmpty && rawKey != Self.geminiKeyMacDinh {
            geminiApiKey = rawKey
        } else if !luuKeyUD.isEmpty {
            geminiApiKey = luuKeyUD
        } else {
            geminiApiKey = Self.geminiKeyMacDinh
        }
        let rawKey2 = (try? c.decode(String.self, forKey: .geminiApiKey2))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let luuKey2UD = UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey2")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        geminiApiKey2 = !luuKey2UD.isEmpty ? luuKey2UD : rawKey2

        let rawKey3 = (try? c.decode(String.self, forKey: .geminiApiKey3))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let luuKey3UD = UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey3")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        geminiApiKey3 = !luuKey3UD.isEmpty ? luuKey3UD : rawKey3

        let rawModel = (try? c.decode(String.self, forKey: .geminiModel))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let luuModelUD = UserDefaults.standard.string(forKey: Self.khoaUserDefaultsModelGemini)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        geminiModel = Self.chuanHoaModelQuetAnh(!luuModelUD.isEmpty ? luuModelUD : rawModel)
        if UserDefaults.standard.object(forKey: Self.khoaUserDefaultsQuetQuaVPS) != nil {
            quetAnhQuaVPS = UserDefaults.standard.bool(forKey: Self.khoaUserDefaultsQuetQuaVPS)
        } else {
            quetAnhQuaVPS = (try? c.decode(Bool.self, forKey: .quetAnhQuaVPS)) ?? false
        }
        dungGeminiQuetAnh = (try? c.decode(Bool.self, forKey: .dungGeminiQuetAnh)) ?? (phuongPhapQuetThiDua == .gemini)
        if let hienNS = try? c.decode(Bool.self, forKey: .hienThiNangSuatNhanVien) {
            hienThiNangSuatNhanVien = hienNS
        } else if UserDefaults.standard.object(forKey: "dmx.caiDat.hienThiNangSuatNhanVien") != nil {
            hienThiNangSuatNhanVien = UserDefaults.standard.bool(forKey: "dmx.caiDat.hienThiNangSuatNhanVien")
        } else {
            hienThiNangSuatNhanVien = true
        }
        if let sx = try? c.decode(Int.self, forKey: .kieuSapXepThiDua) {
            kieuSapXepThiDua = sx
        } else if UserDefaults.standard.object(forKey: "dmx.thiDua.kieuSapXep") != nil {
            kieuSapXepThiDua = UserDefaults.standard.integer(forKey: "dmx.thiDua.kieuSapXep")
        } else {
            kieuSapXepThiDua = 0
        }
        if let gd = try? c.decode(String.self, forKey: .giaoDienHienThi), !gd.isEmpty {
            giaoDienHienThi = gd
        } else {
            giaoDienHienThi = BangMauBCTD.giaoDienHienTai.rawValue
        }
        if let bc = try? c.decode(String.self, forKey: .kieuBoCucXuatAnh),
           bc == "doc" || bc == "luoi_2x2" || bc == "cot_tien_do" {
            kieuBoCucXuatAnh = bc
        } else {
            kieuBoCucXuatAnh = "doc"
        }
        danhSachEventNhanVien = (try? c.decode([DotEventNhanVien].self, forKey: .danhSachEventNhanVien)) ?? []
        idEventNhanVienDangChon = try? c.decodeIfPresent(String.self, forKey: .idEventNhanVienDangChon)
        danhSachDotThiDua = (try? c.decode([DotThiDuaKhoangNgay].self, forKey: .danhSachDotThiDua)) ?? []
        idDotThiDuaDangChon = try? c.decodeIfPresent(String.self, forKey: .idDotThiDuaDangChon)
    }

    /// Danh sách các Key do người dùng tự nhập ở 3 ô (nếu nhập 1 có 1, nhập 2 có 2, nhập 3 có 3)
    var danhSachKeyNguoiDungNhap: [String] {
        let k1UD = (UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let k2UD = (UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey2") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let k3UD = (UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey3") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        let k1Raw = (!k1UD.isEmpty && k1UD != Self.geminiKeyMacDinh) ? k1UD : geminiApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let k1 = (k1Raw == Self.geminiKeyMacDinh) ? "" : k1Raw
        let k2 = !k2UD.isEmpty ? k2UD : geminiApiKey2.trimmingCharacters(in: .whitespacesAndNewlines)
        let k3 = !k3UD.isEmpty ? k3UD : geminiApiKey3.trimmingCharacters(in: .whitespacesAndNewlines)

        var ds: [String] = []
        for k in [k1, k2, k3] where !k.isEmpty && !ds.contains(k) {
            ds.append(k)
        }
        return ds
    }

    /// Nếu người dùng nhập 1 key thì dùng đúng 1 key đó; nhập 2 key thì dùng 2 key; nhập 3 key thì dùng 3 key.
    /// Chỉ khi cả 3 ô đều trống mới dùng 1 key mặc định tích hợp sẵn.
    var danhSachGeminiApiKeyHieuLuc: [String] {
        let dsNhap = danhSachKeyNguoiDungNhap
        if !dsNhap.isEmpty {
            return dsNhap
        }
        return Self.geminiKeyMacDinh.isEmpty ? [] : [Self.geminiKeyMacDinh]
    }

    var geminiApiKeyHieuLuc: String {
        danhSachGeminiApiKeyHieuLuc.first ?? Self.geminiKeyMacDinh
    }

    func phanTramTarget(cho cheDo: LoaiCheDoDoanhThu) -> Double {
        cheDo == .luyKe ? phanTramTargetLuyKe : phanTramTargetRealtime
    }

    func khoaMonTheoDoi(cho cheDo: LoaiCheDoDoanhThu) -> [String] {
        cheDo == .luyKe ? monThiDuaTheoDoiLuyKe : monThiDuaTheoDoiRealtime
    }

    mutating func ganKhoaMonTheoDoi(_ danhSach: [String], cho cheDo: LoaiCheDoDoanhThu) {
        if cheDo == .luyKe { monThiDuaTheoDoiLuyKe = danhSach }
        else { monThiDuaTheoDoiRealtime = danhSach }
    }

    func nhomCuaMon(khoa: String) -> NhomMonThiDua? {
        guard let maNhom = phanNhomMonThiDua[khoa] else { return nil }
        return nhomMonThiDua.first(where: { $0.id == maNhom })
    }

    func coDanhDauSao(khoa: String) -> Bool {
        monThiDuaDanhDauSao.contains(khoa)
    }
}

struct DuBaoQuyDoiThang: Hashable {
    var mucTieuThang: Double
    var soNgayTrongThang: Int
    var mucTieuMoiNgay: Double
    var soNgayCoRealtime: Int
    var tongDTThucRealtime: Double
    var tongDTQDRealtime: Double
    var trungBinhThucMoiNgay: Double
    var trungBinhQDMoiNgay: Double
    var duKienThucCuoiThang: Double
    var duKienQDCuoiThang: Double
    var phanTramHTQDDuKien: Double
    var phanTramQuyDoiDuKien: Double
    var chenhLechDuKienCuoiThang: Double { duKienQDCuoiThang - mucTieuThang }
    var daHoanThanhDuKien: Bool { phanTramHTQDDuKien >= 99.995 }
}

struct DuLieuRealtimeNgayTrongThang: Hashable {
    var ngay: Date
    var khoaNgay: String
    var ngayTrongThang: Int
    var doanhThu: ThongTinDoanhThu

    var doanhThuThuc: Double { doanhThu.doanhThuThuc }
    var targetThuc: Double { doanhThu.targetThuc }
    var doanhThuQuyDoi: Double { doanhThu.doanhThuQuyDoi }
    var targetQuyDoi: Double { doanhThu.targetQuyDoi }
    var phanTramQuyDoi: Double { doanhThu.phanTramQuyDoi }
    var phanTramTraGop: Double { doanhThu.phanTramTraGop }
    var luotKhach: Double { doanhThu.luotKhach }
    var soBill: Double { doanhThu.soBill }
    var coDuLieu: Bool {
        doanhThu.doanhThuThuc > 0 || doanhThu.doanhThuQuyDoi > 0 || doanhThu.luotKhach > 0 || doanhThu.soBill > 0
    }
}

struct DuLieuNgayDMX: Codable {
    var khoaNgay: String
    var capNhatLuc: String
    var thongTinDonVi: String
    var doanhThu: ThongTinDoanhThu
    var doanhThuRealtime: ThongTinDoanhThu = ThongTinDoanhThu()
    var danhSachThiDua: [DongThiDua]
    var danhSachThiDuaRealtime: [DongThiDua] = []
    var thiDuaNhanVien: [String: [String: Double]] = [:]
    var thiDuaNhanVienRealtime: [String: [String: Double]] = [:]
    var doanhThuNhanVien: [DoanhThuNhanVienItem] = []
    var doanhThuNhanVienRealtime: [DoanhThuNhanVienItem] = []
    var sucKhoeBoSungNhanVien: [String: DuLieuSucKhoeBoSungNV] = [:]

    init(
        khoaNgay: String,
        capNhatLuc: String,
        thongTinDonVi: String,
        doanhThu: ThongTinDoanhThu,
        doanhThuRealtime: ThongTinDoanhThu = ThongTinDoanhThu(),
        danhSachThiDua: [DongThiDua],
        danhSachThiDuaRealtime: [DongThiDua] = [],
        thiDuaNhanVien: [String: [String: Double]] = [:],
        thiDuaNhanVienRealtime: [String: [String: Double]] = [:],
        doanhThuNhanVien: [DoanhThuNhanVienItem] = [],
        doanhThuNhanVienRealtime: [DoanhThuNhanVienItem] = [],
        sucKhoeBoSungNhanVien: [String: DuLieuSucKhoeBoSungNV] = [:]
    ) {
        self.khoaNgay = khoaNgay
        self.capNhatLuc = capNhatLuc
        self.thongTinDonVi = thongTinDonVi
        self.doanhThu = doanhThu
        self.doanhThuRealtime = doanhThuRealtime
        self.danhSachThiDua = danhSachThiDua
        self.danhSachThiDuaRealtime = danhSachThiDuaRealtime
        self.thiDuaNhanVien = thiDuaNhanVien
        self.thiDuaNhanVienRealtime = thiDuaNhanVienRealtime
        self.doanhThuNhanVien = doanhThuNhanVien
        self.doanhThuNhanVienRealtime = doanhThuNhanVienRealtime
        self.sucKhoeBoSungNhanVien = sucKhoeBoSungNhanVien
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        khoaNgay = (try? c.decode(String.self, forKey: .khoaNgay)) ?? ""
        capNhatLuc = (try? c.decode(String.self, forKey: .capNhatLuc)) ?? ""
        thongTinDonVi = (try? c.decode(String.self, forKey: .thongTinDonVi)) ?? ""
        doanhThu = (try? c.decode(ThongTinDoanhThu.self, forKey: .doanhThu)) ?? ThongTinDoanhThu()
        doanhThuRealtime = (try? c.decode(ThongTinDoanhThu.self, forKey: .doanhThuRealtime)) ?? ThongTinDoanhThu()
        danhSachThiDua = (try? c.decode([DongThiDua].self, forKey: .danhSachThiDua)) ?? []
        danhSachThiDuaRealtime = (try? c.decode([DongThiDua].self, forKey: .danhSachThiDuaRealtime)) ?? []
        thiDuaNhanVien = (try? c.decode([String: [String: Double]].self, forKey: .thiDuaNhanVien)) ?? [:]
        thiDuaNhanVienRealtime = (try? c.decode([String: [String: Double]].self, forKey: .thiDuaNhanVienRealtime)) ?? [:]
        doanhThuNhanVien = (try? c.decode([DoanhThuNhanVienItem].self, forKey: .doanhThuNhanVien)) ?? []
        doanhThuNhanVienRealtime = (try? c.decode([DoanhThuNhanVienItem].self, forKey: .doanhThuNhanVienRealtime)) ?? []
        sucKhoeBoSungNhanVien = (try? c.decode([String: DuLieuSucKhoeBoSungNV].self, forKey: .sucKhoeBoSungNhanVien)) ?? [:]
    }

    func danhSachThiDua(theo cheDo: LoaiCheDoDoanhThu) -> [DongThiDua] {
        switch cheDo {
        case .luyKe: return danhSachThiDua
        case .realtime: return danhSachThiDuaRealtime
        }
    }

    mutating func ganDanhSachThiDua(_ ds: [DongThiDua], theo cheDo: LoaiCheDoDoanhThu) {
        switch cheDo {
        case .luyKe: danhSachThiDua = ds
        case .realtime: danhSachThiDuaRealtime = ds
        }
    }

    func thiDuaNhanVien(theo cheDo: LoaiCheDoDoanhThu) -> [String: [String: Double]] {
        switch cheDo {
        case .luyKe: return thiDuaNhanVien
        case .realtime: return thiDuaNhanVienRealtime
        }
    }

    mutating func ganThiDuaNhanVien(_ bang: [String: [String: Double]], theo cheDo: LoaiCheDoDoanhThu) {
        switch cheDo {
        case .luyKe: thiDuaNhanVien = bang
        case .realtime: thiDuaNhanVienRealtime = bang
        }
    }

    func doanhThuNhanVien(theo cheDo: LoaiCheDoDoanhThu) -> [DoanhThuNhanVienItem] {
        switch cheDo {
        case .luyKe: return doanhThuNhanVien
        case .realtime: return doanhThuNhanVienRealtime
        }
    }

    mutating func ganDoanhThuNhanVien(_ ds: [DoanhThuNhanVienItem], theo cheDo: LoaiCheDoDoanhThu) {
        switch cheDo {
        case .luyKe: doanhThuNhanVien = ds
        case .realtime: doanhThuNhanVienRealtime = ds
        }
    }
}
