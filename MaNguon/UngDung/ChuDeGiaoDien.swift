import UIKit

// MARK: - Tệp Quản Lý Giao Diện Duy Nhất (Sáng & Tối Neon chuẩn DMX275)
// Mọi thay đổi về màu sắc, nền, viền, gradient, nút, ô nhập, thẻ KPI/tiến độ đều chỉnh tại file này.

enum GiaoDienHienThi: String, CaseIterable {
    case sang = "sang"
    case toiNeon = "toi_neon"

    var tieuDe: String {
        switch self {
        case .sang: return "Giao diện Sáng"
        case .toiNeon: return "Giao diện Tối Neon"
        }
    }

    var moTa: String {
        switch self {
        case .sang: return "Nền sáng, thanh xanh dương – vàng"
        case .toiNeon: return "Deep Indigo #0c0f3a • Nhấn Vàng Neon, Cyan & Tím–Hồng"
        }
    }
}

/// View nền thanh Topbar tự động vẽ dải gradient chuẩn DMX275 khi ở chế độ Tối Neon
final class ThanhTopbarGradientView: UIView {
    private let lopGradient = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        khoiTao()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        khoiTao()
    }

    private func khoiTao() {
        lopGradient.startPoint = CGPoint(x: 0.0, y: 0.5)
        lopGradient.endPoint = CGPoint(x: 1.0, y: 0.5)
        lopGradient.locations = [0.0, 0.55, 1.0]
        layer.insertSublayer(lopGradient, at: 0)
        capNhatMauNen()
    }

    func capNhatMauNen() {
        if BangMauBCTD.laToiNeon {
            backgroundColor = BangMauBCTD.nenMenuToi
            lopGradient.isHidden = false
            lopGradient.colors = BangMauBCTD.gradientTopbarNeon.map { $0.cgColor }
        } else {
            backgroundColor = BangMauBCTD.nenTrang
            lopGradient.isHidden = true
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        lopGradient.frame = bounds
    }
}

enum BangMauBCTD {
    static var phienBanApp: String {
        let ver = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return ver.isEmpty ? "3.0.0" : ver
    }
    private static let khoaLuuGiaoDien = "dmx.giaoDienHienThi"

