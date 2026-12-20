import UIKit

// MARK: - Định dạng số gọn cho bảng Thi đua theo đợt (Ngày X → Y)

private enum DinhDangSoDotThiDua {
    static func chuoi(_ giaTri: Double, loai: LoaiChiTieuThiDua) -> String {
        if abs(giaTri - giaTri.rounded()) < 0.005 {
            return String(format: "%.0f", giaTri.rounded())
        }
        let s = String(format: loai == .soLuong ? "%.1f" : "%.2f", giaTri)
            .replacingOccurrences(of: ".", with: ",")
        return s
    }

    static func ngayVN(_ yyyyMMdd: String) -> String {
        guard let d = TienIchNgay.khoa.date(from: yyyyMMdd) else { return yyyyMMdd }
        let df = DateFormatter()
        df.dateFormat = "dd/MM/yyyy"
        return df.string(from: d)
    }

    static func ngayNgan(_ yyyyMMdd: String) -> String {
        guard let d = TienIchNgay.khoa.date(from: yyyyMMdd) else { return yyyyMMdd }
        let df = DateFormatter()
        df.dateFormat = "dd/MM"
        return df.string(from: d)
    }
}

// MARK: - Bảng nhúng Theo dõi Thi đua theo đợt (Ngày X → Y, hiển thị trực tiếp cạnh tab Realtime)

final class BangThiDuaKhoangNgayView: UIView, UITableViewDataSource, UITableViewDelegate {
    private let thanhDieuKhien = UIView()
    private let nutChonDot = UIButton(type: .system)
    private let nutTaoDot = UIButton(type: .system)
    private let nutSuaDot = UIButton(type: .system)
    private let nutXuatAnh = UIButton(type: .system)

    private let khungThongTin = UIView()
    private let nhanTenDot = UILabel()
    private let nhanKhoangNgay = UILabel()
    private let nhanKpiSoMon = UILabel()
    private let nhanKpiDatTarget = UILabel()
    private let nhanKpiTrungBinh = UILabel()

    private let bang = UITableView(frame: .zero, style: .plain)
    private let khungTrong = UIView()
    private let nhanTrong = UILabel()
    private let nutTaoTrong = UIButton(type: .system)

    private var ketQua: KetQuaThiDuaKhoangNgay?
    private var ngayThamChieu: Date = Date()

