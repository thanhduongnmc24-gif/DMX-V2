import UIKit

// MARK: - Mô hình dữ liệu AI Tự Trả Lời Messenger Fanpage

struct HoiThoaiMessengerTomTat: Codable {
    let senderPsid: String
    let tenKhach: String
    let tinCuoi: String
    let tamDungDen: Double
    let dangTamDung: Bool
    let daBaoSdt: Bool
    let ngayCapNhat: String

    enum CodingKeys: String, CodingKey {
        case senderPsid = "sender_psid"
        case tenKhach = "ten_khach"
        case tinCuoi = "tin_cuoi"
        case tamDungDen = "tam_dung_den"
        case dangTamDung = "dang_tam_dung"
        case daBaoSdt = "da_bao_sdt"
        case ngayCapNhat = "ngay_cap_nhat"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        senderPsid = (try? c.decode(String.self, forKey: .senderPsid)) ?? ""
        tenKhach = (try? c.decode(String.self, forKey: .tenKhach)) ?? ""
        tinCuoi = (try? c.decode(String.self, forKey: .tinCuoi)) ?? ""
        tamDungDen = (try? c.decode(Double.self, forKey: .tamDungDen)) ?? 0
        dangTamDung = (try? c.decode(Bool.self, forKey: .dangTamDung)) ?? false
        daBaoSdt = (try? c.decode(Bool.self, forKey: .daBaoSdt)) ?? false
        ngayCapNhat = (try? c.decode(String.self, forKey: .ngayCapNhat)) ?? ""
    }
}

struct CauHinhAIMessengerPage: Codable {
    let pageId: String
    let tenFanpage: String
    let coToken: Bool
    let tokenCuoi: String
    let coAppSecret: Bool
    let verifyToken: String
    let batAi: Bool
    let tenSieuThi: String
    let diaChi: String
    let gioMoCua: String
    let hotline: String
    let kienThuc: String
    let giongDieu: String
    let phutTamDungKhiNvTraLoi: Int
    let baoTinLineKhiCoSdt: Bool
    let tongTinDaTraLoi: Int
    let lanTraLoiCuoi: String
    let ngayCapNhat: String
    let hoiThoaiGanDay: [HoiThoaiMessengerTomTat]

    enum CodingKeys: String, CodingKey {
        case pageId = "page_id"
        case tenFanpage = "ten_fanpage"
        case coToken = "co_token"
        case tokenCuoi = "token_cuoi"
        case coAppSecret = "co_app_secret"
        case verifyToken = "verify_token"
        case batAi = "bat_ai"
        case tenSieuThi = "ten_sieu_thi"
        case diaChi = "dia_chi"
        case gioMoCua = "gio_mo_cua"
        case hotline
        case kienThuc = "kien_thuc"
        case giongDieu = "giong_dieu"
        case phutTamDungKhiNvTraLoi = "phut_tam_dung_khi_nv_tra_loi"
        case baoTinLineKhiCoSdt = "bao_tin_line_khi_co_sdt"
        case tongTinDaTraLoi = "tong_tin_da_tra_loi"
        case lanTraLoiCuoi = "lan_tra_loi_cuoi"
        case ngayCapNhat = "ngay_cap_nhat"
        case hoiThoaiGanDay = "hoi_thoai_gan_day"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pageId = (try? c.decode(String.self, forKey: .pageId)) ?? ""
        tenFanpage = (try? c.decode(String.self, forKey: .tenFanpage)) ?? ""
        coToken = (try? c.decode(Bool.self, forKey: .coToken)) ?? false
        tokenCuoi = (try? c.decode(String.self, forKey: .tokenCuoi)) ?? ""
        coAppSecret = (try? c.decode(Bool.self, forKey: .coAppSecret)) ?? false
        verifyToken = (try? c.decode(String.self, forKey: .verifyToken)) ?? ""
        batAi = (try? c.decode(Bool.self, forKey: .batAi)) ?? false
        tenSieuThi = (try? c.decode(String.self, forKey: .tenSieuThi)) ?? ""
        diaChi = (try? c.decode(String.self, forKey: .diaChi)) ?? ""
        gioMoCua = (try? c.decode(String.self, forKey: .gioMoCua)) ?? "08:00 - 22:00 hàng ngày"
        hotline = (try? c.decode(String.self, forKey: .hotline)) ?? ""
        kienThuc = (try? c.decode(String.self, forKey: .kienThuc)) ?? ""
        giongDieu = (try? c.decode(String.self, forKey: .giongDieu)) ?? "thân thiện, lịch sự, xưng em và gọi khách là anh/chị, ngắn gọn dễ hiểu"
        phutTamDungKhiNvTraLoi = (try? c.decode(Int.self, forKey: .phutTamDungKhiNvTraLoi)) ?? 60
        baoTinLineKhiCoSdt = (try? c.decode(Bool.self, forKey: .baoTinLineKhiCoSdt)) ?? true
        tongTinDaTraLoi = (try? c.decode(Int.self, forKey: .tongTinDaTraLoi)) ?? 0
        lanTraLoiCuoi = (try? c.decode(String.self, forKey: .lanTraLoiCuoi)) ?? ""
        ngayCapNhat = (try? c.decode(String.self, forKey: .ngayCapNhat)) ?? ""
        hoiThoaiGanDay = (try? c.decode([HoiThoaiMessengerTomTat].self, forKey: .hoiThoaiGanDay)) ?? []
    }
}

struct PhanHoiDanhSachAIMessenger: Codable {
    let pages: [CauHinhAIMessengerPage]
    let webhookUrl: String
    let privacyUrl: String
    let termsUrl: String
    let globalAppSecretSet: Bool

    enum CodingKeys: String, CodingKey {
        case pages
        case webhookUrl = "webhook_url"
        case privacyUrl = "privacy_url"
        case termsUrl = "terms_url"
        case globalAppSecretSet = "global_app_secret_set"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pages = (try? c.decode([CauHinhAIMessengerPage].self, forKey: .pages)) ?? []
        webhookUrl = (try? c.decode(String.self, forKey: .webhookUrl)) ?? ""
        privacyUrl = (try? c.decode(String.self, forKey: .privacyUrl)) ?? ""
        termsUrl = (try? c.decode(String.self, forKey: .termsUrl)) ?? ""
        globalAppSecretSet = (try? c.decode(Bool.self, forKey: .globalAppSecretSet)) ?? false
    }
}

struct PhanHoiLuuAIMessenger: Codable {
    let ok: Bool
    let page: CauHinhAIMessengerPage?
    let webhookUrl: String
    let privacyUrl: String
    let termsUrl: String

    enum CodingKeys: String, CodingKey {
        case ok
        case page
        case webhookUrl = "webhook_url"
        case privacyUrl = "privacy_url"
        case termsUrl = "terms_url"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        page = try? c.decode(CauHinhAIMessengerPage.self, forKey: .page)
        webhookUrl = (try? c.decode(String.self, forKey: .webhookUrl)) ?? ""
        privacyUrl = (try? c.decode(String.self, forKey: .privacyUrl)) ?? ""
        termsUrl = (try? c.decode(String.self, forKey: .termsUrl)) ?? ""
    }
}

