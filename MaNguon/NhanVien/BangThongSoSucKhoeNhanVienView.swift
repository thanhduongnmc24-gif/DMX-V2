import UIKit
import PhotosUI
import UniformTypeIdentifiers

/// Giao diện Bảng Sức Khỏe Chi Tiết Nhân Viên gọn gàng, hiện đại (chuẩn bố cục 4 thẻ KPI màu + Tiến độ tháng + Bảng chi tiết các môn thi đua)
final class BangThongSoSucKhoeNhanVienView: UIView {
    var khiYeuCauCapNhat: (() -> Void)?

    private var tongHop: TongHopNhanVien
    private var ngay: Date
    private var cheDo: LoaiCheDoDoanhThu
    private let laCheDoXuatAnhRong: Bool
    private let nganChinh = UIStackView()

    // Bộ lọc & sắp xếp nhanh khi xem trực tiếp trên ứng dụng
    private var boLocMon: Int = 0 // 0: Tất cả, 1: Đạt, 2: Gần đạt (>=70%), 3: Chưa đạt
    private var kieuSapXepMon: Int = 0 // 0: Mặc định, 1: % HT Cao -> Thấp, 2: % HT Thấp -> Cao
    private var chieuCaoBangMonHienTai: CGFloat = 0

    private var chieuRongCot: [CGFloat] {
        if laCheDoXuatAnhRong {
            return [36, 232, 86, 86, 84, 78, 88, 106] // Tổng = 796pt (khung 820pt)
        } else {
            return [28, 150, 62, 62, 68, 60, 64, 80]  // Tổng = 574pt (hiển thị ngay tới cột % HT trên màn hình ĐT)
        }
    }
    private var tongChieuRongBang: CGFloat { chieuRongCot.reduce(0, +) }

