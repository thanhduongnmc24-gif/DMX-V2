import UIKit
import MapKit
import CoreLocation
import Security

final class ManHinhBanDoKhuVuc: UIViewController, MKMapViewDelegate, CLLocationManagerDelegate, UITextFieldDelegate, UIGestureRecognizerDelegate, MKLocalSearchCompleterDelegate {

    enum KieuNenBanDo: Int {
        case googleDuongPho = 0
        case googleVeTinh = 1
        case appleMap = 2
    }

    static let khoaViDoLuu = "dmx_bando_tam_lat_v1"
    static let khoaKinhDoLuu = "dmx_bando_tam_lon_v1"
    static let khoaBanKinhLuu = "dmx_bando_bankinh_v1"
    static let khoaDaChinhTuyenThuCong = "dmx_bando_da_chinh_tuyen_thu_cong_v1"

    // Trạng thái dữ liệu
    let quanLyViTri = CLLocationManager()
    var tamQuet: CLLocationCoordinate2D = CLLocationCoordinate2D(latitude: 16.0544, longitude: 108.2022)
    var tenTamQuet: String = "Tâm quét (Siêu thị)"
    var banKinhMet: Double = 2000
    var kieuNenBanDo: KieuNenBanDo = .googleDuongPho
    var hienTuyenToRoi: Bool = true
    var dangPhongToBanDo: Bool = false
    var dangQuet: Bool = false

    var dsSieuThiDaLuu: [DiaDiemSieuThiLuu] = []
    var tatCaDiaDiem: [DiaDiemQuet] = []
    var ketQuaTuyen: KetQuaTuyenPhatToRoi? = nil
    var thoiGianQuetGanNhat: String = ""
    var nguonQuetGanNhat: [String] = []
    var thongBaoQuetLuu: String = ""
    var phienDanDuongID: Int = 0
    var lopTileGoogle: MKTileOverlay?

    // Giao diện chính
    let cuonChinh = UIScrollView()
    let nganChinh = UIStackView()

    // Thanh chuyển 3 tab con gọn gàng: Bản đồ (tích hợp Quét điểm thu gọn) | Lịch phát | Kiểm soát
    let chonTabConKhuVuc = UISegmentedControl(items: ["🗺️ Bản đồ", "📅 Lịch phát", "🛡️ Kiểm soát"])
    let nganTabBanDo = UIStackView()
    let nganTabQuetDiem = UIStackView()
    let nganTabLichPhat = UIStackView()
    let nganTabKiemSoat = UIStackView()

    // Thanh tóm tắt siêu thị & panel thiết lập có thể thu gọn (mặc định gọn để Bản đồ hiện ngay trên cùng)
    let khungThanhTomTatBanDo = UIView()
    let nhanTenSieuThiTomTat = UILabel()
    let nhanPhuTomTatBanDo = UILabel()
    let nutMoThietLapBanDo = UIButton(type: .system)
    let nutDongBoNhanhBanDo = UIButton(type: .system)
    let khungDieuKhienQuet = UIView()
    var dangMoThietLapBanDo: Bool = false

    // Dải cảnh báo sai tuyến nổi gọn ngay trên Bản đồ (bấm để nhảy thẳng sang Tab Kiểm soát)
    let khungCanhBaoSaiBanDo = UIControl()
    let nhanCanhBaoSaiBanDo = UILabel()

    // Thanh xem thử bản nháp phân tuyến trên Bản đồ (ẩn khi không xem thử)
    let khungXemThuBanNhap = UIView()
    let nhanXemThuBanNhap = UILabel()
    let nutDuyetBanNhapXemThu = UIButton(type: .system)
    let nutThoatXemThuBanNhap = UIButton(type: .system)

