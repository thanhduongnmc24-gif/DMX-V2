import UIKit
import PhotosUI
import UniformTypeIdentifiers

final class BangNhanVienView: UIView, UITableViewDataSource, UITableViewDelegate {
    var khiChonNhanVien: ((TongHopNhanVien) -> Void)?
    var khiBamQuetDoanhThuNV: (() -> Void)?
    var khiBamMoCaiDatNV: (() -> Void)?
    var khiBamChiaSeAnhNV: (() -> Void)?
    var khiChonThang: ((Date) -> Void)?

    private static let khoaKieuSapXepNhanVien = "dmx.nhanVien.kieuSapXep"
    private var ngayHienTai = Date()
    private(set) var cheDoDoanhThu: LoaiCheDoDoanhThu = .luyKe
    private var kieuSapXep: KieuSapXepNhanVien = {
        if UserDefaults.standard.object(forKey: BangNhanVienView.khoaKieuSapXepNhanVien) != nil,
           let luu = KieuSapXepNhanVien(rawValue: UserDefaults.standard.integer(forKey: BangNhanVienView.khoaKieuSapXepNhanVien)) {
            return luu
        }
        return .doanhThuQD
    }()
    private var danhSach: [TongHopNhanVien] = []
    private var danhSachDaNapUI: [TongHopNhanVien]?
    private var cheDoDaNapUI: LoaiCheDoDoanhThu?
    private var khoaNgayDaNapUI: String = ""
    private var phienBanDaNapUI: Int = -1
    private var sapXepDaNapUI: KieuSapXepNhanVien?
    private var phanTramTargetDaNapUI: Double = -1
    private var targetDoanhThuMoiNV: Double = 0
    private var targetDoanhThuSieuThi: Double = 0
    private var phanTramDieuChinhTargetST: Double = 100
    private var hangDoanhThuTheoMa: [String: Int] = [:]
    private var hangPhanTramTBTheoMa: [String: Int] = [:]
    private static let tagCotTenCoDinh = 9901
    private var doDichCotTenCoDinh: CGFloat = 0
    private weak var khungTenHeaderCoDinh: UIView?

    private var dangXuatAnh: Bool = false

    private var fontTenNhanVien: UIFont {
        UIFont.systemFont(ofSize: dangXuatAnh ? 15.5 : 12.5, weight: dangXuatAnh ? .heavy : .bold)
    }

    private var chieuRongCot: [CGFloat] {
        let wTen: CGFloat = dangXuatAnh ? 174 : 136
        if cheDoDoanhThu == .realtime {
            return [38, wTen, 54, 66, 66, 68, 60]
        } else {
            return [38, wTen, 60, 66, 66, 66, 54, 68, 68, 66, 68]
        }
    }
    private var tongChieuRongBang: CGFloat { chieuRongCot.reduce(0, +) }
    private var rangBuocRongBang: NSLayoutConstraint?

    private let bieuTuongTieuDe = UIImageView()
    private let nhanTieuDe = UILabel()
    private let nutChiaSeAnh = UIButton(type: .system)
    private let nutChonThang = UIButton(type: .system)
    private let nutSapXep = UIButton(type: .system)
    private let khungTargetDoanhThuNV = UIView()
    private let nhanTargetDoanhThuNV = UILabel()
    private let khungThongBaoThangTruoc = UIView()
    private let nhanThongBaoThangTruoc = UILabel()
    private let nutVeThangHienTai = UIButton(type: .system)
    private let cuonNgang = UIScrollView()
    private let bang = UITableView(frame: .zero, style: .plain)
    private let khungTrong = UIControl()

