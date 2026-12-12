import UIKit
import MapKit
import CoreLocation

final class HopChiTietCheckInPWAViewController: UIViewController {
    private let banGhi: BanGhiCheckInPWA
    private let ketQuaKiemTra: KetQuaKiemTraViTriCheckIn?
    private let khiXemTrenBanDo: ((BanGhiCheckInPWA) -> Void)?

    private let anhView = UIImageView()
    private let vongQuay = UIActivityIndicatorView(style: .medium)
    private let nhanTrangThaiAnh = UILabel()

    init(
        banGhi: BanGhiCheckInPWA,
        ketQuaKiemTra: KetQuaKiemTraViTriCheckIn? = nil,
        khiXemTrenBanDo: ((BanGhiCheckInPWA) -> Void)? = nil
    ) {
        self.banGhi = banGhi
        self.ketQuaKiemTra = ketQuaKiemTra
        self.khiXemTrenBanDo = khiXemTrenBanDo
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = "📸 Chi tiết Check-in"
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
        dungGiaoDien()
        taiAnhMinhChung()
    }

    private func dungGiaoDien() {
        let cuon = UIScrollView()
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(stack)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -28)
        ])

        // Khung ảnh minh chứng
        let khungAnh = UIView()
        khungAnh.backgroundColor = BangMauBCTD.nenThePhu
        khungAnh.layer.cornerRadius = 14
        khungAnh.layer.borderWidth = 1
        khungAnh.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungAnh.clipsToBounds = true
        khungAnh.heightAnchor.constraint(equalToConstant: 300).isActive = true

        anhView.contentMode = .scaleAspectFit
        anhView.backgroundColor = UIColor.black.withAlphaComponent(0.06)
        anhView.translatesAutoresizingMaskIntoConstraints = false
        khungAnh.addSubview(anhView)

        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        khungAnh.addSubview(vongQuay)

        nhanTrangThaiAnh.text = "Đang tải ảnh minh chứng từ Cloudflare R2..."
        nhanTrangThaiAnh.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTrangThaiAnh.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiAnh.textAlignment = .center
        nhanTrangThaiAnh.numberOfLines = 0
        nhanTrangThaiAnh.lineBreakMode = .byWordWrapping
        nhanTrangThaiAnh.adjustsFontSizeToFitWidth = false
        nhanTrangThaiAnh.translatesAutoresizingMaskIntoConstraints = false
        khungAnh.addSubview(nhanTrangThaiAnh)

        NSLayoutConstraint.activate([
            anhView.topAnchor.constraint(equalTo: khungAnh.topAnchor),
            anhView.leadingAnchor.constraint(equalTo: khungAnh.leadingAnchor),
            anhView.trailingAnchor.constraint(equalTo: khungAnh.trailingAnchor),
            anhView.bottomAnchor.constraint(equalTo: khungAnh.bottomAnchor),

            vongQuay.centerXAnchor.constraint(equalTo: khungAnh.centerXAnchor),
            vongQuay.centerYAnchor.constraint(equalTo: khungAnh.centerYAnchor, constant: -14),

            nhanTrangThaiAnh.topAnchor.constraint(equalTo: vongQuay.bottomAnchor, constant: 8),
            nhanTrangThaiAnh.leadingAnchor.constraint(equalTo: khungAnh.leadingAnchor, constant: 16),
            nhanTrangThaiAnh.trailingAnchor.constraint(equalTo: khungAnh.trailingAnchor, constant: -16)
        ])
        stack.addArrangedSubview(khungAnh)

        // Thẻ đối chiếu GPS đúng/sai tuyến
        if let kq = ketQuaKiemTra, kq.trangThai != .chuaCoDuLieu {
            let theKiemTra = UIView()
            theKiemTra.layer.cornerRadius = 12
            theKiemTra.layer.borderWidth = kq.laSaiViTri ? 1.6 : 1.2
            switch kq.trangThai {
            case .dungDiem:
                theKiemTra.backgroundColor = BangMauBCTD.xanhDatNenDong
                theKiemTra.layer.borderColor = BangMauBCTD.xanhDatVach.cgColor
            case .saiTuyenSangTuyenKhac:
                theKiemTra.backgroundColor = BangMauBCTD.doYeuNenDong
                theKiemTra.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
            case .lechNgoaiTuyen, .chonNhamTuyen:
                theKiemTra.backgroundColor = BangMauBCTD.vangKhaNenDong
                theKiemTra.layer.borderColor = BangMauBCTD.vangKhaVach.cgColor
            case .chuaCoDuLieu:
                theKiemTra.backgroundColor = BangMauBCTD.nenHeaderPhu
                theKiemTra.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            }

            let lbTT = UILabel()
            lbTT.text = kq.tieuDeTrangThai
            lbTT.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbTT.textColor = (kq.trangThai == .dungDiem)
                ? BangMauBCTD.xanhDatChu
                : (kq.laSaiSangTuyenKhac ? BangMauBCTD.doYeuChu : BangMauBCTD.vangKhaChu)
            lbTT.numberOfLines = 0
            lbTT.lineBreakMode = .byWordWrapping
            lbTT.adjustsFontSizeToFitWidth = false

            let lbMoTaKT = UILabel()
            lbMoTaKT.text = kq.moTaChiTiet
            lbMoTaKT.font = .systemFont(ofSize: 12.5, weight: .semibold)
            lbMoTaKT.textColor = BangMauBCTD.chuChinh
            lbMoTaKT.numberOfLines = 0
            lbMoTaKT.lineBreakMode = .byWordWrapping
            lbMoTaKT.adjustsFontSizeToFitWidth = false

            let stKT = UIStackView(arrangedSubviews: [lbTT, lbMoTaKT])
            stKT.axis = .vertical
            stKT.spacing = 5
            stKT.translatesAutoresizingMaskIntoConstraints = false
            theKiemTra.addSubview(stKT)
            NSLayoutConstraint.activate([
                stKT.topAnchor.constraint(equalTo: theKiemTra.topAnchor, constant: 11),
                stKT.leadingAnchor.constraint(equalTo: theKiemTra.leadingAnchor, constant: 12),
                stKT.trailingAnchor.constraint(equalTo: theKiemTra.trailingAnchor, constant: -12),
                stKT.bottomAnchor.constraint(equalTo: theKiemTra.bottomAnchor, constant: -11)
            ])
            stack.addArrangedSubview(theKiemTra)
        }

        // Thẻ thông tin nhân sự & vị trí
        let theInfo = UIView()
        theInfo.backgroundColor = BangMauBCTD.nenThe
        theInfo.layer.cornerRadius = 12
        theInfo.layer.borderWidth = 1
        theInfo.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let bieuTuongTen = (ketQuaKiemTra?.laSaiViTri == true) ? "🚨" : "✅"
        let lbTen = UILabel()
        lbTen.text = "\(bieuTuongTen) \(banGhi.hoTen) (\(banGhi.nhom)\(banGhi.boPhan.isEmpty ? "" : " • \(banGhi.boPhan)"))"
        lbTen.font = .systemFont(ofSize: 15, weight: .heavy)
        lbTen.textColor = (ketQuaKiemTra?.laSaiViTri == true) ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhChuDaoDam
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        lbTen.adjustsFontSizeToFitWidth = false

        var dong: [String] = [
            "🕒 Thời gian: \(banGhi.thoiGian)",
            "🛣️ Tuyến: \(banGhi.tuyen)",
            "📍 Địa điểm: \(banGhi.diaDiem)",
            "🛰️ Tọa độ GPS: \(banGhi.toaDo)"
        ]
        if !banGhi.ghiChu.isEmpty {
            dong.append("💬 Ghi chú: \(banGhi.ghiChu)")
        }
        let lbChiTiet = UILabel()
        lbChiTiet.text = dong.joined(separator: "\n")
        lbChiTiet.font = .systemFont(ofSize: 13, weight: .medium)
        lbChiTiet.textColor = BangMauBCTD.chuChinh
        lbChiTiet.numberOfLines = 0
        lbChiTiet.lineBreakMode = .byWordWrapping
        lbChiTiet.adjustsFontSizeToFitWidth = false

        let stInfo = UIStackView(arrangedSubviews: [lbTen, lbChiTiet])
        stInfo.axis = .vertical
        stInfo.spacing = 7
        stInfo.translatesAutoresizingMaskIntoConstraints = false
        theInfo.addSubview(stInfo)
        NSLayoutConstraint.activate([
            stInfo.topAnchor.constraint(equalTo: theInfo.topAnchor, constant: 12),
            stInfo.leadingAnchor.constraint(equalTo: theInfo.leadingAnchor, constant: 12),
            stInfo.trailingAnchor.constraint(equalTo: theInfo.trailingAnchor, constant: -12),
            stInfo.bottomAnchor.constraint(equalTo: theInfo.bottomAnchor, constant: -12)
        ])
        stack.addArrangedSubview(theInfo)

        // Các nút hành động
        if khiXemTrenBanDo != nil && banGhi.toaDoHopLe != nil {
            let nutBanDo = UIButton(type: .system)
            nutBanDo.setTitle("📍 Xem vị trí check-in trên bản đồ app", for: .normal)
            nutBanDo.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
            nutBanDo.setTitleColor(.white, for: .normal)
            nutBanDo.backgroundColor = BangMauBCTD.xanhLaDam
            nutBanDo.layer.cornerRadius = 11
            nutBanDo.contentEdgeInsets = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
            nutBanDo.addTarget(self, action: #selector(bamXemTrenBanDo), for: .touchUpInside)
            stack.addArrangedSubview(nutBanDo)
        }

        let hangLink = UIStackView()
        hangLink.axis = .horizontal
        hangLink.spacing = 8
        hangLink.distribution = .fillEqually

        let nutMaps = UIButton(type: .system)
        nutMaps.setTitle("🗺️ Mở Google Maps", for: .normal)
        nutMaps.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutMaps.setTitleColor(.white, for: .normal)
        nutMaps.backgroundColor = BangMauBCTD.xanhChuDao
        nutMaps.layer.cornerRadius = 10
        nutMaps.contentEdgeInsets = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        nutMaps.addTarget(self, action: #selector(bamMoGoogleMaps), for: .touchUpInside)

        let nutAnhGoc = UIButton(type: .system)
        nutAnhGoc.setTitle("🖼️ Mở ảnh gốc", for: .normal)
        nutAnhGoc.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutAnhGoc.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutAnhGoc.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutAnhGoc.layer.cornerRadius = 10
        nutAnhGoc.layer.borderWidth = 1
        nutAnhGoc.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutAnhGoc.contentEdgeInsets = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        nutAnhGoc.addTarget(self, action: #selector(bamMoDrive), for: .touchUpInside)

        hangLink.addArrangedSubview(nutMaps)
        hangLink.addArrangedSubview(nutAnhGoc)
        stack.addArrangedSubview(hangLink)
    }

    private func taiAnhMinhChung() {
        vongQuay.startAnimating()
        BoTaiAnhCheckInPWA.dungChung.taiAnh(cho: banGhi) { [weak self] img in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            if let img {
                self.anhView.image = img
                self.nhanTrangThaiAnh.isHidden = true
            } else {
                self.nhanTrangThaiAnh.text = "Không tải trực tiếp được ảnh thu nhỏ. Hãy bấm “🖼️ Mở ảnh gốc” bên dưới."
                self.nhanTrangThaiAnh.isHidden = false
            }
        }
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamXemTrenBanDo() {
        let cb = khiXemTrenBanDo
        let bg = banGhi
        dismiss(animated: true) {
            cb?(bg)
        }
    }

    @objc private func bamMoGoogleMaps() {
        if let url = URL(string: banGhi.linkMaps), !banGhi.linkMaps.isEmpty {
            UIApplication.shared.open(url)
        } else if let c = banGhi.toaDoHopLe, let url = URL(string: "https://www.google.com/maps?q=\(c.latitude),\(c.longitude)") {
            UIApplication.shared.open(url)
        }
    }

    @objc private func bamMoDrive() {
        let str = !banGhi.linkDrive.isEmpty ? banGhi.linkDrive : banGhi.linkAnh
        if let url = URL(string: str) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - 6. Bảng Quản Lý Kiểm Soát Hoàn Thành / Chưa Hoàn Thành & Ảnh Check-in PWA

final class HopQuanLyCheckInPWAViewController: UIViewController {
    private var keHoach: KeHoachMaTranTuan?
    private var dsCheckIn: [BanGhiCheckInPWA]
    private let nguongKiemSoatMet: Double
    private let khiCapNhatCheckIn: ([BanGhiCheckInPWA]) -> Void
    private let khiXemTrenBanDo: (BanGhiCheckInPWA) -> Void

    private let khungTomTat = UIView()
    private let nhanTomTat = UILabel()
    private let chonTab = UISegmentedControl(items: ["Tất cả", "✅ Đúng", "🚨 Sai điểm", "⏳ Chưa", "📸 PWA"])
    private let cuon = UIScrollView()
    private let ngan = UIStackView()
    private let vongQuay = UIActivityIndicatorView(style: .medium)

    init(
        keHoach: KeHoachMaTranTuan?,
        dsCheckIn: [BanGhiCheckInPWA],
        nguongKiemSoatMet: Double = BoKiemTraViTriPhatToRoi.nguongMacDinhMet,
        khiCapNhatCheckIn: @escaping ([BanGhiCheckInPWA]) -> Void,
        khiXemTrenBanDo: @escaping (BanGhiCheckInPWA) -> Void
    ) {
        self.keHoach = keHoach
        self.dsCheckIn = dsCheckIn
        self.nguongKiemSoatMet = nguongKiemSoatMet
        self.khiCapNhatCheckIn = khiCapNhatCheckIn
        self.khiXemTrenBanDo = khiXemTrenBanDo
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = "🛡️ Quản lý Check-in PWA"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "🔄 Đồng bộ", style: .plain, target: self, action: #selector(bamDongBo))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
        dungGiaoDien()
        capNhatDanhSach()
        bamDongBo()
    }

    private func dungGiaoDien() {
        nhanTomTat.font = .systemFont(ofSize: 12.5, weight: .bold)
        nhanTomTat.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTomTat.backgroundColor = .clear
        nhanTomTat.numberOfLines = 0
        nhanTomTat.lineBreakMode = .byWordWrapping
        nhanTomTat.adjustsFontSizeToFitWidth = false
        nhanTomTat.translatesAutoresizingMaskIntoConstraints = false

        khungTomTat.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungTomTat.layer.cornerRadius = 10
        khungTomTat.layer.borderWidth = 1.2
        khungTomTat.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        khungTomTat.translatesAutoresizingMaskIntoConstraints = false
        khungTomTat.addSubview(nhanTomTat)
        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.hidesWhenStopped = true
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        khungTomTat.addSubview(vongQuay)
        view.addSubview(khungTomTat)

        chonTab.selectedSegmentIndex = (keHoach == nil) ? 4 : 0
        chonTab.apportionsSegmentWidthsByContent = true
        chonTab.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11, weight: .bold)], for: .normal)
        chonTab.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11, weight: .heavy)], for: .selected)
        chonTab.addTarget(self, action: #selector(doiTab), for: .valueChanged)
        chonTab.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(chonTab)

        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        ngan.axis = .vertical
        ngan.spacing = 9
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            khungTomTat.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            khungTomTat.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungTomTat.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            nhanTomTat.topAnchor.constraint(equalTo: khungTomTat.topAnchor, constant: 9),
            nhanTomTat.leadingAnchor.constraint(equalTo: khungTomTat.leadingAnchor, constant: 10),
            nhanTomTat.trailingAnchor.constraint(equalTo: vongQuay.leadingAnchor, constant: -6),
            nhanTomTat.bottomAnchor.constraint(equalTo: khungTomTat.bottomAnchor, constant: -9),

            vongQuay.centerYAnchor.constraint(equalTo: khungTomTat.centerYAnchor),
            vongQuay.trailingAnchor.constraint(equalTo: khungTomTat.trailingAnchor, constant: -10),

            chonTab.topAnchor.constraint(equalTo: khungTomTat.bottomAnchor, constant: 10),
            chonTab.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            chonTab.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            cuon.topAnchor.constraint(equalTo: chonTab.bottomAnchor, constant: 10),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 2),
            ngan.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            ngan.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func doiTab() {
        capNhatDanhSach()
    }

    @objc private func bamDongBo() {
        vongQuay.startAnimating()
        BoDongBoCheckInPWA.dungChung.taiDanhSachCheckIn { [weak self] res in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch res {
            case .success(let ds):
                self.dsCheckIn = ds
                self.khiCapNhatCheckIn(ds)
                self.capNhatDanhSach()
            case .failure(let loi):
                self.nhanTomTat.text = "⚠️ Lỗi đồng bộ DMX275: \(loi.localizedDescription)"
            }
        }
    }

    private func capNhatDanhSach() {
        ngan.arrangedSubviews.forEach {
            ngan.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let cacO = keHoach?.cacO ?? []
        let ketQuaTheoBuoi: [(o: OMaTranPhatToRoi, ds: [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)])] = cacO.map { o in
            let ds = BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(
                o: o,
                keHoach: keHoach,
                trong: dsCheckIn,
                nguongMet: nguongKiemSoatMet
            )
            return (o, ds)
        }

        let dsSaiToanBo = BoKiemTraViTriPhatToRoi.locCacCheckInSaiDiem(
            trong: dsCheckIn,
            keHoach: keHoach,
            nguongMet: nguongKiemSoatMet
        )
        let soSai = dsSaiToanBo.count
        let soHoanThanhDung = ketQuaTheoBuoi.filter { item in
            let coDung = item.ds.contains { !$0.ketQua.laSaiViTri }
            return item.o.daPhat || coDung
        }.count
        let soChua = max(0, cacO.count - soHoanThanhDung)
        let tgCuoi = KhoCheckInPWADongBo.dungChung.lanDongBoCuoi

        chonTab.setTitle(soSai > 0 ? "🚨 Sai (\(soSai))" : "🚨 Sai điểm", forSegmentAt: 2)

        if soSai > 0 {
            nhanTomTat.text = "✅ Đúng tuyến: \(soHoanThanhDung)/\(cacO.count) buổi • ⏳ Chưa xong: \(soChua)\n🚨 Phát hiện \(soSai) lượt sai tuyến/lệch điểm • 📸 Tổng PWA: \(dsCheckIn.count)\(tgCuoi.isEmpty ? "" : " • \(tgCuoi)")"
            nhanTomTat.textColor = BangMauBCTD.doYeuChu
            khungTomTat.backgroundColor = BangMauBCTD.doYeuNenDong
            khungTomTat.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
        } else {
            nhanTomTat.text = "✅ Hoàn thành: \(soHoanThanhDung)/\(cacO.count) buổi • ⏳ Chưa hoàn thành: \(soChua) buổi\n🟢 0 lượt sai điểm • 📸 Ảnh PWA (R2): \(dsCheckIn.count)\(tgCuoi.isEmpty ? "" : " • \(tgCuoi)")"
            nhanTomTat.textColor = BangMauBCTD.xanhChuDaoDam
            khungTomTat.backgroundColor = BangMauBCTD.nenHeaderPhu
            khungTomTat.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        }

        // Tab 2: Danh sách toàn bộ lượt check-in phát sai tuyến / lệch điểm
        if chonTab.selectedSegmentIndex == 2 {
            if dsSaiToanBo.isEmpty {
                ngan.addArrangedSubview(taoNhanTrong("🟢 Tuyệt vời! Không có lượt check-in nào bị phát sai tuyến hoặc lệch điểm (ngưỡng \(Int(nguongKiemSoatMet))m)."))
                return
            }
            for item in dsSaiToanBo {
                ngan.addArrangedSubview(taoTheCheckInPWA(item.banGhi, ketQua: item.ketQua))
            }
            return
        }

        // Tab 4: Tất cả ảnh PWA kèm phân tích GPS
        if chonTab.selectedSegmentIndex == 4 {
            if dsCheckIn.isEmpty {
                ngan.addArrangedSubview(taoNhanTrong("Chưa có lượt check-in nào từ cổng DMX275."))
                return
            }
            for bc in dsCheckIn {
                let kq = BoKiemTraViTriPhatToRoi.phanTich(banGhi: bc, trong: keHoach, nguongMet: nguongKiemSoatMet)
                ngan.addArrangedSubview(taoTheCheckInPWA(bc, ketQua: kq))
            }
            return
        }

        if cacO.isEmpty {
            ngan.addArrangedSubview(taoNhanTrong("Chưa có Ma trận tuần. Bấm sang mục “📸 PWA” để xem các ảnh nhân viên đã nộp."))
            return
        }

        var daThem = 0
        for item in ketQuaTheoBuoi {
            let coDung = item.ds.contains { !$0.ketQua.laSaiViTri }
            let coSai = item.ds.contains { $0.ketQua.laSaiViTri }
            let hoanThanh = item.o.daPhat || coDung
            if chonTab.selectedSegmentIndex == 1 && !hoanThanh { continue }
            if chonTab.selectedSegmentIndex == 3 && hoanThanh { continue }
            daThem += 1
            ngan.addArrangedSubview(taoTheTrangThaiBuoi(o: item.o, checkIns: item.ds, hoanThanh: hoanThanh, coSaiDiem: coSai))
        }

        if daThem == 0 {
            ngan.addArrangedSubview(taoNhanTrong("Không có buổi nào thuộc bộ lọc này."))
        }
    }

    private func taoNhanTrong(_ text: String) -> UILabel {
        let lb = UILabel()
        lb.text = text
        lb.font = .systemFont(ofSize: 13, weight: .medium)
        lb.textColor = BangMauBCTD.chuMo
        lb.textAlignment = .center
        lb.numberOfLines = 0
        lb.lineBreakMode = .byWordWrapping
        lb.adjustsFontSizeToFitWidth = false
        return lb
    }

    private func taoTheTrangThaiBuoi(
        o: OMaTranPhatToRoi,
        checkIns: [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)],
        hoanThanh: Bool,
        coSaiDiem: Bool
    ) -> UIView {
        let the = UIView()
        if coSaiDiem {
            the.backgroundColor = BangMauBCTD.doYeuNenDong
            the.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
            the.layer.borderWidth = 1.5
        } else {
            the.backgroundColor = hoanThanh ? BangMauBCTD.xanhDatNenDong : BangMauBCTD.nenThe
            the.layer.borderColor = (hoanThanh ? BangMauBCTD.xanhLaDam.withAlphaComponent(0.5) : BangMauBCTD.vienThe).cgColor
            the.layer.borderWidth = 1.1
        }
        the.layer.cornerRadius = 11

        let thu = (o.thuIndex >= 0 && o.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[o.thuIndex] : "Thứ"
        let bieuTuong = coSaiDiem ? "🚨" : (hoanThanh ? "✅" : "⏳")
        let lbTieuDe = UILabel()
        lbTieuDe.text = "\(bieuTuong) \(thu) • \(o.buoi) — \(o.tenTuyen)\(coSaiDiem ? " (CÓ SAI ĐIỂM)" : "")"
        lbTieuDe.font = .systemFont(ofSize: 13, weight: .heavy)
        lbTieuDe.textColor = coSaiDiem ? BangMauBCTD.doYeuChu : (hoanThanh ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu)
        lbTieuDe.numberOfLines = 0
        lbTieuDe.lineBreakMode = .byWordWrapping
        lbTieuDe.adjustsFontSizeToFitWidth = false

        var nsList: [String] = []
        if !o.danhSachPG.isEmpty { nsList.append("PG: \(o.danhSachPG.joined(separator: ", "))") }
        if !o.danhSachNV.isEmpty { nsList.append("NV: \(o.danhSachNV.joined(separator: ", "))") }
        let lbNS = UILabel()
        lbNS.text = nsList.isEmpty ? "Chưa phân nhân sự" : nsList.joined(separator: "\n")
        lbNS.font = .systemFont(ofSize: 12, weight: .semibold)
        lbNS.textColor = BangMauBCTD.chuChinh
        lbNS.numberOfLines = 0
        lbNS.lineBreakMode = .byWordWrapping
        lbNS.adjustsFontSizeToFitWidth = false

        var views: [UIView] = [lbTieuDe, lbNS]
        if checkIns.isEmpty {
            let lbTT = UILabel()
            lbTT.text = hoanThanh ? "Đã đánh dấu hoàn thành thủ công (chưa có ảnh từ PWA)." : "Chưa có nhân viên/PG nào check-in trên PWA."
            lbTT.font = .systemFont(ofSize: 11.5, weight: .medium)
            lbTT.textColor = BangMauBCTD.chuPhu
            lbTT.numberOfLines = 0
            lbTT.lineBreakMode = .byWordWrapping
            lbTT.adjustsFontSizeToFitWidth = false
            views.append(lbTT)
        } else {
            for item in checkIns {
                views.append(taoTheCheckInPWA(item.banGhi, ketQua: item.ketQua))
            }
        }

        let st = UIStackView(arrangedSubviews: views)
        st.axis = .vertical
        st.spacing = 6
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 10),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 10),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])
        return the
    }

    private func taoTheCheckInPWA(_ bc: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn? = nil) -> UIView {
        let kq = ketQua ?? BoKiemTraViTriPhatToRoi.phanTich(banGhi: bc, trong: keHoach, nguongMet: nguongKiemSoatMet)
        let laSai = kq.laSaiViTri

        let the = UIControl()
        the.backgroundColor = laSai ? BangMauBCTD.doYeuNenDong : BangMauBCTD.nenThe
        the.layer.cornerRadius = 10
        the.layer.borderWidth = laSai ? 1.5 : 1
        the.layer.borderColor = (laSai ? BangMauBCTD.doYeuVach : BangMauBCTD.vienXanhNhat).cgColor

        let thumb = UIImageView()
        thumb.backgroundColor = BangMauBCTD.nenThePhu
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 8
        thumb.translatesAutoresizingMaskIntoConstraints = false
        thumb.widthAnchor.constraint(equalToConstant: 66).isActive = true
        thumb.heightAnchor.constraint(equalToConstant: 66).isActive = true
        BoTaiAnhCheckInPWA.dungChung.taiAnh(cho: bc) { img in
            thumb.image = img ?? UIImage(systemName: "photo")
        }

        let lbTen = UILabel()
        lbTen.text = "\(laSai ? "🚨" : "✅") \(bc.hoTen) (\(bc.nhom)) • \(bc.tuyen)"
        lbTen.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbTen.textColor = laSai ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhChuDaoDam
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        lbTen.adjustsFontSizeToFitWidth = false

        var cotViews: [UIView] = [lbTen]

        if kq.trangThai != .chuaCoDuLieu {
            let lbKiemTra = UILabel()
            lbKiemTra.text = kq.tieuDeTrangThai
            lbKiemTra.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbKiemTra.textColor = (kq.trangThai == .dungDiem)
                ? BangMauBCTD.xanhDatChu
                : (kq.laSaiSangTuyenKhac ? BangMauBCTD.doYeuChu : BangMauBCTD.vangKhaChu)
            lbKiemTra.numberOfLines = 0
            lbKiemTra.lineBreakMode = .byWordWrapping
            lbKiemTra.adjustsFontSizeToFitWidth = false
            cotViews.append(lbKiemTra)
        }

        let lbChiTiet = UILabel()
        lbChiTiet.text = "🕒 \(bc.thoiGian)\n📍 \(bc.diaDiem)\(bc.ghiChu.isEmpty ? "" : "\n💬 \(bc.ghiChu)")"
        lbChiTiet.font = .systemFont(ofSize: 11.5, weight: .medium)
        lbChiTiet.textColor = BangMauBCTD.chuPhu
        lbChiTiet.numberOfLines = 0
        lbChiTiet.lineBreakMode = .byWordWrapping
        lbChiTiet.adjustsFontSizeToFitWidth = false
        cotViews.append(lbChiTiet)

        let nutXemAnh = UIButton(type: .system)
        nutXemAnh.setTitle("🖼️ Xem ảnh & vị trí", for: .normal)
        nutXemAnh.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutXemAnh.setTitleColor(.white, for: .normal)
        nutXemAnh.backgroundColor = laSai ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.xanhChuDao
        nutXemAnh.layer.cornerRadius = 7
        nutXemAnh.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutXemAnh.addAction(UIAction { [weak self] _ in
            self?.moChiTiet(bc, ketQua: kq)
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
            guard let self else { return }
            let cb = self.khiXemTrenBanDo
            self.dismiss(animated: true) { cb(bc) }
        }, for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutXemAnh, nutBanDo])
        hangNut.axis = .horizontal
        hangNut.spacing = 6
        cotViews.append(hangNut)

        let cotChu = UIStackView(arrangedSubviews: cotViews)
        cotChu.axis = .vertical
        cotChu.spacing = 4

        let hang = UIStackView(arrangedSubviews: [thumb, cotChu])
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
            self?.moChiTiet(bc, ketQua: kq)
        }, for: .touchUpInside)

        return the
    }

    private func moChiTiet(_ bc: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn? = nil) {
        let kq = ketQua ?? BoKiemTraViTriPhatToRoi.phanTich(banGhi: bc, trong: keHoach, nguongMet: nguongKiemSoatMet)
        let vc = HopChiTietCheckInPWAViewController(banGhi: bc, ketQuaKiemTra: kq) { [weak self] bg in
            guard let self else { return }
            let cb = self.khiXemTrenBanDo
            self.dismiss(animated: true) { cb(bg) }
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }
}

