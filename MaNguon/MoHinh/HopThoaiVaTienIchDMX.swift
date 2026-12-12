import UIKit

struct MucChonDMX {
    enum KieuMuc {
        case macDinh
        case nguyHiem
        case huy
    }

    let tieuDe: String
    let kieu: KieuMuc
    let dangChon: Bool
    let xuLy: (() -> Void)?

    init(tieuDe: String, kieu: KieuMuc = .macDinh, dangChon: Bool = false, xuLy: (() -> Void)? = nil) {
        self.tieuDe = tieuDe
        self.kieu = kieu
        self.dangChon = dangChon
        self.xuLy = xuLy
    }
}

final class NutHangMenuDMX: UIControl {
    private let nhan = UILabel()
    private let vachChonTrai = UIView()
    private let nenMacDinh: UIColor
    private var xuLyBam: (() -> Void)?

    init(muc: MucChonDMX, coChu: UIFont, canGiua: Bool, khiBam: @escaping () -> Void) {
        self.xuLyBam = khiBam
        self.nenMacDinh = muc.dangChon ? BangMauBCTD.vangNhatNen.withAlphaComponent(0.45) : .clear
        super.init(frame: .zero)
        backgroundColor = nenMacDinh

        vachChonTrai.backgroundColor = BangMauBCTD.vangChuDao
        vachChonTrai.isHidden = !muc.dangChon
        vachChonTrai.isUserInteractionEnabled = false
        vachChonTrai.translatesAutoresizingMaskIntoConstraints = false
        addSubview(vachChonTrai)

        let chuHienThi = muc.dangChon ? "✓  \(muc.tieuDe)" : muc.tieuDe
        nhan.text = chuHienThi
        nhan.font = muc.dangChon ? .systemFont(ofSize: coChu.pointSize, weight: .bold) : coChu
        nhan.numberOfLines = 2
        nhan.lineBreakMode = .byWordWrapping
        nhan.adjustsFontSizeToFitWidth = false
        nhan.textAlignment = canGiua ? .center : .left
        nhan.isUserInteractionEnabled = false

        switch muc.kieu {
        case .nguyHiem:
            nhan.textColor = BangMauBCTD.doYeuChu
        case .huy:
            nhan.textColor = BangMauBCTD.chuChinh
        case .macDinh:
            nhan.textColor = muc.dangChon ? BangMauBCTD.chuChinh : BangMauBCTD.indigoDam
        }

        nhan.translatesAutoresizingMaskIntoConstraints = false
        nhan.setContentCompressionResistancePriority(.required, for: .vertical)
        addSubview(nhan)

        NSLayoutConstraint.activate([
            vachChonTrai.topAnchor.constraint(equalTo: topAnchor),
            vachChonTrai.bottomAnchor.constraint(equalTo: bottomAnchor),
            vachChonTrai.leadingAnchor.constraint(equalTo: leadingAnchor),
            vachChonTrai.widthAnchor.constraint(equalToConstant: 4),

            nhan.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            nhan.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            nhan.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            nhan.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 42)
        ])

        addTarget(self, action: #selector(bamChon), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override var isHighlighted: Bool {
        didSet {
            backgroundColor = isHighlighted ? BangMauBCTD.indigoNhatNen : nenMacDinh
        }
    }

    @objc private func bamChon() {
        xuLyBam?()
    }
}

final class HopChonDMXController: UIViewController {
    private let tieuDeMenu: String?
    private let thongDiepMenu: String?
    private let cacMuc: [MucChonDMX]
    private let canGiuaText: Bool

    private let nenMo = UIControl()
    private let khungChinh = UIView()
    private let khungDanhSach = UIView()
    private let khungNutHuy = UIView()

    init(tieuDe: String?, thongDiep: String? = nil, cacMuc: [MucChonDMX], canGiuaText: Bool = false) {
        self.tieuDeMenu = tieuDe
        self.thongDiepMenu = thongDiep
        self.cacMuc = cacMuc
        self.canGiuaText = canGiuaText
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        taoGiaoDien()
    }