    var khiThayDoiDot: (() -> Void)?
    var khiChiaSeAnh: ((UIImage) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        thietLapGiaoDien()
        napDuLieu()
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    private func thietLapGiaoDien() {
        backgroundColor = .clear

        // 1. Thanh điều khiển: [🕒 Chọn đợt ▾] [+ Tạo đợt] [⚙️] [🖼️]
        thanhDieuKhien.translatesAutoresizingMaskIntoConstraints = false

        let cfgClock = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
        nutChonDot.setImage(UIImage(systemName: "clock.arrow.circlepath", withConfiguration: cfgClock), for: .normal)
        nutChonDot.setTitle(" Chọn đợt", for: .normal)
        nutChonDot.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutChonDot.titleLabel?.lineBreakMode = .byTruncatingTail
        nutChonDot.contentHorizontalAlignment = .left
        nutChonDot.backgroundColor = BangMauBCTD.nenThe
        nutChonDot.tintColor = BangMauBCTD.xanhChuDao
        nutChonDot.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutChonDot.layer.cornerRadius = 8
        nutChonDot.layer.borderWidth = 1
        nutChonDot.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutChonDot.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
        nutChonDot.addTarget(self, action: #selector(bamChonDot), for: .touchUpInside)

        let cfgPlus = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        nutTaoDot.setImage(UIImage(systemName: "plus.circle.fill", withConfiguration: cfgPlus), for: .normal)
        nutTaoDot.setTitle(" Tạo đợt", for: .normal)
        nutTaoDot.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutTaoDot.backgroundColor = BangMauBCTD.xanhChuDao
        nutTaoDot.tintColor = .white
        nutTaoDot.setTitleColor(.white, for: .normal)
        nutTaoDot.layer.cornerRadius = 8
        nutTaoDot.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
        nutTaoDot.setContentHuggingPriority(.required, for: .horizontal)
        nutTaoDot.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutTaoDot.addTarget(self, action: #selector(bamTaoDotMoi), for: .touchUpInside)

        let cfgEdit = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        nutSuaDot.setImage(UIImage(systemName: "slider.horizontal.3", withConfiguration: cfgEdit), for: .normal)
        nutSuaDot.backgroundColor = BangMauBCTD.nenThe
        nutSuaDot.tintColor = BangMauBCTD.xanhChuDao
        nutSuaDot.layer.cornerRadius = 8
        nutSuaDot.layer.borderWidth = 1
        nutSuaDot.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutSuaDot.widthAnchor.constraint(equalToConstant: 34).isActive = true
        nutSuaDot.addTarget(self, action: #selector(bamSuaDotHienTai), for: .touchUpInside)

        let cfgShare = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        nutXuatAnh.setImage(UIImage(systemName: "square.and.arrow.up", withConfiguration: cfgShare), for: .normal)
        nutXuatAnh.backgroundColor = BangMauBCTD.vangKhaPill
        nutXuatAnh.tintColor = BangMauBCTD.vangKhaChu
        nutXuatAnh.layer.cornerRadius = 8
        nutXuatAnh.layer.borderWidth = 1
        nutXuatAnh.layer.borderColor = BangMauBCTD.vangKhaVach.withAlphaComponent(0.45).cgColor
        nutXuatAnh.widthAnchor.constraint(equalToConstant: 34).isActive = true
        nutXuatAnh.addTarget(self, action: #selector(bamXuatAnh), for: .touchUpInside)

        let hangDK = UIStackView(arrangedSubviews: [nutChonDot, nutTaoDot, nutSuaDot, nutXuatAnh])
        hangDK.axis = .horizontal
        hangDK.spacing = 6
        hangDK.translatesAutoresizingMaskIntoConstraints = false
        thanhDieuKhien.addSubview(hangDK)

        // 2. Thẻ tóm tắt đợt theo dõi
        khungThongTin.backgroundColor = BangMauBCTD.nenThe
        khungThongTin.layer.cornerRadius = 12
        khungThongTin.layer.borderWidth = 1
        khungThongTin.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungThongTin.translatesAutoresizingMaskIntoConstraints = false

        nhanTenDot.font = .systemFont(ofSize: 15, weight: .heavy)
        nhanTenDot.textColor = BangMauBCTD.chuChinh
        nhanTenDot.numberOfLines = 2

        nhanKhoangNgay.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanKhoangNgay.textColor = BangMauBCTD.chuPhu
        nhanKhoangNgay.numberOfLines = 2

        let kpi1 = taoOChiSo(tieuDe: "MÔN THEO DÕI", nhanSo: nhanKpiSoMon, mauSo: BangMauBCTD.chuChinh)
        let kpi2 = taoOChiSo(tieuDe: "ĐẠT MỤC TIÊU", nhanSo: nhanKpiDatTarget, mauSo: BangMauBCTD.xanhDatChu)
        let kpi3 = taoOChiSo(tieuDe: "TB % HT", nhanSo: nhanKpiTrungBinh, mauSo: BangMauBCTD.xanhChuDao)
        let hangKpi = UIStackView(arrangedSubviews: [kpi1, kpi2, kpi3])
        hangKpi.axis = .horizontal
        hangKpi.spacing = 6
        hangKpi.distribution = .fillEqually

        let nganTT = UIStackView(arrangedSubviews: [nhanTenDot, nhanKhoangNgay, hangKpi])
        nganTT.axis = .vertical
        nganTT.spacing = 5
        nganTT.translatesAutoresizingMaskIntoConstraints = false
        khungThongTin.addSubview(nganTT)

        // 3. Bảng dữ liệu
        bang.dataSource = self
        bang.delegate = self
        bang.backgroundColor = BangMauBCTD.nenThe
        bang.layer.cornerRadius = 12
        bang.layer.borderWidth = 1
        bang.layer.borderColor = BangMauBCTD.vienThe.cgColor
        bang.separatorStyle = .none
        bang.rowHeight = 56
        if #available(iOS 15.0, *) {
            bang.sectionHeaderTopPadding = 0
        }
        bang.translatesAutoresizingMaskIntoConstraints = false

        // 4. Trạng thái trống
        khungTrong.backgroundColor = BangMauBCTD.nenThe
        khungTrong.layer.cornerRadius = 14
        khungTrong.layer.borderWidth = 1
        khungTrong.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungTrong.translatesAutoresizingMaskIntoConstraints = false

        nhanTrong.text = "Chưa có đợt theo dõi thi đua nào.\nBấm \"Tạo đợt\" để chọn khoảng ngày X → Y, chọn các môn thi đua trong tháng và đặt Target riêng (tự cộng từ Realtime)."
        nhanTrong.font = .systemFont(ofSize: 13, weight: .medium)
        nhanTrong.textColor = BangMauBCTD.chuPhu
        nhanTrong.textAlignment = .center
        nhanTrong.numberOfLines = 0

        nutTaoTrong.setTitle("+ Tạo đợt theo dõi đầu tiên", for: .normal)
        nutTaoTrong.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutTaoTrong.backgroundColor = BangMauBCTD.xanhChuDao
        nutTaoTrong.setTitleColor(.white, for: .normal)
        nutTaoTrong.layer.cornerRadius = 10
        nutTaoTrong.contentEdgeInsets = UIEdgeInsets(top: 10, left: 18, bottom: 10, right: 18)
        nutTaoTrong.addTarget(self, action: #selector(bamTaoDotMoi), for: .touchUpInside)

        let nganTrong = UIStackView(arrangedSubviews: [nhanTrong, nutTaoTrong])
        nganTrong.axis = .vertical
        nganTrong.spacing = 12
        nganTrong.alignment = .center
        nganTrong.translatesAutoresizingMaskIntoConstraints = false
        khungTrong.addSubview(nganTrong)

        [thanhDieuKhien, khungThongTin, bang, khungTrong].forEach { addSubview($0) }

        NSLayoutConstraint.activate([
            thanhDieuKhien.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            thanhDieuKhien.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            thanhDieuKhien.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            thanhDieuKhien.heightAnchor.constraint(equalToConstant: 34),

            hangDK.topAnchor.constraint(equalTo: thanhDieuKhien.topAnchor),
            hangDK.bottomAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor),
            hangDK.leadingAnchor.constraint(equalTo: thanhDieuKhien.leadingAnchor),
            hangDK.trailingAnchor.constraint(equalTo: thanhDieuKhien.trailingAnchor),

            khungThongTin.topAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor, constant: 8),
            khungThongTin.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            khungThongTin.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),

            nganTT.topAnchor.constraint(equalTo: khungThongTin.topAnchor, constant: 10),
            nganTT.bottomAnchor.constraint(equalTo: khungThongTin.bottomAnchor, constant: -10),
            nganTT.leadingAnchor.constraint(equalTo: khungThongTin.leadingAnchor, constant: 10),
            nganTT.trailingAnchor.constraint(equalTo: khungThongTin.trailingAnchor, constant: -10),

            bang.topAnchor.constraint(equalTo: khungThongTin.bottomAnchor, constant: 8),
            bang.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            bang.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            bang.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),

            khungTrong.topAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor, constant: 10),
            khungTrong.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            khungTrong.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            khungTrong.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),

            nganTrong.centerYAnchor.constraint(equalTo: khungTrong.centerYAnchor),
            nganTrong.leadingAnchor.constraint(equalTo: khungTrong.leadingAnchor, constant: 20),
            nganTrong.trailingAnchor.constraint(equalTo: khungTrong.trailingAnchor, constant: -20),
        ])
    }

    private func taoOChiSo(tieuDe: String, nhanSo: UILabel, mauSo: UIColor) -> UIView {
        let box = UIView()
        box.backgroundColor = BangMauBCTD.nenThePhu
        box.layer.cornerRadius = 8
        box.layer.borderWidth = 0.8
        box.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let lb = UILabel()
        lb.text = tieuDe
        lb.font = .systemFont(ofSize: 9, weight: .bold)
        lb.textColor = BangMauBCTD.chuMo
        lb.textAlignment = .center

        nhanSo.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nhanSo.textColor = mauSo
        nhanSo.textAlignment = .center

        let st = UIStackView(arrangedSubviews: [lb, nhanSo])
        st.axis = .vertical
        st.spacing = 2
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor, constant: 5),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -5),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 4),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -4),
        ])
        return box
    }

    func napDuLieu(ngay: Date? = nil) {
        if let ngay {
            ngayThamChieu = ngay
        }
        guard let dot = KhoDuLieu.dungChung.dotThiDuaDangChon() else {
            ketQua = nil
            nutChonDot.setTitle(" Chọn đợt (0)", for: .normal)
            khungThongTin.isHidden = true
            bang.isHidden = true
            khungTrong.isHidden = false
            nutSuaDot.isEnabled = false
            nutXuatAnh.isEnabled = false
            return
        }

        let kq = KhoDuLieu.dungChung.tongHopThiDuaKhoangNgay(dot, ngayThamChieu: Date())
        ketQua = kq

        khungThongTin.isHidden = false
        bang.isHidden = false
        khungTrong.isHidden = true
        nutSuaDot.isEnabled = true
        nutXuatAnh.isEnabled = true

        let tongDot = KhoDuLieu.dungChung.danhSachDotThiDua().count
        nutChonDot.setTitle(" \(dot.tenDot) (\(tongDot))", for: .normal)
        nhanTenDot.text = "🎯 \(dot.tenDot)"
        let trangThaiNgay = kq.daKetThuc
            ? "Đã kết thúc"
            : "Còn \(kq.soNgayConLai) ngày"
        nhanKhoangNgay.text = "📅 \(DinhDangSoDotThiDua.ngayVN(dot.ngayBatDau)) → \(DinhDangSoDotThiDua.ngayVN(dot.ngayKetThuc)) • \(trangThaiNgay) • Có số Realtime \(kq.soNgayCoSoRealtime)/\(kq.tongSoNgay) ngày"

        nhanKpiSoMon.text = "\(kq.cacDong.count) môn"
        nhanKpiDatTarget.text = "\(kq.soMonDat)/\(kq.cacDong.count)"
        nhanKpiTrungBinh.text = String(format: "%.1f%%", kq.tbPhanTramHT)

        bang.reloadData()
    }

    func moTaoDotMoi() {
        bamTaoDotMoi()
    }

    // MARK: - Actions

    @objc private func bamChonDot() {
        guard let vc = timViewControllerCha() else { return }
        let ds = KhoDuLieu.dungChung.danhSachDotThiDua()
        guard !ds.isEmpty else {
            bamTaoDotMoi()
            return
        }
        let idDangChon = KhoDuLieu.dungChung.dotThiDuaDangChon()?.id
        var cacMuc: [MucChonDMX] = ds.map { dot in
            let nhan = "\(dot.tenDot) (\(DinhDangSoDotThiDua.ngayNgan(dot.ngayBatDau))–\(DinhDangSoDotThiDua.ngayNgan(dot.ngayKetThuc)) • \(dot.danhSachMon.count) môn)"
            return MucChonDMX(tieuDe: nhan, dangChon: dot.id == idDangChon) { [weak self] in
                KhoDuLieu.dungChung.chonDotThiDua(id: dot.id)
                self?.napDuLieu()
                self?.khiThayDoiDot?()
            }
        }
        if let dangChon = KhoDuLieu.dungChung.dotThiDuaDangChon() {
            cacMuc.append(MucChonDMX(tieuDe: "🗑️ Xóa đợt \"\(dangChon.tenDot)\"", kieu: .nguyHiem) { [weak self] in
                self?.xacNhanXoaDot(dangChon)
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))
        vc.hienMenuChon(tieuDe: "Chọn đợt theo dõi thi đua", cacMuc: cacMuc)
    }

    private func xacNhanXoaDot(_ dot: DotThiDuaKhoangNgay) {
        guard let vc = timViewControllerCha() else { return }
        let ac = UIAlertController(
            title: "Xóa đợt thi đua?",
            message: "Xóa \"\(dot.tenDot)\"? Dữ liệu Realtime từng ngày vẫn giữ nguyên.",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        ac.addAction(UIAlertAction(title: "Xóa", style: .destructive) { [weak self] _ in
            KhoDuLieu.dungChung.xoaDotThiDua(id: dot.id)
            self?.napDuLieu()
            self?.khiThayDoiDot?()
        })
        vc.present(ac, animated: true)
    }

    @objc private func bamTaoDotMoi() {
        guard let vc = timViewControllerCha() else { return }
        let cauHinh = ManHinhCauHinhDotThiDuaViewController(dotSua: nil, ngayThamChieu: ngayThamChieu)
        cauHinh.khiLuuXong = { [weak self] in
            self?.napDuLieu()
            self?.khiThayDoiDot?()
        }
        let nav = UINavigationController(rootViewController: cauHinh)
        vc.present(nav, animated: true)
    }

    @objc private func bamSuaDotHienTai() {
        guard let dot = KhoDuLieu.dungChung.dotThiDuaDangChon() else {
            bamTaoDotMoi()
            return
        }
        guard let vc = timViewControllerCha() else { return }
        let cauHinh = ManHinhCauHinhDotThiDuaViewController(dotSua: dot, ngayThamChieu: ngayThamChieu)
        cauHinh.khiLuuXong = { [weak self] in
            self?.napDuLieu()
            self?.khiThayDoiDot?()
        }
        let nav = UINavigationController(rootViewController: cauHinh)
        vc.present(nav, animated: true)
    }

    @objc private func bamXuatAnh() {
        guard let dot = KhoDuLieu.dungChung.dotThiDuaDangChon() else { return }
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayThamChieu)
        guard let anh = BangThiDuaKhoangNgayRenderer.taoAnhBaoCao(
            dot: dot,
            thongTinDonVi: KhoDuLieu.dungChung.tenDonViHienThi(cho: dl),
            capNhatLuc: dl.capNhatLuc
        ) else { return }

        if let khiChiaSeAnh {
            khiChiaSeAnh(anh)
            return
        }
        guard let vc = timViewControllerCha() else { return }
        let ac = UIActivityViewController(activityItems: [anh], applicationActivities: nil)
        if let pop = ac.popoverPresentationController {
            pop.sourceView = nutXuatAnh
            pop.sourceRect = nutXuatAnh.bounds
        }
        vc.present(ac, animated: true)
    }

    // MARK: - UITableViewDataSource / Delegate

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        ketQua?.cacDong.count ?? 0
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        36
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let header = UIView()
        header.backgroundColor = UIColor(red: 1.0, green: 0.85, blue: 0.08, alpha: 1.0)
        let mauChuHeader = UIColor(red: 0.07, green: 0.09, blue: 0.15, alpha: 1.0)
        let fontH = UIFont.systemFont(ofSize: 10.5, weight: .heavy)

        func lbH(_ text: String, align: NSTextAlignment) -> UILabel {
            let l = UILabel()
            l.text = text
            l.textAlignment = align
            l.font = fontH
            l.textColor = mauChuHeader
            l.numberOfLines = 1
            l.adjustsFontSizeToFitWidth = true
            l.minimumScaleFactor = 0.72
            l.translatesAutoresizingMaskIntoConstraints = false
            return l
        }

        let l0 = lbH("STT", align: .center)
        let l1 = lbH("Môn theo dõi", align: .left)
        let l2 = lbH("TH / Target", align: .right)
        let l3 = lbH("% HT", align: .center)
        let l4 = lbH("Cần/ngày", align: .right)

        header.addSubview(l0)
        header.addSubview(l1)
        header.addSubview(l2)
        header.addSubview(l3)
        header.addSubview(l4)

        NSLayoutConstraint.activate([
            l0.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 4),
            l0.widthAnchor.constraint(equalTo: header.widthAnchor, multiplier: 0.08, constant: -4),
            l0.topAnchor.constraint(equalTo: header.topAnchor),
            l0.bottomAnchor.constraint(equalTo: header.bottomAnchor),

            l1.leadingAnchor.constraint(equalTo: l0.trailingAnchor, constant: 2),
            l1.widthAnchor.constraint(equalTo: header.widthAnchor, multiplier: 0.34, constant: -4),
            l1.topAnchor.constraint(equalTo: header.topAnchor),
            l1.bottomAnchor.constraint(equalTo: header.bottomAnchor),

            l2.leadingAnchor.constraint(equalTo: l1.trailingAnchor, constant: 2),
            l2.widthAnchor.constraint(equalTo: header.widthAnchor, multiplier: 0.245, constant: -4),
            l2.topAnchor.constraint(equalTo: header.topAnchor),
            l2.bottomAnchor.constraint(equalTo: header.bottomAnchor),

            l3.leadingAnchor.constraint(equalTo: l2.trailingAnchor, constant: 2),
            l3.widthAnchor.constraint(equalTo: header.widthAnchor, multiplier: 0.135, constant: -4),
            l3.topAnchor.constraint(equalTo: header.topAnchor),
            l3.bottomAnchor.constraint(equalTo: header.bottomAnchor),

            l4.leadingAnchor.constraint(equalTo: l3.trailingAnchor, constant: 2),
            l4.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -8),
            l4.topAnchor.constraint(equalTo: header.topAnchor),
            l4.bottomAnchor.constraint(equalTo: header.bottomAnchor),
        ])
        return header
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        let laToi = BangMauBCTD.laToiNeon
        cell.backgroundColor = laToi ? BangMauBCTD.nenThe : UIColor(red: 0.937, green: 0.965, blue: 1.0, alpha: 1.0)

        guard let dong = ketQua?.cacDong[indexPath.row] else { return cell }
        let loai = dong.mon.loaiChiTieu
        let daDatStr = DinhDangSoDotThiDua.chuoi(dong.daDat, loai: loai)
        let targetStr = dong.target > 0 ? DinhDangSoDotThiDua.chuoi(dong.target, loai: loai) : "--"
        let ptStr = dong.target > 0 ? String(format: "%.0f%%", dong.phanTramHT) : "--"

        let tyLeHT = dong.target > 0 ? CGFloat(min(1.0, max(0.0, dong.phanTramHT / 100.0))) : 0
        if tyLeHT > 0.001 {
            let thanh = UIView()
            thanh.backgroundColor = laToi
                ? UIColor(red: 0.14, green: 0.30, blue: 0.56, alpha: 0.45)
                : UIColor(red: 0.859, green: 0.918, blue: 0.996, alpha: 1.0)
            thanh.layer.cornerRadius = 6
            thanh.layer.maskedCorners = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
            thanh.clipsToBounds = true
            thanh.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(thanh)
            NSLayoutConstraint.activate([
                thanh.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor),
                thanh.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 2),
                thanh.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -2),
                thanh.widthAnchor.constraint(equalTo: cell.contentView.widthAnchor, multiplier: tyLeHT * 0.665),
                thanh.widthAnchor.constraint(greaterThanOrEqualToConstant: 10),
            ])
        }

        let mauTen = laToi ? BangMauBCTD.chuChinh : UIColor(red: 0.118, green: 0.227, blue: 0.541, alpha: 1.0)
        let mauSoChinh = laToi ? BangMauBCTD.chuChinh : UIColor(red: 0.102, green: 0.133, blue: 0.200, alpha: 1.0)

        let lbSTT = UILabel()
        lbSTT.text = "\(indexPath.row + 1)"
        lbSTT.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        lbSTT.textColor = mauTen.withAlphaComponent(0.78)
        lbSTT.textAlignment = .center
        lbSTT.translatesAutoresizingMaskIntoConstraints = false

        let lbMon = UILabel()
        lbMon.text = "\(dong.mon.tenMon) (\(loai.maBang))"
        lbMon.font = .systemFont(ofSize: 11.5, weight: .bold)
        lbMon.textColor = mauTen
        lbMon.numberOfLines = 2
        lbMon.lineBreakMode = .byWordWrapping
        lbMon.adjustsFontSizeToFitWidth = true
        lbMon.minimumScaleFactor = 0.78
        lbMon.translatesAutoresizingMaskIntoConstraints = false

        let lbSo = UILabel()
        lbSo.text = "\(daDatStr) / \(targetStr)"
        lbSo.font = .monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        lbSo.textColor = mauSoChinh
        lbSo.textAlignment = .right
        lbSo.adjustsFontSizeToFitWidth = true
        lbSo.minimumScaleFactor = 0.72
        lbSo.translatesAutoresizingMaskIntoConstraints = false

        let lbPhu = UILabel()
        if dong.target <= 0 {
            lbPhu.text = "Chưa đặt target"
            lbPhu.textColor = BangMauBCTD.chuMo
        } else if dong.conThieu <= 0.0001 {
            lbPhu.text = "Đã đạt"
            lbPhu.textColor = UIColor(red: 0.09, green: 0.50, blue: 0.31, alpha: 1.0)
        } else {
            lbPhu.text = "Thiếu \(DinhDangSoDotThiDua.chuoi(dong.conThieu, loai: loai))"
            lbPhu.textColor = UIColor(red: 0.72, green: 0.18, blue: 0.18, alpha: 1.0)
        }
        lbPhu.font = .systemFont(ofSize: 9.5, weight: .semibold)
        lbPhu.textAlignment = .right
        lbPhu.adjustsFontSizeToFitWidth = true
        lbPhu.minimumScaleFactor = 0.75
        lbPhu.translatesAutoresizingMaskIntoConstraints = false

        let nganSo = UIStackView(arrangedSubviews: [lbSo, lbPhu])
        nganSo.axis = .vertical
        nganSo.spacing = 1
        nganSo.alignment = .fill
        nganSo.translatesAutoresizingMaskIntoConstraints = false

        let mauPT: UIColor
        if dong.target <= 0 {
            mauPT = BangMauBCTD.chuMo
        } else if dong.phanTramHT >= 100 {
            mauPT = BangMauBCTD.xanhDatChu
        } else if dong.phanTramHT >= 80 {
            mauPT = BangMauBCTD.vangKhaChu
        } else {
            mauPT = BangMauBCTD.doYeuChu
        }

        let lbPT = UILabel()
        lbPT.text = ptStr
        lbPT.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
        lbPT.textColor = mauPT
        lbPT.textAlignment = .center
        lbPT.adjustsFontSizeToFitWidth = true
        lbPT.minimumScaleFactor = 0.72
        lbPT.translatesAutoresizingMaskIntoConstraints = false

        let canChayStr: String
        let mauCanChay: UIColor
        if dong.target <= 0 {
            canChayStr = "--"
            mauCanChay = BangMauBCTD.chuMo
        } else if dong.conThieu <= 0.0001 {
            canChayStr = "Đạt ✓"
            mauCanChay = BangMauBCTD.xanhDatChu
        } else if dong.soNgayConLai > 0 {
            canChayStr = "\(DinhDangSoDotThiDua.chuoi(dong.canChayMoiNgay, loai: loai))/ng"
            mauCanChay = dong.phanTramHT >= 80 ? BangMauBCTD.vangKhaChu : BangMauBCTD.doYeuChu
        } else {
            canChayStr = "Thiếu \(DinhDangSoDotThiDua.chuoi(dong.conThieu, loai: loai))"
            mauCanChay = BangMauBCTD.doYeuChu
        }

        let pillCan = UIView()
        pillCan.backgroundColor = laToi
            ? UIColor(red: 0.14, green: 0.25, blue: 0.44, alpha: 0.65)
            : UIColor(red: 0.859, green: 0.918, blue: 0.996, alpha: 0.68)
        pillCan.layer.cornerRadius = 6
        pillCan.clipsToBounds = true
        pillCan.translatesAutoresizingMaskIntoConstraints = false

        let lbCan = UILabel()
        lbCan.text = canChayStr
        lbCan.font = .monospacedDigitSystemFont(ofSize: 11, weight: .heavy)
        lbCan.textColor = mauCanChay
        lbCan.textAlignment = .right
        lbCan.adjustsFontSizeToFitWidth = true
        lbCan.minimumScaleFactor = 0.68
        lbCan.translatesAutoresizingMaskIntoConstraints = false
        pillCan.addSubview(lbCan)

        let vachDuoi = UIView()
        vachDuoi.backgroundColor = laToi
            ? BangMauBCTD.vienThe.withAlphaComponent(0.45)
            : UIColor.white.withAlphaComponent(0.88)
        vachDuoi.translatesAutoresizingMaskIntoConstraints = false

        cell.contentView.addSubview(lbSTT)
        cell.contentView.addSubview(lbMon)
        cell.contentView.addSubview(nganSo)
        cell.contentView.addSubview(lbPT)
        cell.contentView.addSubview(pillCan)
        cell.contentView.addSubview(vachDuoi)

        NSLayoutConstraint.activate([
            lbSTT.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 4),
            lbSTT.widthAnchor.constraint(equalTo: cell.contentView.widthAnchor, multiplier: 0.08, constant: -4),
            lbSTT.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),

            lbMon.leadingAnchor.constraint(equalTo: lbSTT.trailingAnchor, constant: 2),
            lbMon.widthAnchor.constraint(equalTo: cell.contentView.widthAnchor, multiplier: 0.34, constant: -4),
            lbMon.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),

            nganSo.leadingAnchor.constraint(equalTo: lbMon.trailingAnchor, constant: 2),
            nganSo.widthAnchor.constraint(equalTo: cell.contentView.widthAnchor, multiplier: 0.245, constant: -4),
            nganSo.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),

            lbPT.leadingAnchor.constraint(equalTo: nganSo.trailingAnchor, constant: 2),
            lbPT.widthAnchor.constraint(equalTo: cell.contentView.widthAnchor, multiplier: 0.135, constant: -4),
            lbPT.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),

            pillCan.leadingAnchor.constraint(equalTo: lbPT.trailingAnchor, constant: 4),
            pillCan.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -6),
            pillCan.heightAnchor.constraint(equalToConstant: 26),
            pillCan.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),

            lbCan.leadingAnchor.constraint(equalTo: pillCan.leadingAnchor, constant: 4),
            lbCan.trailingAnchor.constraint(equalTo: pillCan.trailingAnchor, constant: -5),
            lbCan.centerYAnchor.constraint(equalTo: pillCan.centerYAnchor),

            vachDuoi.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor),
            vachDuoi.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor),
            vachDuoi.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor),
            vachDuoi.heightAnchor.constraint(equalToConstant: 1),
        ])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let vc = timViewControllerCha(), var dot = ketQua?.dot, indexPath.row < dot.danhSachMon.count else { return }
        let mon = dot.danhSachMon[indexPath.row]
        let ac = UIAlertController(
            title: "Sửa Target riêng",
            message: "\(mon.tenMon) (\(mon.loaiChiTieu.maBang))\nTarget đợt này độc lập với target tháng.",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.keyboardType = .decimalPad
            tf.placeholder = "Nhập target riêng..."
            if mon.targetRieng > 0 {
                tf.text = DinhDangSoDotThiDua.chuoi(mon.targetRieng, loai: mon.loaiChiTieu)
            }
        }
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
            let raw = (ac.textFields?.first?.text ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: ",", with: ".")
            let val = max(0, Double(raw) ?? 0)
            dot.danhSachMon[indexPath.row].targetRieng = val
            KhoDuLieu.dungChung.luuDotThiDua(dot, chonLamHienTai: true)
            self?.napDuLieu()
            self?.khiThayDoiDot?()
        })
        vc.present(ac, animated: true)
    }
}