    // Trạng thái cụm Web vệ tinh riêng & Bản nháp từ DMX275
    var webUrlCaNhan: String? = nil
    var webSsoUrlCaNhan: String? = nil
    var nguoiChotTuyenHienTai: String = "Admin"
    var soBanNhapChoDuyet: Int = 0
    var keHoachChinhThucTuWeb: KeHoachMaTranTuan? = nil
    var nguoiCapNhatWebGanNhat: String? = nil
    var banNhapDangXemThu: (draft: DichVuDongBo.BanNhapTuyenToRoiDMX, keHoachTruocDo: KeHoachMaTranTuan?)? = nil

    // Khối phân quyền Chốt tuyến & Bản nháp trong Tab Lịch phát
    let khungQuyenChotTuyen = UIView()
    let nhanQuyenChotTuyen = UILabel()
    let nutPhatHanhHoacGuiNhap = UIButton(type: .system)
    let nutMoBanNhapTuyen = UIButton(type: .system)
    let nutDanLichNVNhanh = UIButton(type: .system)
    let nutTaiBanChinhThucTuWeb = UIButton(type: .system)
    let hangNutQuyen = UIStackView()
    let hangNutQuyenDuoi = UIStackView()

    // Nút mở/thu gọn lưới 2x2 cấu hình chia tuyến trong Tab Lịch phát
    let nutMoCauHinhChiaTuyen = UIButton(type: .system)
    let khungCauHinhTuyenBoc = UIView()
    var dangMoCauHinhChiaTuyen: Bool = false

    // Giao diện trực quan trong Tab Kiểm soát (thống kê nhanh + lọc + danh sách check-in sai/đúng điểm)
    let nhanSoTongKiemSoat = UILabel()
    let nhanSoDungKiemSoat = UILabel()
    let nhanSoSaiKiemSoat = UILabel()
    let theKPISaiKiemSoat = UIView()
    let chonLocKiemSoat = UISegmentedControl(items: ["🚨 Sai điểm", "📸 Tất cả", "🟢 Đúng tuyến"])
    let nganDanhSachKiemSoat = UIStackView()

    // Khối điều khiển tìm kiếm, siêu thị đã lưu & bán kính
    let oTimDiaChi = UITextField()
    let nutTimDiaChi = UIButton(type: .system)
    let nutViTriToi = UIButton(type: .system)
    let boGoiYDiaChi = MKLocalSearchCompleter()
    var dsGoiYTimKiem: [MKLocalSearchCompletion] = []
    var dsKetQuaTimDiaChi: [MKMapItem] = []
    let khungKetQuaTimDiaChi = UIView()
    let nhanTieuDeKetQuaTim = UILabel()
    let nganKetQuaTimDiaChi = UIStackView()
    let nutLuuSieuThi = UIButton(type: .system)
    let cuonSieuThiDaLuu = UIScrollView()
    let nganSieuThiDaLuu = UIStackView()
    let nhanGoiYSieuThi = UILabel()
    let oNhapBanKinh = UITextField()
    let nutQuetKhuVuc = UIButton(type: .system)
    let vongQuayQuet = UIActivityIndicatorView(style: .medium)
    let nhanTrangThaiQuet = UILabel()
    let nutLocDoiThu = UIButton(type: .system)
    let nutCauHinhGoogleKey = UIButton(type: .system)
    let nutThemTuyenMoiHeader = UIButton(type: .system)
    var cacNutBanKinhNhanh: [UIButton] = []
    let nutChonBanKinhPhatQuet = UIButton(type: .system)
    var cacNutBanKinhPhatNhanh: [UIButton] = []
    let nutChonSoTuyenQuet = UIButton(type: .system)
    var cacNutSoTuyenQuetNhanh: [UIButton] = []