    override init(frame: CGRect) {
        super.init(frame: frame)
        taoGiaoDien()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func taoGiaoDien() {
        backgroundColor = .clear

        let cfgIconNV = UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
        bieuTuongTieuDe.image = UIImage(systemName: "person.2.fill", withConfiguration: cfgIconNV)
        bieuTuongTieuDe.tintColor = BangMauBCTD.xanhChuDao
        bieuTuongTieuDe.contentMode = .scaleAspectFit
        bieuTuongTieuDe.setContentHuggingPriority(.required, for: .horizontal)
        bieuTuongTieuDe.setContentCompressionResistancePriority(.required, for: .horizontal)

        nhanTieuDe.font = .systemFont(ofSize: 12.5, weight: .bold)
        nhanTieuDe.textColor = BangMauBCTD.chuChinh
        nhanTieuDe.text = "0 NV"
        nhanTieuDe.numberOfLines = 1
        nhanTieuDe.lineBreakMode = .byTruncatingTail
        nhanTieuDe.adjustsFontSizeToFitWidth = true
        nhanTieuDe.minimumScaleFactor = 0.85

        let cumThongKe = UIStackView(arrangedSubviews: [bieuTuongTieuDe, nhanTieuDe])
        cumThongKe.axis = .horizontal
        cumThongKe.spacing = 5
        cumThongKe.alignment = .center
        cumThongKe.setContentHuggingPriority(.defaultLow, for: .horizontal)
        cumThongKe.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        nutChonThang.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nutChonThang.titleLabel?.numberOfLines = 1
        nutChonThang.layer.cornerRadius = 7.5
        nutChonThang.layer.borderWidth = 1
        nutChonThang.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutChonThang.heightAnchor.constraint(equalToConstant: 28).isActive = true
        nutChonThang.setContentHuggingPriority(.required, for: .horizontal)
        nutChonThang.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutChonThang.addTarget(self, action: #selector(bamMoMenuChonThang), for: .touchUpInside)

        let cfgSort = UIImage.SymbolConfiguration(pointSize: 10.5, weight: .bold)
        nutSapXep.setImage(UIImage(systemName: "arrow.up.arrow.down", withConfiguration: cfgSort), for: .normal)
        nutSapXep.setTitle(" \(kieuSapXep.nhanNgan)", for: .normal)
        nutSapXep.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutSapXep.titleLabel?.numberOfLines = 1
        nutSapXep.titleLabel?.lineBreakMode = .byTruncatingTail
        nutSapXep.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutSapXep.tintColor = BangMauBCTD.xanhChuDaoDam
        nutSapXep.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutSapXep.layer.cornerRadius = 7.5
        nutSapXep.layer.borderWidth = 1
        nutSapXep.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutSapXep.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
        nutSapXep.heightAnchor.constraint(equalToConstant: 28).isActive = true
        nutSapXep.setContentHuggingPriority(.required, for: .horizontal)
        nutSapXep.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutSapXep.addTarget(self, action: #selector(bamMoMenuSapXep), for: .touchUpInside)

        nutChiaSeAnh.isHidden = true

        let thanhDieuKhien = UIStackView(arrangedSubviews: [cumThongKe, UIView(), nutChonThang, nutSapXep])
        thanhDieuKhien.axis = .horizontal
        thanhDieuKhien.spacing = 6
        thanhDieuKhien.alignment = .center

        // Banner nhỏ gọn khi đang xem dữ liệu lưu trữ của tháng trước
        khungThongBaoThangTruoc.backgroundColor = UIColor(red: 1.0, green: 0.96, blue: 0.86, alpha: 1.0)
        khungThongBaoThangTruoc.layer.cornerRadius = 8
        khungThongBaoThangTruoc.layer.borderWidth = 1
        khungThongBaoThangTruoc.layer.borderColor = BangMauBCTD.vangKhaVach.withAlphaComponent(0.6).cgColor
        khungThongBaoThangTruoc.isHidden = true

        nhanThongBaoThangTruoc.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanThongBaoThangTruoc.textColor = UIColor(red: 0.57, green: 0.31, blue: 0.03, alpha: 1.0)
        nhanThongBaoThangTruoc.numberOfLines = 0
        nhanThongBaoThangTruoc.setContentHuggingPriority(.defaultLow, for: .horizontal)

        nutVeThangHienTai.setTitle("Về tháng này", for: .normal)
        nutVeThangHienTai.titleLabel?.font = .systemFont(ofSize: 11.0, weight: .bold)
        nutVeThangHienTai.setTitleColor(.white, for: .normal)
        nutVeThangHienTai.backgroundColor = BangMauBCTD.xanhChuDao
        nutVeThangHienTai.layer.cornerRadius = 6
        nutVeThangHienTai.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutVeThangHienTai.setContentHuggingPriority(.required, for: .horizontal)
        nutVeThangHienTai.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutVeThangHienTai.addTarget(self, action: #selector(bamVeThangHienTai), for: .touchUpInside)

        let hangBannerThang = UIStackView(arrangedSubviews: [nhanThongBaoThangTruoc, nutVeThangHienTai])
        hangBannerThang.axis = .horizontal
        hangBannerThang.spacing = 8
        hangBannerThang.alignment = .center
        hangBannerThang.translatesAutoresizingMaskIntoConstraints = false
        khungThongBaoThangTruoc.addSubview(hangBannerThang)
        NSLayoutConstraint.activate([
            hangBannerThang.topAnchor.constraint(equalTo: khungThongBaoThangTruoc.topAnchor, constant: 6),
            hangBannerThang.leadingAnchor.constraint(equalTo: khungThongBaoThangTruoc.leadingAnchor, constant: 10),
            hangBannerThang.trailingAnchor.constraint(equalTo: khungThongBaoThangTruoc.trailingAnchor, constant: -8),
            hangBannerThang.bottomAnchor.constraint(equalTo: khungThongBaoThangTruoc.bottomAnchor, constant: -6)
        ])

        khungTargetDoanhThuNV.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungTargetDoanhThuNV.layer.cornerRadius = 8
        khungTargetDoanhThuNV.layer.borderWidth = 1
        khungTargetDoanhThuNV.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        nhanTargetDoanhThuNV.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        nhanTargetDoanhThuNV.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTargetDoanhThuNV.text = "🎯 Target DT/NV: --"
        nhanTargetDoanhThuNV.numberOfLines = 0
        nhanTargetDoanhThuNV.lineBreakMode = .byWordWrapping
        nhanTargetDoanhThuNV.translatesAutoresizingMaskIntoConstraints = false
        khungTargetDoanhThuNV.addSubview(nhanTargetDoanhThuNV)
        NSLayoutConstraint.activate([
            nhanTargetDoanhThuNV.topAnchor.constraint(equalTo: khungTargetDoanhThuNV.topAnchor, constant: 6),
            nhanTargetDoanhThuNV.leadingAnchor.constraint(equalTo: khungTargetDoanhThuNV.leadingAnchor, constant: 10),
            nhanTargetDoanhThuNV.trailingAnchor.constraint(equalTo: khungTargetDoanhThuNV.trailingAnchor, constant: -10),
            nhanTargetDoanhThuNV.bottomAnchor.constraint(equalTo: khungTargetDoanhThuNV.bottomAnchor, constant: -6)
        ])

        let nganDauTrang = UIStackView(arrangedSubviews: [thanhDieuKhien, khungTargetDoanhThuNV, khungThongBaoThangTruoc])
        nganDauTrang.axis = .vertical
        nganDauTrang.spacing = 6

        cuonNgang.delegate = self
        cuonNgang.showsHorizontalScrollIndicator = true
        cuonNgang.showsVerticalScrollIndicator = false
        cuonNgang.bounces = false
        cuonNgang.layer.cornerRadius = 12
        cuonNgang.clipsToBounds = true
        cuonNgang.backgroundColor = BangMauBCTD.nenThe

        bang.dataSource = self
        bang.delegate = self
        bang.rowHeight = 56
        bang.sectionHeaderHeight = 48
        bang.separatorStyle = .singleLine
        bang.separatorColor = BangMauBCTD.vienThe
        bang.separatorInset = .zero
        bang.backgroundColor = BangMauBCTD.nenThe
        if #available(iOS 15.0, *) {
            bang.sectionHeaderTopPadding = 0
        }
        bang.translatesAutoresizingMaskIntoConstraints = false
        cuonNgang.addSubview(bang)

        khungTrong.backgroundColor = .secondarySystemGroupedBackground
        khungTrong.layer.cornerRadius = 14
        khungTrong.addTarget(self, action: #selector(bamMoCaiDat), for: .touchUpInside)

        let nhanTrong = UILabel()
        nhanTrong.text = "Chưa có nhân viên trong danh sách quản lý.\nChạm vào đây để thêm nhân viên."
        nhanTrong.font = .systemFont(ofSize: 13.5, weight: .semibold)
        nhanTrong.textColor = .secondaryLabel
        nhanTrong.textAlignment = .center
        nhanTrong.numberOfLines = 0
        nhanTrong.lineBreakMode = .byWordWrapping
        nhanTrong.adjustsFontSizeToFitWidth = false
        nhanTrong.isUserInteractionEnabled = false
        nhanTrong.translatesAutoresizingMaskIntoConstraints = false
        khungTrong.addSubview(nhanTrong)

        [nganDauTrang, cuonNgang, khungTrong].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }

        NSLayoutConstraint.activate([
            nganDauTrang.topAnchor.constraint(equalTo: topAnchor),
            nganDauTrang.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            nganDauTrang.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            thanhDieuKhien.heightAnchor.constraint(equalToConstant: 28),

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

            nhanTrong.centerXAnchor.constraint(equalTo: khungTrong.centerXAnchor),
            nhanTrong.centerYAnchor.constraint(equalTo: khungTrong.centerYAnchor),
            nhanTrong.leadingAnchor.constraint(equalTo: khungTrong.leadingAnchor, constant: 20),
            nhanTrong.trailingAnchor.constraint(equalTo: khungTrong.trailingAnchor, constant: -20)
        ])
        let rgRong = bang.widthAnchor.constraint(equalToConstant: tongChieuRongBang)
        rgRong.isActive = true
        rangBuocRongBang = rgRong
        capNhatHienThiNutThang(cho: ngayHienTai)
    }

    private func capNhatHienThiNutThang(cho ngay: Date) {
        let lich = TienIchNgay.lich
        let thang = lich.component(.month, from: ngay)
        let nam = lich.component(.year, from: ngay)
        let laHienTai = KhoDuLieu.laThangHienTai(ngay)
        let nhanNgan = String(format: "T%02d/%04d", thang, nam)
        let nhanDayDu = String(format: "Tháng %02d/%04d", thang, nam)
        let laRealtime = (cheDoDoanhThu == .realtime)

        nutChonThang.isHidden = laRealtime
        let cfgIcon = UIImage.SymbolConfiguration(pointSize: 10.5, weight: .semibold)
        if laHienTai {
            nutChonThang.setImage(UIImage(systemName: "calendar", withConfiguration: cfgIcon), for: .normal)
            nutChonThang.setTitle(" \(nhanNgan) ▾", for: .normal)
            nutChonThang.backgroundColor = BangMauBCTD.nenThe
            nutChonThang.tintColor = BangMauBCTD.chuPhu
            nutChonThang.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            nutChonThang.layer.borderColor = BangMauBCTD.vienDam.cgColor
            khungThongBaoThangTruoc.isHidden = true
        } else {
            nutChonThang.setImage(UIImage(systemName: "archivebox.fill", withConfiguration: cfgIcon), for: .normal)
            nutChonThang.setTitle(" \(nhanNgan) ▾", for: .normal)
            nutChonThang.backgroundColor = UIColor(red: 1.0, green: 0.95, blue: 0.82, alpha: 1.0)
            nutChonThang.tintColor = UIColor(red: 0.57, green: 0.31, blue: 0.03, alpha: 1.0)
            nutChonThang.setTitleColor(UIColor(red: 0.57, green: 0.31, blue: 0.03, alpha: 1.0), for: .normal)
            nutChonThang.layer.borderColor = BangMauBCTD.vangKhaVach.cgColor
            nhanThongBaoThangTruoc.text = "📂 Đang xem lưu trữ \(nhanDayDu) (chốt theo tháng)"
            let homNay = Date()
            let tHT = lich.component(.month, from: homNay)
            let nHT = lich.component(.year, from: homNay)
            nutVeThangHienTai.setTitle(String(format: "Về T%02d/%04d", tHT, nHT), for: .normal)
            khungThongBaoThangTruoc.isHidden = laRealtime
        }
    }

    @objc private func bamVeThangHienTai() {
        let homNay = TienIchNgay.lich.startOfDay(for: Date())
        if let khiChonThang {
            khiChonThang(homNay)
        } else {
            capNhat(cho: homNay, cheDo: cheDoDoanhThu)
        }
    }

    @objc private func bamMoMenuChonThang() {
        guard let vc = timViewControllerCha() else { return }
        let tienToDangXem = KhoDuLieu.tienToThang(cua: ngayHienTai)
        let dsThang = KhoDuLieu.dungChung.danhSachThangLuuTru()

        var cacMuc: [MucChonDMX] = dsThang.map { item in
            var phanPhu: [String] = []
            if item.laThangHienTai { phanPhu.append("Hiện tại") }
            if item.dtQuyDoiLuyKe > 0 { phanPhu.append("QĐ: \(item.dtQuyDoiLuyKe.chuoiSoGonVN)") }
            if item.soNVCoDuLieu > 0 { phanPhu.append("\(item.soNVCoDuLieu) NV") }
            if item.soMonThiDua > 0 { phanPhu.append("\(item.soMonThiDua) môn") }
            if phanPhu.isEmpty || (phanPhu.count == 1 && item.laThangHienTai) {
                phanPhu.append("Chưa có số")
            }
            let icon = item.laThangHienTai ? "📅" : "📂"
            let tieuDe = "\(icon) \(item.nhanDayDu)  •  \(phanPhu.joined(separator: " • "))"
            return MucChonDMX(tieuDe: tieuDe, dangChon: item.tienToThang == tienToDangXem) { [weak self] in
                guard let self else { return }
                if let khiChonThang = self.khiChonThang {
                    khiChonThang(item.ngayDaiDien)
                } else {
                    self.danhSachDaNapUI = nil
                    self.capNhat(cho: item.ngayDaiDien, cheDo: self.cheDoDoanhThu)
                }
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))
        vc.hienMenuChon(
            tieuDe: "Chọn tháng xem dữ liệu Lũy kế",
            thongDiep: "Dữ liệu lũy kế của nhân viên và siêu thị được lưu riêng từng tháng. Qua ngày 01 tháng mới sẽ tự động reset về 0.",
            cacMuc: cacMuc
        )
    }

    @objc private func bamMoMenuSapXep() {
        guard let vc = timViewControllerCha() else { return }
        var cacMuc: [MucChonDMX] = KieuSapXepNhanVien.allCases.map { kieu in
            MucChonDMX(tieuDe: kieu.nhan, dangChon: kieu == kieuSapXep) { [weak self] in
                guard let self = self else { return }
                self.kieuSapXep = kieu
                UserDefaults.standard.set(kieu.rawValue, forKey: Self.khoaKieuSapXepNhanVien)
                self.nutSapXep.setTitle(" \(kieu.nhanNgan)", for: .normal)
                self.danhSachDaNapUI = nil
                self.capNhat(cho: self.ngayHienTai, cheDo: self.cheDoDoanhThu)
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))
        vc.hienMenuChon(tieuDe: "Sắp xếp nhân viên", cacMuc: cacMuc)
    }

    @objc private func bamMoCaiDat() {
        khiBamMoCaiDatNV?()
    }

    @objc private func bamChiaSeAnh() {
        khiBamChiaSeAnhNV?()
    }

    func capNhat(cho ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) {
        ngayHienTai = ngay
        cheDoDoanhThu = cheDo
        capNhatHienThiNutThang(cho: ngay)
        let kho = KhoDuLieu.dungChung
        let khoaNgay = TienIchNgay.khoa.string(from: ngay)
        let ptTargetHienTai = kho.caiDat.phanTramTarget(cho: cheDo)
        if phienBanDaNapUI == kho.phienBanDuLieu,
           khoaNgayDaNapUI == khoaNgay,
           cheDoDaNapUI == cheDo,
           sapXepDaNapUI == kieuSapXep,
           abs(phanTramTargetDaNapUI - ptTargetHienTai) < 0.001,
           danhSachDaNapUI != nil {
            return
        }
        phienBanDaNapUI = kho.phienBanDuLieu
        khoaNgayDaNapUI = khoaNgay
        cheDoDaNapUI = cheDo
        sapXepDaNapUI = kieuSapXep
        phanTramTargetDaNapUI = ptTargetHienTai

        let moi = kho.tongHopNhanVien(den: ngay, sapXep: kieuSapXep, cheDo: cheDo)
        let tgInfo = kho.targetDoanhThuMoiNhanVien(
            cho: ngay,
            cheDo: cheDo,
            soNhanVien: moi.isEmpty ? nil : moi.count
        )
        targetDoanhThuSieuThi = tgInfo.targetSieuThi
        targetDoanhThuMoiNV = tgInfo.targetMoiNV
        phanTramDieuChinhTargetST = tgInfo.phanTramDieuChinh

        if tgInfo.targetMoiNV > 0.0001 {
            nhanTargetDoanhThuNV.text = "🎯 Target doanh thu: \(tgInfo.targetMoiNV.chuoiSoMotLeVN) tr"
        } else {
            nhanTargetDoanhThuNV.text = "🎯 Target doanh thu: --"
        }

        let lich = TienIchNgay.lich
        let ngaySo = lich.component(.day, from: ngay)
        let thang = lich.component(.month, from: ngay)
        if cheDo == .realtime {
            let nhanNgay = String(format: "%02d/%02d", ngaySo, thang)
            nhanTieuDe.text = "\(moi.count) NV · \(nhanNgay)"
        } else {
            let soMonThang = moi.map(\.tongMonGiao).max() ?? 0
            nhanTieuDe.text = "\(moi.count) NV · \(soMonThang) môn"
        }
        rangBuocRongBang?.constant = tongChieuRongBang

        let trong = moi.isEmpty
        khungTrong.isHidden = !trong
        cuonNgang.isHidden = trong

        danhSach = moi
        danhSachDaNapUI = moi
        capNhatThuHangTheoCot(cho: moi)
        bang.reloadData()
    }

    func gan(_ moi: [TongHopNhanVien]) {
        danhSach = moi
        danhSachDaNapUI = moi
        capNhatThuHangTheoCot(cho: moi)
        let trong = danhSach.isEmpty
        khungTrong.isHidden = !trong
        cuonNgang.isHidden = trong
        bang.reloadData()
    }

    private func capNhatThuHangTheoCot(cho ds: [TongHopNhanVien]) {
        let sxDT = ds.sorted {
            if abs($0.doanhThuQD - $1.doanhThuQD) > 0.001 { return $0.doanhThuQD > $1.doanhThuQD }
            if $0.soMonDat != $1.soMonDat { return $0.soMonDat > $1.soMonDat }
            return NhanVienQuanLy.soSanhAZ($0.nhanVien, $1.nhanVien)
        }
        let sxPTTB = ds.sorted {
            if abs($0.phanTramHTTB - $1.phanTramHTTB) > 0.001 { return $0.phanTramHTTB > $1.phanTramHTTB }
            if $0.soMonDat != $1.soMonDat { return $0.soMonDat > $1.soMonDat }
            return NhanVienQuanLy.soSanhAZ($0.nhanVien, $1.nhanVien)
        }
        hangDoanhThuTheoMa = Dictionary(uniqueKeysWithValues: sxDT.enumerated().map { ($0.element.nhanVien.maNV, $0.offset + 1) })
        hangPhanTramTBTheoMa = Dictionary(uniqueKeysWithValues: sxPTTB.enumerated().map { ($0.element.nhanVien.maNV, $0.offset + 1) })
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === cuonNgang else { return }
        let wHang = chieuRongCot.first ?? 44
        let dichMoi = max(0, scrollView.contentOffset.x - wHang)
        guard abs(dichMoi - doDichCotTenCoDinh) > 0.2 else { return }
        doDichCotTenCoDinh = dichMoi
        apDungDichCotTenCoDinh()
    }

    private func apDungDichCotTenCoDinh() {
        let tf = CGAffineTransform(translationX: doDichCotTenCoDinh, y: 0)
        let coBong: Float = doDichCotTenCoDinh > 0.5 ? 0.16 : 0
        if let vHeader = khungTenHeaderCoDinh {
            vHeader.transform = tf
            vHeader.layer.shadowOpacity = coBong
        }
        for cell in bang.visibleCells {
            if let vTen = cell.contentView.viewWithTag(Self.tagCotTenCoDinh) {
                vTen.transform = tf
                vTen.layer.shadowOpacity = coBong
            }
        }
    }

    private func tinhChieuCaoDongNV(_ row: TongHopNhanVien) -> CGFloat {
        let rongTen = chieuRongCot[1] - 16
        let fontTen = fontTenNhanVien
        let rectTen = (row.nhanVien.hoTen as NSString).boundingRect(
            with: CGSize(width: rongTen, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTen],
            context: nil
        )
        let coGioCong = (cheDoDoanhThu == .luyKe) && (row.gioCongTaiST > 0.001 || row.gioCongHoTro > 0.001)
        let chuoiMa = coGioCong
            ? "id: \(row.nhanVien.maNV)\n⏱️ \(row.gioCongTaiST.chuoiSoMotLeVN)h (+\(row.gioCongHoTro.chuoiSoMotLeVN)h)"
            : "id: \(row.nhanVien.maNV)"
        let fontMaThucTe = UIFont.systemFont(ofSize: coGioCong ? 11.0 : 11.5, weight: .medium)
        let rectMa = (chuoiMa as NSString).boundingRect(
            with: CGSize(width: rongTen, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontMaThucTe],
            context: nil
        )
        return max(56, ceil(rectTen.height) + ceil(rectMa.height) + 16)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        danhSach.count
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        tinhChieuCaoDongNV(danhSach[indexPath.row])
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let cacRong = chieuRongCot
        let rongBang = tongChieuRongBang
        let caoHeader: CGFloat = 48
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongBang, height: caoHeader))
        khung.backgroundColor = BangMauBCTD.nenHeaderBang

        let laRT = (cheDoDoanhThu == .realtime)
        let tieuDe: [String] = laRT
            ? ["HẠNG", "NHÂN VIÊN", "SL", "DT QUY\nĐỔI", "% HT\nDT", "DT QĐ\nK.VAY", "% TỈ\nTRỌNG"]
            : ["HẠNG", "NHÂN VIÊN\n(CHẠM XEM SK)", "% TỈ\nTRỌNG", "DT QUY\nĐỔI", "% HT\nDT", "% HT\nTB", "SL", "MÔN\nĐẠT", "GIỜ\nTẠI ST", "GIỜ\nHỖ TRỢ", "DT\nK.VAY"]

        var xHienTai: CGFloat = 0
        var vCotTenSticky: UIView?
        for (i, chu) in tieuDe.enumerated() {
            let w = cacRong[i]
            if i == 1 {
                let hopTen = UIView(frame: CGRect(x: xHienTai, y: 0, width: w, height: caoHeader))
                hopTen.tag = Self.tagCotTenCoDinh
                hopTen.backgroundColor = BangMauBCTD.nenHeaderBang
                hopTen.layer.zPosition = 20
                hopTen.layer.shadowColor = UIColor.black.cgColor
                hopTen.layer.shadowOffset = CGSize(width: 3, height: 0)
                hopTen.layer.shadowRadius = 4
                hopTen.layer.shadowOpacity = doDichCotTenCoDinh > 0.5 ? 0.16 : 0
                hopTen.transform = CGAffineTransform(translationX: doDichCotTenCoDinh, y: 0)

                let nhan = UILabel(frame: CGRect(x: 8, y: 2, width: w - 12, height: caoHeader - 5))
                nhan.text = chu
                nhan.font = .systemFont(ofSize: 9.5, weight: .bold)
                nhan.textColor = .white
                nhan.textAlignment = .left
                nhan.numberOfLines = 0
                nhan.lineBreakMode = .byWordWrapping
                nhan.adjustsFontSizeToFitWidth = true
                nhan.minimumScaleFactor = 0.78
                hopTen.addSubview(nhan)

                let vachPhai = UIView(frame: CGRect(x: w - 0.5, y: 0, width: 0.5, height: caoHeader))
                vachPhai.backgroundColor = UIColor.white.withAlphaComponent(0.18)
                hopTen.addSubview(vachPhai)

                let vachDuoiTen = UIView(frame: CGRect(x: 0, y: caoHeader - 2.5, width: w, height: 2.5))
                vachDuoiTen.backgroundColor = BangMauBCTD.vangChuDao
                hopTen.addSubview(vachDuoiTen)

                vCotTenSticky = hopTen
                khung.addSubview(hopTen)
            } else {
                let nhan = UILabel(frame: CGRect(x: xHienTai + 3, y: 2, width: w - 6, height: caoHeader - 5))
                nhan.text = chu
                nhan.font = .systemFont(ofSize: 9.5, weight: .bold)
                nhan.textColor = (i == 3 || i == 4 || (!laRT && (i == 7 || i == 8 || i == 9))) ? BangMauBCTD.vangChuDao : .white
                nhan.numberOfLines = 0
                nhan.lineBreakMode = .byWordWrapping
                nhan.adjustsFontSizeToFitWidth = true
                nhan.minimumScaleFactor = 0.76
                if laRT {
                    nhan.textAlignment = (i == 0 || i == 4) ? .center : .right
                } else {
                    nhan.textAlignment = (i == 0 || i == 4 || i == 5 || i == 7) ? .center : .right
                }
                khung.addSubview(nhan)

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
        }
        return khung
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ma = "DongTongHopNV8Cot"
        let cell = tableView.dequeueReusableCell(withIdentifier: ma) ?? UITableViewCell(style: .default, reuseIdentifier: ma)
        cell.selectionStyle = .default
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        let row = danhSach[indexPath.row]
        let caoDong = tinhChieuCaoDongNV(row)
        let tongNV = danhSach.count
        let (soTop, soBottom) = KhoDuLieu.soLuongTopBottom(tongNV: tongNV)
        let hang = indexPath.row + 1
        let laTop3 = soTop > 0 && hang <= soTop
        let viTriTuCuoi = tongNV - 1 - indexPath.row // 0 = cuối bảng, 1 = áp chót, 2 = thứ 3 từ dưới lên
        let laBottom3 = (!laTop3) && (soBottom > 0) && (viTriTuCuoi < soBottom)
        let cacRong = chieuRongCot
        let rongBang = tongChieuRongBang
        let laRT = (cheDoDoanhThu == .realtime)

        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongBang, height: caoDong))
        let laToiNeon = BangMauBCTD.laToiNeon && (tableView.window != nil)
        if laTop3 {
            if laToiNeon {
                switch hang {
                case 1:
                    khung.backgroundColor = UIColor(red: 0.22, green: 0.19, blue: 0.11, alpha: 1.0) // Dark Gold Tint (Top 1)
                case 2:
                    khung.backgroundColor = UIColor(red: 0.08, green: 0.19, blue: 0.18, alpha: 1.0) // Dark Emerald Tint (Top 2)
                default:
                    khung.backgroundColor = UIColor(red: 0.22, green: 0.15, blue: 0.11, alpha: 1.0) // Dark Amber Tint (Top 3)
                }
            } else {
                switch hang {
                case 1:
                    khung.backgroundColor = UIColor(red: 0.988, green: 0.976, blue: 0.808, alpha: 1.0) // #FCF9CE (Top 1)
                case 2:
                    khung.backgroundColor = UIColor(red: 0.945, green: 0.973, blue: 0.965, alpha: 1.0) // #F1F8F6 (Top 2)
                default:
                    khung.backgroundColor = UIColor(red: 0.988, green: 0.937, blue: 0.863, alpha: 1.0) // #FCEFDC (Top 3)
                }
            }
        } else if laBottom3 {
            if laToiNeon {
                switch viTriTuCuoi {
                case 2:
                    khung.backgroundColor = UIColor(red: 0.18, green: 0.10, blue: 0.15, alpha: 1.0) // Soft Dark Rose (Hạng N-2)
                case 1:
                    khung.backgroundColor = UIColor(red: 0.23, green: 0.10, blue: 0.14, alpha: 1.0) // Medium Dark Rose (Hạng N-1)
                default:
                    khung.backgroundColor = UIColor(red: 0.29, green: 0.10, blue: 0.13, alpha: 1.0) // Deep Dark Crimson (Cuối bảng)
                }
            } else {
                switch viTriTuCuoi {
                case 2:
                    khung.backgroundColor = UIColor(red: 0.992, green: 0.953, blue: 0.949, alpha: 1.0) // #FDF3F2 (Hạng N-2)
                case 1:
                    khung.backgroundColor = UIColor(red: 0.980, green: 0.902, blue: 0.906, alpha: 1.0) // #FAE6E7 (Hạng N-1)
                default:
                    khung.backgroundColor = UIColor(red: 0.976, green: 0.827, blue: 0.824, alpha: 1.0) // #F9D3D2 (Cuối bảng)
                }
            }
        } else {
            khung.backgroundColor = (indexPath.row % 2 == 1) ? BangMauBCTD.nenThePhu : BangMauBCTD.nenThe
        }

        let vachTrai = UIView(frame: CGRect(x: 0, y: 0, width: 4, height: caoDong))
        if laTop3 {
            switch hang {
            case 1: vachTrai.backgroundColor = UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1.0)
            case 2: vachTrai.backgroundColor = UIColor(red: 0.06, green: 0.72, blue: 0.51, alpha: 1.0)
            default: vachTrai.backgroundColor = UIColor(red: 0.92, green: 0.35, blue: 0.05, alpha: 1.0)
            }
        } else if laBottom3 {
            switch viTriTuCuoi {
            case 2: vachTrai.backgroundColor = UIColor(red: 0.97, green: 0.44, blue: 0.44, alpha: 1.0)
            case 1: vachTrai.backgroundColor = UIColor(red: 0.94, green: 0.27, blue: 0.27, alpha: 1.0)
            default: vachTrai.backgroundColor = UIColor(red: 0.73, green: 0.11, blue: 0.11, alpha: 1.0)
            }
        } else {
            vachTrai.backgroundColor = BangMauBCTD.indigoChuDao.withAlphaComponent(0.45)
        }
        khung.addSubview(vachTrai)
        cell.contentView.addSubview(khung)