    private func taoGiaoDien() {
        view.backgroundColor = .clear

        nenMo.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        nenMo.addTarget(self, action: #selector(bamDong), for: .touchUpInside)
        nenMo.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(nenMo)

        khungChinh.backgroundColor = .clear
        khungChinh.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungChinh)

        khungDanhSach.backgroundColor = BangMauBCTD.nenThe
        khungDanhSach.layer.cornerRadius = 16
        khungDanhSach.layer.borderWidth = 2.0
        khungDanhSach.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        khungDanhSach.clipsToBounds = true
        khungDanhSach.translatesAutoresizingMaskIntoConstraints = false

        let cuon = UIScrollView()
        cuon.showsVerticalScrollIndicator = true
        cuon.alwaysBounceVertical = false
        cuon.translatesAutoresizingMaskIntoConstraints = false
        khungDanhSach.addSubview(cuon)

        let ngan = UIStackView()
        ngan.axis = .vertical
        ngan.spacing = 0
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        let coTieuDe = !(tieuDeMenu ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let coThongDiep = !(thongDiepMenu ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        if coTieuDe || coThongDiep {
            let khungHeader = UIView()
            khungHeader.backgroundColor = BangMauBCTD.nenMenuToi
            let vachVang = UIView()
            vachVang.backgroundColor = BangMauBCTD.vangChuDao
            vachVang.translatesAutoresizingMaskIntoConstraints = false
            khungHeader.addSubview(vachVang)

            let nganHeader = UIStackView()
            nganHeader.axis = .vertical
            nganHeader.spacing = 4
            nganHeader.translatesAutoresizingMaskIntoConstraints = false
            khungHeader.addSubview(nganHeader)

            if coTieuDe, let td = tieuDeMenu {
                let lbTieuDe = UILabel()
                lbTieuDe.text = td.uppercased()
                lbTieuDe.font = .systemFont(ofSize: 13.5, weight: .heavy)
                lbTieuDe.textColor = BangMauBCTD.vangSang
                lbTieuDe.textAlignment = .center
                lbTieuDe.numberOfLines = 2
                lbTieuDe.lineBreakMode = .byWordWrapping
                lbTieuDe.adjustsFontSizeToFitWidth = false
                nganHeader.addArrangedSubview(lbTieuDe)
            }

            if coThongDiep, let msg = thongDiepMenu {
                let lbMsg = UILabel()
                lbMsg.text = msg
                lbMsg.font = .systemFont(ofSize: 11.5, weight: .medium)
                lbMsg.textColor = BangMauBCTD.chuTrenNenToi
                lbMsg.textAlignment = .center
                lbMsg.numberOfLines = 0
                lbMsg.lineBreakMode = .byWordWrapping
                lbMsg.adjustsFontSizeToFitWidth = false
                nganHeader.addArrangedSubview(lbMsg)
            }

            NSLayoutConstraint.activate([
                nganHeader.topAnchor.constraint(equalTo: khungHeader.topAnchor, constant: 11),
                nganHeader.bottomAnchor.constraint(equalTo: khungHeader.bottomAnchor, constant: -11),
                nganHeader.leadingAnchor.constraint(equalTo: khungHeader.leadingAnchor, constant: 14),
                nganHeader.trailingAnchor.constraint(equalTo: khungHeader.trailingAnchor, constant: -14),

                vachVang.leadingAnchor.constraint(equalTo: khungHeader.leadingAnchor),
                vachVang.trailingAnchor.constraint(equalTo: khungHeader.trailingAnchor),
                vachVang.bottomAnchor.constraint(equalTo: khungHeader.bottomAnchor),
                vachVang.heightAnchor.constraint(equalToConstant: 2.5)
            ])
            ngan.addArrangedSubview(khungHeader)
        }

        // Tất cả các dòng lựa chọn đều dùng chung 1 cỡ chữ 13.5pt nhỏ gọn, đồng nhất, tự xuống dòng khi dài
        let coChuDongNhat = UIFont.systemFont(ofSize: 13.5, weight: .semibold)
        let cacMucChinh = cacMuc.filter { $0.kieu != .huy }
        let mucHuy = cacMuc.first(where: { $0.kieu == .huy }) ?? MucChonDMX(tieuDe: "Đóng", kieu: .huy)

        for (idx, muc) in cacMucChinh.enumerated() {
            if idx > 0 || coTieuDe || coThongDiep {
                let vach = UIView()
                vach.backgroundColor = .separator
                vach.translatesAutoresizingMaskIntoConstraints = false
                vach.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                ngan.addArrangedSubview(vach)
            }

            let nut = NutHangMenuDMX(muc: muc, coChu: coChuDongNhat, canGiua: canGiuaText) { [weak self] in
                guard let self else { return }
                self.dismiss(animated: true) {
                    muc.xuLy?()
                }
            }
            ngan.addArrangedSubview(nut)
        }

        khungNutHuy.backgroundColor = BangMauBCTD.nenThe
        khungNutHuy.layer.cornerRadius = 14
        khungNutHuy.layer.borderWidth = 1.4
        khungNutHuy.layer.borderColor = BangMauBCTD.vangSang.withAlphaComponent(0.8).cgColor
        khungNutHuy.clipsToBounds = true
        khungNutHuy.translatesAutoresizingMaskIntoConstraints = false

        let nutHuy = NutHangMenuDMX(
            muc: mucHuy,
            coChu: .systemFont(ofSize: 14.0, weight: .bold),
            canGiua: true
        ) { [weak self] in
            guard let self else { return }
            self.dismiss(animated: true) {
                mucHuy.xuLy?()
            }
        }
        nutHuy.translatesAutoresizingMaskIntoConstraints = false
        khungNutHuy.addSubview(nutHuy)

        khungChinh.addSubview(khungDanhSach)
        khungChinh.addSubview(khungNutHuy)

        let chieuCaoCuon = cuon.heightAnchor.constraint(equalTo: ngan.heightAnchor)
        chieuCaoCuon.priority = .defaultHigh

        NSLayoutConstraint.activate([
            nenMo.topAnchor.constraint(equalTo: view.topAnchor),
            nenMo.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            nenMo.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            nenMo.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            khungChinh.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 10),
            khungChinh.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -10),
            khungChinh.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            khungChinh.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),

            khungDanhSach.topAnchor.constraint(equalTo: khungChinh.topAnchor),
            khungDanhSach.leadingAnchor.constraint(equalTo: khungChinh.leadingAnchor),
            khungDanhSach.trailingAnchor.constraint(equalTo: khungChinh.trailingAnchor),

            cuon.topAnchor.constraint(equalTo: khungDanhSach.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: khungDanhSach.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: khungDanhSach.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: khungDanhSach.bottomAnchor),
            chieuCaoCuon,

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor),
            ngan.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor),
            ngan.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor),
            ngan.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor),

            khungNutHuy.topAnchor.constraint(equalTo: khungDanhSach.bottomAnchor, constant: 8),
            khungNutHuy.leadingAnchor.constraint(equalTo: khungChinh.leadingAnchor),
            khungNutHuy.trailingAnchor.constraint(equalTo: khungChinh.trailingAnchor),
            khungNutHuy.bottomAnchor.constraint(equalTo: khungChinh.bottomAnchor),

            nutHuy.topAnchor.constraint(equalTo: khungNutHuy.topAnchor),
            nutHuy.leadingAnchor.constraint(equalTo: khungNutHuy.leadingAnchor),
            nutHuy.trailingAnchor.constraint(equalTo: khungNutHuy.trailingAnchor),
            nutHuy.bottomAnchor.constraint(equalTo: khungNutHuy.bottomAnchor)
        ])
    }

    @objc private func bamDong() {
        let mucHuy = cacMuc.first(where: { $0.kieu == .huy })
        dismiss(animated: true) {
            mucHuy?.xuLy?()
        }
    }
}

