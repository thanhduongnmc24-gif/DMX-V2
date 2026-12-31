import UIKit

enum BoLocThiDua: Int {
    case tatCa = 0
    case daDat = 1
    case chuaDat = 2
}

enum KieuSapXepThiDua: Int, CaseIterable {
    case phanTramCaoThap = 0
    case phanTramThapCao = 1
    case tenAZ = 2
    case tenZA = 3
    case thuTuGoc = 4

    var nhan: String {
        switch self {
        case .phanTramCaoThap: return "% HT: Cao → Thấp"
        case .phanTramThapCao: return "% HT: Thấp → Cao"
        case .tenAZ: return "Ngành hàng: A → Z"
        case .tenZA: return "Ngành hàng: Z → A"
        case .thuTuGoc: return "Thứ tự quét gốc"
        }
    }

    var nhanNgan: String {
        switch self {
        case .phanTramCaoThap: return "HT Cao↓"
        case .phanTramThapCao: return "HT Thấp↑"
        case .tenAZ: return "Tên A-Z"
        case .tenZA: return "Tên Z-A"
        case .thuTuGoc: return "Mặc định"
        }
    }
}

extension UIView {
    func timViewControllerCha() -> UIViewController? {
        var phanHoi: UIResponder? = self
        while let tiep = phanHoi?.next {
            if let vc = tiep as? UIViewController {
                return vc
            }
            phanHoi = tiep
        }
        return nil
    }

    private func apDungKieuSangDeQuy(scale: CGFloat) {
        overrideUserInterfaceStyle = .light
        if bounds.width > 0 && bounds.height > 0 {
            layer.contentsScale = scale
            if self is VeBieuDoCotRealtimeView || self is VeBieuDoSucKhoeNhanVienView {
                layer.setNeedsDisplay()
                layer.displayIfNeeded()
            }
        }
        for sub in subviews {
            sub.apDungKieuSangDeQuy(scale: scale)
        }
    }

    func buocBoCucToanBo() {
        overrideUserInterfaceStyle = .light
        setNeedsLayout()
        layoutIfNeeded()
        apDungKieuSangDeQuy(scale: 2.0)
    }

    func ketXuatAnhChuanSang(scale: CGFloat = 2.0) -> UIImage? {
        guard bounds.width > 1, bounds.height > 1 else { return nil }
        let traitSang = UITraitCollection(userInterfaceStyle: .light)
        var ketQua: UIImage?
        let maxCanh = max(bounds.width, bounds.height)
        let scaleAnToan: CGFloat = maxCanh > 3400 ? min(scale, 2.5) : min(scale, 3.0)
        traitSang.performAsCurrent {
            self.overrideUserInterfaceStyle = .light
            self.setNeedsLayout()
            self.layoutIfNeeded()
            self.apDungKieuSangDeQuy(scale: scaleAnToan)
            CATransaction.flush()

            let fmt = UIGraphicsImageRendererFormat.default()
            fmt.scale = scaleAnToan
            fmt.opaque = true
            if #available(iOS 12.0, *) {
                fmt.preferredRange = .standard
            }
            ketQua = UIGraphicsImageRenderer(size: self.bounds.size, format: fmt).image { ctx in
                (self.backgroundColor ?? .white).setFill()
                ctx.fill(self.bounds)
                self.layer.render(in: ctx.cgContext)
            }
        }
        return ketQua
    }
}

// MARK: - Thẻ Chỉ Số Gradient & Cụm 8 Thẻ "Chỉ Số Chính" (Chữ đồng nhất kích cỡ, tự xuống dòng, không bao giờ "...")

final class TheDoanhThuView: UIControl {
    private let lopGradient = CAGradientLayer()
    private let nenDauThe = UIView()
    private let vachTrai = UIView()
    private let nhanTieuDe = UILabel()
    private let nhanGiaTriChinh = UILabel()
    private let vachKe = UIView()
    private let nhanTarget = UILabel()
    private let chamTron = UIView()
    private let mauNhan: UIColor
    private let mauSoChinh: UIColor
    private let noiBatSo: Bool
    private let nenNoiBat: Bool

    override var frame: CGRect {
        didSet { capNhatBoCucThe() }
    }

    override var bounds: CGRect {
        didSet { capNhatBoCucThe() }
    }