    // Khối Bản đồ & Thanh chỉnh sửa tuyến phát tờ rơi trực tiếp
    let khungBanDo = UIView()
    var rangBuocChieuCaoBanDo: NSLayoutConstraint?
    let banDo = MKMapView()
    let chonKieuBanDo = UISegmentedControl(items: ["GG Bản đồ", "GG Vệ tinh", "Apple"])
    let nutCheDoTrangThaiPhat = UIButton(type: .system)
    let nutBatTatTuyen = UIButton(type: .system)
    let nutPhongToBanDo = UIButton(type: .system)
    let nhanGoiYBanDo = UILabel()
    var cheDoTrangThaiPhat: Bool = false

    var dangChinhSuaTuyen: Bool = false
    var tuyenDangChinhId: String? = nil
    var lichSuChinhTuyen: [TuyenPhatToRoiMaTran] = []
    var daChinhSuaTuyenThuCong: Bool = false
    var henBamDuongWorkItem: DispatchWorkItem? = nil
    var chamThemDiemBanDo: UITapGestureRecognizer? = nil
    var dangBamDuongChinhTuyen: Bool = false
    var dangKeoGhimDiem: Bool = false

    let khungThanhChinhTuyen = UIView()
    let nhanTieuDeChinhTuyen = UILabel()
    let nhanGoiYChinhTuyen = UILabel()
    let vongQuayChinhTuyen = UIActivityIndicatorView(style: .medium)
    let nutDanhSachDiemChinh = UIButton(type: .system)
    let nutHoanTacChinh = UIButton(type: .system)
    let nutBamDuongChinh = UIButton(type: .system)
    let nutLuuXongChinh = UIButton(type: .system)

    // Dữ liệu check-in đồng bộ từ PWA (Google Sheet BC-Phát tờ rơi)
    var dsCheckInPWA: [BanGhiCheckInPWA] = KhoCheckInPWADongBo.dungChung.taiDanhSachLuu()
    var dangDongBoPWA: Bool = false

    // Khối xem nhanh lộ trình tuyến đang chọn (ẩn khi đã gộp gọn vào khung tuyến chính)
    let khungChiTietTuyenChon = UIView()
    let nhanTieuDeTuyenChon = UILabel()
    let nhanNoiDungTuyenChon = UILabel()
    let nutXemChiTietLoTrinh = UIButton(type: .system)
    let nutMoGGMapsTuyenChon = UIButton(type: .system)

    // 6 thẻ thống kê KPI 1 dòng duy nhất dưới bản đồ (bấm vào ô bất kỳ mở popup bảng chi tiết + xuất ảnh)
    let nhanSoTatCa = UILabel()
    let nhanSoDoiThu = UILabel()
    let nhanSoMWG = UILabel()
    let nhanSoTruongHoc = UILabel()
    let nhanSoCho = UILabel()
    let nhanSoKhac = UILabel()

    // Thẻ Chọn tuyến & Xem chỉ dẫn rẽ trái/phải (đã bỏ danh sách 1, 2, 3, 4...)
    let khungTuyenToRoi = UIView()
    let nhanTieuDeKhungTuyen = UILabel()
    let cuonChonTuyenChiDan = UIScrollView()
    let nganChonTuyenChiDan = UIStackView()
    let nhanTomTatTuyen = UILabel()
    let nhanKhungGioVang = UILabel()
    let nutChiDanTuyenToiUu = UIButton(type: .system)
    let nutChinhSuaTuyenTrongKhung = UIButton(type: .system)
    let nutMoGoogleMapsTuyen = UIButton(type: .system)
    let nutCopyKeHoach = UIButton(type: .system)

    // Trạng thái & giao diện Ma trận phát tờ rơi xoay vòng — Đồng bộ 2 chiều qua Cloudflare D1 + R2 (DMX275)
    var danhSachKhoiPG: [KhoiLichTuanExcel] = []
    var danhSachKhoiNV: [KhoiLichTuanExcel] = []
    var khoiLichPG: KhoiLichTuanExcel? = nil
    var khoiLichNV: KhoiLichTuanExcel? = nil
    var maCumWebDaNap: String = ""
    var keHoachMaTran: KeHoachMaTranTuan? = nil
    var cauHinhPhanTuyen: CauHinhPhanTuyenToRoi = KhoMaTranPhatToRoi.dungChung.taiCauHinhPhanTuyen()

