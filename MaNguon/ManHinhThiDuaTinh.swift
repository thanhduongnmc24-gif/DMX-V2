import UIKit
import UniformTypeIdentifiers
import Photos

final class ManHinhThiDuaTinh: UIViewController, UIDocumentPickerDelegate, UITextFieldDelegate, UIScrollViewDelegate {

    enum LoaiFileChon {
        case luyKe
        case realtime
    }

    enum TabCon: Int {
        case vtb = 0
        case xepHangTinh = 1
        case thiDua = 2
    }

    enum BoLocSieuThi: Int {
        case tatCa = 0
        case top35 = 1
        case bot35 = 2
    }

    // Khoá lưu trữ cục bộ
    static let khoaTinhDaChon = "dmx.vtbTinh.tinhDangChon"
    static let nhanTatCaTinh = "Tất cả tỉnh"
    static let khoaTenFileLK = "dmx.vtbTinh.tenFileLK"
    static let khoaTenFileRT = "dmx.vtbTinh.tenFileRT"
    static let khoaLinkGSheetLK = "dmx.vtbTinh.linkGSheetLK"
    static let khoaLinkGSheetRT = "dmx.vtbTinh.linkGSheetRT"

    // Trạng thái dữ liệu
    var duLieuLK: DuLieuFileThiDuaTinh?
    var duLieuRT: DuLieuFileThiDuaTinh?
    var loaiFileDangMoPicker: LoaiFileChon = .luyKe
    var cheDoHienTai: CheDoDuLieuVTB = .luyKe
    var tabConHienTai: TabCon = .vtb
    var boLocSTHienTai: BoLocSieuThi = .tatCa
    var kenhSieuThiDangChon: String = "ALL" // "ALL", "DIEN_MAY", hoặc tên kênh cụ thể
    var anhSieuThiHienTai: UIImage?
    var danhSachSTDangHien: [DongSieuThiTinh] = []
    var xepHang7TinhTheoQD: Bool = false
    enum CheDoTabThiDua: Int {
        case thiDuaTinh = 0
        case xepHangThiDua = 1
        case xepHangDoanhThu = 2
        case locTheoMon = 3
    }
    var cheDoTabThiDua: CheDoTabThiDua = .thiDuaTinh
    var monThiDuaDangChon: String = ""
    var boLocTopBotMon: Int = 0 // 0: Tất cả, 1: Top, 2: Bottom
    var kenhLocMonDangChon: String = "ALL"

    // UI chính
    let khungGhimTinh = UIView()
    let khungGhimMon = UIView()
    let nutComboMonGhim = UIButton(type: .system)
    weak var nutComboMonTrongNoiDung: UIButton?
    let cuonChinh = UIScrollView()
    let nganChinh = UIStackView()

    // Khung nguồn dữ liệu (hiển thị trong bảng modal khi bấm nút Nguồn)
    let khungNguon = UIView()
    let nutMoNguon = UIButton(type: .system)
    weak var hopThoaiNguon: UIViewController?
    let nhanFileLK = UILabel()
    let nhanFileRT = UILabel()
    let oLinkGSheetLK = UITextField()
    let oLinkGSheetRT = UITextField()
    let nhanTrangThaiNguon = UILabel()
    let vongQuayTai = UIActivityIndicatorView(style: .medium)

    // Thanh điều khiển: Chế độ + Gõ tỉnh + Chip tỉnh + 3 Tab con
    let segCheDo = UISegmentedControl(items: ["📊 Lũy kế", "⚡ Realtime"])
    var tinhDangChon: String = "Quảng Ngãi"
    let nutComboTinh = UIButton(type: .system)
    let segTabCon = UISegmentedControl(items: ["1. VTB", "2. XH 7 Tỉnh", "3. Thi đua"])

