import UIKit
import PhotosUI
import UniformTypeIdentifiers
import ImageIO

final class ManHinhChinh: UIViewController, PHPickerViewControllerDelegate, UIDocumentPickerDelegate, UITextViewDelegate {
    enum NguonChonAnh {
        case thuVienAnh
        case tepTin
    }
    enum DinhDangFileBaoCao: String, CaseIterable {
        case excel = "Excel"
        case powerPoint = "PowerPoint"
    }
    enum CaBaoCaoTongQuan: Int, CaseIterable {
        case dauCa = 0
        case giuaCa = 1
        case cuoiCa = 2

        var tieuDe: String {
            switch self {
            case .dauCa: return "Đầu ca"
            case .giuaCa: return "Giữa ca"
            case .cuoiCa: return "Cuối ca"
            }
        }
    }
    enum TabTongQuan: Int, CaseIterable {
        case tienDoNoiBat = 0
        case baoCaoVanBan = 1
        case troLyAI = 2

        var tieuDe: String {
            switch self {
            case .tienDoNoiBat: return "🔥 Tiến độ"
            case .baoCaoVanBan: return "📋 Báo cáo"
            case .troLyAI: return "🤖 Trợ lý AI"
            }
        }
    }
    enum CheDoQuetAnh {
        case doanhThu(LoaiCheDoDoanhThu)
        case thiDua(LoaiCheDoDoanhThu)
        case thiDuaNhanVien(LoaiCheDoDoanhThu)
        case doanhThuNhanVien(LoaiCheDoDoanhThu)
        case gioCongNhanVien(LoaiCheDoDoanhThu)
        case tatCaAnhTheoTab(LoaiCheDoDoanhThu)
    }

    var ngayHienTai = TienIchNgay.lich.startOfDay(for: Date())
    var ngayHomNayKhiMoApp = TienIchNgay.lich.startOfDay(for: Date())
    var mucMenuChinh: MucMenuChinh = .doSoXemSo
    var mucConDoSo: MucConDoSo = .xemSo
    var tabXemSo: TabXemSo = .luyKe
    var cheDoDoanhThu: LoaiCheDoDoanhThu = .luyKe
    var cheDoQuet: CheDoQuetAnh = .thiDua(.luyKe)
    var thayTheBangThiDuaKhiQuet: Bool = true

    // Bộ nhớ đệm trạng thái bảng để bấm chuyển qua lại giữa các mục mượt tức thì (0ms)
    var dsThiDuaDaNapUI: [DongThiDua]?
    var cheDoThiDuaDaNapUI: LoaiCheDoDoanhThu?
    var kieuHienThiDaNapUI: KieuHienThiBaoCao?
    var phienBanThiDuaDaNapUI: Int = -1
    var khoaNgayThiDuaDaNapUI: String = ""
    var khoaCumChiSoDaNapUI: String = "" 
    var congViecTaoAnhBot: DispatchWorkItem?
    var khoaAnhBotDaTai: String = ""
    var maLanTaoAnhBot = UUID()
    var dangNapDuLieu = false
    var canNapDuLieuLai = false

    // Thanh điều hướng trên cùng (nằm trong nền của tab, bên dưới Menu trượt)
    let khungThanhDieuHuong = ThanhTopbarGradientView()
    let nutMoMenu = UIButton(type: .system)
    let nutNgay = UIButton(type: .system)
    let nutNhapTatCa = UIButton(type: .system)
    let nutXuatNav = UIButton(type: .system)
    let nutNguonDonHangXaNav = UIButton(type: .system)
    let nutXoaNav = UIButton(type: .system)
    let nutCopyTongQuanNav = UIButton(type: .system)
    let nutQuanLyNhanVienNav = UIButton(type: .system)
    let nutXuatAnhTonKhoNav = UIButton(type: .system)
    let nutCaiDatNav = UIButton(type: .system)

    // Khung nội dung phần "Đổ số - Xem số" (3 mục con: 1. Xem số | 2. Nhập số | 3. Xuất ảnh)
    let khungDoSoXemSo = UIView()
    let khungThanhMucConDoSo = UIView()
    let nganNutMucConDoSo = UIStackView()
    var cacNutMucConDoSo: [UIButton] = []

    // Mục con 1: XEM SỐ (Chứa 4 tab Lũy kế | Realtime | Biểu đồ | Nhân viên + 8 thẻ chỉ số + bảng/biểu đồ)
    let khungXemSo = UIView()
    let khungThanhTabXemSo = UIView()
    let nganNutTabXemSo = UIStackView()
    var cacNutTabXemSo: [UIButton] = []

    let khungCumDoanhThu = UIView()
    let thanhTieuDeDoanhThu = UIControl()
    let nhanTieuDeCumDoanhThu = UILabel()
    let nhanPhuCumDoanhThu = UILabel()
    let vachNganHaiCum = UIView()
    let khungCumDuoi = UIView()
    var rangBuocTopKhungDuoiTheoVach: NSLayoutConstraint?
    var rangBuocTopKhungDuoiTheoDinh: NSLayoutConstraint?
    var rangBuocTopKhungDuoiTheoDinhXemSo: NSLayoutConstraint?
    var rangBuocTopKhungDuoiTheoHangNV: NSLayoutConstraint?
    var rangBuocTopTabXemSoTheoDinh: NSLayoutConstraint?
    var rangBuocTopTabXemSoTheoHangNV: NSLayoutConstraint?
    var rangBuocTopBangThiDua: NSLayoutConstraint?
    var rangBuocTopBangNhanVien: NSLayoutConstraint?

    // Mục con 2: NHẬP SỐ (Nhập tất cả Lũy kế & Nhập tất cả Realtime + Nhập từng phần)
    let khungNhapSo = UIView()
    let nhanTrangThaiNhapSo = UILabel()

    // Mục con 3: XUẤT ẢNH (Chọn loại ảnh -> Hiện ô Text báo cáo -> Nút Xuất ảnh thật & Copy gửi LINE + Xuất Excel/PPTX)
    let khungXuatAnh = UIView()
    var loaiXuatAnhDangChon: LoaiBaoCaoXuatAnh = .doanhThuThiDuaLuyKe
    var giongXuatAnhDangChon: GiongVanBanTin = .binhThuong
    var cacNutLoaiXuatAnh: [UIButton] = []
    var cacNutGiongXuatAnh: [UIButton] = []
    let oVanBanXuatAnh = UITextView()
    let oYeuCauRiengXuatAnh = UITextView()
    let nhanGoiYYeuCauXuatAnh = UILabel()
    let nhanTrangThaiXuatAnh = UILabel()
    let nutAIGeminiXuatAnh = UIButton(type: .system)
    let nutCopyJSONXuatAnh = UIButton(type: .system)

    // 1. Cụm 8 thẻ Chỉ số chính
    let cumChiSoChinh = CumChiSoChinhView(coLon: false, anHangNutCheDo: true)

    // 2. Thanh điều khiển gọn 1 hàng cho tab "Nhân viên": [Lũy kế | Realtime | Event] + [📷] + [🗑]
    let khungChonCheDoNV = UIView()
    let hangChonCheDoNV = UIStackView()
    let nutNVLuyKe = UIButton(type: .custom)
    let nutNVRealtime = UIButton(type: .custom)
    let nutNVEvent = UIButton(type: .custom)
    var dangXemEventNV: Bool = false
    let vachNganDieuKhienNV = UIView()

    // 3. Cụm nút Quét / Thêm ảnh mới & Xoá
    var hangNutQuet: UIStackView!
    let nutThemAnhMoi = UIButton(type: .system)
    let nutXoaQuetLai = UIButton(type: .system)
    let nutThemThuCong = UIButton(type: .system)
    let nutXuatAnhTrongXemSo = UIButton(type: .system)

    // 4. Các bảng dữ liệu trong phần "1. Xem số"
    let bangThiDua = BangThiDuaView()
    let bangThiDuaKhoangNgay = BangThiDuaKhoangNgayView()
    let bangNhanVien = BangNhanVienView()
    let bangEventNhanVien = BangEventNhanVienView()
    let bangRealtimeThang = BangTongHopRealtimeThangView()
    let khungTonKho = KhungLocTonKhoView()

