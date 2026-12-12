import UIKit
import PhotosUI
import UniformTypeIdentifiers

final class VongTronDiemSucKhoeView: UIView {
    var diemDat: Int = 0 { didSet { setNeedsDisplay() } }
    var tongDiem: Int = 27 { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let canh = min(rect.width, rect.height)
        let doDay: CGFloat = 6.0
        let banKinh = (canh - doDay * 2) / 2.0
        let tam = CGPoint(x: rect.midX, y: rect.midY)

        // Vòng nền xám nhạt
        ctx.setLineWidth(doDay)
        ctx.setStrokeColor(UIColor(red: 0.88, green: 0.91, blue: 0.95, alpha: 1).cgColor)
        ctx.addArc(center: tam, radius: banKinh, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.strokePath()

        // Cung tiến độ xanh dương
        let tyLe = CGFloat(min(1.0, max(0.0, Double(diemDat) / Double(max(1, tongDiem)))))
        if tyLe > 0.001 {
            let gocBatDau = -CGFloat.pi / 2.0
            let gocKetThuc = gocBatDau + tyLe * (.pi * 2.0)
            ctx.setLineWidth(doDay)
            ctx.setLineCap(.round)
            ctx.setStrokeColor(UIColor(red: 0.11, green: 0.36, blue: 0.91, alpha: 1).cgColor)
            ctx.addArc(center: tam, radius: banKinh, startAngle: gocBatDau, endAngle: gocKetThuc, clockwise: false)
            ctx.strokePath()
        }

        let pCenter = NSMutableParagraphStyle()
        pCenter.alignment = .center

        let chuDiem = "\(diemDat)" as NSString
        let fontDiem = UIFont.monospacedDigitSystemFont(ofSize: 18, weight: .heavy)
        let attrDiem: [NSAttributedString.Key: Any] = [
            .font: fontDiem,
            .foregroundColor: UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1),
            .paragraphStyle: pCenter
        ]
        let szDiem = chuDiem.size(withAttributes: attrDiem)

        let chuTong = "/\(tongDiem)" as NSString
        let fontTong = UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
        let attrTong: [NSAttributedString.Key: Any] = [
            .font: fontTong,
            .foregroundColor: UIColor(red: 0.45, green: 0.51, blue: 0.60, alpha: 1),
            .paragraphStyle: pCenter
        ]
        let szTong = chuTong.size(withAttributes: attrTong)

        let tongCaoChu = szDiem.height + szTong.height - 2
        let yDau = tam.y - tongCaoChu / 2.0
        chuDiem.draw(in: CGRect(x: 0, y: yDau, width: rect.width, height: szDiem.height), withAttributes: attrDiem)
        chuTong.draw(in: CGRect(x: 0, y: yDau + szDiem.height - 2, width: rect.width, height: szTong.height), withAttributes: attrTong)
    }
}

final class TheChiSoSucKhoeView: UIControl {
    enum TrangThaiThe {
        case dat
        case chuaDat
        case chuaCoSo
    }

    private let vachTrai = UIView()
    private let nhanTieuDe = UILabel()
    private let nhanTB = UILabel()
    private let nhanPhu = UILabel()
    private let nhanGiaTri = UILabel()
    private var xuLyBam: (() -> Void)?

