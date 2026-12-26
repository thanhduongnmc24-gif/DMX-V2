import UIKit
import PhotosUI

/// Màn hình Góp ý hệ thống (App & Web):
/// - Mọi người dùng đã đăng nhập đều có thể gửi lời góp ý kèm ảnh chụp màn hình/ảnh đính kèm.
/// - Chỉ duy nhất tài khoản `duongnt` mới thấy tab "Hộp thư góp ý" và gọi được API xem/xóa góp ý.
final class ManHinhGopY: UIViewController, PHPickerViewControllerDelegate {

    private let laDuongNT = DichVuDongBo.dungChung.laDuongNT

    private let chonTab = UISegmentedControl(items: ["📥 Hộp thư góp ý", "✍️ Gửi góp ý"])

    // --- Tab Gửi góp ý ---
    private let cuonGui = UIScrollView()
    private let oNoiDung = UITextView()
    private let nhanGoiY = UILabel()
    private let nutChonAnh = UIButton(type: .system)
    private let khungXemTruoc = UIView()
    private let anhXemTruoc = UIImageView()
    private let nutBoAnh = UIButton(type: .system)
    private let nutGui = UIButton(type: .system)
    private let vongGui = UIActivityIndicatorView(style: .medium)
    private var anhDaChon: UIImage?