// MARK: - 7. Hộp Quản Lý & Duyệt Bản Nháp Phân Tuyến Phát Tờ Rơi (1 Người Duy Nhất Chốt Tuyến)

final class HopBanNhapTuyenToRoiViewController: UIViewController {
    private var dsBanNhap: [DichVuDongBo.BanNhapTuyenToRoiDMX] = []
    private var duocChotTuyen: Bool = DichVuDongBo.dungChung.choChotTuyenToRoi
    private var nguoiChotTuyen: String = DichVuDongBo.taiKhoanAdminGoc

    private let khiXemThuBanNhap: (DichVuDongBo.BanNhapTuyenToRoiDMX, KeHoachMaTranTuan) -> Void
    private let khiDuyetThanhCong: (DichVuDongBo.BanNhapTuyenToRoiDMX, KeHoachMaTranTuan?) -> Void

    private let nhanTomTat = UILabel()
    private let vongQuay = UIActivityIndicatorView(style: .medium)
    private let cuon = UIScrollView()
    private let ngan = UIStackView()

    init(
        khiXemThuBanNhap: @escaping (DichVuDongBo.BanNhapTuyenToRoiDMX, KeHoachMaTranTuan) -> Void,
        khiDuyetThanhCong: @escaping (DichVuDongBo.BanNhapTuyenToRoiDMX, KeHoachMaTranTuan?) -> Void
    ) {
        self.khiXemThuBanNhap = khiXemThuBanNhap
        self.khiDuyetThanhCong = khiDuyetThanhCong
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = duocChotTuyen ? "📥 Bản nháp chờ duyệt" : "📋 Bản nháp đã gửi"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "🔄 Tải lại", style: .plain, target: self, action: #selector(taiDanhSach))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
        dungGiaoDien()
        taiDanhSach()
    }