    init(
        tieuDe: String,
        giaTri: String,
        chuoiTB: String,
        chuoiPhu: String? = nil,
        trangThai: TrangThaiThe,
        laXuatAnh: Bool = false,
        laCotHep: Bool = false,
        khiBam: (() -> Void)? = nil
    ) {
        self.xuLyBam = khiBam
        super.init(frame: .zero)
        backgroundColor = laXuatAnh ? .white : BangMauBCTD.nenThe
        layer.cornerRadius = 8
        layer.borderWidth = 1
        layer.borderColor = (laXuatAnh ? UIColor(red: 0.89, green: 0.92, blue: 0.96, alpha: 1) : BangMauBCTD.vienThe).cgColor
        clipsToBounds = true

        switch trangThai {
        case .dat:
            vachTrai.backgroundColor = laXuatAnh ? UIColor(red: 0.06, green: 0.65, blue: 0.38, alpha: 1) : BangMauBCTD.xanhDatVach
        case .chuaDat:
            vachTrai.backgroundColor = laXuatAnh ? UIColor(red: 0.88, green: 0.18, blue: 0.18, alpha: 1) : BangMauBCTD.doYeuVach
        case .chuaCoSo:
            vachTrai.backgroundColor = laXuatAnh ? UIColor(red: 0.78, green: 0.82, blue: 0.88, alpha: 1) : BangMauBCTD.vienDam
        }
        vachTrai.isUserInteractionEnabled = false
        vachTrai.translatesAutoresizingMaskIntoConstraints = false
        addSubview(vachTrai)

        nhanTieuDe.text = tieuDe.uppercased()
        nhanTieuDe.font = .systemFont(ofSize: laCotHep ? 9.0 : 9.5, weight: .bold)
        nhanTieuDe.textColor = laXuatAnh ? UIColor(red: 0.35, green: 0.42, blue: 0.52, alpha: 1) : BangMauBCTD.chuPhu
        nhanTieuDe.numberOfLines = 1
        nhanTieuDe.lineBreakMode = .byTruncatingTail
        nhanTieuDe.adjustsFontSizeToFitWidth = true
        nhanTieuDe.minimumScaleFactor = 0.76
        nhanTieuDe.isUserInteractionEnabled = false

        nhanGiaTri.text = giaTri
        nhanGiaTri.font = .monospacedDigitSystemFont(ofSize: laCotHep ? 13.5 : 14.5, weight: .heavy)
        nhanGiaTri.textColor = trangThai == .chuaCoSo
            ? (laXuatAnh ? UIColor(red: 0.45, green: 0.51, blue: 0.60, alpha: 1) : BangMauBCTD.chuMo)
            : (laXuatAnh ? UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1) : BangMauBCTD.chuChinh)
        nhanGiaTri.textAlignment = laCotHep ? .left : .right
        nhanGiaTri.numberOfLines = 1
        nhanGiaTri.lineBreakMode = .byTruncatingTail
        nhanGiaTri.adjustsFontSizeToFitWidth = true
        nhanGiaTri.minimumScaleFactor = 0.72
        nhanGiaTri.isUserInteractionEnabled = false

