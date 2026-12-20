import UIKit

final class BangTongHopRealtimeThangView: UIView, UITableViewDataSource, UITableViewDelegate {
    var khiBamSuaDoanhThuLuyKe: (() -> Void)?
    var khiChonNgayRealtime: ((DuLieuRealtimeNgayTrongThang) -> Void)?
    var khiChonNhanVienSucKhoe: ((TongHopNhanVien, LoaiCheDoDoanhThu) -> Void)?
    var khiChiaSeAnhSucKhoe: ((UIImage) -> Void)?
    var khiXuatTatCaAnhSucKhoeNV: (() -> Void)?

    private var ngayHienTai: Date = Date()
    private(set) var loaiBieuDoDangXem: LoaiBieuDoThang = .realtime
    private var cheDoSucKhoe: LoaiCheDoDoanhThu = .luyKe
    private static let khoaKieuSapXepSucKhoe = "dmx.sucKhoeNV.kieuSapXep"
    private var kieuSapXepSucKhoe: Int = {
        if UserDefaults.standard.object(forKey: BangTongHopRealtimeThangView.khoaKieuSapXepSucKhoe) != nil {
            let v = UserDefaults.standard.integer(forKey: BangTongHopRealtimeThangView.khoaKieuSapXepSucKhoe)
            if (0...2).contains(v) { return v }
        }
        return 0
    }() // 0: Yếu -> Khỏe, 1: Khỏe -> Yếu, 2: DT QĐ Cao -> Thấp
    private var boLocNhomSucKhoe: Int = 0 // 0: Tất cả, 1: Yếu, 2: Trung bình, 3: Khỏe

    // Hai nút chuyển đổi trên đỉnh mục Biểu đồ: 1. Biểu đồ Realtime | 2. Biểu đồ sức khỏe NV
    private let nutBieuDoRealtime = UIButton(type: .custom)
    private let nutBieuDoSucKhoeNV = UIButton(type: .custom)
    private let hangHaiNutBieuDo = UIStackView()
    private var rangBuocCaoHangChonBieuDo: NSLayoutConstraint?

    private var doanhThuLuyKe = ThongTinDoanhThu()
    private var tatCaNgayTrongThang: [DuLieuRealtimeNgayTrongThang] = []
    private var danhSachBieuDo: [DuLieuRealtimeNgayTrongThang] = []
    private var chiHienNgayCoSo: Bool = false

    // Bộ nhớ đệm trạng thái giao diện giúp chuyển qua lại giữa Biểu đồ / Realtime / Sức khỏe NV tức thì (0ms)
    private var khoaNgayDaNapRT: String = ""
    private var phienBanDaNapRT: Int = -1
    private var chiHienCoSoDaNapRT: Bool?
    private var khoaNgayDaNapSK: String = ""
    private var phienBanDaNapSK: Int = -1
    private var cheDoDaNapSK: LoaiCheDoDoanhThu?

    private let cuonDoc = UIScrollView()
    private let nganTong = UIStackView()
    private let nganNoiDung = UIStackView()
    private let nganSucKhoeNV = UIStackView()

    // Thành phần của Bảng Chi tiết Sức khỏe Nhân viên & Biểu đồ Đội ngũ (~16 NV)
    private var baoCaoSucKhoeHienTai: BaoCaoSucKhoeDoiNgu?
    private let chonKieuXemSK = UISegmentedControl(items: ["📋 Chi tiết NV", "📊 Biểu đồ & Chuỗi ngày"])
    private let khungChonNVSucKhoe = UIView()
    private let nutSKNVTruoc = UIButton(type: .system)
    private let nutSKNVSau = UIButton(type: .system)
    private let nutChonNVSucKhoe = UIButton(type: .system)
    private var maNVSucKhoeDangChon: String = ""
    private var bangThongSoCaNhanSKView: BangThongSoSucKhoeNhanVienView?
    private let nganBieuDoDoiNguSK = UIStackView()
    private let chonCheDoSK = UISegmentedControl(items: ["Lũy kế", "Realtime"])
    private let nutSapXepSK = UIButton(type: .system)
    private let nutXuatAnhSK = UIButton(type: .system)
    private let nutXuatTatCaAnhSK = UIButton(type: .system)