    let khungMaTranToRoi = UIView()
    let nutNhacChuNhat = UIButton(type: .system)
    let khungNhacTuyen = UIView()
    let nhanNhacTuyenChuaPhat = UILabel()
    let nhanTrangThaiDongBo = UILabel()
    let nutDongBoDMX275 = UIButton(type: .system)
    let vongQuayDMX275 = UIActivityIndicatorView(style: .medium)
    let nutChonTuanPG = UIButton(type: .system)
    let nutCongDMX275 = UIButton(type: .system)
    let nutChonSoPG = UIButton(type: .system)
    let nutChonSoNV = UIButton(type: .system)
    let nutChonSoTuyen = UIButton(type: .system)
    let nutChonBanKinhToRoi = UIButton(type: .system)
    let nhanTomTatXoayVong = UILabel()
    let nutTaoMaTran = UIButton(type: .system)
    let nutCopyMaTran = UIButton(type: .system)
    let nutXemLichCa = UIButton(type: .system)
    let nutSoXoayTuaThang = UIButton(type: .system)
    let nutKiemSoatTuan = UIButton(type: .system)
    let nutLocNhanSuMaTran = UIButton(type: .system)
    let khungLichNhanSuChon = UIView()
    let nganLichNhanSuChon = UIStackView()
    var tenNhanSuDangLoc: String? = nil
    var tuyenDangLocTrenBanDo: String? = nil
    let cuonChuThichTuyen = UIScrollView()
    let nganChuThichTuyen = UIStackView()
    let chonLocMaTran = UISegmentedControl(items: ["Tất cả", "Chưa phát", "Đã phát", "🚨 Sai điểm"])
    let nganDanhSachMaTran = UIStackView()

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

    @objc func xuLyDoiQuyenTaiKhoan() {
        dongBoBoNhoTheoTaiKhoanNeuDoi()
        capNhatTrangThaiQuyenChotTuyen()
        dongBoToanBoTuDMX275(imLang: true)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        dongBoBoNhoTheoTaiKhoanNeuDoi()
        dongBoToanBoTuDMX275(imLang: true)
    }