    init(tieuDe: String, mauBatDau: UIColor, mauKetThuc: UIColor, hienChamTron: Bool = false, nenNoiBat: Bool = false) {
        self.mauNhan = mauBatDau
        self.mauSoChinh = mauKetThuc
        self.noiBatSo = hienChamTron
        self.nenNoiBat = nenNoiBat
        super.init(frame: .zero)
        let dungNenGradient = nenNoiBat && !BangMauBCTD.laToiNeon
        backgroundColor = dungNenGradient ? .clear : BangMauBCTD.nenThe
        layer.cornerRadius = 10
        layer.borderWidth = 1
        layer.borderColor = (nenNoiBat ? mauBatDau.withAlphaComponent(BangMauBCTD.laToiNeon ? 0.45 : 0.55) : BangMauBCTD.vienThe).cgColor
        clipsToBounds = true

        if dungNenGradient {
            lopGradient.colors = [mauBatDau.cgColor, mauKetThuc.cgColor]
            lopGradient.startPoint = CGPoint(x: 0, y: 0)
            lopGradient.endPoint = CGPoint(x: 1, y: 1)
            layer.insertSublayer(lopGradient, at: 0)
        }
        nenDauThe.backgroundColor = dungNenGradient ? UIColor.white.withAlphaComponent(0.12) : mauBatDau.withAlphaComponent(BangMauBCTD.laToiNeon ? 0.14 : 0.16)
        vachTrai.backgroundColor = dungNenGradient ? UIColor.white.withAlphaComponent(0.72) : mauBatDau

        nhanTieuDe.text = tieuDe
        nhanTieuDe.font = .systemFont(ofSize: 8.5, weight: .bold)
        nhanTieuDe.textColor = dungNenGradient ? UIColor.white.withAlphaComponent(0.94) : BangMauBCTD.chuPhu
        nhanTieuDe.textAlignment = .center
        nhanTieuDe.numberOfLines = 0
        nhanTieuDe.lineBreakMode = .byWordWrapping
        nhanTieuDe.adjustsFontSizeToFitWidth = false

        nhanGiaTriChinh.text = "0,00"
        nhanGiaTriChinh.font = .systemFont(ofSize: 13.0, weight: .heavy)
        nhanGiaTriChinh.textColor = dungNenGradient ? .white : (nenNoiBat && BangMauBCTD.laToiNeon ? BangMauBCTD.vangChuDao : (nenNoiBat ? mauKetThuc : (hienChamTron ? mauKetThuc : BangMauBCTD.chuChinh)))
        nhanGiaTriChinh.textAlignment = .center
        nhanGiaTriChinh.numberOfLines = 0
        nhanGiaTriChinh.lineBreakMode = .byWordWrapping
        nhanGiaTriChinh.adjustsFontSizeToFitWidth = false

        vachKe.backgroundColor = dungNenGradient ? UIColor.white.withAlphaComponent(0.28) : BangMauBCTD.vienThe

        nhanTarget.text = "TARGET: 0,00"
        nhanTarget.font = .systemFont(ofSize: 8.0, weight: .bold)
        nhanTarget.textColor = dungNenGradient ? UIColor.white.withAlphaComponent(0.88) : BangMauBCTD.chuMo
        nhanTarget.textAlignment = .center
        nhanTarget.numberOfLines = 0
        nhanTarget.lineBreakMode = .byWordWrapping
        nhanTarget.adjustsFontSizeToFitWidth = false

        chamTron.backgroundColor = mauBatDau
        chamTron.layer.cornerRadius = 2.5
        chamTron.isHidden = !hienChamTron

        [nenDauThe, vachTrai, nhanTieuDe, nhanGiaTriChinh, vachKe, nhanTarget, chamTron].forEach {
            $0.isUserInteractionEnabled = false
            addSubview($0)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        capNhatBoCucThe()
    }

    private func capNhatBoCucThe() {
        let w = bounds.width
        let h = bounds.height
        guard w > 10, h > 10 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lopGradient.frame = bounds
        CATransaction.commit()

        // Cố định toạ độ Y của vùng tiêu đề, số chính và đường gạch ngang theo chiều cao thẻ H
        // để mọi thẻ trên cùng 1 hàng có số chính và đường gạch ngang thẳng hàng ngang tuyệt đối
        let yTieuDe = round(h * 0.03)
        let caoTieuDe = round(h * 0.31)
        let yGiaTri = yTieuDe + caoTieuDe
        let caoGiaTri = round(h * 0.27)
        let yVachKe = yGiaTri + caoGiaTri + 1
        let yTarget = yVachKe + 2
        let caoTarget = max(12, h - yTarget - 2)

        vachTrai.frame = CGRect(x: 0, y: 0, width: 3.5, height: h)
        nenDauThe.frame = CGRect(x: 3.5, y: 0, width: max(4, w - 3.5), height: yGiaTri)
        nhanTieuDe.frame = CGRect(x: 5, y: yTieuDe, width: max(8, w - 8), height: caoTieuDe)
        chamTron.frame = CGRect(x: max(4, w - 8), y: max(3, yTieuDe + 2), width: 5, height: 5)
        nhanGiaTriChinh.frame = CGRect(x: 5, y: yGiaTri, width: max(8, w - 8), height: caoGiaTri)
        vachKe.frame = CGRect(x: 6, y: yVachKe, width: max(8, w - 10), height: 1)
        nhanTarget.frame = CGRect(x: 5, y: yTarget, width: max(8, w - 8), height: caoTarget)
    }

    func capNhatNoiDung(chinh: String, phu: String, coLon: Bool = false) {
        nhanGiaTriChinh.text = chinh
        nhanTarget.text = phu
        nhanTieuDe.font = .systemFont(ofSize: coLon ? 15.0 : 8.5, weight: .bold)
        nhanGiaTriChinh.font = .systemFont(ofSize: coLon ? 24.0 : 13.0, weight: .heavy)
        nhanTarget.font = .systemFont(ofSize: coLon ? 13.5 : 8.0, weight: .bold)

        if nenNoiBat {
            nhanGiaTriChinh.textColor = .white
        } else if chinh.hasPrefix("+") {
            nhanGiaTriChinh.textColor = BangMauBCTD.xanhDatChu
        } else if chinh.hasPrefix("-") && chinh != "--" {
            nhanGiaTriChinh.textColor = BangMauBCTD.doYeuChu
        } else {
            nhanGiaTriChinh.textColor = noiBatSo ? mauSoChinh : BangMauBCTD.chuChinh
        }
        capNhatBoCucThe()
    }

    func capNhatTieuDe(_ tieuDe: String) {
        nhanTieuDe.text = tieuDe
        capNhatBoCucThe()
    }

    func capNhat(doanhThu: Double, target: Double) {
        if doanhThu == 0 && target == 0 {
            nhanGiaTriChinh.text = "Chạm nhập/quét"
            nhanTarget.text = "TARGET: --"
        } else {
            nhanGiaTriChinh.text = doanhThu.chuoiSoVN
            if target > 0 {
                let pt = (doanhThu / target) * 100.0
                nhanTarget.text = "TARGET: \(target.chuoiSoVN) (\(pt.chuoiPhanTramVN))"
            } else {
                nhanTarget.text = "TARGET: 0,00"
            }
        }
        capNhatBoCucThe()
    }
}

// MARK: - Vòng tròn tiến độ KPI & Dải 4 chỉ số ngang (Bố cục mới cho iOS)

private final class VongTronChiSoView: UIView {
    private let khungVong = UIView()
    private let lopNen = CAShapeLayer()
    private let lopTienDo = CAShapeLayer()
    private let nhanTren = UILabel()
    private let nhanChinh = UILabel()
    private let nhanPhuTrong = UILabel()
    private let nhanChan = UILabel()
    private var tyLeHienTai: CGFloat = 0

    init(mauNenVong: UIColor, mauTienDo: UIColor, mauChuChinh: UIColor) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false

        khungVong.translatesAutoresizingMaskIntoConstraints = false
        khungVong.isUserInteractionEnabled = false
        addSubview(khungVong)

        lopNen.fillColor = UIColor.clear.cgColor
        lopNen.strokeColor = mauNenVong.cgColor
        lopNen.lineWidth = 7.5
        khungVong.layer.addSublayer(lopNen)

        lopTienDo.fillColor = UIColor.clear.cgColor
        lopTienDo.strokeColor = mauTienDo.cgColor
        lopTienDo.lineWidth = 7.5
        lopTienDo.lineCap = .round
        lopTienDo.strokeEnd = 0
        khungVong.layer.addSublayer(lopTienDo)

        nhanTren.font = .systemFont(ofSize: 9.5, weight: .semibold)
        nhanTren.textColor = BangMauBCTD.chuPhu
        nhanTren.textAlignment = .center
        nhanTren.adjustsFontSizeToFitWidth = true
        nhanTren.minimumScaleFactor = 0.72

        nhanChinh.font = .monospacedDigitSystemFont(ofSize: 15.0, weight: .heavy)
        nhanChinh.textColor = mauChuChinh
        nhanChinh.textAlignment = .center
        nhanChinh.adjustsFontSizeToFitWidth = true
        nhanChinh.minimumScaleFactor = 0.62

        nhanPhuTrong.font = .monospacedDigitSystemFont(ofSize: 9.2, weight: .semibold)
        nhanPhuTrong.textColor = BangMauBCTD.chuPhu
        nhanPhuTrong.textAlignment = .center
        nhanPhuTrong.adjustsFontSizeToFitWidth = true
        nhanPhuTrong.minimumScaleFactor = 0.70
        nhanPhuTrong.isHidden = true

        let nganGiua = UIStackView(arrangedSubviews: [nhanTren, nhanChinh, nhanPhuTrong])
        nganGiua.axis = .vertical
        nganGiua.alignment = .fill
        nganGiua.spacing = 1
        nganGiua.translatesAutoresizingMaskIntoConstraints = false
        khungVong.addSubview(nganGiua)