// MARK: - Wrapper ViewController (giữ tương thích nếu cần mở riêng)

final class ManHinhThiDuaKhoangNgayViewController: UIViewController {
    private let bangView = BangThiDuaKhoangNgayView()
    var khiThayDoiDot: (() -> Void)? {
        didSet { bangView.khiThayDoiDot = khiThayDoiDot }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Theo dõi Thi đua"
        view.backgroundColor = BangMauBCTD.nenTrang
        if navigationController?.viewControllers.first === self {
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                title: "Đóng",
                style: .done,
                target: self,
                action: #selector(bamDong)
            )
        }
        bangView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bangView)
        NSLayoutConstraint.activate([
            bangView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            bangView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            bangView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            bangView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -6),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        bangView.napDuLieu()
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }
}

// MARK: - Màn hình Cấu hình Đợt theo dõi (Tên đợt, Từ ngày X → Đến ngày Y, Chọn môn thi đua trong tháng & nhập Target riêng)

final class ManHinhCauHinhDotThiDuaViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate {
    private let dotSua: DotThiDuaKhoangNgay?
    private let ngayThamChieu: Date
    var khiLuuXong: (() -> Void)?

    private let oTenDot = UITextField()
    private let chonNgayBD = UIDatePicker()
    private let chonNgayKT = UIDatePicker()
    private let thanhTimKiem = UISearchBar()
    private let nhanDemDaChon = UILabel()
    private let nutThemMonThuCong = UIButton(type: .system)
    private let bangMon = UITableView(frame: .zero, style: .plain)