    private let theSKKhoe = TheDoanhThuView(
        tieuDe: "💪 KHỎE MẠNH",
        mauBatDau: UIColor(red: 0.09, green: 0.61, blue: 0.27, alpha: 1),
        mauKetThuc: UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
    )
    private let theSKTrungBinh = TheDoanhThuView(
        tieuDe: "⚡ TRUNG BÌNH",
        mauBatDau: UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1),
        mauKetThuc: UIColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1)
    )
    private let theSKYeu = TheDoanhThuView(
        tieuDe: "🚨 YẾU / BÁO ĐỘNG",
        mauBatDau: UIColor(red: 0.94, green: 0.24, blue: 0.24, alpha: 1),
        mauKetThuc: UIColor(red: 0.80, green: 0.12, blue: 0.12, alpha: 1),
        hienChamTron: true
    )
    private let theSKDiemDoi = TheDoanhThuView(
        tieuDe: "❤️‍🩹 ĐIỂM ĐỘI NGŨ",
        mauBatDau: UIColor(red: 0.39, green: 0.40, blue: 0.95, alpha: 1),
        mauKetThuc: UIColor(red: 0.49, green: 0.23, blue: 0.93, alpha: 1)
    )

    private let nhanTieuDeCanhBaoTop5 = UILabel()
    private let nhanPhuDeCanhBaoTop5 = UILabel()
    private let nganDanhSachTop5 = UIStackView()
    private var dsTop5DangHienThi: [HoSoSucKhoeNhanVien] = []

    private let chonLocNhomSK = UISegmentedControl(items: ["Tất cả", "Yếu", "TB", "Khỏe"])
    private let veBieuDoSucKhoe = VeBieuDoSucKhoeNhanVienView()
    private var rangBuocCaoBieuDoSucKhoe: NSLayoutConstraint?

    private let cuonNgangMaTran = UIScrollView()
    private let nganBangMaTranNgay = UIStackView()
    private var dsMaTranDangHienThi: [HoSoSucKhoeNhanVien] = []

    private let nhanTieuDeLuyKe = UILabel()
    private let theLuyKeQD = TheDoanhThuView(
        tieuDe: "🎯 DT LŨY KẾ QUY ĐỔI (THÁNG)",
        mauBatDau: UIColor(red: 0.09, green: 0.61, blue: 0.27, alpha: 1),
        mauKetThuc: UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1),
        hienChamTron: true
    )

    private let chonCheDoNgay = UISegmentedControl(items: ["Tất cả", "Có số"])
    private let nhanTomTatRT = UILabel()
    private let cuonBieuDo = UIScrollView()
    private let veBieuDo = VeBieuDoCotRealtimeView()
    private var rangBuocRongBieuDo: NSLayoutConstraint?

    private let bangNgay = UITableView(frame: .zero, style: .plain)
    private var rangBuocCaoBang: NSLayoutConstraint?

    private let soDongTongKetCuoiBang: Int = 3
    private let chieuCaoMoiDongBang: CGFloat = 52
    private var duBaoHienTai: DuBaoQuyDoiThang?
    private var dsCoSoHienTai: [DuLieuRealtimeNgayTrongThang] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        taoGiaoDien()
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    private func cauHinhNutChuyenBieuDo(_ nut: UIButton, tieuDe: String, tag: Int) {
        nut.tag = tag
        nut.setTitle(tieuDe, for: .normal)
        nut.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nut.titleLabel?.numberOfLines = 0
        nut.titleLabel?.lineBreakMode = .byWordWrapping
        nut.titleLabel?.textAlignment = .center
        nut.titleLabel?.adjustsFontSizeToFitWidth = false
        nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        nut.layer.cornerRadius = 10
        nut.layer.borderWidth = 1.2
        nut.addTarget(self, action: #selector(bamChonLoaiBieuDo(_:)), for: .touchUpInside)
    }

    private func taoGiaoDien() {
        backgroundColor = .clear

        // Thanh 2 nút nhấn trên cùng: 1. Biểu đồ Realtime | 2. Biểu đồ sức khỏe NV
        cauHinhNutChuyenBieuDo(nutBieuDoRealtime, tieuDe: "📊 Biểu đồ Realtime", tag: LoaiBieuDoThang.realtime.rawValue)
        cauHinhNutChuyenBieuDo(nutBieuDoSucKhoeNV, tieuDe: "❤️‍🩹 Biểu đồ sức khỏe NV", tag: LoaiBieuDoThang.sucKhoeNhanVien.rawValue)

        hangHaiNutBieuDo.addArrangedSubview(nutBieuDoRealtime)
        hangHaiNutBieuDo.addArrangedSubview(nutBieuDoSucKhoeNV)
        hangHaiNutBieuDo.axis = .horizontal
        hangHaiNutBieuDo.spacing = 8
        hangHaiNutBieuDo.distribution = .fillEqually
        hangHaiNutBieuDo.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hangHaiNutBieuDo)

        cuonDoc.showsVerticalScrollIndicator = true
        cuonDoc.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cuonDoc)

        nganTong.axis = .vertical
        nganTong.spacing = 10
        nganTong.translatesAutoresizingMaskIntoConstraints = false
        cuonDoc.addSubview(nganTong)

        nganNoiDung.axis = .vertical
        nganNoiDung.spacing = 10

        nganSucKhoeNV.axis = .vertical
        nganSucKhoeNV.spacing = 7

        let khungLuyKe = UIView()
        khungLuyKe.backgroundColor = BangMauBCTD.nenThe
        khungLuyKe.layer.cornerRadius = 11
        khungLuyKe.layer.borderWidth = 1
        khungLuyKe.layer.borderColor = BangMauBCTD.vienThe.cgColor

        nhanTieuDeLuyKe.text = "📌 DOANH THU LŨY KẾ THÁNG (CỐ ĐỊNH — MỖI NGÀY NHẬP THAY THẾ NGÀY TRƯỚC)"
        nhanTieuDeLuyKe.font = .systemFont(ofSize: 11, weight: .bold)
        nhanTieuDeLuyKe.textColor = BangMauBCTD.chuPhu
        nhanTieuDeLuyKe.numberOfLines = 0
        nhanTieuDeLuyKe.lineBreakMode = .byWordWrapping
        nhanTieuDeLuyKe.adjustsFontSizeToFitWidth = false

        let nutSuaLK = UIButton(type: .system)
        nutSuaLK.setTitle("✏️ Lũy kế", for: .normal)
        nutSuaLK.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutSuaLK.titleLabel?.numberOfLines = 0
        nutSuaLK.titleLabel?.lineBreakMode = .byWordWrapping
        nutSuaLK.titleLabel?.textAlignment = .center
        nutSuaLK.titleLabel?.adjustsFontSizeToFitWidth = false
        nutSuaLK.backgroundColor = BangMauBCTD.nenMenuToi
        nutSuaLK.tintColor = BangMauBCTD.vangChuDao
        nutSuaLK.setTitleColor(BangMauBCTD.vangChuDao, for: .normal)
        nutSuaLK.layer.cornerRadius = 7
        nutSuaLK.layer.borderWidth = 1
        nutSuaLK.layer.borderColor = BangMauBCTD.vangChuDao.withAlphaComponent(0.45).cgColor
        nutSuaLK.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        nutSuaLK.addTarget(self, action: #selector(bamSuaLuyKe), for: .touchUpInside)
        nutSuaLK.setContentHuggingPriority(.required, for: .horizontal)

        let hangDauLK = UIStackView(arrangedSubviews: [nhanTieuDeLuyKe])
        hangDauLK.axis = .horizontal
        hangDauLK.spacing = 6
        hangDauLK.alignment = .center

        let hangTheLK = UIStackView(arrangedSubviews: [theLuyKeQD])
        hangTheLK.axis = .horizontal
        hangTheLK.spacing = 8
        hangTheLK.distribution = .fillEqually
        hangTheLK.heightAnchor.constraint(greaterThanOrEqualToConstant: 76).isActive = true

        let tapLK = UITapGestureRecognizer(target: self, action: #selector(bamSuaLuyKe))
        hangTheLK.addGestureRecognizer(tapLK)

        let nganLK = UIStackView(arrangedSubviews: [hangDauLK, hangTheLK])
        nganLK.axis = .vertical
        nganLK.spacing = 8
        nganLK.translatesAutoresizingMaskIntoConstraints = false
        khungLuyKe.addSubview(nganLK)

        let rgCaoHangChon = hangHaiNutBieuDo.heightAnchor.constraint(equalToConstant: 38)
        rangBuocCaoHangChonBieuDo = rgCaoHangChon
        NSLayoutConstraint.activate([
            nganLK.topAnchor.constraint(equalTo: khungLuyKe.topAnchor, constant: 10),
            nganLK.leadingAnchor.constraint(equalTo: khungLuyKe.leadingAnchor, constant: 10),
            nganLK.trailingAnchor.constraint(equalTo: khungLuyKe.trailingAnchor, constant: -10),
            nganLK.bottomAnchor.constraint(equalTo: khungLuyKe.bottomAnchor, constant: -10)
        ])

        let khungBieuDo = UIView()
        khungBieuDo.backgroundColor = BangMauBCTD.nenThe
        khungBieuDo.layer.cornerRadius = 11
        khungBieuDo.layer.borderWidth = 1
        khungBieuDo.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let lbTieuDeBD = UILabel()
        lbTieuDeBD.text = "📊 BIỂU ĐỒ DOANH THU QUY ĐỔI THEO NGÀY"
        lbTieuDeBD.font = .systemFont(ofSize: 12, weight: .bold)
        lbTieuDeBD.textColor = BangMauBCTD.chuChinh
        lbTieuDeBD.numberOfLines = 0
        lbTieuDeBD.lineBreakMode = .byWordWrapping
        lbTieuDeBD.adjustsFontSizeToFitWidth = false

        chonCheDoNgay.selectedSegmentIndex = 0
        chonCheDoNgay.backgroundColor = BangMauBCTD.nenThePhu
        chonCheDoNgay.selectedSegmentTintColor = BangMauBCTD.nenMenuToi
        chonCheDoNgay.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 11.0, weight: .semibold),
            .foregroundColor: BangMauBCTD.chuPhu
        ], for: .normal)
        chonCheDoNgay.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 11.0, weight: .bold),
            .foregroundColor: BangMauBCTD.vangChuDao
        ], for: .selected)
        chonCheDoNgay.addTarget(self, action: #selector(doiCheDoLocNgay), for: .valueChanged)
        chonCheDoNgay.setContentHuggingPriority(.required, for: .horizontal)

        let hangTieuDeBD = UIStackView(arrangedSubviews: [lbTieuDeBD, chonCheDoNgay])
        hangTieuDeBD.axis = .vertical
        hangTieuDeBD.spacing = 8
        hangTieuDeBD.alignment = .fill

        nhanTomTatRT.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanTomTatRT.textColor = .secondaryLabel
        nhanTomTatRT.numberOfLines = 0
        nhanTomTatRT.lineBreakMode = .byWordWrapping
        nhanTomTatRT.adjustsFontSizeToFitWidth = false

        cuonBieuDo.showsHorizontalScrollIndicator = true
        cuonBieuDo.bounces = true
        cuonBieuDo.heightAnchor.constraint(equalToConstant: 210).isActive = true

        veBieuDo.translatesAutoresizingMaskIntoConstraints = false
        veBieuDo.khiChonNgay = { [weak self] item in
            self?.khiChonNgayRealtime?(item)
        }
        cuonBieuDo.addSubview(veBieuDo)

        let rBieuDo = veBieuDo.widthAnchor.constraint(equalToConstant: 800)
        rBieuDo.isActive = true
        rangBuocRongBieuDo = rBieuDo

        NSLayoutConstraint.activate([
            veBieuDo.topAnchor.constraint(equalTo: cuonBieuDo.contentLayoutGuide.topAnchor),
            veBieuDo.leadingAnchor.constraint(equalTo: cuonBieuDo.contentLayoutGuide.leadingAnchor),
            veBieuDo.trailingAnchor.constraint(equalTo: cuonBieuDo.contentLayoutGuide.trailingAnchor),
            veBieuDo.bottomAnchor.constraint(equalTo: cuonBieuDo.contentLayoutGuide.bottomAnchor),
            veBieuDo.heightAnchor.constraint(equalTo: cuonBieuDo.frameLayoutGuide.heightAnchor)
        ])

        let nganBD = UIStackView(arrangedSubviews: [hangTieuDeBD, nhanTomTatRT, cuonBieuDo])
        nganBD.axis = .vertical
        nganBD.spacing = 6
        nganBD.translatesAutoresizingMaskIntoConstraints = false
        khungBieuDo.addSubview(nganBD)

        NSLayoutConstraint.activate([
            nganBD.topAnchor.constraint(equalTo: khungBieuDo.topAnchor, constant: 10),
            nganBD.leadingAnchor.constraint(equalTo: khungBieuDo.leadingAnchor, constant: 10),
            nganBD.trailingAnchor.constraint(equalTo: khungBieuDo.trailingAnchor, constant: -10),
            nganBD.bottomAnchor.constraint(equalTo: khungBieuDo.bottomAnchor, constant: -10)
        ])

        let khungBang = UIView()
        khungBang.backgroundColor = .secondarySystemGroupedBackground
        khungBang.layer.cornerRadius = 12
        khungBang.clipsToBounds = true

        let lbTieuDeBang = UILabel()
        lbTieuDeBang.text = "📋 BẢNG CHI TIẾT REALTIME THEO NGÀY (CHẠM VÀO NGÀY ĐỂ SỬA / QUÉT ẢNH)"
        lbTieuDeBang.font = .systemFont(ofSize: 11.5, weight: .bold)
        lbTieuDeBang.textColor = .secondaryLabel
        lbTieuDeBang.numberOfLines = 0
        lbTieuDeBang.lineBreakMode = .byWordWrapping
        lbTieuDeBang.adjustsFontSizeToFitWidth = false
        lbTieuDeBang.translatesAutoresizingMaskIntoConstraints = false
        khungBang.addSubview(lbTieuDeBang)

        bangNgay.dataSource = self
        bangNgay.delegate = self
        bangNgay.isScrollEnabled = false
        bangNgay.rowHeight = chieuCaoMoiDongBang
        bangNgay.estimatedRowHeight = 0
        bangNgay.estimatedSectionHeaderHeight = 0
        bangNgay.estimatedSectionFooterHeight = 0
        bangNgay.separatorInset = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
        if #available(iOS 15.0, *) {
            bangNgay.sectionHeaderTopPadding = 0
        }
        bangNgay.translatesAutoresizingMaskIntoConstraints = false
        khungBang.addSubview(bangNgay)

        let cBang = bangNgay.heightAnchor.constraint(equalToConstant: 360)
        cBang.isActive = true
        rangBuocCaoBang = cBang

        NSLayoutConstraint.activate([
            lbTieuDeBang.topAnchor.constraint(equalTo: khungBang.topAnchor, constant: 10),
            lbTieuDeBang.leadingAnchor.constraint(equalTo: khungBang.leadingAnchor, constant: 12),
            lbTieuDeBang.trailingAnchor.constraint(equalTo: khungBang.trailingAnchor, constant: -12),

            bangNgay.topAnchor.constraint(equalTo: lbTieuDeBang.bottomAnchor, constant: 6),
            bangNgay.leadingAnchor.constraint(equalTo: khungBang.leadingAnchor),
            bangNgay.trailingAnchor.constraint(equalTo: khungBang.trailingAnchor),
            bangNgay.bottomAnchor.constraint(equalTo: khungBang.bottomAnchor)
        ])

        [khungLuyKe, khungBieuDo, khungBang].forEach {
            nganNoiDung.addArrangedSubview($0)
        }

        taoGiaoDienSucKhoeNhanVien()

        nganTong.addArrangedSubview(nganNoiDung)
        nganTong.addArrangedSubview(nganSucKhoeNV)

        NSLayoutConstraint.activate([
            hangHaiNutBieuDo.topAnchor.constraint(equalTo: topAnchor),
            hangHaiNutBieuDo.leadingAnchor.constraint(equalTo: leadingAnchor),
            hangHaiNutBieuDo.trailingAnchor.constraint(equalTo: trailingAnchor),
            rgCaoHangChon,

            cuonDoc.topAnchor.constraint(equalTo: hangHaiNutBieuDo.bottomAnchor),
            cuonDoc.leadingAnchor.constraint(equalTo: leadingAnchor),
            cuonDoc.trailingAnchor.constraint(equalTo: trailingAnchor),
            cuonDoc.bottomAnchor.constraint(equalTo: bottomAnchor),

            nganTong.topAnchor.constraint(equalTo: cuonDoc.contentLayoutGuide.topAnchor),
            nganTong.leadingAnchor.constraint(equalTo: cuonDoc.contentLayoutGuide.leadingAnchor),
            nganTong.trailingAnchor.constraint(equalTo: cuonDoc.contentLayoutGuide.trailingAnchor),
            nganTong.bottomAnchor.constraint(equalTo: cuonDoc.contentLayoutGuide.bottomAnchor, constant: -12),
            nganTong.widthAnchor.constraint(equalTo: cuonDoc.frameLayoutGuide.widthAnchor)
        ])

        capNhatGiaoDienHaiNutBieuDo()
    }

    private func taoGiaoDienSucKhoeNhanVien() {
        // 1. Thanh điều khiển gọn: [Lũy kế | Realtime] + [📷 Xuất ảnh ▾] cùng 1 hàng
        chonCheDoSK.selectedSegmentIndex = 0
        chonCheDoSK.backgroundColor = BangMauBCTD.nenHeaderPhu
        chonCheDoSK.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonCheDoSK.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 12.0, weight: .semibold),
            .foregroundColor: BangMauBCTD.chuPhu
        ], for: .normal)
        chonCheDoSK.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 12.0, weight: .bold),
            .foregroundColor: UIColor.white
        ], for: .selected)
        chonCheDoSK.addTarget(self, action: #selector(doiCheDoSucKhoe), for: .valueChanged)

        switch kieuSapXepSucKhoe {
        case 0: nutSapXepSK.setTitle("⇅ Yếu → Khỏe", for: .normal)
        case 1: nutSapXepSK.setTitle("⇅ Khỏe → Yếu", for: .normal)
        default: nutSapXepSK.setTitle("⇅ Theo DT QĐ", for: .normal)
        }
        nutSapXepSK.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutSapXepSK.titleLabel?.numberOfLines = 1
        nutSapXepSK.backgroundColor = BangMauBCTD.nenThePhu
        nutSapXepSK.tintColor = BangMauBCTD.chuChinh
        nutSapXepSK.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutSapXepSK.layer.cornerRadius = 8
        nutSapXepSK.layer.borderWidth = 1
        nutSapXepSK.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutSapXepSK.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        nutSapXepSK.addTarget(self, action: #selector(bamDoiSapXepSK), for: .touchUpInside)

        let cfgXuat = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
        nutXuatAnhSK.setImage(UIImage(systemName: "square.and.arrow.up", withConfiguration: cfgXuat), for: .normal)
        nutXuatAnhSK.setTitle(" Xuất ảnh ▾", for: .normal)
        nutXuatAnhSK.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .bold)
        nutXuatAnhSK.titleLabel?.numberOfLines = 1
        nutXuatAnhSK.backgroundColor = BangMauBCTD.xanhChuDao
        nutXuatAnhSK.tintColor = .white
        nutXuatAnhSK.setTitleColor(.white, for: .normal)
        nutXuatAnhSK.layer.cornerRadius = 8
        nutXuatAnhSK.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        nutXuatAnhSK.heightAnchor.constraint(equalToConstant: 32).isActive = true
        nutXuatAnhSK.setContentHuggingPriority(.required, for: .horizontal)
        nutXuatAnhSK.setContentCompressionResistancePriority(.required, for: .horizontal)
        capNhatMenuXuatAnhSK()

        nutXuatTatCaAnhSK.isHidden = true

        chonCheDoSK.heightAnchor.constraint(equalToConstant: 32).isActive = true

        // 2. Cụm 4 thẻ chỉ số sức khỏe đội ngũ
        let hangTheSK = UIStackView(arrangedSubviews: [theSKKhoe, theSKTrungBinh, theSKYeu, theSKDiemDoi])
        hangTheSK.axis = .horizontal
        hangTheSK.spacing = 5
        hangTheSK.distribution = .fillEqually
        hangTheSK.heightAnchor.constraint(equalToConstant: 72).isActive = true

        // 3. Khung Cảnh Báo Nổi Bật: 5 Nhân Viên Yếu Nhiều Ngày Liên Tục
        let khungCanhBao = UIView()
        khungCanhBao.backgroundColor = BangMauBCTD.doYeuNenDong
        khungCanhBao.layer.cornerRadius = 12
        khungCanhBao.layer.borderWidth = 1.2
        khungCanhBao.layer.borderColor = BangMauBCTD.doYeuVach.withAlphaComponent(0.45).cgColor

        nhanTieuDeCanhBaoTop5.text = "🚨 CẢNH BÁO 5 NHÂN VIÊN YẾU NHIỀU NGÀY LIÊN TỤC"
        nhanTieuDeCanhBaoTop5.font = .systemFont(ofSize: 13.0, weight: .heavy)
        nhanTieuDeCanhBaoTop5.textColor = BangMauBCTD.doYeuChu
        nhanTieuDeCanhBaoTop5.numberOfLines = 0
        nhanTieuDeCanhBaoTop5.lineBreakMode = .byWordWrapping
        nhanTieuDeCanhBaoTop5.adjustsFontSizeToFitWidth = false

        nhanPhuDeCanhBaoTop5.text = "Danh sách 5 nhân viên có chuỗi ngày yếu liên tiếp dài nhất hoặc điểm sức khỏe thấp nhất cần kèm cặp ngay (chạm vào nhân viên để xem chi tiết từng ngành hàng):"
        nhanPhuDeCanhBaoTop5.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanPhuDeCanhBaoTop5.textColor = .secondaryLabel
        nhanPhuDeCanhBaoTop5.numberOfLines = 0
        nhanPhuDeCanhBaoTop5.lineBreakMode = .byWordWrapping
        nhanPhuDeCanhBaoTop5.adjustsFontSizeToFitWidth = false

        nganDanhSachTop5.axis = .vertical
        nganDanhSachTop5.spacing = 8

        let nganCanhBao = UIStackView(arrangedSubviews: [nhanTieuDeCanhBaoTop5, nhanPhuDeCanhBaoTop5, nganDanhSachTop5])
        nganCanhBao.axis = .vertical
        nganCanhBao.spacing = 6
        nganCanhBao.translatesAutoresizingMaskIntoConstraints = false
        khungCanhBao.addSubview(nganCanhBao)

        NSLayoutConstraint.activate([
            nganCanhBao.topAnchor.constraint(equalTo: khungCanhBao.topAnchor, constant: 10),
            nganCanhBao.leadingAnchor.constraint(equalTo: khungCanhBao.leadingAnchor, constant: 10),
            nganCanhBao.trailingAnchor.constraint(equalTo: khungCanhBao.trailingAnchor, constant: -10),
            nganCanhBao.bottomAnchor.constraint(equalTo: khungCanhBao.bottomAnchor, constant: -10)
        ])

        // 4. Khung Biểu Đồ Thanh Ngang Trực Quan Toàn Bộ ~16 Nhân Viên
        let khungBieuDoSK = UIView()
        khungBieuDoSK.backgroundColor = .secondarySystemGroupedBackground
        khungBieuDoSK.layer.cornerRadius = 12

        let lbTieuDeBDSK = UILabel()
        lbTieuDeBDSK.text = "📊 BIỂU ĐỒ SỨC KHỎE TRỰC QUAN TOÀN ĐỘI NGŨ (CHẠM VÀO NV ĐỂ XEM CHI TIẾT)"
        lbTieuDeBDSK.font = .systemFont(ofSize: 12.0, weight: .bold)
        lbTieuDeBDSK.textColor = .label
        lbTieuDeBDSK.numberOfLines = 0
        lbTieuDeBDSK.lineBreakMode = .byWordWrapping
        lbTieuDeBDSK.adjustsFontSizeToFitWidth = false

        let lbChuThichSK = UILabel()
        lbChuThichSK.text = "🟢 Khỏe (>=75%)   •   🟡 Trung bình (55-74%)   •   🔴 Yếu (<55% / Top 5 yếu)   •   Chấm tròn dưới thanh: Lịch sử các ngày gần nhất"
        lbChuThichSK.font = .systemFont(ofSize: 11.0, weight: .semibold)
        lbChuThichSK.textColor = .secondaryLabel
        lbChuThichSK.numberOfLines = 0
        lbChuThichSK.lineBreakMode = .byWordWrapping
        lbChuThichSK.adjustsFontSizeToFitWidth = false

        chonLocNhomSK.selectedSegmentIndex = 0
        chonLocNhomSK.backgroundColor = BangMauBCTD.nenThePhu
        chonLocNhomSK.selectedSegmentTintColor = BangMauBCTD.nenMenuToi
        chonLocNhomSK.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 11.0, weight: .semibold),
            .foregroundColor: BangMauBCTD.chuPhu
        ], for: .normal)
        chonLocNhomSK.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 11.0, weight: .bold),
            .foregroundColor: BangMauBCTD.vangChuDao
        ], for: .selected)
        chonLocNhomSK.addTarget(self, action: #selector(doiBoLocNhomSK), for: .valueChanged)
        chonLocNhomSK.heightAnchor.constraint(equalToConstant: 30).isActive = true

        veBieuDoSucKhoe.translatesAutoresizingMaskIntoConstraints = false
        veBieuDoSucKhoe.khiChonNhanVien = { [weak self] hs in
            guard let self else { return }
            self.khiChonNhanVienSucKhoe?(hs.tongHopHienTai, self.cheDoSucKhoe)
        }
        let rgCaoBDSK = veBieuDoSucKhoe.heightAnchor.constraint(equalToConstant: 420)
        rgCaoBDSK.isActive = true
        rangBuocCaoBieuDoSucKhoe = rgCaoBDSK

        let nganBDSK = UIStackView(arrangedSubviews: [lbTieuDeBDSK, lbChuThichSK, chonLocNhomSK, veBieuDoSucKhoe])
        nganBDSK.axis = .vertical
        nganBDSK.spacing = 8
        nganBDSK.translatesAutoresizingMaskIntoConstraints = false
        khungBieuDoSK.addSubview(nganBDSK)

        NSLayoutConstraint.activate([
            nganBDSK.topAnchor.constraint(equalTo: khungBieuDoSK.topAnchor, constant: 10),
            nganBDSK.leadingAnchor.constraint(equalTo: khungBieuDoSK.leadingAnchor, constant: 10),
            nganBDSK.trailingAnchor.constraint(equalTo: khungBieuDoSK.trailingAnchor, constant: -10),
            nganBDSK.bottomAnchor.constraint(equalTo: khungBieuDoSK.bottomAnchor, constant: -10)
        ])

        // 5. Khung Bảng Ma Trận Lịch Sử Sức Khỏe Theo Ngày
        let khungMaTran = UIView()
        khungMaTran.backgroundColor = .secondarySystemGroupedBackground
        khungMaTran.layer.cornerRadius = 12
        khungMaTran.layer.borderWidth = 1
        khungMaTran.layer.borderColor = UIColor.separator.withAlphaComponent(0.35).cgColor

        let lbTieuDeMaTran = UILabel()
        lbTieuDeMaTran.text = "🗓️ BẢNG THEO DÕI CHUỖI NGÀY SỨC KHỎE NHÂN VIÊN TRONG THÁNG"
        lbTieuDeMaTran.font = .systemFont(ofSize: 12.0, weight: .bold)
        lbTieuDeMaTran.textColor = .label
        lbTieuDeMaTran.numberOfLines = 0
        lbTieuDeMaTran.lineBreakMode = .byWordWrapping
        lbTieuDeMaTran.adjustsFontSizeToFitWidth = false

        let lbPhuDeMaTran = UILabel()
        lbPhuDeMaTran.text = "Chạm vào từng nhân viên để xem Sức khỏe chi tiết • Vuốt ngang bảng nếu màn hình nhỏ"
        lbPhuDeMaTran.font = .systemFont(ofSize: 10.5, weight: .medium)
        lbPhuDeMaTran.textColor = .secondaryLabel
        lbPhuDeMaTran.numberOfLines = 0

        nganBangMaTranNgay.axis = .vertical
        nganBangMaTranNgay.spacing = 5
        nganBangMaTranNgay.translatesAutoresizingMaskIntoConstraints = false

        cuonNgangMaTran.showsHorizontalScrollIndicator = false
        cuonNgangMaTran.showsVerticalScrollIndicator = false
        cuonNgangMaTran.bounces = true
        cuonNgangMaTran.translatesAutoresizingMaskIntoConstraints = false
        cuonNgangMaTran.addSubview(nganBangMaTranNgay)

        NSLayoutConstraint.activate([
            nganBangMaTranNgay.topAnchor.constraint(equalTo: cuonNgangMaTran.contentLayoutGuide.topAnchor),
            nganBangMaTranNgay.bottomAnchor.constraint(equalTo: cuonNgangMaTran.contentLayoutGuide.bottomAnchor),
            nganBangMaTranNgay.leadingAnchor.constraint(equalTo: cuonNgangMaTran.contentLayoutGuide.leadingAnchor),
            nganBangMaTranNgay.trailingAnchor.constraint(equalTo: cuonNgangMaTran.contentLayoutGuide.trailingAnchor),
            cuonNgangMaTran.heightAnchor.constraint(equalTo: nganBangMaTranNgay.heightAnchor),
            nganBangMaTranNgay.widthAnchor.constraint(greaterThanOrEqualTo: cuonNgangMaTran.frameLayoutGuide.widthAnchor)
        ])

        let nganTrongMaTran = UIStackView(arrangedSubviews: [lbTieuDeMaTran, lbPhuDeMaTran, cuonNgangMaTran])
        nganTrongMaTran.axis = .vertical
        nganTrongMaTran.spacing = 6
        nganTrongMaTran.translatesAutoresizingMaskIntoConstraints = false
        khungMaTran.addSubview(nganTrongMaTran)

        NSLayoutConstraint.activate([
            nganTrongMaTran.topAnchor.constraint(equalTo: khungMaTran.topAnchor, constant: 10),
            nganTrongMaTran.leadingAnchor.constraint(equalTo: khungMaTran.leadingAnchor, constant: 10),
            nganTrongMaTran.trailingAnchor.constraint(equalTo: khungMaTran.trailingAnchor, constant: -10),
            nganTrongMaTran.bottomAnchor.constraint(equalTo: khungMaTran.bottomAnchor, constant: -10)
        ])

        chonKieuXemSK.selectedSegmentIndex = 0
        chonKieuXemSK.backgroundColor = BangMauBCTD.nenHeaderPhu
        chonKieuXemSK.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonKieuXemSK.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 12.0, weight: .semibold),
            .foregroundColor: BangMauBCTD.chuPhu
        ], for: .normal)
        chonKieuXemSK.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 12.0, weight: .bold),
            .foregroundColor: UIColor.white
        ], for: .selected)
        chonKieuXemSK.heightAnchor.constraint(equalToConstant: 32).isActive = true
        chonKieuXemSK.addTarget(self, action: #selector(doiKieuXemSucKhoe), for: .valueChanged)

        let hangCheDoVaXuat = UIStackView(arrangedSubviews: [chonCheDoSK, nutXuatAnhSK])
        hangCheDoVaXuat.axis = .horizontal
        hangCheDoVaXuat.spacing = 6
        hangCheDoVaXuat.alignment = .center

        // Thanh chọn nhân viên gọn đẹp (hiển thị đủ họ tên không cắt cụt)
        khungChonNVSucKhoe.backgroundColor = BangMauBCTD.nenThe
        khungChonNVSucKhoe.layer.cornerRadius = 10
        khungChonNVSucKhoe.layer.borderWidth = 1
        khungChonNVSucKhoe.layer.borderColor = BangMauBCTD.vienThe.cgColor

        for (nut, icon, action) in [
            (nutSKNVTruoc, "chevron.left", #selector(bamSKNVTruoc)),
            (nutSKNVSau, "chevron.right", #selector(bamSKNVSau))
        ] {
            nut.setImage(UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)), for: .normal)
            nut.tintColor = BangMauBCTD.xanhChuDaoDam
            nut.backgroundColor = BangMauBCTD.nenThePhu
            nut.layer.cornerRadius = 8
            nut.layer.borderWidth = 1
            nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
            nut.widthAnchor.constraint(equalToConstant: 32).isActive = true
            nut.heightAnchor.constraint(equalToConstant: 32).isActive = true
            nut.addTarget(self, action: action, for: .touchUpInside)
        }

        nutChonNVSucKhoe.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutChonNVSucKhoe.titleLabel?.numberOfLines = 1
        nutChonNVSucKhoe.titleLabel?.lineBreakMode = .byTruncatingTail
        nutChonNVSucKhoe.titleLabel?.adjustsFontSizeToFitWidth = true
        nutChonNVSucKhoe.titleLabel?.minimumScaleFactor = 0.85
        nutChonNVSucKhoe.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutChonNVSucKhoe.backgroundColor = BangMauBCTD.nenThePhu
        nutChonNVSucKhoe.layer.cornerRadius = 8
        nutChonNVSucKhoe.layer.borderWidth = 1
        nutChonNVSucKhoe.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutChonNVSucKhoe.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        nutChonNVSucKhoe.heightAnchor.constraint(equalToConstant: 32).isActive = true
        nutChonNVSucKhoe.addTarget(self, action: #selector(bamMoMenuChonNVSucKhoe), for: .touchUpInside)

        let hangChonNV = UIStackView(arrangedSubviews: [nutSKNVTruoc, nutChonNVSucKhoe, nutSKNVSau])
        hangChonNV.axis = .horizontal
        hangChonNV.spacing = 6
        hangChonNV.alignment = .center
        hangChonNV.translatesAutoresizingMaskIntoConstraints = false
        khungChonNVSucKhoe.addSubview(hangChonNV)
        NSLayoutConstraint.activate([
            hangChonNV.topAnchor.constraint(equalTo: khungChonNVSucKhoe.topAnchor, constant: 5),
            hangChonNV.bottomAnchor.constraint(equalTo: khungChonNVSucKhoe.bottomAnchor, constant: -5),
            hangChonNV.leadingAnchor.constraint(equalTo: khungChonNVSucKhoe.leadingAnchor, constant: 6),
            hangChonNV.trailingAnchor.constraint(equalTo: khungChonNVSucKhoe.trailingAnchor, constant: -6)
        ])

        let nvKhoiTao = TongHopNhanVien(
            nhanVien: KhoDuLieu.dungChung.caiDat.danhSachNhanVien.first ?? NhanVienQuanLy(maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga"),
            soMonDat: 0,
            tongMonGiao: 0,
            phanTramHTTB: 0,
            doanhThuQD: 0,
            soLuongDon: 0,
            dtQDKhoanVay: 0,
            dtTraThangQD: 0,
            cacMonGiao: [],
            doanhThuCaNhan: nil
        )
        let bangCaNhan = BangThongSoSucKhoeNhanVienView(tongHop: nvKhoiTao, ngay: ngayHienTai, cheDo: cheDoSucKhoe)
        bangCaNhan.khiYeuCauCapNhat = { [weak self] in
            self?.capNhatDuLieuSucKhoeNV(epCapNhat: true)
        }
        bangThongSoCaNhanSKView = bangCaNhan

        nganBieuDoDoiNguSK.axis = .vertical
        nganBieuDoDoiNguSK.spacing = 10
        [nutSapXepSK, hangTheSK, khungCanhBao, khungBieuDoSK, khungMaTran].forEach {
            nganBieuDoDoiNguSK.addArrangedSubview($0)
        }
        nganBieuDoDoiNguSK.isHidden = true

        // Thanh Lũy kế/Realtime & nút Xuất ảnh đã gom cố định lên đầu tab Nhân viên (tránh trùng lặp)
        hangCheDoVaXuat.isHidden = true
        [chonKieuXemSK, khungChonNVSucKhoe, bangCaNhan, nganBieuDoDoiNguSK].forEach {
            nganSucKhoeNV.addArrangedSubview($0)
        }
    }

    private func capNhatMenuXuatAnhSK() {
        let xemBangThongSo = (chonKieuXemSK.selectedSegmentIndex == 0)
        let tenXuatMot = xemBangThongSo ? "Xuất ảnh NV đang xem" : "Xuất ảnh Biểu đồ đội ngũ"
        let menu = UIMenu(title: "Xuất ảnh Sức khỏe NV", children: [
            UIAction(title: tenXuatMot, image: UIImage(systemName: "photo")) { [weak self] _ in
                self?.bamXuatAnhSucKhoe()
            },
            UIAction(title: "Xuất ảnh tất cả NV đang quản lý", image: UIImage(systemName: "photo.stack")) { [weak self] _ in
                self?.bamXuatTatCaAnhSucKhoe()
            }
        ])
        nutXuatAnhSK.menu = menu
        nutXuatAnhSK.showsMenuAsPrimaryAction = true
    }

    @objc private func bamChonLoaiBieuDo(_ sender: UIButton) {
        guard let loai = LoaiBieuDoThang(rawValue: sender.tag), loai != loaiBieuDoDangXem else { return }
        loaiBieuDoDangXem = loai
        capNhatGiaoDienHaiNutBieuDo()
        capNhatTheoLoaiDangXem()
        cuonDoc.setContentOffset(.zero, animated: true)
    }

    func chonLoaiBieuDo(_ loai: LoaiBieuDoThang) {
        let doiLoai = (loaiBieuDoDangXem != loai)
        loaiBieuDoDangXem = loai
        capNhatGiaoDienHaiNutBieuDo()
        if doiLoai {
            capNhatTheoLoaiDangXem()
        }
    }

    func hienThiRieng(_ loai: LoaiBieuDoThang) {
        let doiLoai = (loaiBieuDoDangXem != loai)
        loaiBieuDoDangXem = loai
        hangHaiNutBieuDo.isHidden = true
        rangBuocCaoHangChonBieuDo?.constant = 0
        capNhatGiaoDienHaiNutBieuDo()
        if doiLoai {
            capNhatTheoLoaiDangXem()
            cuonDoc.setContentOffset(.zero, animated: false)
        }
    }

    func hienThiBieuDoRealtime() {
        hienThiRieng(.realtime)
    }

    private func capNhatGiaoDienHaiNutBieuDo() {
        let laRT = (loaiBieuDoDangXem == .realtime)
        for (nut, dangChon) in [(nutBieuDoRealtime, laRT), (nutBieuDoSucKhoeNV, !laRT)] {
            if dangChon {
                nut.backgroundColor = BangMauBCTD.nenMenuToi
                nut.setTitleColor(BangMauBCTD.vangChuDao, for: .normal)
                nut.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
            } else {
                nut.backgroundColor = BangMauBCTD.nenThePhu
                nut.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
                nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
            }
        }
        nganNoiDung.isHidden = !laRT
        nganSucKhoeNV.isHidden = laRT
    }

    func datCheDoSucKhoe(_ cheDo: LoaiCheDoDoanhThu) {
        cheDoSucKhoe = cheDo
        chonCheDoSK.selectedSegmentIndex = (cheDo == .realtime) ? 1 : 0
        capNhatDuLieuSucKhoeNV(epCapNhat: true)
    }

    @objc private func doiCheDoSucKhoe() {
        cheDoSucKhoe = (chonCheDoSK.selectedSegmentIndex == 1) ? .realtime : .luyKe
        capNhatDuLieuSucKhoeNV()
    }

    @objc private func bamDoiSapXepSK() {
        kieuSapXepSucKhoe = (kieuSapXepSucKhoe + 1) % 3
        UserDefaults.standard.set(kieuSapXepSucKhoe, forKey: Self.khoaKieuSapXepSucKhoe)
        switch kieuSapXepSucKhoe {
        case 0: nutSapXepSK.setTitle("⇅ Yếu → Khỏe", for: .normal)
        case 1: nutSapXepSK.setTitle("⇅ Khỏe → Yếu", for: .normal)
        default: nutSapXepSK.setTitle("⇅ Theo DT QĐ", for: .normal)
        }
        capNhatDanhSachVeBieuDoSK()
    }

    @objc private func doiBoLocNhomSK() {
        boLocNhomSucKhoe = chonLocNhomSK.selectedSegmentIndex
        capNhatDanhSachVeBieuDoSK()
    }

    @objc private func doiKieuXemSucKhoe() {
        let xemBangThongSo = (chonKieuXemSK.selectedSegmentIndex == 0)
        khungChonNVSucKhoe.isHidden = !xemBangThongSo
        bangThongSoCaNhanSKView?.isHidden = !xemBangThongSo
        nganBieuDoDoiNguSK.isHidden = xemBangThongSo
        capNhatMenuXuatAnhSK()
    }

    private func danhSachTongHopNVSucKhoe() -> [TongHopNhanVien] {
        KhoDuLieu.dungChung.tongHopNhanVien(den: ngayHienTai, sapXep: .doanhThuQD, cheDo: cheDoSucKhoe)
    }

    private func capNhatBangThongSoCaNhanDangChon() {
        let ds = danhSachTongHopNVSucKhoe()
        guard !ds.isEmpty else { return }
        let chon: TongHopNhanVien
        let idx: Int
        if let viTri = ds.firstIndex(where: { $0.nhanVien.maNV == maNVSucKhoeDangChon }) {
            chon = ds[viTri]
            idx = viTri
        } else {
            chon = ds[0]
            idx = 0
            maNVSucKhoeDangChon = chon.nhanVien.maNV
        }
        nutChonNVSucKhoe.setTitle("\(idx + 1)/\(ds.count) · \(chon.nhanVien.hoTen) ▾", for: .normal)
        bangThongSoCaNhanSKView?.capNhat(tongHop: chon, ngay: ngayHienTai, cheDo: cheDoSucKhoe)
    }

    @objc private func bamSKNVTruoc() {
        let ds = danhSachTongHopNVSucKhoe()
        guard !ds.isEmpty else { return }
        let idx = ds.firstIndex(where: { $0.nhanVien.maNV == maNVSucKhoeDangChon }) ?? 0
        let moi = (idx - 1 + ds.count) % ds.count
        maNVSucKhoeDangChon = ds[moi].nhanVien.maNV
        capNhatBangThongSoCaNhanDangChon()
    }

    @objc private func bamSKNVSau() {
        let ds = danhSachTongHopNVSucKhoe()
        guard !ds.isEmpty else { return }
        let idx = ds.firstIndex(where: { $0.nhanVien.maNV == maNVSucKhoeDangChon }) ?? 0
        let moi = (idx + 1) % ds.count
        maNVSucKhoeDangChon = ds[moi].nhanVien.maNV
        capNhatBangThongSoCaNhanDangChon()
    }

    @objc private func bamMoMenuChonNVSucKhoe() {
        guard let vc = timViewControllerCha() else { return }
        let ds = danhSachTongHopNVSucKhoe()
        guard !ds.isEmpty else { return }
        var cacMuc: [MucChonDMX] = ds.enumerated().map { i, item in
            let dtStr = item.doanhThuQD > 0 ? "\(item.doanhThuQD.chuoiSoGonVN) tr" : "--"
            return MucChonDMX(
                tieuDe: "\(i + 1). \(item.nhanVien.hoTen) (id: \(item.nhanVien.maNV)) • DT QĐ: \(dtStr)",
                dangChon: item.nhanVien.maNV == maNVSucKhoeDangChon
            ) { [weak self] in
                guard let self else { return }
                self.maNVSucKhoeDangChon = item.nhanVien.maNV
                self.capNhatBangThongSoCaNhanDangChon()
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))
        vc.hienMenuChon(tieuDe: "Chọn nhân viên xem Bảng thông số Sức khỏe", cacMuc: cacMuc)
    }

    @objc private func bamXuatTatCaAnhSucKhoe() {
        if let khiXuatTatCaAnhSucKhoeNV {
            khiXuatTatCaAnhSucKhoeNV()
            return
        }
        let cacAnh = ManHinhChiTietNhanVien.taoTatCaAnhSucKhoe(cho: ngayHienTai, cheDo: cheDoSucKhoe)
        guard !cacAnh.isEmpty, let vc = timViewControllerCha() else { return }
        let hd = UIActivityViewController(activityItems: cacAnh, applicationActivities: nil)
        if let pop = hd.popoverPresentationController {
            pop.sourceView = nutXuatAnhSK
            pop.sourceRect = nutXuatAnhSK.bounds
        }
        vc.present(hd, animated: true)
    }

    @objc private func bamXuatAnhSucKhoe() {
        if chonKieuXemSK.selectedSegmentIndex == 0 {
            let ds = danhSachTongHopNVSucKhoe()
            if let chon = ds.first(where: { $0.nhanVien.maNV == maNVSucKhoeDangChon }) ?? ds.first,
               let anh = BangThongSoSucKhoeNhanVienView.taoAnhBaoCao(cho: chon, ngay: ngayHienTai, cheDo: cheDoSucKhoe) {
                if let khiChiaSeAnhSucKhoe {
                    khiChiaSeAnhSucKhoe(anh)
                } else if let vc = timViewControllerCha() {
                    let hd = UIActivityViewController(activityItems: [anh], applicationActivities: nil)
                    if let pop = hd.popoverPresentationController {
                        pop.sourceView = nutXuatAnhSK
                        pop.sourceRect = nutXuatAnhSK.bounds
                    }
                    vc.present(hd, animated: true)
                }
                return
            }
        }
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        guard let anh = taoAnhBaoCaoSucKhoeNhanVien(
            ngay: ngayHienTai,
            thongTinDonVi: KhoDuLieu.dungChung.tenDonViHienThi(cho: dl),
            capNhatLuc: dl.capNhatLuc
        ) else { return }
        if let khiChiaSeAnhSucKhoe {
            khiChiaSeAnhSucKhoe(anh)
        } else if let vc = timViewControllerCha() {
            let hd = UIActivityViewController(activityItems: [anh], applicationActivities: nil)
            if let pop = hd.popoverPresentationController {
                pop.sourceView = nutXuatAnhSK
                pop.sourceRect = nutXuatAnhSK.bounds
            }
            vc.present(hd, animated: true)
        }
    }

    @objc private func bamTheCanhBaoTop5(_ sender: UIControl) {
        let idx = sender.tag
        guard idx >= 0 && idx < dsTop5DangHienThi.count else { return }
        khiChonNhanVienSucKhoe?(dsTop5DangHienThi[idx].tongHopHienTai, cheDoSucKhoe)
    }

    private func taoTheCanhBaoNhanVienYeu(hoSo: HoSoSucKhoeNhanVien, hang: Int, chiSo: Int) -> UIControl {
        let the = UIControl()
        the.tag = chiSo
        the.backgroundColor = .systemBackground
        the.layer.cornerRadius = 10
        the.layer.borderWidth = 1
        the.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.32).cgColor
        the.addTarget(self, action: #selector(bamTheCanhBaoTop5(_:)), for: .touchUpInside)

        let lbTen = UILabel()
        lbTen.text = "🚨 #\(hang). \(hoSo.nhanVien.hoTen) (\(hoSo.nhanVien.maNV))"
        lbTen.font = .systemFont(ofSize: 13.0, weight: .bold)
        lbTen.textColor = UIColor(red: 0.75, green: 0.10, blue: 0.10, alpha: 1)
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        lbTen.adjustsFontSizeToFitWidth = false

        let lbBadge = UILabel()
        lbBadge.text = " \(hoSo.chuoiCanhBaoYeu) • SK: \(hoSo.diemSucKhoe.chuoiPhanTram) "
        lbBadge.font = .systemFont(ofSize: 11.0, weight: .heavy)
        lbBadge.textColor = .white
        lbBadge.backgroundColor = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1)
        lbBadge.layer.cornerRadius = 6
        lbBadge.clipsToBounds = true
        lbBadge.textAlignment = .center
        lbBadge.numberOfLines = 0
        lbBadge.lineBreakMode = .byWordWrapping
        lbBadge.adjustsFontSizeToFitWidth = false
        lbBadge.setContentHuggingPriority(.required, for: .horizontal)
        lbBadge.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hangTren = UIStackView(arrangedSubviews: [lbTen, lbBadge])
        hangTren.axis = .horizontal
        hangTren.spacing = 6
        hangTren.alignment = .top
        hangTren.isUserInteractionEnabled = false

        let th = hoSo.tongHopHienTai
        let chuoiDT = th.doanhThuQD > 0 ? "  •  DT QĐ: \(th.doanhThuQD.chuoiSoGonVN)tr" : ""
        let lbChiSo = UILabel()
        lbChiSo.text = "📊 Môn đạt: \(th.soMonDat)/\(th.tongMonGiao) môn (HT TB: \(th.phanTramHTTB.chuoiPhanTramVN))\(chuoiDT)  •  \(hoSo.nhanXuHuong)"
        lbChiSo.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbChiSo.textColor = .label
        lbChiSo.numberOfLines = 0
        lbChiSo.lineBreakMode = .byWordWrapping
        lbChiSo.adjustsFontSizeToFitWidth = false
        lbChiSo.isUserInteractionEnabled = false

        let chuoiLichSu = hoSo.lichSuNgay.map { "\($0.nhanNgay): \($0.mucDo.kyHieu) \(Int(round($0.diemSucKhoe)))%" }.joined(separator: "  ➔  ")
        let lbLichSu = UILabel()
        lbLichSu.text = "🗓️ Chuỗi ngày: \(chuoiLichSu.isEmpty ? "Chưa có lịch sử ngày" : chuoiLichSu)"
        lbLichSu.font = .systemFont(ofSize: 11.0, weight: .medium)
        lbLichSu.textColor = .secondaryLabel
        lbLichSu.numberOfLines = 0
        lbLichSu.lineBreakMode = .byWordWrapping
        lbLichSu.adjustsFontSizeToFitWidth = false
        lbLichSu.isUserInteractionEnabled = false

        let cacView: [UIView]
        if !hoSo.cacMonYeuNhat.isEmpty {
            let lbMonYeu = UILabel()
            lbMonYeu.text = "🎯 Ngành yếu cần kèm: \(hoSo.cacMonYeuNhat.joined(separator: "  |  "))"
            lbMonYeu.font = .systemFont(ofSize: 11.0, weight: .bold)
            lbMonYeu.textColor = UIColor(red: 0.78, green: 0.28, blue: 0.04, alpha: 1)
            lbMonYeu.numberOfLines = 0
            lbMonYeu.lineBreakMode = .byWordWrapping
            lbMonYeu.adjustsFontSizeToFitWidth = false
            lbMonYeu.isUserInteractionEnabled = false
            cacView = [hangTren, lbChiSo, lbLichSu, lbMonYeu]
        } else {
            cacView = [hangTren, lbChiSo, lbLichSu]
        }

        let ngan = UIStackView(arrangedSubviews: cacView)
        ngan.axis = .vertical
        ngan.spacing = 4
        ngan.isUserInteractionEnabled = false
        ngan.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: the.topAnchor, constant: 8),
            ngan.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 10),
            ngan.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
            ngan.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -8)
        ])

        return the
    }

    private func capNhatDuLieuSucKhoeNV(epCapNhat: Bool = false) {
        let khoaNgay = TienIchNgay.khoa.string(from: ngayHienTai)
        let phienBan = KhoDuLieu.dungChung.phienBanDuLieu
        if !epCapNhat,
           khoaNgayDaNapSK == khoaNgay,
           phienBanDaNapSK == phienBan,
           cheDoDaNapSK == cheDoSucKhoe,
           baoCaoSucKhoeHienTai != nil {
            return
        }
        khoaNgayDaNapSK = khoaNgay
        phienBanDaNapSK = phienBan
        cheDoDaNapSK = cheDoSucKhoe

        let bc = KhoDuLieu.dungChung.tinhBaoCaoSucKhoeNhanVien(den: ngayHienTai, cheDo: cheDoSucKhoe)
        baoCaoSucKhoeHienTai = bc

        let soCanhBao = bc.top5CanhBaoYeu.count
        if soCanhBao > 0 {
            nutBieuDoSucKhoeNV.setTitle("❤️‍🩹 Sức khỏe NV (\(soCanhBao)⚠️)", for: .normal)
        } else {
            nutBieuDoSucKhoeNV.setTitle("❤️‍🩹 Biểu đồ sức khỏe NV", for: .normal)
        }

        theSKKhoe.capNhatNoiDung(
            chinh: "\(bc.soNVKhoe) NV",
            phu: "CHUẨN >= 75%"
        )
        theSKTrungBinh.capNhatNoiDung(
            chinh: "\(bc.soNVTrungBinh) NV",
            phu: "MỨC 55% - 74%"
        )
        theSKYeu.capNhatNoiDung(
            chinh: "\(bc.soNVYeu) NV",
            phu: "CẦN KÈM CẶP"
        )
        theSKDiemDoi.capNhatNoiDung(
            chinh: bc.diemTrungBinhDoiNgu.chuoiPhanTram,
            phu: "THEO DÕI: \(bc.soNgayDaTheoDoi) NGÀY"
        )

        chonLocNhomSK.setTitle("Tất cả (\(bc.danhSachTatCa.count))", forSegmentAt: 0)
        chonLocNhomSK.setTitle("Yếu (\(bc.soNVYeu))", forSegmentAt: 1)
        chonLocNhomSK.setTitle("TB (\(bc.soNVTrungBinh))", forSegmentAt: 2)
        chonLocNhomSK.setTitle("Khỏe (\(bc.soNVKhoe))", forSegmentAt: 3)
        chonLocNhomSK.damBaoHienThiDayDuText()

        // Cập nhật danh sách 5 nhân viên cảnh báo yếu nhiều ngày liên tục
        nganDanhSachTop5.arrangedSubviews.forEach {
            nganDanhSachTop5.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        dsTop5DangHienThi = bc.top5CanhBaoYeu

        if bc.top5CanhBaoYeu.isEmpty {
            let lbTrong = UILabel()
            lbTrong.text = "Chưa có danh sách nhân viên. Hãy thêm nhân viên trong Cài đặt (⚙️) để theo dõi sức khỏe và cảnh báo nhân viên yếu liên tục."
            lbTrong.font = .systemFont(ofSize: 12.0, weight: .medium)
            lbTrong.textColor = .secondaryLabel
            lbTrong.numberOfLines = 0
            lbTrong.lineBreakMode = .byWordWrapping
            nganDanhSachTop5.addArrangedSubview(lbTrong)
        } else {
            for (i, hs) in bc.top5CanhBaoYeu.enumerated() {
                let the = taoTheCanhBaoNhanVienYeu(hoSo: hs, hang: i + 1, chiSo: i)
                nganDanhSachTop5.addArrangedSubview(the)
            }
        }

        capNhatBangThongSoCaNhanDangChon()
        capNhatDanhSachVeBieuDoSK()
        capNhatBangMaTranNgay(bc)
    }

    private func danhSachHoSoSauLocVaSapXep(tu bc: BaoCaoSucKhoeDoiNgu) -> [HoSoSucKhoeNhanVien] {
        var ds = bc.danhSachTatCa
        switch boLocNhomSucKhoe {
        case 1: ds = ds.filter { $0.mucDo == .yeu }
        case 2: ds = ds.filter { $0.mucDo == .trungBinh }
        case 3: ds = ds.filter { $0.mucDo == .khoe }
        default: break
        }

        switch kieuSapXepSucKhoe {
        case 0: // Yếu -> Khỏe (ưu tiên nhân viên yếu liên tục lên đầu để dễ giám sát)
            ds.sort { a, b in
                if a.laCanhBaoTop5 != b.laCanhBaoTop5 { return a.laCanhBaoTop5 && !b.laCanhBaoTop5 }
                if let ha = a.hangCanhBao, let hb = b.hangCanhBao, ha != hb { return ha < hb }
                if a.soNgayYeuLienTuc != b.soNgayYeuLienTuc { return a.soNgayYeuLienTuc > b.soNgayYeuLienTuc }
                if abs(a.diemSucKhoe - b.diemSucKhoe) > 0.05 { return a.diemSucKhoe < b.diemSucKhoe }
                return a.tongHopHienTai.phanTramHTTB < b.tongHopHienTai.phanTramHTTB
            }
        case 1: // Khỏe -> Yếu
            ds.sort { a, b in
                if abs(a.diemSucKhoe - b.diemSucKhoe) > 0.05 { return a.diemSucKhoe > b.diemSucKhoe }
                return a.tongHopHienTai.phanTramHTTB > b.tongHopHienTai.phanTramHTTB
            }
        default: // Theo DT QĐ Cao -> Thấp
            ds.sort { a, b in
                if abs(a.tongHopHienTai.doanhThuQD - b.tongHopHienTai.doanhThuQD) > 0.01 {
                    return a.tongHopHienTai.doanhThuQD > b.tongHopHienTai.doanhThuQD
                }
                return a.diemSucKhoe > b.diemSucKhoe
            }
        }
        return ds
    }

    private func capNhatDanhSachVeBieuDoSK() {
        guard let bc = baoCaoSucKhoeHienTai else { return }
        let ds = danhSachHoSoSauLocVaSapXep(tu: bc)
        veBieuDoSucKhoe.danhSachHoSo = ds
        rangBuocCaoBieuDoSucKhoe?.constant = veBieuDoSucKhoe.chieuCaoCanThiet(cho: ds.count)
        capNhatBangMaTranNgay(bc)
    }

    private func capNhatBangMaTranNgay(_ bc: BaoCaoSucKhoeDoiNgu) {
        nganBangMaTranNgay.arrangedSubviews.forEach {
            nganBangMaTranNgay.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard !bc.danhSachTatCa.isEmpty else { return }
        let cacNgay = Array(bc.cacNhanNgayTheoDoi.suffix(6))
        let dsSapXep = danhSachHoSoSauLocVaSapXep(tu: bc)
        dsMaTranDangHienThi = dsSapXep

        let wCotTenToiThieu: CGFloat = 132
        let wCotNgay: CGFloat = 38
        let wCotChuoi: CGFloat = 48

        // Dòng tiêu đề cột
        let header = UIStackView()
        header.axis = .horizontal
        header.spacing = 5
        header.alignment = .center
        header.backgroundColor = BangMauBCTD.nenHeaderBang
        header.layer.cornerRadius = 8
        header.isLayoutMarginsRelativeArrangement = true
        header.layoutMargins = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)

        let lbHNV = UILabel()
        lbHNV.text = "NHÂN VIÊN (\(dsSapXep.count))"
        lbHNV.font = .systemFont(ofSize: 11.0, weight: .bold)
        lbHNV.textColor = BangMauBCTD.vangChuDao
        lbHNV.numberOfLines = 1
        lbHNV.lineBreakMode = .byTruncatingTail
        lbHNV.setContentHuggingPriority(.defaultLow, for: .horizontal)
        lbHNV.setContentCompressionResistancePriority(.required, for: .horizontal)
        lbHNV.widthAnchor.constraint(greaterThanOrEqualToConstant: wCotTenToiThieu).isActive = true
        header.addArrangedSubview(lbHNV)

        for ng in cacNgay {
            let lb = UILabel()
            lb.text = ng
            lb.font = .monospacedDigitSystemFont(ofSize: 10.0, weight: .bold)
            lb.textColor = .white
            lb.textAlignment = .center
            lb.setContentHuggingPriority(.required, for: .horizontal)
            lb.setContentCompressionResistancePriority(.required, for: .horizontal)
            lb.widthAnchor.constraint(equalToConstant: wCotNgay).isActive = true
            header.addArrangedSubview(lb)
        }

        let lbHChuoi = UILabel()
        lbHChuoi.text = "CHUỖI"
        lbHChuoi.font = .systemFont(ofSize: 10.0, weight: .bold)
        lbHChuoi.textColor = BangMauBCTD.vangChuDao
        lbHChuoi.textAlignment = .center
        lbHChuoi.setContentHuggingPriority(.required, for: .horizontal)
        lbHChuoi.setContentCompressionResistancePriority(.required, for: .horizontal)
        lbHChuoi.widthAnchor.constraint(equalToConstant: wCotChuoi).isActive = true
        header.addArrangedSubview(lbHChuoi)

        nganBangMaTranNgay.addArrangedSubview(header)

        for (idx, hs) in dsSapXep.enumerated() {
            let dong = UIStackView()
            dong.axis = .horizontal
            dong.spacing = 5
            dong.alignment = .center
            dong.layer.cornerRadius = 8
            dong.isLayoutMarginsRelativeArrangement = true
            dong.layoutMargins = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
            dong.tag = idx
            dong.isUserInteractionEnabled = true
            let tap = UITapGestureRecognizer(target: self, action: #selector(bamDongMaTranNgay(_:)))
            dong.addGestureRecognizer(tap)

            if hs.laCanhBaoTop5 {
                dong.backgroundColor = UIColor.systemRed.withAlphaComponent(0.08)
                dong.layer.borderWidth = 0.8
                dong.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.22).cgColor
            } else if idx % 2 == 1 {
                dong.backgroundColor = UIColor.secondarySystemFill.withAlphaComponent(0.32)
            } else {
                dong.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.6)
            }

            let lbTen = UILabel()
            lbTen.text = "\(idx + 1). \(hs.nhanVien.hoTen)"
            lbTen.font = .systemFont(ofSize: 11.5, weight: hs.laCanhBaoTop5 ? .bold : .semibold)
            lbTen.textColor = hs.laCanhBaoTop5 ? UIColor(red: 0.76, green: 0.10, blue: 0.10, alpha: 1) : .label
            lbTen.numberOfLines = 1
            lbTen.lineBreakMode = .byTruncatingTail
            lbTen.adjustsFontSizeToFitWidth = true
            lbTen.minimumScaleFactor = 0.80
            lbTen.setContentHuggingPriority(.defaultLow, for: .horizontal)
            lbTen.setContentCompressionResistancePriority(.required, for: .horizontal)
            lbTen.widthAnchor.constraint(greaterThanOrEqualToConstant: wCotTenToiThieu).isActive = true
            dong.addArrangedSubview(lbTen)

            let mapNgay = Dictionary(uniqueKeysWithValues: hs.lichSuNgay.map { ($0.nhanNgay, $0) })
            for ng in cacNgay {
                let lbO = UILabel()
                lbO.font = .monospacedDigitSystemFont(ofSize: 10.0, weight: .bold)
                lbO.textAlignment = .center
                lbO.layer.cornerRadius = 6
                lbO.clipsToBounds = true
                lbO.setContentHuggingPriority(.required, for: .horizontal)
                lbO.setContentCompressionResistancePriority(.required, for: .horizontal)
                lbO.widthAnchor.constraint(equalToConstant: wCotNgay).isActive = true
                lbO.heightAnchor.constraint(equalToConstant: 24).isActive = true

                if let diemNg = mapNgay[ng], diemNg.mucDo != .chuaCoSo {
                    lbO.text = "\(Int(round(diemNg.diemSucKhoe)))%"
                    switch diemNg.mucDo {
                    case .khoe:
                        lbO.backgroundColor = UIColor(red: 0.86, green: 0.98, blue: 0.90, alpha: 1)
                        lbO.textColor = UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
                    case .trungBinh:
                        lbO.backgroundColor = UIColor(red: 0.99, green: 0.95, blue: 0.78, alpha: 1)
                        lbO.textColor = UIColor(red: 0.70, green: 0.35, blue: 0.04, alpha: 1)
                    case .yeu:
                        lbO.backgroundColor = UIColor(red: 0.99, green: 0.86, blue: 0.86, alpha: 1)
                        lbO.textColor = UIColor(red: 0.76, green: 0.10, blue: 0.10, alpha: 1)
                    case .chuaCoSo:
                        lbO.backgroundColor = .systemGray6
                        lbO.textColor = .secondaryLabel
                    }
                } else {
                    lbO.text = "--"
                    lbO.backgroundColor = .systemGray6
                    lbO.textColor = .secondaryLabel
                }
                dong.addArrangedSubview(lbO)
            }

            let lbChuoi = UILabel()
            lbChuoi.font = .systemFont(ofSize: 10.0, weight: .bold)
            lbChuoi.textAlignment = .center
            lbChuoi.layer.cornerRadius = 6
            lbChuoi.clipsToBounds = true
            lbChuoi.setContentHuggingPriority(.required, for: .horizontal)
            lbChuoi.setContentCompressionResistancePriority(.required, for: .horizontal)
            lbChuoi.widthAnchor.constraint(equalToConstant: wCotChuoi).isActive = true
            lbChuoi.heightAnchor.constraint(equalToConstant: 24).isActive = true
            if hs.soNgayYeuLienTuc > 0 {
                lbChuoi.text = "🔥\(hs.soNgayYeuLienTuc)N"
                lbChuoi.textColor = UIColor(red: 0.76, green: 0.10, blue: 0.10, alpha: 1)
                lbChuoi.backgroundColor = UIColor.systemRed.withAlphaComponent(0.14)
            } else {
                lbChuoi.text = "✓ 0N"
                lbChuoi.textColor = UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
                lbChuoi.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.12)
            }
            dong.addArrangedSubview(lbChuoi)

            nganBangMaTranNgay.addArrangedSubview(dong)
        }
    }

    @objc private func bamDongMaTranNgay(_ gesture: UITapGestureRecognizer) {
        guard let view = gesture.view else { return }
        let idx = view.tag
        guard idx >= 0 && idx < dsMaTranDangHienThi.count else { return }
        khiChonNhanVienSucKhoe?(dsMaTranDangHienThi[idx].tongHopHienTai, cheDoSucKhoe)
    }

    @objc private func bamSuaLuyKe() {
        khiBamSuaDoanhThuLuyKe?()
    }

    @objc private func doiCheDoLocNgay() {
        chiHienNgayCoSo = (chonCheDoNgay.selectedSegmentIndex == 1)
        capNhatDuLieuHienThi(epCapNhat: true)
    }

    func capNhat(cho ngay: Date) {
        self.ngayHienTai = ngay
        capNhatTheoLoaiDangXem()
    }

    private func capNhatTheoLoaiDangXem() {
        if loaiBieuDoDangXem == .realtime {
            capNhatDuLieuHienThi()
        } else {
            capNhatDuLieuSucKhoeNV()
        }
    }

    private func damBaoDuLieuRealtimeThang(cho ngay: Date) {
        self.ngayHienTai = ngay
        capNhatDuLieuHienThi()
    }

    private func taoNoiDungTomTatThang(
        dsCoSo: [DuLieuRealtimeNgayTrongThang],
        duBao: DuBaoQuyDoiThang
    ) -> (dong1: String, dong2: String, trangThaiDK: String) {
        let tongRTQD = dsCoSo.reduce(0.0) { $0 + $1.doanhThuQuyDoi }
        let d1 = "🟩 DT QĐ (\(dsCoSo.count) ngày): \(tongRTQD.chuoiSoVN)  •  TB: \(duBao.trungBinhQDMoiNgay.chuoiSoVN)/ngày"

        if duBao.phanTramHTQDDuKien > 0 || duBao.mucTieuThang > 0 {
            let kq = duBao.daHoanThanhDuKien ? "✅ ĐẠT MỤC TIÊU" : "⚠️ CHƯA ĐẠT"
            if duBao.mucTieuThang > 0 {
                let chenh = duBao.chenhLechDuKienCuoiThang
                let chuoiChenh = chenh >= 0 ? "Vượt +\(chenh.chuoiSoVN)" : "Thiếu \(abs(chenh).chuoiSoVN)"
                let d2 = "🎯 Target QĐ tháng: \(duBao.mucTieuThang.chuoiSoVN)  •  DK cuối tháng: \(duBao.duKienQDCuoiThang.chuoiSoVN) (\(duBao.phanTramHTQDDuKien.chuoiPhanTramVN) - \(kq) • \(chuoiChenh))"
                return (d1, d2, kq)
            } else {
                let d2 = "📈 DK cuối tháng: DT QĐ DK: \(duBao.duKienQDCuoiThang.chuoiSoVN) (\(duBao.phanTramHTQDDuKien.chuoiPhanTramVN) - \(kq))"
                return (d1, d2, kq)
            }
        } else {
            let d2 = "📈 DK cuối tháng (\(duBao.soNgayTrongThang) ngày): DT QĐ DK: \(duBao.duKienQDCuoiThang.chuoiSoVN)"
            return (d1, d2, "CHƯA CÓ TARGET")
        }
    }

    private func capNhatDuLieuHienThi(epCapNhat: Bool = false) {
        let khoaNgay = TienIchNgay.khoa.string(from: ngayHienTai)
        let phienBan = KhoDuLieu.dungChung.phienBanDuLieu
        if !epCapNhat,
           khoaNgayDaNapRT == khoaNgay,
           phienBanDaNapRT == phienBan,
           chiHienCoSoDaNapRT == chiHienNgayCoSo,
           !tatCaNgayTrongThang.isEmpty {
            return
        }
        khoaNgayDaNapRT = khoaNgay
        phienBanDaNapRT = phienBan
        chiHienCoSoDaNapRT = chiHienNgayCoSo
        self.doanhThuLuyKe = KhoDuLieu.dungChung.doanhThuLuyKeThang(cho: ngayHienTai)
        self.tatCaNgayTrongThang = KhoDuLieu.dungChung.danhSachRealtimeTheoNgayTrongThang(cho: ngayHienTai)

        let thang = TienIchNgay.lich.component(.month, from: ngayHienTai)
        let nam = TienIchNgay.lich.component(.year, from: ngayHienTai)
        let ngayChon = TienIchNgay.lich.component(.day, from: ngayHienTai)
        nhanTieuDeLuyKe.text = "📌 DOANH THU LŨY KẾ THÁNG \(String(format: "%02d/%04d", thang, nam)) (CỐ ĐỊNH — NHẬP MỚI THAY THẾ NGÀY TRƯỚC)"

        if doanhThuLuyKe.coDuLieu {
            theLuyKeQD.capNhatNoiDung(
                chinh: doanhThuLuyKe.doanhThuQuyDoi.chuoiSoGonVN,
                phu: "TARGET: \(doanhThuLuyKe.targetQuyDoi.chuoiSoGonVN) | HT: \(doanhThuLuyKe.phanTramHTQDDuKienHienThi.chuoiPhanTram)"
            )
        } else {
            theLuyKeQD.capNhatNoiDung(chinh: "Chạm nhập", phu: "TARGET: --")
        }

        let dsCoSo = tatCaNgayTrongThang.filter { $0.coDuLieu }
        if chiHienNgayCoSo && !dsCoSo.isEmpty {
            danhSachBieuDo = dsCoSo
        } else {
            danhSachBieuDo = tatCaNgayTrongThang
        }

        let duBao = KhoDuLieu.dungChung.tinhDuBaoQuyDoiTuRealtime(cho: ngayHienTai, cheDoDangXem: .realtime)
        self.duBaoHienTai = duBao
        self.dsCoSoHienTai = dsCoSo
        let tomTat = taoNoiDungTomTatThang(dsCoSo: dsCoSo, duBao: duBao)
        nhanTomTatRT.numberOfLines = 0
        nhanTomTatRT.text = "\(tomTat.dong1)\n\(tomTat.dong2)"

        veBieuDo.ngayDangChon = ngayChon
        veBieuDo.danhSachNgay = danhSachBieuDo
        let rongKhung = bounds.width.isFinite && bounds.width > 40 ? (bounds.width - 20) : 340
        let rongCan = max(rongKhung, 62 + CGFloat(max(1, danhSachBieuDo.count)) * veBieuDo.chieuRongMoiNgay)
        rangBuocRongBieuDo?.constant = min(2400, rongCan)

        let soDong = danhSachBieuDo.count + soDongTongKetCuoiBang
        rangBuocCaoBang?.constant = 42 + CGFloat(soDong) * chieuCaoMoiDongBang
        bangNgay.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        danhSachBieuDo.count + soDongTongKetCuoiBang
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let header = UIView(frame: CGRect(x: 0, y: 0, width: tableView.bounds.width, height: 42))
        header.backgroundColor = BangMauBCTD.nenHeaderBang
        let tieuDe = ["NGÀY / MỤC", "DT QUY ĐỔI (RT)", "% QUY ĐỔI", "KHÁCH / BILL", "DK / ĐÁNH GIÁ"]
        let tyLe: [CGFloat] = [0.20, 0.22, 0.16, 0.18, 0.24]
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(stack)
        let vachVang = UIView()
        vachVang.backgroundColor = BangMauBCTD.vangChuDao
        vachVang.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(vachVang)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: header.topAnchor),
            stack.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -8),
            stack.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -2.5),
            vachVang.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            vachVang.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            vachVang.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            vachVang.heightAnchor.constraint(equalToConstant: 2.5)
        ])
        for (i, chu) in tieuDe.enumerated() {
            let lb = UILabel()
            lb.text = chu
            lb.font = .systemFont(ofSize: 10.5, weight: .bold)
            lb.textColor = (i == 1 || i == 4) ? BangMauBCTD.vangChuDao : .white
            lb.numberOfLines = 0
            lb.lineBreakMode = .byWordWrapping
            lb.adjustsFontSizeToFitWidth = false
            lb.textAlignment = (i == 0) ? .left : .right
            stack.addArrangedSubview(lb)
            let rgW = lb.widthAnchor.constraint(equalTo: stack.widthAnchor, multiplier: tyLe[i])
            rgW.priority = UILayoutPriority(999)
            rgW.isActive = true
        }
        return header
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        42
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ma = "DongRTThangCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: ma) ?? UITableViewCell(style: .default, reuseIdentifier: ma)
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        let tyLe: [CGFloat] = [0.20, 0.22, 0.16, 0.18, 0.24]
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: cell.contentView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -8),
            stack.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor)
        ])

        let duBao = duBaoHienTai ?? KhoDuLieu.dungChung.tinhDuBaoQuyDoiTuRealtime(cho: ngayHienTai, cheDoDangXem: .realtime)
        let dsCoSo = dsCoSoHienTai
        let fontDongNhat = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)

        if indexPath.row >= danhSachBieuDo.count {
            cell.selectionStyle = .none
            let loaiTongKet = indexPath.row - danhSachBieuDo.count
            let tongRTThuc = dsCoSo.reduce(0.0) { $0 + $1.doanhThuThuc }
            let tongRTQD = dsCoSo.reduce(0.0) { $0 + $1.doanhThuQuyDoi }
            let tongKhach = dsCoSo.reduce(0.0) { $0 + $1.luotKhach }
            let tongBill = dsCoSo.reduce(0.0) { $0 + $1.soBill }
            let ptQDTong = tongRTThuc > 0 ? ((tongRTQD - tongRTThuc) / tongRTThuc * 100.0) : (dsCoSo.isEmpty ? 0 : dsCoSo.reduce(0.0) { $0 + $1.phanTramQuyDoi } / Double(dsCoSo.count))

            let giaTri: [String]
            let mauChuCuoi: UIColor
            if loaiTongKet == 0 {
                cell.backgroundColor = BangMauBCTD.indigoNhatNen
                let mtDenNay = duBao.mucTieuMoiNgay * Double(max(1, dsCoSo.count))
                let ptDenNay = mtDenNay > 0 ? (tongRTQD / mtDenNay * 100.0) : 0
                let danhGia = mtDenNay > 0
                    ? (ptDenNay >= 99.995 ? "✅ Đạt (\(ptDenNay.chuoiPhanTram))" : "⚠️ \(ptDenNay.chuoiPhanTram)")
                    : "\(dsCoSo.count) ngày RT"
                mauChuCuoi = (mtDenNay > 0) ? BangMauBCTD.mauTrangThai(phanTram: ptDenNay).chu : BangMauBCTD.chuChinh
                giaTri = [
                    "TỔNG (\(dsCoSo.count)N)",
                    tongRTQD.chuoiSoVN,
                    ptQDTong.chuoiPhanTram,
                    "\(tongKhach.chuoiSoNguyenVN)/\(tongBill.chuoiSoNguyenVN)",
                    danhGia
                ]
            } else if loaiTongKet == 1 {
                cell.backgroundColor = UIColor.systemGray6
                let soN = Double(max(1, dsCoSo.count))
                let tbKhach = dsCoSo.isEmpty ? 0 : (tongKhach / soN)
                let tbBill = dsCoSo.isEmpty ? 0 : (tongBill / soN)
                let chuoiMTNgay = duBao.mucTieuMoiNgay > 0 ? "Target: \(duBao.mucTieuMoiNgay.chuoiSoGonVN)/ngày" : "TB \(dsCoSo.count) ngày"
                mauChuCuoi = .secondaryLabel
                giaTri = [
                    "TB / NGÀY",
                    duBao.trungBinhQDMoiNgay.chuoiSoVN,
                    ptQDTong.chuoiPhanTram,
                    "\(tbKhach.chuoiSoNguyenVN)/\(tbBill.chuoiSoNguyenVN)",
                    chuoiMTNgay
                ]
            } else {
                let dat = duBao.daHoanThanhDuKien
                let coPT = duBao.phanTramHTQDDuKien > 0 || duBao.mucTieuThang > 0
                cell.backgroundColor = coPT
                    ? (dat ? UIColor.systemGreen.withAlphaComponent(0.14) : UIColor.systemOrange.withAlphaComponent(0.15))
                    : UIColor.systemPurple.withAlphaComponent(0.08)
                let soN = Double(max(1, dsCoSo.count))
                let dkKhach = dsCoSo.isEmpty ? 0 : (tongKhach / soN * Double(duBao.soNgayTrongThang))
                let dkBill = dsCoSo.isEmpty ? 0 : (tongBill / soN * Double(duBao.soNgayTrongThang))
                let chuoiTrangThaiDK: String
                if coPT {
                    let kq = dat ? "✅ ĐẠT" : "⚠️ CHƯA ĐẠT"
                    chuoiTrangThaiDK = "\(kq) (\(duBao.phanTramHTQDDuKien.chuoiPhanTram))"
                } else {
                    chuoiTrangThaiDK = "--"
                }
                mauChuCuoi = coPT
                    ? (dat ? UIColor(red: 0.06, green: 0.52, blue: 0.24, alpha: 1) : UIColor(red: 0.80, green: 0.14, blue: 0.14, alpha: 1))
                    : .secondaryLabel
                giaTri = [
                    "DK CUỐI THÁNG",
                    duBao.duKienQDCuoiThang.chuoiSoVN,
                    duBao.phanTramQuyDoiDuKien.chuoiPhanTram,
                    "\(dkKhach.chuoiSoNguyenVN)/\(dkBill.chuoiSoNguyenVN)",
                    chuoiTrangThaiDK
                ]
            }

            for (i, chu) in giaTri.enumerated() {
                let lb = UILabel()
                lb.text = chu
                lb.textAlignment = (i == 0) ? .left : .right
                lb.numberOfLines = 0
                lb.lineBreakMode = .byWordWrapping
                lb.adjustsFontSizeToFitWidth = false
                lb.font = fontDongNhat
                if i == 0 {
                    lb.textColor = .label
                } else if i == 1 {
                    lb.textColor = UIColor(red: 0.08, green: 0.60, blue: 0.28, alpha: 1)
                } else if i == 4 {
                    lb.textColor = mauChuCuoi
                } else {
                    lb.textColor = .label
                }
                stack.addArrangedSubview(lb)
                let rgW = lb.widthAnchor.constraint(equalTo: stack.widthAnchor, multiplier: tyLe[i])
            rgW.priority = UILayoutPriority(999)
            rgW.isActive = true
            }
            return cell
        }

        cell.selectionStyle = .default
        let item = danhSachBieuDo[indexPath.row]
        let ngayChon = TienIchNgay.lich.component(.day, from: ngayHienTai)
        let laChon = (item.ngayTrongThang == ngayChon)
        cell.backgroundColor = laChon
            ? UIColor.systemBlue.withAlphaComponent(0.08)
            : (item.coDuLieu ? .systemBackground : UIColor.secondarySystemGroupedBackground.withAlphaComponent(0.5))

        let thang = TienIchNgay.lich.component(.month, from: item.ngay)
        let mtNgay = item.targetQuyDoi > 0 ? item.targetQuyDoi : duBao.mucTieuMoiNgay
        let ptHTNgay: Double
        if item.doanhThu.phanTramHTQuyDoi > 0 {
            ptHTNgay = item.doanhThu.phanTramHTQuyDoi
        } else if mtNgay > 0 && item.doanhThuQuyDoi > 0 {
            ptHTNgay = (item.doanhThuQuyDoi / mtNgay) * 100.0
        } else {
            ptHTNgay = 0
        }
        let datNgay = ptHTNgay >= 99.995
        let chuoiDanhGiaNgay: String
        if !item.coDuLieu {
            chuoiDanhGiaNgay = "--"
        } else if ptHTNgay > 0 {
            chuoiDanhGiaNgay = datNgay ? "✅ Đạt (\(ptHTNgay.chuoiPhanTram))" : "⚠️ Chưa (\(ptHTNgay.chuoiPhanTram))"
        } else {
            chuoiDanhGiaNgay = "Đã nhập"
        }

        let giaTri: [String] = [
            String(format: "%02d/%02d", item.ngayTrongThang, thang),
            item.coDuLieu ? item.doanhThuQuyDoi.chuoiSoVN : "--",
            item.coDuLieu ? item.phanTramQuyDoi.chuoiPhanTram : "--",
            item.luotKhach > 0 || item.soBill > 0 ? "\(item.luotKhach.chuoiSoNguyenVN)/\(item.soBill.chuoiSoNguyenVN)" : "--",
            chuoiDanhGiaNgay
        ]

        for (i, chu) in giaTri.enumerated() {
            let lb = UILabel()
            lb.text = chu
            lb.textAlignment = (i == 0) ? .left : .right
            lb.numberOfLines = 0
            lb.lineBreakMode = .byWordWrapping
            lb.adjustsFontSizeToFitWidth = false
            lb.font = fontDongNhat
            if i == 0 {
                lb.textColor = laChon ? .systemBlue : .label
            } else if i == 1 {
                lb.textColor = item.coDuLieu ? UIColor(red: 0.08, green: 0.60, blue: 0.28, alpha: 1) : .secondaryLabel
            } else if i == 4 {
                if !item.coDuLieu || ptHTNgay <= 0 {
                    lb.textColor = .secondaryLabel
                } else {
                    lb.textColor = datNgay
                        ? UIColor(red: 0.06, green: 0.52, blue: 0.24, alpha: 1)
                        : UIColor(red: 0.80, green: 0.14, blue: 0.14, alpha: 1)
                }
            } else {
                lb.textColor = .secondaryLabel
            }
            stack.addArrangedSubview(lb)
            let rgW = lb.widthAnchor.constraint(equalTo: stack.widthAnchor, multiplier: tyLe[i])
            rgW.priority = UILayoutPriority(999)
            rgW.isActive = true
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < danhSachBieuDo.count else { return }
        khiChonNgayRealtime?(danhSachBieuDo[indexPath.row])
    }

    // MARK: - Xuất Ảnh Bảng Tổng Hợp & Đồ Thị Cột Realtime Tháng

    func taoAnhBaoCaoRealtimeThang(ngay: Date, thongTinDonVi: String = "", capNhatLuc: String = "") -> UIImage? {
        damBaoDuLieuRealtimeThang(cho: ngay)
        let thang = TienIchNgay.lich.component(.month, from: ngay)
        let nam = TienIchNgay.lich.component(.year, from: ngay)
        let dsCoSo = tatCaNgayTrongThang.filter { $0.coDuLieu }
        let dsVe = danhSachBieuDo
        let duBao = KhoDuLieu.dungChung.tinhDuBaoQuyDoiTuRealtime(cho: ngay, cheDoDangXem: .realtime)
        let tomTat = taoNoiDungTomTatThang(dsCoSo: dsCoSo, duBao: duBao)

        let le: CGFloat = 18
        let rongBieuDo = max(860, 62 + CGFloat(dsVe.count) * 58)
        let rongAnh = rongBieuDo + le * 2

        let fontTomTat1 = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        let fontTomTat2 = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
        let caoD1 = max(20, ceil((tomTat.dong1 as NSString).boundingRect(
            with: CGSize(width: rongBieuDo - 24, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTomTat1],
            context: nil
        ).height))
        let caoD2 = max(20, ceil((tomTat.dong2 as NSString).boundingRect(
            with: CGSize(width: rongBieuDo - 24, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTomTat2],
            context: nil
        ).height))

        let caoHeader: CGFloat = 56
        let caoTieuDeLuyKe: CGFloat = 24
        let caoLuyKe: CGFloat = 88
        let caoHopTomTat: CGFloat = 16 + caoD1 + 6 + caoD2
        let caoBieuDo: CGFloat = 236
        let caoTieuDeBang: CGFloat = 24
        let caoHeaderBang: CGFloat = 42
        let caoDong: CGFloat = 48
        let tongSoDongBang = dsVe.count + soDongTongKetCuoiBang
        let caoBang = caoHeaderBang + CGFloat(max(1, tongSoDongBang)) * caoDong
        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let caoFooter: CGFloat = tenDonViChan.isEmpty ? 0 : 30
        let caoAnh = le * 2 + caoHeader + 10 + caoTieuDeLuyKe + 6 + caoLuyKe + 12 + caoHopTomTat + 10 + caoBieuDo + 12 + caoTieuDeBang + 6 + caoBang + caoFooter

        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongAnh, height: caoAnh))
        khung.backgroundColor = .white
        khung.overrideUserInterfaceStyle = .light

        let lbPhu = UILabel(frame: CGRect(x: le, y: le, width: rongBieuDo, height: 20))
        lbPhu.text = "Tháng \(String(format: "%02d/%04d", thang, nam))\(capNhatLuc.isEmpty ? "" : "  •  Cập nhật: \(capNhatLuc)")"
        lbPhu.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbPhu.textColor = .darkGray
        lbPhu.numberOfLines = 0
        lbPhu.lineBreakMode = .byWordWrapping
        lbPhu.adjustsFontSizeToFitWidth = false
        khung.addSubview(lbPhu)

        let lbChinh = UILabel(frame: CGRect(x: le, y: le + 22, width: rongBieuDo, height: 30))
        lbChinh.text = "📊 BIỂU ĐỒ & TỔNG HỢP REALTIME THÁNG \(String(format: "%02d/%04d", thang, nam))"
        lbChinh.font = .systemFont(ofSize: 19, weight: .heavy)
        lbChinh.textColor = .black
        lbChinh.numberOfLines = 0
        lbChinh.lineBreakMode = .byWordWrapping
        lbChinh.adjustsFontSizeToFitWidth = false
        khung.addSubview(lbChinh)

        var y = le + caoHeader + 10

        let lbTieuDeLK = UILabel(frame: CGRect(x: le, y: y, width: rongBieuDo, height: caoTieuDeLuyKe))
        lbTieuDeLK.text = "📌 DOANH THU LŨY KẾ THÁNG \(String(format: "%02d/%04d", thang, nam)) (CỐ ĐỊNH — NHẬP MỚI THAY THẾ NGÀY TRƯỚC)"
        lbTieuDeLK.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbTieuDeLK.textColor = .darkGray
        lbTieuDeLK.numberOfLines = 0
        lbTieuDeLK.lineBreakMode = .byWordWrapping
        lbTieuDeLK.adjustsFontSizeToFitWidth = false
        khung.addSubview(lbTieuDeLK)

        y += caoTieuDeLuyKe + 6

        let the2 = TheDoanhThuView(
            tieuDe: "🎯 DOANH THU LŨY KẾ QUY ĐỔI (THÁNG)",
            mauBatDau: UIColor(red: 0.09, green: 0.61, blue: 0.27, alpha: 1),
            mauKetThuc: UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1),
            hienChamTron: true
        )
        let dkLK = doanhThuLuyKe.duKienQuyDoi > 0 ? doanhThuLuyKe.duKienQuyDoi : doanhThuLuyKe.duKienThuc
        let kqLKQD = doanhThuLuyKe.phanTramHTQDDuKienHienThi >= 99.995 ? "ĐẠT" : "CHƯA ĐẠT"
        the2.capNhatNoiDung(
            chinh: doanhThuLuyKe.doanhThuQuyDoi.chuoiSoGonVN,
            phu: "TARGET: \(doanhThuLuyKe.targetQuyDoi.chuoiSoGonVN) | HT: \(doanhThuLuyKe.phanTramHTQDDuKienHienThi.chuoiPhanTram) (DK: \(dkLK.chuoiSoGonVN) - \(kqLKQD))",
            coLon: true
        )
        the2.frame = CGRect(x: le, y: y, width: rongBieuDo, height: caoLuyKe)
        the2.layoutIfNeeded()
        khung.addSubview(the2)

        y += caoLuyKe + 12

        let coPT = duBao.phanTramHTQDDuKien > 0 || duBao.mucTieuThang > 0
        let hopTomTat = UIView(frame: CGRect(x: le, y: y, width: rongBieuDo, height: caoHopTomTat))
        hopTomTat.backgroundColor = coPT
            ? (duBao.daHoanThanhDuKien ? UIColor(red: 0.92, green: 0.98, blue: 0.94, alpha: 1) : UIColor(red: 1.0, green: 0.96, blue: 0.90, alpha: 1))
            : UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1)
        hopTomTat.layer.cornerRadius = 10
        hopTomTat.layer.borderWidth = 1
        hopTomTat.layer.borderColor = (coPT
            ? (duBao.daHoanThanhDuKien ? UIColor.systemGreen : UIColor.systemOrange)
            : UIColor.systemBlue).withAlphaComponent(0.4).cgColor

        let lbDong1 = UILabel(frame: CGRect(x: 12, y: 8, width: rongBieuDo - 24, height: caoD1))
        lbDong1.text = tomTat.dong1
        lbDong1.font = fontTomTat1
        lbDong1.textColor = .black
        lbDong1.numberOfLines = 0
        lbDong1.lineBreakMode = .byWordWrapping
        lbDong1.adjustsFontSizeToFitWidth = false
        hopTomTat.addSubview(lbDong1)

        let lbDong2 = UILabel(frame: CGRect(x: 12, y: 8 + caoD1 + 6, width: rongBieuDo - 24, height: caoD2))
        lbDong2.text = tomTat.dong2
        lbDong2.font = fontTomTat2
        lbDong2.numberOfLines = 0
        lbDong2.lineBreakMode = .byWordWrapping
        lbDong2.adjustsFontSizeToFitWidth = false
        lbDong2.textColor = coPT
            ? (duBao.daHoanThanhDuKien ? UIColor(red: 0.06, green: 0.50, blue: 0.22, alpha: 1) : UIColor(red: 0.78, green: 0.18, blue: 0.08, alpha: 1))
            : UIColor(red: 0.14, green: 0.39, blue: 0.92, alpha: 1)
        hopTomTat.addSubview(lbDong2)
        khung.addSubview(hopTomTat)

        y += caoHopTomTat + 10

        let hopBD = UIView(frame: CGRect(x: le, y: y, width: rongBieuDo, height: caoBieuDo))
        hopBD.backgroundColor = UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1)
        hopBD.layer.cornerRadius = 10
        hopBD.layer.borderWidth = 1
        hopBD.layer.borderColor = UIColor.systemGray4.cgColor

        let lbLegend = UILabel(frame: CGRect(x: 12, y: 8, width: rongBieuDo - 24, height: 18))
        lbLegend.text = "BIỂU ĐỒ CỘT REALTIME THEO NGÀY (\(dsCoSo.count)/\(dsVe.count) NGÀY CÓ SỐ):   🟩 Doanh thu Quy đổi"
        lbLegend.font = .systemFont(ofSize: 12, weight: .bold)
        lbLegend.textColor = .black
        lbLegend.numberOfLines = 0
        lbLegend.lineBreakMode = .byWordWrapping
        lbLegend.adjustsFontSizeToFitWidth = false
        hopBD.addSubview(lbLegend)

        let chart = VeBieuDoCotRealtimeView(frame: CGRect(x: 4, y: 28, width: rongBieuDo - 8, height: caoBieuDo - 32))
        chart.overrideUserInterfaceStyle = .light
        chart.ngayDangChon = TienIchNgay.lich.component(.day, from: ngay)
        chart.danhSachNgay = dsVe
        hopBD.addSubview(chart)
        khung.addSubview(hopBD)

        y += caoBieuDo + 12

        let lbTieuDeBangXuat = UILabel(frame: CGRect(x: le, y: y, width: rongBieuDo, height: caoTieuDeBang))
        lbTieuDeBangXuat.text = "📋 BẢNG CHI TIẾT REALTIME THEO NGÀY & ĐÁNH GIÁ DỰ KIẾN CUỐI THÁNG"
        lbTieuDeBangXuat.font = .systemFont(ofSize: 13, weight: .heavy)
        lbTieuDeBangXuat.textColor = .black
        lbTieuDeBangXuat.numberOfLines = 0
        lbTieuDeBangXuat.lineBreakMode = .byWordWrapping
        lbTieuDeBangXuat.adjustsFontSizeToFitWidth = false
        khung.addSubview(lbTieuDeBangXuat)

        y += caoTieuDeBang + 6

        let khungBang = UIView(frame: CGRect(x: le, y: y, width: rongBieuDo, height: caoBang))
        khungBang.layer.borderWidth = 1
        khungBang.layer.borderColor = UIColor.systemGray4.cgColor
        khungBang.layer.cornerRadius = 8
        khungBang.clipsToBounds = true
        khung.addSubview(khungBang)

        if let hView = self.tableView(bangNgay, viewForHeaderInSection: 0) {
            hView.frame = CGRect(x: 0, y: 0, width: rongBieuDo, height: caoHeaderBang)
            hView.layoutIfNeeded()
            khungBang.addSubview(hView)
        }
        for i in 0..<tongSoDongBang {
            let cell = self.tableView(bangNgay, cellForRowAt: IndexPath(row: i, section: 0))
            let vDong = cell.contentView
            vDong.frame = CGRect(x: 0, y: caoHeaderBang + CGFloat(i) * caoDong, width: rongBieuDo, height: caoDong)
            vDong.backgroundColor = cell.backgroundColor
            vDong.layoutIfNeeded()
            let vach = UIView(frame: CGRect(x: 0, y: caoDong - 0.5, width: rongBieuDo, height: 0.5))
            vach.backgroundColor = .systemGray4
            vDong.addSubview(vach)
            khungBang.addSubview(vDong)
        }
        if caoFooter > 0 {
            let lbFooter = UILabel(frame: CGRect(x: le, y: khungBang.frame.maxY + 8, width: rongBieuDo, height: 20))
            lbFooter.text = tenDonViChan.uppercased()
            lbFooter.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbFooter.textColor = UIColor(red: 0.06, green: 0.19, blue: 0.45, alpha: 1.0)
            lbFooter.textAlignment = .center
            khung.addSubview(lbFooter)
        }
        return khung.ketXuatAnhChuanSang(scale: 3.0)
    }

    // MARK: - Xuất File Excel (.csv) cho Bảng Biểu Đồ & Tổng Hợp Realtime Tháng

    func taoChuoiExcelCSVBieuDoThang(ngay: Date, thongTinDonVi: String = "", capNhatLuc: String = "") -> String {
        damBaoDuLieuRealtimeThang(cho: ngay)
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let donVi = !thongTinDonVi.isEmpty ? thongTinDonVi : KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)
        let thang = TienIchNgay.lich.component(.month, from: ngay)
        let nam = TienIchNgay.lich.component(.year, from: ngay)
        let dsCoSo = tatCaNgayTrongThang.filter { $0.coDuLieu }
        let duBao = KhoDuLieu.dungChung.tinhDuBaoQuyDoiTuRealtime(cho: ngay, cheDoDangXem: .realtime)
        let tomTat = taoNoiDungTomTatThang(dsCoSo: dsCoSo, duBao: duBao)

        var cacDong: [String] = []
        cacDong.append("\"BIỂU ĐỒ & TỔNG HỢP REALTIME THÁNG \(String(format: "%02d/%04d", thang, nam))\",\"\(donVi)\",\"Cập nhật: \(capNhatLuc)\"")
        cacDong.append("")
        cacDong.append("PHẦN 1: DOANH THU LŨY KẾ THÁNG,GIÁ TRỊ,TARGET,TỶ LỆ HT,ĐÁNH GIÁ")
        let kqLKQD = doanhThuLuyKe.phanTramHTQDDuKienHienThi >= 99.995 ? "ĐẠT" : "CHƯA ĐẠT"
        cacDong.append("\"DT Lũy kế Quy đổi (Tháng)\",\(doanhThuLuyKe.doanhThuQuyDoi),\(doanhThuLuyKe.targetQuyDoi),\(String(format: "%.2f%%", doanhThuLuyKe.phanTramHTQDDuKienHienThi)),\"\(kqLKQD)\"")
        cacDong.append("")
        cacDong.append("PHẦN 2: TÓM TẮT & DỰ BÁO CUỐI THÁNG TỪ REALTIME")
        cacDong.append("\"\(tomTat.dong1.replacingOccurrences(of: "\"", with: "\"\""))\"")
        cacDong.append("\"\(tomTat.dong2.replacingOccurrences(of: "\"", with: "\"\""))\"")
        cacDong.append("\"Trạng thái DK cuối tháng\",\"\(tomTat.trangThaiDK)\",\"DK QĐ cuối tháng: \(duBao.duKienQDCuoiThang.chuoiSoVN)\",\"Target QĐ tháng: \(duBao.mucTieuThang.chuoiSoVN)\",\"% HT QĐ DK: \(duBao.phanTramHTQDDuKien.chuoiPhanTramVN)\"")
        cacDong.append("")
        cacDong.append("PHẦN 3: BẢNG CHI TIẾT REALTIME THEO NGÀY")
        cacDong.append("Ngày,DT Quy đổi (RT),Target Ngày QĐ,% HT Ngày,% Quy đổi,Lượt khách,Số Bill,Đánh giá ngày")

        for item in tatCaNgayTrongThang {
            let ngayStr = String(format: "%02d/%02d/%04d", item.ngayTrongThang, thang, nam)
            let mtNgay = item.targetQuyDoi > 0 ? item.targetQuyDoi : duBao.mucTieuMoiNgay
            let ptHTNgay: Double
            if item.doanhThu.phanTramHTQuyDoi > 0 {
                ptHTNgay = item.doanhThu.phanTramHTQuyDoi
            } else if mtNgay > 0 && item.doanhThuQuyDoi > 0 {
                ptHTNgay = (item.doanhThuQuyDoi / mtNgay) * 100.0
            } else {
                ptHTNgay = 0
            }
            let danhGia: String
            if !item.coDuLieu {
                danhGia = "Chưa nhập"
            } else if ptHTNgay > 0 {
                danhGia = ptHTNgay >= 99.995 ? "ĐẠT (\(String(format: "%.1f%%", ptHTNgay)))" : "CHƯA ĐẠT (\(String(format: "%.1f%%", ptHTNgay)))"
            } else {
                danhGia = "Đã nhập"
            }
            cacDong.append("\(ngayStr),\(item.doanhThuQuyDoi),\(String(format: "%.2f", mtNgay)),\(String(format: "%.2f%%", ptHTNgay)),\(String(format: "%.2f%%", item.phanTramQuyDoi)),\(Int(item.luotKhach)),\(Int(item.soBill)),\"\(danhGia)\"")
        }

        let tongRTThuc = dsCoSo.reduce(0.0) { $0 + $1.doanhThuThuc }
        let tongRTQD = dsCoSo.reduce(0.0) { $0 + $1.doanhThuQuyDoi }
        let tongKhach = dsCoSo.reduce(0.0) { $0 + $1.luotKhach }
        let tongBill = dsCoSo.reduce(0.0) { $0 + $1.soBill }
        let ptQDTong = tongRTThuc > 0 ? ((tongRTQD - tongRTThuc) / tongRTThuc * 100.0) : (dsCoSo.isEmpty ? 0 : dsCoSo.reduce(0.0) { $0 + $1.phanTramQuyDoi } / Double(dsCoSo.count))
        let mtDenNay = duBao.mucTieuMoiNgay * Double(max(1, dsCoSo.count))
        let ptDenNay = mtDenNay > 0 ? (tongRTQD / mtDenNay * 100.0) : 0
        let danhGiaTong = mtDenNay > 0 ? (ptDenNay >= 99.995 ? "ĐẠT TIẾN ĐỘ" : "CHƯA ĐẠT TIẾN ĐỘ") : "\(dsCoSo.count) ngày"
        let soN = Double(max(1, dsCoSo.count))

        cacDong.append("\"TỔNG CỘNG (\(dsCoSo.count) ngày)\",\(String(format: "%.2f", tongRTQD)),\(String(format: "%.2f", mtDenNay)),\(String(format: "%.2f%%", ptDenNay)),\(String(format: "%.2f%%", ptQDTong)),\(Int(tongKhach)),\(Int(tongBill)),\"\(danhGiaTong)\"")
        cacDong.append("\"TRUNG BÌNH / NGÀY\",\(String(format: "%.2f", duBao.trungBinhQDMoiNgay)),\(String(format: "%.2f", duBao.mucTieuMoiNgay)),\(String(format: "%.2f%%", ptDenNay)),\(String(format: "%.2f%%", ptQDTong)),\(Int(round(tongKhach / soN))),\(Int(round(tongBill / soN))),\"TB \(dsCoSo.count) ngày\"")
        let coPT = duBao.phanTramHTQDDuKien > 0 || duBao.mucTieuThang > 0
        let kqCuoiThang = coPT ? (duBao.daHoanThanhDuKien ? "ĐẠT MỤC TIÊU (\(duBao.phanTramHTQDDuKien.chuoiPhanTramVN))" : "CHƯA ĐẠT (\(duBao.phanTramHTQDDuKien.chuoiPhanTramVN))") : "--"
        cacDong.append("\"DK CUỐI THÁNG (\(duBao.soNgayTrongThang) ngày)\",\(String(format: "%.2f", duBao.duKienQDCuoiThang)),\(String(format: "%.2f", duBao.mucTieuThang)),\(String(format: "%.2f%%", duBao.phanTramHTQDDuKien)),\(String(format: "%.2f%%", duBao.phanTramQuyDoiDuKien)),\(Int(round(tongKhach / soN * Double(duBao.soNgayTrongThang)))),\(Int(round(tongBill / soN * Double(duBao.soNgayTrongThang)))),\"\(kqCuoiThang)\"")

        return "\u{FEFF}" + cacDong.joined(separator: "\n")
    }

    // MARK: - Xuất Ảnh Báo Cáo Biểu Đồ Sức Khỏe ~16 Nhân Viên & Cảnh Báo Top 5 Yếu Liên Tục

    func taoAnhBaoCaoSucKhoeNhanVien(ngay: Date, thongTinDonVi: String = "", capNhatLuc: String = "") -> UIImage? {
        let bc = KhoDuLieu.dungChung.tinhBaoCaoSucKhoeNhanVien(den: ngay, cheDo: cheDoSucKhoe)
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)

        let le: CGFloat = 18
        let rongNoiDung: CGFloat = 820
        let rongAnh = rongNoiDung + le * 2

        let caoHeader: CGFloat = 56
        let caoKPI: CGFloat = 86
        let soTop5 = bc.top5CanhBaoYeu.count
        let caoMoiTheTop5: CGFloat = 84
        let caoKhungTop5: CGFloat = 54 + CGFloat(max(1, soTop5)) * (caoMoiTheTop5 + 8) + 10
        let dsVe = danhSachHoSoSauLocVaSapXep(tu: bc)
        let chartTemp = VeBieuDoSucKhoeNhanVienView()
        let caoBieuDo = chartTemp.chieuCaoCanThiet(cho: dsVe.count)
        let caoKhungBieuDo = 54 + caoBieuDo + 12
        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let caoFooter: CGFloat = tenDonViChan.isEmpty ? 0 : 30

        let caoAnh = le * 2 + caoHeader + 10 + caoKPI + 12 + caoKhungTop5 + 12 + caoKhungBieuDo + caoFooter

        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongAnh, height: caoAnh))
        khung.backgroundColor = .white
        khung.overrideUserInterfaceStyle = .light

        let lbPhu = UILabel(frame: CGRect(x: le, y: le, width: rongNoiDung, height: 20))
        lbPhu.text = "Ngày \(ngayStr)  •  Chế độ: \(cheDoSucKhoe.tieuDe)\(capNhatLuc.isEmpty ? "" : "  •  Cập nhật: \(capNhatLuc)")"
        lbPhu.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbPhu.textColor = .darkGray
        khung.addSubview(lbPhu)

        let lbChinh = UILabel(frame: CGRect(x: le, y: le + 22, width: rongNoiDung, height: 30))
        lbChinh.text = "❤️‍🩹 BÁO CÁO BIỂU ĐỒ SỨC KHỎE NHÂN VIÊN & CẢNH BÁO TOP 5 YẾU LIÊN TỤC"
        lbChinh.font = .systemFont(ofSize: 18.5, weight: .heavy)
        lbChinh.textColor = .black
        khung.addSubview(lbChinh)

        var y = le + caoHeader + 10

        let k1 = TheDoanhThuView(tieuDe: "💪 KHỎE MẠNH", mauBatDau: UIColor(red: 0.09, green: 0.61, blue: 0.27, alpha: 1), mauKetThuc: UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1))
        k1.capNhatNoiDung(chinh: "\(bc.soNVKhoe) NV", phu: "CHUẨN >= 75%", coLon: true)
        let k2 = TheDoanhThuView(tieuDe: "⚡ TRUNG BÌNH", mauBatDau: UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1), mauKetThuc: UIColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1))
        k2.capNhatNoiDung(chinh: "\(bc.soNVTrungBinh) NV", phu: "MỨC 55% - 74%", coLon: true)
        let k3 = TheDoanhThuView(tieuDe: "🚨 YẾU / BÁO ĐỘNG", mauBatDau: UIColor(red: 0.94, green: 0.24, blue: 0.24, alpha: 1), mauKetThuc: UIColor(red: 0.80, green: 0.12, blue: 0.12, alpha: 1), hienChamTron: true)
        k3.capNhatNoiDung(chinh: "\(bc.soNVYeu) NV", phu: "CẦN KÈM CẶP", coLon: true)
        let k4 = TheDoanhThuView(tieuDe: "❤️‍🩹 ĐIỂM ĐỘI NGŨ", mauBatDau: UIColor(red: 0.39, green: 0.40, blue: 0.95, alpha: 1), mauKetThuc: UIColor(red: 0.49, green: 0.23, blue: 0.93, alpha: 1))
        k4.capNhatNoiDung(chinh: bc.diemTrungBinhDoiNgu.chuoiPhanTram, phu: "THEO DÕI: \(bc.soNgayDaTheoDoi) NGÀY", coLon: true)

        let gap: CGFloat = 10
        let rongThe = (rongNoiDung - gap * 3) / 4.0
        for (i, the) in [k1, k2, k3, k4].enumerated() {
            the.frame = CGRect(x: le + CGFloat(i) * (rongThe + gap), y: y, width: rongThe, height: caoKPI)
            the.layoutIfNeeded()
            khung.addSubview(the)
        }

        y += caoKPI + 12

        let hopTop5 = UIView(frame: CGRect(x: le, y: y, width: rongNoiDung, height: caoKhungTop5))
        hopTop5.backgroundColor = UIColor(red: 1.0, green: 0.95, blue: 0.95, alpha: 1)
        hopTop5.layer.cornerRadius = 12
        hopTop5.layer.borderWidth = 1.5
        hopTop5.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.45).cgColor
        khung.addSubview(hopTop5)

        let lbTop5 = UILabel(frame: CGRect(x: 14, y: 10, width: rongNoiDung - 28, height: 22))
        lbTop5.text = "🚨 CẢNH BÁO 5 NHÂN VIÊN YẾU NHIỀU NGÀY LIÊN TỤC CẦN KÈM CẶP NGAY"
        lbTop5.font = .systemFont(ofSize: 14.0, weight: .heavy)
        lbTop5.textColor = UIColor(red: 0.78, green: 0.10, blue: 0.10, alpha: 1)
        hopTop5.addSubview(lbTop5)

        let lbPhuTop5 = UILabel(frame: CGRect(x: 14, y: 32, width: rongNoiDung - 28, height: 18))
        lbPhuTop5.text = "Xếp hạng theo số ngày yếu liên tục giảm dần và điểm sức khỏe thấp nhất:"
        lbPhuTop5.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbPhuTop5.textColor = .darkGray
        hopTop5.addSubview(lbPhuTop5)

        var yCard: CGFloat = 54
        for (i, hs) in bc.top5CanhBaoYeu.enumerated() {
            let card = UIView(frame: CGRect(x: 12, y: yCard, width: rongNoiDung - 24, height: caoMoiTheTop5))
            card.backgroundColor = .white
            card.layer.cornerRadius = 9
            card.layer.borderWidth = 1
            card.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.3).cgColor

            let l1 = UILabel(frame: CGRect(x: 10, y: 6, width: rongNoiDung - 260, height: 20))
            l1.text = "🚨 #\(i + 1). \(hs.nhanVien.hoTen) (\(hs.nhanVien.maNV))"
            l1.font = .systemFont(ofSize: 13.0, weight: .bold)
            l1.textColor = UIColor(red: 0.75, green: 0.10, blue: 0.10, alpha: 1)
            card.addSubview(l1)

            let lBadge = UILabel(frame: CGRect(x: rongNoiDung - 244, y: 6, width: 210, height: 20))
            lBadge.text = "\(hs.chuoiCanhBaoYeu) • SK: \(hs.diemSucKhoe.chuoiPhanTram)"
            lBadge.font = .systemFont(ofSize: 11.0, weight: .heavy)
            lBadge.textColor = .white
            lBadge.backgroundColor = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1)
            lBadge.layer.cornerRadius = 5
            lBadge.clipsToBounds = true
            lBadge.textAlignment = .center
            card.addSubview(lBadge)

            let th = hs.tongHopHienTai
            let dtStr = th.doanhThuQD > 0 ? "  •  DT QĐ: \(th.doanhThuQD.chuoiSoGonVN)tr" : ""
            let l2 = UILabel(frame: CGRect(x: 10, y: 29, width: rongNoiDung - 44, height: 18))
            l2.text = "📊 Môn đạt: \(th.soMonDat)/\(th.tongMonGiao) môn (HT TB: \(th.phanTramHTTB.chuoiPhanTramVN))\(dtStr)  •  \(hs.nhanXuHuong)"
            l2.font = .systemFont(ofSize: 11.5, weight: .semibold)
            l2.textColor = .black
            card.addSubview(l2)

            let lsStr = hs.lichSuNgay.map { "\($0.nhanNgay): \($0.mucDo.kyHieu) \(Int(round($0.diemSucKhoe)))%" }.joined(separator: "  ➔  ")
            let monYeuStr = hs.cacMonYeuNhat.isEmpty ? "" : "   |   🎯 Ngành yếu: \(hs.cacMonYeuNhat.joined(separator: ", "))"
            let l3 = UILabel(frame: CGRect(x: 10, y: 50, width: rongNoiDung - 44, height: 28))
            l3.text = "🗓️ Chuỗi ngày: \(lsStr)\(monYeuStr)"
            l3.font = .systemFont(ofSize: 11.0, weight: .medium)
            l3.textColor = .darkGray
            l3.numberOfLines = 0
            card.addSubview(l3)

            hopTop5.addSubview(card)
            yCard += caoMoiTheTop5 + 8
        }

        y += caoKhungTop5 + 12

        let hopBD = UIView(frame: CGRect(x: le, y: y, width: rongNoiDung, height: caoKhungBieuDo))
        hopBD.backgroundColor = UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1)
        hopBD.layer.cornerRadius = 12
        hopBD.layer.borderWidth = 1
        hopBD.layer.borderColor = UIColor.systemGray4.cgColor
        khung.addSubview(hopBD)

        let lbTBD = UILabel(frame: CGRect(x: 14, y: 10, width: rongNoiDung - 28, height: 20))
        lbTBD.text = "📊 BIỂU ĐỒ SỨC KHỎE TRỰC QUAN TOÀN BỘ \(dsVe.count) NHÂN VIÊN"
        lbTBD.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbTBD.textColor = .black
        hopBD.addSubview(lbTBD)

        let lbLegend = UILabel(frame: CGRect(x: 14, y: 31, width: rongNoiDung - 28, height: 18))
        lbLegend.text = "🟢 Khỏe (>=75%)   •   🟡 Trung bình (55-74%)   •   🔴 Yếu (<55% / Top 5 yếu)   •   Chấm tròn dưới thanh: Lịch sử ngày gần nhất"
        lbLegend.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbLegend.textColor = .darkGray
        hopBD.addSubview(lbLegend)

        let chart = VeBieuDoSucKhoeNhanVienView(frame: CGRect(x: 10, y: 52, width: rongNoiDung - 20, height: caoBieuDo))
        chart.overrideUserInterfaceStyle = .light
        chart.danhSachHoSo = dsVe
        hopBD.addSubview(chart)

        if caoFooter > 0 {
            let lbFooter = UILabel(frame: CGRect(x: le, y: hopBD.frame.maxY + 8, width: rongNoiDung, height: 20))
            lbFooter.text = tenDonViChan.uppercased()
            lbFooter.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbFooter.textColor = UIColor(red: 0.06, green: 0.19, blue: 0.45, alpha: 1.0)
            lbFooter.textAlignment = .center
            khung.addSubview(lbFooter)
        }

        return khung.ketXuatAnhChuanSang(scale: 3.0)
    }
}