struct NutNhanhAIMessenger: Codable {
    let title: String
    let payload: String
}

struct PhanHoiThuAIMessenger: Codable {
    let ok: Bool
    let traLoi: String
    let model: String
    let thoiGianMs: Int
    let nutNhanhChiTiet: [NutNhanhAIMessenger]

    enum CodingKeys: String, CodingKey {
        case ok
        case traLoi = "tra_loi"
        case model
        case thoiGianMs = "thoi_gian_ms"
        case nutNhanhChiTiet = "nut_nhanh_chi_tiet"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        traLoi = (try? c.decode(String.self, forKey: .traLoi)) ?? ""
        model = (try? c.decode(String.self, forKey: .model)) ?? ""
        thoiGianMs = (try? c.decode(Int.self, forKey: .thoiGianMs)) ?? 0
        nutNhanhChiTiet = (try? c.decode([NutNhanhAIMessenger].self, forKey: .nutNhanhChiTiet)) ?? []
    }
}

struct PhanHoiDangBaiMessengerFB: Codable {
    let ok: Bool
    let postId: String
    let postUrl: String
    let laBanNhap: Bool
    let laHenGio: Bool
    let tenFanpage: String

    enum CodingKeys: String, CodingKey {
        case ok
        case postId = "post_id"
        case postUrl = "post_url"
        case laBanNhap = "la_ban_nhap"
        case laHenGio = "la_hen_gio"
        case tenFanpage = "ten_fanpage"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        postId = (try? c.decode(String.self, forKey: .postId)) ?? ""
        postUrl = (try? c.decode(String.self, forKey: .postUrl)) ?? ""
        laBanNhap = (try? c.decode(Bool.self, forKey: .laBanNhap)) ?? false
        laHenGio = (try? c.decode(Bool.self, forKey: .laHenGio)) ?? false
        tenFanpage = (try? c.decode(String.self, forKey: .tenFanpage)) ?? ""
    }
}

// MARK: - Màn hình Thiết lập & Điều khiển AI Trả Lời Messenger Fanpage

final class ManHinhCauHinhAIMessenger: UIViewController {
    private let pageIdMacDinh: String?
    private let tenFanpageMacDinh: String?
    private let laTabNhung: Bool

    private var danhSachPage: [CauHinhAIMessengerPage] = []
    private var pageDangChon: CauHinhAIMessengerPage?
    private var webhookUrl: String = "https://dmx-line-bot.thanhduongnmc24.workers.dev/fb/webhook"
    private var privacyUrl: String = "https://dmx-line-bot.thanhduongnmc24.workers.dev/fb/privacy"
    private var globalAppSecretSet: Bool = false

    private let cuon = UIScrollView()
    private let ngan = UIStackView()

    private let nutChonPage = UIButton(type: .system)
    private let nhanThongKe = UILabel()
    private let congTacBatAI = UISwitch()

    private let oPageId = UITextField()
    private let oTenFanpage = UITextField()
    private let oPageToken = UITextField()
    private let nhanTrangThaiToken = UILabel()
    private let oAppSecret = UITextField()
    private let nhanTrangThaiSecret = UILabel()

    private let nhanWebhookUrl = UILabel()
    private let nhanVerifyToken = UILabel()
    private let nhanPrivacyUrl = UILabel()

    private let oTenSieuThi = UITextField()
    private let oDiaChi = UITextField()
    private let oGioMoCua = UITextField()
    private let oHotline = UITextField()
    private let oGiongDieu = UITextField()
    private let oPhutTamDung = UITextField()
    private let congTacBaoLine = UISwitch()
    private let oKienThuc = UITextView()

    private let nutLuu = UIButton(type: .system)
    private let nutXoa = UIButton(type: .system)
    private let vongQuay = UIActivityIndicatorView(style: .medium)
    private let nhanTrangThaiLuu = UILabel()

    private let oCauHoiThu = UITextField()
    private let nutThuAI = UIButton(type: .system)
    private let nutLamMoiThuAI = UIButton(type: .system)
    private let cuonNutNhanhThuAI = UIScrollView()
    private let nganNutNhanhThuAI = UIStackView()
    private let nhanKetQuaThuAI = UILabel()
    private var lichSuThuAI: [String] = []

    private let nganHoiThoai = UIStackView()

    init(pageIdMacDinh: String? = nil, tenFanpageMacDinh: String? = nil, laTabNhung: Bool = false) {
        self.pageIdMacDinh = pageIdMacDinh
        self.tenFanpageMacDinh = tenFanpageMacDinh
        self.laTabNhung = laTabNhung
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        self.pageIdMacDinh = nil
        self.tenFanpageMacDinh = nil
        self.laTabNhung = false
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "🤖 AI Trả Lời Messenger"
        view.backgroundColor = BangMauBCTD.nenThePhu

        if !laTabNhung {
            navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
            navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(taiDuLieu))
        }