    private var tatCaMon: [MonTheoDoiThiDua] = []
    private var monHienThi: [MonTheoDoiThiDua] = []
    private var khoaDaChon: Set<String> = []
    private var targetTheoKhoa: [String: String] = [:]

    init(dotSua: DotThiDuaKhoangNgay?, ngayThamChieu: Date = Date()) {
        self.dotSua = dotSua
        self.ngayThamChieu = ngayThamChieu
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = dotSua == nil ? "Tạo đợt theo dõi thi đua" : "Sửa đợt theo dõi"
        view.backgroundColor = BangMauBCTD.nenTrang

        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Hủy", style: .plain, target: self, action: #selector(bamHuy))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Lưu", style: .done, target: self, action: #selector(bamLuu))

        napDanhSachMonBanDau()
        thietLapGiaoDien()
        capNhatDemDaChon()
    }

    private func napDanhSachMonBanDau() {
        var ds = KhoDuLieu.dungChung.danhSachMonThiDuaCoSan(den: ngayThamChieu)
        var mapKhoa = Set(ds.map(\.khoaMon))

        if let dot = dotSua {
            for mon in dot.danhSachMon {
                khoaDaChon.insert(mon.khoaMon)
                if mon.targetRieng > 0 {
                    targetTheoKhoa[mon.khoaMon] = DinhDangSoDotThiDua.chuoi(mon.targetRieng, loai: mon.loaiChiTieu)
                }
                if !mapKhoa.contains(mon.khoaMon) {
                    ds.insert(mon, at: 0)
                    mapKhoa.insert(mon.khoaMon)
                }
            }
        }

        // Đưa các môn đã chọn lên đầu danh sách cho dễ sửa
        ds.sort { a, b in
            let ca = khoaDaChon.contains(a.khoaMon)
            let cb = khoaDaChon.contains(b.khoaMon)
            if ca != cb { return ca && !cb }
            return a.tenMon.localizedCaseInsensitiveCompare(b.tenMon) == .orderedAscending
        }
        tatCaMon = ds
        monHienThi = ds
    }

