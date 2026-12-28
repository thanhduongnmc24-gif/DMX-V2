import UIKit

final class BangGuiBaoCaoView: UIView, UITextViewDelegate {
    private let ngan = UIStackView()

    // Khối thông báo khi tài khoản chưa được Admin cấp quyền dùng Bot LINE (OA & VPS)
    private let khungKhoaBotLine = UIView()
    private let nhanKhoaBotLine = UILabel()

    // Khối gộp Siêu thị + Kết nối tài khoản LINE + Gắn nhóm / Mã nhóm + Tương tác nhắc tag (mặc định thu gọn)
    private let khungKetNoiNhom = UIView()
    private let nutDongMoKetNoi = UIControl()
    private let nhanTomTatKetNoi = UILabel()
    private let nhanNutDongMo = UILabel()
    private let nganChiTietKetNoi = UIStackView()
    private let nhanTieuDeTuongTacNhom = UILabel()
    private var dangMoKetNoiNhom = false

    private let nutChonSieuThi = UIButton(type: .system)
    private var nutNhapMa6SoRef: UIButton?
    private var nutTaoMaRef: UIButton?
    private var nutLuuNhacRef: UIButton?
    private var nutLuuLichRef: UIButton?
    private let nhanMa = UILabel()
    private let nutSaoChepLenhGanNhom = UIButton(type: .system)
    private let nutChonNhom = UIButton(type: .system)
    private let congTacNhacPhanHoi = UISwitch()
    private let nutChonThoiGianNhac = UIButton(type: .system)
    private let chonGio = UIDatePicker()
    private let chonKieuGui = UISegmentedControl(items: ["🖼️ Ảnh báo cáo", "📝 Văn bản"])
    private let nganThu = UIStackView()
    private let nganChonBaoCaoAnh = UIStackView()
    private let nganNoiDung = UIStackView()
    private let nganNhapVanBan = UIStackView()
    private let chonLoaiVanBan = UISegmentedControl(items: ["✍️ Văn bản tự nhập", "📊 Tổng quan (Đầu ca)"])
    private let nhanMoTaTongQuan = UILabel()
    private let oNoiDungVanBan = UITextView()
    private let nhanGoiYVanBan = UILabel()
    private let nhanDemKyTuVanBan = UILabel()
    private let nhanTrangThai = UILabel()
    private let nhanSoLuongLich = UILabel()
    private let nganLich = UIStackView()

    private var danhSachNhom: [NhomLineDMX] = []
    private var danhSachLich: [LichGuiBaoCaoDMX] = []
    private var groupIdDangChon = ""
    private var cacThuDangChon = Set([1, 2, 3, 4, 5, 6, 7])
    private var noiDungDangChon = Set(["luyke_du_kien"])
    private var lenhGanNhomHienTai = ""
    private var dangTaiDanhSachSieuThi = false
    private var soPhutChoPhanHoi = 30

    private let cacNoiDung: [(String, String)] = [
        ("luyke_du_kien", "Lũy kế — % dự kiến cuối tháng"),
        ("doanhthu_thidua_luyke", "Doanh thu & thi đua lũy kế"),
        ("doanhthu_thidua_realtime", "Doanh thu & thi đua realtime"),
        ("xep_hang_nv_realtime", "Bảng xếp hạng nhân viên realtime"),
        ("xep_hang_nv_luyke", "Bảng xếp hạng nhân viên lũy kế"),
        ("bieu_do_realtime_thang", "Biểu đồ realtime tháng"),
        ("bieu_do_suc_khoe_nv", "Biểu đồ sức khỏe nhân viên"),
        ("cac_event_dang_chay", "🏆 Các Event (đang diễn ra hôm nay)"),
        ("cac_nhom_theo_doi", "🎯 Các nhóm theo dõi (đang diễn ra hôm nay)")
    ]

    override init(frame: CGRect) {
        super.init(frame: frame)
        taoGiaoDien()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        taoGiaoDien()
    }