    static var giaoDienHienTai: GiaoDienHienThi {
        get {
            if let raw = UserDefaults.standard.string(forKey: khoaLuuGiaoDien),
               let gd = GiaoDienHienThi(rawValue: raw) {
                return gd
            }
            return .sang
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: khoaLuuGiaoDien)
        }
    }

    static var laToiNeon: Bool { giaoDienHienTai == .toiNeon }

    private static func mau(_ sang: UIColor, neon: UIColor) -> UIColor {
        UIColor { _ in BangMauBCTD.laToiNeon ? neon : sang }
    }

    private static func hex(_ value: UInt32, alpha: CGFloat = 1.0) -> UIColor {
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: alpha)
    }

    // MARK: - 1. Dải Gradient đặc trưng (DMX275 dark-neon)
    /// Topbar & Drawer Header: linear-gradient(90deg, #5d1b6a 0%, #2b206d 55%, #162166 100%)
    static let gradientTopbarNeon: [UIColor] = [hex(0x5d1b6a), hex(0x2b206d), hex(0x162166)]
    /// Nút hành động chính (Primary CTA): linear-gradient(90deg, #7c3aed, #db2777)
    static let gradientNutChinhNeon: [UIColor] = [hex(0x7c3aed), hex(0xdb2777)]
    /// Tab đang chọn (Active): linear-gradient(135deg, #7c3aed, #ec4899)
    static let gradientTabChonNeon: [UIColor] = [hex(0x7c3aed), hex(0xec4899)]
    /// Nút CTA Cyan nổi bật: linear-gradient(135deg, #0284c7, #38bdf8)
    static let gradientCTACyanNeon: [UIColor] = [hex(0x0284c7), hex(0x38bdf8)]

    // MARK: - 2. 3 Tầng Nền Deep Indigo (Không dùng nền đen tuyền #000000 hay xám #111)
    /// --bg: #0c0f3a
    static let nenTrang = mau(
        UIColor(red: 0.96, green: 0.97, blue: 0.99, alpha: 1.0),
        neon: hex(0x0c0f3a)
    )
    /// --surface: #12164c
    static let nenThe = mau(
        UIColor.white,
        neon: hex(0x12164c)
    )
    /// --surface-2: #191e5e
    static let nenThePhu = mau(
        UIColor(red: 0.97, green: 0.98, blue: 1.00, alpha: 1.0),
        neon: hex(0x191e5e)
    )
    /// --input-bg: #0b0e33 (tối hơn mặt card tạo độ lõm)
    static let nenONhap = mau(
        UIColor(red: 0.97, green: 0.98, blue: 1.00, alpha: 1.0),
        neon: hex(0x0b0e33)
    )
    static let nenHeaderPhu = mau(
        UIColor(red: 0.93, green: 0.96, blue: 1.00, alpha: 1.0),
        neon: hex(0x1f256f)
    )
    /// --border: #2a317a
    static let vienThe = mau(
        UIColor(red: 0.86, green: 0.90, blue: 0.95, alpha: 1.0),
        neon: hex(0x2a317a)
    )
    /// --input-border: #333c8f
    static let vienDam = mau(
        UIColor(red: 0.78, green: 0.83, blue: 0.90, alpha: 1.0),
        neon: hex(0x333c8f)
    )

    // MARK: - 3. Topbar, Drawer & Bảng
    static let nenMenuToi = mau(
        UIColor(red: 0.14, green: 0.39, blue: 0.92, alpha: 1.0),
        neon: hex(0x2b206d)
    )
    static let nenDongChonMenu = mau(
        UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1.0),
        neon: hex(0x7c3aed)
    )
    static let nenMenuCon = mau(
        UIColor(red: 0.93, green: 0.96, blue: 1.00, alpha: 1.0),
        neon: hex(0x12164c)
    )
    static let nenHeaderBang = mau(
        UIColor(red: 0.15, green: 0.42, blue: 0.92, alpha: 1.0),
        neon: hex(0x191e5e)
    )
    /// --drawer-bg: #0f1342
    static let nenSidebarSang = mau(
        UIColor.white,
        neon: hex(0x0f1342)
    )
    /// --drawer-active-bg: rgba(244, 114, 182, 0.18)
    static let nenSidebarChon = mau(
        UIColor(red: 0.92, green: 0.96, blue: 1.00, alpha: 1.0),
        neon: hex(0xf472b6, alpha: 0.18)
    )
    static let nenSidebarCon = mau(
        UIColor(red: 0.96, green: 0.98, blue: 1.00, alpha: 1.0),
        neon: hex(0x12164c)
    )
    static let mauVachTopbar = mau(
        UIColor.clear,
        neon: hex(0xffe01b)
    )
    static var chieuCaoVachTopbar: CGFloat { laToiNeon ? 3.0 : 0.0 }

    // MARK: - 4. 3 Màu Nhấn Neon (Tiết chế đúng vai trò)
    /// --accent: #ffe01b (viền topbar/drawer, số liệu KPI, active menu)
    static let vangChuDao = mau(
        UIColor(red: 1.00, green: 0.84, blue: 0.10, alpha: 1.0),
        neon: hex(0xffe01b)
    )
    /// Vàng neon dịu hơn cho pill/badge/tab: #fde047
    static let vangSang = mau(
        UIColor(red: 0.99, green: 0.82, blue: 0.15, alpha: 1.0),
        neon: hex(0xfde047)
    )
    static let vangNhatNen = mau(
        UIColor(red: 1.00, green: 0.96, blue: 0.80, alpha: 1.0),
        neon: hex(0xfacc15, alpha: 0.18)
    )
    static let camPhanTich = mau(
        UIColor(red: 0.68, green: 0.31, blue: 0.04, alpha: 1.0),
        neon: hex(0xfde047)
    )
    static let mauChuTieuDePhanTich = mau(
        UIColor(red: 0.68, green: 0.31, blue: 0.04, alpha: 1.0),
        neon: hex(0xffe01b)
    )
    /// Nút hành động chính (Primary): Tím Neon #7c3aed (đồng bộ gradient #7c3aed → #db2777)
    static let xanhChuDao = mau(
        UIColor(red: 0.14, green: 0.39, blue: 0.92, alpha: 1.0),
        neon: hex(0x7c3aed)
    )
    /// --primary: #38bdf8 (Cyan neon: viền focus, tag, chữ nhấn phụ)
    static let xanhChuDaoDam = mau(
        UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1.0),
        neon: hex(0x38bdf8)
    )
    /// --pink: #f472b6
    static let hongNeon = mau(
        UIColor(red: 0.85, green: 0.15, blue: 0.47, alpha: 1.0),
        neon: hex(0xf472b6)
    )
    /// --tag-bg: rgba(56, 189, 248, 0.16)
    static let tagNen = mau(
        UIColor(red: 0.90, green: 0.95, blue: 1.00, alpha: 1.0),
        neon: hex(0x38bdf8, alpha: 0.16)
    )
    static let vienXanhNhat = mau(
        UIColor(red: 0.75, green: 0.85, blue: 0.99, alpha: 1.0),
        neon: hex(0x38bdf8, alpha: 0.50)
    )
    static let xanhLaDam = mau(
        UIColor(red: 0.07, green: 0.49, blue: 0.23, alpha: 1.0),
        neon: hex(0x4ade80)
    )
    static let indigoChuDao = mau(
        UIColor(red: 0.15, green: 0.40, blue: 0.92, alpha: 1.0),
        neon: hex(0x7c3aed)
    )
    static let indigoDam = mau(
        UIColor(red: 0.11, green: 0.32, blue: 0.82, alpha: 1.0),
        neon: hex(0x38bdf8)
    )
    static let indigoNhatNen = mau(
        UIColor(red: 0.92, green: 0.96, blue: 1.00, alpha: 1.0),
        neon: hex(0x191e5e)
    )
    static let indigoVien = mau(
        UIColor(red: 0.75, green: 0.85, blue: 0.99, alpha: 1.0),
        neon: hex(0x38bdf8, alpha: 0.45)
    )
    static let xanhBienChuDao = mau(
        UIColor(red: 0.01, green: 0.52, blue: 0.78, alpha: 1.0),
        neon: hex(0x38bdf8)
    )

    // MARK: - 5. Phân Cấp Chữ Tương Phản Cao
    /// --title-color: #ffffff
    static let chuTieuDe = mau(
        UIColor(red: 0.07, green: 0.11, blue: 0.20, alpha: 1.0),
        neon: hex(0xffffff)
    )
    /// --text: #f1f5f9
    static let chuChinh = mau(
        UIColor(red: 0.10, green: 0.15, blue: 0.24, alpha: 1.0),
        neon: hex(0xf1f5f9)
    )
    /// --muted: #a5b4fc
    static let chuPhu = mau(
        UIColor(red: 0.27, green: 0.34, blue: 0.45, alpha: 1.0),
        neon: hex(0xa5b4fc)
    )
    static let chuMo = mau(
        UIColor(red: 0.42, green: 0.48, blue: 0.58, alpha: 1.0),
        neon: hex(0x818cf8)
    )
    static let chuTrenNenToi = mau(
        UIColor(red: 0.93, green: 0.96, blue: 1.00, alpha: 1.0),
        neon: hex(0xf1f5f9)
    )
    /// Chữ xanh đen #081226 trên nền Vàng Neon / Cyan CTA
    static let chuTrenNenVang = hex(0x081226)

    // MARK: - 6. Badges & Trạng Thái Ngữ Nghĩa (Nền trong suốt 14%–22% + chữ neon + viền mảnh)
    // Thành công / Hoàn tất (>=100%)
    static let xanhDatChu = mau(
        UIColor(red: 0.07, green: 0.49, blue: 0.23, alpha: 1.0),
        neon: hex(0x4ade80)
    )
    static let xanhDatPill = mau(
        UIColor(red: 0.86, green: 0.98, blue: 0.90, alpha: 1.0),
        neon: hex(0x10b981, alpha: 0.20)
    )
    static let xanhDatNenDong = mau(
        UIColor(red: 0.94, green: 0.99, blue: 0.96, alpha: 1.0),
        neon: hex(0x10b981, alpha: 0.12)
    )
    static let xanhDatVach = mau(
        UIColor(red: 0.09, green: 0.64, blue: 0.29, alpha: 1.0),
        neon: hex(0x34d399)
    )

    // Chờ xử lý / Khá (80–99%)
    static let vangKhaChu = mau(
        UIColor(red: 0.63, green: 0.36, blue: 0.03, alpha: 1.0),
        neon: hex(0xfde047)
    )
    static let vangKhaPill = mau(
        UIColor(red: 1.00, green: 0.95, blue: 0.76, alpha: 1.0),
        neon: hex(0xfacc15, alpha: 0.18)
    )
    static let vangKhaNenDong = mau(
        UIColor(red: 1.00, green: 0.98, blue: 0.92, alpha: 1.0),
        neon: hex(0xfacc15, alpha: 0.11)
    )
    static let vangKhaVach = mau(
        UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1.0),
        neon: hex(0xfbbf24)
    )

    // Lỗi / Nguy hiểm / Yếu (<80%)
    static let doYeuChu = mau(
        UIColor(red: 0.73, green: 0.11, blue: 0.11, alpha: 1.0),
        neon: hex(0xfb7185)
    )
    static let doYeuPill = mau(
        UIColor(red: 1.00, green: 0.89, blue: 0.89, alpha: 1.0),
        neon: hex(0xef4444, alpha: 0.18)
    )
    static let doYeuNenDong = mau(
        UIColor(red: 1.00, green: 0.95, blue: 0.95, alpha: 1.0),
        neon: hex(0xef4444, alpha: 0.11)
    )
    static let doYeuVach = mau(
        UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0),
        neon: hex(0xf87171)
    )

    static func mauTrangThai(phanTram pt: Double) -> (chu: UIColor, pill: UIColor, nenDong: UIColor, vach: UIColor) {
        if pt >= 99.995 {
            return (xanhDatChu, xanhDatPill, xanhDatNenDong, xanhDatVach)
        } else if pt >= 80.0 {
            return (vangKhaChu, vangKhaPill, vangKhaNenDong, vangKhaVach)
        } else {
            return (doYeuChu, doYeuPill, doYeuNenDong, doYeuVach)
        }
    }

    // MARK: - 7. Quy Tắc Tạo Kiểu Thành Phần Tập Trung (Đổi 1 chỗ, ăn toàn App)

    /// Chuẩn hóa ô nhập liệu (--input-bg #0b0e33, --input-border #333c8f, bo góc 10px)
    static func apDungONhap(_ tf: UITextField, placeholder: String? = nil) {
        if let ph = placeholder {
            tf.attributedPlaceholder = NSAttributedString(
                string: ph,
                attributes: [.foregroundColor: chuPhu.withAlphaComponent(0.72)]
            )
        }
        tf.borderStyle = .none
        tf.backgroundColor = nenONhap
        tf.textColor = chuChinh
        tf.tintColor = xanhChuDaoDam
        tf.layer.cornerRadius = 10
        tf.layer.borderWidth = 1
        tf.layer.borderColor = vienDam.cgColor
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 10))
        tf.leftViewMode = .always
        if tf.constraints.first(where: { $0.firstAttribute == .height }) == nil {
            tf.heightAnchor.constraint(equalToConstant: 38).isActive = true
        }
    }

    /// Chuẩn hóa nút hành động phụ kiểu Ghost (.btn-ghost: nền #12164c, viền #333c8f, chữ #f1f5f9)
    static func apDungNutPhu(_ btn: UIButton) {
        btn.backgroundColor = nenThe
        btn.setTitleColor(chuChinh, for: .normal)
        btn.layer.cornerRadius = 10
        btn.layer.borderWidth = 1
        btn.layer.borderColor = vienDam.cgColor
    }

    /// Chuẩn hóa thẻ tiến độ thi đua (Tối Neon: nền #12164c, viền mảnh trạng thái, KHÔNG đổ nền đặc chói)
    static func apDungTheTienDo(
        _ khungThe: UIView,
        mauTT: (chu: UIColor, pill: UIColor, nenDong: UIColor, vach: UIColor),
        xemDuKien: Bool
    ) {
        if laToiNeon {
            khungThe.backgroundColor = nenThe
            khungThe.layer.borderColor = mauTT.vach.withAlphaComponent(0.42).cgColor
        } else {
            khungThe.backgroundColor = mauTT.pill.withAlphaComponent(xemDuKien ? 0.34 : 0.58)
            khungThe.layer.borderColor = vienThe.cgColor
        }
    }

    /// Chuẩn hóa màu Header cho thẻ VTB / Kênh (Tối Neon: đồng nhất --surface-2 #191e5e, chữ trắng/lavender)
    static func mauHeaderVTB(cho mauSang: UIColor) -> (nen: UIColor, tieuDe: UIColor, phuDe: UIColor) {
        if laToiNeon {
            return (nenThePhu, chuTieuDe, chuPhu)
        } else {
            return (mauSang, .white, UIColor.white.withAlphaComponent(0.88))
        }
    }

    /// Hình xem trước giao diện trong màn hình Cài đặt
    static func taoAnhXemTruocGiaoDien(_ giaoDien: GiaoDienHienThi) -> UIView {
        let hop = UIView()
        hop.layer.cornerRadius = 9
        hop.layer.borderWidth = 1
        hop.clipsToBounds = true
        hop.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hop.widthAnchor.constraint(equalToConstant: 56),
            hop.heightAnchor.constraint(equalToConstant: 42)
        ])

        let thanhDau = UIView()
        thanhDau.translatesAutoresizingMaskIntoConstraints = false
        hop.addSubview(thanhDau)

        let vachVang = UIView()
        vachVang.translatesAutoresizingMaskIntoConstraints = false
        hop.addSubview(vachVang)

        let thanh1 = UIView()
        thanh1.layer.cornerRadius = 2.5
        thanh1.translatesAutoresizingMaskIntoConstraints = false
        hop.addSubview(thanh1)

        let thanh2 = UIView()
        thanh2.layer.cornerRadius = 2.5
        thanh2.translatesAutoresizingMaskIntoConstraints = false
        hop.addSubview(thanh2)

        if giaoDien == .sang {
            hop.backgroundColor = UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1)
            hop.layer.borderColor = UIColor(red: 0.78, green: 0.83, blue: 0.91, alpha: 1).cgColor
            thanhDau.backgroundColor = UIColor(red: 0.14, green: 0.39, blue: 0.92, alpha: 1)
            vachVang.backgroundColor = UIColor(red: 0.99, green: 0.82, blue: 0.15, alpha: 1)
            thanh1.backgroundColor = UIColor(red: 0.72, green: 0.77, blue: 0.84, alpha: 1)
            thanh2.backgroundColor = UIColor(red: 0.78, green: 0.82, blue: 0.88, alpha: 1)
        } else {
            hop.backgroundColor = hex(0x0c0f3a)
            hop.layer.borderColor = hex(0x2a317a).cgColor
            thanhDau.backgroundColor = hex(0x5d1b6a)
            vachVang.backgroundColor = hex(0xffe01b)
            thanh1.backgroundColor = hex(0x38bdf8)
            thanh2.backgroundColor = hex(0xf472b6)
        }

        NSLayoutConstraint.activate([
            thanhDau.topAnchor.constraint(equalTo: hop.topAnchor),
            thanhDau.leadingAnchor.constraint(equalTo: hop.leadingAnchor),
            thanhDau.trailingAnchor.constraint(equalTo: hop.trailingAnchor),
            thanhDau.heightAnchor.constraint(equalToConstant: 11),

            vachVang.topAnchor.constraint(equalTo: thanhDau.bottomAnchor),
            vachVang.leadingAnchor.constraint(equalTo: hop.leadingAnchor),
            vachVang.trailingAnchor.constraint(equalTo: hop.trailingAnchor),
            vachVang.heightAnchor.constraint(equalToConstant: 2),

            thanh1.topAnchor.constraint(equalTo: vachVang.bottomAnchor, constant: 6),
            thanh1.leadingAnchor.constraint(equalTo: hop.leadingAnchor, constant: 7),
            thanh1.widthAnchor.constraint(equalToConstant: 36),
            thanh1.heightAnchor.constraint(equalToConstant: 5),

            thanh2.topAnchor.constraint(equalTo: thanh1.bottomAnchor, constant: 5),
            thanh2.leadingAnchor.constraint(equalTo: hop.leadingAnchor, constant: 7),
            thanh2.widthAnchor.constraint(equalToConstant: 28),
            thanh2.heightAnchor.constraint(equalToConstant: 5)
        ])
        return hop
    }

    static func taoHeaderBannerBaoCao(
        rong: CGFloat,
        kicker: String,
        tieuDe: String,
        thongKePhu: String? = nil
    ) -> (view: UIView, chieuCao: CGFloat) {
        let le: CGFloat = 18
        let rongChu = max(120, rong - le * 2)
        let pLeft = NSMutableParagraphStyle()
        pLeft.alignment = .left
        pLeft.lineBreakMode = .byWordWrapping

        let fontKicker = UIFont.systemFont(ofSize: 12.0, weight: .bold)
        let fontTieuDe = UIFont.systemFont(ofSize: 19.0, weight: .heavy)
        let fontPhu = UIFont.systemFont(ofSize: 12.5, weight: .semibold)

        let caoKicker = max(18, ceil((kicker.uppercased() as NSString).boundingRect(
            with: CGSize(width: rongChu, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontKicker, .paragraphStyle: pLeft],
            context: nil
        ).height))

        let caoTieuDe = max(26, ceil((tieuDe as NSString).boundingRect(
            with: CGSize(width: rongChu, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTieuDe, .paragraphStyle: pLeft],
            context: nil
        ).height))

        var caoPhu: CGFloat = 0
        if let s = thongKePhu, !s.isEmpty {
            caoPhu = max(18, ceil((s as NSString).boundingRect(
                with: CGSize(width: rongChu, height: CGFloat.greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: fontPhu, .paragraphStyle: pLeft],
                context: nil
            ).height))
        }

        let tongCao = 14 + caoKicker + 4 + caoTieuDe + (caoPhu > 0 ? 4 + caoPhu : 0) + 14 + 5
        let header = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: tongCao))
        header.backgroundColor = nenHeaderBang
        let gradient = CAGradientLayer()
        gradient.frame = header.bounds
        if laToiNeon {
            gradient.colors = gradientTopbarNeon.map { $0.cgColor }
            gradient.locations = [0, 0.55, 1]
            gradient.startPoint = CGPoint(x: 0, y: 0.5)
            gradient.endPoint = CGPoint(x: 1, y: 0.5)
        } else {
            gradient.colors = [
                UIColor(red: 0.12, green: 0.35, blue: 0.94, alpha: 1).cgColor,
                UIColor(red: 0.02, green: 0.62, blue: 0.88, alpha: 1).cgColor,
                UIColor(red: 0.02, green: 0.70, blue: 0.55, alpha: 1).cgColor
            ]
            gradient.locations = [0, 0.62, 1]
            gradient.startPoint = CGPoint(x: 0, y: 0.15)
            gradient.endPoint = CGPoint(x: 1, y: 0.85)
        }
        header.layer.insertSublayer(gradient, at: 0)

        for (x, y, d, alpha) in [
            (rong * 0.78, -tongCao * 0.55, tongCao * 1.25, 0.10),
            (rong * 0.91, tongCao * 0.34, tongCao * 0.72, 0.08)
        ] {
            let vong = CAShapeLayer()
            vong.path = UIBezierPath(ovalIn: CGRect(x: x, y: y, width: d, height: d)).cgPath
            vong.fillColor = UIColor.white.withAlphaComponent(alpha).cgColor
            header.layer.insertSublayer(vong, above: gradient)
        }

        let lbKicker = UILabel(frame: CGRect(x: le, y: 14, width: rongChu, height: caoKicker))
        lbKicker.text = kicker.uppercased()
        lbKicker.font = fontKicker
        lbKicker.textColor = vangChuDao
        lbKicker.numberOfLines = 0
        lbKicker.lineBreakMode = .byWordWrapping
        lbKicker.adjustsFontSizeToFitWidth = false
        header.addSubview(lbKicker)

        var y = 14 + caoKicker + 4
        let lbTieuDe = UILabel(frame: CGRect(x: le, y: y, width: rongChu, height: caoTieuDe))
        lbTieuDe.text = tieuDe
        lbTieuDe.font = fontTieuDe
        lbTieuDe.textColor = .white
        lbTieuDe.numberOfLines = 0
        lbTieuDe.lineBreakMode = .byWordWrapping
        lbTieuDe.adjustsFontSizeToFitWidth = false
        header.addSubview(lbTieuDe)
        y += caoTieuDe

        if let s = thongKePhu, !s.isEmpty, caoPhu > 0 {
            y += 4
            let lbPhu = UILabel(frame: CGRect(x: le, y: y, width: rongChu, height: caoPhu))
            lbPhu.text = s
            lbPhu.font = fontPhu
            lbPhu.textColor = UIColor(red: 0.90, green: 0.95, blue: 1.00, alpha: 1.0)
            lbPhu.numberOfLines = 0
            lbPhu.lineBreakMode = .byWordWrapping
            lbPhu.adjustsFontSizeToFitWidth = false
            header.addSubview(lbPhu)
        }

        let vachVang = UIView(frame: CGRect(x: 0, y: tongCao - 4, width: rong, height: 4))
        vachVang.backgroundColor = vangChuDao
        header.addSubview(vachVang)

        return (header, tongCao)
    }
}