    // --- Tab Hộp thư góp ý (chỉ duongnt) ---
    private let khungHopThu = UIView()
    private let nhanThongKe = UILabel()
    private let nutDocTatCa = UIButton(type: .system)
    private let nutTaiLai = UIButton(type: .system)
    private let cuonHopThu = UIScrollView()
    private let nganHopThu = UIStackView()
    private var danhSachGopY: [GopYDMX] = []
    private var boNhoAnh: [String: UIImage] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Góp ý hệ thống"
        view.backgroundColor = BangMauBCTD.nenTrang
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Đóng",
            style: .plain,
            target: self,
            action: #selector(bamDong)
        )
        taoGiaoDien()
        if laDuongNT {
            chonTab.selectedSegmentIndex = 0
            capNhatTab()
            taiDanhSachGopY()
        }
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    private func taoGiaoDien() {
        chonTab.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonTab.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 13, weight: .bold)], for: .selected)
        chonTab.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 13, weight: .semibold)], for: .normal)
        chonTab.addTarget(self, action: #selector(doiTab), for: .valueChanged)
        chonTab.isHidden = !laDuongNT
        chonTab.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(chonTab)

        taoKhungGuiGopY()
        taoKhungHopThu()

        let topAnchorNoiDung: NSLayoutYAxisAnchor = laDuongNT ? chonTab.bottomAnchor : view.safeAreaLayoutGuide.topAnchor
        let topOffset: CGFloat = laDuongNT ? 10 : 8

        NSLayoutConstraint.activate([
            chonTab.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            chonTab.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            chonTab.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            chonTab.heightAnchor.constraint(equalToConstant: laDuongNT ? 36 : 0),

            cuonGui.topAnchor.constraint(equalTo: topAnchorNoiDung, constant: topOffset),
            cuonGui.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuonGui.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuonGui.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),

            khungHopThu.topAnchor.constraint(equalTo: topAnchorNoiDung, constant: topOffset),
            khungHopThu.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungHopThu.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khungHopThu.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        khungHopThu.isHidden = !laDuongNT
        cuonGui.isHidden = laDuongNT
    }

    private func taoKhungGuiGopY() {
        cuonGui.keyboardDismissMode = .interactive
        cuonGui.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuonGui)

        let ngan = UIStackView()
        ngan.axis = .vertical
        ngan.spacing = 12
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuonGui.addSubview(ngan)

        let lbHuongDan = UILabel()
        lbHuongDan.text = "Gửi ý kiến đóng góp, đề xuất tính năng hoặc ảnh chụp lỗi gặp phải. Góp ý của bạn sẽ được chuyển trực tiếp tới quản trị viên hệ thống."
        lbHuongDan.font = .systemFont(ofSize: 13.5, weight: .regular)
        lbHuongDan.textColor = BangMauBCTD.chuPhu
        lbHuongDan.numberOfLines = 0
        ngan.addArrangedSubview(lbHuongDan)

        let lbNoiDung = UILabel()
        lbNoiDung.text = "Nội dung góp ý"
        lbNoiDung.font = .systemFont(ofSize: 14, weight: .bold)
        lbNoiDung.textColor = BangMauBCTD.chuChinh
        ngan.addArrangedSubview(lbNoiDung)

        oNoiDung.font = .systemFont(ofSize: 15)
        oNoiDung.textColor = BangMauBCTD.chuChinh
        oNoiDung.backgroundColor = BangMauBCTD.nenThe
        oNoiDung.layer.cornerRadius = 12
        oNoiDung.layer.borderWidth = 1
        oNoiDung.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oNoiDung.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        oNoiDung.heightAnchor.constraint(equalToConstant: 140).isActive = true
        ngan.addArrangedSubview(oNoiDung)

        nhanGoiY.text = "Nhập lời góp ý của bạn tại đây..."
        nhanGoiY.font = .systemFont(ofSize: 14.5)
        nhanGoiY.textColor = BangMauBCTD.chuMo
        nhanGoiY.translatesAutoresizingMaskIntoConstraints = false
        oNoiDung.addSubview(nhanGoiY)
        NSLayoutConstraint.activate([
            nhanGoiY.topAnchor.constraint(equalTo: oNoiDung.topAnchor, constant: 10),
            nhanGoiY.leadingAnchor.constraint(equalTo: oNoiDung.leadingAnchor, constant: 15)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(noiDungThayDoi), name: UITextView.textDidChangeNotification, object: oNoiDung)

        let cfgPhoto = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        nutChonAnh.setImage(UIImage(systemName: "photo.on.rectangle.angled", withConfiguration: cfgPhoto), for: .normal)
        nutChonAnh.setTitle("  Chọn ảnh đính kèm (tùy chọn)", for: .normal)
        nutChonAnh.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutChonAnh.tintColor = BangMauBCTD.xanhChuDao
        nutChonAnh.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutChonAnh.backgroundColor = BangMauBCTD.nenThe
        nutChonAnh.layer.cornerRadius = 10
        nutChonAnh.layer.borderWidth = 1
        nutChonAnh.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.4).cgColor
        nutChonAnh.contentEdgeInsets = UIEdgeInsets(top: 11, left: 14, bottom: 11, right: 14)
        nutChonAnh.addTarget(self, action: #selector(bamChonAnh), for: .touchUpInside)
        ngan.addArrangedSubview(nutChonAnh)

        khungXemTruoc.isHidden = true
        khungXemTruoc.layer.cornerRadius = 12
        khungXemTruoc.layer.borderWidth = 1
        khungXemTruoc.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungXemTruoc.clipsToBounds = true
        khungXemTruoc.backgroundColor = BangMauBCTD.nenThePhu
        khungXemTruoc.translatesAutoresizingMaskIntoConstraints = false

        anhXemTruoc.contentMode = .scaleAspectFit
        anhXemTruoc.translatesAutoresizingMaskIntoConstraints = false
        khungXemTruoc.addSubview(anhXemTruoc)

        nutBoAnh.setTitle("✕", for: .normal)
        nutBoAnh.titleLabel?.font = .systemFont(ofSize: 14, weight: .heavy)
        nutBoAnh.setTitleColor(.white, for: .normal)
        nutBoAnh.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        nutBoAnh.layer.cornerRadius = 14
        nutBoAnh.translatesAutoresizingMaskIntoConstraints = false
        nutBoAnh.addTarget(self, action: #selector(bamBoAnh), for: .touchUpInside)
        khungXemTruoc.addSubview(nutBoAnh)

        NSLayoutConstraint.activate([
            khungXemTruoc.heightAnchor.constraint(equalToConstant: 210),
            anhXemTruoc.topAnchor.constraint(equalTo: khungXemTruoc.topAnchor),
            anhXemTruoc.bottomAnchor.constraint(equalTo: khungXemTruoc.bottomAnchor),
            anhXemTruoc.leadingAnchor.constraint(equalTo: khungXemTruoc.leadingAnchor),
            anhXemTruoc.trailingAnchor.constraint(equalTo: khungXemTruoc.trailingAnchor),
            nutBoAnh.topAnchor.constraint(equalTo: khungXemTruoc.topAnchor, constant: 8),
            nutBoAnh.trailingAnchor.constraint(equalTo: khungXemTruoc.trailingAnchor, constant: -8),
            nutBoAnh.widthAnchor.constraint(equalToConstant: 28),
            nutBoAnh.heightAnchor.constraint(equalToConstant: 28)
        ])
        ngan.addArrangedSubview(khungXemTruoc)

        nutGui.setTitle("Gửi góp ý", for: .normal)
        nutGui.titleLabel?.font = .systemFont(ofSize: 16, weight: .bold)
        nutGui.setTitleColor(.white, for: .normal)
        nutGui.backgroundColor = BangMauBCTD.xanhChuDao
        nutGui.layer.cornerRadius = 12
        nutGui.contentEdgeInsets = UIEdgeInsets(top: 13, left: 16, bottom: 13, right: 16)
        nutGui.addTarget(self, action: #selector(bamGuiGopY), for: .touchUpInside)
        ngan.addArrangedSubview(nutGui)

        vongGui.hidesWhenStopped = true
        vongGui.color = .white
        vongGui.translatesAutoresizingMaskIntoConstraints = false
        nutGui.addSubview(vongGui)
        NSLayoutConstraint.activate([
            vongGui.centerYAnchor.constraint(equalTo: nutGui.centerYAnchor),
            vongGui.trailingAnchor.constraint(equalTo: nutGui.trailingAnchor, constant: -16)
        ])

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: cuonGui.contentLayoutGuide.topAnchor, constant: 8),
            ngan.leadingAnchor.constraint(equalTo: cuonGui.contentLayoutGuide.leadingAnchor, constant: 16),
            ngan.trailingAnchor.constraint(equalTo: cuonGui.contentLayoutGuide.trailingAnchor, constant: -16),
            ngan.bottomAnchor.constraint(equalTo: cuonGui.contentLayoutGuide.bottomAnchor, constant: -24),
            ngan.widthAnchor.constraint(equalTo: cuonGui.frameLayoutGuide.widthAnchor, constant: -32)
        ])
    }

    private func taoKhungHopThu() {
        khungHopThu.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungHopThu)

        nhanThongKe.font = .systemFont(ofSize: 13, weight: .semibold)
        nhanThongKe.textColor = BangMauBCTD.chuPhu
        nhanThongKe.text = "Đang tải góp ý..."

        nutDocTatCa.setTitle("✓ Đọc hết", for: .normal)
        nutDocTatCa.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutDocTatCa.addTarget(self, action: #selector(bamDocTatCa), for: .touchUpInside)

        nutTaiLai.setTitle("↻ Tải lại", for: .normal)
        nutTaiLai.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutTaiLai.addTarget(self, action: #selector(bamTaiLai), for: .touchUpInside)

        let thanhCongCu = UIStackView(arrangedSubviews: [nhanThongKe, UIView(), nutDocTatCa, nutTaiLai])
        thanhCongCu.axis = .horizontal
        thanhCongCu.spacing = 10
        thanhCongCu.alignment = .center
        thanhCongCu.translatesAutoresizingMaskIntoConstraints = false
        khungHopThu.addSubview(thanhCongCu)

        cuonHopThu.translatesAutoresizingMaskIntoConstraints = false
        khungHopThu.addSubview(cuonHopThu)

        nganHopThu.axis = .vertical
        nganHopThu.spacing = 10
        nganHopThu.translatesAutoresizingMaskIntoConstraints = false
        cuonHopThu.addSubview(nganHopThu)

        NSLayoutConstraint.activate([
            thanhCongCu.topAnchor.constraint(equalTo: khungHopThu.topAnchor, constant: 4),
            thanhCongCu.leadingAnchor.constraint(equalTo: khungHopThu.leadingAnchor, constant: 16),
            thanhCongCu.trailingAnchor.constraint(equalTo: khungHopThu.trailingAnchor, constant: -16),

            cuonHopThu.topAnchor.constraint(equalTo: thanhCongCu.bottomAnchor, constant: 8),
            cuonHopThu.leadingAnchor.constraint(equalTo: khungHopThu.leadingAnchor),
            cuonHopThu.trailingAnchor.constraint(equalTo: khungHopThu.trailingAnchor),
            cuonHopThu.bottomAnchor.constraint(equalTo: khungHopThu.bottomAnchor),

            nganHopThu.topAnchor.constraint(equalTo: cuonHopThu.contentLayoutGuide.topAnchor, constant: 4),
            nganHopThu.leadingAnchor.constraint(equalTo: cuonHopThu.contentLayoutGuide.leadingAnchor, constant: 16),
            nganHopThu.trailingAnchor.constraint(equalTo: cuonHopThu.contentLayoutGuide.trailingAnchor, constant: -16),
            nganHopThu.bottomAnchor.constraint(equalTo: cuonHopThu.contentLayoutGuide.bottomAnchor, constant: -24),
            nganHopThu.widthAnchor.constraint(equalTo: cuonHopThu.frameLayoutGuide.widthAnchor, constant: -32)
        ])
    }

    @objc private func doiTab() {
        capNhatTab()
        if laDuongNT && chonTab.selectedSegmentIndex == 0 {
            taiDanhSachGopY()
        }
    }

    private func capNhatTab() {
        let xemHopThu = laDuongNT && chonTab.selectedSegmentIndex == 0
        khungHopThu.isHidden = !xemHopThu
        cuonGui.isHidden = xemHopThu
    }

    @objc private func noiDungThayDoi() {
        nhanGoiY.isHidden = !oNoiDung.text.isEmpty
    }

    @objc private func bamChonAnh() {
        var cfg = PHPickerConfiguration()
        cfg.selectionLimit = 1
        cfg.filter = .images
        let picker = PHPickerViewController(configuration: cfg)
        picker.delegate = self
        present(picker, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider, provider.canLoadObject(ofClass: UIImage.self) else { return }
        provider.loadObject(ofClass: UIImage.self) { [weak self] obj, _ in
            guard let img = obj as? UIImage else { return }
            DispatchQueue.main.async {
                self?.anhDaChon = img
                self?.anhXemTruoc.image = img
                self?.khungXemTruoc.isHidden = false
            }
        }
    }

    @objc private func bamBoAnh() {
        anhDaChon = nil
        anhXemTruoc.image = nil
        khungXemTruoc.isHidden = true
    }

    @objc private func bamGuiGopY() {
        let text = oNoiDung.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty && anhDaChon == nil {
            hienThongBao("Thiếu nội dung", "Vui lòng nhập lời góp ý hoặc chọn ảnh đính kèm.")
            return
        }
        nutGui.isEnabled = false
        vongGui.startAnimating()
        DichVuDongBo.dungChung.guiGopY(noiDung: text, anh: anhDaChon) { [weak self] kq in
            guard let self else { return }
            self.nutGui.isEnabled = true
            self.vongGui.stopAnimating()
            switch kq {
            case .success:
                self.oNoiDung.text = ""
                self.nhanGoiY.isHidden = false
                self.bamBoAnh()
                let ac = UIAlertController(title: "Đã gửi góp ý", message: "Cảm ơn bạn đã đóng góp ý kiến!", preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "Đóng", style: .default) { _ in
                    if self.laDuongNT {
                        self.chonTab.selectedSegmentIndex = 0
                        self.capNhatTab()
                        self.taiDanhSachGopY()
                    } else {
                        self.dismiss(animated: true)
                    }
                })
                self.present(ac, animated: true)
            case .failure(let err):
                self.hienThongBao("Không gửi được", err.localizedDescription)
            }
        }
    }

    @objc private func bamTaiLai() {
        taiDanhSachGopY()
    }

    @objc private func bamDocTatCa() {
        DichVuDongBo.dungChung.danhDauDaXemGopY(id: nil) { [weak self] _ in
            self?.taiDanhSachGopY()
        }
    }

    private func taiDanhSachGopY() {
        guard laDuongNT else { return }
        nhanThongKe.text = "Đang tải..."
        DichVuDongBo.dungChung.taiDanhSachGopY { [weak self] kq in
            guard let self else { return }
            switch kq {
            case .success(let ds):
                self.danhSachGopY = ds
                let chuaDoc = ds.filter { !$0.da_xem }.count
                self.nhanThongKe.text = "\(ds.count) góp ý · \(chuaDoc) chưa đọc"
                self.veDanhSachHopThu()
            case .failure(let err):
                self.nhanThongKe.text = err.localizedDescription
            }
        }
    }

    private func veDanhSachHopThu() {
        nganHopThu.arrangedSubviews.forEach {
            nganHopThu.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        if danhSachGopY.isEmpty {
            let lb = UILabel()
            lb.text = "Chưa có góp ý nào."
            lb.font = .systemFont(ofSize: 14)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            nganHopThu.addArrangedSubview(lb)
            return
        }

        for item in danhSachGopY {
            nganHopThu.addArrangedSubview(taoTheGopY(item))
        }
    }

    private func taoTheGopY(_ item: GopYDMX) -> UIView {
        let the = UIView()
        the.backgroundColor = item.da_xem ? BangMauBCTD.nenThe : BangMauBCTD.xanhChuDao.withAlphaComponent(0.06)
        the.layer.cornerRadius = 12
        the.layer.borderWidth = item.da_xem ? 1 : 1.4
        the.layer.borderColor = (item.da_xem ? BangMauBCTD.vienThe : BangMauBCTD.xanhChuDao).cgColor

        let ngan = UIStackView()
        ngan.axis = .vertical
        ngan.spacing = 6
        ngan.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(ngan)

        let nguonTag = (item.nguon == "app") ? "📱 App" : "🌐 Web"
        let tenNguoiGui = item.display_name.isEmpty ? item.username : item.display_name
        var phu = item.username
        if !item.sieu_thi_ten.isEmpty { phu += " · \(item.sieu_thi_ten)" }

        let lbDau = UILabel()
        lbDau.text = "\(nguonTag)  \(tenNguoiGui) (\(phu))"
        lbDau.font = .systemFont(ofSize: 13.5, weight: .bold)
        lbDau.textColor = BangMauBCTD.chuChinh
        lbDau.numberOfLines = 0
        ngan.addArrangedSubview(lbDau)

        let lbGio = UILabel()
        lbGio.text = dinhDangThoiGian(item.ngay_tao)
        lbGio.font = .systemFont(ofSize: 11.5)
        lbGio.textColor = BangMauBCTD.chuMo
        ngan.addArrangedSubview(lbGio)

        if !item.noi_dung.isEmpty {
            let lbND = UILabel()
            lbND.text = item.noi_dung
            lbND.font = .systemFont(ofSize: 14.5)
            lbND.textColor = BangMauBCTD.chuChinh
            lbND.numberOfLines = 0
            ngan.addArrangedSubview(lbND)
        }

        if item.has_image {
            let iv = UIImageView()
            iv.contentMode = .scaleAspectFit
            iv.backgroundColor = BangMauBCTD.nenThePhu
            iv.layer.cornerRadius = 10
            iv.clipsToBounds = true
            iv.heightAnchor.constraint(equalToConstant: 200).isActive = true
            ngan.addArrangedSubview(iv)

            if let cached = boNhoAnh[item.id] {
                iv.image = cached
            } else {
                DichVuDongBo.dungChung.taiAnhGopY(id: item.id) { [weak self, weak iv] img in
                    guard let img else { return }
                    self?.boNhoAnh[item.id] = img
                    iv?.image = img
                }
            }
        }

        let hangNut = UIStackView()
        hangNut.axis = .horizontal
        hangNut.spacing = 10
        hangNut.addArrangedSubview(UIView())

        if !item.da_xem {
            let nutDoc = UIButton(type: .system)
            nutDoc.setTitle("✓ Đã xem", for: .normal)
            nutDoc.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
            nutDoc.addAction(UIAction { [weak self] _ in
                DichVuDongBo.dungChung.danhDauDaXemGopY(id: item.id) { _ in
                    self?.taiDanhSachGopY()
                }
            }, for: .touchUpInside)
            hangNut.addArrangedSubview(nutDoc)
        }

        let nutXoa = UIButton(type: .system)
        nutXoa.setTitle("🗑️ Xóa", for: .normal)
        nutXoa.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutXoa.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutXoa.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let ac = UIAlertController(title: "Xóa góp ý?", message: "Hành động này không thể hoàn tác.", preferredStyle: .alert)
            ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
            ac.addAction(UIAlertAction(title: "Xóa", style: .destructive) { _ in
                DichVuDongBo.dungChung.xoaGopY(id: item.id) { _ in
                    self.boNhoAnh.removeValue(forKey: item.id)
                    self.taiDanhSachGopY()
                }
            })
            self.present(ac, animated: true)
        }, for: .touchUpInside)
        hangNut.addArrangedSubview(nutXoa)
        ngan.addArrangedSubview(hangNut)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: the.topAnchor, constant: 12),
            ngan.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10),
            ngan.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -12)
        ])
        return the
    }

    private func dinhDangThoiGian(_ iso: String) -> String {
        let fmtIn = ISO8601DateFormatter()
        fmtIn.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = fmtIn.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
        guard let date else { return iso }
        let fmtOut = DateFormatter()
        fmtOut.locale = Locale(identifier: "vi_VN")
        fmtOut.dateFormat = "HH:mm · dd/MM/yyyy"
        return fmtOut.string(from: date)
    }

    private func hienThongBao(_ tieuDe: String, _ noiDung: String) {
        let ac = UIAlertController(title: tieuDe, message: noiDung, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "Đóng", style: .default))
        present(ac, animated: true)
    }
}
