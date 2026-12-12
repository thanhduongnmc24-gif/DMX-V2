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
        bang.separatorInset = .zero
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
            thongTinDonVi: dl.thongTinDonVi,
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
        header.backgroundColor = BangMauBCTD.laToiNeon ? BangMauBCTD.nenMenuToi : UIColor(red: 0.05, green: 0.17, blue: 0.42, alpha: 1.0)
        let cot = taoHangCot(
            stt: "#",
            mon: "Môn thi đua",
            daDat: "Đã đạt",
            target: "Target",
            phanTram: "% HT",
            canChay: "Cần/ngày",
            laHeader: true
        )
        cot.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(cot)
        NSLayoutConstraint.activate([
            cot.topAnchor.constraint(equalTo: header.topAnchor),
            cot.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            cot.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 6),
            cot.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -6),
        ])
        return header
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        cell.backgroundColor = (indexPath.row % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu

        guard let dong = ketQua?.cacDong[indexPath.row] else { return cell }
        let loai = dong.mon.loaiChiTieu
        let daDatStr = DinhDangSoDotThiDua.chuoi(dong.daDat, loai: loai)
        let targetStr = dong.target > 0 ? DinhDangSoDotThiDua.chuoi(dong.target, loai: loai) : "--"
        let ptStr = dong.target > 0 ? String(format: "%.0f%%", dong.phanTramHT) : "--"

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

        let cot = taoHangCot(
            stt: "\(indexPath.row + 1)",
            mon: "\(dong.mon.tenMon) (\(loai.maBang))",
            daDat: daDatStr,
            target: targetStr,
            phanTram: ptStr,
            canChay: canChayStr,
            laHeader: false,
            mauPhanTram: mauPT,
            mauCanChay: mauCanChay
        )
        cot.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(cot)
        NSLayoutConstraint.activate([
            cot.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 4),
            cot.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -4),
            cot.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 6),
            cot.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -6),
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

    private func taoHangCot(
        stt: String,
        mon: String,
        daDat: String,
        target: String,
        phanTram: String,
        canChay: String,
        laHeader: Bool,
        mauPhanTram: UIColor = .label,
        mauCanChay: UIColor = .label
    ) -> UIStackView {
        let mauChuHeader = BangMauBCTD.laToiNeon ? BangMauBCTD.vangChuDao : UIColor.white

        func lb(_ text: String, rong: CGFloat?, align: NSTextAlignment, font: UIFont, color: UIColor, lines: Int = 1) -> UILabel {
            let l = UILabel()
            l.text = text
            l.textAlignment = align
            l.font = font
            l.textColor = color
            l.numberOfLines = lines
            l.adjustsFontSizeToFitWidth = true
            l.minimumScaleFactor = 0.72
            if let r = rong {
                l.widthAnchor.constraint(equalToConstant: r).isActive = true
            }
            return l
        }

        let fontH = UIFont.systemFont(ofSize: 10.5, weight: .bold)
        let l0 = lb(stt, rong: 22, align: .center, font: laHeader ? fontH : .systemFont(ofSize: 11, weight: .bold), color: laHeader ? mauChuHeader : BangMauBCTD.chuMo)
        let l1 = lb(mon, rong: nil, align: .left, font: laHeader ? fontH : .systemFont(ofSize: 11.5, weight: .semibold), color: laHeader ? mauChuHeader : BangMauBCTD.chuChinh, lines: 2)
        let l2 = lb(daDat, rong: 50, align: .right, font: laHeader ? fontH : .systemFont(ofSize: 11.5, weight: .bold), color: laHeader ? mauChuHeader : BangMauBCTD.chuChinh)
        let l3 = lb(target, rong: 50, align: .right, font: laHeader ? fontH : .systemFont(ofSize: 11.5, weight: .semibold), color: laHeader ? mauChuHeader : BangMauBCTD.chuPhu)
        let l4 = lb(phanTram, rong: 44, align: .right, font: laHeader ? fontH : .systemFont(ofSize: 11.5, weight: .heavy), color: laHeader ? mauChuHeader : mauPhanTram)
        let l5 = lb(canChay, rong: 62, align: .right, font: laHeader ? fontH : .systemFont(ofSize: 11.5, weight: .heavy), color: laHeader ? mauChuHeader : mauCanChay)

        let st = UIStackView(arrangedSubviews: [l0, l1, l2, l3, l4, l5])
        st.axis = .horizontal
        st.spacing = 4
        st.alignment = .center
        return st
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
        let caoHeaderBang: CGFloat = 46
        let caoMoiDong: CGFloat = 52
        let caoBang = caoHeaderBang + CGFloat(kq.cacDong.count) * caoMoiDong
        let tongCao = padNgoai + caoTheTren + khoangCachThe + caoBang + padNgoai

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

        // 2. Thẻ bảng dữ liệu bo góc phía dưới (y hệt 6 cột trong app: # | Môn thi đua | Đã đạt | Target | % HT | Cần/ngày)
        let yBang = padNgoai + caoTheTren + khoangCachThe
        let theBang = UIView(frame: CGRect(x: padNgoai, y: yBang, width: rongThe, height: caoBang))
        theBang.backgroundColor = .white
        theBang.layer.cornerRadius = 14
        theBang.layer.borderWidth = 1
        theBang.layer.borderColor = mauVien.cgColor
        theBang.clipsToBounds = true
        khung.addSubview(theBang)

        // Tổng rộng cột = rongThe - 20 = 672
        let padHang: CGFloat = 10
        let cotW: [CGFloat] = [38, 280, 84, 82, 72, 116] // sum = 672
        let aligns: [NSTextAlignment] = [.center, .left, .right, .right, .right, .right]

        var curY: CGFloat = 0

        func veHang(
            giaTri: [String],
            mauChu: [UIColor],
            nen: UIColor,
            cao: CGFloat,
            fonts: [UIFont],
            coKeDuoi: Bool
        ) {
            let row = UIView(frame: CGRect(x: 0, y: curY, width: rongThe, height: cao))
            row.backgroundColor = nen
            theBang.addSubview(row)

            var curX = padHang
            for i in 0..<cotW.count {
                let l = UILabel(frame: CGRect(x: curX + 4, y: 4, width: cotW[i] - 8, height: cao - 8))
                l.text = giaTri[i]
                l.textAlignment = aligns[i]
                l.textColor = mauChu[i]
                l.font = fonts[i]
                l.numberOfLines = (i == 1) ? 2 : 1
                l.adjustsFontSizeToFitWidth = true
                l.minimumScaleFactor = 0.75
                row.addSubview(l)
                curX += cotW[i]
            }

            if coKeDuoi {
                let line = UIView(frame: CGRect(x: 0, y: cao - 0.8, width: rongThe, height: 0.8))
                line.backgroundColor = mauVien
                row.addSubview(line)
            }
            curY += cao
        }

        let fontHeader = UIFont.systemFont(ofSize: 13.5, weight: .bold)
        veHang(
            giaTri: ["#", "Môn thi đua", "Đã đạt", "Target", "% HT", "Cần/ngày"],
            mauChu: Array(repeating: .white, count: cotW.count),
            nen: mauNavy,
            cao: caoHeaderBang,
            fonts: Array(repeating: fontHeader, count: cotW.count),
            coKeDuoi: false
        )

        for (idx, dong) in kq.cacDong.enumerated() {
            let loai = dong.mon.loaiChiTieu
            let daDatStr = DinhDangSoDotThiDua.chuoi(dong.daDat, loai: loai)
            let targetStr = dong.target > 0 ? DinhDangSoDotThiDua.chuoi(dong.target, loai: loai) : "--"
            let ptStr = dong.target > 0 ? String(format: "%.0f%%", dong.phanTramHT) : "--"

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

            let mauPT: UIColor = dong.target <= 0
                ? mauChuMo
                : (dong.phanTramHT >= 100 ? mauXanhDat : (dong.phanTramHT >= 80 ? mauCam : mauDo))

            let nen = (idx % 2 == 0) ? UIColor.white : mauNenKpi
            let isLast = (idx == kq.cacDong.count - 1)
            veHang(
                giaTri: ["\(idx + 1)", "\(dong.mon.tenMon) (\(loai.maBang))", daDatStr, targetStr, ptStr, canChayStr],
                mauChu: [mauChuMo, mauChuChinh, mauChuChinh, mauChuPhu, mauPT, mauCanChay],
                nen: nen,
                cao: caoMoiDong,
                fonts: [
                    .systemFont(ofSize: 14, weight: .bold),
                    .systemFont(ofSize: 14.5, weight: .semibold),
                    .systemFont(ofSize: 15, weight: .heavy),
                    .systemFont(ofSize: 14.5, weight: .semibold),
                    .systemFont(ofSize: 15, weight: .heavy),
                    .systemFont(ofSize: 15, weight: .heavy)
                ],
                coKeDuoi: !isLast
            )
        }

        return khung.ketXuatAnhChuanSang(scale: 2.0)
    }
}