    private func dungGiaoDien() {
        let khungDau = UIView()
        khungDau.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungDau.layer.cornerRadius = 11
        khungDau.layer.borderWidth = 1
        khungDau.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        khungDau.translatesAutoresizingMaskIntoConstraints = false

        nhanTomTat.font = .systemFont(ofSize: 12.5, weight: .bold)
        nhanTomTat.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTomTat.numberOfLines = 0
        nhanTomTat.lineBreakMode = .byWordWrapping
        nhanTomTat.text = "Đang tải danh sách bản nháp..."
        nhanTomTat.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(nhanTomTat)

        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.hidesWhenStopped = true
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(vongQuay)
        view.addSubview(khungDau)

        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        ngan.axis = .vertical
        ngan.spacing = 10
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            khungDau.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            khungDau.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungDau.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            nhanTomTat.topAnchor.constraint(equalTo: khungDau.topAnchor, constant: 10),
            nhanTomTat.leadingAnchor.constraint(equalTo: khungDau.leadingAnchor, constant: 11),
            nhanTomTat.trailingAnchor.constraint(equalTo: vongQuay.leadingAnchor, constant: -6),
            nhanTomTat.bottomAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: -10),

            vongQuay.centerYAnchor.constraint(equalTo: khungDau.centerYAnchor),
            vongQuay.trailingAnchor.constraint(equalTo: khungDau.trailingAnchor, constant: -10),

