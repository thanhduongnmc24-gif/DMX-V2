import UIKit
import PhotosUI
import UniformTypeIdentifiers
import ImageIO

// MARK: - Menu Điều Hướng Trượt Bên Trái (Giao diện Sáng Tươi Chuẩn ĐMX & BaoCaoThiDua)
// Dưới "Tổng quan" có nút "Báo cáo"; trong "Đổ số - Xem số" có 3 mục: 1. Xem số | 2. Nhập số | 3. Xuất ảnh; có nút "Cài đặt"

final class MenuDieuHuongBenTraiView: UIView {
    var khiChonMucChinh: ((MucMenuChinh) -> Void)?
    var khiChonMucConDoSo: ((MucConDoSo) -> Void)?
    var khiDongMenu: (() -> Void)?
    var khiBamGopY: (() -> Void)?
    var khiBamTaiBanMoi: (() -> Void)?
    var khiBamDangXuat: (() -> Void)?

    private let nhanTenTaiKhoan = UILabel()
    private let khungHuyHieu = UIView()
    private let nhanHuyHieu = UILabel()
    private let nutChonSieuThiNhanh = UIButton(type: .system)
    private let nutTaiBanMoiMenu = UIButton(type: .system)
    private let cuonMenu = UIScrollView()
    private let nganDanhSach = UIStackView()

    private var dangMoMenuConDoSo: Bool = true
    private var mucChinhDangChon: MucMenuChinh = .doSoXemSo
    private var mucConDangChon: MucConDoSo = .xemSo

