import UIKit

// MARK: - Bảng Xếp Hạng Doanh Thu Event Nhân Viên

final class BangEventNhanVienView: UIView, UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate {
    private let thanhDieuKhien = UIView()
    private let nutLichSuEvent = UIButton(type: .system)
    private let nutTaoEvent = UIButton(type: .system)
    private let nutGuiThongBaoPush = UIButton(type: .system)
    private let nutSuaEvent = UIButton(type: .system)

    private let khungThongTinEvent = UIView()
    private let nhanTenEvent = UILabel()
    private let nhanKhoangNgay = UILabel()
    private let nhanChiSoTarget = UILabel()
    private let nhanChiSoTongDT = UILabel()
    private let nhanChiSoDatTarget = UILabel()

    private let nganDauTrang = UIStackView()

    private let cuonNgang = UIScrollView()
    private let bang = UITableView(frame: .zero, style: .plain)
    private let khungTrong = UIView()
    private let nhanTrong = UILabel()
    private let nutTaoEventTrong = UIButton(type: .system)

    private var rangBuocRongBang: NSLayoutConstraint?
    private weak var khungTenHeaderCoDinh: UIView?
    private let tagCotTenCoDinh = 88421

    private var eventDangXem: DotEventNhanVien?
    private var cacNgayEvent: [NgayTrongEventNV] = []
    private var danhSach: [DongXepHangEventNhanVien] = []
    private var tongDoanhThuSieuThi: Double = 0
    private var tongTargetSieuThi: Double = 0
    private var soNgayConLai: Int = 0

    var khiThayDoiEvent: (() -> Void)?

    private var chieuRongCot: [CGFloat] {
        // [Hạng, Nhân viên, Target, Tổng DT Event, % HT Target, Cần chạy/ngày, Ngày có số 1, ...]
        var cot: [CGFloat] = [42, 150, 74, 84, 72, 78]
        for _ in cacNgayEvent {
            cot.append(64)
        }
        return cot
    }

    private var tongChieuRongBang: CGFloat {
        max(chieuRongCot.reduce(0, +), bounds.width - 16)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        thietLapGiaoDien()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        thietLapGiaoDien()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let rongMoi = tongChieuRongBang
        if let rg = rangBuocRongBang, abs(rg.constant - rongMoi) > 0.5 {
            rg.constant = rongMoi
        }
    }

    private func thietLapGiaoDien() {
        backgroundColor = .clear

        // 1. Thanh điều khiển trên cùng: [🕒 Lịch sử ▾] [+ Tạo Event] [🔔] [⚙️]
        thanhDieuKhien.translatesAutoresizingMaskIntoConstraints = false

        let cfgHist = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
        nutLichSuEvent.setImage(UIImage(systemName: "clock.arrow.circlepath", withConfiguration: cfgHist), for: .normal)
        nutLichSuEvent.setTitle(" Lịch sử Event", for: .normal)
        nutLichSuEvent.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutLichSuEvent.titleLabel?.lineBreakMode = .byTruncatingTail
        nutLichSuEvent.contentHorizontalAlignment = .left
        nutLichSuEvent.backgroundColor = BangMauBCTD.nenThe
        nutLichSuEvent.tintColor = BangMauBCTD.xanhChuDao
        nutLichSuEvent.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutLichSuEvent.layer.cornerRadius = 8
        nutLichSuEvent.layer.borderWidth = 1
        nutLichSuEvent.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutLichSuEvent.contentEdgeInsets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9)
        nutLichSuEvent.addTarget(self, action: #selector(bamMoLichSu), for: .touchUpInside)

        let cfgPlus = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        nutTaoEvent.setImage(UIImage(systemName: "plus.circle.fill", withConfiguration: cfgPlus), for: .normal)
        nutTaoEvent.setTitle(" Tạo Event", for: .normal)
        nutTaoEvent.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutTaoEvent.backgroundColor = BangMauBCTD.xanhChuDao
        nutTaoEvent.tintColor = .white
        nutTaoEvent.setTitleColor(.white, for: .normal)
        nutTaoEvent.layer.cornerRadius = 8
        nutTaoEvent.contentEdgeInsets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9)
        nutTaoEvent.setContentHuggingPriority(.required, for: .horizontal)
        nutTaoEvent.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutTaoEvent.addTarget(self, action: #selector(bamTaoEventMoi), for: .touchUpInside)

        let cfgBell = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .bold)
        nutGuiThongBaoPush.setImage(UIImage(systemName: "bell.badge.fill", withConfiguration: cfgBell), for: .normal)
        nutGuiThongBaoPush.setTitle(nil, for: .normal)
        nutGuiThongBaoPush.accessibilityLabel = "Gửi thông báo Push tiến độ Event"
        nutGuiThongBaoPush.backgroundColor = BangMauBCTD.vangKhaPill
        nutGuiThongBaoPush.tintColor = BangMauBCTD.vangKhaChu
        nutGuiThongBaoPush.layer.cornerRadius = 8
        nutGuiThongBaoPush.layer.borderWidth = 1
        nutGuiThongBaoPush.layer.borderColor = BangMauBCTD.vangKhaVach.withAlphaComponent(0.45).cgColor
        nutGuiThongBaoPush.translatesAutoresizingMaskIntoConstraints = false
        nutGuiThongBaoPush.widthAnchor.constraint(equalToConstant: 32).isActive = true
        nutGuiThongBaoPush.addTarget(self, action: #selector(bamGuiThongBaoPush), for: .touchUpInside)

        let cfgEdit = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        nutSuaEvent.setImage(UIImage(systemName: "slider.horizontal.3", withConfiguration: cfgEdit), for: .normal)
        nutSuaEvent.setTitle(nil, for: .normal)
        nutSuaEvent.accessibilityLabel = "Sửa cấu hình Event đang xem"
        nutSuaEvent.backgroundColor = BangMauBCTD.nenThePhu
        nutSuaEvent.tintColor = BangMauBCTD.xanhChuDao
        nutSuaEvent.layer.cornerRadius = 8
        nutSuaEvent.layer.borderWidth = 1
        nutSuaEvent.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutSuaEvent.translatesAutoresizingMaskIntoConstraints = false
        nutSuaEvent.widthAnchor.constraint(equalToConstant: 32).isActive = true
        nutSuaEvent.addTarget(self, action: #selector(bamSuaEventDangXem), for: .touchUpInside)

        let hangTren = UIStackView(arrangedSubviews: [nutLichSuEvent, nutTaoEvent, nutGuiThongBaoPush, nutSuaEvent])
        hangTren.axis = .horizontal
        hangTren.spacing = 6
        hangTren.alignment = .fill
        hangTren.translatesAutoresizingMaskIntoConstraints = false
        thanhDieuKhien.addSubview(hangTren)
        NSLayoutConstraint.activate([
            hangTren.topAnchor.constraint(equalTo: thanhDieuKhien.topAnchor),
            hangTren.leadingAnchor.constraint(equalTo: thanhDieuKhien.leadingAnchor),
            hangTren.trailingAnchor.constraint(equalTo: thanhDieuKhien.trailingAnchor),
            hangTren.bottomAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor)
        ])

        // 2. Thẻ tóm tắt Event đang xem
        khungThongTinEvent.backgroundColor = BangMauBCTD.nenThePhu
        khungThongTinEvent.layer.cornerRadius = 10
        khungThongTinEvent.layer.borderWidth = 1
        khungThongTinEvent.layer.borderColor = BangMauBCTD.vienThe.cgColor

        nhanTenEvent.font = .systemFont(ofSize: 13, weight: .heavy)
        nhanTenEvent.textColor = BangMauBCTD.chuChinh
        nhanTenEvent.numberOfLines = 1

        nhanKhoangNgay.font = .monospacedDigitSystemFont(ofSize: 10.8, weight: .semibold)
        nhanKhoangNgay.textColor = BangMauBCTD.xanhChuDaoDam
        nhanKhoangNgay.backgroundColor = BangMauBCTD.tagNen
        nhanKhoangNgay.layer.cornerRadius = 6
        nhanKhoangNgay.clipsToBounds = true
        nhanKhoangNgay.textAlignment = .center
        nhanKhoangNgay.setContentHuggingPriority(.required, for: .horizontal)
        nhanKhoangNgay.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hangTieuDeCard = UIStackView(arrangedSubviews: [nhanTenEvent, nhanKhoangNgay])
        hangTieuDeCard.axis = .horizontal
        hangTieuDeCard.spacing = 8
        hangTieuDeCard.alignment = .center

        for lb in [nhanChiSoTarget, nhanChiSoTongDT, nhanChiSoDatTarget] {
            lb.font = .monospacedDigitSystemFont(ofSize: 11, weight: .bold)
            lb.textAlignment = .center
            lb.layer.cornerRadius = 7
            lb.clipsToBounds = true
            lb.numberOfLines = 1
            lb.adjustsFontSizeToFitWidth = true
            lb.minimumScaleFactor = 0.78
        }
        nhanChiSoTarget.backgroundColor = BangMauBCTD.nenThe
        nhanChiSoTarget.textColor = BangMauBCTD.chuChinh
        nhanChiSoTongDT.backgroundColor = BangMauBCTD.xanhDatPill
        nhanChiSoTongDT.textColor = BangMauBCTD.xanhDatChu
        nhanChiSoDatTarget.backgroundColor = BangMauBCTD.vangKhaPill
        nhanChiSoDatTarget.textColor = BangMauBCTD.vangKhaChu

        let hangKPI = UIStackView(arrangedSubviews: [nhanChiSoTarget, nhanChiSoTongDT, nhanChiSoDatTarget])
        hangKPI.axis = .horizontal
        hangKPI.spacing = 6
        hangKPI.distribution = .fillEqually
        hangKPI.heightAnchor.constraint(equalToConstant: 24).isActive = true

        let nganCard = UIStackView(arrangedSubviews: [hangTieuDeCard, hangKPI])
        nganCard.axis = .vertical
        nganCard.spacing = 6
        nganCard.translatesAutoresizingMaskIntoConstraints = false
        khungThongTinEvent.addSubview(nganCard)
        NSLayoutConstraint.activate([
            nganCard.topAnchor.constraint(equalTo: khungThongTinEvent.topAnchor, constant: 7),
            nganCard.leadingAnchor.constraint(equalTo: khungThongTinEvent.leadingAnchor, constant: 9),
            nganCard.trailingAnchor.constraint(equalTo: khungThongTinEvent.trailingAnchor, constant: -9),
            nganCard.bottomAnchor.constraint(equalTo: khungThongTinEvent.bottomAnchor, constant: -7)
        ])

        nganDauTrang.axis = .vertical
        nganDauTrang.spacing = 6
        nganDauTrang.addArrangedSubview(thanhDieuKhien)
        nganDauTrang.addArrangedSubview(khungThongTinEvent)

        // 3. Bảng xếp hạng ngang + dọc
        cuonNgang.showsHorizontalScrollIndicator = true
        cuonNgang.bounces = false
        cuonNgang.delegate = self
        cuonNgang.layer.cornerRadius = 10
        cuonNgang.layer.borderWidth = 1
        cuonNgang.layer.borderColor = BangMauBCTD.vienThe.cgColor
        cuonNgang.clipsToBounds = true
        cuonNgang.backgroundColor = BangMauBCTD.nenThe

        bang.dataSource = self
        bang.delegate = self
        bang.separatorStyle = .singleLine
        bang.separatorInset = .zero
        bang.backgroundColor = BangMauBCTD.nenThe
        bang.showsVerticalScrollIndicator = true
        if #available(iOS 15.0, *) {
            bang.sectionHeaderTopPadding = 0
        }
        bang.translatesAutoresizingMaskIntoConstraints = false
        cuonNgang.addSubview(bang)

        // 4. Khung trống khi chưa tạo Event
        khungTrong.backgroundColor = BangMauBCTD.nenThe
        khungTrong.layer.cornerRadius = 12
        khungTrong.layer.borderWidth = 1
        khungTrong.layer.borderColor = BangMauBCTD.vienThe.cgColor