    // 5. Khung nội dung cho các mục khác trong Menu (Tổng quan, Báo cáo AI, Cài đặt, Quản trị, Mở rộng)
    let khungTongQuan = UIView()
    var tabTongQuanDangChon: TabTongQuan = .tienDoNoiBat
    var cheDoTienDoTongQuan: LoaiCheDoDoanhThu = .luyKe
    var moRongNganhHangTongQuan: Bool = false
    var moRongNhanVienTongQuan: Bool = false
    let segTabTongQuan = UISegmentedControl(items: TabTongQuan.allCases.map(\.tieuDe))
    let theChaoTongQuan = UIView()
    let theTienDoTongQuan = UIView()
    let cumDoanhThuTongQuan = CumChiSoChinhView(coLon: false, anHangNutCheDo: true)
    let segCheDoTienDoTongQuan = UISegmentedControl(items: ["📊 Lũy kế", "⚡ Realtime"])
    let nganHaiCotTienDoTongQuan = UIStackView()
    let lbTieuDeNganhHangTQ = UILabel()
    let nganDanhSachNganhHangTQ = UIStackView()
    let nutMoRongNganhHangTQ = UIButton(type: .system)
    let lbTieuDeNhanVienTQ = UILabel()
    let nganDanhSachNhanVienTQ = UIStackView()
    let nutMoRongNhanVienTQ = UIButton(type: .system)
    let theTroLyAITongQuan = UIView()
    let segCheDoTroLyAI = UISegmentedControl(items: ["📊 Thư ký Điều hành", "☀️ Bản tin Sáng 7h30"])
    let lbTieuDeTroLyAI = UILabel()
    let lbTrangThaiTroLyAI = UILabel()
    let vongQuayTroLyAI = UIActivityIndicatorView(style: .medium)
    let nutPhanTichLaiAI = UIButton(type: .system)
    let nutCopyTroLyAI = UIButton(type: .system)
    let tvNoiDungTroLyAI = UITextView()
    var congViecThuKyAI: DispatchWorkItem?
    var dangChayThuKyAI: Bool = false
    var dauVanTayDangChayAI: String = ""
    var dangXemBanTinSangAI: Bool = false
    var banTinSangHienTai: BanTinSangDMX?
    var banTinSangLaHomNay: Bool = false
    var dangTaiBanTinSang: Bool = false
    var boDemChoBaoCaoAIVPS: Timer?
    var soLanThamDoBaoCaoAIVPS: Int = 0
    var idJobThuKyAIDangCho: String?
    var idJobBanTinSangDangCho: String?
    let thanhThongBao1DongTongQuan = UIView()
    let nutMoThongBao1DongTongQuan = UIButton(type: .system)
    let nutDongThongBao1DongTongQuan = UIButton(type: .system)
    var coBaoCaoThuKyAIMoiChuaXem: Bool = false {
        didSet {
            menuBenTrai.coThongBaoTongKetMoi = coBaoCaoThuKyAIMoiChuaXem
            capNhatBadgeNutMoMenu()
        }
    }
    var coBanTinSangMoiChuaXem: Bool = false
    var caTongQuanDangChon: CaBaoCaoTongQuan = .dauCa
    let nutChonCaTongQuan = UIButton(type: .system)
    let nutChonNVTongQuan = UIButton(type: .system)
    var maNVChonTongQuan: Set<String>? = {
        guard let mang = UserDefaults.standard.stringArray(forKey: "dmx_ma_nv_chon_tong_quan_v1") else { return nil }
        return Set(mang)
    }()
    let nhanTomTatTongQuan = UITextView()
    let khungBaoCao = UIView()
    lazy var manHinhBanTinNhung = ManHinhBanTin(ngay: ngayHienTai) { [weak self] khung, soLieu in
        self?.taoAnhBangChoBanTin(khung: khung, soLieu: soLieu) ?? []
    }
    let khungTaiKhoanHopThu = UIView()
    lazy var manHinhCaiDatNhung = ManHinhCaiDat(ngay: ngayHienTai)
    let khungQuanTri = UIView()
    lazy var manHinhQuanTriNhung = ManHinhQuanLyTaiKhoan()
    let khungTrinhDuyet = UIView()
    lazy var manHinhTrinhDuyetNhung = ManHinhTrinhDuyet(ngay: ngayHienTai)
    let khungTruyenThong = UIView()
    lazy var manHinhTruyenThongNhung = ManHinhTruyenThong()
    let khungBanDoKhuVuc = UIView()
    lazy var manHinhBanDoKhuVucNhung = ManHinhBanDoKhuVuc()
    let khungThiDuaTinh = UIView()
    lazy var manHinhThiDuaTinhNhung = ManHinhThiDuaTinh()
    let khungDonHangDiaChi = UIView()
    lazy var manHinhDonHangDiaChiNhung = ManHinhDonHangDiaChi()
    var daNhungBaoCao = false
    var daNhungCaiDat = false
    var daNhungQuanTri = false
    var daNhungTrinhDuyet = false
    var daNhungTruyenThong = false
    var daNhungBanDoKhuVuc = false
    var daNhungThiDuaTinh = false
    var daNhungDonHangDiaChi = false
    let khungMucMoRong = UIView()
    let bangGuiBaoCao = BangGuiBaoCaoView()
    let bieuTuongMucMoRong = UIImageView()
    let nhanTieuDeMucMoRong = UILabel()
    let nhanMoTaMucMoRong = UILabel()
    let nganHanhDongMucMoRong = UIStackView()
    // Tab Tổng kết (Báo cáo tổng quan kinh doanh từ đầu tháng đến hiện tại do AI VPS viết)
    let theBaoCaoTongKet = UIView()
    let lbTieuDeBaoCaoTongKet = UILabel()
    let lbTrangThaiBaoCaoTongKet = UILabel()
    let vongQuayBaoCaoTongKet = UIActivityIndicatorView(style: .medium)
    let nutTaoBaoCaoTongKetNgay = UIButton(type: .system)
    let nutTaiBaoCaoTongKet = UIButton(type: .system)
    let nutSaoChepBaoCaoTongKet = UIButton(type: .system)
    let tvNoiDungBaoCaoTongKet = UITextView()
    let lbBadgeMenuTongKet = UILabel()
    var daKhoiTaoGiaoDienTongKet = false
    var noiDungXuatFileDangChon: LoaiBaoCaoXuatAnh = .doanhThuThiDuaLuyKe
    var dinhDangFileDangChon: DinhDangFileBaoCao = .excel
    let nutChonNoiDungXuatFile = UIButton(type: .system)
    let nutChonDinhDangFile = UIButton(type: .system)
    let oCauLenhXuatFile = UITextView()
    let cuonMucMoRong = UIScrollView()
    var rangBuocCaoOCauLenhXuatFile: NSLayoutConstraint?

    // 6. Menu trượt bên trái (Sidebar Drawer) & lớp nền mờ
    let lopNenMoMenu = UIControl()
    let menuBenTrai = MenuDieuHuongBenTraiView()
    var rangBuocTraiMenu: NSLayoutConstraint?
    let chieuRongMenu: CGFloat = 286
    var dangMoMenu: Bool = false

    // Hộp thoại tiến trình quét
    let lopPhuTai = UIView()
    let nhanTienTrinh = UILabel()
    let vongQuay = UIActivityIndicatorView(style: .large)

    init(mucMoDau: MucMenuChinh = .doSoXemSo) {
        self.mucMenuChinh = DichVuDongBo.dungChung.coQuyenMoMuc(mucMoDau) ? mucMoDau : .doSoXemSo
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        navigationController?.setNavigationBarHidden(true, animated: false)
        cauHinhThanhDieuHuong()
        taoGiaoDien()
        napDuLieu()
        NotificationCenter.default.addObserver(self, selector: #selector(duLieuDaDongBo), name: .duLieuDMXDaDongBo, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(duLieuDaThayDoiTaiMay(_:)), name: .duLieuDMXDaThayDoiTaiMay, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(taoLaiAnhBaoCaoBot), name: .yeuCauTaoLaiAnhBaoCaoBot, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(taiKhoanBiDangXuat), name: .taiKhoanDMXBiDangXuat, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(duLieuDaDongBo), name: .sieuThiDMXDaThayDoi, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(quyenTaiKhoanDaThayDoi), name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(ungDungTroLai), name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(ngayHeThongThayDoi), name: .NSCalendarDayChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(xuLyMoBanTinSangTuThongBao), name: .moBanTinSangDMX, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(xuLyMoBaoCaoThuKyAITuThongBao), name: .moBaoCaoThuKyAIDMX, object: nil)
        if !BoNhoSieuThiDMX.idDangChon.isEmpty {
            DichVuDongBo.dungChung.taiDuLieu()
            DichVuDongBo.dungChung.taiDanhSachSieuThi { _ in }
        } else {
            DichVuDongBo.dungChung.taiDanhSachSieuThi { _ in
                DichVuDongBo.dungChung.taiDuLieu()
            }
        }
        lenLichThongBaoBanTinSang7h30()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.kiemTraVaHienPopupKetQuaQuetVPS()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            self?.kiemTraBanTinSangMoi(hienPopupNeuMoi: false)
            self?.kiemTraKetQuaBaoCaoAIVPSChuaXem()
            self?.kiemTraVaThongBaoBanCapNhatApp(chuDong: false)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        capNhatNgayMoiNeuQuaNgay()
        napDuLieu()
        nutNgay.invalidateIntrinsicContentSize()
        khungThanhDieuHuong.setNeedsLayout()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        capNhatBoCucHaiCotTienDoTongQuan()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if (navigationController?.viewControllers.count ?? 0) > 1 {
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
    }

    deinit {
        congViecTaoAnhBot?.cancel()
        congViecThuKyAI?.cancel()
        boDemChoBaoCaoAIVPS?.invalidate()
        maLanTaoAnhBot = UUID()
        NotificationCenter.default.removeObserver(self)
    }

    @objc func duLieuDaDongBo() {
        dsThiDuaDaNapUI = nil
        napDuLieu()
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        lenLichCapNhatAnhBaoCaoBot(dl: dl, ngay: ngayHienTai)
        kiemTraKetQuaBaoCaoAIVPSChuaXem()
        if mucMenuChinh == .xuatFileBaoCao {
            capNhatGiaoDienTabTongKet()
        }
    }

    @objc func duLieuDaThayDoiTaiMay(_ thongBao: Notification) {
        guard let khoaNgay = thongBao.object as? String,
              let ngay = TienIchNgay.khoa.date(from: khoaNgay) else { return }
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        lenLichCapNhatAnhBaoCaoBot(dl: dl, ngay: ngay)

        // Tự động gửi VPS dùng AI viết báo cáo Tổng kết khi có dữ liệu mới (debounce 4s, kiểm tra fingerprint để không chạy trùng)
        guard DichVuDongBo.dungChung.daDangNhap,
              TienIchNgay.khoa.string(from: ngay) == TienIchNgay.khoa.string(from: ngayHienTai) else { return }
        congViecThuKyAI?.cancel()
        let cv = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let dlMoi = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
            self.chayPhanTichThuKyAI(dl: dlMoi, epChayLai: false)
        }
        congViecThuKyAI = cv
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0, execute: cv)
    }

