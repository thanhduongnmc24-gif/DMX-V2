import UIKit
import PhotosUI
import UniformTypeIdentifiers

// MARK: - 1. Màn hình Chi tiết Ngành hàng -> Xếp hạng nhân viên, Nhập ảnh thực hiện NV, Chia Target & Xuất ảnh

final class ManHinhChiTietNganhHang: UIViewController, UITableViewDataSource, UITableViewDelegate, PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    private var dong: DongThiDua
    private let ngay: Date
    private let cheDo: LoaiCheDoDoanhThu
    private var danhSachXepHang: [DongXepHangNhanVienNganh] = []

    var khiCapNhatDuLieu: (() -> Void)?
    var khiYeuCauSuaDong: ((DongThiDua) -> Void)?

    private let nhanPhuDe = UILabel()
    private let nhanThongTinTarget = UILabel()
    private let bang = UITableView(frame: .zero, style: .plain)
    private let khungTongCong = UIView()
    private let nhanTongCongTrai = UILabel()
    private let nhanTongCongPhai = UILabel()
    private let khungTrong = UIView()
    private let lopPhuTai = UIView()
    private let nhanTienTrinh = UILabel()
    private let vongQuay = UIActivityIndicatorView(style: .large)

    init(dong: DongThiDua, ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) {
        self.dong = dong
        self.ngay = ngay
        self.cheDo = cheDo
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func capNhatTieuDeThanhDieuHuong(_ chu: String) {
        title = chu
        let nhan = UILabel()
        nhan.text = chu
        nhan.font = .systemFont(ofSize: 13.5, weight: .bold)
        nhan.textColor = .label
        nhan.textAlignment = .center
        nhan.numberOfLines = 0
        nhan.lineBreakMode = .byWordWrapping
        nhan.adjustsFontSizeToFitWidth = false
        navigationItem.titleView = nhan
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        capNhatTieuDeThanhDieuHuong("\(dong.tenNganhHang) (\(cheDo.tieuDe))")
        view.backgroundColor = .systemGroupedBackground

        let nutSua = UIBarButtonItem(
            image: UIImage(systemName: "pencil.circle"),
            style: .plain,
            target: self,
            action: #selector(bamSuaNganhHang)
        )
        let nutXuatAnh = UIBarButtonItem(
            image: UIImage(systemName: "photo.on.rectangle.angled"),
            style: .plain,
            target: self,
            action: #selector(bamXuatAnhBangNganhHang)
        )
        navigationItem.rightBarButtonItems = [nutXuatAnh, nutSua]

        taoGiaoDien()
        napDuLieu()
        NotificationCenter.default.addObserver(self, selector: #selector(napDuLieu), name: .duLieuDMXDaDongBo, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        napDuLieu()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func taoGiaoDien() {
        view.backgroundColor = BangMauBCTD.nenTrang

        let khungDau = UIView()
        khungDau.backgroundColor = BangMauBCTD.nenMenuToi
        khungDau.layer.cornerRadius = 12
        khungDau.layer.borderWidth = 1
        khungDau.layer.borderColor = BangMauBCTD.vangChuDao.withAlphaComponent(0.35).cgColor

        nhanPhuDe.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nhanPhuDe.textColor = BangMauBCTD.vangChuDao
        nhanPhuDe.numberOfLines = 0
        nhanPhuDe.lineBreakMode = .byWordWrapping
        nhanPhuDe.adjustsFontSizeToFitWidth = false

        nhanThongTinTarget.font = .systemFont(ofSize: 13.5, weight: .bold)
        nhanThongTinTarget.textColor = .white
        nhanThongTinTarget.numberOfLines = 0
        nhanThongTinTarget.lineBreakMode = .byWordWrapping
        nhanThongTinTarget.adjustsFontSizeToFitWidth = false

        let nutQuetAnhNV = UIButton(type: .system)
        nutQuetAnhNV.setImage(UIImage(systemName: "camera.viewfinder"), for: .normal)
        nutQuetAnhNV.setTitle(" Nhập ảnh thực hiện NV (\(cheDo.tieuDe))", for: .normal)
        nutQuetAnhNV.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutQuetAnhNV.titleLabel?.numberOfLines = 1
        nutQuetAnhNV.titleLabel?.lineBreakMode = .byTruncatingTail
        nutQuetAnhNV.titleLabel?.textAlignment = .center
        nutQuetAnhNV.titleLabel?.adjustsFontSizeToFitWidth = true
        nutQuetAnhNV.titleLabel?.minimumScaleFactor = 0.72
        nutQuetAnhNV.backgroundColor = BangMauBCTD.indigoChuDao
        nutQuetAnhNV.tintColor = .white
        nutQuetAnhNV.setTitleColor(.white, for: .normal)
        nutQuetAnhNV.layer.cornerRadius = 9
        nutQuetAnhNV.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutQuetAnhNV.addTarget(self, action: #selector(bamQuetAnhNV), for: .touchUpInside)
        nutQuetAnhNV.isHidden = (cheDo == .luyKe)

        let nutChiaTarget = UIButton(type: .system)
        nutChiaTarget.setImage(UIImage(systemName: "person.2.badge.gearshape"), for: .normal)
        nutChiaTarget.setTitle(" Chia Target", for: .normal)
        nutChiaTarget.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutChiaTarget.titleLabel?.numberOfLines = 0
        nutChiaTarget.titleLabel?.lineBreakMode = .byWordWrapping
        nutChiaTarget.titleLabel?.textAlignment = .center
        nutChiaTarget.titleLabel?.adjustsFontSizeToFitWidth = false
        nutChiaTarget.backgroundColor = BangMauBCTD.nenDongChonMenu
        nutChiaTarget.tintColor = BangMauBCTD.vangChuDao
        nutChiaTarget.setTitleColor(BangMauBCTD.vangChuDao, for: .normal)
        nutChiaTarget.layer.cornerRadius = 9
        nutChiaTarget.layer.borderWidth = 1
        nutChiaTarget.layer.borderColor = BangMauBCTD.vangChuDao.withAlphaComponent(0.55).cgColor
        nutChiaTarget.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutChiaTarget.addTarget(self, action: #selector(bamMoChiaTarget), for: .touchUpInside)

        let nutXoaDuLieuMon = UIButton(type: .system)
        let cfgTrash = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        nutXoaDuLieuMon.setImage(UIImage(systemName: "trash.fill", withConfiguration: cfgTrash), for: .normal)
        nutXoaDuLieuMon.backgroundColor = BangMauBCTD.doYeuPill
        nutXoaDuLieuMon.tintColor = BangMauBCTD.doYeuChu
        nutXoaDuLieuMon.layer.cornerRadius = 9
        nutXoaDuLieuMon.layer.borderWidth = 1
        nutXoaDuLieuMon.layer.borderColor = BangMauBCTD.doYeuChu.withAlphaComponent(0.55).cgColor
        nutXoaDuLieuMon.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutXoaDuLieuMon.accessibilityLabel = "Xóa dữ liệu thi đua môn này"
        nutXoaDuLieuMon.translatesAutoresizingMaskIntoConstraints = false
        nutXoaDuLieuMon.widthAnchor.constraint(equalToConstant: 44).isActive = true
        nutXoaDuLieuMon.addTarget(self, action: #selector(bamXoaDuLieuThiDuaMon), for: .touchUpInside)

        let hangNutChinh = UIStackView(arrangedSubviews: [nutQuetAnhNV, nutChiaTarget])
        hangNutChinh.axis = .horizontal
        hangNutChinh.spacing = 8
        hangNutChinh.distribution = .fillEqually

        let hangNut = UIStackView(arrangedSubviews: [hangNutChinh, nutXoaDuLieuMon])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fill

        let nganDau = UIStackView(arrangedSubviews: [nhanPhuDe, nhanThongTinTarget, hangNut])
        nganDau.axis = .vertical
        nganDau.spacing = 6
        nganDau.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(nganDau)

        bang.dataSource = self
        bang.delegate = self
        bang.separatorStyle = .none
        bang.backgroundColor = .secondarySystemGroupedBackground
        bang.layer.cornerRadius = 12
        bang.clipsToBounds = true
        if #available(iOS 15.0, *) {
            bang.sectionHeaderTopPadding = 0
        }

        khungTongCong.backgroundColor = BangMauBCTD.nenMenuToi
        khungTongCong.layer.cornerRadius = 10
        khungTongCong.layer.borderWidth = 1
        khungTongCong.layer.borderColor = BangMauBCTD.vangChuDao.withAlphaComponent(0.4).cgColor
        nhanTongCongTrai.font = .systemFont(ofSize: 12.5, weight: .bold)
        nhanTongCongTrai.textColor = .white
        nhanTongCongTrai.numberOfLines = 0
        nhanTongCongTrai.lineBreakMode = .byWordWrapping
        nhanTongCongTrai.adjustsFontSizeToFitWidth = false

        nhanTongCongPhai.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nhanTongCongPhai.textColor = BangMauBCTD.vangChuDao
        nhanTongCongPhai.textAlignment = .right
        nhanTongCongPhai.numberOfLines = 0
        nhanTongCongPhai.lineBreakMode = .byWordWrapping
        nhanTongCongPhai.adjustsFontSizeToFitWidth = false
        nhanTongCongPhai.setContentCompressionResistancePriority(.required, for: .horizontal)

        [nhanTongCongTrai, nhanTongCongPhai].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            khungTongCong.addSubview($0)
        }

        khungTrong.backgroundColor = .secondarySystemGroupedBackground
        khungTrong.layer.cornerRadius = 12
        let nhanTrong = UILabel()
        nhanTrong.text = "Chưa chọn nhân viên nhận Target cho mặt hàng này.\nHãy bấm \"Chia Target\" để tích chọn các nhân viên phụ trách hoặc \"Nhập ảnh thực hiện NV\"."
        nhanTrong.font = .systemFont(ofSize: 13.5)
        nhanTrong.textColor = .secondaryLabel
        nhanTrong.textAlignment = .center
        nhanTrong.numberOfLines = 0
        nhanTrong.lineBreakMode = .byWordWrapping
        nhanTrong.adjustsFontSizeToFitWidth = false
        nhanTrong.translatesAutoresizingMaskIntoConstraints = false
        khungTrong.addSubview(nhanTrong)

        [khungDau, bang, khungTrong, khungTongCong].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }

        NSLayoutConstraint.activate([
            khungDau.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            khungDau.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungDau.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            nganDau.topAnchor.constraint(equalTo: khungDau.topAnchor, constant: 10),
            nganDau.leadingAnchor.constraint(equalTo: khungDau.leadingAnchor, constant: 12),
            nganDau.trailingAnchor.constraint(equalTo: khungDau.trailingAnchor, constant: -12),
            nganDau.bottomAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: -10),

            khungTongCong.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungTongCong.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            khungTongCong.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            khungTongCong.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),

            nhanTongCongTrai.leadingAnchor.constraint(equalTo: khungTongCong.leadingAnchor, constant: 12),
            nhanTongCongTrai.topAnchor.constraint(equalTo: khungTongCong.topAnchor, constant: 8),
            nhanTongCongTrai.bottomAnchor.constraint(equalTo: khungTongCong.bottomAnchor, constant: -8),
            nhanTongCongTrai.trailingAnchor.constraint(lessThanOrEqualTo: nhanTongCongPhai.leadingAnchor, constant: -8),

            nhanTongCongPhai.trailingAnchor.constraint(equalTo: khungTongCong.trailingAnchor, constant: -12),
            nhanTongCongPhai.centerYAnchor.constraint(equalTo: khungTongCong.centerYAnchor),

            bang.topAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: 8),
            bang.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            bang.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            bang.bottomAnchor.constraint(equalTo: khungTongCong.topAnchor, constant: -8),

            khungTrong.topAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: 8),
            khungTrong.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungTrong.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            khungTrong.bottomAnchor.constraint(equalTo: khungTongCong.topAnchor, constant: -8),

            nhanTrong.centerXAnchor.constraint(equalTo: khungTrong.centerXAnchor),
            nhanTrong.centerYAnchor.constraint(equalTo: khungTrong.centerYAnchor),
            nhanTrong.leadingAnchor.constraint(equalTo: khungTrong.leadingAnchor, constant: 20),
            nhanTrong.trailingAnchor.constraint(equalTo: khungTrong.trailingAnchor, constant: -20)
        ])

        taoLopPhuTienTrinh()
    }

    private func taoLopPhuTienTrinh() {
        lopPhuTai.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        lopPhuTai.isHidden = true
        lopPhuTai.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(lopPhuTai)

        let hop = UIView()
        hop.backgroundColor = .systemBackground
        hop.layer.cornerRadius = 16
        hop.translatesAutoresizingMaskIntoConstraints = false
        lopPhuTai.addSubview(hop)

        vongQuay.color = .systemBlue
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        nhanTienTrinh.font = .systemFont(ofSize: 14, weight: .semibold)
        nhanTienTrinh.textAlignment = .center
        nhanTienTrinh.numberOfLines = 0
        nhanTienTrinh.lineBreakMode = .byWordWrapping
        nhanTienTrinh.adjustsFontSizeToFitWidth = false
        nhanTienTrinh.translatesAutoresizingMaskIntoConstraints = false

        hop.addSubview(vongQuay)
        hop.addSubview(nhanTienTrinh)

        NSLayoutConstraint.activate([
            lopPhuTai.topAnchor.constraint(equalTo: view.topAnchor),
            lopPhuTai.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            lopPhuTai.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            lopPhuTai.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            hop.centerXAnchor.constraint(equalTo: lopPhuTai.centerXAnchor),
            hop.centerYAnchor.constraint(equalTo: lopPhuTai.centerYAnchor),
            hop.widthAnchor.constraint(equalToConstant: 250),
            vongQuay.topAnchor.constraint(equalTo: hop.topAnchor, constant: 18),
            vongQuay.centerXAnchor.constraint(equalTo: hop.centerXAnchor),
            nhanTienTrinh.topAnchor.constraint(equalTo: vongQuay.bottomAnchor, constant: 12),
            nhanTienTrinh.leadingAnchor.constraint(equalTo: hop.leadingAnchor, constant: 14),
            nhanTienTrinh.trailingAnchor.constraint(equalTo: hop.trailingAnchor, constant: -14),
            nhanTienTrinh.bottomAnchor.constraint(equalTo: hop.bottomAnchor, constant: -18)
        ])
    }

    @objc private func napDuLieu() {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let dsTheoCheDo = dl.danhSachThiDua(theo: cheDo)
        if let capNhatDong = dsTheoCheDo.first(where: {
            $0.id == dong.id || KhoDuLieu.chuanHoaKhoaSoSanh($0.tenNganhHang) == KhoDuLieu.chuanHoaKhoaSoSanh(dong.tenNganhHang)
        }) ?? dl.danhSachThiDua.first(where: {
            $0.id == dong.id || KhoDuLieu.chuanHoaKhoaSoSanh($0.tenNganhHang) == KhoDuLieu.chuanHoaKhoaSoSanh(dong.tenNganhHang)
        }) {
            dong = capNhatDong
            capNhatTieuDeThanhDieuHuong("\(dong.tenNganhHang) (\(cheDo.tieuDe))")
        }

        danhSachXepHang = KhoDuLieu.dungChung.danhSachXepHangNhanVien(cho: dong, den: ngay, cheDo: cheDo)
        let soNV = danhSachXepHang.count
        let targetMoiNV = soNV > 0 ? dong.target / Double(soNV) : 0
        let donVi = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)

        nhanPhuDe.text = "\(donVi) • \(cheDo.tieuDe) • Ngày \(TienIchNgay.hienThiNgay.string(from: ngay))"
        nhanThongTinTarget.text = "Target ST: \(dong.target.chuoiSoGonVN) (\(dong.loaiChiTieu.maBang))  •  Chia đều \(soNV) NV: \(soNV > 0 ? targetMoiNV.chuoiSoGonVN : "--")/NV"

        let tongTH = danhSachXepHang.reduce(0.0) { $0 + $1.thucHien }
        let tyLeChung = dong.target > 0 ? Int(round(tongTH / dong.target * 100.0)) : 0
        nhanTongCongTrai.text = "TỔNG (\(cheDo.tieuDe)): \(tongTH.chuoiSoGonVN) / \(dong.target.chuoiSoGonVN) • \(soNV) NV"
        nhanTongCongPhai.text = "Tỷ lệ HT: \(tyLeChung)%"

        khungTrong.isHidden = !danhSachXepHang.isEmpty
        bang.isHidden = danhSachXepHang.isEmpty
        bang.reloadData()
    }

    @objc private func bamQuetAnhNV() {
        hienMenuChon(
            tieuDe: "Nhập ảnh Thực hiện Nhân viên",
            cacMuc: [
                MucChonDMX(tieuDe: "🖼️ Chọn ảnh từ Thư viện Ảnh") { [weak self] in
                    guard let self else { return }
                    var cauHinh = PHPickerConfiguration()
                    cauHinh.filter = .images
                    cauHinh.selectionLimit = 50
                    if #available(iOS 15.0, *) {
                        cauHinh.selection = .ordered
                    }
                    let picker = PHPickerViewController(configuration: cauHinh)
                    picker.delegate = self
                    self.present(picker, animated: true)
                },
                MucChonDMX(tieuDe: "📁 Nhập ảnh từ Tệp (Files)") { [weak self] in
                    guard let self else { return }
                    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.image], asCopy: true)
                    picker.delegate = self
                    picker.allowsMultipleSelection = true
                    self.present(picker, animated: true)
                },
                MucChonDMX(tieuDe: "Đóng", kieu: .huy)
            ]
        )
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        controller.dismiss(animated: true)
        guard !urls.isEmpty else { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var cacAnh: [UIImage] = []
            for url in urls {
                let ok = url.startAccessingSecurityScopedResource()
                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if let d = try? Data(contentsOf: url), let img = UIImage(data: d) {
                    cacAnh.append(img)
                } else if let img = UIImage(contentsOfFile: url.path) {
                    cacAnh.append(img)
                }
            }
            DispatchQueue.main.async {
                guard let self = self, !cacAnh.isEmpty else { return }
                self.xuLyQuetAnhNV(cacAnh)
            }
        }
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !results.isEmpty else { return }

        let nhom = DispatchGroup()
        let khoaAnh = NSLock()
        var danhSach = Array<UIImage?>(repeating: nil, count: results.count)
        for (i, r) in results.enumerated() {
            guard r.itemProvider.canLoadObject(ofClass: UIImage.self) else { continue }
            nhom.enter()
            r.itemProvider.loadObject(ofClass: UIImage.self) { obj, _ in
                if let img = obj as? UIImage {
                    khoaAnh.lock()
                    danhSach[i] = img
                    khoaAnh.unlock()
                }
                nhom.leave()
            }
        }

        nhom.notify(queue: .main) { [weak self] in
            guard let self = self else { return }
            let cacAnh = danhSach.compactMap { $0 }
            self.xuLyQuetAnhNV(cacAnh)
        }
    }

    private func xuLyQuetAnhNV(_ cacAnh: [UIImage]) {
        guard !cacAnh.isEmpty else { return }
        if true {
            self.nhanTienTrinh.text = "Đang đọc \(cacAnh.count) ảnh Thực hiện NV (\(self.cheDo.tieuDe))..."
            self.lopPhuTai.isHidden = false
            self.vongQuay.startAnimating()

            let khoaMacDinh = KhoDuLieu.chuanHoaKhoaSoSanh(self.dong.tenNganhHang)
            DichVuDocAnh.dungChung.quetAnhThiDuaNhanVien(
                danhSachAnh: cacAnh,
                tenNganhGoiY: self.dong.tenNganhHang,
                tienTrinh: { [weak self] tt in
                    self?.nhanTienTrinh.text = tt
                },
                hoanTat: { [weak self] cacKhoi in
                    guard let self = self else { return }
                    self.vongQuay.stopAnimating()
                    self.lopPhuTai.isHidden = true

                    if cacKhoi.isEmpty {
                        let loi = DichVuDocAnh.dungChung.loiGeminiGanNhat
                        let tb = UIAlertController(
                            title: loi != nil ? "Quét Gemini thất bại" : "Chưa đọc được dòng nhân viên",
                            message: loi ?? "Hãy chụp rõ cột mã - tên nhân viên và cột số thực hiện rồi thử lại.",
                            preferredStyle: .alert
                        )
                        tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                        self.present(tb, animated: true)
                        return
                    }

                    var cacKhoiCapNhat = cacKhoi
                    for i in cacKhoiCapNhat.indices {
                        if self.dong.thucHien > 0 && cacKhoiCapNhat[i].thucHienNganhGoiY <= 0 {
                            cacKhoiCapNhat[i].thucHienNganhGoiY = self.dong.thucHien
                        } else if self.dong.thucHien <= 0 && cacKhoiCapNhat[i].thucHienNganhGoiY > 0 {
                            self.dong.thucHien = cacKhoiCapNhat[i].thucHienNganhGoiY
                        }
                        if self.dong.target > 0 && cacKhoiCapNhat[i].targetNganhGoiY <= 0 {
                            cacKhoiCapNhat[i].targetNganhGoiY = self.dong.target
                        } else if self.dong.target <= 0 && cacKhoiCapNhat[i].targetNganhGoiY > 0 {
                            self.dong.target = cacKhoiCapNhat[i].targetNganhGoiY
                            KhoDuLieu.dungChung.capNhatTargetNganhHang(
                                dongGoc: self.dong,
                                targetMoi: cacKhoiCapNhat[i].targetNganhGoiY,
                                cho: self.ngay,
                                cheDo: self.cheDo
                            )
                        }
                    }

                    var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngay)
                    KhoDuLieu.dungChung.boSungDanhSachThiDuaTuKhoiNhanVien(
                        mangKhoiNV: cacKhoiCapNhat,
                        vao: &dl,
                        cheDo: self.cheDo
                    )
                    let bangMoi = KhoDuLieu.dungChung.gopKetQuaThiDuaNhanVien(
                        hienTai: dl.thiDuaNhanVien(theo: self.cheDo),
                        mangKhoiNV: cacKhoiCapNhat,
                        ngay: self.ngay,
                        cheDo: self.cheDo,
                        khoaNganhMacDinh: khoaMacDinh
                    )
                    dl.ganThiDuaNhanVien(bangMoi, theo: self.cheDo)
                    KhoDuLieu.dungChung.luu(dl)
                    self.napDuLieu()
                    self.khiCapNhatDuLieu?()
                }
            )
        }
    }

    @objc private func bamXoaDuLieuThiDuaMon() {
        let hop = UIAlertController(
            title: "Xóa dữ liệu thi đua môn này?",
            message: "Bạn có chắc muốn xóa toàn bộ số liệu thi đua nhân viên của môn \"\(dong.tenNganhHang)\" (\(cheDo.tieuDe)) không?",
            preferredStyle: .alert
        )
        hop.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        hop.addAction(UIAlertAction(title: "Xóa dữ liệu", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            KhoDuLieu.dungChung.xoaThiDuaNhanVienTheoMon(
                dong: self.dong,
                ngay: self.ngay,
                cheDo: self.cheDo
            )
            self.napDuLieu()
            self.khiCapNhatDuLieu?()
        })
        present(hop, animated: true)
    }

    @objc private func bamMoChiaTarget() {
        let khoa = KhoDuLieu.chuanHoaKhoaSoSanh(dong.tenNganhHang)
        let vc = ManHinhChiaTarget(ngay: ngay, khoaNganhChonMacDinh: khoa)
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func bamSuaNganhHang() {
        khiYeuCauSuaDong?(dong)
    }

    // MARK: - Bảng xếp hạng nhân viên của ngành hàng

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        danhSachXepHang.count
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        let item = danhSachXepHang[indexPath.row]
        let chuoiTen = "\(item.hoTen) - \(item.maNV)"
        let rongTen = max(100, tableView.bounds.width - 230)
        let fontTen = UIFont.systemFont(ofSize: 12, weight: .bold)
        let rect = (chuoiTen as NSString).boundingRect(
            with: CGSize(width: rongTen, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTen],
            context: nil
        )
        return max(54, ceil(rect.height) + 22)
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let header = UIView(frame: CGRect(x: 0, y: 0, width: tableView.bounds.width, height: 44))
        header.backgroundColor = BangMauBCTD.nenHeaderBang

        let nhanTrai = UILabel()
        nhanTrai.text = "#  NHÂN VIÊN (Chạm sửa)"
        nhanTrai.font = .systemFont(ofSize: 11, weight: .bold)
        nhanTrai.textColor = BangMauBCTD.vangChuDao
        nhanTrai.numberOfLines = 0
        nhanTrai.lineBreakMode = .byWordWrapping
        nhanTrai.adjustsFontSizeToFitWidth = false

        let nhanPhai = UILabel()
        nhanPhai.text = "THỰC HIỆN • CÒN/VƯỢT • % HT"
        nhanPhai.font = .systemFont(ofSize: 11, weight: .bold)
        nhanPhai.textColor = .white
        nhanPhai.textAlignment = .right
        nhanPhai.numberOfLines = 0
        nhanPhai.lineBreakMode = .byWordWrapping
        nhanPhai.adjustsFontSizeToFitWidth = false

        [nhanTrai, nhanPhai].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            header.addSubview($0)
        }
        NSLayoutConstraint.activate([
            nhanTrai.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 10),
            nhanTrai.topAnchor.constraint(equalTo: header.topAnchor, constant: 4),
            nhanTrai.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -4),
            nhanPhai.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -10),
            nhanPhai.topAnchor.constraint(equalTo: header.topAnchor, constant: 4),
            nhanPhai.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -4),
            nhanTrai.trailingAnchor.constraint(lessThanOrEqualTo: nhanPhai.leadingAnchor, constant: -6)
        ])
        return header
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        44
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ma = "XepHangNVNganhCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: ma) ?? UITableViewCell(style: .default, reuseIdentifier: ma)
        cell.selectionStyle = .none
        cell.backgroundColor = .clear
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        let item = danhSachXepHang[indexPath.row]
        let hang = indexPath.row + 1
        let dat = item.daDat
        let kha = item.phanTramHT >= 80.0

        let nenKhung = UIView()
        nenKhung.layer.cornerRadius = 8
        nenKhung.clipsToBounds = true
        nenKhung.backgroundColor = dat
            ? UIColor(red: 0.94, green: 0.99, blue: 0.96, alpha: 1)
            : (kha ? UIColor(red: 0.94, green: 0.96, blue: 1.0, alpha: 1) : UIColor(red: 1.0, green: 0.99, blue: 0.92, alpha: 1))
        nenKhung.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(nenKhung)

        let thanhTienDo = UIView()
        thanhTienDo.backgroundColor = dat
            ? UIColor(red: 0.86, green: 0.99, blue: 0.90, alpha: 1)
            : (kha ? UIColor(red: 0.86, green: 0.92, blue: 0.99, alpha: 1) : UIColor(red: 0.99, green: 0.94, blue: 0.54, alpha: 0.65))
        thanhTienDo.translatesAutoresizingMaskIntoConstraints = false
        nenKhung.addSubview(thanhTienDo)

        let fontDongNhat = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold)

        let soTopNganh = KhoDuLieu.soLuongTopBottom(tongNV: danhSachXepHang.count).soTop
        let nhanHang = UILabel()
        nhanHang.text = KhoDuLieu.huyChuongHang(hang, gioiHanTop: soTopNganh)
        nhanHang.font = fontDongNhat
        nhanHang.textAlignment = .center
        nhanHang.numberOfLines = 0
        nhanHang.lineBreakMode = .byWordWrapping
        nhanHang.adjustsFontSizeToFitWidth = false

        let nhanTen = UILabel()
        nhanTen.text = "\(item.hoTen) - \(item.maNV)"
        nhanTen.font = .systemFont(ofSize: 12, weight: .bold)
        nhanTen.textColor = .label
        nhanTen.numberOfLines = 0
        nhanTen.lineBreakMode = .byWordWrapping
        nhanTen.adjustsFontSizeToFitWidth = false

        let nhanThucHien = UILabel()
        nhanThucHien.text = "\(item.thucHien.chuoiSoGonVN) / \(item.targetCaNhan.chuoiSoGonVN)"
        nhanThucHien.font = fontDongNhat
        nhanThucHien.textAlignment = .right
        nhanThucHien.numberOfLines = 0
        nhanThucHien.lineBreakMode = .byWordWrapping
        nhanThucHien.adjustsFontSizeToFitWidth = false

        let vuot = item.thucHien - item.targetCaNhan
        let nhanChenh = UILabel()
        nhanChenh.text = vuot >= -0.005 ? "+\(max(0, vuot).chuoiSoGonVN)" : "-\(abs(vuot).chuoiSoGonVN)"
        nhanChenh.font = fontDongNhat
        nhanChenh.textColor = vuot >= -0.005 ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1) : .secondaryLabel
        nhanChenh.textAlignment = .right
        nhanChenh.numberOfLines = 0
        nhanChenh.lineBreakMode = .byWordWrapping
        nhanChenh.adjustsFontSizeToFitWidth = false

        let nhanBadge = UILabel()
        nhanBadge.text = "\(Int(round(item.phanTramHT)))%"
        nhanBadge.font = fontDongNhat
        nhanBadge.textAlignment = .center
        nhanBadge.numberOfLines = 0
        nhanBadge.lineBreakMode = .byWordWrapping
        nhanBadge.adjustsFontSizeToFitWidth = false
        nhanBadge.layer.cornerRadius = 6
        nhanBadge.clipsToBounds = true
        nhanBadge.backgroundColor = dat
            ? UIColor(red: 0.80, green: 0.96, blue: 0.85, alpha: 1)
            : (kha ? UIColor(red: 0.82, green: 0.89, blue: 0.99, alpha: 1) : UIColor(red: 0.99, green: 0.92, blue: 0.75, alpha: 1))
        nhanBadge.textColor = dat
            ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
            : (kha ? UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1) : UIColor(red: 0.71, green: 0.33, blue: 0.04, alpha: 1))

        [nhanHang, nhanTen, nhanThucHien, nhanChenh, nhanBadge].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            nenKhung.addSubview($0)
        }

        let tyLe = CGFloat(min(1.0, max(0.03, item.phanTramHT / 100.0)))
        NSLayoutConstraint.activate([
            nenKhung.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 3),
            nenKhung.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -3),
            nenKhung.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 6),
            nenKhung.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -6),

            thanhTienDo.leadingAnchor.constraint(equalTo: nenKhung.leadingAnchor),
            thanhTienDo.topAnchor.constraint(equalTo: nenKhung.topAnchor),
            thanhTienDo.bottomAnchor.constraint(equalTo: nenKhung.bottomAnchor),
            thanhTienDo.widthAnchor.constraint(equalTo: nenKhung.widthAnchor, multiplier: tyLe),

            nhanHang.leadingAnchor.constraint(equalTo: nenKhung.leadingAnchor, constant: 6),
            nhanHang.centerYAnchor.constraint(equalTo: nenKhung.centerYAnchor),
            nhanHang.widthAnchor.constraint(equalToConstant: 26),

            nhanBadge.trailingAnchor.constraint(equalTo: nenKhung.trailingAnchor, constant: -6),
            nhanBadge.centerYAnchor.constraint(equalTo: nenKhung.centerYAnchor),
            nhanBadge.widthAnchor.constraint(equalToConstant: 48),
            nhanBadge.heightAnchor.constraint(greaterThanOrEqualToConstant: 24),

            nhanChenh.trailingAnchor.constraint(equalTo: nhanBadge.leadingAnchor, constant: -6),
            nhanChenh.centerYAnchor.constraint(equalTo: nenKhung.centerYAnchor),
            nhanChenh.widthAnchor.constraint(equalToConstant: 56),

            nhanThucHien.trailingAnchor.constraint(equalTo: nhanChenh.leadingAnchor, constant: -6),
            nhanThucHien.centerYAnchor.constraint(equalTo: nenKhung.centerYAnchor),
            nhanThucHien.widthAnchor.constraint(greaterThanOrEqualToConstant: 68),

            nhanTen.leadingAnchor.constraint(equalTo: nhanHang.trailingAnchor, constant: 4),
            nhanTen.trailingAnchor.constraint(lessThanOrEqualTo: nhanThucHien.leadingAnchor, constant: -6),
            nhanTen.centerYAnchor.constraint(equalTo: nenKhung.centerYAnchor)
        ])

        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard indexPath.row < danhSachXepHang.count else { return }
        let item = danhSachXepHang[indexPath.row]
        let thucHienMon = dong.thucHien
        let hop = UIAlertController(
            title: "\(item.hoTen) (\(item.maNV))",
            message: "Môn \(dong.tenNganhHang) • Đã thực hiện: \(thucHienMon.chuoiSoGonVN) • Target chia: \(item.targetCaNhan.chuoiSoGonVN)\nNhập % đóng góp của nhân viên (tự tính = Đã thực hiện ÷ 100 × %) hoặc nhập trực tiếp số lượng:",
            preferredStyle: .alert
        )
        hop.addTextField { tf in
            tf.placeholder = "Nhập % (VD: 24) hoặc số thực hiện"
            tf.keyboardType = .decimalPad
            if abs(item.thucHien) > 0.0001 {
                tf.text = item.thucHien.chuoiSoGonVN.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            }
        }
        hop.addAction(UIAlertAction(title: "Lưu theo % của môn (÷100 × %)", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let chu = (hop.textFields?.first?.text ?? "")
                .replacingOccurrences(of: "%", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: ",", with: ".")
            let phanTram = Double(chu) ?? 0
            let giaTri = self.dong.thucHien > 0 ? (((self.dong.thucHien / 100.0) * phanTram * 10000.0).rounded() / 10000.0) : phanTram
            let khoa = KhoDuLieu.chuanHoaKhoaSoSanh(self.dong.tenNganhHang)
            var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngay)
            var bangNV = dl.thiDuaNhanVien(theo: self.cheDo)
            bangNV[khoa, default: [:]][item.maNV] = giaTri
            dl.ganThiDuaNhanVien(bangNV, theo: self.cheDo)
            KhoDuLieu.dungChung.luu(dl)
            self.napDuLieu()
            self.khiCapNhatDuLieu?()
        })
        hop.addAction(UIAlertAction(title: "Lưu số lượng trực tiếp", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let chuGoc = (hop.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let coDauPhanTram = chuGoc.contains("%")
            let chu = chuGoc
                .replacingOccurrences(of: "%", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: ",", with: ".")
            let soNhap = Double(chu) ?? 0
            let giaTri = (coDauPhanTram && self.dong.thucHien > 0)
                ? (((self.dong.thucHien / 100.0) * soNhap * 10000.0).rounded() / 10000.0)
                : soNhap
            let khoa = KhoDuLieu.chuanHoaKhoaSoSanh(self.dong.tenNganhHang)
            var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngay)
            var bangNV = dl.thiDuaNhanVien(theo: self.cheDo)
            bangNV[khoa, default: [:]][item.maNV] = giaTri
            dl.ganThiDuaNhanVien(bangNV, theo: self.cheDo)
            KhoDuLieu.dungChung.luu(dl)
            self.napDuLieu()
            self.khiCapNhatDuLieu?()
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hop, animated: true)
    }

    // MARK: - Xuất ảnh Bảng xếp hạng nhân viên của ngành hàng

    @objc private func bamXuatAnhBangNganhHang() {
        guard !danhSachXepHang.isEmpty else { return }
        guard let anh = taoAnhBangNganhHang() else { return }
        let vc = UIActivityViewController(activityItems: [anh], applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.barButtonItem = navigationItem.rightBarButtonItems?.first
        }
        present(vc, animated: true)
    }

    private func taoAnhBangNganhHang() -> UIImage? {
        let soNV = danhSachXepHang.count
        guard soNV > 0 else { return nil }
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let targetMoiNV = dong.target / Double(soNV)
        let tongTH = danhSachXepHang.reduce(0.0) { $0 + $1.thucHien }
        let tyLeChung = dong.target > 0 ? Int(round(tongTH / dong.target * 100.0)) : 0

        let rong: CGFloat = 780
        let le: CGFloat = 22
        let fontTieuDe = UIFont.systemFont(ofSize: 18, weight: .heavy)
        let fontDong = UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        let fontTen = UIFont.systemFont(ofSize: 12.5, weight: .bold)

        let caoTenNganh = max(26, ceil((dong.tenNganhHang as NSString).boundingRect(
            with: CGSize(width: rong - le * 2 - 280, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTieuDe],
            context: nil
        ).height))
        let caoHeader: CGFloat = 30 + caoTenNganh + 12
        let caoTieuDeCot: CGFloat = 34
        let cacCaoDong: [CGFloat] = danhSachXepHang.map { item in
            let chuoiTen = "\(item.hoTen) - \(item.maNV)"
            let rect = (chuoiTen as NSString).boundingRect(
                with: CGSize(width: CGFloat(340), height: CGFloat.greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: fontTen],
                context: nil
            )
            return max(44, ceil(rect.height) + 22)
        }
        let tongCaoDong = cacCaoDong.reduce(0, +)
        let dlNgay = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let tenDonViChan = KhoDuLieu.dungChung.tenDonViHienThi(cho: dlNgay).uppercased()
        let caoChan: CGFloat = tenDonViChan.isEmpty ? 52 : 80
        let cao = le * 2 + caoHeader + caoTieuDeCot + tongCaoDong + caoChan

        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 2.0
        return UIGraphicsImageRenderer(size: CGSize(width: rong, height: cao), format: fmt).image { ctx in
            let cg = ctx.cgContext
            UIColor.white.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: rong, height: cao))

            let pLeft = NSMutableParagraphStyle(); pLeft.alignment = .left; pLeft.lineBreakMode = .byWordWrapping
            let pRight = NSMutableParagraphStyle(); pRight.alignment = .right; pRight.lineBreakMode = .byWordWrapping
            let pCenter = NSMutableParagraphStyle(); pCenter.alignment = .center; pCenter.lineBreakMode = .byWordWrapping

            (cheDo.tieuDe.uppercased() as NSString).draw(at: CGPoint(x: le, y: le + 4), withAttributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .bold),
                .foregroundColor: UIColor.darkGray
            ])
            (dong.tenNganhHang as NSString).draw(in: CGRect(x: le, y: le + 24, width: rong - le * 2 - 280, height: caoTenNganh + 4), withAttributes: [
                .font: fontTieuDe,
                .foregroundColor: UIColor.black,
                .paragraphStyle: pLeft
            ])
            let subRight = "Ngày \(ngayStr) • Chia đều \(soNV) NV (\(targetMoiNV.chuoiSoGonVN)/NV)"
            (subRight as NSString).draw(in: CGRect(x: rong - le - 270, y: le + 18, width: 270, height: 42), withAttributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .semibold),
                .foregroundColor: UIColor.darkGray,
                .paragraphStyle: pRight
            ])

            var y = le + caoHeader
            let headerAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11.5, weight: .bold),
                .foregroundColor: UIColor.gray
            ]
            ("#" as NSString).draw(at: CGPoint(x: le + 10, y: y + 8), withAttributes: headerAttr)
            ("NHÂN VIÊN" as NSString).draw(at: CGPoint(x: le + 46, y: y + 8), withAttributes: headerAttr)
            ("THỰC HIỆN" as NSString).draw(in: CGRect(x: rong - le - 300, y: y + 8, width: 110, height: 18), withAttributes: headerAttr.merging([.paragraphStyle: pRight]) { $1 })
            ("CÒN / VƯỢT" as NSString).draw(in: CGRect(x: rong - le - 180, y: y + 8, width: 96, height: 18), withAttributes: headerAttr.merging([.paragraphStyle: pRight]) { $1 })
            ("% HT" as NSString).draw(in: CGRect(x: rong - le - 68, y: y + 8, width: 62, height: 18), withAttributes: headerAttr.merging([.paragraphStyle: pCenter]) { $1 })

            y += caoTieuDeCot

            for (idx, item) in danhSachXepHang.enumerated() {
                let caoDong = cacCaoDong[idx]
                let hang = idx + 1
                let dat = item.daDat
                let kha = item.phanTramHT >= 80.0
                let bgTrack = dat ? UIColor(red: 0.94, green: 0.99, blue: 0.96, alpha: 1) : (kha ? UIColor(red: 0.94, green: 0.96, blue: 1.0, alpha: 1) : UIColor(red: 0.99, green: 0.99, blue: 0.91, alpha: 1))
                let bgFill = dat ? UIColor(red: 0.86, green: 0.99, blue: 0.90, alpha: 1) : (kha ? UIColor(red: 0.86, green: 0.92, blue: 0.99, alpha: 1) : UIColor(red: 0.99, green: 0.94, blue: 0.54, alpha: 1))

                let rectRow = CGRect(x: le, y: y + 3, width: rong - le * 2, height: caoDong - 6)
                bgTrack.setFill()
                UIBezierPath(roundedRect: rectRow, cornerRadius: 8).fill()

                let pctW = CGFloat(min(1.0, max(0.03, item.phanTramHT / 100.0))) * rectRow.width
                bgFill.setFill()
                UIBezierPath(roundedRect: CGRect(x: le, y: y + 3, width: pctW, height: caoDong - 6), cornerRadius: 8).fill()

                let yGiua = y + (caoDong - 20) / 2
                let soTopNganh = KhoDuLieu.soLuongTopBottom(tongNV: soNV).soTop
                (KhoDuLieu.huyChuongHang(hang, gioiHanTop: soTopNganh) as NSString).draw(in: CGRect(x: le + 6, y: yGiua, width: 28, height: 22), withAttributes: [
                    .font: fontDong,
                    .foregroundColor: UIColor.darkGray,
                    .paragraphStyle: pCenter
                ])
                ("\(item.hoTen) - \(item.maNV)" as NSString).draw(in: CGRect(x: le + 46, y: y + 10, width: 340, height: caoDong - 20), withAttributes: [
                    .font: fontTen,
                    .foregroundColor: UIColor.black,
                    .paragraphStyle: pLeft
                ])
                ("\(item.thucHien.chuoiSoGonVN) / \(item.targetCaNhan.chuoiSoGonVN)" as NSString).draw(in: CGRect(x: rong - le - 315, y: yGiua, width: 125, height: 22), withAttributes: [
                    .font: fontDong,
                    .foregroundColor: UIColor.black,
                    .paragraphStyle: pRight
                ])
                let vuot = item.thucHien - item.targetCaNhan
                let strDiff = vuot >= -0.005 ? "Vượt +\(max(0, vuot).chuoiSoGonVN)" : "Còn \(abs(vuot).chuoiSoGonVN)"
                (strDiff as NSString).draw(in: CGRect(x: rong - le - 184, y: yGiua, width: 100, height: 22), withAttributes: [
                    .font: fontDong,
                    .foregroundColor: vuot >= -0.005 ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1) : UIColor.darkGray,
                    .paragraphStyle: pRight
                ])

                let badgeRect = CGRect(x: rong - le - 68, y: y + (caoDong - 24) / 2, width: 62, height: 24)
                let badgeBg = dat ? UIColor(red: 0.86, green: 0.99, blue: 0.90, alpha: 1) : (kha ? UIColor(red: 0.86, green: 0.92, blue: 0.99, alpha: 1) : UIColor(red: 0.99, green: 0.95, blue: 0.78, alpha: 1))
                let badgeFg = dat ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1) : (kha ? UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1) : UIColor(red: 0.71, green: 0.33, blue: 0.04, alpha: 1))
                badgeBg.setFill()
                UIBezierPath(roundedRect: badgeRect, cornerRadius: 6).fill()
                ("\(Int(round(item.phanTramHT)))%" as NSString).draw(in: CGRect(x: badgeRect.minX, y: badgeRect.minY + 4, width: badgeRect.width, height: 18), withAttributes: [
                    .font: fontDong,
                    .foregroundColor: badgeFg,
                    .paragraphStyle: pCenter
                ])

                y += caoDong
            }

            UIColor.lightGray.setFill()
            cg.fill(CGRect(x: le, y: y + 8, width: rong - le * 2, height: 1))
            ("TỔNG CỘNG:  \(tongTH.chuoiSoGonVN) / \(dong.target.chuoiSoGonVN)   •   \(soNV) nhân viên" as NSString).draw(at: CGPoint(x: le, y: y + 20), withAttributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .heavy),
                .foregroundColor: UIColor.black
            ])
            ("Tỷ lệ HT: \(tyLeChung)%" as NSString).draw(in: CGRect(x: rong - le - 160, y: y + 20, width: 160, height: 22), withAttributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .heavy),
                .foregroundColor: UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1),
                .paragraphStyle: pRight
            ])
            if !tenDonViChan.isEmpty {
                (tenDonViChan as NSString).draw(in: CGRect(x: le, y: y + 52, width: rong - le * 2, height: 20), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 13, weight: .heavy),
                    .foregroundColor: UIColor(red: 0.06, green: 0.19, blue: 0.45, alpha: 1.0),
                    .paragraphStyle: pCenter
                ])
            }
        }
    }
}

// MARK: - 2. BangNhanVienView (Tab Nhân viên trên màn hình chính: 2 nút nhập ảnh đã được gom lên cùng 1 hàng phía trên)