// MARK: - Bảng Màu Nhóm Môn Thi Đua (Đồng bộ Giao diện Sáng, Tối Neon & Xuất Ảnh)

extension MauNhomThiDua {
    var mauHeaderSang: UIColor {
        switch self {
        case .xanhDuong: return UIColor(red: 0.05, green: 0.17, blue: 0.42, alpha: 1.0) // #0D2B6B - NHÓM CE
        case .vangCam:   return UIColor(red: 1.00, green: 0.831, blue: 0.231, alpha: 1.0) // #FFD43B - NHÓM ICT
        case .xanhLa:    return UIColor(red: 0.09, green: 0.47, blue: 0.30, alpha: 1.0) // #17784D - NHÓM DỊCH VỤ
        case .tim:       return UIColor(red: 0.43, green: 0.16, blue: 0.85, alpha: 1.0) // #6D28D9
        case .doSanHo:   return UIColor(red: 0.73, green: 0.11, blue: 0.11, alpha: 1.0) // #B91C1C
        case .xanhNgoc:  return UIColor(red: 0.06, green: 0.46, blue: 0.43, alpha: 1.0) // #0F766E
        case .xam:       return UIColor(red: 0.28, green: 0.33, blue: 0.41, alpha: 1.0) // #475569
        }
    }