    override init(frame: CGRect) {
        super.init(frame: frame)
        taoGiaoDien()
        NotificationCenter.default.addObserver(self, selector: #selector(capNhatMenuChonSieuThiNhanh), name: .sieuThiDMXDaThayDoi, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(capNhatMenuChonSieuThiNhanh), name: .duLieuDMXDaDongBo, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(capNhatNutTaiBanMoi), name: .coBanCapNhatAppDMX, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    private func taoGiaoDien() {
        backgroundColor = BangMauBCTD.nenSidebarSang
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 16
        layer.shadowOffset = CGSize(width: 4, height: 0)

        let khungDau = UIView()
        khungDau.backgroundColor = BangMauBCTD.xanhChuDao
        khungDau.translatesAutoresizingMaskIntoConstraints = false
        addSubview(khungDau)

        nhanTenTaiKhoan.font = .systemFont(ofSize: 18, weight: .heavy)
        nhanTenTaiKhoan.textColor = .white
        nhanTenTaiKhoan.numberOfLines = 0
        nhanTenTaiKhoan.lineBreakMode = .byWordWrapping
        nhanTenTaiKhoan.adjustsFontSizeToFitWidth = false
        nhanTenTaiKhoan.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(nhanTenTaiKhoan)

        khungHuyHieu.backgroundColor = BangMauBCTD.vangSang
        khungHuyHieu.layer.cornerRadius = 5
        khungHuyHieu.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(khungHuyHieu)

        nhanHuyHieu.text = ""
        khungHuyHieu.isHidden = true
        nhanHuyHieu.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nhanHuyHieu.textColor = BangMauBCTD.chuChinh
        nhanHuyHieu.numberOfLines = 0
        nhanHuyHieu.lineBreakMode = .byWordWrapping
        nhanHuyHieu.adjustsFontSizeToFitWidth = false
        nhanHuyHieu.translatesAutoresizingMaskIntoConstraints = false
        khungHuyHieu.addSubview(nhanHuyHieu)

        nutChonSieuThiNhanh.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutChonSieuThiNhanh.titleLabel?.lineBreakMode = .byTruncatingTail
        nutChonSieuThiNhanh.setTitleColor(.white, for: .normal)
        nutChonSieuThiNhanh.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        nutChonSieuThiNhanh.layer.cornerRadius = 8
        nutChonSieuThiNhanh.layer.borderWidth = 1
        nutChonSieuThiNhanh.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        nutChonSieuThiNhanh.contentHorizontalAlignment = .left
        nutChonSieuThiNhanh.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        nutChonSieuThiNhanh.showsMenuAsPrimaryAction = true
        nutChonSieuThiNhanh.isHidden = true
        nutChonSieuThiNhanh.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(nutChonSieuThiNhanh)

        let vachVangDau = UIView()
        vachVangDau.backgroundColor = BangMauBCTD.vangSang
        vachVangDau.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(vachVangDau)

        cuonMenu.showsVerticalScrollIndicator = false
        cuonMenu.alwaysBounceVertical = true
        cuonMenu.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cuonMenu)

        nganDanhSach.axis = .vertical
        nganDanhSach.spacing = 2
        nganDanhSach.translatesAutoresizingMaskIntoConstraints = false
        cuonMenu.addSubview(nganDanhSach)

        let khungChanMenu = UIView()
        khungChanMenu.translatesAutoresizingMaskIntoConstraints = false
        addSubview(khungChanMenu)

        let vachChanMenu = UIView()
        vachChanMenu.backgroundColor = BangMauBCTD.vienThe
        vachChanMenu.translatesAutoresizingMaskIntoConstraints = false
        khungChanMenu.addSubview(vachChanMenu)

        let nhanPhienBanMenu = UILabel()
        nhanPhienBanMenu.text = "Phiên bản \(BangMauBCTD.phienBanApp)"
        nhanPhienBanMenu.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanPhienBanMenu.textColor = BangMauBCTD.chuMo
        nhanPhienBanMenu.textAlignment = .left
        nhanPhienBanMenu.translatesAutoresizingMaskIntoConstraints = false
        khungChanMenu.addSubview(nhanPhienBanMenu)

        nutTaiBanMoiMenu.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutTaiBanMoiMenu.layer.cornerRadius = 7
        nutTaiBanMoiMenu.layer.borderWidth = 1
        nutTaiBanMoiMenu.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutTaiBanMoiMenu.setContentHuggingPriority(.required, for: .horizontal)
        nutTaiBanMoiMenu.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutTaiBanMoiMenu.translatesAutoresizingMaskIntoConstraints = false
        nutTaiBanMoiMenu.addTarget(self, action: #selector(bamTaiBanMoiMenu), for: .touchUpInside)
        khungChanMenu.addSubview(nutTaiBanMoiMenu)
        capNhatNutTaiBanMoi()

        let nutGopYMenu = UIButton(type: .system)
        let cfgFeedback = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .bold)
        nutGopYMenu.setImage(UIImage(systemName: "bubble.left.and.bubble.right.fill", withConfiguration: cfgFeedback), for: .normal)
        nutGopYMenu.setTitle(" Góp ý", for: .normal)
        nutGopYMenu.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutGopYMenu.tintColor = BangMauBCTD.xanhChuDao
        nutGopYMenu.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutGopYMenu.backgroundColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.08)
        nutGopYMenu.layer.cornerRadius = 10
        nutGopYMenu.layer.borderWidth = 1.0
        nutGopYMenu.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.28).cgColor
        nutGopYMenu.contentEdgeInsets = UIEdgeInsets(top: 10, left: 11, bottom: 10, right: 12)
        nutGopYMenu.setContentHuggingPriority(.required, for: .horizontal)
        nutGopYMenu.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutGopYMenu.translatesAutoresizingMaskIntoConstraints = false
        nutGopYMenu.addTarget(self, action: #selector(bamGopYMenu), for: .touchUpInside)
        khungChanMenu.addSubview(nutGopYMenu)

        let nutDangXuatMenu = UIButton(type: .system)
        let cfgLogout = UIImage.SymbolConfiguration(pointSize: 14.0, weight: .bold)
        nutDangXuatMenu.setImage(UIImage(systemName: "rectangle.portrait.and.arrow.right", withConfiguration: cfgLogout), for: .normal)
        nutDangXuatMenu.setTitle("  Đăng xuất", for: .normal)
        nutDangXuatMenu.titleLabel?.font = .systemFont(ofSize: 14.0, weight: .bold)
        nutDangXuatMenu.tintColor = BangMauBCTD.doYeuChu
        nutDangXuatMenu.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutDangXuatMenu.backgroundColor = BangMauBCTD.doYeuNenDong
        nutDangXuatMenu.layer.cornerRadius = 10
        nutDangXuatMenu.layer.borderWidth = 1.0
        nutDangXuatMenu.layer.borderColor = BangMauBCTD.doYeuVach.withAlphaComponent(0.35).cgColor
        nutDangXuatMenu.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutDangXuatMenu.translatesAutoresizingMaskIntoConstraints = false
        nutDangXuatMenu.addTarget(self, action: #selector(bamDangXuatMenu), for: .touchUpInside)
        khungChanMenu.addSubview(nutDangXuatMenu)

        NSLayoutConstraint.activate([
            khungDau.topAnchor.constraint(equalTo: topAnchor),
            khungDau.leadingAnchor.constraint(equalTo: leadingAnchor),
            khungDau.trailingAnchor.constraint(equalTo: trailingAnchor),

            nhanTenTaiKhoan.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 12),
            nhanTenTaiKhoan.leadingAnchor.constraint(equalTo: khungDau.leadingAnchor, constant: 20),
            nhanTenTaiKhoan.trailingAnchor.constraint(equalTo: khungDau.trailingAnchor, constant: -16),

            khungHuyHieu.topAnchor.constraint(equalTo: nhanTenTaiKhoan.bottomAnchor, constant: 6),
            khungHuyHieu.leadingAnchor.constraint(equalTo: khungDau.leadingAnchor, constant: 20),
            khungHuyHieu.trailingAnchor.constraint(lessThanOrEqualTo: khungDau.trailingAnchor, constant: -16),

            nutChonSieuThiNhanh.topAnchor.constraint(equalTo: nhanTenTaiKhoan.bottomAnchor, constant: 8),
            nutChonSieuThiNhanh.leadingAnchor.constraint(equalTo: khungDau.leadingAnchor, constant: 16),
            nutChonSieuThiNhanh.trailingAnchor.constraint(equalTo: khungDau.trailingAnchor, constant: -16),
            nutChonSieuThiNhanh.bottomAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: -14),

            nhanHuyHieu.topAnchor.constraint(equalTo: khungHuyHieu.topAnchor, constant: 4),
            nhanHuyHieu.bottomAnchor.constraint(equalTo: khungHuyHieu.bottomAnchor, constant: -4),
            nhanHuyHieu.leadingAnchor.constraint(equalTo: khungHuyHieu.leadingAnchor, constant: 10),
            nhanHuyHieu.trailingAnchor.constraint(equalTo: khungHuyHieu.trailingAnchor, constant: -10),

            vachVangDau.leadingAnchor.constraint(equalTo: khungDau.leadingAnchor),
            vachVangDau.trailingAnchor.constraint(equalTo: khungDau.trailingAnchor),
            vachVangDau.bottomAnchor.constraint(equalTo: khungDau.bottomAnchor),
            vachVangDau.heightAnchor.constraint(equalToConstant: 4),

            khungChanMenu.leadingAnchor.constraint(equalTo: leadingAnchor),
            khungChanMenu.trailingAnchor.constraint(equalTo: trailingAnchor),
            khungChanMenu.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),

            vachChanMenu.topAnchor.constraint(equalTo: khungChanMenu.topAnchor),
            vachChanMenu.leadingAnchor.constraint(equalTo: khungChanMenu.leadingAnchor, constant: 14),
            vachChanMenu.trailingAnchor.constraint(equalTo: khungChanMenu.trailingAnchor, constant: -14),
            vachChanMenu.heightAnchor.constraint(equalToConstant: 0.8),

            nhanPhienBanMenu.centerYAnchor.constraint(equalTo: nutTaiBanMoiMenu.centerYAnchor),
            nhanPhienBanMenu.leadingAnchor.constraint(equalTo: khungChanMenu.leadingAnchor, constant: 16),
            nhanPhienBanMenu.trailingAnchor.constraint(lessThanOrEqualTo: nutTaiBanMoiMenu.leadingAnchor, constant: -8),

            nutTaiBanMoiMenu.topAnchor.constraint(equalTo: vachChanMenu.bottomAnchor, constant: 7),
            nutTaiBanMoiMenu.trailingAnchor.constraint(equalTo: khungChanMenu.trailingAnchor, constant: -14),

            nutDangXuatMenu.topAnchor.constraint(equalTo: nutTaiBanMoiMenu.bottomAnchor, constant: 8),
            nutDangXuatMenu.leadingAnchor.constraint(equalTo: khungChanMenu.leadingAnchor, constant: 14),
            nutDangXuatMenu.trailingAnchor.constraint(equalTo: nutGopYMenu.leadingAnchor, constant: -10),
            nutDangXuatMenu.heightAnchor.constraint(greaterThanOrEqualToConstant: 42),
            nutDangXuatMenu.bottomAnchor.constraint(equalTo: khungChanMenu.bottomAnchor, constant: -10),

            nutGopYMenu.topAnchor.constraint(equalTo: nutDangXuatMenu.topAnchor),
            nutGopYMenu.bottomAnchor.constraint(equalTo: nutDangXuatMenu.bottomAnchor),
            nutGopYMenu.trailingAnchor.constraint(equalTo: khungChanMenu.trailingAnchor, constant: -14),

            cuonMenu.topAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: 6),
            cuonMenu.leadingAnchor.constraint(equalTo: leadingAnchor),
            cuonMenu.trailingAnchor.constraint(equalTo: trailingAnchor),
            cuonMenu.bottomAnchor.constraint(equalTo: khungChanMenu.topAnchor, constant: -4),

            nganDanhSach.topAnchor.constraint(equalTo: cuonMenu.contentLayoutGuide.topAnchor),
            nganDanhSach.leadingAnchor.constraint(equalTo: cuonMenu.contentLayoutGuide.leadingAnchor),
            nganDanhSach.trailingAnchor.constraint(equalTo: cuonMenu.contentLayoutGuide.trailingAnchor),
            nganDanhSach.bottomAnchor.constraint(equalTo: cuonMenu.contentLayoutGuide.bottomAnchor, constant: -12),
            nganDanhSach.widthAnchor.constraint(equalTo: cuonMenu.frameLayoutGuide.widthAnchor)
        ])

        capNhatThongTinTaiKhoan()
        dungLaiDanhSachMenu()
    }

    func capNhatThongTinTaiKhoan() {
        let tenTK = DichVuDongBo.dungChung.tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines)
        if tenTK.isEmpty || tenTK.lowercased() == "duongnt" {
            nhanTenTaiKhoan.text = tenTK.isEmpty ? "VĂN ĐẠT" : tenTK.uppercased()
        } else {
            nhanTenTaiKhoan.text = tenTK.uppercased()
        }
        nhanHuyHieu.text = ""
        capNhatMenuChonSieuThiNhanh()
    }

    @objc func capNhatMenuChonSieuThiNhanh() {
        let dichVu = DichVuDongBo.dungChung
        let ds = dichVu.danhSachSieuThi
        let laSuper = dichVu.tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == DichVuDongBo.taiKhoanAdminGoc
        guard ds.count > 1 || (laSuper && !ds.isEmpty) else {
            nutChonSieuThiNhanh.isHidden = true
            return
        }
        nutChonSieuThiNhanh.isHidden = false
        let tenDangChon = dichVu.sieuThiDangChon?.nhanHienThiMenu ?? "Chọn siêu thị"
        nutChonSieuThiNhanh.setTitle("🏬 \(tenDangChon) ▾", for: .normal)
        let actions = ds.map { st in
            UIAction(
                title: st.nhanHienThiMenu,
                state: st.id == dichVu.sieuThiDangChonId ? .on : .off
            ) { [weak self] _ in
                DichVuDongBo.dungChung.chonSieuThi(id: st.id) { _ in
                    self?.capNhatMenuChonSieuThiNhanh()
                }
            }
        }
        nutChonSieuThiNhanh.menu = UIMenu(
            title: laSuper ? "Chuyển siêu thị / tài khoản đang xem" : "Chọn siêu thị",
            children: actions
        )
    }

    func capNhatTrangThai(mucChinh: MucMenuChinh, mucCon: MucConDoSo) {
        self.mucChinhDangChon = mucChinh
        self.mucConDangChon = mucCon
        capNhatThongTinTaiKhoan()
        dungLaiDanhSachMenu()
    }

    var coThongBaoTongKetMoi: Bool = false {
        didSet {
            if oldValue != coThongBaoTongKetMoi {
                dungLaiDanhSachMenu()
            }
        }
    }

    private func dungLaiDanhSachMenu() {
        nganDanhSach.arrangedSubviews.forEach {
            nganDanhSach.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        for muc in MucMenuChinh.allCases {
            if !DichVuDongBo.dungChung.coQuyenMoMuc(muc) { continue }
            let laMucDangChon = (muc == mucChinhDangChon)
            let dongChinh = taoDongMenuChinh(muc: muc, dangChon: laMucDangChon)
            nganDanhSach.addArrangedSubview(dongChinh)

            if muc.coMenuCon && dangMoMenuConDoSo {
                let khungMenuCon = UIStackView()
                khungMenuCon.axis = .vertical
                khungMenuCon.spacing = 4
                khungMenuCon.backgroundColor = BangMauBCTD.nenSidebarCon
                khungMenuCon.isLayoutMarginsRelativeArrangement = true
                khungMenuCon.layoutMargins = UIEdgeInsets(top: 4, left: 10, bottom: 6, right: 10)

                for mucCon in MucConDoSo.allCases {
                    let dangChonCon = (mucChinhDangChon == .doSoXemSo && mucConDangChon == mucCon)
                    let dongCon = taoDongMenuCon(mucCon: mucCon, dangChon: dangChonCon)
                    khungMenuCon.addArrangedSubview(dongCon)
                }
                nganDanhSach.addArrangedSubview(khungMenuCon)
            }
        }
    }

    private func taoDongMenuChinh(muc: MucMenuChinh, dangChon: Bool) -> UIView {
        let nut = UIControl()
        nut.tag = muc.rawValue
        nut.backgroundColor = dangChon ? BangMauBCTD.nenSidebarChon : .clear
        nut.translatesAutoresizingMaskIntoConstraints = false
        nut.addTarget(self, action: #selector(bamMucChinh(_:)), for: .touchUpInside)

        let vachTrai = UIView()
        vachTrai.backgroundColor = BangMauBCTD.xanhChuDao
        vachTrai.isHidden = !dangChon
        vachTrai.isUserInteractionEnabled = false
        vachTrai.translatesAutoresizingMaskIntoConstraints = false
        nut.addSubview(vachTrai)

        let cauHinhIcon = UIImage.SymbolConfiguration(pointSize: 16, weight: dangChon ? .bold : .semibold)
        let oIcon = UIImageView(image: UIImage(systemName: muc.bieuTuongSF, withConfiguration: cauHinhIcon))
        oIcon.tintColor = dangChon ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuPhu
        oIcon.contentMode = .scaleAspectFit
        oIcon.isUserInteractionEnabled = false
        oIcon.translatesAutoresizingMaskIntoConstraints = false
        nut.addSubview(oIcon)

        let nhanTieuDe = UILabel()
        nhanTieuDe.text = muc.tieuDe
        nhanTieuDe.font = .systemFont(ofSize: 15, weight: dangChon ? .bold : .semibold)
        nhanTieuDe.textColor = dangChon ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuChinh
        nhanTieuDe.numberOfLines = 0
        nhanTieuDe.lineBreakMode = .byWordWrapping
        nhanTieuDe.adjustsFontSizeToFitWidth = false
        nhanTieuDe.isUserInteractionEnabled = false
        nhanTieuDe.translatesAutoresizingMaskIntoConstraints = false
        nut.addSubview(nhanTieuDe)

        let nganPhai = UIStackView()
        nganPhai.axis = .horizontal
        nganPhai.spacing = 6
        nganPhai.alignment = .center
        nganPhai.isUserInteractionEnabled = false
        nganPhai.translatesAutoresizingMaskIntoConstraints = false
        nut.addSubview(nganPhai)

        if muc == .xuatFileBaoCao && coThongBaoTongKetMoi {
            let badge = UILabel()
            badge.text = "1"
            badge.font = .systemFont(ofSize: 11, weight: .heavy)
            badge.textColor = .white
            badge.backgroundColor = .systemRed
            badge.textAlignment = .center
            badge.layer.cornerRadius = 9.5
            badge.clipsToBounds = true
            badge.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                badge.widthAnchor.constraint(equalToConstant: 19),
                badge.heightAnchor.constraint(equalToConstant: 19)
            ])
            nganPhai.addArrangedSubview(badge)
        }

        if muc.coMenuCon {
            let tenMuiTen = dangMoMenuConDoSo ? "chevron.down" : "chevron.right"
            let cfgMuiTen = UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
            let iconMuiTen = UIImageView(image: UIImage(systemName: tenMuiTen, withConfiguration: cfgMuiTen))
            iconMuiTen.tintColor = dangChon ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuPhu
            nganPhai.addArrangedSubview(iconMuiTen)
        }

        nganPhai.setContentHuggingPriority(.required, for: .horizontal)
        nganPhai.setContentCompressionResistancePriority(.required, for: .horizontal)

        NSLayoutConstraint.activate([
            nut.heightAnchor.constraint(greaterThanOrEqualToConstant: 46),

            vachTrai.topAnchor.constraint(equalTo: nut.topAnchor),
            vachTrai.bottomAnchor.constraint(equalTo: nut.bottomAnchor),
            vachTrai.leadingAnchor.constraint(equalTo: nut.leadingAnchor),
            vachTrai.widthAnchor.constraint(equalToConstant: 4.5),

            oIcon.leadingAnchor.constraint(equalTo: nut.leadingAnchor, constant: 18),
            oIcon.centerYAnchor.constraint(equalTo: nut.centerYAnchor),
            oIcon.widthAnchor.constraint(equalToConstant: 22),
            oIcon.heightAnchor.constraint(equalToConstant: 22),

            nhanTieuDe.topAnchor.constraint(equalTo: nut.topAnchor, constant: 12),
            nhanTieuDe.bottomAnchor.constraint(equalTo: nut.bottomAnchor, constant: -12),
            nhanTieuDe.leadingAnchor.constraint(equalTo: oIcon.trailingAnchor, constant: 12),
            nhanTieuDe.trailingAnchor.constraint(lessThanOrEqualTo: nganPhai.leadingAnchor, constant: -8),

            nganPhai.trailingAnchor.constraint(equalTo: nut.trailingAnchor, constant: -14),
            nganPhai.centerYAnchor.constraint(equalTo: nut.centerYAnchor)
        ])

        return nut
    }

    private func taoDongMenuCon(mucCon: MucConDoSo, dangChon: Bool) -> UIView {
        let nut = UIControl()
        nut.tag = mucCon.rawValue
        nut.backgroundColor = dangChon ? BangMauBCTD.vangSang : BangMauBCTD.nenThe
        nut.layer.cornerRadius = 9
        nut.layer.borderWidth = 1
        nut.layer.borderColor = dangChon ? BangMauBCTD.vangChuDao.cgColor : BangMauBCTD.vienThe.cgColor
        nut.translatesAutoresizingMaskIntoConstraints = false
        nut.addTarget(self, action: #selector(bamMucCon(_:)), for: .touchUpInside)

        let cfgIcon = UIImage.SymbolConfiguration(pointSize: 13.5, weight: dangChon ? .bold : .semibold)
        let oIcon = UIImageView(image: UIImage(systemName: mucCon.bieuTuongSF, withConfiguration: cfgIcon))
        oIcon.tintColor = dangChon ? BangMauBCTD.chuChinh : BangMauBCTD.xanhChuDao
        oIcon.contentMode = .scaleAspectFit
        oIcon.isUserInteractionEnabled = false
        oIcon.translatesAutoresizingMaskIntoConstraints = false
        nut.addSubview(oIcon)

        let nhan = UILabel()
        nhan.text = mucCon.tieuDe
        nhan.font = .systemFont(ofSize: 14, weight: dangChon ? .bold : .semibold)
        nhan.textColor = BangMauBCTD.chuChinh
        nhan.numberOfLines = 0
        nhan.lineBreakMode = .byWordWrapping
        nhan.adjustsFontSizeToFitWidth = false
        nhan.isUserInteractionEnabled = false
        nhan.translatesAutoresizingMaskIntoConstraints = false
        nut.addSubview(nhan)

        NSLayoutConstraint.activate([
            nut.heightAnchor.constraint(greaterThanOrEqualToConstant: 38),

            oIcon.leadingAnchor.constraint(equalTo: nut.leadingAnchor, constant: 14),
            oIcon.centerYAnchor.constraint(equalTo: nut.centerYAnchor),
            oIcon.widthAnchor.constraint(equalToConstant: 18),
            oIcon.heightAnchor.constraint(equalToConstant: 18),

            nhan.topAnchor.constraint(equalTo: nut.topAnchor, constant: 9),
            nhan.bottomAnchor.constraint(equalTo: nut.bottomAnchor, constant: -9),
            nhan.leadingAnchor.constraint(equalTo: oIcon.trailingAnchor, constant: 10),
            nhan.trailingAnchor.constraint(equalTo: nut.trailingAnchor, constant: -10)
        ])

        return nut
    }

    @objc private func bamMucChinh(_ sender: UIControl) {
        guard let muc = MucMenuChinh(rawValue: sender.tag) else { return }
        if muc.coMenuCon {
            dangMoMenuConDoSo.toggle()
            dungLaiDanhSachMenu()
            return
        }
        mucChinhDangChon = muc
        dungLaiDanhSachMenu()
        khiChonMucChinh?(muc)
    }

    @objc private func bamMucCon(_ sender: UIControl) {
        guard let mucCon = MucConDoSo(rawValue: sender.tag) else { return }
        mucChinhDangChon = .doSoXemSo
        mucConDangChon = mucCon
        dungLaiDanhSachMenu()
        khiChonMucConDoSo?(mucCon)
    }

    @objc func capNhatNutTaiBanMoi() {
        let dv = DichVuDongBo.dungChung
        if dv.coBanCapNhatMoi, let ban = dv.banCapNhatMoiNhat {
            let nhan = ban.tag_name.isEmpty ? "v\(ban.app_version)" : ban.tag_name
            nutTaiBanMoiMenu.setTitle("🆕 Tải \(nhan)", for: .normal)
            nutTaiBanMoiMenu.setTitleColor(.white, for: .normal)
            nutTaiBanMoiMenu.backgroundColor = BangMauBCTD.xanhDatVach
            nutTaiBanMoiMenu.layer.borderColor = BangMauBCTD.xanhDatVach.cgColor
        } else {
            nutTaiBanMoiMenu.setTitle("🔄 Kiểm tra cập nhật", for: .normal)
            nutTaiBanMoiMenu.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
            nutTaiBanMoiMenu.backgroundColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.08)
            nutTaiBanMoiMenu.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.28).cgColor
        }
    }

    @objc private func bamTaiBanMoiMenu() {
        khiBamTaiBanMoi?()
    }

    @objc private func bamGopYMenu() {
        khiBamGopY?()
    }

    @objc private func bamDangXuatMenu() {
        khiBamDangXuat?()
    }
}

// MARK: - Màn Hình Chính Điều Phối Toàn Bộ Ứng Dụng