    @objc func taoLaiAnhBaoCaoBot() {
        khoaAnhBotDaTai = ""
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        lenLichCapNhatAnhBaoCaoBot(dl: dl, ngay: ngayHienTai)
    }

    @objc func taiKhoanBiDangXuat() {
        (UIApplication.shared.delegate as? UyQuyenUngDung)?.hienThiDangNhap()
    }

    @objc func quyenTaiKhoanDaThayDoi() {
        if !DichVuDongBo.dungChung.coQuyenMoMuc(mucMenuChinh) {
            mucMenuChinh = .doSoXemSo
            mucConDoSo = .xemSo
        }
        capNhatTrangThaiMuc()
    }

    func capNhatNgayMoiNeuQuaNgay() {
        let homNayMoi = TienIchNgay.lich.startOfDay(for: Date())
        guard homNayMoi != ngayHomNayKhiMoApp else { return }
        let dangXemHomNayCu = TienIchNgay.lich.isDate(ngayHienTai, inSameDayAs: ngayHomNayKhiMoApp)
        ngayHomNayKhiMoApp = homNayMoi
        if dangXemHomNayCu {
            ngayHienTai = homNayMoi
            dsThiDuaDaNapUI = nil
            khoaCumChiSoDaNapUI = ""
        }
    }

