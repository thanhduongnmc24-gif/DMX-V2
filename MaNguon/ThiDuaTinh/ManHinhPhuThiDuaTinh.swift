import UIKit
import UniformTypeIdentifiers
import Photos

final class ManHinhXemAnhPhongToVTB: UIViewController, UIScrollViewDelegate {
    private let anh: UIImage
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()

    init(anh: UIImage) {
        self.anh = anh
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        scrollView.delegate = self
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 4.0
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        imageView.image = anh
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(imageView)

        let nutDong = UIButton(type: .system)
        nutDong.setTitle("✕ Đóng", for: .normal)
        nutDong.titleLabel?.font = .systemFont(ofSize: 14, weight: .heavy)
        nutDong.backgroundColor = BangMauBCTD.vangSang
        nutDong.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutDong.layer.cornerRadius = 10
        nutDong.contentEdgeInsets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
        nutDong.translatesAutoresizingMaskIntoConstraints = false
        nutDong.addTarget(self, action: #selector(bamDong), for: .touchUpInside)
        view.addSubview(nutDong)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            imageView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            imageView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),

            nutDong.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            nutDong.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
        ])
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }
}


// MARK: - Màn Hình Tìm Kiếm Siêu Thị (Gõ tới đâu hiện tới đó + Lịch sử có nút Xóa + Chi tiết Doanh thu & Thi đua BOSS)

final class ManHinhTimSieuThiVTB: UIViewController, UITextFieldDelegate, UITableViewDataSource, UITableViewDelegate {

    private static let khoaLichSu = "dmx.vtbTinh.lichSuTimSieuThi"

    private let duLieuLK: DuLieuFileThiDuaTinh?
    private let duLieuRT: DuLieuFileThiDuaTinh?
    private let cheDoUuTien: CheDoDuLieuVTB
    private let chonTruocTenST: String?

    private var tatCaST: [DongSieuThiTinh] = []
    private var ketQuaLoc: [DongSieuThiTinh] = []
    private var lichSuTenST: [String] = []
    private var stDangXemChiTiet: DongSieuThiTinh?
    private var cheDoXemThiDuaST: CheDoDuLieuVTB = .luyKe

    private let oTimKiem = UITextField()
    private let cuonChiTiet = UIScrollView()
    private let khungChiTiet = UIView()
    private let nganChiTiet = UIStackView()
    private let hangTieuDeDS = UIStackView()
    private let nhanTieuDeDS = UILabel()
    private let nutXoaHetLichSu = UIButton(type: .system)
    private let bangDanhSach = UITableView(frame: .zero, style: .plain)

    init(duLieuLK: DuLieuFileThiDuaTinh?, duLieuRT: DuLieuFileThiDuaTinh?, cheDoUuTien: CheDoDuLieuVTB, chonTruocTenST: String? = nil) {
        self.duLieuLK = duLieuLK
        self.duLieuRT = duLieuRT
        self.cheDoUuTien = cheDoUuTien
        self.chonTruocTenST = chonTruocTenST
        self.cheDoXemThiDuaST = cheDoUuTien
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if #available(iOS 15.0, *), let sheet = sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 20
        }
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        view.backgroundColor = BangMauBCTD.nenTrang
        napDanhSachTatCaST()
        lichSuTenST = UserDefaults.standard.stringArray(forKey: Self.khoaLichSu) ?? []
        taoGiaoDien()

        if let ten = chonTruocTenST, let st = timST(theoTen: ten) {
            hienChiTiet(st, luuLichSu: true)
        } else {
            capNhatDanhSachHienThi()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if chonTruocTenST == nil {
            oTimKiem.becomeFirstResponder()
        }
    }

    private func napDanhSachTatCaST() {
        let nguonChinh = (cheDoUuTien == .luyKe ? (duLieuLK ?? duLieuRT) : (duLieuRT ?? duLieuLK))
        let nguonPhu = (cheDoUuTien == .luyKe ? duLieuRT : duLieuLK)
        var daCo = Set<String>()
        var ketQua: [DongSieuThiTinh] = []
        for ds in [nguonChinh?.sieuThi ?? [], nguonPhu?.sieuThi ?? []] {
            for st in ds {
                let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(st.tenST)
                if !khoa.isEmpty && !daCo.contains(khoa) {
                    daCo.insert(khoa)
                    ketQua.append(st)
                }
            }
        }
        tatCaST = ketQua
    }