    private func thietLapGiaoDien() {
        let khungTren = UIView()
        khungTren.backgroundColor = BangMauBCTD.nenThe
        khungTren.layer.cornerRadius = 12
        khungTren.layer.borderWidth = 1
        khungTren.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungTren.translatesAutoresizingMaskIntoConstraints = false

        oTenDot.placeholder = "VD: Thi đua Tuần 2 T12, Event Gia dụng..."
        oTenDot.text = dotSua?.tenDot ?? "Đợt thi đua"
        oTenDot.borderStyle = .roundedRect
        oTenDot.font = .systemFont(ofSize: 13.5, weight: .semibold)
        oTenDot.clearButtonMode = .whileEditing

        chonNgayBD.datePickerMode = .date
        chonNgayKT.datePickerMode = .date
        if #available(iOS 13.4, *) {
            chonNgayBD.preferredDatePickerStyle = .compact
            chonNgayKT.preferredDatePickerStyle = .compact
        }
        chonNgayBD.locale = Locale(identifier: "vi_VN")
        chonNgayKT.locale = Locale(identifier: "vi_VN")
        if let dot = dotSua {
            chonNgayBD.date = TienIchNgay.khoa.date(from: dot.ngayBatDau) ?? Date()
            chonNgayKT.date = TienIchNgay.khoa.date(from: dot.ngayKetThuc) ?? Date()
        } else {
            let homNay = Date()
            chonNgayBD.date = homNay
            chonNgayKT.date = Calendar.current.date(byAdding: .day, value: 6, to: homNay) ?? homNay
        }

        let lbTu = UILabel()
        lbTu.text = "Từ ngày:"
        lbTu.font = .systemFont(ofSize: 12, weight: .bold)
        lbTu.textColor = BangMauBCTD.chuPhu

        let lbDen = UILabel()
        lbDen.text = "Đến ngày:"
        lbDen.font = .systemFont(ofSize: 12, weight: .bold)
        lbDen.textColor = BangMauBCTD.chuPhu

        let hangNgay = UIStackView(arrangedSubviews: [lbTu, chonNgayBD, lbDen, chonNgayKT])
        hangNgay.axis = .horizontal
        hangNgay.spacing = 6
        hangNgay.alignment = .center

        let nganTren = UIStackView(arrangedSubviews: [oTenDot, hangNgay])
        nganTren.axis = .vertical
        nganTren.spacing = 8
        nganTren.translatesAutoresizingMaskIntoConstraints = false
        khungTren.addSubview(nganTren)

        thanhTimKiem.placeholder = "Tìm nhanh môn thi đua trong tháng..."
        thanhTimKiem.searchBarStyle = .minimal
        thanhTimKiem.delegate = self
        thanhTimKiem.translatesAutoresizingMaskIntoConstraints = false

        nhanDemDaChon.font = .systemFont(ofSize: 12, weight: .bold)
        nhanDemDaChon.textColor = BangMauBCTD.xanhChuDao