        nhanTB.font = .systemFont(ofSize: laCotHep ? 8.5 : 9.0, weight: .bold)
        nhanTB.layer.cornerRadius = 4
        nhanTB.clipsToBounds = true
        nhanTB.textAlignment = .center
        nhanTB.numberOfLines = 1
        nhanTB.lineBreakMode = .byTruncatingTail
        nhanTB.adjustsFontSizeToFitWidth = true
        nhanTB.minimumScaleFactor = 0.78
        nhanTB.isUserInteractionEnabled = false
        switch trangThai {
        case .dat:
            nhanTB.text = " ↑ \(chuoiTB) "
            nhanTB.backgroundColor = laXuatAnh ? UIColor(red: 0.84, green: 0.97, blue: 0.90, alpha: 1) : BangMauBCTD.xanhDatPill
            nhanTB.textColor = laXuatAnh ? UIColor(red: 0.05, green: 0.48, blue: 0.28, alpha: 1) : BangMauBCTD.xanhDatChu
        case .chuaDat:
            nhanTB.text = " ↓ \(chuoiTB) "
            nhanTB.backgroundColor = laXuatAnh ? UIColor(red: 0.99, green: 0.88, blue: 0.88, alpha: 1) : BangMauBCTD.doYeuPill
            nhanTB.textColor = laXuatAnh ? UIColor(red: 0.74, green: 0.12, blue: 0.12, alpha: 1) : BangMauBCTD.doYeuChu
        case .chuaCoSo:
            nhanTB.text = " \(chuoiTB) "
            nhanTB.backgroundColor = laXuatAnh ? UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1) : BangMauBCTD.nenThePhu
            nhanTB.textColor = laXuatAnh ? UIColor(red: 0.42, green: 0.48, blue: 0.58, alpha: 1) : BangMauBCTD.chuMo
        }
        nhanTB.setContentHuggingPriority(.required, for: .horizontal)
        nhanTB.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)

        nhanPhu.font = .systemFont(ofSize: 8.5, weight: .semibold)
        nhanPhu.backgroundColor = laXuatAnh ? UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1) : BangMauBCTD.nenThePhu
        nhanPhu.textColor = laXuatAnh ? UIColor(red: 0.38, green: 0.44, blue: 0.54, alpha: 1) : BangMauBCTD.chuPhu
        nhanPhu.layer.cornerRadius = 4
        nhanPhu.clipsToBounds = true
        nhanPhu.textAlignment = .center
        nhanPhu.numberOfLines = 1
        nhanPhu.isUserInteractionEnabled = false
        if let phu = chuoiPhu, !phu.isEmpty {
            nhanPhu.text = " \(phu) "
            nhanPhu.isHidden = false
        } else {
            nhanPhu.isHidden = true
        }
        nhanPhu.setContentHuggingPriority(.required, for: .horizontal)
        nhanPhu.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hangTren = UIStackView(arrangedSubviews: [nhanTieuDe, nhanPhu])
        hangTren.axis = .horizontal
        hangTren.spacing = 4
        hangTren.alignment = .center
        hangTren.isUserInteractionEnabled = false

        let ngan: UIStackView
        if laCotHep {
            let hangTB = UIStackView(arrangedSubviews: [nhanTB, UIView()])
            hangTB.axis = .horizontal
            hangTB.alignment = .center
            hangTB.isUserInteractionEnabled = false
            ngan = UIStackView(arrangedSubviews: [hangTren, nhanGiaTri, hangTB])
            ngan.spacing = 2
        } else {
            nhanGiaTri.setContentHuggingPriority(.defaultLow, for: .horizontal)
            nhanGiaTri.setContentCompressionResistancePriority(.required, for: .horizontal)
            let hangDuoi = UIStackView(arrangedSubviews: [nhanTB, nhanGiaTri])
            hangDuoi.axis = .horizontal
            hangDuoi.spacing = 4
            hangDuoi.alignment = .center
            hangDuoi.isUserInteractionEnabled = false
            ngan = UIStackView(arrangedSubviews: [hangTren, hangDuoi])
            ngan.spacing = 3
        }
        ngan.axis = .vertical
        ngan.isUserInteractionEnabled = false
        ngan.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ngan)

        NSLayoutConstraint.activate([
            vachTrai.leadingAnchor.constraint(equalTo: leadingAnchor),
            vachTrai.topAnchor.constraint(equalTo: topAnchor),
            vachTrai.bottomAnchor.constraint(equalTo: bottomAnchor),
            vachTrai.widthAnchor.constraint(equalToConstant: 3.0),

            nhanTB.heightAnchor.constraint(equalToConstant: 16),
            nhanPhu.heightAnchor.constraint(equalToConstant: 15),

            ngan.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            ngan.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5),
            ngan.leadingAnchor.constraint(equalTo: vachTrai.trailingAnchor, constant: 6),
            ngan.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6)
        ])

        if khiBam != nil {
            addTarget(self, action: #selector(bamThe), for: .touchUpInside)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func bamThe() {
        xuLyBam?()
    }
}

final class ThanhHieuQuaKhaiThacView: UIControl {
    private var xuLyBam: (() -> Void)?