        dungGiaoDien()
        taiDuLieu()
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    private func dungGiaoDien() {
        cuon.translatesAutoresizingMaskIntoConstraints = false
        cuon.keyboardDismissMode = .interactive
        cuon.alwaysBounceVertical = true
        view.addSubview(cuon)

        ngan.axis = .vertical
        ngan.spacing = 14
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        let topRef = laTabNhung ? view.topAnchor : view.safeAreaLayoutGuide.topAnchor
        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: topRef),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: laTabNhung ? 8 : 12),
            ngan.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 14),
            ngan.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -14),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -32)
        ])

        ngan.addArrangedSubview(taoTheChonVaBatAI())
        ngan.addArrangedSubview(taoTheKetNoiMeta())
        ngan.addArrangedSubview(taoTheKienThucSieuThi())
        ngan.addArrangedSubview(taoTheThuAI())
        ngan.addArrangedSubview(taoTheHoiThoaiGanDay())

        let chamAnPhim = UITapGestureRecognizer(target: self, action: #selector(anBanPhim))
        chamAnPhim.cancelsTouchesInView = false
        view.addGestureRecognizer(chamAnPhim)
    }

    @objc private func anBanPhim() {
        view.endEditing(true)
    }

    private func taoKhungThe(tieuDe: String) -> (UIView, UIStackView) {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenTrang
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -12)
        ])

        let lb = UILabel()
        lb.text = tieuDe
        lb.font = .systemFont(ofSize: 15, weight: .bold)
        lb.textColor = BangMauBCTD.chuChinh
        lb.numberOfLines = 0
        stack.addArrangedSubview(lb)

        return (the, stack)
    }

    private func taoNhanNho(_ text: String) -> UILabel {
        let lb = UILabel()
        lb.text = text
        lb.font = .systemFont(ofSize: 12.5, weight: .semibold)
        lb.textColor = BangMauBCTD.chuPhu
        lb.numberOfLines = 0
        return lb
    }

    private func cauHinhO(_ tf: UITextField, goiY: String, anMatKhau: Bool = false, banPhim: UIKeyboardType = .default) {
        tf.placeholder = goiY
        tf.font = .systemFont(ofSize: 14)
        tf.textColor = BangMauBCTD.chuChinh
        tf.backgroundColor = BangMauBCTD.nenThePhu
        tf.layer.cornerRadius = 9
        tf.layer.borderWidth = 1
        tf.layer.borderColor = BangMauBCTD.vienDam.cgColor
        tf.isSecureTextEntry = anMatKhau
        tf.keyboardType = banPhim
        tf.autocorrectionType = .no
        tf.autocapitalizationType = .none
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        tf.leftViewMode = .always
        tf.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        tf.rightViewMode = .always
        tf.heightAnchor.constraint(equalToConstant: 40).isActive = true
    }

    private func taoTheChonVaBatAI() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "1. Trạng thái AI Messenger (Cloudflare 24/7)")

        nutChonPage.contentHorizontalAlignment = .left
        nutChonPage.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
        nutChonPage.titleLabel?.numberOfLines = 0
        nutChonPage.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutChonPage.backgroundColor = BangMauBCTD.nenThePhu
        nutChonPage.layer.cornerRadius = 10
        nutChonPage.layer.borderWidth = 1
        nutChonPage.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutChonPage.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        nutChonPage.setTitle("➕ Tạo cấu hình Fanpage mới", for: .normal)
        stack.addArrangedSubview(nutChonPage)

        let nutNapKeychain = UIButton(type: .system)
        nutNapKeychain.setTitle("📥 Lấy sẵn Page ID & Token từ Keychain FB", for: .normal)
        nutNapKeychain.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutNapKeychain.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutNapKeychain.backgroundColor = BangMauBCTD.nenTrang
        nutNapKeychain.layer.cornerRadius = 9
        nutNapKeychain.layer.borderWidth = 1.1
        nutNapKeychain.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        nutNapKeychain.contentEdgeInsets = UIEdgeInsets(top: 9, left: 10, bottom: 9, right: 10)
        nutNapKeychain.addTarget(self, action: #selector(bamNapTuKeychainFB), for: .touchUpInside)
        stack.addArrangedSubview(nutNapKeychain)

        if laTabNhung {
            let nutTaiLai = UIButton(type: .system)
            nutTaiLai.setTitle("🔄 Đồng bộ trạng thái & hội thoại từ Cloudflare", for: .normal)
            nutTaiLai.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
            nutTaiLai.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutTaiLai.backgroundColor = BangMauBCTD.nenHeaderPhu
            nutTaiLai.layer.cornerRadius = 9
            nutTaiLai.layer.borderWidth = 1
            nutTaiLai.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            nutTaiLai.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
            nutTaiLai.addTarget(self, action: #selector(taiDuLieu), for: .touchUpInside)
            stack.addArrangedSubview(nutTaiLai)
        }

        let lbBat = UILabel()
        lbBat.text = "Bật AI tự động trả lời khách hàng"
        lbBat.font = .systemFont(ofSize: 14, weight: .bold)
        lbBat.textColor = BangMauBCTD.chuChinh
        lbBat.numberOfLines = 0
        congTacBatAI.onTintColor = BangMauBCTD.xanhLaDam
        let hangBat = UIStackView(arrangedSubviews: [lbBat, congTacBatAI])
        hangBat.axis = .horizontal
        hangBat.alignment = .center
        hangBat.spacing = 10
        stack.addArrangedSubview(hangBat)

        nhanThongKe.font = .systemFont(ofSize: 12.5, weight: .medium)
        nhanThongKe.textColor = BangMauBCTD.chuPhu
        nhanThongKe.numberOfLines = 0
        nhanThongKe.text = "Đang tải trạng thái từ Cloudflare D1..."
        stack.addArrangedSubview(nhanThongKe)

        return the
    }

    private func taoHangSaoChep(tieuDe: String, nhanGiaTri: UILabel, tagNut: Int) -> UIView {
        let hop = UIStackView()
        hop.axis = .vertical
        hop.spacing = 4

        let lb = taoNhanNho(tieuDe)
        nhanGiaTri.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        nhanGiaTri.textColor = BangMauBCTD.xanhChuDaoDam
        nhanGiaTri.numberOfLines = 0

        let nutCopy = UIButton(type: .system)
        nutCopy.tag = tagNut
        nutCopy.setTitle("📋 Chép", for: .normal)
        nutCopy.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutCopy.setTitleColor(.white, for: .normal)
        nutCopy.backgroundColor = BangMauBCTD.xanhChuDao
        nutCopy.layer.cornerRadius = 7
        nutCopy.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        nutCopy.setContentHuggingPriority(.required, for: .horizontal)
        nutCopy.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutCopy.addTarget(self, action: #selector(bamSaoChepThongTinMeta(_:)), for: .touchUpInside)

        let hang = UIStackView(arrangedSubviews: [nhanGiaTri, nutCopy])
        hang.axis = .horizontal
        hang.alignment = .center
        hang.spacing = 8

        hop.addArrangedSubview(lb)
        hop.addArrangedSubview(hang)
        return hop
    }

    private func taoTheKetNoiMeta() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "2. Khóa Fanpage & Webhook Meta Developer")

        stack.addArrangedSubview(taoNhanNho("Page ID Facebook (chỉ gồm chữ số):"))
        cauHinhO(oPageId, goiY: "Ví dụ: 102938475612345", banPhim: .numberPad)
        stack.addArrangedSubview(oPageId)

        stack.addArrangedSubview(taoNhanNho("Tên Fanpage:"))
        cauHinhO(oTenFanpage, goiY: "Ví dụ: Điện Máy Xanh 275 Quang Trung")
        oTenFanpage.autocapitalizationType = .words
        stack.addArrangedSubview(oTenFanpage)

        stack.addArrangedSubview(taoNhanNho("Page Access Token (mã hóa AES-256 trên Cloudflare):"))
        cauHinhO(oPageToken, goiY: "Dán Page Access Token dài hạn (để trống nếu giữ cũ)", anMatKhau: true)
        stack.addArrangedSubview(oPageToken)
        nhanTrangThaiToken.font = .systemFont(ofSize: 12)
        nhanTrangThaiToken.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiToken.numberOfLines = 0
        stack.addArrangedSubview(nhanTrangThaiToken)

        stack.addArrangedSubview(taoNhanNho("Meta App Secret (xác thực chữ ký Webhook bảo mật):"))
        cauHinhO(oAppSecret, goiY: "Lấy ở Meta Developers -> Cài đặt ứng dụng -> Cơ bản", anMatKhau: true)
        stack.addArrangedSubview(oAppSecret)
        nhanTrangThaiSecret.font = .systemFont(ofSize: 12)
        nhanTrangThaiSecret.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiSecret.numberOfLines = 0
        stack.addArrangedSubview(nhanTrangThaiSecret)

        let khungMeta = UIView()
        khungMeta.backgroundColor = BangMauBCTD.nenThePhu
        khungMeta.layer.cornerRadius = 10
        khungMeta.layer.borderWidth = 1
        khungMeta.layer.borderColor = BangMauBCTD.vienThe.cgColor
        let sMeta = UIStackView()
        sMeta.axis = .vertical
        sMeta.spacing = 8
        sMeta.translatesAutoresizingMaskIntoConstraints = false
        khungMeta.addSubview(sMeta)
        NSLayoutConstraint.activate([
            sMeta.topAnchor.constraint(equalTo: khungMeta.topAnchor, constant: 10),
            sMeta.leadingAnchor.constraint(equalTo: khungMeta.leadingAnchor, constant: 10),
            sMeta.trailingAnchor.constraint(equalTo: khungMeta.trailingAnchor, constant: -10),
            sMeta.bottomAnchor.constraint(equalTo: khungMeta.bottomAnchor, constant: -10)
        ])

        nhanWebhookUrl.text = webhookUrl
        nhanVerifyToken.text = "(Lưu cấu hình lần đầu để tự tạo mã Verify Token)"
        nhanPrivacyUrl.text = privacyUrl
        sMeta.addArrangedSubview(taoHangSaoChep(tieuDe: "Callback URL (dán vào Messenger -> Webhooks):", nhanGiaTri: nhanWebhookUrl, tagNut: 1))
        sMeta.addArrangedSubview(taoHangSaoChep(tieuDe: "Verify Token:", nhanGiaTri: nhanVerifyToken, tagNut: 2))
        sMeta.addArrangedSubview(taoHangSaoChep(tieuDe: "Link Chính sách quyền riêng tư (dùng khi bật Live):", nhanGiaTri: nhanPrivacyUrl, tagNut: 3))

        let hd = UILabel()
        hd.font = .systemFont(ofSize: 11.5)
        hd.textColor = BangMauBCTD.chuPhu
        hd.numberOfLines = 0
        hd.text = "💡 Trên Meta Developers -> Messenger -> Cài đặt -> Webhooks: dán Callback URL + Verify Token ở trên, sau đó đăng ký 2 trường: messages và message_echoes cho Fanpage."
        sMeta.addArrangedSubview(hd)
        stack.addArrangedSubview(khungMeta)

        return the
    }

    private func taoTheKienThucSieuThi() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "3. Thông tin Siêu thị & Kho kiến thức dạy AI")

        stack.addArrangedSubview(taoNhanNho("Tên siêu thị:"))
        cauHinhO(oTenSieuThi, goiY: "Ví dụ: Điện Máy Xanh 275 Quang Trung")
        oTenSieuThi.autocapitalizationType = .words
        stack.addArrangedSubview(oTenSieuThi)

        stack.addArrangedSubview(taoNhanNho("Địa chỉ siêu thị:"))
        cauHinhO(oDiaChi, goiY: "Ví dụ: 275 Quang Trung, Quảng Ngãi")
        oDiaChi.autocapitalizationType = .sentences
        stack.addArrangedSubview(oDiaChi)

        stack.addArrangedSubview(taoNhanNho("Giờ mở cửa:"))
        cauHinhO(oGioMoCua, goiY: "08:00 - 22:00 hàng ngày")
        oGioMoCua.text = "08:00 - 22:00 hàng ngày"
        stack.addArrangedSubview(oGioMoCua)

        stack.addArrangedSubview(taoNhanNho("Hotline / Zalo siêu thị:"))
        cauHinhO(oHotline, goiY: "Ví dụ: 09xx.xxx.xxx", banPhim: .phonePad)
        stack.addArrangedSubview(oHotline)

        stack.addArrangedSubview(taoNhanNho("Giọng điệu tư vấn của AI:"))
        cauHinhO(oGiongDieu, goiY: "thân thiện, lịch sự, xưng em và gọi khách là anh/chị")
        oGiongDieu.text = "thân thiện, lịch sự, xưng em và gọi khách là anh/chị, ngắn gọn dễ hiểu"
        stack.addArrangedSubview(oGiongDieu)

        stack.addArrangedSubview(taoNhanNho("Tự tạm dừng AI khi nhân viên nhắn tay (số phút):"))
        cauHinhO(oPhutTamDung, goiY: "60", banPhim: .numberPad)
        oPhutTamDung.text = "60"
        stack.addArrangedSubview(oPhutTamDung)

        let lbBaoLine = UILabel()
        lbBaoLine.text = "Báo ngay qua Bot LINE cá nhân khi khách để lại SĐT"
        lbBaoLine.font = .systemFont(ofSize: 13.5, weight: .semibold)
        lbBaoLine.textColor = BangMauBCTD.chuChinh
        lbBaoLine.numberOfLines = 0
        congTacBaoLine.isOn = true
        congTacBaoLine.onTintColor = BangMauBCTD.xanhChuDao
        let hangBaoLine = UIStackView(arrangedSubviews: [lbBaoLine, congTacBaoLine])
        hangBaoLine.axis = .horizontal
        hangBaoLine.alignment = .center
        hangBaoLine.spacing = 8
        stack.addArrangedSubview(hangBaoLine)

        let nutMau = UIButton(type: .system)
        nutMau.setTitle("✨ Chèn mẫu ĐMX", for: .normal)
        nutMau.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutMau.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutMau.addTarget(self, action: #selector(bamChenMauKienThuc), for: .touchUpInside)
        let hangTieuDeKT = UIStackView(arrangedSubviews: [taoNhanNho("Kho kiến thức, bảng giá & khuyến mãi:"), nutMau])
        hangTieuDeKT.axis = .horizontal
        hangTieuDeKT.distribution = .equalSpacing
        stack.addArrangedSubview(hangTieuDeKT)

        oKienThuc.font = .systemFont(ofSize: 13.5)
        oKienThuc.textColor = BangMauBCTD.chuChinh
        oKienThuc.backgroundColor = BangMauBCTD.nenThePhu
        oKienThuc.layer.cornerRadius = 10
        oKienThuc.layer.borderWidth = 1
        oKienThuc.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oKienThuc.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        oKienThuc.heightAnchor.constraint(equalToConstant: 155).isActive = true
        stack.addArrangedSubview(oKienThuc)

        nutLuu.setTitle("💾 Lưu cấu hình AI Messenger lên Cloudflare", for: .normal)
        nutLuu.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        nutLuu.setTitleColor(.white, for: .normal)
        nutLuu.backgroundColor = BangMauBCTD.xanhChuDao
        nutLuu.layer.cornerRadius = 11
        nutLuu.contentEdgeInsets = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        nutLuu.addTarget(self, action: #selector(bamLuuCauHinh), for: .touchUpInside)
        stack.addArrangedSubview(nutLuu)

        nutXoa.setTitle("🗑️ Xóa cấu hình Fanpage này", for: .normal)
        nutXoa.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
        nutXoa.setTitleColor(.systemRed, for: .normal)
        nutXoa.isHidden = true
        nutXoa.addTarget(self, action: #selector(bamXoaFanpage), for: .touchUpInside)
        stack.addArrangedSubview(nutXoa)

        vongQuay.hidesWhenStopped = true
        nhanTrangThaiLuu.font = .systemFont(ofSize: 12.5, weight: .medium)
        nhanTrangThaiLuu.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiLuu.numberOfLines = 0
        let hangTT = UIStackView(arrangedSubviews: [vongQuay, nhanTrangThaiLuu])
        hangTT.axis = .horizontal
        hangTT.spacing = 8
        hangTT.alignment = .center
        stack.addArrangedSubview(hangTT)

        return the
    }

    private func taoTheThuAI() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "4. 🧪 Thử AI trả lời nhiều lượt (giả lập Messenger)")

        cauHinhO(oCauHoiThu, goiY: "Ví dụ lượt 1: tivi -> lượt 2: 5 tr đến 15 tr...")
        oCauHoiThu.autocapitalizationType = .sentences
        oCauHoiThu.text = "tivi"
        stack.addArrangedSubview(oCauHoiThu)

        nutThuAI.setTitle("⚡ Gửi thử AI", for: .normal)
        nutThuAI.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutThuAI.setTitleColor(.white, for: .normal)
        nutThuAI.backgroundColor = BangMauBCTD.xanhLaDam
        nutThuAI.layer.cornerRadius = 10
        nutThuAI.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutThuAI.addTarget(self, action: #selector(bamThuAI), for: .touchUpInside)

        nutLamMoiThuAI.setTitle("🔄 Chat mới", for: .normal)
        nutLamMoiThuAI.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutLamMoiThuAI.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutLamMoiThuAI.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutLamMoiThuAI.layer.cornerRadius = 10
        nutLamMoiThuAI.layer.borderWidth = 1
        nutLamMoiThuAI.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutLamMoiThuAI.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutLamMoiThuAI.setContentHuggingPriority(.required, for: .horizontal)
        nutLamMoiThuAI.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutLamMoiThuAI.addTarget(self, action: #selector(bamLamMoiThuAI), for: .touchUpInside)

        let hangNutThu = UIStackView(arrangedSubviews: [nutThuAI, nutLamMoiThuAI])
        hangNutThu.axis = .horizontal
        hangNutThu.spacing = 8
        stack.addArrangedSubview(hangNutThu)

        cuonNutNhanhThuAI.showsHorizontalScrollIndicator = false
        cuonNutNhanhThuAI.isHidden = true
        cuonNutNhanhThuAI.heightAnchor.constraint(equalToConstant: 36).isActive = true
        nganNutNhanhThuAI.axis = .horizontal
        nganNutNhanhThuAI.spacing = 6
        nganNutNhanhThuAI.alignment = .center
        nganNutNhanhThuAI.translatesAutoresizingMaskIntoConstraints = false
        cuonNutNhanhThuAI.addSubview(nganNutNhanhThuAI)
        NSLayoutConstraint.activate([
            nganNutNhanhThuAI.topAnchor.constraint(equalTo: cuonNutNhanhThuAI.contentLayoutGuide.topAnchor),
            nganNutNhanhThuAI.bottomAnchor.constraint(equalTo: cuonNutNhanhThuAI.contentLayoutGuide.bottomAnchor),
            nganNutNhanhThuAI.leadingAnchor.constraint(equalTo: cuonNutNhanhThuAI.contentLayoutGuide.leadingAnchor),
            nganNutNhanhThuAI.trailingAnchor.constraint(equalTo: cuonNutNhanhThuAI.contentLayoutGuide.trailingAnchor),
            nganNutNhanhThuAI.heightAnchor.constraint(equalTo: cuonNutNhanhThuAI.frameLayoutGuide.heightAnchor)
        ])
        stack.addArrangedSubview(cuonNutNhanhThuAI)

        nhanKetQuaThuAI.font = .systemFont(ofSize: 13.5)
        nhanKetQuaThuAI.textColor = BangMauBCTD.chuChinh
        nhanKetQuaThuAI.numberOfLines = 0
        nhanKetQuaThuAI.text = "Hội thoại giả lập tự động nhớ ngữ cảnh nhiều lượt (vd: lượt 1 nhắn \"tivi\", lượt 2 nhắn \"5 tr đến 15 tr\" hoặc chạm trực tiếp các nút chọn nhanh)."
        stack.addArrangedSubview(nhanKetQuaThuAI)

        return the
    }

    private func taoTheHoiThoaiGanDay() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "5. 💬 Khách hàng Messenger gần đây")

        let moTa = taoNhanNho("Khi nhân viên nhắn tay trên Meta Business Suite, AI sẽ tự tạm dừng cho khách đó. Bạn có thể bật lại AI bất cứ lúc nào:")
        stack.addArrangedSubview(moTa)

        nganHoiThoai.axis = .vertical
        nganHoiThoai.spacing = 8
        stack.addArrangedSubview(nganHoiThoai)

        return the
    }

    // MARK: - Nạp dữ liệu & Cập nhật giao diện

    @objc func taiDuLieu() {
        vongQuay.startAnimating()
        nhanTrangThaiLuu.text = "Đang đồng bộ cấu hình AI Messenger từ Cloudflare..."
        nhanTrangThaiLuu.textColor = BangMauBCTD.chuPhu

        DichVuDongBo.dungChung.taiCauHinhAIMessenger { [weak self] kq in
            DispatchQueue.main.async {
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch kq {
                case .success(let res):
                    self.danhSachPage = res.pages
                    if !res.webhookUrl.isEmpty { self.webhookUrl = res.webhookUrl }
                    if !res.privacyUrl.isEmpty { self.privacyUrl = res.privacyUrl }
                    self.globalAppSecretSet = res.globalAppSecretSet
                    self.nhanWebhookUrl.text = self.webhookUrl
                    self.nhanPrivacyUrl.text = self.privacyUrl
                    self.nhanTrangThaiLuu.text = "✅ Đã tải \(res.pages.count) Fanpage từ Cloudflare."
                    self.nhanTrangThaiLuu.textColor = BangMauBCTD.xanhLaDam

                    let idCanChon = self.pageDangChon?.pageId ?? self.pageIdMacDinh ?? ""
                    if !idCanChon.isEmpty, let match = res.pages.first(where: { $0.pageId == idCanChon }) {
                        self.apDungPageLenForm(match)
                    } else if let first = res.pages.first {
                        self.apDungPageLenForm(first)
                    } else {
                        self.apDungPageMoi(pageId: self.pageIdMacDinh ?? "", ten: self.tenFanpageMacDinh ?? "")
                    }
                    self.capNhatMenuChonPage()

                case .failure(let loi):
                    self.nhanTrangThaiLuu.text = "⚠️ \(loi.localizedDescription)"
                    self.nhanTrangThaiLuu.textColor = .systemOrange
                }
            }
        }
    }

    private func capNhatMenuChonPage() {
        var actions: [UIAction] = danhSachPage.map { p in
            let bieuTuong = p.batAi ? "🟢" : "⚪️"
            return UIAction(
                title: "\(bieuTuong) \(p.tenFanpage.isEmpty ? p.pageId : p.tenFanpage) (\(p.pageId))",
                state: p.pageId == pageDangChon?.pageId ? .on : .off
            ) { [weak self] _ in
                self?.apDungPageLenForm(p)
                self?.capNhatMenuChonPage()
            }
        }
        actions.append(UIAction(title: "➕ Thêm cấu hình Fanpage mới", state: pageDangChon == nil ? .on : .off) { [weak self] _ in
            self?.apDungPageMoi(pageId: "", ten: "")
            self?.capNhatMenuChonPage()
        })
        nutChonPage.menu = UIMenu(title: "Chọn Fanpage AI Messenger", children: actions)
        nutChonPage.showsMenuAsPrimaryAction = true

        if let p = pageDangChon {
            let tt = p.batAi ? "🟢 ĐANG BẬT" : "⚪️ ĐANG TẮT"
            nutChonPage.setTitle("\(tt) • \(p.tenFanpage.isEmpty ? p.pageId : p.tenFanpage) ▾", for: .normal)
        } else {
            nutChonPage.setTitle("➕ Cấu hình Fanpage mới ▾", for: .normal)
        }
    }

    private func apDungPageLenForm(_ p: CauHinhAIMessengerPage) {
        pageDangChon = p
        congTacBatAI.isOn = p.batAi
        oPageId.text = p.pageId
        oPageId.isEnabled = false
        oTenFanpage.text = p.tenFanpage
        oPageToken.text = ""
        oAppSecret.text = ""

        nhanTrangThaiToken.text = p.coToken
            ? "🛡️ Đã lưu Page Access Token mã hóa trên Cloudflare (đuôi ••••\(p.tokenCuoi)). Để trống nếu không đổi."
            : "⚠️ Chưa có Page Access Token. Hãy nhập hoặc bấm Lấy từ Keychain FB."
        nhanTrangThaiToken.textColor = p.coToken ? BangMauBCTD.xanhLaDam : BangMauBCTD.camPhanTich

        if p.coAppSecret || globalAppSecretSet {
            nhanTrangThaiSecret.text = "🛡️ Đã có Meta App Secret xác thực chữ ký Webhook (để trống nếu giữ nguyên)."
            nhanTrangThaiSecret.textColor = BangMauBCTD.xanhLaDam
        } else {
            nhanTrangThaiSecret.text = "⚠️ Bắt buộc nhập Meta App Secret để xác thực chữ ký X-Hub-Signature-256 khi Meta gọi Webhook."
            nhanTrangThaiSecret.textColor = BangMauBCTD.camPhanTich
        }

        nhanVerifyToken.text = p.verifyToken.isEmpty ? "(Lưu để tự tạo Verify Token)" : p.verifyToken
        oTenSieuThi.text = p.tenSieuThi
        oDiaChi.text = p.diaChi
        oGioMoCua.text = p.gioMoCua.isEmpty ? "08:00 - 22:00 hàng ngày" : p.gioMoCua
        oHotline.text = p.hotline
        oGiongDieu.text = p.giongDieu
        oPhutTamDung.text = "\(p.phutTamDungKhiNvTraLoi)"
        congTacBaoLine.isOn = p.baoTinLineKhiCoSdt
        oKienThuc.text = p.kienThuc

        let lanCuoi = p.lanTraLoiCuoi.isEmpty ? "chưa có" : String(p.lanTraLoiCuoi.prefix(19)).replacingOccurrences(of: "T", with: " ")
        nhanThongKe.text = "📊 Đã tự trả lời: \(p.tongTinDaTraLoi) tin nhắn • Gần nhất: \(lanCuoi)"
        nutXoa.isHidden = false
        veDanhSachHoiThoai(p.hoiThoaiGanDay)
    }

    private func apDungPageMoi(pageId: String, ten: String) {
        pageDangChon = nil
        congTacBatAI.isOn = false
        oPageId.text = pageId
        oPageId.isEnabled = true
        oTenFanpage.text = ten
        oPageToken.text = ""
        oAppSecret.text = ""
        nhanTrangThaiToken.text = "Bấm \"Lấy sẵn Page ID & Token từ Keychain FB\" ở trên hoặc dán thủ công."
        nhanTrangThaiToken.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiSecret.text = globalAppSecretSet
            ? "🛡️ Đã có App Secret chung trên Cloudflare Worker (có thể để trống)."
            : "Nhập Meta App Secret lấy ở Meta Developers -> Cài đặt ứng dụng -> Cơ bản."
        nhanTrangThaiSecret.textColor = globalAppSecretSet ? BangMauBCTD.xanhLaDam : BangMauBCTD.chuPhu
        nhanVerifyToken.text = "(Bấm Lưu cấu hình để tự sinh Verify Token)"
        let tenSTMacDinh = DichVuDongBo.dungChung.sieuThiDangChon?.tenSieuThi ?? ""
        oTenSieuThi.text = ten.isEmpty ? tenSTMacDinh : ten
        oDiaChi.text = ""
        oGioMoCua.text = "08:00 - 22:00 hàng ngày"
        oHotline.text = ""
        oGiongDieu.text = "thân thiện, lịch sự, xưng em và gọi khách là anh/chị, ngắn gọn dễ hiểu"
        oPhutTamDung.text = "60"
        congTacBaoLine.isOn = true
        if (oKienThuc.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            oKienThuc.text = mauKienThucMacDinh()
        }
        nhanThongKe.text = "Chưa lưu trên Cloudflare. Điền thông tin rồi bấm Lưu để nhận Verify Token."
        nutXoa.isHidden = true
        veDanhSachHoiThoai([])
    }

    private func veDanhSachHoiThoai(_ ds: [HoiThoaiMessengerTomTat]) {
        for v in nganHoiThoai.arrangedSubviews {
            nganHoiThoai.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        guard !ds.isEmpty else {
            let lb = UILabel()
            lb.font = .systemFont(ofSize: 12.5)
            lb.textColor = BangMauBCTD.chuPhu
            lb.text = "Chưa có tin nhắn khách hàng nào được AI xử lý."
            nganHoiThoai.addArrangedSubview(lb)
            return
        }
        for item in ds {
            let card = UIView()
            card.backgroundColor = BangMauBCTD.nenThePhu
            card.layer.cornerRadius = 10
            card.layer.borderWidth = 1
            card.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let s = UIStackView()
            s.axis = .vertical
            s.spacing = 6
            s.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(s)
            NSLayoutConstraint.activate([
                s.topAnchor.constraint(equalTo: card.topAnchor, constant: 9),
                s.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
                s.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
                s.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -9)
            ])

            let tenHienThi = item.tenKhach.isEmpty ? "Khách #\(item.senderPsid.suffix(6))" : item.tenKhach
            let nhanThai = item.dangTamDung ? "⏸️ Tạm dừng (NV đang tiếp quản)" : "🟢 AI đang trực"
            let sdtTag = item.daBaoSdt ? " • 📞 Có SĐT" : ""
            let lbTen = UILabel()
            lbTen.font = .systemFont(ofSize: 13.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh
            lbTen.numberOfLines = 0
            lbTen.text = "\(tenHienThi) — \(nhanThai)\(sdtTag)"
            s.addArrangedSubview(lbTen)

            let lbTin = UILabel()
            lbTin.font = .systemFont(ofSize: 12.5)
            lbTin.textColor = BangMauBCTD.chuPhu
            lbTin.numberOfLines = 2
            lbTin.text = item.tinCuoi.isEmpty ? "(Không có nội dung)" : item.tinCuoi
            s.addArrangedSubview(lbTin)

            let hangNut = UIStackView()
            hangNut.axis = .horizontal
            hangNut.spacing = 8

            let nutChinh = UIButton(type: .system)
            nutChinh.setTitle(item.dangTamDung ? "▶️ Bật lại AI ngay" : "⏸️ Tạm dừng 60p", for: .normal)
            nutChinh.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            nutChinh.setTitleColor(.white, for: .normal)
            nutChinh.backgroundColor = item.dangTamDung ? BangMauBCTD.xanhLaDam : BangMauBCTD.camPhanTich
            nutChinh.layer.cornerRadius = 7
            nutChinh.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
            let psid = item.senderPsid
            let hanhDongChinh = item.dangTamDung ? "resume" : "pause"
            nutChinh.addAction(UIAction { [weak self] _ in
                self?.dieuKhienHoiThoai(senderPsid: psid, hanhDong: hanhDongChinh)
            }, for: .touchUpInside)

            let nutXoaNho = UIButton(type: .system)
            nutXoaNho.setTitle("🧹 Xóa nhớ", for: .normal)
            nutXoaNho.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            nutXoaNho.setTitleColor(.systemRed, for: .normal)
            nutXoaNho.addAction(UIAction { [weak self] _ in
                self?.dieuKhienHoiThoai(senderPsid: psid, hanhDong: "clear")
            }, for: .touchUpInside)

            hangNut.addArrangedSubview(nutChinh)
            hangNut.addArrangedSubview(nutXoaNho)
            hangNut.addArrangedSubview(UIView())
            s.addArrangedSubview(hangNut)

            nganHoiThoai.addArrangedSubview(card)
        }
    }

    // MARK: - Hành động người dùng

    @objc private func bamNapTuKeychainFB() {
        view.endEditing(true)
        let dsKC = KhoKeychainFacebookFanpage.dungChung.layDanhSachFanpage()
        guard !dsKC.isEmpty else {
            hienThongBao(tieuDe: "Chưa có Fanpage trong Keychain", noiDung: "Hãy thêm Page ID & Token ở mục \"Quản lý khóa Fanpage\" trước, hoặc nhập trực tiếp vào ô bên dưới.")
            return
        }
        KhoKeychainFacebookFanpage.dungChung.xacThucChuThietBi { [weak self] kq in
            guard let self else { return }
            switch kq {
            case .failure(let loi):
                self.hienThongBao(tieuDe: "Chưa xác thực được", noiDung: loi.localizedDescription)
            case .success:
                if dsKC.count == 1, let p = dsKC.first {
                    self.dienTuKeychain(p)
                } else {
                    let sheet = UIAlertController(title: "Chọn Fanpage từ Keychain", message: nil, preferredStyle: .actionSheet)
                    for p in dsKC {
                        sheet.addAction(UIAlertAction(title: "\(p.tenFanpage) (\(p.pageId))", style: .default) { [weak self] _ in
                            self?.dienTuKeychain(p)
                        })
                    }
                    sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
                    if let pop = sheet.popoverPresentationController {
                        pop.sourceView = self.view
                        pop.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
                    }
                    self.present(sheet, animated: true)
                }
            }
        }
    }

    private func dienTuKeychain(_ p: ThongTinFanpageFacebook) {
        if let daCo = danhSachPage.first(where: { $0.pageId == p.pageId }) {
            apDungPageLenForm(daCo)
            capNhatMenuChonPage()
        } else {
            oPageId.text = p.pageId
            oTenFanpage.text = p.tenFanpage
            if (oTenSieuThi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                oTenSieuThi.text = p.tenFanpage
            }
        }
        if let tok = KhoKeychainFacebookFanpage.dungChung.layToken(choPageId: p.pageId), !tok.isEmpty {
            oPageToken.text = tok
            nhanTrangThaiToken.text = "✅ Đã nạp Page Access Token từ Keychain (sẵn sàng bấm Lưu)."
            nhanTrangThaiToken.textColor = BangMauBCTD.xanhLaDam
        }
    }

    @objc private func bamSaoChepThongTinMeta(_ sender: UIButton) {
        let noiDung: String
        let ten: String
        switch sender.tag {
        case 1:
            noiDung = webhookUrl
            ten = "Callback URL"
        case 2:
            noiDung = pageDangChon?.verifyToken ?? ""
            ten = "Verify Token"
        default:
            noiDung = privacyUrl
            ten = "Link Chính sách quyền riêng tư"
        }
        guard !noiDung.isEmpty else {
            hienThongBao(tieuDe: "Chưa có mã Verify Token", noiDung: "Hãy bấm \"Lưu cấu hình AI Messenger lên Cloudflare\" trước để hệ thống tự tạo Verify Token.")
            return
        }
        UIPasteboard.general.string = noiDung
        nhanTrangThaiLuu.text = "📋 Đã sao chép \(ten)."
        nhanTrangThaiLuu.textColor = BangMauBCTD.xanhChuDaoDam
    }

    private func mauKienThucMacDinh() -> String {
        """
        - Hỗ trợ trả góp 0% qua công ty tài chính và thẻ tín dụng (chỉ cần CCCD gắn chip).
        - Giao hàng & lắp đặt tận nhà miễn phí bán kính quy định, bảo hành chính hãng 1 đổi 1 theo chính sách ĐMX.
        - Các ngành hàng chủ lực: Tivi, Tủ lạnh, Máy giặt, Máy lạnh, Gia dụng, Điện thoại, Laptop, Đồng hồ, Lọc nước.
        - Khuyến mãi nổi bật tháng này:
          + Máy lạnh Inverter tặng ống đồng/công lắp đặt tùy model.
          + Tivi 4K 55-65 inch giảm giá trực tiếp + tặng quà.
          + Thu cũ đổi mới trợ giá cao.
        - Lưu ý: Giá bán thực tế thay đổi theo từng ngày, luôn mời anh/chị để lại model cần tìm hoặc SĐT/Zalo để nhân viên siêu thị báo giá tốt nhất.
        """
    }

    @objc private func bamChenMauKienThuc() {
        oKienThuc.text = mauKienThucMacDinh()
    }

    @objc private func bamLuuCauHinh() {
        view.endEditing(true)
        let pageId = (oPageId.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pageId.isEmpty else {
            hienThongBao(tieuDe: "Thiếu Page ID", noiDung: "Vui lòng nhập Page ID Facebook (chỉ gồm chữ số) hoặc bấm Lấy từ Keychain FB.")
            return
        }
        let phutTamDung = Int((oPhutTamDung.text ?? "60").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 60
        var payload: [String: Any] = [
            "page_id": pageId,
            "ten_fanpage": (oTenFanpage.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "bat_ai": congTacBatAI.isOn,
            "ten_sieu_thi": (oTenSieuThi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "dia_chi": (oDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "gio_mo_cua": (oGioMoCua.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "hotline": (oHotline.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "giong_dieu": (oGiongDieu.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "kien_thuc": (oKienThuc.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "phut_tam_dung_khi_nv_tra_loi": max(0, min(1440, phutTamDung)),
            "bao_tin_line_khi_co_sdt": congTacBaoLine.isOn
        ]
        let tok = (oPageToken.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !tok.isEmpty { payload["page_access_token"] = tok }
        let sec = (oAppSecret.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !sec.isEmpty { payload["app_secret"] = sec }

        nutLuu.isEnabled = false
        vongQuay.startAnimating()
        nhanTrangThaiLuu.text = "Đang mã hóa và lưu lên Cloudflare D1..."
        nhanTrangThaiLuu.textColor = BangMauBCTD.chuPhu

        DichVuDongBo.dungChung.luuCauHinhAIMessenger(payload: payload) { [weak self] kq in
            DispatchQueue.main.async {
                guard let self else { return }
                self.nutLuu.isEnabled = true
                self.vongQuay.stopAnimating()
                switch kq {
                case .success(let res):
                    if let saved = res.page {
                        self.pageDangChon = saved
                    }
                    // Tự động đồng bộ luôn Token vào Keychain cục bộ để đăng cả Video + Bài ở tab Đăng bài
                    if !tok.isEmpty {
                        let tenKC = (self.oTenFanpage.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let tenFinal = tenKC.isEmpty ? (res.page?.tenFanpage ?? "Fanpage \(pageId)") : tenKC
                        _ = KhoKeychainFacebookFanpage.dungChung.luuFanpage(pageId: pageId, tenFanpage: tenFinal, token: tok)
                    }
                    self.nhanTrangThaiLuu.text = "✅ Đã lưu cấu hình AI Messenger (dùng chung luôn cho tab Đăng bài)!"
                    self.nhanTrangThaiLuu.textColor = BangMauBCTD.xanhLaDam
                    NotificationCenter.default.post(name: .cauHinhAIMessengerDaCapNhat, object: nil)
                    self.taiDuLieu()
                case .failure(let loi):
                    self.nhanTrangThaiLuu.text = "❌ \(loi.localizedDescription)"
                    self.nhanTrangThaiLuu.textColor = .systemRed
                }
            }
        }
    }

    @objc private func bamXoaFanpage() {
        guard let pageId = pageDangChon?.pageId, !pageId.isEmpty else { return }
        let tb = UIAlertController(
            title: "Xóa cấu hình AI Messenger?",
            message: "Xóa Fanpage \(pageDangChon?.tenFanpage ?? pageId) và lịch sử hội thoại AI trên Cloudflare?",
            preferredStyle: .alert
        )
        tb.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        tb.addAction(UIAlertAction(title: "Xóa", style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaCauHinhAIMessenger(pageId: pageId) { [weak self] kq in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.vongQuay.stopAnimating()
                    switch kq {
                    case .success:
                        self.pageDangChon = nil
                        NotificationCenter.default.post(name: .cauHinhAIMessengerDaCapNhat, object: nil)
                        self.taiDuLieu()
                    case .failure(let loi):
                        self.hienThongBao(tieuDe: "Xóa thất bại", noiDung: loi.localizedDescription)
                    }
                }
            }
        })
        present(tb, animated: true)
    }

    @objc private func bamThuAI() {
        view.endEditing(true)
        let cauHoi = (oCauHoiThu.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cauHoi.isEmpty else {
            hienThongBao(tieuDe: "Chưa nhập câu hỏi", noiDung: "Hãy nhập 1 câu hỏi giả lập từ khách hàng để thử AI.")
            return
        }
        guiTinGiaLapThuAI(cauHoi: cauHoi, actionPayload: nil, reset: false)
    }

    @objc private func bamLamMoiThuAI() {
        view.endEditing(true)
        lichSuThuAI.removeAll()
        capNhatNutNhanhThuAI([])
        guiTinGiaLapThuAI(cauHoi: "", actionPayload: nil, reset: true)
    }

    private func capNhatNutNhanhThuAI(_ ds: [NutNhanhAIMessenger]) {
        nganNutNhanhThuAI.arrangedSubviews.forEach {
            nganNutNhanhThuAI.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        cuonNutNhanhThuAI.isHidden = ds.isEmpty
        for item in ds {
            let btn = UIButton(type: .system)
            btn.setTitle(item.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
            btn.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            btn.backgroundColor = BangMauBCTD.nenHeaderPhu
            btn.layer.cornerRadius = 15
            btn.layer.borderWidth = 1
            btn.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 11, bottom: 6, right: 11)
            btn.addAction(UIAction { [weak self] _ in
                self?.guiTinGiaLapThuAI(cauHoi: item.title, actionPayload: item.payload, reset: false)
            }, for: .touchUpInside)
            nganNutNhanhThuAI.addArrangedSubview(btn)
        }
    }

    private func guiTinGiaLapThuAI(cauHoi: String, actionPayload: String?, reset: Bool) {
        nutThuAI.isEnabled = false
        nutLamMoiThuAI.isEnabled = false
        if !reset && !cauHoi.isEmpty {
            lichSuThuAI.append("👤 Khách: \(cauHoi)")
            if lichSuThuAI.count > 8 { lichSuThuAI = Array(lichSuThuAI.suffix(8)) }
            nhanKetQuaThuAI.text = lichSuThuAI.joined(separator: "\n\n") + "\n\n⏳ Bot đang tra cứu dienmayxanh.com & tạo câu trả lời..."
        } else {
            nhanKetQuaThuAI.text = "⏳ Đang làm mới phiên hội thoại giả lập..."
        }
        nhanKetQuaThuAI.textColor = BangMauBCTD.chuPhu

        var payload: [String: Any] = [
            "cau_hoi": cauHoi,
            "ten_fanpage": (oTenFanpage.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "ten_sieu_thi": (oTenSieuThi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "dia_chi": (oDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "gio_mo_cua": (oGioMoCua.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "hotline": (oHotline.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "giong_dieu": (oGiongDieu.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            "kien_thuc": (oKienThuc.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        ]
        if let pid = pageDangChon?.pageId, !pid.isEmpty {
            payload["page_id"] = pid
        }
        if let ap = actionPayload, !ap.isEmpty {
            payload["payload"] = ap
        }
        if reset {
            payload["reset"] = true
        }

        DichVuDongBo.dungChung.thuTraLoiAIMessenger(payload: payload) { [weak self] kq in
            DispatchQueue.main.async {
                guard let self else { return }
                self.nutThuAI.isEnabled = true
                self.nutLamMoiThuAI.isEnabled = true
                switch kq {
                case .success(let res):
                    if !reset {
                        self.oCauHoiThu.text = ""
                    }
                    self.lichSuThuAI.append("🤖 (\(res.model) • \(res.thoiGianMs)ms):\n\(res.traLoi)")
                    if self.lichSuThuAI.count > 8 { self.lichSuThuAI = Array(self.lichSuThuAI.suffix(8)) }
                    self.nhanKetQuaThuAI.text = self.lichSuThuAI.joined(separator: "\n\n")
                    self.nhanKetQuaThuAI.textColor = BangMauBCTD.chuChinh
                    self.capNhatNutNhanhThuAI(res.nutNhanhChiTiet)
                case .failure(let loi):
                    self.nhanKetQuaThuAI.text = "❌ \(loi.localizedDescription)"
                    self.nhanKetQuaThuAI.textColor = .systemRed
                }
            }
        }
    }

    private func dieuKhienHoiThoai(senderPsid: String, hanhDong: String) {
        guard let pageId = pageDangChon?.pageId, !pageId.isEmpty else { return }
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.dieuKhienHoiThoaiMessenger(pageId: pageId, senderPsid: senderPsid, hanhDong: hanhDong) { [weak self] kq in
            DispatchQueue.main.async {
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch kq {
                case .success:
                    self.taiDuLieu()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Thao tác thất bại", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    private func hienThongBao(tieuDe: String, noiDung: String) {
        let tb = UIAlertController(title: tieuDe, message: noiDung, preferredStyle: .alert)
        tb.addAction(UIAlertAction(title: "Đóng", style: .default))
        present(tb, animated: true)
    }
}