// MARK: - Hộp Thoại Thông Báo / Xác Nhận / Nhập Liệu Chuẩn Nhận Diện Điện Máy Xanh (Viền Vàng + Chữ Nhỏ Gọn)

struct TruongNhapDMX {
    let nhan: String
    let goiY: String
    let giaTriMacDinh: String
    let laMatKhau: Bool
    let laNhieuDong: Bool
    let khongVietHoa: Bool

    init(
        nhan: String,
        goiY: String = "",
        giaTriMacDinh: String = "",
        laMatKhau: Bool = false,
        laNhieuDong: Bool = false,
        khongVietHoa: Bool = false
    ) {
        self.nhan = nhan
        self.goiY = goiY
        self.giaTriMacDinh = giaTriMacDinh
        self.laMatKhau = laMatKhau
        self.laNhieuDong = laNhieuDong
        self.khongVietHoa = khongVietHoa
    }
}

struct NutHopThoaiDMX {
    enum KieuNut {
        case chinh
        case xanh
        case nguyHiem
        case huy
    }

    let tieuDe: String
    let kieu: KieuNut
    let kiemTra: (([String]) -> String?)?
    let khiBam: (([String]) -> Void)?

    init(
        tieuDe: String,
        kieu: KieuNut = .chinh,
        kiemTra: (([String]) -> String?)? = nil,
        khiBam: (([String]) -> Void)? = nil
    ) {
        self.tieuDe = tieuDe
        self.kieu = kieu
        self.kiemTra = kiemTra
        self.khiBam = khiBam
    }
}

final class HopThongBaoDMXController: UIViewController, UITextFieldDelegate, UIGestureRecognizerDelegate {
    private let tieuDeHop: String
    private let huongDanHop: String?
    private let noiDungHop: String?
    private let cacTruong: [TruongNhapDMX]
    private let cacNut: [NutHopThoaiDMX]

    private let nenMo = UIControl()
    private let cuon = UIScrollView()
    private let khungDMX = UIView()
    private let nhanLoi = UILabel()
    private var rangBuocDayCuon: NSLayoutConstraint?

    private enum OControl {
        case motDong(UITextField)
        case nhieuDong(UITextView)
    }
    private var cacONhap: [OControl] = []
    private var dsTextField: [UITextField] = []