    init(tenMuc: String, giaTriPhanTram: Double?, mucTieuTB: Double = 50.0, khiBam: (() -> Void)? = nil) {
        self.xuLyBam = khiBam
        super.init(frame: .zero)
        backgroundColor = .clear

        let lbTen = UILabel()
        lbTen.text = tenMuc
        lbTen.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbTen.textColor = UIColor(red: 0.15, green: 0.20, blue: 0.28, alpha: 1)
        lbTen.isUserInteractionEnabled = false

        let lbGiaTri = UILabel()
        lbGiaTri.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        lbGiaTri.textAlignment = .right
        lbGiaTri.isUserInteractionEnabled = false

        let khungThanh = UIView()
        khungThanh.isUserInteractionEnabled = false
        khungThanh.translatesAutoresizingMaskIntoConstraints = false

        let ranhNen = UIView()
        ranhNen.backgroundColor = UIColor(red: 0.86, green: 0.89, blue: 0.93, alpha: 1)
        ranhNen.layer.cornerRadius = 3
        ranhNen.clipsToBounds = true
        ranhNen.translatesAutoresizingMaskIntoConstraints = false
        khungThanh.addSubview(ranhNen)

        let thanhLap = UIView()
        thanhLap.layer.cornerRadius = 3
        thanhLap.translatesAutoresizingMaskIntoConstraints = false
        ranhNen.addSubview(thanhLap)

        // Vạch mốc giữa "| = 100% TB"
        let vachGiua = UIView()
        vachGiua.backgroundColor = UIColor(red: 0.25, green: 0.30, blue: 0.38, alpha: 1)
        vachGiua.layer.cornerRadius = 1
        vachGiua.translatesAutoresizingMaskIntoConstraints = false
        khungThanh.addSubview(vachGiua)

        let tyLeFill: CGFloat
        if let val = giaTriPhanTram {
            lbGiaTri.text = "\(Int(round(val)))%"
            let datTB = val >= mucTieuTB - 0.001
            lbGiaTri.textColor = datTB
                ? UIColor(red: 0.05, green: 0.48, blue: 0.28, alpha: 1)
                : UIColor(red: 0.76, green: 0.12, blue: 0.12, alpha: 1)
            thanhLap.backgroundColor = datTB
                ? UIColor(red: 0.06, green: 0.65, blue: 0.38, alpha: 1)
                : UIColor(red: 0.86, green: 0.16, blue: 0.16, alpha: 1)
            // Mốc giữa (0.5 chiều rộng thanh) tương ứng 100% TB
            let chuanTB = max(10.0, mucTieuTB)
            tyLeFill = CGFloat(min(1.0, max(0.0, (val / chuanTB) * 0.5)))
        } else {
            lbGiaTri.text = "--%"
            lbGiaTri.textColor = UIColor(red: 0.45, green: 0.51, blue: 0.60, alpha: 1)
            thanhLap.backgroundColor = .clear
            tyLeFill = 0
        }

        let hangChu = UIStackView(arrangedSubviews: [lbTen, lbGiaTri])
        hangChu.axis = .horizontal
        hangChu.distribution = .equalSpacing
        hangChu.isUserInteractionEnabled = false

        let ngan = UIStackView(arrangedSubviews: [hangChu, khungThanh])
        ngan.axis = .vertical
        ngan.spacing = 4
        ngan.isUserInteractionEnabled = false
        ngan.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            ngan.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            ngan.leadingAnchor.constraint(equalTo: leadingAnchor),
            ngan.trailingAnchor.constraint(equalTo: trailingAnchor),

            khungThanh.heightAnchor.constraint(equalToConstant: 12),
            ranhNen.leadingAnchor.constraint(equalTo: khungThanh.leadingAnchor),
            ranhNen.trailingAnchor.constraint(equalTo: khungThanh.trailingAnchor),
            ranhNen.centerYAnchor.constraint(equalTo: khungThanh.centerYAnchor),
            ranhNen.heightAnchor.constraint(equalToConstant: 6),

            thanhLap.leadingAnchor.constraint(equalTo: ranhNen.leadingAnchor),
            thanhLap.topAnchor.constraint(equalTo: ranhNen.topAnchor),
            thanhLap.bottomAnchor.constraint(equalTo: ranhNen.bottomAnchor),
            thanhLap.widthAnchor.constraint(equalTo: ranhNen.widthAnchor, multiplier: max(0.001, tyLeFill)),

            vachGiua.centerXAnchor.constraint(equalTo: khungThanh.centerXAnchor),
            vachGiua.centerYAnchor.constraint(equalTo: khungThanh.centerYAnchor),
            vachGiua.widthAnchor.constraint(equalToConstant: 2),
            vachGiua.heightAnchor.constraint(equalToConstant: 12)
        ])

        if khiBam != nil {
            addTarget(self, action: #selector(bamThanh), for: .touchUpInside)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func bamThanh() {
        xuLyBam?()
    }
}