            cuon.topAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: 10),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 2),
            ngan.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            ngan.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func taiDanhSach() {
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.taiDanhSachBanNhapToRoi { [weak self] res in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch res {
            case .success(let ph):
                self.dsBanNhap = ph.drafts
                if let q = ph.choChotTuyenToRoi {
                    self.duocChotTuyen = q
                    DichVuDongBo.dungChung.capNhatQuyenChotTuyenTuServer(q)
                }
                if let ten = ph.nguoiChotTuyen, !ten.isEmpty {
                    self.nguoiChotTuyen = ten
                }
                self.title = self.duocChotTuyen ? "📥 Bản nháp chờ duyệt" : "📋 Bản nháp đã gửi"
                self.capNhatDanhSach()
            case .failure(let loi):
                self.nhanTomTat.text = "⚠️ Không tải được bản nháp: \(loi.localizedDescription)"
            }
        }
    }

    private func capNhatDanhSach() {
        ngan.arrangedSubviews.forEach {
            ngan.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let soCho = dsBanNhap.filter { $0.trangThai == "pending" }.count
        if duocChotTuyen {
            nhanTomTat.text = "👑 Bạn giữ quyền Chốt tuyến duy nhất.\n📥 Có \(soCho) bản nháp chờ duyệt (tổng \(dsBanNhap.count) bản đã lưu)."
        } else {
            nhanTomTat.text = "📝 Bạn đang ở chế độ tạo Bản nháp (Người chốt chính thức: \(nguoiChotTuyen)).\nĐã gửi \(dsBanNhap.count) bản nháp (\(soCho) đang chờ duyệt)."
        }

        if dsBanNhap.isEmpty {
            let lb = UILabel()
            lb.text = duocChotTuyen
                ? "Chưa có bản nháp phân tuyến nào được gửi lên."
                : "Bạn chưa gửi bản nháp nào. Hãy chia tuyến xong rồi bấm “📝 Gửi bản nháp”."
            lb.font = .systemFont(ofSize: 13, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            ngan.addArrangedSubview(lb)
            return
        }

        for item in dsBanNhap {
            ngan.addArrangedSubview(taoTheBanNhap(item))
        }
    }

    private func taoTheBanNhap(_ item: DichVuDongBo.BanNhapTuyenToRoiDMX) -> UIView {
        let daDuyet = (item.trangThai == "approved")
        let the = UIView()
        the.backgroundColor = daDuyet ? BangMauBCTD.xanhDatNenDong : BangMauBCTD.nenThe
        the.layer.cornerRadius = 12
        the.layer.borderWidth = 1.2
        the.layer.borderColor = (daDuyet ? BangMauBCTD.xanhDatVach.withAlphaComponent(0.55) : BangMauBCTD.vangChuDao).cgColor

        let lbTieuDe = UILabel()
        lbTieuDe.text = "\(daDuyet ? "✅" : "⏳") \(item.tieuDe)"
        lbTieuDe.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbTieuDe.textColor = daDuyet ? BangMauBCTD.xanhDatChu : BangMauBCTD.chuTieuDe
        lbTieuDe.numberOfLines = 0

        let trangThaiStr = daDuyet
            ? "Đã duyệt & áp dụng bởi \(item.duyetBoi.isEmpty ? nguoiChotTuyen : item.duyetBoi)"
            : "Đang chờ \(nguoiChotTuyen) xem xét"
        var dongInfo = [
            "👤 Người gửi: \(item.nguoiGuiTen)  •  🕒 \(item.ngayTao)",
            "🛣️ \(item.soTuyen) tuyến  •  📅 \(item.soBuoi) buổi phân công",
            "📌 Trạng thái: \(trangThaiStr)"
        ]
        if !item.ghiChu.isEmpty {
            dongInfo.append("💬 Ghi chú: \(item.ghiChu)")
        }

        let lbInfo = UILabel()
        lbInfo.text = dongInfo.joined(separator: "\n")
        lbInfo.font = .systemFont(ofSize: 12, weight: .semibold)
        lbInfo.textColor = BangMauBCTD.chuPhu
        lbInfo.numberOfLines = 0

        let khGiaiMa = BoDongBoCheckInPWA.giaiMaKeHoachTuPayloadJson(item.payloadJson)

        let hangNut = UIStackView()
        hangNut.axis = .horizontal
        hangNut.spacing = 6
        hangNut.distribution = .fillEqually

        if let kh = khGiaiMa {
            let nutXem = UIButton(type: .system)
            nutXem.setTitle("👁️ Xem bản đồ", for: .normal)
            nutXem.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nutXem.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutXem.backgroundColor = BangMauBCTD.nenHeaderPhu
            nutXem.layer.cornerRadius = 8
            nutXem.layer.borderWidth = 1
            nutXem.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            nutXem.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            nutXem.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                let cb = self.khiXemThuBanNhap
                self.dismiss(animated: true) { cb(item, kh) }
            }, for: .touchUpInside)
            hangNut.addArrangedSubview(nutXem)
        }

        if duocChotTuyen {
            let nutDuyet = UIButton(type: .system)
            nutDuyet.setTitle(daDuyet ? "🔁 Áp dụng lại" : "✅ Duyệt & Áp dụng", for: .normal)
            nutDuyet.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
            nutDuyet.setTitleColor(.white, for: .normal)
            nutDuyet.backgroundColor = BangMauBCTD.xanhLaDam
            nutDuyet.layer.cornerRadius = 8
            nutDuyet.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            nutDuyet.addAction(UIAction { [weak self] _ in
                self?.xacNhanDuyet(item, keHoach: khGiaiMa)
            }, for: .touchUpInside)
            hangNut.addArrangedSubview(nutDuyet)
        }

        let nutXoa = UIButton(type: .system)
        nutXoa.setTitle("🗑️ Xóa", for: .normal)
        nutXoa.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutXoa.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutXoa.backgroundColor = BangMauBCTD.doYeuPill
        nutXoa.layer.cornerRadius = 8
        nutXoa.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
        nutXoa.addAction(UIAction { [weak self] _ in
            self?.xacNhanXoa(item)
        }, for: .touchUpInside)
        hangNut.addArrangedSubview(nutXoa)

        let st = UIStackView(arrangedSubviews: [lbTieuDe, lbInfo, hangNut])
        st.axis = .vertical
        st.spacing = 7
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)

        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 10),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -11),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])
        return the
    }

    private func xacNhanDuyet(_ item: DichVuDongBo.BanNhapTuyenToRoiDMX, keHoach: KeHoachMaTranTuan?) {
        hienHopXacNhanDMX(
            tieuDe: "✅ Duyệt & Áp dụng chính thức?",
            noiDung: "Bản nháp “\(item.tieuDe)” (\(item.soTuyen) tuyến • do \(item.nguoiGuiTen) gửi) sẽ được đẩy lên web DMX275 làm tuyến chính thức cho toàn bộ PG/NV.",
            nutXacNhan: "Duyệt & Phát hành"
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.duyetBanNhapToRoi(draftId: item.id) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success:
                    let cb = self.khiDuyetThanhCong
                    self.dismiss(animated: true) { cb(item, keHoach) }
                case .failure(let loi):
                    self.hienHopThongBaoDMX(tieuDe: "Chưa duyệt được", noiDung: loi.localizedDescription, nutDong: "Đóng")
                }
            }
        }
    }

    private func xacNhanXoa(_ item: DichVuDongBo.BanNhapTuyenToRoiDMX) {
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa bản nháp?",
            noiDung: "Xóa bản nháp “\(item.tieuDe)” khỏi danh sách lưu?",
            nutXacNhan: "Xóa",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaBanNhapToRoi(draftId: item.id) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success:
                    self.taiDanhSach()
                case .failure(let loi):
                    self.hienHopThongBaoDMX(tieuDe: "Không xóa được", noiDung: loi.localizedDescription, nutDong: "Đóng")
                }
            }
        }
    }
}

// MARK: - 8. Hộp Quản Lý Bộ PG Riêng & Tài Khoản Web Vệ Tinh (Theo Từng Tài Khoản App)