        let fontDongNhat = UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        let fontChuDongNhat = UIFont.systemFont(ofSize: 12.5, weight: .bold)

        func nhanTopBottom(choHang hangCot: Int?) -> (chu: String, laTop: Bool)? {
            guard let h = hangCot, h >= 1 else { return nil }
            if soTop > 0 && h <= soTop { return ("TOP \(h)", true) }
            if soBottom > 0 && h > tongNV - soBottom { return ("BOTTOM", false) }
            return nil
        }

        func themOThongSoKemBadge(
            rect: CGRect,
            giaTri: String,
            mauGiaTri: UIColor,
            badge: (chu: String, laTop: Bool)?
        ) {
            guard let b = badge else {
                let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                lb.text = giaTri
                lb.font = fontDongNhat
                lb.textColor = mauGiaTri
                lb.textAlignment = .right
                lb.numberOfLines = 1
                lb.lineBreakMode = .byClipping
                lb.adjustsFontSizeToFitWidth = true
                lb.minimumScaleFactor = 0.68
                khung.addSubview(lb)
                return
            }
            let rongPill: CGFloat = b.laTop ? 30 : 38
            let caoPill: CGFloat = 13
            let yPill = rect.minY + max(4, (rect.height - (caoPill + 18)) / 2.0)
            let pill = UILabel(frame: CGRect(x: rect.maxX - rongPill - 4, y: yPill, width: rongPill, height: caoPill))
            pill.text = b.chu
            pill.font = .systemFont(ofSize: 7.0, weight: .heavy)
            pill.textColor = .white
            pill.textAlignment = .center
            pill.backgroundColor = b.laTop
                ? UIColor(red: 0.06, green: 0.54, blue: 0.33, alpha: 1.0)
                : UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
            pill.layer.cornerRadius = caoPill / 2.0
            pill.clipsToBounds = true
            khung.addSubview(pill)

            let lb = UILabel(frame: CGRect(x: rect.minX + 4, y: pill.frame.maxY + 2, width: rect.width - 8, height: 18))
            lb.text = giaTri
            lb.font = UIFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .bold)
            lb.textColor = mauGiaTri
            lb.textAlignment = .right
            lb.numberOfLines = 1
            lb.lineBreakMode = .byClipping
            lb.adjustsFontSizeToFitWidth = true
            lb.minimumScaleFactor = 0.68
            khung.addSubview(lb)
        }

        let maNV = row.nhanVien.maNV
        let badgeDT = nhanTopBottom(choHang: hangDoanhThuTheoMa[maNV])
        let badgePTTB = row.tongMonGiao > 0 ? nhanTopBottom(choHang: hangPhanTramTBTheoMa[maNV]) : nil
        let mauNenDong = khung.backgroundColor ?? BangMauBCTD.nenThe
        let dungChuToiTrenNenSang = (laTop3 || laBottom3) && !laToiNeon
        let mauChuChinhDong = dungChuToiTrenNenSang ? UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1.0) : BangMauBCTD.chuChinh
        let mauChuPhuDong = dungChuToiTrenNenSang ? UIColor(red: 0.34, green: 0.40, blue: 0.50, alpha: 1.0) : BangMauBCTD.chuPhu
        var vCotTenStickyCell: UIView?

        func taoCotTenSticky(x: CGFloat, w: CGFloat, coGioCong: Bool) -> UIView {
            let hopTen = UIView(frame: CGRect(x: x, y: 0, width: w, height: caoDong))
            hopTen.tag = Self.tagCotTenCoDinh
            hopTen.backgroundColor = mauNenDong
            hopTen.layer.zPosition = 20
            hopTen.layer.shadowColor = UIColor.black.cgColor
            hopTen.layer.shadowOffset = CGSize(width: 3, height: 0)
            hopTen.layer.shadowRadius = 4
            hopTen.layer.shadowOpacity = doDichCotTenCoDinh > 0.5 ? 0.16 : 0
            hopTen.transform = CGAffineTransform(translationX: doDichCotTenCoDinh, y: 0)

            let rongTen = w - 16
            let fontTen = fontTenNhanVien
            let rectTen = (row.nhanVien.hoTen as NSString).boundingRect(
                with: CGSize(width: rongTen, height: CGFloat.greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: fontTen],
                context: nil
            )
            let caoTen = max(dangXuatAnh ? 24 : 20, ceil(rectTen.height))
            let caoMa = max(18, caoDong - caoTen - 12)

            let lbTen = UILabel(frame: CGRect(x: 8, y: 5, width: rongTen, height: caoTen))
            lbTen.text = row.nhanVien.hoTen
            lbTen.font = fontTen
            lbTen.textColor = mauChuChinhDong
            lbTen.numberOfLines = 0
            lbTen.lineBreakMode = .byWordWrapping
            lbTen.adjustsFontSizeToFitWidth = false

            let lbMa = UILabel(frame: CGRect(x: 8, y: 5 + caoTen + 2, width: rongTen, height: caoMa))
            if coGioCong && (row.gioCongTaiST > 0.001 || row.gioCongHoTro > 0.001) {
                lbMa.text = "id: \(row.nhanVien.maNV)\n⏱️ \(row.gioCongTaiST.chuoiSoMotLeVN)h (+\(row.gioCongHoTro.chuoiSoMotLeVN)h)"
                lbMa.font = .systemFont(ofSize: 11.0, weight: .medium)
            } else {
                lbMa.text = "id: \(row.nhanVien.maNV)"
                lbMa.font = .systemFont(ofSize: 11.5, weight: .medium)
            }
            lbMa.textColor = mauChuPhuDong
            lbMa.numberOfLines = 0
            lbMa.lineBreakMode = .byWordWrapping
            lbMa.adjustsFontSizeToFitWidth = false

            let vachPhai = UIView(frame: CGRect(x: w - 0.5, y: 0, width: 0.5, height: caoDong))
            vachPhai.backgroundColor = .separator

            hopTen.addSubview(lbTen)
            hopTen.addSubview(lbMa)
            hopTen.addSubview(vachPhai)
            return hopTen
        }

        var x: CGFloat = 0
        for i in 0..<cacRong.count {
            let w = cacRong[i]
            let rect = CGRect(x: x, y: 0, width: w, height: caoDong)

            if laRT {
                switch i {
                case 0: // HẠNG
                    let lb = UILabel(frame: rect.insetBy(dx: 2, dy: 2))
                    lb.text = KhoDuLieu.huyChuongHang(hang, gioiHanTop: soTop)
                    lb.font = fontDongNhat
                    lb.textColor = mauChuChinhDong
                    lb.textAlignment = .center
                    lb.numberOfLines = 1
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.72
                    khung.addSubview(lb)
                case 1: // NHÂN VIÊN (Cố định khi trượt ngang)
                    let hopTen = taoCotTenSticky(x: x, w: w, coGioCong: false)
                    vCotTenStickyCell = hopTen
                    khung.addSubview(hopTen)
                case 2: // SỐ LƯỢNG
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = row.soLuongDon.chuoiSoNguyenVN
                    lb.font = fontDongNhat
                    lb.textColor = row.soLuongDon < 0 ? .systemRed : mauChuChinhDong
                    lb.textAlignment = .right
                    lb.numberOfLines = 1
                    lb.lineBreakMode = .byClipping
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.70
                    khung.addSubview(lb)
                case 3: // DOANH THU QĐ (có nút TOP/BOTTOM)
                    let mauDT = row.doanhThuQD < 0 ? UIColor.systemRed : UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
                    themOThongSoKemBadge(rect: rect, giaTri: row.doanhThuQD.chuoiSoLieu, mauGiaTri: mauDT, badge: badgeDT)
                case 4: // % HT DOANH THU (không điền nút TOP/BOTTOM)
                    if targetDoanhThuMoiNV > 0.0001 {
                        let ptHTDT = (row.doanhThuQD / targetDoanhThuMoiNV) * 100.0
                        let pill = UILabel(frame: rect.insetBy(dx: 4, dy: max(8, (caoDong - 26) / 2)))
                        pill.text = String(format: "%.1f%%", ptHTDT)
                        pill.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
                        pill.textAlignment = .center
                        pill.numberOfLines = 1
                        pill.lineBreakMode = .byClipping
                        pill.adjustsFontSizeToFitWidth = true
                        pill.minimumScaleFactor = 0.68
                        pill.layer.cornerRadius = 7
                        pill.clipsToBounds = true
                        if ptHTDT >= 100.0 {
                            pill.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.16)
                            pill.textColor = UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
                        } else if ptHTDT >= 80.0 {
                            pill.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.16)
                            pill.textColor = UIColor(red: 0.72, green: 0.36, blue: 0.04, alpha: 1)
                        } else {
                            pill.backgroundColor = UIColor.systemRed.withAlphaComponent(0.14)
                            pill.textColor = UIColor(red: 0.78, green: 0.14, blue: 0.14, alpha: 1)
                        }
                        khung.addSubview(pill)
                    } else {
                        let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                        lb.text = "--"
                        lb.font = fontDongNhat
                        lb.textColor = .secondaryLabel
                        lb.textAlignment = .center
                        khung.addSubview(lb)
                    }
                case 5: // DT QĐ KHOẢN VAY
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = row.dtQDKhoanVay > 0 ? row.dtQDKhoanVay.chuoiSoLieu : "0"
                    lb.font = fontDongNhat
                    lb.textColor = mauChuPhuDong
                    lb.textAlignment = .right
                    lb.numberOfLines = 1
                    lb.lineBreakMode = .byClipping
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.70
                    khung.addSubview(lb)
                case 6: // % TỈ TRỌNG
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = String(format: "%.1f%%", row.phanTramTiTrong)
                    lb.font = fontDongNhat
                    lb.textColor = row.phanTramTiTrong < 0 ? .systemRed : mauChuChinhDong
                    lb.textAlignment = .right
                    lb.numberOfLines = 1
                    lb.lineBreakMode = .byClipping
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.70
                    khung.addSubview(lb)
                default:
                    break
                }
            } else {
                switch i {
                case 0:
                    let lb = UILabel(frame: rect.insetBy(dx: 2, dy: 2))
                    lb.text = KhoDuLieu.huyChuongHang(hang, gioiHanTop: soTop)
                    lb.font = fontDongNhat
                    lb.textColor = mauChuChinhDong
                    lb.textAlignment = .center
                    lb.numberOfLines = 1
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.72
                    khung.addSubview(lb)
                case 1: // NHÂN VIÊN (Cố định khi trượt ngang)
                    let hopTen = taoCotTenSticky(x: x, w: w, coGioCong: true)
                    vCotTenStickyCell = hopTen
                    khung.addSubview(hopTen)
                case 2:
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = String(format: "%.1f%%", row.phanTramTiTrong)
                    lb.font = fontDongNhat
                    lb.textColor = row.phanTramTiTrong < 0 ? .systemRed : mauChuChinhDong
                    lb.textAlignment = .right
                    lb.numberOfLines = 1
                    lb.lineBreakMode = .byClipping
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.70
                    khung.addSubview(lb)
                case 3: // DOANH THU QĐ (có nút TOP/BOTTOM)
                    let mauDT = row.doanhThuQD < 0 ? UIColor.systemRed : UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
                    themOThongSoKemBadge(rect: rect, giaTri: row.doanhThuQD.chuoiSoLieu, mauGiaTri: mauDT, badge: badgeDT)
                case 4: // % HT DOANH THU (không điền nút TOP/BOTTOM)
                    if targetDoanhThuMoiNV > 0.0001 {
                        let ptHTDT = (row.doanhThuQD / targetDoanhThuMoiNV) * 100.0
                        let pill = UILabel(frame: rect.insetBy(dx: 4, dy: max(8, (caoDong - 26) / 2)))
                        pill.text = String(format: "%.1f%%", ptHTDT)
                        pill.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
                        pill.textAlignment = .center
                        pill.numberOfLines = 1
                        pill.lineBreakMode = .byClipping
                        pill.adjustsFontSizeToFitWidth = true
                        pill.minimumScaleFactor = 0.68
                        pill.layer.cornerRadius = 7
                        pill.clipsToBounds = true
                        if ptHTDT >= 100.0 {
                            pill.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.16)
                            pill.textColor = UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
                        } else if ptHTDT >= 80.0 {
                            pill.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.16)
                            pill.textColor = UIColor(red: 0.72, green: 0.36, blue: 0.04, alpha: 1)
                        } else {
                            pill.backgroundColor = UIColor.systemRed.withAlphaComponent(0.14)
                            pill.textColor = UIColor(red: 0.78, green: 0.14, blue: 0.14, alpha: 1)
                        }
                        khung.addSubview(pill)
                    } else {
                        let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                        lb.text = "--"
                        lb.font = fontDongNhat
                        lb.textColor = .secondaryLabel
                        lb.textAlignment = .center
                        khung.addSubview(lb)
                    }
                case 5: // % HT TB (% HOÀN THÀNH THI ĐUA — có nút TOP/BOTTOM)
                    if row.tongMonGiao > 0 {
                        themOThongSoKemBadge(rect: rect, giaTri: String(format: "%.1f%%", row.phanTramHTTB), mauGiaTri: mauChuChinhDong, badge: badgePTTB)
                    } else {
                        let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                        lb.text = "--"
                        lb.font = fontDongNhat
                        lb.textColor = .secondaryLabel
                        lb.textAlignment = .center
                        khung.addSubview(lb)
                    }
                case 6:
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = row.soLuongDon.chuoiSoNguyenVN
                    lb.font = fontDongNhat
                    lb.textColor = row.soLuongDon < 0 ? .systemRed : mauChuPhuDong
                    lb.textAlignment = .right
                    lb.numberOfLines = 1
                    lb.lineBreakMode = .byClipping
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.70
                    khung.addSubview(lb)
                case 7: // SỐ MÔN ĐẠT (không điền nút TOP/BOTTOM)
                    let pill = UILabel(frame: rect.insetBy(dx: 4, dy: max(8, (caoDong - 26) / 2)))
                    pill.text = "🏆 \(row.soMonDat)/\(row.tongMonGiao)"
                    pill.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
                    pill.textAlignment = .center
                    pill.numberOfLines = 1
                    pill.lineBreakMode = .byClipping
                    pill.adjustsFontSizeToFitWidth = true
                    pill.minimumScaleFactor = 0.70
                    pill.layer.cornerRadius = 7
                    pill.clipsToBounds = true
                    pill.backgroundColor = row.soMonDat > 0 ? UIColor.systemGreen.withAlphaComponent(0.16) : UIColor.systemRed.withAlphaComponent(0.14)
                    pill.textColor = row.soMonDat > 0 ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1) : UIColor(red: 0.78, green: 0.14, blue: 0.14, alpha: 1)
                    khung.addSubview(pill)
                case 8: // GIỜ CÔNG TẠI ST LÀM VIỆC
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = row.gioCongTaiST > 0.001 ? "\(row.gioCongTaiST.chuoiSoMotLeVN)h" : "0,0h"
                    lb.font = fontDongNhat
                    lb.textColor = row.gioCongTaiST > 0.001
                        ? UIColor(red: 0.05, green: 0.44, blue: 0.72, alpha: 1)
                        : .secondaryLabel
                    lb.textAlignment = .right
                    lb.numberOfLines = 1
                    lb.lineBreakMode = .byClipping
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.70
                    khung.addSubview(lb)
                case 9: // GIỜ CÔNG HỖ TRỢ ST KHÁC
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = row.gioCongHoTro > 0.001 ? "\(row.gioCongHoTro.chuoiSoMotLeVN)h" : "0,0h"
                    lb.font = fontDongNhat
                    lb.textColor = row.gioCongHoTro > 0.001
                        ? UIColor(red: 0.56, green: 0.24, blue: 0.82, alpha: 1)
                        : .secondaryLabel
                    lb.textAlignment = .right
                    lb.numberOfLines = 1
                    lb.lineBreakMode = .byClipping
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.70
                    khung.addSubview(lb)
                case 10: // DT KHOẢN VAY
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = row.dtQDKhoanVay > 0 ? row.dtQDKhoanVay.chuoiSoLieu : "0"
                    lb.font = fontDongNhat
                    lb.textColor = mauChuPhuDong
                    lb.textAlignment = .right
                    lb.numberOfLines = 1
                    lb.lineBreakMode = .byClipping
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.70
                    khung.addSubview(lb)
                default:
                    break
                }
            }

            x += w
            if i != 1 && i < cacRong.count - 1 {
                let vach = UIView(frame: CGRect(x: x, y: 0, width: 0.5, height: caoDong))
                vach.backgroundColor = .separator
                khung.addSubview(vach)
            }
        }
        if let vSticky = vCotTenStickyCell {
            khung.bringSubviewToFront(vSticky)
        }

        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < danhSach.count else { return }
        khiChonNhanVien?(danhSach[indexPath.row])
    }

    // MARK: - Xuất Ảnh Bảng Xếp Hạng Tổng Hợp Nhân Viên (Đồng bộ 100% mẫu VPS DMX)

    func taoAnhBaoCaoNhanVien(
        ngay: Date,
        cheDo: LoaiCheDoDoanhThu? = nil,
        thongTinDonVi: String = "",
        capNhatLuc: String = ""
    ) -> UIImage? {
        let cheDoXuat = cheDo ?? cheDoDoanhThu
        let laRT = (cheDoXuat == .realtime)
        let ds = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: kieuSapXep, cheDo: cheDoXuat)
        let tgInfo = KhoDuLieu.dungChung.targetDoanhThuMoiNhanVien(
            cho: ngay,
            cheDo: cheDoXuat,
            soNhanVien: ds.isEmpty ? nil : ds.count
        )
        let targetMoiNV = tgInfo.targetMoiNV
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let soMonThang = KhoDuLieu.dungChung.danhSachMatHangThang(den: ngay, cheDo: cheDoXuat).count
        let tenDonVi = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let tenDonViUpper = tenDonVi.isEmpty ? "ĐIỆN MÁY XANH" : tenDonVi.uppercased()

        let tongDTQD = ds.reduce(0.0) { $0 + $1.doanhThuQD }
        let tongDon = ds.reduce(0.0) { $0 + $1.soLuongDon }
        let tongVay = ds.reduce(0.0) { $0 + $1.dtQDKhoanVay }
        let tongGioCongST = ds.reduce(0.0) { $0 + $1.gioCongTaiST }
        let tongGioCongHT = ds.reduce(0.0) { $0 + $1.gioCongHoTro }
        let tbHT = ds.isEmpty ? 0.0 : (ds.reduce(0.0) { $0 + $1.phanTramHTTB } / Double(ds.count))

        // Xếp hạng từng cột DT QĐ và % HT TB
        var rankDT: [String: Int] = [:]
        for (i, nv) in ds.sorted(by: { $0.doanhThuQD > $1.doanhThuQD }).enumerated() {
            rankDT[nv.nhanVien.maNV] = i + 1
        }
        var rankPTTB: [String: Int] = [:]
        let dsCoMon = ds.filter { $0.tongMonGiao > 0 }.sorted(by: { $0.phanTramHTTB > $1.phanTramHTTB })
        for (i, nv) in dsCoMon.enumerated() {
            rankPTTB[nv.nhanVien.maNV] = i + 1
        }

        let (soTop, soBottom) = KhoDuLieu.soLuongTopBottom(tongNV: ds.count)
        let ghiChuTopBot: String
        if soTop > 0 && soBottom > 0 {
            ghiChuTopBot = "Đánh dấu nổi bật TOP \(soTop) dẫn đầu & BOTTOM \(soBottom) cuối bảng"
        } else if soTop > 0 {
            ghiChuTopBot = "Đánh dấu nổi bật TOP \(soTop) dẫn đầu"
        } else {
            ghiChuTopBot = "Bảng tổng hợp xếp hạng nhân viên"
        }

        struct CotXuat {
            let key: String
            let tieuDe: String
            let w: CGFloat
            let align: NSTextAlignment
            let highlight: Bool
        }
        let cols: [CotXuat] = laRT
            ? [
                CotXuat(key: "rank", tieuDe: "HẠNG", w: 62, align: .center, highlight: false),
                CotXuat(key: "name", tieuDe: "NHÂN VIÊN", w: 286, align: .left, highlight: false),
                CotXuat(key: "sl", tieuDe: "SỐ LƯỢNG", w: 106, align: .right, highlight: false),
                CotXuat(key: "dt", tieuDe: "DOANH THU\nQUY ĐỔI", w: 172, align: .right, highlight: true),
                CotXuat(key: "ptdt", tieuDe: "% HOÀN THÀNH\nDOANH THU", w: 146, align: .center, highlight: true),
                CotXuat(key: "vay", tieuDe: "DT QUY ĐỔI\nKHOẢN VAY", w: 146, align: .right, highlight: false),
                CotXuat(key: "titrong", tieuDe: "% TỈ TRỌNG", w: 110, align: .right, highlight: false)
            ]
            : [
                CotXuat(key: "rank", tieuDe: "HẠNG", w: 58, align: .center, highlight: false),
                CotXuat(key: "name", tieuDe: "NHÂN VIÊN", w: 264, align: .left, highlight: false),
                CotXuat(key: "titrong", tieuDe: "% TỈ TRỌNG", w: 88, align: .right, highlight: false),
                CotXuat(key: "dt", tieuDe: "DOANH THU\nQUY ĐỔI", w: 146, align: .right, highlight: true),
                CotXuat(key: "ptdt", tieuDe: "% HOÀN THÀNH\nDOANH THU", w: 116, align: .center, highlight: true),
                CotXuat(key: "pttb", tieuDe: "% HOÀN THÀNH\nTRUNG BÌNH", w: 138, align: .center, highlight: false),
                CotXuat(key: "sl", tieuDe: "SỐ LƯỢNG", w: 84, align: .right, highlight: false),
                CotXuat(key: "mon", tieuDe: "SỐ MÔN ĐẠT", w: 116, align: .center, highlight: true),
                CotXuat(key: "giost", tieuDe: "GIỜ CÔNG\nTẠI SIÊU THỊ", w: 104, align: .right, highlight: true),
                CotXuat(key: "gioht", tieuDe: "GIỜ CÔNG\nHỖ TRỢ", w: 104, align: .right, highlight: true),
                CotXuat(key: "vay", tieuDe: "DOANH THU\nKHOẢN VAY", w: 106, align: .right, highlight: false)
            ]

        let pad: CGFloat = 20
        let cw: CGFloat = cols.reduce(0) { $0 + $1.w }
        let wAnh: CGFloat = cw + pad * 2
        let bannerH: CGFloat = 96
        let summaryH: CGFloat = 42
        let headerH: CGFloat = 50
        let rowH: CGFloat = 58
        let tableH: CGFloat = ds.isEmpty ? 96 : (headerH + CGFloat(ds.count) * rowH)
        let footerH: CGFloat = 34
        let hAnh: CGFloat = bannerH + 14 + summaryH + 12 + tableH + 14 + footerH

        let khungBaoCao = UIView(frame: CGRect(x: 0, y: 0, width: wAnh, height: hAnh))
        khungBaoCao.backgroundColor = UIColor(red: 0.957, green: 0.965, blue: 0.980, alpha: 1.0) // #F4F6FA
        khungBaoCao.overrideUserInterfaceStyle = .light

        // 1. Banner gradient xanh ĐMX + vạch vàng đáy + pill bên phải
        let banner = UIView(frame: CGRect(x: 0, y: 0, width: wAnh, height: bannerH))
        let grad = CAGradientLayer()
        grad.frame = banner.bounds
        grad.colors = [
            UIColor(red: 0.043, green: 0.231, blue: 0.549, alpha: 1.0).cgColor, // #0B3B8C
            UIColor(red: 0.118, green: 0.337, blue: 0.773, alpha: 1.0).cgColor  // #1E56C5
        ]
        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
        banner.layer.addSublayer(grad)

        let vachVangBanner = UIView(frame: CGRect(x: 0, y: bannerH - 4, width: wAnh, height: 4))
        vachVangBanner.backgroundColor = UIColor(red: 0.980, green: 0.800, blue: 0.082, alpha: 1.0) // #FACC15
        banner.addSubview(vachVangBanner)

        let pillW: CGFloat = 132
        let pillH: CGFloat = 32
        let pillBanner = UILabel(frame: CGRect(x: wAnh - pad - pillW, y: 20, width: pillW, height: pillH))
        pillBanner.text = laRT ? "NV REALTIME" : "NV LŨY KẾ"
        pillBanner.font = .systemFont(ofSize: 13.5, weight: .heavy)
        pillBanner.textColor = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0)
        pillBanner.textAlignment = .center
        pillBanner.backgroundColor = laRT
            ? UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1.0) // #F59E0B
            : UIColor(red: 0.980, green: 0.800, blue: 0.082, alpha: 1.0) // #FACC15
        pillBanner.layer.cornerRadius = pillH / 2.0
        pillBanner.clipsToBounds = true
        banner.addSubview(pillBanner)

        let maxTitleW = wAnh - pad * 2 - pillW - 16
        let lbKicker = UILabel(frame: CGRect(x: pad, y: 12, width: maxTitleW, height: 16))
        lbKicker.text = "\(tenDonViUpper)  •  \(cheDoXuat.tieuDe.uppercased())  •  NGÀY \(ngayStr)\(capNhatLuc.isEmpty ? "" : "  •  Cập nhật: \(capNhatLuc)")"
        lbKicker.font = .systemFont(ofSize: 11.5, weight: .bold)
        lbKicker.textColor = UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1.0) // #BFDBFE
        banner.addSubview(lbKicker)

        let lbTitle = UILabel(frame: CGRect(x: pad, y: 31, width: maxTitleW, height: 28))
        lbTitle.text = laRT
            ? "BẢNG DOANH THU NHÂN VIÊN — REALTIME (\(ds.count) NV)"
            : "BẢNG XẾP HẠNG NHÂN VIÊN — LŨY KẾ (\(ds.count) NV • \(soMonThang) MÔN)"
        lbTitle.font = .systemFont(ofSize: 21, weight: .heavy)
        lbTitle.textColor = .white
        banner.addSubview(lbTitle)

        let lbSub = UILabel(frame: CGRect(x: pad, y: 63, width: maxTitleW, height: 18))
        lbSub.text = targetMoiNV > 0.0001
            ? "Target doanh thu/NV: \(targetMoiNV.chuoiSoMotLeVN) tr  •  \(ghiChuTopBot)"
            : ghiChuTopBot
        lbSub.font = .systemFont(ofSize: 12.5, weight: .semibold)
        lbSub.textColor = UIColor(red: 0.878, green: 0.906, blue: 1.0, alpha: 1.0) // #E0E7FF
        banner.addSubview(lbSub)
        khungBaoCao.addSubview(banner)

        // 2. Thanh tóm tắt xanh nhạt (#EFF6FF)
        var y = bannerH + 14
        let chuTargetNV = targetMoiNV > 0.0001 ? "Target doanh thu: \(targetMoiNV.chuoiSoMotLeVN) tr" : "Target doanh thu: --"
        let chuTomTat = laRT
            ? "\(chuTargetNV)  •  Tổng DT QĐ (Realtime): \(tongDTQD.chuoiSoGonVN)  •  Tổng SL: \(tongDon.chuoiSoNguyenVN)  •  DT QĐ Vay: \(tongVay.chuoiSoGonVN)"
            : "\(chuTargetNV)  •  Tổng DT QĐ: \(tongDTQD.chuoiSoGonVN)  •  Tổng đơn: \(tongDon.chuoiSoNguyenVN)  •  Giờ công ST: \(tongGioCongST.chuoiSoMotLeVN)h (HT: \(tongGioCongHT.chuoiSoMotLeVN)h)  •  % HT TB: \(String(format: "%.1f%%", tbHT))"

        let hopTomTat = UIView(frame: CGRect(x: pad, y: y, width: cw, height: summaryH))
        hopTomTat.backgroundColor = UIColor(red: 0.937, green: 0.965, blue: 1.0, alpha: 1.0) // #EFF6FF
        hopTomTat.layer.cornerRadius = 10
        hopTomTat.layer.borderWidth = 1.2
        hopTomTat.layer.borderColor = UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1.0).cgColor // #BFDBFE
        let lbTomTat = UILabel(frame: CGRect(x: 14, y: 0, width: cw - 28, height: summaryH))
        lbTomTat.text = chuTomTat
        lbTomTat.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbTomTat.textColor = UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1.0) // #1D4ED8
        hopTomTat.addSubview(lbTomTat)
        khungBaoCao.addSubview(hopTomTat)

        // 3. Bảng dữ liệu bo góc chuẩn VPS
        y += summaryH + 12
        let khungBang = UIView(frame: CGRect(x: pad, y: y, width: cw, height: tableH))
        khungBang.backgroundColor = .white
        khungBang.layer.cornerRadius = 10
        khungBang.layer.borderWidth = 1.2
        khungBang.layer.borderColor = UIColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 1.0).cgColor // #CBD5E1
        khungBang.clipsToBounds = true
        khungBaoCao.addSubview(khungBang)

        if ds.isEmpty {
            let lbTrong = UILabel(frame: khungBang.bounds)
            lbTrong.text = "Chưa có dữ liệu doanh thu nhân viên cho ngày \(ngayStr)"
            lbTrong.font = .systemFont(ofSize: 15, weight: .semibold)
            lbTrong.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1.0)
            lbTrong.textAlignment = .center
            khungBang.addSubview(lbTrong)
        } else {
            let vHeader = UIView(frame: CGRect(x: 0, y: 0, width: cw, height: headerH))
            vHeader.backgroundColor = UIColor(red: 0.149, green: 0.420, blue: 0.914, alpha: 1.0) // #266BE9
            let vVangHdr = UIView(frame: CGRect(x: 0, y: headerH - 3, width: cw, height: 3))
            vVangHdr.backgroundColor = UIColor(red: 0.980, green: 0.800, blue: 0.082, alpha: 1.0) // #FACC15
            vHeader.addSubview(vVangHdr)

            var hx: CGFloat = 0
            for (idx, col) in cols.enumerated() {
                let lb = UILabel(frame: CGRect(x: hx + 8, y: 2, width: col.w - 16, height: headerH - 6))
                lb.text = col.tieuDe
                lb.font = .systemFont(ofSize: 11.0, weight: .heavy)
                lb.textColor = col.highlight ? UIColor(red: 0.980, green: 0.800, blue: 0.082, alpha: 1.0) : .white
                lb.textAlignment = col.align
                lb.numberOfLines = 2
                vHeader.addSubview(lb)
                hx += col.w
                if idx < cols.count - 1 {
                    let vach = UIView(frame: CGRect(x: hx, y: 0, width: 1, height: headerH - 3))
                    vach.backgroundColor = UIColor.white.withAlphaComponent(0.20)
                    vHeader.addSubview(vach)
                }
            }
            khungBang.addSubview(vHeader)

            let topAccentColors: [UIColor] = [
                UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1),
                UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: 1),
                UIColor(red: 0.922, green: 0.349, blue: 0.051, alpha: 1)
            ]
            let topBgColors: [UIColor] = [
                UIColor(red: 0.988, green: 0.976, blue: 0.808, alpha: 1),
                UIColor(red: 0.945, green: 0.973, blue: 0.965, alpha: 1),
                UIColor(red: 0.988, green: 0.937, blue: 0.863, alpha: 1)
            ]
            let topBadgeBg: [UIColor] = [
                UIColor(red: 0.996, green: 0.941, blue: 0.541, alpha: 1),
                UIColor(red: 0.820, green: 0.980, blue: 0.898, alpha: 1),
                UIColor(red: 0.996, green: 0.843, blue: 0.667, alpha: 1)
            ]
            let topBadgeFg: [UIColor] = [
                UIColor(red: 0.522, green: 0.302, blue: 0.055, alpha: 1),
                UIColor(red: 0.024, green: 0.373, blue: 0.275, alpha: 1),
                UIColor(red: 0.604, green: 0.204, blue: 0.071, alpha: 1)
            ]
            let botAccentColors: [UIColor] = [
                UIColor(red: 0.725, green: 0.110, blue: 0.110, alpha: 1),
                UIColor(red: 0.937, green: 0.267, blue: 0.267, alpha: 1),
                UIColor(red: 0.973, green: 0.443, blue: 0.443, alpha: 1)
            ]
            let botBgColors: [UIColor] = [
                UIColor(red: 0.976, green: 0.827, blue: 0.824, alpha: 1),
                UIColor(red: 0.980, green: 0.902, blue: 0.906, alpha: 1),
                UIColor(red: 0.992, green: 0.953, blue: 0.949, alpha: 1)
            ]
            let botBadgeBg: [UIColor] = [
                UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1),
                UIColor(red: 0.996, green: 0.792, blue: 0.792, alpha: 1),
                UIColor(red: 0.996, green: 0.886, blue: 0.886, alpha: 1)
            ]
            let botBadgeFg: [UIColor] = [
                .white,
                UIColor(red: 0.600, green: 0.106, blue: 0.106, alpha: 1),
                UIColor(red: 0.600, green: 0.106, blue: 0.106, alpha: 1)
            ]

            let textMain = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
            let textSub = UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1)

            func badgeChoHang(_ h: Int?) -> (chu: String, laTop: Bool)? {
                guard let h, h >= 1 else { return nil }
                if soTop > 0 && h <= soTop { return ("TOP \(h)", true) }
                if soBottom > 0 && h > ds.count - soBottom { return ("BOTTOM", false) }
                return nil
            }

            func veOThongSoNgang(trong vDong: UIView, x: CGFloat, w: CGFloat, giaTri: String, mau: UIColor, badge: (chu: String, laTop: Bool)?) {
                if let b = badge {
                    let pillW: CGFloat = b.laTop ? 44 : 54
                    let pillH: CGFloat = 20
                    let pill = UILabel(frame: CGRect(x: x + 8, y: (rowH - pillH) / 2, width: pillW, height: pillH))
                    pill.text = b.chu
                    pill.font = .systemFont(ofSize: 9.5, weight: .heavy)
                    pill.textColor = .white
                    pill.textAlignment = .center
                    pill.backgroundColor = b.laTop
                        ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1) // #15803D
                        : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1) // #DC2626
                    pill.layer.cornerRadius = pillH / 2.0
                    pill.clipsToBounds = true
                    vDong.addSubview(pill)

                    let lb = UILabel(frame: CGRect(x: pill.frame.maxX + 4, y: 0, width: max(30, x + w - pill.frame.maxX - 14), height: rowH))
                    lb.text = giaTri
                    lb.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
                    lb.textColor = mau
                    lb.textAlignment = .right
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.75
                    vDong.addSubview(lb)
                } else {
                    let lb = UILabel(frame: CGRect(x: x + 8, y: 0, width: w - 18, height: rowH))
                    lb.text = giaTri
                    lb.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
                    lb.textColor = mau
                    lb.textAlignment = .right
                    lb.adjustsFontSizeToFitWidth = true
                    lb.minimumScaleFactor = 0.75
                    vDong.addSubview(lb)
                }
            }

            for (idx, nv) in ds.enumerated() {
                let ry = headerH + CGFloat(idx) * rowH
                let hang = idx + 1
                let isTop = soTop > 0 && hang <= soTop
                let fromBottom = ds.count - 1 - idx
                let isBottom = !isTop && soBottom > 0 && fromBottom < soBottom

                let vDong = UIView(frame: CGRect(x: 0, y: ry, width: cw, height: rowH))
                if isTop {
                    vDong.backgroundColor = topBgColors[min(idx, topBgColors.count - 1)]
                } else if isBottom {
                    vDong.backgroundColor = botBgColors[min(fromBottom, botBgColors.count - 1)]
                } else {
                    vDong.backgroundColor = (idx % 2 == 1) ? UIColor(red: 0.973, green: 0.980, blue: 0.988, alpha: 1) : .white
                }

                let barLeft = UIView(frame: CGRect(x: 0, y: 0, width: 5, height: rowH))
                if isTop {
                    barLeft.backgroundColor = topAccentColors[min(idx, topAccentColors.count - 1)]
                } else if isBottom {
                    barLeft.backgroundColor = botAccentColors[min(fromBottom, botAccentColors.count - 1)]
                } else {
                    barLeft.backgroundColor = UIColor(red: 0.576, green: 0.773, blue: 0.992, alpha: 1) // #93C5FD
                }
                vDong.addSubview(barLeft)

                var cx: CGFloat = 0
                for (cIdx, col) in cols.enumerated() {
                    if cIdx > 0 {
                        let vCol = UIView(frame: CGRect(x: cx, y: 0, width: 1, height: rowH))
                        vCol.backgroundColor = UIColor(red: 0.886, green: 0.910, blue: 0.941, alpha: 1) // #E2E8F0
                        vDong.addSubview(vCol)
                    }

                    switch col.key {
                    case "rank":
                        if isTop || isBottom {
                            let pill = UILabel(frame: CGRect(x: cx + 11, y: (rowH - 26) / 2, width: col.w - 22, height: 26))
                            pill.text = "#\(hang)"
                            pill.font = .monospacedDigitSystemFont(ofSize: 13, weight: .heavy)
                            pill.textAlignment = .center
                            pill.layer.cornerRadius = 13
                            pill.clipsToBounds = true
                            if isTop {
                                pill.backgroundColor = topBadgeBg[min(idx, topBadgeBg.count - 1)]
                                pill.textColor = topBadgeFg[min(idx, topBadgeFg.count - 1)]
                            } else {
                                pill.backgroundColor = botBadgeBg[min(fromBottom, botBadgeBg.count - 1)]
                                pill.textColor = botBadgeFg[min(fromBottom, botBadgeFg.count - 1)]
                            }
                            vDong.addSubview(pill)
                        } else {
                            let lb = UILabel(frame: CGRect(x: cx, y: 0, width: col.w, height: rowH))
                            lb.text = "\(hang)"
                            lb.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
                            lb.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
                            lb.textAlignment = .center
                            vDong.addSubview(lb)
                        }
                    case "name":
                        let lbTen = UILabel(frame: CGRect(x: cx + 10, y: 8, width: col.w - 16, height: 24))
                        lbTen.text = nv.nhanVien.hoTen
                        lbTen.font = .systemFont(ofSize: 16.5, weight: .heavy)
                        lbTen.textColor = textMain
                        lbTen.numberOfLines = 1
                        lbTen.adjustsFontSizeToFitWidth = true
                        lbTen.minimumScaleFactor = 0.78
                        vDong.addSubview(lbTen)

                        let coGio = !laRT && (nv.gioCongTaiST > 0.001 || nv.gioCongHoTro > 0.001)
                        let lbSubNV = UILabel(frame: CGRect(x: cx + 10, y: 33, width: col.w - 16, height: 17))
                        lbSubNV.text = coGio
                            ? "id: \(nv.nhanVien.maNV) • \(nv.gioCongTaiST.chuoiSoMotLeVN)h (+\(nv.gioCongHoTro.chuoiSoMotLeVN)h)"
                            : "id: \(nv.nhanVien.maNV)"
                        lbSubNV.font = .systemFont(ofSize: 11.5, weight: .semibold)
                        lbSubNV.textColor = textSub
                        lbSubNV.numberOfLines = 1
                        lbSubNV.adjustsFontSizeToFitWidth = true
                        lbSubNV.minimumScaleFactor = 0.80
                        vDong.addSubview(lbSubNV)
                    case "titrong":
                        let lb = UILabel(frame: CGRect(x: cx + 6, y: 0, width: col.w - 16, height: rowH))
                        lb.text = String(format: "%.1f%%", nv.phanTramTiTrong).replacingOccurrences(of: ".", with: ",")
                        lb.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
                        lb.textColor = nv.phanTramTiTrong < 0 ? .systemRed : textMain
                        lb.textAlignment = .right
                        vDong.addSubview(lb)
                    case "dt":
                        let mauDT = nv.doanhThuQD < 0
                            ? UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1)
                            : UIColor(red: 0.078, green: 0.502, blue: 0.239, alpha: 1)
                        veOThongSoNgang(
                            trong: vDong,
                            x: cx,
                            w: col.w,
                            giaTri: nv.doanhThuQD.chuoiSoLieu,
                            mau: mauDT,
                            badge: badgeChoHang(rankDT[nv.nhanVien.maNV])
                        )
                    case "ptdt":
                        if targetMoiNV > 0.0001 {
                            let pt = (nv.doanhThuQD / targetMoiNV) * 100.0
                            let pillW = min(col.w - 16, 92)
                            let pill = UILabel(frame: CGRect(x: cx + (col.w - pillW) / 2, y: (rowH - 26) / 2, width: pillW, height: 26))
                            pill.text = String(format: "%.1f%%", pt).replacingOccurrences(of: ".", with: ",")
                            pill.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .heavy)
                            pill.textAlignment = .center
                            pill.layer.cornerRadius = 7
                            pill.clipsToBounds = true
                            if pt >= 100.0 {
                                pill.backgroundColor = UIColor(red: 0.863, green: 0.988, blue: 0.906, alpha: 1)
                                pill.textColor = UIColor(red: 0.078, green: 0.502, blue: 0.239, alpha: 1)
                            } else if pt >= 80.0 {
                                pill.backgroundColor = UIColor(red: 0.996, green: 0.953, blue: 0.780, alpha: 1)
                                pill.textColor = UIColor(red: 0.722, green: 0.361, blue: 0.039, alpha: 1)
                            } else {
                                pill.backgroundColor = UIColor(red: 0.996, green: 0.886, blue: 0.886, alpha: 1)
                                pill.textColor = UIColor(red: 0.780, green: 0.141, blue: 0.141, alpha: 1)
                            }
                            vDong.addSubview(pill)
                        } else {
                            let lb = UILabel(frame: CGRect(x: cx, y: 0, width: col.w, height: rowH))
                            lb.text = "--"
                            lb.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
                            lb.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
                            lb.textAlignment = .center
                            vDong.addSubview(lb)
                        }
                    case "pttb":
                        if nv.tongMonGiao > 0 {
                            veOThongSoNgang(
                                trong: vDong,
                                x: cx,
                                w: col.w,
                                giaTri: String(format: "%.1f%%", nv.phanTramHTTB).replacingOccurrences(of: ".", with: ","),
                                mau: textMain,
                                badge: badgeChoHang(rankPTTB[nv.nhanVien.maNV])
                            )
                        } else {
                            let lb = UILabel(frame: CGRect(x: cx, y: 0, width: col.w, height: rowH))
                            lb.text = "--"
                            lb.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
                            lb.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
                            lb.textAlignment = .center
                            vDong.addSubview(lb)
                        }
                    case "sl":
                        let lb = UILabel(frame: CGRect(x: cx + 6, y: 0, width: col.w - 16, height: rowH))
                        lb.text = nv.soLuongDon.chuoiSoNguyenVN
                        lb.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
                        lb.textColor = nv.soLuongDon < 0 ? .systemRed : (laRT ? textMain : textSub)
                        lb.textAlignment = .right
                        vDong.addSubview(lb)
                    case "mon":
                        let pillW = min(col.w - 14, 98)
                        let pill = UILabel(frame: CGRect(x: cx + (col.w - pillW) / 2, y: (rowH - 26) / 2, width: pillW, height: 26))
                        pill.text = "\(nv.soMonDat)/\(nv.tongMonGiao) môn"
                        pill.font = .monospacedDigitSystemFont(ofSize: 12, weight: .heavy)
                        pill.textAlignment = .center
                        pill.layer.cornerRadius = 7
                        pill.clipsToBounds = true
                        let ok = nv.soMonDat > 0
                        pill.backgroundColor = ok
                            ? UIColor(red: 0.863, green: 0.988, blue: 0.906, alpha: 1)
                            : UIColor(red: 0.996, green: 0.886, blue: 0.886, alpha: 1)
                        pill.textColor = ok
                            ? UIColor(red: 0.078, green: 0.502, blue: 0.239, alpha: 1)
                            : UIColor(red: 0.780, green: 0.141, blue: 0.141, alpha: 1)
                        vDong.addSubview(pill)
                    case "giost":
                        let lb = UILabel(frame: CGRect(x: cx + 6, y: 0, width: col.w - 16, height: rowH))
                        lb.text = nv.gioCongTaiST > 0.001 ? "\(nv.gioCongTaiST.chuoiSoMotLeVN)h" : "0,0h"
                        lb.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
                        lb.textColor = nv.gioCongTaiST > 0.001
                            ? UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1)
                            : UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
                        lb.textAlignment = .right
                        vDong.addSubview(lb)
                    case "gioht":
                        let lb = UILabel(frame: CGRect(x: cx + 6, y: 0, width: col.w - 16, height: rowH))
                        lb.text = nv.gioCongHoTro > 0.001 ? "\(nv.gioCongHoTro.chuoiSoMotLeVN)h" : "0,0h"
                        lb.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
                        lb.textColor = nv.gioCongHoTro > 0.001
                            ? UIColor(red: 0.486, green: 0.227, blue: 0.929, alpha: 1)
                            : UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
                        lb.textAlignment = .right
                        vDong.addSubview(lb)
                    case "vay":
                        let lb = UILabel(frame: CGRect(x: cx + 6, y: 0, width: col.w - 16, height: rowH))
                        lb.text = nv.dtQDKhoanVay > 0 ? nv.dtQDKhoanVay.chuoiSoLieu : "0"
                        lb.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
                        lb.textColor = textSub
                        lb.textAlignment = .right
                        vDong.addSubview(lb)
                    default:
                        break
                    }
                    cx += col.w
                }

                if idx < ds.count - 1 {
                    let vach = UIView(frame: CGRect(x: 0, y: rowH - 1, width: cw, height: 1))
                    vach.backgroundColor = UIColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 1)
                    vDong.addSubview(vach)
                }
                khungBang.addSubview(vDong)
            }
        }

        // 4. Footer gọn gàng (tên đơn vị bên trái, DMX-V2 bên phải)
        let yFooter = khungBang.frame.maxY + 12
        let lbFooterTrai = UILabel(frame: CGRect(x: pad + 4, y: yFooter, width: cw * 0.7, height: 18))
        lbFooterTrai.text = tenDonViUpper
        lbFooterTrai.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbFooterTrai.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
        khungBaoCao.addSubview(lbFooterTrai)

        let lbFooterPhai = UILabel(frame: CGRect(x: pad + cw * 0.7, y: yFooter, width: cw * 0.3 - 4, height: 18))
        lbFooterPhai.text = "DMX-V2"
        lbFooterPhai.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbFooterPhai.textColor = UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1)
        lbFooterPhai.textAlignment = .right
        khungBaoCao.addSubview(lbFooterPhai)

        return khungBaoCao.ketXuatAnhChuanSang(scale: 2.5)
    }
}

// MARK: - 3. Bảng Thông Số Sức Khoẻ Nhân Viên (Chuẩn mẫu 27 điểm: Doanh thu, Năng suất, Hiệu quả khai thác, Thi đua, Đơn giá, Tỷ trọng ngành hàng & Doanh thu QĐ từng tháng)