final class TheMiniMonThiDuaSKView: UIControl {
    private var xuLyBam: (() -> Void)?

    init(mon: MonThiDuaNhanVien, khiBam: (() -> Void)? = nil) {
        self.xuLyBam = khiBam
        super.init(frame: .zero)
        backgroundColor = .white
        layer.cornerRadius = 8
        layer.borderWidth = 1
        layer.borderColor = UIColor(red: 0.92, green: 0.94, blue: 0.97, alpha: 1).cgColor

        let pt = Int(round(mon.phanTramHT))
        let mauThanh: UIColor
        let mauChu: UIColor
        if mon.phanTramHT >= 99.995 {
            mauThanh = UIColor(red: 0.95, green: 0.65, blue: 0.05, alpha: 1) // Vàng cam / xanh đạt như ảnh mẫu
            mauChu = UIColor(red: 0.78, green: 0.48, blue: 0.03, alpha: 1)
        } else if mon.phanTramHT >= 80.0 {
            mauThanh = UIColor(red: 0.95, green: 0.65, blue: 0.05, alpha: 1)
            mauChu = UIColor(red: 0.78, green: 0.48, blue: 0.03, alpha: 1)
        } else {
            mauThanh = UIColor(red: 0.86, green: 0.16, blue: 0.16, alpha: 1)
            mauChu = UIColor(red: 0.76, green: 0.12, blue: 0.12, alpha: 1)
        }

        let lbTen = UILabel()
        lbTen.text = mon.tenNganhHang
        lbTen.font = .systemFont(ofSize: 10.5, weight: .bold)
        lbTen.textColor = UIColor(red: 0.12, green: 0.16, blue: 0.24, alpha: 1)
        lbTen.numberOfLines = 2
        lbTen.lineBreakMode = .byWordWrapping
        lbTen.isUserInteractionEnabled = false

        let lbPT = UILabel()
        lbPT.text = "\(pt)%"
        lbPT.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .heavy)
        lbPT.textColor = mauChu
        lbPT.textAlignment = .right
        lbPT.setContentHuggingPriority(.required, for: .horizontal)
        lbPT.setContentCompressionResistancePriority(.required, for: .horizontal)
        lbPT.isUserInteractionEnabled = false

        let hangTren = UIStackView(arrangedSubviews: [lbTen, lbPT])
        hangTren.axis = .horizontal
        hangTren.spacing = 4
        hangTren.alignment = .top
        hangTren.isUserInteractionEnabled = false

        let track = UIView()
        track.backgroundColor = UIColor(red: 0.88, green: 0.91, blue: 0.95, alpha: 1)
        track.layer.cornerRadius = 2.5
        track.clipsToBounds = true
        track.isUserInteractionEnabled = false
        track.translatesAutoresizingMaskIntoConstraints = false

        let fill = UIView()
        fill.backgroundColor = mauThanh
        fill.layer.cornerRadius = 2.5
        fill.translatesAutoresizingMaskIntoConstraints = false
        track.addSubview(fill)

        let tyLe = CGFloat(min(1.0, max(0.04, mon.phanTramHT / 100.0)))