    private func timST(theoTen ten: String) -> DongSieuThiTinh? {
        let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(ten)
        return tatCaST.first(where: { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenST) == khoa })
    }

    private func timSTTrongNguon(_ nguon: DuLieuFileThiDuaTinh?, cungVoi st: DongSieuThiTinh) -> DongSieuThiTinh? {
        guard let ds = nguon?.sieuThi else { return nil }
        if !st.maChiNhanh.isEmpty, let match = ds.first(where: { $0.maChiNhanh == st.maChiNhanh }) {
            return match
        }
        let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(st.tenST)
        return ds.first(where: { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenST) == khoa })
    }

    private func timThiDuaBOSS(_ nguon: DuLieuFileThiDuaTinh?, cungVoi st: DongSieuThiTinh) -> DongThiDuaSieuThi? {
        guard let ds = nguon?.thiDuaSieuThi else { return nil }
        if !st.maChiNhanh.isEmpty, let match = ds.first(where: { $0.maST == st.maChiNhanh }) {
            return match
        }
        let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(st.tenST)
        return ds.first(where: { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenST) == khoa })
    }

    private func taoGiaoDien() {
        // Header xanh ĐMX
        let header = UIView()
        header.backgroundColor = BangMauBCTD.xanhChuDao
        header.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)

        let lbTitle = UILabel()
        lbTitle.text = "🔍 Tìm Kiếm Siêu Thị"
        lbTitle.font = .systemFont(ofSize: 17, weight: .heavy)
        lbTitle.textColor = BangMauBCTD.vangSang
        lbTitle.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbTitle)

        let nutDong = UIButton(type: .system)
        nutDong.setTitle("Đóng", for: .normal)
        nutDong.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutDong.backgroundColor = BangMauBCTD.vangSang
        nutDong.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutDong.layer.cornerRadius = 9
        nutDong.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        nutDong.translatesAutoresizingMaskIntoConstraints = false
        nutDong.addTarget(self, action: #selector(bamDong), for: .touchUpInside)
        header.addSubview(nutDong)

        // Ô tìm kiếm gõ tới đâu hiện tới đó
        let khungTim = UIView()
        khungTim.backgroundColor = .white
        khungTim.layer.cornerRadius = 11
        khungTim.layer.borderWidth = 1.8
        khungTim.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        khungTim.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungTim)

        let icon = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)))
        icon.tintColor = BangMauBCTD.xanhChuDao
        icon.translatesAutoresizingMaskIntoConstraints = false
        khungTim.addSubview(icon)

        oTimKiem.placeholder = "Gõ tên siêu thị, mã CN, BOSS hoặc tỉnh..."
        oTimKiem.font = .systemFont(ofSize: 14.5, weight: .bold)
        oTimKiem.textColor = BangMauBCTD.chuChinh
        oTimKiem.clearButtonMode = .whileEditing
        oTimKiem.returnKeyType = .search
        oTimKiem.autocorrectionType = .no
        oTimKiem.delegate = self
        oTimKiem.addTarget(self, action: #selector(tuKhoaThayDoi), for: .editingChanged)
        oTimKiem.translatesAutoresizingMaskIntoConstraints = false
        khungTim.addSubview(oTimKiem)

        // Khung cuộn chi tiết siêu thị (chiếm toàn bộ phần dưới khi đang xem chi tiết 1 siêu thị)
        cuonChiTiet.alwaysBounceVertical = true
        cuonChiTiet.isHidden = true
        cuonChiTiet.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuonChiTiet)

        khungChiTiet.backgroundColor = BangMauBCTD.nenThe
        khungChiTiet.layer.cornerRadius = 14
        khungChiTiet.layer.borderWidth = 1.5
        khungChiTiet.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        khungChiTiet.translatesAutoresizingMaskIntoConstraints = false
        cuonChiTiet.addSubview(khungChiTiet)

        nganChiTiet.axis = .vertical
        nganChiTiet.spacing = 8
        nganChiTiet.translatesAutoresizingMaskIntoConstraints = false
        khungChiTiet.addSubview(nganChiTiet)

        // Thanh tiêu đề danh sách (Kết quả / Lịch sử + nút Xóa hết)
        nhanTieuDeDS.font = .systemFont(ofSize: 13, weight: .heavy)
        nhanTieuDeDS.textColor = BangMauBCTD.xanhChuDaoDam

        nutXoaHetLichSu.setTitle("Xóa hết", for: .normal)
        nutXoaHetLichSu.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutXoaHetLichSu.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutXoaHetLichSu.addTarget(self, action: #selector(bamXoaHetLichSu), for: .touchUpInside)

        hangTieuDeDS.addArrangedSubview(nhanTieuDeDS)
        hangTieuDeDS.addArrangedSubview(UIView())
        hangTieuDeDS.addArrangedSubview(nutXoaHetLichSu)
        hangTieuDeDS.axis = .horizontal
        hangTieuDeDS.alignment = .center
        hangTieuDeDS.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hangTieuDeDS)

        // Bảng danh sách kết quả / lịch sử
        bangDanhSach.backgroundColor = .white
        bangDanhSach.layer.cornerRadius = 12
        bangDanhSach.layer.borderWidth = 1
        bangDanhSach.layer.borderColor = BangMauBCTD.vienThe.cgColor
        bangDanhSach.keyboardDismissMode = .onDrag
        bangDanhSach.dataSource = self
        bangDanhSach.delegate = self
        bangDanhSach.separatorInset = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        bangDanhSach.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bangDanhSach)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            lbTitle.topAnchor.constraint(equalTo: header.topAnchor, constant: 16),
            lbTitle.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 16),
            lbTitle.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -14),

            nutDong.centerYAnchor.constraint(equalTo: lbTitle.centerYAnchor),
            nutDong.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -14),

            khungTim.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            khungTim.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungTim.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            khungTim.heightAnchor.constraint(equalToConstant: 44),

            icon.leadingAnchor.constraint(equalTo: khungTim.leadingAnchor, constant: 12),
            icon.centerYAnchor.constraint(equalTo: khungTim.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),

            oTimKiem.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            oTimKiem.trailingAnchor.constraint(equalTo: khungTim.trailingAnchor, constant: -8),
            oTimKiem.topAnchor.constraint(equalTo: khungTim.topAnchor),
            oTimKiem.bottomAnchor.constraint(equalTo: khungTim.bottomAnchor),

            // Khi xem chi tiết -> cuộn toàn bộ phần dưới khungTim
            cuonChiTiet.topAnchor.constraint(equalTo: khungTim.bottomAnchor, constant: 10),
            cuonChiTiet.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            cuonChiTiet.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            cuonChiTiet.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),

            khungChiTiet.topAnchor.constraint(equalTo: cuonChiTiet.contentLayoutGuide.topAnchor),
            khungChiTiet.leadingAnchor.constraint(equalTo: cuonChiTiet.contentLayoutGuide.leadingAnchor),
            khungChiTiet.trailingAnchor.constraint(equalTo: cuonChiTiet.contentLayoutGuide.trailingAnchor),
            khungChiTiet.bottomAnchor.constraint(equalTo: cuonChiTiet.contentLayoutGuide.bottomAnchor, constant: -12),
            khungChiTiet.widthAnchor.constraint(equalTo: cuonChiTiet.frameLayoutGuide.widthAnchor),

            nganChiTiet.topAnchor.constraint(equalTo: khungChiTiet.topAnchor, constant: 12),
            nganChiTiet.leadingAnchor.constraint(equalTo: khungChiTiet.leadingAnchor, constant: 12),
            nganChiTiet.trailingAnchor.constraint(equalTo: khungChiTiet.trailingAnchor, constant: -12),
            nganChiTiet.bottomAnchor.constraint(equalTo: khungChiTiet.bottomAnchor, constant: -12),

            // Khi tìm kiếm / xem lịch sử -> danh sách chiếm toàn bộ phần dưới khungTim
            hangTieuDeDS.topAnchor.constraint(equalTo: khungTim.bottomAnchor, constant: 10),
            hangTieuDeDS.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            hangTieuDeDS.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            bangDanhSach.topAnchor.constraint(equalTo: hangTieuDeDS.bottomAnchor, constant: 8),
            bangDanhSach.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            bangDanhSach.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            bangDanhSach.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10)
        ])
    }

    private var dangCoTuKhoa: Bool {
        !(oTimKiem.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @objc private func tuKhoaThayDoi() {
        // Khi gõ tìm mới -> tự quay lại danh sách kết quả ngay
        cuonChiTiet.isHidden = true
        hangTieuDeDS.isHidden = false
        bangDanhSach.isHidden = false
        capNhatDanhSachHienThi()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    private func capNhatDanhSachHienThi() {
        let raw = (oTimKiem.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty {
            ketQuaLoc = []
            nhanTieuDeDS.text = lichSuTenST.isEmpty ? "🕒 Chưa có lịch sử tìm siêu thị" : "🕒 Lịch sử đã tìm (\(lichSuTenST.count))"
            nutXoaHetLichSu.isHidden = lichSuTenST.isEmpty
        } else {
            let normQ = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(raw)
            let tokens = normQ.split(separator: " ").map(String.init)
            ketQuaLoc = tatCaST.filter { st in
                let hay = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem("\(st.tenST) \(st.maChiNhanh) \(st.boss) \(st.tinh) \(st.kenhXepHang)")
                return tokens.allSatisfy { hay.contains($0) }
            }
            nhanTieuDeDS.text = "🔎 Kết quả tìm thấy (\(ketQuaLoc.count) siêu thị)"
            nutXoaHetLichSu.isHidden = true
        }
        bangDanhSach.reloadData()
    }

    private func luuVaoLichSu(_ tenST: String) {
        let khoaMoi = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(tenST)
        lichSuTenST.removeAll { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0) == khoaMoi }
        lichSuTenST.insert(tenST, at: 0)
        if lichSuTenST.count > 25 {
            lichSuTenST = Array(lichSuTenST.prefix(25))
        }
        UserDefaults.standard.set(lichSuTenST, forKey: Self.khoaLichSu)
    }

    private func hienChiTiet(_ st: DongSieuThiTinh, luuLichSu: Bool) {
        stDangXemChiTiet = st
        if luuLichSu {
            luuVaoLichSu(st.tenST)
        }
        view.endEditing(true)
        veNoiDungChiTiet(st)

        cuonChiTiet.isHidden = false
        hangTieuDeDS.isHidden = true
        bangDanhSach.isHidden = true
        cuonChiTiet.setContentOffset(.zero, animated: false)
    }

    private func veNoiDungChiTiet(_ st: DongSieuThiTinh) {
        nganChiTiet.arrangedSubviews.forEach {
            nganChiTiet.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let lk = timSTTrongNguon(duLieuLK, cungVoi: st)
        let rt = timSTTrongNguon(duLieuRT, cungVoi: st)
        let bossLK = timThiDuaBOSS(duLieuLK, cungVoi: st)
        let bossRT = timThiDuaBOSS(duLieuRT, cungVoi: st)

        // Hàng nút quay lại lịch sử + Copy
        let nutQuayLai = UIButton(type: .system)
        nutQuayLai.setTitle("← Lịch sử / Tìm khác", for: .normal)
        nutQuayLai.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutQuayLai.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutQuayLai.addTarget(self, action: #selector(bamAnChiTiet), for: .touchUpInside)

        let nutCopy = UIButton(type: .system)
        nutCopy.setTitle("📋 Copy đầy đủ", for: .normal)
        nutCopy.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nutCopy.backgroundColor = BangMauBCTD.xanhChuDao
        nutCopy.setTitleColor(.white, for: .normal)
        nutCopy.layer.cornerRadius = 7
        nutCopy.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nutCopy.setContentHuggingPriority(.required, for: .horizontal)
        nutCopy.addTarget(self, action: #selector(bamCopyChiTietST), for: .touchUpInside)

        let hangTren = UIStackView(arrangedSubviews: [nutQuayLai, UIView(), nutCopy])
        hangTren.axis = .horizontal
        hangTren.alignment = .center
        nganChiTiet.addArrangedSubview(hangTren)

        let lbTen = UILabel()
        lbTen.text = st.tenST
        lbTen.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbTen.textColor = BangMauBCTD.xanhChuDaoDam
        lbTen.numberOfLines = 0
        nganChiTiet.addArrangedSubview(lbTen)

        let lbMeta = UILabel()
        lbMeta.text = "Tỉnh: \(st.tinh)  •  Kênh: \(st.kenhXepHang)  •  Mã CN: \(st.maChiNhanh.isEmpty ? "—" : st.maChiNhanh)\nBOSS: \(st.boss.isEmpty ? "—" : st.boss)"
        lbMeta.font = .systemFont(ofSize: 12.5, weight: .semibold)
        lbMeta.textColor = BangMauBCTD.chuPhu
        lbMeta.numberOfLines = 0
        nganChiTiet.addArrangedSubview(lbMeta)

        // 1. Thẻ Doanh thu (Lũy kế & Realtime)
        func taoDongDoanhThu(tieuDe: String, duLieu: DongSieuThiTinh, laLK: Bool) -> UIView {
            let box = UIView()
            let mauChu: UIColor
            let mauNen: UIColor
            switch duLieu.loaiXepHang {
            case .top:
                mauChu = BangMauBCTD.xanhDatChu
                mauNen = BangMauBCTD.xanhDatNenDong
            case .bottom:
                mauChu = BangMauBCTD.doYeuChu
                mauNen = BangMauBCTD.doYeuNenDong
            case .giua:
                mauChu = BangMauBCTD.xanhChuDaoDam
                mauNen = BangMauBCTD.nenThePhu
            }
            box.backgroundColor = mauNen
            box.layer.cornerRadius = 9
            box.layer.borderWidth = 1
            box.layer.borderColor = mauChu.withAlphaComponent(0.35).cgColor

            let xhStr = duLieu.slSTTrongKenh > 0 ? "\(duLieu.xepHangSo)/\(duLieu.slSTTrongKenh)" : "\(duLieu.xepHangSo)"
            let dk1 = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(duLieu.dkHTChinh)
            let dk2Str = (laLK && duLieu.dkHTPhu != nil) ? "  •  DK 111%: \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(duLieu.dkHTPhu!))" : ""
            let xhLabel = duLieu.loaiXepHang == .giua ? "Trung bình" : duLieu.loaiXepHang.nhanHienThi

            let lb = UILabel()
            lb.text = "\(tieuDe) (Doanh thu): XH \(xhStr) (\(xhLabel))\n\(laLK ? "DK HT T12" : "DK % HT"): \(dk1)\(dk2Str)"
            lb.font = .systemFont(ofSize: 12.5, weight: .bold)
            lb.textColor = mauChu
            lb.numberOfLines = 0
            lb.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(lb)
            NSLayoutConstraint.activate([
                lb.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
                lb.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
                lb.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
                lb.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8)
            ])
            return box
        }

        if let lk = lk {
            nganChiTiet.addArrangedSubview(taoDongDoanhThu(tieuDe: "📊 Lũy kế", duLieu: lk, laLK: true))
        }
        if let rt = rt {
            nganChiTiet.addArrangedSubview(taoDongDoanhThu(tieuDe: "⚡ Realtime", duLieu: rt, laLK: false))
        }

        // 2. Thẻ Số môn hoàn thành & Thi đua từng môn (Sheet BOSS / RT_THIDUA)
        if bossLK != nil || bossRT != nil {
            let lbSec = UILabel()
            lbSec.text = "🏆 THI ĐUA NGÀNH HÀNG SIÊU THỊ (SHEET BOSS)"
            lbSec.font = .systemFont(ofSize: 13, weight: .heavy)
            lbSec.textColor = BangMauBCTD.xanhChuDaoDam
            nganChiTiet.addArrangedSubview(lbSec)

            // Tóm tắt số môn hoàn thành (cả LK & RT nếu có)
            func taoTheSoMon(nhan: String, td: DongThiDuaSieuThi) -> UIView {
                let box = UIView()
                let mau: UIColor
                let nen: UIColor
                let xhNorm = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(td.xepHangThiDua)
                if xhNorm.contains("top") {
                    mau = BangMauBCTD.xanhDatChu
                    nen = BangMauBCTD.xanhDatNenDong
                } else if xhNorm.contains("bot") {
                    mau = BangMauBCTD.doYeuChu
                    nen = BangMauBCTD.doYeuNenDong
                } else {
                    mau = BangMauBCTD.xanhChuDaoDam
                    nen = BangMauBCTD.vangKhaNenDong
                }
                box.backgroundColor = nen
                box.layer.cornerRadius = 9
                box.layer.borderWidth = 1
                box.layer.borderColor = mau.withAlphaComponent(0.4).cgColor

                let tyLeStr = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(td.tyLeDat)
                let xhStr = (td.xhST > 0 && td.slST > 0) ? "  •  XH Thi đua: \(td.xhST)/\(td.slST)" : ""
                let xhBadge = td.xepHangThiDua.isEmpty ? "" : " (\(td.xepHangThiDua))"

                let lb = UILabel()
                lb.text = "\(nhan): Đạt \(td.soNHDat)/\(td.tongNH) môn (\(tyLeStr))\(xhStr)\(xhBadge)"
                lb.font = .systemFont(ofSize: 13, weight: .heavy)
                lb.textColor = mau
                lb.numberOfLines = 0
                lb.translatesAutoresizingMaskIntoConstraints = false
                box.addSubview(lb)
                NSLayoutConstraint.activate([
                    lb.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
                    lb.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
                    lb.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
                    lb.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8)
                ])
                return box
            }

            if let bLK = bossLK {
                nganChiTiet.addArrangedSubview(taoTheSoMon(nhan: "📊 Lũy kế", td: bLK))
            }
            if let bRT = bossRT {
                nganChiTiet.addArrangedSubview(taoTheSoMon(nhan: "⚡ Realtime", td: bRT))
            }

            // Nếu có cả 2 file LK & RT -> cho chọn nhanh xem chi tiết môn của LK hoặc RT
            if bossLK != nil && bossRT != nil {
                let segTD = UISegmentedControl(items: ["Môn Lũy kế (\(bossLK!.soNHDat)/\(bossLK!.tongNH))", "Môn Realtime (\(bossRT!.soNHDat)/\(bossRT!.tongNH))"])
                segTD.selectedSegmentIndex = cheDoXemThiDuaST.rawValue
                segTD.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
                segTD.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .selected)
                segTD.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
                segTD.addTarget(self, action: #selector(doiCheDoThiDuaST(_:)), for: .valueChanged)
                nganChiTiet.addArrangedSubview(segTD)
            }

            let tdDangXem: DongThiDuaSieuThi?
            if cheDoXemThiDuaST == .luyKe {
                tdDangXem = bossLK ?? bossRT
            } else {
                tdDangXem = bossRT ?? bossLK
            }

            if let td = tdDangXem, !td.cacMon.isEmpty {
                nganChiTiet.addArrangedSubview(taoBangCacMonCuaST(td))
            }
        }
    }

    private func taoBangCacMonCuaST(_ td: DongThiDuaSieuThi) -> UIView {
        let box = UIView()
        box.backgroundColor = .white
        box.layer.cornerRadius = 11
        box.layer.borderWidth = 1
        box.layer.borderColor = BangMauBCTD.vienThe.cgColor
        box.clipsToBounds = true

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 0
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor)
        ])

        let dsMon = td.cacMon.sorted { $0.phanTram > $1.phanTram }
        for (idx, mon) in dsMon.enumerated() {
            let dong = UIView()
            let pct = mon.phanTram
            let mauChinh: UIColor
            let nhanTT: String
            let nenDong: UIColor
            if pct >= 1.0 {
                mauChinh = BangMauBCTD.xanhDatChu
                nhanTT = "Đạt"
                nenDong = BangMauBCTD.xanhDatNenDong
            } else if pct >= 0.70 {
                mauChinh = BangMauBCTD.vangKhaChu
                nhanTT = "Kéo môn"
                nenDong = BangMauBCTD.vangKhaNenDong
            } else if pct <= 0.00001 {
                mauChinh = BangMauBCTD.doYeuChu
                nhanTT = "0%"
                nenDong = BangMauBCTD.doYeuNenDong
            } else if pct < 0.50 {
                mauChinh = BangMauBCTD.doYeuChu
                nhanTT = "<50%"
                nenDong = UIColor(red: 1.0, green: 0.94, blue: 0.94, alpha: 1.0)
            } else {
                mauChinh = BangMauBCTD.xanhChuDaoDam
                nhanTT = "50-69%"
                nenDong = (idx % 2 == 0) ? .white : BangMauBCTD.nenThePhu
            }
            dong.backgroundColor = nenDong

            let lbTen = UILabel()
            lbTen.text = mon.tenMon
            lbTen.font = .systemFont(ofSize: 12.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh
            lbTen.numberOfLines = 2

            let lbPct = UILabel()
            lbPct.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(pct)
            lbPct.font = .systemFont(ofSize: 13, weight: .heavy)
            lbPct.textColor = mauChinh
            lbPct.textAlignment = .right
            lbPct.setContentHuggingPriority(.required, for: .horizontal)
            lbPct.setContentCompressionResistancePriority(.required, for: .horizontal)

            let pill = UILabel()
            pill.text = " \(nhanTT) "
            pill.font = .systemFont(ofSize: 10.5, weight: .heavy)
            pill.textColor = .white
            pill.backgroundColor = mauChinh
            pill.layer.cornerRadius = 5
            pill.clipsToBounds = true
            pill.textAlignment = .center
            pill.setContentHuggingPriority(.required, for: .horizontal)
            pill.widthAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
            pill.heightAnchor.constraint(equalToConstant: 19).isActive = true

            let hang = UIStackView(arrangedSubviews: [lbTen, lbPct, pill])
            hang.axis = .horizontal
            hang.spacing = 6
            hang.alignment = .center
            hang.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(hang)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 7),
                hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 10),
                hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -7),

                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])
            st.addArrangedSubview(dong)
        }
        return box
    }

    @objc private func doiCheDoThiDuaST(_ sender: UISegmentedControl) {
        cheDoXemThiDuaST = CheDoDuLieuVTB(rawValue: sender.selectedSegmentIndex) ?? .luyKe
        if let st = stDangXemChiTiet {
            veNoiDungChiTiet(st)
        }
    }

    @objc private func bamAnChiTiet() {
        cuonChiTiet.isHidden = true
        hangTieuDeDS.isHidden = false
        bangDanhSach.isHidden = false
        stDangXemChiTiet = nil
        capNhatDanhSachHienThi()
    }

    @objc private func bamCopyChiTietST() {
        guard let st = stDangXemChiTiet else { return }
        let lk = timSTTrongNguon(duLieuLK, cungVoi: st)
        let rt = timSTTrongNguon(duLieuRT, cungVoi: st)
        let bossLK = timThiDuaBOSS(duLieuLK, cungVoi: st)
        let bossRT = timThiDuaBOSS(duLieuRT, cungVoi: st)

        var lines: [String] = [
            "🏪 \(st.tenST)",
            "Tỉnh: \(st.tinh) | Kênh: \(st.kenhXepHang) | Mã CN: \(st.maChiNhanh)",
            "BOSS: \(st.boss)"
        ]
        if let lk = lk {
            let xh = lk.slSTTrongKenh > 0 ? "\(lk.xepHangSo)/\(lk.slSTTrongKenh)" : "\(lk.xepHangSo)"
            let dk1 = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(lk.dkHTChinh)
            let dk2 = lk.dkHTPhu.map { " | DK 111%: \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So($0))" } ?? ""
            lines.append("📊 Doanh thu LK: XH \(xh) (\(lk.loaiXepHang.nhanHienThi)) | DK T12: \(dk1)\(dk2)")
        }
        if let rt = rt {
            let xh = rt.slSTTrongKenh > 0 ? "\(rt.xepHangSo)/\(rt.slSTTrongKenh)" : "\(rt.xepHangSo)"
            let dk1 = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(rt.dkHTChinh)
            lines.append("⚡ Doanh thu RT: XH \(xh) (\(rt.loaiXepHang.nhanHienThi)) | DK % HT: \(dk1)")
        }
        if let bLK = bossLK {
            let xhTD = (bLK.xhST > 0 && bLK.slST > 0) ? " | XH TD: \(bLK.xhST)/\(bLK.slST)" : ""
            lines.append("🏆 Thi đua LK: Đạt \(bLK.soNHDat)/\(bLK.tongNH) môn (\(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(bLK.tyLeDat)))\(xhTD)")
        }
        if let bRT = bossRT {
            lines.append("🏆 Thi đua RT: Đạt \(bRT.soNHDat)/\(bRT.tongNH) môn (\(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(bRT.tyLeDat)))")
        }
        let tdChiTiet = (cheDoXemThiDuaST == .luyKe) ? (bossLK ?? bossRT) : (bossRT ?? bossLK)
        if let td = tdChiTiet, !td.cacMon.isEmpty {
            lines.append("")
            lines.append("📋 Chi tiết các môn thi đua:")
            for m in td.cacMon.sorted(by: { $0.phanTram > $1.phanTram }) {
                lines.append("- \(m.tenMon): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(m.phanTram))")
            }
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
    }

    @objc private func bamXoaHetLichSu() {
        lichSuTenST = []
        UserDefaults.standard.set(lichSuTenST, forKey: Self.khoaLichSu)
        capNhatDanhSachHienThi()
    }

    @objc private func bamXoaMotMucLichSu(_ sender: UIButton) {
        let idx = sender.tag
        guard idx >= 0 && idx < lichSuTenST.count else { return }
        lichSuTenST.remove(at: idx)
        UserDefaults.standard.set(lichSuTenST, forKey: Self.khoaLichSu)
        capNhatDanhSachHienThi()
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    // MARK: - UITableViewDataSource / Delegate
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        dangCoTuKhoa ? ketQuaLoc.count : lichSuTenST.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellTimSTVTB"
        let cell = tableView.dequeueReusableCell(withIdentifier: id) ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        cell.selectionStyle = .default
        cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        cell.textLabel?.textColor = BangMauBCTD.chuChinh
        cell.textLabel?.numberOfLines = 2
        cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .medium)
        cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu

        let nguonTD = (cheDoUuTien == .luyKe ? (duLieuLK ?? duLieuRT) : (duLieuRT ?? duLieuLK))

        if dangCoTuKhoa {
            let st = ketQuaLoc[indexPath.row]
            cell.textLabel?.text = st.tenST
            let xh = st.slSTTrongKenh > 0 ? "\(st.xepHangSo)/\(st.slSTTrongKenh)" : "\(st.xepHangSo)"
            let dk = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(st.dkHTChinh)
            let td = timThiDuaBOSS(nguonTD, cungVoi: st)
            let monStr = td.map { " • Đạt \($0.soNHDat)/\($0.tongNH) môn" } ?? ""
            cell.detailTextLabel?.text = "\(st.tinh) • \(st.kenhXepHang) • XH \(xh) • \(dk)\(monStr)"
            cell.accessoryView = nil
            cell.accessoryType = .disclosureIndicator
        } else {
            let ten = lichSuTenST[indexPath.row]
            cell.textLabel?.text = ten
            if let st = timST(theoTen: ten) {
                let xh = st.slSTTrongKenh > 0 ? "\(st.xepHangSo)/\(st.slSTTrongKenh)" : "\(st.xepHangSo)"
                let dk = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(st.dkHTChinh)
                let td = timThiDuaBOSS(nguonTD, cungVoi: st)
                let monStr = td.map { " • Đạt \($0.soNHDat)/\($0.tongNH) môn" } ?? ""
                cell.detailTextLabel?.text = "\(st.tinh) • \(st.kenhXepHang) • XH \(xh) • \(dk)\(monStr)"
            } else {
                cell.detailTextLabel?.text = "Chạm để xem chi tiết"
            }
            let nutXoa = UIButton(type: .system)
            nutXoa.setTitle("✕ Xóa", for: .normal)
            nutXoa.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            nutXoa.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
            nutXoa.backgroundColor = BangMauBCTD.doYeuNenDong
            nutXoa.layer.cornerRadius = 7
            nutXoa.frame = CGRect(x: 0, y: 0, width: 58, height: 28)
            nutXoa.tag = indexPath.row
            nutXoa.addTarget(self, action: #selector(bamXoaMotMucLichSu(_:)), for: .touchUpInside)
            cell.accessoryView = nutXoa
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if dangCoTuKhoa {
            let st = ketQuaLoc[indexPath.row]
            hienChiTiet(st, luuLichSu: true)
        } else {
            let ten = lichSuTenST[indexPath.row]
            if let st = timST(theoTen: ten) {
                hienChiTiet(st, luuLichSu: true)
            }
        }
    }
}