        nutThemMonThuCong.setTitle("+ Thêm môn ngoài", for: .normal)
        nutThemMonThuCong.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutThemMonThuCong.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutThemMonThuCong.addTarget(self, action: #selector(bamThemMonThuCong), for: .touchUpInside)

        let hangTieuDeMon = UIStackView(arrangedSubviews: [nhanDemDaChon, nutThemMonThuCong])
        hangTieuDeMon.axis = .horizontal
        hangTieuDeMon.distribution = .equalSpacing
        hangTieuDeMon.translatesAutoresizingMaskIntoConstraints = false

        bangMon.dataSource = self
        bangMon.delegate = self
        bangMon.backgroundColor = BangMauBCTD.nenThe
        bangMon.layer.cornerRadius = 12
        bangMon.layer.borderWidth = 1
        bangMon.layer.borderColor = BangMauBCTD.vienThe.cgColor
        bangMon.keyboardDismissMode = .onDrag
        bangMon.rowHeight = 52
        bangMon.translatesAutoresizingMaskIntoConstraints = false

        [khungTren, thanhTimKiem, hangTieuDeMon, bangMon].forEach { view.addSubview($0) }

        NSLayoutConstraint.activate([
            khungTren.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            khungTren.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungTren.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            nganTren.topAnchor.constraint(equalTo: khungTren.topAnchor, constant: 10),
            nganTren.bottomAnchor.constraint(equalTo: khungTren.bottomAnchor, constant: -10),
            nganTren.leadingAnchor.constraint(equalTo: khungTren.leadingAnchor, constant: 10),
            nganTren.trailingAnchor.constraint(equalTo: khungTren.trailingAnchor, constant: -10),

            thanhTimKiem.topAnchor.constraint(equalTo: khungTren.bottomAnchor, constant: 4),
            thanhTimKiem.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            thanhTimKiem.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),

            hangTieuDeMon.topAnchor.constraint(equalTo: thanhTimKiem.bottomAnchor, constant: 2),
            hangTieuDeMon.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            hangTieuDeMon.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            bangMon.topAnchor.constraint(equalTo: hangTieuDeMon.bottomAnchor, constant: 6),
            bangMon.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            bangMon.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            bangMon.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
        ])
    }

    private func capNhatDemDaChon() {
        nhanDemDaChon.text = "Đã chọn \(khoaDaChon.count)/\(tatCaMon.count) môn trong tháng"
    }

    @objc private func bamHuy() {
        dismiss(animated: true)
    }

    @objc private func bamThemMonThuCong() {
        let ac = UIAlertController(
            title: "Thêm môn thi đua thủ công",
            message: "Nhập đúng tên môn như trên bảng Realtime để hệ thống tự cộng số liệu.",
            preferredStyle: .alert
        )
        ac.addTextField { $0.placeholder = "Tên môn (VD: Máy lọc nước)" }
        ac.addTextField {
            $0.placeholder = "Target riêng (VD: 20)"
            $0.keyboardType = .decimalPad
        }
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        ac.addAction(UIAlertAction(title: "Thêm", style: .default) { [weak self] _ in
            guard let self else { return }
            let ten = (ac.textFields?[0].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ten.isEmpty else { return }
            let khoa = KhoDuLieu.chuanHoaKhoaLienMachThiDua(ten)
            let rawTarget = (ac.textFields?[1].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !self.tatCaMon.contains(where: { $0.khoaMon == khoa }) {
                self.tatCaMon.insert(MonTheoDoiThiDua(khoaMon: khoa, tenMon: ten, loaiChiTieu: .soLuong, targetRieng: 0), at: 0)
            }
            self.khoaDaChon.insert(khoa)
            if !rawTarget.isEmpty {
                self.targetTheoKhoa[khoa] = rawTarget
            }
            self.locMon(theo: self.thanhTimKiem.text ?? "")
            self.capNhatDemDaChon()
        })
        present(ac, animated: true)
    }

    @objc private func bamLuu() {
        view.endEditing(true)
        let ten = (oTenDot.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ten.isEmpty else {
            hienCanhBao("Vui lòng nhập tên đợt theo dõi.")
            return
        }
        guard !khoaDaChon.isEmpty else {
            hienCanhBao("Vui lòng tích chọn ít nhất 1 môn cần theo dõi.")
            return
        }

        let bd = min(chonNgayBD.date, chonNgayKT.date)
        let kt = max(chonNgayBD.date, chonNgayKT.date)

        var dsMonLuu: [MonTheoDoiThiDua] = []
        for mon in tatCaMon where khoaDaChon.contains(mon.khoaMon) {
            let raw = (targetTheoKhoa[mon.khoaMon] ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: ",", with: ".")
            let val = max(0, Double(raw) ?? 0)
            dsMonLuu.append(MonTheoDoiThiDua(
                khoaMon: mon.khoaMon,
                tenMon: mon.tenMon,
                loaiChiTieu: mon.loaiChiTieu,
                targetRieng: val
            ))
        }

        let dotMoi = DotThiDuaKhoangNgay(
            id: dotSua?.id ?? UUID().uuidString,
            tenDot: ten,
            ngayBatDau: TienIchNgay.khoa.string(from: bd),
            ngayKetThuc: TienIchNgay.khoa.string(from: kt),
            danhSachMon: dsMonLuu,
            ngayTao: dotSua?.ngayTao ?? Date()
        )
        KhoDuLieu.dungChung.luuDotThiDua(dotMoi, chonLamHienTai: true)
        khiLuuXong?()
        dismiss(animated: true)
    }

    private func hienCanhBao(_ msg: String) {
        let ac = UIAlertController(title: "Thiếu thông tin", message: msg, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        present(ac, animated: true)
    }

    // MARK: - Search

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        locMon(theo: searchText)
    }

    private func locMon(theo tuKhoa: String) {
        let kw = KhoDuLieu.chuanHoaKhoaSoSanh(tuKhoa)
        if kw.isEmpty {
            monHienThi = tatCaMon
        } else {
            monHienThi = tatCaMon.filter {
                KhoDuLieu.chuanHoaKhoaSoSanh($0.tenMon).contains(kw)
            }
        }
        bangMon.reloadData()
    }

    // MARK: - TableView

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        monHienThi.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        let mon = monHienThi[indexPath.row]
        let dangChon = khoaDaChon.contains(mon.khoaMon)
        cell.backgroundColor = dangChon ? BangMauBCTD.xanhChuDao.withAlphaComponent(0.08) : BangMauBCTD.nenThe

        let icon = UIImageView(image: UIImage(systemName: dangChon ? "checkmark.circle.fill" : "circle"))
        icon.tintColor = dangChon ? BangMauBCTD.xanhChuDao : BangMauBCTD.chuMo
        icon.widthAnchor.constraint(equalToConstant: 22).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 22).isActive = true

        let lbTen = UILabel()
        lbTen.text = "\(mon.tenMon) (\(mon.loaiChiTieu.maBang))"
        lbTen.font = .systemFont(ofSize: 12.5, weight: dangChon ? .bold : .regular)
        lbTen.textColor = BangMauBCTD.chuChinh
        lbTen.numberOfLines = 2

        let tfTarget = UITextField()
        tfTarget.placeholder = "Target"
        tfTarget.text = targetTheoKhoa[mon.khoaMon] ?? ""
        tfTarget.keyboardType = .decimalPad
        tfTarget.borderStyle = .roundedRect
        tfTarget.font = .systemFont(ofSize: 12.5, weight: .bold)
        tfTarget.textAlignment = .right
        tfTarget.isHidden = !dangChon
        tfTarget.widthAnchor.constraint(equalToConstant: 84).isActive = true
        tfTarget.accessibilityIdentifier = mon.khoaMon
        tfTarget.addTarget(self, action: #selector(doiTargetRieng(_:)), for: .editingChanged)

        let st = UIStackView(arrangedSubviews: [icon, lbTen, tfTarget])
        st.axis = .horizontal
        st.spacing = 8
        st.alignment = .center
        st.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(st)

        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 4),
            st.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -4),
            st.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 10),
            st.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -10),
        ])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let mon = monHienThi[indexPath.row]
        if khoaDaChon.contains(mon.khoaMon) {
            khoaDaChon.remove(mon.khoaMon)
        } else {
            khoaDaChon.insert(mon.khoaMon)
        }
        capNhatDemDaChon()
        tableView.reloadRows(at: [indexPath], with: .none)
    }

    @objc private func doiTargetRieng(_ tf: UITextField) {
        guard let khoa = tf.accessibilityIdentifier else { return }
        targetTheoKhoa[khoa] = tf.text ?? ""
    }
}

// MARK: - Xuất ảnh báo cáo Thi đua theo đợt (Giống hệt giao diện xem trong app, chỉ hiện tên đợt người dùng đặt)