        let ngan = UIStackView(arrangedSubviews: [hangTren, track])
        ngan.axis = .vertical
        ngan.spacing = 6
        ngan.distribution = .equalSpacing
        ngan.isUserInteractionEnabled = false
        ngan.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            ngan.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -7),
            ngan.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            ngan.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            track.heightAnchor.constraint(equalToConstant: 5),
            fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            fill.topAnchor.constraint(equalTo: track.topAnchor),
            fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: tyLe),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 46)
        ])

        if khiBam != nil {
            addTarget(self, action: #selector(bamThe), for: .touchUpInside)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func bamThe() {
        xuLyBam?()
    }
}

final class BieuDoTronTyTrongNganhHangView: UIView {
    var cacPhan: [(mau: UIColor, tyLe: Double)] = [] {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let canh = min(rect.width, rect.height)
        let doDay: CGFloat = max(14, canh * 0.22)
        let banKinh = (canh - doDay - 4) / 2.0
        let tam = CGPoint(x: rect.midX, y: rect.midY)

        let tong = cacPhan.reduce(0.0) { $0 + max(0, $1.tyLe) }
        if tong <= 0.001 {
            // Khung chờ bổ sung dữ liệu: vẽ vòng tròn mẫu phân 8 cung nhẹ nhàng
            let mauMacDinh: [(UIColor, Double)] = [
                (UIColor(red: 0.21, green: 0.49, blue: 0.85, alpha: 0.85), 55),
                (UIColor(red: 0.53, green: 0.31, blue: 0.82, alpha: 0.85), 14),
                (UIColor(red: 0.14, green: 0.62, blue: 0.35, alpha: 0.85), 11),
                (UIColor(red: 0.89, green: 0.56, blue: 0.13, alpha: 0.85), 8),
                (UIColor(red: 0.84, green: 0.20, blue: 0.24, alpha: 0.85), 5),
                (UIColor(red: 0.12, green: 0.63, blue: 0.64, alpha: 0.85), 3),
                (UIColor(red: 0.33, green: 0.38, blue: 0.45, alpha: 0.85), 2),
                (UIColor(red: 0.65, green: 0.70, blue: 0.77, alpha: 0.85), 2)
            ]
            var goc = -CGFloat.pi / 2.0
            for (mau, pt) in mauMacDinh {
                let quet = CGFloat(pt / 100.0) * (.pi * 2.0)
                ctx.setLineWidth(doDay)
                ctx.setStrokeColor(mau.cgColor)
                ctx.addArc(center: tam, radius: banKinh, startAngle: goc, endAngle: goc + quet, clockwise: false)
                ctx.strokePath()
                goc += quet
            }
            return
        }

        var goc = -CGFloat.pi / 2.0
        for phan in cacPhan where phan.tyLe > 0 {
            let quet = CGFloat(phan.tyLe / tong) * (.pi * 2.0)
            ctx.setLineWidth(doDay)
            ctx.setStrokeColor(phan.mau.cgColor)
            ctx.addArc(center: tam, radius: banKinh, startAngle: goc, endAngle: goc + quet, clockwise: false)
            ctx.strokePath()
            goc += quet
        }
    }
}

