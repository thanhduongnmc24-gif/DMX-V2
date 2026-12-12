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

final class KhoDiaDiemSieuThi {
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

final class GhimTamQuetAnnotation: NSObject, MKAnnotation {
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

final class GhimDiaDiemAnnotation: NSObject, MKAnnotation {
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

final class TuyenPhatToRoiPolyline: MKPolyline {
    var laVienNen: Bool = false
    var mauTuyen: UIColor = BangMauBCTD.xanhDatVach
    var dangChinhSua: Bool = false
}

final class DuongCanhBaoSaiTuyenPolyline: MKPolyline {
    var laSaiSangTuyenKhac: Bool = true
}

final class VongBanKinhToRoiCircle: MKCircle {}

final class GhimNhanTuyenAnnotation: NSObject, MKAnnotation {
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

final class GhimDiemTuyenAnnotation: NSObject, MKAnnotation {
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

final class GhimBangChungAnnotation: NSObject, MKAnnotation {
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
