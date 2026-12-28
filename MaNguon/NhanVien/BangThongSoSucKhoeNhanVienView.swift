import UIKit

/// Giao diện & bộ xuất ảnh Hồ sơ Sức khỏe Nhân viên (Đồng bộ 100% mẫu chuẩn DMX: Banner xanh-vàng + 4 thẻ KPI + Bảng tiến độ môn thi đua cá nhân)
final class BangThongSoSucKhoeNhanVienView: UIView {
    var khiYeuCauCapNhat: (() -> Void)?

    private var tongHop: TongHopNhanVien
    private var ngay: Date
    private var cheDo: LoaiCheDoDoanhThu
    private let laCheDoXuatAnhRong: Bool
    private let nganChinh = UIStackView()
    private var danhSachMonHienTai: [MonThiDuaNhanVien] = []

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
        backgroundColor = laCheDoXuatAnhRong ? UIColor(red: 0.957, green: 0.965, blue: 0.976, alpha: 1) : BangMauBCTD.nenTrang
        layer.cornerRadius = laCheDoXuatAnhRong ? 0 : 12
        nganChinh.axis = .vertical
        nganChinh.spacing = 10
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nganChinh)
        let le: CGFloat = laCheDoXuatAnhRong ? 14 : 8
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

    // MARK: - Tính toán thống kê hồ sơ sức khỏe

    private struct ThongKeHoSoSK {
        let donVi: String
        let ngayStr: String
        let capNhatLuc: String
        let hangNV: Int
        let tongNV: Int
        let tierTag: String
        let targetMoiNV: Double
        let ptHTDT: Double?
        let diemSK: Double
        let mucSK: String
        let monSapXep: [MonThiDuaNhanVien]
    }

    private static func tinhThongKe(
        cho tongHop: TongHopNhanVien,
        ngay: Date,
        cheDo: LoaiCheDoDoanhThu
    ) -> ThongKeHoSoSK {
        let kho = KhoDuLieu.dungChung
        let dl = kho.duLieu(cho: ngay)
        let dsTatCaNV = kho.tongHopNhanVien(den: ngay, sapXep: .doanhThuQD, cheDo: cheDo)
        let tongNV = max(1, dsTatCaNV.count)
        let hangNV = (dsTatCaNV.firstIndex(where: { $0.nhanVien.maNV == tongHop.nhanVien.maNV }) ?? 0) + 1
        let (soTop, soBot) = KhoDuLieu.soLuongTopBottom(tongNV: tongNV)
        let laTop = soTop > 0 && hangNV <= soTop
        let laBot = !laTop && soBot > 0 && hangNV > tongNV - soBot
        let tierTag = laTop ? "TOP \(hangNV)" : (laBot ? "CẦN ĐẨY SỐ" : "HẠNG #\(hangNV)/\(tongNV)")

        let tgInfo = kho.targetDoanhThuMoiNhanVien(cho: ngay, cheDo: cheDo, soNhanVien: dsTatCaNV.isEmpty ? nil : dsTatCaNV.count)
        let targetMoiNV = tgInfo.targetMoiNV
        let ptHTDT: Double? = targetMoiNV > 0.0001 ? (tongHop.doanhThuQD / targetMoiNV * 100.0) : nil

        let bcSK = kho.tinhBaoCaoSucKhoeNhanVien(den: ngay, cheDo: cheDo)
        let diemSK: Double = {
            if let hs = bcSK.danhSachTatCa.first(where: { $0.nhanVien.maNV == tongHop.nhanVien.maNV }) {
                return hs.diemSucKhoe
            }
            if let pt = ptHTDT {
                return (pt + tongHop.phanTramHTTB) / 2.0
            }
            return tongHop.phanTramHTTB
        }()
        let mucSK = diemSK >= 95.0 ? "KHỎE" : (diemSK >= 75.0 ? "TRUNG BÌNH" : "CẦN BỨT TỐC")

        let donViRaw = kho.tenDonViHienThi(cho: dl).trimmingCharacters(in: .whitespacesAndNewlines)
        let donVi = donViRaw.isEmpty ? "ĐIỆN MÁY XANH" : donViRaw.uppercased()
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let dfGio = DateFormatter()
        dfGio.locale = Locale(identifier: "vi_VN")
        dfGio.dateFormat = "HH:mm dd/MM/yyyy"
        let capNhatLuc = dfGio.string(from: Date())

        let monSapXep = tongHop.cacMonGiao.sorted { a, b in
            if abs(a.phanTramHT - b.phanTramHT) > 0.005 { return a.phanTramHT > b.phanTramHT }
            return a.tenNganhHang.localizedCaseInsensitiveCompare(b.tenNganhHang) == .orderedAscending
        }

        return ThongKeHoSoSK(
            donVi: donVi,
            ngayStr: ngayStr,
            capNhatLuc: capNhatLuc,
            hangNV: hangNV,
            tongNV: tongNV,
            tierTag: tierTag,
            targetMoiNV: targetMoiNV,
            ptHTDT: ptHTDT,
            diemSK: diemSK,
            mucSK: mucSK,
            monSapXep: monSapXep
        )
    }

    private static func fmtSoGon(_ v: Double) -> String {
        if abs(v - v.rounded()) < 0.005 {
            return v.chuoiSoNguyenVN
        }
        return v.chuoiSoVN
    }

    private static func fmtPhanTram(_ v: Double) -> String {
        if abs(v - v.rounded()) < 0.005 {
            return "\(Int(v.rounded()))%"
        }
        let s = String(format: "%.2f", v)
            .replacingOccurrences(of: "\\.?0+$", with: "", options: .regularExpression)
            .replacingOccurrences(of: ".", with: ",")
        return "\(s)%"
    }

    // MARK: - Giao diện trong App (Chuẩn mẫu ảnh 3)

    private func dungGiaoDien() {
        nganChinh.arrangedSubviews.forEach {
            nganChinh.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let tk = Self.tinhThongKe(cho: tongHop, ngay: ngay, cheDo: cheDo)
        danhSachMonHienTai = tk.monSapXep

        // 1. Banner gradient xanh ĐMX + vạch vàng đáy
        let banner = KhungBannerSucKhoeDMX()
        banner.layer.cornerRadius = 12
        banner.clipsToBounds = true

        let lbKicker = UILabel()
        lbKicker.text = "\(tk.donVi)  •  Ngày \(tk.ngayStr)"
        lbKicker.font = .systemFont(ofSize: 10.5, weight: .bold)
        lbKicker.textColor = UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1)

        let lbTitle = UILabel()
        lbTitle.text = "HỒ SƠ SỨC KHỎE: \(tongHop.nhanVien.hoTen.uppercased())"
        lbTitle.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbTitle.textColor = .white
        lbTitle.numberOfLines = 2

        let lbSub = UILabel()
        lbSub.text = "MSNV: \(tongHop.nhanVien.maNV)  •  \(tk.tierTag)  •  Chế độ: \(cheDo.tieuDe)  •  Xếp loại: \(tk.mucSK)"
        lbSub.font = .systemFont(ofSize: 11.0, weight: .semibold)
        lbSub.textColor = UIColor(red: 0.996, green: 0.941, blue: 0.541, alpha: 1)
        lbSub.numberOfLines = 2

        let nganBanner = UIStackView(arrangedSubviews: [lbKicker, lbTitle, lbSub])
        nganBanner.axis = .vertical
        nganBanner.spacing = 3
        nganBanner.translatesAutoresizingMaskIntoConstraints = false
        banner.addSubview(nganBanner)

        let vachVang = UIView()
        vachVang.backgroundColor = UIColor(red: 1.0, green: 0.851, blue: 0.078, alpha: 1) // #FFD914
        vachVang.translatesAutoresizingMaskIntoConstraints = false
        banner.addSubview(vachVang)

        NSLayoutConstraint.activate([
            nganBanner.topAnchor.constraint(equalTo: banner.topAnchor, constant: 12),
            nganBanner.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 14),
            nganBanner.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -14),
            nganBanner.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -14),

            vachVang.leadingAnchor.constraint(equalTo: banner.leadingAnchor),
            vachVang.trailingAnchor.constraint(equalTo: banner.trailingAnchor),
            vachVang.bottomAnchor.constraint(equalTo: banner.bottomAnchor),
            vachVang.heightAnchor.constraint(equalToConstant: 3.5)
        ])
        nganChinh.addArrangedSubview(banner)

        // 2. 4 thẻ KPI (lưới 2x2 gọn gàng trên màn hình điện thoại)
        let subDT: String = {
            if tk.targetMoiNV > 0.0001 {
                let ptStr = tk.ptHTDT.map { Self.fmtPhanTram($0) } ?? "--"
                return "Target NV: \(Self.fmtSoGon(tk.targetMoiNV)) tr (\(ptStr))"
            }
            return "Tỉ trọng: \(Self.fmtPhanTram(tongHop.phanTramTiTrong))"
        }()
        let theDT = taoTheKPI(
            tieuDe: cheDo == .realtime ? "⚡ DT QĐ REALTIME" : "💰 DT QĐ LŨY KẾ",
            giaTri: "\(Self.fmtSoGon(tongHop.doanhThuQD)) tr",
            phuDe: subDT,
            laTheXanhDam: true,
            mauNhan: UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: 1),
            mauChuGiaTri: .white
        )

        let mauSK: UIColor = tk.diemSK >= 95
            ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1)
            : (tk.diemSK >= 75
                ? UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1)
                : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1))
        let theSK = taoTheKPI(
            tieuDe: "💚 ĐIỂM SỨC KHỎE",
            giaTri: Self.fmtPhanTram(tk.diemSK),
            phuDe: "Mức: \(tk.mucSK)",
            laTheXanhDam: false,
            mauNhan: mauSK,
            mauChuGiaTri: mauSK
        )

        let theMon = taoTheKPI(
            tieuDe: "🏆 MÔN THI ĐUA ĐẠT",
            giaTri: "\(tongHop.soMonDat)/\(tongHop.tongMonGiao)",
            phuDe: "TB % HT môn: \(Self.fmtPhanTram(tongHop.phanTramHTTB))",
            laTheXanhDam: false,
            mauNhan: UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1),
            mauChuGiaTri: UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1)
        )

        let subDon = (tongHop.gioCongTaiST > 0.001 || tongHop.gioCongHoTro > 0.001)
            ? "ST: \(tongHop.gioCongTaiST.chuoiSoMotLeVN)h · HT: \(tongHop.gioCongHoTro.chuoiSoMotLeVN)h"
            : "Hạng #\(tk.hangNV)/\(tk.tongNV) siêu thị"
        let theDon = taoTheKPI(
            tieuDe: "📦 ĐƠN & GIỜ CÔNG",
            giaTri: "\(tongHop.soLuongDon.chuoiSoNguyenVN) đơn",
            phuDe: subDon,
            laTheXanhDam: false,
            mauNhan: UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1),
            mauChuGiaTri: BangMauBCTD.chuChinh
        )

        let hangKPI1 = UIStackView(arrangedSubviews: [theDT, theSK])
        hangKPI1.axis = .horizontal
        hangKPI1.spacing = 8
        hangKPI1.distribution = .fillEqually

        let hangKPI2 = UIStackView(arrangedSubviews: [theMon, theDon])
        hangKPI2.axis = .horizontal
        hangKPI2.spacing = 8
        hangKPI2.distribution = .fillEqually

        nganChinh.addArrangedSubview(hangKPI1)
        nganChinh.addArrangedSubview(hangKPI2)

        // 3. Bảng tiến độ từng môn thi đua cá nhân (Header vàng ĐMX + thanh tiến độ nền màu)
        let khungBang = UIView()
        khungBang.backgroundColor = BangMauBCTD.nenThe
        khungBang.layer.cornerRadius = 12
        khungBang.layer.borderWidth = 1
        khungBang.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungBang.clipsToBounds = true

        let nganBang = UIStackView()
        nganBang.axis = .vertical
        nganBang.spacing = 0
        nganBang.translatesAutoresizingMaskIntoConstraints = false
        khungBang.addSubview(nganBang)
        NSLayoutConstraint.activate([
            nganBang.topAnchor.constraint(equalTo: khungBang.topAnchor),
            nganBang.leadingAnchor.constraint(equalTo: khungBang.leadingAnchor),
            nganBang.trailingAnchor.constraint(equalTo: khungBang.trailingAnchor),
            nganBang.bottomAnchor.constraint(equalTo: khungBang.bottomAnchor)
        ])

        // Header vàng #FFD914
        let vHeader = UIView()
        vHeader.backgroundColor = UIColor(red: 1.0, green: 0.851, blue: 0.078, alpha: 1) // #FFD914
        let lbHSTT = taoLabelHeaderBang("STT", align: .center)
        let lbHMon = taoLabelHeaderBang("Môn thi đua cá nhân", align: .left)
        let lbHVal = taoLabelHeaderBang("Thực hiện / Target NV", align: .right)
        let lbHPct = taoLabelHeaderBang("% HT", align: .center)

        [lbHSTT, lbHMon, lbHVal, lbHPct].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            vHeader.addSubview($0)
        }
        NSLayoutConstraint.activate([
            vHeader.heightAnchor.constraint(equalToConstant: 36),
            lbHSTT.leadingAnchor.constraint(equalTo: vHeader.leadingAnchor, constant: 6),
            lbHSTT.widthAnchor.constraint(equalToConstant: 26),
            lbHSTT.centerYAnchor.constraint(equalTo: vHeader.centerYAnchor),

            lbHMon.leadingAnchor.constraint(equalTo: lbHSTT.trailingAnchor, constant: 4),
            lbHMon.centerYAnchor.constraint(equalTo: vHeader.centerYAnchor),

            lbHPct.trailingAnchor.constraint(equalTo: vHeader.trailingAnchor, constant: -6),
            lbHPct.widthAnchor.constraint(equalToConstant: 66),
            lbHPct.centerYAnchor.constraint(equalTo: vHeader.centerYAnchor),

            lbHVal.trailingAnchor.constraint(equalTo: lbHPct.leadingAnchor, constant: -6),
            lbHVal.leadingAnchor.constraint(greaterThanOrEqualTo: lbHMon.trailingAnchor, constant: 6),
            lbHVal.widthAnchor.constraint(greaterThanOrEqualToConstant: 86),
            lbHVal.centerYAnchor.constraint(equalTo: vHeader.centerYAnchor)
        ])
        nganBang.addArrangedSubview(vHeader)

        if tk.monSapXep.isEmpty {
            let lbTrong = UILabel()
            lbTrong.text = "Chưa có dữ liệu môn thi đua chi tiết cho nhân viên này."
            lbTrong.font = .systemFont(ofSize: 12.5, weight: .medium)
            lbTrong.textColor = BangMauBCTD.chuPhu
            lbTrong.textAlignment = .center
            lbTrong.numberOfLines = 0
            lbTrong.heightAnchor.constraint(equalToConstant: 56).isActive = true
            nganBang.addArrangedSubview(lbTrong)
        } else {
            for (idx, mon) in tk.monSapXep.enumerated() {
                let dong = taoDongMonTienDo(stt: idx + 1, mon: mon, index: idx)
                nganBang.addArrangedSubview(dong)
            }
        }
        nganChinh.addArrangedSubview(khungBang)

        // 4. Footer tên siêu thị
        let lbFooter = UILabel()
        lbFooter.text = tk.donVi
        lbFooter.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbFooter.textColor = BangMauBCTD.xanhChuDaoDam
        lbFooter.textAlignment = .center
        nganChinh.addArrangedSubview(lbFooter)
    }

    private func taoLabelHeaderBang(_ text: String, align: NSTextAlignment) -> UILabel {
        let lb = UILabel()
        lb.text = text
        lb.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lb.textColor = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
        lb.textAlignment = align
        lb.numberOfLines = 1
        lb.adjustsFontSizeToFitWidth = true
        lb.minimumScaleFactor = 0.78
        return lb
    }

    private func taoTheKPI(
        tieuDe: String,
        giaTri: String,
        phuDe: String,
        laTheXanhDam: Bool,
        mauNhan: UIColor,
        mauChuGiaTri: UIColor
    ) -> UIView {
        let card: UIView = laTheXanhDam ? KhungTheXanhLaDMX() : UIView()
        if !laTheXanhDam {
            card.backgroundColor = BangMauBCTD.nenThe
        }
        card.layer.cornerRadius = 11
        card.layer.borderWidth = 1
        card.layer.borderColor = (laTheXanhDam ? mauNhan : BangMauBCTD.vienThe).cgColor
        card.clipsToBounds = true

        if !laTheXanhDam {
            let bar = UIView()
            bar.backgroundColor = mauNhan
            bar.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(bar)
            NSLayoutConstraint.activate([
                bar.topAnchor.constraint(equalTo: card.topAnchor),
                bar.bottomAnchor.constraint(equalTo: card.bottomAnchor),
                bar.leadingAnchor.constraint(equalTo: card.leadingAnchor),
                bar.widthAnchor.constraint(equalToConstant: 4)
            ])
        }

        let lbT = UILabel()
        lbT.text = tieuDe
        lbT.font = .systemFont(ofSize: 10.0, weight: .heavy)
        lbT.textColor = laTheXanhDam ? UIColor.white.withAlphaComponent(0.92) : BangMauBCTD.chuPhu
        lbT.textAlignment = .center
        lbT.numberOfLines = 1
        lbT.adjustsFontSizeToFitWidth = true
        lbT.minimumScaleFactor = 0.78

        let lbV = UILabel()
        lbV.text = giaTri
        lbV.font = .monospacedDigitSystemFont(ofSize: 20.0, weight: .heavy)
        lbV.textColor = mauChuGiaTri
        lbV.textAlignment = .center
        lbV.numberOfLines = 1
        lbV.adjustsFontSizeToFitWidth = true
        lbV.minimumScaleFactor = 0.72

        let lbS = UILabel()
        lbS.text = phuDe
        lbS.font = .systemFont(ofSize: 10.5, weight: .semibold)
        lbS.textColor = laTheXanhDam ? UIColor.white.withAlphaComponent(0.90) : BangMauBCTD.chuPhu
        lbS.textAlignment = .center
        lbS.numberOfLines = 1
        lbS.adjustsFontSizeToFitWidth = true
        lbS.minimumScaleFactor = 0.72

        let ngan = UIStackView(arrangedSubviews: [lbT, lbV, lbS])
        ngan.axis = .vertical
        ngan.spacing = 4
        ngan.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            ngan.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
            ngan.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 8),
            ngan.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8)
        ])
        return card
    }

    private func taoDongMonTienDo(stt: Int, mon: MonThiDuaNhanVien, index: Int) -> UIView {
        let pct = mon.phanTramHT
        let ok = mon.daDat || pct >= 99.995
        let diff = mon.thucHien - mon.targetCaNhan
        let tyLe = CGFloat(min(1.0, max(0.0, pct / 100.0)))

        let nut = UIControl()
        nut.tag = index
        nut.backgroundColor = (index % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
        nut.addTarget(self, action: #selector(bamSuaDongMon(_:)), for: .touchUpInside)

        // Thanh tiến độ màu mềm phía sau dòng (giống hệt ảnh 3)
        if tyLe > 0.002 {
            let thanh = UIView()
            thanh.isUserInteractionEnabled = false
            thanh.layer.cornerRadius = 7
            thanh.clipsToBounds = true
            let laToi = BangMauBCTD.laToiNeon && !laCheDoXuatAnhRong
            if ok {
                thanh.backgroundColor = laToi ? UIColor(red: 0.08, green: 0.32, blue: 0.20, alpha: 0.65) : UIColor(red: 0.733, green: 0.969, blue: 0.816, alpha: 1) // #BBF7D0
            } else if pct >= 70.0 {
                thanh.backgroundColor = laToi ? UIColor(red: 0.36, green: 0.28, blue: 0.08, alpha: 0.65) : UIColor(red: 0.992, green: 0.902, blue: 0.541, alpha: 1) // #FDE68A
            } else if pct >= 40.0 {
                thanh.backgroundColor = laToi ? UIColor(red: 0.12, green: 0.24, blue: 0.45, alpha: 0.65) : UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1) // #BFDBFE
            } else {
                thanh.backgroundColor = laToi ? UIColor(red: 0.38, green: 0.12, blue: 0.16, alpha: 0.65) : UIColor(red: 0.996, green: 0.792, blue: 0.792, alpha: 1) // #FECACA
            }
            thanh.translatesAutoresizingMaskIntoConstraints = false
            nut.addSubview(thanh)
            NSLayoutConstraint.activate([
                thanh.topAnchor.constraint(equalTo: nut.topAnchor, constant: 4),
                thanh.bottomAnchor.constraint(equalTo: nut.bottomAnchor, constant: -4),
                thanh.leadingAnchor.constraint(equalTo: nut.leadingAnchor, constant: 2),
                thanh.widthAnchor.constraint(equalTo: nut.widthAnchor, multiplier: max(0.04, tyLe * 0.82))
            ])
        }

        let lbSTT = UILabel()
        lbSTT.text = "\(stt)"
        lbSTT.font = .monospacedDigitSystemFont(ofSize: 12.0, weight: .bold)
        lbSTT.textColor = BangMauBCTD.chuPhu
        lbSTT.textAlignment = .center
        lbSTT.isUserInteractionEnabled = false

        let lbTen = UILabel()
        lbTen.text = mon.tenNganhHang
        lbTen.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbTen.textColor = BangMauBCTD.chuChinh
        lbTen.numberOfLines = 2
        lbTen.isUserInteractionEnabled = false

        let lbLoai = UILabel()
        lbLoai.text = (mon.loaiChiTieu == .soLuong) ? "Số lượng (SL)" : "Doanh thu (DT)"
        lbLoai.font = .systemFont(ofSize: 10.5, weight: .semibold)
        lbLoai.textColor = BangMauBCTD.chuPhu
        lbLoai.isUserInteractionEnabled = false

        let nganTen = UIStackView(arrangedSubviews: [lbTen, lbLoai])
        nganTen.axis = .vertical
        nganTen.spacing = 2
        nganTen.isUserInteractionEnabled = false

        let lbSo = UILabel()
        lbSo.text = "\(Self.fmtSoGon(mon.thucHien)) / \(Self.fmtSoGon(mon.targetCaNhan))"
        lbSo.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .heavy)
        lbSo.textColor = BangMauBCTD.chuChinh
        lbSo.textAlignment = .right
        lbSo.numberOfLines = 1
        lbSo.adjustsFontSizeToFitWidth = true
        lbSo.minimumScaleFactor = 0.72
        lbSo.isUserInteractionEnabled = false

        let lbChenh = UILabel()
        lbChenh.text = diff >= -0.005 ? "Đã đạt target ✓" : "Còn thiếu \(Self.fmtSoGon(abs(diff)))"
        lbChenh.font = .systemFont(ofSize: 10.5, weight: .bold)
        lbChenh.textColor = diff >= -0.005
            ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1)
            : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1)
        lbChenh.textAlignment = .right
        lbChenh.numberOfLines = 1
        lbChenh.adjustsFontSizeToFitWidth = true
        lbChenh.minimumScaleFactor = 0.72
        lbChenh.isUserInteractionEnabled = false

        let nganSo = UIStackView(arrangedSubviews: [lbSo, lbChenh])
        nganSo.axis = .vertical
        nganSo.spacing = 2
        nganSo.isUserInteractionEnabled = false

        let pill = UILabel()
        pill.text = "\(Self.fmtPhanTram(pct))\(ok ? " ✓" : "")"
        pill.font = .monospacedDigitSystemFont(ofSize: 11.0, weight: .heavy)
        pill.textAlignment = .center
        pill.numberOfLines = 1
        pill.adjustsFontSizeToFitWidth = true
        pill.minimumScaleFactor = 0.70
        pill.layer.cornerRadius = 11
        pill.clipsToBounds = true
        pill.isUserInteractionEnabled = false
        if ok {
            pill.backgroundColor = UIColor(red: 0.863, green: 0.988, blue: 0.906, alpha: 1)
            pill.textColor = UIColor(red: 0.078, green: 0.325, blue: 0.176, alpha: 1)
        } else if pct >= 70.0 {
            pill.backgroundColor = UIColor(red: 0.996, green: 0.953, blue: 0.780, alpha: 1)
            pill.textColor = UIColor(red: 0.573, green: 0.251, blue: 0.055, alpha: 1)
        } else {
            pill.backgroundColor = UIColor(red: 0.996, green: 0.886, blue: 0.886, alpha: 1)
            pill.textColor = UIColor(red: 0.600, green: 0.106, blue: 0.106, alpha: 1)
        }

        let vach = UIView()
        vach.backgroundColor = BangMauBCTD.vienThe
        vach.isUserInteractionEnabled = false

        [lbSTT, nganTen, nganSo, pill, vach].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            nut.addSubview($0)
        }

        NSLayoutConstraint.activate([
            nut.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),

            lbSTT.leadingAnchor.constraint(equalTo: nut.leadingAnchor, constant: 6),
            lbSTT.widthAnchor.constraint(equalToConstant: 26),
            lbSTT.centerYAnchor.constraint(equalTo: nut.centerYAnchor),

            nganTen.leadingAnchor.constraint(equalTo: lbSTT.trailingAnchor, constant: 4),
            nganTen.topAnchor.constraint(equalTo: nut.topAnchor, constant: 8),
            nganTen.bottomAnchor.constraint(equalTo: nut.bottomAnchor, constant: -8),

            pill.trailingAnchor.constraint(equalTo: nut.trailingAnchor, constant: -6),
            pill.widthAnchor.constraint(equalToConstant: 66),
            pill.heightAnchor.constraint(equalToConstant: 23),
            pill.centerYAnchor.constraint(equalTo: nut.centerYAnchor),

            nganSo.trailingAnchor.constraint(equalTo: pill.leadingAnchor, constant: -6),
            nganSo.leadingAnchor.constraint(equalTo: nganTen.trailingAnchor, constant: 6),
            nganSo.widthAnchor.constraint(equalToConstant: 92),
            nganSo.centerYAnchor.constraint(equalTo: nut.centerYAnchor),

            vach.leadingAnchor.constraint(equalTo: nut.leadingAnchor),
            vach.trailingAnchor.constraint(equalTo: nut.trailingAnchor),
            vach.bottomAnchor.constraint(equalTo: nut.bottomAnchor),
            vach.heightAnchor.constraint(equalToConstant: 0.6)
        ])
        return nut
    }

    @objc private func bamSuaDongMon(_ sender: UIControl) {
        let idx = sender.tag
        guard idx >= 0 && idx < danhSachMonHienTai.count else { return }
        moSuaMonThiDuaCaNhan(danhSachMonHienTai[idx])
    }

    private func timViewControllerCha() -> UIViewController? {
        var next: UIResponder? = self
        while let r = next {
            if let vc = r as? UIViewController { return vc }
            next = r.next
        }
        return nil
    }

    private func docSo(_ raw: String) -> Double? {
        let cleaned = raw
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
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

    // MARK: - Xuất ảnh Hồ sơ Sức khỏe (Đồng bộ 100% mẫu ảnh 3)

    static func taoAnhBaoCao(cho tongHop: TongHopNhanVien, ngay: Date, cheDo: LoaiCheDoDoanhThu) -> UIImage? {
        let tk = tinhThongKe(cho: tongHop, ngay: ngay, cheDo: cheDo)
        let subjects = tk.monSapXep

        let W: CGFloat = 920
        let PAD: CGFloat = 18
        let CW: CGFloat = W - PAD * 2
        let bannerH: CGFloat = 104
        let kpiH: CGFloat = 96
        let tblHeadH: CGFloat = 42
        let rowH: CGFloat = 54
        let bodyH: CGFloat = CGFloat(max(1, subjects.count)) * rowH
        let H: CGFloat = bannerH + 14 + kpiH + 14 + tblHeadH + bodyH + 46

        let khung = UIView(frame: CGRect(x: 0, y: 0, width: W, height: H))
        khung.backgroundColor = UIColor(red: 0.957, green: 0.965, blue: 0.976, alpha: 1) // #F4F6F9
        khung.overrideUserInterfaceStyle = .light

        // 1. Banner gradient xanh ĐMX + vạch vàng đáy
        let banner = UIView(frame: CGRect(x: 0, y: 0, width: W, height: bannerH))
        let grad = CAGradientLayer()
        grad.frame = banner.bounds
        grad.colors = [
            UIColor(red: 0.043, green: 0.231, blue: 0.549, alpha: 1).cgColor,
            UIColor(red: 0.118, green: 0.337, blue: 0.773, alpha: 1).cgColor
        ]
        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
        banner.layer.addSublayer(grad)

        let vachVang = UIView(frame: CGRect(x: 0, y: bannerH - 4, width: W, height: 4))
        vachVang.backgroundColor = UIColor(red: 1.0, green: 0.851, blue: 0.078, alpha: 1) // #FFD914
        banner.addSubview(vachVang)

        let lbKicker = UILabel(frame: CGRect(x: PAD + 4, y: 14, width: CW - 8, height: 18))
        lbKicker.text = "\(tk.donVi)  •  Ngày \(tk.ngayStr)  •  Cập nhật: \(tk.capNhatLuc)"
        lbKicker.font = .systemFont(ofSize: 13, weight: .bold)
        lbKicker.textColor = UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1)
        banner.addSubview(lbKicker)

        let lbTitle = UILabel(frame: CGRect(x: PAD + 4, y: 36, width: CW - 8, height: 32))
        lbTitle.text = "HỒ SƠ SỨC KHỎE: \(tongHop.nhanVien.hoTen.uppercased())"
        lbTitle.font = .systemFont(ofSize: 23, weight: .heavy)
        lbTitle.textColor = .white
        banner.addSubview(lbTitle)

        let lbSub = UILabel(frame: CGRect(x: PAD + 4, y: 71, width: CW - 8, height: 20))
        lbSub.text = "MSNV: \(tongHop.nhanVien.maNV)   •   \(tk.tierTag)   •   Chế độ: \(cheDo.tieuDe)   •   Xếp loại: \(tk.mucSK)"
        lbSub.font = .systemFont(ofSize: 13.5, weight: .semibold)
        lbSub.textColor = UIColor(red: 0.996, green: 0.941, blue: 0.541, alpha: 1)
        banner.addSubview(lbSub)
        khung.addSubview(banner)

        // 2. 4 thẻ KPI nằm ngang
        var y = bannerH + 14
        let kGap: CGFloat = 10
        let kW: CGFloat = (CW - kGap * 3) / 4.0

        let subDT: String = {
            if tk.targetMoiNV > 0.0001 {
                let ptStr = tk.ptHTDT.map { fmtPhanTram($0) } ?? "--"
                return "Target NV: \(fmtSoGon(tk.targetMoiNV)) tr (\(ptStr))"
            }
            return "Tỉ trọng: \(fmtPhanTram(tongHop.phanTramTiTrong))"
        }()
        let mauSK: UIColor = tk.diemSK >= 95
            ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1)
            : (tk.diemSK >= 75
                ? UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1)
                : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1))
        let subDon = (tongHop.gioCongTaiST > 0.001 || tongHop.gioCongHoTro > 0.001)
            ? "ST: \(tongHop.gioCongTaiST.chuoiSoMotLeVN)h · HT: \(tongHop.gioCongHoTro.chuoiSoMotLeVN)h"
            : "Hạng #\(tk.hangNV)/\(tk.tongNV) siêu thị"

        struct KPIItem {
            let label: String
            let val: String
            let sub: String
            let solidGreen: Bool
            let accent: UIColor
            let valColor: UIColor
        }
        let kpis: [KPIItem] = [
            KPIItem(
                label: cheDo == .realtime ? "⚡ DT QĐ REALTIME" : "💰 DT QĐ LŨY KẾ",
                val: "\(fmtSoGon(tongHop.doanhThuQD)) tr",
                sub: subDT,
                solidGreen: true,
                accent: UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: 1),
                valColor: .white
            ),
            KPIItem(
                label: "💚 ĐIỂM SỨC KHỎE",
                val: fmtPhanTram(tk.diemSK),
                sub: "Mức: \(tk.mucSK)",
                solidGreen: false,
                accent: mauSK,
                valColor: mauSK
            ),
            KPIItem(
                label: "🏆 MÔN THI ĐUA ĐẠT",
                val: "\(tongHop.soMonDat)/\(tongHop.tongMonGiao)",
                sub: "TB % HT môn: \(fmtPhanTram(tongHop.phanTramHTTB))",
                solidGreen: false,
                accent: UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1),
                valColor: UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1)
            ),
            KPIItem(
                label: "📦 ĐƠN & GIỜ CÔNG",
                val: "\(tongHop.soLuongDon.chuoiSoNguyenVN) đơn",
                sub: subDon,
                solidGreen: false,
                accent: UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1),
                valColor: UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
            )
        ]

        for (idx, item) in kpis.enumerated() {
            let x = PAD + CGFloat(idx) * (kW + kGap)
            let card = UIView(frame: CGRect(x: x, y: y, width: kW, height: kpiH))
            card.layer.cornerRadius = 11
            card.layer.borderWidth = 1
            card.layer.borderColor = (item.solidGreen ? item.accent : UIColor(red: 0.85, green: 0.89, blue: 0.94, alpha: 1)).cgColor
            card.clipsToBounds = true
            if item.solidGreen {
                let g = CAGradientLayer()
                g.frame = card.bounds
                g.colors = [
                    UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: 1).cgColor,
                    UIColor(red: 0.059, green: 0.408, blue: 0.231, alpha: 1).cgColor
                ]
                g.startPoint = CGPoint(x: 0.5, y: 0)
                g.endPoint = CGPoint(x: 0.5, y: 1)
                card.layer.addSublayer(g)
            } else {
                card.backgroundColor = .white
                let bar = UIView(frame: CGRect(x: 0, y: 0, width: 4, height: kpiH))
                bar.backgroundColor = item.accent
                card.addSubview(bar)
            }

            let lbL = UILabel(frame: CGRect(x: 8, y: 10, width: kW - 16, height: 16))
            lbL.text = item.label
            lbL.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbL.textColor = item.solidGreen ? UIColor.white.withAlphaComponent(0.92) : UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
            lbL.textAlignment = .center
            card.addSubview(lbL)

            let lbV = UILabel(frame: CGRect(x: 8, y: 31, width: kW - 16, height: 32))
            lbV.text = item.val
            lbV.font = .monospacedDigitSystemFont(ofSize: 25, weight: .heavy)
            lbV.textColor = item.valColor
            lbV.textAlignment = .center
            lbV.adjustsFontSizeToFitWidth = true
            lbV.minimumScaleFactor = 0.72
            card.addSubview(lbV)

            let lbS = UILabel(frame: CGRect(x: 8, y: 69, width: kW - 16, height: 18))
            lbS.text = item.sub
            lbS.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbS.textColor = item.solidGreen ? UIColor.white.withAlphaComponent(0.90) : UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
            lbS.textAlignment = .center
            lbS.adjustsFontSizeToFitWidth = true
            lbS.minimumScaleFactor = 0.78
            card.addSubview(lbS)

            khung.addSubview(card)
        }

        // 3. Bảng tiến độ từng môn thi đua cá nhân (Header vàng #FFD914)
        y += kpiH + 14
        let khungBang = UIView(frame: CGRect(x: PAD, y: y, width: CW, height: tblHeadH + bodyH))
        khungBang.backgroundColor = .white
        khungBang.layer.cornerRadius = 12
        khungBang.layer.borderWidth = 1
        khungBang.layer.borderColor = UIColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 1).cgColor
        khungBang.clipsToBounds = true
        khung.addSubview(khungBang)

        let vHead = UIView(frame: CGRect(x: 0, y: 0, width: CW, height: tblHeadH))
        vHead.backgroundColor = UIColor(red: 1.0, green: 0.851, blue: 0.078, alpha: 1) // #FFD914
        let mauChuHead = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
        let fontHead = UIFont.systemFont(ofSize: 13.5, weight: .heavy)

        let lbH0 = UILabel(frame: CGRect(x: 12, y: 0, width: 38, height: tblHeadH))
        lbH0.text = "STT"; lbH0.font = fontHead; lbH0.textColor = mauChuHead; lbH0.textAlignment = .center
        let lbH1 = UILabel(frame: CGRect(x: 56, y: 0, width: 420, height: tblHeadH))
        lbH1.text = "Môn thi đua cá nhân"; lbH1.font = fontHead; lbH1.textColor = mauChuHead
        let lbH2 = UILabel(frame: CGRect(x: CW - 340, y: 0, width: 192, height: tblHeadH))
        lbH2.text = "Thực hiện / Target NV"; lbH2.font = fontHead; lbH2.textColor = mauChuHead; lbH2.textAlignment = .right
        let lbH3 = UILabel(frame: CGRect(x: CW - 134, y: 0, width: 118, height: tblHeadH))
        lbH3.text = "% Hoàn thành"; lbH3.font = fontHead; lbH3.textColor = mauChuHead; lbH3.textAlignment = .right
        [lbH0, lbH1, lbH2, lbH3].forEach { vHead.addSubview($0) }
        khungBang.addSubview(vHead)

        if subjects.isEmpty {
            let lbTrong = UILabel(frame: CGRect(x: 20, y: tblHeadH, width: CW - 40, height: rowH))
            lbTrong.text = "Chưa có dữ liệu môn thi đua chi tiết cho nhân viên này."
            lbTrong.font = .systemFont(ofSize: 14, weight: .semibold)
            lbTrong.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
            khungBang.addSubview(lbTrong)
        } else {
            let progMaxW = CW - 138
            for (idx, m) in subjects.enumerated() {
                let ry = tblHeadH + CGFloat(idx) * rowH
                let pct = m.phanTramHT
                let ok = m.daDat || pct >= 99.995
                let diff = m.thucHien - m.targetCaNhan

                let vDong = UIView(frame: CGRect(x: 0, y: ry, width: CW, height: rowH))
                vDong.backgroundColor = (idx % 2 == 0) ? .white : UIColor(red: 0.984, green: 0.992, blue: 1.0, alpha: 1)

                let ratio = CGFloat(min(1.0, max(0.0, pct / 100.0)))
                if ratio > 0.002 {
                    let bw = max(16, progMaxW * ratio)
                    let bar = UIView(frame: CGRect(x: 0, y: 4, width: bw, height: rowH - 8))
                    bar.layer.cornerRadius = 7
                    bar.clipsToBounds = true
                    if ok {
                        bar.backgroundColor = UIColor(red: 0.733, green: 0.969, blue: 0.816, alpha: 1) // #BBF7D0
                    } else if pct >= 70.0 {
                        bar.backgroundColor = UIColor(red: 0.992, green: 0.902, blue: 0.541, alpha: 1) // #FDE68A
                    } else if pct >= 40.0 {
                        bar.backgroundColor = UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1) // #BFDBFE
                    } else {
                        bar.backgroundColor = UIColor(red: 0.996, green: 0.792, blue: 0.792, alpha: 1) // #FECACA
                    }
                    vDong.addSubview(bar)
                }

                let lbSTT = UILabel(frame: CGRect(x: 12, y: 0, width: 38, height: rowH))
                lbSTT.text = "\(idx + 1)"
                lbSTT.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
                lbSTT.textColor = UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1)
                lbSTT.textAlignment = .center
                vDong.addSubview(lbSTT)

                let lbTen = UILabel(frame: CGRect(x: 56, y: 8, width: CW - 390, height: 20))
                lbTen.text = m.tenNganhHang
                lbTen.font = .systemFont(ofSize: 14.5, weight: .heavy)
                lbTen.textColor = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
                vDong.addSubview(lbTen)

                let lbLoai = UILabel(frame: CGRect(x: 56, y: 29, width: 220, height: 17))
                lbLoai.text = (m.loaiChiTieu == .soLuong) ? "Số lượng (SL)" : "Doanh thu (DT)"
                lbLoai.font = .systemFont(ofSize: 11.5, weight: .semibold)
                lbLoai.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
                vDong.addSubview(lbLoai)

                let lbSo = UILabel(frame: CGRect(x: CW - 340, y: 8, width: 192, height: 20))
                lbSo.text = "\(fmtSoGon(m.thucHien)) / \(fmtSoGon(m.targetCaNhan))"
                lbSo.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .heavy)
                lbSo.textColor = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
                lbSo.textAlignment = .right
                vDong.addSubview(lbSo)

                let lbChenh = UILabel(frame: CGRect(x: CW - 340, y: 29, width: 192, height: 17))
                lbChenh.text = diff >= -0.005 ? "Đã đạt target ✓" : "Còn thiếu \(fmtSoGon(abs(diff)))"
                lbChenh.font = .systemFont(ofSize: 11.5, weight: .bold)
                lbChenh.textColor = diff >= -0.005
                    ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1)
                    : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1)
                lbChenh.textAlignment = .right
                vDong.addSubview(lbChenh)

                let pillText = "\(fmtPhanTram(pct))\(ok ? " ✓" : "")"
                let pillW: CGFloat = 104
                let pillH: CGFloat = 26
                let pill = UILabel(frame: CGRect(x: CW - pillW - 14, y: (rowH - pillH) / 2, width: pillW, height: pillH))
                pill.text = pillText
                pill.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .heavy)
                pill.textAlignment = .center
                pill.layer.cornerRadius = pillH / 2.0
                pill.clipsToBounds = true
                if ok {
                    pill.backgroundColor = UIColor(red: 0.863, green: 0.988, blue: 0.906, alpha: 1)
                    pill.textColor = UIColor(red: 0.078, green: 0.325, blue: 0.176, alpha: 1)
                } else if pct >= 70.0 {
                    pill.backgroundColor = UIColor(red: 0.996, green: 0.953, blue: 0.780, alpha: 1)
                    pill.textColor = UIColor(red: 0.573, green: 0.251, blue: 0.055, alpha: 1)
                } else {
                    pill.backgroundColor = UIColor(red: 0.996, green: 0.886, blue: 0.886, alpha: 1)
                    pill.textColor = UIColor(red: 0.600, green: 0.106, blue: 0.106, alpha: 1)
                }
                vDong.addSubview(pill)

                if idx < subjects.count - 1 {
                    let vach = UIView(frame: CGRect(x: 0, y: rowH - 1, width: CW, height: 1))
                    vach.backgroundColor = UIColor(red: 0.886, green: 0.910, blue: 0.941, alpha: 1)
                    vDong.addSubview(vach)
                }
                khungBang.addSubview(vDong)
            }
        }

        // 4. Footer tên siêu thị căn giữa
        let lbFooter = UILabel(frame: CGRect(x: PAD, y: khungBang.frame.maxY + 12, width: CW, height: 22))
        lbFooter.text = tk.donVi
        lbFooter.font = .systemFont(ofSize: 14, weight: .heavy)
        lbFooter.textColor = UIColor(red: 0.059, green: 0.188, blue: 0.451, alpha: 1) // #0F3073
        lbFooter.textAlignment = .center
        khung.addSubview(lbFooter)

        return khung.ketXuatAnhChuanSang(scale: 2.5)
    }
}

private final class KhungBannerSucKhoeDMX: UIView {
    private let grad = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        grad.colors = [
            UIColor(red: 0.043, green: 0.231, blue: 0.549, alpha: 1).cgColor,
            UIColor(red: 0.118, green: 0.337, blue: 0.773, alpha: 1).cgColor
        ]
        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
        layer.insertSublayer(grad, at: 0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }
}

private final class KhungTheXanhLaDMX: UIView {
    private let grad = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        grad.colors = [
            UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: 1).cgColor,
            UIColor(red: 0.059, green: 0.408, blue: 0.231, alpha: 1).cgColor
        ]
        grad.startPoint = CGPoint(x: 0.5, y: 0)
        grad.endPoint = CGPoint(x: 0.5, y: 1)
        layer.insertSublayer(grad, at: 0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }
}