        nhanTrong.text = "🏆 Chưa có đợt Event nào\n\nBấm nút bên dưới để tạo Event mới, chọn khoảng ngày diễn ra và nhập target doanh thu cho nhân viên. Hệ thống sẽ tự động tổng hợp doanh thu Realtime theo từng ngày có số và xếp hạng."
        nhanTrong.font = .systemFont(ofSize: 13.5, weight: .medium)
        nhanTrong.textColor = BangMauBCTD.chuPhu
        nhanTrong.textAlignment = .center
        nhanTrong.numberOfLines = 0

        nutTaoEventTrong.setImage(UIImage(systemName: "plus.circle.fill"), for: .normal)
        nutTaoEventTrong.setTitle(" Tạo Event đầu tiên", for: .normal)
        nutTaoEventTrong.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutTaoEventTrong.backgroundColor = BangMauBCTD.xanhChuDao
        nutTaoEventTrong.tintColor = .white
        nutTaoEventTrong.setTitleColor(.white, for: .normal)
        nutTaoEventTrong.layer.cornerRadius = 10
        nutTaoEventTrong.contentEdgeInsets = UIEdgeInsets(top: 10, left: 18, bottom: 10, right: 18)
        nutTaoEventTrong.addTarget(self, action: #selector(bamTaoEventMoi), for: .touchUpInside)

        let nganTrong = UIStackView(arrangedSubviews: [nhanTrong, nutTaoEventTrong])
        nganTrong.axis = .vertical
        nganTrong.spacing = 14
        nganTrong.alignment = .center
        nganTrong.translatesAutoresizingMaskIntoConstraints = false
        khungTrong.addSubview(nganTrong)

        [nganDauTrang, cuonNgang, khungTrong].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }

        NSLayoutConstraint.activate([
            nganDauTrang.topAnchor.constraint(equalTo: topAnchor),
            nganDauTrang.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            nganDauTrang.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            thanhDieuKhien.heightAnchor.constraint(equalToConstant: 30),

            cuonNgang.topAnchor.constraint(equalTo: nganDauTrang.bottomAnchor, constant: 6),
            cuonNgang.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            cuonNgang.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            cuonNgang.bottomAnchor.constraint(equalTo: bottomAnchor),

            bang.topAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.topAnchor),
            bang.bottomAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.bottomAnchor),
            bang.leadingAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.leadingAnchor),
            bang.trailingAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.trailingAnchor),
            bang.heightAnchor.constraint(equalTo: cuonNgang.frameLayoutGuide.heightAnchor),

            khungTrong.topAnchor.constraint(equalTo: nganDauTrang.bottomAnchor, constant: 6),
            khungTrong.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            khungTrong.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            khungTrong.bottomAnchor.constraint(equalTo: bottomAnchor),

            nganTrong.centerYAnchor.constraint(equalTo: khungTrong.centerYAnchor),
            nganTrong.leadingAnchor.constraint(equalTo: khungTrong.leadingAnchor, constant: 24),
            nganTrong.trailingAnchor.constraint(equalTo: khungTrong.trailingAnchor, constant: -24)
        ])

        let rgRong = bang.widthAnchor.constraint(equalToConstant: tongChieuRongBang)
        rgRong.isActive = true
        rangBuocRongBang = rgRong
    }

    // MARK: - Cập nhật dữ liệu

    func capNhat() {
        let kho = KhoDuLieu.dungChung
        let dsEvent = kho.danhSachEventNhanVien()
        let ev = kho.eventNhanVienDangChon()
        eventDangXem = ev

        let soLichSu = dsEvent.count
        nutSuaEvent.isHidden = (ev == nil)
        nutGuiThongBaoPush.isHidden = (ev == nil)

        guard let ev else {
            cacNgayEvent = []
            danhSach = []
            tongDoanhThuSieuThi = 0
            tongTargetSieuThi = 0
            soNgayConLai = 0
            nutLichSuEvent.setTitle(" Lịch sử Event", for: .normal)
            khungThongTinEvent.isHidden = true
            cuonNgang.isHidden = true
            khungTrong.isHidden = false
            bang.reloadData()
            return
        }

        let kq = kho.tongHopXepHangEvent(ev)
        cacNgayEvent = kq.cacNgay
        danhSach = kq.danhSach
        tongDoanhThuSieuThi = kq.tongDoanhThuSieuThi
        tongTargetSieuThi = kq.tongTargetSieuThi
        soNgayConLai = kq.soNgayConLai

        nutLichSuEvent.setTitle(soLichSu > 1 ? " Lịch sử (\(soLichSu)) ▾" : " Lịch sử Event ▾", for: .normal)
        khungThongTinEvent.isHidden = false
        cuonNgang.isHidden = false
        khungTrong.isHidden = true

        nhanTenEvent.text = "🏆 \(ev.tenEvent)"
        let trangThaiNgay = (soNgayConLai > 0) ? "Còn \(soNgayConLai) ngày" : "Đã kết thúc"
        nhanKhoangNgay.text = "  \(ev.chuoiKhoangNgay) • \(trangThaiNgay)  "

        if tongTargetSieuThi > 0.0001 {
            nhanChiSoTarget.text = "Target: \(tongTargetSieuThi.chuoiSoGonVN) tr"
            let soDat = danhSach.filter { $0.targetEvent > 0.0001 && $0.phanTramHT >= 100.0 }.count
            nhanChiSoDatTarget.text = "Đạt: \(soDat)/\(danhSach.count) NV"
        } else {
            nhanChiSoTarget.text = "Target: Chưa đặt"
            let coSo = danhSach.filter { abs($0.tongDoanhThu) > 0.0001 }.count
            nhanChiSoDatTarget.text = "Có số: \(coSo)/\(danhSach.count) NV"
        }
        nhanChiSoTongDT.text = "Tổng DT: \(tongDoanhThuSieuThi.chuoiSoLieu) tr"

        rangBuocRongBang?.constant = tongChieuRongBang
        bang.reloadData()
        capNhatViTriCotTenCoDinh()
    }

    // MARK: - Xuất ảnh Bảng xếp hạng Event

    func taoAnhBaoCaoEvent(
        event: DotEventNhanVien? = nil,
        thongTinDonVi: String = "",
        capNhatLuc: String = ""
    ) -> UIImage? {
        guard let ev = event ?? eventDangXem ?? KhoDuLieu.dungChung.eventNhanVienDangChon() else {
            return nil
        }

        let kq = KhoDuLieu.dungChung.tongHopXepHangEvent(ev)
        let cacNgay = kq.cacNgay
        let ds = kq.danhSach
        let tongST = kq.tongDoanhThuSieuThi
        let tongTG = kq.tongTargetSieuThi
        let ngayCon = kq.soNgayConLai

        // Cột: [Hạng, Nhân viên, Target, Tổng DT Event, % HT Target, Cần chạy/ngày, Ngày có số 1..N]
        var cacRong: [CGFloat] = [44, 172, 76, 90, 74, 82]
        for _ in cacNgay {
            cacRong.append(66)
        }
        let rongBang = max(620, cacRong.reduce(0, +))
        let le: CGFloat = 18
        let rongAnh = rongBang + le * 2

        let caoHeaderBanner: CGFloat = 68
        let caoKPI: CGFloat = 34
        let caoHeaderBang: CGFloat = 40
        let caoDong: CGFloat = 44
        let caoDongTong: CGFloat = 38
        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let caoFooter: CGFloat = tenDonViChan.isEmpty ? 0 : 28
        let caoTong = le + caoHeaderBanner + 10 + caoKPI + 10 + caoHeaderBang + CGFloat(ds.count) * caoDong + caoDongTong + caoFooter + le

        let nenSang = UIColor(red: 0.965, green: 0.973, blue: 0.988, alpha: 1.0)
        let mauHeaderDam = UIColor(red: 0.055, green: 0.145, blue: 0.325, alpha: 1.0)
        let mauVang = UIColor(red: 0.98, green: 0.78, blue: 0.12, alpha: 1.0)
        let mauChuChinh = UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1.0)
        let mauChuPhu = UIColor(red: 0.36, green: 0.42, blue: 0.52, alpha: 1.0)
        let mauVien = UIColor(red: 0.84, green: 0.87, blue: 0.92, alpha: 1.0)
        let mauXanhDat = UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1.0)
        let mauCamKha = UIColor(red: 0.72, green: 0.36, blue: 0.04, alpha: 1.0)
        let mauDoYeu = UIColor(red: 0.78, green: 0.14, blue: 0.14, alpha: 1.0)

        let khungAnh = UIView(frame: CGRect(x: 0, y: 0, width: rongAnh, height: caoTong))
        khungAnh.backgroundColor = nenSang

        var y: CGFloat = le

        // 1. Banner tiêu đề
        let banner = UIView(frame: CGRect(x: le, y: y, width: rongBang, height: caoHeaderBanner))
        banner.backgroundColor = mauHeaderDam
        banner.layer.cornerRadius = 12
        banner.clipsToBounds = true
        khungAnh.addSubview(banner)

        let vachVang = UIView(frame: CGRect(x: 0, y: caoHeaderBanner - 3.5, width: rongBang, height: 3.5))
        vachVang.backgroundColor = mauVang
        banner.addSubview(vachVang)

        let lbTieuDe = UILabel(frame: CGRect(x: 16, y: 10, width: rongBang - 32, height: 26))
        lbTieuDe.text = "🏆 BẢNG XẾP HẠNG DOANH THU EVENT: \(ev.tenEvent.uppercased())"
        lbTieuDe.font = .systemFont(ofSize: 16, weight: .heavy)
        lbTieuDe.textColor = mauVang
        lbTieuDe.adjustsFontSizeToFitWidth = true
        lbTieuDe.minimumScaleFactor = 0.75
        banner.addSubview(lbTieuDe)

        let trangThaiNgay = (ngayCon > 0) ? "Còn \(ngayCon) ngày" : "Đã kết thúc"
        var phanPhu: [String] = ["📅 \(ev.chuoiKhoangNgay) (\(cacNgay.count)/\(ev.soNgay) ngày có số • \(trangThaiNgay))"]
        if !thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            phanPhu.append(thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if !capNhatLuc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            phanPhu.append("Cập nhật: \(capNhatLuc)")
        }
        let lbPhu = UILabel(frame: CGRect(x: 16, y: 38, width: rongBang - 32, height: 20))
        lbPhu.text = phanPhu.joined(separator: "  •  ")
        lbPhu.font = .systemFont(ofSize: 12, weight: .semibold)
        lbPhu.textColor = UIColor.white.withAlphaComponent(0.92)
        lbPhu.adjustsFontSizeToFitWidth = true
        lbPhu.minimumScaleFactor = 0.78
        banner.addSubview(lbPhu)

        y += caoHeaderBanner + 10

        // 2. Hàng 3 KPI tóm tắt
        let kpiTexts: [(String, UIColor, UIColor)] = [
            (
                tongTG > 0.0001
                    ? "Target Tổng: \(tongTG.chuoiSoGonVN) tr QĐ"
                    : "Target Tổng: Chưa đặt",
                .white,
                mauChuChinh
            ),
            (
                "Tổng DT Event: \(tongST.chuoiSoLieu) tr QĐ",
                UIColor(red: 0.88, green: 0.97, blue: 0.91, alpha: 1.0),
                mauXanhDat
            ),
            (
                tongTG > 0.0001
                    ? "Đạt Target: \(ds.filter { $0.targetEvent > 0.0001 && $0.phanTramHT >= 100.0 }.count)/\(ds.count) NV"
                    : "NV có số: \(ds.filter { abs($0.tongDoanhThu) > 0.0001 }.count)/\(ds.count) NV",
                UIColor(red: 1.0, green: 0.95, blue: 0.84, alpha: 1.0),
                mauCamKha
            )
        ]
        let kcKPI: CGFloat = 10
        let rongMoiKPI = (rongBang - kcKPI * 2) / 3.0
        for (idx, item) in kpiTexts.enumerated() {
            let lb = UILabel(frame: CGRect(
                x: le + CGFloat(idx) * (rongMoiKPI + kcKPI),
                y: y,
                width: rongMoiKPI,
                height: caoKPI
            ))
            lb.text = item.0
            lb.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            lb.textAlignment = .center
            lb.backgroundColor = item.1
            lb.textColor = item.2
            lb.layer.cornerRadius = 8
            lb.layer.borderWidth = 1
            lb.layer.borderColor = mauVien.cgColor
            lb.clipsToBounds = true
            lb.adjustsFontSizeToFitWidth = true
            lb.minimumScaleFactor = 0.78
            khungAnh.addSubview(lb)
        }

        y += caoKPI + 10

        // 3. Khung bảng bo góc
        let caoBangTong = caoHeaderBang + CGFloat(ds.count) * caoDong + caoDongTong
        let khungBang = UIView(frame: CGRect(x: le, y: y, width: rongBang, height: caoBangTong))
        khungBang.backgroundColor = .white
        khungBang.layer.cornerRadius = 10
        khungBang.layer.borderWidth = 1
        khungBang.layer.borderColor = mauVien.cgColor
        khungBang.clipsToBounds = true
        khungAnh.addSubview(khungBang)

        // Header bảng
        let headerView = UIView(frame: CGRect(x: 0, y: 0, width: rongBang, height: caoHeaderBang))
        headerView.backgroundColor = mauHeaderDam
        khungBang.addSubview(headerView)

        var tieuDeCot: [String] = ["HẠNG", "NHÂN VIÊN", "TARGET", "TỔNG DT\nEVENT", "% HT\nTARGET", "CẦN CHẠY\n/ NGÀY"]
        for ng in cacNgay {
            tieuDeCot.append("\(ng.thuNgan)\n\(ng.nhanNgan)")
        }

        var xCol: CGFloat = 0
        for (i, td) in tieuDeCot.enumerated() {
            let w = cacRong[i]
            let lb = UILabel(frame: CGRect(x: xCol + 4, y: 2, width: w - 8, height: caoHeaderBang - 5))
            lb.text = td
            lb.font = .systemFont(ofSize: 10, weight: .bold)
            lb.textColor = (i >= 2 && i <= 5) ? mauVang : .white
            lb.numberOfLines = 2
            lb.textAlignment = (i == 1) ? .left : ((i == 2 || i == 3 || i == 5) ? .right : .center)
            lb.adjustsFontSizeToFitWidth = true
            lb.minimumScaleFactor = 0.78
            headerView.addSubview(lb)

            if i < tieuDeCot.count - 1 {
                let vach = UIView(frame: CGRect(x: xCol + w - 0.5, y: 0, width: 0.5, height: caoHeaderBang))
                vach.backgroundColor = UIColor.white.withAlphaComponent(0.18)
                headerView.addSubview(vach)
            }
            xCol += w
        }
        let vachDuoiHeader = UIView(frame: CGRect(x: 0, y: caoHeaderBang - 2.5, width: rongBang, height: 2.5))
        vachDuoiHeader.backgroundColor = mauVang
        headerView.addSubview(vachDuoiHeader)

        // Các dòng nhân viên
        let tongNV = ds.count
        let (soTop, soBottom) = KhoDuLieu.soLuongTopBottom(tongNV: tongNV)
        var yDong: CGFloat = caoHeaderBang
        for (idx, row) in ds.enumerated() {
            let hang = idx + 1
            let laTop3 = soTop > 0 && hang <= soTop && abs(row.tongDoanhThu) > 0.0001
            let viTriTuCuoi = tongNV - 1 - idx
            let laBottom3 = (!laTop3) && (soBottom > 0) && (viTriTuCuoi < soBottom) && (tongST > 0.0001)

            let dongView = UIView(frame: CGRect(x: 0, y: yDong, width: rongBang, height: caoDong))
            if laTop3 {
                switch hang {
                case 1: dongView.backgroundColor = UIColor(red: 0.988, green: 0.976, blue: 0.808, alpha: 1.0)
                case 2: dongView.backgroundColor = UIColor(red: 0.945, green: 0.973, blue: 0.965, alpha: 1.0)
                default: dongView.backgroundColor = UIColor(red: 0.988, green: 0.937, blue: 0.863, alpha: 1.0)
                }
            } else if laBottom3 {
                switch viTriTuCuoi {
                case 2: dongView.backgroundColor = UIColor(red: 0.992, green: 0.953, blue: 0.949, alpha: 1.0)
                case 1: dongView.backgroundColor = UIColor(red: 0.980, green: 0.902, blue: 0.906, alpha: 1.0)
                default: dongView.backgroundColor = UIColor(red: 0.976, green: 0.827, blue: 0.824, alpha: 1.0)
                }
            } else {
                dongView.backgroundColor = (idx % 2 == 1) ? UIColor(red: 0.976, green: 0.982, blue: 0.992, alpha: 1.0) : .white
            }
            khungBang.addSubview(dongView)

            let vachTrai = UIView(frame: CGRect(x: 0, y: 0, width: 3.5, height: caoDong))
            if laTop3 {
                switch hang {
                case 1: vachTrai.backgroundColor = UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1.0)
                case 2: vachTrai.backgroundColor = UIColor(red: 0.06, green: 0.72, blue: 0.51, alpha: 1.0)
                default: vachTrai.backgroundColor = UIColor(red: 0.92, green: 0.35, blue: 0.05, alpha: 1.0)
                }
            } else if laBottom3 {
                vachTrai.backgroundColor = UIColor(red: 0.86, green: 0.20, blue: 0.20, alpha: 1.0)
            } else {
                vachTrai.backgroundColor = UIColor(red: 0.31, green: 0.27, blue: 0.90, alpha: 0.38)
            }
            dongView.addSubview(vachTrai)

            var x: CGFloat = 0
            for i in 0..<cacRong.count {
                let w = cacRong[i]
                let rect = CGRect(x: x, y: 0, width: w, height: caoDong)

                switch i {
                case 0:
                    let lb = UILabel(frame: rect)
                    lb.text = KhoDuLieu.huyChuongHang(hang, gioiHanTop: soTop)
                    lb.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
                    lb.textColor = mauChuChinh
                    lb.textAlignment = .center
                    dongView.addSubview(lb)

                case 1:
                    let lbTen = UILabel(frame: CGRect(x: x + 8, y: 5, width: w - 12, height: 18))
                    lbTen.text = row.nhanVien.hoTen
                    lbTen.font = .systemFont(ofSize: 12.2, weight: .bold)
                    lbTen.textColor = mauChuChinh
                    lbTen.lineBreakMode = .byTruncatingTail
                    dongView.addSubview(lbTen)

                    let lbMa = UILabel(frame: CGRect(x: x + 8, y: 24, width: w - 12, height: 14))
                    lbMa.text = "id: \(row.nhanVien.maNV) • \(row.soNgayCoSo)/\(cacNgay.count) ngày"
                    lbMa.font = .systemFont(ofSize: 10.2, weight: .medium)
                    lbMa.textColor = mauChuPhu
                    dongView.addSubview(lbMa)

                case 2: // TARGET
                    let lb = UILabel(frame: rect.insetBy(dx: 5, dy: 2))
                    lb.text = row.targetEvent > 0.0001 ? row.targetEvent.chuoiSoGonVN : "–"
                    lb.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
                    lb.textColor = row.targetEvent > 0.0001 ? mauHeaderDam : mauChuPhu
                    lb.textAlignment = .right
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.78
                    dongView.addSubview(lb)

                case 3: // TỔNG DT EVENT
                    let lb = UILabel(frame: rect.insetBy(dx: 6, dy: 2))
                    lb.text = abs(row.tongDoanhThu) > 0.0001 ? row.tongDoanhThu.chuoiSoLieu : "0"
                    lb.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .heavy)
                    lb.textColor = row.tongDoanhThu < 0 ? .systemRed : (abs(row.tongDoanhThu) > 0.0001 ? mauXanhDat : mauChuPhu)
                    lb.textAlignment = .right
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.78
                    dongView.addSubview(lb)

                case 4: // % HT TARGET
                    if row.targetEvent > 0.0001 {
                        let pt = row.phanTramHT
                        let pill = UILabel(frame: rect.insetBy(dx: 5, dy: 9))
                        pill.text = String(format: "%.1f%%", pt)
                        pill.font = .monospacedDigitSystemFont(ofSize: 11, weight: .heavy)
                        pill.textAlignment = .center
                        pill.layer.cornerRadius = 6
                        pill.clipsToBounds = true
                        if pt >= 100.0 {
                            pill.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.16)
                            pill.textColor = mauXanhDat
                        } else if pt >= 80.0 {
                            pill.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.16)
                            pill.textColor = mauCamKha
                        } else {
                            pill.backgroundColor = UIColor.systemRed.withAlphaComponent(0.14)
                            pill.textColor = mauDoYeu
                        }
                        dongView.addSubview(pill)
                    } else {
                        let lb = UILabel(frame: rect)
                        lb.text = "--"
                        lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
                        lb.textColor = mauChuPhu
                        lb.textAlignment = .center
                        dongView.addSubview(lb)
                    }

                case 5: // CẦN CHẠY / NGÀY
                    let lb = UILabel(frame: rect.insetBy(dx: 5, dy: 2))
                    if row.targetEvent <= 0.0001 {
                        lb.text = "–"
                        lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                        lb.textColor = mauChuPhu
                        lb.textAlignment = .center
                    } else if row.conThieu <= 0.0001 {
                        lb.text = "Đạt ✓"
                        lb.font = .systemFont(ofSize: 11.5, weight: .heavy)
                        lb.textColor = mauXanhDat
                        lb.textAlignment = .center
                    } else if row.soNgayConLai == 0 {
                        lb.text = "-\(row.conThieu.chuoiSoLieu)"
                        lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
                        lb.textColor = mauDoYeu
                        lb.textAlignment = .right
                    } else {
                        lb.text = "\(row.canChayMoiNgay.chuoiSoLieu)/ng"
                        lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
                        lb.textColor = (row.phanTramHT >= 80.0) ? mauCamKha : mauDoYeu
                        lb.textAlignment = .right
                    }
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.76
                    dongView.addSubview(lb)

                default: // Các ngày có số
                    let idxNgay = i - 6
                    let lb = UILabel(frame: rect.insetBy(dx: 5, dy: 2))
                    if idxNgay >= 0 && idxNgay < cacNgay.count {
                        let val = row.doanhThuTheoNgay[cacNgay[idxNgay].khoaNgay] ?? 0
                        if abs(val) > 0.0001 {
                            lb.text = val.chuoiSoLieu
                            lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
                            lb.textColor = val < 0 ? .systemRed : mauChuChinh
                        } else {
                            lb.text = "–"
                            lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                            lb.textColor = UIColor(red: 0.68, green: 0.72, blue: 0.78, alpha: 1.0)
                        }
                    }
                    lb.textAlignment = .right
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.78
                    dongView.addSubview(lb)
                }

                if i < cacRong.count - 1 {
                    let vach = UIView(frame: CGRect(x: x + w - 0.5, y: 0, width: 0.5, height: caoDong))
                    vach.backgroundColor = mauVien.withAlphaComponent(0.7)
                    dongView.addSubview(vach)
                }
                x += w
            }

            let vachNgang = UIView(frame: CGRect(x: 0, y: caoDong - 0.5, width: rongBang, height: 0.5))
            vachNgang.backgroundColor = mauVien
            dongView.addSubview(vachNgang)
            yDong += caoDong
        }

        // Dòng TỔNG CỘNG cuối bảng
        let dongTong = UIView(frame: CGRect(x: 0, y: yDong, width: rongBang, height: caoDongTong))
        dongTong.backgroundColor = UIColor(red: 0.91, green: 0.94, blue: 0.99, alpha: 1.0)
        khungBang.addSubview(dongTong)

        var xTong: CGFloat = 0
        for i in 0..<cacRong.count {
            let w = cacRong[i]
            let rect = CGRect(x: xTong, y: 0, width: w, height: caoDongTong)
            if i == 1 {
                let lb = UILabel(frame: rect.insetBy(dx: 8, dy: 2))
                lb.text = "TỔNG SIÊU THỊ (\(ds.count) NV)"
                lb.font = .systemFont(ofSize: 11.5, weight: .heavy)
                lb.textColor = mauHeaderDam
                dongTong.addSubview(lb)
            } else if i == 2 {
                let lb = UILabel(frame: rect.insetBy(dx: 5, dy: 2))
                lb.text = tongTG > 0.0001 ? tongTG.chuoiSoGonVN : "–"
                lb.font = .monospacedDigitSystemFont(ofSize: 12, weight: .heavy)
                lb.textColor = mauHeaderDam
                lb.textAlignment = .right
                dongTong.addSubview(lb)
            } else if i == 3 {
                let lb = UILabel(frame: rect.insetBy(dx: 6, dy: 2))
                lb.text = tongST.chuoiSoLieu
                lb.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .heavy)
                lb.textColor = mauXanhDat
                lb.textAlignment = .right
                dongTong.addSubview(lb)
            } else if i == 4 {
                let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                lb.text = tongTG > 0.0001 ? String(format: "%.1f%%", (tongST / tongTG) * 100.0) : "--"
                lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
                lb.textColor = mauHeaderDam
                lb.textAlignment = .center
                dongTong.addSubview(lb)
            } else if i == 5 {
                let lb = UILabel(frame: rect.insetBy(dx: 5, dy: 2))
                let conThieuST = max(0, tongTG - tongST)
                if tongTG <= 0.0001 {
                    lb.text = "–"
                    lb.textAlignment = .center
                    lb.textColor = mauChuPhu
                } else if conThieuST <= 0.0001 {
                    lb.text = "Đạt ✓"
                    lb.textAlignment = .center
                    lb.textColor = mauXanhDat
                } else if ngayCon == 0 {
                    lb.text = "-\(conThieuST.chuoiSoLieu)"
                    lb.textAlignment = .right
                    lb.textColor = mauDoYeu
                } else {
                    lb.text = "\((conThieuST / Double(ngayCon)).chuoiSoLieu)/ng"
                    lb.textAlignment = .right
                    lb.textColor = mauCamKha
                }
                lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
                lb.adjustsFontSizeToFitWidth = true
                lb.minimumScaleFactor = 0.76
                dongTong.addSubview(lb)
            } else if i >= 6 {
                let idxNgay = i - 6
                let tongNgay = ds.reduce(0.0) { $0 + ($1.doanhThuTheoNgay[cacNgay[idxNgay].khoaNgay] ?? 0) }
                let lb = UILabel(frame: rect.insetBy(dx: 5, dy: 2))
                lb.text = abs(tongNgay) > 0.0001 ? tongNgay.chuoiSoLieu : "–"
                lb.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
                lb.textColor = abs(tongNgay) > 0.0001 ? mauHeaderDam : mauChuPhu
                lb.textAlignment = .right
                lb.adjustsFontSizeToFitWidth = true
                lb.minimumScaleFactor = 0.78
                dongTong.addSubview(lb)
            }
            if i < cacRong.count - 1 {
                let vach = UIView(frame: CGRect(x: xTong + w - 0.5, y: 0, width: 0.5, height: caoDongTong))
                vach.backgroundColor = mauVien
                dongTong.addSubview(vach)
            }
            xTong += w
        }

        if caoFooter > 0 {
            let lbFooter = UILabel(frame: CGRect(x: le, y: khungBang.frame.maxY + 8, width: rongBang, height: 20))
            lbFooter.text = tenDonViChan.uppercased()
            lbFooter.font = .systemFont(ofSize: 13, weight: .heavy)
            lbFooter.textColor = mauHeaderDam
            lbFooter.textAlignment = .center
            khungAnh.addSubview(lbFooter)
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: khungAnh.bounds.size, format: format)
        return renderer.image { ctx in
            khungAnh.layer.render(in: ctx.cgContext)
        }
    }

    // MARK: - Hành động

    @objc private func bamTaoEventMoi() {
        guard let vc = timViewControllerCha() else { return }
        let form = ManHinhCauHinhEventNV(eventSua: nil)
        form.khiDaLuu = { [weak self] in
            self?.capNhat()
            self?.khiThayDoiEvent?()
        }
        let nav = UINavigationController(rootViewController: form)
        nav.modalPresentationStyle = .pageSheet
        vc.present(nav, animated: true)
    }

    @objc private func bamSuaEventDangXem() {
        guard let vc = timViewControllerCha(), let ev = eventDangXem else { return }
        let form = ManHinhCauHinhEventNV(eventSua: ev)
        form.khiDaLuu = { [weak self] in
            self?.capNhat()
            self?.khiThayDoiEvent?()
        }
        let nav = UINavigationController(rootViewController: form)
        nav.modalPresentationStyle = .pageSheet
        vc.present(nav, animated: true)
    }

    @objc private func bamMoLichSu() {
        guard let vc = timViewControllerCha() else { return }
        let lichSu = ManHinhLichSuEventNV()
        lichSu.khiThayDoi = { [weak self] in
            self?.capNhat()
            self?.khiThayDoiEvent?()
        }
        let nav = UINavigationController(rootViewController: lichSu)
        nav.modalPresentationStyle = .pageSheet
        vc.present(nav, animated: true)
    }

    @objc private func bamGuiThongBaoPush() {
        guard let vc = timViewControllerCha(), let ev = eventDangXem else { return }
        let pushVC = ManHinhGuiThongBaoEventNV(
            event: ev,
            danhSach: danhSach,
            tongDT: tongDoanhThuSieuThi,
            tongTarget: tongTargetSieuThi,
            soNgayConLai: soNgayConLai
        )
        let nav = UINavigationController(rootViewController: pushVC)
        nav.modalPresentationStyle = .pageSheet
        vc.present(nav, animated: true)
    }

    // MARK: - Cố định cột Nhân viên khi trượt ngang

    private func capNhatViTriCotTenCoDinh() {
        let cot0Rong = chieuRongCot.first ?? 42
        let offsetX = max(0, cuonNgang.contentOffset.x - cot0Rong)
        if let headerSticky = khungTenHeaderCoDinh {
            headerSticky.frame.origin.x = cot0Rong + offsetX
        }
        for cell in bang.visibleCells {
            if let vSticky = cell.contentView.viewWithTag(tagCotTenCoDinh) {
                vSticky.frame.origin.x = cot0Rong + offsetX
            }
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView === cuonNgang {
            capNhatViTriCotTenCoDinh()
        }
    }

    // MARK: - UITableViewDataSource & Delegate

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        danhSach.count
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        38
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        48
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let caoHeader: CGFloat = 38
        let cacRong = chieuRongCot
        let rongBang = tongChieuRongBang
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongBang, height: caoHeader))
        khung.backgroundColor = BangMauBCTD.nenHeaderBang

        var tieuDe: [String] = ["HẠNG", "NHÂN VIÊN", "TARGET", "TỔNG DT\nEVENT", "% HT\nTARGET", "CẦN CHẠY\n/ NGÀY"]
        for ng in cacNgayEvent {
            tieuDe.append("\(ng.thuNgan)\n\(ng.nhanNgan)")
        }

        var vCotTenSticky: UIView?
        var xHienTai: CGFloat = 0

        for (i, chu) in tieuDe.enumerated() {
            let w = cacRong[i]
            if i == 1 {
                let hopTen = UIView(frame: CGRect(x: xHienTai, y: 0, width: w, height: caoHeader))
                hopTen.backgroundColor = BangMauBCTD.nenHeaderBang

                let lb = UILabel(frame: CGRect(x: 8, y: 2, width: w - 12, height: caoHeader - 5))
                lb.text = chu
                lb.font = .systemFont(ofSize: 9.5, weight: .bold)
                lb.textColor = .white
                lb.textAlignment = .left
                lb.numberOfLines = 2
                hopTen.addSubview(lb)

                let vachPhai = UIView(frame: CGRect(x: w - 0.5, y: 0, width: 0.5, height: caoHeader))
                vachPhai.backgroundColor = UIColor.white.withAlphaComponent(0.18)
                hopTen.addSubview(vachPhai)

                let vachDuoiTen = UIView(frame: CGRect(x: 0, y: caoHeader - 2.5, width: w, height: 2.5))
                vachDuoiTen.backgroundColor = BangMauBCTD.vangChuDao
                hopTen.addSubview(vachDuoiTen)

                vCotTenSticky = hopTen
                khung.addSubview(hopTen)
            } else {
                let lb = UILabel(frame: CGRect(x: xHienTai + 3, y: 2, width: w - 6, height: caoHeader - 5))
                lb.text = chu
                lb.font = .systemFont(ofSize: 9.5, weight: .bold)
                lb.textColor = (i >= 2 && i <= 5) ? BangMauBCTD.vangChuDao : .white
                lb.numberOfLines = 2
                lb.textAlignment = (i == 0 || i == 4 || i >= 6) ? .center : .right
                lb.adjustsFontSizeToFitWidth = true
                lb.minimumScaleFactor = 0.78
                khung.addSubview(lb)

                if i < tieuDe.count - 1 {
                    let vach = UIView(frame: CGRect(x: xHienTai + w, y: 0, width: 0.5, height: caoHeader))
                    vach.backgroundColor = UIColor.white.withAlphaComponent(0.14)
                    khung.addSubview(vach)
                }
            }
            xHienTai += w
        }

        let vachDuoi = UIView(frame: CGRect(x: 0, y: caoHeader - 2.5, width: rongBang, height: 2.5))
        vachDuoi.backgroundColor = BangMauBCTD.vangChuDao
        khung.addSubview(vachDuoi)

        if let vSticky = vCotTenSticky {
            khung.bringSubviewToFront(vSticky)
            khungTenHeaderCoDinh = vSticky
            let cot0Rong = cacRong.first ?? 42
            vSticky.frame.origin.x = cot0Rong + max(0, cuonNgang.contentOffset.x - cot0Rong)
        }
        return khung
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ma = "DongEventNV"
        let cell = tableView.dequeueReusableCell(withIdentifier: ma) ?? UITableViewCell(style: .default, reuseIdentifier: ma)
        cell.selectionStyle = .none
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        let row = danhSach[indexPath.row]
        let caoDong: CGFloat = 48
        let hang = indexPath.row + 1
        let tongNV = danhSach.count
        let (soTop, soBottom) = KhoDuLieu.soLuongTopBottom(tongNV: tongNV)
        let laTop3 = soTop > 0 && hang <= soTop && abs(row.tongDoanhThu) > 0.0001
        let viTriTuCuoi = tongNV - 1 - indexPath.row
        let laBottom3 = (!laTop3) && (soBottom > 0) && (viTriTuCuoi < soBottom) && (tongDoanhThuSieuThi > 0.0001)
        let cacRong = chieuRongCot
        let rongBang = tongChieuRongBang

        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongBang, height: caoDong))
        let laToiNeon = BangMauBCTD.laToiNeon
        let mauNenDong: UIColor
        if laTop3 {
            if laToiNeon {
                switch hang {
                case 1: mauNenDong = UIColor(red: 0.22, green: 0.19, blue: 0.11, alpha: 1.0)
                case 2: mauNenDong = UIColor(red: 0.08, green: 0.19, blue: 0.18, alpha: 1.0)
                default: mauNenDong = UIColor(red: 0.22, green: 0.15, blue: 0.11, alpha: 1.0)
                }
            } else {
                switch hang {
                case 1: mauNenDong = UIColor(red: 0.988, green: 0.976, blue: 0.808, alpha: 1.0)
                case 2: mauNenDong = UIColor(red: 0.945, green: 0.973, blue: 0.965, alpha: 1.0)
                default: mauNenDong = UIColor(red: 0.988, green: 0.937, blue: 0.863, alpha: 1.0)
                }
            }
        } else if laBottom3 {
            if laToiNeon {
                switch viTriTuCuoi {
                case 2: mauNenDong = UIColor(red: 0.18, green: 0.10, blue: 0.15, alpha: 1.0)
                case 1: mauNenDong = UIColor(red: 0.23, green: 0.10, blue: 0.14, alpha: 1.0)
                default: mauNenDong = UIColor(red: 0.29, green: 0.10, blue: 0.13, alpha: 1.0)
                }
            } else {
                switch viTriTuCuoi {
                case 2: mauNenDong = UIColor(red: 0.992, green: 0.953, blue: 0.949, alpha: 1.0)
                case 1: mauNenDong = UIColor(red: 0.980, green: 0.902, blue: 0.906, alpha: 1.0)
                default: mauNenDong = UIColor(red: 0.976, green: 0.827, blue: 0.824, alpha: 1.0)
                }
            }
        } else {
            mauNenDong = (indexPath.row % 2 == 1) ? BangMauBCTD.nenThePhu : BangMauBCTD.nenThe
        }
        khung.backgroundColor = mauNenDong
        cell.contentView.addSubview(khung)

        let vachTrai = UIView(frame: CGRect(x: 0, y: 0, width: 3.5, height: caoDong))
        if laTop3 {
            switch hang {
            case 1: vachTrai.backgroundColor = UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1.0)
            case 2: vachTrai.backgroundColor = UIColor(red: 0.06, green: 0.72, blue: 0.51, alpha: 1.0)
            default: vachTrai.backgroundColor = UIColor(red: 0.92, green: 0.35, blue: 0.05, alpha: 1.0)
            }
        } else if laBottom3 {
            vachTrai.backgroundColor = UIColor(red: 0.86, green: 0.20, blue: 0.20, alpha: 1.0)
        } else {
            vachTrai.backgroundColor = BangMauBCTD.indigoChuDao.withAlphaComponent(0.4)
        }
        khung.addSubview(vachTrai)

        let mauChuChinh = BangMauBCTD.chuChinh
        let mauChuPhu = BangMauBCTD.chuPhu
        let fontSo = UIFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .bold)

        var x: CGFloat = 0
        var vCotTenStickyCell: UIView?

        for i in 0..<cacRong.count {
            let w = cacRong[i]
            let rect = CGRect(x: x, y: 0, width: w, height: caoDong)

            switch i {
            case 0: // Hạng
                let lb = UILabel(frame: rect)
                lb.text = KhoDuLieu.huyChuongHang(hang, gioiHanTop: soTop)
                lb.font = fontSo
                lb.textColor = mauChuChinh
                lb.textAlignment = .center
                khung.addSubview(lb)

            case 1: // Nhân viên (sticky)
                let hopTen = UIView(frame: rect)
                hopTen.backgroundColor = mauNenDong
                hopTen.tag = tagCotTenCoDinh

                let lbTen = UILabel(frame: CGRect(x: 7, y: 6, width: w - 12, height: 19))
                lbTen.text = row.nhanVien.hoTen
                lbTen.font = .systemFont(ofSize: 12.2, weight: .bold)
                lbTen.textColor = mauChuChinh
                lbTen.lineBreakMode = .byTruncatingTail
                hopTen.addSubview(lbTen)

                let lbMa = UILabel(frame: CGRect(x: 7, y: 26, width: w - 12, height: 15))
                lbMa.text = "id: \(row.nhanVien.maNV) • \(row.soNgayCoSo)/\(cacNgayEvent.count) ngày"
                lbMa.font = .systemFont(ofSize: 10.5, weight: .medium)
                lbMa.textColor = mauChuPhu
                lbMa.lineBreakMode = .byTruncatingTail
                hopTen.addSubview(lbMa)

                let vachPhai = UIView(frame: CGRect(x: w - 0.5, y: 0, width: 0.5, height: caoDong))
                vachPhai.backgroundColor = .separator
                hopTen.addSubview(vachPhai)

                vCotTenStickyCell = hopTen
                khung.addSubview(hopTen)

            case 2: // Target riêng NV
                let lb = UILabel(frame: rect.insetBy(dx: 5, dy: 2))
                lb.text = row.targetEvent > 0.0001 ? row.targetEvent.chuoiSoGonVN : "–"
                lb.font = UIFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .bold)
                lb.textColor = row.targetEvent > 0.0001 ? BangMauBCTD.xanhChuDaoDam : mauChuPhu
                lb.textAlignment = .right
                lb.adjustsFontSizeToFitWidth = true
                lb.minimumScaleFactor = 0.78
                khung.addSubview(lb)

            case 3: // Tổng DT Event
                let lb = UILabel(frame: rect.insetBy(dx: 5, dy: 2))
                lb.text = abs(row.tongDoanhThu) > 0.0001 ? row.tongDoanhThu.chuoiSoLieu : "0"
                lb.font = UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .heavy)
                lb.textColor = row.tongDoanhThu < 0
                    ? .systemRed
                    : (abs(row.tongDoanhThu) > 0.0001 ? BangMauBCTD.xanhDatChu : mauChuPhu)
                lb.textAlignment = .right
                lb.adjustsFontSizeToFitWidth = true
                lb.minimumScaleFactor = 0.78
                khung.addSubview(lb)

            case 4: // % HT Target
                if row.targetEvent > 0.0001 {
                    let pt = row.phanTramHT
                    let pill = UILabel(frame: rect.insetBy(dx: 5, dy: 11))
                    pill.text = String(format: "%.1f%%", pt)
                    pill.font = UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .heavy)
                    pill.textAlignment = .center
                    pill.layer.cornerRadius = 7
                    pill.clipsToBounds = true
                    if pt >= 100.0 {
                        pill.backgroundColor = BangMauBCTD.xanhDatPill
                        pill.textColor = BangMauBCTD.xanhDatChu
                    } else if pt >= 80.0 {
                        pill.backgroundColor = BangMauBCTD.vangKhaPill
                        pill.textColor = BangMauBCTD.vangKhaChu
                    } else {
                        pill.backgroundColor = BangMauBCTD.doYeuPill
                        pill.textColor = BangMauBCTD.doYeuChu
                    }
                    khung.addSubview(pill)
                } else {
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = "--"
                    lb.font = fontSo
                    lb.textColor = mauChuPhu
                    lb.textAlignment = .center
                    khung.addSubview(lb)
                }

            case 5: // Cần chạy / ngày
                let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                if row.targetEvent <= 0.0001 {
                    lb.text = "–"
                    lb.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                    lb.textColor = BangMauBCTD.chuMo
                    lb.textAlignment = .center
                } else if row.conThieu <= 0.0001 {
                    lb.text = "Đạt ✓"
                    lb.font = .systemFont(ofSize: 11.5, weight: .heavy)
                    lb.textColor = BangMauBCTD.xanhDatChu
                    lb.textAlignment = .center
                } else if row.soNgayConLai == 0 {
                    lb.text = "-\(row.conThieu.chuoiSoLieu)"
                    lb.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
                    lb.textColor = BangMauBCTD.doYeuChu
                    lb.textAlignment = .right
                } else {
                    lb.text = "\(row.canChayMoiNgay.chuoiSoLieu)/ng"
                    lb.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
                    lb.textColor = (row.phanTramHT >= 80.0) ? BangMauBCTD.vangKhaChu : BangMauBCTD.doYeuChu
                    lb.textAlignment = .right
                }
                lb.adjustsFontSizeToFitWidth = true
                lb.minimumScaleFactor = 0.76
                khung.addSubview(lb)

            default: // Doanh thu Realtime từng ngày có số
                let idxNgay = i - 6
                let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                if idxNgay >= 0 && idxNgay < cacNgayEvent.count {
                    let khoa = cacNgayEvent[idxNgay].khoaNgay
                    let val = row.doanhThuTheoNgay[khoa] ?? 0
                    if abs(val) > 0.0001 {
                        lb.text = val.chuoiSoLieu
                        lb.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
                        lb.textColor = val < 0 ? .systemRed : mauChuChinh
                    } else {
                        lb.text = "–"
                        lb.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                        lb.textColor = BangMauBCTD.chuMo
                    }
                }
                lb.textAlignment = .right
                lb.adjustsFontSizeToFitWidth = true
                lb.minimumScaleFactor = 0.78
                khung.addSubview(lb)
            }

            if i != 1 && i < cacRong.count - 1 {
                let vach = UIView(frame: CGRect(x: x + w - 0.5, y: 0, width: 0.5, height: caoDong))
                vach.backgroundColor = BangMauBCTD.vienThe.withAlphaComponent(0.6)
                khung.addSubview(vach)
            }
            x += w
        }

        if let vSticky = vCotTenStickyCell {
            khung.bringSubviewToFront(vSticky)
            let cot0Rong = cacRong.first ?? 42
            vSticky.frame.origin.x = cot0Rong + max(0, cuonNgang.contentOffset.x - cot0Rong)
        }

        return cell
    }
}