    @objc func ngayHeThongThayDoi() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.capNhatNgayMoiNeuQuaNgay()
            self.napDuLieu()
        }
    }

    @objc func ungDungTroLai() {
        capNhatNgayMoiNeuQuaNgay()
        napDuLieu()
        DichVuDongBo.dungChung.thucHienKhoiTaoAdminVaXoaTaiKhoanCuNeuCan(batBuoc: true)
        DichVuDongBo.dungChung.taiDuLieu()
        kiemTraVaHienPopupKetQuaQuetVPS()
        kiemTraBanTinSangMoi(hienPopupNeuMoi: false)
        kiemTraKetQuaBaoCaoAIVPSChuaXem()
        kiemTraVaThongBaoBanCapNhatApp(chuDong: false)
    }

    func kiemTraVaThongBaoBanCapNhatApp(chuDong: Bool) {
        DichVuDongBo.dungChung.kiemTraBanCapNhatApp { [weak self] banMoi in
            guard let self else { return }
            let buildHienTai = DichVuDongBo.soBuildHienTai
            guard let ban = banMoi, let urlTai = ban.urlTaiVe else {
                if chuDong {
                    let ac = UIAlertController(
                        title: "Kiểm tra cập nhật",
                        message: "Hiện chưa có bản IPA mới nào trên máy chủ R2. Phiên bản hiện tại: \(BangMauBCTD.phienBanApp) (Build \(buildHienTai)).",
                        preferredStyle: .alert
                    )
                    ac.addAction(UIAlertAction(title: "Đóng", style: .default))
                    self.present(ac, animated: true)
                }
                return
            }

            let coBanMoi = ban.build_number > buildHienTai
            let khoaBoQua = "dmx.daBoQuaBuildCapNhat"
            if !chuDong {
                guard coBanMoi, ban.daCongBoChoMoiNguoi else { return }
                let daBoQua = UserDefaults.standard.integer(forKey: khoaBoQua)
                guard ban.build_number > daBoQua else { return }
                guard self.presentedViewController == nil else { return }
            }

            if !coBanMoi || (!DichVuDongBo.dungChung.laDuongNT && !ban.daCongBoChoMoiNguoi) {
                let nhanBan = ban.tag_name.isEmpty ? "v\(ban.app_version)" : ban.tag_name
                let ac = UIAlertController(
                    title: "✅ Bạn đang dùng bản mới nhất",
                    message: "Phiên bản hiện tại: \(BangMauBCTD.phienBanApp) (Build \(buildHienTai)).\nHệ thống hiện có bản mới nhất là \(nhanBan) (Build \(ban.build_number)).",
                    preferredStyle: .alert
                )
                ac.addAction(UIAlertAction(title: "Đóng", style: .default))
                self.present(ac, animated: true)
                return
            }

            let tieuDe = "🆕 Có phiên bản mới \(ban.tag_name.isEmpty ? ban.app_version : ban.tag_name)"
            var dongMoTa: [String] = []
            var dongPhienBan = "Bản mới: \(ban.app_version) (Build \(ban.build_number))"
            if !ban.dungLuongMBText.isEmpty { dongPhienBan += " · \(ban.dungLuongMBText)" }
            dongMoTa.append(dongPhienBan)
            if !ban.release_notes.isEmpty {
                dongMoTa.append("Nội dung: \(ban.release_notes)")
            }
            dongMoTa.append("Ấn \"Tải về ngay\" để tải file IPA trực tiếp từ R2 rồi cài qua ESign.")

            let ac = UIAlertController(title: tieuDe, message: dongMoTa.joined(separator: "\n\n"), preferredStyle: .alert)
            ac.addAction(UIAlertAction(title: "⬇️ Tải về ngay", style: .default) { _ in
                UIApplication.shared.open(urlTai, options: [:], completionHandler: nil)
            })
            ac.addAction(UIAlertAction(title: "Để sau", style: .cancel) { _ in
                UserDefaults.standard.set(ban.build_number, forKey: khoaBoQua)
            })
            self.present(ac, animated: true)
        }
    }

    // MARK: - Thanh điều hướng trên cùng (Nút mở Menu + Chọn ngày + Nhập số / Xuất ảnh / Cài đặt)

    func capNhatBadgeNutMoMenu() {
        lbBadgeMenuTongKet.isHidden = !coBaoCaoThuKyAIMoiChuaXem
    }

    func cauHinhThanhDieuHuong() {
        let cfgMenu = UIImage.SymbolConfiguration(pointSize: 14.0, weight: .bold)
        nutMoMenu.setImage(UIImage(systemName: "line.3.horizontal", withConfiguration: cfgMenu), for: .normal)
        nutMoMenu.setTitle(" Menu", for: .normal)
        nutMoMenu.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .bold)
        nutMoMenu.titleLabel?.numberOfLines = 1
        nutMoMenu.titleLabel?.lineBreakMode = .byClipping
        nutMoMenu.titleLabel?.adjustsFontSizeToFitWidth = true
        nutMoMenu.titleLabel?.minimumScaleFactor = 0.82
        nutMoMenu.tintColor = BangMauBCTD.vangSang
        nutMoMenu.setTitleColor(.white, for: .normal)
        nutMoMenu.backgroundColor = BangMauBCTD.xanhChuDao
        nutMoMenu.layer.cornerRadius = 9
        nutMoMenu.clipsToBounds = false
        nutMoMenu.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 9)

        lbBadgeMenuTongKet.text = "1"
        lbBadgeMenuTongKet.font = .systemFont(ofSize: 10, weight: .heavy)
        lbBadgeMenuTongKet.textColor = .white
        lbBadgeMenuTongKet.backgroundColor = .systemRed
        lbBadgeMenuTongKet.textAlignment = .center
        lbBadgeMenuTongKet.layer.cornerRadius = 8.5
        lbBadgeMenuTongKet.layer.borderWidth = 1.5
        lbBadgeMenuTongKet.layer.borderColor = UIColor.white.cgColor
        lbBadgeMenuTongKet.clipsToBounds = true
        lbBadgeMenuTongKet.isUserInteractionEnabled = false
        lbBadgeMenuTongKet.isHidden = !coBaoCaoThuKyAIMoiChuaXem
        lbBadgeMenuTongKet.translatesAutoresizingMaskIntoConstraints = false
        nutMoMenu.addSubview(lbBadgeMenuTongKet)
        NSLayoutConstraint.activate([
            lbBadgeMenuTongKet.topAnchor.constraint(equalTo: nutMoMenu.topAnchor, constant: -5),
            lbBadgeMenuTongKet.trailingAnchor.constraint(equalTo: nutMoMenu.trailingAnchor, constant: 5),
            lbBadgeMenuTongKet.widthAnchor.constraint(equalToConstant: 17),
            lbBadgeMenuTongKet.heightAnchor.constraint(equalToConstant: 17)
        ])
        nutMoMenu.translatesAutoresizingMaskIntoConstraints = false
        nutMoMenu.heightAnchor.constraint(equalToConstant: 31).isActive = true
        nutMoMenu.setContentHuggingPriority(.required, for: .horizontal)
        nutMoMenu.setContentCompressionResistancePriority(UILayoutPriority(900), for: .horizontal)
        nutMoMenu.addTarget(self, action: #selector(bamNutMenu), for: .touchUpInside)

        nutNgay.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutNgay.titleLabel?.numberOfLines = 1
        nutNgay.titleLabel?.lineBreakMode = .byClipping
        nutNgay.titleLabel?.adjustsFontSizeToFitWidth = true
        nutNgay.titleLabel?.minimumScaleFactor = 0.75
        nutNgay.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutNgay.backgroundColor = BangMauBCTD.nenThe
        nutNgay.layer.cornerRadius = 8
        nutNgay.layer.borderWidth = 1
        nutNgay.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutNgay.clipsToBounds = true
        nutNgay.contentEdgeInsets = UIEdgeInsets(top: 5, left: 6, bottom: 5, right: 6)
        nutNgay.translatesAutoresizingMaskIntoConstraints = false
        nutNgay.heightAnchor.constraint(equalToConstant: 31).isActive = true
        nutNgay.setContentHuggingPriority(.required, for: .horizontal)
        nutNgay.setContentCompressionResistancePriority(UILayoutPriority(740), for: .horizontal)
        nutNgay.addTarget(self, action: #selector(moLichSuNgay), for: .touchUpInside)

        let cumTrai = UIStackView(arrangedSubviews: [nutMoMenu, nutNgay, nutCopyTongQuanNav, nutXoaNav, nutQuanLyNhanVienNav, nutXuatAnhTonKhoNav])
        cumTrai.axis = .horizontal
        cumTrai.spacing = 4
        cumTrai.alignment = .center
        cumTrai.translatesAutoresizingMaskIntoConstraints = false

        let khoangTrongNav = UIView()
        khoangTrongNav.setContentHuggingPriority(.defaultLow, for: .horizontal)
        khoangTrongNav.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let hangDieuHuong = UIStackView(arrangedSubviews: [cumTrai, khoangTrongNav, nutNguonDonHangXaNav, nutNhapTatCa, nutXuatNav])
        hangDieuHuong.axis = .horizontal
        hangDieuHuong.spacing = 4
        hangDieuHuong.alignment = .center
        hangDieuHuong.translatesAutoresizingMaskIntoConstraints = false

        khungThanhDieuHuong.capNhatMauNen()
        khungThanhDieuHuong.translatesAutoresizingMaskIntoConstraints = false
        khungThanhDieuHuong.addSubview(hangDieuHuong)
        let vachNeonNav = UIView()
        vachNeonNav.backgroundColor = BangMauBCTD.mauVachTopbar
        vachNeonNav.translatesAutoresizingMaskIntoConstraints = false
        khungThanhDieuHuong.addSubview(vachNeonNav)
        let caoVach = BangMauBCTD.chieuCaoVachTopbar
        NSLayoutConstraint.activate([
            hangDieuHuong.topAnchor.constraint(equalTo: khungThanhDieuHuong.topAnchor, constant: 4),
            hangDieuHuong.bottomAnchor.constraint(equalTo: khungThanhDieuHuong.bottomAnchor, constant: -(4 + caoVach)),
            hangDieuHuong.leadingAnchor.constraint(equalTo: khungThanhDieuHuong.leadingAnchor, constant: 8),
            hangDieuHuong.trailingAnchor.constraint(equalTo: khungThanhDieuHuong.trailingAnchor, constant: -8),
            vachNeonNav.leadingAnchor.constraint(equalTo: khungThanhDieuHuong.leadingAnchor),
            vachNeonNav.trailingAnchor.constraint(equalTo: khungThanhDieuHuong.trailingAnchor),
            vachNeonNav.bottomAnchor.constraint(equalTo: khungThanhDieuHuong.bottomAnchor),
            vachNeonNav.heightAnchor.constraint(equalToConstant: caoVach)
        ])
        navigationItem.leftBarButtonItem = nil

        let cfgPhoto = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        nutNhapTatCa.setImage(UIImage(systemName: "camera.viewfinder", withConfiguration: cfgPhoto), for: .normal)
        nutNhapTatCa.setTitle(nil, for: .normal)
        nutNhapTatCa.backgroundColor = BangMauBCTD.xanhChuDao
        nutNhapTatCa.tintColor = .white
        nutNhapTatCa.layer.cornerRadius = 8
        nutNhapTatCa.layer.borderWidth = 1
        nutNhapTatCa.layer.borderColor = BangMauBCTD.xanhChuDaoDam.cgColor
        nutNhapTatCa.contentEdgeInsets = .zero
        nutNhapTatCa.translatesAutoresizingMaskIntoConstraints = false
        nutNhapTatCa.widthAnchor.constraint(equalToConstant: 31).isActive = true
        nutNhapTatCa.heightAnchor.constraint(equalToConstant: 31).isActive = true
        nutNhapTatCa.setContentHuggingPriority(.required, for: .horizontal)
        nutNhapTatCa.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutNhapTatCa.accessibilityLabel = "Quét ảnh"
        nutNhapTatCa.addTarget(self, action: #selector(bamNhapTatCaAnh), for: .touchUpInside)

        let cauHinhIcon = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        nutXuatNav.setImage(UIImage(systemName: "square.and.arrow.up", withConfiguration: cauHinhIcon), for: .normal)
        nutXuatNav.tintColor = BangMauBCTD.chuTrenNenVang
        nutXuatNav.backgroundColor = BangMauBCTD.vangSang
        nutXuatNav.layer.cornerRadius = 8
        nutXuatNav.layer.borderWidth = 1
        nutXuatNav.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutXuatNav.contentEdgeInsets = .zero
        nutXuatNav.translatesAutoresizingMaskIntoConstraints = false
        nutXuatNav.widthAnchor.constraint(equalToConstant: 31).isActive = true
        nutXuatNav.heightAnchor.constraint(equalToConstant: 31).isActive = true
        nutXuatNav.setContentHuggingPriority(.required, for: .horizontal)
        nutXuatNav.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutXuatNav.addTarget(self, action: #selector(moMenuXuatBaoCao), for: .touchUpInside)
        nutXuatNav.accessibilityLabel = "Xuất ảnh"

        nutNguonDonHangXaNav.setTitle("📂 Nguồn", for: .normal)
        nutNguonDonHangXaNav.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutNguonDonHangXaNav.backgroundColor = BangMauBCTD.xanhChuDao
        nutNguonDonHangXaNav.setTitleColor(.white, for: .normal)
        nutNguonDonHangXaNav.layer.cornerRadius = 8
        nutNguonDonHangXaNav.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nutNguonDonHangXaNav.setContentHuggingPriority(.required, for: .horizontal)
        nutNguonDonHangXaNav.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutNguonDonHangXaNav.heightAnchor.constraint(equalToConstant: 31).isActive = true
        nutNguonDonHangXaNav.isHidden = true
        nutNguonDonHangXaNav.addTarget(self, action: #selector(bamMoNguonDonHangXaNav), for: .touchUpInside)
        cauHinhNutIconNav(nutXoaNav, icon: "trash", nhan: "Xóa dữ liệu", mau: BangMauBCTD.doYeuChu)
        nutXoaNav.addTarget(self, action: #selector(moMenuXoaDuLieu), for: .touchUpInside)
        cauHinhNutIconNav(nutCopyTongQuanNav, icon: "doc.on.doc", nhan: "Sao chép tổng quan", mau: BangMauBCTD.xanhChuDaoDam)
        nutCopyTongQuanNav.addTarget(self, action: #selector(saoChepTongQuan), for: .touchUpInside)

        let cfgQuanTriNV = UIImage.SymbolConfiguration(pointSize: 12.0, weight: .bold)
        let iconQuanTriNV = UIImage(systemName: "gearshape.fill", withConfiguration: cfgQuanTriNV)?
            .withTintColor(BangMauBCTD.vangSang, renderingMode: .alwaysOriginal)
        nutQuanLyNhanVienNav.setImage(iconQuanTriNV, for: .normal)
        nutQuanLyNhanVienNav.setTitle(" Quản trị", for: .normal)
        nutQuanLyNhanVienNav.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutQuanLyNhanVienNav.titleLabel?.numberOfLines = 1
        nutQuanLyNhanVienNav.titleLabel?.lineBreakMode = .byClipping
        nutQuanLyNhanVienNav.titleLabel?.adjustsFontSizeToFitWidth = true
        nutQuanLyNhanVienNav.titleLabel?.minimumScaleFactor = 0.72
        nutQuanLyNhanVienNav.tintColor = .white
        nutQuanLyNhanVienNav.setTitleColor(.white, for: .normal)
        nutQuanLyNhanVienNav.setTitleColor(.white, for: .highlighted)
        nutQuanLyNhanVienNav.setTitleColor(.white, for: .selected)
        nutQuanLyNhanVienNav.backgroundColor = BangMauBCTD.xanhChuDao
        nutQuanLyNhanVienNav.layer.cornerRadius = 9
        nutQuanLyNhanVienNav.layer.borderWidth = 1
        nutQuanLyNhanVienNav.layer.borderColor = BangMauBCTD.xanhChuDaoDam.cgColor
        nutQuanLyNhanVienNav.clipsToBounds = true
        nutQuanLyNhanVienNav.contentEdgeInsets = UIEdgeInsets(top: 5, left: 6, bottom: 5, right: 7)
        nutQuanLyNhanVienNav.translatesAutoresizingMaskIntoConstraints = false
        nutQuanLyNhanVienNav.heightAnchor.constraint(equalToConstant: 31).isActive = true
        nutQuanLyNhanVienNav.setContentHuggingPriority(.required, for: .horizontal)
        nutQuanLyNhanVienNav.setContentCompressionResistancePriority(UILayoutPriority(720), for: .horizontal)
        nutQuanLyNhanVienNav.accessibilityLabel = "Quản trị nhân viên"
        nutQuanLyNhanVienNav.menu = UIMenu(title: "Quản trị nhân viên", children: [
            UIAction(title: "Chia target mặt hàng", image: UIImage(systemName: "target")) { [weak self] _ in
                self?.moNhanhChiaTarget()
            },
            UIAction(title: "Danh sách nhân viên quản lý", image: UIImage(systemName: "person.2")) { [weak self] _ in
                self?.moNhanhQuanLyNV()
            }
        ])
        nutQuanLyNhanVienNav.showsMenuAsPrimaryAction = true

        nutXuatAnhTonKhoNav.setTitle("🖼️ Xuất ảnh", for: .normal)
        nutXuatAnhTonKhoNav.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .heavy)
        nutXuatAnhTonKhoNav.titleLabel?.numberOfLines = 1
        nutXuatAnhTonKhoNav.setTitleColor(.white, for: .normal)
        nutXuatAnhTonKhoNav.backgroundColor = BangMauBCTD.xanhDatVach
        nutXuatAnhTonKhoNav.layer.cornerRadius = 9
        nutXuatAnhTonKhoNav.layer.borderWidth = 1.2
        nutXuatAnhTonKhoNav.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutXuatAnhTonKhoNav.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        nutXuatAnhTonKhoNav.translatesAutoresizingMaskIntoConstraints = false
        nutXuatAnhTonKhoNav.heightAnchor.constraint(equalToConstant: 31).isActive = true
        nutXuatAnhTonKhoNav.setContentHuggingPriority(.required, for: .horizontal)
        nutXuatAnhTonKhoNav.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutXuatAnhTonKhoNav.isHidden = true
        nutXuatAnhTonKhoNav.addTarget(self, action: #selector(bamXuatAnhTonKhoTrenNav), for: .touchUpInside)

        nutCaiDatNav.setImage(UIImage(systemName: "gearshape.fill", withConfiguration: cauHinhIcon), for: .normal)
        nutCaiDatNav.tintColor = BangMauBCTD.xanhChuDaoDam
        nutCaiDatNav.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutCaiDatNav.layer.cornerRadius = 8
        nutCaiDatNav.layer.borderWidth = 1
        nutCaiDatNav.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutCaiDatNav.translatesAutoresizingMaskIntoConstraints = false
        nutCaiDatNav.widthAnchor.constraint(equalToConstant: 32).isActive = true
        nutCaiDatNav.heightAnchor.constraint(equalToConstant: 31).isActive = true
        nutCaiDatNav.addTarget(self, action: #selector(bamMoCaiDatNhanh), for: .touchUpInside)

        navigationItem.rightBarButtonItem = nil
    }

    @objc func bamMoCaiDatNhanh() {
        mucMenuChinh = .caiDat
        anMenu(animated: true)
        napDuLieu()
    }

    @objc func bamXuatAnhTonKhoTrenNav() {
        khungTonKho.bamXuatAnhBang()
    }

    func cauHinhNutIconNav(_ nut: UIButton, icon: String, nhan: String, mau: UIColor) {
        nut.setImage(UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)), for: .normal)
        nut.accessibilityLabel = nhan
        nut.tintColor = mau
        nut.backgroundColor = BangMauBCTD.nenThe
        nut.layer.cornerRadius = 8
        nut.layer.borderWidth = 1
        nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
        let rong = nut.widthAnchor.constraint(equalToConstant: 32)
        rong.priority = .defaultHigh
        rong.isActive = true
        nut.heightAnchor.constraint(equalToConstant: 31).isActive = true
    }

    @objc func bamNutMenu() {
        if dangMoMenu {
            anMenu(animated: true)
        } else {
            hienMenu(animated: true)
        }
    }

    func hienMenu(animated: Bool) {
        dangMoMenu = true
        menuBenTrai.isUserInteractionEnabled = true
        khungThanhDieuHuong.isUserInteractionEnabled = false
        menuBenTrai.capNhatTrangThai(mucChinh: mucMenuChinh, mucCon: mucConDoSo)
        lopNenMoMenu.isHidden = false
        menuBenTrai.isHidden = false
        view.bringSubviewToFront(lopNenMoMenu)
        view.bringSubviewToFront(menuBenTrai)
        view.bringSubviewToFront(lopPhuTai)

        rangBuocTraiMenu?.constant = 0
        if animated {
            UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseOut]) {
                self.lopNenMoMenu.alpha = 1
                self.view.layoutIfNeeded()
            }
        } else {
            lopNenMoMenu.alpha = 1
            view.layoutIfNeeded()
        }
    }

    @objc func anMenu(animated: Bool = true) {
        guard dangMoMenu else { return }
        dangMoMenu = false
        // Không nhận thêm lựa chọn trong lúc menu đang trượt ra. Nếu bấm liên tục,
        // các lần nạp bảng nặng sẽ không còn chạy chồng lên cùng một khung hình.
        menuBenTrai.isUserInteractionEnabled = false
        khungThanhDieuHuong.isUserInteractionEnabled = true
        view.endEditing(true)
        rangBuocTraiMenu?.constant = -chieuRongMenu
        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseIn]) {
                self.lopNenMoMenu.alpha = 0
                self.view.layoutIfNeeded()
            } completion: { _ in
                if !self.dangMoMenu {
                    self.lopNenMoMenu.isHidden = true
                    self.menuBenTrai.isHidden = true
                }
                self.menuBenTrai.isUserInteractionEnabled = true
            }
        } else {
            lopNenMoMenu.alpha = 0
            lopNenMoMenu.isHidden = true
            menuBenTrai.isHidden = true
            menuBenTrai.isUserInteractionEnabled = true
            view.layoutIfNeeded()
        }
    }

    func chuyenSangTaiKhoanHopThu() {
        mucMenuChinh = .caiDat
        anMenu(animated: true)
        napDuLieu()
    }

    @objc func bamNhapTatCaAnh() {
        let cheDoMucTieu: LoaiCheDoDoanhThu = (mucMenuChinh == .nhanVien && dangXemEventNV) ? .realtime : cheDoDoanhThu
        moChonAnh(cheDo: .tatCaAnhTheoTab(cheDoMucTieu), gioiHan: 0)
    }

    // MARK: - Dựng giao diện chính

    func taoGiaoDien() {
        view.addSubview(khungThanhDieuHuong)

        khungDoSoXemSo.backgroundColor = .clear
        khungDoSoXemSo.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungDoSoXemSo)

        // 0. Thanh chuyển nhanh 3 mục con của "Đổ số - Xem số": 1. Xem số | 2. Nhập số | 3. Xuất ảnh
        khungThanhMucConDoSo.backgroundColor = BangMauBCTD.nenThe
        khungThanhMucConDoSo.isHidden = true
        khungThanhMucConDoSo.layer.cornerRadius = 11
        khungThanhMucConDoSo.layer.borderWidth = 1
        khungThanhMucConDoSo.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        nganNutMucConDoSo.axis = .horizontal
        nganNutMucConDoSo.isHidden = true
        nganNutMucConDoSo.spacing = 6
        nganNutMucConDoSo.distribution = .fillEqually
        nganNutMucConDoSo.translatesAutoresizingMaskIntoConstraints = false
        khungThanhMucConDoSo.addSubview(nganNutMucConDoSo)

        cacNutMucConDoSo.removeAll()
        for mucCon in MucConDoSo.allCases {
            let nut = UIButton(type: .custom)
            nut.tag = mucCon.rawValue
            let bieuTuong: String
            switch mucCon {
            case .xemSo: bieuTuong = "👁️ "
            case .nhapSo: bieuTuong = "📥 "
            case .xuatAnh: bieuTuong = "🖼️ "
            }
            nut.setTitle(bieuTuong + mucCon.tieuDe, for: .normal)
            nut.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
            nut.titleLabel?.numberOfLines = 0
            nut.titleLabel?.lineBreakMode = .byWordWrapping
            nut.titleLabel?.textAlignment = .center
            nut.titleLabel?.adjustsFontSizeToFitWidth = false
            nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            nut.layer.cornerRadius = 8
            nut.addTarget(self, action: #selector(bamChonMucConTrenThanh(_:)), for: .touchUpInside)
            cacNutMucConDoSo.append(nut)
            nganNutMucConDoSo.addArrangedSubview(nut)
        }

        // Khung Mục con 1: XEM SỐ (Chứa thanh 4 tab Lũy kế | Realtime | Biểu đồ | Nhân viên)
        khungXemSo.backgroundColor = .clear
        khungXemSo.translatesAutoresizingMaskIntoConstraints = false

        khungThanhTabXemSo.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungThanhTabXemSo.layer.cornerRadius = 10
        khungThanhTabXemSo.layer.borderWidth = 1
        khungThanhTabXemSo.layer.borderColor = BangMauBCTD.vienThe.cgColor

        nganNutTabXemSo.axis = .horizontal
        nganNutTabXemSo.spacing = 4
        nganNutTabXemSo.distribution = .fillEqually
        nganNutTabXemSo.translatesAutoresizingMaskIntoConstraints = false
        khungThanhTabXemSo.addSubview(nganNutTabXemSo)

        cacNutTabXemSo.removeAll()
        for tab in TabXemSo.allCases {
            let nut = UIButton(type: .custom)
            nut.tag = tab.rawValue
            nut.setTitle("\(tab.bieuTuong) \(tab.tieuDe)", for: .normal)
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.lineBreakMode = .byTruncatingTail
            nut.titleLabel?.textAlignment = .center
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.75
            nut.contentEdgeInsets = UIEdgeInsets(top: 6, left: 3, bottom: 6, right: 3)
            nut.layer.cornerRadius = 7
            nut.addTarget(self, action: #selector(bamChonTabXemSo(_:)), for: .touchUpInside)
            cacNutTabXemSo.append(nut)
            nganNutTabXemSo.addArrangedSubview(nut)
        }

        // Khung cụm Doanh thu sáng sủa + thanh tiêu đề xanh tươi
        khungCumDoanhThu.backgroundColor = BangMauBCTD.nenThe
        khungCumDoanhThu.layer.cornerRadius = 12
        khungCumDoanhThu.layer.borderWidth = 1
        khungCumDoanhThu.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungCumDoanhThu.clipsToBounds = true

        thanhTieuDeDoanhThu.backgroundColor = BangMauBCTD.xanhChuDao
        thanhTieuDeDoanhThu.isHidden = true
        thanhTieuDeDoanhThu.addTarget(self, action: #selector(bamTheDoanhThu), for: .touchUpInside)
        thanhTieuDeDoanhThu.translatesAutoresizingMaskIntoConstraints = false
        khungCumDoanhThu.addSubview(thanhTieuDeDoanhThu)

        let vachVangDauDT = UIView()
        vachVangDauDT.backgroundColor = BangMauBCTD.vangSang
        vachVangDauDT.isUserInteractionEnabled = false
        vachVangDauDT.translatesAutoresizingMaskIntoConstraints = false
        thanhTieuDeDoanhThu.addSubview(vachVangDauDT)

        nhanTieuDeCumDoanhThu.text = "CHỈ SỐ KINH DOANH · LŨY KẾ"
        nhanTieuDeCumDoanhThu.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nhanTieuDeCumDoanhThu.textColor = BangMauBCTD.vangSang
        nhanTieuDeCumDoanhThu.numberOfLines = 0
        nhanTieuDeCumDoanhThu.lineBreakMode = .byWordWrapping
        nhanTieuDeCumDoanhThu.adjustsFontSizeToFitWidth = false
        nhanTieuDeCumDoanhThu.isUserInteractionEnabled = false
        nhanTieuDeCumDoanhThu.translatesAutoresizingMaskIntoConstraints = false
        thanhTieuDeDoanhThu.addSubview(nhanTieuDeCumDoanhThu)

        nhanPhuCumDoanhThu.text = "Chạm 8 thẻ để quét/sửa ▸"
        nhanPhuCumDoanhThu.font = .systemFont(ofSize: 10.5, weight: .semibold)
        nhanPhuCumDoanhThu.textColor = .white
        nhanPhuCumDoanhThu.textAlignment = .right
        nhanPhuCumDoanhThu.numberOfLines = 0
        nhanPhuCumDoanhThu.lineBreakMode = .byWordWrapping
        nhanPhuCumDoanhThu.adjustsFontSizeToFitWidth = false
        nhanPhuCumDoanhThu.isUserInteractionEnabled = false
        nhanPhuCumDoanhThu.setContentCompressionResistancePriority(.required, for: .horizontal)
        nhanPhuCumDoanhThu.translatesAutoresizingMaskIntoConstraints = false
        thanhTieuDeDoanhThu.addSubview(nhanPhuCumDoanhThu)

        vachNganHaiCum.backgroundColor = .clear
        vachNganHaiCum.isHidden = true

        khungCumDuoi.backgroundColor = BangMauBCTD.nenThe
        khungCumDuoi.layer.cornerRadius = 12
        khungCumDuoi.layer.borderWidth = 1
        khungCumDuoi.layer.borderColor = BangMauBCTD.vienThe.cgColor

        // 1. Cụm 8 thẻ Chỉ số chính
        cumChiSoChinh.addTarget(self, action: #selector(bamTheDoanhThu), for: .touchUpInside)
        cumChiSoChinh.khiBamVungThe = { [weak self] in
            self?.bamTheDoanhThu()
        }

        // 2. Thanh điều khiển gọn 1 hàng cho tab "Nhân viên": [Lũy kế | Realtime | Event] + [📷] + [🗑]
        khungChonCheDoNV.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungChonCheDoNV.layer.cornerRadius = 9
        khungChonCheDoNV.layer.borderWidth = 1
        khungChonCheDoNV.layer.borderColor = BangMauBCTD.vienThe.cgColor

        cauHinhNutCheDoNV(nutNVLuyKe, tieuDe: "Lũy kế", tag: LoaiCheDoDoanhThu.luyKe.rawValue)
        cauHinhNutCheDoNV(nutNVRealtime, tieuDe: "Realtime", tag: LoaiCheDoDoanhThu.realtime.rawValue)
        cauHinhNutCheDoNV(nutNVEvent, tieuDe: "Event", tag: 2)
        hangChonCheDoNV.addArrangedSubview(nutNVLuyKe)
        hangChonCheDoNV.addArrangedSubview(nutNVRealtime)
        hangChonCheDoNV.addArrangedSubview(nutNVEvent)
        hangChonCheDoNV.axis = .horizontal
        hangChonCheDoNV.spacing = 2
        hangChonCheDoNV.distribution = .fillEqually
        hangChonCheDoNV.translatesAutoresizingMaskIntoConstraints = false
        khungChonCheDoNV.addSubview(hangChonCheDoNV)
        NSLayoutConstraint.activate([
            hangChonCheDoNV.topAnchor.constraint(equalTo: khungChonCheDoNV.topAnchor, constant: 2.5),
            hangChonCheDoNV.leadingAnchor.constraint(equalTo: khungChonCheDoNV.leadingAnchor, constant: 2.5),
            hangChonCheDoNV.trailingAnchor.constraint(equalTo: khungChonCheDoNV.trailingAnchor, constant: -2.5),
            hangChonCheDoNV.bottomAnchor.constraint(equalTo: khungChonCheDoNV.bottomAnchor, constant: -2.5)
        ])
        khungChonCheDoNV.setContentHuggingPriority(.defaultLow, for: .horizontal)
        khungChonCheDoNV.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)

        // 3. Nút Quét (chỉ icon) & Xoá gọn ngay cùng hàng
        let cfgCamNV = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .bold)
        nutThemAnhMoi.setImage(UIImage(systemName: "camera.viewfinder", withConfiguration: cfgCamNV), for: .normal)
        nutThemAnhMoi.setTitle(nil, for: .normal)
        nutThemAnhMoi.accessibilityLabel = "Nhập số Nhân viên"
        nutThemAnhMoi.backgroundColor = BangMauBCTD.xanhChuDao
        nutThemAnhMoi.tintColor = .white
        nutThemAnhMoi.layer.cornerRadius = 8.5
        nutThemAnhMoi.contentEdgeInsets = .zero
        nutThemAnhMoi.translatesAutoresizingMaskIntoConstraints = false
        nutThemAnhMoi.widthAnchor.constraint(equalToConstant: 34).isActive = true
        nutThemAnhMoi.addTarget(self, action: #selector(bamThemAnhMoi), for: .touchUpInside)

        let cfgTrashNV = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        nutXoaQuetLai.setTitle(nil, for: .normal)
        nutXoaQuetLai.setImage(UIImage(systemName: "trash", withConfiguration: cfgTrashNV), for: .normal)
        nutXoaQuetLai.accessibilityLabel = "Xoá dữ liệu Nhân viên"
        nutXoaQuetLai.backgroundColor = BangMauBCTD.doYeuPill
        nutXoaQuetLai.tintColor = BangMauBCTD.doYeuChu
        nutXoaQuetLai.layer.cornerRadius = 8.5
        nutXoaQuetLai.layer.borderWidth = 1
        nutXoaQuetLai.layer.borderColor = BangMauBCTD.doYeuVach.withAlphaComponent(0.28).cgColor
        nutXoaQuetLai.translatesAutoresizingMaskIntoConstraints = false
        nutXoaQuetLai.widthAnchor.constraint(equalToConstant: 34).isActive = true
        nutXoaQuetLai.addTarget(self, action: #selector(bamXoaQuetLai), for: .touchUpInside)

        nutThemThuCong.setImage(UIImage(systemName: "plus.circle.fill"), for: .normal)
        nutThemThuCong.setTitle(" Nhập/Mẫu", for: .normal)
        nutThemThuCong.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutThemThuCong.titleLabel?.numberOfLines = 1
        nutThemThuCong.titleLabel?.lineBreakMode = .byTruncatingTail
        nutThemThuCong.titleLabel?.textAlignment = .center
        nutThemThuCong.titleLabel?.adjustsFontSizeToFitWidth = true
        nutThemThuCong.titleLabel?.minimumScaleFactor = 0.75
        nutThemThuCong.backgroundColor = BangMauBCTD.nenThePhu
        nutThemThuCong.tintColor = BangMauBCTD.chuChinh
        nutThemThuCong.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutThemThuCong.layer.cornerRadius = 9
        nutThemThuCong.layer.borderWidth = 1
        nutThemThuCong.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutThemThuCong.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        nutThemThuCong.addTarget(self, action: #selector(bamThemDongThuCong), for: .touchUpInside)

        nutXuatAnhTrongXemSo.setImage(UIImage(systemName: "square.and.arrow.up"), for: .normal)
        nutXuatAnhTrongXemSo.setTitle(" Xuất ảnh", for: .normal)
        nutXuatAnhTrongXemSo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutXuatAnhTrongXemSo.titleLabel?.numberOfLines = 1
        nutXuatAnhTrongXemSo.titleLabel?.lineBreakMode = .byTruncatingTail
        nutXuatAnhTrongXemSo.titleLabel?.adjustsFontSizeToFitWidth = true
        nutXuatAnhTrongXemSo.titleLabel?.minimumScaleFactor = 0.75
        nutXuatAnhTrongXemSo.backgroundColor = BangMauBCTD.xanhDatVach
        nutXuatAnhTrongXemSo.tintColor = .white
        nutXuatAnhTrongXemSo.setTitleColor(.white, for: .normal)
        nutXuatAnhTrongXemSo.layer.cornerRadius = 9
        nutXuatAnhTrongXemSo.addTarget(self, action: #selector(moMenuXuatBaoCao), for: .touchUpInside)

        hangNutQuet = UIStackView(arrangedSubviews: [khungChonCheDoNV, nutThemAnhMoi, nutXoaQuetLai])
        hangNutQuet.axis = .horizontal
        hangNutQuet.spacing = 6
        hangNutQuet.alignment = .fill
        nutThemAnhMoi.setContentHuggingPriority(.required, for: .horizontal)
        nutThemAnhMoi.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutXoaQuetLai.setContentHuggingPriority(.required, for: .horizontal)
        nutXoaQuetLai.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutThemThuCong.setContentHuggingPriority(.required, for: .horizontal)
        nutThemThuCong.setContentCompressionResistancePriority(.required, for: .horizontal)

        vachNganDieuKhienNV.backgroundColor = BangMauBCTD.vienThe

        // 4. Sự kiện các bảng dữ liệu trong phần "1. Xem số"
        bangThiDua.khiBamQuetAnh = { [weak self] in
            guard let self else { return }
            if self.cheDoDoanhThu == .luyKe {
                self.bamNhapTatCaAnh()
            } else {
                self.bamTheDoanhThu()
            }
        }
        bangThiDua.khiDoiCheDoDuKien = { [weak self] _ in
            self?.napDuLieu()
        }
        bangThiDua.khiChonDong = { [weak self] dong in
            guard let self = self else { return }
            let vc = ManHinhChiTietNganhHang(dong: dong, ngay: self.ngayHienTai, cheDo: self.cheDoDoanhThu)
            vc.khiCapNhatDuLieu = { [weak self] in
                self?.dsThiDuaDaNapUI = nil
                self?.napDuLieu()
            }
            vc.khiYeuCauSuaDong = { [weak self] dongCanSua in
                self?.moHopThoaiSuaDong(dongCanSua)
            }
            self.navigationController?.pushViewController(vc, animated: true)
        }
        bangThiDua.khiSuaDong = { [weak self] dong in
            self?.moHopThoaiSuaDong(dong)
        }
        bangThiDua.khiXoaDong = { [weak self] id in
            guard let self = self else { return }
            var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
            var ds = dl.danhSachThiDua(theo: self.cheDoDoanhThu)
            let dongBiXoa = ds.first { $0.id == id }
            ds.removeAll { $0.id == id }
            if ds.isEmpty {
                KhoDuLieu.dungChung.xoaThiDuaTheoCheDo(cho: self.ngayHienTai, cheDo: self.cheDoDoanhThu)
            } else {
                dl.ganDanhSachThiDua(ds, theo: self.cheDoDoanhThu)
                KhoDuLieu.dungChung.luu(dl)
                if let dongBiXoa {
                    KhoDuLieu.dungChung.xoaThiDuaNhanVienTheoMon(dong: dongBiXoa, ngay: self.ngayHienTai, cheDo: self.cheDoDoanhThu)
                }
            }
            self.dsThiDuaDaNapUI = nil
            self.khoaCumChiSoDaNapUI = ""
            self.napDuLieu()
        }

        bangNhanVien.khiChonNhanVien = { [weak self] row in
            guard let self = self else { return }
            let vc = ManHinhChiTietNhanVien(row, ngay: self.ngayHienTai, cheDo: self.cheDoDoanhThu)
            self.navigationController?.pushViewController(vc, animated: true)
        }
        bangNhanVien.khiBamQuetDoanhThuNV = { [weak self] in
            guard let self = self else { return }
            self.moChonAnh(cheDo: .doanhThuNhanVien(self.cheDoDoanhThu), gioiHan: 0)
        }
        bangNhanVien.khiBamMoCaiDatNV = { [weak self] in
            self?.moNhanhQuanLyNV()
        }
        bangNhanVien.khiBamChiaSeAnhNV = { [weak self] in
            self?.moMenuChiaSeAnhNhanVien()
        }
        bangNhanVien.khiChonThang = { [weak self] ngayMoi in
            guard let self = self else { return }
            self.ngayHienTai = ngayMoi
            self.dsThiDuaDaNapUI = nil
            self.khoaCumChiSoDaNapUI = ""
            self.napDuLieu()
        }

        bangRealtimeThang.khiBamSuaDoanhThuLuyKe = { [weak self] in
            guard let self = self else { return }
            self.mucMenuChinh = .doSoXemSo
            self.mucConDoSo = .xemSo
            self.tabXemSo = .luyKe
            self.cheDoDoanhThu = .luyKe
            self.napDuLieu()
            self.bamTheDoanhThu()
        }
        bangRealtimeThang.khiChonNgayRealtime = { [weak self] item in
            self?.moMenuRealtimeChoNgay(item)
        }
        bangRealtimeThang.khiChonNhanVienSucKhoe = { [weak self] row, cheDo in
            guard let self = self else { return }
            let vc = ManHinhChiTietNhanVien(row, ngay: self.ngayHienTai, cheDo: cheDo)
            self.navigationController?.pushViewController(vc, animated: true)
        }
        bangRealtimeThang.khiChiaSeAnhSucKhoe = { [weak self] anh in
            self?.chiaSe([anh])
        }
        bangRealtimeThang.khiXuatTatCaAnhSucKhoeNV = { [weak self] in
            self?.moChonNhanVienChiaSeAnh(cheDo: .luyKe)
        }
        khungTonKho.khiXuatAnh = { [weak self] anh in
            self?.chiaSe([anh])
        }
        bangThiDuaKhoangNgay.khiChiaSeAnh = { [weak self] anh in
            self?.chiaSe([anh])
        }

        cumChiSoChinh.translatesAutoresizingMaskIntoConstraints = false
        khungCumDoanhThu.addSubview(cumChiSoChinh)

        [vachNganDieuKhienNV, bangThiDua, bangThiDuaKhoangNgay, bangNhanVien, bangEventNhanVien, bangRealtimeThang, khungTonKho].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            khungCumDuoi.addSubview($0)
        }

        [hangNutQuet, khungThanhTabXemSo, khungCumDoanhThu, vachNganHaiCum, khungCumDuoi].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            khungXemSo.addSubview($0)
        }

        taoKhungNhapSo()
        taoKhungXuatAnh()

        [khungThanhMucConDoSo, khungXemSo, khungNhapSo, khungXuatAnh].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            khungDoSoXemSo.addSubview($0)
        }

        let rgTopDuoiTheoVach = khungCumDuoi.topAnchor.constraint(equalTo: khungCumDoanhThu.bottomAnchor, constant: 6)
        let rgTopDuoiTheoDinh = khungCumDuoi.topAnchor.constraint(equalTo: khungThanhTabXemSo.bottomAnchor, constant: 4)
        let rgTopDuoiTheoDinhXemSo = khungCumDuoi.topAnchor.constraint(equalTo: khungXemSo.topAnchor, constant: 2)
        let rgTopDuoiTheoHangNV = khungCumDuoi.topAnchor.constraint(equalTo: hangNutQuet.bottomAnchor, constant: 6)
        rangBuocTopKhungDuoiTheoVach = rgTopDuoiTheoVach
        rangBuocTopKhungDuoiTheoDinh = rgTopDuoiTheoDinh
        rangBuocTopKhungDuoiTheoDinhXemSo = rgTopDuoiTheoDinhXemSo
        rangBuocTopKhungDuoiTheoHangNV = rgTopDuoiTheoHangNV

        let rgTopTabDinh = khungThanhTabXemSo.topAnchor.constraint(equalTo: khungXemSo.topAnchor, constant: 2)
        let rgTopTabNV = khungThanhTabXemSo.topAnchor.constraint(equalTo: hangNutQuet.bottomAnchor, constant: 6)
        rangBuocTopTabXemSoTheoDinh = rgTopTabDinh
        rangBuocTopTabXemSoTheoHangNV = rgTopTabNV

        let rgTopBangTD = bangThiDua.topAnchor.constraint(equalTo: khungCumDuoi.topAnchor, constant: 6)
        let rgTopBangNV = bangNhanVien.topAnchor.constraint(equalTo: khungCumDuoi.topAnchor, constant: 4)
        rangBuocTopBangThiDua = rgTopBangTD
        rangBuocTopBangNhanVien = rgTopBangNV

        NSLayoutConstraint.activate([
            khungThanhDieuHuong.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            khungThanhDieuHuong.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungThanhDieuHuong.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            khungDoSoXemSo.topAnchor.constraint(equalTo: khungThanhDieuHuong.bottomAnchor),
            khungDoSoXemSo.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungDoSoXemSo.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khungDoSoXemSo.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            khungThanhMucConDoSo.topAnchor.constraint(equalTo: khungDoSoXemSo.topAnchor, constant: 4),
            khungThanhMucConDoSo.leadingAnchor.constraint(equalTo: khungDoSoXemSo.leadingAnchor, constant: 8),
            khungThanhMucConDoSo.trailingAnchor.constraint(equalTo: khungDoSoXemSo.trailingAnchor, constant: -8),
            khungThanhMucConDoSo.heightAnchor.constraint(equalToConstant: 0),

            nganNutMucConDoSo.topAnchor.constraint(equalTo: khungThanhMucConDoSo.topAnchor, constant: 4),
            nganNutMucConDoSo.leadingAnchor.constraint(equalTo: khungThanhMucConDoSo.leadingAnchor, constant: 4),
            nganNutMucConDoSo.trailingAnchor.constraint(equalTo: khungThanhMucConDoSo.trailingAnchor, constant: -4),
            nganNutMucConDoSo.bottomAnchor.constraint(equalTo: khungThanhMucConDoSo.bottomAnchor, constant: -4),

            khungXemSo.topAnchor.constraint(equalTo: khungDoSoXemSo.topAnchor),
            khungXemSo.leadingAnchor.constraint(equalTo: khungDoSoXemSo.leadingAnchor),
            khungXemSo.trailingAnchor.constraint(equalTo: khungDoSoXemSo.trailingAnchor),
            khungXemSo.bottomAnchor.constraint(equalTo: khungDoSoXemSo.bottomAnchor),

            khungNhapSo.topAnchor.constraint(equalTo: khungThanhMucConDoSo.bottomAnchor, constant: 4),
            khungNhapSo.leadingAnchor.constraint(equalTo: khungDoSoXemSo.leadingAnchor),
            khungNhapSo.trailingAnchor.constraint(equalTo: khungDoSoXemSo.trailingAnchor),
            khungNhapSo.bottomAnchor.constraint(equalTo: khungDoSoXemSo.bottomAnchor),

            khungXuatAnh.topAnchor.constraint(equalTo: khungThanhMucConDoSo.bottomAnchor, constant: 4),
            khungXuatAnh.leadingAnchor.constraint(equalTo: khungDoSoXemSo.leadingAnchor),
            khungXuatAnh.trailingAnchor.constraint(equalTo: khungDoSoXemSo.trailingAnchor),
            khungXuatAnh.bottomAnchor.constraint(equalTo: khungDoSoXemSo.bottomAnchor),

            hangNutQuet.topAnchor.constraint(equalTo: khungXemSo.topAnchor, constant: 4),
            hangNutQuet.leadingAnchor.constraint(equalTo: khungXemSo.leadingAnchor, constant: 8),
            hangNutQuet.trailingAnchor.constraint(equalTo: khungXemSo.trailingAnchor, constant: -8),
            hangNutQuet.heightAnchor.constraint(equalToConstant: 34),

            rgTopTabDinh,
            khungThanhTabXemSo.leadingAnchor.constraint(equalTo: khungXemSo.leadingAnchor, constant: 8),
            khungThanhTabXemSo.trailingAnchor.constraint(equalTo: khungXemSo.trailingAnchor, constant: -8),
            khungThanhTabXemSo.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),

            nganNutTabXemSo.topAnchor.constraint(equalTo: khungThanhTabXemSo.topAnchor, constant: 3),
            nganNutTabXemSo.leadingAnchor.constraint(equalTo: khungThanhTabXemSo.leadingAnchor, constant: 3),
            nganNutTabXemSo.trailingAnchor.constraint(equalTo: khungThanhTabXemSo.trailingAnchor, constant: -3),
            nganNutTabXemSo.bottomAnchor.constraint(equalTo: khungThanhTabXemSo.bottomAnchor, constant: -3),

            khungCumDoanhThu.topAnchor.constraint(equalTo: khungThanhTabXemSo.bottomAnchor, constant: 6),
            khungCumDoanhThu.leadingAnchor.constraint(equalTo: khungXemSo.leadingAnchor, constant: 8),
            khungCumDoanhThu.trailingAnchor.constraint(equalTo: khungXemSo.trailingAnchor, constant: -8),

            thanhTieuDeDoanhThu.topAnchor.constraint(equalTo: khungCumDoanhThu.topAnchor),
            thanhTieuDeDoanhThu.leadingAnchor.constraint(equalTo: khungCumDoanhThu.leadingAnchor),
            thanhTieuDeDoanhThu.trailingAnchor.constraint(equalTo: khungCumDoanhThu.trailingAnchor),
            thanhTieuDeDoanhThu.heightAnchor.constraint(equalToConstant: 0),

            vachVangDauDT.topAnchor.constraint(equalTo: thanhTieuDeDoanhThu.topAnchor),
            vachVangDauDT.bottomAnchor.constraint(equalTo: thanhTieuDeDoanhThu.bottomAnchor),
            vachVangDauDT.leadingAnchor.constraint(equalTo: thanhTieuDeDoanhThu.leadingAnchor),
            vachVangDauDT.widthAnchor.constraint(equalToConstant: 4),

            nhanTieuDeCumDoanhThu.topAnchor.constraint(equalTo: thanhTieuDeDoanhThu.topAnchor, constant: 5),
            nhanTieuDeCumDoanhThu.bottomAnchor.constraint(equalTo: thanhTieuDeDoanhThu.bottomAnchor, constant: -5),
            nhanTieuDeCumDoanhThu.leadingAnchor.constraint(equalTo: vachVangDauDT.trailingAnchor, constant: 8),
            nhanTieuDeCumDoanhThu.trailingAnchor.constraint(lessThanOrEqualTo: nhanPhuCumDoanhThu.leadingAnchor, constant: -6),

            nhanPhuCumDoanhThu.centerYAnchor.constraint(equalTo: thanhTieuDeDoanhThu.centerYAnchor),
            nhanPhuCumDoanhThu.trailingAnchor.constraint(equalTo: thanhTieuDeDoanhThu.trailingAnchor, constant: -10),

            cumChiSoChinh.topAnchor.constraint(equalTo: thanhTieuDeDoanhThu.bottomAnchor, constant: 7),
            cumChiSoChinh.leadingAnchor.constraint(equalTo: khungCumDoanhThu.leadingAnchor, constant: 7),
            cumChiSoChinh.trailingAnchor.constraint(equalTo: khungCumDoanhThu.trailingAnchor, constant: -7),
            cumChiSoChinh.bottomAnchor.constraint(equalTo: khungCumDoanhThu.bottomAnchor, constant: -7),
            cumChiSoChinh.heightAnchor.constraint(equalToConstant: 108),

            rgTopDuoiTheoVach,
            khungCumDuoi.leadingAnchor.constraint(equalTo: khungXemSo.leadingAnchor, constant: 8),
            khungCumDuoi.trailingAnchor.constraint(equalTo: khungXemSo.trailingAnchor, constant: -8),
            khungCumDuoi.bottomAnchor.constraint(equalTo: khungXemSo.bottomAnchor, constant: -4),

            vachNganDieuKhienNV.topAnchor.constraint(equalTo: khungCumDuoi.topAnchor),
            vachNganDieuKhienNV.leadingAnchor.constraint(equalTo: khungCumDuoi.leadingAnchor, constant: 8),
            vachNganDieuKhienNV.trailingAnchor.constraint(equalTo: khungCumDuoi.trailingAnchor, constant: -8),
            vachNganDieuKhienNV.heightAnchor.constraint(equalToConstant: 0),

            rgTopBangTD,
            bangThiDua.leadingAnchor.constraint(equalTo: khungCumDuoi.leadingAnchor, constant: 6),
            bangThiDua.trailingAnchor.constraint(equalTo: khungCumDuoi.trailingAnchor, constant: -6),
            bangThiDua.bottomAnchor.constraint(equalTo: khungCumDuoi.bottomAnchor, constant: -6),

            bangThiDuaKhoangNgay.topAnchor.constraint(equalTo: khungCumDuoi.topAnchor, constant: 6),
            bangThiDuaKhoangNgay.leadingAnchor.constraint(equalTo: khungCumDuoi.leadingAnchor, constant: 6),
            bangThiDuaKhoangNgay.trailingAnchor.constraint(equalTo: khungCumDuoi.trailingAnchor, constant: -6),
            bangThiDuaKhoangNgay.bottomAnchor.constraint(equalTo: khungCumDuoi.bottomAnchor, constant: -6),

            rgTopBangNV,
            bangNhanVien.leadingAnchor.constraint(equalTo: khungCumDuoi.leadingAnchor),
            bangNhanVien.trailingAnchor.constraint(equalTo: khungCumDuoi.trailingAnchor),
            bangNhanVien.bottomAnchor.constraint(equalTo: khungCumDuoi.bottomAnchor, constant: -6),

            bangEventNhanVien.topAnchor.constraint(equalTo: khungCumDuoi.topAnchor, constant: 4),
            bangEventNhanVien.leadingAnchor.constraint(equalTo: khungCumDuoi.leadingAnchor),
            bangEventNhanVien.trailingAnchor.constraint(equalTo: khungCumDuoi.trailingAnchor),
            bangEventNhanVien.bottomAnchor.constraint(equalTo: khungCumDuoi.bottomAnchor, constant: -6),

            bangRealtimeThang.topAnchor.constraint(equalTo: khungCumDuoi.topAnchor, constant: 3),
            bangRealtimeThang.leadingAnchor.constraint(equalTo: khungCumDuoi.leadingAnchor, constant: 6),
            bangRealtimeThang.trailingAnchor.constraint(equalTo: khungCumDuoi.trailingAnchor, constant: -6),
            bangRealtimeThang.bottomAnchor.constraint(equalTo: khungCumDuoi.bottomAnchor, constant: -6),

            khungTonKho.topAnchor.constraint(equalTo: khungCumDuoi.topAnchor, constant: 2),
            khungTonKho.leadingAnchor.constraint(equalTo: khungCumDuoi.leadingAnchor, constant: 2),
            khungTonKho.trailingAnchor.constraint(equalTo: khungCumDuoi.trailingAnchor, constant: -2),
            khungTonKho.bottomAnchor.constraint(equalTo: khungCumDuoi.bottomAnchor, constant: -4)
        ])

        taoKhungTongQuan()
        taoKhungBaoCao()
        taoKhungTaiKhoanHopThu()
        taoKhungQuanTri()
        taoKhungTrinhDuyet()
        taoKhungTruyenThong()
        taoKhungBanDoKhuVuc()
        taoKhungThiDuaTinh()
        taoKhungDonHangDiaChi()
        taoKhungMucMoRong()
        taoMenuTruotBenTrai()
        taoLopPhuTienTrinh()
        capNhatTrangThaiMuc()
    }
}