    init(
        tieuDe: String,
        huongDan: String? = nil,
        noiDung: String? = nil,
        cacTruong: [TruongNhapDMX] = [],
        cacNut: [NutHopThoaiDMX]
    ) {
        self.tieuDeHop = tieuDe
        self.huongDanHop = huongDan
        self.noiDungHop = noiDung
        self.cacTruong = cacTruong
        self.cacNut = cacNut.isEmpty ? [NutHopThoaiDMX(tieuDe: "Đóng", kieu: .chinh)] : cacNut
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        taoGiaoDien()
        if !cacTruong.isEmpty {
            dangKyBanPhim()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let dau = dsTextField.first {
            dau.becomeFirstResponder()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func taoGiaoDien() {
        view.backgroundColor = .clear

        nenMo.backgroundColor = UIColor.black.withAlphaComponent(0.46)
        nenMo.addTarget(self, action: #selector(bamNenMo), for: .touchUpInside)
        nenMo.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(nenMo)

        cuon.showsVerticalScrollIndicator = false
        cuon.alwaysBounceVertical = false
        cuon.keyboardDismissMode = .interactive
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        let vungCanGiua = UIView()
        vungCanGiua.backgroundColor = .clear
        vungCanGiua.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(vungCanGiua)

        let tapNgoai = UITapGestureRecognizer(target: self, action: #selector(bamNenMo))
        tapNgoai.cancelsTouchesInView = false
        tapNgoai.delegate = self
        vungCanGiua.addGestureRecognizer(tapNgoai)

        // Khung chính chuẩn nhận diện Điện Máy Xanh (Nền xanh chủ đạo + Viền vàng đậm + Vạch vàng trái)
        khungDMX.backgroundColor = BangMauBCTD.nenMenuToi
        khungDMX.layer.cornerRadius = 16
        khungDMX.layer.borderWidth = 2.2
        khungDMX.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        khungDMX.clipsToBounds = true
        khungDMX.translatesAutoresizingMaskIntoConstraints = false
        vungCanGiua.addSubview(khungDMX)

        let vachVangTrai = UIView()
        vachVangTrai.backgroundColor = BangMauBCTD.vangSang
        vachVangTrai.translatesAutoresizingMaskIntoConstraints = false
        khungDMX.addSubview(vachVangTrai)

        let lbTieuDe = UILabel()
        lbTieuDe.text = tieuDeHop
        lbTieuDe.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbTieuDe.textColor = BangMauBCTD.vangSang
        lbTieuDe.numberOfLines = 2
        lbTieuDe.lineBreakMode = .byWordWrapping

        let nutX = UIButton(type: .system)
        nutX.setTitle("✕", for: .normal)
        nutX.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutX.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutX.backgroundColor = BangMauBCTD.vangSang
        nutX.layer.cornerRadius = 7
        nutX.layer.borderWidth = 1.0
        nutX.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutX.contentEdgeInsets = UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8)
        nutX.setContentHuggingPriority(.required, for: .horizontal)
        nutX.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutX.addTarget(self, action: #selector(bamDongNhanh), for: .touchUpInside)

        let hangDau = UIStackView(arrangedSubviews: [lbTieuDe, nutX])
        hangDau.axis = .horizontal
        hangDau.spacing = 8
        hangDau.alignment = .center

        let nganChinh = UIStackView(arrangedSubviews: [hangDau])
        nganChinh.axis = .vertical
        nganChinh.spacing = 9
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        khungDMX.addSubview(nganChinh)

        // Khung hướng dẫn chữ nhỏ gọn (nếu có)
        if let hd = huongDanHop?.trimmingCharacters(in: .whitespacesAndNewlines), !hd.isEmpty {
            let khungHD = UIView()
            khungHD.backgroundColor = UIColor.white.withAlphaComponent(0.12)
            khungHD.layer.cornerRadius = 9
            khungHD.layer.borderWidth = 1.0
            khungHD.layer.borderColor = BangMauBCTD.vangSang.withAlphaComponent(0.45).cgColor

            let lbHD = UILabel()
            lbHD.text = hd
            lbHD.font = .systemFont(ofSize: 11.0, weight: .medium)
            lbHD.textColor = UIColor.white.withAlphaComponent(0.95)
            lbHD.numberOfLines = 0
            lbHD.lineBreakMode = .byWordWrapping
            lbHD.translatesAutoresizingMaskIntoConstraints = false
            khungHD.addSubview(lbHD)

            NSLayoutConstraint.activate([
                lbHD.topAnchor.constraint(equalTo: khungHD.topAnchor, constant: 7),
                lbHD.bottomAnchor.constraint(equalTo: khungHD.bottomAnchor, constant: -7),
                lbHD.leadingAnchor.constraint(equalTo: khungHD.leadingAnchor, constant: 9),
                lbHD.trailingAnchor.constraint(equalTo: khungHD.trailingAnchor, constant: -9)
            ])
            nganChinh.addArrangedSubview(khungHD)
        }

        // Khung nội dung trắng bên trong viền vàng
        let khungNoiDung = UIView()
        khungNoiDung.backgroundColor = BangMauBCTD.nenThe
        khungNoiDung.layer.cornerRadius = 11
        khungNoiDung.layer.borderWidth = 1.6
        khungNoiDung.layer.borderColor = BangMauBCTD.vangSang.cgColor
        khungNoiDung.clipsToBounds = true

        let nganNoiDung = UIStackView()
        nganNoiDung.axis = .vertical
        nganNoiDung.spacing = 9
        nganNoiDung.translatesAutoresizingMaskIntoConstraints = false
        khungNoiDung.addSubview(nganNoiDung)

        if let nd = noiDungHop?.trimmingCharacters(in: .whitespacesAndNewlines), !nd.isEmpty {
            let lbND = UILabel()
            let style = NSMutableParagraphStyle()
            style.lineSpacing = 3.0
            let laDanhSach = nd.contains("\n") || nd.hasPrefix("•")
            style.alignment = laDanhSach ? .left : .center
            lbND.attributedText = NSAttributedString(
                string: nd,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 12.5, weight: .medium),
                    .foregroundColor: BangMauBCTD.chuChinh,
                    .paragraphStyle: style
                ]
            )
            lbND.numberOfLines = 0
            lbND.lineBreakMode = .byWordWrapping
            nganNoiDung.addArrangedSubview(lbND)
        }

        // Các ô nhập liệu (nếu có)
        for (idx, tr) in cacTruong.enumerated() {
            let lb = UILabel()
            lb.text = tr.nhan
            lb.font = .systemFont(ofSize: 11.5, weight: .bold)
            lb.textColor = BangMauBCTD.chuPhu

            let nhomO = UIStackView(arrangedSubviews: [lb])
            nhomO.axis = .vertical
            nhomO.spacing = 4

            if tr.laNhieuDong {
                let tv = UITextView()
                tv.font = .systemFont(ofSize: 13.0, weight: .medium)
                tv.textColor = BangMauBCTD.chuChinh
                tv.backgroundColor = BangMauBCTD.nenONhap
                tv.layer.cornerRadius = 9
                tv.layer.borderWidth = 1.0
                tv.layer.borderColor = BangMauBCTD.vienDam.cgColor
                tv.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
                tv.text = tr.giaTriMacDinh
                tv.heightAnchor.constraint(equalToConstant: 86).isActive = true
                if !tr.goiY.isEmpty {
                    let lbGoiY = UILabel()
                    lbGoiY.text = tr.goiY
                    lbGoiY.font = .systemFont(ofSize: 10.5, weight: .medium)
                    lbGoiY.textColor = BangMauBCTD.chuMo
                    lbGoiY.numberOfLines = 0
                    nhomO.addArrangedSubview(tv)
                    nhomO.addArrangedSubview(lbGoiY)
                } else {
                    nhomO.addArrangedSubview(tv)
                }
                cacONhap.append(.nhieuDong(tv))
            } else {
                let tf = UITextField()
                tf.heightAnchor.constraint(equalToConstant: 40).isActive = true
                BangMauBCTD.apDungONhap(tf, placeholder: tr.goiY)
                tf.font = .systemFont(ofSize: 13.5, weight: .medium)
                tf.text = tr.giaTriMacDinh
                tf.isSecureTextEntry = tr.laMatKhau
                if tr.khongVietHoa || tr.laMatKhau {
                    tf.autocapitalizationType = .none
                    tf.autocorrectionType = .no
                    tf.spellCheckingType = .no
                }
                tf.returnKeyType = (idx < cacTruong.count - 1) ? .next : .done
                tf.delegate = self

                if tr.laMatKhau {
                    let nutMat = UIButton(type: .system)
                    nutMat.setImage(UIImage(systemName: "eye.slash"), for: .normal)
                    nutMat.tintColor = BangMauBCTD.chuMo
                    nutMat.frame = CGRect(x: 0, y: 0, width: 36, height: 36)
                    nutMat.addAction(UIAction { [weak tf, weak nutMat] _ in
                        guard let tf, let nutMat else { return }
                        tf.isSecureTextEntry.toggle()
                        nutMat.setImage(UIImage(systemName: tf.isSecureTextEntry ? "eye.slash" : "eye"), for: .normal)
                    }, for: .touchUpInside)
                    tf.rightView = nutMat
                    tf.rightViewMode = .always
                } else {
                    tf.clearButtonMode = .whileEditing
                }
                nhomO.addArrangedSubview(tf)
                cacONhap.append(.motDong(tf))
                dsTextField.append(tf)
            }
            nganNoiDung.addArrangedSubview(nhomO)
        }

        nhanLoi.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanLoi.textColor = BangMauBCTD.doYeuChu
        nhanLoi.numberOfLines = 0
        nhanLoi.isHidden = true
        nganNoiDung.addArrangedSubview(nhanLoi)

        // Dựng nhóm nút hành động
        let buttons = cacNut.enumerated().map { idx, item -> UIButton in
            let b = taoNutHopThoai(item, tag: idx)
            return b
        }

        let xepNgang = (buttons.count == 2) && cacNut.allSatisfy { $0.tieuDe.count <= 20 }
        let nganNut = UIStackView(arrangedSubviews: buttons)
        nganNut.axis = xepNgang ? .horizontal : .vertical
        nganNut.spacing = 8
        nganNut.distribution = xepNgang ? .fillEqually : .fill
        nganNoiDung.addArrangedSubview(nganNut)

        NSLayoutConstraint.activate([
            nganNoiDung.topAnchor.constraint(equalTo: khungNoiDung.topAnchor, constant: 12),
            nganNoiDung.bottomAnchor.constraint(equalTo: khungNoiDung.bottomAnchor, constant: -12),
            nganNoiDung.leadingAnchor.constraint(equalTo: khungNoiDung.leadingAnchor, constant: 12),
            nganNoiDung.trailingAnchor.constraint(equalTo: khungNoiDung.trailingAnchor, constant: -12)
        ])

        nganChinh.addArrangedSubview(khungNoiDung)

        let dayCuon = cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        rangBuocDayCuon = dayCuon

        let chieuCaoToiThieu = vungCanGiua.heightAnchor.constraint(greaterThanOrEqualTo: cuon.frameLayoutGuide.heightAnchor)
        chieuCaoToiThieu.priority = .defaultHigh

        let rongToiDa = khungDMX.widthAnchor.constraint(lessThanOrEqualToConstant: 400)
        let mepTrai = khungDMX.leadingAnchor.constraint(equalTo: vungCanGiua.leadingAnchor, constant: 20)
        mepTrai.priority = .defaultHigh
        let mepPhai = khungDMX.trailingAnchor.constraint(equalTo: vungCanGiua.trailingAnchor, constant: -20)
        mepPhai.priority = .defaultHigh

        NSLayoutConstraint.activate([
            nenMo.topAnchor.constraint(equalTo: view.topAnchor),
            nenMo.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            nenMo.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            nenMo.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            cuon.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dayCuon,

            vungCanGiua.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor),
            vungCanGiua.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor),
            vungCanGiua.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor),
            vungCanGiua.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor),
            vungCanGiua.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor),
            chieuCaoToiThieu,

            khungDMX.centerXAnchor.constraint(equalTo: vungCanGiua.centerXAnchor),
            khungDMX.centerYAnchor.constraint(equalTo: vungCanGiua.centerYAnchor),
            khungDMX.leadingAnchor.constraint(greaterThanOrEqualTo: vungCanGiua.leadingAnchor, constant: 18),
            khungDMX.trailingAnchor.constraint(lessThanOrEqualTo: vungCanGiua.trailingAnchor, constant: -18),
            mepTrai,
            mepPhai,
            rongToiDa,
            khungDMX.topAnchor.constraint(greaterThanOrEqualTo: vungCanGiua.topAnchor, constant: 16),
            khungDMX.bottomAnchor.constraint(lessThanOrEqualTo: vungCanGiua.bottomAnchor, constant: -16),

            vachVangTrai.topAnchor.constraint(equalTo: khungDMX.topAnchor),
            vachVangTrai.bottomAnchor.constraint(equalTo: khungDMX.bottomAnchor),
            vachVangTrai.leadingAnchor.constraint(equalTo: khungDMX.leadingAnchor),
            vachVangTrai.widthAnchor.constraint(equalToConstant: 4.5),

            nganChinh.topAnchor.constraint(equalTo: khungDMX.topAnchor, constant: 12),
            nganChinh.bottomAnchor.constraint(equalTo: khungDMX.bottomAnchor, constant: -12),
            nganChinh.leadingAnchor.constraint(equalTo: vachVangTrai.trailingAnchor, constant: 10),
            nganChinh.trailingAnchor.constraint(equalTo: khungDMX.trailingAnchor, constant: -12)
        ])
    }

    private func taoNutHopThoai(_ item: NutHopThoaiDMX, tag: Int) -> UIButton {
        let nut = UIButton(type: .system)
        nut.tag = tag
        nut.setTitle(item.tieuDe, for: .normal)
        nut.titleLabel?.numberOfLines = 2
        nut.titleLabel?.textAlignment = .center
        nut.titleLabel?.lineBreakMode = .byWordWrapping
        nut.layer.cornerRadius = 9
        nut.contentEdgeInsets = UIEdgeInsets(top: 9, left: 10, bottom: 9, right: 10)
        nut.heightAnchor.constraint(greaterThanOrEqualToConstant: 38).isActive = true

        switch item.kieu {
        case .chinh:
            nut.titleLabel?.font = .systemFont(ofSize: 13.0, weight: .heavy)
            nut.backgroundColor = BangMauBCTD.vangSang
            nut.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
            nut.layer.borderWidth = 1.4
            nut.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        case .xanh:
            nut.titleLabel?.font = .systemFont(ofSize: 13.0, weight: .bold)
            nut.backgroundColor = BangMauBCTD.xanhChuDao
            nut.setTitleColor(.white, for: .normal)
            nut.layer.borderWidth = 1.2
            nut.layer.borderColor = BangMauBCTD.vangSang.withAlphaComponent(0.75).cgColor
        case .nguyHiem:
            nut.titleLabel?.font = .systemFont(ofSize: 13.0, weight: .bold)
            nut.backgroundColor = BangMauBCTD.doYeuPill
            nut.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
            nut.layer.borderWidth = 1.0
            nut.layer.borderColor = BangMauBCTD.doYeuVach.withAlphaComponent(0.45).cgColor
        case .huy:
            nut.titleLabel?.font = .systemFont(ofSize: 13.0, weight: .bold)
            nut.backgroundColor = BangMauBCTD.nenThePhu
            nut.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
            nut.layer.borderWidth = 1.0
            nut.layer.borderColor = BangMauBCTD.vienThe.cgColor
        }
        nut.addTarget(self, action: #selector(bamNut(_:)), for: .touchUpInside)
        return nut
    }

    private func docCacGiaTri() -> [String] {
        cacONhap.map {
            switch $0 {
            case .motDong(let tf): return tf.text ?? ""
            case .nhieuDong(let tv): return tv.text ?? ""
            }
        }
    }

    @objc private func bamNut(_ sender: UIButton) {
        guard sender.tag >= 0 && sender.tag < cacNut.count else { return }
        let nut = cacNut[sender.tag]
        let giaTri = docCacGiaTri()
        if let loi = nut.kiemTra?(giaTri), !loi.isEmpty {
            nhanLoi.text = loi
            nhanLoi.isHidden = false
            return
        }
        nhanLoi.isHidden = true
        view.endEditing(true)
        dismiss(animated: true) {
            nut.khiBam?(giaTri)
        }
    }

    @objc private func bamDongNhanh() {
        view.endEditing(true)
        let nutHuy = cacNut.first(where: { $0.kieu == .huy })
        dismiss(animated: true) {
            nutHuy?.khiBam?([])
        }
    }

    @objc private func bamNenMo() {
        let dangNhap = cacONhap.contains {
            switch $0 {
            case .motDong(let tf): return tf.isFirstResponder
            case .nhieuDong(let tv): return tv.isFirstResponder
            }
        }
        if dangNhap {
            view.endEditing(true)
        } else {
            bamDongNhanh()
        }
    }

    private func dangKyBanPhim() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(banPhimThayDoi(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(banPhimAn(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @objc private func banPhimThayDoi(_ note: Notification) {
        guard let info = note.userInfo,
              let frameVal = info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
        let kbFrame = view.convert(frameVal.cgRectValue, from: view.window)
        let chieuCaoChe = max(0, view.bounds.maxY - kbFrame.minY)
        let duration = (info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        rangBuocDayCuon?.constant = -chieuCaoChe
        UIView.animate(withDuration: duration) {
            self.view.layoutIfNeeded()
        }
    }

    @objc private func banPhimAn(_ note: Notification) {
        let duration = (note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        rangBuocDayCuon?.constant = 0
        UIView.animate(withDuration: duration) {
            self.view.layoutIfNeeded()
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let diem = touch.location(in: khungDMX)
        return !khungDMX.bounds.contains(diem)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if let idx = dsTextField.firstIndex(where: { $0 === textField }), idx + 1 < dsTextField.count {
            dsTextField[idx + 1].becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
        }
        return true
    }
}

extension UIViewController {
    func trinhBayPopupAnToanDMX(_ vc: UIViewController) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.trinhBayPopupAnToanDMX(vc)
            }
            return
        }
        guard viewIfLoaded?.window != nil else { return }
        var top: UIViewController = self
        while let p = top.presentedViewController {
            if p.isBeingDismissed {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
                    self?.trinhBayPopupAnToanDMX(vc)
                }
                return
            }
            top = p
        }
        top.present(vc, animated: true)
    }

    func hienMenuChon(
        tieuDe: String? = nil,
        thongDiep: String? = nil,
        cacMuc: [MucChonDMX],
        canGiuaText: Bool = false
    ) {
        let hop = HopChonDMXController(
            tieuDe: tieuDe,
            thongDiep: thongDiep,
            cacMuc: cacMuc,
            canGiuaText: canGiuaText
        )
        trinhBayPopupAnToanDMX(hop)
    }

    func hienHopThoaiDMX(
        tieuDe: String,
        huongDan: String? = nil,
        noiDung: String? = nil,
        cacTruong: [TruongNhapDMX] = [],
        cacNut: [NutHopThoaiDMX]
    ) {
        let hop = HopThongBaoDMXController(
            tieuDe: tieuDe,
            huongDan: huongDan,
            noiDung: noiDung,
            cacTruong: cacTruong,
            cacNut: cacNut
        )
        trinhBayPopupAnToanDMX(hop)
    }

    func hienHopThongBaoDMX(
        tieuDe: String,
        noiDung: String,
        nutDong: String = "OK",
        khiDong: (() -> Void)? = nil
    ) {
        hienHopThoaiDMX(
            tieuDe: tieuDe,
            noiDung: noiDung,
            cacNut: [NutHopThoaiDMX(tieuDe: nutDong, kieu: .chinh, khiBam: { _ in khiDong?() })]
        )
    }

    func hienHopXacNhanDMX(
        tieuDe: String,
        noiDung: String,
        nutXacNhan: String,
        nguyHiem: Bool = false,
        nutHuy: String = "Huỷ",
        khiXacNhan: @escaping () -> Void
    ) {
        hienHopThoaiDMX(
            tieuDe: tieuDe,
            noiDung: noiDung,
            cacNut: [
                NutHopThoaiDMX(tieuDe: nutHuy, kieu: .huy),
                NutHopThoaiDMX(tieuDe: nutXacNhan, kieu: nguyHiem ? .nguyHiem : .chinh, khiBam: { _ in khiXacNhan() })
            ]
        )
    }
}

extension UIView {
    /// Đảm bảo mọi UILabel và UIButton bên trong view luôn hiển thị trọn vẹn văn bản, tự xuống dòng, không bao giờ hiện dấu "..."
    func damBaoHienThiDayDuText() {
        if let lb = self as? UILabel {
            lb.numberOfLines = 0
            lb.lineBreakMode = .byWordWrapping
            lb.adjustsFontSizeToFitWidth = false
        } else if let bt = self as? UIButton {
            bt.titleLabel?.numberOfLines = 0
            bt.titleLabel?.lineBreakMode = .byWordWrapping
            bt.titleLabel?.adjustsFontSizeToFitWidth = false
        }
        for sub in subviews {
            sub.damBaoHienThiDayDuText()
        }
    }
}

extension UIAlertController {
    open override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        view.damBaoHienThiDayDuText()
    }
}

enum TienIchNgay {
    static let lich: Calendar = {
        var lich = Calendar(identifier: .gregorian)
        lich.locale = Locale(identifier: "vi_VN")
        lich.timeZone = .current
        return lich
    }()

    static let khoa: DateFormatter = {
        let dinhDang = DateFormatter()
        dinhDang.calendar = lich
        dinhDang.locale = Locale(identifier: "vi_VN")
        dinhDang.dateFormat = "yyyy-MM-dd"
        return dinhDang
    }()

    static let hienThiNgay: DateFormatter = {
        let dinhDang = DateFormatter()
        dinhDang.calendar = lich
        dinhDang.locale = Locale(identifier: "vi_VN")
        dinhDang.dateFormat = "dd/MM/yyyy"
        return dinhDang
    }()

    static let hienThiGioPhut: DateFormatter = {
        let dinhDang = DateFormatter()
        dinhDang.calendar = lich
        dinhDang.locale = Locale(identifier: "vi_VN")
        dinhDang.dateFormat = "HH:mm dd/MM/yyyy"
        return dinhDang
    }()

    static func heSoDuBaoThang(cho ngay: Date = Date()) -> Double {
        let soNgayTrongThang = Double(lich.range(of: .day, in: .month, for: ngay)?.count ?? 30)
        let ngayHienTai = Double(max(1, lich.component(.day, from: ngay)))
        return max(1.0, soNgayTrongThang / ngayHienTai)
    }
}

extension Double {
    private static let boDinhDangVN: NumberFormatter = {
        let df = NumberFormatter()
        df.locale = Locale(identifier: "vi_VN")
        df.numberStyle = .decimal
        df.minimumFractionDigits = 2
        df.maximumFractionDigits = 2
        return df
    }()

    private static let boDinhDangNguyenVN: NumberFormatter = {
        let df = NumberFormatter()
        df.locale = Locale(identifier: "vi_VN")
        df.numberStyle = .decimal
        df.minimumFractionDigits = 0
        df.maximumFractionDigits = 0
        return df
    }()

    private static let boDinhDangSoLieuNguyenUS: NumberFormatter = {
        let df = NumberFormatter()
        df.locale = Locale(identifier: "en_US")
        df.numberStyle = .decimal
        df.minimumFractionDigits = 0
        df.maximumFractionDigits = 0
        return df
    }()

    private static let boDinhDangSoLieuThapPhanUS: NumberFormatter = {
        let df = NumberFormatter()
        df.locale = Locale(identifier: "en_US")
        df.numberStyle = .decimal
        df.minimumFractionDigits = 2
        df.maximumFractionDigits = 2
        return df
    }()

    var chuoiSoVN: String {
        Double.boDinhDangVN.string(from: NSNumber(value: self)) ?? String(format: "%.2f", self)
    }

    var chuoiSoNguyenVN: String {
        Double.boDinhDangNguyenVN.string(from: NSNumber(value: self.rounded())) ?? String(format: "%.0f", self)
    }

    var chuoiSoMotLeVN: String {
        if abs(self) < 0.005 { return "0" }
        return String(format: "%.1f", self).replacingOccurrences(of: ".", with: ",")
    }

    var chuoiSoGonVN: String {
        if abs(self.rounded() - self) < 0.005 {
            return chuoiSoNguyenVN
        }
        return chuoiSoVN
    }

    var chuoiPhanTramVN: String {
        "\(self.chuoiSoVN)%"
    }

    var chuoiSoLieu: String {
        if abs(self.rounded() - self) < 0.005 {
            return Double.boDinhDangSoLieuNguyenUS.string(from: NSNumber(value: self.rounded())) ?? String(format: "%.0f", self)
        }
        return Double.boDinhDangSoLieuThapPhanUS.string(from: NSNumber(value: self)) ?? String(format: "%.2f", self)
    }

    var chuoiChenhLech: String {
        if abs(self) < 0.005 { return "0" }
        let dau = self > 0 ? "+" : ""
        return "\(dau)\(self.chuoiSoLieu)"
    }

    var chuoiPhanTram: String {
        if abs(self.rounded() - self) < 0.05 {
            return String(format: "%.0f%%", self)
        }
        return String(format: "%.1f%%", self)
    }
}