        nhanChan.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)
        nhanChan.textColor = BangMauBCTD.chuPhu
        nhanChan.textAlignment = .center
        nhanChan.adjustsFontSizeToFitWidth = true
        nhanChan.minimumScaleFactor = 0.70
        nhanChan.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nhanChan)

        NSLayoutConstraint.activate([
            khungVong.topAnchor.constraint(equalTo: topAnchor),
            khungVong.centerXAnchor.constraint(equalTo: centerXAnchor),
            khungVong.widthAnchor.constraint(equalToConstant: 88),
            khungVong.heightAnchor.constraint(equalToConstant: 88),

            nganGiua.centerYAnchor.constraint(equalTo: khungVong.centerYAnchor),
            nganGiua.leadingAnchor.constraint(equalTo: khungVong.leadingAnchor, constant: 10),
            nganGiua.trailingAnchor.constraint(equalTo: khungVong.trailingAnchor, constant: -10),

            nhanChan.topAnchor.constraint(equalTo: khungVong.bottomAnchor, constant: 5),
            nhanChan.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            nhanChan.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            nhanChan.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let r = min(khungVong.bounds.width, khungVong.bounds.height) / 2.0 - 4.0
        guard r > 4 else { return }
        let tam = CGPoint(x: khungVong.bounds.midX, y: khungVong.bounds.midY)
        let path = UIBezierPath(
            arcCenter: tam,
            radius: r,
            startAngle: -.pi / 2.0,
            endAngle: 1.5 * .pi,
            clockwise: true
        )
        lopNen.path = path.cgPath
        lopTienDo.path = path.cgPath
        lopTienDo.strokeEnd = tyLeHienTai
    }

    func capNhat(tieuDe: String, chinh: String, phuTrong: String? = nil, chan: String, phanTram: Double) {
        nhanTren.text = tieuDe
        nhanChinh.text = chinh
        if let phuTrong, !phuTrong.isEmpty {
            nhanPhuTrong.text = phuTrong
            nhanPhuTrong.isHidden = false
        } else {
            nhanPhuTrong.text = nil
            nhanPhuTrong.isHidden = true
        }
        nhanChan.text = chan
        tyLeHienTai = CGFloat(min(1.0, max(0.0, phanTram / 100.0)))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lopTienDo.strokeEnd = tyLeHienTai
        CATransaction.commit()
        setNeedsLayout()
    }
}

private final class CotChiSoNgangView: UIView {
    private let nhanTieuDe = UILabel()
    private let khungPill = UIView()
    private let nhanGiaTri = UILabel()
    private let nhanPhu = UILabel()

    init(tieuDe: String) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false

        nhanTieuDe.text = tieuDe
        nhanTieuDe.font = .systemFont(ofSize: 10.5, weight: .semibold)
        nhanTieuDe.textColor = BangMauBCTD.chuPhu
        nhanTieuDe.textAlignment = .center
        nhanTieuDe.adjustsFontSizeToFitWidth = true
        nhanTieuDe.minimumScaleFactor = 0.72

        khungPill.layer.cornerRadius = 9
        khungPill.backgroundColor = .clear
        khungPill.translatesAutoresizingMaskIntoConstraints = false

        nhanGiaTri.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .heavy)
        nhanGiaTri.textColor = BangMauBCTD.chuChinh
        nhanGiaTri.textAlignment = .center
        nhanGiaTri.adjustsFontSizeToFitWidth = true
        nhanGiaTri.minimumScaleFactor = 0.65
        nhanGiaTri.translatesAutoresizingMaskIntoConstraints = false
        khungPill.addSubview(nhanGiaTri)

        NSLayoutConstraint.activate([
            nhanGiaTri.topAnchor.constraint(equalTo: khungPill.topAnchor, constant: 2),
            nhanGiaTri.bottomAnchor.constraint(equalTo: khungPill.bottomAnchor, constant: -2),
            nhanGiaTri.leadingAnchor.constraint(equalTo: khungPill.leadingAnchor, constant: 6),
            nhanGiaTri.trailingAnchor.constraint(equalTo: khungPill.trailingAnchor, constant: -6)
        ])

        nhanPhu.font = .monospacedDigitSystemFont(ofSize: 10.0, weight: .semibold)
        nhanPhu.textColor = BangMauBCTD.chuPhu
        nhanPhu.textAlignment = .center
        nhanPhu.adjustsFontSizeToFitWidth = true
        nhanPhu.minimumScaleFactor = 0.70

        let ngan = UIStackView(arrangedSubviews: [nhanTieuDe, khungPill, nhanPhu])
        ngan.axis = .vertical
        ngan.alignment = .center
        ngan.spacing = 3
        ngan.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.centerYAnchor.constraint(equalTo: centerYAnchor),
            ngan.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            ngan.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    func capNhat(giaTri: String, phu: String, mauPill: UIColor? = nil, mauChu: UIColor? = nil) {
        nhanGiaTri.text = giaTri
        nhanPhu.text = phu
        if let mauPill {
            khungPill.backgroundColor = mauPill
            nhanGiaTri.font = .monospacedDigitSystemFont(ofSize: 12.0, weight: .heavy)
        } else {
            khungPill.backgroundColor = .clear
            nhanGiaTri.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .heavy)
        }
        nhanGiaTri.textColor = mauChu ?? BangMauBCTD.chuChinh
    }
}

final class CumChiSoChinhView: UIControl {
    var khiDoiCheDoDoanhThu: ((LoaiCheDoDoanhThu) -> Void)?
    var khiBamBieuDo: (() -> Void)?
    var khiBamVungThe: (() -> Void)?

    private var cheDoDoanhThu: LoaiCheDoDoanhThu = .luyKe
    private var dangXemBieuDo: Bool = false
    private let nutLuyKe = UIButton(type: .custom)
    private let nutRealtime = UIButton(type: .custom)
    private let nutBieuDo = UIButton(type: .custom)
    private var luoiThe: UIStackView!