    func dongBoBoNhoTheoTaiKhoanNeuDoi() {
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

    func khoiPhucTrangThaiDaLuu() {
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

    func luuTrangThaiTamVaBanKinh() {
        let ud = UserDefaults.standard
        ud.set(tamQuet.latitude, forKey: Self.khoaViDoLuu)
        ud.set(tamQuet.longitude, forKey: Self.khoaKinhDoLuu)
        ud.set(banKinhMet, forKey: Self.khoaBanKinhLuu)
    }

    func tenXuatPhatHienTai() -> String {
        let chon = danhSachTamDangChonDeQuet()
        if let dau = chon.first, !dau.ten.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return dau.ten
        }
        return tenTamQuet.isEmpty ? "Siêu thị (Tâm quét)" : tenTamQuet
    }

    func cauHinhViTri() {
        quanLyViTri.delegate = self
        quanLyViTri.desiredAccuracy = kCLLocationAccuracyBest
        // Chỉ tự lấy GPS lúc mở lần đầu khi chưa có dữ liệu quét hay tâm đã lưu (không ghi đè khu vực đã quét)
        let daCoTamHoacDuLieu = !tatCaDiaDiem.isEmpty || UserDefaults.standard.object(forKey: Self.khoaViDoLuu) != nil
        if !daCoTamHoacDuLieu && (quanLyViTri.authorizationStatus == .authorizedWhenInUse || quanLyViTri.authorizationStatus == .authorizedAlways) {
            quanLyViTri.requestLocation()
        }
    }

    func danhSachTamDangChonDeQuet() -> [(ten: String, toaDo: CLLocationCoordinate2D, laSieuThiLuu: Bool)] {
        let daChon = dsSieuThiDaLuu.filter { $0.dangChon }
        if !daChon.isEmpty {
            return daChon.map { ($0.ten, $0.toaDo, true) }
        }
        return [(tenTamQuet, tamQuet, false)]
    }

    // MARK: - Dựng Giao Diện

    func taoGiaoDien() {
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

    @objc func doiTabConKhuVuc() {
        view.endEditing(true)
        capNhatHienThiTheoTabCon(cuonLenDau: true)
    }

    func chuyenSangTabCon(_ idx: Int, cuonLenDau: Bool = true) {
        let muc = max(0, min(2, idx))
        if chonTabConKhuVuc.selectedSegmentIndex != muc {
            chonTabConKhuVuc.selectedSegmentIndex = muc
        }
        capNhatHienThiTheoTabCon(cuonLenDau: cuonLenDau)
    }

    func capNhatHienThiTheoTabCon(cuonLenDau: Bool) {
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

    func chuyenSangTabBanDoVaCuonDenBanDo() {
        chuyenSangTabCon(0, cuonLenDau: false)
        view.layoutIfNeeded()
        let yBanDo = khungBanDo.convert(CGPoint.zero, to: cuonChinh).y
        cuonChinh.setContentOffset(CGPoint(x: CGFloat(0), y: max(CGFloat(0), yBanDo - CGFloat(6))), animated: true)
    }

    func taoThanhTomTatBanDo() -> UIView {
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

    func taoThanhCanhBaoSaiBanDo() -> UIView {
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

    func taoThanhXemThuBanNhap() -> UIView {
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

    @objc func bamBatTatThietLapBanDo() {
        view.endEditing(true)
        dangMoThietLapBanDo.toggle()
        capNhatTrangThaiThuGonThietLapBanDo(dongBoHoa: true)
    }

    func capNhatTrangThaiThuGonThietLapBanDo(dongBoHoa: Bool) {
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

    func taoTheKetQuaQuetDiaDiem() -> UIView {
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

    @objc func bamMoBangTatCaDiaDiemQuet() {
        moPopupChiTietKhuVuc(boLocMacDinh: .tatCa)
    }

    func capNhatThanhTomTatBanDo() {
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

    @objc func bamXemCanhBaoSaiTuBanDo() {
        chonLocKiemSoat.selectedSegmentIndex = 0
        chuyenSangTabCon(2, cuonLenDau: true)
    }

    @objc func bamBatTatCauHinhChiaTuyen() {
        dangMoCauHinhChiaTuyen.toggle()
        capNhatTrangThaiThuGonCauHinhTuyen(dongBoHoa: true)
    }

    func capNhatTrangThaiThuGonCauHinhTuyen(dongBoHoa: Bool) {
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

    func taoKhungThe() -> UIView {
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

    func taoTheDieuKhienQuet() -> UIView {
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

    func dungLaiThanhSieuThiDaLuu() {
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

    func taoTheBanDo() -> UIView {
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

    func taoThanhChinhSuaTuyen() -> UIView {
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

    func taoKhungChiTietTuyenDangChon() -> UIView {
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

    func taoKhungThongKeKPI() -> UIView {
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

    func taoMotTheKPI(loai: LoaiDiaDiemQuet, nhanSo: UILabel, tagLoc: Int) -> UIControl {
        return taoMotTheKPITuyBien(
            tieuDe: loai.tieuDeNgan,
            bieuTuongSF: loai.bieuTuongSF,
            mauChuDao: loai.mauChuDao,
            mauNen: loai.mauNenNhat,
            nhanSo: nhanSo,
            tagLoc: tagLoc
        )
    }

    func taoMotTheKPITuyBien(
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

    func taoTheTuyenPhatToRoi() -> UIView {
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
}