final class BieuDoCotDoanhThuThangNVView: UIView {
    var duLieuThang: [(nhan: String, giaTri: Double?)] = [] {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !duLieuThang.isEmpty else { return }
        let soCot = duLieuThang.count
        let leTraiPhai: CGFloat = 8
        let yDinhSo: CGFloat = 6
        let yChanCot: CGFloat = rect.height - 24
        let caoToiDaCot = max(30, yChanCot - yDinhSo - 20)

        let maxVal = max(100.0, duLieuThang.compactMap(\.giaTri).max() ?? 500.0)
        let buocX = (rect.width - leTraiPhai * 2) / CGFloat(max(1, soCot))
        let rongCot = min(38, buocX * 0.58)

        let pCenter = NSMutableParagraphStyle()
        pCenter.alignment = .center

        let fontSo = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .bold)
        let fontThang = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .medium)

        for (i, muc) in duLieuThang.enumerated() {
            let tamX = leTraiPhai + buocX * (CGFloat(i) + 0.5)
            let xCot = tamX - rongCot / 2.0

            if let val = muc.giaTri, val > 0 {
                let tyLe = CGFloat(min(1.0, max(0.08, val / maxVal)))
                let caoCot = caoToiDaCot * tyLe
                let yCot = yChanCot - caoCot
                let rectCot = CGRect(x: xCot, y: yCot, width: rongCot, height: caoCot)
                UIColor(red: 0.08, green: 0.37, blue: 0.94, alpha: 1).setFill()
                UIBezierPath(roundedRect: rectCot, byRoundingCorners: [.topLeft, .topRight], cornerRadii: CGSize(width: 5, height: 5)).fill()

                let chuSo = String(format: "%.1f", val) as NSString
                chuSo.draw(
                    in: CGRect(x: tamX - buocX / 2.0, y: yDinSo(yCot: yCot), width: buocX, height: 15),
                    withAttributes: [
                        .font: fontSo,
                        .foregroundColor: UIColor(red: 0.18, green: 0.24, blue: 0.34, alpha: 1),
                        .paragraphStyle: pCenter
                    ]
                )
            } else {
                // Khung cột chờ bổ sung dữ liệu cho các tháng trước
                let caoKhung: CGFloat = 18
                let rectKhung = CGRect(x: xCot, y: yChanCot - caoKhung, width: rongCot, height: caoKhung)
                UIColor(red: 0.85, green: 0.89, blue: 0.95, alpha: 1).setFill()
                UIBezierPath(roundedRect: rectKhung, byRoundingCorners: [.topLeft, .topRight], cornerRadii: CGSize(width: 4, height: 4)).fill()

                ("--" as NSString).draw(
                    in: CGRect(x: tamX - buocX / 2.0, y: yChanCot - caoKhung - 15, width: buocX, height: 14),
                    withAttributes: [
                        .font: fontSo,
                        .foregroundColor: UIColor(red: 0.52, green: 0.58, blue: 0.68, alpha: 1),
                        .paragraphStyle: pCenter
                    ]
                )
            }

            (muc.nhan as NSString).draw(
                in: CGRect(x: tamX - buocX / 2.0, y: yChanCot + 5, width: buocX, height: 16),
                withAttributes: [
                    .font: fontThang,
                    .foregroundColor: UIColor(red: 0.45, green: 0.51, blue: 0.60, alpha: 1),
                    .paragraphStyle: pCenter
                ]
            )
        }

        // Đường kẻ chân biểu đồ
        ctx.setStrokeColor(UIColor(red: 0.84, green: 0.88, blue: 0.94, alpha: 1).cgColor)
        ctx.setLineWidth(1)
        ctx.move(to: CGPoint(x: leTraiPhai, y: yChanCot))
        ctx.addLine(to: CGPoint(x: rect.width - leTraiPhai, y: yChanCot))
        ctx.strokePath()
    }

    private func yDinSo(yCot: CGFloat) -> CGFloat {
        max(2, yCot - 16)
    }
}

/// Thẻ KPI Gradient gọn gàng dùng cho Bảng Sức Khỏe Chi Tiết Nhân Viên (không bao giờ bị cắt chữ trên cả màn hình nhỏ lẫn khi xuất ảnh)
final class TheKPISucKhoeGonView: UIView {
    private let lopGradient = CAGradientLayer()
    private let nenDauThe = UIView()
    private let vachTrai = UIView()
    private let lbTieuDe = UILabel()
    private let lbGiaTri = UILabel()
    private let vachKe = UIView()
    private let lbPhuDe = UILabel()

    override var frame: CGRect {
        didSet { capNhatBoCuc() }
    }

