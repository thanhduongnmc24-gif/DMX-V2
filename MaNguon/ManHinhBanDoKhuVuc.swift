import UIKit
import MapKit
import CoreLocation
import Security

// MARK: - Mô Hình Dữ Liệu Quét Khu Vực, Siêu Thị Đã Lưu & Tuyến Phát Tờ Rơi

enum LoaiDiaDiemQuet: String, CaseIterable, Codable {
    case doiThu = "doi_thu"
    case heThongMWG = "he_thong_mwg"
    case truongHoc = "truong_hoc"
    case cho = "cho"
    case khac = "khac"

    var tieuDe: String {
        switch self {
        case .doiThu: return "Đối thủ"
        case .heThongMWG: return "ĐMX/TGDĐ"
        case .truongHoc: return "Trường học"
        case .cho: return "Chợ"
        case .khac: return "Khác"
        }
    }

    var tieuDeNgan: String {
        switch self {
        case .doiThu: return "Đối thủ"
        case .heThongMWG: return "ĐMX/TGDĐ"
        case .truongHoc: return "Trường"
        case .cho: return "Chợ"
        case .khac: return "Khác"
        }
    }

    var tieuDeDayDu: String {
        switch self {
        case .doiThu: return "Đối thủ (Điện máy / Gia dụng)"
        case .heThongMWG: return "Cửa hàng ĐMX / TGDĐ"
        case .truongHoc: return "Trường học"
        case .cho: return "Chợ"
        case .khac: return "Khác (Ăn uống, Thời trang, Thú cưng, Tiện ích)"
        }
    }

    var bieuTuongSF: String {
        switch self {
        case .doiThu: return "storefront.fill"
        case .heThongMWG: return "bolt.fill"
        case .truongHoc: return "graduationcap.fill"
        case .cho: return "basket.fill"
        case .khac: return "bag.fill"
        }
    }

    var mauChuDao: UIColor {
        switch self {
        case .doiThu: return UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)      // Đỏ #DC2626
        case .heThongMWG: return UIColor(red: 0.05, green: 0.58, blue: 0.53, alpha: 1.0)  // Xanh ngọc #0D9488
        case .truongHoc: return UIColor(red: 0.14, green: 0.39, blue: 0.92, alpha: 1.0)   // Xanh dương #2563EB
        case .cho: return UIColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1.0)         // Cam vàng #D97706
        case .khac: return UIColor(red: 0.49, green: 0.23, blue: 0.93, alpha: 1.0)        // Tím #7C3AED
        }
    }

    var mauNenNhat: UIColor {
        switch self {
        case .doiThu: return UIColor(red: 1.00, green: 0.95, blue: 0.95, alpha: 1.0)
        case .heThongMWG: return UIColor(red: 0.91, green: 0.99, blue: 0.97, alpha: 1.0)
        case .truongHoc: return UIColor(red: 0.93, green: 0.96, blue: 1.00, alpha: 1.0)
        case .cho: return UIColor(red: 1.00, green: 0.97, blue: 0.88, alpha: 1.0)
        case .khac: return UIColor(red: 0.96, green: 0.94, blue: 1.00, alpha: 1.0)
        }
    }

    /// Trọng số hiệu quả phát tờ rơi (Chợ & Trường học ưu tiên cao nhất, tiếp đến vùng Đối thủ)
    var diemUuTienToRoi: Double {
        switch self {
        case .cho: return 10.0
        case .truongHoc: return 9.0
        case .doiThu: return 7.0
        case .khac: return 3.5
        case .heThongMWG: return 0.0
        }
    }
}

struct DiaDiemSieuThiLuu: Codable, Equatable {
    let id: String
    var ten: String
    var viDo: Double
    var kinhDo: Double
    var dangChon: Bool

    var toaDo: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: viDo, longitude: kinhDo)
    }
}

private final class KhoDiaDiemSieuThi {
    static let dungChung = KhoDiaDiemSieuThi()
    private init() {}

    private let khoaLuu = "dmx_bando_ds_sieu_thi_luu_v1"

    func taiDanhSach() -> [DiaDiemSieuThiLuu] {
        guard let data = UserDefaults.standard.data(forKey: khoaLuu),
              let ds = try? JSONDecoder().decode([DiaDiemSieuThiLuu].self, from: data) else {
            return []
        }
        return ds
    }

    func luuDanhSach(_ ds: [DiaDiemSieuThiLuu]) {
        if let data = try? JSONEncoder().encode(ds) {
            UserDefaults.standard.set(data, forKey: khoaLuu)
        }
    }
}

struct DiaDiemQuet: Codable, Equatable {
    let id: String
    let ten: String
    let diaChi: String
    let loai: LoaiDiaDiemQuet
    let viDo: Double
    let kinhDo: Double
    let khoangCachMet: Double
    let nguon: String
    var soThuTuTuyen: Int? = nil

    var toaDo: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: viDo, longitude: kinhDo)
    }
}

// MARK: - Kho Lưu Từ Khóa & Danh Sách Đối Thủ Bị Loại Trừ (Bền Vững Qua Các Lần Quét)

struct DoiThuBiLoaiTru: Codable, Equatable {
    let id: String
    let ten: String
    let diaChi: String
    let viDo: Double
    let kinhDo: Double
    let khoangCachMet: Double
    let nguon: String
    let ngayLoaiTru: String

    func thanhDiaDiemQuet() -> DiaDiemQuet {
        DiaDiemQuet(
            id: id,
            ten: ten,
            diaChi: diaChi,
            loai: .doiThu,
            viDo: viDo,
            kinhDo: kinhDo,
            khoangCachMet: khoangCachMet,
            nguon: nguon
        )
    }
}

final class KhoLoaiTruDoiThu {
    static let dungChung = KhoLoaiTruDoiThu()
    static let tuKhoaMacDinh: [String] = ["điện cơ"]

    private let khoaTuKhoa = "dmx_bando_tukhoa_loaitru_doithu_v1"
    private let khoaDaKhoiTaoTuKhoa = "dmx_bando_tukhoa_loaitru_da_khoi_tao_v1"
    private let khoaDiaDiem = "dmx_bando_diadiem_loaitru_doithu_v1"
    private let khoaDongBo = NSLock()

    private init() {
        khoiTaoMacDinhNeuCan()
    }

    static func chuanHoa(_ s: String) -> String {
        return s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func khoiTaoMacDinhNeuCan() {
        let ud = UserDefaults.standard
        if !ud.bool(forKey: khoaDaKhoiTaoTuKhoa) {
            ud.set(Self.tuKhoaMacDinh, forKey: khoaTuKhoa)
            ud.set(true, forKey: khoaDaKhoiTaoTuKhoa)
        }
    }

    func layDanhSachTuKhoa() -> [String] {
        khoaDongBo.lock()
        defer { khoaDongBo.unlock() }
        return UserDefaults.standard.stringArray(forKey: khoaTuKhoa) ?? []
    }

    func luuDanhSachTuKhoa(_ ds: [String]) {
        khoaDongBo.lock()
        defer { khoaDongBo.unlock() }
        var ketQua: [String] = []
        var daCo = Set<String>()
        for raw in ds {
            let sach = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = Self.chuanHoa(sach)
            guard !norm.isEmpty, !daCo.contains(norm) else { continue }
            daCo.insert(norm)
            ketQua.append(sach)
        }
        UserDefaults.standard.set(ketQua, forKey: khoaTuKhoa)
        UserDefaults.standard.set(true, forKey: khoaDaKhoiTaoTuKhoa)
    }

    @discardableResult
    func themTuKhoa(_ rawText: String) -> Int {
        let cacMuc = rawText
            .components(separatedBy: CharacterSet(charactersIn: ",;\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cacMuc.isEmpty else { return 0 }
        var hienTai = layDanhSachTuKhoa()
        let soCu = hienTai.count
        hienTai.append(contentsOf: cacMuc)
        luuDanhSachTuKhoa(hienTai)
        return max(0, layDanhSachTuKhoa().count - soCu)
    }

    func xoaTuKhoa(tai index: Int) {
        var ds = layDanhSachTuKhoa()
        guard index >= 0 && index < ds.count else { return }
        ds.remove(at: index)
        luuDanhSachTuKhoa(ds)
    }

    func datLaiTuKhoaMacDinh() {
        luuDanhSachTuKhoa(Self.tuKhoaMacDinh)
    }

    func layDanhSachDiaDiemBiLoai() -> [DoiThuBiLoaiTru] {
        khoaDongBo.lock()
        defer { khoaDongBo.unlock() }
        guard let data = UserDefaults.standard.data(forKey: khoaDiaDiem),
              let ds = try? JSONDecoder().decode([DoiThuBiLoaiTru].self, from: data) else {
            return []
        }
        return ds
    }

    private func luuDanhSachDiaDiemBiLoai(_ ds: [DoiThuBiLoaiTru]) {
        khoaDongBo.lock()
        defer { khoaDongBo.unlock() }
        if let data = try? JSONEncoder().encode(ds) {
            UserDefaults.standard.set(data, forKey: khoaDiaDiem)
        }
    }

    func loaiTruDiaDiem(_ diem: DiaDiemQuet) {
        var ds = layDanhSachDiaDiemBiLoai()
        if ds.contains(where: { khop(muc: $0, voi: diem) }) { return }
        let df = DateFormatter()
        df.locale = Locale(identifier: "vi_VN")
        df.dateFormat = "HH:mm dd/MM/yyyy"
        let moi = DoiThuBiLoaiTru(
            id: diem.id,
            ten: diem.ten,
            diaChi: diem.diaChi,
            viDo: diem.viDo,
            kinhDo: diem.kinhDo,
            khoangCachMet: diem.khoangCachMet,
            nguon: diem.nguon,
            ngayLoaiTru: df.string(from: Date())
        )
        ds.insert(moi, at: 0)
        luuDanhSachDiaDiemBiLoai(ds)
    }

    func khoiPhucDiaDiem(id: String) -> DoiThuBiLoaiTru? {
        var ds = layDanhSachDiaDiemBiLoai()
        guard let idx = ds.firstIndex(where: { $0.id == id }) else { return nil }
        let muc = ds.remove(at: idx)
        luuDanhSachDiaDiemBiLoai(ds)
        return muc
    }

    func xoaTatCaDiaDiemBiLoai() -> [DoiThuBiLoaiTru] {
        let cu = layDanhSachDiaDiemBiLoai()
        luuDanhSachDiaDiemBiLoai([])
        return cu
    }

    private func khop(muc: DoiThuBiLoaiTru, voi diem: DiaDiemQuet) -> Bool {
        if muc.id == diem.id { return true }
        let tenA = Self.chuanHoa(muc.ten)
        let tenB = Self.chuanHoa(diem.ten)
        guard !tenA.isEmpty && tenA == tenB else { return false }
        let kc = CLLocation(latitude: muc.viDo, longitude: muc.kinhDo)
            .distance(from: CLLocation(latitude: diem.viDo, longitude: diem.kinhDo))
        return kc <= 120.0
    }

    func coBiLoaiTheoTuKhoa(ten: String, diaChi: String = "") -> Bool {
        let tuKhoas = layDanhSachTuKhoa().map { Self.chuanHoa($0) }.filter { !$0.isEmpty }
        guard !tuKhoas.isEmpty else { return false }
        let tenChuan = Self.chuanHoa(ten)
        let dcChuan = Self.chuanHoa(diaChi)
        return tuKhoas.contains { tk in
            tenChuan.contains(tk) || (!dcChuan.isEmpty && dcChuan.contains(tk))
        }
    }

    func laDiaDiemBiLoaiTru(_ diem: DiaDiemQuet) -> Bool {
        guard diem.loai == .doiThu else { return false }
        if coBiLoaiTheoTuKhoa(ten: diem.ten, diaChi: diem.diaChi) {
            return true
        }
        let ds = layDanhSachDiaDiemBiLoai()
        return ds.contains { khop(muc: $0, voi: diem) }
    }

    var tongSoMucDangLoc: Int {
        layDanhSachTuKhoa().count + layDanhSachDiaDiemBiLoai().count
    }
}

struct KetQuaTuyenPhatToRoi {
    let cacDiemDung: [DiaDiemQuet]
    let toaDoDuongDi: [CLLocationCoordinate2D]
    let tongQuangDuongMet: Double
    let thoiGianPhut: Int
    let laDuongThucTe: Bool
    let khoangCachTungChangMet: [Double]
    let chiDanTungBuoc: [BuocChiDanTuyen]
    let thoiGianXeMayPhut: Int
    let thoiGianDiBoPhut: Int

    init(
        cacDiemDung: [DiaDiemQuet],
        toaDoDuongDi: [CLLocationCoordinate2D],
        tongQuangDuongMet: Double,
        thoiGianPhut: Int,
        laDuongThucTe: Bool,
        khoangCachTungChangMet: [Double],
        chiDanTungBuoc: [BuocChiDanTuyen] = [],
        thoiGianXeMayPhut: Int? = nil,
        thoiGianDiBoPhut: Int? = nil
    ) {
        self.cacDiemDung = cacDiemDung
        self.toaDoDuongDi = toaDoDuongDi
        self.tongQuangDuongMet = tongQuangDuongMet
        self.thoiGianPhut = thoiGianPhut
        self.laDuongThucTe = laDuongThucTe
        self.khoangCachTungChangMet = khoangCachTungChangMet
        self.chiDanTungBuoc = chiDanTungBuoc
        self.thoiGianXeMayPhut = thoiGianXeMayPhut ?? BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: tongQuangDuongMet)
        self.thoiGianDiBoPhut = thoiGianDiBoPhut ?? BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: tongQuangDuongMet)
    }

    func sangBanLuu() -> KetQuaTuyenLuu {
        return KetQuaTuyenLuu(
            cacDiemDung: cacDiemDung,
            toaDoDuongDi: toaDoDuongDi.map { [$0.latitude, $0.longitude] },
            tongQuangDuongMet: tongQuangDuongMet,
            thoiGianPhut: thoiGianPhut,
            laDuongThucTe: laDuongThucTe,
            khoangCachTungChangMet: khoangCachTungChangMet,
            chiDanTungBuoc: chiDanTungBuoc,
            thoiGianXeMayPhut: thoiGianXeMayPhut,
            thoiGianDiBoPhut: thoiGianDiBoPhut
        )
    }

    static func tuBanLuu(_ luu: KetQuaTuyenLuu) -> KetQuaTuyenPhatToRoi {
        let coords = luu.toaDoDuongDi.compactMap { p -> CLLocationCoordinate2D? in
            guard p.count >= 2 else { return nil }
            return CLLocationCoordinate2D(latitude: p[0], longitude: p[1])
        }
        return KetQuaTuyenPhatToRoi(
            cacDiemDung: luu.cacDiemDung,
            toaDoDuongDi: coords,
            tongQuangDuongMet: luu.tongQuangDuongMet,
            thoiGianPhut: luu.thoiGianPhut,
            laDuongThucTe: luu.laDuongThucTe,
            khoangCachTungChangMet: luu.khoangCachTungChangMet,
            chiDanTungBuoc: luu.chiDanTungBuoc,
            thoiGianXeMayPhut: luu.thoiGianXeMayPhut,
            thoiGianDiBoPhut: luu.thoiGianDiBoPhut
        )
    }
}

// MARK: - Annotation & Overlay Tùy Biến Cho Bản Đồ

private final class GhimTamQuetAnnotation: NSObject, MKAnnotation {
    dynamic var coordinate: CLLocationCoordinate2D
    var title: String?
    var subtitle: String?
    var laSieuThiDaLuu: Bool = false

    init(
        coordinate: CLLocationCoordinate2D,
        title: String = "Tâm quét (Siêu thị)",
        subtitle: String? = "Chạm giữ bản đồ để di chuyển",
        laSieuThiDaLuu: Bool = false
    ) {
        self.coordinate = coordinate
        self.title = title
        self.subtitle = subtitle
        self.laSieuThiDaLuu = laSieuThiDaLuu
    }
}

private final class GhimDiaDiemAnnotation: NSObject, MKAnnotation {
    let diaDiem: DiaDiemQuet
    var coordinate: CLLocationCoordinate2D { diaDiem.toaDo }
    var title: String? {
        if let stt = diaDiem.soThuTuTuyen {
            return "#\(stt) \(diaDiem.ten)"
        }
        return diaDiem.ten
    }
    var subtitle: String? {
        let kc = Int(round(diaDiem.khoangCachMet))
        if diaDiem.diaChi.isEmpty {
            return "\(diaDiem.loai.tieuDe) • \(kc) m"
        }
        return "\(diaDiem.loai.tieuDe) • \(kc) m • \(diaDiem.diaChi)"
    }

    init(diaDiem: DiaDiemQuet) {
        self.diaDiem = diaDiem
    }
}

private final class TuyenPhatToRoiPolyline: MKPolyline {
    var laVienNen: Bool = false
    var mauTuyen: UIColor = BangMauBCTD.xanhDatVach
    var dangChinhSua: Bool = false
}

private final class DuongCanhBaoSaiTuyenPolyline: MKPolyline {
    var laSaiSangTuyenKhac: Bool = true
}

private final class VongBanKinhToRoiCircle: MKCircle {}

private final class GhimNhanTuyenAnnotation: NSObject, MKAnnotation {
    let tuyenId: String
    let soThuTu: Int
    let tenTuyen: String
    let moTa: String
    let mauTuyen: UIColor
    let coordinate: CLLocationCoordinate2D

    var title: String? { tenTuyen }
    var subtitle: String? { moTa }

    init(tuyenId: String = "", soThuTu: Int, tenTuyen: String, moTa: String, mauTuyen: UIColor, coordinate: CLLocationCoordinate2D) {
        self.tuyenId = tuyenId
        self.soThuTu = soThuTu
        self.tenTuyen = tenTuyen
        self.moTa = moTa
        self.mauTuyen = mauTuyen
        self.coordinate = coordinate
    }
}

private final class GhimDiemTuyenAnnotation: NSObject, MKAnnotation {
    let tuyenId: String
    let diemId: String
    var soThuTu: Int
    var tenDiem: String
    var diaChi: String
    var mauTuyen: UIColor
    var dangChinhSua: Bool
    @objc dynamic var coordinate: CLLocationCoordinate2D

    var title: String? { "#\(soThuTu) \(tenDiem)" }
    var subtitle: String? {
        if dangChinhSua {
            return diaChi.isEmpty ? "Giữ & kéo ghim để dời • Chạm nút bút để sửa/xóa" : "\(diaChi) • Giữ & kéo để dời"
        }
        return diaChi.isEmpty ? "Điểm dừng phát tờ rơi #\(soThuTu)" : diaChi
    }

    init(
        tuyenId: String,
        diemId: String,
        soThuTu: Int,
        tenDiem: String,
        diaChi: String,
        mauTuyen: UIColor,
        dangChinhSua: Bool,
        coordinate: CLLocationCoordinate2D
    ) {
        self.tuyenId = tuyenId
        self.diemId = diemId
        self.soThuTu = soThuTu
        self.tenDiem = tenDiem
        self.diaChi = diaChi
        self.mauTuyen = mauTuyen
        self.dangChinhSua = dangChinhSua
        self.coordinate = coordinate
    }
}

private final class GhimBangChungAnnotation: NSObject, MKAnnotation {
    let bangChung: BangChungPhatToRoi
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: bangChung.viDoCheckIn, longitude: bangChung.kinhDoCheckIn)
    }
    var title: String? { "✅ \(bangChung.tenDiaDiem) (\(bangChung.tenNhanSu))" }
    var subtitle: String? { "\(bangChung.trangThaiViTri.nhan) • \(bangChung.thoiGianHienThi)" }

    init(bangChung: BangChungPhatToRoi) {
        self.bangChung = bangChung
    }
}

// MARK: - Dịch Vụ Quét Đa Nguồn (Overpass OSM + Apple MKLocalSearch + Google Places Tùy Chọn)

private final class DichVuQuetKhuVuc {
    static let dungChung = DichVuQuetKhuVuc()
    private init() {}

    static let khoaGoogleApiKey = "dmx_google_maps_api_key_v1"
    private static let dichVuKeychainGG = "com.thanhduong.v2dmx.google-places-key"

    var googleApiKey: String {
        get {
            if let keyKC = Self.docGoogleKeyTuKeychain(), !keyKC.isEmpty {
                return keyKC
            }
            // Di chuyển tự động key cũ từ UserDefaults sang Keychain để bảo mật tốt hơn
            let cu = (UserDefaults.standard.string(forKey: Self.khoaGoogleApiKey) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !cu.isEmpty {
                Self.luuGoogleKeyVaoKeychain(cu)
                UserDefaults.standard.removeObject(forKey: Self.khoaGoogleApiKey)
                return cu
            }
            return ""
        }
        set {
            let sach = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            UserDefaults.standard.removeObject(forKey: Self.khoaGoogleApiKey)
            Self.luuGoogleKeyVaoKeychain(sach)
        }
    }

    private static func docGoogleKeyTuKeychain() -> String? {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: dichVuKeychainGG,
            kSecAttrAccount as String: khoaGoogleApiKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &ref) == errSecSuccess,
              let data = ref as? Data else { return nil }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func luuGoogleKeyVaoKeychain(_ key: String) {
        let xoa: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: dichVuKeychainGG,
            kSecAttrAccount as String: khoaGoogleApiKey
        ]
        SecItemDelete(xoa as CFDictionary)
        guard !key.isEmpty, let data = key.data(using: .utf8) else { return }
        var them = xoa
        them[kSecValueData as String] = data
        them[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(them as CFDictionary, nil)
    }

    private let phienMang: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 14
        cfg.timeoutIntervalForResource = 22
        return URLSession(configuration: cfg)
    }()

    /// Quét đồng thời nhiều tâm (1 hoặc nhiều siêu thị/địa điểm) rồi hợp nhất, loại trùng
    func quetNhieuTam(
        cacTam: [CLLocationCoordinate2D],
        banKinhMet: Double,
        capNhatTrangThai: @escaping (String) -> Void,
        hoanThanh: @escaping ([DiaDiemQuet], [String]) -> Void
    ) {
        guard !cacTam.isEmpty else {
            DispatchQueue.main.async { hoanThanh([], []) }
            return
        }

        let nhomTong = DispatchGroup()
        let khoa = NSLock()
        var tatCaGop: [DiaDiemQuet] = []
        var nguonSet: Set<String> = []

        DispatchQueue.main.async {
            if cacTam.count > 1 {
                capNhatTrangThai("Đang quét đồng thời \(cacTam.count) vị trí đã chọn...")
            } else {
                capNhatTrangThai("Đang quét đối thủ, ĐMX/TGDĐ, trường học & chợ...")
            }
        }

        for tam in cacTam {
            nhomTong.enter()
            quetMotTam(tam: tam, banKinhMet: banKinhMet) { ds, dsNguon in
                khoa.lock()
                tatCaGop.append(contentsOf: ds)
                for n in dsNguon { nguonSet.insert(n) }
                khoa.unlock()
                nhomTong.leave()
            }
        }

        nhomTong.notify(queue: .global(qos: .userInitiated)) {
            let daLoc = self.hopNhatVaLoaiTrungNhieuTam(tatCaGop, cacTam: cacTam, banKinhMet: banKinhMet)
            DispatchQueue.main.async {
                hoanThanh(daLoc, Array(nguonSet).sorted())
            }
        }
    }

    private func quetMotTam(
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        hoanThanh: @escaping ([DiaDiemQuet], [String]) -> Void
    ) {
        let nhom = DispatchGroup()
        let khoa = NSLock()
        var tatCa: [DiaDiemQuet] = []
        var ghiChuNguon: [String] = []

        func themKetQua(_ ds: [DiaDiemQuet], tenNguon: String) {
            khoa.lock()
            tatCa.append(contentsOf: ds)
            if !ds.isEmpty { ghiChuNguon.append(tenNguon) }
            khoa.unlock()
        }

        // 1. Nguồn Apple MapKit LocalSearch
        nhom.enter()
        quetBangAppleLocalSearch(tam: tam, banKinhMet: banKinhMet) { ds in
            themKetQua(ds, tenNguon: "Apple Map")
            nhom.leave()
        }

        // 2. Nguồn OpenStreetMap Overpass API
        nhom.enter()
        quetBangOverpassOSM(tam: tam, banKinhMet: banKinhMet) { ds in
            themKetQua(ds, tenNguon: "OpenStreetMap")
            nhom.leave()
        }

        // 3. Nguồn Google Places API (nếu người dùng đã nhập API Key)
        let keyGG = googleApiKey
        if !keyGG.isEmpty {
            nhom.enter()
            quetBangGooglePlaces(tam: tam, banKinhMet: banKinhMet, apiKey: keyGG) { ds in
                themKetQua(ds, tenNguon: "Google Places")
                nhom.leave()
            }
        }

        nhom.notify(queue: .global(qos: .userInitiated)) {
            hoanThanh(tatCa, ghiChuNguon)
        }
    }

    // MARK: 1. Apple MKLocalSearch

    private func quetBangAppleLocalSearch(
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        hoanThanh: @escaping ([DiaDiemQuet]) -> Void
    ) {
        let vung = MKCoordinateRegion(
            center: tam,
            latitudinalMeters: banKinhMet * 2.15,
            longitudinalMeters: banKinhMet * 2.15
        )
        let truyVan: [(String, LoaiDiaDiemQuet)] = [
            ("Điện Máy Xanh", .heThongMWG),
            ("Thế Giới Di Động", .heThongMWG),
            ("điện máy", .doiThu),
            ("gia dụng", .doiThu),
            ("điện lạnh", .doiThu),
            ("máy lạnh", .doiThu),
            ("điện thoại", .doiThu),
            ("cửa hàng điện tử", .doiThu),
            ("trường học", .truongHoc),
            ("trường tiểu học", .truongHoc),
            ("trường THCS", .truongHoc),
            ("trường THPT", .truongHoc),
            ("trường mầm non", .truongHoc),
            ("chợ", .cho),
            ("nhà hàng quán ăn", .khac),
            ("cà phê trà sữa", .khac),
            ("shop quần áo thời trang", .khac),
            ("thú cưng pet shop", .khac),
            ("siêu thị mini nhà thuốc", .khac)
        ]

        let nhom = DispatchGroup()
        let khoa = NSLock()
        var ketQua: [DiaDiemQuet] = []
        let viTriTam = CLLocation(latitude: tam.latitude, longitude: tam.longitude)

        for (tuKhoa, loaiGoiY) in truyVan {
            nhom.enter()
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = tuKhoa
            req.region = vung
            req.resultTypes = .pointOfInterest

            let search = MKLocalSearch(request: req)
            search.start { resp, _ in
                defer { nhom.leave() }
                guard let items = resp?.mapItems else { return }
                var danhSachTam: [DiaDiemQuet] = []
                for item in items {
                    let ten = (item.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !ten.isEmpty else { continue }
                    let toaDo = item.placemark.coordinate
                    let kc = viTriTam.distance(from: CLLocation(latitude: toaDo.latitude, longitude: toaDo.longitude))
                    guard kc <= banKinhMet else { continue }

                    if let cat = item.pointOfInterestCategory, self.laDanhMucAppleBiLoai(cat) {
                        continue
                    }
                    let diaChi = self.dinhDangDiaChi(item.placemark)
                    guard let loaiChuan = self.phanLoaiChinhXac(ten: ten, diaChi: diaChi, goiY: loaiGoiY, tagOSMChacChan: false) else {
                        continue
                    }

                    let id = "apple_\(loaiChuan.rawValue)_\(Int(toaDo.latitude * 100000))_\(Int(toaDo.longitude * 100000))"
                    danhSachTam.append(DiaDiemQuet(
                        id: id,
                        ten: ten,
                        diaChi: diaChi,
                        loai: loaiChuan,
                        viDo: toaDo.latitude,
                        kinhDo: toaDo.longitude,
                        khoangCachMet: kc,
                        nguon: "Apple"
                    ))
                }
                khoa.lock()
                ketQua.append(contentsOf: danhSachTam)
                khoa.unlock()
            }
        }

        nhom.notify(queue: .global(qos: .userInitiated)) {
            hoanThanh(ketQua)
        }
    }

    private func dinhDangDiaChi(_ pm: MKPlacemark) -> String {
        let phan = [pm.subThoroughfare, pm.thoroughfare, pm.subLocality, pm.locality]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return phan.joined(separator: ", ")
    }

    // MARK: 2. OpenStreetMap Overpass API

    private func quetBangOverpassOSM(
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        hoanThanh: @escaping ([DiaDiemQuet]) -> Void
    ) {
        let r = Int(max(100, min(20000, banKinhMet)))
        let lat = String(format: "%.6f", tam.latitude)
        let lon = String(format: "%.6f", tam.longitude)

        let query = """
        [out:json][timeout:16];
        (
          nwr(around:\(r),\(lat),\(lon))["amenity"~"^(school|kindergarten|college|university|marketplace|restaurant|cafe|fast_food|pharmacy|veterinary)$"];
          nwr(around:\(r),\(lat),\(lon))["shop"~"^(electronics|appliance|electrical|houseware|hifi|computer|mobile_phone|marketplace|clothes|fashion|pet|convenience|supermarket|bakery|beauty|hairdresser|shoes|cosmetics)$"];
          nwr(around:\(r),\(lat),\(lon))["name"~"^(Chợ|Trường|Điện [Mm]áy|Điện [Ll]ạnh|Điện [Tt]hoại|Máy [Ll]ạnh|Thế [Gg]iới [Dd]i [Đđ]ộng|TopZone|Gia [Dd]ụng|Siêu [Tt]hị Điện)",i];
        );
        out center tags 420;
        """

        let cacMayChu = [
            "https://overpass-api.de/api/interpreter",
            "https://overpass.kumi.systems/api/interpreter"
        ]

        goiOverpass(danhSachURL: cacMayChu, chiSo: 0, query: query, tam: tam, banKinhMet: banKinhMet, hoanThanh: hoanThanh)
    }

    private func goiOverpass(
        danhSachURL: [String],
        chiSo: Int,
        query: String,
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        hoanThanh: @escaping ([DiaDiemQuet]) -> Void
    ) {
        guard chiSo < danhSachURL.count, let url = URL(string: danhSachURL[chiSo]) else {
            hoanThanh([])
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        req.setValue("DMX-V2-iOS/1.0", forHTTPHeaderField: "User-Agent")
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let body = "data=" + (query.addingPercentEncoding(withAllowedCharacters: allowed) ?? query)
        req.httpBody = body.data(using: .utf8)

        phienMang.dataTask(with: req) { [weak self] data, resp, err in
            guard let self = self else { hoanThanh([]); return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if err != nil || code != 200 || data == nil {
                self.goiOverpass(danhSachURL: danhSachURL, chiSo: chiSo + 1, query: query, tam: tam, banKinhMet: banKinhMet, hoanThanh: hoanThanh)
                return
            }
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let elements = json["elements"] as? [[String: Any]] else {
                hoanThanh([])
                return
            }

            let viTriTam = CLLocation(latitude: tam.latitude, longitude: tam.longitude)
            var ketQua: [DiaDiemQuet] = []

            for el in elements {
                let tags = el["tags"] as? [String: Any] ?? [:]
                let ten = ((tags["name"] as? String) ?? (tags["brand"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !ten.isEmpty else { continue }

                var latVal: Double?
                var lonVal: Double?
                if let la = el["lat"] as? Double, let lo = el["lon"] as? Double {
                    latVal = la; lonVal = lo
                } else if let center = el["center"] as? [String: Any],
                          let la = center["lat"] as? Double, let lo = center["lon"] as? Double {
                    latVal = la; lonVal = lo
                }
                guard let la = latVal, let lo = lonVal else { continue }

                let kc = viTriTam.distance(from: CLLocation(latitude: la, longitude: lo))
                guard kc <= banKinhMet else { continue }

                let amenity = (tags["amenity"] as? String ?? "").lowercased()
                let shop = (tags["shop"] as? String ?? "").lowercased()

                let goiY: LoaiDiaDiemQuet?
                let tagChacChan: Bool
                if ["school", "kindergarten", "college", "university"].contains(amenity) {
                    goiY = .truongHoc
                    tagChacChan = true
                } else if amenity == "marketplace" || shop == "marketplace" {
                    goiY = .cho
                    tagChacChan = true
                } else if ["electronics", "appliance", "electrical", "houseware", "hifi", "computer", "mobile_phone"].contains(shop) {
                    goiY = .doiThu
                    tagChacChan = true
                } else if ["restaurant", "cafe", "fast_food", "pharmacy", "veterinary"].contains(amenity)
                            || ["clothes", "fashion", "pet", "convenience", "supermarket", "bakery", "beauty", "hairdresser", "shoes", "cosmetics"].contains(shop) {
                    goiY = .khac
                    tagChacChan = true
                } else {
                    goiY = nil
                    tagChacChan = false
                }

                let duong = (tags["addr:street"] as? String) ?? ""
                let soNha = (tags["addr:housenumber"] as? String) ?? ""
                let phuong = (tags["addr:suburb"] as? String) ?? (tags["addr:district"] as? String) ?? ""
                let diaChi = [soNha, duong, phuong].filter { !$0.isEmpty }.joined(separator: ", ")

                guard let loaiChuan = self.phanLoaiChinhXac(ten: ten, diaChi: diaChi, goiY: goiY, tagOSMChacChan: tagChacChan) else {
                    continue
                }

                let idNum = el["id"] as? Int64 ?? Int64(la * 100000)
                ketQua.append(DiaDiemQuet(
                    id: "osm_\(idNum)",
                    ten: ten,
                    diaChi: diaChi,
                    loai: loaiChuan,
                    viDo: la,
                    kinhDo: lo,
                    khoangCachMet: kc,
                    nguon: "OSM"
                ))
            }

            hoanThanh(ketQua)
        }.resume()
    }

    // MARK: 3. Google Places API (Tùy chọn khi người dùng nhập Key)

    private func quetBangGooglePlaces(
        tam: CLLocationCoordinate2D,
        banKinhMet: Double,
        apiKey: String,
        hoanThanh: @escaping ([DiaDiemQuet]) -> Void
    ) {
        let r = Int(max(100, min(50000, banKinhMet)))
        let loc = "\(tam.latitude),\(tam.longitude)"
        let dsTruyVan: [(String, LoaiDiaDiemQuet)] = [
            ("keyword=Điện+Máy+Xanh+Thế+Giới+Di+Động", .heThongMWG),
            ("type=electronics_store&keyword=điện+máy+gia+dụng", .doiThu),
            ("type=home_goods_store&keyword=gia+dụng", .doiThu),
            ("type=school", .truongHoc),
            ("keyword=chợ", .cho),
            ("type=restaurant", .khac),
            ("type=clothing_store", .khac),
            ("type=pet_store", .khac)
        ]

        let nhom = DispatchGroup()
        let khoa = NSLock()
        var ketQua: [DiaDiemQuet] = []
        let viTriTam = CLLocation(latitude: tam.latitude, longitude: tam.longitude)

        for (thamSo, loaiGoiY) in dsTruyVan {
            let raw = "https://maps.googleapis.com/maps/api/place/nearbysearch/json?location=\(loc)&radius=\(r)&\(thamSo)&language=vi&key=\(apiKey)"
            guard let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let url = URL(string: encoded) else { continue }
            nhom.enter()
            phienMang.dataTask(with: url) { [weak self] data, _, _ in
                defer { nhom.leave() }
                guard let self = self, let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let results = json["results"] as? [[String: Any]] else { return }

                var tamDS: [DiaDiemQuet] = []
                for item in results {
                    let ten = (item["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !ten.isEmpty,
                          let geo = item["geometry"] as? [String: Any],
                          let l = geo["location"] as? [String: Any],
                          let la = l["lat"] as? Double,
                          let lo = l["lng"] as? Double else { continue }

                    let kc = viTriTam.distance(from: CLLocation(latitude: la, longitude: lo))
                    guard kc <= banKinhMet else { continue }
                    let diaChi = (item["vicinity"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

                    guard let loaiChuan = self.phanLoaiChinhXac(ten: ten, diaChi: diaChi, goiY: loaiGoiY, tagOSMChacChan: false) else {
                        continue
                    }

                    let pid = (item["place_id"] as? String) ?? "gg_\(Int(la * 100000))_\(Int(lo * 100000))"
                    tamDS.append(DiaDiemQuet(
                        id: pid,
                        ten: ten,
                        diaChi: diaChi,
                        loai: loaiChuan,
                        viDo: la,
                        kinhDo: lo,
                        khoangCachMet: kc,
                        nguon: "Google"
                    ))
                }
                khoa.lock()
                ketQua.append(contentsOf: tamDS)
                khoa.unlock()
            }.resume()
        }

        nhom.notify(queue: .global(qos: .userInitiated)) {
            hoanThanh(ketQua)
        }
    }

    // MARK: Phân Loại & Loại Trùng Thông Minh Cho Thị Trường Việt Nam

    private func chuanHoaChuoi(_ s: String) -> String {
        return s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func laDanhMucAppleBiLoai(_ cat: MKPointOfInterestCategory) -> Bool {
        let danhMucLoai: Set<MKPointOfInterestCategory> = [
            .parking, .evCharger, .atm, .postOffice, .police, .fireStation,
            .beach, .campground, .marina, .publicTransport, .airport
        ]
        return danhMucLoai.contains(cat)
    }

    private func coTuNguyen(_ chuoi: String, tu: String) -> Bool {
        let pattern = "(^|[^\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: tu) + "($|[^\\p{L}\\p{N}])"
        return chuoi.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private func phanLoaiChinhXac(
        ten: String,
        diaChi: String,
        goiY: LoaiDiaDiemQuet?,
        tagOSMChacChan: Bool
    ) -> LoaiDiaDiemQuet? {
        let tenGoc = ten.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let t = chuanHoaChuoi(ten)
        guard !t.isEmpty else { return nil }

        // 1. Nhận diện hệ thống Điện Máy Xanh / Thế Giới Di Động / TopZone
        let laHeThongMWG = t.contains("dien may xanh")
            || t.contains("the gioi di dong")
            || t.contains("topzone")
            || coTuNguyen(t, tu: "dmx")
            || coTuNguyen(t, tu: "tgdd")
        if laHeThongMWG {
            return .heThongMWG
        }

        // 2. Loại trừ các cơ quan hành chính / trạm ATM / bãi giữ xe không phải điểm kinh doanh
        let loaiTruPhiThuongMai = [
            "cong an", "uy ban", "ubnd", "buu dien", "bai giu xe", "chua ", "nha tho", "ben xe"
        ]
        if loaiTruPhiThuongMai.contains(where: { t.contains($0) }) || coTuNguyen(t, tu: "atm") {
            return nil
        }

        // 3. Nhóm KHÁC (Nhà hàng, quán ăn, cafe, trà sữa, shop quần áo, thời trang, thú cưng, pet shop, siêu thị mini, spa, nhà thuốc...)
        // Đặt trước Chợ & Đối thủ để KHÔNG BAO GIỜ nhầm "Thịt Chó" thành "Chợ" hay quán ăn/showroom thành "Đối thủ"
        let nhomAnUong = [
            "nha hang", "quan an", "quan nhau", "quan com", "com tam", "com ga", "com binh dan",
            "bun bo", "bun cha", "bun rieu", "bun dau", "bun thit", "pho bo", "pho ga", "mi quang",
            "hu tieu", "banh mi", "banh xeo", "banh canh", "banh cuon", "banh beo", "banh trang",
            "lau ", "nuong ", "hai san", "thit cho", "thit de", "thit trau", "vit quay", "ga ran",
            "dac san", "am thuc", "buffet", "tra sua", "ca phe", "cafe", "coffee", "bia hoi",
            "quan bia", "karaoke", "bakery", "tiem banh", "an vat", "be thui", "chao long",
            "chao vit", "chao ech", "quan oc", "oc ", "bo ne", "bo kho", "pizza", "burger",
            "kfc", "lotteria", "jollibee", "highlands", "phuc long", "trung nguyen", "quán "
        ]
        let nhomShopThoiTrangThuCung = [
            "quan ao", "thoi trang", "fashion", "boutique", "giay dep", "tui xach", "my pham",
            "cosmetic", "thu cung", "pet shop", "petshop", "pet ", "thu y", "grooming",
            "shop ", "cua hang thoi trang", "ao dai", "me va be", "do choi tre em", "nha sach",
            "hoa tuoi", "tiem vang", "salon", "cat toc", "tham my", "spa ", "massage", "nail",
            "nha thuoc", "pharmacy", "long chau", "an khang", "pharmacity", "phong kham", "nha khoa",
            "tap hoa", "bach hoa xanh", "winmart", "vinmart", "circle k", "gs25", "7-eleven",
            "coopfood", "satrafoods", "familymart", "ministop", "sieu thi mini",
            "khach san", "nha nghi", "homestay", "hotel", "motel", "resort", "bida", "billiards"
        ]
        let nhomXeCo = [
            "o to", "oto", "garage", "gara", "rua xe", "sua xe", "xe may", "xe dap",
            "phu tung", "lop xe", "vo xe", "cham soc xe", "cay xang", "tram xang",
            "petrolimex", "pvoil", "showroom", "dai ly xe", "hyundai", "toyota", "honda",
            "mazda", "vinfast", "mitsubishi", "suzuki", "yamaha", "ford ", "chevrolet",
            "mercedes", "bmw ", "kia ", "isuzu", "thaco", "mua ban xe", "noi that xe"
        ]

        let laNhomAnUong = nhomAnUong.contains(where: { t.contains($0) || tenGoc.contains($0) })
            || coTuNguyen(t, tu: "quan")
            || coTuNguyen(t, tu: "pho")
            || coTuNguyen(t, tu: "bun")
            || coTuNguyen(t, tu: "com")
            || coTuNguyen(t, tu: "bar")
            || coTuNguyen(t, tu: "pub")
        let laNhomThuongMaiKhac = nhomShopThoiTrangThuCung.contains(where: { t.contains($0) })
            || nhomXeCo.contains(where: { t.contains($0) })

        // Kiểm tra ngoại lệ: nếu rõ ràng là đối thủ điện máy/điện thoại (VD: FPT Shop, CellphoneS, Điện Máy Chợ Lớn) thì không đẩy sang Khác
        let tuKhoaDoiThuChuan = [
            "dien may", "sieu thi dien may", "nguyen kim", "mediamart", "pico", "dien may cho lon",
            "fpt shop", "cellphones", "viettel store", "hoang ha mobile", "di dong viet",
            "bach long", "phong vu", "gearvn", "hacom", "minh tuan mobile", "24hstore", "hc center",
            "dien lanh", "may lanh", "dieu hoa", "tu lanh", "may giat", "tu dong", "may nuoc nong",
            "dien thoai", "di dong", "smartphone", "iphone", "mobile", "laptop", "may tinh",
            "vi tinh", "tin hoc", "phu kien dien thoai", "sua chua dien thoai", "ep kinh",
            "gia dung", "do gia dung", "dien gia dung", "dien tu", "thiet bi dien", "do dien",
            "may loc nuoc", "bep tu", "bep dien", "quat dien", "noi com", "tivi", "am thanh",
            "lock&lock", "elmich", "sunhouse", "kangaroo", "karofi", "daikin", "panasonic",
            "samsung", "toshiba", "sharp", "aqua", "casper", "nagakawa", "midea", "electrolux",
            "sony", "lg electronics", "bosch"
        ]
        if tuKhoaDoiThuChuan.contains(where: { t.contains($0) }) {
            if KhoLoaiTruDoiThu.dungChung.coBiLoaiTheoTuKhoa(ten: ten, diaChi: diaChi) {
                return nil
            }
            return .doiThu
        }

        if laNhomAnUong || laNhomThuongMaiKhac {
            return .khac
        }

        // 4. Nhận diện CHỢ (giữ dấu tiếng Việt "chợ" hoặc tag marketplace OSM)
        let laDienMayChoLon = t.contains("dien may cho lon") || t.contains("sieu thi dien may")
        if !laDienMayChoLon {
            let laChoCoDau = coTuNguyen(tenGoc, tu: "chợ")
            let laMarketOSM = (tagOSMChacChan && goiY == .cho)
            if laChoCoDau || laMarketOSM {
                if !t.contains("dien may") && !t.contains("sieu thi") && !t.contains("mini") {
                    return .cho
                }
            }
        }

        // 5. Nhận diện TRƯỜNG HỌC
        let tuKhoaTruong = [
            "truong ", "tieu hoc", "thcs", "thpt", "mam non", "mau giao", "nha tre",
            "dai hoc", "cao dang", "trung cap", "hoc vien", "school", "kindergarten",
            "university", "college", "academy", "anh ngu", "ngoai ngu"
        ]
        if tuKhoaTruong.contains(where: { t.contains($0) }) || (tagOSMChacChan && goiY == .truongHoc) {
            return .truongHoc
        }

        // 6. Fallback chuẩn theo tag OSM hoặc truy vấn nhóm Khác
        if tagOSMChacChan && goiY == .doiThu {
            if KhoLoaiTruDoiThu.dungChung.coBiLoaiTheoTuKhoa(ten: ten, diaChi: diaChi) {
                return nil
            }
            return .doiThu
        }
        if goiY == .khac {
            return .khac
        }

        return nil
    }

    private func hopNhatVaLoaiTrungNhieuTam(
        _ danhSach: [DiaDiemQuet],
        cacTam: [CLLocationCoordinate2D],
        banKinhMet: Double
    ) -> [DiaDiemQuet] {
        let dsLocTam = cacTam.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }

        func khoangCachNhoNhatDenCacTam(_ item: DiaDiemQuet) -> Double {
            let loc = CLLocation(latitude: item.viDo, longitude: item.kinhDo)
            return dsLocTam.map { $0.distance(from: loc) }.min() ?? item.khoangCachMet
        }

        func uuTienNguon(_ n: String) -> Int {
            switch n {
            case "Google": return 3
            case "Apple": return 2
            default: return 1
            }
        }

        let chuanHoaKC: [DiaDiemQuet] = danhSach.compactMap { item in
            if KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru(item) {
                return nil
            }
            let kcMin = khoangCachNhoNhatDenCacTam(item)
            guard kcMin <= banKinhMet else { return nil }
            return DiaDiemQuet(
                id: item.id,
                ten: item.ten,
                diaChi: item.diaChi,
                loai: item.loai,
                viDo: item.viDo,
                kinhDo: item.kinhDo,
                khoangCachMet: kcMin,
                nguon: item.nguon
            )
        }

        let sapXep = chuanHoaKC.sorted { a, b in
            if uuTienNguon(a.nguon) != uuTienNguon(b.nguon) {
                return uuTienNguon(a.nguon) > uuTienNguon(b.nguon)
            }
            return a.khoangCachMet < b.khoangCachMet
        }

        var ketQua: [DiaDiemQuet] = []
        for item in sapXep {
            let tenChuan = chuanHoaChuoi(item.ten)
            let locItem = CLLocation(latitude: item.viDo, longitude: item.kinhDo)

            let biTrung = ketQua.contains { daCo in
                guard daCo.loai == item.loai else { return false }
                let kc = locItem.distance(from: CLLocation(latitude: daCo.viDo, longitude: daCo.kinhDo))
                if kc < 55 { return true }
                let tenDaCo = chuanHoaChuoi(daCo.ten)
                if kc < 180 && (tenChuan == tenDaCo || tenChuan.contains(tenDaCo) || tenDaCo.contains(tenChuan)) {
                    return true
                }
                return false
            }

            if !biTrung {
                ketQua.append(item)
            }
        }

        return ketQua.sorted { $0.khoangCachMet < $1.khoangCachMet }
    }
}

// MARK: - Bộ Tối Ưu Tuyến Đường Phát Tờ Rơi Hiệu Quả Nhất (TSP + 2-opt + OSRM Road Routing)

private final class BoToiUuTuyenPhatToRoi {
    static let dungChung = BoToiUuTuyenPhatToRoi()
    private init() {}

    private let phienMang: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 15
        return URLSession(configuration: cfg)
    }()

    func tinhTuyenHieuQuaNhat(
        tam: CLLocationCoordinate2D,
        tenDiemXuatPhat: String = "Siêu thị (Tâm quét)",
        danhSach: [DiaDiemQuet],
        banKinhMet: Double = 2000,
        hoanThanh: @escaping (KetQuaTuyenPhatToRoi?) -> Void
    ) {
        // Ưu tiên Chợ, Trường học và Đối thủ trong đúng bán kính phát tờ rơi (nếu trống mới mở rộng sang điểm Khác)
        let trongBanKinh = danhSach.filter { $0.khoangCachMet <= banKinhMet + 25.0 }
        let dsUuTien = trongBanKinh.filter { $0.loai == .cho || $0.loai == .truongHoc || $0.loai == .doiThu }
        let dsPhatToRoi = !dsUuTien.isEmpty ? dsUuTien : trongBanKinh.filter { $0.loai != .heThongMWG }
        guard !dsPhatToRoi.isEmpty else {
            DispatchQueue.main.async { hoanThanh(nil) }
            return
        }

        let viTriAll = dsPhatToRoi.map { CLLocation(latitude: $0.viDo, longitude: $0.kinhDo) }
        var diemSo: [(DiaDiemQuet, Double)] = []
        for (i, item) in dsPhatToRoi.enumerated() {
            var score = item.loai.diemUuTienToRoi
            var lanCan = 0
            for (j, otherLoc) in viTriAll.enumerated() where i != j {
                if viTriAll[i].distance(from: otherLoc) <= 300 {
                    lanCan += 1
                }
            }
            score += Double(min(lanCan, 6)) * 1.4
            score += max(0, 2.0 - item.khoangCachMet / 1500.0)
            diemSo.append((item, score))
        }

        // Trải đều điểm dừng khắp cả 4 hướng & vươn rộng ra toàn bộ bán kính quét (không bị bó hẹp quanh tâm!)
        let kcToiThieu = max(180.0, banKinhMet * 0.14)
        let sapXepDiem = diemSo.sorted { $0.1 > $1.1 }

        // Chia 4 góc phần tư so với tâm và chọn cân bằng từng hướng (mỗi hướng tối đa 3 điểm: cả vòng trong & vòng ngoài)
        var nhomGoc: [[DiaDiemQuet]] = [[], [], [], []]
        for (uv, _) in sapXepDiem {
            let dLat = uv.viDo - tam.latitude
            let dLon = uv.kinhDo - tam.longitude
            let g: Int
            if dLat >= 0 && dLon >= 0 { g = 0 }
            else if dLat < 0 && dLon >= 0 { g = 1 }
            else if dLat < 0 && dLon < 0 { g = 2 }
            else { g = 3 }
            nhomGoc[g].append(uv)
        }

        var daChon: [DiaDiemQuet] = []
        func thuThemDiem(_ uv: DiaDiemQuet, minDist: Double) -> Bool {
            let locUV = CLLocation(latitude: uv.viDo, longitude: uv.kinhDo)
            let quaGan = daChon.contains {
                locUV.distance(from: CLLocation(latitude: $0.viDo, longitude: $0.kinhDo)) < minDist
            }
            if !quaGan {
                daChon.append(uv)
                return true
            }
            return false
        }

        // Vòng 1: Lấy 1 điểm xa/vòng ngoài (>= 45% bán kính) ở mỗi hướng để mở rộng phạm vi phủ đều toàn vòng tròn
        for g in 0..<4 {
            if let xa = nhomGoc[g].first(where: { $0.khoangCachMet >= banKinhMet * 0.45 }) {
                _ = thuThemDiem(xa, minDist: kcToiThieu)
            }
        }
        // Vòng 2: Bổ sung đều từng hướng cho đủ tối đa 11 điểm nóng
        var vong = 0
        while daChon.count < 11 && vong < 8 {
            var coThem = false
            for g in 0..<4 {
                if daChon.count >= 11 { break }
                for uv in nhomGoc[g] {
                    if daChon.contains(where: { $0.id == uv.id }) { continue }
                    if thuThemDiem(uv, minDist: kcToiThieu) {
                        coThem = true
                        break
                    }
                }
            }
            if !coThem { break }
            vong += 1
        }
        // Nếu vẫn ít hơn 6 điểm do mật độ thưa, nới khoảng cách tối thiểu xuống 120m
        if daChon.count < 6 {
            for (uv, _) in sapXepDiem where !daChon.contains(where: { $0.id == uv.id }) {
                if daChon.count >= 11 { break }
                _ = thuThemDiem(uv, minDist: 120)
            }
        }
        if daChon.isEmpty, let dau = dsPhatToRoi.first {
            daChon = [dau]
        }

        let thuTuToiUu = toiUuThuTuTSP(xuatPhat: tam, cacDiem: daChon)
        var diemCoSoThuTu: [DiaDiemQuet] = []
        for (idx, var d) in thuTuToiUu.enumerated() {
            d.soThuTuTuyen = idx + 1
            diemCoSoThuTu.append(d)
        }

        var kcTungChang: [Double] = []
        var diemTruoc = CLLocation(latitude: tam.latitude, longitude: tam.longitude)
        var tongThang: Double = 0
        for d in diemCoSoThuTu {
            let loc = CLLocation(latitude: d.viDo, longitude: d.kinhDo)
            let seg = diemTruoc.distance(from: loc)
            kcTungChang.append(seg)
            tongThang += seg
            diemTruoc = loc
        }

        var chuoiToaDo: [String] = [String(format: "%.6f,%.6f", tam.longitude, tam.latitude)]
        for d in diemCoSoThuTu {
            chuoiToaDo.append(String(format: "%.6f,%.6f", d.kinhDo, d.viDo))
        }
        let urlStr = "https://router.project-osrm.org/route/v1/driving/\(chuoiToaDo.joined(separator: ";"))?overview=full&geometries=geojson&steps=true"

        guard let url = URL(string: urlStr) else {
            let duPhong = taoKetQuaDuPhong(tam: tam, tenDiemXuatPhat: tenDiemXuatPhat, diem: diemCoSoThuTu, kcChang: kcTungChang, tongThang: tongThang)
            DispatchQueue.main.async { hoanThanh(duPhong) }
            return
        }

        var req = URLRequest(url: url)
        req.setValue("DMX-V2-iOS/1.0", forHTTPHeaderField: "User-Agent")

        phienMang.dataTask(with: req) { [weak self] data, resp, err in
            guard let self = self else { return }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if err == nil, code == 200, let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let routes = json["routes"] as? [[String: Any]],
               let firstRoute = routes.first,
               let geom = firstRoute["geometry"] as? [String: Any],
               let coords = geom["coordinates"] as? [[Double]],
               coords.count >= 2 {

                let polyCoords = coords.compactMap { pair -> CLLocationCoordinate2D? in
                    guard pair.count >= 2 else { return nil }
                    return CLLocationCoordinate2D(latitude: pair[1], longitude: pair[0])
                }
                let dist = (firstRoute["distance"] as? Double) ?? (tongThang * 1.3)
                let durSec = firstRoute["duration"] as? Double
                var legDists = kcTungChang
                let legs = (firstRoute["legs"] as? [[String: Any]]) ?? []
                if legs.count == diemCoSoThuTu.count {
                    legDists = legs.map { ($0["distance"] as? Double) ?? 0 }
                }

                let dsDiemMucTieu = diemCoSoThuTu.map {
                    DiemMucTieuTuyen(id: $0.id, ten: $0.ten, diaChi: $0.diaChi, loaiRaw: $0.loai.tieuDe, viDo: $0.viDo, kinhDo: $0.kinhDo)
                }
                let chiDan = BoDanDuongTuyenThucTe.xayDungChiDanTuOSRM(
                    legs: legs,
                    tenDiemXuatPhat: tenDiemXuatPhat,
                    cacDiemDung: dsDiemMucTieu
                )
                let phutXeMay = BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: dist, durationOSRMGiay: durSec)
                let phutDiBo = BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: dist)
                let ketQua = KetQuaTuyenPhatToRoi(
                    cacDiemDung: diemCoSoThuTu,
                    toaDoDuongDi: polyCoords,
                    tongQuangDuongMet: dist,
                    thoiGianPhut: phutXeMay,
                    laDuongThucTe: true,
                    khoangCachTungChangMet: legDists,
                    chiDanTungBuoc: chiDan,
                    thoiGianXeMayPhut: phutXeMay,
                    thoiGianDiBoPhut: phutDiBo
                )
                DispatchQueue.main.async { hoanThanh(ketQua) }
            } else {
                let duPhong = self.taoKetQuaDuPhong(tam: tam, tenDiemXuatPhat: tenDiemXuatPhat, diem: diemCoSoThuTu, kcChang: kcTungChang, tongThang: tongThang)
                DispatchQueue.main.async { hoanThanh(duPhong) }
            }
        }.resume()
    }

    private func taoKetQuaDuPhong(
        tam: CLLocationCoordinate2D,
        tenDiemXuatPhat: String,
        diem: [DiaDiemQuet],
        kcChang: [Double],
        tongThang: Double
    ) -> KetQuaTuyenPhatToRoi {
        var coords = [tam]
        coords.append(contentsOf: diem.map { $0.toaDo })
        let uocLuongMet = tongThang * 1.32
        let phutXM = BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: uocLuongMet)
        let phutDB = BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: uocLuongMet)
        var buoc: [BuocChiDanTuyen] = [
            BuocChiDanTuyen(stt: 1, hanhDong: "🚩 Xuất phát", noiDung: "Bắt đầu từ \(tenDiemXuatPhat)", khoangCachMet: 0, laDiemDung: false)
        ]
        for (i, d) in diem.enumerated() {
            let seg = i < kcChang.count ? kcChang[i] * 1.32 : d.khoangCachMet
            buoc.append(BuocChiDanTuyen(
                stt: buoc.count + 1,
                hanhDong: "📍 Điểm #\(i + 1)",
                noiDung: "Đến \(d.ten) (\(d.loai.tieuDe)) • ước lượng \(BoDanDuongTuyenThucTe.dinhDangKhoangCach(seg))",
                khoangCachMet: seg,
                laDiemDung: true
            ))
        }
        return KetQuaTuyenPhatToRoi(
            cacDiemDung: diem,
            toaDoDuongDi: coords,
            tongQuangDuongMet: uocLuongMet,
            thoiGianPhut: phutXM,
            laDuongThucTe: false,
            khoangCachTungChangMet: kcChang.map { $0 * 1.32 },
            chiDanTungBuoc: buoc,
            thoiGianXeMayPhut: phutXM,
            thoiGianDiBoPhut: phutDB
        )
    }

    private func khoangCach(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    private func toiUuThuTuTSP(xuatPhat: CLLocationCoordinate2D, cacDiem: [DiaDiemQuet]) -> [DiaDiemQuet] {
        guard cacDiem.count > 1 else { return cacDiem }
        var conLai = cacDiem
        var loTrinh: [DiaDiemQuet] = []
        var hienTai = xuatPhat

        while !conLai.isEmpty {
            var chiSoTotNhat = 0
            var kcNhoNhat = Double.greatestFiniteMagnitude
            for (idx, d) in conLai.enumerated() {
                let kc = khoangCach(hienTai, d.toaDo)
                if kc < kcNhoNhat {
                    kcNhoNhat = kc
                    chiSoTotNhat = idx
                }
            }
            let chon = conLai.remove(at: chiSoTotNhat)
            loTrinh.append(chon)
            hienTai = chon.toaDo
        }

        func tongChieuDai(_ arr: [DiaDiemQuet]) -> Double {
            guard !arr.isEmpty else { return 0 }
            var sum = khoangCach(xuatPhat, arr[0].toaDo)
            for i in 0..<(arr.count - 1) {
                sum += khoangCach(arr[i].toaDo, arr[i + 1].toaDo)
            }
            return sum
        }

        var caiThien = true
        var vong = 0
        while caiThien && vong < 30 {
            caiThien = false
            vong += 1
            let n = loTrinh.count
            guard n >= 3 else { break }
            var bestLen = tongChieuDai(loTrinh)
            for i in 0..<(n - 1) {
                for j in (i + 1)..<n {
                    var thu = loTrinh
                    thu[i...j].reverse()
                    let len = tongChieuDai(thu)
                    if len + 1.0 < bestLen {
                        loTrinh = thu
                        bestLen = len
                        caiThien = true
                    }
                }
            }
        }

        return loTrinh
    }
}

// MARK: - Màn Hình Chính Tích Hợp Google Maps & Quét Bán Kính

final class ManHinhBanDoKhuVuc: UIViewController, MKMapViewDelegate, CLLocationManagerDelegate, UITextFieldDelegate, UIGestureRecognizerDelegate, MKLocalSearchCompleterDelegate {

    private enum KieuNenBanDo: Int {
        case googleDuongPho = 0
        case googleVeTinh = 1
        case appleMap = 2
    }

    private static let khoaViDoLuu = "dmx_bando_tam_lat_v1"
    private static let khoaKinhDoLuu = "dmx_bando_tam_lon_v1"
    private static let khoaBanKinhLuu = "dmx_bando_bankinh_v1"
    private static let khoaDaChinhTuyenThuCong = "dmx_bando_da_chinh_tuyen_thu_cong_v1"

    // Trạng thái dữ liệu
    private let quanLyViTri = CLLocationManager()
    private var tamQuet: CLLocationCoordinate2D = CLLocationCoordinate2D(latitude: 16.0544, longitude: 108.2022)
    private var tenTamQuet: String = "Tâm quét (Siêu thị)"
    private var banKinhMet: Double = 2000
    private var kieuNenBanDo: KieuNenBanDo = .googleDuongPho
    private var hienTuyenToRoi: Bool = true
    private var dangPhongToBanDo: Bool = false
    private var dangQuet: Bool = false

    private var dsSieuThiDaLuu: [DiaDiemSieuThiLuu] = []
    private var tatCaDiaDiem: [DiaDiemQuet] = []
    private var ketQuaTuyen: KetQuaTuyenPhatToRoi? = nil
    private var thoiGianQuetGanNhat: String = ""
    private var nguonQuetGanNhat: [String] = []
    private var thongBaoQuetLuu: String = ""
    private var phienDanDuongID: Int = 0
    private var lopTileGoogle: MKTileOverlay?

    // Giao diện chính
    private let cuonChinh = UIScrollView()
    private let nganChinh = UIStackView()

    // Thanh chuyển 3 tab con gọn gàng: Bản đồ (tích hợp Quét điểm thu gọn) | Lịch phát | Kiểm soát
    private let chonTabConKhuVuc = UISegmentedControl(items: ["🗺️ Bản đồ", "📅 Lịch phát", "🛡️ Kiểm soát"])
    private let nganTabBanDo = UIStackView()
    private let nganTabQuetDiem = UIStackView()
    private let nganTabLichPhat = UIStackView()
    private let nganTabKiemSoat = UIStackView()

    // Thanh tóm tắt siêu thị & panel thiết lập có thể thu gọn (mặc định gọn để Bản đồ hiện ngay trên cùng)
    private let khungThanhTomTatBanDo = UIView()
    private let nhanTenSieuThiTomTat = UILabel()
    private let nhanPhuTomTatBanDo = UILabel()
    private let nutMoThietLapBanDo = UIButton(type: .system)
    private let nutDongBoNhanhBanDo = UIButton(type: .system)
    private let khungDieuKhienQuet = UIView()
    private var dangMoThietLapBanDo: Bool = false

    // Dải cảnh báo sai tuyến nổi gọn ngay trên Bản đồ (bấm để nhảy thẳng sang Tab Kiểm soát)
    private let khungCanhBaoSaiBanDo = UIControl()
    private let nhanCanhBaoSaiBanDo = UILabel()

    // Thanh xem thử bản nháp phân tuyến trên Bản đồ (ẩn khi không xem thử)
    private let khungXemThuBanNhap = UIView()
    private let nhanXemThuBanNhap = UILabel()
    private let nutDuyetBanNhapXemThu = UIButton(type: .system)
    private let nutThoatXemThuBanNhap = UIButton(type: .system)

    // Trạng thái cụm Web vệ tinh riêng & Bản nháp từ DMX275
    private var webUrlCaNhan: String? = nil
    private var nguoiChotTuyenHienTai: String = DichVuDongBo.taiKhoanAdminGoc
    private var soBanNhapChoDuyet: Int = 0
    private var keHoachChinhThucTuWeb: KeHoachMaTranTuan? = nil
    private var nguoiCapNhatWebGanNhat: String? = nil
    private var banNhapDangXemThu: (draft: DichVuDongBo.BanNhapTuyenToRoiDMX, keHoachTruocDo: KeHoachMaTranTuan?)? = nil

    // Khối phân quyền Chốt tuyến & Bản nháp trong Tab Lịch phát
    private let khungQuyenChotTuyen = UIView()
    private let nhanQuyenChotTuyen = UILabel()
    private let nutPhatHanhHoacGuiNhap = UIButton(type: .system)
    private let nutMoBanNhapTuyen = UIButton(type: .system)
    private let nutDanLichNVNhanh = UIButton(type: .system)
    private let nutTaiBanChinhThucTuWeb = UIButton(type: .system)
    private let hangNutQuyen = UIStackView()
    private let hangNutQuyenDuoi = UIStackView()

    // Nút mở/thu gọn lưới 2x2 cấu hình chia tuyến trong Tab Lịch phát
    private let nutMoCauHinhChiaTuyen = UIButton(type: .system)
    private let khungCauHinhTuyenBoc = UIView()
    private var dangMoCauHinhChiaTuyen: Bool = false

    // Giao diện trực quan trong Tab Kiểm soát (thống kê nhanh + lọc + danh sách check-in sai/đúng điểm)
    private let nhanSoTongKiemSoat = UILabel()
    private let nhanSoDungKiemSoat = UILabel()
    private let nhanSoSaiKiemSoat = UILabel()
    private let theKPISaiKiemSoat = UIView()
    private let chonLocKiemSoat = UISegmentedControl(items: ["🚨 Sai điểm", "📸 Tất cả", "🟢 Đúng tuyến"])
    private let nganDanhSachKiemSoat = UIStackView()

    // Khối điều khiển tìm kiếm, siêu thị đã lưu & bán kính
    private let oTimDiaChi = UITextField()
    private let nutTimDiaChi = UIButton(type: .system)
    private let nutViTriToi = UIButton(type: .system)
    private let boGoiYDiaChi = MKLocalSearchCompleter()
    private var dsGoiYTimKiem: [MKLocalSearchCompletion] = []
    private var dsKetQuaTimDiaChi: [MKMapItem] = []
    private let khungKetQuaTimDiaChi = UIView()
    private let nhanTieuDeKetQuaTim = UILabel()
    private let nganKetQuaTimDiaChi = UIStackView()
    private let nutLuuSieuThi = UIButton(type: .system)
    private let cuonSieuThiDaLuu = UIScrollView()
    private let nganSieuThiDaLuu = UIStackView()
    private let nhanGoiYSieuThi = UILabel()
    private let oNhapBanKinh = UITextField()
    private let nutQuetKhuVuc = UIButton(type: .system)
    private let vongQuayQuet = UIActivityIndicatorView(style: .medium)
    private let nhanTrangThaiQuet = UILabel()
    private let nutLocDoiThu = UIButton(type: .system)
    private let nutCauHinhGoogleKey = UIButton(type: .system)
    private let nutThemTuyenMoiHeader = UIButton(type: .system)
    private var cacNutBanKinhNhanh: [UIButton] = []
    private let nutChonBanKinhPhatQuet = UIButton(type: .system)
    private var cacNutBanKinhPhatNhanh: [UIButton] = []
    private let nutChonSoTuyenQuet = UIButton(type: .system)
    private var cacNutSoTuyenQuetNhanh: [UIButton] = []

    // Khối Bản đồ & Thanh chỉnh sửa tuyến phát tờ rơi trực tiếp
    private let khungBanDo = UIView()
    private var rangBuocChieuCaoBanDo: NSLayoutConstraint?
    private let banDo = MKMapView()
    private let chonKieuBanDo = UISegmentedControl(items: ["GG Bản đồ", "GG Vệ tinh", "Apple"])
    private let nutCheDoTrangThaiPhat = UIButton(type: .system)
    private let nutBatTatTuyen = UIButton(type: .system)
    private let nutPhongToBanDo = UIButton(type: .system)
    private let nhanGoiYBanDo = UILabel()
    private var cheDoTrangThaiPhat: Bool = false

    private var dangChinhSuaTuyen: Bool = false
    private var tuyenDangChinhId: String? = nil
    private var lichSuChinhTuyen: [TuyenPhatToRoiMaTran] = []
    private var daChinhSuaTuyenThuCong: Bool = false
    private var henBamDuongWorkItem: DispatchWorkItem? = nil
    private var chamThemDiemBanDo: UITapGestureRecognizer? = nil
    private var dangBamDuongChinhTuyen: Bool = false
    private var dangKeoGhimDiem: Bool = false

    private let khungThanhChinhTuyen = UIView()
    private let nhanTieuDeChinhTuyen = UILabel()
    private let nhanGoiYChinhTuyen = UILabel()
    private let vongQuayChinhTuyen = UIActivityIndicatorView(style: .medium)
    private let nutDanhSachDiemChinh = UIButton(type: .system)
    private let nutHoanTacChinh = UIButton(type: .system)
    private let nutBamDuongChinh = UIButton(type: .system)
    private let nutLuuXongChinh = UIButton(type: .system)

    // Dữ liệu check-in đồng bộ từ PWA (Google Sheet BC-Phát tờ rơi)
    private var dsCheckInPWA: [BanGhiCheckInPWA] = KhoCheckInPWADongBo.dungChung.taiDanhSachLuu()
    private var dangDongBoPWA: Bool = false

    // Khối xem nhanh lộ trình tuyến đang chọn (ẩn khi đã gộp gọn vào khung tuyến chính)
    private let khungChiTietTuyenChon = UIView()
    private let nhanTieuDeTuyenChon = UILabel()
    private let nhanNoiDungTuyenChon = UILabel()
    private let nutXemChiTietLoTrinh = UIButton(type: .system)
    private let nutMoGGMapsTuyenChon = UIButton(type: .system)

    // 6 thẻ thống kê KPI 1 dòng duy nhất dưới bản đồ (bấm vào ô bất kỳ mở popup bảng chi tiết + xuất ảnh)
    private let nhanSoTatCa = UILabel()
    private let nhanSoDoiThu = UILabel()
    private let nhanSoMWG = UILabel()
    private let nhanSoTruongHoc = UILabel()
    private let nhanSoCho = UILabel()
    private let nhanSoKhac = UILabel()

    // Thẻ Chọn tuyến & Xem chỉ dẫn rẽ trái/phải (đã bỏ danh sách 1, 2, 3, 4...)
    private let khungTuyenToRoi = UIView()
    private let nhanTieuDeKhungTuyen = UILabel()
    private let cuonChonTuyenChiDan = UIScrollView()
    private let nganChonTuyenChiDan = UIStackView()
    private let nhanTomTatTuyen = UILabel()
    private let nhanKhungGioVang = UILabel()
    private let nutChiDanTuyenToiUu = UIButton(type: .system)
    private let nutChinhSuaTuyenTrongKhung = UIButton(type: .system)
    private let nutMoGoogleMapsTuyen = UIButton(type: .system)
    private let nutCopyKeHoach = UIButton(type: .system)

    // Trạng thái & giao diện Ma trận phát tờ rơi xoay vòng — Đồng bộ 2 chiều qua Cloudflare D1 + R2 (DMX275)
    private var danhSachKhoiPG: [KhoiLichTuanExcel] = []
    private var danhSachKhoiNV: [KhoiLichTuanExcel] = []
    private var khoiLichPG: KhoiLichTuanExcel? = nil
    private var khoiLichNV: KhoiLichTuanExcel? = nil
    private var maCumWebDaNap: String = ""
    private var keHoachMaTran: KeHoachMaTranTuan? = nil
    private var cauHinhPhanTuyen: CauHinhPhanTuyenToRoi = KhoMaTranPhatToRoi.dungChung.taiCauHinhPhanTuyen()

    private let khungMaTranToRoi = UIView()
    private let nutNhacChuNhat = UIButton(type: .system)
    private let khungNhacTuyen = UIView()
    private let nhanNhacTuyenChuaPhat = UILabel()
    private let nhanTrangThaiDongBo = UILabel()
    private let nutDongBoDMX275 = UIButton(type: .system)
    private let vongQuayDMX275 = UIActivityIndicatorView(style: .medium)
    private let nutChonTuanPG = UIButton(type: .system)
    private let nutCongDMX275 = UIButton(type: .system)
    private let nutChonSoPG = UIButton(type: .system)
    private let nutChonSoNV = UIButton(type: .system)
    private let nutChonSoTuyen = UIButton(type: .system)
    private let nutChonBanKinhToRoi = UIButton(type: .system)
    private let nhanTomTatXoayVong = UILabel()
    private let nutTaoMaTran = UIButton(type: .system)
    private let nutCopyMaTran = UIButton(type: .system)
    private let nutXemLichCa = UIButton(type: .system)
    private let nutSoXoayTuaThang = UIButton(type: .system)
    private let nutKiemSoatTuan = UIButton(type: .system)
    private let nutLocNhanSuMaTran = UIButton(type: .system)
    private let khungLichNhanSuChon = UIView()
    private let nganLichNhanSuChon = UIStackView()
    private var tenNhanSuDangLoc: String? = nil
    private var tuyenDangLocTrenBanDo: String? = nil
    private let cuonChuThichTuyen = UIScrollView()
    private let nganChuThichTuyen = UIStackView()
    private let chonLocMaTran = UISegmentedControl(items: ["Tất cả", "Chưa phát", "Đã phát", "🚨 Sai điểm"])
    private let nganDanhSachMaTran = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        khoiPhucTrangThaiDaLuu()
        cauHinhViTri()
        boGoiYDiaChi.delegate = self
        boGoiYDiaChi.resultTypes = [.address, .pointOfInterest]
        taoGiaoDien()
        apDungLopNenBanDo()
        dungLaiThanhSieuThiDaLuu()
        capNhatThongKeKPI()
        if !thongBaoQuetLuu.isEmpty && !thongBaoQuetLuu.contains("đối thủ") && !thongBaoQuetLuu.contains("chợ") {
            nhanTrangThaiQuet.text = thongBaoQuetLuu
        }
        capNhatNutCheDoTrangThaiPhat()
        capNhatNutChinhTuyenBanDo()
        capNhatNutLocDoiThu()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
        capNhatKhungTuyenPhatToRoi()
        capNhatGiaoDienMaTran()
        capNhatTrangThaiThuGonCauHinhTuyen(dongBoHoa: false)
        capNhatThanhTomTatBanDo()
        capNhatTabKiemSoat()
        capNhatTrangThaiQuyenChotTuyen()
        capNhatHienThiTheoTabCon(cuonLenDau: false)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(xuLyDoiQuyenTaiKhoan),
            name: .quyenTaiKhoanDMXDaThayDoi,
            object: nil
        )
        // Nếu các tuyến đã lưu chưa bám đường thực tế, tự động đồng bộ nền
        if let kh = keHoachMaTran, kh.cacTuyen.contains(where: { !$0.laDuongThucTe && $0.cacToaDo.count >= 2 }) {
            dongBoDuongThucTeChoCacTuyen()
        }
        dongBoToanBoTuDMX275(imLang: true)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func xuLyDoiQuyenTaiKhoan() {
        dongBoBoNhoTheoTaiKhoanNeuDoi()
        capNhatTrangThaiQuyenChotTuyen()
        dongBoToanBoTuDMX275(imLang: true)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        dongBoBoNhoTheoTaiKhoanNeuDoi()
        dongBoToanBoTuDMX275(imLang: true)
    }

    private func dongBoBoNhoTheoTaiKhoanNeuDoi() {
        let maMoi = DichVuDongBo.dungChung.maCumWebVeTinh
        guard !maMoi.isEmpty, maMoi != maCumWebDaNap else { return }
        maCumWebDaNap = maMoi
        danhSachKhoiPG = KhoMaTranPhatToRoi.dungChung.taiDanhSachKhoiPG()
        danhSachKhoiNV = KhoMaTranPhatToRoi.dungChung.taiDanhSachKhoiNV()
        khoiLichPG = KhoMaTranPhatToRoi.dungChung.taiKhoiPG()
        khoiLichNV = KhoMaTranPhatToRoi.dungChung.taiKhoiNV()
        keHoachMaTran = KhoMaTranPhatToRoi.dungChung.taiKeHoach()
        cauHinhPhanTuyen = KhoMaTranPhatToRoi.dungChung.taiCauHinhPhanTuyen()
        dsCheckInPWA = KhoCheckInPWADongBo.dungChung.taiDanhSachLuu()
        capNhatMenuCauHinhPhanTuyen()
        capNhatNutCheDoTrangThaiPhat()
        capNhatGiaoDienMaTran()
    }

    private func khoiPhucTrangThaiDaLuu() {
        let ud = UserDefaults.standard
        if ud.object(forKey: Self.khoaViDoLuu) != nil, ud.object(forKey: Self.khoaKinhDoLuu) != nil {
            let lat = ud.double(forKey: Self.khoaViDoLuu)
            let lon = ud.double(forKey: Self.khoaKinhDoLuu)
            if abs(lat) > 0.01 && abs(lon) > 0.01 {
                tamQuet = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            }
        }
        let bk = ud.double(forKey: Self.khoaBanKinhLuu)
        if bk >= 100 && bk <= 20000 {
            banKinhMet = bk
        }
        dsSieuThiDaLuu = KhoDiaDiemSieuThi.dungChung.taiDanhSach()
        maCumWebDaNap = DichVuDongBo.dungChung.maCumWebVeTinh
        danhSachKhoiPG = KhoMaTranPhatToRoi.dungChung.taiDanhSachKhoiPG()
        danhSachKhoiNV = KhoMaTranPhatToRoi.dungChung.taiDanhSachKhoiNV()
        khoiLichPG = KhoMaTranPhatToRoi.dungChung.taiKhoiPG()
        khoiLichNV = KhoMaTranPhatToRoi.dungChung.taiKhoiNV()
        keHoachMaTran = KhoMaTranPhatToRoi.dungChung.taiKeHoach()
        cauHinhPhanTuyen = KhoMaTranPhatToRoi.dungChung.taiCauHinhPhanTuyen()
        dsCheckInPWA = KhoCheckInPWADongBo.dungChung.taiDanhSachLuu()
        daChinhSuaTuyenThuCong = ud.bool(forKey: Self.khoaDaChinhTuyenThuCong)

        // Khôi phục toàn bộ kết quả quét khu vực lần trước (tự áp dụng bộ lọc loại trừ đối thủ mới nhất)
        if let banLuu = KhoKetQuaQuetKhuVuc.dungChung.taiKetQuaDaLuu() {
            tatCaDiaDiem = banLuu.tatCaDiaDiem.filter { !KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru($0) }
            if banLuu.banKinhQuetMet >= 100 && banLuu.banKinhQuetMet <= 20000 {
                banKinhMet = banLuu.banKinhQuetMet
            }
            if !banLuu.tenTamQuet.isEmpty {
                tenTamQuet = banLuu.tenTamQuet
            }
            if abs(banLuu.tamLat) > 0.01 && abs(banLuu.tamLon) > 0.01 {
                tamQuet = CLLocationCoordinate2D(latitude: banLuu.tamLat, longitude: banLuu.tamLon)
            }
            nguonQuetGanNhat = banLuu.nguonQuet
            thoiGianQuetGanNhat = banLuu.thoiGianQuet
            thongBaoQuetLuu = banLuu.thongBaoTrangThai
            if let tuyenLuu = banLuu.ketQuaTuyen {
                ketQuaTuyen = KetQuaTuyenPhatToRoi.tuBanLuu(tuyenLuu)
            }
        }
    }

    private func luuTrangThaiTamVaBanKinh() {
        let ud = UserDefaults.standard
        ud.set(tamQuet.latitude, forKey: Self.khoaViDoLuu)
        ud.set(tamQuet.longitude, forKey: Self.khoaKinhDoLuu)
        ud.set(banKinhMet, forKey: Self.khoaBanKinhLuu)
    }

    private func tenXuatPhatHienTai() -> String {
        let chon = danhSachTamDangChonDeQuet()
        if let dau = chon.first, !dau.ten.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return dau.ten
        }
        return tenTamQuet.isEmpty ? "Siêu thị (Tâm quét)" : tenTamQuet
    }

    private func cauHinhViTri() {
        quanLyViTri.delegate = self
        quanLyViTri.desiredAccuracy = kCLLocationAccuracyBest
        // Chỉ tự lấy GPS lúc mở lần đầu khi chưa có dữ liệu quét hay tâm đã lưu (không ghi đè khu vực đã quét)
        let daCoTamHoacDuLieu = !tatCaDiaDiem.isEmpty || UserDefaults.standard.object(forKey: Self.khoaViDoLuu) != nil
        if !daCoTamHoacDuLieu && (quanLyViTri.authorizationStatus == .authorizedWhenInUse || quanLyViTri.authorizationStatus == .authorizedAlways) {
            quanLyViTri.requestLocation()
        }
    }

    private func danhSachTamDangChonDeQuet() -> [(ten: String, toaDo: CLLocationCoordinate2D, laSieuThiLuu: Bool)] {
        let daChon = dsSieuThiDaLuu.filter { $0.dangChon }
        if !daChon.isEmpty {
            return daChon.map { ($0.ten, $0.toaDo, true) }
        }
        return [(tenTamQuet, tamQuet, false)]
    }

    // MARK: - Dựng Giao Diện

    private func taoGiaoDien() {
        // Thanh chuyển 3 tab con cố định phía trên để chuyển nhanh Bản đồ / Lịch phát / Kiểm soát
        let khungTabCon = UIView()
        khungTabCon.backgroundColor = BangMauBCTD.nenThe
        khungTabCon.layer.cornerRadius = 11
        khungTabCon.layer.borderWidth = 1
        khungTabCon.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungTabCon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungTabCon)

        chonTabConKhuVuc.selectedSegmentIndex = 0
        chonTabConKhuVuc.apportionsSegmentWidthsByContent = true
        chonTabConKhuVuc.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonTabConKhuVuc.backgroundColor = BangMauBCTD.nenThePhu
        chonTabConKhuVuc.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 11, weight: .bold),
            .foregroundColor: BangMauBCTD.chuChinh
        ], for: .normal)
        chonTabConKhuVuc.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 11, weight: .heavy),
            .foregroundColor: UIColor.white
        ], for: .selected)
        chonTabConKhuVuc.translatesAutoresizingMaskIntoConstraints = false
        chonTabConKhuVuc.addTarget(self, action: #selector(doiTabConKhuVuc), for: .valueChanged)
        khungTabCon.addSubview(chonTabConKhuVuc)

        cuonChinh.alwaysBounceVertical = true
        cuonChinh.keyboardDismissMode = .onDrag
        cuonChinh.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuonChinh)

        nganChinh.axis = .vertical
        nganChinh.spacing = 10
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        cuonChinh.addSubview(nganChinh)

        NSLayoutConstraint.activate([
            khungTabCon.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            khungTabCon.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            khungTabCon.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),

            chonTabConKhuVuc.topAnchor.constraint(equalTo: khungTabCon.topAnchor, constant: 4),
            chonTabConKhuVuc.leadingAnchor.constraint(equalTo: khungTabCon.leadingAnchor, constant: 4),
            chonTabConKhuVuc.trailingAnchor.constraint(equalTo: khungTabCon.trailingAnchor, constant: -4),
            chonTabConKhuVuc.bottomAnchor.constraint(equalTo: khungTabCon.bottomAnchor, constant: -4),
            chonTabConKhuVuc.heightAnchor.constraint(equalToConstant: 34),

            cuonChinh.topAnchor.constraint(equalTo: khungTabCon.bottomAnchor, constant: 8),
            cuonChinh.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuonChinh.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuonChinh.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            nganChinh.topAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.topAnchor, constant: 2),
            nganChinh.leadingAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.leadingAnchor, constant: 10),
            nganChinh.trailingAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.trailingAnchor, constant: -10),
            nganChinh.bottomAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.bottomAnchor, constant: -24),
            nganChinh.widthAnchor.constraint(equalTo: cuonChinh.frameLayoutGuide.widthAnchor, constant: -20)
        ])

        // Khối Quét điểm tích hợp trực tiếp trong Tab Bản đồ (mặc định thu gọn, bấm nút "🔍 Quét điểm" để mở/đóng)
        nganTabQuetDiem.axis = .vertical
        nganTabQuetDiem.spacing = 9
        nganTabQuetDiem.addArrangedSubview(taoTheDieuKhienQuet())
        nganTabQuetDiem.addArrangedSubview(taoTheKetQuaQuetDiaDiem())
        nganTabQuetDiem.isHidden = true

        // Tab 0: Bản đồ & Tuyến (tối giản, ưu tiên bản đồ lên đầu; Quét điểm thu gọn ngay dưới thanh tóm tắt)
        nganTabBanDo.axis = .vertical
        nganTabBanDo.spacing = 9
        nganTabBanDo.addArrangedSubview(taoThanhTomTatBanDo())
        nganTabBanDo.addArrangedSubview(nganTabQuetDiem)
        nganTabBanDo.addArrangedSubview(taoThanhCanhBaoSaiBanDo())
        nganTabBanDo.addArrangedSubview(taoThanhXemThuBanNhap())
        nganTabBanDo.addArrangedSubview(taoTheBanDo())
        nganTabBanDo.addArrangedSubview(taoThanhChinhSuaTuyen())
        nganTabBanDo.addArrangedSubview(taoThanhChuThichTuyenBanDo())
        nganTabBanDo.addArrangedSubview(taoTheTuyenPhatToRoi())

        // Tab 1: Lịch phát xoay vòng
        nganTabLichPhat.axis = .vertical
        nganTabLichPhat.spacing = 10
        nganTabLichPhat.addArrangedSubview(taoTheMaTranPhatToRoi())

        // Tab 2: Kiểm soát Check-in & Sai điểm trực tiếp
        nganTabKiemSoat.axis = .vertical
        nganTabKiemSoat.spacing = 10
        nganTabKiemSoat.addArrangedSubview(taoTabKiemSoatCheckIn())

        nganChinh.addArrangedSubview(nganTabBanDo)
        nganChinh.addArrangedSubview(nganTabLichPhat)
        nganChinh.addArrangedSubview(nganTabKiemSoat)

        capNhatTrangThaiThuGonThietLapBanDo(dongBoHoa: false)

        let tapAnBanPhim = UITapGestureRecognizer(target: self, action: #selector(anBanPhim))
        tapAnBanPhim.cancelsTouchesInView = false
        view.addGestureRecognizer(tapAnBanPhim)
    }

    @objc private func doiTabConKhuVuc() {
        view.endEditing(true)
        capNhatHienThiTheoTabCon(cuonLenDau: true)
    }

    private func chuyenSangTabCon(_ idx: Int, cuonLenDau: Bool = true) {
        let muc = max(0, min(2, idx))
        if chonTabConKhuVuc.selectedSegmentIndex != muc {
            chonTabConKhuVuc.selectedSegmentIndex = muc
        }
        capNhatHienThiTheoTabCon(cuonLenDau: cuonLenDau)
    }

    private func capNhatHienThiTheoTabCon(cuonLenDau: Bool) {
        let idx = chonTabConKhuVuc.selectedSegmentIndex
        nganTabBanDo.isHidden = (idx != 0)
        nganTabLichPhat.isHidden = (idx != 1)
        nganTabKiemSoat.isHidden = (idx != 2)
        if idx == 2 {
            capNhatTabKiemSoat()
        }
        if cuonLenDau {
            cuonChinh.setContentOffset(.zero, animated: false)
        }
    }

    private func chuyenSangTabBanDoVaCuonDenBanDo() {
        chuyenSangTabCon(0, cuonLenDau: false)
        view.layoutIfNeeded()
        let yBanDo = khungBanDo.convert(CGPoint.zero, to: cuonChinh).y
        cuonChinh.setContentOffset(CGPoint(x: CGFloat(0), y: max(CGFloat(0), yBanDo - CGFloat(6))), animated: true)
    }

    private func taoThanhTomTatBanDo() -> UIView {
        khungThanhTomTatBanDo.backgroundColor = BangMauBCTD.nenThe
        khungThanhTomTatBanDo.layer.cornerRadius = 12
        khungThanhTomTatBanDo.layer.borderWidth = 1
        khungThanhTomTatBanDo.layer.borderColor = BangMauBCTD.vienThe.cgColor

        nhanTenSieuThiTomTat.text = "🏪 Siêu thị ĐMX"
        nhanTenSieuThiTomTat.font = .systemFont(ofSize: 13, weight: .heavy)
        nhanTenSieuThiTomTat.textColor = BangMauBCTD.chuTieuDe
        nhanTenSieuThiTomTat.numberOfLines = 1
        nhanTenSieuThiTomTat.lineBreakMode = .byTruncatingTail

        nhanPhuTomTatBanDo.text = "2 km • Chưa có tuyến"
        nhanPhuTomTatBanDo.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanPhuTomTatBanDo.textColor = BangMauBCTD.chuPhu
        nhanPhuTomTatBanDo.numberOfLines = 1
        nhanPhuTomTatBanDo.lineBreakMode = .byTruncatingTail

        let cotTen = UIStackView(arrangedSubviews: [nhanTenSieuThiTomTat, nhanPhuTomTatBanDo])
        cotTen.axis = .vertical
        cotTen.spacing = 2
        cotTen.setContentHuggingPriority(.defaultLow, for: .horizontal)
        cotTen.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        nutMoThietLapBanDo.setTitle("🔍 Quét điểm", for: .normal)
        nutMoThietLapBanDo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutMoThietLapBanDo.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutMoThietLapBanDo.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutMoThietLapBanDo.layer.cornerRadius = 8
        nutMoThietLapBanDo.layer.borderWidth = 1
        nutMoThietLapBanDo.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutMoThietLapBanDo.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
        nutMoThietLapBanDo.setContentHuggingPriority(.required, for: .horizontal)
        nutMoThietLapBanDo.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutMoThietLapBanDo.addTarget(self, action: #selector(bamBatTatThietLapBanDo), for: .touchUpInside)

        nutDongBoNhanhBanDo.setTitle("🔄", for: .normal)
        nutDongBoNhanhBanDo.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutDongBoNhanhBanDo.setTitleColor(.white, for: .normal)
        nutDongBoNhanhBanDo.backgroundColor = BangMauBCTD.xanhChuDao
        nutDongBoNhanhBanDo.layer.cornerRadius = 8
        nutDongBoNhanhBanDo.widthAnchor.constraint(equalToConstant: 34).isActive = true
        nutDongBoNhanhBanDo.heightAnchor.constraint(equalToConstant: 30).isActive = true
        nutDongBoNhanhBanDo.setContentHuggingPriority(.required, for: .horizontal)
        nutDongBoNhanhBanDo.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutDongBoNhanhBanDo.addTarget(self, action: #selector(bamDongBoDMX275ThuCong), for: .touchUpInside)

        let hang = UIStackView(arrangedSubviews: [cotTen, nutMoThietLapBanDo, nutDongBoNhanhBanDo])
        hang.axis = .horizontal
        hang.spacing = 6
        hang.alignment = .center
        hang.translatesAutoresizingMaskIntoConstraints = false
        khungThanhTomTatBanDo.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: khungThanhTomTatBanDo.topAnchor, constant: 8),
            hang.leadingAnchor.constraint(equalTo: khungThanhTomTatBanDo.leadingAnchor, constant: 10),
            hang.trailingAnchor.constraint(equalTo: khungThanhTomTatBanDo.trailingAnchor, constant: -10),
            hang.bottomAnchor.constraint(equalTo: khungThanhTomTatBanDo.bottomAnchor, constant: -8)
        ])
        return khungThanhTomTatBanDo
    }

    private func taoThanhCanhBaoSaiBanDo() -> UIView {
        khungCanhBaoSaiBanDo.backgroundColor = BangMauBCTD.doYeuNenDong
        khungCanhBaoSaiBanDo.layer.cornerRadius = 10
        khungCanhBaoSaiBanDo.layer.borderWidth = 1.3
        khungCanhBaoSaiBanDo.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
        khungCanhBaoSaiBanDo.isHidden = true
        khungCanhBaoSaiBanDo.addTarget(self, action: #selector(bamXemCanhBaoSaiTuBanDo), for: .touchUpInside)

        nhanCanhBaoSaiBanDo.font = .systemFont(ofSize: 12, weight: .heavy)
        nhanCanhBaoSaiBanDo.textColor = BangMauBCTD.doYeuChu
        nhanCanhBaoSaiBanDo.numberOfLines = 0
        nhanCanhBaoSaiBanDo.lineBreakMode = .byWordWrapping
        nhanCanhBaoSaiBanDo.isUserInteractionEnabled = false
        nhanCanhBaoSaiBanDo.translatesAutoresizingMaskIntoConstraints = false
        khungCanhBaoSaiBanDo.addSubview(nhanCanhBaoSaiBanDo)

        NSLayoutConstraint.activate([
            nhanCanhBaoSaiBanDo.topAnchor.constraint(equalTo: khungCanhBaoSaiBanDo.topAnchor, constant: 8),
            nhanCanhBaoSaiBanDo.leadingAnchor.constraint(equalTo: khungCanhBaoSaiBanDo.leadingAnchor, constant: 10),
            nhanCanhBaoSaiBanDo.trailingAnchor.constraint(equalTo: khungCanhBaoSaiBanDo.trailingAnchor, constant: -10),
            nhanCanhBaoSaiBanDo.bottomAnchor.constraint(equalTo: khungCanhBaoSaiBanDo.bottomAnchor, constant: -8)
        ])
        return khungCanhBaoSaiBanDo
    }

    private func taoThanhXemThuBanNhap() -> UIView {
        khungXemThuBanNhap.backgroundColor = BangMauBCTD.vangNhatNen
        khungXemThuBanNhap.layer.cornerRadius = 11
        khungXemThuBanNhap.layer.borderWidth = 1.5
        khungXemThuBanNhap.layer.borderColor = BangMauBCTD.camPhanTich.cgColor
        khungXemThuBanNhap.isHidden = true

        nhanXemThuBanNhap.font = .systemFont(ofSize: 12, weight: .heavy)
        nhanXemThuBanNhap.textColor = BangMauBCTD.chuChinh
        nhanXemThuBanNhap.numberOfLines = 0
        nhanXemThuBanNhap.lineBreakMode = .byWordWrapping

        nutDuyetBanNhapXemThu.setTitle("✅ Duyệt & Áp dụng", for: .normal)
        nutDuyetBanNhapXemThu.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nutDuyetBanNhapXemThu.setTitleColor(.white, for: .normal)
        nutDuyetBanNhapXemThu.backgroundColor = BangMauBCTD.xanhLaDam
        nutDuyetBanNhapXemThu.layer.cornerRadius = 8
        nutDuyetBanNhapXemThu.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        nutDuyetBanNhapXemThu.addTarget(self, action: #selector(bamDuyetBanNhapDangXemThu), for: .touchUpInside)

        nutThoatXemThuBanNhap.setTitle("✖️ Thoát xem thử", for: .normal)
        nutThoatXemThuBanNhap.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutThoatXemThuBanNhap.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutThoatXemThuBanNhap.backgroundColor = BangMauBCTD.nenThe
        nutThoatXemThuBanNhap.layer.cornerRadius = 8
        nutThoatXemThuBanNhap.layer.borderWidth = 1
        nutThoatXemThuBanNhap.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutThoatXemThuBanNhap.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        nutThoatXemThuBanNhap.addTarget(self, action: #selector(bamThoatXemThuBanNhap), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutDuyetBanNhapXemThu, nutThoatXemThuBanNhap])
        hangNut.axis = .horizontal
        hangNut.spacing = 7
        hangNut.distribution = .fillEqually

        let st = UIStackView(arrangedSubviews: [nhanXemThuBanNhap, hangNut])
        st.axis = .vertical
        st.spacing = 7
        st.translatesAutoresizingMaskIntoConstraints = false
        khungXemThuBanNhap.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: khungXemThuBanNhap.topAnchor, constant: 9),
            st.leadingAnchor.constraint(equalTo: khungXemThuBanNhap.leadingAnchor, constant: 10),
            st.trailingAnchor.constraint(equalTo: khungXemThuBanNhap.trailingAnchor, constant: -10),
            st.bottomAnchor.constraint(equalTo: khungXemThuBanNhap.bottomAnchor, constant: -9)
        ])
        return khungXemThuBanNhap
    }

    @objc private func bamBatTatThietLapBanDo() {
        view.endEditing(true)
        dangMoThietLapBanDo.toggle()
        capNhatTrangThaiThuGonThietLapBanDo(dongBoHoa: true)
    }

    private func capNhatTrangThaiThuGonThietLapBanDo(dongBoHoa: Bool) {
        let an = !dangMoThietLapBanDo
        nutMoThietLapBanDo.setTitle(an ? "🔍 Quét điểm ▾" : "🔍 Quét điểm ▴", for: .normal)
        if an {
            nutMoThietLapBanDo.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutMoThietLapBanDo.backgroundColor = BangMauBCTD.nenHeaderPhu
            nutMoThietLapBanDo.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        } else {
            nutMoThietLapBanDo.setTitleColor(.white, for: .normal)
            nutMoThietLapBanDo.backgroundColor = BangMauBCTD.xanhChuDao
            nutMoThietLapBanDo.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        }
        if dongBoHoa {
            UIView.animate(withDuration: 0.22) {
                self.nganTabQuetDiem.isHidden = an
                self.view.layoutIfNeeded()
            }
        } else {
            nganTabQuetDiem.isHidden = an
        }
    }

    private func taoTheKetQuaQuetDiaDiem() -> UIView {
        let the = taoKhungThe()

        let tieuDe = UILabel()
        tieuDe.text = "📊 KẾT QUẢ QUÉT ĐỊA ĐIỂM KHU VỰC"
        tieuDe.font = .systemFont(ofSize: 12, weight: .heavy)
        tieuDe.textColor = BangMauBCTD.xanhChuDaoDam

        let nutMoBangChiTiet = UIButton(type: .system)
        nutMoBangChiTiet.setTitle("📋 Xem bảng & Xuất ảnh", for: .normal)
        nutMoBangChiTiet.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutMoBangChiTiet.setTitleColor(.white, for: .normal)
        nutMoBangChiTiet.backgroundColor = BangMauBCTD.xanhChuDao
        nutMoBangChiTiet.layer.cornerRadius = 10
        nutMoBangChiTiet.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutMoBangChiTiet.addTarget(self, action: #selector(bamMoBangTatCaDiaDiemQuet), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [tieuDe, taoKhungThongKeKPI(), nutMoBangChiTiet])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 11),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -11)
        ])
        return the
    }

    @objc private func bamMoBangTatCaDiaDiemQuet() {
        moPopupChiTietKhuVuc(boLocMacDinh: .tatCa)
    }

    private func capNhatThanhTomTatBanDo() {
        let cacTam = danhSachTamDangChonDeQuet()
        let tenHien: String
        if cacTam.count > 1 {
            tenHien = "🏪 \(cacTam.count) siêu thị đang chọn"
        } else {
            tenHien = "🏪 \(tenXuatPhatHienTai())"
        }
        nhanTenSieuThiTomTat.text = tenHien

        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        let bkStr = BoDanDuongTuyenThucTe.dinhDangKhoangCach(bkPhat)
        let soTuyen = keHoachMaTran?.cacTuyen.count ?? (ketQuaTuyen != nil ? 1 : 0)
        let tuyenStr = soTuyen > 0 ? "\(soTuyen) tuyến" : "Chưa có tuyến"
        let soDiem = tatCaDiaDiem.count
        var phanPhu = "🎯 \(bkStr) • 🛣️ \(tuyenStr)\(soDiem > 0 ? " • 📍 \(soDiem) địa điểm" : "")"
        if banNhapDangXemThu != nil {
            phanPhu += " • 👁️ Xem thử nháp"
        } else if DichVuDongBo.dungChung.choDungWeb {
            phanPhu += " • 🌐 \(DichVuDongBo.dungChung.maCumWebVeTinh)"
        } else {
            phanPhu += " • 🔒 Chưa bật Web"
        }
        nhanPhuTomTatBanDo.text = phanPhu
    }

    @objc private func bamXemCanhBaoSaiTuBanDo() {
        chonLocKiemSoat.selectedSegmentIndex = 0
        chuyenSangTabCon(2, cuonLenDau: true)
    }

    @objc private func bamBatTatCauHinhChiaTuyen() {
        dangMoCauHinhChiaTuyen.toggle()
        capNhatTrangThaiThuGonCauHinhTuyen(dongBoHoa: true)
    }

    private func capNhatTrangThaiThuGonCauHinhTuyen(dongBoHoa: Bool) {
        let an = !dangMoCauHinhChiaTuyen
        let tieuDeTuyen = cauHinhPhanTuyen.soTuyenMongMuon == 0 ? "Tự động" : "\(cauHinhPhanTuyen.soTuyenMongMuon) tuyến"
        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        let bkStr = BoDanDuongTuyenThucTe.dinhDangKhoangCach(bkPhat)
        let muiTen = an ? "▾" : "▲"
        nutMoCauHinhChiaTuyen.setTitle("⚙️ Chia tuyến: \(cauHinhPhanTuyen.soPGMoiTuyen) PG • \(cauHinhPhanTuyen.soNVMoiTuyen) NV • \(tieuDeTuyen) • \(bkStr) \(muiTen)", for: .normal)
        if dongBoHoa {
            UIView.animate(withDuration: 0.2) {
                self.khungCauHinhTuyenBoc.isHidden = an
                self.view.layoutIfNeeded()
            }
        } else {
            khungCauHinhTuyenBoc.isHidden = an
        }
    }

    private func taoKhungThe() -> UIView {
        let v = UIView()
        v.backgroundColor = BangMauBCTD.nenThe
        v.layer.cornerRadius = 14
        v.layer.borderWidth = 1
        v.layer.borderColor = BangMauBCTD.vienThe.cgColor
        v.layer.shadowColor = UIColor.black.cgColor
        v.layer.shadowOpacity = 0.04
        v.layer.shadowRadius = 6
        v.layer.shadowOffset = CGSize(width: 0, height: 2)
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }

    private func taoTheDieuKhienQuet() -> UIView {
        khungDieuKhienQuet.backgroundColor = BangMauBCTD.nenThe
        khungDieuKhienQuet.layer.cornerRadius = 13
        khungDieuKhienQuet.layer.borderWidth = 1
        khungDieuKhienQuet.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungDieuKhienQuet.translatesAutoresizingMaskIntoConstraints = false
        let the = khungDieuKhienQuet

        let tieuDe = UILabel()
        tieuDe.text = "🔍 QUÉT ĐỊA ĐIỂM & SIÊU THỊ"
        tieuDe.font = .systemFont(ofSize: 12, weight: .heavy)
        tieuDe.textColor = BangMauBCTD.xanhChuDaoDam

        nutLocDoiThu.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        nutLocDoiThu.setTitleColor(LoaiDiaDiemQuet.doiThu.mauChuDao, for: .normal)
        nutLocDoiThu.backgroundColor = LoaiDiaDiemQuet.doiThu.mauNenNhat
        nutLocDoiThu.layer.cornerRadius = 7
        nutLocDoiThu.layer.borderWidth = 1
        nutLocDoiThu.layer.borderColor = LoaiDiaDiemQuet.doiThu.mauChuDao.withAlphaComponent(0.35).cgColor
        nutLocDoiThu.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutLocDoiThu.setContentHuggingPriority(.required, for: .horizontal)
        nutLocDoiThu.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutLocDoiThu.addTarget(self, action: #selector(bamQuanLyLocDoiThu), for: .touchUpInside)
        capNhatNutLocDoiThu()

        nutCauHinhGoogleKey.setTitle("🔑 Key GG", for: .normal)
        nutCauHinhGoogleKey.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        nutCauHinhGoogleKey.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
        nutCauHinhGoogleKey.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutCauHinhGoogleKey.layer.cornerRadius = 7
        nutCauHinhGoogleKey.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutCauHinhGoogleKey.setContentHuggingPriority(.required, for: .horizontal)
        nutCauHinhGoogleKey.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutCauHinhGoogleKey.addTarget(self, action: #selector(bamCaiDatGoogleKey), for: .touchUpInside)

        let hangTieuDe = UIStackView(arrangedSubviews: [tieuDe, UIView(), nutLocDoiThu, nutCauHinhGoogleKey])
        hangTieuDe.axis = .horizontal
        hangTieuDe.spacing = 5
        hangTieuDe.alignment = .center

        // Hàng 1: Tìm địa chỉ / Siêu thị + Nút Tìm (cố định chiều rộng không bị bóp) + GPS
        oTimDiaChi.placeholder = "Tìm siêu thị ĐMX hoặc nhập địa chỉ..."
        oTimDiaChi.font = .systemFont(ofSize: 13.5, weight: .medium)
        oTimDiaChi.textColor = BangMauBCTD.chuChinh
        oTimDiaChi.backgroundColor = BangMauBCTD.nenThePhu
        oTimDiaChi.layer.cornerRadius = 9
        oTimDiaChi.layer.borderWidth = 1
        oTimDiaChi.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oTimDiaChi.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        oTimDiaChi.leftViewMode = .always
        oTimDiaChi.clearButtonMode = .whileEditing
        oTimDiaChi.returnKeyType = .search
        oTimDiaChi.delegate = self
        oTimDiaChi.addTarget(self, action: #selector(tuKhoaTimDiaChiThayDoi), for: .editingChanged)
        oTimDiaChi.setContentHuggingPriority(.defaultLow, for: .horizontal)
        oTimDiaChi.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        oTimDiaChi.heightAnchor.constraint(equalToConstant: 38).isActive = true

        nutTimDiaChi.setTitle("Tìm", for: .normal)
        nutTimDiaChi.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutTimDiaChi.setTitleColor(.white, for: .normal)
        nutTimDiaChi.backgroundColor = BangMauBCTD.xanhBienChuDao
        nutTimDiaChi.layer.cornerRadius = 9
        nutTimDiaChi.widthAnchor.constraint(equalToConstant: 56).isActive = true
        nutTimDiaChi.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutTimDiaChi.setContentHuggingPriority(.required, for: .horizontal)
        nutTimDiaChi.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutTimDiaChi.addTarget(self, action: #selector(bamTimDiaChi), for: .touchUpInside)

        let cfgGPS = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        nutViTriToi.setImage(UIImage(systemName: "location.fill", withConfiguration: cfgGPS), for: .normal)
        nutViTriToi.tintColor = BangMauBCTD.xanhChuDao
        nutViTriToi.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutViTriToi.layer.cornerRadius = 9
        nutViTriToi.layer.borderWidth = 1
        nutViTriToi.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutViTriToi.widthAnchor.constraint(equalToConstant: 38).isActive = true
        nutViTriToi.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutViTriToi.setContentHuggingPriority(.required, for: .horizontal)
        nutViTriToi.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutViTriToi.addTarget(self, action: #selector(bamLayViTriHienTai), for: .touchUpInside)

        let hangTim = UIStackView(arrangedSubviews: [oTimDiaChi, nutTimDiaChi, nutViTriToi])
        hangTim.axis = .horizontal
        hangTim.spacing = 6
        hangTim.alignment = .center

        // Danh sách gợi ý / kết quả tìm địa điểm để người dùng chạm chọn rồi mới bắt đầu quét
        khungKetQuaTimDiaChi.backgroundColor = BangMauBCTD.nenThePhu
        khungKetQuaTimDiaChi.layer.cornerRadius = 10
        khungKetQuaTimDiaChi.layer.borderWidth = 1.2
        khungKetQuaTimDiaChi.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.45).cgColor
        khungKetQuaTimDiaChi.isHidden = true

        nhanTieuDeKetQuaTim.text = "📍 Chọn 1 địa điểm để đặt tâm & bắt đầu quét:"
        nhanTieuDeKetQuaTim.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nhanTieuDeKetQuaTim.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTieuDeKetQuaTim.numberOfLines = 0

        let nutDongKetQuaTim = UIButton(type: .system)
        nutDongKetQuaTim.setTitle("✖️ Đóng", for: .normal)
        nutDongKetQuaTim.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        nutDongKetQuaTim.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
        nutDongKetQuaTim.setContentHuggingPriority(.required, for: .horizontal)
        nutDongKetQuaTim.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutDongKetQuaTim.addTarget(self, action: #selector(anDanhSachKetQuaTimDiaChi), for: .touchUpInside)

        let hangTieuDeKQ = UIStackView(arrangedSubviews: [nhanTieuDeKetQuaTim, nutDongKetQuaTim])
        hangTieuDeKQ.axis = .horizontal
        hangTieuDeKQ.spacing = 6
        hangTieuDeKQ.alignment = .center

        nganKetQuaTimDiaChi.axis = .vertical
        nganKetQuaTimDiaChi.spacing = 5

        let stackKQTim = UIStackView(arrangedSubviews: [hangTieuDeKQ, nganKetQuaTimDiaChi])
        stackKQTim.axis = .vertical
        stackKQTim.spacing = 6
        stackKQTim.translatesAutoresizingMaskIntoConstraints = false
        khungKetQuaTimDiaChi.addSubview(stackKQTim)
        NSLayoutConstraint.activate([
            stackKQTim.topAnchor.constraint(equalTo: khungKetQuaTimDiaChi.topAnchor, constant: 8),
            stackKQTim.leadingAnchor.constraint(equalTo: khungKetQuaTimDiaChi.leadingAnchor, constant: 9),
            stackKQTim.trailingAnchor.constraint(equalTo: khungKetQuaTimDiaChi.trailingAnchor, constant: -9),
            stackKQTim.bottomAnchor.constraint(equalTo: khungKetQuaTimDiaChi.bottomAnchor, constant: -8)
        ])

        // Hàng 2: Chọn & lưu nhiều vị trí siêu thị của mình
        nutLuuSieuThi.setTitle("＋ Lưu siêu thị", for: .normal)
        nutLuuSieuThi.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutLuuSieuThi.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutLuuSieuThi.backgroundColor = BangMauBCTD.vangSang
        nutLuuSieuThi.layer.cornerRadius = 8
        nutLuuSieuThi.layer.borderWidth = 1
        nutLuuSieuThi.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutLuuSieuThi.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nutLuuSieuThi.heightAnchor.constraint(equalToConstant: 32).isActive = true
        nutLuuSieuThi.setContentHuggingPriority(.required, for: .horizontal)
        nutLuuSieuThi.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutLuuSieuThi.addTarget(self, action: #selector(bamLuuViTriSieuThi), for: .touchUpInside)

        cuonSieuThiDaLuu.showsHorizontalScrollIndicator = false
        cuonSieuThiDaLuu.translatesAutoresizingMaskIntoConstraints = false
        cuonSieuThiDaLuu.heightAnchor.constraint(equalToConstant: 32).isActive = true

        nganSieuThiDaLuu.axis = .horizontal
        nganSieuThiDaLuu.spacing = 6
        nganSieuThiDaLuu.alignment = .center
        nganSieuThiDaLuu.translatesAutoresizingMaskIntoConstraints = false
        cuonSieuThiDaLuu.addSubview(nganSieuThiDaLuu)

        NSLayoutConstraint.activate([
            nganSieuThiDaLuu.topAnchor.constraint(equalTo: cuonSieuThiDaLuu.contentLayoutGuide.topAnchor),
            nganSieuThiDaLuu.bottomAnchor.constraint(equalTo: cuonSieuThiDaLuu.contentLayoutGuide.bottomAnchor),
            nganSieuThiDaLuu.leadingAnchor.constraint(equalTo: cuonSieuThiDaLuu.contentLayoutGuide.leadingAnchor),
            nganSieuThiDaLuu.trailingAnchor.constraint(equalTo: cuonSieuThiDaLuu.contentLayoutGuide.trailingAnchor),
            nganSieuThiDaLuu.heightAnchor.constraint(equalTo: cuonSieuThiDaLuu.frameLayoutGuide.heightAnchor)
        ])

        let hangSieuThi = UIStackView(arrangedSubviews: [nutLuuSieuThi, cuonSieuThiDaLuu])
        hangSieuThi.axis = .horizontal
        hangSieuThi.spacing = 6
        hangSieuThi.alignment = .center

        nhanGoiYSieuThi.text = "Mẹo: Tìm siêu thị hoặc chạm giữ bản đồ để đặt tâm xuất phát → bấm \"🔍 Tạo tuyến gợi ý\" hoặc \"✏️ Chỉnh tuyến\" để tự vẽ/sửa tuyến đường phát tờ rơi."
        nhanGoiYSieuThi.font = .systemFont(ofSize: 11, weight: .medium)
        nhanGoiYSieuThi.textColor = BangMauBCTD.chuMo
        nhanGoiYSieuThi.numberOfLines = 0

        // Hàng 3: Nhập bán kính quét (mét) + Nút Quét khu vực
        let nhanBK = UILabel()
        nhanBK.text = "BK quét:"
        nhanBK.font = .systemFont(ofSize: 12.5, weight: .bold)
        nhanBK.textColor = BangMauBCTD.chuChinh
        nhanBK.setContentHuggingPriority(.required, for: .horizontal)
        nhanBK.setContentCompressionResistancePriority(.required, for: .horizontal)

        oNhapBanKinh.text = "\(Int(banKinhMet))"
        oNhapBanKinh.placeholder = "VD: 2000"
        oNhapBanKinh.keyboardType = .numberPad
        oNhapBanKinh.textAlignment = .center
        oNhapBanKinh.font = .systemFont(ofSize: 15, weight: .heavy)
        oNhapBanKinh.textColor = BangMauBCTD.xanhChuDaoDam
        oNhapBanKinh.backgroundColor = BangMauBCTD.vangNhatNen.withAlphaComponent(0.55)
        oNhapBanKinh.layer.cornerRadius = 9
        oNhapBanKinh.layer.borderWidth = 1.2
        oNhapBanKinh.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        oNhapBanKinh.widthAnchor.constraint(equalToConstant: 82).isActive = true
        oNhapBanKinh.heightAnchor.constraint(equalToConstant: 40).isActive = true
        let thanhXong = UIToolbar()
        thanhXong.sizeToFit()
        thanhXong.items = [
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            UIBarButtonItem(title: "Xong", style: .done, target: self, action: #selector(anBanPhim))
        ]
        oNhapBanKinh.inputAccessoryView = thanhXong
        oNhapBanKinh.addTarget(self, action: #selector(banKinhThayDoi), for: .editingChanged)

        let nhanMet = UILabel()
        nhanMet.text = "m"
        nhanMet.font = .systemFont(ofSize: 13, weight: .semibold)
        nhanMet.textColor = BangMauBCTD.chuPhu
        nhanMet.setContentHuggingPriority(.required, for: .horizontal)
        nhanMet.setContentCompressionResistancePriority(.required, for: .horizontal)

        nutQuetKhuVuc.setTitle("🔍 Quét khu vực", for: .normal)
        nutQuetKhuVuc.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutQuetKhuVuc.setTitleColor(.white, for: .normal)
        nutQuetKhuVuc.backgroundColor = BangMauBCTD.xanhChuDao
        nutQuetKhuVuc.layer.cornerRadius = 10
        nutQuetKhuVuc.heightAnchor.constraint(equalToConstant: 40).isActive = true
        nutQuetKhuVuc.addTarget(self, action: #selector(bamQuetKhuVuc), for: .touchUpInside)

        vongQuayQuet.color = BangMauBCTD.xanhChuDao
        vongQuayQuet.hidesWhenStopped = true

        let hangBanKinh = UIStackView(arrangedSubviews: [nhanBK, oNhapBanKinh, nhanMet, nutQuetKhuVuc, vongQuayQuet])
        hangBanKinh.axis = .horizontal
        hangBanKinh.spacing = 6
        hangBanKinh.alignment = .center

        // Hàng 4: Chọn nhanh bán kính
        let mucNhanh = [500, 1000, 2000, 3000, 5000]
        let hangChonNhanh = UIStackView()
        hangChonNhanh.axis = .horizontal
        hangChonNhanh.spacing = 6
        hangChonNhanh.distribution = .fillEqually
        cacNutBanKinhNhanh = []

        for m in mucNhanh {
            let btn = UIButton(type: .system)
            btn.tag = m
            let nhan = m >= 1000 ? "\(m / 1000)km" : "\(m)m"
            btn.setTitle(nhan, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            btn.layer.cornerRadius = 8
            btn.layer.borderWidth = 1
            btn.heightAnchor.constraint(equalToConstant: 28).isActive = true
            btn.addTarget(self, action: #selector(bamChonBanKinhNhanh(_:)), for: .touchUpInside)
            cacNutBanKinhNhanh.append(btn)
            hangChonNhanh.addArrangedSubview(btn)
        }
        capNhatNutBanKinhNhanh()

        // Hàng 5: Chọn Bán kính phát tờ rơi (độc lập hoặc theo bán kính quét)
        let khungBKPhat = UIView()
        khungBKPhat.backgroundColor = BangMauBCTD.xanhDatNenDong
        khungBKPhat.layer.cornerRadius = 10
        khungBKPhat.layer.borderWidth = 1
        khungBKPhat.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.45).cgColor

        let nhanBKPhat = UILabel()
        nhanBKPhat.text = "🎯 Bán kính phát tờ rơi:"
        nhanBKPhat.font = .systemFont(ofSize: 12, weight: .heavy)
        nhanBKPhat.textColor = BangMauBCTD.xanhDatChu
        nhanBKPhat.setContentHuggingPriority(.defaultLow, for: .horizontal)

        nutChonBanKinhPhatQuet.setTitle("Theo quét ▾", for: .normal)
        nutChonBanKinhPhatQuet.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nutChonBanKinhPhatQuet.setTitleColor(BangMauBCTD.xanhDatChu, for: .normal)
        nutChonBanKinhPhatQuet.backgroundColor = BangMauBCTD.nenThe
        nutChonBanKinhPhatQuet.layer.cornerRadius = 8
        nutChonBanKinhPhatQuet.layer.borderWidth = 1
        nutChonBanKinhPhatQuet.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.6).cgColor
        nutChonBanKinhPhatQuet.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
        nutChonBanKinhPhatQuet.setContentHuggingPriority(.required, for: .horizontal)
        nutChonBanKinhPhatQuet.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutChonBanKinhPhatQuet.showsMenuAsPrimaryAction = true

        let hangTieuDeBKPhat = UIStackView(arrangedSubviews: [nhanBKPhat, nutChonBanKinhPhatQuet])
        hangTieuDeBKPhat.axis = .horizontal
        hangTieuDeBKPhat.spacing = 6
        hangTieuDeBKPhat.alignment = .center

        let mucBKPhat: [(Int, String)] = [(0, "Theo quét"), (500, "500m"), (1000, "1km"), (1500, "1.5km"), (2000, "2km"), (3000, "3km")]
        let hangChonNhanhPhat = UIStackView()
        hangChonNhanhPhat.axis = .horizontal
        hangChonNhanhPhat.spacing = 5
        hangChonNhanhPhat.distribution = .fillEqually
        cacNutBanKinhPhatNhanh = []

        for (met, nhan) in mucBKPhat {
            let btn = UIButton(type: .system)
            btn.tag = met
            btn.setTitle(nhan, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
            btn.titleLabel?.numberOfLines = 1
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.titleLabel?.minimumScaleFactor = 0.78
            btn.layer.cornerRadius = 7
            btn.layer.borderWidth = 1
            btn.heightAnchor.constraint(equalToConstant: 27).isActive = true
            btn.addTarget(self, action: #selector(bamChonBanKinhPhatNhanh(_:)), for: .touchUpInside)
            cacNutBanKinhPhatNhanh.append(btn)
            hangChonNhanhPhat.addArrangedSubview(btn)
        }
        capNhatNutBanKinhPhatNhanh()

        let stackBKPhat = UIStackView(arrangedSubviews: [hangTieuDeBKPhat, hangChonNhanhPhat])
        stackBKPhat.axis = .vertical
        stackBKPhat.spacing = 6
        stackBKPhat.translatesAutoresizingMaskIntoConstraints = false
        khungBKPhat.addSubview(stackBKPhat)
        NSLayoutConstraint.activate([
            stackBKPhat.topAnchor.constraint(equalTo: khungBKPhat.topAnchor, constant: 8),
            stackBKPhat.leadingAnchor.constraint(equalTo: khungBKPhat.leadingAnchor, constant: 9),
            stackBKPhat.trailingAnchor.constraint(equalTo: khungBKPhat.trailingAnchor, constant: -9),
            stackBKPhat.bottomAnchor.constraint(equalTo: khungBKPhat.bottomAnchor, constant: -8)
        ])

        // Hàng 6: Chọn Số tuyến chia tự động khi quét (đồng bộ với cấu hình chia tuyến)
        let khungSoTuyenQuet = UIView()
        khungSoTuyenQuet.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungSoTuyenQuet.layer.cornerRadius = 10
        khungSoTuyenQuet.layer.borderWidth = 1
        khungSoTuyenQuet.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        let nhanSoTuyenQuet = UILabel()
        nhanSoTuyenQuet.text = "🛣️ Số tuyến chia tự động:"
        nhanSoTuyenQuet.font = .systemFont(ofSize: 12, weight: .heavy)
        nhanSoTuyenQuet.textColor = BangMauBCTD.xanhChuDaoDam
        nhanSoTuyenQuet.setContentHuggingPriority(.defaultLow, for: .horizontal)

        nutChonSoTuyenQuet.setTitle("Tự động ▾", for: .normal)
        nutChonSoTuyenQuet.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nutChonSoTuyenQuet.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutChonSoTuyenQuet.backgroundColor = BangMauBCTD.nenThe
        nutChonSoTuyenQuet.layer.cornerRadius = 8
        nutChonSoTuyenQuet.layer.borderWidth = 1
        nutChonSoTuyenQuet.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutChonSoTuyenQuet.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
        nutChonSoTuyenQuet.setContentHuggingPriority(.required, for: .horizontal)
        nutChonSoTuyenQuet.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutChonSoTuyenQuet.showsMenuAsPrimaryAction = true

        let hangTieuDeSoTuyen = UIStackView(arrangedSubviews: [nhanSoTuyenQuet, nutChonSoTuyenQuet])
        hangTieuDeSoTuyen.axis = .horizontal
        hangTieuDeSoTuyen.spacing = 6
        hangTieuDeSoTuyen.alignment = .center

        let mucSoTuyen: [(Int, String)] = [(0, "Tự động"), (1, "1"), (2, "2"), (3, "3"), (4, "4"), (5, "5"), (6, "6")]
        let hangChonNhanhSoTuyen = UIStackView()
        hangChonNhanhSoTuyen.axis = .horizontal
        hangChonNhanhSoTuyen.spacing = 5
        hangChonNhanhSoTuyen.distribution = .fillEqually
        cacNutSoTuyenQuetNhanh = []

        for (so, nhan) in mucSoTuyen {
            let btn = UIButton(type: .system)
            btn.tag = so
            btn.setTitle(nhan, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
            btn.titleLabel?.numberOfLines = 1
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.titleLabel?.minimumScaleFactor = 0.72
            btn.layer.cornerRadius = 7
            btn.layer.borderWidth = 1
            btn.heightAnchor.constraint(equalToConstant: 27).isActive = true
            btn.addTarget(self, action: #selector(bamChonSoTuyenQuetNhanh(_:)), for: .touchUpInside)
            cacNutSoTuyenQuetNhanh.append(btn)
            hangChonNhanhSoTuyen.addArrangedSubview(btn)
        }
        capNhatNutSoTuyenQuetNhanh()

        let stackSoTuyenQuet = UIStackView(arrangedSubviews: [hangTieuDeSoTuyen, hangChonNhanhSoTuyen])
        stackSoTuyenQuet.axis = .vertical
        stackSoTuyenQuet.spacing = 6
        stackSoTuyenQuet.translatesAutoresizingMaskIntoConstraints = false
        khungSoTuyenQuet.addSubview(stackSoTuyenQuet)
        NSLayoutConstraint.activate([
            stackSoTuyenQuet.topAnchor.constraint(equalTo: khungSoTuyenQuet.topAnchor, constant: 8),
            stackSoTuyenQuet.leadingAnchor.constraint(equalTo: khungSoTuyenQuet.leadingAnchor, constant: 9),
            stackSoTuyenQuet.trailingAnchor.constraint(equalTo: khungSoTuyenQuet.trailingAnchor, constant: -9),
            stackSoTuyenQuet.bottomAnchor.constraint(equalTo: khungSoTuyenQuet.bottomAnchor, constant: -8)
        ])

        nhanTrangThaiQuet.text = "Nhập tên siêu thị/địa chỉ rồi chọn 1 địa điểm trong danh sách để tự động quét khu vực."
        nhanTrangThaiQuet.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanTrangThaiQuet.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiQuet.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [hangTieuDe, hangTim, khungKetQuaTimDiaChi, hangSieuThi, hangBanKinh, hangChonNhanh, khungBKPhat, khungSoTuyenQuet, nhanTrangThaiQuet])
        stack.axis = .vertical
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])

        return the
    }

    private func dungLaiThanhSieuThiDaLuu() {
        nganSieuThiDaLuu.arrangedSubviews.forEach {
            nganSieuThiDaLuu.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        if dsSieuThiDaLuu.isEmpty {
            let nhan = UILabel()
            nhan.text = "Chưa lưu siêu thị nào"
            nhan.font = .systemFont(ofSize: 11.5, weight: .medium)
            nhan.textColor = BangMauBCTD.chuMo
            nganSieuThiDaLuu.addArrangedSubview(nhan)
            capNhatThanhTomTatBanDo()
            return
        }

        for (idx, st) in dsSieuThiDaLuu.enumerated() {
            let nut = UIButton(type: .system)
            nut.tag = idx
            let dau = st.dangChon ? "✓ " : ""
            nut.setTitle("\(dau)\(st.ten)", for: .normal)
            nut.titleLabel?.font = .systemFont(ofSize: 12, weight: st.dangChon ? .bold : .semibold)
            nut.setTitleColor(st.dangChon ? .white : BangMauBCTD.chuChinh, for: .normal)
            nut.backgroundColor = st.dangChon ? BangMauBCTD.xanhChuDao : BangMauBCTD.nenThePhu
            nut.layer.cornerRadius = 8
            nut.layer.borderWidth = 1
            nut.layer.borderColor = (st.dangChon ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.vienDam).cgColor
            nut.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
            nut.heightAnchor.constraint(equalToConstant: 30).isActive = true
            nut.addTarget(self, action: #selector(bamChonSieuThiDaLuu(_:)), for: .touchUpInside)

            let giu = UILongPressGestureRecognizer(target: self, action: #selector(giuXoaSieuThiDaLuu(_:)))
            giu.minimumPressDuration = 0.5
            nut.addGestureRecognizer(giu)

            nganSieuThiDaLuu.addArrangedSubview(nut)
        }
        capNhatThanhTomTatBanDo()
    }

    private func taoTheBanDo() -> UIView {
        khungBanDo.backgroundColor = BangMauBCTD.nenThe
        khungBanDo.layer.cornerRadius = 14
        khungBanDo.layer.borderWidth = 1
        khungBanDo.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungBanDo.clipsToBounds = true
        khungBanDo.translatesAutoresizingMaskIntoConstraints = false

        banDo.delegate = self
        banDo.showsUserLocation = true
        banDo.showsCompass = true
        banDo.showsScale = true
        banDo.translatesAutoresizingMaskIntoConstraints = false
        khungBanDo.addSubview(banDo)

        let nhanGiu = UILongPressGestureRecognizer(target: self, action: #selector(xuLyChamGiuBanDo(_:)))
        nhanGiu.minimumPressDuration = 0.45
        banDo.addGestureRecognizer(nhanGiu)

        let chamThemDiem = UITapGestureRecognizer(target: self, action: #selector(xuLyChamBanDoThemDiem(_:)))
        chamThemDiem.numberOfTapsRequired = 1
        chamThemDiem.cancelsTouchesInView = false
        chamThemDiem.delegate = self
        if let dsCuChi = banDo.gestureRecognizers {
            for g in dsCuChi {
                if let tap2 = g as? UITapGestureRecognizer, tap2.numberOfTapsRequired == 2 {
                    chamThemDiem.require(toFail: tap2)
                }
            }
        }
        banDo.addGestureRecognizer(chamThemDiem)
        chamThemDiemBanDo = chamThemDiem

        chonKieuBanDo.selectedSegmentIndex = 0
        chonKieuBanDo.backgroundColor = UIColor.white.withAlphaComponent(0.92)
        chonKieuBanDo.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonKieuBanDo.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 11.5, weight: .bold)], for: .selected)
        chonKieuBanDo.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold)], for: .normal)
        chonKieuBanDo.translatesAutoresizingMaskIntoConstraints = false
        chonKieuBanDo.addTarget(self, action: #selector(doiKieuBanDo), for: .valueChanged)
        khungBanDo.addSubview(chonKieuBanDo)

        nutBatTatTuyen.setTitle("✏️ Chỉnh tuyến", for: .normal)
        nutBatTatTuyen.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nutBatTatTuyen.setTitleColor(.white, for: .normal)
        nutBatTatTuyen.backgroundColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.95)
        nutBatTatTuyen.layer.cornerRadius = 8
        nutBatTatTuyen.layer.borderWidth = 1.2
        nutBatTatTuyen.layer.borderColor = UIColor.white.withAlphaComponent(0.85).cgColor
        nutBatTatTuyen.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nutBatTatTuyen.translatesAutoresizingMaskIntoConstraints = false
        nutBatTatTuyen.addTarget(self, action: #selector(bamChinhSuaTuyenTrenBanDo), for: .touchUpInside)
        khungBanDo.addSubview(nutBatTatTuyen)

        nutCheDoTrangThaiPhat.setTitle("📍 Trạng thái phát", for: .normal)
        nutCheDoTrangThaiPhat.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nutCheDoTrangThaiPhat.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutCheDoTrangThaiPhat.backgroundColor = UIColor.white.withAlphaComponent(0.96)
        nutCheDoTrangThaiPhat.layer.cornerRadius = 8
        nutCheDoTrangThaiPhat.layer.borderWidth = 1.3
        nutCheDoTrangThaiPhat.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        nutCheDoTrangThaiPhat.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nutCheDoTrangThaiPhat.translatesAutoresizingMaskIntoConstraints = false
        nutCheDoTrangThaiPhat.addTarget(self, action: #selector(bamCheDoTrangThaiPhat), for: .touchUpInside)
        khungBanDo.addSubview(nutCheDoTrangThaiPhat)

        nutPhongToBanDo.setTitle("⤢ Rộng", for: .normal)
        nutPhongToBanDo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutPhongToBanDo.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutPhongToBanDo.backgroundColor = UIColor.white.withAlphaComponent(0.94)
        nutPhongToBanDo.layer.cornerRadius = 8
        nutPhongToBanDo.layer.borderWidth = 1
        nutPhongToBanDo.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutPhongToBanDo.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
        nutPhongToBanDo.translatesAutoresizingMaskIntoConstraints = false
        nutPhongToBanDo.addTarget(self, action: #selector(bamPhongToBanDo), for: .touchUpInside)
        khungBanDo.addSubview(nutPhongToBanDo)

        nhanGoiYBanDo.isHidden = true
        nhanGoiYBanDo.translatesAutoresizingMaskIntoConstraints = false
        khungBanDo.addSubview(nhanGoiYBanDo)

        let caoBD = khungBanDo.heightAnchor.constraint(equalToConstant: 380)
        rangBuocChieuCaoBanDo = caoBD

        NSLayoutConstraint.activate([
            caoBD,
            banDo.topAnchor.constraint(equalTo: khungBanDo.topAnchor),
            banDo.leadingAnchor.constraint(equalTo: khungBanDo.leadingAnchor),
            banDo.trailingAnchor.constraint(equalTo: khungBanDo.trailingAnchor),
            banDo.bottomAnchor.constraint(equalTo: khungBanDo.bottomAnchor),

            chonKieuBanDo.topAnchor.constraint(equalTo: khungBanDo.topAnchor, constant: 8),
            chonKieuBanDo.leadingAnchor.constraint(equalTo: khungBanDo.leadingAnchor, constant: 8),
            chonKieuBanDo.heightAnchor.constraint(equalToConstant: 29),

            nutPhongToBanDo.topAnchor.constraint(equalTo: khungBanDo.topAnchor, constant: 8),
            nutPhongToBanDo.trailingAnchor.constraint(equalTo: khungBanDo.trailingAnchor, constant: -8),

            nutCheDoTrangThaiPhat.bottomAnchor.constraint(equalTo: khungBanDo.bottomAnchor, constant: -10),
            nutCheDoTrangThaiPhat.leadingAnchor.constraint(equalTo: khungBanDo.leadingAnchor, constant: 8),

            nutBatTatTuyen.bottomAnchor.constraint(equalTo: khungBanDo.bottomAnchor, constant: -10),
            nutBatTatTuyen.trailingAnchor.constraint(equalTo: khungBanDo.trailingAnchor, constant: -8)
        ])

        return khungBanDo
    }

    private func taoThanhChinhSuaTuyen() -> UIView {
        khungThanhChinhTuyen.backgroundColor = BangMauBCTD.vangNhatNen
        khungThanhChinhTuyen.layer.cornerRadius = 13
        khungThanhChinhTuyen.layer.borderWidth = 1.6
        khungThanhChinhTuyen.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        khungThanhChinhTuyen.isHidden = true

        nhanTieuDeChinhTuyen.font = .systemFont(ofSize: 13, weight: .heavy)
        nhanTieuDeChinhTuyen.textColor = BangMauBCTD.chuChinh
        nhanTieuDeChinhTuyen.numberOfLines = 0
        nhanTieuDeChinhTuyen.lineBreakMode = .byWordWrapping

        vongQuayChinhTuyen.color = BangMauBCTD.xanhChuDao
        vongQuayChinhTuyen.hidesWhenStopped = true

        let hangTren = UIStackView(arrangedSubviews: [nhanTieuDeChinhTuyen, vongQuayChinhTuyen])
        hangTren.axis = .horizontal
        hangTren.spacing = 6
        hangTren.alignment = .center

        nhanGoiYChinhTuyen.text = "👆 Chạm bản đồ để thêm điểm dừng • Giữ & kéo ghim số để dời • Chạm ghim để đổi tên / xóa"
        nhanGoiYChinhTuyen.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanGoiYChinhTuyen.textColor = BangMauBCTD.chuPhu
        nhanGoiYChinhTuyen.numberOfLines = 0
        nhanGoiYChinhTuyen.lineBreakMode = .byWordWrapping

        for nut in [nutDanhSachDiemChinh, nutHoanTacChinh, nutBamDuongChinh, nutLuuXongChinh] {
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.78
            nut.layer.cornerRadius = 9
            nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            nut.heightAnchor.constraint(equalToConstant: 35).isActive = true
        }

        nutDanhSachDiemChinh.setTitle("📋 Điểm & Tên", for: .normal)
        nutDanhSachDiemChinh.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutDanhSachDiemChinh.backgroundColor = BangMauBCTD.nenThe
        nutDanhSachDiemChinh.layer.borderWidth = 1
        nutDanhSachDiemChinh.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutDanhSachDiemChinh.addTarget(self, action: #selector(bamMoSheetChinhTuyenDangChinh), for: .touchUpInside)

        nutHoanTacChinh.setTitle("↩️ Hoàn tác", for: .normal)
        nutHoanTacChinh.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutHoanTacChinh.backgroundColor = BangMauBCTD.nenThe
        nutHoanTacChinh.layer.borderWidth = 1
        nutHoanTacChinh.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutHoanTacChinh.addTarget(self, action: #selector(bamHoanTacChinhTuyen), for: .touchUpInside)

        nutBamDuongChinh.setTitle("🛣️ Bám đường", for: .normal)
        nutBamDuongChinh.setTitleColor(.white, for: .normal)
        nutBamDuongChinh.backgroundColor = BangMauBCTD.xanhChuDao
        nutBamDuongChinh.addTarget(self, action: #selector(bamBamDuongTuyenDangChinh), for: .touchUpInside)

        nutLuuXongChinh.setTitle("✅ Lưu xong", for: .normal)
        nutLuuXongChinh.setTitleColor(.white, for: .normal)
        nutLuuXongChinh.backgroundColor = BangMauBCTD.xanhLaDam
        nutLuuXongChinh.addTarget(self, action: #selector(bamLuuXongChinhTuyen), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutDanhSachDiemChinh, nutHoanTacChinh, nutBamDuongChinh, nutLuuXongChinh])
        hangNut.axis = .horizontal
        hangNut.spacing = 6
        hangNut.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [hangTren, nhanGoiYChinhTuyen, hangNut])
        stack.axis = .vertical
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        khungThanhChinhTuyen.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: khungThanhChinhTuyen.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: khungThanhChinhTuyen.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: khungThanhChinhTuyen.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: khungThanhChinhTuyen.bottomAnchor, constant: -10)
        ])

        return khungThanhChinhTuyen
    }

    private func taoKhungChiTietTuyenDangChon() -> UIView {
        khungChiTietTuyenChon.backgroundColor = BangMauBCTD.nenThe
        khungChiTietTuyenChon.layer.cornerRadius = 12
        khungChiTietTuyenChon.layer.borderWidth = 1.4
        khungChiTietTuyenChon.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.45).cgColor
        khungChiTietTuyenChon.isHidden = true

        nhanTieuDeTuyenChon.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nhanTieuDeTuyenChon.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTieuDeTuyenChon.numberOfLines = 0
        nhanTieuDeTuyenChon.lineBreakMode = .byWordWrapping
        nhanTieuDeTuyenChon.adjustsFontSizeToFitWidth = false

        nhanNoiDungTuyenChon.font = .systemFont(ofSize: 12, weight: .medium)
        nhanNoiDungTuyenChon.textColor = BangMauBCTD.chuChinh
        nhanNoiDungTuyenChon.numberOfLines = 0
        nhanNoiDungTuyenChon.lineBreakMode = .byWordWrapping
        nhanNoiDungTuyenChon.adjustsFontSizeToFitWidth = false

        nutXemChiTietLoTrinh.setTitle("🧭 Xem rẽ trái/phải & Xuất ảnh", for: .normal)
        nutXemChiTietLoTrinh.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nutXemChiTietLoTrinh.titleLabel?.numberOfLines = 0
        nutXemChiTietLoTrinh.titleLabel?.lineBreakMode = .byWordWrapping
        nutXemChiTietLoTrinh.titleLabel?.adjustsFontSizeToFitWidth = false
        nutXemChiTietLoTrinh.setTitleColor(.white, for: .normal)
        nutXemChiTietLoTrinh.backgroundColor = BangMauBCTD.xanhChuDao
        nutXemChiTietLoTrinh.layer.cornerRadius = 9
        nutXemChiTietLoTrinh.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutXemChiTietLoTrinh.addTarget(self, action: #selector(bamMoChiTietTuyenDangChon), for: .touchUpInside)

        nutMoGGMapsTuyenChon.setTitle("🗺️ GG Maps", for: .normal)
        nutMoGGMapsTuyenChon.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutMoGGMapsTuyenChon.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutMoGGMapsTuyenChon.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutMoGGMapsTuyenChon.layer.cornerRadius = 9
        nutMoGGMapsTuyenChon.layer.borderWidth = 1
        nutMoGGMapsTuyenChon.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutMoGGMapsTuyenChon.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutMoGGMapsTuyenChon.setContentHuggingPriority(.required, for: .horizontal)
        nutMoGGMapsTuyenChon.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutMoGGMapsTuyenChon.addTarget(self, action: #selector(bamMoGGMapsTuyenDangChon), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutXemChiTietLoTrinh, nutMoGGMapsTuyenChon])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.alignment = .fill

        let stack = UIStackView(arrangedSubviews: [nhanTieuDeTuyenChon, nhanNoiDungTuyenChon, hangNut])
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        khungChiTietTuyenChon.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: khungChiTietTuyenChon.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: khungChiTietTuyenChon.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: khungChiTietTuyenChon.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: khungChiTietTuyenChon.bottomAnchor, constant: -10)
        ])
        return khungChiTietTuyenChon
    }

    private func taoKhungThongKeKPI() -> UIView {
        let theTatCa = taoMotTheKPITuyBien(
            tieuDe: "Tất cả",
            bieuTuongSF: "square.grid.2x2.fill",
            mauChuDao: BangMauBCTD.xanhChuDao,
            mauNen: BangMauBCTD.nenHeaderPhu,
            nhanSo: nhanSoTatCa,
            tagLoc: BoLocPopupKhuVuc.tatCa.rawValue
        )
        let theDoiThu = taoMotTheKPI(loai: .doiThu, nhanSo: nhanSoDoiThu, tagLoc: BoLocPopupKhuVuc.doiThu.rawValue)
        let theMWG = taoMotTheKPITuyBien(
            tieuDe: "ĐMX",
            bieuTuongSF: LoaiDiaDiemQuet.heThongMWG.bieuTuongSF,
            mauChuDao: LoaiDiaDiemQuet.heThongMWG.mauChuDao,
            mauNen: LoaiDiaDiemQuet.heThongMWG.mauNenNhat,
            nhanSo: nhanSoMWG,
            tagLoc: BoLocPopupKhuVuc.heThongMWG.rawValue
        )
        let theTruong = taoMotTheKPI(loai: .truongHoc, nhanSo: nhanSoTruongHoc, tagLoc: BoLocPopupKhuVuc.truongHoc.rawValue)
        let theCho = taoMotTheKPI(loai: .cho, nhanSo: nhanSoCho, tagLoc: BoLocPopupKhuVuc.cho.rawValue)
        let theKhac = taoMotTheKPI(loai: .khac, nhanSo: nhanSoKhac, tagLoc: BoLocPopupKhuVuc.khac.rawValue)

        // Gọn chỉ còn 1 dòng duy nhất cho cả 6 chỉ số (chạm ô bất kỳ để mở popup chi tiết & xuất ảnh)
        let hangDuyNhat = UIStackView(arrangedSubviews: [theTatCa, theDoiThu, theMWG, theTruong, theCho, theKhac])
        hangDuyNhat.axis = .horizontal
        hangDuyNhat.spacing = 4
        hangDuyNhat.distribution = .fillEqually

        let goiY = UILabel()
        goiY.text = "👆 Chạm ô số lượng bất kỳ để mở bảng chi tiết & xuất ảnh"
        goiY.font = .systemFont(ofSize: 10.5, weight: .semibold)
        goiY.textColor = BangMauBCTD.chuPhu
        goiY.textAlignment = .center
        goiY.numberOfLines = 0
        goiY.lineBreakMode = .byWordWrapping
        goiY.adjustsFontSizeToFitWidth = false

        let cot = UIStackView(arrangedSubviews: [hangDuyNhat, goiY])
        cot.axis = .vertical
        cot.spacing = 4
        return cot
    }

    private func taoMotTheKPI(loai: LoaiDiaDiemQuet, nhanSo: UILabel, tagLoc: Int) -> UIControl {
        return taoMotTheKPITuyBien(
            tieuDe: loai.tieuDeNgan,
            bieuTuongSF: loai.bieuTuongSF,
            mauChuDao: loai.mauChuDao,
            mauNen: loai.mauNenNhat,
            nhanSo: nhanSo,
            tagLoc: tagLoc
        )
    }

    private func taoMotTheKPITuyBien(
        tieuDe: String,
        bieuTuongSF: String,
        mauChuDao: UIColor,
        mauNen: UIColor,
        nhanSo: UILabel,
        tagLoc: Int
    ) -> UIControl {
        let the = UIControl()
        the.tag = tagLoc
        the.backgroundColor = mauNen
        the.layer.cornerRadius = 9
        the.layer.borderWidth = 1.1
        the.layer.borderColor = mauChuDao.withAlphaComponent(0.35).cgColor
        the.addTarget(self, action: #selector(bamTheKPI(_:)), for: .touchUpInside)

        let cfg = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        let icon = UIImageView(image: UIImage(systemName: bieuTuongSF, withConfiguration: cfg))
        icon.tintColor = mauChuDao
        icon.contentMode = .scaleAspectFit

        let lbTieuDe = UILabel()
        lbTieuDe.text = tieuDe
        lbTieuDe.font = .systemFont(ofSize: 9.5, weight: .bold)
        lbTieuDe.textColor = BangMauBCTD.chuChinh
        lbTieuDe.textAlignment = .center
        lbTieuDe.numberOfLines = 0
        lbTieuDe.lineBreakMode = .byWordWrapping
        lbTieuDe.adjustsFontSizeToFitWidth = false

        nhanSo.text = "0"
        nhanSo.font = .systemFont(ofSize: 15, weight: .heavy)
        nhanSo.textColor = mauChuDao
        nhanSo.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [icon, nhanSo, lbTieuDe])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 1
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 5),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 2),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -2),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -5)
        ])

        return the
    }

    private func taoTheTuyenPhatToRoi() -> UIView {
        khungTuyenToRoi.backgroundColor = BangMauBCTD.nenThe
        khungTuyenToRoi.layer.cornerRadius = 13
        khungTuyenToRoi.layer.borderWidth = 1.2
        khungTuyenToRoi.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.45).cgColor
        khungTuyenToRoi.isHidden = true

        nhanTieuDeKhungTuyen.text = "🛣️ CHI TIẾT TUYẾN PHÁT TỜ RƠI"
        nhanTieuDeKhungTuyen.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nhanTieuDeKhungTuyen.textColor = BangMauBCTD.xanhDatChu
        nhanTieuDeKhungTuyen.numberOfLines = 0
        nhanTieuDeKhungTuyen.lineBreakMode = .byWordWrapping
        nhanTieuDeKhungTuyen.adjustsFontSizeToFitWidth = false

        nhanTomTatTuyen.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTomTatTuyen.textColor = BangMauBCTD.chuChinh
        nhanTomTatTuyen.numberOfLines = 0
        nhanTomTatTuyen.lineBreakMode = .byWordWrapping
        nhanTomTatTuyen.adjustsFontSizeToFitWidth = false

        nhanKhungGioVang.font = .systemFont(ofSize: 11, weight: .semibold)
        nhanKhungGioVang.textColor = BangMauBCTD.camPhanTich
        nhanKhungGioVang.backgroundColor = BangMauBCTD.vangNhatNen.withAlphaComponent(0.75)
        nhanKhungGioVang.layer.cornerRadius = 7
        nhanKhungGioVang.clipsToBounds = true
        nhanKhungGioVang.numberOfLines = 0
        nhanKhungGioVang.lineBreakMode = .byWordWrapping
        nhanKhungGioVang.adjustsFontSizeToFitWidth = false

        for nut in [nutChinhSuaTuyenTrongKhung, nutChiDanTuyenToiUu, nutMoGoogleMapsTuyen, nutCopyKeHoach] {
            nut.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.82
            nut.layer.cornerRadius = 9
            nut.contentEdgeInsets = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
            nut.heightAnchor.constraint(equalToConstant: 36).isActive = true
        }

        nutChinhSuaTuyenTrongKhung.setTitle("✏️ Chỉnh tuyến", for: .normal)
        nutChinhSuaTuyenTrongKhung.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutChinhSuaTuyenTrongKhung.backgroundColor = BangMauBCTD.vangSang
        nutChinhSuaTuyenTrongKhung.layer.borderWidth = 1
        nutChinhSuaTuyenTrongKhung.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutChinhSuaTuyenTrongKhung.addTarget(self, action: #selector(bamChinhSuaTuyenTrongKhung), for: .touchUpInside)

        nutChiDanTuyenToiUu.setTitle("🧭 Chỉ dẫn rẽ", for: .normal)
        nutChiDanTuyenToiUu.setTitleColor(.white, for: .normal)
        nutChiDanTuyenToiUu.backgroundColor = BangMauBCTD.xanhChuDao
        nutChiDanTuyenToiUu.addTarget(self, action: #selector(bamXemChiDanTuyenToiUu), for: .touchUpInside)

        nutMoGoogleMapsTuyen.setTitle("🗺️ GG Maps", for: .normal)
        nutMoGoogleMapsTuyen.setTitleColor(.white, for: .normal)
        nutMoGoogleMapsTuyen.backgroundColor = BangMauBCTD.xanhDatVach
        nutMoGoogleMapsTuyen.addTarget(self, action: #selector(bamMoGoogleMapsTuyen), for: .touchUpInside)

        nutCopyKeHoach.setTitle("📋 Sao chép", for: .normal)
        nutCopyKeHoach.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutCopyKeHoach.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutCopyKeHoach.layer.borderWidth = 1
        nutCopyKeHoach.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutCopyKeHoach.addTarget(self, action: #selector(bamCopyKeHoach), for: .touchUpInside)

        let hangNut1 = UIStackView(arrangedSubviews: [nutChinhSuaTuyenTrongKhung, nutChiDanTuyenToiUu])
        hangNut1.axis = .horizontal
        hangNut1.spacing = 7
        hangNut1.distribution = .fillEqually

        let hangNut2 = UIStackView(arrangedSubviews: [nutMoGoogleMapsTuyen, nutCopyKeHoach])
        hangNut2.axis = .horizontal
        hangNut2.spacing = 7
        hangNut2.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [nhanTieuDeKhungTuyen, nhanTomTatTuyen, nhanKhungGioVang, hangNut1, hangNut2])
        stack.axis = .vertical
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        khungTuyenToRoi.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: khungTuyenToRoi.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: khungTuyenToRoi.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: khungTuyenToRoi.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: khungTuyenToRoi.bottomAnchor, constant: -10)
        ])

        return khungTuyenToRoi
    }

    // MARK: - Xử Lý Bản Đồ & Google Maps Tile Layer

    private func apDungLopNenBanDo() {
        if let cu = lopTileGoogle {
            banDo.removeOverlay(cu)
            lopTileGoogle = nil
        }

        switch kieuNenBanDo {
        case .googleDuongPho:
            let tile = MKTileOverlay(urlTemplate: "https://mt1.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}")
            tile.canReplaceMapContent = true
            tile.maximumZ = 20
            lopTileGoogle = tile
            banDo.insertOverlay(tile, at: 0, level: .aboveLabels)
        case .googleVeTinh:
            let tile = MKTileOverlay(urlTemplate: "https://mt1.google.com/vt/lyrs=y&hl=vi&x={x}&y={y}&z={z}")
            tile.canReplaceMapContent = true
            tile.maximumZ = 20
            lopTileGoogle = tile
            banDo.insertOverlay(tile, at: 0, level: .aboveLabels)
        case .appleMap:
            banDo.mapType = .standard
        }
    }

    private func capNhatTamVaVongTronTrenBanDo(diChuyenCamera: Bool) {
        let vongCu = banDo.overlays.filter { $0 is MKCircle }
        banDo.removeOverlays(vongCu)

        let ghimTamCu = banDo.annotations.filter { $0 is GhimTamQuetAnnotation }
        banDo.removeAnnotations(ghimTamCu)

        // Khi bật chế độ "Trạng thái phát tờ rơi", ẩn toàn bộ vòng tròn & ghim tâm quét để bản đồ CHỈ hiện Tuyến + Check-in!
        if cheDoTrangThaiPhat {
            return
        }

        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        let hienVongPhatRieng = (cauHinhPhanTuyen.banKinhPhatToRoiMet >= 200 && abs(bkPhat - banKinhMet) >= 10)

        let cacTam = danhSachTamDangChonDeQuet()
        for t in cacTam {
            let moTaVong = hienVongPhatRieng
                ? "Quét: \(Int(banKinhMet))m • Phát tờ rơi: \(Int(bkPhat))m"
                : "Bán kính quét & phát: \(Int(banKinhMet))m"
            let ghim = GhimTamQuetAnnotation(
                coordinate: t.toaDo,
                title: t.ten,
                subtitle: moTaVong,
                laSieuThiDaLuu: t.laSieuThiLuu
            )
            banDo.addAnnotation(ghim)

            let vongQuet = MKCircle(center: t.toaDo, radius: banKinhMet)
            banDo.addOverlay(vongQuet, level: .aboveLabels)

            if hienVongPhatRieng {
                let vongPhat = VongBanKinhToRoiCircle(center: t.toaDo, radius: bkPhat)
                banDo.addOverlay(vongPhat, level: .aboveLabels)
            }
        }

        if diChuyenCamera {
            let bkHien = max(banKinhMet, bkPhat)
            if cacTam.count == 1, let dau = cacTam.first {
                let spanMet = max(600, bkHien * 2.55)
                let region = MKCoordinateRegion(center: dau.toaDo, latitudinalMeters: spanMet, longitudinalMeters: spanMet)
                banDo.setRegion(region, animated: true)
            } else if cacTam.count > 1 {
                var minLat = Double.greatestFiniteMagnitude
                var maxLat = -Double.greatestFiniteMagnitude
                var minLon = Double.greatestFiniteMagnitude
                var maxLon = -Double.greatestFiniteMagnitude
                for t in cacTam {
                    minLat = min(minLat, t.toaDo.latitude)
                    maxLat = max(maxLat, t.toaDo.latitude)
                    minLon = min(minLon, t.toaDo.longitude)
                    maxLon = max(maxLon, t.toaDo.longitude)
                }
                let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2.0, longitude: (minLon + maxLon) / 2.0)
                let latDelta = max((maxLat - minLat) * 1.45, (bkHien * 2.6) / 111000.0)
                let lonDelta = max((maxLon - minLon) * 1.45, (bkHien * 2.6) / 111000.0)
                let region = MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta))
                banDo.setRegion(region, animated: true)
            }
        }
    }

    private func danhSachTuyenIdCuaNhanSuDangLoc() -> Set<String>? {
        guard let tenLoc = tenNhanSuDangLoc, !tenLoc.isEmpty, let kh = keHoachMaTran else { return nil }
        let key = KhoCheckInPWADongBo.tenChuanHoaKhongCa(tenLoc)
        var ids = Set<String>()
        for o in kh.cacO {
            let ds = (o.danhSachPG + o.danhSachNV).map { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) }
            if ds.contains(where: { $0 == key || $0.contains(key) || key.contains($0) }) {
                ids.insert(o.tuyenId)
            }
        }
        return ids.isEmpty ? nil : ids
    }

    private func veLaiGhimVaTuyenTrenBanDo() {
        let ghimCu = banDo.annotations.filter { $0 is GhimDiaDiemAnnotation }
        banDo.removeAnnotations(ghimCu)

        let ghimDiemTuyenCu = banDo.annotations.filter { $0 is GhimDiemTuyenAnnotation }
        banDo.removeAnnotations(ghimDiemTuyenCu)

        let duongCu = banDo.overlays.filter { $0 is MKPolyline }
        banDo.removeOverlays(duongCu)

        let nhanTuyenCu = banDo.annotations.filter { $0 is GhimNhanTuyenAnnotation }
        banDo.removeAnnotations(nhanTuyenCu)

        let ghimBangChungCu = banDo.annotations.filter { $0 is GhimBangChungAnnotation }
        banDo.removeAnnotations(ghimBangChungCu)

        let ghimPWACu = banDo.annotations.filter { $0 is GhimCheckInPWAAnnotation }
        banDo.removeAnnotations(ghimPWACu)

        let tapTuyenNhanSu = danhSachTuyenIdCuaNhanSuDangLoc()

        // Bản đồ khu vực CHỈ hiển thị các tuyến đường phát tờ rơi (không hiển thị ghim đối thủ, chợ, trường học, ĐMX/TGDĐ, khác)
        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        if !cacTuyen.isEmpty {
            let locHieuLuc = dangChinhSuaTuyen ? tuyenDangChinhId : tuyenDangLocTrenBanDo
            for tuyen in cacTuyen {
                if let locID = locHieuLuc, locID != tuyen.id { continue }
                if locHieuLuc == nil, let tapNS = tapTuyenNhanSu, !tapNS.contains(tuyen.id) { continue }

                let dangChinhNay = dangChinhSuaTuyen && (tuyenDangChinhId == tuyen.id)
                let coords = tuyen.toaDoVeBanDo.compactMap { pair -> CLLocationCoordinate2D? in
                    guard pair.count >= 2 else { return nil }
                    return CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
                }
                if coords.count >= 2 {
                    let vien = TuyenPhatToRoiPolyline(coordinates: coords, count: coords.count)
                    vien.laVienNen = true
                    vien.mauTuyen = tuyen.mauTuyen
                    vien.dangChinhSua = dangChinhNay
                    let loi = TuyenPhatToRoiPolyline(coordinates: coords, count: coords.count)
                    loi.laVienNen = false
                    loi.mauTuyen = tuyen.mauTuyen
                    loi.dangChinhSua = dangChinhNay
                    banDo.addOverlay(vien, level: .aboveLabels)
                    banDo.addOverlay(loi, level: .aboveLabels)

                    // Đặt nhãn T1 / T2 / T3... ở điểm giữa tuyến khi không ở chế độ kéo thả chỉnh điểm
                    if !dangChinhNay {
                        let midIdx = max(1, coords.count / 2)
                        let kmStr = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)
                        let xmStr = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianXeMayPhut)
                        let dbStr = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianDiBoPhut)
                        let nhanAnn = GhimNhanTuyenAnnotation(
                            tuyenId: tuyen.id,
                            soThuTu: tuyen.soThuTu,
                            tenTuyen: tuyen.ten,
                            moTa: "\(kmStr) • 🛵 \(xmStr) • 🚶 \(dbStr)",
                            mauTuyen: tuyen.mauTuyen,
                            coordinate: coords[midIdx]
                        )
                        banDo.addAnnotation(nhanAnn)
                    }
                }

                // Hiển thị các điểm dừng đánh số 1, 2, 3... của tuyến khi đang chọn riêng 1 tuyến hoặc đang chỉnh tuyến
                if dangChinhNay || locHieuLuc == tuyen.id {
                    let dsGhimDiem: [GhimDiemTuyenAnnotation] = tuyen.cacDiemMucTieu.enumerated().map { idx, d in
                        GhimDiemTuyenAnnotation(
                            tuyenId: tuyen.id,
                            diemId: d.id,
                            soThuTu: idx + 1,
                            tenDiem: d.ten,
                            diaChi: d.diaChi,
                            mauTuyen: tuyen.mauTuyen,
                            dangChinhSua: dangChinhNay,
                            coordinate: CLLocationCoordinate2D(latitude: d.viDo, longitude: d.kinhDo)
                        )
                    }
                    if !dsGhimDiem.isEmpty {
                        banDo.addAnnotations(dsGhimDiem)
                    }
                }
            }
        } else if let tuyen = ketQuaTuyen, tuyen.toaDoDuongDi.count >= 2 {
            let vien = TuyenPhatToRoiPolyline(coordinates: tuyen.toaDoDuongDi, count: tuyen.toaDoDuongDi.count)
            vien.laVienNen = true
            let loi = TuyenPhatToRoiPolyline(coordinates: tuyen.toaDoDuongDi, count: tuyen.toaDoDuongDi.count)
            loi.laVienNen = false
            banDo.addOverlay(vien, level: .aboveLabels)
            banDo.addOverlay(loi, level: .aboveLabels)
        }

        // Tạm ẩn các ghim check-in khi đang chỉnh tuyến để không che cản thao tác chạm/kéo ghim
        if !dangChinhSuaTuyen {
            let sttTuyenLoc: Int? = {
                if let locID = tuyenDangLocTrenBanDo {
                    return keHoachMaTran?.cacTuyen.first(where: { $0.id == locID })?.soThuTu
                }
                return nil
            }()
            let tenNSLocKey = tenNhanSuDangLoc.map { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) }
            let nguongGPS = cauHinhPhanTuyen.nguongKiemSoatMet
            var dsGhimPWA: [GhimCheckInPWAAnnotation] = []
            var dsDuongCanhBao: [DuongCanhBaoSaiTuyenPolyline] = []

            for bc in dsCheckInPWA {
                if let tenKey = tenNSLocKey, !tenKey.isEmpty {
                    let k = bc.tenChuanHoa
                    if !(k == tenKey || k.contains(tenKey) || tenKey.contains(k)) { continue }
                }
                let kq = BoKiemTraViTriPhatToRoi.phanTich(
                    banGhi: bc,
                    trong: keHoachMaTran,
                    nguongMet: nguongGPS
                )
                if let locID = tuyenDangLocTrenBanDo {
                    let khopTuyenPhan = (kq.tuyenDuocPhan?.id == locID)
                    let khopTuyenThucTe = (kq.tuyenThucTeGanNhat?.id == locID)
                    let khopNhanPWA = (sttTuyenLoc != nil && bc.soThuTuTuyen == sttTuyenLoc)
                    if !khopTuyenPhan && !khopTuyenThucTe && !khopNhanPWA {
                        continue
                    }
                }
                if let ann = GhimCheckInPWAAnnotation(banGhi: bc, ketQuaKiemTra: kq) {
                    dsGhimPWA.append(ann)
                    if kq.laSaiViTri, let diemDung = kq.diemGanNhatTrenTuyenPhan {
                        let toaDoNoi = [ann.coordinate, diemDung]
                        let polyCanhBao = DuongCanhBaoSaiTuyenPolyline(coordinates: toaDoNoi, count: 2)
                        polyCanhBao.laSaiSangTuyenKhac = kq.laSaiSangTuyenKhac
                        dsDuongCanhBao.append(polyCanhBao)
                    }
                }
            }
            if !dsDuongCanhBao.isEmpty {
                banDo.addOverlays(dsDuongCanhBao, level: .aboveLabels)
            }
            if !dsGhimPWA.isEmpty {
                banDo.addAnnotations(dsGhimPWA)
            }

            if let kh = keHoachMaTran {
                let idsO = Set(kh.cacO.map { $0.id })
                let dsBC = KhoBangChungPhatToRoi.dungChung.layTatCa().filter { bc in
                    guard idsO.contains(bc.oMaTranId) else { return false }
                    if let locID = tuyenDangLocTrenBanDo, locID != bc.tuyenId { return false }
                    return true
                }
                if !dsBC.isEmpty {
                    banDo.addAnnotations(dsBC.map { GhimBangChungAnnotation(bangChung: $0) })
                }
            }
        }
    }

    // MARK: - Hành Động Người Dùng (Lưu / Chọn Nhiều Siêu Thị & Quét)

    @objc private func anBanPhim() {
        view.endEditing(true)
    }

    @objc private func bamLuuViTriSieuThi() {
        view.endEditing(true)
        let goiYTen: String
        let tuTim = (oTimDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !tuTim.isEmpty {
            goiYTen = tuTim
        } else if !tenTamQuet.isEmpty && !tenTamQuet.hasPrefix("Tâm quét") {
            goiYTen = tenTamQuet
        } else {
            goiYTen = "Siêu thị ĐMX #\(dsSieuThiDaLuu.count + 1)"
        }

        let ac = UIAlertController(
            title: "Lưu vị trí siêu thị / điểm quét",
            message: "Đặt tên cho vị trí đang ghim trên bản đồ (bạn có thể lưu và chọn nhiều điểm để quét cùng lúc).",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = "VD: ĐMX 275 Quang Trung"
            tf.text = goiYTen
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu & Chọn", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let ten = (ac.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let tenChuan = ten.isEmpty ? goiYTen : ten
            let moi = DiaDiemSieuThiLuu(
                id: UUID().uuidString,
                ten: tenChuan,
                viDo: self.tamQuet.latitude,
                kinhDo: self.tamQuet.longitude,
                dangChon: true
            )
            self.dsSieuThiDaLuu.append(moi)
            KhoDiaDiemSieuThi.dungChung.luuDanhSach(self.dsSieuThiDaLuu)
            self.dungLaiThanhSieuThiDaLuu()
            self.capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
            let soChon = self.dsSieuThiDaLuu.filter { $0.dangChon }.count
            self.nhanTrangThaiQuet.text = "Đã lưu \"\(tenChuan)\". Đang chọn \(soChon) vị trí siêu thị để quét."
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    @objc private func bamChonSieuThiDaLuu(_ sender: UIButton) {
        let idx = sender.tag
        guard idx >= 0 && idx < dsSieuThiDaLuu.count else { return }
        dsSieuThiDaLuu[idx].dangChon.toggle()
        if dsSieuThiDaLuu[idx].dangChon {
            tamQuet = dsSieuThiDaLuu[idx].toaDo
            tenTamQuet = dsSieuThiDaLuu[idx].ten
        }
        KhoDiaDiemSieuThi.dungChung.luuDanhSach(dsSieuThiDaLuu)
        dungLaiThanhSieuThiDaLuu()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)

        let soChon = dsSieuThiDaLuu.filter { $0.dangChon }.count
        if soChon > 0 {
            nhanTrangThaiQuet.text = "Đang chọn \(soChon) vị trí siêu thị. Bấm \"Quét khu vực\" để quét tất cả vùng đã chọn."
        } else {
            nhanTrangThaiQuet.text = "Đã bỏ chọn siêu thị đã lưu — sẽ quét quanh ghim hiện tại trên bản đồ."
        }
    }

    @objc private func giuXoaSieuThiDaLuu(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let btn = gesture.view as? UIButton else { return }
        let idx = btn.tag
        guard idx >= 0 && idx < dsSieuThiDaLuu.count else { return }
        let item = dsSieuThiDaLuu[idx]

        let ac = UIAlertController(title: item.ten, message: "Bạn muốn xóa vị trí đã lưu này?", preferredStyle: .actionSheet)
        ac.addAction(UIAlertAction(title: "Xóa vị trí này", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            self.dsSieuThiDaLuu.remove(at: idx)
            KhoDiaDiemSieuThi.dungChung.luuDanhSach(self.dsSieuThiDaLuu)
            self.dungLaiThanhSieuThiDaLuu()
            self.capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = ac.popoverPresentationController {
            pop.sourceView = btn
            pop.sourceRect = btn.bounds
        }
        present(ac, animated: true)
    }

    @objc private func banKinhThayDoi() {
        let so = Double((oNhapBanKinh.text ?? "").filter { $0.isNumber }) ?? 0
        if so >= 100 && so <= 20000 {
            banKinhMet = so
            capNhatNutBanKinhNhanh()
            capNhatMenuCauHinhPhanTuyen()
            capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        }
    }

    @objc private func bamChonBanKinhNhanh(_ sender: UIButton) {
        view.endEditing(true)
        banKinhMet = Double(sender.tag)
        oNhapBanKinh.text = "\(sender.tag)"
        capNhatNutBanKinhNhanh()
        luuTrangThaiTamVaBanKinh()
        capNhatMenuCauHinhPhanTuyen()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
    }

    private func capNhatNutBanKinhNhanh() {
        for btn in cacNutBanKinhNhanh {
            let dangChon = (Double(btn.tag) == banKinhMet)
            btn.backgroundColor = dangChon ? BangMauBCTD.vangSang : BangMauBCTD.nenThePhu
            btn.setTitleColor(dangChon ? BangMauBCTD.chuChinh : BangMauBCTD.chuPhu, for: .normal)
            btn.layer.borderColor = (dangChon ? BangMauBCTD.vangChuDao : BangMauBCTD.vienThe).cgColor
        }
    }

    @objc private func bamChonBanKinhPhatNhanh(_ sender: UIButton) {
        view.endEditing(true)
        apDungBanKinhPhatToRoi(Double(sender.tag))
    }

    private func capNhatNutBanKinhPhatNhanh() {
        let giaTriLuu = cauHinhPhanTuyen.banKinhPhatToRoiMet
        for btn in cacNutBanKinhPhatNhanh {
            let tagMet = Double(btn.tag)
            let dangChon = (tagMet == 0 && giaTriLuu <= 0) || (tagMet > 0 && abs(giaTriLuu - tagMet) < 1)
            btn.backgroundColor = dangChon ? BangMauBCTD.xanhDatVach : BangMauBCTD.nenThe
            btn.setTitleColor(dangChon ? .white : BangMauBCTD.xanhDatChu, for: .normal)
            btn.layer.borderColor = (dangChon ? BangMauBCTD.xanhDatVach : BangMauBCTD.xanhDatVach.withAlphaComponent(0.4)).cgColor
        }
    }

    @objc private func bamChonSoTuyenQuetNhanh(_ sender: UIButton) {
        view.endEditing(true)
        apDungSoTuyenChiaTuDong(sender.tag)
    }

    private func capNhatNutSoTuyenQuetNhanh() {
        let giaTri = cauHinhPhanTuyen.soTuyenMongMuon
        for btn in cacNutSoTuyenQuetNhanh {
            let dangChon = (btn.tag == giaTri)
            btn.backgroundColor = dangChon ? BangMauBCTD.xanhChuDao : BangMauBCTD.nenThe
            btn.setTitleColor(dangChon ? .white : BangMauBCTD.xanhChuDaoDam, for: .normal)
            btn.layer.borderColor = (dangChon ? BangMauBCTD.vangChuDao : BangMauBCTD.vienXanhNhat).cgColor
        }
    }

    private func apDungSoTuyenChiaTuDong(_ st: Int) {
        let apDung = {
            self.cauHinhPhanTuyen.soTuyenMongMuon = st
            KhoMaTranPhatToRoi.dungChung.luuCauHinhPhanTuyen(self.cauHinhPhanTuyen)
            self.capNhatMenuCauHinhPhanTuyen()
            if !self.tatCaDiaDiem.isEmpty || !(self.keHoachMaTran?.cacTuyen.isEmpty ?? true) {
                self.datCoDaChinhTuyenThuCong(false)
                self.taoMaTranXoayVong(buocTaoLaiTuyenTuDong: true)
            }
        }
        if daChinhSuaTuyenThuCong, let cu = keHoachMaTran, !cu.cacTuyen.isEmpty {
            hienHopXacNhanDMX(
                tieuDe: "🛣️ Chia lại số tuyến tự động?",
                noiDung: "Bạn đã chỉnh sửa tuyến thủ công. Đổi chế độ chia số tuyến sẽ tạo lại các tuyến mới theo số tuyến vừa chọn.",
                nutXacNhan: "Chia lại tuyến",
                nguyHiem: true,
                nutHuy: "Giữ tuyến cũ"
            ) {
                apDung()
            }
        } else {
            apDung()
        }
    }

    @objc private func doiKieuBanDo() {
        kieuNenBanDo = KieuNenBanDo(rawValue: chonKieuBanDo.selectedSegmentIndex) ?? .googleDuongPho
        apDungLopNenBanDo()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        veLaiGhimVaTuyenTrenBanDo()
    }

    @objc private func bamBatTatTuyen() {
        bamChinhSuaTuyenTrenBanDo()
    }

    @objc private func bamCheDoTrangThaiPhat() {
        if dangChinhSuaTuyen {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
        }
        cheDoTrangThaiPhat.toggle()
        if cheDoTrangThaiPhat {
            hienTuyenToRoi = true
        }
        capNhatNutCheDoTrangThaiPhat()
        capNhatNutChinhTuyenBanDo()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        veLaiGhimVaTuyenTrenBanDo()
        if cheDoTrangThaiPhat {
            dongBoToanBoTuDMX275(imLang: true)
            zoomToanCanhTrangThaiPhat()
        }
    }

    private func capNhatNutCheDoTrangThaiPhat() {
        let soCheckIn = dsCheckInPWA.count
        let soSai = BoKiemTraViTriPhatToRoi.locCacCheckInSaiDiem(
            trong: dsCheckInPWA,
            keHoach: keHoachMaTran,
            nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
        ).count
        let mauDoCanhBao = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 0.96)
        if cheDoTrangThaiPhat {
            if soSai > 0 {
                nutCheDoTrangThaiPhat.setTitle("🚨 Check-in (\(soCheckIn) • \(soSai) sai) • Tắt", for: .normal)
                nutCheDoTrangThaiPhat.backgroundColor = mauDoCanhBao
            } else {
                nutCheDoTrangThaiPhat.setTitle("✅ Đang xem Check-in (\(soCheckIn)) • Tắt", for: .normal)
                nutCheDoTrangThaiPhat.backgroundColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.96)
            }
            nutCheDoTrangThaiPhat.setTitleColor(.white, for: .normal)
            nutCheDoTrangThaiPhat.layer.borderColor = UIColor.white.cgColor
        } else {
            if soSai > 0 {
                nutCheDoTrangThaiPhat.setTitle("🚨 Trạng thái phát (\(soCheckIn) • \(soSai) sai)", for: .normal)
                nutCheDoTrangThaiPhat.setTitleColor(.white, for: .normal)
                nutCheDoTrangThaiPhat.backgroundColor = mauDoCanhBao
                nutCheDoTrangThaiPhat.layer.borderColor = UIColor.white.cgColor
            } else {
                let nhanSo = soCheckIn > 0 ? " (\(soCheckIn))" : ""
                nutCheDoTrangThaiPhat.setTitle("📍 Trạng thái phát\(nhanSo)", for: .normal)
                nutCheDoTrangThaiPhat.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
                nutCheDoTrangThaiPhat.backgroundColor = UIColor.white.withAlphaComponent(0.96)
                nutCheDoTrangThaiPhat.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
            }
        }
    }

    private func zoomToanCanhTrangThaiPhat() {
        var tatCaToaDo: [CLLocationCoordinate2D] = []
        for bc in dsCheckInPWA {
            if let c = bc.toaDoHopLe { tatCaToaDo.append(c) }
        }
        for tuyen in (keHoachMaTran?.cacTuyen ?? []) {
            if let locID = tuyenDangLocTrenBanDo, locID != tuyen.id { continue }
            for p in tuyen.toaDoVeBanDo where p.count >= 2 {
                tatCaToaDo.append(CLLocationCoordinate2D(latitude: p[0], longitude: p[1]))
            }
        }
        guard tatCaToaDo.count >= 2 else {
            if let mot = tatCaToaDo.first {
                banDo.setRegion(MKCoordinateRegion(center: mot, latitudinalMeters: 900, longitudinalMeters: 900), animated: true)
            }
            return
        }
        var minLat = Double.greatestFiniteMagnitude
        var maxLat = -Double.greatestFiniteMagnitude
        var minLon = Double.greatestFiniteMagnitude
        var maxLon = -Double.greatestFiniteMagnitude
        for c in tatCaToaDo {
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2.0, longitude: (minLon + maxLon) / 2.0)
        let span = MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.45, 0.008), longitudeDelta: max((maxLon - minLon) * 1.45, 0.008))
        banDo.setRegion(MKCoordinateRegion(center: center, span: span), animated: true)
    }

    private func zoomDenGhimCheckInPWA(_ bc: BanGhiCheckInPWA) {
        cheDoTrangThaiPhat = true
        hienTuyenToRoi = true
        capNhatNutCheDoTrangThaiPhat()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        veLaiGhimVaTuyenTrenBanDo()
        if let c = bc.toaDoHopLe {
            let kq = BoKiemTraViTriPhatToRoi.phanTich(
                banGhi: bc,
                trong: keHoachMaTran,
                nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
            )
            if kq.laSaiViTri, let diemDung = kq.diemGanNhatTrenTuyenPhan,
               let kc = kq.kcDenTuyenPhanMet, kc <= 15000.0 {
                let midLat = (c.latitude + diemDung.latitude) / 2.0
                let midLon = (c.longitude + diemDung.longitude) / 2.0
                let dLat = max(abs(c.latitude - diemDung.latitude) * 1.7, 0.006)
                let dLon = max(abs(c.longitude - diemDung.longitude) * 1.7, 0.006)
                banDo.setRegion(
                    MKCoordinateRegion(
                        center: CLLocationCoordinate2D(latitude: midLat, longitude: midLon),
                        span: MKCoordinateSpan(latitudeDelta: dLat, longitudeDelta: dLon)
                    ),
                    animated: true
                )
            } else {
                banDo.setRegion(MKCoordinateRegion(center: c, latitudinalMeters: 650, longitudinalMeters: 650), animated: true)
            }
        }
        chuyenSangTabBanDoVaCuonDenBanDo()
    }

    private func dongBoToanBoTuDMX275(imLang: Bool) {
        guard !dangDongBoPWA else { return }
        if imLang && !DichVuDongBo.dungChung.choDungWeb {
            capNhatTrangThaiQuyenChotTuyen()
            return
        }
        dangDongBoPWA = true
        if !imLang {
            nutDongBoDMX275.isEnabled = false
            nutDongBoDMX275.setTitle("⏳ Đang tải", for: .normal)
            nutDongBoNhanhBanDo.isEnabled = false
            nutDongBoNhanhBanDo.alpha = 0.55
            vongQuayDMX275.startAnimating()
        }
        BoDongBoCheckInPWA.dungChung.dongBoToanBoTuDMX275 { [weak self] res in
            guard let self else { return }
            self.dangDongBoPWA = false
            self.nutDongBoDMX275.isEnabled = true
            self.nutDongBoDMX275.setTitle("🔄 Đồng bộ", for: .normal)
            self.nutDongBoNhanhBanDo.isEnabled = true
            self.nutDongBoNhanhBanDo.alpha = 1.0
            self.vongQuayDMX275.stopAnimating()

            switch res {
            case .success(let kq):
                self.dsCheckInPWA = kq.dsCheckIn
                if let urlW = kq.webUrl, !urlW.isEmpty {
                    self.webUrlCaNhan = urlW
                }
                if let tenChot = kq.nguoiChotTuyen, !tenChot.isEmpty {
                    self.nguoiChotTuyenHienTai = tenChot
                }
                self.soBanNhapChoDuyet = kq.soBanNhapChoDuyet
                if let khWeb = kq.keHoachTrenWeb {
                    self.keHoachChinhThucTuWeb = khWeb
                }
                if let tenCapNhat = kq.nguoiCapNhatTrenWeb, !tenCapNhat.isEmpty {
                    self.nguoiCapNhatWebGanNhat = tenCapNhat
                }

                // Luôn ghi đè danh sách PG & NV theo đúng cụm Web riêng hiện tại (xóa sạch dữ liệu cũ nếu cụm mới chưa có PG/NV)
                let prevPGId = self.khoiLichPG?.id
                self.danhSachKhoiPG = kq.dsKhoiPG
                KhoMaTranPhatToRoi.dungChung.luuDanhSachKhoiPG(kq.dsKhoiPG)
                let pgChon = kq.dsKhoiPG.first(where: { $0.id == prevPGId }) ?? kq.khoiPGMacDinh
                self.khoiLichPG = pgChon
                KhoMaTranPhatToRoi.dungChung.luuKhoiPG(pgChon)

                self.danhSachKhoiNV = kq.dsKhoiNV
                KhoMaTranPhatToRoi.dungChung.luuDanhSachKhoiNV(kq.dsKhoiNV)
                let pgKey = (self.khoiLichPG?.id ?? "").replacingOccurrences(of: "cf_pg_", with: "")
                let nvChon = kq.dsKhoiNV.first(where: { !pgKey.isEmpty && $0.id == "cf_nv_\(pgKey)" }) ?? kq.khoiNVMacDinh
                self.khoiLichNV = nvChon
                KhoMaTranPhatToRoi.dungChung.luuKhoiNV(nvChon)

                // Nếu máy chưa có kế hoạch chia tuyến và web DMX275 đã có bản chính thức -> tự nạp về máy!
                if self.keHoachMaTran == nil && self.banNhapDangXemThu == nil, let khWeb = kq.keHoachTrenWeb {
                    self.keHoachMaTran = khWeb
                    KhoMaTranPhatToRoi.dungChung.luuKeHoach(khWeb)
                }

                // Tự động đánh dấu hoàn thành những buổi đã có PG/NV check-in ĐÚNG ĐIỂM trên cổng DMX275
                if self.banNhapDangXemThu == nil, var kh = self.keHoachMaTran {
                    var coDoi = false
                    for i in 0..<kh.cacO.count {
                        if !kh.cacO[i].daPhat {
                            let khop = BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(
                                o: kh.cacO[i],
                                keHoach: kh,
                                trong: kq.dsCheckIn,
                                nguongMet: self.cauHinhPhanTuyen.nguongKiemSoatMet
                            )
                            if khop.contains(where: { !$0.ketQua.laSaiViTri }) {
                                kh.cacO[i].daPhat = true
                                coDoi = true
                            }
                        }
                    }
                    if coDoi {
                        self.keHoachMaTran = kh
                        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
                    }
                } else if !imLang && self.keHoachMaTran == nil && (self.khoiLichPG != nil || self.khoiLichNV != nil) {
                    self.bamTaoMaTranXoayVong()
                }

                // Chỉ tài khoản được cấp Web vệ tinh mới đẩy tuyến lên cụm Web riêng của mình
                if !imLang && self.keHoachMaTran != nil && DichVuDongBo.dungChung.choDungWeb && self.banNhapDangXemThu == nil {
                    self.dongBoLichLenDMX275Nen(hienKetQua: false)
                }

                self.capNhatNutCheDoTrangThaiPhat()
                self.capNhatGiaoDienMaTran()
                self.capNhatTrangThaiQuyenChotTuyen()

                if !imLang {
                    let soPG = self.khoiLichPG?.danhSachNguoi.count ?? 0
                    let soNV = self.khoiLichNV?.danhSachNguoi.count ?? 0
                    let soCI = kq.dsCheckIn.count
                    let dsSai = BoKiemTraViTriPhatToRoi.locCacCheckInSaiDiem(
                        trong: kq.dsCheckIn,
                        keHoach: self.keHoachMaTran,
                        nguongMet: self.cauHinhPhanTuyen.nguongKiemSoatMet
                    )
                    var dong: [String] = [
                        "• Cụm Web riêng: \(DichVuDongBo.dungChung.maCumWebVeTinh.uppercased())",
                        "• PG: \(soPG) người (\(self.khoiLichPG?.tenTuan ?? "Chưa có lịch"))",
                        "• Nhân viên: \(soNV) người (\(self.khoiLichNV?.tenTuan ?? "Chưa có lịch"))",
                        "• Check-in (R2): \(soCI) lượt từ cổng Web riêng"
                    ]
                    if !dsSai.isEmpty {
                        let mauTen = dsSai.prefix(3).map { "\($0.banGhi.tenSachKhongNgoac) (\($0.ketQua.nhanGhimNgan))" }.joined(separator: ", ")
                        dong.append("• 🚨 Cảnh báo: \(dsSai.count) lượt phát sai tuyến/lệch điểm (\(mauTen))")
                    }
                    if soPG == 0 || soNV == 0 {
                        dong.append("\n💡 Bấm “👥 PG/NV & Web” để thêm bộ PG, danh sách/lịch Nhân viên và tài khoản Web riêng cho siêu thị của bạn.")
                    } else {
                        dong.append("\nBấm “⚡ Phân lịch xoay vòng” nếu muốn chia lại ma trận theo lịch mới nhất.")
                    }
                    self.hienThongBao(tieuDe: "☁️ Đã đồng bộ Web riêng", noiDung: dong.joined(separator: "\n"))
                }
            case .failure(let loi):
                if !imLang {
                    self.hienThongBao(tieuDe: "Chưa đồng bộ được DMX275", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    private func dongBoLichLenDMX275Nen(hienKetQua: Bool = false) {
        if banNhapDangXemThu != nil {
            if hienKetQua {
                hienThongBao(
                    tieuDe: "Đang xem thử bản nháp",
                    noiDung: "Hãy bấm “✅ Duyệt & Áp dụng” trên thanh xem thử để phát hành bản nháp này, hoặc “✖️ Thoát xem thử” để quay về tuyến của bạn."
                )
            }
            return
        }
        guard let kh = keHoachMaTran, !kh.cacTuyen.isEmpty else { return }

        // Chỉ tài khoản đã được Admin cấp quyền Web vệ tinh mới đẩy lên cụm Web riêng
        guard DichVuDongBo.dungChung.choDungWeb else {
            nhanTrangThaiDongBo.text = "🔒 Chưa bật Web vệ tinh — tuyến chỉ lưu nội bộ trên máy"
            if hienKetQua {
                hienThongBao(
                    tieuDe: "🔒 Chưa cấp quyền Web vệ tinh",
                    noiDung: "Tài khoản \"\(DichVuDongBo.dungChung.tenDangNhap)\" chưa được Admin bật quyền dùng Web vệ tinh riêng. Hãy liên hệ Admin bật quyền 🌐 Web vệ tinh trong mục Quản trị tài khoản."
                )
            }
            return
        }

        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        BoDongBoCheckInPWA.dungChung.dongBoLichPhanTuyenLenDMX275(keHoach: kh, tamToaDo: dau) { [weak self] res in
            guard let self else { return }
            switch res {
            case .success(let msg):
                self.keHoachChinhThucTuWeb = kh
                self.capNhatTrangThaiQuyenChotTuyen()
                let df = DateFormatter()
                df.locale = Locale(identifier: "vi_VN")
                df.dateFormat = "HH:mm"
                let gio = df.string(from: Date())
                self.nhanTrangThaiDongBo.text = "☁️ Đã chốt & đẩy \(kh.cacTuyen.count) tuyến lên web DMX275 (\(gio))"
                if hienKetQua {
                    self.hienThongBao(tieuDe: "🚀 Đã chốt tuyến lên DMX275", noiDung: msg + "\n\nPG/NV mở cổng DMX275 mục Check-in sẽ thấy đúng \(kh.cacTuyen.count) tuyến này.")
                }
            case .failure(let loi):
                if hienKetQua {
                    self.hienThongBao(tieuDe: "Chưa đẩy được lên DMX275", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    @objc private func bamPhongToBanDo() {
        dangPhongToBanDo.toggle()
        rangBuocChieuCaoBanDo?.constant = dangPhongToBanDo ? 540 : 380
        nutPhongToBanDo.setTitle(dangPhongToBanDo ? "⤡ Thu gọn" : "⤢ Rộng", for: .normal)
        UIView.animate(withDuration: 0.22) {
            self.view.layoutIfNeeded()
        }
    }

    @objc private func xuLyChamGiuBanDo(_ gesture: UILongPressGestureRecognizer) {
        guard !dangChinhSuaTuyen else { return }
        guard gesture.state == .began else { return }
        let diem = gesture.location(in: banDo)
        let toaDo = banDo.convert(diem, toCoordinateFrom: banDo)
        tamQuet = toaDo
        tenTamQuet = String(format: "Điểm chọn (%.4f, %.4f)", toaDo.latitude, toaDo.longitude)
        luuTrangThaiTamVaBanKinh()

        // Nếu đang có danh sách siêu thị đã lưu, hỏi nhanh có muốn thêm thẳng điểm vừa chạm vào danh sách hay chỉ dời ghim
        if dsSieuThiDaLuu.contains(where: { $0.dangChon }) {
            hienMenuChon(
                tieuDe: "Đã chọn vị trí trên bản đồ",
                thongDiep: "Bạn muốn thêm vị trí này vào danh sách siêu thị đang quét hay chỉ đặt làm 1 tâm duy nhất?",
                cacMuc: [
                    MucChonDMX(tieuDe: "＋ Thêm vào danh sách siêu thị") { [weak self] in
                        self?.bamLuuViTriSieuThi()
                    },
                    MucChonDMX(tieuDe: "📍 Chỉ quét 1 tâm tại điểm này") { [weak self] in
                        guard let self = self else { return }
                        for i in 0..<self.dsSieuThiDaLuu.count { self.dsSieuThiDaLuu[i].dangChon = false }
                        KhoDiaDiemSieuThi.dungChung.luuDanhSach(self.dsSieuThiDaLuu)
                        self.dungLaiThanhSieuThiDaLuu()
                        self.capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
                        self.nhanTrangThaiQuet.text = "Đã dời tâm quét tới vị trí mới. Bấm \"Quét khu vực\" để quét."
                    },
                    MucChonDMX(tieuDe: "Huỷ", kieu: .huy)
                ]
            )
        } else {
            capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
            nhanTrangThaiQuet.text = "Đã đặt ghim tại vị trí mới. Bấm \"＋ Lưu siêu thị\" để lưu hoặc bấm \"Quét khu vực\"."
        }
    }

    @objc private func bamLayViTriHienTai() {
        view.endEditing(true)
        let status = quanLyViTri.authorizationStatus
        switch status {
        case .notDetermined:
            quanLyViTri.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            nhanTrangThaiQuet.text = "Đang lấy vị trí GPS hiện tại..."
            quanLyViTri.requestLocation()
        case .denied, .restricted:
            hienThongBao(
                tieuDe: "Chưa bật quyền Vị trí",
                noiDung: "Vui lòng vào Cài đặt iPhone > V2 ĐMX > Vị trí để cho phép định vị GPS, hoặc nhập địa chỉ / chạm giữ trực tiếp trên bản đồ."
            )
        @unknown default:
            break
        }
    }

    @objc private func anDanhSachKetQuaTimDiaChi() {
        dsGoiYTimKiem = []
        dsKetQuaTimDiaChi = []
        nganKetQuaTimDiaChi.arrangedSubviews.forEach {
            nganKetQuaTimDiaChi.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        khungKetQuaTimDiaChi.isHidden = true
    }

    @objc private func tuKhoaTimDiaChiThayDoi() {
        let tuKhoa = (oTimDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard tuKhoa.count >= 2 else {
            anDanhSachKetQuaTimDiaChi()
            return
        }
        if let toaDoTrucTiep = BoPhanTichLinkGoogleMaps.trichToaDoTrucTiep(tu: tuKhoa) {
            hienDanhSachToaDoTrucTiep(toaDoTrucTiep, nguonText: tuKhoa)
            return
        }
        boGoiYDiaChi.region = MKCoordinateRegion(center: tamQuet, latitudinalMeters: 150000, longitudinalMeters: 150000)
        boGoiYDiaChi.queryFragment = tuKhoa
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let tuKhoa = (oTimDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard tuKhoa.count >= 2 else {
            anDanhSachKetQuaTimDiaChi()
            return
        }
        let goiY = Array(completer.results.prefix(7))
        guard !goiY.isEmpty else {
            if dsKetQuaTimDiaChi.isEmpty {
                khungKetQuaTimDiaChi.isHidden = true
            }
            return
        }
        dsKetQuaTimDiaChi = []
        dsGoiYTimKiem = goiY
        dungDanhSachGoiYTimDiaChi()
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        // Không làm phiền người dùng khi đang gõ; người dùng vẫn có thể bấm nút "Tìm"
    }

    private func hienDanhSachToaDoTrucTiep(_ toaDo: CLLocationCoordinate2D, nguonText: String) {
        dsGoiYTimKiem = []
        dsKetQuaTimDiaChi = []
        nganKetQuaTimDiaChi.arrangedSubviews.forEach {
            nganKetQuaTimDiaChi.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        nhanTieuDeKetQuaTim.text = "📍 Tọa độ trích xuất — chạm để bắt đầu quét:"
        let ten = String(format: "Vị trí (%.5f, %.5f)", toaDo.latitude, toaDo.longitude)
        let dong = taoDongKetQuaTimDiaChi(tieuDe: ten, diaChi: nguonText) { [weak self] in
            self?.apDungDiaDiemDaChonVaQuet(ten: ten, toaDo: toaDo)
        }
        nganKetQuaTimDiaChi.addArrangedSubview(dong)
        khungKetQuaTimDiaChi.isHidden = false
    }

    private func dungDanhSachGoiYTimDiaChi() {
        nganKetQuaTimDiaChi.arrangedSubviews.forEach {
            nganKetQuaTimDiaChi.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        nhanTieuDeKetQuaTim.text = "📍 Gợi ý địa điểm (\(dsGoiYTimKiem.count)) — chạm chọn để quét:"
        for item in dsGoiYTimKiem {
            let dong = taoDongKetQuaTimDiaChi(tieuDe: item.title, diaChi: item.subtitle) { [weak self] in
                self?.chonDiaDiemTuGoiY(item)
            }
            nganKetQuaTimDiaChi.addArrangedSubview(dong)
        }
        khungKetQuaTimDiaChi.isHidden = dsGoiYTimKiem.isEmpty
    }

    private func dungDanhSachKetQuaMapItems(tuKhoa: String) {
        nganKetQuaTimDiaChi.arrangedSubviews.forEach {
            nganKetQuaTimDiaChi.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        nhanTieuDeKetQuaTim.text = "📍 Kết quả cho “\(tuKhoa)” (\(dsKetQuaTimDiaChi.count)) — chạm chọn để quét:"
        for item in dsKetQuaTimDiaChi {
            let ten = item.name?.trimmingCharacters(in: .whitespacesAndNewlines)
            let tieuDe = (ten?.isEmpty == false) ? ten! : (item.placemark.title ?? tuKhoa)
            let diaChi = diaChiDayDu(tu: item.placemark)
            let dong = taoDongKetQuaTimDiaChi(tieuDe: tieuDe, diaChi: diaChi) { [weak self] in
                self?.apDungDiaDiemDaChonVaQuet(ten: tieuDe, toaDo: item.placemark.coordinate)
            }
            nganKetQuaTimDiaChi.addArrangedSubview(dong)
        }
        khungKetQuaTimDiaChi.isHidden = dsKetQuaTimDiaChi.isEmpty
    }

    private func diaChiDayDu(tu pm: MKPlacemark) -> String {
        if let title = pm.title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title
        }
        let phan = [pm.subThoroughfare, pm.thoroughfare, pm.subLocality, pm.locality, pm.administrativeArea]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return phan.joined(separator: ", ")
    }

    private func taoDongKetQuaTimDiaChi(tieuDe: String, diaChi: String, khiChon: @escaping () -> Void) -> UIControl {
        let dong = UIControl()
        dong.backgroundColor = BangMauBCTD.nenThe
        dong.layer.cornerRadius = 8
        dong.layer.borderWidth = 1
        dong.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let lbTen = UILabel()
        lbTen.text = "📍 \(tieuDe)"
        lbTen.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbTen.textColor = BangMauBCTD.chuChinh
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        lbTen.isUserInteractionEnabled = false

        let cotText = UIStackView(arrangedSubviews: [lbTen])
        cotText.axis = .vertical
        cotText.spacing = 2
        cotText.isUserInteractionEnabled = false

        let dcSach = diaChi.trimmingCharacters(in: .whitespacesAndNewlines)
        if !dcSach.isEmpty && dcSach != tieuDe {
            let lbDC = UILabel()
            lbDC.text = dcSach
            lbDC.font = .systemFont(ofSize: 11, weight: .medium)
            lbDC.textColor = BangMauBCTD.chuPhu
            lbDC.numberOfLines = 2
            lbDC.lineBreakMode = .byTruncatingTail
            lbDC.isUserInteractionEnabled = false
            cotText.addArrangedSubview(lbDC)
        }

        let nhanChon = UILabel()
        nhanChon.text = "Chọn ›"
        nhanChon.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nhanChon.textColor = BangMauBCTD.xanhChuDaoDam
        nhanChon.setContentHuggingPriority(.required, for: .horizontal)
        nhanChon.setContentCompressionResistancePriority(.required, for: .horizontal)
        nhanChon.isUserInteractionEnabled = false

        let hang = UIStackView(arrangedSubviews: [cotText, nhanChon])
        hang.axis = .horizontal
        hang.spacing = 8
        hang.alignment = .center
        hang.isUserInteractionEnabled = false
        hang.translatesAutoresizingMaskIntoConstraints = false
        dong.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 7),
            hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 9),
            hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -9),
            hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -7)
        ])

        dong.addAction(UIAction { _ in khiChon() }, for: .touchUpInside)
        return dong
    }

    private func chonDiaDiemTuGoiY(_ goiY: MKLocalSearchCompletion) {
        view.endEditing(true)
        nhanTrangThaiQuet.text = "Đang lấy tọa độ “\(goiY.title)”..."
        let req = MKLocalSearch.Request(completion: goiY)
        MKLocalSearch(request: req).start { [weak self] resp, err in
            DispatchQueue.main.async {
                guard let self else { return }
                if let item = resp?.mapItems.first {
                    let ten = item.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                    let tenChuan = (ten?.isEmpty == false) ? ten! : goiY.title
                    self.apDungDiaDiemDaChonVaQuet(ten: tenChuan, toaDo: item.placemark.coordinate)
                } else {
                    self.nhanTrangThaiQuet.text = "Không lấy được tọa độ cho “\(goiY.title)” (\(err?.localizedDescription ?? "thử chọn kết quả khác"))."
                }
            }
        }
    }

    private func apDungDiaDiemDaChonVaQuet(ten: String, toaDo: CLLocationCoordinate2D) {
        view.endEditing(true)
        anDanhSachKetQuaTimDiaChi()

        // Bỏ chọn các siêu thị đã lưu trước đó để chắc chắn quét đúng địa điểm vừa chọn
        var coBoChon = false
        for i in 0..<dsSieuThiDaLuu.count {
            if dsSieuThiDaLuu[i].dangChon {
                dsSieuThiDaLuu[i].dangChon = false
                coBoChon = true
            }
        }
        if coBoChon {
            KhoDiaDiemSieuThi.dungChung.luuDanhSach(dsSieuThiDaLuu)
            dungLaiThanhSieuThiDaLuu()
        }

        tamQuet = toaDo
        tenTamQuet = ten
        oTimDiaChi.text = ten
        luuTrangThaiTamVaBanKinh()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
        capNhatThanhTomTatBanDo()
        nhanTrangThaiQuet.text = "Đã chọn “\(ten)” — đang bắt đầu quét khu vực..."
        bamQuetKhuVuc()
    }

    @objc private func bamTimDiaChi() {
        view.endEditing(true)
        let tuKhoa = (oTimDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tuKhoa.isEmpty else {
            anDanhSachKetQuaTimDiaChi()
            return
        }

        if let toaDoTrucTiep = BoPhanTichLinkGoogleMaps.trichToaDoTrucTiep(tu: tuKhoa) {
            hienDanhSachToaDoTrucTiep(toaDoTrucTiep, nguonText: tuKhoa)
            nhanTrangThaiQuet.text = "Đã nhận diện tọa độ. Chạm vào dòng kết quả bên trên để bắt đầu quét."
            return
        }

        nhanTrangThaiQuet.text = "Đang tìm danh sách địa điểm cho “\(tuKhoa)”..."
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = tuKhoa
        req.region = MKCoordinateRegion(center: tamQuet, latitudinalMeters: 150000, longitudinalMeters: 150000)
        MKLocalSearch(request: req).start { [weak self] resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let items = Array((resp?.mapItems ?? []).prefix(8))
                if !items.isEmpty {
                    self.dsGoiYTimKiem = []
                    self.dsKetQuaTimDiaChi = items
                    self.dungDanhSachKetQuaMapItems(tuKhoa: tuKhoa)
                    self.nhanTrangThaiQuet.text = "Tìm thấy \(items.count) địa điểm cho “\(tuKhoa)”. Hãy chạm chọn 1 địa điểm để bắt đầu quét!"
                } else {
                    self.anDanhSachKetQuaTimDiaChi()
                    self.nhanTrangThaiQuet.text = "Không tìm thấy “\(tuKhoa)”. Thử nhập tên đường kèm quận/tỉnh rõ hơn (\(err?.localizedDescription ?? "không có kết quả"))."
                }
            }
        }
    }

    @objc private func bamQuetKhuVuc() {
        view.endEditing(true)
        guard !dangQuet else { return }

        if dangChinhSuaTuyen {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
        }

        if daChinhSuaTuyenThuCong, let kh = keHoachMaTran, !kh.cacTuyen.isEmpty {
            let ac = UIAlertController(
                title: "Tạo lại tuyến phát tờ rơi gợi ý?",
                message: "Bạn đang có \(kh.cacTuyen.count) tuyến đã chỉnh sửa thủ công. Quét tạo tuyến gợi ý mới sẽ thay thế các tuyến hiện tại.",
                preferredStyle: .alert
            )
            ac.addAction(UIAlertAction(title: "Giữ tuyến hiện tại", style: .cancel))
            ac.addAction(UIAlertAction(title: "Tạo tuyến gợi ý mới", style: .destructive) { [weak self] _ in
                guard let self else { return }
                self.datCoDaChinhTuyenThuCong(false)
                self.thucHienQuetTaoTuyenGoiY()
            })
            present(ac, animated: true)
            return
        }

        thucHienQuetTaoTuyenGoiY()
    }

    private func thucHienQuetTaoTuyenGoiY() {
        let soNhap = Double((oNhapBanKinh.text ?? "").filter { $0.isNumber }) ?? banKinhMet
        guard soNhap >= 100 && soNhap <= 20000 else {
            hienThongBao(tieuDe: "Bán kính chưa hợp lệ", noiDung: "Vui lòng nhập bán kính từ 100 mét đến 20.000 mét (20 km).")
            return
        }

        banKinhMet = soNhap
        oNhapBanKinh.text = "\(Int(banKinhMet))"
        capNhatNutBanKinhNhanh()
        luuTrangThaiTamVaBanKinh()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)

        let cacTamInfo = danhSachTamDangChonDeQuet()
        let cacTamToaDo = cacTamInfo.map { $0.toaDo }
        let diemXuatPhat = cacTamToaDo.first ?? tamQuet

        dangQuet = true
        nutQuetKhuVuc.isEnabled = false
        nutQuetKhuVuc.alpha = 0.65
        vongQuayQuet.startAnimating()
        nhanTrangThaiQuet.text = "Đang tìm điểm dừng & tạo tuyến phát tờ rơi gợi ý trong bán kính \(Int(banKinhMet)) m..."

        DichVuQuetKhuVuc.dungChung.quetNhieuTam(
            cacTam: cacTamToaDo,
            banKinhMet: banKinhMet,
            capNhatTrangThai: { [weak self] _ in
                self?.nhanTrangThaiQuet.text = "Đang tính toán lộ trình phát tờ rơi quanh siêu thị..."
            },
            hoanThanh: { [weak self] dsKetQua, nguon in
                guard let self = self else { return }
                self.tatCaDiaDiem = dsKetQua
                self.nguonQuetGanNhat = nguon
                let df = DateFormatter()
                df.locale = Locale(identifier: "vi_VN")
                df.dateFormat = "HH:mm dd/MM/yyyy"
                self.thoiGianQuetGanNhat = df.string(from: Date())
                self.capNhatThongKeKPI()

                if dsKetQua.isEmpty {
                    self.ketQuaTuyen = nil
                    self.ketThucQuet(thongBao: "Chưa tự động tạo được tuyến gợi ý trong \(Int(self.banKinhMet)) m. Bạn có thể bấm \"✏️ Chỉnh tuyến\" để tự chấm tuyến trên bản đồ!")
                    return
                }

                let bkPhat = self.cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: self.banKinhMet)
                let tenXuatPhat = self.tenXuatPhatHienTai()
                self.nhanTrangThaiQuet.text = "Đang tối ưu & bám sát đường đi thực tế cho tuyến phát tờ rơi (bán kính \(Int(bkPhat))m)..."
                BoToiUuTuyenPhatToRoi.dungChung.tinhTuyenHieuQuaNhat(
                    tam: diemXuatPhat,
                    tenDiemXuatPhat: tenXuatPhat,
                    danhSach: dsKetQua,
                    banKinhMet: bkPhat
                ) { [weak self] tuyen in
                    guard let self = self else { return }
                    self.ketQuaTuyen = tuyen
                    let nhanTam = cacTamInfo.count > 1 ? "\(cacTamInfo.count) siêu thị, bán kính \(Int(self.banKinhMet))m" : "bán kính \(Int(self.banKinhMet))m"
                    self.ketThucQuet(
                        thongBao: "✅ Đã tạo tuyến phát tờ rơi gợi ý lúc \(self.thoiGianQuetGanNhat) (\(nhanTam)). Bấm \"✏️ Chỉnh tuyến\" để tùy chỉnh thêm/dời/xóa điểm."
                    )
                }
            }
        )
    }

    private func luuKetQuaQuetVaoBoNho(thongBao: String) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let banLuu = KetQuaQuetKhuVucLuu(
            tatCaDiaDiem: tatCaDiaDiem,
            banKinhQuetMet: banKinhMet,
            tenTamQuet: tenXuatPhatHienTai(),
            tamLat: dau.latitude,
            tamLon: dau.longitude,
            nguonQuet: nguonQuetGanNhat,
            thoiGianQuet: thoiGianQuetGanNhat,
            thongBaoTrangThai: thongBao,
            ketQuaTuyen: ketQuaTuyen?.sangBanLuu()
        )
        thongBaoQuetLuu = thongBao
        KhoKetQuaQuetKhuVuc.dungChung.luuKetQua(banLuu)
    }

    private func ketThucQuet(thongBao: String) {
        dangQuet = false
        nutQuetKhuVuc.isEnabled = true
        nutQuetKhuVuc.alpha = 1.0
        vongQuayQuet.stopAnimating()
        nhanTrangThaiQuet.text = thongBao
        luuKetQuaQuetVaoBoNho(thongBao: thongBao)
        veLaiGhimVaTuyenTrenBanDo()
        capNhatKhungTuyenPhatToRoi()
        if !tatCaDiaDiem.isEmpty {
            taoMaTranXoayVong(buocTaoLaiTuyenTuDong: true)
        }
        capNhatThanhTomTatBanDo()
    }

    private func capNhatThongKeKPI() {
        let soDT = tatCaDiaDiem.filter { $0.loai == .doiThu }.count
        let soMWG = tatCaDiaDiem.filter { $0.loai == .heThongMWG }.count
        let soTH = tatCaDiaDiem.filter { $0.loai == .truongHoc }.count
        let soCho = tatCaDiaDiem.filter { $0.loai == .cho }.count
        let soKhac = tatCaDiaDiem.filter { $0.loai == .khac }.count

        nhanSoTatCa.text = "\(tatCaDiaDiem.count)"
        nhanSoDoiThu.text = "\(soDT)"
        nhanSoMWG.text = "\(soMWG)"
        nhanSoTruongHoc.text = "\(soTH)"
        nhanSoCho.text = "\(soCho)"
        nhanSoKhac.text = "\(soKhac)"
    }

    private func capNhatKhungTuyenPhatToRoi() {
        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        let coTuyenDon = (ketQuaTuyen != nil && !(ketQuaTuyen?.cacDiemDung.isEmpty ?? true))

        guard !cacTuyen.isEmpty || coTuyenDon else {
            khungTuyenToRoi.isHidden = true
            capNhatThanhTomTatBanDo()
            return
        }

        khungTuyenToRoi.isHidden = false
        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        nhanKhungGioVang.text = "  ⏰ Giờ vàng phát tờ rơi: Sáng 06:30–09:00 • Chiều 16:00–18:00"

        if !cacTuyen.isEmpty {
            if let locID = tuyenDangLocTrenBanDo,
               let tuyenChon = cacTuyen.first(where: { $0.id == locID }) {
                let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyenChon.tongQuangDuongMet)
                let xm = BoDanDuongTuyenThucTe.dinhDangPhut(tuyenChon.thoiGianXeMayPhut)
                let db = BoDanDuongTuyenThucTe.dinhDangPhut(tuyenChon.thoiGianDiBoPhut)
                let dsQua = tuyenChon.cacDiemMucTieu.isEmpty
                    ? "Chưa có điểm dừng — bấm “✏️ Chỉnh tuyến” rồi chạm bản đồ để thêm"
                    : tuyenChon.cacDiemMucTieu.prefix(4).map { $0.ten }.joined(separator: " → ") + (tuyenChon.cacDiemMucTieu.count > 4 ? " (+\(tuyenChon.cacDiemMucTieu.count - 4))" : "")

                nhanTieuDeKhungTuyen.text = "🛣️ \(tuyenChon.ten.uppercased()) • \(km) • 🛵 ~\(xm) • 🚶 ~\(db)"
                nhanTieuDeKhungTuyen.textColor = tuyenChon.mauTuyen
                khungTuyenToRoi.layer.borderColor = tuyenChon.mauTuyen.withAlphaComponent(0.7).cgColor
                nhanTomTatTuyen.text = "📍 \(tuyenChon.cacDiemMucTieu.count) điểm: \(dsQua)"
                nutChinhSuaTuyenTrongKhung.setTitle("✏️ Sửa \(tuyenChon.ten)", for: .normal)
                nutChiDanTuyenToiUu.setTitle("🧭 Chỉ dẫn rẽ", for: .normal)
                nutChiDanTuyenToiUu.backgroundColor = tuyenChon.mauTuyen
                nutMoGoogleMapsTuyen.setTitle("🗺️ GG Maps", for: .normal)
            } else {
                nhanTieuDeKhungTuyen.text = "🛣️ \(cacTuyen.count) TUYẾN PHÁT TỜ RƠI • Bán kính \(BoDanDuongTuyenThucTe.dinhDangKhoangCach(bkPhat))"
                nhanTieuDeKhungTuyen.textColor = BangMauBCTD.xanhDatChu
                khungTuyenToRoi.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.45).cgColor
                nhanTomTatTuyen.text = "👆 Chạm 1 chip tuyến ở trên (\(cacTuyen.map { "T\($0.soThuTu)" }.joined(separator: ", "))) để xem chi tiết, chỉ dẫn đường đi hoặc chỉnh điểm dừng."
                nutChinhSuaTuyenTrongKhung.setTitle("✏️ Chỉnh / Thêm tuyến", for: .normal)
                nutChiDanTuyenToiUu.setTitle("🧭 Chỉ dẫn rẽ", for: .normal)
                nutChiDanTuyenToiUu.backgroundColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.78)
                nutMoGoogleMapsTuyen.setTitle("🗺️ GG Maps", for: .normal)
            }
        } else if let tuyen = ketQuaTuyen {
            let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)
            let xm = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianXeMayPhut)
            let db = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianDiBoPhut)
            nhanTieuDeKhungTuyen.text = "🛣️ TUYẾN GỢI Ý • \(km) • 🛵 ~\(xm) • 🚶 ~\(db)"
            nhanTieuDeKhungTuyen.textColor = BangMauBCTD.xanhDatChu
            nhanTomTatTuyen.text = "📍 Đi qua \(tuyen.cacDiemDung.count) điểm dừng quanh \(tenXuatPhatHienTai())"
            nutChinhSuaTuyenTrongKhung.setTitle("✏️ Chỉnh tuyến", for: .normal)
            nutChiDanTuyenToiUu.setTitle("🧭 Chỉ dẫn rẽ", for: .normal)
            nutChiDanTuyenToiUu.backgroundColor = BangMauBCTD.xanhChuDao
            nutMoGoogleMapsTuyen.setTitle("🗺️ GG Maps", for: .normal)
        }
        capNhatThanhTomTatBanDo()
    }

    @objc private func bamChonTuyenTrongKhungChiDan(_ sender: UIButton) {
        guard let id = sender.accessibilityIdentifier else { return }
        if dangChinhSuaTuyen && tuyenDangChinhId != id {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
        }
        tuyenDangLocTrenBanDo = (tuyenDangLocTrenBanDo == id) ? nil : id
        hienTuyenToRoi = true
        dungLaiThanhChuThichTuyen()
        capNhatKhungChiTietTuyenDangChon()
        capNhatKhungTuyenPhatToRoi()
        veLaiGhimVaTuyenTrenBanDo()
        if let loc = tuyenDangLocTrenBanDo {
            zoomVaoTuyen(id: loc)
        }
    }

    @objc private func bamTheKPI(_ sender: UIControl) {
        let loc = BoLocPopupKhuVuc(rawValue: sender.tag) ?? .tatCa
        moPopupChiTietKhuVuc(boLocMacDinh: loc)
    }

    private func moPopupChiTietKhuVuc(boLocMacDinh: BoLocPopupKhuVuc) {
        guard !tatCaDiaDiem.isEmpty else {
            hienThongBao(
                tieuDe: "Chưa có dữ liệu quét khu vực",
                noiDung: "Hãy nhập bán kính rồi bấm “🔍 Quét khu vực”. Dữ liệu sau khi quét sẽ được lưu giữ cố định cho những lần mở app tiếp theo."
            )
            return
        }
        let tg = thoiGianQuetGanNhat.isEmpty ? "Mới nhất" : thoiGianQuetGanNhat
        let vc = HopChiTietKhuVucQuetViewController(
            tatCaDiaDiem: tatCaDiaDiem,
            tenTamQuet: tenXuatPhatHienTai(),
            banKinhMet: banKinhMet,
            thoiGianQuet: tg,
            boLocMacDinh: boLocMacDinh,
            khiChonDiaDiem: { [weak self] diem in
                self?.focusDiaDiemTrenBanDo(diem)
            },
            khiMoGoogleMaps: { [weak self] diem in
                self?.moGoogleMapsDanDuong(den: diem.toaDo)
            },
            khiThayDoiLoaiTruDoiThu: { [weak self] in
                self?.apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: [])
            },
            khiMoQuanLyLocDoiThu: { [weak self] in
                self?.bamQuanLyLocDoiThu()
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    private func focusDiaDiemTrenBanDo(_ diem: DiaDiemQuet) {
        let region = MKCoordinateRegion(center: diem.toaDo, latitudinalMeters: 650, longitudinalMeters: 650)
        banDo.setRegion(region, animated: true)

        if let ann = banDo.annotations.compactMap({ $0 as? GhimDiaDiemAnnotation }).first(where: { $0.diaDiem.id == diem.id }) {
            banDo.selectAnnotation(ann, animated: true)
        }
        chuyenSangTabBanDoVaCuonDenBanDo()
    }

    @objc private func bamChonDongDiaDiem(_ sender: UIControl) {
        guard let id = sender.accessibilityIdentifier,
              let diem = tatCaDiaDiem.first(where: { $0.id == id }) else { return }
        focusDiaDiemTrenBanDo(diem)
    }

    private func moGoogleMapsDanDuong(den: CLLocationCoordinate2D) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let origin = "\(dau.latitude),\(dau.longitude)"
        let dest = "\(den.latitude),\(den.longitude)"
        let webStr = "https://www.google.com/maps/dir/?api=1&origin=\(origin)&destination=\(dest)&travelmode=driving"
        if let url = URL(string: webStr) {
            UIApplication.shared.open(url)
        }
    }

    private func moGoogleMapsChoTuyen(_ tuyen: TuyenPhatToRoiMaTran) {
        guard !tuyen.cacDiemMucTieu.isEmpty else { return }
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let origin = "\(dau.latitude),\(dau.longitude)"
        let ds = tuyen.cacDiemMucTieu
        guard let diemCuoi = ds.last else { return }
        let dest = "\(diemCuoi.viDo),\(diemCuoi.kinhDo)"
        let trungGian = Array(ds.dropLast().prefix(9))
        var urlStr = "https://www.google.com/maps/dir/?api=1&origin=\(origin)&destination=\(dest)&travelmode=driving"
        if !trungGian.isEmpty {
            let wp = trungGian.map { "\($0.viDo),\($0.kinhDo)" }.joined(separator: "|")
            if let encodedWP = wp.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                urlStr += "&waypoints=\(encodedWP)"
            }
        }
        if let url = URL(string: urlStr) {
            UIApplication.shared.open(url)
        }
    }

    @objc private func bamXemChiDanTuyenToiUu() {
        let tatCaTuyen = keHoachMaTran?.cacTuyen ?? []
        if let locID = tuyenDangLocTrenBanDo,
           let tuyenChon = tatCaTuyen.first(where: { $0.id == locID }) {
            if tuyenChon.cacToaDo.count < 2 || tuyenChon.cacDiemMucTieu.isEmpty {
                hienThongBao(
                    tieuDe: "Tuyến chưa có điểm dừng",
                    noiDung: "“\(tuyenChon.ten)” hiện chưa có điểm dừng nào. Hãy bấm “✏️ Chỉnh tuyến” và chạm trực tiếp lên bản đồ để thêm điểm dừng phát tờ rơi."
                )
                return
            }
            moPopupChiTietTuyen(tuyenChon)
            return
        }
        let cacTuyen = tatCaTuyen.filter { $0.cacToaDo.count >= 2 }
        if !cacTuyen.isEmpty {
            let ac = UIAlertController(
                title: "Chọn tuyến xem chỉ dẫn rẽ trái/phải",
                message: "Hãy chọn 1 tuyến phát tờ rơi bên dưới để xem lộ trình chi tiết (xuất phát, rẽ trái/rẽ phải, xe máy/đi bộ).",
                preferredStyle: .actionSheet
            )
            for t in cacTuyen {
                let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(t.tongQuangDuongMet)
                ac.addAction(UIAlertAction(title: "🛣️ \(t.ten) (\(km) • \(t.cacDiemMucTieu.count) điểm)", style: .default) { [weak self] _ in
                    guard let self else { return }
                    self.tuyenDangLocTrenBanDo = t.id
                    self.dungLaiThanhChuThichTuyen()
                    self.capNhatKhungTuyenPhatToRoi()
                    self.veLaiGhimVaTuyenTrenBanDo()
                    self.zoomVaoTuyen(id: t.id)
                    self.moPopupChiTietTuyen(t)
                })
            }
            ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
            if let pop = ac.popoverPresentationController {
                pop.sourceView = nutChiDanTuyenToiUu
                pop.sourceRect = nutChiDanTuyenToiUu.bounds
            }
            present(ac, animated: true)
            return
        }

        guard let kq = ketQuaTuyen, !kq.cacDiemDung.isEmpty else { return }
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let dsDiem = kq.cacDiemDung.map {
            DiemMucTieuTuyen(id: $0.id, ten: $0.ten, diaChi: $0.diaChi, loaiRaw: $0.loai.tieuDe, viDo: $0.viDo, kinhDo: $0.kinhDo)
        }
        var waypoints: [[Double]] = [[dau.latitude, dau.longitude]]
        waypoints.append(contentsOf: dsDiem.map { [$0.viDo, $0.kinhDo] })
        let tuyenAo = TuyenPhatToRoiMaTran(
            id: "tuyen_toi_uu",
            soThuTu: 1,
            ten: "Tuyến hiệu quả nhất",
            moTaDiemNong: "\(dsDiem.count) điểm nóng tối ưu",
            soDiemNong: dsDiem.count,
            cacToaDo: waypoints,
            cacDiemMucTieu: dsDiem,
            tenDiemXuatPhat: tenXuatPhatHienTai(),
            toaDoDuongThucTe: kq.toaDoDuongDi.map { [$0.latitude, $0.longitude] },
            laDuongThucTe: kq.laDuongThucTe,
            tongQuangDuongMet: kq.tongQuangDuongMet,
            thoiGianXeMayPhut: kq.thoiGianXeMayPhut,
            thoiGianDiBoPhut: kq.thoiGianDiBoPhut,
            chiDanTungBuoc: kq.chiDanTungBuoc
        )
        moPopupChiTietTuyen(tuyenAo)
    }

    @objc private func bamMoGoogleMapsTuyen() {
        if let locID = tuyenDangLocTrenBanDo,
           let tuyenChon = keHoachMaTran?.cacTuyen.first(where: { $0.id == locID }) {
            moGoogleMapsChoTuyen(tuyenChon)
            return
        }
        guard let tuyen = ketQuaTuyen, !tuyen.cacDiemDung.isEmpty else { return }
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let origin = "\(dau.latitude),\(dau.longitude)"
        let ds = tuyen.cacDiemDung
        guard let diemCuoi = ds.last else { return }
        let dest = "\(diemCuoi.viDo),\(diemCuoi.kinhDo)"

        let trungGian = Array(ds.dropLast().prefix(9))
        var urlStr = "https://www.google.com/maps/dir/?api=1&origin=\(origin)&destination=\(dest)&travelmode=driving"
        if !trungGian.isEmpty {
            let wp = trungGian.map { "\($0.viDo),\($0.kinhDo)" }.joined(separator: "|")
            if let encodedWP = wp.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                urlStr += "&waypoints=\(encodedWP)"
            }
        }
        if let url = URL(string: urlStr) {
            UIApplication.shared.open(url)
        }
    }

    @objc private func bamCopyKeHoach() {
        let dsTenTam = danhSachTamDangChonDeQuet().map { $0.ten }.joined(separator: ", ")
        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)

        var dong: [String] = [
            "🛣️ KẾ HOẠCH TUYẾN ĐƯỜNG PHÁT TỜ RƠI",
            "• Xuất phát: \(dsTenTam)",
            "• Bán kính phát tờ rơi: \(BoDanDuongTuyenThucTe.dinhDangKhoangCach(bkPhat))"
        ]

        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        if !cacTuyen.isEmpty {
            let danhSachCopy: [TuyenPhatToRoiMaTran]
            if let locID = tuyenDangLocTrenBanDo,
               let mot = cacTuyen.first(where: { $0.id == locID }) {
                danhSachCopy = [mot]
            } else {
                danhSachCopy = cacTuyen
            }
            for t in danhSachCopy {
                let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(t.tongQuangDuongMet)
                let xm = BoDanDuongTuyenThucTe.dinhDangPhut(t.thoiGianXeMayPhut)
                let db = BoDanDuongTuyenThucTe.dinhDangPhut(t.thoiGianDiBoPhut)
                dong.append("")
                dong.append("📍 \(t.ten) (\(km) • 🛵 ~\(xm) • 🚶 ~\(db)):")
                if t.cacDiemMucTieu.isEmpty {
                    dong.append("   • \(t.moTaDiemNong)")
                } else {
                    for (idx, d) in t.cacDiemMucTieu.enumerated() {
                        let dc = d.diaChi.isEmpty ? "" : " — \(d.diaChi)"
                        dong.append("   \(idx + 1). \(d.ten)\(dc)")
                    }
                }
            }
        } else if let tuyen = ketQuaTuyen, !tuyen.cacDiemDung.isEmpty {
            dong.append("")
            dong.append("🛣️ TUYẾN PHÁT TỜ RƠI (\(BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)) • 🛵 ~\(BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianXeMayPhut)) • 🚶 ~\(BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianDiBoPhut))):")
            for (idx, d) in tuyen.cacDiemDung.enumerated() {
                dong.append("   \(idx + 1). \(d.ten)")
            }
        }
        dong.append("")
        dong.append("⏰ Khung giờ vàng: Sáng 06:30–09:00 | Chiều 16:00–18:00")

        UIPasteboard.general.string = dong.joined(separator: "\n")
        hienThongBao(tieuDe: "Đã sao chép", noiDung: "Đã sao chép danh sách tuyến đường phát tờ rơi để gửi vào nhóm LINE/Zalo.")
    }

    @objc private func bamCaiDatGoogleKey() {
        hienHopThoaiDMX(
            tieuDe: "🔑 Google Places API Key (Tùy chọn)",
            huongDan: "Ứng dụng đã tự động quét miễn phí qua Bản đồ địa điểm & OpenStreetMap. Nếu có Google Maps Places API Key, nhập vào đây để tăng độ phủ dữ liệu.",
            cacTruong: [
                TruongNhapDMX(
                    nhan: "Google API Key",
                    goiY: "AIzaSy...",
                    giaTriMacDinh: DichVuQuetKhuVuc.dungChung.googleApiKey,
                    khongVietHoa: true
                )
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Lưu Key", kieu: .chinh, khiBam: { vals in
                    DichVuQuetKhuVuc.dungChung.googleApiKey = vals.first ?? ""
                }),
                NutHopThoaiDMX(tieuDe: "Xóa Key", kieu: .nguyHiem, khiBam: { _ in
                    DichVuQuetKhuVuc.dungChung.googleApiKey = ""
                }),
                NutHopThoaiDMX(tieuDe: "Đóng", kieu: .huy)
            ]
        )
    }

    private func hienThongBao(tieuDe: String, noiDung: String) {
        hienHopThongBaoDMX(tieuDe: tieuDe, noiDung: noiDung, nutDong: "OK")
    }

    // MARK: - UITextFieldDelegate

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField === oTimDiaChi {
            bamTimDiaChi()
            return true
        }
        textField.resignFirstResponder()
        return true
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        tamQuet = loc.coordinate
        tenTamQuet = "Vị trí hiện tại của bạn"
        luuTrangThaiTamVaBanKinh()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
        nhanTrangThaiQuet.text = "Đã định vị GPS thành công. Bấm \"＋ Lưu siêu thị\" hoặc \"Quét khu vực\"."
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        nhanTrangThaiQuet.text = "Không lấy được GPS lúc này (\(error.localizedDescription)). Bạn có thể tìm địa chỉ hoặc chạm giữ bản đồ."
    }

    // MARK: - UIGestureRecognizerDelegate

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if gestureRecognizer === chamThemDiemBanDo {
            guard dangChinhSuaTuyen else { return false }
            var v: UIView? = touch.view
            while let cur = v {
                if cur is MKAnnotationView || cur is UIControl {
                    return false
                }
                if cur === banDo { break }
                v = cur.superview
            }
            return true
        }
        return true
    }

    // MARK: - MKMapViewDelegate

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let tile = overlay as? MKTileOverlay {
            return MKTileOverlayRenderer(tileOverlay: tile)
        }
        if let circle = overlay as? VongBanKinhToRoiCircle {
            let r = MKCircleRenderer(circle: circle)
            r.fillColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.08)
            r.strokeColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.95)
            r.lineWidth = 2.6
            r.lineDashPattern = [8, 5]
            return r
        }
        if let circle = overlay as? MKCircle {
            let r = MKCircleRenderer(circle: circle)
            r.fillColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.11)
            r.strokeColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.85)
            r.lineWidth = 2.2
            r.lineDashPattern = [6, 4]
            return r
        }
        if let poly = overlay as? DuongCanhBaoSaiTuyenPolyline {
            let r = MKPolylineRenderer(polyline: poly)
            r.strokeColor = poly.laSaiSangTuyenKhac
                ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 0.92)
                : UIColor(red: 0.92, green: 0.35, blue: 0.05, alpha: 0.90)
            r.lineWidth = 2.8
            r.lineDashPattern = [7, 5]
            r.lineCap = .round
            return r
        }
        if let poly = overlay as? TuyenPhatToRoiPolyline {
            let r = MKPolylineRenderer(polyline: poly)
            if poly.laVienNen {
                r.strokeColor = UIColor.white.withAlphaComponent(0.96)
                r.lineWidth = poly.dangChinhSua ? 9.2 : 7.5
            } else {
                r.strokeColor = poly.mauTuyen
                r.lineWidth = poly.dangChinhSua ? 5.6 : 4.6
            }
            r.lineJoin = .round
            r.lineCap = .round
            return r
        }
        if let poly = overlay as? MKPolyline {
            let r = MKPolylineRenderer(polyline: poly)
            r.strokeColor = BangMauBCTD.xanhDatVach
            r.lineWidth = 4.2
            return r
        }
        return MKOverlayRenderer(overlay: overlay)
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        if annotation is MKUserLocation { return nil }

        if let pwaAnn = annotation as? GhimCheckInPWAAnnotation {
            let id = KhungGhimCheckInPWAView.maTaiSuDung
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? KhungGhimCheckInPWAView)
                ?? KhungGhimCheckInPWAView(annotation: pwaAnn, reuseIdentifier: id)
            view.annotation = pwaAnn
            let mauTuyen: UIColor? = {
                if let tPhan = pwaAnn.ketQuaKiemTra?.tuyenDuocPhan {
                    return tPhan.mauTuyen
                }
                if let stt = pwaAnn.banGhi.soThuTuTuyen {
                    return keHoachMaTran?.cacTuyen.first(where: { $0.soThuTu == stt })?.mauTuyen
                }
                return nil
            }()
            view.capNhat(voi: pwaAnn, mauTuyen: mauTuyen)
            return view
        }

        if let bcAnn = annotation as? GhimBangChungAnnotation {
            let id = "GhimBangChungToRoi"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: bcAnn, reuseIdentifier: id)
            view.annotation = bcAnn
            let hopLe = bcAnn.bangChung.trangThaiViTri.hopLe
            view.markerTintColor = hopLe ? BangMauBCTD.xanhLaDam : .systemRed
            view.glyphTintColor = .white
            view.glyphText = nil
            view.glyphImage = UIImage(systemName: hopLe ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
            view.displayPriority = .required
            view.canShowCallout = true
            return view
        }

        if let diemAnn = annotation as? GhimDiemTuyenAnnotation {
            let id = "GhimDiemTuyenPhat"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: diemAnn, reuseIdentifier: id)
            view.annotation = diemAnn
            view.markerTintColor = diemAnn.mauTuyen
            view.glyphTintColor = .white
            view.glyphText = "\(diemAnn.soThuTu)"
            view.glyphImage = nil
            view.displayPriority = .required
            view.canShowCallout = true
            view.isDraggable = diemAnn.dangChinhSua

            let nutSua = UIButton(type: .system)
            nutSua.tag = 950
            let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
            nutSua.setImage(UIImage(systemName: diemAnn.dangChinhSua ? "pencil.circle.fill" : "ellipsis.circle.fill", withConfiguration: cfg), for: .normal)
            nutSua.tintColor = diemAnn.mauTuyen
            nutSua.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
            view.rightCalloutAccessoryView = nutSua
            view.leftCalloutAccessoryView = nil
            return view
        }

        if let nhanTuyen = annotation as? GhimNhanTuyenAnnotation {
            let id = "GhimNhanTuyen"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: nhanTuyen, reuseIdentifier: id)
            view.annotation = nhanTuyen
            view.markerTintColor = nhanTuyen.mauTuyen
            view.glyphTintColor = .white
            view.glyphText = "T\(nhanTuyen.soThuTu)"
            view.glyphImage = nil
            view.displayPriority = .required
            view.canShowCallout = true
            if !nhanTuyen.tuyenId.isEmpty {
                let nutSuaTuyen = UIButton(type: .system)
                nutSuaTuyen.tag = 960
                let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
                nutSuaTuyen.setImage(UIImage(systemName: "pencil.circle.fill", withConfiguration: cfg), for: .normal)
                nutSuaTuyen.tintColor = nhanTuyen.mauTuyen
                nutSuaTuyen.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
                view.rightCalloutAccessoryView = nutSuaTuyen
            } else {
                view.rightCalloutAccessoryView = nil
            }
            return view
        }

        if let tamAnn = annotation as? GhimTamQuetAnnotation {
            let id = "GhimTamQuet"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: tamAnn, reuseIdentifier: id)
            view.annotation = tamAnn
            view.markerTintColor = BangMauBCTD.vangChuDao
            view.glyphTintColor = BangMauBCTD.xanhChuDaoDam
            view.glyphImage = UIImage(systemName: tamAnn.laSieuThiDaLuu ? "building.2.fill" : "star.fill")
            view.displayPriority = .required
            view.canShowCallout = true
            return view
        }

        return nil
    }

    func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, didChange newState: MKAnnotationView.DragState, fromOldState oldState: MKAnnotationView.DragState) {
        guard let diemAnn = view.annotation as? GhimDiemTuyenAnnotation else { return }
        switch newState {
        case .starting:
            dangKeoGhimDiem = true
            view.dragState = .dragging
        case .ending:
            dangKeoGhimDiem = false
            view.dragState = .none
            capNhatToaDoDiemSauKhiKeo(tuyenId: diemAnn.tuyenId, diemId: diemAnn.diemId, toaDoMoi: diemAnn.coordinate)
        case .canceling:
            dangKeoGhimDiem = false
            view.dragState = .none
        default:
            break
        }
    }

    func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, calloutAccessoryControlTapped control: UIControl) {
        if let diemAnn = view.annotation as? GhimDiemTuyenAnnotation {
            moMenuThaoTacDiemTuyen(tuyenId: diemAnn.tuyenId, diemId: diemAnn.diemId, nguonView: view)
            return
        }
        if let nhanTuyen = view.annotation as? GhimNhanTuyenAnnotation, !nhanTuyen.tuyenId.isEmpty {
            mapView.deselectAnnotation(nhanTuyen, animated: false)
            batCheDoChinhSuaTuyen(id: nhanTuyen.tuyenId)
            return
        }
        if let ddAnn = view.annotation as? GhimDiaDiemAnnotation {
            if control.tag == 901 && ddAnn.diaDiem.loai == .doiThu {
                hienMenuThaoTacDoiThu(ddAnn.diaDiem, nguonView: view)
            } else if ddAnn.diaDiem.loai == .doiThu {
                hienMenuThaoTacDoiThu(ddAnn.diaDiem, nguonView: view)
            } else {
                moGoogleMapsDanDuong(den: ddAnn.diaDiem.toaDo)
            }
        }
    }

    // MARK: - Quản Lý Từ Khóa & Loại Trừ Đối Thủ

    private func capNhatNutLocDoiThu() {
        let tong = KhoLoaiTruDoiThu.dungChung.tongSoMucDangLoc
        let nhan = tong > 0 ? "🚫 Lọc ĐT (\(tong))" : "🚫 Lọc ĐT"
        nutLocDoiThu.setTitle(nhan, for: .normal)
    }

    @objc private func bamQuanLyLocDoiThu() {
        let vc = HopQuanLyLoaiTruDoiThuViewController { [weak self] cacDiemKhoiPhuc in
            self?.apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: cacDiemKhoiPhuc)
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    private func hienMenuThaoTacDoiThu(_ diem: DiaDiemQuet, nguonView: UIView?) {
        let kc = Int(round(diem.khoangCachMet))
        let dc = diem.diaChi.isEmpty ? "" : "\n\(diem.diaChi)"
        let ac = UIAlertController(
            title: diem.ten,
            message: "Đối thủ • Cách \(kc) m\(dc)",
            preferredStyle: .actionSheet
        )
        ac.addAction(UIAlertAction(title: "🚫 Loại trừ đối thủ này", style: .destructive) { [weak self] _ in
            guard let self else { return }
            KhoLoaiTruDoiThu.dungChung.loaiTruDiaDiem(diem)
            self.apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: [])
            self.hienThongBao(
                tieuDe: "Đã loại trừ đối thủ",
                noiDung: "Đã bỏ \"\(diem.ten)\" khỏi danh sách đối thủ. Bạn có thể xem hoặc khôi phục bất kỳ lúc nào trong nút \"🚫 Lọc ĐT\"."
            )
        })
        ac.addAction(UIAlertAction(title: "🏷️ Thêm từ khóa loại trừ (VD: điện cơ)...", style: .default) { [weak self] _ in
            self?.moHopThemTuKhoaLoaiTru(goiYTuTen: diem.ten)
        })
        ac.addAction(UIAlertAction(title: "🗺️ Dẫn đường Google Maps", style: .default) { [weak self] _ in
            self?.moGoogleMapsDanDuong(den: diem.toaDo)
        })
        ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = ac.popoverPresentationController {
            pop.sourceView = nguonView ?? view
            pop.sourceRect = nguonView?.bounds ?? CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(ac, animated: true)
    }

    private func moHopThemTuKhoaLoaiTru(goiYTuTen: String) {
        let ac = UIAlertController(
            title: "Thêm từ khóa loại trừ đối thủ",
            message: "Các cửa hàng có tên chứa từ khóa này sẽ tự động không đưa vào mục Đối thủ (có thể nhập nhiều từ khóa cách nhau bởi dấu phẩy).",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = "VD: điện cơ, sửa chữa, cầm đồ..."
            tf.text = goiYTuTen
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu & Áp dụng ngay", style: .default) { [weak self] _ in
            guard let self else { return }
            let raw = ac.textFields?.first?.text ?? ""
            let daThem = KhoLoaiTruDoiThu.dungChung.themTuKhoa(raw)
            self.apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: [])
            if daThem > 0 {
                self.hienThongBao(
                    tieuDe: "Đã thêm \(daThem) từ khóa loại trừ",
                    noiDung: "Đã tự động lọc bỏ các đối thủ trùng từ khóa khỏi bản đồ và thống kê."
                )
            }
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    private func apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: [DiaDiemQuet]) {
        // 1. Nạp lại các đối thủ vừa được người dùng khôi phục (nếu chưa có và vẫn trong bán kính)
        for diem in cacDiemKhoiPhuc {
            guard !KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru(diem) else { continue }
            guard diem.khoangCachMet <= banKinhMet + 25 else { continue }
            if !tatCaDiaDiem.contains(where: { $0.id == diem.id }) {
                tatCaDiaDiem.append(diem)
            }
        }
        // 2. Loại bỏ toàn bộ đối thủ khớp từ khóa hoặc danh sách loại trừ riêng
        tatCaDiaDiem = tatCaDiaDiem
            .filter { !KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru($0) }
            .sorted { $0.khoangCachMet < $1.khoangCachMet }

        capNhatNutLocDoiThu()
        capNhatThongKeKPI()

        let soDT = tatCaDiaDiem.filter { $0.loai == .doiThu }.count
        let soMWG = tatCaDiaDiem.filter { $0.loai == .heThongMWG }.count
        let soTH = tatCaDiaDiem.filter { $0.loai == .truongHoc }.count
        let soCho = tatCaDiaDiem.filter { $0.loai == .cho }.count
        let soKhac = tatCaDiaDiem.filter { $0.loai == .khac }.count
        let thongBaoMoi = tatCaDiaDiem.isEmpty
            ? nhanTrangThaiQuet.text ?? ""
            : "Đã lọc đối thủ: còn \(soDT) đối thủ, \(soMWG) ĐMX/TGDĐ, \(soTH) trường, \(soCho) chợ, \(soKhac) khác."
        if !tatCaDiaDiem.isEmpty {
            nhanTrangThaiQuet.text = thongBaoMoi
        }

        // Nếu tuyến tối ưu đang chứa đối thủ vừa bị loại, cập nhật lại danh sách điểm dừng tuyến
        if let tuyenCu = ketQuaTuyen {
            let coBiLoai = tuyenCu.cacDiemDung.contains { KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru($0) }
            if coBiLoai {
                let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
                let diemXuatPhat = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
                BoToiUuTuyenPhatToRoi.dungChung.tinhTuyenHieuQuaNhat(
                    tam: diemXuatPhat,
                    tenDiemXuatPhat: tenXuatPhatHienTai(),
                    danhSach: tatCaDiaDiem,
                    banKinhMet: bkPhat
                ) { [weak self] tuyenMoi in
                    guard let self else { return }
                    self.ketQuaTuyen = tuyenMoi
                    self.veLaiGhimVaTuyenTrenBanDo()
                    self.capNhatKhungTuyenPhatToRoi()
                    self.luuKetQuaQuetVaoBoNho(thongBao: thongBaoMoi)
                }
                return
            }
        }

        veLaiGhimVaTuyenTrenBanDo()
        capNhatKhungTuyenPhatToRoi()
        if !tatCaDiaDiem.isEmpty {
            luuKetQuaQuetVaoBoNho(thongBao: thongBaoMoi)
        }
    }

    func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
        if let pwaAnn = view.annotation as? GhimCheckInPWAAnnotation {
            mapView.deselectAnnotation(pwaAnn, animated: false)
            moChiTietCheckInPWA(pwaAnn.banGhi, ketQua: pwaAnn.ketQuaKiemTra)
        }
    }

    private func moChiTietCheckInPWA(_ bc: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn? = nil) {
        let kq = ketQua ?? BoKiemTraViTriPhatToRoi.phanTich(
            banGhi: bc,
            trong: keHoachMaTran,
            nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
        )
        let vc = HopChiTietCheckInPWAViewController(banGhi: bc, ketQuaKiemTra: kq) { [weak self] bg in
            self?.zoomDenGhimCheckInPWA(bg)
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    // MARK: - Thẻ Ma Trận Phát Tờ Rơi Xoay Vòng — Đồng Bộ 2 Chiều DMX275 (Cloudflare D1 + R2)

    private func taoTheMaTranPhatToRoi() -> UIView {
        khungMaTranToRoi.backgroundColor = BangMauBCTD.nenThe
        khungMaTranToRoi.layer.cornerRadius = 14
        khungMaTranToRoi.layer.borderWidth = 1.1
        khungMaTranToRoi.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        // 1. Khối Đồng bộ Cloudflare D1 + R2 (DMX275) gọn gàng — kèm nút Tuần / Web / Nhắc CN
        let khungDongBo = UIView()
        khungDongBo.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungDongBo.layer.cornerRadius = 11
        khungDongBo.layer.borderWidth = 1
        khungDongBo.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        let nhanNguonCloud = UILabel()
        nhanNguonCloud.text = "☁️ Đồng bộ DMX275 (D1 + R2)"
        nhanNguonCloud.font = .systemFont(ofSize: 12, weight: .heavy)
        nhanNguonCloud.textColor = BangMauBCTD.xanhChuDaoDam

        nhanTrangThaiDongBo.text = "Chưa có dữ liệu lịch — bấm Đồng bộ"
        nhanTrangThaiDongBo.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanTrangThaiDongBo.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiDongBo.numberOfLines = 1
        nhanTrangThaiDongBo.adjustsFontSizeToFitWidth = true
        nhanTrangThaiDongBo.minimumScaleFactor = 0.82

        let cotThongTinCloud = UIStackView(arrangedSubviews: [nhanNguonCloud, nhanTrangThaiDongBo])
        cotThongTinCloud.axis = .vertical
        cotThongTinCloud.spacing = 2

        vongQuayDMX275.color = BangMauBCTD.xanhChuDao
        vongQuayDMX275.hidesWhenStopped = true

        nutDongBoDMX275.setTitle("🔄 Đồng bộ", for: .normal)
        nutDongBoDMX275.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nutDongBoDMX275.setTitleColor(.white, for: .normal)
        nutDongBoDMX275.backgroundColor = BangMauBCTD.xanhChuDao
        nutDongBoDMX275.layer.cornerRadius = 9
        nutDongBoDMX275.contentEdgeInsets = UIEdgeInsets(top: 7, left: 11, bottom: 7, right: 11)
        nutDongBoDMX275.setContentHuggingPriority(.required, for: .horizontal)
        nutDongBoDMX275.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutDongBoDMX275.addTarget(self, action: #selector(bamDongBoDMX275ThuCong), for: .touchUpInside)

        let hangDongBoTren = UIStackView(arrangedSubviews: [cotThongTinCloud, vongQuayDMX275, nutDongBoDMX275])
        hangDongBoTren.axis = .horizontal
        hangDongBoTren.alignment = .center
        hangDongBoTren.spacing = 8

        nutChonTuanPG.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutChonTuanPG.titleLabel?.numberOfLines = 1
        nutChonTuanPG.titleLabel?.adjustsFontSizeToFitWidth = true
        nutChonTuanPG.titleLabel?.minimumScaleFactor = 0.80
        nutChonTuanPG.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutChonTuanPG.backgroundColor = BangMauBCTD.nenThe
        nutChonTuanPG.layer.cornerRadius = 8
        nutChonTuanPG.layer.borderWidth = 1
        nutChonTuanPG.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutChonTuanPG.contentHorizontalAlignment = .left
        nutChonTuanPG.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        nutChonTuanPG.showsMenuAsPrimaryAction = true
        nutChonTuanPG.isHidden = true

        nutCongDMX275.setTitle("🌐 Web ▾", for: .normal)
        nutCongDMX275.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutCongDMX275.titleLabel?.numberOfLines = 1
        nutCongDMX275.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutCongDMX275.backgroundColor = BangMauBCTD.nenThe
        nutCongDMX275.layer.cornerRadius = 8
        nutCongDMX275.layer.borderWidth = 1
        nutCongDMX275.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutCongDMX275.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
        nutCongDMX275.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        nutCongDMX275.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutCongDMX275.showsMenuAsPrimaryAction = true

        nutNhacChuNhat.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        nutNhacChuNhat.layer.cornerRadius = 8
        nutNhacChuNhat.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
        nutNhacChuNhat.setContentHuggingPriority(.required, for: .horizontal)
        nutNhacChuNhat.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutNhacChuNhat.addTarget(self, action: #selector(bamBatTatNhacChuNhat), for: .touchUpInside)

        let hangDongBoDuoi = UIStackView(arrangedSubviews: [nutChonTuanPG, nutCongDMX275, nutNhacChuNhat])
        hangDongBoDuoi.axis = .horizontal
        hangDongBoDuoi.spacing = 6
        hangDongBoDuoi.alignment = .fill

        let stackDongBo = UIStackView(arrangedSubviews: [hangDongBoTren, hangDongBoDuoi])
        stackDongBo.axis = .vertical
        stackDongBo.spacing = 7
        stackDongBo.translatesAutoresizingMaskIntoConstraints = false
        khungDongBo.addSubview(stackDongBo)
        NSLayoutConstraint.activate([
            stackDongBo.topAnchor.constraint(equalTo: khungDongBo.topAnchor, constant: 9),
            stackDongBo.leadingAnchor.constraint(equalTo: khungDongBo.leadingAnchor, constant: 10),
            stackDongBo.trailingAnchor.constraint(equalTo: khungDongBo.trailingAnchor, constant: -10),
            stackDongBo.bottomAnchor.constraint(equalTo: khungDongBo.bottomAnchor, constant: -9)
        ])

        // 1B. Khối Phân quyền Chốt tuyến duy nhất & Bản nháp (1 người chốt chính thức, người khác gửi nháp duyệt)
        khungQuyenChotTuyen.backgroundColor = BangMauBCTD.nenThePhu
        khungQuyenChotTuyen.layer.cornerRadius = 11
        khungQuyenChotTuyen.layer.borderWidth = 1.1
        khungQuyenChotTuyen.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        nhanQuyenChotTuyen.font = .systemFont(ofSize: 11.5, weight: .bold)
        nhanQuyenChotTuyen.textColor = BangMauBCTD.xanhChuDaoDam
        nhanQuyenChotTuyen.numberOfLines = 0
        nhanQuyenChotTuyen.lineBreakMode = .byWordWrapping

        for nut in [nutPhatHanhHoacGuiNhap, nutMoBanNhapTuyen, nutDanLichNVNhanh, nutTaiBanChinhThucTuWeb] {
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.78
            nut.layer.cornerRadius = 8
            nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 7, bottom: 7, right: 7)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
        }

        nutPhatHanhHoacGuiNhap.addTarget(self, action: #selector(bamPhatHanhHoacGuiBanNhap), for: .touchUpInside)
        nutMoBanNhapTuyen.addTarget(self, action: #selector(bamMoQuanLyWebVeTinh), for: .touchUpInside)

        nutDanLichNVNhanh.setTitle("📋 Dán lịch NV", for: .normal)
        nutDanLichNVNhanh.setTitleColor(UIColor(red: 0.05, green: 0.14, blue: 0.38, alpha: 1.0), for: .normal)
        nutDanLichNVNhanh.backgroundColor = BangMauBCTD.vangChuDao
        nutDanLichNVNhanh.layer.borderWidth = 1.1
        nutDanLichNVNhanh.layer.borderColor = UIColor(red: 0.85, green: 0.65, blue: 0.0, alpha: 0.9).cgColor
        nutDanLichNVNhanh.addTarget(self, action: #selector(bamDanLichNhanVienNhanh), for: .touchUpInside)

        nutTaiBanChinhThucTuWeb.setTitle("⬇️ Bản web", for: .normal)
        nutTaiBanChinhThucTuWeb.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutTaiBanChinhThucTuWeb.backgroundColor = BangMauBCTD.nenThe
        nutTaiBanChinhThucTuWeb.layer.borderWidth = 1
        nutTaiBanChinhThucTuWeb.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutTaiBanChinhThucTuWeb.isHidden = true
        nutTaiBanChinhThucTuWeb.addTarget(self, action: #selector(bamTaiBanChinhThucTuWeb), for: .touchUpInside)

        hangNutQuyen.axis = .horizontal
        hangNutQuyen.spacing = 6
        hangNutQuyen.distribution = .fillEqually
        [nutPhatHanhHoacGuiNhap, nutMoBanNhapTuyen].forEach { hangNutQuyen.addArrangedSubview($0) }

        hangNutQuyenDuoi.axis = .horizontal
        hangNutQuyenDuoi.spacing = 6
        hangNutQuyenDuoi.distribution = .fillEqually
        [nutDanLichNVNhanh, nutTaiBanChinhThucTuWeb].forEach { hangNutQuyenDuoi.addArrangedSubview($0) }

        let stackQuyen = UIStackView(arrangedSubviews: [nhanQuyenChotTuyen, hangNutQuyen, hangNutQuyenDuoi])
        stackQuyen.axis = .vertical
        stackQuyen.spacing = 7
        stackQuyen.translatesAutoresizingMaskIntoConstraints = false
        khungQuyenChotTuyen.addSubview(stackQuyen)
        NSLayoutConstraint.activate([
            stackQuyen.topAnchor.constraint(equalTo: khungQuyenChotTuyen.topAnchor, constant: 8),
            stackQuyen.leadingAnchor.constraint(equalTo: khungQuyenChotTuyen.leadingAnchor, constant: 10),
            stackQuyen.trailingAnchor.constraint(equalTo: khungQuyenChotTuyen.trailingAnchor, constant: -10),
            stackQuyen.bottomAnchor.constraint(equalTo: khungQuyenChotTuyen.bottomAnchor, constant: -8)
        ])

        // 2. Thanh cảnh báo tuyến chưa phát / sai điểm
        khungNhacTuyen.layer.cornerRadius = 10
        khungNhacTuyen.clipsToBounds = true
        nhanNhacTuyenChuaPhat.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanNhacTuyenChuaPhat.numberOfLines = 0
        nhanNhacTuyenChuaPhat.lineBreakMode = .byWordWrapping
        nhanNhacTuyenChuaPhat.translatesAutoresizingMaskIntoConstraints = false
        khungNhacTuyen.addSubview(nhanNhacTuyenChuaPhat)
        NSLayoutConstraint.activate([
            nhanNhacTuyenChuaPhat.topAnchor.constraint(equalTo: khungNhacTuyen.topAnchor, constant: 8),
            nhanNhacTuyenChuaPhat.leadingAnchor.constraint(equalTo: khungNhacTuyen.leadingAnchor, constant: 10),
            nhanNhacTuyenChuaPhat.trailingAnchor.constraint(equalTo: khungNhacTuyen.trailingAnchor, constant: -10),
            nhanNhacTuyenChuaPhat.bottomAnchor.constraint(equalTo: khungNhacTuyen.bottomAnchor, constant: -8)
        ])

        // 3. Cấu hình chia tuyến 2x2 thu gọn mặc định trong 1 nút tóm tắt
        nutMoCauHinhChiaTuyen.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutMoCauHinhChiaTuyen.titleLabel?.numberOfLines = 1
        nutMoCauHinhChiaTuyen.titleLabel?.adjustsFontSizeToFitWidth = true
        nutMoCauHinhChiaTuyen.titleLabel?.minimumScaleFactor = 0.80
        nutMoCauHinhChiaTuyen.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutMoCauHinhChiaTuyen.backgroundColor = BangMauBCTD.nenThePhu
        nutMoCauHinhChiaTuyen.layer.cornerRadius = 9
        nutMoCauHinhChiaTuyen.layer.borderWidth = 1
        nutMoCauHinhChiaTuyen.layer.borderColor = BangMauBCTD.vienThe.cgColor
        nutMoCauHinhChiaTuyen.contentHorizontalAlignment = .left
        nutMoCauHinhChiaTuyen.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutMoCauHinhChiaTuyen.addTarget(self, action: #selector(bamBatTatCauHinhChiaTuyen), for: .touchUpInside)

        khungCauHinhTuyenBoc.backgroundColor = BangMauBCTD.nenThePhu
        khungCauHinhTuyenBoc.layer.cornerRadius = 10
        khungCauHinhTuyenBoc.layer.borderWidth = 1
        khungCauHinhTuyenBoc.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungCauHinhTuyenBoc.isHidden = true

        for nut in [nutChonSoPG, nutChonSoNV, nutChonSoTuyen, nutChonBanKinhToRoi] {
            nut.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.82
            nut.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            nut.backgroundColor = BangMauBCTD.nenThe
            nut.layer.cornerRadius = 8
            nut.layer.borderWidth = 1
            nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
            nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
            nut.showsMenuAsPrimaryAction = true
        }
        nutChonBanKinhToRoi.setTitleColor(BangMauBCTD.xanhDatChu, for: .normal)
        nutChonBanKinhToRoi.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.5).cgColor

        let hangCauHinh1 = UIStackView(arrangedSubviews: [nutChonSoPG, nutChonSoNV])
        hangCauHinh1.axis = .horizontal
        hangCauHinh1.spacing = 7
        hangCauHinh1.distribution = .fillEqually

        let hangCauHinh2 = UIStackView(arrangedSubviews: [nutChonSoTuyen, nutChonBanKinhToRoi])
        hangCauHinh2.axis = .horizontal
        hangCauHinh2.spacing = 7
        hangCauHinh2.distribution = .fillEqually

        let stackCauHinhTuyen = UIStackView(arrangedSubviews: [hangCauHinh1, hangCauHinh2])
        stackCauHinhTuyen.axis = .vertical
        stackCauHinhTuyen.spacing = 7
        stackCauHinhTuyen.translatesAutoresizingMaskIntoConstraints = false
        khungCauHinhTuyenBoc.addSubview(stackCauHinhTuyen)
        NSLayoutConstraint.activate([
            stackCauHinhTuyen.topAnchor.constraint(equalTo: khungCauHinhTuyenBoc.topAnchor, constant: 8),
            stackCauHinhTuyen.leadingAnchor.constraint(equalTo: khungCauHinhTuyenBoc.leadingAnchor, constant: 8),
            stackCauHinhTuyen.trailingAnchor.constraint(equalTo: khungCauHinhTuyenBoc.trailingAnchor, constant: -8),
            stackCauHinhTuyen.bottomAnchor.constraint(equalTo: khungCauHinhTuyenBoc.bottomAnchor, constant: -8)
        ])

        // 4. Dòng tóm tắt xoay vòng ngắn gọn
        nhanTomTatXoayVong.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanTomTatXoayVong.textColor = BangMauBCTD.chuPhu
        nhanTomTatXoayVong.numberOfLines = 0
        nhanTomTatXoayVong.lineBreakMode = .byWordWrapping

        // 5. Hàng hành động chính (Phân lịch + Copy tuần)
        nutTaoMaTran.setTitle("⚡ Phân lịch xoay vòng", for: .normal)
        nutTaoMaTran.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutTaoMaTran.titleLabel?.numberOfLines = 1
        nutTaoMaTran.titleLabel?.adjustsFontSizeToFitWidth = true
        nutTaoMaTran.titleLabel?.minimumScaleFactor = 0.85
        nutTaoMaTran.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutTaoMaTran.backgroundColor = BangMauBCTD.vangSang
        nutTaoMaTran.layer.cornerRadius = 9
        nutTaoMaTran.layer.borderWidth = 1
        nutTaoMaTran.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutTaoMaTran.heightAnchor.constraint(equalToConstant: 36).isActive = true
        nutTaoMaTran.addTarget(self, action: #selector(bamTaoMaTranXoayVong), for: .touchUpInside)

        nutCopyMaTran.setTitle("📋 Copy tuần", for: .normal)
        nutCopyMaTran.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutCopyMaTran.titleLabel?.numberOfLines = 1
        nutCopyMaTran.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutCopyMaTran.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutCopyMaTran.layer.cornerRadius = 9
        nutCopyMaTran.layer.borderWidth = 1
        nutCopyMaTran.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutCopyMaTran.heightAnchor.constraint(equalToConstant: 36).isActive = true
        nutCopyMaTran.widthAnchor.constraint(equalToConstant: 112).isActive = true
        nutCopyMaTran.addTarget(self, action: #selector(bamCopyMaTranTuan), for: .touchUpInside)

        let hangHanhDong = UIStackView(arrangedSubviews: [nutTaoMaTran, nutCopyMaTran])
        hangHanhDong.axis = .horizontal
        hangHanhDong.spacing = 7

        // 6. Hàng 3 nút tiện ích gọn: Lịch ca | Xoay vòng | Lọc PG/NV
        for nut in [nutXemLichCa, nutSoXoayTuaThang, nutLocNhanSuMaTran] {
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.78
            nut.layer.cornerRadius = 9
            nut.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
        }

        nutXemLichCa.setTitle("🗓️ Lịch ca", for: .normal)
        nutXemLichCa.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutXemLichCa.backgroundColor = BangMauBCTD.nenThePhu
        nutXemLichCa.layer.borderWidth = 1
        nutXemLichCa.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutXemLichCa.addTarget(self, action: #selector(bamXemLichCaDaQuet), for: .touchUpInside)

        nutSoXoayTuaThang.setTitle("📊 Xoay vòng", for: .normal)
        nutSoXoayTuaThang.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutSoXoayTuaThang.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutSoXoayTuaThang.layer.borderWidth = 1
        nutSoXoayTuaThang.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutSoXoayTuaThang.addTarget(self, action: #selector(bamXemSoXoayTuaThang), for: .touchUpInside)

        nutLocNhanSuMaTran.setTitle("👤 Lọc PG/NV ▾", for: .normal)
        nutLocNhanSuMaTran.setTitleColor(BangMauBCTD.camPhanTich, for: .normal)
        nutLocNhanSuMaTran.backgroundColor = BangMauBCTD.vangNhatNen.withAlphaComponent(0.6)
        nutLocNhanSuMaTran.layer.borderWidth = 1
        nutLocNhanSuMaTran.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutLocNhanSuMaTran.contentHorizontalAlignment = .center
        nutLocNhanSuMaTran.showsMenuAsPrimaryAction = true

        let hangTienIch = UIStackView(arrangedSubviews: [nutXemLichCa, nutSoXoayTuaThang, nutLocNhanSuMaTran])
        hangTienIch.axis = .horizontal
        hangTienIch.spacing = 6
        hangTienIch.distribution = .fillEqually

        khungLichNhanSuChon.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungLichNhanSuChon.layer.cornerRadius = 11
        khungLichNhanSuChon.layer.borderWidth = 1.2
        khungLichNhanSuChon.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.5).cgColor
        khungLichNhanSuChon.isHidden = true

        nganLichNhanSuChon.axis = .vertical
        nganLichNhanSuChon.spacing = 6
        nganLichNhanSuChon.translatesAutoresizingMaskIntoConstraints = false
        khungLichNhanSuChon.addSubview(nganLichNhanSuChon)
        NSLayoutConstraint.activate([
            nganLichNhanSuChon.topAnchor.constraint(equalTo: khungLichNhanSuChon.topAnchor, constant: 10),
            nganLichNhanSuChon.leadingAnchor.constraint(equalTo: khungLichNhanSuChon.leadingAnchor, constant: 10),
            nganLichNhanSuChon.trailingAnchor.constraint(equalTo: khungLichNhanSuChon.trailingAnchor, constant: -10),
            nganLichNhanSuChon.bottomAnchor.constraint(equalTo: khungLichNhanSuChon.bottomAnchor, constant: -10)
        ])

        chonLocMaTran.selectedSegmentIndex = 0
        chonLocMaTran.apportionsSegmentWidthsByContent = true
        chonLocMaTran.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11, weight: .bold)], for: .normal)
        chonLocMaTran.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11, weight: .heavy)], for: .selected)
        chonLocMaTran.addTarget(self, action: #selector(doiBoLocMaTran), for: .valueChanged)

        nganDanhSachMaTran.axis = .vertical
        nganDanhSachMaTran.spacing = 7

        let stack = UIStackView(arrangedSubviews: [
            khungDongBo, khungQuyenChotTuyen, khungNhacTuyen, nutMoCauHinhChiaTuyen, khungCauHinhTuyenBoc, nhanTomTatXoayVong, hangHanhDong, hangTienIch, khungLichNhanSuChon, chonLocMaTran, nganDanhSachMaTran
        ])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        khungMaTranToRoi.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: khungMaTranToRoi.topAnchor, constant: 11),
            stack.leadingAnchor.constraint(equalTo: khungMaTranToRoi.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: khungMaTranToRoi.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: khungMaTranToRoi.bottomAnchor, constant: -11)
        ])

        return khungMaTranToRoi
    }

    // MARK: - Tab Kiểm Soát Trực Tiếp (Thống Kê Đúng/Sai Tuyến + Danh Sách Check-in PWA)

    private func taoTabKiemSoatCheckIn() -> UIView {
        let the = taoKhungThe()

        func taoOThongKe(tieuDe: String, nhanSo: UILabel, mauChu: UIColor, mauNen: UIColor, mauVien: UIColor, khung: UIView? = nil) -> UIView {
            let v = khung ?? UIView()
            v.backgroundColor = mauNen
            v.layer.cornerRadius = 11
            v.layer.borderWidth = 1.1
            v.layer.borderColor = mauVien.cgColor

            nhanSo.text = "0"
            nhanSo.font = .systemFont(ofSize: 20, weight: .heavy)
            nhanSo.textColor = mauChu
            nhanSo.textAlignment = .center

            let lb = UILabel()
            lb.text = tieuDe
            lb.font = .systemFont(ofSize: 11, weight: .bold)
            lb.textColor = BangMauBCTD.chuPhu
            lb.textAlignment = .center
            lb.numberOfLines = 1
            lb.adjustsFontSizeToFitWidth = true
            lb.minimumScaleFactor = 0.8

            let st = UIStackView(arrangedSubviews: [nhanSo, lb])
            st.axis = .vertical
            st.spacing = 2
            st.translatesAutoresizingMaskIntoConstraints = false
            v.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: v.topAnchor, constant: 9),
                st.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 6),
                st.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -6),
                st.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -9)
            ])
            return v
        }

        let oTong = taoOThongKe(
            tieuDe: "📸 Check-in",
            nhanSo: nhanSoTongKiemSoat,
            mauChu: BangMauBCTD.xanhChuDaoDam,
            mauNen: BangMauBCTD.nenHeaderPhu,
            mauVien: BangMauBCTD.vienXanhNhat
        )
        let oDung = taoOThongKe(
            tieuDe: "🟢 Đúng tuyến",
            nhanSo: nhanSoDungKiemSoat,
            mauChu: BangMauBCTD.xanhDatChu,
            mauNen: BangMauBCTD.xanhDatNenDong,
            mauVien: BangMauBCTD.xanhDatVach.withAlphaComponent(0.55)
        )
        let oSai = taoOThongKe(
            tieuDe: "🚨 Sai điểm",
            nhanSo: nhanSoSaiKiemSoat,
            mauChu: BangMauBCTD.doYeuChu,
            mauNen: BangMauBCTD.doYeuNenDong,
            mauVien: BangMauBCTD.doYeuVach.withAlphaComponent(0.65),
            khung: theKPISaiKiemSoat
        )

        let hangKPI = UIStackView(arrangedSubviews: [oTong, oDung, oSai])
        hangKPI.axis = .horizontal
        hangKPI.spacing = 7
        hangKPI.distribution = .fillEqually

        let nutDongBoKS = UIButton(type: .system)
        nutDongBoKS.setTitle("🔄 Đồng bộ", for: .normal)
        nutDongBoKS.setTitleColor(.white, for: .normal)
        nutDongBoKS.backgroundColor = BangMauBCTD.xanhChuDao
        nutDongBoKS.addTarget(self, action: #selector(bamDongBoDMX275ThuCong), for: .touchUpInside)

        let nutXemBanDoKS = UIButton(type: .system)
        nutXemBanDoKS.setTitle("🗺️ Xem bản đồ", for: .normal)
        nutXemBanDoKS.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutXemBanDoKS.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutXemBanDoKS.layer.borderWidth = 1
        nutXemBanDoKS.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutXemBanDoKS.addTarget(self, action: #selector(bamXemTatCaCheckInTrenBanDo), for: .touchUpInside)

        nutKiemSoatTuan.setTitle("📋 Theo buổi", for: .normal)
        nutKiemSoatTuan.setTitleColor(.white, for: .normal)
        nutKiemSoatTuan.backgroundColor = BangMauBCTD.xanhLaDam
        nutKiemSoatTuan.addTarget(self, action: #selector(bamXemKiemSoatTuan), for: .touchUpInside)

        for nut in [nutDongBoKS, nutXemBanDoKS, nutKiemSoatTuan] {
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.8
            nut.layer.cornerRadius = 9
            nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
        }

        let hangNutKS = UIStackView(arrangedSubviews: [nutDongBoKS, nutXemBanDoKS, nutKiemSoatTuan])
        hangNutKS.axis = .horizontal
        hangNutKS.spacing = 6
        hangNutKS.distribution = .fillEqually

        chonLocKiemSoat.selectedSegmentIndex = 0
        chonLocKiemSoat.apportionsSegmentWidthsByContent = true
        chonLocKiemSoat.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11.5, weight: .bold)], for: .normal)
        chonLocKiemSoat.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11.5, weight: .heavy)], for: .selected)
        chonLocKiemSoat.addTarget(self, action: #selector(doiLocKiemSoat), for: .valueChanged)

        nganDanhSachKiemSoat.axis = .vertical
        nganDanhSachKiemSoat.spacing = 8

        let stack = UIStackView(arrangedSubviews: [hangKPI, hangNutKS, chonLocKiemSoat, nganDanhSachKiemSoat])
        stack.axis = .vertical
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 11),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -11)
        ])

        return the
    }

    @objc private func doiLocKiemSoat() {
        capNhatTabKiemSoat()
    }

    @objc private func bamXemTatCaCheckInTrenBanDo() {
        cheDoTrangThaiPhat = true
        hienTuyenToRoi = true
        tuyenDangLocTrenBanDo = nil
        capNhatNutCheDoTrangThaiPhat()
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        veLaiGhimVaTuyenTrenBanDo()
        chuyenSangTabBanDoVaCuonDenBanDo()
        zoomToanCanhTrangThaiPhat()
    }

    private func capNhatTabKiemSoat() {
        let nguongGPS = cauHinhPhanTuyen.nguongKiemSoatMet
        let tatCa = dsCheckInPWA.map { bc in
            (banGhi: bc, ketQua: BoKiemTraViTriPhatToRoi.phanTich(banGhi: bc, trong: keHoachMaTran, nguongMet: nguongGPS))
        }
        let dsSai = tatCa.filter { $0.ketQua.laSaiViTri }
        let dsDung = tatCa.filter { !$0.ketQua.laSaiViTri }

        nhanSoTongKiemSoat.text = "\(tatCa.count)"
        nhanSoDungKiemSoat.text = "\(dsDung.count)"
        nhanSoSaiKiemSoat.text = "\(dsSai.count)"
        theKPISaiKiemSoat.layer.borderWidth = dsSai.isEmpty ? 1.0 : 1.6

        chonLocKiemSoat.setTitle(dsSai.isEmpty ? "🚨 Sai điểm" : "🚨 Sai (\(dsSai.count))", forSegmentAt: 0)
        chonLocKiemSoat.setTitle("📸 Tất cả (\(tatCa.count))", forSegmentAt: 1)
        chonLocKiemSoat.setTitle("🟢 Đúng (\(dsDung.count))", forSegmentAt: 2)

        chonTabConKhuVuc.setTitle(dsSai.isEmpty ? "🛡️ Kiểm soát" : "🚨 Sai (\(dsSai.count))", forSegmentAt: 2)

        if dsSai.isEmpty {
            khungCanhBaoSaiBanDo.isHidden = true
        } else {
            let tenNgan = dsSai.prefix(2).map { "\($0.banGhi.tenSachKhongNgoac) (\($0.ketQua.nhanGhimNgan))" }.joined(separator: ", ")
            let them = dsSai.count > 2 ? " +\(dsSai.count - 2)" : ""
            nhanCanhBaoSaiBanDo.text = "🚨 \(dsSai.count) lượt phát sai tuyến/lệch điểm: \(tenNgan)\(them)  ›"
            khungCanhBaoSaiBanDo.isHidden = false
        }

        nganDanhSachKiemSoat.arrangedSubviews.forEach {
            nganDanhSachKiemSoat.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let dsHien: [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)]
        switch chonLocKiemSoat.selectedSegmentIndex {
        case 0: dsHien = dsSai
        case 2: dsHien = dsDung
        default: dsHien = dsSai + dsDung
        }

        if dsHien.isEmpty {
            let lb = UILabel()
            if tatCa.isEmpty {
                lb.text = "Chưa có lượt check-in nào từ DMX275. Bấm “🔄 Đồng bộ” để tải dữ liệu mới nhất."
            } else if chonLocKiemSoat.selectedSegmentIndex == 0 {
                lb.text = "🟢 Tuyệt vời! Không có lượt check-in nào bị phát sai tuyến hoặc lệch điểm (ngưỡng \(Int(nguongGPS))m)."
            } else {
                lb.text = "Không có lượt check-in nào trong bộ lọc này."
            }
            lb.font = .systemFont(ofSize: 12.5, weight: .semibold)
            lb.textColor = BangMauBCTD.chuPhu
            lb.textAlignment = .center
            lb.numberOfLines = 0
            lb.lineBreakMode = .byWordWrapping
            nganDanhSachKiemSoat.addArrangedSubview(lb)
            return
        }

        for item in dsHien {
            nganDanhSachKiemSoat.addArrangedSubview(taoTheKiemSoatCheckInInline(item.banGhi, ketQua: item.ketQua))
        }
    }

    private func taoTheKiemSoatCheckInInline(_ bc: BanGhiCheckInPWA, ketQua kq: KetQuaKiemTraViTriCheckIn) -> UIView {
        let laSai = kq.laSaiViTri
        let the = UIControl()
        the.backgroundColor = laSai ? BangMauBCTD.doYeuNenDong : BangMauBCTD.nenThePhu
        the.layer.cornerRadius = 10
        the.layer.borderWidth = laSai ? 1.5 : 1
        the.layer.borderColor = (laSai ? BangMauBCTD.doYeuVach : BangMauBCTD.vienThe).cgColor

        let thumb = UIImageView()
        thumb.backgroundColor = BangMauBCTD.nenThe
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 8
        thumb.translatesAutoresizingMaskIntoConstraints = false
        thumb.widthAnchor.constraint(equalToConstant: 62).isActive = true
        thumb.heightAnchor.constraint(equalToConstant: 62).isActive = true
        BoTaiAnhCheckInPWA.dungChung.taiAnh(cho: bc) { img in
            thumb.image = img ?? UIImage(systemName: "photo")
        }

        let lbTen = UILabel()
        lbTen.text = "\(laSai ? "🚨" : "✅") \(bc.hoTen) (\(bc.nhom)) • \(bc.tuyen)"
        lbTen.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbTen.textColor = laSai ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhChuDaoDam
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping

        var cotViews: [UIView] = [lbTen]
        if kq.trangThai != .chuaCoDuLieu {
            let lbTT = UILabel()
            lbTT.text = kq.tieuDeTrangThai
            lbTT.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbTT.textColor = (kq.trangThai == .dungDiem)
                ? BangMauBCTD.xanhDatChu
                : (kq.laSaiSangTuyenKhac ? BangMauBCTD.doYeuChu : BangMauBCTD.vangKhaChu)
            lbTT.numberOfLines = 0
            lbTT.lineBreakMode = .byWordWrapping
            cotViews.append(lbTT)
        }

        let lbPhu = UILabel()
        lbPhu.text = "🕒 \(bc.thoiGian)\n📍 \(bc.diaDiem)"
        lbPhu.font = .systemFont(ofSize: 11.5, weight: .medium)
        lbPhu.textColor = BangMauBCTD.chuPhu
        lbPhu.numberOfLines = 0
        lbPhu.lineBreakMode = .byWordWrapping
        cotViews.append(lbPhu)

        let nutAnh = UIButton(type: .system)
        nutAnh.setTitle("🖼️ Xem ảnh", for: .normal)
        nutAnh.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutAnh.setTitleColor(.white, for: .normal)
        nutAnh.backgroundColor = laSai ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.xanhChuDao
        nutAnh.layer.cornerRadius = 7
        nutAnh.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutAnh.addAction(UIAction { [weak self] _ in
            self?.moChiTietCheckInPWA(bc, ketQua: kq)
        }, for: .touchUpInside)

        let nutBanDo = UIButton(type: .system)
        nutBanDo.setTitle("📍 Bản đồ", for: .normal)
        nutBanDo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutBanDo.setTitleColor(laSai ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhDatChu, for: .normal)
        nutBanDo.backgroundColor = laSai ? BangMauBCTD.doYeuPill : BangMauBCTD.xanhDatPill
        nutBanDo.layer.cornerRadius = 7
        nutBanDo.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutBanDo.isEnabled = (bc.toaDoHopLe != nil)
        nutBanDo.alpha = (bc.toaDoHopLe != nil) ? 1.0 : 0.45
        nutBanDo.addAction(UIAction { [weak self] _ in
            self?.zoomDenGhimCheckInPWA(bc)
        }, for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutAnh, nutBanDo])
        hangNut.axis = .horizontal
        hangNut.spacing = 6
        cotViews.append(hangNut)

        let cot = UIStackView(arrangedSubviews: cotViews)
        cot.axis = .vertical
        cot.spacing = 4

        let hang = UIStackView(arrangedSubviews: [thumb, cot])
        hang.axis = .horizontal
        hang.spacing = 9
        hang.alignment = .top
        hang.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: the.topAnchor, constant: 8),
            hang.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 8),
            hang.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -8),
            hang.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -8)
        ])

        the.addAction(UIAction { [weak self] _ in
            self?.moChiTietCheckInPWA(bc, ketQua: kq)
        }, for: .touchUpInside)

        return the
    }

    @objc private func bamBatTatNhacChuNhat() {
        let batMoi = !KhoMaTranPhatToRoi.dungChung.dangBatNhacChuNhat
        KhoMaTranPhatToRoi.dungChung.capNhatNhacChuNhatHangTuan(bat: batMoi) { [weak self] _, msg in
            self?.capNhatNutNhacChuNhat()
            self?.hienThongBao(tieuDe: "Nhắc lịch Chủ nhật hằng tuần", noiDung: msg)
        }
    }

    private func capNhatNutNhacChuNhat() {
        let dangBat = KhoMaTranPhatToRoi.dungChung.dangBatNhacChuNhat
        nutNhacChuNhat.setTitle(dangBat ? "🔔 Nhắc CN" : "🔕 Nhắc CN", for: .normal)
        nutNhacChuNhat.backgroundColor = dangBat ? BangMauBCTD.xanhDatPill : BangMauBCTD.nenHeaderPhu
        nutNhacChuNhat.setTitleColor(dangBat ? BangMauBCTD.xanhDatChu : BangMauBCTD.chuPhu, for: .normal)
    }

    @objc private func bamDongBoDMX275ThuCong() {
        dongBoToanBoTuDMX275(imLang: false)
    }

    private func layLinkWebVeTinhCaNhan() -> String {
        if let u = webUrlCaNhan, !u.isEmpty { return u }
        let base = KhoMaTranPhatToRoi.dungChung.layLinkCongDMX275().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh
        return "\(base)/?w=\(tenant)"
    }

    private func capNhatMenuCongDMX275() {
        let portalUrl = layLinkWebVeTinhCaNhan()
        let duocDungWeb = DichVuDongBo.dungChung.choDungWeb
        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh.uppercased()
        var muc: [UIAction] = []
        if duocDungWeb {
            muc.append(UIAction(title: "👥 Quản lý Bộ PG / NV & Tài khoản Web (\(tenant))") { [weak self] _ in
                self?.bamMoQuanLyWebVeTinh()
            })
            muc.append(UIAction(title: "📋 Dán lịch làm việc Nhân viên...") { [weak self] _ in
                self?.bamDanLichNhanVienNhanh()
            })
            muc.append(UIAction(title: "📋 Copy link Web riêng (?w=\(DichVuDongBo.dungChung.maCumWebVeTinh))") { [weak self] _ in
                UIPasteboard.general.string = portalUrl
                self?.hienThongBao(
                    tieuDe: "✅ Đã sao chép link Web riêng",
                    noiDung: "\(portalUrl)\n\nGửi link này cùng tài khoản đăng nhập cho PG/NV của cụm \(tenant). Web tự tách dữ liệu hoàn toàn độc lập."
                )
            })
            muc.append(UIAction(title: "🌐 Mở Web vệ tinh trên Safari") { _ in
                if let url = URL(string: portalUrl) {
                    UIApplication.shared.open(url)
                }
            })
            muc.append(UIAction(title: "🚀 Đẩy tuyến hiện tại lên Web riêng") { [weak self] _ in
                self?.bamPhatHanhHoacGuiBanNhap()
            })
        }
        muc.append(UIAction(title: "📥 Bản nháp tuyến đã lưu...") { [weak self] _ in
            self?.bamMoHopBanNhapTuyen()
        })
        muc.append(UIAction(title: "✏️ Đổi địa chỉ máy chủ Web...") { [weak self] _ in
            self?.moHopDoiLinkCongDMX275()
        })
        nutCongDMX275.menu = UIMenu(title: "Web vệ tinh (\(tenant))", children: muc)
    }

    @objc private func bamMoQuanLyWebVeTinh() {
        guard DichVuDongBo.dungChung.choDungWeb else {
            hienThongBao(
                tieuDe: "🔒 Chưa cấp quyền Web vệ tinh",
                noiDung: "Tài khoản \"\(DichVuDongBo.dungChung.tenDangNhap)\" chưa được Admin bật quyền 🌐 Web vệ tinh trong mục Quản trị tài khoản."
            )
            return
        }
        let vc = HopQuanLyWebVeTinhViewController(webUrlMacDinh: layLinkWebVeTinhCaNhan()) { [weak self] in
            self?.dongBoToanBoTuDMX275(imLang: true)
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func bamDanLichNhanVienNhanh() {
        guard DichVuDongBo.dungChung.choDungWeb else {
            hienThongBao(
                tieuDe: "🔒 Chưa cấp quyền Web vệ tinh",
                noiDung: "Tài khoản \"\(DichVuDongBo.dungChung.tenDangNhap)\" chưa được Admin bật quyền 🌐 Web vệ tinh trong mục Quản trị tài khoản."
            )
            return
        }
        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh.uppercased()
        var sanCo = ""
        if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           !clip.isEmpty && clip.count < 80000 && !clip.hasPrefix("http") {
            sanCo = clip
        }
        let kiemTraDan: ([String]) -> String? = { vals in
            let raw = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return raw.isEmpty ? "⚠️ Vui lòng dán bảng phân ca hoặc nhập ít nhất 1 tên nhân viên." : nil
        }
        let thucHienDan: (String, String) -> Void = { [weak self] raw, fallbackWeek in
            guard let self, !raw.isEmpty else { return }
            self.vongQuayDMX275.startAnimating()
            self.nutDanLichNVNhanh.isEnabled = false
            self.nhanTrangThaiDongBo.text = "⏳ Đang lưu & đồng bộ lịch Nhân viên lên cụm \(tenant)..."
            DichVuDongBo.dungChung.themNVWeb(bulkText: raw, fallbackWeek: fallbackWeek) { [weak self] res in
                guard let self else { return }
                self.vongQuayDMX275.stopAnimating()
                self.nutDanLichNVNhanh.isEnabled = true
                switch res {
                case .success(let ph):
                    let soNV = ph.staff?.count ?? 0
                    let cheDo = (ph.mode == "tsv") ? "bảng phân ca Excel" : "danh sách nhân viên"
                    let nhanTuan = (ph.week_label ?? "").isEmpty ? "" : " (\(ph.week_label ?? ""))"
                    self.dongBoToanBoTuDMX275(imLang: true)
                    self.hienThongBao(
                        tieuDe: "✅ Đã lưu Lịch Nhân viên",
                        noiDung: "Đã cập nhật \(cheDo)\(nhanTuan) gồm \(soNV) nhân viên cho cụm \(tenant) và tự động đồng bộ về App & Web.\n\nBấm “⚡ Phân lịch xoay vòng” nếu muốn chia lại ma trận phát tờ rơi theo lịch mới."
                    )
                case .failure(let loi):
                    self.capNhatGiaoDienMaTran()
                    self.hienThongBao(tieuDe: "Chưa lưu được lịch Nhân viên", noiDung: loi.localizedDescription)
                }
            }
        }
        hienHopThoaiDMX(
            tieuDe: "📋 Dán lịch làm việc Nhân viên",
            huongDan: "• Copy trực tiếp bảng phân ca 6 ca (Excel) từ MWG/ĐMX rồi dán vào ô dưới (tự nhận ngày nếu có dòng ngày đầu).\n• Hoặc dán danh sách tên NV (cách nhau dấu phẩy / xuống dòng).\n• Nếu bảng không có ngày tháng, chọn Tuần hiện tại hoặc Tuần tiếp theo.",
            cacTruong: [
                TruongNhapDMX(
                    nhan: "Bảng phân ca Excel hoặc danh sách tên NV (cụm \(tenant))",
                    goiY: "Dán bảng phân ca từ Excel hoặc nhập từng tên NV...",
                    giaTriMacDinh: sanCo,
                    laNhieuDong: true
                )
            ],
            cacNut: [
                NutHopThoaiDMX(
                    tieuDe: "📅 Lưu — Tuần hiện tại",
                    kieu: .chinh,
                    kiemTra: kiemTraDan,
                    khiBam: { vals in
                        thucHienDan((vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines), "current")
                    }
                ),
                NutHopThoaiDMX(
                    tieuDe: "⏭️ Lưu — Tuần tiếp theo",
                    kieu: .xanh,
                    kiemTra: kiemTraDan,
                    khiBam: { vals in
                        thucHienDan((vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines), "next")
                    }
                ),
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy)
            ]
        )
    }

    // MARK: - Cụm Web Vệ Tinh Riêng & Bản Nháp Tuyến

    private func capNhatTrangThaiQuyenChotTuyen() {
        let duocDungWeb = DichVuDongBo.dungChung.choDungWeb
        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh
        let soTuyenHienTai = keHoachMaTran?.cacTuyen.count ?? 0

        if duocDungWeb {
            khungQuyenChotTuyen.backgroundColor = BangMauBCTD.xanhDatNenDong
            khungQuyenChotTuyen.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.5).cgColor
            nhanQuyenChotTuyen.textColor = BangMauBCTD.xanhDatChu
            nhanQuyenChotTuyen.text = "🌐 Web riêng: ?w=\(tenant)  •  🛣️ \(soTuyenHienTai) tuyến (tự đồng bộ độc lập)"

            hangNutQuyen.isHidden = false
            hangNutQuyenDuoi.isHidden = false
            nutPhatHanhHoacGuiNhap.isHidden = false
            nutPhatHanhHoacGuiNhap.setTitle("🚀 Đẩy tuyến Web", for: .normal)
            nutPhatHanhHoacGuiNhap.setTitleColor(.white, for: .normal)
            nutPhatHanhHoacGuiNhap.backgroundColor = BangMauBCTD.xanhLaDam
            nutPhatHanhHoacGuiNhap.layer.borderWidth = 0

            nutMoBanNhapTuyen.isHidden = false
            nutMoBanNhapTuyen.setTitle("👥 PG/NV & Web", for: .normal)
            nutMoBanNhapTuyen.setTitleColor(.white, for: .normal)
            nutMoBanNhapTuyen.backgroundColor = BangMauBCTD.xanhChuDao
            nutMoBanNhapTuyen.layer.borderWidth = 0

            nutDanLichNVNhanh.isHidden = false
        } else {
            khungQuyenChotTuyen.backgroundColor = BangMauBCTD.nenThePhu
            khungQuyenChotTuyen.layer.borderColor = BangMauBCTD.vienThe.cgColor
            nhanQuyenChotTuyen.textColor = BangMauBCTD.chuPhu
            nhanQuyenChotTuyen.text = "🔒 Chưa cấp quyền Web vệ tinh • Liên hệ Admin bật 🌐 Web vệ tinh để có cụm PG & Check-in riêng"

            hangNutQuyen.isHidden = true
            hangNutQuyenDuoi.isHidden = true
            nutPhatHanhHoacGuiNhap.isHidden = true
            nutMoBanNhapTuyen.isHidden = true
            nutDanLichNVNhanh.isHidden = true
        }

        if duocDungWeb, let khWeb = keHoachChinhThucTuWeb, !khWeb.cacTuyen.isEmpty {
            nutTaiBanChinhThucTuWeb.isHidden = false
            nutTaiBanChinhThucTuWeb.setTitle("⬇️ Web (\(khWeb.cacTuyen.count)T)", for: .normal)
        } else {
            nutTaiBanChinhThucTuWeb.isHidden = true
        }

        if let preview = banNhapDangXemThu {
            khungXemThuBanNhap.isHidden = false
            nhanXemThuBanNhap.text = "👁️ Đang xem thử bản nháp “\(preview.draft.tieuDe)” của \(preview.draft.nguoiGuiTen) (\(preview.draft.soTuyen) tuyến • \(preview.draft.soBuoi) buổi)"
            nutDuyetBanNhapXemThu.isHidden = !duocDungWeb
        } else {
            khungXemThuBanNhap.isHidden = true
        }

        capNhatMenuCongDMX275()
        capNhatThanhTomTatBanDo()
    }

    @objc private func bamPhatHanhHoacGuiBanNhap() {
        guard DichVuDongBo.dungChung.choDungWeb else {
            hienThongBao(
                tieuDe: "🔒 Chưa cấp quyền Web vệ tinh",
                noiDung: "Tài khoản \"\(DichVuDongBo.dungChung.tenDangNhap)\" chưa được Admin bật quyền dùng Web vệ tinh riêng."
            )
            return
        }
        guard let kh = keHoachMaTran, !kh.cacTuyen.isEmpty else {
            hienThongBao(
                tieuDe: "Chưa có tuyến phát tờ rơi",
                noiDung: "Hãy bấm “⚡ Phân lịch xoay vòng” hoặc quét điểm & tạo tuyến trước."
            )
            return
        }
        if banNhapDangXemThu != nil {
            hienThongBao(
                tieuDe: "Đang xem thử bản nháp",
                noiDung: "Hãy bấm “✅ Duyệt & Áp dụng” hoặc “✖️ Thoát xem thử” trên thanh vàng ở Tab Bản đồ trước."
            )
            return
        }

        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh.uppercased()
        hienHopXacNhanDMX(
            tieuDe: "🚀 Đẩy \(kh.cacTuyen.count) tuyến lên Web riêng (\(tenant))?",
            noiDung: "Web vệ tinh cụm \(tenant) sẽ cập nhật đúng \(kh.cacTuyen.count) tuyến và \(kh.cacO.count) buổi phân công cho PG/NV check-in (không ảnh hưởng các tài khoản khác).",
            nutXacNhan: "Đẩy lên Web riêng"
        ) { [weak self] in
            self?.dongBoLichLenDMX275Nen(hienKetQua: true)
        }
    }

    private func moHopGuiBanNhap() {
        guard let kh = keHoachMaTran, !kh.cacTuyen.isEmpty else {
            hienThongBao(tieuDe: "Chưa có tuyến để gửi nháp", noiDung: "Hãy chia tuyến trước rồi bấm gửi bản nháp.")
            return
        }
        let macDinhTD = kh.nhanTuan.isEmpty ? "Bản nháp \(kh.cacTuyen.count) tuyến" : "\(kh.nhanTuan) (\(kh.cacTuyen.count) tuyến)"
        hienHopThoaiDMX(
            tieuDe: "📝 Gửi bản nháp chia tuyến",
            huongDan: "Gửi \(kh.cacTuyen.count) tuyến • \(kh.cacO.count) buổi để “\(nguoiChotTuyenHienTai)” xem trên bản đồ và duyệt áp dụng lên web DMX275.",
            cacTruong: [
                TruongNhapDMX(nhan: "Tiêu đề bản nháp", goiY: "VD: Bản nháp chia \(kh.cacTuyen.count) tuyến tuần này", giaTriMacDinh: macDinhTD),
                TruongNhapDMX(nhan: "Ghi chú thêm (tùy chọn)", goiY: "Ghi chú cho \(nguoiChotTuyenHienTai)")
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(tieuDe: "Gửi bản nháp", kieu: .chinh, khiBam: { [weak self] vals in
                    guard let self else { return }
                    let tieuDe = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let ghiChu = (vals.count > 1 ? vals[1] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let dau = self.danhSachTamDangChonDeQuet().first?.toaDo ?? self.tamQuet
                    self.vongQuayDMX275.startAnimating()
                    BoDongBoCheckInPWA.dungChung.guiBanNhapLichPhanTuyen(
                        keHoach: kh,
                        tamToaDo: dau,
                        tieuDe: tieuDe.isEmpty ? "Bản nháp \(kh.cacTuyen.count) tuyến" : tieuDe,
                        ghiChu: ghiChu
                    ) { [weak self] res in
                        guard let self else { return }
                        self.vongQuayDMX275.stopAnimating()
                        switch res {
                        case .success(let msg):
                            self.nhanTrangThaiDongBo.text = "📝 Đã gửi bản nháp (\(kh.cacTuyen.count) tuyến) chờ \(self.nguoiChotTuyenHienTai) duyệt"
                            self.hienThongBao(tieuDe: "✅ Đã gửi bản nháp", noiDung: msg)
                        case .failure(let loi):
                            self.hienThongBao(tieuDe: "Chưa gửi được bản nháp", noiDung: loi.localizedDescription)
                        }
                    }
                })
            ]
        )
    }

    @objc private func bamMoHopBanNhapTuyen() {
        let vc = HopBanNhapTuyenToRoiViewController(
            khiXemThuBanNhap: { [weak self] draft, kh in
                self?.batDauXemThuBanNhap(draft: draft, keHoach: kh)
            },
            khiDuyetThanhCong: { [weak self] draft, kh in
                self?.apDungBanNhapDaDuyet(draft: draft, keHoach: kh)
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    private func batDauXemThuBanNhap(draft: DichVuDongBo.BanNhapTuyenToRoiDMX, keHoach: KeHoachMaTranTuan) {
        let banGocTruocDo = banNhapDangXemThu?.keHoachTruocDo ?? keHoachMaTran
        banNhapDangXemThu = (draft: draft, keHoachTruocDo: banGocTruocDo)
        keHoachMaTran = keHoach
        tuyenDangLocTrenBanDo = nil
        capNhatGiaoDienMaTran()
        capNhatTrangThaiQuyenChotTuyen()
        chuyenSangTabBanDoVaCuonDenBanDo()
    }

    @objc private func bamThoatXemThuBanNhap() {
        guard let preview = banNhapDangXemThu else { return }
        banNhapDangXemThu = nil
        keHoachMaTran = preview.keHoachTruocDo
        if let khCu = preview.keHoachTruocDo {
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khCu)
        }
        tuyenDangLocTrenBanDo = nil
        capNhatGiaoDienMaTran()
    }

    @objc private func bamDuyetBanNhapDangXemThu() {
        guard let preview = banNhapDangXemThu else { return }
        let draft = preview.draft
        let khXem = keHoachMaTran
        let ac = UIAlertController(
            title: "✅ Duyệt & Áp dụng bản nháp này?",
            message: "Bản nháp “\(draft.tieuDe)” (\(draft.soTuyen) tuyến • do \(draft.nguoiGuiTen) gửi) sẽ trở thành tuyến chính thức trên web DMX275 ngay lập tức.",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "Duyệt & Phát hành", style: .default) { [weak self] _ in
            guard let self else { return }
            self.vongQuayDMX275.startAnimating()
            DichVuDongBo.dungChung.duyetBanNhapToRoi(draftId: draft.id) { [weak self] res in
                guard let self else { return }
                self.vongQuayDMX275.stopAnimating()
                switch res {
                case .success:
                    self.apDungBanNhapDaDuyet(draft: draft, keHoach: khXem)
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa duyệt được", noiDung: loi.localizedDescription)
                }
            }
        })
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(ac, animated: true)
    }

    private func apDungBanNhapDaDuyet(draft: DichVuDongBo.BanNhapTuyenToRoiDMX, keHoach: KeHoachMaTranTuan?) {
        banNhapDangXemThu = nil
        if let kh = keHoach {
            keHoachMaTran = kh
            keHoachChinhThucTuWeb = kh
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
        }
        tuyenDangLocTrenBanDo = nil
        capNhatGiaoDienMaTran()
        capNhatTrangThaiQuyenChotTuyen()
        dongBoToanBoTuDMX275(imLang: true)
        hienThongBao(
            tieuDe: "✅ Đã duyệt & Áp dụng lên Web",
            noiDung: "Bản nháp “\(draft.tieuDe)” (\(draft.soTuyen) tuyến • do \(draft.nguoiGuiTen) gửi) đã được phát hành chính thức lên web DMX275."
        )
    }

    @objc private func bamTaiBanChinhThucTuWeb() {
        guard let khWeb = keHoachChinhThucTuWeb, !khWeb.cacTuyen.isEmpty else {
            hienThongBao(tieuDe: "Chưa có bản chính thức trên web", noiDung: "Hãy bấm “🔄 Đồng bộ” để kiểm tra lại tuyến đang phát hành trên DMX275.")
            return
        }
        let nguoiStr = (nguoiCapNhatWebGanNhat?.isEmpty == false) ? nguoiCapNhatWebGanNhat! : nguoiChotTuyenHienTai
        let ac = UIAlertController(
            title: "⬇️ Tải bản tuyến chính thức từ web?",
            message: "Thay thế tuyến hiện tại trên máy bằng \(khWeb.cacTuyen.count) tuyến chính thức đang chạy trên DMX275 (cập nhật bởi \(nguoiStr)).",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "Tải về máy", style: .default) { [weak self] _ in
            guard let self else { return }
            self.banNhapDangXemThu = nil
            self.keHoachMaTran = khWeb
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khWeb)
            self.tuyenDangLocTrenBanDo = nil
            self.capNhatGiaoDienMaTran()
            self.capNhatTrangThaiQuyenChotTuyen()
            self.chuyenSangTabBanDoVaCuonDenBanDo()
        })
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(ac, animated: true)
    }

    private func moHopDoiLinkCongDMX275() {
        let ac = UIAlertController(
            title: "Địa chỉ cổng DMX275",
            message: "Nhập link Cloudflare Pages hoặc tên miền riêng của DMX275 để copy/mở nhanh cho PG & NV.",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = KhoMaTranPhatToRoi.linkCongDMX275MacDinh
            tf.text = KhoMaTranPhatToRoi.dungChung.layLinkCongDMX275()
            tf.keyboardType = .URL
            tf.autocapitalizationType = .none
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self, weak ac] _ in
            let raw = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if raw.isEmpty || raw.lowercased().hasPrefix("https://") {
                KhoMaTranPhatToRoi.dungChung.luuLinkCongDMX275(raw)
                self?.capNhatMenuCongDMX275()
            } else {
                self?.hienThongBao(tieuDe: "Đường dẫn chưa hợp lệ", noiDung: "Vui lòng nhập link bắt đầu bằng https://")
            }
        })
        ac.addAction(UIAlertAction(title: "Mặc định", style: .default) { [weak self] _ in
            KhoMaTranPhatToRoi.dungChung.luuLinkCongDMX275("")
            self?.capNhatMenuCongDMX275()
        })
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(ac, animated: true)
    }

    private func capNhatMenuChonTuanPG() {
        if !danhSachKhoiPG.isEmpty {
            nutChonTuanPG.isHidden = false
            let dangChon = khoiLichPG?.tenTuan ?? danhSachKhoiPG.first?.tenTuan ?? "Chọn tuần"
            let slChon = khoiLichPG?.danhSachNguoi.count ?? 0
            nutChonTuanPG.setTitle("\(dangChon) (\(slChon) PG) ▾", for: .normal)
            nutChonTuanPG.menu = UIMenu(title: "Chọn tuần lịch PG (DMX275)", children: danhSachKhoiPG.map { khoi in
                let isSelected = (khoi.id == khoiLichPG?.id)
                let moTaSL = khoi.danhSachNguoi.isEmpty ? "Chưa đăng ký ca" : "\(khoi.danhSachNguoi.count) PG"
                let title = "\(khoi.tenTuan) — \(moTaSL)"
                return UIAction(title: title, state: isSelected ? .on : .off) { [weak self] _ in
                    guard let self else { return }
                    self.khoiLichPG = khoi
                    KhoMaTranPhatToRoi.dungChung.luuKhoiPG(khoi)
                    let pgKey = khoi.id.replacingOccurrences(of: "cf_pg_", with: "")
                    if let nvKhop = self.danhSachKhoiNV.first(where: { !pgKey.isEmpty && $0.id == "cf_nv_\(pgKey)" }) {
                        self.khoiLichNV = nvKhop
                        KhoMaTranPhatToRoi.dungChung.luuKhoiNV(nvKhop)
                    }
                    if khoi.danhSachNguoi.isEmpty {
                        self.capNhatGiaoDienMaTran()
                        self.hienThongBao(
                            tieuDe: "Tuần này chưa có PG đăng ký",
                            noiDung: "\(khoi.tenTuan) hiện chưa có PG đăng ký ca trên cổng DMX275. Hãy nhắc PG vào web DMX275 đăng ký rồi bấm “🔄 Đồng bộ”."
                        )
                    } else {
                        self.bamTaoMaTranXoayVong()
                    }
                }
            })
        } else {
            nutChonTuanPG.isHidden = true
        }
    }

    private func capNhatMenuCauHinhPhanTuyen() {
        capNhatMenuChonTuanPG()
        capNhatMenuCongDMX275()

        nutChonSoPG.setTitle("👩‍💼 PG: \(cauHinhPhanTuyen.soPGMoiTuyen)/tuyến ▾", for: .normal)
        nutChonSoPG.menu = UIMenu(title: "Số PG phát trên mỗi tuyến", children: (0...5).map { so in
            UIAction(title: so == 0 ? "0 PG (không gán PG)" : "\(so) PG / tuyến", state: (so == cauHinhPhanTuyen.soPGMoiTuyen) ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.cauHinhPhanTuyen.soPGMoiTuyen = so
                KhoMaTranPhatToRoi.dungChung.luuCauHinhPhanTuyen(self.cauHinhPhanTuyen)
                self.bamTaoMaTranXoayVong()
            }
        })

        nutChonSoNV.setTitle("🧑‍🔧 NV: \(cauHinhPhanTuyen.soNVMoiTuyen)/tuyến ▾", for: .normal)
        nutChonSoNV.menu = UIMenu(title: "Số NV siêu thị phát trên mỗi tuyến", children: (0...5).map { so in
            UIAction(title: so == 0 ? "0 NV (không gán NV)" : "\(so) NV / tuyến", state: (so == cauHinhPhanTuyen.soNVMoiTuyen) ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.cauHinhPhanTuyen.soNVMoiTuyen = so
                KhoMaTranPhatToRoi.dungChung.luuCauHinhPhanTuyen(self.cauHinhPhanTuyen)
                self.bamTaoMaTranXoayVong()
            }
        })

        let tieuDeTuyen = cauHinhPhanTuyen.soTuyenMongMuon == 0
            ? "Tự động"
            : "\(cauHinhPhanTuyen.soTuyenMongMuon) tuyến"
        nutChonSoTuyen.setTitle("🛣️ \(tieuDeTuyen) ▾", for: .normal)
        let cacMucTuyen = [0, 1, 2, 3, 4, 5, 6, 8]
        let actionSoTuyen: [UIAction] = cacMucTuyen.map { st in
            let title = st == 0 ? "Tự động theo số nhân sự/tuyến" : "Chia \(st) tuyến quanh siêu thị"
            return UIAction(title: title, state: (st == cauHinhPhanTuyen.soTuyenMongMuon) ? .on : .off) { [weak self] _ in
                self?.apDungSoTuyenChiaTuDong(st)
            }
        }
        nutChonSoTuyen.menu = UIMenu(title: "Chế độ chia tuyến phát tờ rơi", children: actionSoTuyen)
        nutChonSoTuyenQuet.setTitle("\(tieuDeTuyen) ▾", for: .normal)
        nutChonSoTuyenQuet.menu = UIMenu(title: "Chọn số tuyến chia tự động khi quét", children: actionSoTuyen)
        capNhatNutSoTuyenQuetNhanh()

        let bkPhatHieuLuc = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        let nhanBanKinhPhat = cauHinhPhanTuyen.banKinhPhatToRoiMet <= 0
            ? "Quét (\(BoDanDuongTuyenThucTe.dinhDangKhoangCach(banKinhMet)))"
            : BoDanDuongTuyenThucTe.dinhDangKhoangCach(bkPhatHieuLuc)
        nutChonBanKinhToRoi.setTitle("🎯 \(nhanBanKinhPhat) ▾", for: .normal)
        let cacMucBanKinh: [(Double, String)] = [
            (0, "Theo bán kính quét (\(BoDanDuongTuyenThucTe.dinhDangKhoangCach(banKinhMet)))"),
            (500, "500 m (quanh sát siêu thị)"),
            (1000, "1 km"),
            (1500, "1.5 km"),
            (2000, "2 km"),
            (3000, "3 km"),
            (5000, "5 km")
        ]
        var actionBanKinh: [UIAction] = cacMucBanKinh.map { (giaTri, tieuDe) in
            let dangChon = (giaTri == 0 && cauHinhPhanTuyen.banKinhPhatToRoiMet <= 0)
                || (giaTri > 0 && abs(cauHinhPhanTuyen.banKinhPhatToRoiMet - giaTri) < 1)
            return UIAction(title: tieuDe, state: dangChon ? .on : .off) { [weak self] _ in
                self?.apDungBanKinhPhatToRoi(giaTri)
            }
        }
        actionBanKinh.append(UIAction(title: "✏️ Nhập bán kính phát tùy chỉnh (mét)...") { [weak self] _ in
            self?.moHopNhapBanKinhPhatTuyChinh()
        })
        nutChonBanKinhToRoi.menu = UIMenu(title: "Chọn bán kính phát tờ rơi", children: actionBanKinh)
        nutChonBanKinhPhatQuet.setTitle("\(nhanBanKinhPhat) ▾", for: .normal)
        nutChonBanKinhPhatQuet.menu = UIMenu(title: "Chọn bán kính phát tờ rơi", children: actionBanKinh)
        capNhatNutBanKinhPhatNhanh()
        capNhatTrangThaiThuGonCauHinhTuyen(dongBoHoa: false)
        capNhatThanhTomTatBanDo()
    }

    private func apDungBanKinhPhatToRoi(_ met: Double) {
        cauHinhPhanTuyen.banKinhPhatToRoiMet = (met <= 0) ? 0 : max(200, min(20000, met))
        KhoMaTranPhatToRoi.dungChung.luuCauHinhPhanTuyen(cauHinhPhanTuyen)
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)

        if !tatCaDiaDiem.isEmpty {
            let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
            let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
            BoToiUuTuyenPhatToRoi.dungChung.tinhTuyenHieuQuaNhat(
                tam: dau,
                tenDiemXuatPhat: tenXuatPhatHienTai(),
                danhSach: tatCaDiaDiem,
                banKinhMet: bkPhat
            ) { [weak self] tuyen in
                guard let self else { return }
                self.ketQuaTuyen = tuyen
                self.capNhatKhungTuyenPhatToRoi()
                self.luuKetQuaQuetVaoBoNho(thongBao: self.nhanTrangThaiQuet.text ?? self.thongBaoQuetLuu)
            }
        }
        bamTaoMaTranXoayVong()
    }

    private func moHopNhapBanKinhPhatTuyChinh() {
        let bkHien = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        hienHopThoaiDMX(
            tieuDe: "🎯 Bán kính phát tờ rơi (mét)",
            huongDan: "Nhập phạm vi phát tờ rơi quanh siêu thị từ 200m đến 20.000m (có thể nhỏ hơn bán kính quét để gom tuyến tập trung hơn).",
            cacTruong: [
                TruongNhapDMX(nhan: "Bán kính (mét)", goiY: "VD: 1200", giaTriMacDinh: "\(Int(bkHien))", khongVietHoa: true)
            ],
            cacNut: [
                NutHopThoaiDMX(
                    tieuDe: "Áp dụng",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let so = Double((vals.first ?? "").filter { $0.isNumber }) ?? 0
                        return (so >= 200 && so <= 20000) ? nil : "⚠️ Vui lòng nhập từ 200m đến 20.000m."
                    },
                    khiBam: { [weak self] vals in
                        let so = Double((vals.first ?? "").filter { $0.isNumber }) ?? 0
                        self?.apDungBanKinhPhatToRoi(so)
                    }
                ),
                NutHopThoaiDMX(tieuDe: "Dùng theo bán kính quét", kieu: .xanh, khiBam: { [weak self] _ in
                    self?.apDungBanKinhPhatToRoi(0)
                }),
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy)
            ]
        )
    }

    @objc private func bamTaoMaTranXoayVong() {
        taoMaTranXoayVong(buocTaoLaiTuyenTuDong: false)
    }

    private func taoMaTranXoayVong(buocTaoLaiTuyenTuDong: Bool) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let tenXuatPhat = tenXuatPhatHienTai()
        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        let soDiemNong = tatCaDiaDiem.filter { $0.loai != .heThongMWG && $0.khoangCachMet <= bkPhat + 25.0 }.count
        let soTuyenCanChia = BoLapMaTranToRoiXoayVong.tinhSoTuyenTuDong(
            khoiPG: khoiLichPG,
            khoiNV: khoiLichNV,
            cauHinh: cauHinhPhanTuyen,
            soDiemNong: soDiemNong
        )

        let cacTuyen: [TuyenPhatToRoiMaTran]
        if !buocTaoLaiTuyenTuDong, daChinhSuaTuyenThuCong, let cu = keHoachMaTran, !cu.cacTuyen.isEmpty {
            // Bảo toàn 100% các tuyến phát tờ rơi người dùng đã tự chỉnh sửa!
            cacTuyen = cu.cacTuyen
        } else if !tatCaDiaDiem.isEmpty {
            cacTuyen = BoLapMaTranToRoiXoayVong.taoCacTuyenTuKetQuaQuet(
                tamLat: dau.latitude,
                tamLon: dau.longitude,
                danhSach: tatCaDiaDiem,
                banKinhMet: bkPhat,
                soTuyenMongMuon: soTuyenCanChia,
                tenDiemXuatPhat: tenXuatPhat
            )
        } else if let cu = keHoachMaTran, !cu.cacTuyen.isEmpty, (daChinhSuaTuyenThuCong || cu.cacTuyen.count == soTuyenCanChia) {
            cacTuyen = cu.cacTuyen
        } else {
            cacTuyen = BoLapMaTranToRoiXoayVong.taoCacTuyenTuKetQuaQuet(
                tamLat: dau.latitude,
                tamLon: dau.longitude,
                danhSach: [],
                banKinhMet: bkPhat,
                soTuyenMongMuon: soTuyenCanChia,
                tenDiemXuatPhat: tenXuatPhat
            )
        }

        let kh = BoLapMaTranToRoiXoayVong.lapMaTranTuan(
            cacTuyen: cacTuyen,
            khoiPG: khoiLichPG,
            khoiNV: khoiLichNV,
            cauHinh: cauHinhPhanTuyen,
            giuTrangThaiCu: keHoachMaTran
        )
        keHoachMaTran = kh
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        capNhatKhungTuyenPhatToRoi()
        capNhatGiaoDienMaTran()
        dongBoDuongThucTeChoCacTuyen()
        dongBoLichLenDMX275Nen()
    }

    /// Tự động bám sát đường đi thực tế trên bản đồ + chỉ dẫn rẽ trái/phải + thời gian xe máy/đi bộ cho toàn bộ tuyến
    private func dongBoDuongThucTeChoCacTuyen() {
        guard let kh = keHoachMaTran else { return }
        let canCapNhat = kh.cacTuyen.filter { $0.cacToaDo.count >= 2 && !$0.laDuongThucTe }
        guard !canCapNhat.isEmpty else { return }

        phienDanDuongID += 1
        let phienHienTai = phienDanDuongID
        let tenXuatPhat = tenXuatPhatHienTai()

        BoDanDuongTuyenThucTe.dungChung.capNhatDuongThucTeChoTatCaTuyen(
            cacTuyen: canCapNhat,
            tenDiemXuatPhat: tenXuatPhat,
            capNhatTungTuyen: { [weak self] tuyenDaBamDuong in
                guard let self, self.phienDanDuongID == phienHienTai,
                      var khMoi = self.keHoachMaTran,
                      let idx = khMoi.cacTuyen.firstIndex(where: { $0.id == tuyenDaBamDuong.id }) else { return }
                khMoi.cacTuyen[idx] = tuyenDaBamDuong
                self.keHoachMaTran = khMoi
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(khMoi)
                self.veLaiGhimVaTuyenTrenBanDo()
                self.capNhatKhungTuyenPhatToRoi()
            },
            hoanTatTatCa: { [weak self] in
                guard let self, self.phienDanDuongID == phienHienTai else { return }
                self.capNhatKhungTuyenPhatToRoi()
                self.capNhatGiaoDienMaTran()
                self.dongBoLichLenDMX275Nen()
            }
        )
    }

    @objc private func doiBoLocMaTran() {
        capNhatGiaoDienMaTran()
    }

    @objc private func bamDanhDauDaPhat(_ sender: UIButton) {
        guard var kh = keHoachMaTran, let idO = sender.accessibilityIdentifier,
              let idx = kh.cacO.firstIndex(where: { $0.id == idO }) else { return }
        kh.cacO[idx].daPhat.toggle()
        keHoachMaTran = kh
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
        capNhatGiaoDienMaTran()
        dongBoLichLenDMX275Nen()
    }

    private func capNhatGiaoDienMaTran() {
        capNhatNutNhacChuNhat()
        capNhatMenuCauHinhPhanTuyen()
        capNhatTrangThaiQuyenChotTuyen()

        let soPG = khoiLichPG?.danhSachNguoi.count ?? 0
        let soNV = khoiLichNV?.danhSachNguoi.count ?? 0
        let soCI = dsCheckInPWA.count
        let tgCuoi = KhoCheckInPWADongBo.dungChung.lanDongBoCuoi
        if soPG == 0 && soNV == 0 && soCI == 0 {
            nhanTrangThaiDongBo.text = "Chưa có dữ liệu lịch — bấm Đồng bộ"
        } else {
            let mocTG = tgCuoi.isEmpty ? "" : " • \(tgCuoi)"
            nhanTrangThaiDongBo.text = "\(soPG) PG • \(soNV) NV • \(soCI) check-in\(mocTG)"
        }

        let nguongGPS = cauHinhPhanTuyen.nguongKiemSoatMet
        let dsSaiToanBo = BoKiemTraViTriPhatToRoi.locCacCheckInSaiDiem(
            trong: dsCheckInPWA,
            keHoach: keHoachMaTran,
            nguongMet: nguongGPS
        )
        let soSai = dsSaiToanBo.count
        if soSai > 0 {
            nutKiemSoatTuan.setTitle("📋 Theo buổi (\(soSai) sai)", for: .normal)
            nutKiemSoatTuan.backgroundColor = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
        } else {
            nutKiemSoatTuan.setTitle("📋 Theo buổi", for: .normal)
            nutKiemSoatTuan.backgroundColor = BangMauBCTD.xanhLaDam
        }
        chonLocMaTran.setTitle(soSai > 0 ? "🚨 Sai (\(soSai))" : "🚨 Sai điểm", forSegmentAt: 3)
        capNhatNutCheDoTrangThaiPhat()
        capNhatThanhTomTatBanDo()
        capNhatTabKiemSoat()

        let bangThang = KhoSoXoayTuaThang.dungChung.layBangThang()
        let daPhatThang = bangThang.filter { !$0.cacTuanDaPhat.isEmpty }.count
        let chuaPhatThang = bangThang.filter { $0.cacTuanDaPhat.isEmpty }
        var phanTomTat: [String] = []
        if let kh = keHoachMaTran, kh.tongPGCoLich > 0 {
            phanTomTat.append("✅ Đã phân \(kh.tongPGDaPhan)/\(kh.tongPGCoLich) PG")
        }
        if !bangThang.isEmpty {
            if chuaPhatThang.isEmpty {
                phanTomTat.append("🏆 \(KhoSoXoayTuaThang.nhanThangHienTai()): đủ 100% (\(daPhatThang)/\(bangThang.count))")
            } else {
                phanTomTat.append("📊 \(KhoSoXoayTuaThang.nhanThangHienTai()): \(daPhatThang)/\(bangThang.count) người (còn \(chuaPhatThang.count))")
            }
        }
        let laChuNhat = (Calendar(identifier: .gregorian).component(.weekday, from: Date()) == 1)
        if laChuNhat {
            phanTomTat.append("📌 Chủ nhật: bấm Đồng bộ lấy lịch tuần tới")
        }
        nhanTomTatXoayVong.text = phanTomTat.joined(separator: " • ")
        nhanTomTatXoayVong.isHidden = phanTomTat.isEmpty

        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatKhungChiTietTuyenDangChon()
        capNhatMenuVaKhungLocNhanSu()
        veLaiGhimVaTuyenTrenBanDo()

        nganDanhSachMaTran.arrangedSubviews.forEach {
            nganDanhSachMaTran.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard let kh = keHoachMaTran else {
            nhanNhacTuyenChuaPhat.text = "☁️ Bấm “🔄 Đồng bộ” để tải lịch PG, NV & Check-in từ DMX275 (Cloudflare D1 + R2)."
            nhanNhacTuyenChuaPhat.textColor = BangMauBCTD.xanhChuDaoDam
            khungNhacTuyen.backgroundColor = BangMauBCTD.nenHeaderPhu
            return
        }

        // Tính các tuyến chưa phát (chỉ tính hoàn thành nếu đã tick thủ công hoặc có check-in PWA ĐÚNG điểm!)
        let checkInTheoO: [String: [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)]] = Dictionary(
            kh.cacO.map { o in
                (o.id, BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(o: o, keHoach: kh, trong: self.dsCheckInPWA, nguongMet: nguongGPS))
            },
            uniquingKeysWith: { dau, _ in dau }
        )
        let oHoanThanh: (OMaTranPhatToRoi) -> Bool = { o in
            let ds = checkInTheoO[o.id] ?? []
            return o.daPhat || ds.contains(where: { !$0.ketQua.laSaiViTri })
        }
        let oCoSaiDiem: (OMaTranPhatToRoi) -> Bool = { o in
            let ds = checkInTheoO[o.id] ?? []
            if ds.contains(where: { $0.ketQua.laSaiViTri }) { return true }
            let dsBC = KhoBangChungPhatToRoi.dungChung.layBangChung(choOId: o.id)
            return dsBC.contains(where: { !$0.trangThaiViTri.hopLe })
        }
        let tuyenDaPhatIDs = Set(kh.cacO.filter(oHoanThanh).map { $0.tuyenId })
        let tuyenChuaPhat = kh.cacTuyen.filter { !tuyenDaPhatIDs.contains($0.id) }
        let soBuoiChuaPhat = kh.cacO.filter { !oHoanThanh($0) }.count

        let canhBaoSaiStr: String? = {
            guard !dsSaiToanBo.isEmpty else { return nil }
            let tomTatTen = dsSaiToanBo.prefix(3).map { "\($0.banGhi.tenSachKhongNgoac) (\($0.ketQua.nhanGhimNgan))" }.joined(separator: ", ")
            let them = dsSaiToanBo.count > 3 ? " +\(dsSaiToanBo.count - 3) nữa" : ""
            return "🚨 Phát hiện \(dsSaiToanBo.count) lượt phát SAI TUYẾN/LỆCH ĐIỂM: \(tomTatTen)\(them)"
        }()

        if let cb = canhBaoSaiStr {
            let dongPhu = tuyenChuaPhat.isEmpty
                ? "✅ Đã phủ đủ \(kh.cacTuyen.count) tuyến, nhưng cần kiểm tra các điểm sai trên."
                : "⚠️ Còn \(tuyenChuaPhat.count)/\(kh.cacTuyen.count) tuyến chưa xong (\(soBuoiChuaPhat) buổi)."
            nhanNhacTuyenChuaPhat.text = "\(cb)\n\(dongPhu)"
            nhanNhacTuyenChuaPhat.textColor = BangMauBCTD.doYeuChu
            khungNhacTuyen.backgroundColor = BangMauBCTD.doYeuPill
        } else if tuyenChuaPhat.isEmpty {
            nhanNhacTuyenChuaPhat.text = "✅ Đã phủ kín toàn bộ \(kh.cacTuyen.count) tuyến tờ rơi tuần này! (0 lượt sai điểm)"
            nhanNhacTuyenChuaPhat.textColor = BangMauBCTD.xanhDatChu
            khungNhacTuyen.backgroundColor = BangMauBCTD.xanhDatPill
        } else {
            let tenChuaPhat = tuyenChuaPhat.map { $0.ten }.joined(separator: " • ")
            nhanNhacTuyenChuaPhat.text = "⚠️ Còn \(tuyenChuaPhat.count)/\(kh.cacTuyen.count) tuyến chưa xong (\(soBuoiChuaPhat) buổi): \(tenChuaPhat)"
            nhanNhacTuyenChuaPhat.textColor = BangMauBCTD.doYeuChu
            khungNhacTuyen.backgroundColor = BangMauBCTD.doYeuPill
        }

        var dsHien: [OMaTranPhatToRoi]
        switch chonLocMaTran.selectedSegmentIndex {
        case 1: dsHien = kh.cacO.filter { !oHoanThanh($0) }
        case 2: dsHien = kh.cacO.filter { oHoanThanh($0) }
        case 3: dsHien = kh.cacO.filter { oCoSaiDiem($0) }
        default: dsHien = kh.cacO
        }

        if let tenLoc = tenNhanSuDangLoc, !tenLoc.isEmpty {
            let key = KhoCheckInPWADongBo.tenChuanHoaKhongCa(tenLoc)
            dsHien = dsHien.filter { o in
                let all = (o.danhSachPG + o.danhSachNV).map { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) }
                return all.contains(where: { $0 == key || $0.contains(key) || key.contains($0) })
            }
        }

        if dsHien.isEmpty {
            let lb = UILabel()
            lb.text = tenNhanSuDangLoc != nil ? "Không có buổi nào của nhân sự này trong bộ lọc." : "Không có buổi nào thuộc bộ lọc này."
            lb.font = .systemFont(ofSize: 12, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            lb.lineBreakMode = .byWordWrapping
            lb.adjustsFontSizeToFitWidth = false
            nganDanhSachMaTran.addArrangedSubview(lb)
            return
        }

        for o in dsHien {
            nganDanhSachMaTran.addArrangedSubview(taoDongMaTran(o))
        }
    }

    private func capNhatMenuVaKhungLocNhanSu() {
        var dsTenPG: [String] = []
        var dsTenNV: [String] = []
        var daCo = Set<String>()

        func themTen(_ raw: String, laPG: Bool) {
            let sach = raw.components(separatedBy: "(").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? raw
            let k = BoPhanTichLichCaExcel.chuanHoa(sach)
            guard !k.isEmpty, !daCo.contains(k) else { return }
            daCo.insert(k)
            if laPG { dsTenPG.append(sach) } else { dsTenNV.append(sach) }
        }

        if let kh = keHoachMaTran {
            for o in kh.cacO {
                for p in o.danhSachPG { themTen(p, laPG: true) }
                for n in o.danhSachNV { themTen(n, laPG: false) }
            }
        }
        for p in (khoiLichPG?.danhSachNguoi ?? []) { themTen(p.ten, laPG: true) }
        for n in (khoiLichNV?.danhSachNguoi ?? []) { themTen(n.ten, laPG: false) }

        var actions: [UIAction] = [
            UIAction(title: "👥 Tất cả PG & Nhân viên", state: (tenNhanSuDangLoc == nil) ? .on : .off) { [weak self] _ in
                self?.chonNhanSuXemLich(nil)
            }
        ]

        let kh = keHoachMaTran
        for ten in dsTenPG {
            let key = BoPhanTichLichCaExcel.chuanHoa(ten)
            let buoi = kh?.cacO.filter { o in o.danhSachPG.contains(where: { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) == key }) } ?? []
            let moTa = buoi.isEmpty ? "Chưa phân buổi" : buoi.map { $0.tenTuyen }.joined(separator: ", ")
            actions.append(UIAction(title: "👩‍💼 [PG] \(ten) — \(moTa)", state: (tenNhanSuDangLoc == ten) ? .on : .off) { [weak self] _ in
                self?.chonNhanSuXemLich(ten)
            })
        }
        for ten in dsTenNV {
            let key = BoPhanTichLichCaExcel.chuanHoa(ten)
            let buoi = kh?.cacO.filter { o in o.danhSachNV.contains(where: { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) == key }) } ?? []
            let moTa = buoi.isEmpty ? "Chưa phân buổi" : buoi.map { $0.tenTuyen }.joined(separator: ", ")
            actions.append(UIAction(title: "🧑‍🔧 [NV] \(ten) — \(moTa)", state: (tenNhanSuDangLoc == ten) ? .on : .off) { [weak self] _ in
                self?.chonNhanSuXemLich(ten)
            })
        }

        nutLocNhanSuMaTran.menu = UIMenu(title: "Chọn PG / Nhân viên xem tuyến & lịch phát", children: actions)
        if let ten = tenNhanSuDangLoc {
            let tenNgan = ten.components(separatedBy: " ").last ?? ten
            nutLocNhanSuMaTran.setTitle("👤 \(tenNgan) ▾", for: .normal)
        } else {
            nutLocNhanSuMaTran.setTitle("👤 Lọc PG/NV ▾", for: .normal)
        }

        // Dựng thẻ lịch & tuyến riêng cho nhân sự đang chọn
        nganLichNhanSuChon.arrangedSubviews.forEach {
            nganLichNhanSuChon.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        guard let tenChon = tenNhanSuDangLoc, !tenChon.isEmpty else {
            khungLichNhanSuChon.isHidden = true
            return
        }

        khungLichNhanSuChon.isHidden = false
        let key = KhoCheckInPWADongBo.tenChuanHoaKhongCa(tenChon)
        let cacBuoi = (kh?.cacO ?? []).filter { o in
            (o.danhSachPG + o.danhSachNV).contains { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) == key }
        }
        let dsCheckInNguoi = KhoCheckInPWADongBo.locCheckIn(choTenNguoi: tenChon, soThuTuTuyen: nil, trong: dsCheckInPWA)

        let lbHead = UILabel()
        lbHead.text = "👤 LỊCH & TUYẾN PHÁT TỜ RƠI CỦA \(tenChon.uppercased())"
        lbHead.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbHead.textColor = BangMauBCTD.xanhChuDaoDam
        lbHead.numberOfLines = 0
        lbHead.lineBreakMode = .byWordWrapping
        lbHead.adjustsFontSizeToFitWidth = false

        let nutBoLoc = UIButton(type: .system)
        nutBoLoc.setTitle("✖️ Bỏ lọc", for: .normal)
        nutBoLoc.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutBoLoc.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutBoLoc.backgroundColor = BangMauBCTD.doYeuPill
        nutBoLoc.layer.cornerRadius = 7
        nutBoLoc.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutBoLoc.setContentHuggingPriority(.required, for: .horizontal)
        nutBoLoc.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutBoLoc.addAction(UIAction { [weak self] _ in
            self?.chonNhanSuXemLich(nil)
        }, for: .touchUpInside)

        let hangHead = UIStackView(arrangedSubviews: [lbHead, UIView(), nutBoLoc])
        hangHead.axis = .horizontal
        hangHead.alignment = .center
        hangHead.spacing = 6
        nganLichNhanSuChon.addArrangedSubview(hangHead)

        if cacBuoi.isEmpty {
            let lbTrong = UILabel()
            lbTrong.text = "Tuần này \(tenChon) chưa có buổi phân công trong ma trận (hiện đã check-in PWA: \(dsCheckInNguoi.count) lượt)."
            lbTrong.font = .systemFont(ofSize: 12, weight: .medium)
            lbTrong.textColor = BangMauBCTD.chuPhu
            lbTrong.numberOfLines = 0
            lbTrong.lineBreakMode = .byWordWrapping
            lbTrong.adjustsFontSizeToFitWidth = false
            nganLichNhanSuChon.addArrangedSubview(lbTrong)
        } else {
            for buoi in cacBuoi {
                let thu = (buoi.thuIndex >= 0 && buoi.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[buoi.thuIndex] : "Thứ"
                let khungGio = (buoi.buoi == "Sáng") ? "07:00–09:00" : "16:30–18:30"
                let tuyen = kh?.cacTuyen.first(where: { $0.id == buoi.tuyenId })
                let checkInsPhanTich = BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(
                    o: buoi,
                    keHoach: kh,
                    trong: dsCheckInPWA,
                    nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
                ).filter { BoKiemTraViTriPhatToRoi.khopTen($0.banGhi.hoTen, tenChon) }
                let itemSaiDau = checkInsPhanTich.first(where: { $0.ketQua.laSaiViTri })
                let itemHienDau = itemSaiDau ?? checkInsPhanTich.first
                let coSai = (itemSaiDau != nil)
                let daXong = buoi.daPhat || checkInsPhanTich.contains(where: { !$0.ketQua.laSaiViTri })
                let ttStr: String
                if let sai = itemSaiDau {
                    ttStr = "\(sai.ketQua.tieuDeTrangThai) (\(sai.banGhi.thoiGian))"
                } else if let ok = checkInsPhanTich.first {
                    ttStr = "✅ Đã check-in PWA lúc \(ok.banGhi.thoiGian) • \(ok.ketQua.tieuDeTrangThai)"
                } else {
                    ttStr = daXong ? "✅ Đã hoàn thành" : "⏳ Chưa hoàn thành"
                }
                let kmStr = tuyen.map { " • \(BoDanDuongTuyenThucTe.dinhDangKhoangCach($0.tongQuangDuongMet)) • 🛵 ~\(BoDanDuongTuyenThucTe.dinhDangPhut($0.thoiGianXeMayPhut))" } ?? ""

                let theBuoi = UIView()
                theBuoi.backgroundColor = coSai ? BangMauBCTD.doYeuNenDong : BangMauBCTD.nenThe
                theBuoi.layer.cornerRadius = 9
                theBuoi.layer.borderWidth = coSai ? 1.5 : 1
                theBuoi.layer.borderColor = (coSai ? BangMauBCTD.doYeuVach : (daXong ? BangMauBCTD.xanhLaDam : BangMauBCTD.vienXanhNhat).withAlphaComponent(0.6)).cgColor

                let lb = UILabel()
                lb.text = "🗓️ \(thu) • \(buoi.buoi) (\(khungGio))\n🛣️ \(buoi.tenTuyen)\(kmStr)\n📍 \(buoi.moTaTuyen)\n\(ttStr)"
                lb.font = .systemFont(ofSize: 12, weight: .semibold)
                lb.textColor = coSai ? BangMauBCTD.doYeuChu : BangMauBCTD.chuChinh
                lb.numberOfLines = 0
                lb.lineBreakMode = .byWordWrapping
                lb.adjustsFontSizeToFitWidth = false

                let hangNut = UIStackView()
                hangNut.axis = .horizontal
                hangNut.spacing = 6
                hangNut.distribution = .fillEqually

                if let t = tuyen {
                    let nutChiDan = UIButton(type: .system)
                    nutChiDan.setTitle("🧭 Chỉ dẫn rẽ trái/phải", for: .normal)
                    nutChiDan.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
                    nutChiDan.setTitleColor(.white, for: .normal)
                    nutChiDan.backgroundColor = t.mauTuyen
                    nutChiDan.layer.cornerRadius = 8
                    nutChiDan.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
                    nutChiDan.addAction(UIAction { [weak self] _ in
                        self?.moPopupChiTietTuyen(t)
                    }, for: .touchUpInside)
                    hangNut.addArrangedSubview(nutChiDan)
                }

                if let itemDau = itemHienDau {
                    let nutAnh = UIButton(type: .system)
                    nutAnh.setTitle(coSai ? "🚨 Xem vị trí sai" : "🖼️ Xem ảnh & vị trí", for: .normal)
                    nutAnh.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
                    nutAnh.setTitleColor(.white, for: .normal)
                    nutAnh.backgroundColor = coSai ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.xanhLaDam
                    nutAnh.layer.cornerRadius = 8
                    nutAnh.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
                    nutAnh.addAction(UIAction { [weak self] _ in
                        self?.moChiTietCheckInPWA(itemDau.banGhi, ketQua: itemDau.ketQua)
                    }, for: .touchUpInside)
                    hangNut.addArrangedSubview(nutAnh)
                } else {
                    let nutBanDo = UIButton(type: .system)
                    nutBanDo.setTitle("🗺️ Hiện trên bản đồ", for: .normal)
                    nutBanDo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
                    nutBanDo.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
                    nutBanDo.backgroundColor = BangMauBCTD.nenHeaderPhu
                    nutBanDo.layer.cornerRadius = 8
                    nutBanDo.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
                    nutBanDo.addAction(UIAction { [weak self] _ in
                        guard let self else { return }
                        self.tuyenDangLocTrenBanDo = buoi.tuyenId
                        self.dungLaiThanhChuThichTuyen()
                        self.capNhatKhungTuyenPhatToRoi()
                        self.veLaiGhimVaTuyenTrenBanDo()
                        self.zoomVaoTuyen(id: buoi.tuyenId)
                        self.chuyenSangTabBanDoVaCuonDenBanDo()
                    }, for: .touchUpInside)
                    hangNut.addArrangedSubview(nutBanDo)
                }

                let st = UIStackView(arrangedSubviews: [lb, hangNut])
                st.axis = .vertical
                st.spacing = 6
                st.translatesAutoresizingMaskIntoConstraints = false
                theBuoi.addSubview(st)
                NSLayoutConstraint.activate([
                    st.topAnchor.constraint(equalTo: theBuoi.topAnchor, constant: 8),
                    st.leadingAnchor.constraint(equalTo: theBuoi.leadingAnchor, constant: 9),
                    st.trailingAnchor.constraint(equalTo: theBuoi.trailingAnchor, constant: -9),
                    st.bottomAnchor.constraint(equalTo: theBuoi.bottomAnchor, constant: -8)
                ])
                nganLichNhanSuChon.addArrangedSubview(theBuoi)
            }
        }
    }

    private func chonNhanSuXemLich(_ ten: String?) {
        tenNhanSuDangLoc = ten
        if let ten, !ten.isEmpty, let kh = keHoachMaTran {
            let key = KhoCheckInPWADongBo.tenChuanHoaKhongCa(ten)
            if let buoiDau = kh.cacO.first(where: { o in
                (o.danhSachPG + o.danhSachNV).contains { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) == key }
            }) {
                tuyenDangLocTrenBanDo = buoiDau.tuyenId
                hienTuyenToRoi = true
            }
        } else {
            tuyenDangLocTrenBanDo = nil
        }
        capNhatGiaoDienMaTran()
        if let loc = tuyenDangLocTrenBanDo {
            zoomVaoTuyen(id: loc)
        }
    }

    private func taoDongMaTran(_ o: OMaTranPhatToRoi) -> UIView {
        let the = UIControl()
        the.accessibilityIdentifier = o.tuyenId
        the.addTarget(self, action: #selector(bamXemTuyenTrenBanDoTuMaTran(_:)), for: .touchUpInside)
        the.backgroundColor = o.daPhat ? BangMauBCTD.xanhDatNenDong : BangMauBCTD.nenThePhu
        the.layer.cornerRadius = 10
        the.layer.borderWidth = 1
        the.layer.borderColor = (o.daPhat ? BangMauBCTD.xanhDatVach.withAlphaComponent(0.45) : BangMauBCTD.vienThe).cgColor

        let tenThu = (o.thuIndex >= 0 && o.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[o.thuIndex] : "Thứ"
        let khungGio = (o.buoi == "Sáng") ? "07:00–09:00" : "16:30–18:30"

        let lbThu = UILabel()
        lbThu.text = "\(tenThu) • \(o.buoi) (\(khungGio))"
        lbThu.font = .systemFont(ofSize: 12, weight: .heavy)
        lbThu.textColor = (o.buoi == "Sáng") ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.camPhanTich

        let nutCheck = UIButton(type: .system)
        nutCheck.setTitle(o.daPhat ? "✅ Đã phát" : "☐ Chưa phát", for: .normal)
        nutCheck.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        nutCheck.setTitleColor(o.daPhat ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu, for: .normal)
        nutCheck.backgroundColor = o.daPhat ? BangMauBCTD.xanhDatPill : BangMauBCTD.doYeuPill
        nutCheck.layer.cornerRadius = 7
        nutCheck.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutCheck.accessibilityIdentifier = o.id
        nutCheck.setContentHuggingPriority(.required, for: .horizontal)
        nutCheck.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutCheck.addTarget(self, action: #selector(bamDanhDauDaPhat(_:)), for: .touchUpInside)

        let hangTren = UIStackView(arrangedSubviews: [lbThu, UIView(), nutCheck])
        hangTren.axis = .horizontal
        hangTren.alignment = .center

        let lbTuyen = UILabel()
        lbTuyen.text = "🛣️ \(o.tenTuyen)"
        lbTuyen.font = .systemFont(ofSize: 13, weight: .bold)
        lbTuyen.textColor = BangMauBCTD.chuChinh
        lbTuyen.numberOfLines = 0

        let lbMoTa = UILabel()
        let tuyenTuongUngDau = keHoachMaTran?.cacTuyen.first(where: { $0.id == o.tuyenId })
        if let t = tuyenTuongUngDau, t.tongQuangDuongMet > 0 {
            let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(t.tongQuangDuongMet)
            let xm = BoDanDuongTuyenThucTe.dinhDangPhut(t.thoiGianXeMayPhut)
            let db = BoDanDuongTuyenThucTe.dinhDangPhut(t.thoiGianDiBoPhut)
            lbMoTa.text = "\(o.moTaTuyen)\n📏 \(km) • 🛵 Xe máy ~\(xm) • 🚶 Đi bộ ~\(db)"
        } else {
            lbMoTa.text = o.moTaTuyen
        }
        lbMoTa.font = .systemFont(ofSize: 11.5, weight: .medium)
        lbMoTa.textColor = BangMauBCTD.chuPhu
        lbMoTa.numberOfLines = 0
        lbMoTa.lineBreakMode = .byWordWrapping
        lbMoTa.adjustsFontSizeToFitWidth = false

        var dongNhanSu: [String] = []
        if !o.danhSachPG.isEmpty {
            dongNhanSu.append("👩‍💼 PG (\(o.danhSachPG.count)): \(o.danhSachPG.joined(separator: ", "))")
        } else if khoiLichPG != nil && cauHinhPhanTuyen.soPGMoiTuyen > 0 {
            dongNhanSu.append("👩‍💼 PG: Đã hết PG chưa phát trong ca này (bấm Sửa nhân sự để gán thêm)")
        }
        if !o.danhSachNV.isEmpty {
            dongNhanSu.append("🧑‍🔧 NV (\(o.danhSachNV.count)): \(o.danhSachNV.joined(separator: ", "))")
        } else if khoiLichNV != nil && cauHinhPhanTuyen.soNVMoiTuyen > 0 {
            dongNhanSu.append("🧑‍🔧 NV: Đã hết NV chưa phát trong ca này (bấm Sửa nhân sự để gán thêm)")
        }
        if dongNhanSu.isEmpty {
            dongNhanSu.append("ℹ️ Bấm “🔄 Đồng bộ” để tải lịch PG/NV từ DMX275 hoặc bấm “👥 Sửa nhân sự”.")
        }

        let lbNS = UILabel()
        lbNS.text = dongNhanSu.joined(separator: "\n")
        lbNS.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbNS.textColor = BangMauBCTD.xanhLaDam
        lbNS.numberOfLines = 0
        lbNS.lineBreakMode = .byWordWrapping
        lbNS.adjustsFontSizeToFitWidth = false

        // Trạng thái kiểm soát bằng chứng vị trí Google Maps + Ảnh minh chứng (gộp cả PWA đồng bộ & nội bộ + phát hiện sai tuyến)
        let dsBangChung = KhoBangChungPhatToRoi.dungChung.layBangChung(choOId: o.id)
        let dsPWAPhanTich = BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(
            o: o,
            keHoach: keHoachMaTran,
            trong: dsCheckInPWA,
            nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
        )
        let dsPWASai = dsPWAPhanTich.filter { $0.ketQua.laSaiViTri }
        let coSaiPWA = !dsPWASai.isEmpty
        let tuyenTuongUng = keHoachMaTran?.cacTuyen.first(where: { $0.id == o.tuyenId })
        let tongDiem = tuyenTuongUng?.cacDiemMucTieu.count ?? 0
        let soDiemCheck = Set(dsBangChung.map { $0.diemId }).count
        let soHopLe = dsBangChung.filter { $0.trangThaiViTri.hopLe }.count
        let coLech = dsBangChung.contains(where: { !$0.trangThaiViTri.hopLe })
        let tongMinhChung = dsPWAPhanTich.count + dsBangChung.count

        if coSaiPWA || coLech {
            the.backgroundColor = BangMauBCTD.doYeuNenDong
            the.layer.borderWidth = 1.5
            the.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
        }

        let lbKiemSoat = UILabel()
        lbKiemSoat.font = .systemFont(ofSize: 11.5, weight: .bold)
        lbKiemSoat.numberOfLines = 0
        lbKiemSoat.lineBreakMode = .byWordWrapping
        lbKiemSoat.adjustsFontSizeToFitWidth = false
        if coSaiPWA {
            let chiTietSai = dsPWASai.prefix(2).map { item -> String in
                let ten = item.banGhi.tenSachKhongNgoac
                let nhan = item.ketQua.nhanGhimNgan
                let kc = item.ketQua.kcDenTuyenPhanMet.map { " • cách \(BoKiemTraViTriPhatToRoi.dinhDangMet($0))" } ?? ""
                return "\(ten) (\(nhan)\(kc))"
            }.joined(separator: ", ")
            lbKiemSoat.text = "🚨 CẢNH BÁO SAI ĐIỂM: \(chiTietSai)"
            lbKiemSoat.textColor = BangMauBCTD.doYeuChu
        } else if !dsPWAPhanTich.isEmpty {
            let tenNop = dsPWAPhanTich.map { "\($0.banGhi.tenSachKhongNgoac) (\($0.banGhi.thoiGian))" }.prefix(2).joined(separator: ", ")
            lbKiemSoat.text = "✅ Hoàn thành (PWA): \(dsPWAPhanTich.count) ảnh/GPS • 🟢 Đúng tuyến • \(tenNop)"
            lbKiemSoat.textColor = BangMauBCTD.xanhLaDam
        } else if dsBangChung.isEmpty {
            lbKiemSoat.text = "⏳ Chưa hoàn thành: Chưa có check-in & ảnh từ PWA"
            lbKiemSoat.textColor = BangMauBCTD.chuMo
        } else if coLech {
            let phanDiem = tongDiem > 0 ? " (\(soDiemCheck)/\(tongDiem) điểm)" : ""
            lbKiemSoat.text = "⚠️ Kiểm soát: \(dsBangChung.count) ảnh/GPS\(phanDiem) • \(soHopLe) đúng vị trí, có điểm lệch xa!"
            lbKiemSoat.textColor = .systemRed
        } else {
            let phanDiem = tongDiem > 0 ? " (\(soDiemCheck)/\(tongDiem) điểm)" : ""
            lbKiemSoat.text = "🛡️ Kiểm soát: Đã xác minh \(dsBangChung.count) ảnh/GPS\(phanDiem) • 🟢 Đúng vị trí"
            lbKiemSoat.textColor = BangMauBCTD.xanhLaDam
        }

        let nutLoTrinh = UIButton(type: .system)
        nutLoTrinh.setTitle("🧭 Lộ trình", for: .normal)
        nutLoTrinh.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutLoTrinh.titleLabel?.numberOfLines = 0
        nutLoTrinh.titleLabel?.lineBreakMode = .byWordWrapping
        nutLoTrinh.titleLabel?.adjustsFontSizeToFitWidth = false
        nutLoTrinh.setTitleColor(tuyenTuongUng?.mauTuyen ?? BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutLoTrinh.backgroundColor = BangMauBCTD.nenThe
        nutLoTrinh.layer.cornerRadius = 8
        nutLoTrinh.layer.borderWidth = 1.2
        nutLoTrinh.layer.borderColor = (tuyenTuongUng?.mauTuyen ?? BangMauBCTD.xanhChuDao).withAlphaComponent(0.55).cgColor
        nutLoTrinh.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        nutLoTrinh.accessibilityIdentifier = o.tuyenId
        nutLoTrinh.addTarget(self, action: #selector(bamMoChiTietTuyenTuNut(_:)), for: .touchUpInside)

        let nutSuaNhanSu = UIButton(type: .system)
        nutSuaNhanSu.setTitle("👥 Nhân sự", for: .normal)
        nutSuaNhanSu.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutSuaNhanSu.titleLabel?.numberOfLines = 0
        nutSuaNhanSu.titleLabel?.lineBreakMode = .byWordWrapping
        nutSuaNhanSu.titleLabel?.adjustsFontSizeToFitWidth = false
        nutSuaNhanSu.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutSuaNhanSu.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutSuaNhanSu.layer.cornerRadius = 8
        nutSuaNhanSu.layer.borderWidth = 1
        nutSuaNhanSu.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutSuaNhanSu.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        nutSuaNhanSu.accessibilityIdentifier = o.id
        nutSuaNhanSu.addTarget(self, action: #selector(bamSuaNhanSuTuyen(_:)), for: .touchUpInside)

        let nutKiemSoat = UIButton(type: .system)
        let tieuDeNutKS: String
        if tongMinhChung == 0 {
            tieuDeNutKS = "📍 Check-in"
        } else if coSaiPWA || coLech {
            tieuDeNutKS = "🚨 Xem sai (\(tongMinhChung))"
        } else {
            tieuDeNutKS = "🖼️ Xem ảnh (\(tongMinhChung))"
        }
        nutKiemSoat.setTitle(tieuDeNutKS, for: .normal)
        nutKiemSoat.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutKiemSoat.titleLabel?.numberOfLines = 0
        nutKiemSoat.titleLabel?.lineBreakMode = .byWordWrapping
        nutKiemSoat.titleLabel?.adjustsFontSizeToFitWidth = false
        nutKiemSoat.setTitleColor(.white, for: .normal)
        nutKiemSoat.backgroundColor = tongMinhChung == 0 ? BangMauBCTD.xanhChuDao : ((coSaiPWA || coLech) ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.xanhLaDam)
        nutKiemSoat.layer.cornerRadius = 8
        nutKiemSoat.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        if let pwaUuTien = dsPWASai.first ?? dsPWAPhanTich.first {
            nutKiemSoat.addAction(UIAction { [weak self] _ in
                self?.moChiTietCheckInPWA(pwaUuTien.banGhi, ketQua: pwaUuTien.ketQua)
            }, for: .touchUpInside)
        } else {
            nutKiemSoat.accessibilityIdentifier = o.id
            nutKiemSoat.addTarget(self, action: #selector(bamMoKiemSoatPhat(_:)), for: .touchUpInside)
        }

        let hangThaoTacO = UIStackView(arrangedSubviews: [nutLoTrinh, nutSuaNhanSu, nutKiemSoat])
        hangThaoTacO.axis = .horizontal
        hangThaoTacO.spacing = 6
        hangThaoTacO.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [hangTren, lbTuyen, lbMoTa, lbNS, lbKiemSoat, hangThaoTacO])
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 9),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -9)
        ])

        return the
    }

    @objc private func bamSuaNhanSuTuyen(_ sender: UIButton) {
        guard let kh = keHoachMaTran,
              let idO = sender.accessibilityIdentifier,
              let o = kh.cacO.first(where: { $0.id == idO }) else { return }

        let vc = HopChinhSuaNhanSuTuyenViewController(
            oMaTran: o,
            khoiPG: khoiLichPG,
            khoiNV: khoiLichNV,
            keHoachTuan: kh
        ) { [weak self] oMoi in
            guard let self, var khCapNhat = self.keHoachMaTran,
                  let idx = khCapNhat.cacO.firstIndex(where: { $0.id == oMoi.id }) else { return }
            khCapNhat.cacO[idx] = oMoi
            self.keHoachMaTran = khCapNhat
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khCapNhat)
            KhoSoXoayTuaThang.dungChung.capNhatTuKeHoachTuan(khCapNhat)
            self.capNhatGiaoDienMaTran()
            self.dongBoLichLenDMX275Nen()
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func bamMoKiemSoatPhat(_ sender: UIButton) {
        guard let kh = keHoachMaTran,
              let idO = sender.accessibilityIdentifier,
              let o = kh.cacO.first(where: { $0.id == idO }) else { return }
        moManHinhKiemSoat(cho: o)
    }

    private func moManHinhKiemSoat(cho o: OMaTranPhatToRoi) {
        let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == o.tuyenId })
        let vc = ManHinhKiemSoatPhatToRoiViewController(
            oMaTran: o,
            tuyen: tuyen,
            nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
        ) { [weak self] coBangChungMoi in
            guard let self else { return }
            if coBangChungMoi, var kh = self.keHoachMaTran,
               let idx = kh.cacO.firstIndex(where: { $0.id == o.id }) {
                kh.cacO[idx].daPhat = true
                self.keHoachMaTran = kh
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
            }
            self.capNhatGiaoDienMaTran()
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func bamXemKiemSoatTuan() {
        let vc = HopQuanLyCheckInPWAViewController(
            keHoach: keHoachMaTran,
            dsCheckIn: dsCheckInPWA,
            nguongKiemSoatMet: cauHinhPhanTuyen.nguongKiemSoatMet,
            khiCapNhatCheckIn: { [weak self] dsMoi in
                guard let self else { return }
                self.dsCheckInPWA = dsMoi
                self.capNhatNutCheDoTrangThaiPhat()
                self.capNhatGiaoDienMaTran()
            },
            khiXemTrenBanDo: { [weak self] banGhi in
                self?.zoomDenGhimCheckInPWA(banGhi)
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func bamXemLichCaDaQuet() {
        let dsPG = khoiLichPG?.danhSachNguoi ?? []
        let dsNV = khoiLichNV?.danhSachNguoi ?? []
        guard !dsPG.isEmpty || !dsNV.isEmpty else {
            if DichVuDongBo.dungChung.choDungWeb {
                hienHopXacNhanDMX(
                    tieuDe: "Chưa có dữ liệu lịch ca",
                    noiDung: "Cụm \(DichVuDongBo.dungChung.maCumWebVeTinh.uppercased()) chưa có lịch PG hoặc Nhân viên. Bạn có muốn dán bảng lịch Nhân viên ngay bây giờ không?",
                    nutXacNhan: "📋 Dán lịch NV ngay",
                    nutHuy: "Để sau"
                ) { [weak self] in
                    self?.bamDanLichNhanVienNhanh()
                }
            } else {
                hienThongBao(tieuDe: "Chưa có dữ liệu lịch ca", noiDung: "Hãy bấm “🔄 Đồng bộ” để tải lịch PG & Nhân viên từ cổng DMX275.")
            }
            return
        }
        let tieuDePG = khoiLichPG.map { "👩‍💼 Lịch PG — \($0.tenTuan) (\($0.danhSachNguoi.count) người)" } ?? "👩‍💼 Lịch PG"
        let tieuDeNV = khoiLichNV.map { "🧑‍🔧 Lịch Nhân viên (\($0.tenSheet)) — \($0.tenTuan) (\($0.danhSachNguoi.count) người)" } ?? "🧑‍🔧 Lịch Nhân viên"
        let onDanNV: (() -> Void)? = DichVuDongBo.dungChung.choDungWeb ? { [weak self] in
            self?.bamDanLichNhanVienNhanh()
        } : nil
        let vc = HopXemLichCaDaQuetViewController(
            dsPG: dsPG,
            dsNV: dsNV,
            tieuDePG: tieuDePG,
            tieuDeNV: tieuDeNV,
            khiBamDanLichNV: onDanNV
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    private func taoThanhChuThichTuyenBanDo() -> UIView {
        cuonChuThichTuyen.showsHorizontalScrollIndicator = false
        cuonChuThichTuyen.translatesAutoresizingMaskIntoConstraints = false
        cuonChuThichTuyen.heightAnchor.constraint(equalToConstant: 34).isActive = true

        nganChuThichTuyen.axis = .horizontal
        nganChuThichTuyen.spacing = 6
        nganChuThichTuyen.alignment = .center
        nganChuThichTuyen.translatesAutoresizingMaskIntoConstraints = false
        cuonChuThichTuyen.addSubview(nganChuThichTuyen)

        NSLayoutConstraint.activate([
            nganChuThichTuyen.topAnchor.constraint(equalTo: cuonChuThichTuyen.contentLayoutGuide.topAnchor),
            nganChuThichTuyen.bottomAnchor.constraint(equalTo: cuonChuThichTuyen.contentLayoutGuide.bottomAnchor),
            nganChuThichTuyen.leadingAnchor.constraint(equalTo: cuonChuThichTuyen.contentLayoutGuide.leadingAnchor),
            nganChuThichTuyen.trailingAnchor.constraint(equalTo: cuonChuThichTuyen.contentLayoutGuide.trailingAnchor),
            nganChuThichTuyen.heightAnchor.constraint(equalTo: cuonChuThichTuyen.frameLayoutGuide.heightAnchor)
        ])
        return cuonChuThichTuyen
    }

    private func dungLaiThanhChuThichTuyen() {
        nganChuThichTuyen.arrangedSubviews.forEach {
            nganChuThichTuyen.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        cuonChuThichTuyen.isHidden = false

        if !cacTuyen.isEmpty {
            let nutTatCa = UIButton(type: .system)
            let dangChonAll = (tuyenDangLocTrenBanDo == nil)
            nutTatCa.setTitle("Tất cả (\(cacTuyen.count) tuyến)", for: .normal)
            nutTatCa.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            nutTatCa.setTitleColor(dangChonAll ? .white : BangMauBCTD.chuChinh, for: .normal)
            nutTatCa.backgroundColor = dangChonAll ? BangMauBCTD.xanhChuDao : BangMauBCTD.nenThe
            nutTatCa.layer.cornerRadius = 9
            nutTatCa.layer.borderWidth = 1
            nutTatCa.layer.borderColor = (dangChonAll ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.vienDam).cgColor
            nutTatCa.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
            nutTatCa.accessibilityIdentifier = "ALL"
            nutTatCa.addTarget(self, action: #selector(bamLocTuyenTrenBanDo(_:)), for: .touchUpInside)
            nganChuThichTuyen.addArrangedSubview(nutTatCa)

            for t in cacTuyen {
                let dangChon = (tuyenDangLocTrenBanDo == t.id)
                let nut = UIButton(type: .system)
                nut.setTitle("● Tuyến \(t.soThuTu)", for: .normal)
                nut.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
                nut.setTitleColor(dangChon ? .white : t.mauTuyen, for: .normal)
                nut.backgroundColor = dangChon ? t.mauTuyen : BangMauBCTD.nenThe
                nut.layer.cornerRadius = 9
                nut.layer.borderWidth = 1.4
                nut.layer.borderColor = t.mauTuyen.cgColor
                nut.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
                nut.accessibilityIdentifier = t.id
                nut.addTarget(self, action: #selector(bamLocTuyenTrenBanDo(_:)), for: .touchUpInside)
                nganChuThichTuyen.addArrangedSubview(nut)
            }
        }

        let nutThemChip = UIButton(type: .system)
        nutThemChip.setTitle("＋ Tuyến mới", for: .normal)
        nutThemChip.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nutThemChip.setTitleColor(BangMauBCTD.xanhDatChu, for: .normal)
        nutThemChip.backgroundColor = BangMauBCTD.xanhDatPill
        nutThemChip.layer.cornerRadius = 9
        nutThemChip.layer.borderWidth = 1.2
        nutThemChip.layer.borderColor = BangMauBCTD.xanhDatVach.cgColor
        nutThemChip.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nutThemChip.addTarget(self, action: #selector(bamThemTuyenPhatMoi), for: .touchUpInside)
        nganChuThichTuyen.addArrangedSubview(nutThemChip)
    }

    private func capNhatKhungChiTietTuyenDangChon() {
        // Đã gộp gọn chỉ dẫn tuyến đang chọn vào thẻ Chọn tuyến chính bên dưới 1 dòng KPI để tránh lặp thẻ
        khungChiTietTuyenChon.isHidden = true
    }

    @objc private func bamMoChiTietTuyenDangChon() {
        guard let locID = tuyenDangLocTrenBanDo,
              let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == locID }) else { return }
        moPopupChiTietTuyen(tuyen)
    }

    @objc private func bamMoGGMapsTuyenDangChon() {
        guard let locID = tuyenDangLocTrenBanDo,
              let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == locID }) else { return }
        moGoogleMapsChoTuyen(tuyen)
    }

    @objc private func bamMoChiTietTuyenTuNut(_ sender: UIButton) {
        guard let id = sender.accessibilityIdentifier,
              let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == id }) else { return }
        moPopupChiTietTuyen(tuyen)
    }

    private func moPopupChiTietTuyen(_ tuyen: TuyenPhatToRoiMaTran) {
        let vc = HopChiTietTuyenDuongViewController(
            tuyen: tuyen,
            khiMoGoogleMaps: { [weak self] t in
                self?.moGoogleMapsChoTuyen(t)
            },
            khiCapNhatTuyen: { [weak self] tMoi in
                guard let self, var kh = self.keHoachMaTran,
                      let idx = kh.cacTuyen.firstIndex(where: { $0.id == tMoi.id }) else { return }
                kh.cacTuyen[idx] = tMoi
                self.keHoachMaTran = kh
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
                self.veLaiGhimVaTuyenTrenBanDo()
                self.capNhatKhungChiTietTuyenDangChon()
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func bamLocTuyenTrenBanDo(_ sender: UIButton) {
        let id = sender.accessibilityIdentifier ?? "ALL"
        if dangChinhSuaTuyen {
            if id == "ALL" || tuyenDangChinhId != id {
                ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
            }
        }
        if id == "ALL" {
            tuyenDangLocTrenBanDo = nil
        } else {
            tuyenDangLocTrenBanDo = (tuyenDangLocTrenBanDo == id) ? nil : id
        }
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatKhungChiTietTuyenDangChon()
        veLaiGhimVaTuyenTrenBanDo()
        if let loc = tuyenDangLocTrenBanDo {
            zoomVaoTuyen(id: loc)
        }
    }

    @objc private func bamXemTuyenTrenBanDoTuMaTran(_ sender: UIControl) {
        guard let id = sender.accessibilityIdentifier else { return }
        if dangChinhSuaTuyen && tuyenDangChinhId != id {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
        }
        tuyenDangLocTrenBanDo = id
        hienTuyenToRoi = true
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatKhungChiTietTuyenDangChon()
        veLaiGhimVaTuyenTrenBanDo()
        zoomVaoTuyen(id: id)
        chuyenSangTabBanDoVaCuonDenBanDo()
    }

    private func zoomVaoTuyen(id: String) {
        guard let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == id }),
              tuyen.toaDoVeBanDo.count >= 2 else { return }
        var minLat = Double.greatestFiniteMagnitude
        var maxLat = -Double.greatestFiniteMagnitude
        var minLon = Double.greatestFiniteMagnitude
        var maxLon = -Double.greatestFiniteMagnitude
        for pair in tuyen.toaDoVeBanDo where pair.count >= 2 {
            minLat = min(minLat, pair[0]); maxLat = max(maxLat, pair[0])
            minLon = min(minLon, pair[1]); maxLon = max(maxLon, pair[1])
        }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2.0, longitude: (minLon + maxLon) / 2.0)
        let span = MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.55, 0.007), longitudeDelta: max((maxLon - minLon) * 1.55, 0.007))
        banDo.setRegion(MKCoordinateRegion(center: center, span: span), animated: true)
    }

    @objc private func bamXemSoXoayTuaThang() {
        let bang = KhoSoXoayTuaThang.dungChung.layBangThang()
        guard !bang.isEmpty else {
            hienThongBao(tieuDe: "Chưa có sổ xoay tua tháng", noiDung: "Hãy bấm “🔄 Đồng bộ” để tải lịch PG & NV từ DMX275 rồi bấm “⚡ Phân lịch xoay vòng”.")
            return
        }
        let vc = HopSoXoayTuaThangViewController(danhSach: bang) { [weak self] in
            self?.capNhatGiaoDienMaTran()
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func bamCopyMaTranTuan() {
        guard let kh = keHoachMaTran else {
            hienThongBao(tieuDe: "Chưa có ma trận", noiDung: "Hãy bấm \"⚡ Phân lịch xoay vòng\" trước khi sao chép.")
            return
        }
        let tuyenDaPhatIDs = Set(kh.cacO.filter { $0.daPhat }.map { $0.tuyenId })
        let tuyenChuaPhat = kh.cacTuyen.filter { !tuyenDaPhatIDs.contains($0.id) }

        var dong: [String] = [
            "📅 MA TRẬN PHÁT TỜ RƠI XOAY VÒNG (\(kh.nhanTuan))",
            "• Nguồn PG: \(kh.tenNguonPG)",
            "• Nguồn NV: \(kh.tenNguonNV)"
        ]
        if !tuyenChuaPhat.isEmpty {
            dong.append("⚠️ Tuyến chưa phát: \(tuyenChuaPhat.map { $0.ten }.joined(separator: ", "))")
        } else {
            dong.append("✅ Đã phát đủ tất cả \(kh.cacTuyen.count) tuyến!")
        }
        dong.append("")

        for o in kh.cacO {
            let thu = (o.thuIndex >= 0 && o.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[o.thuIndex] : ""
            let tt = o.daPhat ? "[ĐÃ PHÁT]" : "[CHƯA PHÁT]"
            var ns: [String] = []
            if !o.danhSachPG.isEmpty { ns.append("PG: \(o.danhSachPG.joined(separator: ", "))") }
            if !o.danhSachNV.isEmpty { ns.append("NV: \(o.danhSachNV.joined(separator: ", "))") }
            let chuoiNS = ns.isEmpty ? "Chưa phân nhân sự" : ns.joined(separator: " | ")
            dong.append("• \(thu) (\(o.buoi)) \(tt): \(o.tenTuyen) → \(chuoiNS)")
        }

        UIPasteboard.general.string = dong.joined(separator: "\n")
        hienThongBao(tieuDe: "Đã sao chép", noiDung: "Đã sao chép toàn bộ Ma trận phát tờ rơi xoay vòng tuần này để gửi nhóm LINE/Zalo.")
    }

    // MARK: - Chỉnh Sửa Tuyến Đường Phát Tờ Rơi Trực Tiếp Trên Bản Đồ & Sheet Chi Tiết

    private func datCoDaChinhTuyenThuCong(_ giaTri: Bool) {
        daChinhSuaTuyenThuCong = giaTri
        UserDefaults.standard.set(giaTri, forKey: Self.khoaDaChinhTuyenThuCong)
    }

    private func capNhatNutChinhTuyenBanDo() {
        if dangChinhSuaTuyen {
            nutBatTatTuyen.setTitle("✅ Xong chỉnh", for: .normal)
            nutBatTatTuyen.setTitleColor(.white, for: .normal)
            nutBatTatTuyen.backgroundColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.96)
            nutBatTatTuyen.layer.borderColor = UIColor.white.cgColor
        } else {
            nutBatTatTuyen.setTitle("✏️ Chỉnh tuyến", for: .normal)
            nutBatTatTuyen.setTitleColor(.white, for: .normal)
            nutBatTatTuyen.backgroundColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.95)
            nutBatTatTuyen.layer.borderColor = UIColor.white.withAlphaComponent(0.85).cgColor
        }
    }

    private func capNhatThanhChinhSuaTuyen() {
        khungThanhChinhTuyen.isHidden = !dangChinhSuaTuyen
        capNhatNutChinhTuyenBanDo()
        guard dangChinhSuaTuyen,
              let editId = tuyenDangChinhId,
              let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == editId }) else {
            return
        }
        let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)
        let soDiem = tuyen.cacDiemMucTieu.count
        let trangThai = dangBamDuongChinhTuyen
            ? " • Đang bám đường..."
            : (soDiem > 0 ? " • \(km)" : " • Chưa có điểm")
        nhanTieuDeChinhTuyen.text = "✏️ Đang chỉnh: \(tuyen.ten) (\(soDiem) điểm\(trangThai))"
        khungThanhChinhTuyen.layer.borderColor = tuyen.mauTuyen.cgColor

        nutHoanTacChinh.isEnabled = !lichSuChinhTuyen.isEmpty
        nutHoanTacChinh.alpha = lichSuChinhTuyen.isEmpty ? 0.45 : 1.0
        nutBamDuongChinh.isEnabled = (soDiem >= 1 && !dangBamDuongChinhTuyen)
        nutBamDuongChinh.alpha = (soDiem >= 1 && !dangBamDuongChinhTuyen) ? 1.0 : 0.5
        if dangBamDuongChinhTuyen {
            vongQuayChinhTuyen.startAnimating()
        } else {
            vongQuayChinhTuyen.stopAnimating()
        }
    }

    private func damBaoCoKeHoachDeChinh() -> KeHoachMaTranTuan {
        if let kh = keHoachMaTran, !kh.cacTuyen.isEmpty {
            return kh
        }
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let tuyenDau = TuyenPhatToRoiMaTran(
            id: "tuyen_tuy_chinh_\(Int(Date().timeIntervalSince1970))",
            soThuTu: 1,
            ten: "Tuyến 1 — Tự chỉnh",
            moTaDiemNong: "Chạm bản đồ để thêm điểm dừng phát tờ rơi",
            soDiemNong: 0,
            cacToaDo: [[dau.latitude, dau.longitude]],
            cacDiemMucTieu: [],
            tenDiemXuatPhat: tenXuatPhatHienTai()
        )
        let khMoi = BoLapMaTranToRoiXoayVong.lapMaTranTuan(
            cacTuyen: [tuyenDau],
            khoiPG: khoiLichPG,
            khoiNV: khoiLichNV,
            cauHinh: cauHinhPhanTuyen,
            giuTrangThaiCu: keHoachMaTran
        )
        keHoachMaTran = khMoi
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(khMoi)
        return khMoi
    }

    @objc private func bamThemTuyenPhatMoi() {
        let ac = UIAlertController(
            title: "Tạo tuyến phát tờ rơi mới",
            message: "Đặt tên cho tuyến đường mới (sau khi tạo bạn chạm trực tiếp lên bản đồ để chấm các điểm phát).",
            preferredStyle: .alert
        )
        let sttMoi = (keHoachMaTran?.cacTuyen.count ?? 0) + 1
        ac.addTextField { tf in
            tf.placeholder = "VD: Tuyến \(sttMoi) — Đường Quang Trung"
            tf.text = "Tuyến \(sttMoi)"
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Tạo & Chấm điểm ngay", style: .default) { [weak self, weak ac] _ in
            guard let self else { return }
            let tenRaw = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let tenChuan = tenRaw.isEmpty ? "Tuyến \(sttMoi)" : tenRaw
            self.taoTuyenPhatMoiVaChinh(ten: tenChuan)
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    private func taoTuyenPhatMoiVaChinh(ten: String) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let sttMoi = (keHoachMaTran?.cacTuyen.count ?? 0) + 1
        let tuyenMoi = TuyenPhatToRoiMaTran(
            id: "tuyen_tc_\(UUID().uuidString.prefix(8))",
            soThuTu: sttMoi,
            ten: ten,
            moTaDiemNong: "Chạm bản đồ để thêm điểm dừng phát tờ rơi",
            soDiemNong: 0,
            cacToaDo: [[dau.latitude, dau.longitude]],
            cacDiemMucTieu: [],
            tenDiemXuatPhat: tenXuatPhatHienTai()
        )
        if var khCu = keHoachMaTran {
            khCu.cacTuyen.append(tuyenMoi)
            keHoachMaTran = khCu
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khCu)
        } else {
            let khMoi = BoLapMaTranToRoiXoayVong.lapMaTranTuan(
                cacTuyen: [tuyenMoi],
                khoiPG: khoiLichPG,
                khoiNV: khoiLichNV,
                cauHinh: cauHinhPhanTuyen,
                giuTrangThaiCu: nil
            )
            keHoachMaTran = khMoi
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khMoi)
        }
        datCoDaChinhTuyenThuCong(true)
        capNhatGiaoDienMaTran()
        batCheDoChinhSuaTuyen(id: tuyenMoi.id)
    }

    @objc private func bamChinhSuaTuyenTrenBanDo() {
        if dangChinhSuaTuyen {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
            return
        }
        moMenuChonTuyenDeChinh(nguonView: nutBatTatTuyen)
    }

    @objc private func bamChinhSuaTuyenTrongKhung() {
        if let locID = tuyenDangLocTrenBanDo,
           let kh = keHoachMaTran,
           kh.cacTuyen.contains(where: { $0.id == locID }) {
            batCheDoChinhSuaTuyen(id: locID)
            return
        }
        moMenuChonTuyenDeChinh(nguonView: nutChinhSuaTuyenTrongKhung)
    }

    private func moMenuChonTuyenDeChinh(nguonView: UIView) {
        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        if cacTuyen.isEmpty {
            let kh = damBaoCoKeHoachDeChinh()
            if let dau = kh.cacTuyen.first {
                batCheDoChinhSuaTuyen(id: dau.id)
            }
            return
        }
        if let locID = tuyenDangLocTrenBanDo,
           cacTuyen.contains(where: { $0.id == locID }) {
            batCheDoChinhSuaTuyen(id: locID)
            return
        }

        let ac = UIAlertController(
            title: "Chỉnh sửa tuyến phát tờ rơi",
            message: "Chọn 1 tuyến để thêm/dời/xóa điểm dừng trực tiếp trên bản đồ hoặc tạo tuyến mới.",
            preferredStyle: .actionSheet
        )
        for t in cacTuyen {
            let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(t.tongQuangDuongMet)
            let moTa = t.cacDiemMucTieu.isEmpty ? "chưa có điểm" : "\(t.cacDiemMucTieu.count) điểm • \(km)"
            ac.addAction(UIAlertAction(title: "✏️ \(t.ten) (\(moTa))", style: .default) { [weak self] _ in
                self?.batCheDoChinhSuaTuyen(id: t.id)
            })
        }
        ac.addAction(UIAlertAction(title: "＋ Tạo tuyến phát tờ rơi mới", style: .default) { [weak self] _ in
            self?.bamThemTuyenPhatMoi()
        })
        ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = ac.popoverPresentationController {
            pop.sourceView = nguonView
            pop.sourceRect = nguonView.bounds
        }
        present(ac, animated: true)
    }

    private func batCheDoChinhSuaTuyen(id: String) {
        guard let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == id }) else { return }
        if cheDoTrangThaiPhat {
            cheDoTrangThaiPhat = false
            capNhatNutCheDoTrangThaiPhat()
            capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        }
        dangChinhSuaTuyen = true
        tuyenDangChinhId = tuyen.id
        tuyenDangLocTrenBanDo = tuyen.id
        lichSuChinhTuyen = []
        if !dangPhongToBanDo {
            rangBuocChieuCaoBanDo?.constant = 440
            UIView.animate(withDuration: 0.22) {
                self.view.layoutIfNeeded()
            }
        }
        capNhatThanhChinhSuaTuyen()
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        veLaiGhimVaTuyenTrenBanDo()
        if tuyen.toaDoVeBanDo.count >= 2 {
            zoomVaoTuyen(id: tuyen.id)
        }
        chuyenSangTabBanDoVaCuonDenBanDo()
        nhanTrangThaiQuet.text = "✏️ Đang chỉnh “\(tuyen.ten)”: Chạm bản đồ để thêm điểm • Giữ & kéo ghim số để dời • Chạm ghim để đổi tên / xóa."
    }

    private func ketThucCheDoChinhSuaTuyen(luuVaDongBo: Bool) {
        guard dangChinhSuaTuyen else { return }
        let idVuaChinh = tuyenDangChinhId
        henBamDuongWorkItem?.cancel()
        henBamDuongWorkItem = nil
        dangChinhSuaTuyen = false
        tuyenDangChinhId = nil
        lichSuChinhTuyen = []
        dangBamDuongChinhTuyen = false
        vongQuayChinhTuyen.stopAnimating()

        if !dangPhongToBanDo {
            rangBuocChieuCaoBanDo?.constant = 380
            UIView.animate(withDuration: 0.2) {
                self.view.layoutIfNeeded()
            }
        }

        capNhatThanhChinhSuaTuyen()
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        veLaiGhimVaTuyenTrenBanDo()

        if luuVaDongBo, let id = idVuaChinh, var kh = keHoachMaTran {
            dongBoTenTuyenVaoCacO(trong: &kh)
            keHoachMaTran = kh
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
            capNhatGiaoDienMaTran()
            if let t = kh.cacTuyen.first(where: { $0.id == id }), !t.laDuongThucTe, t.cacToaDo.count >= 2 {
                chayBamDuongChoTuyen(id: id, dongBoDMXSauKhiXong: true)
            } else {
                dongBoLichLenDMX275Nen()
            }
            nhanTrangThaiQuet.text = "✅ Đã lưu thay đổi tuyến phát tờ rơi và tự động đồng bộ lên DMX275."
        }
    }

    @objc private func bamLuuXongChinhTuyen() {
        ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
    }

    @objc private func bamHoanTacChinhTuyen() {
        guard dangChinhSuaTuyen,
              let banTruoc = lichSuChinhTuyen.popLast() else { return }
        capNhatTuyenSauChinhSua(banTruoc, luuLichSu: false, henBamDuong: true)
    }

    @objc private func bamBamDuongTuyenDangChinh() {
        guard let editId = tuyenDangChinhId else { return }
        chayBamDuongChoTuyen(id: editId, dongBoDMXSauKhiXong: false)
    }

    @objc private func bamMoSheetChinhTuyenDangChinh() {
        guard let editId = tuyenDangChinhId ?? tuyenDangLocTrenBanDo,
              let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == editId }) else { return }
        moSheetChinhSuaTuyen(tuyen)
    }

    private func moSheetChinhSuaTuyen(_ tuyen: TuyenPhatToRoiMaTran) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let tongTuyen = keHoachMaTran?.cacTuyen.count ?? 1
        let vc = HopChinhSuaTuyenPhatToRoiViewController(
            tuyen: tuyen,
            tamToaDo: dau,
            coTheXoaTuyen: tongTuyen > 1,
            khiLuu: { [weak self] tuyenMoi in
                guard let self else { return }
                self.capNhatTuyenSauChinhSua(tuyenMoi, luuLichSu: true, henBamDuong: false)
                self.capNhatGiaoDienMaTran()
                if tuyenMoi.cacToaDo.count >= 2 {
                    self.chayBamDuongChoTuyen(id: tuyenMoi.id, dongBoDMXSauKhiXong: true)
                } else {
                    self.dongBoLichLenDMX275Nen()
                }
            },
            khiChinhTrenBanDo: { [weak self] tuyenMoi in
                guard let self else { return }
                self.capNhatTuyenSauChinhSua(tuyenMoi, luuLichSu: true, henBamDuong: true)
                self.batCheDoChinhSuaTuyen(id: tuyenMoi.id)
            },
            khiXoaTuyen: { [weak self] in
                self?.xoaTuyenPhat(id: tuyen.id)
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func xuLyChamBanDoThemDiem(_ gesture: UITapGestureRecognizer) {
        guard dangChinhSuaTuyen,
              gesture.state == .ended,
              let editId = tuyenDangChinhId,
              let kh = keHoachMaTran,
              var tuyen = kh.cacTuyen.first(where: { $0.id == editId }) else { return }

        let diemTap = gesture.location(in: banDo)
        let toaDo = banDo.convert(diemTap, toCoordinateFrom: banDo)
        let sttMoi = tuyen.cacDiemMucTieu.count + 1
        let diemIdMoi = "diem_\(UUID().uuidString.prefix(8))"
        let tenTam = "Điểm #\(sttMoi)"
        let diemMoi = DiemMucTieuTuyen(
            id: diemIdMoi,
            ten: tenTam,
            diaChi: "",
            loaiRaw: "Tự chọn",
            viDo: toaDo.latitude,
            kinhDo: toaDo.longitude
        )

        let banTruoc = tuyen
        tuyen.cacDiemMucTieu.append(diemMoi)
        tinhUocLuongNhanhChoTuyen(&tuyen)
        lichSuChinhTuyen.append(banTruoc)
        if lichSuChinhTuyen.count > 25 { lichSuChinhTuyen.removeFirst() }
        capNhatTuyenSauChinhSua(tuyen, luuLichSu: false, henBamDuong: true)

        // Tự động tra tên đường / khu vực chạy nền để hiển thị tên đẹp thay cho "Điểm #N"
        traTenDiaChiChoDiem(tuyenId: editId, diemId: diemIdMoi, tenMacDinhCu: tenTam, toaDo: toaDo)
    }

    private func capNhatToaDoDiemSauKhiKeo(tuyenId: String, diemId: String, toaDoMoi: CLLocationCoordinate2D) {
        guard let kh = keHoachMaTran,
              var tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }),
              let idxDiem = tuyen.cacDiemMucTieu.firstIndex(where: { $0.id == diemId }) else { return }

        let banTruoc = tuyen
        let tenCu = tuyen.cacDiemMucTieu[idxDiem].ten
        tuyen.cacDiemMucTieu[idxDiem].viDo = toaDoMoi.latitude
        tuyen.cacDiemMucTieu[idxDiem].kinhDo = toaDoMoi.longitude
        tinhUocLuongNhanhChoTuyen(&tuyen)
        lichSuChinhTuyen.append(banTruoc)
        if lichSuChinhTuyen.count > 25 { lichSuChinhTuyen.removeFirst() }
        capNhatTuyenSauChinhSua(tuyen, luuLichSu: false, henBamDuong: true)

        if tenCu.hasPrefix("Điểm #") || tuyen.cacDiemMucTieu[idxDiem].loaiRaw == "Tự chọn" {
            traTenDiaChiChoDiem(tuyenId: tuyenId, diemId: diemId, tenMacDinhCu: tenCu, toaDo: toaDoMoi)
        }
    }

    private func traTenDiaChiChoDiem(tuyenId: String, diemId: String, tenMacDinhCu: String, toaDo: CLLocationCoordinate2D) {
        let loc = CLLocation(latitude: toaDo.latitude, longitude: toaDo.longitude)
        CLGeocoder().reverseGeocodeLocation(loc) { [weak self] placemarks, _ in
            guard let self, let pm = placemarks?.first else { return }
            let tenDuong = [pm.subThoroughfare, pm.thoroughfare].compactMap { $0 }.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            let khuVuc = [pm.subLocality, pm.locality].compactMap { $0 }.joined(separator: ", ").trimmingCharacters(in: .whitespacesAndNewlines)
            let tenMoi = !tenDuong.isEmpty ? tenDuong : (!khuVuc.isEmpty ? khuVuc : (pm.name ?? ""))
            guard !tenMoi.isEmpty else { return }

            DispatchQueue.main.async {
                guard var kh = self.keHoachMaTran,
                      let tIdx = kh.cacTuyen.firstIndex(where: { $0.id == tuyenId }),
                      let dIdx = kh.cacTuyen[tIdx].cacDiemMucTieu.firstIndex(where: { $0.id == diemId }) else { return }
                // Chỉ tự đổi tên nếu người dùng chưa tự đặt tên riêng
                if kh.cacTuyen[tIdx].cacDiemMucTieu[dIdx].ten == tenMacDinhCu {
                    kh.cacTuyen[tIdx].cacDiemMucTieu[dIdx].ten = tenMoi
                }
                if kh.cacTuyen[tIdx].cacDiemMucTieu[dIdx].diaChi.isEmpty && !khuVuc.isEmpty {
                    kh.cacTuyen[tIdx].cacDiemMucTieu[dIdx].diaChi = khuVuc
                }
                let tenCacDiem = kh.cacTuyen[tIdx].cacDiemMucTieu.prefix(4).map { $0.ten }.joined(separator: ", ")
                if !tenCacDiem.isEmpty {
                    kh.cacTuyen[tIdx].moTaDiemNong = tenCacDiem
                }
                self.dongBoTenTuyenVaoCacO(trong: &kh)
                self.keHoachMaTran = kh
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
                if !self.dangKeoGhimDiem {
                    self.veLaiGhimVaTuyenTrenBanDo()
                }
                self.capNhatKhungTuyenPhatToRoi()
                self.capNhatThanhChinhSuaTuyen()
            }
        }
    }

    private func moMenuThaoTacDiemTuyen(tuyenId: String, diemId: String, nguonView: UIView) {
        guard let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }),
              let idx = tuyen.cacDiemMucTieu.firstIndex(where: { $0.id == diemId }) else { return }
        let diem = tuyen.cacDiemMucTieu[idx]
        let dc = diem.diaChi.isEmpty ? "" : "\n\(diem.diaChi)"
        let ac = UIAlertController(
            title: "Điểm #\(idx + 1): \(diem.ten)",
            message: "\(tuyen.ten)\(dc)",
            preferredStyle: .actionSheet
        )
        ac.addAction(UIAlertAction(title: "✏️ Đổi tên điểm dừng", style: .default) { [weak self] _ in
            self?.moHopDoiTenDiemTuyen(tuyenId: tuyenId, diemId: diemId)
        })
        if idx > 0 {
            ac.addAction(UIAlertAction(title: "⬆️ Đưa lên trước (thành Điểm #\(idx))", style: .default) { [weak self] _ in
                self?.doiThuTuDiemTuyen(tuyenId: tuyenId, tu: idx, den: idx - 1)
            })
        }
        if idx < tuyen.cacDiemMucTieu.count - 1 {
            ac.addAction(UIAlertAction(title: "⬇️ Đưa xuống sau (thành Điểm #\(idx + 2))", style: .default) { [weak self] _ in
                self?.doiThuTuDiemTuyen(tuyenId: tuyenId, tu: idx, den: idx + 1)
            })
        }
        if !dangChinhSuaTuyen {
            ac.addAction(UIAlertAction(title: "✏️ Bật chế độ kéo / thêm điểm cho tuyến này", style: .default) { [weak self] _ in
                self?.batCheDoChinhSuaTuyen(id: tuyenId)
            })
        }
        ac.addAction(UIAlertAction(title: "🗺️ Dẫn đường Google Maps đến điểm này", style: .default) { [weak self] _ in
            self?.moGoogleMapsDanDuong(den: CLLocationCoordinate2D(latitude: diem.viDo, longitude: diem.kinhDo))
        })
        ac.addAction(UIAlertAction(title: "🗑️ Xóa điểm này khỏi tuyến", style: .destructive) { [weak self] _ in
            self?.xoaDiemKhoiTuyen(tuyenId: tuyenId, diemId: diemId)
        })
        ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = ac.popoverPresentationController {
            pop.sourceView = nguonView
            pop.sourceRect = nguonView.bounds
        }
        present(ac, animated: true)
    }

    private func moHopDoiTenDiemTuyen(tuyenId: String, diemId: String) {
        guard let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }),
              let diem = tuyen.cacDiemMucTieu.first(where: { $0.id == diemId }) else { return }
        let ac = UIAlertController(title: "Đổi tên điểm dừng", message: "Nhập tên đường, khu dân cư hoặc mốc phát tờ rơi dễ nhớ.", preferredStyle: .alert)
        ac.addTextField { tf in
            tf.placeholder = "Tên điểm dừng..."
            tf.text = diem.ten
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self, weak ac] _ in
            guard let self,
                  let khMoi = self.keHoachMaTran,
                  var t = khMoi.cacTuyen.first(where: { $0.id == tuyenId }),
                  let i = t.cacDiemMucTieu.firstIndex(where: { $0.id == diemId }) else { return }
            let tenMoi = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tenMoi.isEmpty else { return }
            t.cacDiemMucTieu[i].ten = tenMoi
            self.tinhUocLuongNhanhChoTuyen(&t, giuDuongThucTe: true)
            self.capNhatTuyenSauChinhSua(t, luuLichSu: true, henBamDuong: false)
            self.capNhatGiaoDienMaTran()
            if !self.dangChinhSuaTuyen {
                self.dongBoLichLenDMX275Nen()
            }
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    private func doiThuTuDiemTuyen(tuyenId: String, tu: Int, den: Int) {
        guard let kh = keHoachMaTran,
              var tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }),
              tu >= 0 && tu < tuyen.cacDiemMucTieu.count,
              den >= 0 && den < tuyen.cacDiemMucTieu.count else { return }
        let muc = tuyen.cacDiemMucTieu.remove(at: tu)
        tuyen.cacDiemMucTieu.insert(muc, at: den)
        tinhUocLuongNhanhChoTuyen(&tuyen)
        capNhatTuyenSauChinhSua(tuyen, luuLichSu: true, henBamDuong: true)
    }

    private func xoaDiemKhoiTuyen(tuyenId: String, diemId: String) {
        guard let kh = keHoachMaTran,
              var tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }) else { return }
        tuyen.cacDiemMucTieu.removeAll { $0.id == diemId }
        tinhUocLuongNhanhChoTuyen(&tuyen)
        capNhatTuyenSauChinhSua(tuyen, luuLichSu: true, henBamDuong: true)
    }

    private func xoaTuyenPhat(id: String) {
        guard var kh = keHoachMaTran, kh.cacTuyen.count > 1 else {
            hienThongBao(tieuDe: "Không thể xóa tuyến cuối", noiDung: "Cần giữ lại ít nhất 1 tuyến đường phát tờ rơi.")
            return
        }
        if dangChinhSuaTuyen && tuyenDangChinhId == id {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: false)
        }
        kh.cacTuyen.removeAll { $0.id == id }
        kh.cacO.removeAll { $0.tuyenId == id }
        // Đánh lại số thứ tự 1...N sạch đẹp
        kh.cacTuyen = kh.cacTuyen.enumerated().map { idx, t in
            TuyenPhatToRoiMaTran(
                id: t.id,
                soThuTu: idx + 1,
                ten: t.ten,
                moTaDiemNong: t.moTaDiemNong,
                soDiemNong: t.soDiemNong,
                cacToaDo: t.cacToaDo,
                cacDiemMucTieu: t.cacDiemMucTieu,
                tenDiemXuatPhat: t.tenDiemXuatPhat,
                toaDoDuongThucTe: t.toaDoDuongThucTe,
                laDuongThucTe: t.laDuongThucTe,
                tongQuangDuongMet: t.tongQuangDuongMet,
                thoiGianXeMayPhut: t.thoiGianXeMayPhut,
                thoiGianDiBoPhut: t.thoiGianDiBoPhut,
                chiDanTungBuoc: t.chiDanTungBuoc
            )
        }
        if tuyenDangLocTrenBanDo == id {
            tuyenDangLocTrenBanDo = nil
        }
        datCoDaChinhTuyenThuCong(true)
        keHoachMaTran = kh
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
        capNhatGiaoDienMaTran()
        dongBoLichLenDMX275Nen()
    }

    private func tinhUocLuongNhanhChoTuyen(_ tuyen: inout TuyenPhatToRoiMaTran, giuDuongThucTe: Bool = false) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let tenXP = tenXuatPhatHienTai()
        tuyen.tenDiemXuatPhat = tenXP
        var coords: [[Double]] = [[dau.latitude, dau.longitude]]
        for d in tuyen.cacDiemMucTieu {
            coords.append([d.viDo, d.kinhDo])
        }
        tuyen.cacToaDo = coords
        tuyen.soDiemNong = tuyen.cacDiemMucTieu.count
        if tuyen.cacDiemMucTieu.isEmpty {
            tuyen.moTaDiemNong = "Chạm bản đồ để thêm điểm dừng phát tờ rơi"
        } else {
            let dsTen = tuyen.cacDiemMucTieu.prefix(4).map { $0.ten }.joined(separator: ", ")
            tuyen.moTaDiemNong = tuyen.cacDiemMucTieu.count > 4 ? "\(dsTen) (+\(tuyen.cacDiemMucTieu.count - 4) điểm)" : dsTen
        }

        if !giuDuongThucTe {
            tuyen.toaDoDuongThucTe = []
            tuyen.laDuongThucTe = false
            var tongMet = 0.0
            var buoc: [BuocChiDanTuyen] = [
                BuocChiDanTuyen(stt: 1, hanhDong: "🚩 Xuất phát", noiDung: "Bắt đầu từ \(tenXP)", khoangCachMet: 0, laDiemDung: false)
            ]
            for i in 1..<coords.count {
                let p1 = CLLocation(latitude: coords[i - 1][0], longitude: coords[i - 1][1])
                let p2 = CLLocation(latitude: coords[i][0], longitude: coords[i][1])
                let seg = p1.distance(from: p2) * 1.28
                tongMet += seg
                if i - 1 < tuyen.cacDiemMucTieu.count {
                    let d = tuyen.cacDiemMucTieu[i - 1]
                    buoc.append(BuocChiDanTuyen(
                        stt: buoc.count + 1,
                        hanhDong: "📍 Điểm #\(i)",
                        noiDung: "Đến \(d.ten) • ước lượng \(BoDanDuongTuyenThucTe.dinhDangKhoangCach(seg))",
                        khoangCachMet: seg,
                        laDiemDung: true
                    ))
                }
            }
            tuyen.tongQuangDuongMet = tongMet
            tuyen.thoiGianXeMayPhut = tuyen.cacDiemMucTieu.isEmpty ? 0 : BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: tongMet)
            tuyen.thoiGianDiBoPhut = tuyen.cacDiemMucTieu.isEmpty ? 0 : BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: tongMet)
            tuyen.chiDanTungBuoc = buoc
        }
    }

    private func dongBoTenTuyenVaoCacO(trong kh: inout KeHoachMaTranTuan) {
        let banDoTuyen = Dictionary(uniqueKeysWithValues: kh.cacTuyen.map { ($0.id, $0) })
        kh.cacO = kh.cacO.map { o in
            guard let t = banDoTuyen[o.tuyenId] else { return o }
            return OMaTranPhatToRoi(
                id: o.id,
                thuIndex: o.thuIndex,
                buoi: o.buoi,
                tuyenId: o.tuyenId,
                tenTuyen: t.ten,
                moTaTuyen: t.moTaDiemNong,
                danhSachPG: o.danhSachPG,
                danhSachNV: o.danhSachNV,
                daPhat: o.daPhat
            )
        }
    }

    private func capNhatTuyenSauChinhSua(_ tuyenMoi: TuyenPhatToRoiMaTran, luuLichSu: Bool, henBamDuong: Bool) {
        guard var kh = keHoachMaTran,
              let idx = kh.cacTuyen.firstIndex(where: { $0.id == tuyenMoi.id }) else { return }
        if luuLichSu && dangChinhSuaTuyen && tuyenDangChinhId == tuyenMoi.id {
            lichSuChinhTuyen.append(kh.cacTuyen[idx])
            if lichSuChinhTuyen.count > 25 { lichSuChinhTuyen.removeFirst() }
        }
        kh.cacTuyen[idx] = tuyenMoi
        dongBoTenTuyenVaoCacO(trong: &kh)
        keHoachMaTran = kh
        datCoDaChinhTuyenThuCong(true)
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)

        veLaiGhimVaTuyenTrenBanDo()
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatThanhChinhSuaTuyen()

        if henBamDuong && tuyenMoi.cacToaDo.count >= 2 {
            henBamDuongWorkItem?.cancel()
            let idCanBam = tuyenMoi.id
            let work = DispatchWorkItem { [weak self] in
                self?.chayBamDuongChoTuyen(id: idCanBam, dongBoDMXSauKhiXong: false)
            }
            henBamDuongWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
        }
    }

    private func chayBamDuongChoTuyen(id: String, dongBoDMXSauKhiXong: Bool) {
        guard let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == id }),
              tuyen.cacToaDo.count >= 2 else { return }

        phienDanDuongID += 1
        let phienHienTai = phienDanDuongID
        let tenXP = tenXuatPhatHienTai()
        let soToaDoGoc = tuyen.cacToaDo

        if dangChinhSuaTuyen && tuyenDangChinhId == id {
            dangBamDuongChinhTuyen = true
            capNhatThanhChinhSuaTuyen()
        }

        BoDanDuongTuyenThucTe.dungChung.tinhDuongThucTeChoMotTuyen(
            tuyen: tuyen,
            tenDiemXuatPhat: tenXP
        ) { [weak self] daBamDuong in
            DispatchQueue.main.async {
                guard let self else { return }
                if self.dangChinhSuaTuyen && self.tuyenDangChinhId == id {
                    self.dangBamDuongChinhTuyen = false
                }
                guard self.phienDanDuongID == phienHienTai,
                      var khMoi = self.keHoachMaTran,
                      let idx = khMoi.cacTuyen.firstIndex(where: { $0.id == id }),
                      khMoi.cacTuyen[idx].cacToaDo == soToaDoGoc else {
                    self.capNhatThanhChinhSuaTuyen()
                    return
                }
                // Giữ tên & tên điểm mới nhất nếu người dùng hoặc geocoder vừa cập nhật trong lúc đang tính đường
                var banHopNhat = daBamDuong
                banHopNhat.ten = khMoi.cacTuyen[idx].ten
                banHopNhat.moTaDiemNong = khMoi.cacTuyen[idx].moTaDiemNong
                banHopNhat.cacDiemMucTieu = khMoi.cacTuyen[idx].cacDiemMucTieu
                khMoi.cacTuyen[idx] = banHopNhat
                self.keHoachMaTran = khMoi
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(khMoi)
                if !self.dangKeoGhimDiem {
                    self.veLaiGhimVaTuyenTrenBanDo()
                }
                self.capNhatKhungTuyenPhatToRoi()
                self.capNhatThanhChinhSuaTuyen()
                if dongBoDMXSauKhiXong {
                    self.dongBoLichLenDMX275Nen()
                }
            }
        }
    }

}


// MARK: - Màn Hình Đối Chiếu Tên & Thời Gian Làm Việc Đã Đồng Bộ Từ DMX275 (Cloudflare D1)

private final class HopXemLichCaDaQuetViewController: UITableViewController {
    private let cacNhom: [(tieuDe: String, danhSach: [LichTuanMotNguoi])]
    private let khiBamDanLichNV: (() -> Void)?

    init(
        dsPG: [LichTuanMotNguoi],
        dsNV: [LichTuanMotNguoi],
        tieuDePG: String,
        tieuDeNV: String,
        khiBamDanLichNV: (() -> Void)? = nil
    ) {
        var nhom: [(String, [LichTuanMotNguoi])] = []
        if !dsPG.isEmpty { nhom.append((tieuDePG, dsPG)) }
        if !dsNV.isEmpty { nhom.append((tieuDeNV, dsNV)) }
        self.cacNhom = nhom
        self.khiBamDanLichNV = khiBamDanLichNV
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let tong = cacNhom.reduce(0) { $0 + $1.danhSach.count }
        title = "Lịch ca (\(tong) người)"
        if khiBamDanLichNV != nil {
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                title: "📋 Dán lịch NV",
                style: .plain,
                target: self,
                action: #selector(bamDanLichNV)
            )
        }
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 104
    }

    @objc private func bamDanLichNV() {
        let cb = khiBamDanLichNV
        dismiss(animated: true) {
            cb?()
        }
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return cacNhom.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return cacNhom[section].tieuDe
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return cacNhom[section].danhSach.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellXemLichCa"
        let cell = tableView.dequeueReusableCell(withIdentifier: id)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        let nguoi = cacNhom[indexPath.section].danhSach[indexPath.row]
        let nganh = nguoi.nganhHang.isEmpty ? nguoi.nhom.rawValue : "\(nguoi.nhom.rawValue) • \(nguoi.nganhHang)"
        cell.textLabel?.text = "\(nguoi.ten) (\(nganh))"
        cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        cell.textLabel?.textColor = BangMauBCTD.chuChinh
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.lineBreakMode = .byWordWrapping
        cell.textLabel?.adjustsFontSizeToFitWidth = false

        let tenThuNgan = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
        var dongChiTiet: [String] = []
        for (i, ca) in nguoi.lich7Ngay.enumerated() where i < tenThuNgan.count {
            let caText = [ca.nhanCaGoc, ca.gioLamGoc].filter { !$0.isEmpty }.joined(separator: " ")
            let ranhTag: String
            if ca.dangLamSang && ca.dangLamChieu { ranhTag = "→ Sáng & Chiều" }
            else if ca.dangLamSang { ranhTag = "→ Sáng" }
            else if ca.dangLamChieu { ranhTag = "→ Chiều" }
            else { ranhTag = "(OFF)" }
            let noiDungCa = caText.isEmpty ? "Trống" : caText
            dongChiTiet.append("\(tenThuNgan[i]): \(noiDungCa) \(ranhTag)")
        }

        cell.detailTextLabel?.text = dongChiTiet.joined(separator: "\n")
        cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .medium)
        cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
        cell.detailTextLabel?.numberOfLines = 0
        cell.detailTextLabel?.lineBreakMode = .byWordWrapping
        cell.detailTextLabel?.adjustsFontSizeToFitWidth = false
        cell.selectionStyle = .none
        return cell
    }
}


// MARK: - Sổ Theo Dõi Xoay Tua Theo Tháng (Đảm Bảo 100% PG/NV Đều Đi Phát, Không Bỏ Sót Ai)

private final class HopSoXoayTuaThangViewController: UITableViewController {
    private var danhSach: [BanGhiXoayTuaThang]
    private let khiCapNhat: () -> Void

    init(danhSach: [BanGhiXoayTuaThang], khiCapNhat: @escaping () -> Void) {
        self.danhSach = danhSach
        self.khiCapNhat = khiCapNhat
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Xoay tua \(KhoSoXoayTuaThang.nhanThangHienTai())"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Reset tháng", style: .plain, target: self, action: #selector(bamResetThang))
        navigationItem.leftBarButtonItem?.tintColor = BangMauBCTD.doYeuChu
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamResetThang() {
        let ac = UIAlertController(title: "Reset sổ xoay tua tháng?", message: "Xóa bộ đếm lượt phát của \(KhoSoXoayTuaThang.nhanThangHienTai()) để tính lại từ đầu.", preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "Xóa & tính lại", style: .destructive) { [weak self] _ in
            KhoSoXoayTuaThang.dungChung.xoaSoThang()
            self?.danhSach = []
            self?.tableView.reloadData()
            self?.khiCapNhat()
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let chua = danhSach.filter { $0.cacTuanDaPhat.isEmpty }.count
        return "Người 0 lượt xếp trên cùng & tự động được ưu tiên vào tuần tiếp theo (Chưa phát: \(chua)/\(danhSach.count))"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return danhSach.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellSoThang"
        let cell = tableView.dequeueReusableCell(withIdentifier: id)
            ?? UITableViewCell(style: .value1, reuseIdentifier: id)
        let rec = danhSach[indexPath.row]
        let soLan = rec.cacTuanDaPhat.count
        cell.textLabel?.text = "\(rec.tenGoc) (\(rec.nhom.rawValue))"
        cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        cell.textLabel?.textColor = BangMauBCTD.chuChinh

        if soLan == 0 {
            cell.detailTextLabel?.text = "⚠️ 0 lượt (ưu tiên)"
            cell.detailTextLabel?.textColor = BangMauBCTD.doYeuChu
        } else {
            cell.detailTextLabel?.text = "✅ \(soLan) lượt"
            cell.detailTextLabel?.textColor = BangMauBCTD.xanhDatChu
        }
        cell.detailTextLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        cell.selectionStyle = .none
        return cell
    }
}

// MARK: - Hộp Quản Lý Từ Khóa & Đối Thủ Đã Loại Trừ

private final class HopQuanLyLoaiTruDoiThuViewController: UITableViewController {
    private let khiThayDoi: ([DiaDiemQuet]) -> Void
    private var dsTuKhoa: [String] = []
    private var dsDiaDiem: [DoiThuBiLoaiTru] = []

    init(khiThayDoi: @escaping ([DiaDiemQuet]) -> Void) {
        self.khiThayDoi = khiThayDoi
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError("Khong ho tro coder") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "🚫 Lọc & Loại Trừ Đối Thủ"
        view.backgroundColor = BangMauBCTD.nenTrang
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "+ Từ khóa", style: .plain, target: self, action: #selector(bamThemTuKhoa))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Xong", style: .done, target: self, action: #selector(bamDong))
        taiDuLieu()
    }

    private func taiDuLieu() {
        dsTuKhoa = KhoLoaiTruDoiThu.dungChung.layDanhSachTuKhoa()
        dsDiaDiem = KhoLoaiTruDoiThu.dungChung.layDanhSachDiaDiemBiLoai()
        tableView.reloadData()
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamThemTuKhoa() {
        let ac = UIAlertController(
            title: "Thêm từ khóa loại trừ đối thủ",
            message: "Nhập 1 hoặc nhiều từ khóa cách nhau bởi dấu phẩy (VD: điện cơ, sửa chữa, cầm đồ). Mọi cửa hàng chứa từ khóa này sẽ không đưa vào mục Đối thủ.",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = "VD: điện cơ, sửa chữa, cầm đồ..."
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Thêm", style: .default) { [weak self] _ in
            guard let self else { return }
            let raw = ac.textFields?.first?.text ?? ""
            let daThem = KhoLoaiTruDoiThu.dungChung.themTuKhoa(raw)
            if daThem > 0 {
                self.taiDuLieu()
                self.khiThayDoi([])
            }
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 3
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0:
            return "🏷️ Từ khóa loại trừ tự động (\(dsTuKhoa.count)) — vuốt trái để xóa"
        case 1:
            return "🚫 Đối thủ đã loại trừ riêng (\(dsDiaDiem.count)) — bấm hoặc vuốt để khôi phục"
        default:
            return "Thao tác nhanh"
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 0 {
            return "Mặc định có sẵn từ khóa \"điện cơ\". Bạn có thể thêm nhiều từ khóa bất kỳ (không phân biệt hoa/thường hay dấu tiếng Việt)."
        }
        if section == 1 {
            return "Khi bấm vào 1 đối thủ trên bản đồ hoặc trong bảng chi tiết, bạn có thể chọn \"Loại trừ đối thủ này\" — các lần quét sau vẫn tự động ghi nhớ."
        }
        return nil
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return max(1, dsTuKhoa.count)
        case 1: return max(1, dsDiaDiem.count)
        default: return 2
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellLocDoiThu"
        let cell = tableView.dequeueReusableCell(withIdentifier: id)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        cell.accessoryType = .none
        cell.accessoryView = nil

        if indexPath.section == 0 {
            if dsTuKhoa.isEmpty {
                cell.textLabel?.text = "Chưa có từ khóa loại trừ nào (bấm \"+ Từ khóa\" ở góc trên trái)."
                cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
                cell.textLabel?.textColor = BangMauBCTD.chuMo
                cell.textLabel?.numberOfLines = 0
                cell.detailTextLabel?.text = nil
                cell.selectionStyle = .none
            } else {
                cell.textLabel?.text = "🏷️  \(dsTuKhoa[indexPath.row])"
                cell.textLabel?.font = .systemFont(ofSize: 14.5, weight: .bold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                cell.textLabel?.numberOfLines = 0
                cell.detailTextLabel?.text = "Vuốt sang trái để xóa từ khóa"
                cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .regular)
                cell.detailTextLabel?.textColor = BangMauBCTD.chuMo
                cell.selectionStyle = .none
            }
            return cell
        }

        if indexPath.section == 1 {
            if dsDiaDiem.isEmpty {
                cell.textLabel?.text = "Chưa loại trừ riêng đối thủ nào."
                cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
                cell.textLabel?.textColor = BangMauBCTD.chuMo
                cell.textLabel?.numberOfLines = 0
                cell.detailTextLabel?.text = nil
                cell.selectionStyle = .none
            } else {
                let item = dsDiaDiem[indexPath.row]
                cell.textLabel?.text = item.ten
                cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                cell.textLabel?.numberOfLines = 0
                let dc = item.diaChi.isEmpty ? "" : "\(item.diaChi) • "
                cell.detailTextLabel?.text = "\(dc)Đã loại lúc \(item.ngayLoaiTru) (chạm để khôi phục)"
                cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .regular)
                cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
                cell.detailTextLabel?.numberOfLines = 0
                cell.selectionStyle = .default
            }
            return cell
        }

        cell.detailTextLabel?.text = nil
        cell.selectionStyle = .default
        if indexPath.row == 0 {
            cell.textLabel?.text = "➕ Thêm từ khóa loại trừ mới"
            cell.textLabel?.font = .systemFont(ofSize: 14.5, weight: .bold)
            cell.textLabel?.textColor = BangMauBCTD.xanhChuDao
        } else {
            cell.textLabel?.text = "♻️ Khôi phục tất cả đối thủ đã loại (\(dsDiaDiem.count))"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
            cell.textLabel?.textColor = dsDiaDiem.isEmpty ? BangMauBCTD.chuMo : BangMauBCTD.doYeuChu
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1 && !dsDiaDiem.isEmpty {
            let item = dsDiaDiem[indexPath.row]
            let ac = UIAlertController(
                title: "Khôi phục đối thủ?",
                message: "Đưa \"\(item.ten)\" quay lại danh sách Đối thủ.",
                preferredStyle: .alert
            )
            ac.addAction(UIAlertAction(title: "Khôi phục", style: .default) { [weak self] _ in
                guard let self else { return }
                if let kp = KhoLoaiTruDoiThu.dungChung.khoiPhucDiaDiem(id: item.id) {
                    self.taiDuLieu()
                    self.khiThayDoi([kp.thanhDiaDiemQuet()])
                }
            })
            ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
            present(ac, animated: true)
            return
        }

        if indexPath.section == 2 {
            if indexPath.row == 0 {
                bamThemTuKhoa()
            } else if !dsDiaDiem.isEmpty {
                let ac = UIAlertController(
                    title: "Khôi phục tất cả \(dsDiaDiem.count) đối thủ?",
                    message: "Toàn bộ đối thủ đã loại trừ riêng sẽ được đưa trở lại danh sách (các từ khóa loại trừ vẫn giữ nguyên).",
                    preferredStyle: .alert
                )
                ac.addAction(UIAlertAction(title: "Khôi phục tất cả", style: .destructive) { [weak self] _ in
                    guard let self else { return }
                    let tatCa = KhoLoaiTruDoiThu.dungChung.xoaTatCaDiaDiemBiLoai().map { $0.thanhDiaDiemQuet() }
                    self.taiDuLieu()
                    self.khiThayDoi(tatCa)
                })
                ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
                present(ac, animated: true)
            }
        }
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        if indexPath.section == 0 && !dsTuKhoa.isEmpty {
            let xoa = UIContextualAction(style: .destructive, title: "Xóa") { [weak self] _, _, done in
                guard let self else { done(false); return }
                KhoLoaiTruDoiThu.dungChung.xoaTuKhoa(tai: indexPath.row)
                self.taiDuLieu()
                self.khiThayDoi([])
                done(true)
            }
            return UISwipeActionsConfiguration(actions: [xoa])
        }
        if indexPath.section == 1 && !dsDiaDiem.isEmpty {
            let item = dsDiaDiem[indexPath.row]
            let kp = UIContextualAction(style: .normal, title: "Khôi phục") { [weak self] _, _, done in
                guard let self else { done(false); return }
                if let restored = KhoLoaiTruDoiThu.dungChung.khoiPhucDiaDiem(id: item.id) {
                    self.taiDuLieu()
                    self.khiThayDoi([restored.thanhDiaDiemQuet()])
                }
                done(true)
            }
            kp.backgroundColor = BangMauBCTD.xanhLaDam
            return UISwipeActionsConfiguration(actions: [kp])
        }
        return nil
    }
}

// MARK: - Hộp Chỉnh Sửa Tuyến Đường & Danh Sách Điểm Dừng Phát Tờ Rơi

private final class HopChinhSuaTuyenPhatToRoiViewController: UITableViewController {
    private var tuyen: TuyenPhatToRoiMaTran
    private let tamToaDo: CLLocationCoordinate2D
    private let coTheXoaTuyen: Bool
    private let khiLuu: (TuyenPhatToRoiMaTran) -> Void
    private let khiChinhTrenBanDo: (TuyenPhatToRoiMaTran) -> Void
    private let khiXoaTuyen: () -> Void

    init(
        tuyen: TuyenPhatToRoiMaTran,
        tamToaDo: CLLocationCoordinate2D,
        coTheXoaTuyen: Bool,
        khiLuu: @escaping (TuyenPhatToRoiMaTran) -> Void,
        khiChinhTrenBanDo: @escaping (TuyenPhatToRoiMaTran) -> Void,
        khiXoaTuyen: @escaping () -> Void
    ) {
        self.tuyen = tuyen
        self.tamToaDo = tamToaDo
        self.coTheXoaTuyen = coTheXoaTuyen
        self.khiLuu = khiLuu
        self.khiChinhTrenBanDo = khiChinhTrenBanDo
        self.khiXoaTuyen = khiXoaTuyen
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError("Khong ho tro coder") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "✏️ Chỉnh sửa tuyến"
        view.backgroundColor = BangMauBCTD.nenTrang
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Hủy", style: .plain, target: self, action: #selector(bamHuy))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Lưu", style: .done, target: self, action: #selector(bamLuu))
        tableView.setEditing(true, animated: false)
        tableView.allowsSelectionDuringEditing = true
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
    }

    @objc private func bamHuy() {
        dismiss(animated: true)
    }

    @objc private func bamLuu() {
        dongBoToaDoVaThongKe()
        let ketQua = tuyen
        let luuCallback = khiLuu
        dismiss(animated: true) {
            luuCallback(ketQua)
        }
    }

    private func dongBoToaDoVaThongKe(giuDuongThucTe: Bool = false) {
        var coords: [[Double]] = [[tamToaDo.latitude, tamToaDo.longitude]]
        for d in tuyen.cacDiemMucTieu {
            coords.append([d.viDo, d.kinhDo])
        }
        tuyen.cacToaDo = coords
        tuyen.soDiemNong = tuyen.cacDiemMucTieu.count
        if tuyen.cacDiemMucTieu.isEmpty {
            tuyen.moTaDiemNong = "Chạm bản đồ để thêm điểm dừng phát tờ rơi"
        } else if tuyen.moTaDiemNong.isEmpty || tuyen.moTaDiemNong.hasPrefix("Chạm bản đồ") {
            let top = tuyen.cacDiemMucTieu.prefix(4).map { $0.ten }.joined(separator: ", ")
            tuyen.moTaDiemNong = tuyen.cacDiemMucTieu.count > 4 ? "\(top) (+\(tuyen.cacDiemMucTieu.count - 4) điểm)" : top
        }
        if !giuDuongThucTe {
            tuyen.toaDoDuongThucTe = []
            tuyen.laDuongThucTe = false
            var tongMet = 0.0
            for i in 1..<coords.count {
                let p1 = CLLocation(latitude: coords[i - 1][0], longitude: coords[i - 1][1])
                let p2 = CLLocation(latitude: coords[i][0], longitude: coords[i][1])
                tongMet += p1.distance(from: p2) * 1.28
            }
            tuyen.tongQuangDuongMet = tongMet
            tuyen.thoiGianXeMayPhut = tuyen.cacDiemMucTieu.isEmpty ? 0 : BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: tongMet)
            tuyen.thoiGianDiBoPhut = tuyen.cacDiemMucTieu.isEmpty ? 0 : BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: tongMet)
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 3
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0:
            return "Thông tin tuyến phát tờ rơi"
        case 1:
            return "📍 Các điểm dừng theo thứ tự (\(tuyen.cacDiemMucTieu.count)) — Kéo ≡ để đổi thứ tự"
        default:
            return "Thao tác tuyến"
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 1 {
            return "Chạm vào 1 điểm dừng để đổi tên. Kéo biểu tượng ≡ bên phải để sắp xếp lại thứ tự đi. Bấm nút đỏ bên trái để xóa điểm."
        }
        return nil
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return 3
        case 1: return max(1, tuyen.cacDiemMucTieu.count)
        default: return coTheXoaTuyen ? 4 : 3
        }
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        return indexPath.section == 1 && !tuyen.cacDiemMucTieu.isEmpty
    }

    override func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        return indexPath.section == 1 && tuyen.cacDiemMucTieu.count > 1
    }

    override func tableView(_ tableView: UITableView, targetIndexPathForMoveFromRowAt sourceIndexPath: IndexPath, toProposedIndexPath proposedDestinationIndexPath: IndexPath) -> IndexPath {
        if proposedDestinationIndexPath.section != 1 {
            let row = proposedDestinationIndexPath.section < 1 ? 0 : max(0, tuyen.cacDiemMucTieu.count - 1)
            return IndexPath(row: row, section: 1)
        }
        return proposedDestinationIndexPath
    }

    override func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard sourceIndexPath.section == 1, destinationIndexPath.section == 1,
              sourceIndexPath.row < tuyen.cacDiemMucTieu.count else { return }
        let item = tuyen.cacDiemMucTieu.remove(at: sourceIndexPath.row)
        let dich = min(destinationIndexPath.row, tuyen.cacDiemMucTieu.count)
        tuyen.cacDiemMucTieu.insert(item, at: dich)
        dongBoToaDoVaThongKe()
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete && indexPath.section == 1 && indexPath.row < tuyen.cacDiemMucTieu.count {
            tuyen.cacDiemMucTieu.remove(at: indexPath.row)
            dongBoToaDoVaThongKe()
            tableView.reloadData()
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellChinhTuyen"
        let cell = tableView.dequeueReusableCell(withIdentifier: id)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        cell.accessoryType = .none
        cell.textLabel?.numberOfLines = 0
        cell.detailTextLabel?.numberOfLines = 0

        if indexPath.section == 0 {
            if indexPath.row == 0 {
                cell.textLabel?.text = "🏷️ Tên tuyến: \(tuyen.ten)"
                cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
                cell.textLabel?.textColor = tuyen.mauTuyen
                cell.detailTextLabel?.text = "Chạm để đổi tên tuyến"
                cell.detailTextLabel?.textColor = BangMauBCTD.chuMo
                cell.selectionStyle = .default
            } else if indexPath.row == 1 {
                cell.textLabel?.text = "📝 Ghi chú tuyến"
                cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                cell.detailTextLabel?.text = tuyen.moTaDiemNong.isEmpty ? "Chạm để nhập mô tả khu vực phát" : tuyen.moTaDiemNong
                cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
                cell.selectionStyle = .default
            } else {
                let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)
                let xm = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianXeMayPhut)
                let db = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianDiBoPhut)
                cell.textLabel?.text = "🚩 Xuất phát: \(tuyen.tenDiemXuatPhat.isEmpty ? "Siêu thị" : tuyen.tenDiemXuatPhat)"
                cell.textLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                cell.detailTextLabel?.text = tuyen.cacDiemMucTieu.isEmpty
                    ? "Chưa có điểm dừng nào"
                    : "📏 \(km) • 🛵 ~\(xm) • 🚶 ~\(db)"
                cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
                cell.selectionStyle = .none
            }
            return cell
        }

        if indexPath.section == 1 {
            if tuyen.cacDiemMucTieu.isEmpty {
                cell.textLabel?.text = "Chưa có điểm dừng nào. Hãy chọn \"📍 Thêm điểm trên bản đồ\" hoặc \"🔍 Tìm đường/địa chỉ\" bên dưới."
                cell.textLabel?.font = .systemFont(ofSize: 13, weight: .medium)
                cell.textLabel?.textColor = BangMauBCTD.chuMo
                cell.detailTextLabel?.text = nil
                cell.selectionStyle = .none
            } else {
                let d = tuyen.cacDiemMucTieu[indexPath.row]
                cell.textLabel?.text = "#\(indexPath.row + 1)  \(d.ten)"
                cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                let toaDoText = String(format: "%.5f, %.5f", d.viDo, d.kinhDo)
                cell.detailTextLabel?.text = d.diaChi.isEmpty ? "Chạm để đổi tên • \(toaDoText)" : "\(d.diaChi) • Chạm để đổi tên"
                cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .regular)
                cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
                cell.selectionStyle = .default
            }
            return cell
        }

        cell.detailTextLabel?.text = nil
        cell.selectionStyle = .default
        switch indexPath.row {
        case 0:
            cell.textLabel?.text = "🔍 Tìm tên đường / địa chỉ để thêm điểm"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
            cell.textLabel?.textColor = BangMauBCTD.xanhChuDao
        case 1:
            cell.textLabel?.text = "📍 Chấm / kéo điểm trực tiếp trên bản đồ"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
            cell.textLabel?.textColor = BangMauBCTD.xanhLaDam
        case 2:
            cell.textLabel?.text = "🔄 Đảo ngược chiều đi của tuyến"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
            cell.textLabel?.textColor = tuyen.cacDiemMucTieu.count >= 2 ? BangMauBCTD.chuChinh : BangMauBCTD.chuMo
        default:
            cell.textLabel?.text = "🗑️ Xóa tuyến này"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
            cell.textLabel?.textColor = BangMauBCTD.doYeuChu
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        if indexPath.section == 0 {
            if indexPath.row == 0 {
                moHopSuaChuoi(tieuDe: "Đổi tên tuyến", giaTriCu: tuyen.ten, goiY: "VD: Tuyến 1 — Đường Quang Trung") { [weak self] moi in
                    guard let self, !moi.isEmpty else { return }
                    self.tuyen.ten = moi
                    self.tableView.reloadSections(IndexSet(integer: 0), with: .none)
                }
            } else if indexPath.row == 1 {
                moHopSuaChuoi(tieuDe: "Ghi chú / khu vực phát", giaTriCu: tuyen.moTaDiemNong, goiY: "VD: Trục đường chính & khu dân cư phía Đông") { [weak self] moi in
                    guard let self else { return }
                    self.tuyen.moTaDiemNong = moi
                    self.tableView.reloadSections(IndexSet(integer: 0), with: .none)
                }
            }
            return
        }

        if indexPath.section == 1 && indexPath.row < tuyen.cacDiemMucTieu.count {
            let d = tuyen.cacDiemMucTieu[indexPath.row]
            let ac = UIAlertController(title: "Sửa điểm dừng #\(indexPath.row + 1)", message: nil, preferredStyle: .alert)
            ac.addTextField { tf in
                tf.placeholder = "Tên điểm dừng..."
                tf.text = d.ten
                tf.clearButtonMode = .whileEditing
            }
            ac.addTextField { tf in
                tf.placeholder = "Địa chỉ / ghi chú (tùy chọn)..."
                tf.text = d.diaChi
                tf.clearButtonMode = .whileEditing
            }
            ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self, weak ac] _ in
                guard let self, indexPath.row < self.tuyen.cacDiemMucTieu.count else { return }
                let tenMoi = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let dcMoi = (ac?.textFields?.count ?? 0) > 1 ? (ac?.textFields?[1].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : d.diaChi
                if !tenMoi.isEmpty {
                    self.tuyen.cacDiemMucTieu[indexPath.row].ten = tenMoi
                }
                self.tuyen.cacDiemMucTieu[indexPath.row].diaChi = dcMoi
                self.tableView.reloadRows(at: [indexPath], with: .none)
            })
            ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
            present(ac, animated: true)
            return
        }

        if indexPath.section == 2 {
            switch indexPath.row {
            case 0:
                moHopTimDiaChiThemDiem()
            case 1:
                dongBoToaDoVaThongKe()
                let ketQua = tuyen
                let chinhCallback = khiChinhTrenBanDo
                dismiss(animated: true) {
                    chinhCallback(ketQua)
                }
            case 2:
                guard tuyen.cacDiemMucTieu.count >= 2 else { return }
                tuyen.cacDiemMucTieu.reverse()
                dongBoToaDoVaThongKe()
                tableView.reloadData()
            default:
                let ac = UIAlertController(
                    title: "Xóa “\(tuyen.ten)”?",
                    message: "Tuyến này và các lịch phân công gắn với tuyến này sẽ bị xóa khỏi bản đồ.",
                    preferredStyle: .alert
                )
                ac.addAction(UIAlertAction(title: "Xóa tuyến", style: .destructive) { [weak self] _ in
                    guard let self else { return }
                    let xoaCallback = self.khiXoaTuyen
                    self.dismiss(animated: true) {
                        xoaCallback()
                    }
                })
                ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
                present(ac, animated: true)
            }
        }
    }

    private func moHopSuaChuoi(tieuDe: String, giaTriCu: String, goiY: String, khiLuu: @escaping (String) -> Void) {
        let ac = UIAlertController(title: tieuDe, message: nil, preferredStyle: .alert)
        ac.addTextField { tf in
            tf.placeholder = goiY
            tf.text = giaTriCu
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak ac] _ in
            let text = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            khiLuu(text)
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    private func moHopTimDiaChiThemDiem() {
        let ac = UIAlertController(
            title: "Thêm điểm dừng vào tuyến",
            message: "Nhập tên đường, khu dân cư, ngã tư hoặc địa chỉ gần siêu thị để tìm và thêm vào tuyến.",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = "VD: Đường Quang Trung, Ngã tư..."
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Tìm", style: .default) { [weak self, weak ac] _ in
            guard let self else { return }
            let tuKhoa = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tuKhoa.isEmpty else { return }
            self.timVaChonDiaChiThemDiem(tuKhoa: tuKhoa)
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    private func timVaChonDiaChiThemDiem(tuKhoa: String) {
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = tuKhoa
        req.region = MKCoordinateRegion(center: tamToaDo, latitudinalMeters: 10000, longitudinalMeters: 10000)
        MKLocalSearch(request: req).start { [weak self] resp, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let items = Array((resp?.mapItems ?? []).prefix(6))
                guard !items.isEmpty else {
                    let tb = UIAlertController(title: "Không tìm thấy địa điểm", message: "Thử nhập rõ hơn tên đường kèm quận/huyện, hoặc chọn \"Chấm điểm trực tiếp trên bản đồ\".", preferredStyle: .alert)
                    tb.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(tb, animated: true)
                    return
                }
                let chon = UIAlertController(title: "Chọn điểm dừng muốn thêm", message: "Kết quả cho “\(tuKhoa)”", preferredStyle: .actionSheet)
                for item in items {
                    let ten = item.name ?? tuKhoa
                    let dc = [item.placemark.thoroughfare, item.placemark.subLocality, item.placemark.locality].compactMap { $0 }.joined(separator: ", ")
                    let nhan = dc.isEmpty ? ten : "\(ten) — \(dc)"
                    chon.addAction(UIAlertAction(title: "📍 \(nhan)", style: .default) { [weak self] _ in
                        guard let self else { return }
                        let c = item.placemark.coordinate
                        let diemMoi = DiemMucTieuTuyen(
                            id: "diem_\(UUID().uuidString.prefix(8))",
                            ten: ten,
                            diaChi: dc,
                            loaiRaw: "Tự chọn",
                            viDo: c.latitude,
                            kinhDo: c.longitude
                        )
                        self.tuyen.cacDiemMucTieu.append(diemMoi)
                        self.dongBoToaDoVaThongKe()
                        self.tableView.reloadData()
                    })
                }
                chon.addAction(UIAlertAction(title: "Hủy", style: .cancel))
                if let pop = chon.popoverPresentationController {
                    pop.sourceView = self.view
                    pop.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
                }
                self.present(chon, animated: true)
            }
        }
    }
}