    var mauNenDongSang: UIColor {
        switch self {
        case .xanhDuong: return UIColor(red: 0.91, green: 0.95, blue: 0.99, alpha: 1.0) // #E8F1FD
        case .vangCam:   return UIColor(red: 0.99, green: 0.96, blue: 0.89, alpha: 1.0) // #FDF6E3
        case .xanhLa:    return UIColor(red: 0.91, green: 0.97, blue: 0.93, alpha: 1.0) // #E8F7EE
        case .tim:       return UIColor(red: 0.95, green: 0.93, blue: 1.00, alpha: 1.0) // #F3EEFF
        case .doSanHo:   return UIColor(red: 1.00, green: 0.94, blue: 0.94, alpha: 1.0) // #FEF2F2
        case .xanhNgoc:  return UIColor(red: 0.90, green: 0.97, blue: 0.96, alpha: 1.0) // #E6F8F6
        case .xam:       return UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1.0) // #F1F5F9
        }
    }

    var mauVienSang: UIColor {
        switch self {
        case .xanhDuong: return UIColor(red: 0.75, green: 0.85, blue: 0.97, alpha: 1.0)
        case .vangCam:   return UIColor(red: 0.95, green: 0.85, blue: 0.62, alpha: 1.0)
        case .xanhLa:    return UIColor(red: 0.72, green: 0.89, blue: 0.79, alpha: 1.0)
        case .tim:       return UIColor(red: 0.82, green: 0.76, blue: 0.98, alpha: 1.0)
        case .doSanHo:   return UIColor(red: 0.96, green: 0.76, blue: 0.76, alpha: 1.0)
        case .xanhNgoc:  return UIColor(red: 0.68, green: 0.89, blue: 0.87, alpha: 1.0)
        case .xam:       return UIColor(red: 0.82, green: 0.86, blue: 0.91, alpha: 1.0)
        }
    }

    func mauHeader(choXuatAnh: Bool = false) -> UIColor {
        if choXuatAnh || !BangMauBCTD.laToiNeon {
            return mauHeaderSang
        }
        switch self {
        case .xanhDuong: return UIColor(red: 0.11, green: 0.25, blue: 0.62, alpha: 1.0)
        case .vangCam:   return UIColor(red: 0.68, green: 0.42, blue: 0.06, alpha: 1.0)
        case .xanhLa:    return UIColor(red: 0.08, green: 0.45, blue: 0.30, alpha: 1.0)
        case .tim:       return UIColor(red: 0.43, green: 0.18, blue: 0.78, alpha: 1.0)
        case .doSanHo:   return UIColor(red: 0.68, green: 0.14, blue: 0.22, alpha: 1.0)
        case .xanhNgoc:  return UIColor(red: 0.06, green: 0.44, blue: 0.46, alpha: 1.0)
        case .xam:       return UIColor(red: 0.25, green: 0.30, blue: 0.45, alpha: 1.0)
        }
    }

    func mauChuHeader(choXuatAnh: Bool = false) -> UIColor {
        if self == .vangCam && (choXuatAnh || !BangMauBCTD.laToiNeon) {
            return UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0) // #0F172A trên nền vàng
        }
        return .white
    }

    func mauNenDong(choXuatAnh: Bool = false) -> UIColor {
        if choXuatAnh || !BangMauBCTD.laToiNeon {
            return mauNenDongSang
        }
        return mauHeaderSang.withAlphaComponent(0.18)
    }

    func mauVien(choXuatAnh: Bool = false) -> UIColor {
        if choXuatAnh || !BangMauBCTD.laToiNeon {
            return mauVienSang
        }
        return mauHeader(choXuatAnh: false).withAlphaComponent(0.55)
    }

    var mauNenNhatSang: UIColor {
        switch self {
        case .xanhDuong: return UIColor(red: 0.94, green: 0.97, blue: 1.00, alpha: 1.0) // #F0F7FF
        case .vangCam:   return UIColor(red: 1.00, green: 0.98, blue: 0.93, alpha: 1.0) // #FFFAED
        case .xanhLa:    return UIColor(red: 0.93, green: 0.98, blue: 0.95, alpha: 1.0) // #EDFAF2
        case .tim:       return UIColor(red: 0.97, green: 0.95, blue: 1.00, alpha: 1.0)
        case .doSanHo:   return UIColor(red: 1.00, green: 0.96, blue: 0.96, alpha: 1.0)
        case .xanhNgoc:  return UIColor(red: 0.93, green: 0.98, blue: 0.98, alpha: 1.0)
        case .xam:       return UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0)
        }
    }

    var mauThanhTienDoSang: UIColor {
        switch self {
        case .xanhDuong: return UIColor(red: 0.80, green: 0.88, blue: 0.99, alpha: 1.0) // #CCE0FD
        case .vangCam:   return UIColor(red: 0.99, green: 0.91, blue: 0.58, alpha: 1.0) // #FCE894
        case .xanhLa:    return UIColor(red: 0.77, green: 0.93, blue: 0.83, alpha: 1.0) // #C4EDD4
        case .tim:       return UIColor(red: 0.86, green: 0.81, blue: 0.99, alpha: 1.0)
        case .doSanHo:   return UIColor(red: 0.99, green: 0.80, blue: 0.80, alpha: 1.0)
        case .xanhNgoc:  return UIColor(red: 0.73, green: 0.92, blue: 0.89, alpha: 1.0)
        case .xam:       return UIColor(red: 0.86, green: 0.89, blue: 0.93, alpha: 1.0)
        }
    }

    var mauChuTenSang: UIColor {
        switch self {
        case .xanhDuong: return UIColor(red: 0.06, green: 0.19, blue: 0.45, alpha: 1.0) // #0F3073
        case .vangCam:   return UIColor(red: 0.62, green: 0.37, blue: 0.02, alpha: 1.0) // #9E5E05
        case .xanhLa:    return UIColor(red: 0.08, green: 0.40, blue: 0.25, alpha: 1.0) // #146640
        case .tim:       return UIColor(red: 0.36, green: 0.13, blue: 0.71, alpha: 1.0)
        case .doSanHo:   return UIColor(red: 0.60, green: 0.11, blue: 0.11, alpha: 1.0)
        case .xanhNgoc:  return UIColor(red: 0.07, green: 0.37, blue: 0.35, alpha: 1.0)
        case .xam:       return UIColor(red: 0.20, green: 0.25, blue: 0.33, alpha: 1.0)
        }
    }

    func mauNenNhat(choXuatAnh: Bool = false) -> UIColor {
        if choXuatAnh || !BangMauBCTD.laToiNeon {
            return mauNenNhatSang
        }
        return mauHeaderSang.withAlphaComponent(0.11)
    }

    func mauThanhTienDo(choXuatAnh: Bool = false) -> UIColor {
        if choXuatAnh || !BangMauBCTD.laToiNeon {
            return mauThanhTienDoSang
        }
        return mauHeader(choXuatAnh: false).withAlphaComponent(0.36)
    }

    func mauChuTen(choXuatAnh: Bool = false) -> UIColor {
        if choXuatAnh || !BangMauBCTD.laToiNeon {
            return mauChuTenSang
        }
        return BangMauBCTD.chuChinh
    }
}