    override var bounds: CGRect {
        didSet { capNhatBoCuc() }
    }

    init(
        tieuDe: String,
        giaTri: String,
        phuDe: String,
        mauBatDau: UIColor,
        mauKetThuc: UIColor,
        laXuatAnh: Bool
    ) {
        super.init(frame: .zero)
        layer.cornerRadius = 10
        layer.borderWidth = 1
        layer.borderColor = mauBatDau.withAlphaComponent(0.55).cgColor
        clipsToBounds = true

        lopGradient.colors = [mauBatDau.cgColor, mauKetThuc.cgColor]
        lopGradient.startPoint = CGPoint(x: 0, y: 0)
        lopGradient.endPoint = CGPoint(x: 1, y: 1)
        layer.insertSublayer(lopGradient, at: 0)

        nenDauThe.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        vachTrai.backgroundColor = UIColor.white.withAlphaComponent(0.72)
        vachKe.backgroundColor = UIColor.white.withAlphaComponent(0.26)

        lbTieuDe.text = tieuDe
        lbTieuDe.font = .systemFont(ofSize: laXuatAnh ? 11.5 : 9.2, weight: .bold)
        lbTieuDe.textColor = UIColor.white.withAlphaComponent(0.96)
        lbTieuDe.textAlignment = .center
        lbTieuDe.numberOfLines = 1
        lbTieuDe.adjustsFontSizeToFitWidth = true
        lbTieuDe.minimumScaleFactor = 0.62

        lbGiaTri.text = giaTri
        lbGiaTri.font = .systemFont(ofSize: laXuatAnh ? 22.0 : 16.5, weight: .heavy)
        lbGiaTri.textColor = .white
        lbGiaTri.textAlignment = .center
        lbGiaTri.numberOfLines = 1
        lbGiaTri.adjustsFontSizeToFitWidth = true
        lbGiaTri.minimumScaleFactor = 0.68

        lbPhuDe.text = phuDe
        lbPhuDe.font = .systemFont(ofSize: laXuatAnh ? 10.5 : 8.5, weight: .bold)
        lbPhuDe.textColor = UIColor.white.withAlphaComponent(0.92)
        lbPhuDe.textAlignment = .center
        lbPhuDe.numberOfLines = 1
        lbPhuDe.adjustsFontSizeToFitWidth = true
        lbPhuDe.minimumScaleFactor = 0.62

        [nenDauThe, vachTrai, lbTieuDe, lbGiaTri, vachKe, lbPhuDe].forEach {
            $0.isUserInteractionEnabled = false
            addSubview($0)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        capNhatBoCuc()
    }

    private func capNhatBoCuc() {
        let w = bounds.width
        let h = bounds.height
        guard w > 10, h > 10 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lopGradient.frame = bounds
        CATransaction.commit()

        let yTieuDe: CGFloat = 3
        let caoTieuDe = round(h * 0.27)
        let yGiaTri = yTieuDe + caoTieuDe
        let caoGiaTri = round(h * 0.38)
        let yVach = yGiaTri + caoGiaTri + 1
        let yPhu = yVach + 2
        let caoPhu = max(12, h - yPhu - 3)

        vachTrai.frame = CGRect(x: 0, y: 0, width: 3.5, height: h)
        nenDauThe.frame = CGRect(x: 3.5, y: 0, width: max(4, w - 3.5), height: yGiaTri)
        lbTieuDe.frame = CGRect(x: 5, y: yTieuDe, width: max(8, w - 8), height: caoTieuDe)
        lbGiaTri.frame = CGRect(x: 5, y: yGiaTri, width: max(8, w - 8), height: caoGiaTri)
        vachKe.frame = CGRect(x: 6, y: yVach, width: max(8, w - 10), height: 1)
        lbPhuDe.frame = CGRect(x: 5, y: yPhu, width: max(8, w - 8), height: caoPhu)
    }
}