    // Khu vực nội dung kết quả
    let nganNoiDung = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        taoGiaoDien()
        napTrangThaiVaFileDaLuu()
    }

    // MARK: - Đường Dẫn Lưu File Cục Bộ
    static func thuMucLuuTru() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("DMX_ThiDuaTinh", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func duongDanFileLuu(_ loai: LoaiFileChon) -> URL {
        let ten = (loai == .luyKe) ? "vtb_luy_ke.xlsx" : "vtb_realtime.xlsx"
        return thuMucLuuTru().appendingPathComponent(ten)
    }

    // MARK: - Dựng Giao Diện
    func taoGiaoDien() {
        // Thanh cố định trên cùng: Hàng 1 (Chọn Tỉnh + Nguồn) & Hàng 2 (Lũy kế / Realtime + Tìm ST) sát nhau tiết kiệm diện tích
        khungGhimTinh.backgroundColor = BangMauBCTD.nenTrang
        khungGhimTinh.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungGhimTinh)

        nutComboTinh.backgroundColor = BangMauBCTD.nenThe
        nutComboTinh.layer.cornerRadius = 10
        nutComboTinh.layer.borderWidth = 1.3
        nutComboTinh.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.45).cgColor
        nutComboTinh.contentHorizontalAlignment = .fill
        nutComboTinh.contentEdgeInsets = UIEdgeInsets(top: 7, left: 11, bottom: 7, right: 11)
        nutComboTinh.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutComboTinh.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutComboTinh.showsMenuAsPrimaryAction = true

        nutMoNguon.setTitle("📂 Nguồn", for: .normal)
        nutMoNguon.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        nutMoNguon.backgroundColor = BangMauBCTD.xanhChuDao
        nutMoNguon.setTitleColor(.white, for: .normal)
        nutMoNguon.layer.cornerRadius = 10
        nutMoNguon.contentEdgeInsets = UIEdgeInsets(top: 7, left: 11, bottom: 7, right: 11)
        nutMoNguon.setContentHuggingPriority(.required, for: .horizontal)
        nutMoNguon.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutMoNguon.addTarget(self, action: #selector(bamMoNguonDuLieu), for: .touchUpInside)

        let hangGhimTinh = UIStackView(arrangedSubviews: [nutComboTinh, nutMoNguon])
        hangGhimTinh.axis = .horizontal
        hangGhimTinh.spacing = 8
        hangGhimTinh.alignment = .fill

        // Chuyển Lũy kế / Realtime + Nút Tìm kiếm Siêu thị (đặt sát dưới hàng chọn Tỉnh)
        segCheDo.selectedSegmentIndex = 0
        segCheDo.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segCheDo.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 13, weight: .bold)], for: .selected)
        segCheDo.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 13, weight: .semibold)], for: .normal)
        segCheDo.addTarget(self, action: #selector(doiCheDo), for: .valueChanged)

        let nutTimST = UIButton(type: .system)
        nutTimST.setTitle("🔍 Tìm ST", for: .normal)
        nutTimST.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        nutTimST.backgroundColor = BangMauBCTD.vangSang
        nutTimST.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutTimST.layer.cornerRadius = 9
        nutTimST.layer.borderWidth = 1.2
        nutTimST.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutTimST.contentEdgeInsets = UIEdgeInsets(top: 6, left: 11, bottom: 6, right: 11)
        nutTimST.setContentHuggingPriority(.required, for: .horizontal)
        nutTimST.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutTimST.addTarget(self, action: #selector(bamMoTimSieuThi), for: .touchUpInside)

        let hangCheDo = UIStackView(arrangedSubviews: [segCheDo, nutTimST])
        hangCheDo.axis = .horizontal
        hangCheDo.spacing = 8
        hangCheDo.alignment = .fill

        let nganGhimTren = UIStackView(arrangedSubviews: [hangGhimTinh, hangCheDo])
        nganGhimTren.axis = .vertical
        nganGhimTren.spacing = 6
        nganGhimTren.translatesAutoresizingMaskIntoConstraints = false
        khungGhimTinh.addSubview(nganGhimTren)

        let vachDuoiTinh = UIView()
        vachDuoiTinh.backgroundColor = BangMauBCTD.vienThe
        vachDuoiTinh.translatesAutoresizingMaskIntoConstraints = false
        khungGhimTinh.addSubview(vachDuoiTinh)

        cuonChinh.alwaysBounceVertical = true
        cuonChinh.keyboardDismissMode = .onDrag
        cuonChinh.clipsToBounds = true
        cuonChinh.delegate = self
        cuonChinh.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuonChinh)

        nganChinh.axis = .vertical
        nganChinh.spacing = 10
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        cuonChinh.addSubview(nganChinh)

        // Thanh ghim chọn môn thi đua (chỉ hiện khi đang ở Thi đua -> Lọc theo môn và cuộn qua ô chọn môn)
        khungGhimMon.backgroundColor = BangMauBCTD.nenTrang
        khungGhimMon.isHidden = true
        khungGhimMon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungGhimMon)

        nutComboMonGhim.backgroundColor = BangMauBCTD.nenThe
        nutComboMonGhim.layer.cornerRadius = 10
        nutComboMonGhim.layer.borderWidth = 1.4
        nutComboMonGhim.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.55).cgColor
        nutComboMonGhim.contentHorizontalAlignment = .fill
        nutComboMonGhim.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        nutComboMonGhim.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutComboMonGhim.titleLabel?.lineBreakMode = .byTruncatingTail
        nutComboMonGhim.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutComboMonGhim.showsMenuAsPrimaryAction = true
        nutComboMonGhim.translatesAutoresizingMaskIntoConstraints = false
        khungGhimMon.addSubview(nutComboMonGhim)

        let vachDuoiMon = UIView()
        vachDuoiMon.backgroundColor = BangMauBCTD.vienThe
        vachDuoiMon.translatesAutoresizingMaskIntoConstraints = false
        khungGhimMon.addSubview(vachDuoiMon)

        NSLayoutConstraint.activate([
            khungGhimTinh.topAnchor.constraint(equalTo: view.topAnchor),
            khungGhimTinh.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungGhimTinh.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            nganGhimTren.topAnchor.constraint(equalTo: khungGhimTinh.topAnchor, constant: 6),
            nganGhimTren.leadingAnchor.constraint(equalTo: khungGhimTinh.leadingAnchor, constant: 12),
            nganGhimTren.trailingAnchor.constraint(equalTo: khungGhimTinh.trailingAnchor, constant: -12),
            nganGhimTren.bottomAnchor.constraint(equalTo: khungGhimTinh.bottomAnchor, constant: -6),

            vachDuoiTinh.leadingAnchor.constraint(equalTo: khungGhimTinh.leadingAnchor),
            vachDuoiTinh.trailingAnchor.constraint(equalTo: khungGhimTinh.trailingAnchor),
            vachDuoiTinh.bottomAnchor.constraint(equalTo: khungGhimTinh.bottomAnchor),
            vachDuoiTinh.heightAnchor.constraint(equalToConstant: 0.8),

            cuonChinh.topAnchor.constraint(equalTo: khungGhimTinh.bottomAnchor),
            cuonChinh.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuonChinh.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuonChinh.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            khungGhimMon.topAnchor.constraint(equalTo: khungGhimTinh.bottomAnchor),
            khungGhimMon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungGhimMon.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            nutComboMonGhim.topAnchor.constraint(equalTo: khungGhimMon.topAnchor, constant: 6),
            nutComboMonGhim.leadingAnchor.constraint(equalTo: khungGhimMon.leadingAnchor, constant: 12),
            nutComboMonGhim.trailingAnchor.constraint(equalTo: khungGhimMon.trailingAnchor, constant: -12),
            nutComboMonGhim.bottomAnchor.constraint(equalTo: khungGhimMon.bottomAnchor, constant: -6),

            vachDuoiMon.leadingAnchor.constraint(equalTo: khungGhimMon.leadingAnchor),
            vachDuoiMon.trailingAnchor.constraint(equalTo: khungGhimMon.trailingAnchor),
            vachDuoiMon.bottomAnchor.constraint(equalTo: khungGhimMon.bottomAnchor),
            vachDuoiMon.heightAnchor.constraint(equalToConstant: 0.8),

            nganChinh.topAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.topAnchor, constant: 8),
            nganChinh.leadingAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.leadingAnchor, constant: 12),
            nganChinh.trailingAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.trailingAnchor, constant: -12),
            nganChinh.bottomAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.bottomAnchor, constant: -24),
            nganChinh.widthAnchor.constraint(equalTo: cuonChinh.frameLayoutGuide.widthAnchor, constant: -24)
        ])

        taoKhungNguonDuLieu()
        taoKhungDieuKhien()

        nganNoiDung.axis = .vertical
        nganNoiDung.spacing = 12
        nganChinh.addArrangedSubview(nganNoiDung)
    }

    func taoKhungNguonDuLieu() {
        khungNguon.backgroundColor = BangMauBCTD.nenThe
        khungNguon.layer.cornerRadius = 14
        khungNguon.layer.borderWidth = 1.2
        khungNguon.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        khungNguon.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: khungNguon.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: khungNguon.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: khungNguon.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: khungNguon.bottomAnchor, constant: -12)
        ])

        // Dòng tiêu đề + vòng quay tải trong bảng modal
        let lbTitle = UILabel()
        lbTitle.text = "Chọn file Excel (.xlsx) hoặc dán link Google Sheet"
        lbTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
        lbTitle.textColor = BangMauBCTD.xanhChuDaoDam
        lbTitle.numberOfLines = 0

        vongQuayTai.hidesWhenStopped = true
        vongQuayTai.color = BangMauBCTD.xanhChuDao

        let hangTieuDe = UIStackView(arrangedSubviews: [lbTitle, vongQuayTai])
        hangTieuDe.axis = .horizontal
        hangTieuDe.alignment = .center
        hangTieuDe.spacing = 8
        stack.addArrangedSubview(hangTieuDe)

        // 2 nút chọn file Excel: Lũy kế & Realtime
        let nutChonLK = taoNutChinh(tieuDe: "📊 Nhập Excel Lũy kế", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutChonLK.addTarget(self, action: #selector(bamChonFileLK), for: .touchUpInside)

        let nutChonRT = taoNutChinh(tieuDe: "⚡ Nhập Excel Realtime", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutChonRT.addTarget(self, action: #selector(bamChonFileRT), for: .touchUpInside)

        let hangNutExcel = UIStackView(arrangedSubviews: [nutChonLK, nutChonRT])
        hangNutExcel.axis = .horizontal
        hangNutExcel.spacing = 8
        hangNutExcel.distribution = .fillEqually
        stack.addArrangedSubview(hangNutExcel)

        // Trạng thái 2 file đã nạp
        nhanFileLK.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanFileLK.textColor = BangMauBCTD.chuPhu
        nhanFileLK.text = "Lũy kế: Chưa chọn file (.xlsx)"
        nhanFileLK.numberOfLines = 0

        nhanFileRT.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanFileRT.textColor = BangMauBCTD.chuPhu
        nhanFileRT.text = "Realtime: Chưa chọn file (.xlsx)"
        nhanFileRT.numberOfLines = 0

        let khungTenFile = UIStackView(arrangedSubviews: [nhanFileLK, nhanFileRT])
        khungTenFile.axis = .vertical
        khungTenFile.spacing = 4
        stack.addArrangedSubview(khungTenFile)

        // Chừa sẵn chỗ nhập Link Google Sheet (Lũy kế & Realtime)
        let lbGSheet = UILabel()
        lbGSheet.text = "🔗 Link Google Sheet (tùy chọn — dán link để tải trực tiếp)"
        lbGSheet.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbGSheet.textColor = BangMauBCTD.chuChinh
        lbGSheet.numberOfLines = 0
        stack.addArrangedSubview(lbGSheet)

        stack.addArrangedSubview(taoHangLinkGSheet(
            field: oLinkGSheetLK,
            placeholder: "Dán link Google Sheet Lũy kế...",
            action: #selector(bamTaiGSheetLK)
        ))
        stack.addArrangedSubview(taoHangLinkGSheet(
            field: oLinkGSheetRT,
            placeholder: "Dán link Google Sheet Realtime...",
            action: #selector(bamTaiGSheetRT)
        ))

        nhanTrangThaiNguon.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTrangThaiNguon.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTrangThaiNguon.numberOfLines = 0
        nhanTrangThaiNguon.isHidden = true
        stack.addArrangedSubview(nhanTrangThaiNguon)
    }

    func taoHangLinkGSheet(field: UITextField, placeholder: String, action: Selector) -> UIView {
        BangMauBCTD.apDungONhap(field, placeholder: placeholder)
        field.font = .systemFont(ofSize: 13, weight: .medium)
        field.clearButtonMode = .whileEditing
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.keyboardType = .URL
        field.returnKeyType = .done
        field.delegate = self
        field.heightAnchor.constraint(equalToConstant: 38).isActive = true

        let nutTai = UIButton(type: .system)
        nutTai.setTitle("Tải", for: .normal)
        nutTai.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        nutTai.backgroundColor = BangMauBCTD.xanhChuDao
        nutTai.setTitleColor(.white, for: .normal)
        nutTai.layer.cornerRadius = 9
        nutTai.contentEdgeInsets = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        nutTai.setContentHuggingPriority(.required, for: .horizontal)
        nutTai.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutTai.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutTai.addTarget(self, action: action, for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [field, nutTai])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        return row
    }

    func taoKhungDieuKhien() {
        // 3 tab con: 1. VTB | 2. XH 7 Tỉnh | 3. Thi đua (gọn nhẹ ngay dưới thanh ghim)
        segTabCon.selectedSegmentIndex = 0
        segTabCon.selectedSegmentTintColor = BangMauBCTD.vangSang
        segTabCon.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuTrenNenVang, .font: UIFont.systemFont(ofSize: 12, weight: .heavy)], for: .selected)
        segTabCon.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        segTabCon.addTarget(self, action: #selector(doiTabCon), for: .valueChanged)
        nganChinh.addArrangedSubview(segTabCon)
    }

    func taoNutChinh(tieuDe: String, nen: UIColor, chu: UIColor) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(tieuDe, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        btn.titleLabel?.adjustsFontSizeToFitWidth = true
        btn.titleLabel?.minimumScaleFactor = 0.85
        btn.backgroundColor = nen
        btn.setTitleColor(chu, for: .normal)
        btn.layer.cornerRadius = 10
        btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        return btn
    }

    // MARK: - Nạp Dữ Liệu Đã Lưu
    func napTrangThaiVaFileDaLuu() {
        let tinhLuu = UserDefaults.standard.string(forKey: Self.khoaTinhDaChon) ?? "Quảng Ngãi"
        tinhDangChon = tinhLuu.isEmpty ? "Quảng Ngãi" : tinhLuu
        capNhatChipTinh()
        oLinkGSheetLK.text = UserDefaults.standard.string(forKey: Self.khoaLinkGSheetLK) ?? ""
        oLinkGSheetRT.text = UserDefaults.standard.string(forKey: Self.khoaLinkGSheetRT) ?? ""

        let urlLK = Self.duongDanFileLuu(.luyKe)
        let urlRT = Self.duongDanFileLuu(.realtime)
        let tenLK = UserDefaults.standard.string(forKey: Self.khoaTenFileLK) ?? "luy_ke.xlsx"
        let tenRT = UserDefaults.standard.string(forKey: Self.khoaTenFileRT) ?? "realtime.xlsx"

        var coFile = false
        if let dataLK = try? Data(contentsOf: urlLK), !dataLK.isEmpty {
            coFile = true
            docDuLieuExcel(dataLK, tenFile: tenLK, loai: .luyKe, luuFile: false)
        }
        if let dataRT = try? Data(contentsOf: urlRT), !dataRT.isEmpty {
            coFile = true
            docDuLieuExcel(dataRT, tenFile: tenRT, loai: .realtime, luuFile: false)
        }
        if !coFile {
            veNoiDungHienTai()
        }
    }

    // MARK: - Hành Động Chọn File & Tải Google Sheet
    @objc func bamMoNguonDuLieu() {
        let vc = UIViewController()
        vc.title = "📂 Nguồn Excel & Google Sheet"
        vc.view.backgroundColor = BangMauBCTD.nenTrang
        vc.navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Đóng",
            style: .done,
            target: self,
            action: #selector(bamDongHopThoaiNguon)
        )

        let cuon = UIScrollView()
        cuon.alwaysBounceVertical = true
        cuon.keyboardDismissMode = .onDrag
        cuon.translatesAutoresizingMaskIntoConstraints = false
        vc.view.addSubview(cuon)

        khungNguon.removeFromSuperview()
        khungNguon.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(khungNguon)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: vc.view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor),

            khungNguon.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 12),
            khungNguon.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            khungNguon.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            khungNguon.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            khungNguon.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])

        let nav = UINavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.prefersScrollingExpandsWhenScrolledToEdge = true
        }
        hopThoaiNguon = nav
        present(nav, animated: true)
    }

    @objc func bamDongHopThoaiNguon() {
        hopThoaiNguon?.dismiss(animated: true)
    }

    @objc func bamChonFileLK() {
        loaiFileDangMoPicker = .luyKe
        moDocumentPicker()
    }

    @objc func bamChonFileRT() {
        loaiFileDangMoPicker = .realtime
        moDocumentPicker()
    }

    func moDocumentPicker() {
        var loaiTep: [UTType] = [.spreadsheet, .data]
        if let xlsx = UTType(filenameExtension: "xlsx") {
            loaiTep.insert(xlsx, at: 0)
        }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: loaiTep, asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        let nguoiTrinhBay = hopThoaiNguon ?? self
        nguoiTrinhBay.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        controller.dismiss(animated: true)
        guard let url = urls.first else { return }
        let tenFile = url.lastPathComponent
        let ok = url.startAccessingSecurityScopedResource()
        let data = try? Data(contentsOf: url)
        if ok { url.stopAccessingSecurityScopedResource() }

        guard let duLieu = data, !duLieu.isEmpty else {
            hienTrangThai("⚠️ Không đọc được file \(tenFile).", laLoi: true)
            return
        }
        docDuLieuExcel(duLieu, tenFile: tenFile, loai: loaiFileDangMoPicker, luuFile: true)
    }

    @objc func bamTaiGSheetLK() {
        view.endEditing(true)
        hopThoaiNguon?.view.endEditing(true)
        let link = (oLinkGSheetLK.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(link, forKey: Self.khoaLinkGSheetLK)
        taiTuGoogleSheet(link: link, loai: .luyKe)
    }

    @objc func bamTaiGSheetRT() {
        view.endEditing(true)
        hopThoaiNguon?.view.endEditing(true)
        let link = (oLinkGSheetRT.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(link, forKey: Self.khoaLinkGSheetRT)
        taiTuGoogleSheet(link: link, loai: .realtime)
    }

    func chuyenLinkGSheetSangXLSX(_ raw: String) -> URL? {
        guard !raw.isEmpty else { return nil }
        if raw.contains("docs.google.com/spreadsheets/d/") {
            if let rangeD = raw.range(of: "/d/") {
                let phanSau = raw[rangeD.upperBound...]
                let sheetID = phanSau.prefix { $0 != "/" && $0 != "?" && $0 != "#" }
                if !sheetID.isEmpty {
                    return URL(string: "https://docs.google.com/spreadsheets/d/\(sheetID)/export?format=xlsx")
                }
            }
        }
        return URL(string: raw)
    }

    func taiTuGoogleSheet(link: String, loai: LoaiFileChon) {
        guard let url = chuyenLinkGSheetSangXLSX(link) else {
            hienTrangThai("⚠️ Vui lòng dán link Google Sheet hợp lệ trước khi bấm Tải.", laLoi: true)
            return
        }
        vongQuayTai.startAnimating()
        hienTrangThai("⏳ Đang tải Google Sheet (\(loai == .luyKe ? "Lũy kế" : "Realtime"))...", laLoi: false)

        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.vongQuayTai.stopAnimating()
                if let err = error {
                    self.hienTrangThai("⚠️ Lỗi tải Google Sheet: \(err.localizedDescription)", laLoi: true)
                    return
                }
                guard let data = data, data.count > 100, data[0] == 0x50, data[1] == 0x4B else {
                    self.hienTrangThai("⚠️ Không tải được file Excel từ link này. Kiểm tra quyền chia sẻ 'Bất kỳ ai có đường liên kết đều xem được'.", laLoi: true)
                    return
                }
                let tenFile = (loai == .luyKe) ? "GoogleSheet_LuyKe.xlsx" : "GoogleSheet_Realtime.xlsx"
                self.docDuLieuExcel(data, tenFile: tenFile, loai: loai, luuFile: true)
            }
        }.resume()
    }

    func docDuLieuExcel(_ data: Data, tenFile: String, loai: LoaiFileChon, luuFile: Bool) {
        if luuFile {
            try? data.write(to: Self.duongDanFileLuu(loai), options: .atomic)
            UserDefaults.standard.set(tenFile, forKey: loai == .luyKe ? Self.khoaTenFileLK : Self.khoaTenFileRT)
        }
        vongQuayTai.startAnimating()
        hienTrangThai("⏳ Đang đọc \(tenFile)...", laLoi: false)

        let cheDo: CheDoDuLieuVTB = (loai == .luyKe) ? .luyKe : .realtime
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let ketQua = try BoPhanTichExcelThiDuaTinh.phanTich(data: data, tenFile: tenFile, cheDo: cheDo)
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.vongQuayTai.stopAnimating()
                    if loai == .luyKe {
                        self.duLieuLK = ketQua
                        self.nhanFileLK.text = "✅ Lũy kế: \(tenFile) (\(ketQua.sieuThi.count) ST)"
                        self.nhanFileLK.textColor = BangMauBCTD.xanhDatChu
                    } else {
                        self.duLieuRT = ketQua
                        self.nhanFileRT.text = "✅ Realtime: \(tenFile) (\(ketQua.sieuThi.count) ST)"
                        self.nhanFileRT.textColor = BangMauBCTD.xanhDatChu
                    }
                    if luuFile {
                        self.cheDoHienTai = cheDo
                        self.segCheDo.selectedSegmentIndex = cheDo.rawValue
                    }
                    self.hienTrangThai("✅ Đã nạp \(tenFile) (\(ketQua.vtbTinh.count) tỉnh, \(ketQua.sieuThi.count) siêu thị).", laLoi: false)
                    self.capNhatChipTinh()
                    self.veNoiDungHienTai()
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.vongQuayTai.stopAnimating()
                    self.hienTrangThai("⚠️ Lỗi đọc file \(tenFile): \(error.localizedDescription)", laLoi: true)
                }
            }
        }
    }

    func hienTrangThai(_ text: String, laLoi: Bool) {
        nhanTrangThaiNguon.text = text
        nhanTrangThaiNguon.textColor = laLoi ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhDatChu
        nhanTrangThaiNguon.isHidden = false
    }

    // MARK: - Điều Khiển Chế Độ / Tỉnh / Tab Con
    @objc func doiCheDo() {
        cheDoHienTai = CheDoDuLieuVTB(rawValue: segCheDo.selectedSegmentIndex) ?? .luyKe
        capNhatChipTinh()
        veNoiDungHienTai()
    }

    @objc func doiTabCon() {
        tabConHienTai = TabCon(rawValue: segTabCon.selectedSegmentIndex) ?? .vtb
        veNoiDungHienTai()
    }



    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        if textField == oLinkGSheetLK {
            UserDefaults.standard.set(textField.text ?? "", forKey: Self.khoaLinkGSheetLK)
        } else if textField == oLinkGSheetRT {
            UserDefaults.standard.set(textField.text ?? "", forKey: Self.khoaLinkGSheetRT)
        }
        return true
    }

    var duLieuDangXem: DuLieuFileThiDuaTinh? {
        cheDoHienTai == .luyKe ? duLieuLK : duLieuRT
    }

    var tuKhoaTinhHienTai: String {
        let t = tinhDangChon.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Quảng Ngãi" : t
    }

    var dangChonTatCaTinh: Bool {
        tinhDangChon == Self.nhanTatCaTinh
    }

    func capNhatChipTinh() {
        let dsTinh = duLieuDangXem?.danhSachTinh ?? ["Quảng Ngãi", "Quảng Nam", "Đà Nẵng", "Bình Định", "Thành phố Huế", "Kon Tum", "Gia Lai"]
        let dangChon = tuKhoaTinhHienTai
        let tieuDeNut = dangChonTatCaTinh ? "🌐  Tất cả tỉnh   ⌄" : "📍  Tỉnh: \(dangChon)   ⌄"
        nutComboTinh.setTitle(tieuDeNut, for: .normal)

        var actions: [UIAction] = [
            UIAction(
                title: "🌐 Tất cả tỉnh",
                state: dangChonTatCaTinh ? .on : .off
            ) { [weak self] _ in
                guard let self = self else { return }
                self.tinhDangChon = Self.nhanTatCaTinh
                UserDefaults.standard.set(Self.nhanTatCaTinh, forKey: Self.khoaTinhDaChon)
                self.view.endEditing(true)
                self.capNhatChipTinh()
                self.veNoiDungHienTai()
            }
        ]

        for tinh in dsTinh {
            actions.append(UIAction(
                title: tinh,
                state: !dangChonTatCaTinh && BoPhanTichExcelThiDuaTinh.khopTinh(tinh, tuKhoa: dangChon) ? .on : .off
            ) { [weak self] _ in
                guard let self = self else { return }
                self.tinhDangChon = tinh
                UserDefaults.standard.set(tinh, forKey: Self.khoaTinhDaChon)
                self.view.endEditing(true)
                self.capNhatChipTinh()
                self.veNoiDungHienTai()
            })
        }
        nutComboTinh.menu = UIMenu(title: "Chọn tỉnh", children: actions)
    }

    // MARK: - Ghim Cố Định Ô Chọn Môn Khi Cuộn (Thi đua -> Lọc theo môn)
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView == cuonChinh else { return }
        capNhatTrangThaiGhimMon()
    }

    func capNhatTrangThaiGhimMon() {
        guard tabConHienTai == .thiDua,
              cheDoTabThiDua == .locTheoMon,
              let nutGoc = nutComboMonTrongNoiDung,
              nutGoc.superview != nil,
              nutGoc.bounds.height > 0 else {
            khungGhimMon.isHidden = true
            return
        }
        let rectTrongView = nutGoc.convert(nutGoc.bounds, to: view)
        let nenGhim = rectTrongView.minY <= khungGhimTinh.frame.maxY + 4
        if khungGhimMon.isHidden == nenGhim {
            khungGhimMon.isHidden = !nenGhim
        }
    }

    // MARK: - Vẽ Nội Dung Theo Tab Con
    func veNoiDungHienTai() {
        nutComboMonTrongNoiDung = nil
        khungGhimMon.isHidden = true
        nganNoiDung.arrangedSubviews.forEach {
            nganNoiDung.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard let dl = duLieuDangXem else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có file Excel \(cheDoHienTai.tenHienThi)",
                noiDung: "Bấm nút “📂 Nguồn” bên cạnh ô chọn tỉnh để nhập file Excel \(cheDoHienTai.tenHienThi) hoặc dán link Google Sheet."
            ))
            return
        }

        switch tabConHienTai {
        case .vtb:
            veTabVTB(dl)
        case .xepHangTinh:
            veTabXepHang7Tinh(dl)
        case .thiDua:
            veTabThiDua(dl)
        }
    }

    // MARK: - TAB 1: SHEET VTB (TỔNG TỈNH + KÊNH TGD, ĐMX, ĐMS)
    func veTabVTB(_ dl: DuLieuFileThiDuaTinh) {
        let tuKhoa = tuKhoaTinhHienTai
        guard let dongTinh = dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }) else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không tìm thấy tỉnh “\(tuKhoa)” trong Sheet VTB",
                noiDung: "Các tỉnh có trong file: \(dl.danhSachTinh.joined(separator: ", "))"
            ))
            return
        }

        let kenhThuTu = ["TGD", "ĐMX", "ĐMS", "AAR"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: dongTinh.tinh) }
            .sorted { a, b in
                let ia = kenhThuTu.firstIndex(of: a.kenh.uppercased()) ?? 99
                let ib = kenhThuTu.firstIndex(of: b.kenh.uppercased()) ?? 99
                return ia < ib
            }

        // Nút Copy Text VTB (Xuất ảnh đã gộp vào nút icon góc phải trên cùng)
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy Text VTB", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyVTB), for: .touchUpInside)
        nganNoiDung.addArrangedSubview(nutCopy)

        // Thẻ Tổng Tỉnh
        nganNoiDung.addArrangedSubview(taoTheVTB(
            tieuDe: "\(dongTinh.tinh.uppercased())  •  SL shop: \(dongTinh.slShop)",
            phuDe: "\(dl.cheDo.tenHienThi) • \(dl.thoiGianBaoCao.isEmpty ? dl.tenFile : dl.thoiGianBaoCao)",
            mauHeader: BangMauBCTD.xanhChuDao,
            nhanCot: dl.nhanCotVTB,
            targetThuc: dongTinh.targetThuc,
            dtThuc: dongTinh.dtThuc,
            dkThuc: dongTinh.dkHTThuc,
            targetQD: dongTinh.targetQD,
            dtQD: dongTinh.dtQD,
            dkQD: dongTinh.dkHTQD,
            coCotQD: dl.coCotQD
        ))

        // 3 Thẻ Kênh: TGD, ĐMX, ĐMS
        for k in cacKenh {
            let mau: UIColor
            switch k.kenh.uppercased() {
            case "TGD": mau = UIColor(red: 0.78, green: 0.52, blue: 0.0, alpha: 1.0)
            case "ĐMX", "DMX": mau = UIColor(red: 0.02, green: 0.38, blue: 0.78, alpha: 1.0)
            default: mau = UIColor(red: 0.07, green: 0.52, blue: 0.44, alpha: 1.0)
            }
            nganNoiDung.addArrangedSubview(taoTheVTB(
                tieuDe: "* Kênh \(k.kenh)",
                phuDe: k.tinh,
                mauHeader: mau,
                nhanCot: dl.nhanCotVTB,
                targetThuc: k.targetThuc,
                dtThuc: k.dtThuc,
                dkThuc: k.dkHTThuc,
                targetQD: k.targetQD,
                dtQD: k.dtQD,
                dkQD: k.dkHTQD,
                coCotQD: dl.coCotQD
            ))
        }
    }

    func taoTheVTB(
        tieuDe: String,
        phuDe: String,
        mauHeader: UIColor,
        nhanCot: NhanCotVTB,
        targetThuc: Double,
        dtThuc: Double,
        dkThuc: Double,
        targetQD: Double,
        dtQD: Double,
        dkQD: Double,
        coCotQD: Bool = true
    ) -> UIView {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true

        let mauH = BangMauBCTD.mauHeaderVTB(cho: mauHeader)
        let header = UIView()
        header.backgroundColor = mauH.nen
        header.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(header)

        let lbTitle = UILabel()
        lbTitle.text = tieuDe
        lbTitle.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbTitle.textColor = mauH.tieuDe
        lbTitle.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbTitle)

        let lbSub = UILabel()
        lbSub.text = phuDe
        lbSub.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbSub.textColor = mauH.phuDe
        lbSub.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbSub)

        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 8
        grid.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(grid)

        func taoO(nhan: String, giaTri: String, mauGiaTri: UIColor) -> UIView {
            let box = UIView()
            box.backgroundColor = BangMauBCTD.nenThePhu
            box.layer.cornerRadius = 9
            let l1 = UILabel()
            l1.text = nhan
            l1.font = .systemFont(ofSize: 11, weight: .semibold)
            l1.textColor = BangMauBCTD.chuPhu
            l1.numberOfLines = 2
            let l2 = UILabel()
            l2.text = giaTri
            l2.font = .systemFont(ofSize: 16.5, weight: .heavy)
            l2.textColor = mauGiaTri
            let st = UIStackView(arrangedSubviews: [l1, l2])
            st.axis = .vertical
            st.spacing = 3
            st.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
                st.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 9),
                st.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -9),
                st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8)
            ])
            return box
        }

        let hang1 = UIStackView(arrangedSubviews: [
            taoO(nhan: nhanCot.targetThuc, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(targetThuc), mauGiaTri: BangMauBCTD.chuChinh),
            taoO(nhan: nhanCot.dtThuc, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(dtThuc), mauGiaTri: BangMauBCTD.xanhChuDaoDam),
            taoO(nhan: nhanCot.dkHTThuc, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(dkThuc), mauGiaTri: dkThuc >= 1.0 ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu)
        ])
        hang1.axis = .horizontal
        hang1.spacing = 8
        hang1.distribution = .fillEqually

        let hang2 = UIStackView(arrangedSubviews: [
            taoO(nhan: nhanCot.targetQD, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(targetQD), mauGiaTri: BangMauBCTD.chuChinh),
            taoO(nhan: nhanCot.dtQD, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(dtQD), mauGiaTri: BangMauBCTD.xanhChuDaoDam),
            taoO(nhan: nhanCot.dkHTQD, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(dkQD), mauGiaTri: dkQD >= 1.0 ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu)
        ])
        hang2.axis = .horizontal
        hang2.spacing = 8
        hang2.distribution = .fillEqually

        grid.addArrangedSubview(hang1)
        if coCotQD {
            grid.addArrangedSubview(hang2)
        }

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: the.topAnchor),
            header.leadingAnchor.constraint(equalTo: the.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: the.trailingAnchor),

            lbTitle.topAnchor.constraint(equalTo: header.topAnchor, constant: 10),
            lbTitle.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
            lbTitle.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),

            lbSub.topAnchor.constraint(equalTo: lbTitle.bottomAnchor, constant: 2),
            lbSub.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
            lbSub.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),
            lbSub.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -9),

            grid.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            grid.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 10),
            grid.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
            grid.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])

        return the
    }

    @objc func bamCopyVTB() {
        guard let dl = duLieuDangXem,
              let d = dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }) else { return }
        let kenhThuTu = ["TGD", "ĐMX", "ĐMS", "AAR"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: d.tinh) }
            .sorted { (kenhThuTu.firstIndex(of: $0.kenh.uppercased()) ?? 99) < (kenhThuTu.firstIndex(of: $1.kenh.uppercased()) ?? 99) }

        let nc = dl.nhanCotVTB
        var lines: [String] = [
            "\(d.tinh) (\(dl.cheDo.tenHienThi)\(dl.thoiGianBaoCao.isEmpty ? "" : " - \(dl.thoiGianBaoCao)"))",
            "SL shop: \(d.slShop)",
            "\(nc.targetThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.targetThuc))",
            "\(nc.dtThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.dtThuc))",
            "\(nc.dkHTThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc))"
        ]
        if dl.coCotQD {
            lines.append("\(nc.targetQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.targetQD))")
            lines.append("\(nc.dtQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.dtQD))")
            lines.append("\(nc.dkHTQD): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD))")
        }
        for k in cacKenh {
            lines.append("")
            lines.append("* Kênh \(k.kenh):")
            lines.append("\(nc.targetThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.targetThuc))")
            lines.append("\(nc.dtThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.dtThuc))")
            lines.append("\(nc.dkHTThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(k.dkHTThuc))")
            if dl.coCotQD {
                lines.append("\(nc.targetQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.targetQD))")
                lines.append("\(nc.dtQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.dtQD))")
                lines.append("\(nc.dkHTQD): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(k.dkHTQD))")
            }
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy báo cáo VTB \(d.tinh)!")
    }

    @objc func bamXuatAnhVTB() {
        guard let dl = duLieuDangXem,
              let d = dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }) else { return }
        let kenhThuTu = ["TGD", "ĐMX", "ĐMS", "AAR"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: d.tinh) }
            .sorted { (kenhThuTu.firstIndex(of: $0.kenh.uppercased()) ?? 99) < (kenhThuTu.firstIndex(of: $1.kenh.uppercased()) ?? 99) }
        let img = BoVeAnhThiDuaTinh.veAnhVTBTinh(dongTinh: d, cacKenh: cacKenh, nhanCot: dl.nhanCotVTB, cheDo: dl.cheDo, thoiGian: dl.thoiGianBaoCao, coCotQD: dl.coCotQD)
        chiaSeAnh(img)
    }

    // MARK: - TAB 2: XẾP HẠNG 7 TỈNH VTB (CHỈ HIỂN THỊ % HOÀN THÀNH, KHÔNG HIỂN THỊ SỐ CHI TIẾT)
    func danhSach7TinhSapXep(_ dl: DuLieuFileThiDuaTinh) -> [DongVTBTinh] {
        let dungQD = dl.coCotQD && xepHang7TinhTheoQD
        return dl.vtbTinh.sorted { a, b in
            if dungQD {
                if a.dkHTQD != b.dkHTQD { return a.dkHTQD > b.dkHTQD }
                return a.dkHTThuc > b.dkHTThuc
            } else {
                if a.dkHTThuc != b.dkHTThuc { return a.dkHTThuc > b.dkHTThuc }
                return a.dkHTQD > b.dkHTQD
            }
        }
    }

    func veTabXepHang7Tinh(_ dl: DuLieuFileThiDuaTinh) {
        let dsSapXep = danhSach7TinhSapXep(dl)
        guard !dsSapXep.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có dữ liệu 7 tỉnh trong Sheet VTB",
                noiDung: "Vui lòng kiểm tra file Excel có chứa bảng tổng hợp tỉnh ở sheet VTB."
            ))
            return
        }

        // Nút Copy XH 7 tỉnh (Xuất ảnh đã gộp vào nút icon góc phải trên cùng)
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy XH 7 Tỉnh", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyXH7Tinh), for: .touchUpInside)
        nganNoiDung.addArrangedSubview(nutCopy)

        // Chọn tiêu chí xếp hạng (% HT Thực / % HT QĐ) — chỉ hiện khi file có cột QĐ
        if dl.coCotQD {
            let segTieuChi = UISegmentedControl(items: ["Xếp theo % HT Thực", "Xếp theo % HT QĐ"])
            segTieuChi.selectedSegmentIndex = xepHang7TinhTheoQD ? 1 : 0
            segTieuChi.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
            segTieuChi.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12.5, weight: .bold)], for: .selected)
            segTieuChi.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12.5, weight: .semibold)], for: .normal)
            segTieuChi.addTarget(self, action: #selector(doiTieuChiXH7Tinh(_:)), for: .valueChanged)
            nganNoiDung.addArrangedSubview(segTieuChi)
        }

        // Bảng xếp hạng 7 tỉnh (màu sắc chuẩn bảng Siêu thị: Top xanh lá + vạch trái, Giữa trắng, Cuối đỏ nhạt + vạch trái, không ghi Top/Bottom)
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 0
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor)
        ])

        // Header xanh ĐMX + tiêu đề vàng tươi (y hệt bảng Kênh TGD)
        let headerBar = UIView()
        headerBar.backgroundColor = BangMauBCTD.xanhChuDao

        let lbTitleBar = UILabel()
        lbTitleBar.text = "XẾP HẠNG \(dsSapXep.count) TỈNH — \(dl.cheDo.tenHienThi.uppercased())"
        lbTitleBar.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbTitleBar.textColor = BangMauBCTD.vangSang

        let lbSubBar = UILabel()
        lbSubBar.text = dl.thoiGianBaoCao.isEmpty ? ((dl.coCotQD && xepHang7TinhTheoQD) ? "Theo % QĐ" : "Theo % Thực") : dl.thoiGianBaoCao
        lbSubBar.font = .systemFont(ofSize: 12, weight: .bold)
        lbSubBar.textColor = .white
        lbSubBar.setContentHuggingPriority(.required, for: .horizontal)

        let hangBar = UIStackView(arrangedSubviews: [lbTitleBar, lbSubBar])
        hangBar.axis = .horizontal
        hangBar.spacing = 8
        hangBar.alignment = .center
        hangBar.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(hangBar)
        NSLayoutConstraint.activate([
            hangBar.topAnchor.constraint(equalTo: headerBar.topAnchor, constant: 10),
            hangBar.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 12),
            hangBar.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor, constant: -12),
            hangBar.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: -10)
        ])
        st.addArrangedSubview(headerBar)

        // Subheader cột nền xám nhạt
        let header = UIView()
        header.backgroundColor = BangMauBCTD.nenThePhu

        let lbH1 = UILabel()
        lbH1.text = "XH"
        lbH1.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH1.textColor = BangMauBCTD.chuPhu
        lbH1.textAlignment = .center
        lbH1.widthAnchor.constraint(equalToConstant: 44).isActive = true

        let lbH2 = UILabel()
        lbH2.text = "TỈNH / TP"
        lbH2.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH2.textColor = BangMauBCTD.chuPhu

        let lbH3 = UILabel()
        lbH3.text = "% HT THỰC"
        lbH3.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH3.textColor = BangMauBCTD.chuPhu
        lbH3.textAlignment = .right
        lbH3.widthAnchor.constraint(equalToConstant: 74).isActive = true

        var subHeaders: [UIView] = [lbH1, lbH2, lbH3]
        if dl.coCotQD {
            let lbH4 = UILabel()
            lbH4.text = "% HT QĐ"
            lbH4.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbH4.textColor = BangMauBCTD.chuPhu
            lbH4.textAlignment = .right
            lbH4.widthAnchor.constraint(equalToConstant: 70).isActive = true
            subHeaders.append(lbH4)
        }

        let hangH = UIStackView(arrangedSubviews: subHeaders)
        hangH.axis = .horizontal
        hangH.spacing = 6
        hangH.alignment = .center
        hangH.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(hangH)
        NSLayoutConstraint.activate([
            hangH.topAnchor.constraint(equalTo: header.topAnchor, constant: 7),
            hangH.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 10),
            hangH.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -10),
            hangH.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -7)
        ])
        st.addArrangedSubview(header)

        let tuKhoa = tuKhoaTinhHienTai
        let soTop = max(1, Int((Double(dsSapXep.count) * 0.35).rounded(.down))) // 7 tỉnh -> 2 tỉnh đầu xanh lá
        let soBot = max(1, Int((Double(dsSapXep.count) * 0.35).rounded(.down))) // 7 tỉnh -> 2 tỉnh cuối đỏ nhạt

        for (idx, d) in dsSapXep.enumerated() {
            let laTop = (idx < soTop)
            let laBot = (idx >= dsSapXep.count - soBot) && !laTop
            let laChon = BoPhanTichExcelThiDuaTinh.khopTinh(d.tinh, tuKhoa: tuKhoa)

            let mauNen: UIColor
            let mauNhan: UIColor
            if laTop {
                mauNen = BangMauBCTD.xanhDatNenDong
                mauNhan = BangMauBCTD.xanhDatChu
            } else if laBot {
                mauNen = BangMauBCTD.doYeuNenDong
                mauNhan = BangMauBCTD.doYeuChu
            } else {
                mauNen = (idx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
                mauNhan = BangMauBCTD.chuChinh
            }

            let dong = UIView()
            dong.backgroundColor = mauNen

            // Vạch màu bên trái 4pt cho nhóm đầu & nhóm cuối (y hệt bảng Siêu thị, không ghi chữ Top/Bottom)
            if laTop || laBot {
                let vach = UIView()
                vach.backgroundColor = mauNhan
                vach.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(vach)
                NSLayoutConstraint.activate([
                    vach.topAnchor.constraint(equalTo: dong.topAnchor),
                    vach.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                    vach.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                    vach.widthAnchor.constraint(equalToConstant: 4)
                ])
            }

            let lbHang = UILabel()
            lbHang.text = "\(idx + 1)/\(dsSapXep.count)"
            lbHang.font = .systemFont(ofSize: 13, weight: .heavy)
            lbHang.textColor = mauNhan
            lbHang.textAlignment = .center
            lbHang.widthAnchor.constraint(equalToConstant: 44).isActive = true

            let lbTinh = UILabel()
            lbTinh.text = laChon ? "\(d.tinh) 👈" : d.tinh
            lbTinh.font = .systemFont(ofSize: 14, weight: laChon ? .heavy : .bold)
            lbTinh.textColor = BangMauBCTD.chuChinh
            lbTinh.numberOfLines = 1

            let lbThuc = UILabel()
            lbThuc.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc)
            lbThuc.font = .systemFont(ofSize: 14.5, weight: .heavy)
            lbThuc.textColor = mauNhan
            lbThuc.textAlignment = .right
            lbThuc.widthAnchor.constraint(equalToConstant: 74).isActive = true

            var rowViews: [UIView] = [lbHang, lbTinh, lbThuc]
            if dl.coCotQD {
                let lbQD = UILabel()
                lbQD.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD)
                lbQD.font = .systemFont(ofSize: 14.5, weight: .heavy)
                lbQD.textColor = mauNhan
                lbQD.textAlignment = .right
                lbQD.widthAnchor.constraint(equalToConstant: 70).isActive = true
                rowViews.append(lbQD)
            }

            let hangDong = UIStackView(arrangedSubviews: rowViews)
            hangDong.axis = .horizontal
            hangDong.spacing = 6
            hangDong.alignment = .center
            hangDong.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(hangDong)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                hangDong.topAnchor.constraint(equalTo: dong.topAnchor, constant: 12),
                hangDong.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 10),
                hangDong.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                hangDong.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -12),

                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])

            st.addArrangedSubview(dong)
        }

        nganNoiDung.addArrangedSubview(the)
    }

    @objc func doiTieuChiXH7Tinh(_ sender: UISegmentedControl) {
        xepHang7TinhTheoQD = (sender.selectedSegmentIndex == 1)
        veNoiDungHienTai()
    }

    @objc func bamCopyXH7Tinh() {
        guard let dl = duLieuDangXem else { return }
        let ds = danhSach7TinhSapXep(dl)
        guard !ds.isEmpty else { return }
        let tieuChi = (dl.coCotQD && xepHang7TinhTheoQD) ? "% HT QĐ" : "% HT Thực"
        var lines: [String] = [
            "🏆 XẾP HẠNG \(ds.count) TỈNH VTB — \(dl.cheDo.tenHienThi.uppercased())\(dl.thoiGianBaoCao.isEmpty ? "" : " (\(dl.thoiGianBaoCao))")",
            "(Xếp theo \(tieuChi) • Chỉ hiển thị % hoàn thành)"
        ]
        for (i, d) in ds.enumerated() {
            let pThuc = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc)
            if dl.coCotQD {
                let pQD = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD)
                lines.append("#\(i + 1) \(d.tinh): HT Thực \(pThuc) | HT QĐ \(pQD)")
            } else {
                lines.append("#\(i + 1) \(d.tinh): HT Thực \(pThuc)")
            }
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy bảng xếp hạng 7 tỉnh!")
    }

    @objc func bamXuatAnhXH7Tinh() {
        guard let dl = duLieuDangXem else { return }
        let ds = danhSach7TinhSapXep(dl)
        guard !ds.isEmpty else { return }
        let img = BoVeAnhThiDuaTinh.veAnhXepHang7Tinh(
            dsTinh: ds,
            tinhDangChon: tuKhoaTinhHienTai,
            nhanCot: dl.nhanCotVTB,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            xepTheoQD: dl.coCotQD && xepHang7TinhTheoQD,
            coCotQD: dl.coCotQD
        )
        chiaSeAnh(img)
    }
}