// MARK: - Màn Hình Tạo / Sửa Cấu Hình Event Nhân Viên

final class ManHinhCauHinhEventNV: UIViewController {
    private let eventSua: DotEventNhanVien?
    var khiDaLuu: (() -> Void)?

    private let cuon = UIScrollView()
    private let oTenEvent = UITextField()
    private let chonTuNgay = UIDatePicker()
    private let chonDenNgay = UIDatePicker()
    private let nhanSoNgay = UILabel()
    private let oTargetTong = UITextField()
    private let nhanGoiYChiaDeu = UILabel()
    private let nganDanhSachNV = UIStackView()
    private let nutLuu = UIButton(type: .system)
    private let nutXoa = UIButton(type: .system)

    private var danhSachNV: [NhanVienQuanLy] = []
    private var cacONhapTargetNV: [(maNV: String, field: UITextField)] = []
    private var dangCapNhatTuDong = false

    init(eventSua: DotEventNhanVien?) {
        self.eventSua = eventSua
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        self.eventSua = nil
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = (eventSua == nil) ? "Tạo đợt Event mới" : "Cấu hình Event"

        danhSachNV = NhanVienQuanLy.sapXepAZ(KhoDuLieu.dungChung.caiDat.danhSachNhanVien)

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Đóng",
            style: .plain,
            target: self,
            action: #selector(bamDong)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Lưu",
            style: .done,
            target: self,
            action: #selector(bamLuu)
        )