    private let vongDTQD = VongTronChiSoView(
        mauNenVong: UIColor(red: 0.90, green: 0.92, blue: 0.96, alpha: 1.0),
        mauTienDo: UIColor(red: 0.26, green: 0.36, blue: 0.66, alpha: 1.0),
        mauChuChinh: UIColor(red: 0.12, green: 0.23, blue: 0.54, alpha: 1.0)
    )
    private let vongHTDuKien = VongTronChiSoView(
        mauNenVong: UIColor(red: 0.86, green: 0.92, blue: 1.0, alpha: 1.0),
        mauTienDo: UIColor(red: 0.23, green: 0.43, blue: 0.96, alpha: 1.0),
        mauChuChinh: UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1.0)
    )
    private let vongThiDua = VongTronChiSoView(
        mauNenVong: UIColor(red: 1.0, green: 0.94, blue: 0.82, alpha: 1.0),
        mauTienDo: UIColor(red: 0.90, green: 0.66, blue: 0.23, alpha: 1.0),
        mauChuChinh: UIColor(red: 0.72, green: 0.51, blue: 0.09, alpha: 1.0)
    )

    private let cotTraGop = CotChiSoNgangView(tieuDe: "Trả góp")
    private let cotLuotKhach = CotChiSoNgangView(tieuDe: "Lượt KH")
    private let cotQuyDoi = CotChiSoNgangView(tieuDe: "Quy đổi")
    private let cotTangGiam = CotChiSoNgangView(tieuDe: "Tăng/Giảm")

    private let coLon: Bool
    private let anHangNutCheDo: Bool

    init(coLon: Bool = false, anHangNutCheDo: Bool = false) {
        self.coLon = coLon
        self.anHangNutCheDo = anHangNutCheDo
        super.init(frame: .zero)
        taoGiaoDien()
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    private func cauHinhNutCheDo(_ nut: UIButton, tieuDe: String) {
        nut.setTitle(tieuDe, for: .normal)
        nut.titleLabel?.font = .systemFont(ofSize: coLon ? 13.5 : 12.0, weight: .bold)
        nut.titleLabel?.numberOfLines = 0
        nut.titleLabel?.lineBreakMode = .byWordWrapping
        nut.titleLabel?.textAlignment = .center
        nut.titleLabel?.adjustsFontSizeToFitWidth = false
        nut.contentEdgeInsets = UIEdgeInsets(top: 5, left: 6, bottom: 5, right: 6)
        nut.layer.cornerRadius = 10
        nut.layer.borderWidth = 1
    }

    private func taoVachDoc() -> UIView {
        let v = UIView()
        v.backgroundColor = BangMauBCTD.vienThe
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 1).isActive = true
        return v
    }

    private func taoGiaoDien() {
        nutLuyKe.tag = LoaiCheDoDoanhThu.luyKe.rawValue
        cauHinhNutCheDo(nutLuyKe, tieuDe: "📊 Lũy kế")
        nutLuyKe.addTarget(self, action: #selector(bamChonCheDo(_:)), for: .touchUpInside)

        nutRealtime.tag = LoaiCheDoDoanhThu.realtime.rawValue
        cauHinhNutCheDo(nutRealtime, tieuDe: "⚡ Realtime")
        nutRealtime.addTarget(self, action: #selector(bamChonCheDo(_:)), for: .touchUpInside)

        cauHinhNutCheDo(nutBieuDo, tieuDe: "📈 Biểu đồ")
        nutBieuDo.isHidden = coLon
        nutBieuDo.addTarget(self, action: #selector(bamNutBieuDo), for: .touchUpInside)

        let cacNutTren: [UIView] = coLon ? [nutLuyKe, nutRealtime] : [nutLuyKe, nutRealtime, nutBieuDo]
        let hangBaNut = UIStackView(arrangedSubviews: cacNutTren)
        hangBaNut.axis = .horizontal
        hangBaNut.spacing = 6
        hangBaNut.distribution = .fillEqually

        // Thẻ 1: 3 vòng tròn tiến độ (bỏ dòng tiêu đề trên cùng theo yêu cầu)
        let khungVongTron = UIView()
        khungVongTron.backgroundColor = BangMauBCTD.nenThe
        khungVongTron.layer.cornerRadius = 16
        khungVongTron.layer.borderWidth = 1
        khungVongTron.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungVongTron.isUserInteractionEnabled = false

        let hangVong = UIStackView(arrangedSubviews: [vongDTQD, vongHTDuKien, vongThiDua])
        hangVong.axis = .horizontal
        hangVong.spacing = 6
        hangVong.distribution = .fillEqually
        hangVong.alignment = .fill
        hangVong.isUserInteractionEnabled = false
        hangVong.translatesAutoresizingMaskIntoConstraints = false
        khungVongTron.addSubview(hangVong)

        NSLayoutConstraint.activate([
            hangVong.topAnchor.constraint(equalTo: khungVongTron.topAnchor, constant: 10),
            hangVong.leadingAnchor.constraint(equalTo: khungVongTron.leadingAnchor, constant: 8),
            hangVong.trailingAnchor.constraint(equalTo: khungVongTron.trailingAnchor, constant: -8),
            hangVong.bottomAnchor.constraint(equalTo: khungVongTron.bottomAnchor, constant: -9),
            khungVongTron.heightAnchor.constraint(equalToConstant: 128)
        ])

        // Thẻ 2: Dải 4 cột chỉ số ngang có vạch ngăn mảnh
        let khungDaiChiSo = UIView()
        khungDaiChiSo.backgroundColor = BangMauBCTD.nenThe
        khungDaiChiSo.layer.cornerRadius = 14
        khungDaiChiSo.layer.borderWidth = 1
        khungDaiChiSo.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungDaiChiSo.isUserInteractionEnabled = false

        let v1 = taoVachDoc()
        let v2 = taoVachDoc()
        let v3 = taoVachDoc()
        let hangBonCot = UIStackView(arrangedSubviews: [cotTraGop, v1, cotLuotKhach, v2, cotQuyDoi, v3, cotTangGiam])
        hangBonCot.axis = .horizontal
        hangBonCot.spacing = 0
        hangBonCot.alignment = .center
        hangBonCot.distribution = .fill
        hangBonCot.isUserInteractionEnabled = false
        hangBonCot.translatesAutoresizingMaskIntoConstraints = false
        khungDaiChiSo.addSubview(hangBonCot)

        NSLayoutConstraint.activate([
            cotLuotKhach.widthAnchor.constraint(equalTo: cotTraGop.widthAnchor),
            cotQuyDoi.widthAnchor.constraint(equalTo: cotTraGop.widthAnchor),
            cotTangGiam.widthAnchor.constraint(equalTo: cotTraGop.widthAnchor),
            v1.heightAnchor.constraint(equalToConstant: 36),
            v2.heightAnchor.constraint(equalToConstant: 36),
            v3.heightAnchor.constraint(equalToConstant: 36),
            hangBonCot.topAnchor.constraint(equalTo: khungDaiChiSo.topAnchor, constant: 6),
            hangBonCot.leadingAnchor.constraint(equalTo: khungDaiChiSo.leadingAnchor, constant: 4),
            hangBonCot.trailingAnchor.constraint(equalTo: khungDaiChiSo.trailingAnchor, constant: -4),
            hangBonCot.bottomAnchor.constraint(equalTo: khungDaiChiSo.bottomAnchor, constant: -6),
            khungDaiChiSo.heightAnchor.constraint(equalToConstant: 60)
        ])

        luoiThe = UIStackView(arrangedSubviews: [khungVongTron, khungDaiChiSo])
        luoiThe.axis = .vertical
        luoiThe.spacing = 8
        luoiThe.distribution = .fill
        luoiThe.isUserInteractionEnabled = true

        let tapLuoiThe = UITapGestureRecognizer(target: self, action: #selector(bamVaoLuoiThe))
        luoiThe.addGestureRecognizer(tapLuoiThe)

        hangBaNut.isHidden = anHangNutCheDo
        let cacPhanTuChinh: [UIView] = anHangNutCheDo ? [luoiThe] : [hangBaNut, luoiThe]
        let nganChinh = UIStackView(arrangedSubviews: cacPhanTuChinh)
        nganChinh.axis = .vertical
        nganChinh.spacing = coLon ? 8 : 6
        nganChinh.isUserInteractionEnabled = true
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nganChinh)

        if !anHangNutCheDo {
            hangBaNut.heightAnchor.constraint(greaterThanOrEqualToConstant: coLon ? 38 : 34).isActive = true
        }
        NSLayoutConstraint.activate([
            nganChinh.topAnchor.constraint(equalTo: topAnchor),
            nganChinh.leadingAnchor.constraint(equalTo: leadingAnchor),
            nganChinh.trailingAnchor.constraint(equalTo: trailingAnchor),
            nganChinh.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        capNhatMauNutCheDo()
    }

    @objc private func bamChonCheDo(_ sender: UIButton) {
        guard let moi = LoaiCheDoDoanhThu(rawValue: sender.tag) else { return }
        if moi == cheDoDoanhThu && !dangXemBieuDo { return }
        cheDoDoanhThu = moi
        dangXemBieuDo = false
        capNhatMauNutCheDo()
        khiDoiCheDoDoanhThu?(moi)
    }

    @objc private func bamNutBieuDo() {
        dangXemBieuDo = true
        capNhatMauNutCheDo()
        khiBamBieuDo?()
    }

    @objc private func bamVaoLuoiThe() {
        if let khiBamVungThe {
            khiBamVungThe()
        } else {
            sendActions(for: .touchUpInside)
        }
    }

    private func capNhatMauNutCheDo() {
        for (nut, loai) in [(nutLuyKe, LoaiCheDoDoanhThu.luyKe), (nutRealtime, LoaiCheDoDoanhThu.realtime)] {
            if !dangXemBieuDo && cheDoDoanhThu == loai {
                nut.backgroundColor = BangMauBCTD.nenMenuToi
                nut.setTitleColor(BangMauBCTD.vangChuDao, for: .normal)
                nut.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
            } else {
                nut.backgroundColor = BangMauBCTD.nenThePhu
                nut.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
                nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
            }
        }
        if dangXemBieuDo {
            nutBieuDo.backgroundColor = BangMauBCTD.nenMenuToi
            nutBieuDo.setTitleColor(BangMauBCTD.vangChuDao, for: .normal)
            nutBieuDo.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        } else {
            nutBieuDo.backgroundColor = BangMauBCTD.nenThePhu
            nutBieuDo.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
            nutBieuDo.layer.borderColor = BangMauBCTD.vienDam.cgColor
        }
        luoiThe?.isHidden = dangXemBieuDo
    }

    func capNhat(
        doanhThu dt: ThongTinDoanhThu,
        soNganhDat: Int,
        tongSoNganh: Int,
        ngay: Date = Date(),
        cheDo: LoaiCheDoDoanhThu = .luyKe,
        dangXemBieuDo: Bool = false,
        soNganhDatDuKien: Int? = nil
    ) {
        self.cheDoDoanhThu = cheDo
        self.dangXemBieuDo = dangXemBieuDo
        capNhatMauNutCheDo()

        // 1. Vòng DT Quy đổi
        if !dt.coDuLieu {
            vongDTQD.capNhat(
                tieuDe: "DT Quy đổi",
                chinh: coLon ? "0" : "Chạm quét",
                phuTrong: nil,
                chan: "Target: --",
                phanTram: 0
            )
        } else {
            let ptDT = dt.targetQuyDoi > 0 ? (dt.doanhThuQuyDoi / dt.targetQuyDoi) * 100.0 : dt.phanTramHTQuyDoi
            vongDTQD.capNhat(
                tieuDe: "DT Quy đổi",
                chinh: dt.doanhThuQuyDoi.chuoiSoGonVN,
                phuTrong: "/ \(dt.targetQuyDoi.chuoiSoGonVN)",
                chan: "Target: \(dt.targetQuyDoi.chuoiSoGonVN)",
                phanTram: ptDT
            )
        }

        // 2. Vòng HT Dự kiến / HT Ngày
        let ptGoc = dt.phanTramHTQuyDoiHienThi(cheDo: cheDo)
        let dkGoc = dt.duKienQuyDoi > 0 ? dt.duKienQuyDoi : dt.duKienThuc
        vongHTDuKien.capNhat(
            tieuDe: cheDo == .realtime ? "HT Ngày" : "HT Dự kiến",
            chinh: ptGoc.chuoiPhanTram,
            phuTrong: nil,
            chan: cheDo == .realtime ? "Target: \(dt.targetQuyDoi.chuoiSoGonVN)" : "DTQĐ DK: \(dkGoc.chuoiSoGonVN)",
            phanTram: ptGoc
        )

        // 3. Vòng Thi đua
        let tyLeTD = tongSoNganh > 0 ? Int(round(Double(soNganhDat) / Double(tongSoNganh) * 100.0)) : 0
        let chanTD: String
        if let soDK = soNganhDatDuKien, cheDo == .luyKe {
            let tyLeDK = tongSoNganh > 0 ? Int(round(Double(soDK) / Double(tongSoNganh) * 100.0)) : 0
            chanTD = "Dự kiến: \(soDK)/\(tongSoNganh) - \(tyLeDK)%"
        } else {
            chanTD = "Tỷ lệ: \(tyLeTD)%"
        }
        vongThiDua.capNhat(
            tieuDe: "Thi đua (\(soNganhDat)/\(tongSoNganh))",
            chinh: "\(tyLeTD)%",
            phuTrong: nil,
            chan: chanTD,
            phanTram: Double(tyLeTD)
        )

        // 4. Dải 4 cột ngang phía dưới
        cotTraGop.capNhat(
            giaTri: dt.phanTramTraGop.chuoiPhanTram,
            phu: "DT: \(dt.doanhThuTraGop.chuoiSoGonVN)"
        )
        cotLuotKhach.capNhat(
            giaTri: dt.luotKhach.chuoiSoNguyenVN,
            phu: "Bill: \(dt.soBill.chuoiSoNguyenVN)"
        )
        cotQuyDoi.capNhat(
            giaTri: dt.phanTramQuyDoi.chuoiPhanTramVN,
            phu: "Mục tiêu: 50%"
        )

        let tg = dt.tangGiamCungKy
        let muiTen = tg > 0 ? "↑ +" : (tg < 0 ? "↓ " : "")
        let phuTG = dt.tb3Thang > 0 ? "TB3T: \(dt.tb3Thang.chuoiSoGonVN)" : "TB3T: 0"
        let mauPillTG: UIColor = tg < 0
            ? UIColor(red: 0.99, green: 0.89, blue: 0.89, alpha: 1.0)
            : (tg > 0
                ? UIColor(red: 0.86, green: 0.99, blue: 0.91, alpha: 1.0)
                : UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1.0))
        let mauChuTG: UIColor = tg < 0
            ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
            : (tg > 0
                ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1.0)
                : BangMauBCTD.chuPhu)
        cotTangGiam.capNhat(
            giaTri: "\(muiTen)\(tg.chuoiPhanTram)",
            phu: phuTG,
            mauPill: mauPillTG,
            mauChu: mauChuTG
        )

        setNeedsLayout()
        layoutIfNeeded()
    }
}

// MARK: - Ô Thẻ Tiến Độ Gọn (Mẫu hiển thị 2 — bố cục frame chính xác tuyệt đối, 2 ô cùng hàng bằng nhau, hiện đầy đủ 100% tên ngành hàng & số liệu)

final class OTheThiDuaCell: UICollectionViewCell {
    static let ma = "OTheThiDuaCell"
    private static let fontNhanChiSo = UIFont.systemFont(ofSize: 10, weight: .semibold)
    private static let fontSoChiSo = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold)
    private static let caoNhanChiSo = ceil(fontNhanChiSo.lineHeight) + 1
    private static let caoSoChiSo = ceil(fontSoChiSo.lineHeight) + 1
    private static let khoangChiSo: CGFloat = 3
    private static let caoNhomChiSo = 2 * (caoNhanChiSo + caoSoChiSo) + khoangChiSo

    private struct BoCucThe {
        let coChu: CGFloat
        let coChuTen: CGFloat
        let khungTen: CGRect
        let khungPhanTram: CGRect
        var khungDonVi: CGRect = .zero
        var khungNhanDuKien: CGRect = .zero
        let khungThucHien: CGRect
        let khungConThieu: CGRect
        let canPhaiConThieu: Bool
        let khungThanhTienDo: CGRect
        let tongChieuCao: CGFloat
    }

    private let khungThe = UIView()
    private let vachTrai = UIView()
    private let nhanTen = UILabel()
    private let nhanPhanTram = UILabel()
    private let nhanDonVi = UILabel()
    private let nhanDuKien = UILabel()
    private let mocThucHien = UILabel()
    private let mocTarget = UIView()
    private let nhanThucHienTarget = UILabel()
    private let nhanConThieu = UILabel()
    private let nhanChiSoDuKien = (0..<4).map { _ in UILabel() }
    private let soChiSoDuKien = (0..<4).map { _ in UILabel() }
    private let thanhNenTienDo = UIView()
    private let thanhMauTienDo = UIView()

    private var dongHienTai: DongThiDua?
    private var xemDuKienHienTai: Bool = false
    private var tyLeTienDoHienTai: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.frame = bounds
        contentView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        taoGiaoDien()
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    private func taoGiaoDien() {
        khungThe.backgroundColor = BangMauBCTD.nenThe
        khungThe.layer.cornerRadius = 11
        khungThe.layer.borderWidth = 1
        khungThe.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungThe.clipsToBounds = true
        contentView.addSubview(khungThe)

        nhanTen.textColor = BangMauBCTD.chuChinh
        nhanTen.numberOfLines = 0
        nhanTen.lineBreakMode = .byWordWrapping
        nhanTen.adjustsFontSizeToFitWidth = true
        nhanTen.minimumScaleFactor = 0.68

        nhanPhanTram.textAlignment = .center
        nhanPhanTram.numberOfLines = 1
        nhanPhanTram.layer.cornerRadius = 6
        nhanPhanTram.clipsToBounds = true
        nhanPhanTram.adjustsFontSizeToFitWidth = true
        nhanPhanTram.minimumScaleFactor = 0.72

        nhanDonVi.font = .systemFont(ofSize: 10, weight: .bold)
        nhanDonVi.textAlignment = .center
        nhanDonVi.textColor = BangMauBCTD.chuPhu
        nhanDonVi.backgroundColor = BangMauBCTD.nenThePhu
        nhanDonVi.layer.cornerRadius = 5
        nhanDonVi.clipsToBounds = true
        nhanDuKien.text = "DỰ KIẾN\nHOÀN THÀNH"
        nhanDuKien.font = .systemFont(ofSize: 9, weight: .semibold)
        nhanDuKien.textAlignment = .right
        nhanDuKien.textColor = BangMauBCTD.chuMo
        nhanDuKien.numberOfLines = 2
        mocThucHien.text = "▼"
        mocThucHien.font = .systemFont(ofSize: 8, weight: .bold)
        mocThucHien.textAlignment = .center
        mocThucHien.textColor = BangMauBCTD.chuPhu
        mocTarget.backgroundColor = .white

        nhanThucHienTarget.textColor = BangMauBCTD.chuChinh
        nhanThucHienTarget.numberOfLines = 0
        nhanThucHienTarget.lineBreakMode = .byWordWrapping
        nhanThucHienTarget.adjustsFontSizeToFitWidth = false

        nhanConThieu.textColor = BangMauBCTD.chuMo
        nhanConThieu.numberOfLines = 0
        nhanConThieu.lineBreakMode = .byWordWrapping
        nhanConThieu.adjustsFontSizeToFitWidth = false

        thanhNenTienDo.backgroundColor = BangMauBCTD.vienThe
        thanhNenTienDo.layer.cornerRadius = 2.5
        thanhNenTienDo.clipsToBounds = true

        thanhMauTienDo.layer.cornerRadius = 2.5
        thanhNenTienDo.addSubview(thanhMauTienDo)

        [vachTrai, nhanTen, nhanPhanTram, nhanDonVi, nhanDuKien, nhanThucHienTarget, nhanConThieu, thanhNenTienDo, mocTarget, mocThucHien].forEach {
            khungThe.addSubview($0)
        }
        for (nhan, so) in zip(nhanChiSoDuKien, soChiSoDuKien) {
            nhan.font = Self.fontNhanChiSo
            nhan.textColor = BangMauBCTD.chuMo
            so.font = Self.fontSoChiSo
            for label in [nhan, so] {
                label.numberOfLines = 1
                label.adjustsFontSizeToFitWidth = true
                label.minimumScaleFactor = 0.7
                khungThe.addSubview(label)
            }
        }
    }

    private static func tinhBoCuc(
        cho dong: DongThiDua,
        rongThe: CGFloat,
        chieuCaoKhung: CGFloat? = nil,
        xemDuKien: Bool
    ) -> BoCucThe {
        let laTheHep = (rongThe < 240)
        let coChu: CGFloat = rongThe >= 300 ? 15 : (laTheHep ? 11 : 12)
        let le: CGFloat = laTheHep ? 6 : 8
        let rongTrong = max(1, rongThe - le * 2)

        let fontDam = UIFont.systemFont(ofSize: coChu, weight: .bold)
        let fontVua = UIFont.systemFont(ofSize: coChu, weight: .semibold)
        let pWrap = NSMutableParagraphStyle()
        pWrap.lineBreakMode = .byWordWrapping

        let rongPT = min(72, floor(rongTrong * 0.42))
        let caoPT: CGFloat = 17
        let rongDonVi: CGFloat = 26
        let rongTen = max(1, rongTrong - (xemDuKien ? rongDonVi : rongPT) - 4)
        var coChuTen = coChu
        func doCaoTen() -> CGFloat {
            ceil((dong.tenNganhHang as NSString).boundingRect(
                with: CGSize(width: rongTen, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: UIFont.systemFont(ofSize: coChuTen, weight: .bold), .paragraphStyle: pWrap],
                context: nil
            ).height)
        }
        var caoTen = doCaoTen()
        while coChuTen > 9, caoTen > ceil(UIFont.systemFont(ofSize: coChuTen, weight: .bold).lineHeight * 2) {
            coChuTen -= 1
            caoTen = doCaoTen()
        }
        let caoTenChu = max(xemDuKien ? 29 : caoPT, caoTen + 1)
        let khungTen = CGRect(x: le, y: 5, width: rongTen, height: caoTenChu)

        if xemDuKien {
            let yDuKien = khungTen.maxY + 3
            let rongTyLe = floor(rongTrong * 0.55)
            let khungThanh = CGRect(x: le, y: yDuKien + 34, width: rongTrong, height: 5)
            let rongChiSo = (rongTrong - 4) / 2
            let yChiSo = khungThanh.maxY + 5
            let caoChiSo = caoNhomChiSo
            return BoCucThe(
                coChu: coChu, coChuTen: coChuTen, khungTen: khungTen,
                khungPhanTram: CGRect(x: le, y: yDuKien, width: rongTyLe, height: 25),
                khungDonVi: CGRect(x: rongThe - le - rongDonVi, y: 5, width: rongDonVi, height: caoPT),
                khungNhanDuKien: CGRect(x: le + rongTyLe, y: yDuKien, width: rongTrong - rongTyLe, height: 25),
                khungThucHien: CGRect(x: le, y: yChiSo, width: rongChiSo, height: caoChiSo),
                khungConThieu: CGRect(x: le + rongChiSo + 4, y: yChiSo, width: rongChiSo, height: caoChiSo),
                canPhaiConThieu: false, khungThanhTienDo: khungThanh,
                tongChieuCao: max(chieuCaoKhung ?? 0, yChiSo + caoChiSo + 5)
            )
        }

        let chuoiTrai = "\(dong.thucHien.chuoiSoVN) / \(dong.target.chuoiSoVN) \(dong.loaiChiTieu.maThe)"
        let chuoiPhai = dong.conThieu > 0.005 ? "Còn: \(dong.conThieu.chuoiSoVN)" : "Vượt: \(dong.vuotMuc.chuoiSoVN)"

        let rongTrai1Dong = ceil((chuoiTrai as NSString).size(withAttributes: [.font: fontDam]).width) + 2
        let rongPhai1Dong = ceil((chuoiPhai as NSString).size(withAttributes: [.font: fontVua]).width) + 2

        let xepChong2DongSo = rongTrai1Dong + 6 + rongPhai1Dong > rongTrong
        let caoTrai: CGFloat
        let caoPhai: CGFloat
        let caoKhuVucSo: CGFloat

        if xepChong2DongSo {
            let rectTrai = (chuoiTrai as NSString).boundingRect(
                with: CGSize(width: rongTrong, height: CGFloat.greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: fontDam, .paragraphStyle: pWrap],
                context: nil
            )
            let rectPhai = (chuoiPhai as NSString).boundingRect(
                with: CGSize(width: rongTrong, height: CGFloat.greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: fontVua, .paragraphStyle: pWrap],
                context: nil
            )
            caoTrai = max(17, ceil(rectTrai.height) + 1)
            caoPhai = max(17, ceil(rectPhai.height) + 1)
            caoKhuVucSo = caoTrai + 3 + caoPhai
        } else {
            caoTrai = 17
            caoPhai = 17
            caoKhuVucSo = 17
        }

        let caoToiThieu = 5 + caoTenChu + 4 + caoKhuVucSo + 3 + 4 + 5
        let tongCao = max(caoToiThieu, chieuCaoKhung ?? caoToiThieu)

        let khungPhanTram = CGRect(x: rongThe - le - rongPT, y: 5, width: rongPT, height: caoPT)
        let khungThanh = CGRect(x: le, y: tongCao - 5 - 4, width: rongTrong, height: 4)

        let yDaySo = khungThanh.minY - 3
        let khungThucHien: CGRect
        let khungConThieu: CGRect

        if xepChong2DongSo {
            khungConThieu = CGRect(x: le, y: yDaySo - caoPhai, width: rongTrong, height: caoPhai)
            khungThucHien = CGRect(x: le, y: khungConThieu.minY - 3 - caoTrai, width: rongTrong, height: caoTrai)
        } else {
            let rongTrai = rongTrong - rongPhai1Dong - 6
            let rongPhai = rongPhai1Dong
            khungThucHien = CGRect(x: le, y: yDaySo - caoTrai, width: rongTrai, height: caoTrai)
            khungConThieu = CGRect(x: rongThe - le - rongPhai, y: yDaySo - caoPhai, width: rongPhai, height: caoPhai)
        }

        return BoCucThe(
            coChu: coChu,
            coChuTen: coChuTen,
            khungTen: khungTen,
            khungPhanTram: khungPhanTram,
            khungThucHien: khungThucHien,
            khungConThieu: khungConThieu,
            canPhaiConThieu: !xepChong2DongSo,
            khungThanhTienDo: khungThanh,
            tongChieuCao: tongCao
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        contentView.frame = bounds
        khungThe.frame = contentView.bounds
        guard let dong = dongHienTai, bounds.width > 20 else { return }

        let bc = Self.tinhBoCuc(
            cho: dong,
            rongThe: bounds.width,
            chieuCaoKhung: bounds.height,
            xemDuKien: xemDuKienHienTai
        )
        nhanTen.font = .systemFont(ofSize: bc.coChuTen, weight: .bold)
        nhanPhanTram.font = .monospacedDigitSystemFont(ofSize: xemDuKienHienTai ? 20 : bc.coChu, weight: .bold)
        nhanConThieu.font = .systemFont(ofSize: bc.coChu, weight: .semibold)
        nhanConThieu.textAlignment = bc.canPhaiConThieu ? .right : .left
        if xemDuKienHienTai {
            let buocDong = Self.caoNhanChiSo + Self.caoSoChiSo + Self.khoangChiSo
            for i in nhanChiSoDuKien.indices {
                let cot = i < 2 ? bc.khungThucHien : bc.khungConThieu
                let y = cot.minY + CGFloat(i % 2) * buocDong
                nhanChiSoDuKien[i].frame = CGRect(x: cot.minX, y: y, width: cot.width, height: Self.caoNhanChiSo)
                soChiSoDuKien[i].frame = CGRect(x: cot.minX, y: y + Self.caoNhanChiSo, width: cot.width, height: Self.caoSoChiSo)
            }
        } else {
            capNhatChuoiThucHien(dong: dong, coChu: bc.coChu)
        }

        vachTrai.frame = vachTrai.isHidden ? .zero : CGRect(x: 0, y: 0, width: 4, height: khungThe.bounds.height)
        nhanTen.frame = bc.khungTen
        nhanPhanTram.frame = bc.khungPhanTram
        nhanDonVi.frame = bc.khungDonVi
        nhanDuKien.frame = bc.khungNhanDuKien
        nhanThucHienTarget.frame = bc.khungThucHien
        nhanConThieu.frame = bc.khungConThieu
        thanhNenTienDo.frame = bc.khungThanhTienDo

        let thanh = bc.khungThanhTienDo
        let tienDoThuc = CGFloat(min(1.25, max(0, dong.phanTramHT / 100))) / 1.25
        let xMoc = min(thanh.maxX - 5, max(thanh.minX + 5, thanh.minX + thanh.width * tienDoThuc))
        mocThucHien.frame = CGRect(x: xMoc - 5, y: thanh.minY - 9, width: 10, height: 9)
        mocTarget.frame = CGRect(x: thanh.minX + thanh.width / 1.25, y: thanh.minY, width: 1, height: thanh.height)

        let rongTienDo = bc.khungThanhTienDo.width * min(1.0, max(0.0, tyLeTienDoHienTai))
        thanhMauTienDo.frame = CGRect(x: 0, y: 0, width: rongTienDo, height: bc.khungThanhTienDo.height)
    }

    static func tinhChieuCaoThe(cho dong: DongThiDua, rongThe: CGFloat, xemDuKien: Bool) -> CGFloat {
        tinhBoCuc(cho: dong, rongThe: rongThe, chieuCaoKhung: nil, xemDuKien: xemDuKien).tongChieuCao
    }

    private func capNhatChuoiThucHien(dong: DongThiDua, coChu: CGFloat) {
        let pWrap = NSMutableParagraphStyle()
        pWrap.lineBreakMode = .byWordWrapping
        let chuoiDam = dong.thucHien.chuoiSoVN
        let chuoiMo = " / \(dong.target.chuoiSoVN) \(dong.loaiChiTieu.maThe)"
        let mauThucHien: UIColor = dong.thucHien < 0 ? BangMauBCTD.doYeuChu : UIColor.label
        let attr = NSMutableAttributedString(
            string: chuoiDam,
            attributes: [
                .font: UIFont.systemFont(ofSize: coChu, weight: .bold),
                .foregroundColor: mauThucHien,
                .paragraphStyle: pWrap
            ]
        )
        attr.append(NSAttributedString(
            string: chuoiMo,
            attributes: [
                .font: UIFont.systemFont(ofSize: coChu, weight: .semibold),
                .foregroundColor: UIColor.secondaryLabel,
                .paragraphStyle: pWrap
            ]
        ))
        nhanThucHienTarget.attributedText = attr
    }

    func gan(_ dong: DongThiDua, xemDuKien: Bool = false, maMauNhom: MauNhomThiDua? = nil, choXuatAnh: Bool = false) {
        self.dongHienTai = dong
        self.xemDuKienHienTai = xemDuKien

        let tenLoc = KhoDuLieu.apDungLocTuCaiDat(dong.tenNganhHang)
        let khoaMonCell = KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
        let coSaoCell = KhoDuLieu.dungChung.caiDat.coDanhDauSao(khoa: khoaMonCell)
        nhanTen.text = coSaoCell ? "★ \(tenLoc)" : tenLoc
        nhanTen.textColor = coSaoCell ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.chuChinh
        let pt = xemDuKien ? dong.phanTramDuBao : dong.phanTramHT
        nhanPhanTram.text = pt.chuoiPhanTramVN
        nhanPhanTram.textAlignment = xemDuKien ? .left : .center
        nhanDonVi.text = dong.loaiChiTieu.maBang
        nhanDonVi.isHidden = !xemDuKien
        nhanDuKien.isHidden = !xemDuKien
        mocThucHien.isHidden = !xemDuKien
        mocTarget.isHidden = !xemDuKien
        nhanThucHienTarget.isHidden = xemDuKien
        nhanConThieu.isHidden = xemDuKien
        for label in nhanChiSoDuKien + soChiSoDuKien {
            label.isHidden = !xemDuKien
        }

        let mauTT = BangMauBCTD.mauTrangThai(phanTram: pt)
        if let maMauNhom {
            if choXuatAnh || !BangMauBCTD.laToiNeon {
                khungThe.backgroundColor = maMauNhom.mauNenDong(choXuatAnh: choXuatAnh)
                khungThe.layer.borderColor = maMauNhom.mauVien(choXuatAnh: choXuatAnh).cgColor
            } else {
                khungThe.backgroundColor = BangMauBCTD.nenThe
                khungThe.layer.borderColor = maMauNhom.mauVien(choXuatAnh: false).cgColor
            }
            vachTrai.backgroundColor = maMauNhom.mauHeader(choXuatAnh: choXuatAnh)
            vachTrai.isHidden = false
        } else {
            BangMauBCTD.apDungTheTienDo(khungThe, mauTT: mauTT, xemDuKien: xemDuKien)
            vachTrai.backgroundColor = .clear
            vachTrai.isHidden = true
        }
        nhanPhanTram.backgroundColor = xemDuKien ? .clear : mauTT.pill
        nhanPhanTram.textColor = mauTT.chu
        thanhMauTienDo.backgroundColor = mauTT.vach

        if xemDuKien {
            let nhanDK = dong.loaiChiTieu == .doanhThu ? "DT DỰ KIẾN" : "SL DỰ KIẾN"
            let tieuDe = ["THỰC HIỆN", "% HT THÁNG", "TARGET", nhanDK]
            let giaTri = [dong.thucHien.chuoiSoVN, dong.phanTramHT.chuoiPhanTramVN, dong.target.chuoiSoVN, dong.duKien.chuoiSoVN]
            for i in tieuDe.indices {
                nhanChiSoDuKien[i].text = tieuDe[i]
                soChiSoDuKien[i].text = giaTri[i]
                soChiSoDuKien[i].textColor = i == 3 && dong.phanTramDuBao >= 100 ? BangMauBCTD.xanhDatChu : BangMauBCTD.chuChinh
            }
        } else {
            if dong.conThieu > 0.005 {
                nhanConThieu.text = "Còn: \(dong.conThieu.chuoiSoVN)"
                nhanConThieu.textColor = BangMauBCTD.chuPhu
            } else {
                nhanConThieu.text = "Vượt: \(dong.vuotMuc.chuoiSoVN)"
                nhanConThieu.textColor = BangMauBCTD.xanhDatChu
            }
        }

        tyLeTienDoHienTai = CGFloat(min(1.0, max(0, pt / (xemDuKien ? 125 : 100))))
        setNeedsLayout()
        layoutIfNeeded()
    }
}

final class HeaderNhomThiDuaCollectionView: UICollectionReusableView {
    static let ma = "HeaderNhomThiDuaCollectionView"
    private let nen = UIView()
    private let lbTrai = UILabel()
    private let lbPhai = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        nen.layer.cornerRadius = 8
        nen.clipsToBounds = true
        nen.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nen)

        lbTrai.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbTrai.textColor = .white
        lbTrai.lineBreakMode = .byTruncatingTail

        lbPhai.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        lbPhai.textColor = UIColor.white.withAlphaComponent(0.95)
        lbPhai.textAlignment = .right
        lbPhai.setContentHuggingPriority(.required, for: .horizontal)
        lbPhai.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hang = UIStackView(arrangedSubviews: [lbTrai, lbPhai])
        hang.axis = .horizontal
        hang.spacing = 8
        hang.alignment = .center
        hang.translatesAutoresizingMaskIntoConstraints = false
        nen.addSubview(hang)

        NSLayoutConstraint.activate([
            nen.topAnchor.constraint(equalTo: topAnchor),
            nen.bottomAnchor.constraint(equalTo: bottomAnchor),
            nen.leadingAnchor.constraint(equalTo: leadingAnchor),
            nen.trailingAnchor.constraint(equalTo: trailingAnchor),
            hang.topAnchor.constraint(equalTo: nen.topAnchor, constant: 4),
            hang.bottomAnchor.constraint(equalTo: nen.bottomAnchor, constant: -4),
            hang.leadingAnchor.constraint(equalTo: nen.leadingAnchor, constant: 10),
            hang.trailingAnchor.constraint(equalTo: nen.trailingAnchor, constant: -10)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    func gan(tieuDe: String, soMon: Int, soDat: Int, xemDuKien: Bool, maMau: MauNhomThiDua) {
        nen.backgroundColor = maMau.mauHeader(choXuatAnh: false)
        lbTrai.text = "\(tieuDe.uppercased()) (\(soMon) môn)"
        lbPhai.text = xemDuKien ? "DK đạt: \(soDat)/\(soMon) môn" : "Đạt: \(soDat)/\(soMon) môn"
    }
}

// MARK: - BangThiDuaView (Hỗ trợ cả 2 mẫu: Bảng 8 cột & Thẻ tiến độ gọn + Nút "% dự kiến" riêng ở Tab Lũy kế)