    init(
        tongHop: TongHopNhanVien,
        ngay: Date,
        cheDo: LoaiCheDoDoanhThu = .luyKe,
        laCheDoXuatAnhRong: Bool = false
    ) {
        self.tongHop = tongHop
        self.ngay = ngay
        self.cheDo = cheDo
        self.laCheDoXuatAnhRong = laCheDoXuatAnhRong
        super.init(frame: .zero)
        backgroundColor = laCheDoXuatAnhRong ? .white : BangMauBCTD.nenThe
        layer.cornerRadius = laCheDoXuatAnhRong ? 0 : 12
        nganChinh.axis = .vertical
        nganChinh.spacing = 6
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nganChinh)
        let le: CGFloat = laCheDoXuatAnhRong ? 12 : 8
        NSLayoutConstraint.activate([
            nganChinh.topAnchor.constraint(equalTo: topAnchor, constant: le),
            nganChinh.leadingAnchor.constraint(equalTo: leadingAnchor, constant: le),
            nganChinh.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -le),
            nganChinh.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -le)
        ])
        dungGiaoDien()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func capNhat(tongHop: TongHopNhanVien, ngay: Date, cheDo: LoaiCheDoDoanhThu) {
        self.tongHop = tongHop
        self.ngay = ngay
        self.cheDo = cheDo
        dungGiaoDien()
    }

    private func danhSachMonHienThi() -> [MonThiDuaNhanVien] {
        var ds = tongHop.cacMonGiao
        if !laCheDoXuatAnhRong {
            switch boLocMon {
            case 1: ds = ds.filter(\.daDat)
            case 2: ds = ds.filter { !$0.daDat && $0.phanTramHT >= 70.0 }
            case 3: ds = ds.filter { !$0.daDat }
            default: break
            }
            switch kieuSapXepMon {
            case 1:
                ds.sort {
                    if abs($0.phanTramHT - $1.phanTramHT) > 0.01 { return $0.phanTramHT > $1.phanTramHT }
                    return $0.tenNganhHang < $1.tenNganhHang
                }
            case 2:
                ds.sort {
                    if abs($0.phanTramHT - $1.phanTramHT) > 0.01 { return $0.phanTramHT < $1.phanTramHT }
                    return $0.tenNganhHang < $1.tenNganhHang
                }
            default:
                break
            }
        }
        return ds
    }

    private func dungGiaoDien() {
        nganChinh.arrangedSubviews.forEach {
            nganChinh.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let kho = KhoDuLieu.dungChung
        let dl = kho.duLieu(cho: ngay)
        let dtST = (cheDo == .luyKe) ? dl.doanhThu : dl.doanhThuRealtime
        let dsTatCaNV = kho.tongHopNhanVien(den: ngay, sapXep: .doanhThuQD, cheDo: cheDo)
        let soNVQuanLy = max(1, dsTatCaNV.count)
        let hangNV = (dsTatCaNV.firstIndex(where: { $0.nhanVien.maNV == tongHop.nhanVien.maNV }) ?? 0) + 1

        let lich = TienIchNgay.lich
        let soNgayQua = dtST.soNgayDaQua > 0 ? dtST.soNgayDaQua : max(1, lich.component(.day, from: ngay))
        let tongNgayThang = dtST.tongSoNgay > 0 ? dtST.tongSoNgay : (lich.range(of: .day, in: .month, for: ngay)?.count ?? 30)
        let ptTienDo = dtST.phanTramTienDoThang > 0
            ? dtST.phanTramTienDoThang
            : (Double(soNgayQua) / Double(max(1, tongNgayThang)) * 100.0)

        let donVi = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl).uppercased()
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)

        // ==================== 1. HEADER GỌN GÀNG & THANH TIẾN ĐỘ THÁNG ====================
        let lbChinh = UILabel()
        lbChinh.text = laCheDoXuatAnhRong
            ? "SỨC KHỎE CHI TIẾT: \(tongHop.nhanVien.hoTen.uppercased())"
            : tongHop.nhanVien.hoTen.uppercased()
        lbChinh.font = .systemFont(ofSize: laCheDoXuatAnhRong ? 19.0 : 15.5, weight: .heavy)
        lbChinh.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1) : BangMauBCTD.chuChinh
        lbChinh.numberOfLines = 1
        lbChinh.lineBreakMode = .byTruncatingTail
        lbChinh.adjustsFontSizeToFitWidth = true
        lbChinh.minimumScaleFactor = 0.80
        lbChinh.setContentHuggingPriority(.defaultLow, for: .horizontal)
        lbChinh.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let lbHangBadge = UILabel()
        lbHangBadge.text = " 🏆 Hạng \(hangNV)/\(soNVQuanLy) · \(cheDo.tieuDe) "
        lbHangBadge.font = .systemFont(ofSize: 11.0, weight: .heavy)
        lbHangBadge.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1) : BangMauBCTD.xanhChuDaoDam
        lbHangBadge.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.91, green: 0.95, blue: 1.0, alpha: 1) : BangMauBCTD.nenHeaderPhu
        lbHangBadge.layer.cornerRadius = 6
        lbHangBadge.clipsToBounds = true
        lbHangBadge.heightAnchor.constraint(equalToConstant: 22).isActive = true
        lbHangBadge.setContentHuggingPriority(.required, for: .horizontal)
        lbHangBadge.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hangTenVaHang = UIStackView(arrangedSubviews: [lbChinh, lbHangBadge])
        hangTenVaHang.axis = .horizontal
        hangTenVaHang.spacing = 6
        hangTenVaHang.alignment = .center

        let lbPhu = UILabel()
        lbPhu.text = "Mã NV: \(tongHop.nhanVien.maNV)  ·  \(ngayStr)  ·  \(donVi)"
        lbPhu.font = .systemFont(ofSize: 11.0, weight: .semibold)
        lbPhu.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.40, green: 0.46, blue: 0.55, alpha: 1) : BangMauBCTD.chuPhu
        lbPhu.numberOfLines = 1
        lbPhu.lineBreakMode = .byTruncatingTail

        let nganTieuDe = UIStackView(arrangedSubviews: [hangTenVaHang, lbPhu])
        nganTieuDe.axis = .vertical
        nganTieuDe.spacing = 3
        nganChinh.addArrangedSubview(nganTieuDe)

        // Thanh tiến độ tháng chuẩn mẫu
        let khungTienDo = UIView()
        khungTienDo.backgroundColor = laCheDoXuatAnhRong ? .white : BangMauBCTD.nenThePhu
        khungTienDo.layer.cornerRadius = 10
        khungTienDo.layer.borderWidth = 1
        khungTienDo.layer.borderColor = (laCheDoXuatAnhRong ? UIColor(red: 0.86, green: 0.89, blue: 0.94, alpha: 1) : BangMauBCTD.vienThe).cgColor

        let mauChuChinhTD = laCheDoXuatAnhRong ? UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1) : BangMauBCTD.chuChinh
        let mauChuPhuTD = laCheDoXuatAnhRong ? UIColor(red: 0.35, green: 0.42, blue: 0.52, alpha: 1) : BangMauBCTD.chuPhu

        let lbTDTrai = UILabel()
        let attrTD = NSMutableAttributedString(
            string: "Tiến độ tháng  ",
            attributes: [
                .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold),
                .foregroundColor: mauChuPhuTD
            ]
        )
        attrTD.append(NSAttributedString(
            string: "Ngày \(soNgayQua) / \(tongNgayThang)",
            attributes: [
                .font: UIFont.systemFont(ofSize: 11.5, weight: .heavy),
                .foregroundColor: mauChuChinhTD
            ]
        ))
        lbTDTrai.attributedText = attrTD

        let lbTDPhai = UILabel()
        lbTDPhai.text = String(format: "%.1f%%", ptTienDo)
        lbTDPhai.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
        lbTDPhai.textColor = mauChuChinhTD
        lbTDPhai.textAlignment = .right

        let trackTD = UIView()
        trackTD.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.91, green: 0.93, blue: 0.97, alpha: 1) : BangMauBCTD.vienThe
        trackTD.layer.cornerRadius = 3
        trackTD.clipsToBounds = true
        trackTD.translatesAutoresizingMaskIntoConstraints = false

        let fillTD = UIView()
        fillTD.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.14, green: 0.39, blue: 0.92, alpha: 1) : BangMauBCTD.xanhChuDaoDam
        fillTD.layer.cornerRadius = 3
        fillTD.translatesAutoresizingMaskIntoConstraints = false
        trackTD.addSubview(fillTD)

        let tyLeTD = CGFloat(min(1.0, max(0.02, ptTienDo / 100.0)))
        let hangChuTD = UIStackView(arrangedSubviews: [lbTDTrai, UIView(), lbTDPhai])
        hangChuTD.axis = .horizontal
        hangChuTD.alignment = .center

        let nganTD = UIStackView(arrangedSubviews: [hangChuTD, trackTD])
        nganTD.axis = .vertical
        nganTD.spacing = 6
        nganTD.translatesAutoresizingMaskIntoConstraints = false
        khungTienDo.addSubview(nganTD)

        NSLayoutConstraint.activate([
            nganTD.topAnchor.constraint(equalTo: khungTienDo.topAnchor, constant: 8),
            nganTD.bottomAnchor.constraint(equalTo: khungTienDo.bottomAnchor, constant: -8),
            nganTD.leadingAnchor.constraint(equalTo: khungTienDo.leadingAnchor, constant: 12),
            nganTD.trailingAnchor.constraint(equalTo: khungTienDo.trailingAnchor, constant: -12),
            trackTD.heightAnchor.constraint(equalToConstant: 6),
            fillTD.leadingAnchor.constraint(equalTo: trackTD.leadingAnchor),
            fillTD.topAnchor.constraint(equalTo: trackTD.topAnchor),
            fillTD.bottomAnchor.constraint(equalTo: trackTD.bottomAnchor),
            fillTD.widthAnchor.constraint(equalTo: trackTD.widthAnchor, multiplier: tyLeTD)
        ])
        nganChinh.addArrangedSubview(khungTienDo)

        // ==================== 1B. KHỐI DOANH THU Ở ĐẦU (ĐỦ 6 MỤC DƯỚI TÊN NHÂN VIÊN) ====================
        let skNV: DuLieuSucKhoeBoSungNV? = (cheDo == .luyKe)
            ? (dl.sucKhoeBoSungNhanVien[tongHop.nhanVien.maNV] ?? kho.sucKhoeBoSungNhanVienThang(cho: ngay)[tongHop.nhanVien.maNV])
            : nil

        let khungDoanhThu6Muc = taoKhungDoanhThu6Muc(sk: skNV, dsTatCaNV: dsTatCaNV)
        nganChinh.addArrangedSubview(khungDoanhThu6Muc)

        // ==================== 1B-2 & 1C. KHỐI GIỜ CÔNG + NĂNG SUẤT GỌN GÀNG ====================
        let hienGioCong = cheDo == .luyKe || tongHop.gioCongTaiST > 0.001 || tongHop.gioCongHoTro > 0.001
        if laCheDoXuatAnhRong && hienGioCong {
            let khungGioCong2Muc = taoKhungGioCong2Muc(sk: skNV, dsTatCaNV: dsTatCaNV)
            let khungNangSuat3Muc = taoKhungNangSuat3Muc(sk: skNV)
            let hangGCNS = UIStackView(arrangedSubviews: [khungGioCong2Muc, khungNangSuat3Muc])
            hangGCNS.axis = .horizontal
            hangGCNS.spacing = 8
            hangGCNS.alignment = .fill
            khungGioCong2Muc.widthAnchor.constraint(equalTo: hangGCNS.widthAnchor, multiplier: 0.41).isActive = true
            nganChinh.addArrangedSubview(hangGCNS)
        } else {
            if hienGioCong {
                let khungGioCong2Muc = taoKhungGioCong2Muc(sk: skNV, dsTatCaNV: dsTatCaNV)
                nganChinh.addArrangedSubview(khungGioCong2Muc)
            }
            let khungNangSuat3Muc = taoKhungNangSuat3Muc(sk: skNV)
            nganChinh.addArrangedSubview(khungNangSuat3Muc)
        }

        // ==================== 1D. DOANH THU QUY ĐỔI TỪNG THÁNG (DƯỚI MỤC GIỜ CÔNG) ====================
        if cheDo == .luyKe {
            let dsThangDTQD = kho.doanhThuQDTungThangCuaNhanVien(maNV: tongHop.nhanVien.maNV, denNgay: ngay, soThang: 6)
            if !dsThangDTQD.isEmpty || !laCheDoXuatAnhRong {
                let khungDTThang = taoKhungDoanhThuQDTungThang(dsThang: dsThangDTQD)
                nganChinh.addArrangedSubview(khungDTThang)
            }
        }

        // ==================== 2. TỔNG HỢP NHANH KẾT QUẢ THI ĐUA CÁ NHÂN ====================
        let tongMon = tongHop.tongMonGiao
        let soMonDat = tongHop.soMonDat
        let soMonGanDat = tongHop.cacMonGiao.filter { !$0.daDat && $0.phanTramHT >= 70.0 }.count
        let soMonChua = max(0, tongMon - soMonDat - soMonGanDat)
        let tyLeMon = tongMon > 0 ? Int(round(Double(soMonDat) / Double(tongMon) * 100.0)) : 0

        let the2 = taoTheKPISucKhoe(
            tieuDe: "🏆 MÔN THI ĐUA HOÀN THÀNH",
            giaTri: "\(soMonDat)/\(tongMon)",
            phuDe: "HOÀN THÀNH: \(tyLeMon)% SỐ MÔN",
            mauBatDau: UIColor(red: 0.95, green: 0.56, blue: 0.05, alpha: 1),
            mauKetThuc: UIColor(red: 0.86, green: 0.44, blue: 0.02, alpha: 1)
        )
        let the4 = taoTheKPISucKhoe(
            tieuDe: "📈 % HT THI ĐUA TRUNG BÌNH",
            giaTri: tongHop.phanTramHTTB.chuoiPhanTramVN,
            phuDe: "ĐẠT \(soMonDat) • GẦN ĐẠT \(soMonGanDat) • CHƯA \(soMonChua)",
            mauBatDau: UIColor(red: 0.55, green: 0.31, blue: 0.95, alpha: 1),
            mauKetThuc: UIColor(red: 0.45, green: 0.22, blue: 0.88, alpha: 1)
        )

        let hangThe = UIStackView(arrangedSubviews: [the2, the4])
        hangThe.axis = .horizontal
        hangThe.spacing = laCheDoXuatAnhRong ? 8 : 6
        hangThe.distribution = .fillEqually
        hangThe.heightAnchor.constraint(equalToConstant: laCheDoXuatAnhRong ? 76 : 68).isActive = true
        nganChinh.addArrangedSubview(hangThe)

        // ==================== 3. THANH LỌC & SẮP XẾP NHANH (CHỈ HIỆN TRÊN APP) ====================
        if !laCheDoXuatAnhRong {
            let chonLoc = UISegmentedControl(items: [
                "Tất cả (\(tongMon))",
                "Đạt (\(soMonDat))",
                "Gần đạt (\(soMonGanDat))",
                "Chưa (\(soMonChua))"
            ])
            chonLoc.selectedSegmentIndex = boLocMon
            chonLoc.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
            chonLoc.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 10.5, weight: .bold)], for: .selected)
            chonLoc.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuPhu, .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold)], for: .normal)
            chonLoc.damBaoHienThiDayDuText()
            chonLoc.heightAnchor.constraint(equalToConstant: 32).isActive = true
            chonLoc.addTarget(self, action: #selector(doiBoLocMon(_:)), for: .valueChanged)

            let nutSapXep = UIButton(type: .system)
            let nhanSX: String
            switch kieuSapXepMon {
            case 1: nhanSX = "⇅ % HT Cao↓"
            case 2: nhanSX = "⇅ % HT Thấp↑"
            default: nhanSX = "⇅ Mặc định"
            }
            nutSapXep.setTitle(" \(nhanSX) ", for: .normal)
            nutSapXep.titleLabel?.font = .systemFont(ofSize: 10.5, weight: .bold)
            nutSapXep.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutSapXep.backgroundColor = BangMauBCTD.nenHeaderPhu
            nutSapXep.layer.cornerRadius = 8
            nutSapXep.layer.borderWidth = 1
            nutSapXep.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            nutSapXep.contentEdgeInsets = UIEdgeInsets(top: 5, left: 7, bottom: 5, right: 7)
            nutSapXep.setContentHuggingPriority(.required, for: .horizontal)
            nutSapXep.setContentCompressionResistancePriority(.required, for: .horizontal)
            nutSapXep.addTarget(self, action: #selector(bamDoiSapXepMon), for: .touchUpInside)

            let hangCongCu = UIStackView(arrangedSubviews: [chonLoc, nutSapXep])
            hangCongCu.axis = .horizontal
            hangCongCu.spacing = 6
            hangCongCu.alignment = .center
            nganChinh.addArrangedSubview(hangCongCu)
        }

        // ==================== 4. BẢNG CHI TIẾT CÁC MÔN THI ĐUA ====================
        let bangNoiDung = taoKhungBangMonThiDua(danhSachMon: danhSachMonHienThi())
        chieuCaoBangMonHienTai = bangNoiDung.chieuCao
        if laCheDoXuatAnhRong {
            let vBang = bangNoiDung.view
            vBang.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                vBang.heightAnchor.constraint(equalToConstant: bangNoiDung.chieuCao),
                vBang.widthAnchor.constraint(equalToConstant: tongChieuRongBang)
            ])
            nganChinh.addArrangedSubview(vBang)
        } else {
            let cuonNgang = UIScrollView()
            cuonNgang.showsHorizontalScrollIndicator = true
            cuonNgang.bounces = false
            cuonNgang.layer.cornerRadius = 10
            cuonNgang.layer.borderWidth = 1
            cuonNgang.layer.borderColor = BangMauBCTD.vienThe.cgColor
            cuonNgang.clipsToBounds = true
            cuonNgang.backgroundColor = BangMauBCTD.nenThe
            cuonNgang.translatesAutoresizingMaskIntoConstraints = false

            let vBang = bangNoiDung.view
            vBang.translatesAutoresizingMaskIntoConstraints = false
            cuonNgang.addSubview(vBang)

            NSLayoutConstraint.activate([
                cuonNgang.heightAnchor.constraint(equalToConstant: bangNoiDung.chieuCao),
                vBang.topAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.topAnchor),
                vBang.bottomAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.bottomAnchor),
                vBang.leadingAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.leadingAnchor),
                vBang.trailingAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.trailingAnchor),
                vBang.heightAnchor.constraint(equalToConstant: bangNoiDung.chieuCao),
                vBang.widthAnchor.constraint(equalToConstant: tongChieuRongBang)
            ])
            nganChinh.addArrangedSubview(cuonNgang)
        }
    }

    @objc private func doiBoLocMon(_ sender: UISegmentedControl) {
        boLocMon = sender.selectedSegmentIndex
        dungGiaoDien()
    }

    @objc private func bamDoiSapXepMon() {
        kieuSapXepMon = (kieuSapXepMon + 1) % 3
        dungGiaoDien()
    }

    private func taoTheKPISucKhoe(
        tieuDe: String,
        giaTri: String,
        phuDe: String,
        mauBatDau: UIColor,
        mauKetThuc: UIColor
    ) -> UIView {
        TheKPISucKhoeGonView(
            tieuDe: tieuDe,
            giaTri: giaTri,
            phuDe: phuDe,
            mauBatDau: mauBatDau,
            mauKetThuc: mauKetThuc,
            laXuatAnh: laCheDoXuatAnhRong
        )
    }

    private func tinhChieuCaoDongMon(_ m: MonThiDuaNhanVien, rongCotTen: CGFloat) -> CGFloat {
        let chuoiTen = "\(m.tenNganhHang) (\(m.loaiChiTieu.maThe))"
        let fontTen = UIFont.systemFont(ofSize: 12.0, weight: .bold)
        let rectTen = (chuoiTen as NSString).boundingRect(
            with: CGSize(width: max(60, rongCotTen - 12), height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTen],
            context: nil
        )
        return max(44, ceil(rectTen.height) + 16)
    }

    private func taoKhungBangMonThiDua(danhSachMon: [MonThiDuaNhanVien]) -> (view: UIView, chieuCao: CGFloat) {
        let cacRong = chieuRongCot
        let rongBang = tongChieuRongBang
        let caoHeader: CGFloat = 38
        let cacCaoDong: [CGFloat] = danhSachMon.isEmpty
            ? [52]
            : danhSachMon.map { tinhChieuCaoDongMon($0, rongCotTen: cacRong[1]) }
        let tongCao = caoHeader + cacCaoDong.reduce(0, +)

        let khungBang = UIView(frame: CGRect(x: 0, y: 0, width: rongBang, height: tongCao))
        khungBang.backgroundColor = laCheDoXuatAnhRong ? .white : BangMauBCTD.nenThe
        if laCheDoXuatAnhRong {
            khungBang.layer.cornerRadius = 10
            khungBang.layer.borderWidth = 1
            khungBang.layer.borderColor = UIColor(red: 0.85, green: 0.88, blue: 0.93, alpha: 1).cgColor
            khungBang.clipsToBounds = true
        }

        // Dòng Header bảng
        let headerView = UIView(frame: CGRect(x: 0, y: 0, width: rongBang, height: caoHeader))
        headerView.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1) : BangMauBCTD.nenHeaderPhu
        let tieuDeCot = ["#", "MÔN THI ĐUA", "THỰC HIỆN", "TARGET", "% HT", "% HT ST", "CÒN LẠI", "TIẾN ĐỘ"]
        var xH: CGFloat = 0
        for (i, chu) in tieuDeCot.enumerated() {
            let w = cacRong[i]
            let lb = UILabel(frame: CGRect(x: xH + 4, y: 2, width: w - 8, height: caoHeader - 4))
            lb.text = chu
            lb.font = .systemFont(ofSize: 10.5, weight: .heavy)
            lb.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.25, green: 0.31, blue: 0.40, alpha: 1) : BangMauBCTD.chuPhu
            lb.numberOfLines = 2
            lb.textAlignment = (i == 1) ? .left : (i == 2 || i == 3 || i == 6 ? .right : .center)
            headerView.addSubview(lb)
            xH += w
        }
        let vachDuoiHeader = UIView(frame: CGRect(x: 0, y: caoHeader - 1, width: rongBang, height: 1))
        vachDuoiHeader.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.84, green: 0.88, blue: 0.93, alpha: 1) : BangMauBCTD.vienThe
        headerView.addSubview(vachDuoiHeader)
        khungBang.addSubview(headerView)

        if danhSachMon.isEmpty {
            let lbTrong = UILabel(frame: CGRect(x: 0, y: caoHeader, width: rongBang, height: 52))
            lbTrong.text = "Không có môn thi đua nào trong bộ lọc này."
            lbTrong.font = .systemFont(ofSize: 12.5, weight: .medium)
            lbTrong.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.45, green: 0.51, blue: 0.60, alpha: 1) : BangMauBCTD.chuMo
            lbTrong.textAlignment = .center
            khungBang.addSubview(lbTrong)
            return (khungBang, tongCao)
        }

        let fontSo = UIFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .bold)
        var yDong: CGFloat = caoHeader
        let mauChuChinhBang = laCheDoXuatAnhRong ? UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1) : BangMauBCTD.chuChinh
        let mauChuPhuBang = laCheDoXuatAnhRong ? UIColor(red: 0.40, green: 0.46, blue: 0.55, alpha: 1) : BangMauBCTD.chuPhu

        for (idx, m) in danhSachMon.enumerated() {
            let caoDong = cacCaoDong[idx]
            let dongControl = UIControl(frame: CGRect(x: 0, y: yDong, width: rongBang, height: caoDong))
            dongControl.tag = idx
            if m.daDat {
                dongControl.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.93, green: 0.99, blue: 0.95, alpha: 1) : BangMauBCTD.xanhDatNenDong
            } else if m.phanTramHT >= 70.0 {
                dongControl.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 1) : BangMauBCTD.vangKhaNenDong
            } else {
                dongControl.backgroundColor = laCheDoXuatAnhRong
                    ? ((idx % 2 == 0) ? UIColor(red: 1.0, green: 0.96, blue: 0.96, alpha: 0.65) : UIColor(red: 1.0, green: 0.94, blue: 0.95, alpha: 0.85))
                    : ((idx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.doYeuNenDong)
            }
            if !laCheDoXuatAnhRong {
                dongControl.addAction(UIAction { [weak self] _ in
                    self?.moSuaMonThiDuaCaNhan(m)
                }, for: .touchUpInside)
            }

            var x: CGFloat = 0
            for i in 0..<cacRong.count {
                let w = cacRong[i]
                let rect = CGRect(x: x, y: 0, width: w, height: caoDong)
                switch i {
                case 0: // #
                    let lb = UILabel(frame: rect)
                    lb.text = "\(idx + 1)"
                    lb.font = fontSo
                    lb.textColor = mauChuPhuBang
                    lb.textAlignment = .center
                    lb.isUserInteractionEnabled = false
                    dongControl.addSubview(lb)

                case 1: // MÔN THI ĐUA
                    let lb = UILabel(frame: rect.insetBy(dx: 6, dy: 4))
                    lb.text = "\(m.tenNganhHang) (\(m.loaiChiTieu.maThe))"
                    lb.font = .systemFont(ofSize: 12.0, weight: .bold)
                    lb.textColor = mauChuChinhBang
                    lb.numberOfLines = 0
                    lb.lineBreakMode = .byWordWrapping
                    lb.isUserInteractionEnabled = false
                    dongControl.addSubview(lb)

                case 2: // THỰC HIỆN
                    let lb = UILabel(frame: rect.insetBy(dx: 6, dy: 2))
                    lb.text = m.thucHien.chuoiSoVN
                    lb.font = fontSo
                    lb.textColor = mauChuChinhBang
                    lb.textAlignment = .right
                    lb.isUserInteractionEnabled = false
                    dongControl.addSubview(lb)

                case 3: // TARGET
                    let lb = UILabel(frame: rect.insetBy(dx: 6, dy: 2))
                    lb.text = m.targetCaNhan.chuoiSoVN
                    lb.font = fontSo
                    lb.textColor = mauChuPhuBang
                    lb.textAlignment = .right
                    lb.isUserInteractionEnabled = false
                    dongControl.addSubview(lb)

                case 4: // % HT (Pill badge)
                    let pill = UILabel(frame: rect.insetBy(dx: 5, dy: max(6, (caoDong - 26) / 2)))
                    pill.text = m.phanTramHT.chuoiPhanTramVN
                    pill.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy)
                    pill.textAlignment = .center
                    pill.layer.cornerRadius = 6
                    pill.clipsToBounds = true
                    pill.isUserInteractionEnabled = false
                    if m.daDat {
                        pill.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.82, green: 0.96, blue: 0.87, alpha: 1) : BangMauBCTD.xanhDatPill
                        pill.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.05, green: 0.48, blue: 0.24, alpha: 1) : BangMauBCTD.xanhDatChu
                    } else if m.phanTramHT >= 70.0 {
                        pill.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.99, green: 0.92, blue: 0.76, alpha: 1) : BangMauBCTD.vangKhaPill
                        pill.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.72, green: 0.36, blue: 0.04, alpha: 1) : BangMauBCTD.vangKhaChu
                    } else {
                        pill.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.98, green: 0.84, blue: 0.86, alpha: 1) : BangMauBCTD.doYeuPill
                        pill.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.76, green: 0.12, blue: 0.16, alpha: 1) : BangMauBCTD.doYeuChu
                    }
                    dongControl.addSubview(pill)

                case 5: // % HT ST
                    let lb = UILabel(frame: rect.insetBy(dx: 4, dy: 2))
                    lb.text = m.phanTramSieuThi.chuoiPhanTramVN
                    lb.font = fontSo
                    lb.textColor = UIColor(red: 0.42, green: 0.48, blue: 0.56, alpha: 1)
                    lb.textAlignment = .center
                    lb.isUserInteractionEnabled = false
                    dongControl.addSubview(lb)

                case 6: // CÒN LẠI
                    let lb = UILabel(frame: rect.insetBy(dx: 6, dy: 2))
                    if m.conLai <= 0.005 {
                        let vuot = abs(m.conLai)
                        lb.text = vuot > 0.005 ? "+\(vuot.chuoiSoVN)" : "0,00"
                        lb.textColor = UIColor(red: 0.05, green: 0.50, blue: 0.24, alpha: 1)
                    } else {
                        lb.text = m.conLai.chuoiSoVN
                        lb.textColor = UIColor(red: 0.78, green: 0.12, blue: 0.16, alpha: 1)
                    }
                    lb.font = fontSo
                    lb.textAlignment = .right
                    lb.isUserInteractionEnabled = false
                    dongControl.addSubview(lb)

                case 7: // TIẾN ĐỘ (Thanh + chấm tròn đầu thanh như ảnh mẫu)
                    let leThanh: CGFloat = 10
                    let rongTrack = w - leThanh * 2
                    let yTrack = (caoDong - 6) / 2
                    let track = UIView(frame: CGRect(x: x + leThanh, y: yTrack, width: rongTrack, height: 6))
                    track.backgroundColor = UIColor(red: 0.89, green: 0.91, blue: 0.95, alpha: 1)
                    track.layer.cornerRadius = 3
                    track.clipsToBounds = true
                    track.isUserInteractionEnabled = false

                    let mauTienDo: UIColor = m.daDat
                        ? UIColor(red: 0.08, green: 0.62, blue: 0.30, alpha: 1)
                        : (m.phanTramHT >= 70.0
                            ? UIColor(red: 0.95, green: 0.56, blue: 0.05, alpha: 1)
                            : UIColor(red: 0.84, green: 0.16, blue: 0.20, alpha: 1))
                    let pct = CGFloat(min(1.0, max(0.04, m.phanTramHT / 100.0)))
                    let fill = UIView(frame: CGRect(x: 0, y: 0, width: rongTrack * pct, height: 6))
                    fill.backgroundColor = mauTienDo
                    fill.layer.cornerRadius = 3
                    track.addSubview(fill)
                    dongControl.addSubview(track)

                    let cham = UIView(frame: CGRect(x: x + leThanh - 2, y: (caoDong - 8) / 2, width: 8, height: 8))
                    cham.backgroundColor = mauTienDo
                    cham.layer.cornerRadius = 4
                    cham.isUserInteractionEnabled = false
                    dongControl.addSubview(cham)

                default:
                    break
                }
                x += w
            }

            let vachNgang = UIView(frame: CGRect(x: 0, y: caoDong - 0.5, width: rongBang, height: 0.5))
            vachNgang.backgroundColor = UIColor(red: 0.88, green: 0.90, blue: 0.94, alpha: 1)
            vachNgang.isUserInteractionEnabled = false
            dongControl.addSubview(vachNgang)

            khungBang.addSubview(dongControl)
            yDong += caoDong
        }

        return (khungBang, tongCao)
    }

    private func docSo(_ text: String?) -> Double? {
        let s = (text ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !s.isEmpty else { return nil }
        return Double(s)
    }

    private static func dinhDangPhanTramSucKhoe(_ v: Double) -> String {
        if abs(v - round(v)) >= 0.05 {
            return String(format: "%.1f%%", v).replacingOccurrences(of: ".", with: ",")
        }
        return "\(Int(round(v)))%"
    }

    private func taoKhungDoanhThu6Muc(sk: DuLieuSucKhoeBoSungNV?, dsTatCaNV: [TongHopNhanVien]) -> UIView {
        let khung = UIView()
        khung.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.94, green: 0.97, blue: 1.0, alpha: 1) : BangMauBCTD.nenThePhu
        khung.layer.cornerRadius = 12
        khung.layer.borderWidth = 1
        khung.layer.borderColor = (laCheDoXuatAnhRong ? UIColor(red: 0.82, green: 0.89, blue: 0.98, alpha: 1) : BangMauBCTD.vienXanhNhat).cgColor

        let dsCoDT = dsTatCaNV.filter { abs($0.doanhThuQD) > 0.001 || abs($0.soLuongDon) > 0.001 }
        let tbDTQDTuBang: Double? = !dsCoDT.isEmpty
            ? (dsCoDT.map(\.doanhThuQD).reduce(0, +) / Double(dsCoDT.count))
            : nil
        let tbBillTuBang: Double? = !dsCoDT.isEmpty
            ? (dsCoDT.map(\.soLuongDon).reduce(0, +) / Double(dsCoDT.count))
            : nil
        let tbQuyDoiTuBang: Double? = !dsCoDT.isEmpty
            ? (dsCoDT.map(\.phanTramTiTrong).reduce(0, +) / Double(dsCoDT.count))
            : nil

        let dtQD: Double = {
            if abs(tongHop.doanhThuQD) > 0.0001 { return tongHop.doanhThuQD }
            if let v = sk?.doanhThuQDSucKhoe, abs(v) > 0.0001 { return v }
            return 0
        }()
        let tbDTQD = sk?.tbDoanhThuQDSieuThi ?? tbDTQDTuBang

        let tgInfo = KhoDuLieu.dungChung.targetDoanhThuMoiNhanVien(
            cho: ngay,
            cheDo: cheDo,
            soNhanVien: dsTatCaNV.isEmpty ? nil : dsTatCaNV.count
        )
        let mtQDTuSieuThi = tgInfo.targetMoiNV
        let mtQD: Double = {
            if mtQDTuSieuThi > 0.0001 { return mtQDTuSieuThi }
            if (sk?.mucTieuTargetQD ?? 0) > 40 { return sk?.mucTieuTargetQD ?? 0 }
            if (tongHop.doanhThuCaNhan?.target ?? 0) > 40 { return tongHop.doanhThuCaNhan?.target ?? 0 }
            return 0
        }()
        let ptTarget: Double = {
            if mtQDTuSieuThi > 0.0001 {
                return (dtQD / mtQDTuSieuThi) * 100.0
            }
            if let v = sk?.phanTramTarget, abs(v) > 0.0001 { return v }
            if mtQD > 0 && abs(dtQD) > 0.0001 { return (dtQD / mtQD) * 100.0 }
            return tongHop.doanhThuCaNhan?.phanTramHT ?? 0
        }()
        let tbTarget: Double? = {
            if mtQDTuSieuThi > 0.0001, let tbDT = tbDTQDTuBang, tbDT > 0 {
                return (tbDT / mtQDTuSieuThi) * 100.0
            }
            return sk?.tbPhanTramTarget
        }()

        let soBill: Double = {
            if abs(tongHop.soLuongDon) > 0.0001 { return tongHop.soLuongDon }
            if let v = sk?.soLuotBillBanHang, abs(v) > 0.0001 { return v }
            return 0
        }()
        let tbBill = sk?.tbSoLuotBillBanHang ?? tbBillTuBang

        let ptQuyDoi: Double = {
            if abs(tongHop.phanTramTiTrong) > 0.0001 { return tongHop.phanTramTiTrong }
            if let v = sk?.phanTramQuyDoi, abs(v) > 0.0001 { return v }
            return 0
        }()
        let tbQuyDoi = sk?.tbPhanTramQuyDoi ?? tbQuyDoiTuBang

        let ptTraCham = (sk?.phanTramTraCham ?? 0) > 0 ? (sk?.phanTramTraCham ?? 0) : max(0, tongHop.doanhThuCaNhan?.phanTramTraGop ?? 0)
        let tbTraCham = sk?.tbPhanTramTraCham

        let ptBanKem = max(0, sk?.phanTramBanKem ?? 0)
        let tbBanKem = sk?.tbPhanTramBanKem

        func trangThaiSoVoiTB(_ giaTri: Double, _ tb: Double?) -> TheChiSoSucKhoeView.TrangThaiThe {
            if let tb = tb, tb > 0 {
                return giaTri >= tb - 0.001 ? .dat : .chuaDat
            }
            return giaTri > 0 ? .dat : (giaTri < 0 ? .chuaDat : .chuaCoSo)
        }

        let tt1 = trangThaiSoVoiTB(dtQD, tbDTQD)
        let tt2 = trangThaiSoVoiTB(ptTarget, tbTarget)
        let tt3 = trangThaiSoVoiTB(soBill, tbBill)
        let tt4 = trangThaiSoVoiTB(ptQuyDoi, tbQuyDoi)
        let tt5 = trangThaiSoVoiTB(ptTraCham, tbTraCham)
        let tt6 = trangThaiSoVoiTB(ptBanKem, tbBanKem)
        let soMucDat = [tt1, tt2, tt3, tt4, tt5, tt6].filter { $0 == .dat }.count

        let lbTieuDe = UILabel()
        lbTieuDe.text = "DOANH THU (\(cheDo.tieuDe.uppercased()))"
        lbTieuDe.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbTieuDe.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.08, green: 0.32, blue: 0.78, alpha: 1) : BangMauBCTD.xanhChuDaoDam

        let lbDem = UILabel()
        lbDem.text = " \(soMucDat)/6 "
        lbDem.font = .monospacedDigitSystemFont(ofSize: 11.0, weight: .heavy)
        lbDem.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.08, green: 0.32, blue: 0.78, alpha: 1) : BangMauBCTD.xanhChuDaoDam
        lbDem.backgroundColor = laCheDoXuatAnhRong ? UIColor.white : BangMauBCTD.nenHeaderPhu
        lbDem.layer.cornerRadius = 6
        lbDem.clipsToBounds = true

        let lbTargetDTNV = UILabel()
        lbTargetDTNV.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
        lbTargetDTNV.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.08, green: 0.32, blue: 0.78, alpha: 1) : BangMauBCTD.xanhChuDaoDam
        lbTargetDTNV.textAlignment = .right
        lbTargetDTNV.numberOfLines = 1
        lbTargetDTNV.adjustsFontSizeToFitWidth = true
        lbTargetDTNV.minimumScaleFactor = 0.8
        if mtQD > 0.0001 {
            lbTargetDTNV.text = "🎯 Target: \(mtQD.chuoiSoMotLeVN) tr"
            lbTargetDTNV.isHidden = false
        } else {
            lbTargetDTNV.text = nil
            lbTargetDTNV.isHidden = true
        }

        let hangDau = UIStackView(arrangedSubviews: [lbTieuDe, lbDem, UIView(), lbTargetDTNV])
        hangDau.axis = .horizontal
        hangDau.spacing = 6
        hangDau.alignment = .center

        let phuKhoanVay: String? = abs(tongHop.dtQDKhoanVay) > 0.001 ? "Vay: \(tongHop.dtQDKhoanVay.chuoiSoMotLeVN) tr" : nil
        let the1 = TheChiSoSucKhoeView(
            tieuDe: "DOANH THU QĐ",
            giaTri: "\(dtQD.chuoiSoMotLeVN) tr",
            chuoiTB: tbDTQD != nil ? "TB \(tbDTQD!.chuoiSoMotLeVN) tr" : "TB 0 tr",
            chuoiPhu: phuKhoanVay,
            trangThai: tt1,
            laXuatAnh: laCheDoXuatAnhRong
        )
        let the2 = TheChiSoSucKhoeView(
            tieuDe: "% TARGET",
            giaTri: Self.dinhDangPhanTramSucKhoe(ptTarget),
            chuoiTB: tbTarget != nil ? "TB \(Self.dinhDangPhanTramSucKhoe(tbTarget!))" : "TB 0%",
            chuoiPhu: mtQD > 0 ? "MT \(mtQD.chuoiSoMotLeVN) tr" : nil,
            trangThai: tt2,
            laXuatAnh: laCheDoXuatAnhRong
        )
        let the3 = TheChiSoSucKhoeView(
            tieuDe: "SỐ LƯỢT BILL",
            giaTri: soBill.chuoiSoNguyenVN,
            chuoiTB: tbBill != nil ? "TB \(tbBill!.chuoiSoNguyenVN)" : "TB 0",
            trangThai: tt3,
            laXuatAnh: laCheDoXuatAnhRong
        )
        let the4 = TheChiSoSucKhoeView(
            tieuDe: "% TỈ TRỌNG / QĐ",
            giaTri: Self.dinhDangPhanTramSucKhoe(ptQuyDoi),
            chuoiTB: tbQuyDoi != nil ? "TB \(Self.dinhDangPhanTramSucKhoe(tbQuyDoi!))" : "TB 0%",
            trangThai: tt4,
            laXuatAnh: laCheDoXuatAnhRong
        )
        let the5 = TheChiSoSucKhoeView(
            tieuDe: "% TRẢ CHẬM",
            giaTri: Self.dinhDangPhanTramSucKhoe(ptTraCham),
            chuoiTB: tbTraCham != nil ? "TB \(Self.dinhDangPhanTramSucKhoe(tbTraCham!))" : "TB 0%",
            trangThai: tt5,
            laXuatAnh: laCheDoXuatAnhRong
        )
        let the6 = TheChiSoSucKhoeView(
            tieuDe: "% BÁN KÈM",
            giaTri: Self.dinhDangPhanTramSucKhoe(ptBanKem),
            chuoiTB: tbBanKem != nil ? "TB \(Self.dinhDangPhanTramSucKhoe(tbBanKem!))" : "TB 0%",
            trangThai: tt6,
            laXuatAnh: laCheDoXuatAnhRong
        )

        let nganLuoi = UIStackView()
        nganLuoi.axis = .vertical
        nganLuoi.spacing = 5

        if laCheDoXuatAnhRong {
            let hang1 = UIStackView(arrangedSubviews: [the1, the2, the3])
            hang1.axis = .horizontal
            hang1.spacing = 6
            hang1.distribution = .fillEqually

            let hang2 = UIStackView(arrangedSubviews: [the4, the5, the6])
            hang2.axis = .horizontal
            hang2.spacing = 6
            hang2.distribution = .fillEqually

            nganLuoi.addArrangedSubview(hang1)
            nganLuoi.addArrangedSubview(hang2)
        } else {
            for cap in [[the1, the2], [the3, the4], [the5, the6]] {
                let h = UIStackView(arrangedSubviews: cap)
                h.axis = .horizontal
                h.spacing = 5
                h.distribution = .fillEqually
                nganLuoi.addArrangedSubview(h)
            }
        }

        let ngan = UIStackView(arrangedSubviews: [hangDau, nganLuoi])
        ngan.axis = .vertical
        ngan.spacing = 5
        ngan.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: khung.topAnchor, constant: 7),
            ngan.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -7),
            ngan.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 8),
            ngan.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -8)
        ])
        return khung
    }

    private func taoKhungGioCong2Muc(sk: DuLieuSucKhoeBoSungNV?, dsTatCaNV: [TongHopNhanVien]) -> UIView {
        let khung = UIView()
        khung.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.94, green: 0.96, blue: 1.0, alpha: 1) : BangMauBCTD.nenThePhu
        khung.layer.cornerRadius = 12
        khung.layer.borderWidth = 1
        khung.layer.borderColor = (laCheDoXuatAnhRong ? UIColor(red: 0.80, green: 0.86, blue: 0.98, alpha: 1) : BangMauBCTD.vienXanhNhat).cgColor

        let gcTaiST: Double = {
            if tongHop.gioCongTaiST > 0.0001 { return tongHop.gioCongTaiST }
            if let v = sk?.gioCongTaiST, v > 0.0001 { return v }
            if let v = tongHop.doanhThuCaNhan?.gioCong, v > 0.0001 { return v }
            return 0
        }()
        let gcHoTro: Double = {
            if tongHop.gioCongHoTro > 0.0001 { return tongHop.gioCongHoTro }
            if let v = sk?.gioCongHoTroSTKhac, v > 0.0001 { return v }
            if let v = tongHop.doanhThuCaNhan?.gioCongHoTro, v > 0.0001 { return v }
            return 0
        }()
        let tongGC = gcTaiST + gcHoTro

        let dsCoGC = dsTatCaNV.filter { $0.gioCongTaiST > 0.001 || $0.gioCongHoTro > 0.001 }
        let tbGCTaiST: Double? = !dsCoGC.isEmpty
            ? (dsCoGC.map(\.gioCongTaiST).reduce(0, +) / Double(dsCoGC.count))
            : nil
        let tbGCHoTro: Double? = !dsCoGC.isEmpty
            ? (dsCoGC.map(\.gioCongHoTro).reduce(0, +) / Double(dsCoGC.count))
            : nil

        let tt1: TheChiSoSucKhoeView.TrangThaiThe = {
            guard gcTaiST > 0.001 else { return .chuaCoSo }
            if let tb = tbGCTaiST, tb > 0 {
                return gcTaiST >= tb - 0.001 ? .dat : .chuaDat
            }
            return .dat
        }()
        let tt2: TheChiSoSucKhoeView.TrangThaiThe = {
            if gcHoTro > 0.001 { return .dat }
            if gcTaiST > 0.001 { return .chuaCoSo }
            return .chuaCoSo
        }()

        let lbTieuDe = UILabel()
        lbTieuDe.text = "⏱️ GIỜ CÔNG (\(cheDo.tieuDe.uppercased()))"
        lbTieuDe.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbTieuDe.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.14, green: 0.30, blue: 0.76, alpha: 1) : BangMauBCTD.xanhChuDaoDam

        let lbTong = UILabel()
        lbTong.text = " Tổng: \(tongGC.chuoiSoMotLeVN) giờ "
        lbTong.font = .monospacedDigitSystemFont(ofSize: 11.0, weight: .heavy)
        lbTong.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.14, green: 0.30, blue: 0.76, alpha: 1) : BangMauBCTD.xanhChuDaoDam
        lbTong.backgroundColor = laCheDoXuatAnhRong ? .white : BangMauBCTD.nenHeaderPhu
        lbTong.layer.cornerRadius = 6
        lbTong.clipsToBounds = true

        let hangDau = UIStackView(arrangedSubviews: [lbTieuDe, lbTong, UIView()])
        hangDau.axis = .horizontal
        hangDau.spacing = 6
        hangDau.alignment = .center

        let the1 = TheChiSoSucKhoeView(
            tieuDe: "GIỜ CÔNG TẠI ST",
            giaTri: "\(gcTaiST.chuoiSoMotLeVN) giờ",
            chuoiTB: tbGCTaiST != nil ? "TB \(tbGCTaiST!.chuoiSoMotLeVN)h" : "TB 0,0h",
            trangThai: tt1,
            laXuatAnh: laCheDoXuatAnhRong
        )
        let the2 = TheChiSoSucKhoeView(
            tieuDe: "GIỜ CÔNG HỖ TRỢ",
            giaTri: "\(gcHoTro.chuoiSoMotLeVN) giờ",
            chuoiTB: tbGCHoTro != nil ? "TB \(tbGCHoTro!.chuoiSoMotLeVN)h" : "TB 0,0h",
            trangThai: tt2,
            laXuatAnh: laCheDoXuatAnhRong
        )

        let hangThe = UIStackView(arrangedSubviews: [the1, the2])
        hangThe.axis = .horizontal
        hangThe.spacing = 5
        hangThe.distribution = .fillEqually

        let ngan = UIStackView(arrangedSubviews: [hangDau, hangThe])
        ngan.axis = .vertical
        ngan.spacing = 5
        ngan.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: khung.topAnchor, constant: 7),
            ngan.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -7),
            ngan.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 8),
            ngan.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -8)
        ])
        return khung
    }

    private func taoKhungDoanhThuQDTungThang(dsThang: [DoanhThuQDTungThangNV]) -> UIView {
        let khung = UIView()
        khung.backgroundColor = BangMauBCTD.nenThe
        khung.layer.cornerRadius = 12
        khung.layer.borderWidth = 1
        khung.layer.borderColor = UIColor(red: 0.85, green: 0.90, blue: 0.98, alpha: 1).cgColor

        if !laCheDoXuatAnhRong {
            khung.isUserInteractionEnabled = true
            let tap = UITapGestureRecognizer(target: self, action: #selector(bamSuaDoanhThuQDTungThang))
            khung.addGestureRecognizer(tap)
        }

        let hangTieuDe = UIStackView()
        hangTieuDe.axis = .horizontal
        hangTieuDe.alignment = .center
        hangTieuDe.distribution = .equalSpacing
        hangTieuDe.translatesAutoresizingMaskIntoConstraints = false

        let lbTieuDe = UILabel()
        lbTieuDe.text = "📊 DOANH THU QĐ TỪNG THÁNG"
        lbTieuDe.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbTieuDe.textColor = UIColor(red: 0.12, green: 0.25, blue: 0.68, alpha: 1)

        let lbDonVi = UILabel()
        lbDonVi.text = laCheDoXuatAnhRong ? "Đơn vị: triệu đồng" : "Đơn vị: tr · Chạm nhập ✎"
        lbDonVi.font = .systemFont(ofSize: 10.5, weight: .medium)
        lbDonVi.textColor = laCheDoXuatAnhRong ? BangMauBCTD.chuPhu : UIColor(red: 0.11, green: 0.39, blue: 0.93, alpha: 1)

        hangTieuDe.addArrangedSubview(lbTieuDe)
        hangTieuDe.addArrangedSubview(lbDonVi)
        khung.addSubview(hangTieuDe)

        if dsThang.isEmpty {
            let lbTrong = UILabel()
            lbTrong.text = "Chưa có số liệu các tháng — chạm vào đây để nhập doanh thu QĐ"
            lbTrong.font = .systemFont(ofSize: 11.5, weight: .medium)
            lbTrong.textColor = BangMauBCTD.chuPhu
            lbTrong.textAlignment = .center
            lbTrong.numberOfLines = 2
            lbTrong.translatesAutoresizingMaskIntoConstraints = false
            khung.addSubview(lbTrong)

            NSLayoutConstraint.activate([
                hangTieuDe.topAnchor.constraint(equalTo: khung.topAnchor, constant: 10),
                hangTieuDe.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 12),
                hangTieuDe.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -12),

                lbTrong.topAnchor.constraint(equalTo: hangTieuDe.bottomAnchor, constant: 12),
                lbTrong.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 12),
                lbTrong.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -12),
                lbTrong.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -14),
            ])
            return khung
        }

        let hangCot = UIStackView()
        hangCot.axis = .horizontal
        hangCot.alignment = .bottom
        hangCot.distribution = .fillEqually
        hangCot.spacing = 8
        hangCot.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(hangCot)

        let maxVal: Double = max(1.0, dsThang.map { $0.doanhThuQD }.max() ?? 1.0)
        let maxBarH: CGFloat = 68

        for (idx, item) in dsThang.enumerated() {
            let col = UIStackView()
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 4

            let lbVal = UILabel()
            lbVal.text = item.doanhThuQD.chuoiSoMotLeVN
            lbVal.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
            lbVal.textColor = BangMauBCTD.chuChinh
            lbVal.textAlignment = .center
            lbVal.adjustsFontSizeToFitWidth = true
            lbVal.minimumScaleFactor = 0.75

            let barH: CGFloat = max(10.0, CGFloat(item.doanhThuQD / maxVal) * maxBarH)
            let bar = UIView()
            let laThangCuoi = (idx == dsThang.count - 1)
            bar.backgroundColor = laThangCuoi
                ? UIColor(red: 0.11, green: 0.39, blue: 0.93, alpha: 1)
                : UIColor(red: 0.20, green: 0.46, blue: 0.96, alpha: 0.85)
            bar.layer.cornerRadius = 5
            bar.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            bar.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                bar.widthAnchor.constraint(equalToConstant: laCheDoXuatAnhRong ? 38 : 30),
                bar.heightAnchor.constraint(equalToConstant: barH),
            ])

            let lbThang = UILabel()
            lbThang.text = item.nhanThang
            lbThang.font = .monospacedDigitSystemFont(ofSize: 9.5, weight: laThangCuoi ? .bold : .medium)
            lbThang.textColor = laThangCuoi ? UIColor(red: 0.12, green: 0.25, blue: 0.68, alpha: 1) : BangMauBCTD.chuPhu
            lbThang.textAlignment = .center
            lbThang.adjustsFontSizeToFitWidth = true
            lbThang.minimumScaleFactor = 0.75

            col.addArrangedSubview(lbVal)
            col.addArrangedSubview(bar)
            col.addArrangedSubview(lbThang)
            hangCot.addArrangedSubview(col)
        }

        NSLayoutConstraint.activate([
            hangTieuDe.topAnchor.constraint(equalTo: khung.topAnchor, constant: 10),
            hangTieuDe.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 12),
            hangTieuDe.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -12),

            hangCot.topAnchor.constraint(equalTo: hangTieuDe.bottomAnchor, constant: 10),
            hangCot.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 10),
            hangCot.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -10),
            hangCot.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -10),
            hangCot.heightAnchor.constraint(greaterThanOrEqualToConstant: maxBarH + 38),
        ])

        return khung
    }

    @objc private func bamSuaDoanhThuQDTungThang() {
        guard let vc = timViewControllerCha() else { return }
        let kho = KhoDuLieu.dungChung
        let ds6Thang = kho.cacNhanThangGanNhat(denNgay: ngay, soThang: 6)
        let hienCo = kho.doanhThuQDTungThangCuaNhanVien(maNV: tongHop.nhanVien.maNV, denNgay: ngay, soThang: 6)
        var mapHienCo: [String: Double] = [:]
        for item in hienCo {
            mapHienCo[item.nhanThang] = item.doanhThuQD
        }

        let hop = UIAlertController(
            title: "Doanh thu QĐ từng tháng",
            message: "\(tongHop.nhanVien.hoTen) (Đơn vị: triệu đồng)\nNhập số mới hoặc để trống để xoá số nhập tay:",
            preferredStyle: .alert
        )

        for thang in ds6Thang {
            let nhan = thang.nhanThang
            let giaTriCu = mapHienCo[nhan]
            hop.addTextField { tf in
                let lbLeft = UILabel(frame: CGRect(x: 0, y: 0, width: 72, height: 22))
                lbLeft.text = " \(nhan): "
                lbLeft.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
                lbLeft.textColor = UIColor(red: 0.12, green: 0.25, blue: 0.68, alpha: 1)
                tf.leftView = lbLeft
                tf.leftViewMode = .always
                tf.placeholder = "triệu đồng"
                tf.keyboardType = .decimalPad
                tf.clearButtonMode = .whileEditing
                if let val = giaTriCu, val > 0.0001 {
                    tf.text = String(format: "%.1f", val)
                }
            }
        }

        hop.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
            guard let self else { return }
            let fields = hop.textFields ?? []
            var duLieuMoi: [String: Double] = [:]
            for (idx, thang) in ds6Thang.enumerated() {
                guard idx < fields.count else { continue }
                let raw = (fields[idx].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !raw.isEmpty, let val = self.docSo(raw), val > 0.0001 {
                    duLieuMoi[thang.nhanThang] = val
                } else {
                    duLieuMoi[thang.nhanThang] = 0
                }
            }
            KhoDuLieu.dungChung.capNhatDoanhThuQDTungThangNhanVien(
                maNV: self.tongHop.nhanVien.maNV,
                cho: self.ngay,
                duLieuMoi: duLieuMoi
            )
            self.dungGiaoDien()
            self.khiYeuCauCapNhat?()
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        vc.present(hop, animated: true)
    }


    private static func veKhungDoanhThuQDTungThang(
        rDTThang: CGRect,
        dsThang: [DoanhThuQDTungThangNV],
        pLeft: NSParagraphStyle,
        pRight: NSParagraphStyle,
        pCenter: NSParagraphStyle
    ) {
        let pathDTThang = UIBezierPath(roundedRect: rDTThang, cornerRadius: 10)
        UIColor(red: 0.97, green: 0.985, blue: 1.0, alpha: 1).setFill()
        pathDTThang.fill()
        UIColor(red: 0.82, green: 0.88, blue: 0.97, alpha: 1).setStroke()
        pathDTThang.lineWidth = 1
        pathDTThang.stroke()

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 11.5, weight: .heavy),
            .foregroundColor: UIColor(red: 0.12, green: 0.25, blue: 0.68, alpha: 1),
            .paragraphStyle: pLeft
        ]
        ("DOANH THU QĐ TỪNG THÁNG" as NSString).draw(
            in: CGRect(x: rDTThang.minX + 12, y: rDTThang.minY + 10, width: 260, height: 16),
            withAttributes: titleAttrs
        )

        let unitAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .medium),
            .foregroundColor: UIColor(red: 0.42, green: 0.47, blue: 0.56, alpha: 1),
            .paragraphStyle: pRight
        ]
        ("Đơn vị: triệu đồng" as NSString).draw(
            in: CGRect(x: rDTThang.maxX - 150, y: rDTThang.minY + 10, width: 138, height: 16),
            withAttributes: unitAttrs
        )

        let maxBarVal: Double = max(1.0, dsThang.map { $0.doanhThuQD }.max() ?? 1.0)
        let countBars: CGFloat = CGFloat(dsThang.count)
        let chartLeft: CGFloat = rDTThang.minX + 16
        let chartW: CGFloat = rDTThang.width - 32
        let slotW: CGFloat = chartW / max(1.0, countBars)
        let barW: CGFloat = min(58.0, max(28.0, slotW * 0.46))
        let barBaseY: CGFloat = rDTThang.maxY - 26
        let maxBarH: CGFloat = 72.0

        let mauCuoi = UIColor(red: 0.11, green: 0.39, blue: 0.93, alpha: 1)
        let mauThuong = UIColor(red: 0.20, green: 0.47, blue: 0.96, alpha: 0.88)
        let mauChuGiaTri = UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1)
        let mauChuThangCuoi = UIColor(red: 0.12, green: 0.25, blue: 0.68, alpha: 1)
        let mauChuThangThuong = UIColor(red: 0.45, green: 0.50, blue: 0.58, alpha: 1)

        let valAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .bold),
            .foregroundColor: mauChuGiaTri,
            .paragraphStyle: pCenter
        ]
        let monthAttrsCuoi: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold),
            .foregroundColor: mauChuThangCuoi,
            .paragraphStyle: pCenter
        ]
        let monthAttrsThuong: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .medium),
            .foregroundColor: mauChuThangThuong,
            .paragraphStyle: pCenter
        ]

        for (idx, item) in dsThang.enumerated() {
            let cx: CGFloat = chartLeft + slotW * (CGFloat(idx) + 0.5)
            let ratio: CGFloat = CGFloat(item.doanhThuQD / maxBarVal)
            let bh: CGFloat = max(8.0, ratio * maxBarH)
            let rBar = CGRect(x: cx - barW / 2.0, y: barBaseY - bh, width: barW, height: bh)
            let laCuoi = (idx == dsThang.count - 1)
            let barPath = UIBezierPath(
                roundedRect: rBar,
                byRoundingCorners: [.topLeft, .topRight],
                cornerRadii: CGSize(width: 6, height: 6)
            )
            (laCuoi ? mauCuoi : mauThuong).setFill()
            barPath.fill()

            (item.doanhThuQD.chuoiSoMotLeVN as NSString).draw(
                in: CGRect(x: cx - slotW / 2.0, y: rBar.minY - 17, width: slotW, height: 15),
                withAttributes: valAttrs
            )
            (item.nhanThang as NSString).draw(
                in: CGRect(x: cx - slotW / 2.0, y: barBaseY + 5, width: slotW, height: 15),
                withAttributes: laCuoi ? monthAttrsCuoi : monthAttrsThuong
            )
        }
    }

    private func taoKhungNangSuat3Muc(sk: DuLieuSucKhoeBoSungNV?) -> UIView {
        let khung = UIView()
        khung.backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.93, green: 0.98, blue: 0.96, alpha: 1) : BangMauBCTD.nenThePhu
        khung.layer.cornerRadius = 12
        khung.layer.borderWidth = 1
        khung.layer.borderColor = (laCheDoXuatAnhRong ? UIColor(red: 0.78, green: 0.92, blue: 0.85, alpha: 1) : BangMauBCTD.xanhDatVach.withAlphaComponent(0.35)).cgColor

        let hienThiNS = KhoDuLieu.dungChung.caiDat.hienThiNangSuatNhanVien

        let erp = max(0, sk?.diemThuongERP ?? 0)
        let tbErp = sk?.tbDiemThuongERP
        let erpGC = max(0, sk?.diemThuongTrenGioCong ?? 0)
        let tbErpGC = sk?.tbDiemThuongTrenGioCong
        let gcTaiST = tongHop.gioCongTaiST > 0.001 ? tongHop.gioCongTaiST : (sk?.gioCongTaiST ?? 0)
        let dtGC: Double = {
            if let v = sk?.dtqdTrenGioCong, v > 0.0001 { return v }
            if tongHop.doanhThuQD > 0.001 && gcTaiST > 0.001 {
                return ((tongHop.doanhThuQD / gcTaiST) * 100.0).rounded() / 100.0
            }
            return 0
        }()
        let tbDtGC = sk?.tbDtqdTrenGioCong

        func trangThaiNS(_ giaTri: Double, _ tb: Double?) -> TheChiSoSucKhoeView.TrangThaiThe {
            guard hienThiNS else { return .chuaCoSo }
            if let tb = tb, tb > 0 {
                return giaTri >= tb - 0.001 ? .dat : .chuaDat
            }
            return giaTri > 0 ? .dat : .chuaCoSo
        }

        let tt1 = trangThaiNS(erp, tbErp)
        let tt2 = trangThaiNS(erpGC, tbErpGC)
        let tt3 = trangThaiNS(dtGC, tbDtGC)
        let soDat = [tt1, tt2, tt3].filter { $0 == .dat }.count

        let lbTieuDe = UILabel()
        lbTieuDe.text = "NĂNG SUẤT"
        lbTieuDe.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbTieuDe.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.05, green: 0.48, blue: 0.28, alpha: 1) : BangMauBCTD.xanhDatChu

        let lbDem = UILabel()
        lbDem.text = hienThiNS ? " \(soDat)/3 " : " * "
        lbDem.font = .monospacedDigitSystemFont(ofSize: 11.0, weight: .heavy)
        lbDem.textColor = laCheDoXuatAnhRong ? UIColor(red: 0.05, green: 0.48, blue: 0.28, alpha: 1) : BangMauBCTD.xanhDatChu
        lbDem.backgroundColor = laCheDoXuatAnhRong ? UIColor.white : BangMauBCTD.xanhDatPill
        lbDem.layer.cornerRadius = 6
        lbDem.clipsToBounds = true

        let hangDau = UIStackView(arrangedSubviews: [lbTieuDe, lbDem, UIView()])
        hangDau.axis = .horizontal
        hangDau.spacing = 6
        hangDau.alignment = .center

        if !laCheDoXuatAnhRong {
            let nutAnHien = UIButton(type: .system)
            nutAnHien.setTitle(hienThiNS ? "☑️ Hiển thị" : "⬜ Ẩn (*)", for: .normal)
            nutAnHien.titleLabel?.font = .systemFont(ofSize: 11.0, weight: .bold)
            nutAnHien.setTitleColor(hienThiNS ? BangMauBCTD.xanhDatChu : BangMauBCTD.chuMo, for: .normal)
            nutAnHien.backgroundColor = BangMauBCTD.nenThe
            nutAnHien.layer.cornerRadius = 7
            nutAnHien.layer.borderWidth = 1
            nutAnHien.layer.borderColor = BangMauBCTD.vienThe.cgColor
            nutAnHien.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
            nutAnHien.addTarget(self, action: #selector(bamChuyenAnHienNangSuat), for: .touchUpInside)
            hangDau.addArrangedSubview(nutAnHien)
        }

        let the1 = TheChiSoSucKhoeView(
            tieuDe: "ĐIỂM ERP",
            giaTri: hienThiNS ? erp.chuoiSoNguyenVN : "*",
            chuoiTB: hienThiNS ? (tbErp != nil ? "TB \(tbErp!.chuoiSoNguyenVN)" : "TB 0") : "TB *",
            trangThai: tt1,
            laXuatAnh: laCheDoXuatAnhRong,
            laCotHep: !laCheDoXuatAnhRong
        )
        let the2 = TheChiSoSucKhoeView(
            tieuDe: "ĐIỂM / GIỜ",
            giaTri: hienThiNS ? erpGC.chuoiSoNguyenVN : "*",
            chuoiTB: hienThiNS ? (tbErpGC != nil ? "TB \(tbErpGC!.chuoiSoNguyenVN)" : "TB 0") : "TB *",
            trangThai: tt2,
            laXuatAnh: laCheDoXuatAnhRong,
            laCotHep: !laCheDoXuatAnhRong
        )
        let the3 = TheChiSoSucKhoeView(
            tieuDe: "DTQĐ / GIỜ",
            giaTri: hienThiNS ? dtGC.chuoiSoVN : "*",
            chuoiTB: hienThiNS ? (tbDtGC != nil ? "TB \(tbDtGC!.chuoiSoVN)" : "TB 0") : "TB *",
            trangThai: tt3,
            laXuatAnh: laCheDoXuatAnhRong,
            laCotHep: !laCheDoXuatAnhRong
        )

        let hangThe = UIStackView(arrangedSubviews: [the1, the2, the3])
        hangThe.axis = .horizontal
        hangThe.spacing = 5
        hangThe.distribution = .fillEqually

        let ngan = UIStackView(arrangedSubviews: [hangDau, hangThe])
        ngan.axis = .vertical
        ngan.spacing = 5
        ngan.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: khung.topAnchor, constant: 7),
            ngan.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -7),
            ngan.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 8),
            ngan.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -8)
        ])
        return khung
    }

    @objc private func bamChuyenAnHienNangSuat() {
        var cd = KhoDuLieu.dungChung.caiDat
        cd.hienThiNangSuatNhanVien.toggle()
        KhoDuLieu.dungChung.luuCaiDat(cd)
        dungGiaoDien()
        khiYeuCauCapNhat?()
    }

    private func moSuaMonThiDuaCaNhan(_ mon: MonThiDuaNhanVien) {
        guard let vc = timViewControllerCha() else { return }
        let hop = UIAlertController(
            title: "\(mon.tenNganhHang)",
            message: "Target cá nhân: \(mon.targetCaNhan.chuoiSoVN) (\(mon.loaiChiTieu.maBang)). Nhập số Thực hiện mới (hoặc kèm dấu % nếu nhập % HT) cho \(tongHop.nhanVien.hoTen):",
            preferredStyle: .alert
        )
        hop.addTextField { tf in
            tf.placeholder = "Thực hiện (VD: 1.5 hoặc 88%)"
            tf.keyboardType = .decimalPad
            if abs(mon.thucHien) > 0.0001 { tf.text = String(mon.thucHien) }
            else if abs(mon.phanTramHT) > 0.0001 { tf.text = "\(Int(round(mon.phanTramHT)))%" }
        }
        hop.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
            guard let self else { return }
            let raw = (hop.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let val = self.docSo(raw) else { return }
            var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngay)
            var bangNV = dl.thiDuaNhanVien(theo: self.cheDo)
            let ma = self.tongHop.nhanVien.maNV
            let kLM = KhoDuLieu.chuanHoaKhoaLienMachThiDua(mon.tenNganhHang)

            if raw.contains("%") {
                var sk = dl.sucKhoeBoSungNhanVien[ma] ?? DuLieuSucKhoeBoSungNV()
                var mapPT = sk.phanTramThiDuaCaNhan ?? [:]
                if !kLM.isEmpty { mapPT[kLM] = val }
                mapPT[mon.khoaNganh] = val
                sk.phanTramThiDuaCaNhan = mapPT
                dl.sucKhoeBoSungNhanVien[ma] = sk
                if mon.targetCaNhan > 0.0001 {
                    bangNV[mon.khoaNganh, default: [:]][ma] = ((mon.targetCaNhan * val / 100.0) * 100.0).rounded() / 100.0
                } else {
                    bangNV[mon.khoaNganh, default: [:]][ma] = 0
                }
            } else {
                bangNV[mon.khoaNganh, default: [:]][ma] = val
                if var sk = dl.sucKhoeBoSungNhanVien[ma], var mapPT = sk.phanTramThiDuaCaNhan {
                    let ptMoi = mon.targetCaNhan > 0.0001 ? ((val / mon.targetCaNhan) * 100.0) : 0
                    if !kLM.isEmpty { mapPT[kLM] = ptMoi }
                    mapPT[mon.khoaNganh] = ptMoi
                    sk.phanTramThiDuaCaNhan = mapPT
                    dl.sucKhoeBoSungNhanVien[ma] = sk
                }
            }
            dl.ganThiDuaNhanVien(bangNV, theo: self.cheDo)
            KhoDuLieu.dungChung.luu(dl)
            if let capNhatTH = KhoDuLieu.dungChung.tongHopNhanVien(den: self.ngay, sapXep: .tenAZ, cheDo: self.cheDo)
                .first(where: { $0.nhanVien.maNV == self.tongHop.nhanVien.maNV }) {
                self.tongHop = capNhatTH
            }
            self.dungGiaoDien()
            self.khiYeuCauCapNhat?()
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        vc.present(hop, animated: true)
    }

    static func taoAnhBaoCao(cho tongHop: TongHopNhanVien, ngay: Date, cheDo: LoaiCheDoDoanhThu) -> UIImage? {
        let rongAnh: CGFloat = 820
        let le: CGFloat = 12
        let rongNoiDung: CGFloat = rongAnh - le * 2 // 796pt
        let cacRong: [CGFloat] = [36, 232, 86, 86, 84, 78, 88, 106]

        let kho = KhoDuLieu.dungChung
        let dl = kho.duLieu(cho: ngay)
        let dtST = (cheDo == .luyKe) ? dl.doanhThu : dl.doanhThuRealtime
        let dsTatCaNV = kho.tongHopNhanVien(den: ngay, sapXep: .doanhThuQD, cheDo: cheDo)
        let soNVQuanLy = max(1, dsTatCaNV.count)
        let hangNV = (dsTatCaNV.firstIndex(where: { $0.nhanVien.maNV == tongHop.nhanVien.maNV }) ?? 0) + 1

        let lich = TienIchNgay.lich
        let soNgayQua = dtST.soNgayDaQua > 0 ? dtST.soNgayDaQua : max(1, lich.component(.day, from: ngay))
        let tongNgayThang = dtST.tongSoNgay > 0 ? dtST.tongSoNgay : (lich.range(of: .day, in: .month, for: ngay)?.count ?? 30)
        let ptTienDo = dtST.phanTramTienDoThang > 0
            ? dtST.phanTramTienDoThang
            : (Double(soNgayQua) / Double(max(1, tongNgayThang)) * 100.0)

        let donVi = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl).uppercased()
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)

        let skRaw = dl.sucKhoeBoSungNhanVien[tongHop.nhanVien.maNV]
            ?? kho.sucKhoeBoSungNhanVienThang(cho: ngay)[tongHop.nhanVien.maNV]
        let sk: DuLieuSucKhoeBoSungNV? = {
            guard var s = skRaw else { return nil }
            let sl = s.soLuotBillBanHang ?? 0
            if abs(sl - sl.rounded()) > 0.01 {
                s.doanhThuQDSucKhoe = nil
                s.soLuotBillBanHang = nil
                s.phanTramQuyDoi = nil
            }
            return s
        }()
        let hienThiNS = kho.caiDat.hienThiNangSuatNhanVien
        let danhSachMon = tongHop.cacMonGiao

        let fontTenMon = UIFont.systemFont(ofSize: 12.0, weight: .bold)
        let caoHeaderBang: CGFloat = 38
        let cacCaoDong: [CGFloat] = danhSachMon.isEmpty
            ? [52]
            : danhSachMon.map { m in
                let chuoiTen = "\(m.tenNganhHang) (\(m.loaiChiTieu.maThe))"
                let rectTen = (chuoiTen as NSString).boundingRect(
                    with: CGSize(width: max(60, cacRong[1] - 12), height: CGFloat.greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: [.font: fontTenMon],
                    context: nil
                )
                return max(44, ceil(rectTen.height) + 16)
            }
        let tongCaoBang = caoHeaderBang + cacCaoDong.reduce(0, +)

        let hienKhungGioCong = (cheDo == .luyKe || tongHop.gioCongTaiST > 0.001 || tongHop.gioCongHoTro > 0.001)
        let dsThangDTQDExport: [DoanhThuQDTungThangNV] = (cheDo == .luyKe)
            ? kho.doanhThuQDTungThangCuaNhanVien(maNV: tongHop.nhanVien.maNV, denNgay: ngay, soThang: 6)
            : []
        let caoKhungDTThang: CGFloat = !dsThangDTQDExport.isEmpty ? 148 : 0
        let caoHeader: CGFloat = 44
        let caoTienDo: CGFloat = 40
        let caoKhungDT: CGFloat = 138
        let caoHangGCNS: CGFloat = 86
        let caoHangKPI: CGFloat = 68
        let khoangCach: CGFloat = 8

        var caoAnh: CGFloat = le + caoHeader + khoangCach + caoTienDo + khoangCach + caoKhungDT
        caoAnh += khoangCach + caoHangGCNS + khoangCach
        if caoKhungDTThang > 0 {
            caoAnh += caoKhungDTThang + khoangCach
        }
        caoAnh += caoHangKPI + khoangCach + tongCaoBang + le

        let pLeft = NSMutableParagraphStyle()
        pLeft.alignment = .left
        pLeft.lineBreakMode = .byWordWrapping

        let pRight = NSMutableParagraphStyle()
        pRight.alignment = .right
        pRight.lineBreakMode = .byTruncatingTail

        let pCenter = NSMutableParagraphStyle()
        pCenter.alignment = .center
        pCenter.lineBreakMode = .byWordWrapping

        func veTheChiSo(
            in cg: CGContext,
            rect: CGRect,
            tieuDe: String,
            giaTri: String,
            chuoiTB: String,
            chuoiPhu: String?,
            trangThai: TheChiSoSucKhoeView.TrangThaiThe,
            gonNho: Bool = false
        ) {
            cg.saveGState()
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 8)
            UIColor.white.setFill()
            path.fill()
            UIColor(red: 0.90, green: 0.93, blue: 0.96, alpha: 1).setStroke()
            path.lineWidth = 1
            path.stroke()
            path.addClip()

            let mauVach: UIColor
            let chuTB: String
            let mauNenTB: UIColor
            let mauChuTB: UIColor
            switch trangThai {
            case .dat:
                mauVach = UIColor(red: 0.06, green: 0.65, blue: 0.38, alpha: 1)
                chuTB = "↑ \(chuoiTB)"
                mauNenTB = UIColor(red: 0.84, green: 0.97, blue: 0.90, alpha: 1)
                mauChuTB = UIColor(red: 0.05, green: 0.48, blue: 0.28, alpha: 1)
            case .chuaDat:
                mauVach = UIColor(red: 0.86, green: 0.16, blue: 0.16, alpha: 1)
                chuTB = "↓ \(chuoiTB)"
                mauNenTB = UIColor(red: 0.99, green: 0.88, blue: 0.88, alpha: 1)
                mauChuTB = UIColor(red: 0.74, green: 0.12, blue: 0.12, alpha: 1)
            case .chuaCoSo:
                mauVach = UIColor(red: 0.75, green: 0.80, blue: 0.86, alpha: 1)
                chuTB = chuoiTB
                mauNenTB = UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1)
                mauChuTB = UIColor(red: 0.42, green: 0.48, blue: 0.58, alpha: 1)
            }

            mauVach.setFill()
            cg.fill(CGRect(x: rect.minX, y: rect.minY, width: 3.5, height: rect.height))

            let padL: CGFloat = gonNho ? 8 : 10
            let padR: CGFloat = gonNho ? 7 : 9

            var wPhuUsed: CGFloat = 0
            if let phu = chuoiPhu, !phu.isEmpty {
                let chuPhu = " \(phu) "
                let fontPhu = UIFont.systemFont(ofSize: 8.5, weight: .semibold)
                let sizePhu = (chuPhu as NSString).size(withAttributes: [.font: fontPhu])
                let wPhu = min(rect.width * 0.48, ceil(sizePhu.width) + 6)
                let rPhu = CGRect(x: rect.maxX - padR - wPhu, y: rect.minY + 5, width: wPhu, height: 15)
                UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1).setFill()
                UIBezierPath(roundedRect: rPhu, cornerRadius: 4).fill()
                (chuPhu as NSString).draw(
                    in: CGRect(x: rPhu.minX, y: rPhu.minY + 2, width: rPhu.width, height: 12),
                    withAttributes: [
                        .font: fontPhu,
                        .foregroundColor: UIColor(red: 0.38, green: 0.44, blue: 0.54, alpha: 1),
                        .paragraphStyle: pCenter
                    ]
                )
                wPhuUsed = wPhu + 4
            }

            let fontTD = UIFont.systemFont(ofSize: gonNho ? 9.0 : 9.8, weight: .bold)
            let pTitle = NSMutableParagraphStyle()
            pTitle.alignment = .left
            pTitle.lineBreakMode = .byTruncatingTail
            (tieuDe as NSString).draw(
                in: CGRect(x: rect.minX + padL, y: rect.minY + 6, width: max(20, rect.width - padL - padR - wPhuUsed), height: 14),
                withAttributes: [
                    .font: fontTD,
                    .foregroundColor: UIColor(red: 0.35, green: 0.42, blue: 0.52, alpha: 1),
                    .paragraphStyle: pTitle
                ]
            )

            let fontTB = UIFont.systemFont(ofSize: gonNho ? 8.5 : 9.2, weight: .bold)
            let sizeTB = (chuTB as NSString).size(withAttributes: [.font: fontTB])
            let wTB = min(rect.width * (gonNho ? 0.52 : 0.50), ceil(sizeTB.width) + 10)
            let rTB = CGRect(x: rect.minX + padL, y: rect.maxY - 22, width: wTB, height: 17)
            mauNenTB.setFill()
            UIBezierPath(roundedRect: rTB, cornerRadius: 4).fill()
            (chuTB as NSString).draw(
                in: CGRect(x: rTB.minX, y: rTB.minY + 2.5, width: rTB.width, height: 13),
                withAttributes: [
                    .font: fontTB,
                    .foregroundColor: mauChuTB,
                    .paragraphStyle: pCenter
                ]
            )

            let fontGT = UIFont.monospacedDigitSystemFont(ofSize: gonNho ? 13.5 : 15.5, weight: .heavy)
            let mauGT = trangThai == .chuaCoSo
                ? UIColor(red: 0.45, green: 0.51, blue: 0.60, alpha: 1)
                : UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1)
            let xGT = rTB.maxX + 4
            let wGT = max(24, rect.maxX - padR - xGT)
            (giaTri as NSString).draw(
                in: CGRect(x: xGT, y: rect.maxY - (gonNho ? 23 : 25), width: wGT, height: 21),
                withAttributes: [
                    .font: fontGT,
                    .foregroundColor: mauGT,
                    .paragraphStyle: pRight
                ]
            )
            cg.restoreGState()
        }

        func veTheKPI(
            in cg: CGContext,
            rect: CGRect,
            tieuDe: String,
            giaTri: String,
            phuDe: String,
            mauBatDau: UIColor,
            mauKetThuc: UIColor
        ) {
            cg.saveGState()
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 10)
            path.addClip()
            if let grad = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [mauBatDau.cgColor, mauKetThuc.cgColor] as CFArray,
                locations: [0.0, 1.0]
            ) {
                cg.drawLinearGradient(
                    grad,
                    start: CGPoint(x: rect.minX, y: rect.minY),
                    end: CGPoint(x: rect.maxX, y: rect.maxY),
                    options: []
                )
            } else {
                mauBatDau.setFill()
                cg.fill(rect)
            }

            let yTieuDe: CGFloat = rect.minY + 4
            let caoTieuDe = round(rect.height * 0.27)
            let yGiaTri = yTieuDe + caoTieuDe
            let caoGiaTri = round(rect.height * 0.38)
            let yVach = yGiaTri + caoGiaTri + 1
            let yPhu = yVach + 3

            UIColor.white.withAlphaComponent(0.12).setFill()
            cg.fill(CGRect(x: rect.minX + 3.5, y: rect.minY, width: rect.width - 3.5, height: caoTieuDe + 4))
            UIColor.white.withAlphaComponent(0.72).setFill()
            cg.fill(CGRect(x: rect.minX, y: rect.minY, width: 3.5, height: rect.height))
            UIColor.white.withAlphaComponent(0.26).setFill()
            cg.fill(CGRect(x: rect.minX + 6, y: yVach, width: rect.width - 12, height: 1))

            (tieuDe as NSString).draw(
                in: CGRect(x: rect.minX + 6, y: yTieuDe + 2, width: rect.width - 12, height: caoTieuDe),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .bold),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.96),
                    .paragraphStyle: pCenter
                ]
            )
            (giaTri as NSString).draw(
                in: CGRect(x: rect.minX + 6, y: yGiaTri + 1, width: rect.width - 12, height: caoGiaTri),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 22.0, weight: .heavy),
                    .foregroundColor: UIColor.white,
                    .paragraphStyle: pCenter
                ]
            )
            (phuDe as NSString).draw(
                in: CGRect(x: rect.minX + 6, y: yPhu, width: rect.width - 12, height: max(14, rect.maxY - yPhu - 2)),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 10.5, weight: .bold),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                    .paragraphStyle: pCenter
                ]
            )
            cg.restoreGState()
        }

        let fmt = UIGraphicsImageRendererFormat.default()
        fmt.scale = 2.0
        fmt.opaque = true
        if #available(iOS 12.0, *) {
            fmt.preferredRange = .standard
        }

        return UIGraphicsImageRenderer(size: CGSize(width: rongAnh, height: caoAnh), format: fmt).image { rendererCtx in
            let cg = rendererCtx.cgContext
            UIColor.white.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: rongAnh, height: caoAnh))

            var y: CGFloat = le

            // ==================== 1. HEADER ====================
            let chuPhuHeader = "\(donVi)  •  Mã NV: \(tongHop.nhanVien.maNV)  •  Ngày \(ngayStr)"
            (chuPhuHeader as NSString).draw(
                in: CGRect(x: le, y: y + 2, width: rongNoiDung - 210, height: 18),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .bold),
                    .foregroundColor: UIColor(red: 0.40, green: 0.46, blue: 0.55, alpha: 1),
                    .paragraphStyle: pLeft
                ]
            )

            let chuHangBadge = " 🏆 Hạng \(hangNV)/\(soNVQuanLy) • \(cheDo.tieuDe) "
            let fontHang = UIFont.systemFont(ofSize: 11.0, weight: .heavy)
            let sizeHang = (chuHangBadge as NSString).size(withAttributes: [.font: fontHang])
            let wHang = ceil(sizeHang.width) + 10
            let rHang = CGRect(x: le + rongNoiDung - wHang, y: y, width: wHang, height: 22)
            UIColor(red: 0.91, green: 0.95, blue: 1.0, alpha: 1).setFill()
            UIBezierPath(roundedRect: rHang, cornerRadius: 6).fill()
            (chuHangBadge as NSString).draw(
                in: CGRect(x: rHang.minX, y: rHang.minY + 4, width: rHang.width, height: 16),
                withAttributes: [
                    .font: fontHang,
                    .foregroundColor: BangMauBCTD.xanhChuDaoDam,
                    .paragraphStyle: pCenter
                ]
            )

            let chuTieuDeChinh = "SỨC KHỎE CHI TIẾT: \(tongHop.nhanVien.hoTen.uppercased())"
            (chuTieuDeChinh as NSString).draw(
                in: CGRect(x: le, y: y + 20, width: rongNoiDung, height: 24),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 18.5, weight: .heavy),
                    .foregroundColor: UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1),
                    .paragraphStyle: pLeft
                ]
            )
            y += caoHeader + khoangCach

            // ==================== 1A. THANH TIẾN ĐỘ THÁNG ====================
            let rTienDo = CGRect(x: le, y: y, width: rongNoiDung, height: caoTienDo)
            let pathTD = UIBezierPath(roundedRect: rTienDo, cornerRadius: 9)
            UIColor.white.setFill()
            pathTD.fill()
            UIColor(red: 0.86, green: 0.89, blue: 0.94, alpha: 1).setStroke()
            pathTD.lineWidth = 1
            pathTD.stroke()

            let attrTD = NSMutableAttributedString(
                string: "Tiến độ tháng   ",
                attributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold),
                    .foregroundColor: UIColor(red: 0.35, green: 0.42, blue: 0.52, alpha: 1)
                ]
            )
            attrTD.append(NSAttributedString(
                string: "Ngày \(soNgayQua) / \(tongNgayThang)",
                attributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .heavy),
                    .foregroundColor: UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1)
                ]
            ))
            attrTD.draw(in: CGRect(x: rTienDo.minX + 12, y: rTienDo.minY + 6, width: 320, height: 17))

            let chuPTTD = String(format: "%.1f%%", ptTienDo)
            (chuPTTD as NSString).draw(
                in: CGRect(x: rTienDo.maxX - 112, y: rTienDo.minY + 6, width: 100, height: 17),
                withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy),
                    .foregroundColor: UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1),
                    .paragraphStyle: pRight
                ]
            )

            let rTrackTD = CGRect(x: rTienDo.minX + 12, y: rTienDo.minY + 27, width: rTienDo.width - 24, height: 6)
            UIColor(red: 0.91, green: 0.93, blue: 0.97, alpha: 1).setFill()
            UIBezierPath(roundedRect: rTrackTD, cornerRadius: 3).fill()

            let tyLeTD = CGFloat(min(1.0, max(0.02, ptTienDo / 100.0)))
            let rFillTD = CGRect(x: rTrackTD.minX, y: rTrackTD.minY, width: rTrackTD.width * tyLeTD, height: 6)
            UIColor(red: 0.14, green: 0.39, blue: 0.92, alpha: 1).setFill()
            UIBezierPath(roundedRect: rFillTD, cornerRadius: 3).fill()

            y += caoTienDo + khoangCach

            // ==================== 1B. KHỐI DOANH THU 6 MỤC ====================
            let rKhungDT = CGRect(x: le, y: y, width: rongNoiDung, height: caoKhungDT)
            let pathDT = UIBezierPath(roundedRect: rKhungDT, cornerRadius: 12)
            UIColor(red: 0.94, green: 0.97, blue: 1.0, alpha: 1).setFill()
            pathDT.fill()
            UIColor(red: 0.82, green: 0.89, blue: 0.98, alpha: 1).setStroke()
            pathDT.lineWidth = 1
            pathDT.stroke()

            let dsCoDT = dsTatCaNV.filter { abs($0.doanhThuQD) > 0.001 || abs($0.soLuongDon) > 0.001 }
            let tbDTQDTuBang: Double? = !dsCoDT.isEmpty
                ? (dsCoDT.map(\.doanhThuQD).reduce(0, +) / Double(dsCoDT.count))
                : nil
            let tbBillTuBang: Double? = !dsCoDT.isEmpty
                ? (dsCoDT.map(\.soLuongDon).reduce(0, +) / Double(dsCoDT.count))
                : nil
            let tbQuyDoiTuBang: Double? = !dsCoDT.isEmpty
                ? (dsCoDT.map(\.phanTramTiTrong).reduce(0, +) / Double(dsCoDT.count))
                : nil

            let dtQD: Double = {
                if abs(tongHop.doanhThuQD) > 0.0001 { return tongHop.doanhThuQD }
                if let v = sk?.doanhThuQDSucKhoe, abs(v) > 0.0001 { return v }
                return 0
            }()
            let tbDTQD = sk?.tbDoanhThuQDSieuThi ?? tbDTQDTuBang
            let tgInfo = kho.targetDoanhThuMoiNhanVien(
                cho: ngay,
                cheDo: cheDo,
                soNhanVien: dsTatCaNV.isEmpty ? nil : dsTatCaNV.count
            )
            let mtQDTuSieuThi = tgInfo.targetMoiNV
            let mtQD: Double = {
                if mtQDTuSieuThi > 0.0001 { return mtQDTuSieuThi }
                if (sk?.mucTieuTargetQD ?? 0) > 40 { return sk?.mucTieuTargetQD ?? 0 }
                if (tongHop.doanhThuCaNhan?.target ?? 0) > 40 { return tongHop.doanhThuCaNhan?.target ?? 0 }
                return 0
            }()
            let ptTarget: Double = {
                if mtQDTuSieuThi > 0.0001 {
                    return (dtQD / mtQDTuSieuThi) * 100.0
                }
                if let v = sk?.phanTramTarget, abs(v) > 0.0001 { return v }
                if mtQD > 0 && abs(dtQD) > 0.0001 { return (dtQD / mtQD) * 100.0 }
                return tongHop.doanhThuCaNhan?.phanTramHT ?? 0
            }()
            let tbTarget: Double? = {
                if mtQDTuSieuThi > 0.0001, let tbDT = tbDTQDTuBang, tbDT > 0 {
                    return (tbDT / mtQDTuSieuThi) * 100.0
                }
                return sk?.tbPhanTramTarget
            }()
            let soBill: Double = {
                if abs(tongHop.soLuongDon) > 0.0001 { return tongHop.soLuongDon }
                if let v = sk?.soLuotBillBanHang, abs(v) > 0.0001 { return v }
                return 0
            }()
            let tbBill = sk?.tbSoLuotBillBanHang ?? tbBillTuBang
            let ptQuyDoi: Double = {
                if abs(tongHop.phanTramTiTrong) > 0.0001 { return tongHop.phanTramTiTrong }
                if let v = sk?.phanTramQuyDoi, abs(v) > 0.0001 { return v }
                return 0
            }()
            let tbQuyDoi = sk?.tbPhanTramQuyDoi ?? tbQuyDoiTuBang
            let ptTraCham = (sk?.phanTramTraCham ?? 0) > 0 ? (sk?.phanTramTraCham ?? 0) : max(0, tongHop.doanhThuCaNhan?.phanTramTraGop ?? 0)
            let tbTraCham = sk?.tbPhanTramTraCham
            let ptBanKem = max(0, sk?.phanTramBanKem ?? 0)
            let tbBanKem = sk?.tbPhanTramBanKem

            func trangThaiSoVoiTB(_ giaTri: Double, _ tb: Double?) -> TheChiSoSucKhoeView.TrangThaiThe {
                if let tb = tb, tb > 0 {
                    return giaTri >= tb - 0.001 ? .dat : .chuaDat
                }
                return giaTri > 0 ? .dat : (giaTri < 0 ? .chuaDat : .chuaCoSo)
            }

            let ttDT1 = trangThaiSoVoiTB(dtQD, tbDTQD)
            let ttDT2 = trangThaiSoVoiTB(ptTarget, tbTarget)
            let ttDT3 = trangThaiSoVoiTB(soBill, tbBill)
            let ttDT4 = trangThaiSoVoiTB(ptQuyDoi, tbQuyDoi)
            let ttDT5 = trangThaiSoVoiTB(ptTraCham, tbTraCham)
            let ttDT6 = trangThaiSoVoiTB(ptBanKem, tbBanKem)
            let soMucDatDT = [ttDT1, ttDT2, ttDT3, ttDT4, ttDT5, ttDT6].filter { $0 == .dat }.count

            ("DOANH THU (\(cheDo.tieuDe.uppercased()))" as NSString).draw(
                in: CGRect(x: rKhungDT.minX + 10, y: rKhungDT.minY + 8, width: 162, height: 16),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11.0, weight: .heavy),
                    .foregroundColor: UIColor(red: 0.08, green: 0.32, blue: 0.78, alpha: 1),
                    .paragraphStyle: pLeft
                ]
            )
            let rDemDT = CGRect(x: rKhungDT.minX + 174, y: rKhungDT.minY + 7, width: 32, height: 17)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: rDemDT, cornerRadius: 5).fill()
            ("\(soMucDatDT)/6" as NSString).draw(
                in: CGRect(x: rDemDT.minX, y: rDemDT.minY + 2, width: rDemDT.width, height: 14),
                withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .heavy),
                    .foregroundColor: UIColor(red: 0.08, green: 0.32, blue: 0.78, alpha: 1),
                    .paragraphStyle: pCenter
                ]
            )
            if mtQD > 0.0001 {
                let chuTargetHeader = "🎯 Target: \(mtQD.chuoiSoMotLeVN) tr"
                (chuTargetHeader as NSString).draw(
                    in: CGRect(x: rDemDT.maxX + 8, y: rKhungDT.minY + 8, width: rKhungDT.maxX - rDemDT.maxX - 18, height: 16),
                    withAttributes: [
                        .font: UIFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .bold),
                        .foregroundColor: UIColor(red: 0.08, green: 0.32, blue: 0.78, alpha: 1),
                        .paragraphStyle: pRight
                    ]
                )
            }

            let gapThe: CGFloat = 6
            let rongThe3 = (rKhungDT.width - 16 - gapThe * 2) / 3.0
            let caoTheChiSo: CGFloat = 48
            let yHangDT1 = rKhungDT.minY + 28
            let yHangDT2 = yHangDT1 + caoTheChiSo + 6

            let phuKhoanVay: String? = abs(tongHop.dtQDKhoanVay) > 0.001 ? "Vay: \(tongHop.dtQDKhoanVay.chuoiSoMotLeVN) tr" : nil
            let dsTheDT: [(String, String, String, String?, TheChiSoSucKhoeView.TrangThaiThe)] = [
                ("DOANH THU QĐ", "\(dtQD.chuoiSoMotLeVN) tr", tbDTQD != nil ? "TB \(tbDTQD!.chuoiSoMotLeVN) tr" : "TB 0 tr", phuKhoanVay, ttDT1),
                ("% TARGET", Self.dinhDangPhanTramSucKhoe(ptTarget), tbTarget != nil ? "TB \(Self.dinhDangPhanTramSucKhoe(tbTarget!))" : "TB 0%", mtQD > 0 ? "MT \(mtQD.chuoiSoMotLeVN) tr" : nil, ttDT2),
                ("SỐ LƯỢT BILL", soBill.chuoiSoNguyenVN, tbBill != nil ? "TB \(tbBill!.chuoiSoNguyenVN)" : "TB 0", nil, ttDT3),
                ("% TỈ TRỌNG / QĐ", Self.dinhDangPhanTramSucKhoe(ptQuyDoi), tbQuyDoi != nil ? "TB \(Self.dinhDangPhanTramSucKhoe(tbQuyDoi!))" : "TB 0%", nil, ttDT4),
                ("% TRẢ CHẬM", Self.dinhDangPhanTramSucKhoe(ptTraCham), tbTraCham != nil ? "TB \(Self.dinhDangPhanTramSucKhoe(tbTraCham!))" : "TB 0%", nil, ttDT5),
                ("% BÁN KÈM", Self.dinhDangPhanTramSucKhoe(ptBanKem), tbBanKem != nil ? "TB \(Self.dinhDangPhanTramSucKhoe(tbBanKem!))" : "TB 0%", nil, ttDT6)
            ]

            for (idx, item) in dsTheDT.enumerated() {
                let cot = idx % 3
                let hang = idx / 3
                let xThe = rKhungDT.minX + 8 + CGFloat(cot) * (rongThe3 + gapThe)
                let yThe = hang == 0 ? yHangDT1 : yHangDT2
                veTheChiSo(
                    in: cg,
                    rect: CGRect(x: xThe, y: yThe, width: rongThe3, height: caoTheChiSo),
                    tieuDe: item.0,
                    giaTri: item.1,
                    chuoiTB: item.2,
                    chuoiPhu: item.3,
                    trangThai: item.4
                )
            }

            y += caoKhungDT + khoangCach

            // ==================== 1B-2 & 1C. GIỜ CÔNG + NĂNG SUẤT GỌN GÀNG TRÊN CÙNG 1 HÀNG ====================
            let gcTaiST: Double = {
                if tongHop.gioCongTaiST > 0.0001 { return tongHop.gioCongTaiST }
                if let v = sk?.gioCongTaiST, v > 0.0001 { return v }
                if let v = tongHop.doanhThuCaNhan?.gioCong, v > 0.0001 { return v }
                return 0
            }()
            let gcHoTro: Double = {
                if tongHop.gioCongHoTro > 0.0001 { return tongHop.gioCongHoTro }
                if let v = sk?.gioCongHoTroSTKhac, v > 0.0001 { return v }
                if let v = tongHop.doanhThuCaNhan?.gioCongHoTro, v > 0.0001 { return v }
                return 0
            }()

            let gapBoxGCNS: CGFloat = 8
            let rongKhungGC: CGFloat = hienKhungGioCong ? round((rongNoiDung - gapBoxGCNS) * 0.41) : 0
            let rongKhungNS: CGFloat = hienKhungGioCong ? (rongNoiDung - gapBoxGCNS - rongKhungGC) : rongNoiDung
            let xKhungNS: CGFloat = hienKhungGioCong ? (le + rongKhungGC + gapBoxGCNS) : le

            if hienKhungGioCong {
                let rKhungGC = CGRect(x: le, y: y, width: rongKhungGC, height: caoHangGCNS)
                let pathGC = UIBezierPath(roundedRect: rKhungGC, cornerRadius: 10)
                UIColor(red: 0.94, green: 0.96, blue: 1.0, alpha: 1).setFill()
                pathGC.fill()
                UIColor(red: 0.80, green: 0.86, blue: 0.98, alpha: 1).setStroke()
                pathGC.lineWidth = 1
                pathGC.stroke()

                let tongGC = gcTaiST + gcHoTro
                let dsCoGC = dsTatCaNV.filter { $0.gioCongTaiST > 0.001 || $0.gioCongHoTro > 0.001 }
                let tbGCTaiST: Double? = !dsCoGC.isEmpty
                    ? (dsCoGC.map(\.gioCongTaiST).reduce(0, +) / Double(dsCoGC.count))
                    : nil
                let tbGCHoTro: Double? = !dsCoGC.isEmpty
                    ? (dsCoGC.map(\.gioCongHoTro).reduce(0, +) / Double(dsCoGC.count))
                    : nil

                let ttGC1: TheChiSoSucKhoeView.TrangThaiThe = {
                    guard gcTaiST > 0.001 else { return .chuaCoSo }
                    if let tb = tbGCTaiST, tb > 0 {
                        return gcTaiST >= tb - 0.001 ? .dat : .chuaDat
                    }
                    return .dat
                }()
                let ttGC2: TheChiSoSucKhoeView.TrangThaiThe = gcHoTro > 0.001 ? .dat : .chuaCoSo

                ("⏱️ GIỜ CÔNG" as NSString).draw(
                    in: CGRect(x: rKhungGC.minX + 8, y: rKhungGC.minY + 8, width: 110, height: 16),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 11.0, weight: .heavy),
                        .foregroundColor: UIColor(red: 0.14, green: 0.30, blue: 0.76, alpha: 1),
                        .paragraphStyle: pLeft
                    ]
                )
                let chuTongGC = "Tổng: \(tongGC.chuoiSoMotLeVN)h"
                let fontTongGC = UIFont.monospacedDigitSystemFont(ofSize: 10.0, weight: .heavy)
                let wTongGC = ceil((chuTongGC as NSString).size(withAttributes: [.font: fontTongGC]).width) + 12
                let rDemGC = CGRect(x: rKhungGC.maxX - 8 - wTongGC, y: rKhungGC.minY + 7, width: wTongGC, height: 17)
                UIColor.white.setFill()
                UIBezierPath(roundedRect: rDemGC, cornerRadius: 5).fill()
                (chuTongGC as NSString).draw(
                    in: CGRect(x: rDemGC.minX, y: rDemGC.minY + 2, width: rDemGC.width, height: 14),
                    withAttributes: [
                        .font: fontTongGC,
                        .foregroundColor: UIColor(red: 0.14, green: 0.30, blue: 0.76, alpha: 1),
                        .paragraphStyle: pCenter
                    ]
                )

                let rongTheGC = (rKhungGC.width - 16 - gapThe) / 2.0
                let yHangGC = rKhungGC.minY + 29
                veTheChiSo(
                    in: cg,
                    rect: CGRect(x: rKhungGC.minX + 8, y: yHangGC, width: rongTheGC, height: caoTheChiSo),
                    tieuDe: "TẠI ST LÀM VIỆC",
                    giaTri: "\(gcTaiST.chuoiSoMotLeVN)h",
                    chuoiTB: tbGCTaiST != nil ? "TB \(tbGCTaiST!.chuoiSoMotLeVN)h" : "TB 0,0h",
                    chuoiPhu: nil,
                    trangThai: ttGC1,
                    gonNho: true
                )
                veTheChiSo(
                    in: cg,
                    rect: CGRect(x: rKhungGC.minX + 8 + rongTheGC + gapThe, y: yHangGC, width: rongTheGC, height: caoTheChiSo),
                    tieuDe: "HỖ TRỢ ST KHÁC",
                    giaTri: "\(gcHoTro.chuoiSoMotLeVN)h",
                    chuoiTB: tbGCHoTro != nil ? "TB \(tbGCHoTro!.chuoiSoMotLeVN)h" : "TB 0,0h",
                    chuoiPhu: nil,
                    trangThai: ttGC2,
                    gonNho: true
                )
            }

            let rKhungNS = CGRect(x: xKhungNS, y: y, width: rongKhungNS, height: caoHangGCNS)
            let pathNS = UIBezierPath(roundedRect: rKhungNS, cornerRadius: 10)
            UIColor(red: 0.93, green: 0.98, blue: 0.96, alpha: 1).setFill()
            pathNS.fill()
            UIColor(red: 0.78, green: 0.92, blue: 0.85, alpha: 1).setStroke()
            pathNS.lineWidth = 1
            pathNS.stroke()

            let erp = max(0, sk?.diemThuongERP ?? 0)
            let tbErp = sk?.tbDiemThuongERP
            let erpGC = max(0, sk?.diemThuongTrenGioCong ?? 0)
            let tbErpGC = sk?.tbDiemThuongTrenGioCong
            let dtGC: Double = {
                if let v = sk?.dtqdTrenGioCong, v > 0.0001 { return v }
                if dtQD > 0.001 && gcTaiST > 0.001 {
                    return ((dtQD / gcTaiST) * 100.0).rounded() / 100.0
                }
                return 0
            }()
            let tbDtGC = sk?.tbDtqdTrenGioCong

            func trangThaiNS(_ giaTri: Double, _ tb: Double?) -> TheChiSoSucKhoeView.TrangThaiThe {
                guard hienThiNS else { return .chuaCoSo }
                if let tb = tb, tb > 0 {
                    return giaTri >= tb - 0.001 ? .dat : .chuaDat
                }
                return giaTri > 0 ? .dat : .chuaCoSo
            }

            let ttNS1 = trangThaiNS(erp, tbErp)
            let ttNS2 = trangThaiNS(erpGC, tbErpGC)
            let ttNS3 = trangThaiNS(dtGC, tbDtGC)
            let soDatNS = [ttNS1, ttNS2, ttNS3].filter { $0 == .dat }.count

            ("NĂNG SUẤT" as NSString).draw(
                in: CGRect(x: rKhungNS.minX + 8, y: rKhungNS.minY + 8, width: 78, height: 16),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11.0, weight: .heavy),
                    .foregroundColor: UIColor(red: 0.05, green: 0.48, blue: 0.28, alpha: 1),
                    .paragraphStyle: pLeft
                ]
            )
            let rDemNS = CGRect(x: rKhungNS.minX + 86, y: rKhungNS.minY + 7, width: 32, height: 17)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: rDemNS, cornerRadius: 5).fill()
            ((hienThiNS ? "\(soDatNS)/3" : "*") as NSString).draw(
                in: CGRect(x: rDemNS.minX, y: rDemNS.minY + 2, width: rDemNS.width, height: 14),
                withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .heavy),
                    .foregroundColor: UIColor(red: 0.05, green: 0.48, blue: 0.28, alpha: 1),
                    .paragraphStyle: pCenter
                ]
            )

            let dsTheNS: [(String, String, String, TheChiSoSucKhoeView.TrangThaiThe)] = [
                ("ĐIỂM ERP", hienThiNS ? erp.chuoiSoNguyenVN : "*", hienThiNS ? (tbErp != nil ? "TB \(tbErp!.chuoiSoNguyenVN)" : "TB 0") : "TB *", ttNS1),
                ("ĐIỂM / GIỜ", hienThiNS ? erpGC.chuoiSoNguyenVN : "*", hienThiNS ? (tbErpGC != nil ? "TB \(tbErpGC!.chuoiSoNguyenVN)" : "TB 0") : "TB *", ttNS2),
                ("DTQĐ / GIỜ", hienThiNS ? dtGC.chuoiSoVN : "*", hienThiNS ? (tbDtGC != nil ? "TB \(tbDtGC!.chuoiSoVN)" : "TB 0") : "TB *", ttNS3)
            ]

            let rongTheNS = (rKhungNS.width - 16 - gapThe * 2) / 3.0
            let yHangNS = rKhungNS.minY + 29
            for (idx, item) in dsTheNS.enumerated() {
                let xThe = rKhungNS.minX + 8 + CGFloat(idx) * (rongTheNS + gapThe)
                veTheChiSo(
                    in: cg,
                    rect: CGRect(x: xThe, y: yHangNS, width: rongTheNS, height: caoTheChiSo),
                    tieuDe: item.0,
                    giaTri: item.1,
                    chuoiTB: item.2,
                    chuoiPhu: nil,
                    trangThai: item.3,
                    gonNho: hienKhungGioCong
                )
            }

            y += caoHangGCNS + khoangCach

            // ==================== 1D. DOANH THU QĐ TỪNG THÁNG (DƯỚI MỤC GIỜ CÔNG) ====================
            if caoKhungDTThang > 0 && !dsThangDTQDExport.isEmpty {
                let rDTThang = CGRect(x: le, y: y, width: rongNoiDung, height: caoKhungDTThang)
                self.veKhungDoanhThuQDTungThang(
                    rDTThang: rDTThang,
                    dsThang: dsThangDTQDExport,
                    pLeft: pLeft,
                    pRight: pRight,
                    pCenter: pCenter
                )
                y += caoKhungDTThang + khoangCach
            }

            // ==================== 2. HAI THẺ KPI THI ĐUA ====================
            let tongMon = tongHop.tongMonGiao
            let soMonDat = tongHop.soMonDat
            let soMonGanDat = tongHop.cacMonGiao.filter { !$0.daDat && $0.phanTramHT >= 70.0 }.count
            let soMonChua = max(0, tongMon - soMonDat - soMonGanDat)
            let tyLeMon = tongMon > 0 ? Int(round(Double(soMonDat) / Double(tongMon) * 100.0)) : 0

            let rongKPI = (rongNoiDung - 8) / 2.0
            veTheKPI(
                in: cg,
                rect: CGRect(x: le, y: y, width: rongKPI, height: caoHangKPI),
                tieuDe: "🏆 MÔN THI ĐUA HOÀN THÀNH",
                giaTri: "\(soMonDat)/\(tongMon)",
                phuDe: "HOÀN THÀNH: \(tyLeMon)% SỐ MÔN",
                mauBatDau: UIColor(red: 0.95, green: 0.56, blue: 0.05, alpha: 1),
                mauKetThuc: UIColor(red: 0.86, green: 0.44, blue: 0.02, alpha: 1)
            )
            veTheKPI(
                in: cg,
                rect: CGRect(x: le + rongKPI + 8, y: y, width: rongKPI, height: caoHangKPI),
                tieuDe: "📈 % HT THI ĐUA TRUNG BÌNH",
                giaTri: tongHop.phanTramHTTB.chuoiPhanTramVN,
                phuDe: "ĐẠT \(soMonDat) • GẦN ĐẠT \(soMonGanDat) • CHƯA \(soMonChua)",
                mauBatDau: UIColor(red: 0.55, green: 0.31, blue: 0.95, alpha: 1),
                mauKetThuc: UIColor(red: 0.45, green: 0.22, blue: 0.88, alpha: 1)
            )

            y += caoHangKPI + khoangCach

            // ==================== 3. BẢNG CHI TIẾT CÁC MÔN THI ĐUA ====================
            let rBang = CGRect(x: le, y: y, width: rongNoiDung, height: tongCaoBang)
            cg.saveGState()
            let pathBang = UIBezierPath(roundedRect: rBang, cornerRadius: 10)
            UIColor.white.setFill()
            pathBang.fill()
            pathBang.addClip()

            let rHeader = CGRect(x: rBang.minX, y: rBang.minY, width: rBang.width, height: caoHeaderBang)
            UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1).setFill()
            cg.fill(rHeader)

            let tieuDeCot = ["#", "MÔN THI ĐUA", "THỰC HIỆN", "TARGET", "% HT", "% HT ST", "CÒN LẠI", "TIẾN ĐỘ"]
            let fontHeaderCot = UIFont.systemFont(ofSize: 10.5, weight: .heavy)
            let mauHeaderCot = UIColor(red: 0.25, green: 0.31, blue: 0.40, alpha: 1)
            var xH: CGFloat = rBang.minX
            for (i, chu) in tieuDeCot.enumerated() {
                let w = cacRong[i]
                let align: NSMutableParagraphStyle = (i == 1) ? pLeft : (i == 2 || i == 3 || i == 6 ? pRight : pCenter)
                (chu as NSString).draw(
                    in: CGRect(x: xH + 4, y: rHeader.minY + 11, width: w - 8, height: 18),
                    withAttributes: [
                        .font: fontHeaderCot,
                        .foregroundColor: mauHeaderCot,
                        .paragraphStyle: align
                    ]
                )
                xH += w
            }
            UIColor(red: 0.84, green: 0.88, blue: 0.93, alpha: 1).setFill()
            cg.fill(CGRect(x: rBang.minX, y: rHeader.maxY - 1, width: rBang.width, height: 1))

            if danhSachMon.isEmpty {
                ("Không có môn thi đua nào." as NSString).draw(
                    in: CGRect(x: rBang.minX, y: rHeader.maxY + 16, width: rBang.width, height: 22),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 12.5, weight: .medium),
                        .foregroundColor: UIColor(red: 0.45, green: 0.51, blue: 0.60, alpha: 1),
                        .paragraphStyle: pCenter
                    ]
                )
            } else {
                let fontSo = UIFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .bold)
                var yDong: CGFloat = rHeader.maxY
                for (idx, m) in danhSachMon.enumerated() {
                    let caoDong = cacCaoDong[idx]
                    let rDong = CGRect(x: rBang.minX, y: yDong, width: rBang.width, height: caoDong)

                    let mauNenDong: UIColor
                    if m.daDat {
                        mauNenDong = UIColor(red: 0.93, green: 0.99, blue: 0.95, alpha: 1)
                    } else if m.phanTramHT >= 70.0 {
                        mauNenDong = UIColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 1)
                    } else {
                        mauNenDong = (idx % 2 == 0)
                            ? UIColor(red: 1.0, green: 0.96, blue: 0.96, alpha: 0.65)
                            : UIColor(red: 1.0, green: 0.94, blue: 0.95, alpha: 0.85)
                    }
                    mauNenDong.setFill()
                    cg.fill(rDong)

                    var xCot: CGFloat = rBang.minX
                    let ySo = yDong + (caoDong - 16) / 2.0

                    for i in 0..<cacRong.count {
                        let w = cacRong[i]
                        switch i {
                        case 0:
                            ("\(idx + 1)" as NSString).draw(
                                in: CGRect(x: xCot, y: ySo, width: w, height: 18),
                                withAttributes: [
                                    .font: fontSo,
                                    .foregroundColor: UIColor(red: 0.42, green: 0.48, blue: 0.56, alpha: 1),
                                    .paragraphStyle: pCenter
                                ]
                            )
                        case 1:
                            let chuTen = "\(m.tenNganhHang) (\(m.loaiChiTieu.maThe))" as NSString
                            let rText = chuTen.boundingRect(
                                with: CGSize(width: w - 12, height: caoDong),
                                options: [.usesLineFragmentOrigin, .usesFontLeading],
                                attributes: [.font: fontTenMon],
                                context: nil
                            )
                            let yTen = yDong + max(4, (caoDong - ceil(rText.height)) / 2.0)
                            chuTen.draw(
                                in: CGRect(x: xCot + 6, y: yTen, width: w - 12, height: ceil(rText.height) + 2),
                                withAttributes: [
                                    .font: fontTenMon,
                                    .foregroundColor: UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1),
                                    .paragraphStyle: pLeft
                                ]
                            )
                        case 2:
                            (m.thucHien.chuoiSoVN as NSString).draw(
                                in: CGRect(x: xCot + 6, y: ySo, width: w - 12, height: 18),
                                withAttributes: [
                                    .font: fontSo,
                                    .foregroundColor: UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1),
                                    .paragraphStyle: pRight
                                ]
                            )
                        case 3:
                            (m.targetCaNhan.chuoiSoVN as NSString).draw(
                                in: CGRect(x: xCot + 6, y: ySo, width: w - 12, height: 18),
                                withAttributes: [
                                    .font: fontSo,
                                    .foregroundColor: UIColor(red: 0.40, green: 0.46, blue: 0.55, alpha: 1),
                                    .paragraphStyle: pRight
                                ]
                            )
                        case 4:
                            let rPill = CGRect(x: xCot + 5, y: yDong + (caoDong - 24) / 2.0, width: w - 10, height: 24)
                            let mauNenPill: UIColor
                            let mauChuPill: UIColor
                            if m.daDat {
                                mauNenPill = UIColor(red: 0.82, green: 0.96, blue: 0.87, alpha: 1)
                                mauChuPill = UIColor(red: 0.05, green: 0.48, blue: 0.24, alpha: 1)
                            } else if m.phanTramHT >= 70.0 {
                                mauNenPill = UIColor(red: 0.99, green: 0.92, blue: 0.76, alpha: 1)
                                mauChuPill = UIColor(red: 0.72, green: 0.36, blue: 0.04, alpha: 1)
                            } else {
                                mauNenPill = UIColor(red: 0.98, green: 0.84, blue: 0.86, alpha: 1)
                                mauChuPill = UIColor(red: 0.76, green: 0.12, blue: 0.16, alpha: 1)
                            }
                            mauNenPill.setFill()
                            UIBezierPath(roundedRect: rPill, cornerRadius: 6).fill()
                            (m.phanTramHT.chuoiPhanTramVN as NSString).draw(
                                in: CGRect(x: rPill.minX, y: rPill.minY + 5, width: rPill.width, height: 16),
                                withAttributes: [
                                    .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .heavy),
                                    .foregroundColor: mauChuPill,
                                    .paragraphStyle: pCenter
                                ]
                            )
                        case 5:
                            (m.phanTramSieuThi.chuoiPhanTramVN as NSString).draw(
                                in: CGRect(x: xCot + 4, y: ySo, width: w - 8, height: 18),
                                withAttributes: [
                                    .font: fontSo,
                                    .foregroundColor: UIColor(red: 0.42, green: 0.48, blue: 0.56, alpha: 1),
                                    .paragraphStyle: pCenter
                                ]
                            )
                        case 6:
                            let chuConLai: String
                            let mauConLai: UIColor
                            if m.conLai <= 0.005 {
                                let vuot = abs(m.conLai)
                                chuConLai = vuot > 0.005 ? "+\(vuot.chuoiSoVN)" : "0,00"
                                mauConLai = UIColor(red: 0.05, green: 0.50, blue: 0.24, alpha: 1)
                            } else {
                                chuConLai = m.conLai.chuoiSoVN
                                mauConLai = UIColor(red: 0.78, green: 0.12, blue: 0.16, alpha: 1)
                            }
                            (chuConLai as NSString).draw(
                                in: CGRect(x: xCot + 6, y: ySo, width: w - 12, height: 18),
                                withAttributes: [
                                    .font: fontSo,
                                    .foregroundColor: mauConLai,
                                    .paragraphStyle: pRight
                                ]
                            )
                        case 7:
                            let leThanh: CGFloat = 10
                            let rongTrack = w - leThanh * 2
                            let yTrack = yDong + (caoDong - 6) / 2.0
                            let rTrack = CGRect(x: xCot + leThanh, y: yTrack, width: rongTrack, height: 6)
                            UIColor(red: 0.89, green: 0.91, blue: 0.95, alpha: 1).setFill()
                            UIBezierPath(roundedRect: rTrack, cornerRadius: 3).fill()

                            let mauTienDo: UIColor = m.daDat
                                ? UIColor(red: 0.08, green: 0.62, blue: 0.30, alpha: 1)
                                : (m.phanTramHT >= 70.0
                                    ? UIColor(red: 0.95, green: 0.56, blue: 0.05, alpha: 1)
                                    : UIColor(red: 0.84, green: 0.16, blue: 0.20, alpha: 1))
                            let pct = CGFloat(min(1.0, max(0.04, m.phanTramHT / 100.0)))
                            let rFill = CGRect(x: rTrack.minX, y: rTrack.minY, width: rongTrack * pct, height: 6)
                            mauTienDo.setFill()
                            UIBezierPath(roundedRect: rFill, cornerRadius: 3).fill()

                            let rCham = CGRect(x: xCot + leThanh - 2, y: yDong + (caoDong - 8) / 2.0, width: 8, height: 8)
                            UIBezierPath(ovalIn: rCham).fill()
                        default:
                            break
                        }
                        xCot += w
                    }

                    UIColor(red: 0.88, green: 0.90, blue: 0.94, alpha: 1).setFill()
                    cg.fill(CGRect(x: rBang.minX, y: yDong + caoDong - 0.5, width: rBang.width, height: 0.5))
                    yDong += caoDong
                }
            }

            cg.restoreGState()
            UIColor(red: 0.85, green: 0.88, blue: 0.93, alpha: 1).setStroke()
            pathBang.lineWidth = 1
            pathBang.stroke()
        }
    }
}

// MARK: - 4. Màn hình Chi tiết Sức khoẻ Cá nhân Nhân viên (Tích hợp Bảng Thông Số Sức Khỏe 27 điểm + Chuyển nhanh NV)
