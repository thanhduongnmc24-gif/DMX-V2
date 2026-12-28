import UIKit

/// Giao diện & bộ xuất ảnh Hồ sơ Sức khỏe Nhân viên (Banner xanh-vàng ĐMX + 4 thẻ KPI cỡ lớn + 5 thẻ So sánh TB siêu thị + Bảng tiến độ môn thi đua cá nhân)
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

    // MARK: - Tính toán thống kê hồ sơ sức khỏe & Trung bình siêu thị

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
        let tbDTQD: Double
        let tbPTTarget: Double
        let tbSoBill: Double
        let tbTiTrong: Double
        let tbGioST: Double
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

        let nDouble = Double(max(1, dsTatCaNV.count))
        let tbDTQD = dsTatCaNV.isEmpty ? tongHop.doanhThuQD : (dsTatCaNV.reduce(0.0) { $0 + $1.doanhThuQD } / nDouble)
        let tbPTTarget = targetMoiNV > 0.0001 ? (tbDTQD / targetMoiNV * 100.0) : 0
        let tbSoBill = dsTatCaNV.isEmpty ? tongHop.soLuongDon : (dsTatCaNV.reduce(0.0) { $0 + $1.soLuongDon } / nDouble)
        let tbTiTrong = dsTatCaNV.isEmpty ? tongHop.phanTramTiTrong : (dsTatCaNV.reduce(0.0) { $0 + $1.phanTramTiTrong } / nDouble)
        let dsCoGio = dsTatCaNV.filter { $0.gioCongTaiST > 0.001 }
        let tbGioST = dsCoGio.isEmpty ? tongHop.gioCongTaiST : (dsCoGio.reduce(0.0) { $0 + $1.gioCongTaiST } / Double(dsCoGio.count))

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
            tbDTQD: tbDTQD,
            tbPTTarget: tbPTTarget,
            tbSoBill: tbSoBill,
            tbTiTrong: tbTiTrong,
            tbGioST: tbGioST,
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

    // MARK: - Giao diện trong App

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
        lbTitle.font = .systemFont(ofSize: 16.0, weight: .heavy)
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

        // 2. 4 thẻ KPI chính (cỡ chữ lớn nổi bật)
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

        // 2.5 Khối So sánh Trung bình siêu thị (DOANH THU QĐ, % TARGET, SỐ LƯỢT BILL, % TỈ TRỌNG / QĐ, GIỜ CÔNG TẠI ST)
        let theSS1 = taoTheSoSanhTB(
            tieuDe: "DOANH THU QĐ",
            tagPhai: nil,
            giaTri: "\(tongHop.doanhThuQD.chuoiSoMotLeVN) tr",
            tbText: "TB \(tk.tbDTQD.chuoiSoMotLeVN) tr",
            caoHonTB: tongHop.doanhThuQD >= tk.tbDTQD - 0.01
        )
        let ptTargetVal = tk.ptHTDT ?? 0
        let theSS2 = taoTheSoSanhTB(
            tieuDe: "% TARGET",
            tagPhai: tk.targetMoiNV > 0.0001 ? "MT \(tk.targetMoiNV.chuoiSoMotLeVN) tr" : nil,
            giaTri: tk.ptHTDT != nil ? String(format: "%.1f%%", ptTargetVal).replacingOccurrences(of: ".", with: ",") : "--",
            tbText: tk.targetMoiNV > 0.0001 ? "TB \(String(format: "%.1f%%", tk.tbPTTarget).replacingOccurrences(of: ".", with: ","))" : "TB --",
            caoHonTB: ptTargetVal >= tk.tbPTTarget - 0.01
        )
        let theSS3 = taoTheSoSanhTB(
            tieuDe: "SỐ LƯỢT BILL",
            tagPhai: nil,
            giaTri: tongHop.soLuongDon.chuoiSoNguyenVN,
            tbText: "TB \(tk.tbSoBill.chuoiSoNguyenVN)",
            caoHonTB: tongHop.soLuongDon >= tk.tbSoBill - 0.01
        )
        let theSS4 = taoTheSoSanhTB(
            tieuDe: "% TỈ TRỌNG / QĐ",
            tagPhai: nil,
            giaTri: String(format: "%.1f%%", tongHop.phanTramTiTrong).replacingOccurrences(of: ".", with: ","),
            tbText: "TB \(String(format: "%.1f%%", tk.tbTiTrong).replacingOccurrences(of: ".", with: ","))",
            caoHonTB: tongHop.phanTramTiTrong >= tk.tbTiTrong - 0.01
        )

        let hangSS1 = UIStackView(arrangedSubviews: [theSS1, theSS2])
        hangSS1.axis = .horizontal
        hangSS1.spacing = 8
        hangSS1.distribution = .fillEqually

        let hangSS2 = UIStackView(arrangedSubviews: [theSS3, theSS4])
        hangSS2.axis = .horizontal
        hangSS2.spacing = 8
        hangSS2.distribution = .fillEqually

        nganChinh.addArrangedSubview(hangSS1)
        nganChinh.addArrangedSubview(hangSS2)

        if cheDo == .luyKe {
            let khungGioCong = UIView()
            khungGioCong.backgroundColor = BangMauBCTD.nenThePhu
            khungGioCong.layer.cornerRadius = 11
            khungGioCong.layer.borderWidth = 1
            khungGioCong.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let lbHeaderGC = UILabel()
            let tongGio = tongHop.gioCongTaiST + tongHop.gioCongHoTro
            lbHeaderGC.text = "⏱️ GIỜ CÔNG (LŨY KẾ)   ·   Tổng: \(tongGio.chuoiSoMotLeVN)h"
            lbHeaderGC.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbHeaderGC.textColor = BangMauBCTD.xanhChuDaoDam

            let theGioST = taoTheSoSanhTB(
                tieuDe: "GIỜ CÔNG TẠI ST",
                tagPhai: tongHop.gioCongHoTro > 0.001 ? "HT: +\(tongHop.gioCongHoTro.chuoiSoMotLeVN)h" : nil,
                giaTri: "\(tongHop.gioCongTaiST.chuoiSoMotLeVN) giờ",
                tbText: "TB \(tk.tbGioST.chuoiSoMotLeVN)h",
                caoHonTB: tongHop.gioCongTaiST >= tk.tbGioST - 0.01
            )

            let nganGC = UIStackView(arrangedSubviews: [lbHeaderGC, theGioST])
            nganGC.axis = .vertical
            nganGC.spacing = 6
            nganGC.translatesAutoresizingMaskIntoConstraints = false
            khungGioCong.addSubview(nganGC)
            NSLayoutConstraint.activate([
                nganGC.topAnchor.constraint(equalTo: khungGioCong.topAnchor, constant: 8),
                nganGC.bottomAnchor.constraint(equalTo: khungGioCong.bottomAnchor, constant: -8),
                nganGC.leadingAnchor.constraint(equalTo: khungGioCong.leadingAnchor, constant: 8),
                nganGC.trailingAnchor.constraint(equalTo: khungGioCong.trailingAnchor, constant: -8)
            ])
            nganChinh.addArrangedSubview(khungGioCong)
        }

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

        let vHeader = UIView()
        vHeader.backgroundColor = UIColor(red: 1.0, green: 0.851, blue: 0.078, alpha: 1) // #FFD914
        let lbHSTT = taoLabelHeaderBang("STT", align: .center)
        let lbHMon = taoLabelHeaderBang("Môn thi đua cá nhân", align: .left)
        let lbHVal = taoLabelHeaderBang("TH / Target NV", align: .right)
        let lbHPct = taoLabelHeaderBang("% HT", align: .center)

        [lbHSTT, lbHMon, lbHVal, lbHPct].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            vHeader.addSubview($0)
        }
        NSLayoutConstraint.activate([
            vHeader.heightAnchor.constraint(equalToConstant: 36),
            lbHSTT.leadingAnchor.constraint(equalTo: vHeader.leadingAnchor, constant: 6),
            lbHSTT.widthAnchor.constraint(equalToConstant: 24),
            lbHSTT.centerYAnchor.constraint(equalTo: vHeader.centerYAnchor),

            lbHMon.leadingAnchor.constraint(equalTo: lbHSTT.trailingAnchor, constant: 4),
            lbHMon.centerYAnchor.constraint(equalTo: vHeader.centerYAnchor),

            lbHPct.trailingAnchor.constraint(equalTo: vHeader.trailingAnchor, constant: -6),
            lbHPct.widthAnchor.constraint(equalToConstant: 72),
            lbHPct.centerYAnchor.constraint(equalTo: vHeader.centerYAnchor),

            lbHVal.trailingAnchor.constraint(equalTo: lbHPct.leadingAnchor, constant: -6),
            lbHVal.leadingAnchor.constraint(greaterThanOrEqualTo: lbHMon.trailingAnchor, constant: 6),
            lbHVal.widthAnchor.constraint(greaterThanOrEqualToConstant: 88),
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

    private func taoTheSoSanhTB(
        tieuDe: String,
        tagPhai: String?,
        giaTri: String,
        tbText: String,
        caoHonTB: Bool
    ) -> UIView {
        let card = UIView()
        card.backgroundColor = BangMauBCTD.nenThe
        card.layer.cornerRadius = 10
        card.layer.borderWidth = 1
        card.layer.borderColor = BangMauBCTD.vienThe.cgColor
        card.clipsToBounds = true

        let mauNhan = caoHonTB
            ? UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: 1)
            : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1)

        let bar = UIView()
        bar.backgroundColor = mauNhan
        bar.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(bar)

        let lbT = UILabel()
        lbT.text = tieuDe
        lbT.font = .systemFont(ofSize: 10.5, weight: .bold)
        lbT.textColor = BangMauBCTD.chuPhu
        lbT.numberOfLines = 1
        lbT.adjustsFontSizeToFitWidth = true
        lbT.minimumScaleFactor = 0.78

        let hangTren = UIStackView(arrangedSubviews: [lbT])
        hangTren.axis = .horizontal
        hangTren.spacing = 4
        hangTren.alignment = .center

        if let tag = tagPhai, !tag.isEmpty {
            let lbTag = UILabel()
            lbTag.text = " \(tag) "
            lbTag.font = .systemFont(ofSize: 9.5, weight: .semibold)
            lbTag.textColor = BangMauBCTD.chuPhu
            lbTag.backgroundColor = BangMauBCTD.nenThePhu
            lbTag.layer.cornerRadius = 4
            lbTag.clipsToBounds = true
            lbTag.setContentHuggingPriority(.required, for: .horizontal)
            lbTag.setContentCompressionResistancePriority(.required, for: .horizontal)
            hangTren.addArrangedSubview(lbTag)
        }

        let pillTB = UILabel()
        pillTB.text = " \(caoHonTB ? "↑" : "↓") \(tbText) "
        pillTB.font = .systemFont(ofSize: 10.5, weight: .heavy)
        pillTB.textColor = caoHonTB
            ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1)
            : UIColor(red: 0.780, green: 0.141, blue: 0.141, alpha: 1)
        pillTB.backgroundColor = caoHonTB
            ? UIColor(red: 0.863, green: 0.988, blue: 0.906, alpha: 1)
            : UIColor(red: 0.996, green: 0.886, blue: 0.886, alpha: 1)
        pillTB.layer.cornerRadius = 5
        pillTB.clipsToBounds = true
        pillTB.setContentHuggingPriority(.required, for: .horizontal)
        pillTB.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        pillTB.heightAnchor.constraint(equalToConstant: 21).isActive = true

        let lbVal = UILabel()
        lbVal.text = giaTri
        lbVal.font = .monospacedDigitSystemFont(ofSize: 18.0, weight: .heavy)
        lbVal.textColor = BangMauBCTD.chuChinh
        lbVal.textAlignment = .right
        lbVal.numberOfLines = 1
        lbVal.adjustsFontSizeToFitWidth = true
        lbVal.minimumScaleFactor = 0.70

        let hangDuoi = UIStackView(arrangedSubviews: [pillTB, lbVal])
        hangDuoi.axis = .horizontal
        hangDuoi.spacing = 6
        hangDuoi.alignment = .center

        let ngan = UIStackView(arrangedSubviews: [hangTren, hangDuoi])
        ngan.axis = .vertical
        ngan.spacing = 6
        ngan.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(ngan)

        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: card.topAnchor),
            bar.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            bar.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            bar.widthAnchor.constraint(equalToConstant: 3.5),

            ngan.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            ngan.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
            ngan.leadingAnchor.constraint(equalTo: bar.trailingAnchor, constant: 8),
            ngan.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8)
        ])
        return card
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
        lbT.font = .systemFont(ofSize: 10.5, weight: .heavy)
        lbT.textColor = laTheXanhDam ? UIColor.white.withAlphaComponent(0.92) : BangMauBCTD.chuPhu
        lbT.textAlignment = .center
        lbT.numberOfLines = 1
        lbT.adjustsFontSizeToFitWidth = true
        lbT.minimumScaleFactor = 0.78

        let lbV = UILabel()
        lbV.text = giaTri
        lbV.font = .monospacedDigitSystemFont(ofSize: 24.5, weight: .heavy)
        lbV.textColor = mauChuGiaTri
        lbV.textAlignment = .center
        lbV.numberOfLines = 1
        lbV.adjustsFontSizeToFitWidth = true
        lbV.minimumScaleFactor = 0.70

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

        if tyLe > 0.002 {
            let thanh = UIView()
            thanh.isUserInteractionEnabled = false
            thanh.layer.cornerRadius = 7
            thanh.clipsToBounds = true
            let laToi = BangMauBCTD.laToiNeon && !laCheDoXuatAnhRong
            if ok {
                thanh.backgroundColor = laToi ? UIColor(red: 0.08, green: 0.32, blue: 0.20, alpha: 0.65) : UIColor(red: 0.733, green: 0.969, blue: 0.816, alpha: 1)
            } else if pct >= 70.0 {
                thanh.backgroundColor = laToi ? UIColor(red: 0.36, green: 0.28, blue: 0.08, alpha: 0.65) : UIColor(red: 0.992, green: 0.902, blue: 0.541, alpha: 1)
            } else if pct >= 40.0 {
                thanh.backgroundColor = laToi ? UIColor(red: 0.12, green: 0.24, blue: 0.45, alpha: 0.65) : UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1)
            } else {
                thanh.backgroundColor = laToi ? UIColor(red: 0.38, green: 0.12, blue: 0.16, alpha: 0.65) : UIColor(red: 0.996, green: 0.792, blue: 0.792, alpha: 1)
            }
            thanh.translatesAutoresizingMaskIntoConstraints = false
            nut.addSubview(thanh)
            NSLayoutConstraint.activate([
                thanh.topAnchor.constraint(equalTo: nut.topAnchor, constant: 4),
                thanh.bottomAnchor.constraint(equalTo: nut.bottomAnchor, constant: -4),
                thanh.leadingAnchor.constraint(equalTo: nut.leadingAnchor, constant: 2),
                thanh.widthAnchor.constraint(equalTo: nut.widthAnchor, multiplier: max(0.04, tyLe * 0.80))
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
        lbTen.font = .systemFont(ofSize: 13.0, weight: .heavy)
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
        lbSo.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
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
        pill.font = .monospacedDigitSystemFont(ofSize: 12.0, weight: .heavy)
        pill.textAlignment = .center
        pill.numberOfLines = 1
        pill.adjustsFontSizeToFitWidth = true
        pill.minimumScaleFactor = 0.70
        pill.layer.cornerRadius = 12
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
            nut.heightAnchor.constraint(greaterThanOrEqualToConstant: 54),

            lbSTT.leadingAnchor.constraint(equalTo: nut.leadingAnchor, constant: 6),
            lbSTT.widthAnchor.constraint(equalToConstant: 24),
            lbSTT.centerYAnchor.constraint(equalTo: nut.centerYAnchor),

            nganTen.leadingAnchor.constraint(equalTo: lbSTT.trailingAnchor, constant: 4),
            nganTen.topAnchor.constraint(equalTo: nut.topAnchor, constant: 8),
            nganTen.bottomAnchor.constraint(equalTo: nut.bottomAnchor, constant: -8),

            pill.trailingAnchor.constraint(equalTo: nut.trailingAnchor, constant: -6),
            pill.widthAnchor.constraint(equalToConstant: 72),
            pill.heightAnchor.constraint(equalToConstant: 24),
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

    // MARK: - Xuất ảnh Hồ sơ Sức khỏe (Đồng bộ 100% mẫu + 5 thẻ So sánh TB + cỡ chữ lớn)

    static func taoAnhBaoCao(cho tongHop: TongHopNhanVien, ngay: Date, cheDo: LoaiCheDoDoanhThu) -> UIImage? {
        let tk = tinhThongKe(cho: tongHop, ngay: ngay, cheDo: cheDo)
        let subjects = tk.monSapXep
        let coGioCong = (cheDo == .luyKe)

        let W: CGFloat = 940
        let PAD: CGFloat = 18
        let CW: CGFloat = W - PAD * 2
        let bannerH: CGFloat = 104
        let kpiH: CGFloat = 106
        let ssRowH: CGFloat = 68
        let ssBlockH: CGFloat = ssRowH * 2 + 10
        let gioCongH: CGFloat = coGioCong ? 96 : 0
        let tblHeadH: CGFloat = 44
        let rowH: CGFloat = 56
        let bodyH: CGFloat = CGFloat(max(1, subjects.count)) * rowH
        let H: CGFloat = bannerH + 14 + kpiH + 12 + ssBlockH + (coGioCong ? (12 + gioCongH) : 0) + 14 + tblHeadH + bodyH + 46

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
        vachVang.backgroundColor = UIColor(red: 1.0, green: 0.851, blue: 0.078, alpha: 1)
        banner.addSubview(vachVang)

        let lbKicker = UILabel(frame: CGRect(x: PAD + 4, y: 14, width: CW - 8, height: 18))
        lbKicker.text = "\(tk.donVi)  •  Ngày \(tk.ngayStr)  •  Cập nhật: \(tk.capNhatLuc)"
        lbKicker.font = .systemFont(ofSize: 13, weight: .bold)
        lbKicker.textColor = UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1)
        banner.addSubview(lbKicker)

        let lbTitle = UILabel(frame: CGRect(x: PAD + 4, y: 36, width: CW - 8, height: 32))
        lbTitle.text = "HỒ SƠ SỨC KHỎE: \(tongHop.nhanVien.hoTen.uppercased())"
        lbTitle.font = .systemFont(ofSize: 24, weight: .heavy)
        lbTitle.textColor = .white
        banner.addSubview(lbTitle)

        let lbSub = UILabel(frame: CGRect(x: PAD + 4, y: 71, width: CW - 8, height: 20))
        lbSub.text = "MSNV: \(tongHop.nhanVien.maNV)   •   \(tk.tierTag)   •   Chế độ: \(cheDo.tieuDe)   •   Xếp loại: \(tk.mucSK)"
        lbSub.font = .systemFont(ofSize: 13.5, weight: .semibold)
        lbSub.textColor = UIColor(red: 0.996, green: 0.941, blue: 0.541, alpha: 1)
        banner.addSubview(lbSub)
        khung.addSubview(banner)

        // 2. 4 thẻ KPI chính (cỡ chữ lớn 30pt cho DT, Điểm SK, Môn đạt, Đơn)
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

            let lbL = UILabel(frame: CGRect(x: 8, y: 10, width: kW - 16, height: 17))
            lbL.text = item.label
            lbL.font = .systemFont(ofSize: 12.0, weight: .heavy)
            lbL.textColor = item.solidGreen ? UIColor.white.withAlphaComponent(0.92) : UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
            lbL.textAlignment = .center
            card.addSubview(lbL)

            let lbV = UILabel(frame: CGRect(x: 8, y: 31, width: kW - 16, height: 38))
            lbV.text = item.val
            lbV.font = .monospacedDigitSystemFont(ofSize: 30, weight: .heavy)
            lbV.textColor = item.valColor
            lbV.textAlignment = .center
            lbV.adjustsFontSizeToFitWidth = true
            lbV.minimumScaleFactor = 0.72
            card.addSubview(lbV)

            let lbS = UILabel(frame: CGRect(x: 8, y: 76, width: kW - 16, height: 18))
            lbS.text = item.sub
            lbS.font = .systemFont(ofSize: 12.0, weight: .semibold)
            lbS.textColor = item.solidGreen ? UIColor.white.withAlphaComponent(0.90) : UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
            lbS.textAlignment = .center
            lbS.adjustsFontSizeToFitWidth = true
            lbS.minimumScaleFactor = 0.78
            card.addSubview(lbS)

            khung.addSubview(card)
        }

        // 2.5 4 thẻ So sánh Trung bình (2x2) + Khối Giờ công tại ST
        func veTheSoSanh(frame: CGRect, title: String, tag: String?, val: String, tb: String, ok: Bool) -> UIView {
            let c = UIView(frame: frame)
            c.backgroundColor = .white
            c.layer.cornerRadius = 10
            c.layer.borderWidth = 1
            c.layer.borderColor = UIColor(red: 0.85, green: 0.89, blue: 0.94, alpha: 1).cgColor
            c.clipsToBounds = true

            let mau = ok ? UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: 1) : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1)
            let bar = UIView(frame: CGRect(x: 0, y: 0, width: 4, height: frame.height))
            bar.backgroundColor = mau
            c.addSubview(bar)

            let lbT = UILabel(frame: CGRect(x: 14, y: 8, width: frame.width - 140, height: 18))
            lbT.text = title
            lbT.font = .systemFont(ofSize: 12.0, weight: .bold)
            lbT.textColor = UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1)
            c.addSubview(lbT)

            if let tag, !tag.isEmpty {
                let lbTag = UILabel(frame: CGRect(x: frame.width - 134, y: 7, width: 122, height: 19))
                lbTag.text = " \(tag) "
                lbTag.font = .systemFont(ofSize: 11.0, weight: .semibold)
                lbTag.textColor = UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1)
                lbTag.backgroundColor = UIColor(red: 0.945, green: 0.961, blue: 0.980, alpha: 1)
                lbTag.textAlignment = .center
                lbTag.layer.cornerRadius = 5
                lbTag.clipsToBounds = true
                c.addSubview(lbTag)
            }

            let pillW: CGFloat = 138
            let pill = UILabel(frame: CGRect(x: 14, y: 34, width: pillW, height: 24))
            pill.text = "\(ok ? "↑" : "↓") \(tb)"
            pill.font = .systemFont(ofSize: 12.0, weight: .heavy)
            pill.textAlignment = .center
            pill.layer.cornerRadius = 6
            pill.clipsToBounds = true
            pill.backgroundColor = ok
                ? UIColor(red: 0.863, green: 0.988, blue: 0.906, alpha: 1)
                : UIColor(red: 0.996, green: 0.886, blue: 0.886, alpha: 1)
            pill.textColor = ok
                ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1)
                : UIColor(red: 0.780, green: 0.141, blue: 0.141, alpha: 1)
            c.addSubview(pill)

            let lbV = UILabel(frame: CGRect(x: pill.frame.maxX + 8, y: 30, width: frame.width - pill.frame.maxX - 22, height: 30))
            lbV.text = val
            lbV.font = .monospacedDigitSystemFont(ofSize: 22.0, weight: .heavy)
            lbV.textColor = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
            lbV.textAlignment = .right
            lbV.adjustsFontSizeToFitWidth = true
            lbV.minimumScaleFactor = 0.75
            c.addSubview(lbV)
            return c
        }

        y += kpiH + 12
        let ssW = (CW - 10) / 2.0
        let ptTargetVal = tk.ptHTDT ?? 0
        khung.addSubview(veTheSoSanh(
            frame: CGRect(x: PAD, y: y, width: ssW, height: ssRowH),
            title: "DOANH THU QĐ",
            tag: nil,
            val: "\(tongHop.doanhThuQD.chuoiSoMotLeVN) tr",
            tb: "TB \(tk.tbDTQD.chuoiSoMotLeVN) tr",
            ok: tongHop.doanhThuQD >= tk.tbDTQD - 0.01
        ))
        khung.addSubview(veTheSoSanh(
            frame: CGRect(x: PAD + ssW + 10, y: y, width: ssW, height: ssRowH),
            title: "% TARGET",
            tag: tk.targetMoiNV > 0.0001 ? "MT \(tk.targetMoiNV.chuoiSoMotLeVN) tr" : nil,
            val: tk.ptHTDT != nil ? String(format: "%.1f%%", ptTargetVal).replacingOccurrences(of: ".", with: ",") : "--",
            tb: tk.targetMoiNV > 0.0001 ? "TB \(String(format: "%.1f%%", tk.tbPTTarget).replacingOccurrences(of: ".", with: ","))" : "TB --",
            ok: ptTargetVal >= tk.tbPTTarget - 0.01
        ))
        khung.addSubview(veTheSoSanh(
            frame: CGRect(x: PAD, y: y + ssRowH + 10, width: ssW, height: ssRowH),
            title: "SỐ LƯỢT BILL",
            tag: nil,
            val: tongHop.soLuongDon.chuoiSoNguyenVN,
            tb: "TB \(tk.tbSoBill.chuoiSoNguyenVN)",
            ok: tongHop.soLuongDon >= tk.tbSoBill - 0.01
        ))
        khung.addSubview(veTheSoSanh(
            frame: CGRect(x: PAD + ssW + 10, y: y + ssRowH + 10, width: ssW, height: ssRowH),
            title: "% TỈ TRỌNG / QĐ",
            tag: nil,
            val: String(format: "%.1f%%", tongHop.phanTramTiTrong).replacingOccurrences(of: ".", with: ","),
            tb: "TB \(String(format: "%.1f%%", tk.tbTiTrong).replacingOccurrences(of: ".", with: ","))",
            ok: tongHop.phanTramTiTrong >= tk.tbTiTrong - 0.01
        ))
        y += ssBlockH

        if coGioCong {
            y += 12
            let khungGC = UIView(frame: CGRect(x: PAD, y: y, width: CW, height: gioCongH))
            khungGC.backgroundColor = UIColor(red: 0.965, green: 0.976, blue: 0.996, alpha: 1)
            khungGC.layer.cornerRadius = 11
            khungGC.layer.borderWidth = 1
            khungGC.layer.borderColor = UIColor(red: 0.85, green: 0.89, blue: 0.94, alpha: 1).cgColor

            let tongGio = tongHop.gioCongTaiST + tongHop.gioCongHoTro
            let lbHGC = UILabel(frame: CGRect(x: 12, y: 6, width: CW - 24, height: 18))
            lbHGC.text = "⏱️ GIỜ CÔNG (LŨY KẾ)   ·   Tổng: \(tongGio.chuoiSoMotLeVN) giờ"
            lbHGC.font = .systemFont(ofSize: 12.5, weight: .heavy)
            lbHGC.textColor = UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1)
            khungGC.addSubview(lbHGC)

            khungGC.addSubview(veTheSoSanh(
                frame: CGRect(x: 10, y: 26, width: CW - 20, height: 62),
                title: "GIỜ CÔNG TẠI ST",
                tag: tongHop.gioCongHoTro > 0.001 ? "Hỗ trợ: +\(tongHop.gioCongHoTro.chuoiSoMotLeVN)h" : nil,
                val: "\(tongHop.gioCongTaiST.chuoiSoMotLeVN) giờ",
                tb: "TB \(tk.tbGioST.chuoiSoMotLeVN)h",
                ok: tongHop.gioCongTaiST >= tk.tbGioST - 0.01
            ))
            khung.addSubview(khungGC)
            y += gioCongH
        }

        // 3. Bảng tiến độ từng môn thi đua cá nhân (Header vàng #FFD914)
        y += 14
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
        let fontHead = UIFont.systemFont(ofSize: 14.0, weight: .heavy)

        let lbH0 = UILabel(frame: CGRect(x: 12, y: 0, width: 38, height: tblHeadH))
        lbH0.text = "STT"; lbH0.font = fontHead; lbH0.textColor = mauChuHead; lbH0.textAlignment = .center
        let lbH1 = UILabel(frame: CGRect(x: 56, y: 0, width: 420, height: tblHeadH))
        lbH1.text = "Môn thi đua cá nhân"; lbH1.font = fontHead; lbH1.textColor = mauChuHead
        let lbH2 = UILabel(frame: CGRect(x: CW - 350, y: 0, width: 196, height: tblHeadH))
        lbH2.text = "Thực hiện / Target NV"; lbH2.font = fontHead; lbH2.textColor = mauChuHead; lbH2.textAlignment = .right
        let lbH3 = UILabel(frame: CGRect(x: CW - 140, y: 0, width: 124, height: tblHeadH))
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
            let progMaxW = CW - 144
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
                        bar.backgroundColor = UIColor(red: 0.733, green: 0.969, blue: 0.816, alpha: 1)
                    } else if pct >= 70.0 {
                        bar.backgroundColor = UIColor(red: 0.992, green: 0.902, blue: 0.541, alpha: 1)
                    } else if pct >= 40.0 {
                        bar.backgroundColor = UIColor(red: 0.749, green: 0.859, blue: 0.996, alpha: 1)
                    } else {
                        bar.backgroundColor = UIColor(red: 0.996, green: 0.792, blue: 0.792, alpha: 1)
                    }
                    vDong.addSubview(bar)
                }

                let lbSTT = UILabel(frame: CGRect(x: 12, y: 0, width: 38, height: rowH))
                lbSTT.text = "\(idx + 1)"
                lbSTT.font = .monospacedDigitSystemFont(ofSize: 14.0, weight: .bold)
                lbSTT.textColor = UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1)
                lbSTT.textAlignment = .center
                vDong.addSubview(lbSTT)

                let lbTen = UILabel(frame: CGRect(x: 56, y: 8, width: CW - 400, height: 22))
                lbTen.text = m.tenNganhHang
                lbTen.font = .systemFont(ofSize: 15.5, weight: .heavy)
                lbTen.textColor = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
                vDong.addSubview(lbTen)

                let lbLoai = UILabel(frame: CGRect(x: 56, y: 31, width: 220, height: 17))
                lbLoai.text = (m.loaiChiTieu == .soLuong) ? "Số lượng (SL)" : "Doanh thu (DT)"
                lbLoai.font = .systemFont(ofSize: 11.5, weight: .semibold)
                lbLoai.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1)
                vDong.addSubview(lbLoai)

                let lbSo = UILabel(frame: CGRect(x: CW - 350, y: 8, width: 196, height: 22))
                lbSo.text = "\(fmtSoGon(m.thucHien)) / \(fmtSoGon(m.targetCaNhan))"
                lbSo.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .heavy)
                lbSo.textColor = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
                lbSo.textAlignment = .right
                vDong.addSubview(lbSo)

                let lbChenh = UILabel(frame: CGRect(x: CW - 350, y: 31, width: 196, height: 17))
                lbChenh.text = diff >= -0.005 ? "Đã đạt target ✓" : "Còn thiếu \(fmtSoGon(abs(diff)))"
                lbChenh.font = .systemFont(ofSize: 11.5, weight: .bold)
                lbChenh.textColor = diff >= -0.005
                    ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1)
                    : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1)
                lbChenh.textAlignment = .right
                vDong.addSubview(lbChenh)

                let pillText = "\(fmtPhanTram(pct))\(ok ? " ✓" : "")"
                let pillW: CGFloat = 112
                let pillH: CGFloat = 28
                let pill = UILabel(frame: CGRect(x: CW - pillW - 14, y: (rowH - pillH) / 2, width: pillW, height: pillH))
                pill.text = pillText
                pill.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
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
        lbFooter.textColor = UIColor(red: 0.059, green: 0.188, blue: 0.451, alpha: 1)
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