enum BangThiDuaKhoangNgayRenderer {
    static func taoAnhBaoCao(
        dot: DotThiDuaKhoangNgay,
        thongTinDonVi: String,
        capNhatLuc: String
    ) -> UIImage? {
        let kq = KhoDuLieu.dungChung.tongHopThiDuaKhoangNgay(dot)
        guard !kq.cacDong.isEmpty else { return nil }

        let rongAnh: CGFloat = 720
        let padNgoai: CGFloat = 14
        let rongThe = rongAnh - padNgoai * 2

        let mauNenTrang = UIColor(red: 0.955, green: 0.965, blue: 0.980, alpha: 1.0)
        let mauVien = UIColor(red: 0.865, green: 0.890, blue: 0.930, alpha: 1.0)
        let mauNenKpi = UIColor(red: 0.972, green: 0.980, blue: 0.992, alpha: 1.0)
        let mauNavy = UIColor(red: 0.050, green: 0.170, blue: 0.420, alpha: 1.0)
        let mauVang = UIColor(red: 1.000, green: 0.850, blue: 0.080, alpha: 1.0)
        let mauChuChinh = UIColor(red: 0.060, green: 0.090, blue: 0.165, alpha: 1.0)
        let mauChuPhu = UIColor(red: 0.280, green: 0.335, blue: 0.415, alpha: 1.0)
        let mauChuMo = UIColor(red: 0.440, green: 0.495, blue: 0.575, alpha: 1.0)
        let mauXanhDat = UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1.0)
        let mauXanhDuong = UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1.0)
        let mauCam = UIColor(red: 0.780, green: 0.440, blue: 0.040, alpha: 1.0)
        let mauDo = UIColor(red: 0.780, green: 0.120, blue: 0.145, alpha: 1.0)

        let caoBanner: CGFloat = 82
        let caoTheTren: CGFloat = caoBanner + 76
        let khoangCachThe: CGFloat = 12
        let caoHeaderBang: CGFloat = 42
        let caoMoiDong: CGFloat = 54
        let caoBang = caoHeaderBang + CGFloat(kq.cacDong.count) * caoMoiDong
        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let caoFooter: CGFloat = tenDonViChan.isEmpty ? 0 : 28
        let tongCao = padNgoai + caoTheTren + khoangCachThe + caoBang + caoFooter + padNgoai

        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongAnh, height: tongCao))
        khung.backgroundColor = mauNenTrang

        // 1. Thẻ tóm tắt trên cùng: banner nền xanh chữ vàng chuẩn ĐMX + 3 ô KPI y hệt trong app
        let theTren = UIView(frame: CGRect(x: padNgoai, y: padNgoai, width: rongThe, height: caoTheTren))
        theTren.backgroundColor = .white
        theTren.layer.cornerRadius = 14
        theTren.layer.borderWidth = 1
        theTren.layer.borderColor = mauVien.cgColor
        theTren.clipsToBounds = true
        khung.addSubview(theTren)

        let banner = UIView(frame: CGRect(x: 0, y: 0, width: rongThe, height: caoBanner))
        banner.backgroundColor = mauNavy
        theTren.addSubview(banner)

        let vachVang = UIView(frame: CGRect(x: 0, y: caoBanner - 4, width: rongThe, height: 4))
        vachVang.backgroundColor = mauVang
        banner.addSubview(vachVang)

        let lbTen = UILabel(frame: CGRect(x: 16, y: 12, width: rongThe - 32, height: 30))
        lbTen.text = "🎯 \(dot.tenDot.uppercased())"
        lbTen.font = .systemFont(ofSize: 21, weight: .heavy)
        lbTen.textColor = mauVang
        lbTen.adjustsFontSizeToFitWidth = true
        lbTen.minimumScaleFactor = 0.75
        banner.addSubview(lbTen)

        let trangThai = kq.daKetThuc ? "Đã kết thúc" : "Còn \(kq.soNgayConLai) ngày"
        let lbSub = UILabel(frame: CGRect(x: 16, y: 46, width: rongThe - 32, height: 22))
        lbSub.text = "📅 \(DinhDangSoDotThiDua.ngayVN(dot.ngayBatDau)) → \(DinhDangSoDotThiDua.ngayVN(dot.ngayKetThuc)) • \(trangThai) • Có số Realtime \(kq.soNgayCoSoRealtime)/\(kq.tongSoNgay) ngày"
        lbSub.font = .systemFont(ofSize: 13.5, weight: .semibold)
        lbSub.textColor = UIColor.white.withAlphaComponent(0.92)
        lbSub.adjustsFontSizeToFitWidth = true
        lbSub.minimumScaleFactor = 0.78
        banner.addSubview(lbSub)

        // 3 ô KPI nằm ngang giống hệt trong app
        let kpiSpacing: CGFloat = 10
        let kpiWidth = (rongThe - 32 - kpiSpacing * 2) / 3.0
        let kpiY: CGFloat = caoBanner + 10
        let kpiHeight: CGFloat = 56

        let kpiItems: [(String, String, UIColor)] = [
            ("MÔN THEO DÕI", "\(kq.cacDong.count) môn", mauChuChinh),
            ("ĐẠT MỤC TIÊU", "\(kq.soMonDat)/\(kq.cacDong.count)", mauXanhDat),
            ("TB % HT", String(format: "%.1f%%", kq.tbPhanTramHT), mauXanhDuong)
        ]

        for (i, item) in kpiItems.enumerated() {
            let x = 16 + CGFloat(i) * (kpiWidth + kpiSpacing)
            let box = UIView(frame: CGRect(x: x, y: kpiY, width: kpiWidth, height: kpiHeight))
            box.backgroundColor = mauNenKpi
            box.layer.cornerRadius = 10
            box.layer.borderWidth = 1
            box.layer.borderColor = mauVien.cgColor
            theTren.addSubview(box)

            let lbTieuDe = UILabel(frame: CGRect(x: 6, y: 8, width: kpiWidth - 12, height: 15))
            lbTieuDe.text = item.0
            lbTieuDe.font = .systemFont(ofSize: 11, weight: .bold)
            lbTieuDe.textColor = mauChuMo
            lbTieuDe.textAlignment = .center
            box.addSubview(lbTieuDe)

            let lbGiaTri = UILabel(frame: CGRect(x: 6, y: 24, width: kpiWidth - 12, height: 24))
            lbGiaTri.text = item.1
            lbGiaTri.font = .systemFont(ofSize: 18, weight: .heavy)
            lbGiaTri.textColor = item.2
            lbGiaTri.textAlignment = .center
            box.addSubview(lbGiaTri)
        }

        // 2. Thẻ bảng dữ liệu bo góc phía dưới (5 cột kèm thanh tiến độ đồng bộ bảng thi đua)
        let yBang = padNgoai + caoTheTren + khoangCachThe
        let theBang = UIView(frame: CGRect(x: padNgoai, y: yBang, width: rongThe, height: caoBang))
        theBang.backgroundColor = .white
        theBang.layer.cornerRadius = 10
        theBang.layer.borderWidth = 1.2
        theBang.layer.borderColor = UIColor(red: 0.847, green: 0.878, blue: 0.929, alpha: 1.0).cgColor
        theBang.clipsToBounds = true
        khung.addSubview(theBang)

        let cotW: [CGFloat] = [44, 254, 168, 98, 128] // sum = 692 == rongThe
        var cotX: [CGFloat] = []
        var accX: CGFloat = 0
        for w in cotW {
            cotX.append(accX)
            accX += w
        }
        let rongVungTienDo = cotW[0] + cotW[1] + cotW[2] // 466

        let headerView = UIView(frame: CGRect(x: 0, y: 0, width: rongThe, height: caoHeaderBang))
        headerView.backgroundColor = mauVang
        theBang.addSubview(headerView)

        let mauChuHeader = UIColor(red: 0.07, green: 0.09, blue: 0.15, alpha: 1.0)
        let tieuDeCot: [(String, NSTextAlignment, CGFloat, CGFloat)] = [
            ("STT", .center, cotX[0], cotW[0]),
            ("Môn theo dõi", .left, cotX[1] + 8, cotW[1] - 12),
            ("TH / Target", .right, cotX[2] + 4, cotW[2] - 14),
            ("% HT", .center, cotX[3], cotW[3]),
            ("Cần/ngày", .right, cotX[4] + 4, cotW[4] - 14),
        ]
        for h in tieuDeCot {
            let lb = UILabel(frame: CGRect(x: h.2, y: 0, width: h.3, height: caoHeaderBang))
            lb.text = h.0
            lb.textAlignment = h.1
            lb.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lb.textColor = mauChuHeader
            headerView.addSubview(lb)
        }

        let mauNenDong = UIColor(red: 0.937, green: 0.965, blue: 1.0, alpha: 1.0) // #EFF6FF
        let mauThanh = UIColor(red: 0.859, green: 0.918, blue: 0.996, alpha: 1.0) // #DBEAFE
        let mauTenMon = UIColor(red: 0.118, green: 0.227, blue: 0.541, alpha: 1.0) // #1E3A8A
        let mauXanhPhu = UIColor(red: 0.090, green: 0.502, blue: 0.310, alpha: 1.0) // #17804F
        let mauDoPhu = UIColor(red: 0.722, green: 0.180, blue: 0.180, alpha: 1.0) // #B82E2E

        var curY = caoHeaderBang
        for (idx, dong) in kq.cacDong.enumerated() {
            let row = UIView(frame: CGRect(x: 0, y: curY, width: rongThe, height: caoMoiDong))
            row.backgroundColor = mauNenDong
            theBang.addSubview(row)

            let tyLeHT = dong.target > 0 ? CGFloat(min(1.0, max(0.0, dong.phanTramHT / 100.0))) : 0
            if tyLeHT > 0.001 {
                let rongThanh = max(12, round(rongVungTienDo * tyLeHT))
                let thanh = UIView(frame: CGRect(x: 0, y: 2, width: rongThanh, height: caoMoiDong - 4))
                thanh.backgroundColor = mauThanh
                thanh.layer.cornerRadius = 8
                thanh.layer.maskedCorners = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
                thanh.clipsToBounds = true
                row.addSubview(thanh)
            }

            let loai = dong.mon.loaiChiTieu
            let daDatStr = DinhDangSoDotThiDua.chuoi(dong.daDat, loai: loai)
            let targetStr = dong.target > 0 ? DinhDangSoDotThiDua.chuoi(dong.target, loai: loai) : "--"
            let ptStr = dong.target > 0 ? String(format: "%.0f%%", dong.phanTramHT) : "--"

            // Cột 0: STT
            let lbSTT = UILabel(frame: CGRect(x: cotX[0], y: 0, width: cotW[0], height: caoMoiDong))
            lbSTT.text = "\(idx + 1)"
            lbSTT.textAlignment = .center
            lbSTT.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
            lbSTT.textColor = mauTenMon.withAlphaComponent(0.78)
            row.addSubview(lbSTT)

            // Cột 1: Môn theo dõi
            let lbMon = UILabel(frame: CGRect(x: cotX[1] + 8, y: 4, width: cotW[1] - 12, height: caoMoiDong - 8))
            lbMon.text = "\(dong.mon.tenMon) (\(loai.maBang))"
            lbMon.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbMon.textColor = mauTenMon
            lbMon.numberOfLines = 2
            lbMon.lineBreakMode = .byWordWrapping
            lbMon.adjustsFontSizeToFitWidth = true
            lbMon.minimumScaleFactor = 0.78
            row.addSubview(lbMon)

            // Cột 2: TH / Target + dòng phụ
            let topSoY: CGFloat = (caoMoiDong - 34) / 2
            let lbSo = UILabel(frame: CGRect(x: cotX[2] + 2, y: topSoY, width: cotW[2] - 12, height: 18))
            lbSo.text = "\(daDatStr) / \(targetStr)"
            lbSo.textAlignment = .right
            lbSo.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
            lbSo.textColor = mauChuChinh
            lbSo.adjustsFontSizeToFitWidth = true
            lbSo.minimumScaleFactor = 0.75
            row.addSubview(lbSo)

            let lbPhu = UILabel(frame: CGRect(x: cotX[2] + 2, y: topSoY + 18, width: cotW[2] - 12, height: 15))
            if dong.target <= 0 {
                lbPhu.text = "Chưa đặt target"
                lbPhu.textColor = mauChuMo
            } else if dong.conThieu <= 0.0001 {
                lbPhu.text = "Đã đạt"
                lbPhu.textColor = mauXanhPhu
            } else {
                lbPhu.text = "Thiếu \(DinhDangSoDotThiDua.chuoi(dong.conThieu, loai: loai))"
                lbPhu.textColor = mauDoPhu
            }
            lbPhu.textAlignment = .right
            lbPhu.font = .systemFont(ofSize: 11.2, weight: .bold)
            lbPhu.adjustsFontSizeToFitWidth = true
            lbPhu.minimumScaleFactor = 0.75
            row.addSubview(lbPhu)

            // Cột 3: % HT
            let mauPT: UIColor = dong.target <= 0
                ? mauChuMo
                : (dong.phanTramHT >= 100 ? mauXanhDat : (dong.phanTramHT >= 80 ? mauCam : mauDo))
            let lbPT = UILabel(frame: CGRect(x: cotX[3] + 2, y: 0, width: cotW[3] - 4, height: caoMoiDong))
            lbPT.text = ptStr
            lbPT.textAlignment = .center
            lbPT.font = .monospacedDigitSystemFont(ofSize: 14, weight: .heavy)
            lbPT.textColor = mauPT
            row.addSubview(lbPT)

            // Cột 4: Pill Cần/ngày
            let canChayStr: String
            let mauCanChay: UIColor
            if dong.target <= 0 {
                canChayStr = "--"
                mauCanChay = mauChuMo
            } else if dong.conThieu <= 0.0001 {
                canChayStr = "Đạt ✓"
                mauCanChay = mauXanhDat
            } else if dong.soNgayConLai > 0 {
                canChayStr = "\(DinhDangSoDotThiDua.chuoi(dong.canChayMoiNgay, loai: loai))/ng"
                mauCanChay = dong.phanTramHT >= 80 ? mauCam : mauDo
            } else {
                canChayStr = "Thiếu \(DinhDangSoDotThiDua.chuoi(dong.conThieu, loai: loai))"
                mauCanChay = mauDo
            }

            let pillW = cotW[4] - 18
            let pillH: CGFloat = 28
            let pillView = UIView(frame: CGRect(x: cotX[4] + 8, y: (caoMoiDong - pillH) / 2, width: pillW, height: pillH))
            pillView.backgroundColor = mauThanh.withAlphaComponent(0.72)
            pillView.layer.cornerRadius = 7
            pillView.clipsToBounds = true
            row.addSubview(pillView)

            let lbCan = UILabel(frame: CGRect(x: 4, y: 0, width: pillW - 12, height: pillH))
            lbCan.text = canChayStr
            lbCan.textAlignment = .right
            lbCan.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
            lbCan.textColor = mauCanChay
            lbCan.adjustsFontSizeToFitWidth = true
            lbCan.minimumScaleFactor = 0.72
            pillView.addSubview(lbCan)

            let vachDuoi = UIView(frame: CGRect(x: 0, y: caoMoiDong - 1, width: rongThe, height: 1))
            vachDuoi.backgroundColor = UIColor.white.withAlphaComponent(0.88)
            row.addSubview(vachDuoi)

            curY += caoMoiDong
        }

        if caoFooter > 0 {
            let lbFooter = UILabel(frame: CGRect(x: padNgoai, y: theBang.frame.maxY + 8, width: rongThe, height: 20))
            lbFooter.text = tenDonViChan.uppercased()
            lbFooter.font = .systemFont(ofSize: 13, weight: .heavy)
            lbFooter.textColor = mauNavy
            lbFooter.textAlignment = .center
            khung.addSubview(lbFooter)
        }

        return khung.ketXuatAnhChuanSang(scale: 2.0)
    }
}