        let tapAnBanPhim = UITapGestureRecognizer(target: self, action: #selector(anBanPhim))
        tapAnBanPhim.cancelsTouchesInView = false
        view.addGestureRecognizer(tapAnBanPhim)

        thietLapGiaoDien()
        napGiaTriBanDau()
    }

    private func thietLapGiaoDien() {
        cuon.alwaysBounceVertical = true
        cuon.keyboardDismissMode = .interactive
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        func taoThe() -> UIView {
            let v = UIView()
            v.backgroundColor = BangMauBCTD.nenThe
            v.layer.cornerRadius = 14
            v.layer.borderWidth = 1
            v.layer.borderColor = BangMauBCTD.vienThe.cgColor
            return v
        }

        func taoNhanMuc(_ text: String) -> UILabel {
            let lb = UILabel()
            lb.text = text
            lb.font = .systemFont(ofSize: 12, weight: .bold)
            lb.textColor = BangMauBCTD.chuPhu
            return lb
        }

        // Thẻ 1: Tên Event + Khoảng ngày
        let theThongTin = taoThe()

        oTenEvent.placeholder = "VD: Event A, Siêu sale cuối tháng..."
        oTenEvent.font = .systemFont(ofSize: 15, weight: .semibold)
        oTenEvent.textColor = BangMauBCTD.chuChinh
        oTenEvent.backgroundColor = BangMauBCTD.nenONhap
        oTenEvent.layer.cornerRadius = 10
        oTenEvent.layer.borderWidth = 1
        oTenEvent.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oTenEvent.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        oTenEvent.leftViewMode = .always
        oTenEvent.clearButtonMode = .whileEditing
        oTenEvent.heightAnchor.constraint(equalToConstant: 44).isActive = true

        for dp in [chonTuNgay, chonDenNgay] {
            dp.datePickerMode = .date
            dp.preferredDatePickerStyle = .compact
            dp.locale = Locale(identifier: "vi_VN")
            dp.calendar = TienIchNgay.lich
            dp.addTarget(self, action: #selector(ngayThayDoi), for: .valueChanged)
        }

        let hangTuNgay = taoHangChonNgay(nhan: "Từ ngày", picker: chonTuNgay)
        let hangDenNgay = taoHangChonNgay(nhan: "Đến ngày", picker: chonDenNgay)

        nhanSoNgay.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nhanSoNgay.textColor = BangMauBCTD.xanhChuDaoDam
        nhanSoNgay.backgroundColor = BangMauBCTD.tagNen
        nhanSoNgay.layer.cornerRadius = 8
        nhanSoNgay.clipsToBounds = true
        nhanSoNgay.textAlignment = .center
        nhanSoNgay.numberOfLines = 0
        nhanSoNgay.heightAnchor.constraint(greaterThanOrEqualToConstant: 32).isActive = true

        let nganTT = UIStackView(arrangedSubviews: [
            taoNhanMuc("TÊN EVENT"),
            oTenEvent,
            taoNhanMuc("THỜI GIAN DIỄN RA EVENT"),
            hangTuNgay,
            hangDenNgay,
            nhanSoNgay
        ])
        nganTT.axis = .vertical
        nganTT.spacing = 10
        nganTT.setCustomSpacing(14, after: oTenEvent)
        nganTT.translatesAutoresizingMaskIntoConstraints = false
        theThongTin.addSubview(nganTT)
        NSLayoutConstraint.activate([
            nganTT.topAnchor.constraint(equalTo: theThongTin.topAnchor, constant: 14),
            nganTT.leadingAnchor.constraint(equalTo: theThongTin.leadingAnchor, constant: 14),
            nganTT.trailingAnchor.constraint(equalTo: theThongTin.trailingAnchor, constant: -14),
            nganTT.bottomAnchor.constraint(equalTo: theThongTin.bottomAnchor, constant: -14)
        ])

        // Thẻ 2: Target Tổng + Chia đều / Sửa tay từng Nhân viên
        let theTarget = taoThe()

        oTargetTong.placeholder = "VD: 2000 (triệu QĐ toàn siêu thị)"
        oTargetTong.keyboardType = .decimalPad
        oTargetTong.font = .monospacedDigitSystemFont(ofSize: 16, weight: .heavy)
        oTargetTong.textColor = BangMauBCTD.xanhChuDaoDam
        oTargetTong.backgroundColor = BangMauBCTD.nenONhap
        oTargetTong.layer.cornerRadius = 10
        oTargetTong.layer.borderWidth = 1.2
        oTargetTong.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.55).cgColor
        oTargetTong.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        oTargetTong.leftViewMode = .always
        oTargetTong.clearButtonMode = .whileEditing
        oTargetTong.heightAnchor.constraint(equalToConstant: 46).isActive = true
        oTargetTong.addTarget(self, action: #selector(targetTongThayDoi), for: .editingChanged)

        nhanGoiYChiaDeu.text = "Nhập Target tổng sẽ tự chia đều cho \(danhSachNV.count) nhân viên. Sửa tay từng nhân viên bên dưới thì Target tổng tự động tăng/giảm theo."
        nhanGoiYChiaDeu.font = .systemFont(ofSize: 11.5, weight: .regular)
        nhanGoiYChiaDeu.textColor = BangMauBCTD.chuPhu
        nhanGoiYChiaDeu.numberOfLines = 0

        let lbTieuDeDS = taoNhanMuc("TARGET TỪNG NHÂN VIÊN (\(danhSachNV.count) NV)")
        let nutChiaDeu = UIButton(type: .system)
        nutChiaDeu.setTitle("⚖️ Chia đều", for: .normal)
        nutChiaDeu.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutChiaDeu.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutChiaDeu.backgroundColor = BangMauBCTD.tagNen
        nutChiaDeu.layer.cornerRadius = 7
        nutChiaDeu.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutChiaDeu.setContentHuggingPriority(.required, for: .horizontal)
        nutChiaDeu.addTarget(self, action: #selector(bamChiaDeuLai), for: .touchUpInside)

        let hangTieuDeDS = UIStackView(arrangedSubviews: [lbTieuDeDS, nutChiaDeu])
        hangTieuDeDS.axis = .horizontal
        hangTieuDeDS.alignment = .center
        hangTieuDeDS.spacing = 8

        nganDanhSachNV.axis = .vertical
        nganDanhSachNV.spacing = 8
        cacONhapTargetNV = []

        for (idx, nv) in danhSachNV.enumerated() {
            let dong = UIView()
            dong.backgroundColor = BangMauBCTD.nenThePhu
            dong.layer.cornerRadius = 9
            dong.layer.borderWidth = 1
            dong.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let lbTen = UILabel()
            lbTen.text = "\(idx + 1). \(nv.hoTen)"
            lbTen.font = .systemFont(ofSize: 13, weight: .semibold)
            lbTen.textColor = BangMauBCTD.chuChinh
            lbTen.lineBreakMode = .byTruncatingTail

            let lbMa = UILabel()
            lbMa.text = "id: \(nv.maNV)"
            lbMa.font = .systemFont(ofSize: 10.5, weight: .regular)
            lbMa.textColor = BangMauBCTD.chuPhu

            let cotTen = UIStackView(arrangedSubviews: [lbTen, lbMa])
            cotTen.axis = .vertical
            cotTen.spacing = 1

            let tf = UITextField()
            tf.placeholder = "0"
            tf.keyboardType = .decimalPad
            tf.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
            tf.textColor = BangMauBCTD.chuChinh
            tf.textAlignment = .right
            tf.backgroundColor = BangMauBCTD.nenONhap
            tf.layer.cornerRadius = 8
            tf.layer.borderWidth = 1
            tf.layer.borderColor = BangMauBCTD.vienDam.cgColor
            tf.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 1))
            tf.rightViewMode = .always
            tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 1))
            tf.leftViewMode = .always
            tf.translatesAutoresizingMaskIntoConstraints = false
            tf.widthAnchor.constraint(equalToConstant: 96).isActive = true
            tf.heightAnchor.constraint(equalToConstant: 34).isActive = true
            tf.addTarget(self, action: #selector(targetNhanVienThayDoi), for: .editingChanged)

            let lbDonVi = UILabel()
            lbDonVi.text = "tr"
            lbDonVi.font = .systemFont(ofSize: 12, weight: .semibold)
            lbDonVi.textColor = BangMauBCTD.chuPhu
            lbDonVi.setContentHuggingPriority(.required, for: .horizontal)

            let hangDong = UIStackView(arrangedSubviews: [cotTen, tf, lbDonVi])
            hangDong.axis = .horizontal
            hangDong.spacing = 8
            hangDong.alignment = .center
            hangDong.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(hangDong)
            NSLayoutConstraint.activate([
                hangDong.topAnchor.constraint(equalTo: dong.topAnchor, constant: 7),
                hangDong.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 10),
                hangDong.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                hangDong.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -7)
            ])

            nganDanhSachNV.addArrangedSubview(dong)
            cacONhapTargetNV.append((maNV: nv.maNV, field: tf))
        }

        let nganTarget = UIStackView(arrangedSubviews: [
            taoNhanMuc("TARGET TỔNG ĐỢT EVENT (TRIỆU QĐ)"),
            oTargetTong,
            nhanGoiYChiaDeu,
            hangTieuDeDS,
            nganDanhSachNV
        ])
        nganTarget.axis = .vertical
        nganTarget.spacing = 10
        nganTarget.setCustomSpacing(6, after: oTargetTong)
        nganTarget.setCustomSpacing(14, after: nhanGoiYChiaDeu)
        nganTarget.translatesAutoresizingMaskIntoConstraints = false
        theTarget.addSubview(nganTarget)
        NSLayoutConstraint.activate([
            nganTarget.topAnchor.constraint(equalTo: theTarget.topAnchor, constant: 14),
            nganTarget.leadingAnchor.constraint(equalTo: theTarget.leadingAnchor, constant: 14),
            nganTarget.trailingAnchor.constraint(equalTo: theTarget.trailingAnchor, constant: -14),
            nganTarget.bottomAnchor.constraint(equalTo: theTarget.bottomAnchor, constant: -14)
        ])

        nutLuu.setTitle((eventSua == nil) ? "💾 Tạo Event & Xem bảng xếp hạng" : "💾 Lưu thay đổi Event", for: .normal)
        nutLuu.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        nutLuu.backgroundColor = BangMauBCTD.xanhChuDao
        nutLuu.setTitleColor(.white, for: .normal)
        nutLuu.layer.cornerRadius = 12
        nutLuu.heightAnchor.constraint(equalToConstant: 48).isActive = true
        nutLuu.addTarget(self, action: #selector(bamLuu), for: .touchUpInside)

        nutXoa.setTitle("🗑 Xoá Event này", for: .normal)
        nutXoa.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        nutXoa.backgroundColor = BangMauBCTD.doYeuPill
        nutXoa.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutXoa.layer.cornerRadius = 12
        nutXoa.heightAnchor.constraint(equalToConstant: 44).isActive = true
        nutXoa.isHidden = (eventSua == nil)
        nutXoa.addTarget(self, action: #selector(bamXoa), for: .touchUpInside)

        let nganChinh = UIStackView(arrangedSubviews: [theThongTin, theTarget, nutLuu, nutXoa])
        nganChinh.axis = .vertical
        nganChinh.spacing = 12
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(nganChinh)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            nganChinh.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 14),
            nganChinh.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 14),
            nganChinh.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -14),
            nganChinh.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -28)
        ])
    }

    private func taoHangChonNgay(nhan: String, picker: UIDatePicker) -> UIView {
        let khung = UIView()
        khung.backgroundColor = BangMauBCTD.nenONhap
        khung.layer.cornerRadius = 10
        khung.layer.borderWidth = 1
        khung.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let lb = UILabel()
        lb.text = nhan
        lb.font = .systemFont(ofSize: 14, weight: .semibold)
        lb.textColor = BangMauBCTD.chuChinh
        lb.translatesAutoresizingMaskIntoConstraints = false

        picker.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(lb)
        khung.addSubview(picker)

        NSLayoutConstraint.activate([
            khung.heightAnchor.constraint(equalToConstant: 46),
            lb.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 12),
            lb.centerYAnchor.constraint(equalTo: khung.centerYAnchor),
            picker.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -10),
            picker.centerYAnchor.constraint(equalTo: khung.centerYAnchor)
        ])
        return khung
    }

    private func dinhDangSoNhap(_ val: Double) -> String {
        guard val > 0.0001 else { return "" }
        let lamTron = (val * 10.0).rounded() / 10.0
        if abs(lamTron.rounded() - lamTron) < 0.001 {
            return String(format: "%.0f", lamTron)
        }
        return String(format: "%.1f", lamTron)
    }

    private func napGiaTriBanDau() {
        let lich = TienIchNgay.lich
        let homNay = lich.startOfDay(for: Date())
        dangCapNhatTuDong = true
        defer { dangCapNhatTuDong = false }

        if let ev = eventSua {
            oTenEvent.text = ev.tenEvent
            chonTuNgay.date = ev.dateBatDau ?? homNay
            chonDenNgay.date = ev.dateKetThuc ?? homNay

            var tong: Double = 0
            for item in cacONhapTargetNV {
                let tg = ev.targetCuaNhanVien(maNV: item.maNV)
                item.field.text = dinhDangSoNhap(tg)
                tong += tg
            }
            if tong <= 0.0001 && ev.targetTongEvent > 0.0001 {
                tong = ev.targetTongEvent
            }
            oTargetTong.text = dinhDangSoNhap(tong)
        } else {
            chonTuNgay.date = homNay
            chonDenNgay.date = lich.date(byAdding: .day, value: 6, to: homNay) ?? homNay
        }
        capNhatNhanSoNgay()
    }

    @objc private func targetTongThayDoi() {
        guard !dangCapNhatTuDong else { return }
        chiaDeuTargetTongXuongNhanVien()
    }

    @objc private func bamChiaDeuLai() {
        view.endEditing(true)
        chiaDeuTargetTongXuongNhanVien()
    }

    private func chiaDeuTargetTongXuongNhanVien() {
        guard !cacONhapTargetNV.isEmpty else { return }
        dangCapNhatTuDong = true
        defer { dangCapNhatTuDong = false }

        let chuoi = (oTargetTong.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let tong = max(0, KhoDuLieu.chuyenChuoiThanhSo(chuoi) ?? 0)
        if tong <= 0.0001 {
            for item in cacONhapTargetNV {
                item.field.text = ""
            }
            return
        }
        let moiNV = tong / Double(cacONhapTargetNV.count)
        let chuoiMoiNV = dinhDangSoNhap(moiNV)
        for item in cacONhapTargetNV {
            item.field.text = chuoiMoiNV
        }
    }

    @objc private func targetNhanVienThayDoi() {
        guard !dangCapNhatTuDong else { return }
        dangCapNhatTuDong = true
        defer { dangCapNhatTuDong = false }

        var tong: Double = 0
        for item in cacONhapTargetNV {
            let s = (item.field.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let v = KhoDuLieu.chuyenChuoiThanhSo(s), v > 0 {
                tong += v
            }
        }
        oTargetTong.text = dinhDangSoNhap(tong)
    }

    @objc private func ngayThayDoi() {
        let lich = TienIchNgay.lich
        let d1 = lich.startOfDay(for: chonTuNgay.date)
        let d2 = lich.startOfDay(for: chonDenNgay.date)
        if d2 < d1 {
            chonDenNgay.date = d1
        }
        capNhatNhanSoNgay()
    }

    private func capNhatNhanSoNgay() {
        let lich = TienIchNgay.lich
        let d1 = lich.startOfDay(for: chonTuNgay.date)
        let d2 = lich.startOfDay(for: chonDenNgay.date)
        let soNgay = max(1, (lich.dateComponents([.day], from: d1, to: d2).day ?? 0) + 1)
        let s1 = TienIchNgay.hienThiNgay.string(from: d1)
        let s2 = TienIchNgay.hienThiNgay.string(from: d2)
        if soNgay > 62 {
            nhanSoNgay.text = "⚠️ Tối đa 62 ngày cho 1 đợt Event (đang chọn \(soNgay) ngày)"
            nhanSoNgay.textColor = BangMauBCTD.doYeuChu
            nhanSoNgay.backgroundColor = BangMauBCTD.doYeuPill
        } else {
            nhanSoNgay.text = "📅 Diễn ra \(soNgay) ngày (\(s1) → \(s2))"
            nhanSoNgay.textColor = BangMauBCTD.xanhChuDaoDam
            nhanSoNgay.backgroundColor = BangMauBCTD.tagNen
        }
    }

    @objc private func anBanPhim() {
        view.endEditing(true)
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamLuu() {
        view.endEditing(true)
        let ten = (oTenEvent.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ten.isEmpty else {
            let alert = UIAlertController(title: "Thiếu tên Event", message: "Vui lòng nhập tên cho đợt Event (ví dụ: Event A).", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }

        let lich = TienIchNgay.lich
        let d1 = lich.startOfDay(for: chonTuNgay.date)
        let d2 = lich.startOfDay(for: chonDenNgay.date)
        let bd = min(d1, d2)
        let kt = max(d1, d2)
        let soNgay = (lich.dateComponents([.day], from: bd, to: kt).day ?? 0) + 1
        if soNgay > 62 {
            let alert = UIAlertController(title: "Khoảng ngày quá dài", message: "Mỗi đợt Event hỗ trợ tối đa 62 ngày. Vui lòng thu gọn khoảng ngày.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }

        var mapTargetNV: [String: Double] = [:]
        var tongThucTe: Double = 0
        for item in cacONhapTargetNV {
            let s = (item.field.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let val = max(0, KhoDuLieu.chuyenChuoiThanhSo(s) ?? 0)
            mapTargetNV[KhoDuLieu.chuanHoaMaNV(item.maNV)] = val
            tongThucTe += val
        }
        let targetTB = cacONhapTargetNV.isEmpty ? 0 : (tongThucTe / Double(cacONhapTargetNV.count))

        let eventMoi = DotEventNhanVien(
            id: eventSua?.id ?? UUID().uuidString,
            tenEvent: ten,
            ngayBatDau: TienIchNgay.khoa.string(from: bd),
            ngayKetThuc: TienIchNgay.khoa.string(from: kt),
            targetDoanhThuNV: targetTB,
            targetTongEvent: tongThucTe,
            targetTheoNhanVien: mapTargetNV,
            ngayTao: eventSua?.ngayTao ?? Date()
        )

        KhoDuLieu.dungChung.luuEventNhanVien(eventMoi, chonLamHienTai: true)
        dismiss(animated: true) { [weak self] in
            self?.khiDaLuu?()
        }
    }

    @objc private func bamXoa() {
        guard let ev = eventSua else { return }
        let alert = UIAlertController(
            title: "Xoá Event \"\(ev.tenEvent)\"?",
            message: "Chỉ xoá cấu hình Event này khỏi danh sách lịch sử. Dữ liệu doanh thu Realtime từng ngày của nhân viên vẫn được giữ nguyên.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        alert.addAction(UIAlertAction(title: "Xoá", style: .destructive) { [weak self] _ in
            KhoDuLieu.dungChung.xoaEventNhanVien(id: ev.id)
            self?.dismiss(animated: true) {
                self?.khiDaLuu?()
            }
        })
        present(alert, animated: true)
    }
}

// MARK: - Màn Hình Lịch Sử Các Đợt Event

final class ManHinhLichSuEventNV: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let bang = UITableView(frame: .zero, style: .insetGrouped)
    private let nhanTrong = UILabel()
    private var danhSach: [DotEventNhanVien] = []
    private var idDangChon: String?

    var khiThayDoi: (() -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = "Lịch sử Event"

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Đóng",
            style: .plain,
            target: self,
            action: #selector(bamDong)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "plus"),
            style: .done,
            target: self,
            action: #selector(bamTaoMoi)
        )

        bang.dataSource = self
        bang.delegate = self
        bang.backgroundColor = BangMauBCTD.nenTrang
        bang.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bang)

        nhanTrong.text = "Chưa có Event nào trong lịch sử.\nBấm dấu + ở góc trên phải để tạo Event mới."
        nhanTrong.font = .systemFont(ofSize: 14, weight: .medium)
        nhanTrong.textColor = BangMauBCTD.chuPhu
        nhanTrong.textAlignment = .center
        nhanTrong.numberOfLines = 0
        nhanTrong.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(nhanTrong)

        NSLayoutConstraint.activate([
            bang.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            bang.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bang.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bang.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            nhanTrong.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            nhanTrong.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            nhanTrong.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            nhanTrong.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28)
        ])

        taiDanhSach()
    }

    private func taiDanhSach() {
        let kho = KhoDuLieu.dungChung
        danhSach = kho.danhSachEventNhanVien()
        idDangChon = kho.eventNhanVienDangChon()?.id
        nhanTrong.isHidden = !danhSach.isEmpty
        bang.isHidden = danhSach.isEmpty
        bang.reloadData()
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamTaoMoi() {
        let form = ManHinhCauHinhEventNV(eventSua: nil)
        form.khiDaLuu = { [weak self] in
            self?.taiDanhSach()
            self?.khiThayDoi?()
        }
        let nav = UINavigationController(rootViewController: form)
        nav.modalPresentationStyle = .pageSheet
        present(nav, animated: true)
    }

    // MARK: - UITableViewDataSource & Delegate

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        danhSach.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        danhSach.isEmpty ? nil : "Bấm vào một Event để xem bảng xếp hạng doanh thu"
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ma = "DongLichSuEventNV"
        let cell = tableView.dequeueReusableCell(withIdentifier: ma) ?? UITableViewCell(style: .subtitle, reuseIdentifier: ma)
        let ev = danhSach[indexPath.row]
        let dangChon = (ev.id == idDangChon)

        let kq = KhoDuLieu.dungChung.tongHopXepHangEvent(ev)
        let top1 = kq.danhSach.first(where: { abs($0.tongDoanhThu) > 0.0001 })

        var cfg = cell.defaultContentConfiguration()
        cfg.text = (dangChon ? "✅ " : "🏆 ") + ev.tenEvent
        cfg.textProperties.font = .systemFont(ofSize: 15, weight: .bold)
        cfg.textProperties.color = dangChon ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuChinh

        let trangThai = (kq.soNgayConLai > 0) ? "Còn \(kq.soNgayConLai) ngày" : "Đã kết thúc"
        var dongPhu: [String] = ["📅 \(ev.chuoiKhoangNgay) (\(kq.cacNgay.count)/\(ev.soNgay) ngày có số • \(trangThai))"]
        var dongThongSo: [String] = ["Tổng DT: \(kq.tongDoanhThuSieuThi.chuoiSoLieu) tr"]
        if kq.tongTargetSieuThi > 0.0001 {
            dongThongSo.append("Target: \(kq.tongTargetSieuThi.chuoiSoGonVN) tr")
        }
        dongPhu.append(dongThongSo.joined(separator: "  •  "))
        if let top1 {
            dongPhu.append("🥇 Top 1: \(top1.nhanVien.hoTen) (\(top1.tongDoanhThu.chuoiSoLieu) tr)")
        }

        cfg.secondaryText = dongPhu.joined(separator: "\n")
        cfg.secondaryTextProperties.font = .systemFont(ofSize: 12, weight: .medium)
        cfg.secondaryTextProperties.color = BangMauBCTD.chuPhu
        cfg.secondaryTextProperties.numberOfLines = 0
        cell.contentConfiguration = cfg
        cell.backgroundColor = BangMauBCTD.nenThe

        let nutSua = UIButton(type: .system)
        nutSua.setImage(UIImage(systemName: "pencil.circle.fill"), for: .normal)
        nutSua.tintColor = BangMauBCTD.xanhChuDao
        nutSua.frame = CGRect(x: 0, y: 0, width: 34, height: 34)
        nutSua.tag = indexPath.row
        nutSua.addTarget(self, action: #selector(bamSuaDong(_:)), for: .touchUpInside)
        cell.accessoryView = nutSua

        return cell
    }

    @objc private func bamSuaDong(_ sender: UIButton) {
        let idx = sender.tag
        guard idx >= 0 && idx < danhSach.count else { return }
        let ev = danhSach[idx]
        let form = ManHinhCauHinhEventNV(eventSua: ev)
        form.khiDaLuu = { [weak self] in
            self?.taiDanhSach()
            self?.khiThayDoi?()
        }
        let nav = UINavigationController(rootViewController: form)
        nav.modalPresentationStyle = .pageSheet
        present(nav, animated: true)
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let ev = danhSach[indexPath.row]
        KhoDuLieu.dungChung.chonEventNhanVien(id: ev.id)
        dismiss(animated: true) { [weak self] in
            self?.khiThayDoi?()
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let ev = danhSach[indexPath.row]
        let xoa = UIContextualAction(style: .destructive, title: "Xoá") { [weak self] _, _, done in
            KhoDuLieu.dungChung.xoaEventNhanVien(id: ev.id)
            self?.taiDanhSach()
            self?.khiThayDoi?()
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [xoa])
    }
}

// MARK: - Màn Hình Gửi Thông Báo Push Tiến Độ Event (Qua Web 275)

final class ManHinhGuiThongBaoEventNV: UIViewController, UITextViewDelegate {
    private let event: DotEventNhanVien
    private let danhSach: [DongXepHangEventNhanVien]
    private let tongDT: Double
    private let tongTarget: Double
    private let soNgayConLai: Int

    private let cuon = UIScrollView()
    private let oTieuDe = UITextField()
    private let oNoiDung = UITextView()
    private let nhanDemKyTu = UILabel()
    private let nhanTrangThai = UILabel()
    private let nutGuiPush = UIButton(type: .system)
    private let nutCopy = UIButton(type: .system)
    private let vongQuay = UIActivityIndicatorView(style: .medium)

    init(
        event: DotEventNhanVien,
        danhSach: [DongXepHangEventNhanVien],
        tongDT: Double,
        tongTarget: Double,
        soNgayConLai: Int
    ) {
        self.event = event
        self.danhSach = danhSach
        self.tongDT = tongDT
        self.tongTarget = tongTarget
        self.soNgayConLai = soNgayConLai
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = "Gửi thông báo Push"

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Đóng",
            style: .plain,
            target: self,
            action: #selector(bamDong)
        )

        let tapAn = UITapGestureRecognizer(target: self, action: #selector(anBanPhim))
        tapAn.cancelsTouchesInView = false
        view.addGestureRecognizer(tapAn)

        thietLapGiaoDien()
        apDungMauTienDoEvent()
    }

    private func thietLapGiaoDien() {
        cuon.alwaysBounceVertical = true
        cuon.keyboardDismissMode = .interactive
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        func taoNutMau(_ tieuDe: String, action: Selector) -> UIButton {
            let b = UIButton(type: .system)
            b.setTitle(tieuDe, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            b.titleLabel?.numberOfLines = 1
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.minimumScaleFactor = 0.78
            b.backgroundColor = BangMauBCTD.tagNen
            b.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            b.layer.cornerRadius = 8
            b.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
            b.addTarget(self, action: action, for: .touchUpInside)
            return b
        }

        let hangMau = UIStackView(arrangedSubviews: [
            taoNutMau("🏆 Tiến độ Event", action: #selector(apDungMauTienDoEvent)),
            taoNutMau("⏰ Nhắc chốt số", action: #selector(apDungMauNhacChotSo)),
            taoNutMau("🔥 Nhắc nhóm cuối", action: #selector(apDungMauDocThuc))
        ])
        hangMau.axis = .horizontal
        hangMau.spacing = 6
        hangMau.distribution = .fillEqually

        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor

        func taoNhan(_ t: String) -> UILabel {
            let lb = UILabel()
            lb.text = t
            lb.font = .systemFont(ofSize: 12, weight: .bold)
            lb.textColor = BangMauBCTD.chuPhu
            return lb
        }

        oTieuDe.placeholder = "Tiêu đề thông báo..."
        oTieuDe.font = .systemFont(ofSize: 14.5, weight: .bold)
        oTieuDe.textColor = BangMauBCTD.chuChinh
        oTieuDe.backgroundColor = BangMauBCTD.nenONhap
        oTieuDe.layer.cornerRadius = 10
        oTieuDe.layer.borderWidth = 1
        oTieuDe.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oTieuDe.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 1))
        oTieuDe.leftViewMode = .always
        oTieuDe.clearButtonMode = .whileEditing
        oTieuDe.heightAnchor.constraint(equalToConstant: 42).isActive = true

        oNoiDung.font = .systemFont(ofSize: 14, weight: .regular)
        oNoiDung.textColor = BangMauBCTD.chuChinh
        oNoiDung.backgroundColor = BangMauBCTD.nenONhap
        oNoiDung.layer.cornerRadius = 10
        oNoiDung.layer.borderWidth = 1
        oNoiDung.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oNoiDung.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        oNoiDung.delegate = self
        oNoiDung.heightAnchor.constraint(equalToConstant: 150).isActive = true

        nhanDemKyTu.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        nhanDemKyTu.textColor = BangMauBCTD.chuPhu
        nhanDemKyTu.textAlignment = .right

        let nganForm = UIStackView(arrangedSubviews: [
            taoNhan("CHỌN MẪU SOẠN NHANH"),
            hangMau,
            taoNhan("TIÊU ĐỀ THÔNG BÁO"),
            oTieuDe,
            taoNhan("NỘI DUNG GỬI ĐẾN CÁC TÀI KHOẢN ĐÃ BẬT THÔNG BÁO (WEB 275)"),
            oNoiDung,
            nhanDemKyTu
        ])
        nganForm.axis = .vertical
        nganForm.spacing = 8
        nganForm.setCustomSpacing(14, after: hangMau)
        nganForm.setCustomSpacing(12, after: oTieuDe)
        nganForm.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(nganForm)
        NSLayoutConstraint.activate([
            nganForm.topAnchor.constraint(equalTo: the.topAnchor, constant: 14),
            nganForm.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 14),
            nganForm.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -14),
            nganForm.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -14)
        ])

        nhanTrangThai.font = .systemFont(ofSize: 13, weight: .semibold)
        nhanTrangThai.textAlignment = .center
        nhanTrangThai.numberOfLines = 0
        nhanTrangThai.isHidden = true

        nutGuiPush.setImage(UIImage(systemName: "bell.badge.fill"), for: .normal)
        nutGuiPush.setTitle(" Gửi thông báo Push ngay", for: .normal)
        nutGuiPush.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        nutGuiPush.backgroundColor = BangMauBCTD.xanhChuDao
        nutGuiPush.tintColor = .white
        nutGuiPush.setTitleColor(.white, for: .normal)
        nutGuiPush.layer.cornerRadius = 12
        nutGuiPush.heightAnchor.constraint(equalToConstant: 48).isActive = true
        nutGuiPush.addTarget(self, action: #selector(bamGuiPush), for: .touchUpInside)

        vongQuay.hidesWhenStopped = true
        vongQuay.color = .white
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        nutGuiPush.addSubview(vongQuay)
        NSLayoutConstraint.activate([
            vongQuay.trailingAnchor.constraint(equalTo: nutGuiPush.trailingAnchor, constant: -16),
            vongQuay.centerYAnchor.constraint(equalTo: nutGuiPush.centerYAnchor)
        ])

        nutCopy.setImage(UIImage(systemName: "doc.on.doc"), for: .normal)
        nutCopy.setTitle(" Copy nội dung (dán Zalo / LINE)", for: .normal)
        nutCopy.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        nutCopy.backgroundColor = BangMauBCTD.nenThe
        nutCopy.tintColor = BangMauBCTD.chuChinh
        nutCopy.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutCopy.layer.cornerRadius = 12
        nutCopy.layer.borderWidth = 1
        nutCopy.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutCopy.heightAnchor.constraint(equalToConstant: 44).isActive = true
        nutCopy.addTarget(self, action: #selector(bamCopy), for: .touchUpInside)

        let nganChinh = UIStackView(arrangedSubviews: [the, nhanTrangThai, nutGuiPush, nutCopy])
        nganChinh.axis = .vertical
        nganChinh.spacing = 12
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(nganChinh)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            nganChinh.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 14),
            nganChinh.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 14),
            nganChinh.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -14),
            nganChinh.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24)
        ])
    }

    private func capNhatDemKyTu() {
        let n = oNoiDung.text.trimmingCharacters(in: .whitespacesAndNewlines).count
        nhanDemKyTu.text = "\(n)/500 ký tự"
        nhanDemKyTu.textColor = (n > 500) ? BangMauBCTD.doYeuChu : BangMauBCTD.chuPhu
    }

    func textViewDidChange(_ textView: UITextView) {
        capNhatDemKyTu()
    }

    private func tenNgan(_ hoTen: String) -> String {
        let parts = hoTen.split(separator: " ")
        if parts.count >= 2 {
            return parts.suffix(2).joined(separator: " ")
        }
        return hoTen
    }

    @objc private func apDungMauTienDoEvent() {
        oTieuDe.text = "🏆 Tiến độ \(event.tenEvent)"
        var dong: [String] = []
        if tongTarget > 0.0001 {
            let pt = (tongDT / tongTarget) * 100.0
            dong.append("Siêu thị đạt \(tongDT.chuoiSoLieu)/\(tongTarget.chuoiSoGonVN) tr (\(String(format: "%.1f%%", pt))).")
            let conThieu = max(0, tongTarget - tongDT)
            if conThieu > 0.0001 && soNgayConLai > 0 {
                dong.append("Còn \(soNgayConLai) ngày • Cần chạy \((conThieu / Double(soNgayConLai)).chuoiSoLieu) tr/ngày.")
            }
        } else {
            dong.append("Tổng DT Event hiện tại: \(tongDT.chuoiSoLieu) tr QĐ.")
        }

        let soTopMau = max(1, KhoDuLieu.soLuongTopBottom(tongNV: danhSach.count).soTop)
        let topList = danhSach.prefix(soTopMau).filter { abs($0.tongDoanhThu) > 0.0001 }
        if !topList.isEmpty {
            let medals = ["🥇", "🥈", "🥉"]
            let chuoiTop = topList.enumerated().map { idx, r in
                "\(medals[min(idx, medals.count - 1)]) \(tenNgan(r.nhanVien.hoTen)): \(r.tongDoanhThu.chuoiSoLieu)tr"
            }.joined(separator: " | ")
            dong.append("Top \(topList.count): \(chuoiTop)")
        }
        oNoiDung.text = dong.joined(separator: "\n")
        capNhatDemKyTu()
    }

    @objc private func apDungMauNhacChotSo() {
        oTieuDe.text = "⏰ Nhắc đẩy đơn & chốt số — \(event.tenEvent)"
        var dong: [String] = ["Anh em tranh thủ chốt đơn Realtime hôm nay cho đợt \(event.tenEvent) nhé!"]
        if tongTarget > 0.0001 {
            let pt = (tongDT / tongTarget) * 100.0
            let conThieu = max(0, tongTarget - tongDT)
            dong.append("Hiện đạt \(String(format: "%.1f%%", pt)) (\(tongDT.chuoiSoLieu)/\(tongTarget.chuoiSoGonVN) tr).")
            if conThieu > 0.0001 && soNgayConLai > 0 {
                dong.append("Còn \(soNgayConLai) ngày, cả nhà cùng giữ nhịp \((conThieu / Double(soNgayConLai)).chuoiSoLieu) tr/ngày để về đích!")
            }
        }
        oNoiDung.text = dong.joined(separator: "\n")
        capNhatDemKyTu()
    }

    @objc private func apDungMauDocThuc() {
        oTieuDe.text = "🔥 Tăng tốc về đích — \(event.tenEvent)"
        let nhomChuaDat = danhSach
            .filter { $0.targetEvent > 0.0001 && $0.phanTramHT < 100.0 }
            .sorted { $0.phanTramHT < $1.phanTramHT }
            .prefix(5)

        var dong: [String] = []
        if nhomChuaDat.isEmpty {
            dong.append("Cả đội đang bám sát mục tiêu \(event.tenEvent), anh em tiếp tục giữ phong độ nhé!")
        } else {
            dong.append("Các bạn cần tăng tốc \(event.tenEvent)\(soNgayConLai > 0 ? " (còn \(soNgayConLai) ngày)" : ""):")
            for r in nhomChuaDat {
                let canMoiNgay = (soNgayConLai > 0) ? " • cần \(r.canChayMoiNgay.chuoiSoLieu)tr/ng" : ""
                dong.append("• \(tenNgan(r.nhanVien.hoTen)): \(String(format: "%.0f%%", r.phanTramHT))\(canMoiNgay)")
            }
        }
        oNoiDung.text = dong.joined(separator: "\n")
        capNhatDemKyTu()
    }

    @objc private func anBanPhim() {
        view.endEditing(true)
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamCopy() {
        let td = (oTieuDe.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let nd = oNoiDung.text.trimmingCharacters(in: .whitespacesAndNewlines)
        UIPasteboard.general.string = td.isEmpty ? nd : "\(td)\n\(nd)"
        nhanTrangThai.isHidden = false
        nhanTrangThai.textColor = BangMauBCTD.xanhDatChu
        nhanTrangThai.text = "📋 Đã copy nội dung vào bộ nhớ tạm!"
    }

    @objc private func bamGuiPush() {
        view.endEditing(true)
        let td = (oTieuDe.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let nd = oNoiDung.text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !nd.isEmpty else {
            nhanTrangThai.isHidden = false
            nhanTrangThai.textColor = BangMauBCTD.doYeuChu
            nhanTrangThai.text = "Vui lòng nhập nội dung thông báo."
            return
        }
        guard nd.count <= 500 else {
            nhanTrangThai.isHidden = false
            nhanTrangThai.textColor = BangMauBCTD.doYeuChu
            nhanTrangThai.text = "Nội dung vượt quá 500 ký tự (\(nd.count)/500). Vui lòng rút gọn bớt."
            return
        }

        nutGuiPush.isEnabled = false
        vongQuay.startAnimating()
        nhanTrangThai.isHidden = false
        nhanTrangThai.textColor = BangMauBCTD.chuPhu
        nhanTrangThai.text = "Đang gửi thông báo Push tới Web 275..."

        DichVuDongBo.dungChung.guiThongBaoPushDMX275(
            tieuDe: td,
            noiDung: nd,
            guiChoChinhMinh: true
        ) { [weak self] ketQua in
            DispatchQueue.main.async {
                guard let self else { return }
                self.nutGuiPush.isEnabled = true
                self.vongQuay.stopAnimating()
                switch ketQua {
                case .success(let res):
                    let thietBi = res.sent_devices ?? 0
                    let taiKhoan = res.sent_users ?? 0
                    self.nhanTrangThai.textColor = BangMauBCTD.xanhDatChu
                    self.nhanTrangThai.text = "✅ Đã gửi thông báo Push tới \(thietBi) thiết bị (\(taiKhoan) tài khoản)!"
                case .failure(let err):
                    self.nhanTrangThai.textColor = BangMauBCTD.doYeuChu
                    self.nhanTrangThai.text = "⚠️ \(err.localizedDescription)"
                }
            }
        }
    }
}