    private func taoGiaoDien() {
        backgroundColor = .clear
        ngan.axis = .vertical
        ngan.spacing = 10
        ngan.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ngan)
        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: topAnchor),
            ngan.leadingAnchor.constraint(equalTo: leadingAnchor),
            ngan.trailingAnchor.constraint(equalTo: trailingAnchor),
            ngan.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        // 0. KHỐI CẢNH BÁO KHI CHƯA ĐƯỢC ADMIN CẤP QUYỀN DÙNG BOT LINE
        khungKhoaBotLine.backgroundColor = BangMauBCTD.doYeuPill
        khungKhoaBotLine.layer.cornerRadius = 11
        khungKhoaBotLine.layer.borderWidth = 1
        khungKhoaBotLine.layer.borderColor = BangMauBCTD.doYeuVach.withAlphaComponent(0.45).cgColor
        khungKhoaBotLine.isHidden = true
        nhanKhoaBotLine.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nhanKhoaBotLine.textColor = BangMauBCTD.doYeuChu
        nhanKhoaBotLine.numberOfLines = 0
        nhanKhoaBotLine.lineBreakMode = .byWordWrapping
        nhanKhoaBotLine.text = "🔒 Tài khoản của bạn chưa được Admin cấp quyền dùng Bot LINE (Bot OA & Bot VPS).\nVui lòng liên hệ Admin bật quyền trong mục Quản trị."
        nhanKhoaBotLine.translatesAutoresizingMaskIntoConstraints = false
        khungKhoaBotLine.addSubview(nhanKhoaBotLine)
        NSLayoutConstraint.activate([
            nhanKhoaBotLine.topAnchor.constraint(equalTo: khungKhoaBotLine.topAnchor, constant: 10),
            nhanKhoaBotLine.leadingAnchor.constraint(equalTo: khungKhoaBotLine.leadingAnchor, constant: 12),
            nhanKhoaBotLine.trailingAnchor.constraint(equalTo: khungKhoaBotLine.trailingAnchor, constant: -12),
            nhanKhoaBotLine.bottomAnchor.constraint(equalTo: khungKhoaBotLine.bottomAnchor, constant: -10)
        ])
        ngan.addArrangedSubview(khungKhoaBotLine)

        // 1. KHỐI GỘP GỌN: SIÊU THỊ, KẾT NỐI LINE, MÃ GẮN NHÓM & TƯƠNG TÁC NHÓM (BẤM MỚI MỞ)
        taoKhoiKetNoiThuGon()
        ngan.addArrangedSubview(khungKetNoiNhom)

        // 2. KHỐI CHÍNH: LỊCH GỬI TỰ ĐỘNG (BOT VPS)
        let iconLich = UIImageView(image: UIImage(
            systemName: "clock.badge.checkmark.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        ))
        iconLich.tintColor = BangMauBCTD.xanhChuDao
        iconLich.contentMode = .scaleAspectFit
        iconLich.translatesAutoresizingMaskIntoConstraints = false
        iconLich.widthAnchor.constraint(equalToConstant: 18).isActive = true
        iconLich.heightAnchor.constraint(equalToConstant: 18).isActive = true
        iconLich.setContentHuggingPriority(.required, for: .horizontal)
        iconLich.setContentCompressionResistancePriority(.required, for: .horizontal)

        let tieuDeLich = UILabel()
        tieuDeLich.text = "LỊCH GỬI TỰ ĐỘNG"
        tieuDeLich.font = .systemFont(ofSize: 13, weight: .heavy)
        tieuDeLich.textColor = BangMauBCTD.chuChinh

        let badgeVPS = taoNhanBadge("Bot VPS", nen: BangMauBCTD.nenHeaderPhu, chu: BangMauBCTD.xanhChuDaoDam)
        let hangTieuDeLich = UIStackView(arrangedSubviews: [iconLich, tieuDeLich, UIView(), badgeVPS])
        hangTieuDeLich.axis = .horizontal
        hangTieuDeLich.spacing = 6
        hangTieuDeLich.alignment = .center
        ngan.addArrangedSubview(hangTieuDeLich)

        // Chọn nhóm LINE + Giờ gửi trên cùng 1 hàng gọn gàng
        cauHinhNutChon(nutChonNhom, motDong: true)
        nutChonNhom.setContentHuggingPriority(UILayoutPriority(1), for: .horizontal)
        nutChonNhom.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        chonGio.datePickerMode = .time
        chonGio.locale = Locale(identifier: "vi_VN")
        chonGio.preferredDatePickerStyle = .compact
        chonGio.setContentHuggingPriority(.required, for: .horizontal)
        chonGio.setContentCompressionResistancePriority(.required, for: .horizontal)

        let dongNhomVaGio = UIStackView(arrangedSubviews: [nutChonNhom, chonGio])
        dongNhomVaGio.axis = .horizontal
        dongNhomVaGio.spacing = 8
        dongNhomVaGio.alignment = .center
        ngan.addArrangedSubview(dongNhomVaGio)

        // Hình thức gửi: Ảnh / Văn bản
        chonKieuGui.selectedSegmentIndex = 0
        chonKieuGui.backgroundColor = BangMauBCTD.nenHeaderPhu
        chonKieuGui.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonKieuGui.setTitleTextAttributes([
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(ofSize: 12.5, weight: .bold)
        ], for: .selected)
        chonKieuGui.setTitleTextAttributes([
            .foregroundColor: BangMauBCTD.chuChinh,
            .font: UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        ], for: .normal)
        chonKieuGui.heightAnchor.constraint(equalToConstant: 32).isActive = true
        chonKieuGui.addTarget(self, action: #selector(doiKieuGui), for: .valueChanged)
        ngan.addArrangedSubview(chonKieuGui)

        // Ngày gửi (T2..CN)
        nganThu.axis = .horizontal
        nganThu.spacing = 4
        nganThu.distribution = .fillEqually
        for (index, ten) in ["T2", "T3", "T4", "T5", "T6", "T7", "CN"].enumerated() {
            let nut = taoNutChonThu(ten, tag: index + 1)
            nganThu.addArrangedSubview(nut)
        }
        ngan.addArrangedSubview(nganThu)

        // Nội dung ảnh báo cáo
        nganChonBaoCaoAnh.axis = .vertical
        nganChonBaoCaoAnh.spacing = 5
        nganChonBaoCaoAnh.addArrangedSubview(taoNhanNhomNho("CHỌN BÁO CÁO ẢNH (CHỌN NHIỀU)"))
        nganNoiDung.axis = .vertical
        nganNoiDung.spacing = 5
        for (index, item) in cacNoiDung.enumerated() {
            let nut = taoNutChonBaoCao(item.1, tag: index)
            nganNoiDung.addArrangedSubview(nut)
        }
        nganChonBaoCaoAnh.addArrangedSubview(nganNoiDung)
        ngan.addArrangedSubview(nganChonBaoCaoAnh)

        // Nội dung văn bản hẹn giờ
        nganNhapVanBan.axis = .vertical
        nganNhapVanBan.spacing = 6
        nganNhapVanBan.addArrangedSubview(taoNhanNhomNho("NỘI DUNG TIN NHẮN HẸN GIỜ"))

        chonLoaiVanBan.selectedSegmentIndex = 0
        chonLoaiVanBan.backgroundColor = BangMauBCTD.nenHeaderPhu
        chonLoaiVanBan.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonLoaiVanBan.setTitleTextAttributes([
            .foregroundColor: BangMauBCTD.chuChinh,
            .font: UIFont.systemFont(ofSize: 12, weight: .bold)
        ], for: .normal)
        chonLoaiVanBan.setTitleTextAttributes([
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(ofSize: 12, weight: .heavy)
        ], for: .selected)
        chonLoaiVanBan.heightAnchor.constraint(equalToConstant: 32).isActive = true
        chonLoaiVanBan.addTarget(self, action: #selector(doiLoaiVanBan), for: .valueChanged)
        nganNhapVanBan.addArrangedSubview(chonLoaiVanBan)

        nhanMoTaTongQuan.text = "Tự động tổng hợp và gửi Báo cáo kinh doanh Đầu ca (Doanh thu lũy kế, Top 5 nhóm hàng bán tốt/kém, Top 5 nhân viên bán tốt) theo số liệu mới nhất trong ngày."
        nhanMoTaTongQuan.font = .systemFont(ofSize: 12.5, weight: .medium)
        nhanMoTaTongQuan.textColor = BangMauBCTD.chuPhu
        nhanMoTaTongQuan.numberOfLines = 0
        nhanMoTaTongQuan.lineBreakMode = .byWordWrapping
        nganNhapVanBan.addArrangedSubview(nhanMoTaTongQuan)

        oNoiDungVanBan.font = .systemFont(ofSize: 13.5)
        oNoiDungVanBan.textColor = BangMauBCTD.chuChinh
        oNoiDungVanBan.backgroundColor = BangMauBCTD.nenThePhu
        oNoiDungVanBan.layer.cornerRadius = 10
        oNoiDungVanBan.layer.borderWidth = 1
        oNoiDungVanBan.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oNoiDungVanBan.textContainerInset = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        oNoiDungVanBan.delegate = self
        oNoiDungVanBan.heightAnchor.constraint(equalToConstant: 108).isActive = true

        let thanhBanPhim = UIToolbar(frame: CGRect(x: CGFloat(0), y: CGFloat(0), width: CGFloat(320), height: CGFloat(44)))
        thanhBanPhim.items = [
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            UIBarButtonItem(title: "Xong", style: .done, target: self, action: #selector(anBanPhimVanBan))
        ]
        oNoiDungVanBan.inputAccessoryView = thanhBanPhim

        nhanGoiYVanBan.text = "Nhập nội dung văn bản cần bot gửi tự động vào nhóm LINE…"
        nhanGoiYVanBan.font = .systemFont(ofSize: 13.5)
        nhanGoiYVanBan.textColor = BangMauBCTD.chuMo
        nhanGoiYVanBan.numberOfLines = 0
        nhanGoiYVanBan.lineBreakMode = .byWordWrapping
        nhanGoiYVanBan.isUserInteractionEnabled = false
        nhanGoiYVanBan.translatesAutoresizingMaskIntoConstraints = false
        oNoiDungVanBan.addSubview(nhanGoiYVanBan)
        NSLayoutConstraint.activate([
            nhanGoiYVanBan.topAnchor.constraint(equalTo: oNoiDungVanBan.frameLayoutGuide.topAnchor, constant: 9),
            nhanGoiYVanBan.leadingAnchor.constraint(equalTo: oNoiDungVanBan.frameLayoutGuide.leadingAnchor, constant: 13),
            nhanGoiYVanBan.trailingAnchor.constraint(equalTo: oNoiDungVanBan.frameLayoutGuide.trailingAnchor, constant: -13)
        ])
        nganNhapVanBan.addArrangedSubview(oNoiDungVanBan)

        nhanDemKyTuVanBan.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanDemKyTuVanBan.textColor = BangMauBCTD.chuPhu
        nhanDemKyTuVanBan.textAlignment = .right
        nganNhapVanBan.addArrangedSubview(nhanDemKyTuVanBan)
        ngan.addArrangedSubview(nganNhapVanBan)

        let nutLuuLich = taoNut("Lưu lịch gửi", icon: "checkmark.circle.fill", action: #selector(luuLich))
        nutLuuLichRef = nutLuuLich
        ngan.addArrangedSubview(nutLuuLich)

        nhanTrangThai.font = .systemFont(ofSize: 12, weight: .medium)
        nhanTrangThai.textColor = BangMauBCTD.chuPhu
        nhanTrangThai.numberOfLines = 0
        nhanTrangThai.lineBreakMode = .byWordWrapping
        ngan.addArrangedSubview(nhanTrangThai)

        // 3. DANH SÁCH LỊCH ĐÃ LƯU
        ngan.addArrangedSubview(taoDuongKe())

        let tieuDeDaLuu = UILabel()
        tieuDeDaLuu.text = "LỊCH ĐÃ LƯU"
        tieuDeDaLuu.font = .systemFont(ofSize: 12, weight: .heavy)
        tieuDeDaLuu.textColor = BangMauBCTD.chuPhu

        nhanSoLuongLich.font = .systemFont(ofSize: 11, weight: .bold)
        nhanSoLuongLich.textColor = BangMauBCTD.xanhChuDaoDam
        nhanSoLuongLich.backgroundColor = BangMauBCTD.nenHeaderPhu
        nhanSoLuongLich.layer.cornerRadius = 6
        nhanSoLuongLich.clipsToBounds = true
        nhanSoLuongLich.textAlignment = .center
        nhanSoLuongLich.text = "  0 lịch  "
        nhanSoLuongLich.heightAnchor.constraint(equalToConstant: 22).isActive = true
        nhanSoLuongLich.setContentHuggingPriority(.required, for: .horizontal)

        let hangTieuDeDaLuu = UIStackView(arrangedSubviews: [tieuDeDaLuu, UIView(), nhanSoLuongLich])
        hangTieuDeDaLuu.axis = .horizontal
        hangTieuDeDaLuu.alignment = .center
        ngan.addArrangedSubview(hangTieuDeDaLuu)

        nganLich.axis = .vertical
        nganLich.spacing = 7
        ngan.addArrangedSubview(nganLich)

        capNhatNutLuaChon()
        capNhatGiaoDienKieuGui()
        capNhatTomTatKetNoi()
        capNhatTrangThaiQuyenBotLine()
    }

    private func capNhatTrangThaiQuyenBotLine() {
        let choDung = DichVuDongBo.dungChung.choDungBot
        khungKhoaBotLine.isHidden = choDung
        let alpha: CGFloat = choDung ? 1.0 : 0.45
        [nutNhapMa6SoRef, nutTaoMaRef, nutLuuNhacRef, nutLuuLichRef].forEach { nut in
            nut?.isEnabled = choDung
            nut?.alpha = alpha
        }
        congTacNhacPhanHoi.isEnabled = choDung
    }

    private func taoKhoiKetNoiThuGon() {
        khungKetNoiNhom.backgroundColor = BangMauBCTD.nenThePhu
        khungKetNoiNhom.layer.cornerRadius = 11
        khungKetNoiNhom.layer.borderWidth = 1
        khungKetNoiNhom.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungKetNoiNhom.clipsToBounds = true

        // Thanh tiêu đề bấm để mở / ẩn
        nutDongMoKetNoi.backgroundColor = .clear
        nutDongMoKetNoi.addTarget(self, action: #selector(chuyenTrangThaiKetNoi), for: .touchUpInside)

        let iconKetNoi = UIImageView(image: UIImage(
            systemName: "link.circle.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        ))
        iconKetNoi.tintColor = BangMauBCTD.xanhChuDao
        iconKetNoi.contentMode = .scaleAspectFit
        iconKetNoi.isUserInteractionEnabled = false
        iconKetNoi.translatesAutoresizingMaskIntoConstraints = false
        iconKetNoi.widthAnchor.constraint(equalToConstant: 24).isActive = true
        iconKetNoi.heightAnchor.constraint(equalToConstant: 24).isActive = true
        iconKetNoi.setContentHuggingPriority(.required, for: .horizontal)
        iconKetNoi.setContentCompressionResistancePriority(.required, for: .horizontal)

        let tieuDeKetNoi = UILabel()
        tieuDeKetNoi.text = "Kết nối & Gắn nhóm LINE"
        tieuDeKetNoi.font = .systemFont(ofSize: 13, weight: .bold)
        tieuDeKetNoi.textColor = BangMauBCTD.chuChinh
        tieuDeKetNoi.numberOfLines = 1
        tieuDeKetNoi.lineBreakMode = .byTruncatingTail

        nhanTomTatKetNoi.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanTomTatKetNoi.textColor = BangMauBCTD.chuPhu
        nhanTomTatKetNoi.numberOfLines = 1
        nhanTomTatKetNoi.lineBreakMode = .byTruncatingTail

        let nganChuDau = UIStackView(arrangedSubviews: [tieuDeKetNoi, nhanTomTatKetNoi])
        nganChuDau.axis = .vertical
        nganChuDau.spacing = 2
        nganChuDau.isUserInteractionEnabled = false
        nganChuDau.setContentHuggingPriority(.defaultLow, for: .horizontal)
        nganChuDau.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        nhanNutDongMo.text = "Mở ▾"
        nhanNutDongMo.font = .systemFont(ofSize: 11.5, weight: .bold)
        nhanNutDongMo.textColor = BangMauBCTD.xanhChuDaoDam
        nhanNutDongMo.backgroundColor = BangMauBCTD.nenHeaderPhu
        nhanNutDongMo.textAlignment = .center
        nhanNutDongMo.layer.cornerRadius = 7
        nhanNutDongMo.layer.borderWidth = 1
        nhanNutDongMo.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nhanNutDongMo.clipsToBounds = true
        nhanNutDongMo.isUserInteractionEnabled = false
        nhanNutDongMo.translatesAutoresizingMaskIntoConstraints = false
        nhanNutDongMo.widthAnchor.constraint(greaterThanOrEqualToConstant: 56).isActive = true
        nhanNutDongMo.heightAnchor.constraint(equalToConstant: 26).isActive = true
        nhanNutDongMo.setContentHuggingPriority(.required, for: .horizontal)
        nhanNutDongMo.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hangDauKetNoi = UIStackView(arrangedSubviews: [iconKetNoi, nganChuDau, nhanNutDongMo])
        hangDauKetNoi.axis = .horizontal
        hangDauKetNoi.spacing = 9
        hangDauKetNoi.alignment = .center
        hangDauKetNoi.isUserInteractionEnabled = false
        hangDauKetNoi.translatesAutoresizingMaskIntoConstraints = false
        nutDongMoKetNoi.addSubview(hangDauKetNoi)
        NSLayoutConstraint.activate([
            hangDauKetNoi.topAnchor.constraint(equalTo: nutDongMoKetNoi.topAnchor, constant: 10),
            hangDauKetNoi.leadingAnchor.constraint(equalTo: nutDongMoKetNoi.leadingAnchor, constant: 10),
            hangDauKetNoi.trailingAnchor.constraint(equalTo: nutDongMoKetNoi.trailingAnchor, constant: -10),
            hangDauKetNoi.bottomAnchor.constraint(equalTo: nutDongMoKetNoi.bottomAnchor, constant: -10)
        ])

        // Phần chi tiết ẩn mặc định: Siêu thị + Liên kết LINE + Tạo mã gắn nhóm + Nhắc tag phản hồi
        nganChiTietKetNoi.axis = .vertical
        nganChiTietKetNoi.spacing = 8
        nganChiTietKetNoi.isLayoutMarginsRelativeArrangement = true
        nganChiTietKetNoi.layoutMargins = UIEdgeInsets(top: 0, left: 10, bottom: 10, right: 10)
        nganChiTietKetNoi.isHidden = true

        nganChiTietKetNoi.addArrangedSubview(taoDuongKe())

        // 1.1 Siêu thị đang làm việc (gọn trong 1 hàng)
        nganChiTietKetNoi.addArrangedSubview(taoNhanNhomNho("SIÊU THỊ ĐANG LÀM VIỆC"))
        cauHinhNutChon(nutChonSieuThi, motDong: true)
        nutChonSieuThi.setContentHuggingPriority(.defaultLow, for: .horizontal)
        nutChonSieuThi.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let nutThemST = taoNutIconVuong(
            icon: "plus",
            mauNen: BangMauBCTD.xanhChuDao,
            mauIcon: .white,
            mauVien: BangMauBCTD.xanhChuDao,
            nhanTruyCap: "Thêm siêu thị",
            action: #selector(themSieuThi)
        )
        let nutXoaST = taoNutIconVuong(
            icon: "trash",
            mauNen: BangMauBCTD.doYeuPill,
            mauIcon: BangMauBCTD.doYeuChu,
            mauVien: BangMauBCTD.doYeuVach.withAlphaComponent(0.35),
            nhanTruyCap: "Xóa siêu thị",
            action: #selector(xoaSieuThiDangChon)
        )
        let hangSieuThi = UIStackView(arrangedSubviews: [nutChonSieuThi, nutThemST, nutXoaST])
        hangSieuThi.axis = .horizontal
        hangSieuThi.spacing = 6
        hangSieuThi.alignment = .center
        nganChiTietKetNoi.addArrangedSubview(hangSieuThi)

        // 1.2 Kết nối tài khoản LINE (2 nút ngang trên 1 hàng)
        nganChiTietKetNoi.addArrangedSubview(taoDuongKe())
        nganChiTietKetNoi.addArrangedSubview(taoNhanNhomNho("TÀI KHOẢN LINE"))
        nganChiTietKetNoi.addArrangedSubview(taoNhanPhu("Chat riêng bot gửi /lienket rồi nhập mã 6 số bot trả về."))
        let nutCopyLienKet = taoNutPhu("Chép /lienket", icon: "doc.on.doc", action: #selector(saoChepLenhLienKet))
        let nutNhapMa6So = taoNut("Nhập mã 6 số", icon: "number.square", action: #selector(nhapMaLienKetTaiKhoan), chieuCao: 36)
        nutNhapMa6SoRef = nutNhapMa6So
        let hangLienKetTK = UIStackView(arrangedSubviews: [nutCopyLienKet, nutNhapMa6So])
        hangLienKetTK.axis = .horizontal
        hangLienKetTK.spacing = 6
        hangLienKetTK.distribution = .fillEqually
        nganChiTietKetNoi.addArrangedSubview(hangLienKetTK)

        // 1.3 Tạo mã gắn nhóm LINE
        nganChiTietKetNoi.addArrangedSubview(taoDuongKe())
        nganChiTietKetNoi.addArrangedSubview(taoNhanNhomNho("MÃ GẮN NHÓM LINE"))
        nganChiTietKetNoi.addArrangedSubview(taoNhanPhu("Tạo mã rồi gõ /gannhom MÃ trong nhóm LINE (hạn 10 phút)."))
        let nutTaoMa = taoNut("Tạo mã gắn nhóm", icon: "link.badge.plus", action: #selector(taoMa), chieuCao: 36)
        nutTaoMaRef = nutTaoMa
        nganChiTietKetNoi.addArrangedSubview(nutTaoMa)

        nhanMa.font = .monospacedDigitSystemFont(ofSize: 20, weight: .heavy)
        nhanMa.textAlignment = .center
        nhanMa.textColor = BangMauBCTD.xanhChuDaoDam
        nhanMa.backgroundColor = BangMauBCTD.nenHeaderPhu
        nhanMa.layer.cornerRadius = 9
        nhanMa.layer.borderWidth = 1
        nhanMa.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nhanMa.clipsToBounds = true
        nhanMa.numberOfLines = 0
        nhanMa.isHidden = true
        nganChiTietKetNoi.addArrangedSubview(nhanMa)

        cauHinhNutSaoChep(nutSaoChepLenhGanNhom)
        nutSaoChepLenhGanNhom.addTarget(self, action: #selector(saoChepLenhGanNhom), for: .touchUpInside)
        nutSaoChepLenhGanNhom.isHidden = true
        nganChiTietKetNoi.addArrangedSubview(nutSaoChepLenhGanNhom)

        // 1.4 Tương tác nhóm: Nhắc người được tag chưa phản hồi
        nganChiTietKetNoi.addArrangedSubview(taoDuongKe())
        nhanTieuDeTuongTacNhom.font = .systemFont(ofSize: 10.5, weight: .heavy)
        nhanTieuDeTuongTacNhom.textColor = BangMauBCTD.chuMo
        nhanTieuDeTuongTacNhom.text = "TƯƠNG TÁC NHÓM ĐANG CHỌN"
        nganChiTietKetNoi.addArrangedSubview(nhanTieuDeTuongTacNhom)

        let nhanNhac = UILabel()
        nhanNhac.text = "Nhắc người được tag chưa phản hồi"
        nhanNhac.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nhanNhac.textColor = BangMauBCTD.chuChinh
        nhanNhac.numberOfLines = 0
        congTacNhacPhanHoi.onTintColor = BangMauBCTD.xanhChuDao
        congTacNhacPhanHoi.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
        let dongBatNhac = UIStackView(arrangedSubviews: [nhanNhac, congTacNhacPhanHoi])
        dongBatNhac.axis = .horizontal
        dongBatNhac.alignment = .center
        dongBatNhac.spacing = 8
        nganChiTietKetNoi.addArrangedSubview(dongBatNhac)

        cauHinhNutChon(nutChonThoiGianNhac, motDong: true)
        nutChonThoiGianNhac.setContentHuggingPriority(.defaultLow, for: .horizontal)
        capNhatMenuThoiGianNhac()
        let nutLuuNhac = taoNut("Lưu", icon: "checkmark", action: #selector(luuNhacPhanHoiNhom), chieuCao: 36)
        nutLuuNhacRef = nutLuuNhac
        nutLuuNhac.setContentHuggingPriority(.required, for: .horizontal)
        nutLuuNhac.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutLuuNhac.contentEdgeInsets = UIEdgeInsets(top: 7, left: 12, bottom: 7, right: 12)
        let hangThoiGianNhac = UIStackView(arrangedSubviews: [nutChonThoiGianNhac, nutLuuNhac])
        hangThoiGianNhac.axis = .horizontal
        hangThoiGianNhac.spacing = 6
        hangThoiGianNhac.alignment = .center
        nganChiTietKetNoi.addArrangedSubview(hangThoiGianNhac)

        let nganKhung = UIStackView(arrangedSubviews: [nutDongMoKetNoi, nganChiTietKetNoi])
        nganKhung.axis = .vertical
        nganKhung.spacing = 0
        nganKhung.translatesAutoresizingMaskIntoConstraints = false
        khungKetNoiNhom.addSubview(nganKhung)
        NSLayoutConstraint.activate([
            nganKhung.topAnchor.constraint(equalTo: khungKetNoiNhom.topAnchor),
            nganKhung.leadingAnchor.constraint(equalTo: khungKetNoiNhom.leadingAnchor),
            nganKhung.trailingAnchor.constraint(equalTo: khungKetNoiNhom.trailingAnchor),
            nganKhung.bottomAnchor.constraint(equalTo: khungKetNoiNhom.bottomAnchor)
        ])
    }

    @objc private func chuyenTrangThaiKetNoi() {
        dangMoKetNoiNhom.toggle()
        nhanNutDongMo.text = dangMoKetNoiNhom ? "Ẩn ▴" : "Mở ▾"
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseInOut]) {
            self.nganChiTietKetNoi.isHidden = !self.dangMoKetNoiNhom
            self.khungKetNoiNhom.layer.borderColor = (self.dangMoKetNoiNhom ? BangMauBCTD.vienXanhNhat : BangMauBCTD.vienThe).cgColor
            if let cha = self.timViewControllerCha() {
                cha.view.layoutIfNeeded()
            } else {
                self.superview?.layoutIfNeeded()
            }
        }
    }

    private func capNhatTomTatKetNoi() {
        let maST = DichVuDongBo.dungChung.sieuThiDangChon?.maSieuThi ?? "Chưa chọn ST"
        let soNhom = danhSachNhom.count
        if soNhom == 0 {
            nhanTomTatKetNoi.text = "\(maST) • Chưa gắn nhóm LINE"
            nhanTomTatKetNoi.textColor = BangMauBCTD.vangKhaChu
        } else {
            let tenNhom = danhSachNhom.first(where: { $0.lineGroupId == groupIdDangChon })?.tenNhom
            let nhacText = congTacNhacPhanHoi.isOn ? "Nhắc tag \(tenThoiGianCho(soPhutChoPhanHoi))" : "Nhắc tag: Tắt"
            if let tenNhom, soNhom == 1 {
                nhanTomTatKetNoi.text = "\(maST) • \(tenNhom) • \(nhacText)"
            } else {
                nhanTomTatKetNoi.text = "\(maST) • \(soNhom) nhóm LINE • \(nhacText)"
            }
            nhanTomTatKetNoi.textColor = BangMauBCTD.chuPhu
        }
        if let nhom = danhSachNhom.first(where: { $0.lineGroupId == groupIdDangChon }) {
            nhanTieuDeTuongTacNhom.text = "TƯƠNG TÁC NHÓM · \(nhom.tenNhom.uppercased())"
        } else {
            nhanTieuDeTuongTacNhom.text = "TƯƠNG TÁC NHÓM ĐANG CHỌN"
        }
    }

    func napDuLieu() {
        capNhatTrangThaiQuyenBotLine()
        nhanTrangThai.textColor = BangMauBCTD.chuPhu
        nhanTrangThai.text = "Đang tải cấu hình…"
        let dichVu = DichVuDongBo.dungChung
        if !dichVu.danhSachSieuThi.isEmpty {
            if nutChonSieuThi.menu == nil { capNhatMenuSieuThi() }
            else { capNhatTieuDeSieuThi() }
            napNhomVaLich()
            return
        }
        guard !dangTaiDanhSachSieuThi else { return }
        dangTaiDanhSachSieuThi = true
        DichVuDongBo.dungChung.taiDanhSachSieuThi { [weak self] ketQua in
            guard let self else { return }
            self.dangTaiDanhSachSieuThi = false
            if case .success = ketQua { self.capNhatMenuSieuThi() }
            self.napNhomVaLich()
        }
    }

    private func napNhomVaLich() {
        DichVuDongBo.dungChung.taiCauHinhGuiBaoCao { [weak self] ketQua in
            guard let self else { return }
            switch ketQua {
            case .success(let duLieu):
                self.danhSachNhom = duLieu.0
                self.danhSachLich = duLieu.1
                if !self.danhSachNhom.contains(where: { $0.lineGroupId == self.groupIdDangChon }) {
                    self.groupIdDangChon = self.danhSachNhom.first?.lineGroupId ?? ""
                }
                self.capNhatMenuNhom()
                self.capNhatCauHinhNhacTheoNhom()
                self.veDanhSachLich()
                self.capNhatTomTatKetNoi()
                self.capNhatTrangThaiQuyenBotLine()
                if !DichVuDongBo.dungChung.choDungBot {
                    self.nhanTrangThai.textColor = BangMauBCTD.doYeuChu
                    self.nhanTrangThai.text = "🔒 Tài khoản chưa được Admin cấp quyền dùng Bot LINE."
                } else if self.danhSachNhom.isEmpty {
                    self.nhanTrangThai.textColor = BangMauBCTD.vangKhaChu
                    self.nhanTrangThai.text = "Chưa gắn nhóm LINE. Bấm \"Gắn nhóm, Mã nhóm & Tương tác LINE\" ở trên để thiết lập."
                } else {
                    self.nhanTrangThai.textColor = BangMauBCTD.chuMo
                    self.nhanTrangThai.text = "Ảnh báo cáo được dựng trực tiếp trên VPS từ dữ liệu đã đồng bộ."
                }
            case .failure(let loi):
                self.hienLoi(loi.localizedDescription)
            }
        }
    }

    private func capNhatMenuSieuThi() {
        let dichVu = DichVuDongBo.dungChung
        let actions = dichVu.danhSachSieuThi.map { sieuThi in
            UIAction(
                title: sieuThi.nhanHienThiMenu,
                state: sieuThi.id == dichVu.sieuThiDangChonId ? .on : .off
            ) { [weak self] _ in
                self?.nhanTrangThai.textColor = BangMauBCTD.chuPhu
                self?.nhanTrangThai.text = "Đang chuyển siêu thị…"
                DichVuDongBo.dungChung.chonSieuThi(id: sieuThi.id) { ketQua in
                    switch ketQua {
                    case .success:
                        self?.capNhatMenuSieuThi()
                        self?.napNhomVaLich()
                    case .failure(let loi): self?.hienLoi(loi.localizedDescription)
                    }
                }
            }
        }
        nutChonSieuThi.menu = UIMenu(title: "Chọn siêu thị", children: actions)
        nutChonSieuThi.showsMenuAsPrimaryAction = true
        capNhatTieuDeSieuThi()
    }

    private func capNhatTieuDeSieuThi() {
        let dichVu = DichVuDongBo.dungChung
        let ten = dichVu.sieuThiDangChon?.nhanHienThiMenu ?? "Chưa có siêu thị"
        nutChonSieuThi.setTitle("🏬 \(ten) ▾", for: .normal)
        capNhatTomTatKetNoi()
    }

    @objc private func themSieuThi() {
        guard let vc = timViewControllerCha() else { return }
        let hop = UIAlertController(title: "Thêm siêu thị", message: "Mỗi siêu thị có dữ liệu, ảnh và lịch gửi độc lập.", preferredStyle: .alert)
        hop.addTextField { $0.placeholder = "Mã siêu thị, ví dụ 76"; $0.autocapitalizationType = .allCharacters }
        hop.addTextField { $0.placeholder = "Tên siêu thị" }
        hop.addAction(UIAlertAction(title: "Thêm và chọn", style: .default) { [weak self, weak hop] _ in
            let ma = hop?.textFields?.first?.text ?? ""
            let ten = hop?.textFields?.last?.text ?? ""
            DichVuDongBo.dungChung.themSieuThi(ma: ma, ten: ten) { ketQua in
                switch ketQua {
                case .success:
                    self?.capNhatMenuSieuThi()
                    self?.napDuLieu()
                case .failure(let loi): self?.hienLoi(loi.localizedDescription)
                }
            }
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        vc.present(hop, animated: true)
    }

    @objc private func xoaSieuThiDangChon() {
        guard let vc = timViewControllerCha(), let sieuThi = DichVuDongBo.dungChung.sieuThiDangChon else { return }
        guard DichVuDongBo.dungChung.laSieuThiCuaMinh(sieuThi) else {
            hienLoi("Bạn chỉ có thể xóa siêu thị do chính mình quản lý. Không được xóa siêu thị của tài khoản khác.")
            return
        }
        let hop = UIAlertController(
            title: "Xóa \(sieuThi.tenSieuThi)?",
            message: "Dữ liệu, ảnh và lịch gửi của riêng siêu thị này sẽ bị xóa. Các siêu thị khác vẫn hoạt động.",
            preferredStyle: .alert
        )
        hop.addAction(UIAlertAction(title: "Xóa", style: .destructive) { [weak self] _ in
            DichVuDongBo.dungChung.xoaSieuThi(id: sieuThi.id) { ketQua in
                switch ketQua {
                case .success:
                    self?.capNhatMenuSieuThi()
                    self?.napDuLieu()
                case .failure(let loi): self?.hienLoi(loi.localizedDescription)
                }
            }
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        vc.present(hop, animated: true)
    }

    @objc private func taoMa() {
        DichVuDongBo.dungChung.taoMaGanNhomLine { [weak self] ketQua in
            switch ketQua {
            case .success(let kq):
                guard let self else { return }
                self.lenhGanNhomHienTai = "/gannhom \(kq.0)"
                self.nhanMa.isHidden = false
                self.nhanMa.text = "\nMã: \(kq.0)\nGõ trong nhóm: \(self.lenhGanNhomHienTai)\n"
                self.nutSaoChepLenhGanNhom.setTitle("📋 Sao chép \(self.lenhGanNhomHienTai)", for: .normal)
                self.nutSaoChepLenhGanNhom.isHidden = false
            case .failure(let loi): self?.hienLoi(loi.localizedDescription)
            }
        }
    }

    @objc private func saoChepLenhLienKet() {
        UIPasteboard.general.string = "/lienket"
        nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
        nhanTrangThai.text = "Đã sao chép /lienket. Mở chat riêng với bot LINE và dán lệnh này."
        hienThongBao(tieuDe: "✅ Đã sao chép", noiDung: "Đã sao chép lệnh /lienket. Mở chat riêng với bot LINE và dán lệnh này.")
    }

    @objc private func nhapMaLienKetTaiKhoan() {
        guard let vc = timViewControllerCha() else { return }
        let hop = UIAlertController(
            title: "🔗 Kết nối tài khoản LINE",
            message: "Dán mã 6 số bot gửi sau khi bạn dùng lệnh /lienket:",
            preferredStyle: .alert
        )
        hop.addTextField { tf in
            tf.placeholder = "Mã 6 chữ số"
            tf.keyboardType = .numberPad
            tf.textContentType = .oneTimeCode
        }
        hop.addAction(UIAlertAction(title: "Kết nối", style: .default) { [weak self, weak hop] _ in
            let ma = hop?.textFields?.first?.text ?? ""
            DichVuDongBo.dungChung.lienKetLine(ma: ma) { ketQua in
                switch ketQua {
                case .success(let thongBao):
                    self?.hienThongBao(tieuDe: "✅ Đã kết nối LINE", noiDung: thongBao)
                case .failure(let loi):
                    self?.hienThongBao(tieuDe: "Chưa kết nối được LINE", noiDung: loi.localizedDescription)
                }
            }
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        vc.present(hop, animated: true)
    }

    @objc private func saoChepLenhGanNhom() {
        guard !lenhGanNhomHienTai.isEmpty else { return }
        UIPasteboard.general.string = lenhGanNhomHienTai
        nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
        nhanTrangThai.text = "Đã sao chép \(lenhGanNhomHienTai). Mở đúng nhóm LINE và dán lệnh này."
        hienThongBao(tieuDe: "✅ Đã sao chép", noiDung: "Đã sao chép \(lenhGanNhomHienTai). Mở đúng nhóm LINE và dán lệnh này.")
    }

    private func viewKetThucNhap() {
        oNoiDungVanBan.resignFirstResponder()
    }

    @objc private func doiKieuGui() {
        if chonKieuGui.selectedSegmentIndex != 1 {
            oNoiDungVanBan.resignFirstResponder()
        }
        capNhatGiaoDienKieuGui()
    }

    @objc private func doiLoaiVanBan() {
        if chonLoaiVanBan.selectedSegmentIndex == 1 {
            oNoiDungVanBan.resignFirstResponder()
        }
        capNhatGiaoDienKieuGui()
    }

    private func capNhatGiaoDienKieuGui() {
        let laGuiVanBan = chonKieuGui.selectedSegmentIndex == 1
        let laTongQuanDauCa = laGuiVanBan && chonLoaiVanBan.selectedSegmentIndex == 1
        nganChonBaoCaoAnh.isHidden = laGuiVanBan
        nganNhapVanBan.isHidden = !laGuiVanBan
        oNoiDungVanBan.isHidden = laTongQuanDauCa
        nhanDemKyTuVanBan.isHidden = laTongQuanDauCa
        nhanMoTaTongQuan.isHidden = !laTongQuanDauCa
        capNhatTrangThaiOChinhVanBan()
    }

    private func capNhatTrangThaiOChinhVanBan() {
        let text = oNoiDungVanBan.text ?? ""
        nhanGoiYVanBan.isHidden = !text.isEmpty
        let soKyTu = text.trimmingCharacters(in: .whitespacesAndNewlines).count
        nhanDemKyTuVanBan.text = "\(soKyTu) / \(LichGuiBaoCaoDMX.gioiHanKyTuVanBan) ký tự"
        nhanDemKyTuVanBan.textColor = soKyTu > LichGuiBaoCaoDMX.gioiHanKyTuVanBan ? .systemRed : BangMauBCTD.chuPhu
    }

    @objc private func anBanPhimVanBan() {
        oNoiDungVanBan.resignFirstResponder()
    }

    func textViewDidChange(_ textView: UITextView) {
        guard textView === oNoiDungVanBan else { return }
        capNhatTrangThaiOChinhVanBan()
    }

    @objc private func chonThu(_ sender: UIButton) {
        if cacThuDangChon.contains(sender.tag) { cacThuDangChon.remove(sender.tag) } else { cacThuDangChon.insert(sender.tag) }
        capNhatNutLuaChon()
    }

    @objc private func chonNoiDung(_ sender: UIButton) {
        let ma = cacNoiDung[sender.tag].0
        if noiDungDangChon.contains(ma) { noiDungDangChon.remove(ma) } else { noiDungDangChon.insert(ma) }
        capNhatNutLuaChon()
    }

    @objc private func luuLich() {
        guard !groupIdDangChon.isEmpty else { hienLoi("Hãy mở mục Gắn nhóm LINE ở trên để gắn ít nhất một nhóm trước."); return }
        guard !cacThuDangChon.isEmpty else { hienLoi("Hãy chọn ít nhất một ngày gửi."); return }
        let laGuiVanBan = chonKieuGui.selectedSegmentIndex == 1
        let cacNoiDungGui: [String]
        let kieuGui: String
        if laGuiVanBan {
            if chonLoaiVanBan.selectedSegmentIndex == 1 {
                cacNoiDungGui = [LichGuiBaoCaoDMX.maTongQuanDauCa]
            } else {
                let vanBan = (oNoiDungVanBan.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !vanBan.isEmpty else {
                    hienLoi("Hãy nhập nội dung văn bản cần hẹn giờ gửi.")
                    return
                }
                guard vanBan.count <= LichGuiBaoCaoDMX.gioiHanKyTuVanBan else {
                    hienLoi("Nội dung văn bản tối đa \(LichGuiBaoCaoDMX.gioiHanKyTuVanBan) ký tự.")
                    return
                }
                cacNoiDungGui = [LichGuiBaoCaoDMX.maHoaVanBanTuyChinh(vanBan)]
            }
            kieuGui = "text"
        } else {
            guard !noiDungDangChon.isEmpty else {
                hienLoi("Hãy chọn ít nhất một báo cáo ảnh cần gửi.")
                return
            }
            cacNoiDungGui = Array(noiDungDangChon).sorted()
            kieuGui = "anh"
        }
        viewKetThucNhap()
        let f = DateFormatter(); f.dateFormat = "HH:mm"
        let idTam = "tam-\(UUID().uuidString)"
        let lichTam = LichGuiBaoCaoDMX(
            id: idTam, lineGroupId: groupIdDangChon, gio: f.string(from: chonGio.date),
            cacThu: cacThuDangChon.sorted(), cacNoiDung: cacNoiDungGui,
            kieuGui: kieuGui, dangHoatDong: true
        )
        danhSachLich.append(lichTam)
        danhSachLich.sort { $0.gio < $1.gio }
        veDanhSachLich()
        nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
        nhanTrangThai.text = "Đã thêm lịch. Đang đồng bộ nền…"

        DichVuDongBo.dungChung.luuLichGuiBaoCao(groupId: groupIdDangChon, gio: f.string(from: chonGio.date), cacThu: cacThuDangChon.sorted(), cacNoiDung: cacNoiDungGui, kieuGui: kieuGui) { [weak self] kq in
            guard let self else { return }
            switch kq {
            case .success(let lichDaLuu):
                if let i = self.danhSachLich.firstIndex(where: { $0.id == idTam }) { self.danhSachLich[i] = lichDaLuu }
                self.danhSachLich.sort { $0.gio < $1.gio }
                self.veDanhSachLich()
                if laGuiVanBan {
                    self.oNoiDungVanBan.text = ""
                    self.capNhatTrangThaiOChinhVanBan()
                }
                self.nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
                self.nhanTrangThai.text = "✅ Đã đồng bộ lịch gửi."
            case .failure(let loi):
                self.danhSachLich.removeAll { $0.id == idTam }
                self.veDanhSachLich()
                self.hienLoi(loi.localizedDescription)
            }
        }
    }

    @objc private func xoaLich(_ sender: UIButton) {
        guard danhSachLich.indices.contains(sender.tag) else { return }
        let viTri = sender.tag
        let lichDaXoa = danhSachLich.remove(at: viTri)
        veDanhSachLich()
        nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
        nhanTrangThai.text = "Đã xóa lịch. Đang đồng bộ nền…"
        let id = lichDaXoa.id
        DichVuDongBo.dungChung.xoaLichGuiBaoCao(id: id) { [weak self] kq in
            guard let self else { return }
            if case .failure(let loi) = kq {
                self.danhSachLich.insert(lichDaXoa, at: min(viTri, self.danhSachLich.count))
                self.veDanhSachLich()
                self.hienLoi(loi.localizedDescription)
            } else {
                self.nhanTrangThai.text = "✅ Đã đồng bộ việc xóa lịch."
            }
        }
    }

    private func capNhatMenuNhom() {
        let actions = danhSachNhom.map { nhom in
            UIAction(title: nhom.tenNhom, state: nhom.lineGroupId == groupIdDangChon ? .on : .off) { [weak self] _ in
                self?.groupIdDangChon = nhom.lineGroupId
                self?.capNhatMenuNhom()
                self?.capNhatCauHinhNhacTheoNhom()
                self?.capNhatTomTatKetNoi()
            }
        }
        nutChonNhom.menu = UIMenu(title: "Nhóm nhận báo cáo", children: actions)
        nutChonNhom.showsMenuAsPrimaryAction = true
        let ten = danhSachNhom.first(where: { $0.lineGroupId == groupIdDangChon })?.tenNhom ?? "Chưa có nhóm LINE"
        nutChonNhom.setTitle("👥 \(ten) ▾", for: .normal)
    }

    private func capNhatCauHinhNhacTheoNhom() {
        guard let nhom = danhSachNhom.first(where: { $0.lineGroupId == groupIdDangChon }) else {
            congTacNhacPhanHoi.isOn = false
            soPhutChoPhanHoi = 30
            capNhatMenuThoiGianNhac()
            capNhatTomTatKetNoi()
            return
        }
        congTacNhacPhanHoi.isOn = nhom.batNhacPhanHoi ?? false
        soPhutChoPhanHoi = nhom.soPhutCho ?? 30
        capNhatMenuThoiGianNhac()
        capNhatTomTatKetNoi()
    }

    private func capNhatMenuThoiGianNhac() {
        let cacMoc = [1, 5, 10, 15, 30, 45, 60, 90, 120]
        let actions = cacMoc.map { phut in
            UIAction(title: tenThoiGianCho(phut),
                     state: phut == soPhutChoPhanHoi ? .on : .off) { [weak self] _ in
                self?.soPhutChoPhanHoi = phut
                self?.capNhatMenuThoiGianNhac()
            }
        }
        nutChonThoiGianNhac.menu = UIMenu(title: "Thời gian chờ phản hồi", children: actions)
        nutChonThoiGianNhac.showsMenuAsPrimaryAction = true
        nutChonThoiGianNhac.setTitle("⏱ Chờ: \(tenThoiGianCho(soPhutChoPhanHoi)) ▾", for: .normal)
    }

    private func tenThoiGianCho(_ phut: Int) -> String {
        guard phut >= 60 else { return "\(phut) phút" }
        let phutLe = phut % 60
        return phutLe == 0 ? "\(phut / 60) giờ" : "\(phut / 60) giờ \(phutLe) phút"
    }

    @objc private func luuNhacPhanHoiNhom() {
        guard !groupIdDangChon.isEmpty else { hienLoi("Hãy chọn một nhóm LINE trước."); return }
        let groupId = groupIdDangChon
        let bat = congTacNhacPhanHoi.isOn
        let phut = soPhutChoPhanHoi
        nhanTrangThai.textColor = BangMauBCTD.chuPhu
        nhanTrangThai.text = "Đang lưu nhắc phản hồi…"
        DichVuDongBo.dungChung.luuNhacPhanHoiNhom(groupId: groupId, bat: bat, soPhutCho: phut) { [weak self] ketQua in
            guard let self else { return }
            switch ketQua {
            case .success:
                if let index = self.danhSachNhom.firstIndex(where: { $0.lineGroupId == groupId }) {
                    self.danhSachNhom[index].batNhacPhanHoi = bat
                    self.danhSachNhom[index].soPhutCho = phut
                }
                self.capNhatTomTatKetNoi()
                self.nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
                self.nhanTrangThai.text = bat
                    ? "✅ Đã bật nhắc phản hồi sau \(self.tenThoiGianCho(phut)) cho nhóm này."
                    : "✅ Đã tắt nhắc phản hồi cho nhóm này."
            case .failure(let loi): self.hienLoi(loi.localizedDescription)
            }
        }
    }

    private func veDanhSachLich() {
        nganLich.arrangedSubviews.forEach { nganLich.removeArrangedSubview($0); $0.removeFromSuperview() }
        nhanSoLuongLich.text = "  \(danhSachLich.count) lịch  "
        if danhSachLich.isEmpty {
            let nhanTrong = taoNhanPhu("Chưa có lịch gửi tự động nào.")
            nhanTrong.textAlignment = .center
            nganLich.addArrangedSubview(nhanTrong)
            return
        }
        let tenThu = [1: "T2", 2: "T3", 3: "T4", 4: "T5", 5: "T6", 6: "T7", 7: "CN"]
        for (index, lich) in danhSachLich.enumerated() {
            let tenNhom = danhSachNhom.first(where: { $0.lineGroupId == lich.lineGroupId })?.tenNhom ?? "Nhóm LINE"
            let noiDung: String
            if lich.laTongQuanDauCa {
                noiDung = "📊 Tổng quan (Đầu ca)"
            } else if let vanBanTuyChinh = lich.noiDungVanBanTuyChinh {
                noiDung = "💬 \(vanBanTuyChinh)"
            } else {
                let tenCacBaoCao = lich.cacNoiDung.compactMap { ma in cacNoiDung.first(where: { $0.0 == ma })?.1 }
                noiDung = tenCacBaoCao.isEmpty ? lich.cacNoiDung.joined(separator: ", ") : tenCacBaoCao.joined(separator: " • ")
            }
            let hinhThuc = lich.kieuGui == "text" ? "Văn bản" : "Ảnh"
            let chuThu = lich.cacThu.count == 7 ? "Hằng ngày" : lich.cacThu.compactMap { tenThu[$0] }.joined(separator: ", ")

            let lbGio = UILabel()
            lbGio.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
            lbGio.textColor = BangMauBCTD.xanhChuDaoDam
            lbGio.text = "⏰ \(String(lich.gio.prefix(5)))"
            lbGio.setContentHuggingPriority(.required, for: .horizontal)

            let lbMeta = UILabel()
            lbMeta.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbMeta.textColor = BangMauBCTD.chuPhu
            lbMeta.text = "• \(chuThu) • \(hinhThuc)"
            lbMeta.numberOfLines = 1
            lbMeta.lineBreakMode = .byTruncatingTail

            let hangTop = UIStackView(arrangedSubviews: [lbGio, lbMeta])
            hangTop.axis = .horizontal
            hangTop.spacing = 6
            hangTop.alignment = .center

            let lbNhom = UILabel()
            lbNhom.font = .systemFont(ofSize: 12.5, weight: .bold)
            lbNhom.textColor = BangMauBCTD.chuChinh
            lbNhom.text = tenNhom
            lbNhom.numberOfLines = 1
            lbNhom.lineBreakMode = .byTruncatingTail

            let lbNoiDung = UILabel()
            lbNoiDung.font = .systemFont(ofSize: 11.5, weight: .regular)
            lbNoiDung.textColor = BangMauBCTD.chuPhu
            lbNoiDung.text = noiDung
            lbNoiDung.numberOfLines = 0
            lbNoiDung.lineBreakMode = .byWordWrapping

            let cotChu = UIStackView(arrangedSubviews: [hangTop, lbNhom, lbNoiDung])
            cotChu.axis = .vertical
            cotChu.spacing = 3

            let xoa = UIButton(type: .system)
            xoa.setImage(UIImage(systemName: "trash", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)), for: .normal)
            xoa.tintColor = BangMauBCTD.doYeuChu
            xoa.backgroundColor = BangMauBCTD.doYeuPill
            xoa.layer.cornerRadius = 8
            xoa.tag = index
            xoa.addTarget(self, action: #selector(xoaLich(_:)), for: .touchUpInside)
            xoa.translatesAutoresizingMaskIntoConstraints = false
            xoa.widthAnchor.constraint(equalToConstant: 34).isActive = true
            xoa.heightAnchor.constraint(equalToConstant: 34).isActive = true

            let dong = UIStackView(arrangedSubviews: [cotChu, xoa])
            dong.axis = .horizontal
            dong.alignment = .center
            dong.spacing = 8
            dong.isLayoutMarginsRelativeArrangement = true
            dong.layoutMargins = UIEdgeInsets(top: 9, left: 10, bottom: 9, right: 9)
            dong.backgroundColor = BangMauBCTD.nenThePhu
            dong.layer.cornerRadius = 10
            dong.layer.borderWidth = 1
            dong.layer.borderColor = BangMauBCTD.vienThe.cgColor
            nganLich.addArrangedSubview(dong)
        }
    }

    private func capNhatNutLuaChon() {
        for case let nut as UIButton in nganThu.arrangedSubviews {
            datTrangThaiThu(nut, chon: cacThuDangChon.contains(nut.tag))
        }
        for case let nut as UIButton in nganNoiDung.arrangedSubviews {
            datTrangThaiBaoCao(nut, chon: noiDungDangChon.contains(cacNoiDung[nut.tag].0))
        }
    }

    private func datTrangThaiThu(_ nut: UIButton, chon: Bool) {
        nut.backgroundColor = chon ? BangMauBCTD.xanhChuDao : BangMauBCTD.nenThePhu
        nut.setTitleColor(chon ? .white : BangMauBCTD.chuChinh, for: .normal)
        nut.layer.borderColor = (chon ? BangMauBCTD.xanhChuDao : BangMauBCTD.vienDam).cgColor
    }

    private func datTrangThaiBaoCao(_ nut: UIButton, chon: Bool) {
        let cfg = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .semibold)
        nut.setImage(UIImage(systemName: chon ? "checkmark.circle.fill" : "circle", withConfiguration: cfg), for: .normal)
        nut.tintColor = chon ? BangMauBCTD.xanhChuDao : BangMauBCTD.chuMo
        nut.backgroundColor = chon ? BangMauBCTD.nenHeaderPhu : BangMauBCTD.nenThePhu
        nut.setTitleColor(chon ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuChinh, for: .normal)
        nut.layer.borderColor = (chon ? BangMauBCTD.xanhChuDao.withAlphaComponent(0.55) : BangMauBCTD.vienThe).cgColor
    }

    // MARK: - Helpers

    private func taoNhanNhomNho(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 10.5, weight: .heavy)
        l.textColor = BangMauBCTD.chuMo
        return l
    }

    private func taoNhanPhu(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 11.5, weight: .regular)
        l.textColor = BangMauBCTD.chuPhu
        l.numberOfLines = 0
        l.lineBreakMode = .byWordWrapping
        return l
    }

    private func taoNhanBadge(_ text: String, nen: UIColor, chu: UIColor) -> UILabel {
        let l = UILabel()
        l.text = "  \(text)  "
        l.font = .systemFont(ofSize: 10.5, weight: .bold)
        l.textColor = chu
        l.backgroundColor = nen
        l.layer.cornerRadius = 6
        l.clipsToBounds = true
        l.heightAnchor.constraint(equalToConstant: 22).isActive = true
        l.setContentHuggingPriority(.required, for: .horizontal)
        return l
    }

    private func taoNut(_ text: String, icon: String? = nil, action: Selector, chieuCao: CGFloat = 40) -> UIButton {
        let b = UIButton(type: .system)
        if let icon {
            let cfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
            b.setImage(UIImage(systemName: icon, withConfiguration: cfg), for: .normal)
            b.setTitle(" \(text)", for: .normal)
        } else {
            b.setTitle(text, for: .normal)
        }
        b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        b.titleLabel?.numberOfLines = 1
        b.titleLabel?.lineBreakMode = .byTruncatingTail
        b.tintColor = .white
        b.setTitleColor(.white, for: .normal)
        b.backgroundColor = BangMauBCTD.xanhChuDao
        b.layer.cornerRadius = 9
        b.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        b.heightAnchor.constraint(greaterThanOrEqualToConstant: chieuCao).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func taoNutPhu(_ text: String, icon: String? = nil, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        if let icon {
            let cfg = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .bold)
            b.setImage(UIImage(systemName: icon, withConfiguration: cfg), for: .normal)
            b.setTitle(" \(text)", for: .normal)
        } else {
            b.setTitle(text, for: .normal)
        }
        b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        b.titleLabel?.numberOfLines = 1
        b.titleLabel?.lineBreakMode = .byTruncatingTail
        b.tintColor = BangMauBCTD.xanhChuDaoDam
        b.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        b.backgroundColor = BangMauBCTD.nenThe
        b.layer.cornerRadius = 9
        b.layer.borderWidth = 1
        b.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        b.heightAnchor.constraint(greaterThanOrEqualToConstant: 36).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func taoNutIconVuong(icon: String, mauNen: UIColor, mauIcon: UIColor, mauVien: UIColor, nhanTruyCap: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        let cfg = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .bold)
        b.setImage(UIImage(systemName: icon, withConfiguration: cfg), for: .normal)
        b.tintColor = mauIcon
        b.backgroundColor = mauNen
        b.layer.cornerRadius = 9
        b.layer.borderWidth = 1
        b.layer.borderColor = mauVien.cgColor
        b.accessibilityLabel = nhanTruyCap
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: 36).isActive = true
        b.heightAnchor.constraint(equalToConstant: 36).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func cauHinhNutSaoChep(_ b: UIButton) {
        b.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        b.titleLabel?.numberOfLines = 1
        b.titleLabel?.lineBreakMode = .byTruncatingTail
        b.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        b.backgroundColor = BangMauBCTD.nenHeaderPhu
        b.layer.cornerRadius = 9
        b.layer.borderWidth = 1
        b.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 9, left: 10, bottom: 9, right: 10)
    }

    private func taoNutChonThu(_ text: String, tag: Int) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(text, for: .normal)
        b.tag = tag
        b.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        b.layer.cornerRadius = 7.5
        b.layer.borderWidth = 1
        b.heightAnchor.constraint(equalToConstant: 30).isActive = true
        b.addTarget(self, action: #selector(chonThu(_:)), for: .touchUpInside)
        return b
    }

    private func taoNutChonBaoCao(_ text: String, tag: Int) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle("  \(text)", for: .normal)
        b.tag = tag
        b.contentHorizontalAlignment = .left
        b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        b.titleLabel?.numberOfLines = 1
        b.titleLabel?.lineBreakMode = .byTruncatingTail
        b.layer.cornerRadius = 8.5
        b.layer.borderWidth = 1
        b.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        b.heightAnchor.constraint(greaterThanOrEqualToConstant: 34).isActive = true
        b.addTarget(self, action: #selector(chonNoiDung(_:)), for: .touchUpInside)
        return b
    }

    private func cauHinhNutChon(_ b: UIButton, motDong: Bool = false) {
        b.contentHorizontalAlignment = .left
        b.backgroundColor = BangMauBCTD.nenThe
        b.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        b.titleLabel?.numberOfLines = motDong ? 1 : 0
        b.titleLabel?.lineBreakMode = motDong ? .byTruncatingTail : .byWordWrapping
        b.layer.cornerRadius = 9
        b.layer.borderWidth = 1
        b.layer.borderColor = BangMauBCTD.vienDam.cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        b.heightAnchor.constraint(greaterThanOrEqualToConstant: 36).isActive = true
    }

    private func taoDuongKe() -> UIView {
        let v = UIView()
        v.backgroundColor = BangMauBCTD.vienThe
        v.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return v
    }

    private func hienThongBao(tieuDe: String, noiDung: String) {
        guard let vc = timViewControllerCha() else { return }
        let tb = UIAlertController(title: tieuDe, message: noiDung, preferredStyle: .alert)
        tb.addAction(UIAlertAction(title: "Đóng", style: .default))
        vc.present(tb, animated: true)
    }

    private func hienLoi(_ text: String) {
        nhanTrangThai.text = "⚠️ \(text)"
        nhanTrangThai.textColor = .systemRed
    }
}
