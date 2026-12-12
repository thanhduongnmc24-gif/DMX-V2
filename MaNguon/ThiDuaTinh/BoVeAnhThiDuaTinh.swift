import UIKit
import UniformTypeIdentifiers
import Photos

enum BoVeAnhThiDuaTinh {

    private static let thuTuKenh = ["TGD", "ĐML", "ĐMM", "ĐMS", "ĐMX", "AAR", "Topzone"]

    static func sapXepTenKenh(_ kenhList: [String]) -> [String] {
        kenhList.sorted { a, b in
            let ia = thuTuKenh.firstIndex(of: a) ?? 99
            let ib = thuTuKenh.firstIndex(of: b) ?? 99
            if ia != ib { return ia < ib }
            return a < b
        }
    }

    private static func veChu(
        _ text: String,
        trong rect: CGRect,
        font: UIFont,
        mau: UIColor,
        canLe: NSTextAlignment = .left,
        lineBreak: NSLineBreakMode = .byTruncatingTail
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = canLe
        style.lineBreakMode = lineBreak
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: mau,
            .paragraphStyle: style
        ]
        let size = (text as NSString).boundingRect(
            with: CGSize(width: rect.width, height: rect.height),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs,
            context: nil
        )
        let yCanGiua = rect.minY + max(0, (rect.height - size.height) / 2.0)
        let drawRect = CGRect(x: rect.minX, y: yCanGiua, width: rect.width, height: min(rect.height, size.height + 2))
        (text as NSString).draw(in: drawRect, withAttributes: attrs)
    }

    private static func vePill(
        _ ctx: CGContext,
        text: String,
        rect: CGRect,
        mauNen: UIColor,
        mauChu: UIColor,
        font: UIFont = .systemFont(ofSize: 12, weight: .heavy)
    ) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: rect.height / 2.0)
        ctx.saveGState()
        mauNen.setFill()
        path.fill()
        ctx.restoreGState()
        veChu(text, trong: rect, font: font, mau: mauChu, canLe: .center)
    }

    /// Trả ra 1 hình sắc nét chứa FULL siêu thị của tỉnh theo từng kênh, nổi bật Top 35% & Bot 35%
    static func veAnhSieuThiTheoKenh(
        tinh: String,
        cheDo: CheDoDuLieuVTB,
        thoiGian: String,
        sieuThi: [DongSieuThiTinh],
        coCotDK111: Bool,
        tenKenhLoc: String = ""
    ) -> UIImage {
        let width: CGFloat = 960
        let pad: CGFloat = 24
        let headerH: CGFloat = 112
        let kpiH: CGFloat = 68
        let channelHeaderH: CGFloat = 40
        let tableHeaderH: CGFloat = 34
        let rowH: CGFloat = 38
        let footerH: CGFloat = 36

        let nhomTheoKenh = Dictionary(grouping: sieuThi, by: { $0.kenhXepHang })
        let cacKenh = sapXepTenKenh(Array(nhomTheoKenh.keys))

        var tongChieuCao: CGFloat = headerH + 16 + kpiH + 16
        for kenh in cacKenh {
            let ds = nhomTheoKenh[kenh] ?? []
            tongChieuCao += channelHeaderH + tableHeaderH + CGFloat(ds.count) * rowH + 18
        }
        tongChieuCao += footerH + 16

        let soTop = sieuThi.filter { $0.loaiXepHang == .top }.count
        let soBot = sieuThi.filter { $0.loaiXepHang == .bottom }.count
        let soGiua = sieuThi.count - soTop - soBot

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: tongChieuCao), format: format)

        return renderer.image { context in
            let ctx = context.cgContext

            // Nền tổng thể
            UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: tongChieuCao))

            // Header Xanh ĐMX + Vạch Vàng
            let headerRect = CGRect(x: 0, y: 0, width: width, height: headerH)
            UIColor(red: 0.0, green: 0.25, blue: 0.66, alpha: 1.0).setFill()
            ctx.fill(headerRect)
            UIColor(red: 1.0, green: 0.83, blue: 0.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: headerH - 6, width: width, height: 6))

            let nhanKenh = tenKenhLoc.isEmpty
                ? (cacKenh.count == 1 ? "Kênh \(cacKenh[0])" : "Tất cả kênh")
                : tenKenhLoc
            let tieuDe = "XẾP HẠNG DOANH THU — \(nhanKenh.uppercased()) • \(tinh.uppercased()) (\(cheDo.tenHienThi.uppercased()))"
            veChu(
                tieuDe,
                trong: CGRect(x: pad, y: 18, width: width - pad * 2, height: 36),
                font: .systemFont(ofSize: 22, weight: .heavy),
                mau: UIColor(red: 1.0, green: 0.88, blue: 0.15, alpha: 1.0)
            )
            let phuDe = "Phạm vi: \(tinh)  •  \(nhanKenh)  •  \(sieuThi.count) siêu thị (Top 35% / Bot 35%)  •  Cập nhật: \(thoiGian.isEmpty ? "Mới nhất" : thoiGian)"
            veChu(
                phuDe,
                trong: CGRect(x: pad, y: 58, width: width - pad * 2, height: 28),
                font: .systemFont(ofSize: 14.5, weight: .semibold),
                mau: .white
            )

            // 4 thẻ KPI tổng quan
            var y = headerH + 16
            let cardGap: CGFloat = 14
            let cardW = (width - pad * 2 - cardGap * 3) / 4.0
            let kpis: [(String, String, UIColor, UIColor)] = [
                ("TỔNG SIÊU THỊ", "\(sieuThi.count) ST", UIColor(red: 0.0, green: 0.25, blue: 0.66, alpha: 1), UIColor(red: 0.91, green: 0.95, blue: 1.0, alpha: 1)),
                ("TOP 35%", "\(soTop) ST", UIColor(red: 0.07, green: 0.52, blue: 0.24, alpha: 1), UIColor(red: 0.88, green: 0.97, blue: 0.91, alpha: 1)),
                ("NHÓM GIỮA", "\(soGiua) ST", UIColor(red: 0.30, green: 0.36, blue: 0.45, alpha: 1), UIColor(red: 0.94, green: 0.95, blue: 0.97, alpha: 1)),
                ("BOT 35% (CẢNH BÁO)", "\(soBot) ST", UIColor(red: 0.80, green: 0.13, blue: 0.15, alpha: 1), UIColor(red: 0.99, green: 0.90, blue: 0.90, alpha: 1))
            ]

            for (i, item) in kpis.enumerated() {
                let x = pad + CGFloat(i) * (cardW + cardGap)
                let rect = CGRect(x: x, y: y, width: cardW, height: kpiH)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 12)
                item.3.setFill()
                path.fill()
                item.2.withAlphaComponent(0.35).setStroke()
                path.lineWidth = 1.5
                path.stroke()

                veChu(item.0, trong: CGRect(x: x + 12, y: y + 8, width: cardW - 24, height: 18), font: .systemFont(ofSize: 11.5, weight: .bold), mau: item.2, canLe: .center)
                veChu(item.1, trong: CGRect(x: x + 12, y: y + 28, width: cardW - 24, height: 32), font: .systemFont(ofSize: 22, weight: .heavy), mau: item.2, canLe: .center)
            }

            y += kpiH + 16

            // Từng bảng theo Kênh
            for kenh in cacKenh {
                let ds = (nhomTheoKenh[kenh] ?? []).sorted { a, b in
                    if a.xepHangSo != b.xepHangSo { return a.xepHangSo < b.xepHangSo }
                    return a.dkHTChinh > b.dkHTChinh
                }
                let topKenh = ds.filter { $0.loaiXepHang == .top }.count
                let botKenh = ds.filter { $0.loaiXepHang == .bottom }.count

                let boxH = channelHeaderH + tableHeaderH + CGFloat(ds.count) * rowH
                let boxRect = CGRect(x: pad, y: y, width: width - pad * 2, height: boxH)
                let boxPath = UIBezierPath(roundedRect: boxRect, cornerRadius: 12)
                UIColor.white.setFill()
                boxPath.fill()

                // Header kênh
                ctx.saveGState()
                boxPath.addClip()
                UIColor(red: 0.04, green: 0.31, blue: 0.72, alpha: 1.0).setFill()
                ctx.fill(CGRect(x: pad, y: y, width: width - pad * 2, height: channelHeaderH))

                veChu(
                    "KÊNH \(kenh.uppercased())  —  \(ds.count) SIÊU THỊ",
                    trong: CGRect(x: pad + 14, y: y, width: 420, height: channelHeaderH),
                    font: .systemFont(ofSize: 16, weight: .heavy),
                    mau: UIColor(red: 1.0, green: 0.88, blue: 0.15, alpha: 1.0)
                )
                vePill(
                    ctx,
                    text: "TOP: \(topKenh)",
                    rect: CGRect(x: width - pad - 216, y: y + 8, width: 96, height: 24),
                    mauNen: UIColor(red: 0.12, green: 0.66, blue: 0.32, alpha: 1.0),
                    mauChu: .white,
                    font: .systemFont(ofSize: 12.5, weight: .heavy)
                )
                vePill(
                    ctx,
                    text: "BOT: \(botKenh)",
                    rect: CGRect(x: width - pad - 110, y: y + 8, width: 96, height: 24),
                    mauNen: UIColor(red: 0.86, green: 0.18, blue: 0.20, alpha: 1.0),
                    mauChu: .white,
                    font: .systemFont(ofSize: 12.5, weight: .heavy)
                )

                // Header cột
                let hy = y + channelHeaderH
                UIColor(red: 0.92, green: 0.95, blue: 0.99, alpha: 1.0).setFill()
                ctx.fill(CGRect(x: pad, y: hy, width: width - pad * 2, height: tableHeaderH))

                let colX_XH: CGFloat = pad + 10
                let colW_XH: CGFloat = 76
                let colX_Ten: CGFloat = colX_XH + colW_XH + 6
                let colW_Ten: CGFloat = coCotDK111 ? 350 : 420
                let colX_Boss: CGFloat = colX_Ten + colW_Ten + 8
                let colW_Boss: CGFloat = 158
                let colX_DK1: CGFloat = colX_Boss + colW_Boss + 6
                let colW_DK1: CGFloat = 88
                let colX_DK2: CGFloat = colX_DK1 + colW_DK1 + 4
                let colW_DK2: CGFloat = coCotDK111 ? 84 : 0
                let colX_Badge: CGFloat = width - pad - 102
                let colW_Badge: CGFloat = 90

                let hFont = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
                let hColor = UIColor(red: 0.08, green: 0.20, blue: 0.42, alpha: 1.0)
                veChu("XH", trong: CGRect(x: colX_XH, y: hy, width: colW_XH, height: tableHeaderH), font: hFont, mau: hColor, canLe: .center)
                veChu("TÊN SIÊU THỊ", trong: CGRect(x: colX_Ten, y: hy, width: colW_Ten, height: tableHeaderH), font: hFont, mau: hColor, canLe: .left)
                veChu("BOSS", trong: CGRect(x: colX_Boss, y: hy, width: colW_Boss, height: tableHeaderH), font: hFont, mau: hColor, canLe: .left)
                veChu(coCotDK111 ? "DK T12" : "DK % HT", trong: CGRect(x: colX_DK1, y: hy, width: colW_DK1, height: tableHeaderH), font: hFont, mau: hColor, canLe: .right)
                if coCotDK111 {
                    veChu("DK 111%", trong: CGRect(x: colX_DK2, y: hy, width: colW_DK2, height: tableHeaderH), font: hFont, mau: hColor, canLe: .right)
                }
                veChu("XẾP HẠNG", trong: CGRect(x: colX_Badge, y: hy, width: colW_Badge, height: tableHeaderH), font: hFont, mau: hColor, canLe: .center)

                // Các dòng siêu thị
                for (rIdx, st) in ds.enumerated() {
                    let ry = hy + tableHeaderH + CGFloat(rIdx) * rowH
                    let rowRect = CGRect(x: pad, y: ry, width: width - pad * 2, height: rowH)

                    let mauNenDong: UIColor
                    switch st.loaiXepHang {
                    case .top:
                        mauNenDong = UIColor(red: 0.90, green: 0.98, blue: 0.93, alpha: 1.0)
                    case .bottom:
                        mauNenDong = UIColor(red: 1.0, green: 0.92, blue: 0.92, alpha: 1.0)
                    case .giua:
                        mauNenDong = (rIdx % 2 == 0) ? .white : UIColor(red: 0.975, green: 0.985, blue: 1.0, alpha: 1.0)
                    }
                    mauNenDong.setFill()
                    ctx.fill(rowRect)

                    // Vạch màu bên trái cho Top/Bot
                    if st.loaiXepHang == .top {
                        UIColor(red: 0.09, green: 0.64, blue: 0.29, alpha: 1.0).setFill()
                        ctx.fill(CGRect(x: pad, y: ry, width: 5, height: rowH))
                    } else if st.loaiXepHang == .bottom {
                        UIColor(red: 0.85, green: 0.16, blue: 0.18, alpha: 1.0).setFill()
                        ctx.fill(CGRect(x: pad, y: ry, width: 5, height: rowH))
                    }

                    // Đường kẻ ngang mờ
                    UIColor(red: 0.88, green: 0.91, blue: 0.95, alpha: 1.0).setFill()
                    ctx.fill(CGRect(x: pad, y: ry + rowH - 1, width: width - pad * 2, height: 1))

                    let xhChuoi = st.slSTTrongKenh > 0 ? "\(st.xepHangSo)/\(st.slSTTrongKenh)" : "\(st.xepHangSo)"
                    let mauXH: UIColor = (st.loaiXepHang == .top)
                        ? UIColor(red: 0.06, green: 0.48, blue: 0.22, alpha: 1)
                        : (st.loaiXepHang == .bottom ? UIColor(red: 0.78, green: 0.12, blue: 0.14, alpha: 1) : UIColor(red: 0.18, green: 0.24, blue: 0.34, alpha: 1))

                    veChu(xhChuoi, trong: CGRect(x: colX_XH, y: ry, width: colW_XH, height: rowH), font: .systemFont(ofSize: 13.5, weight: .heavy), mau: mauXH, canLe: .center)
                    veChu(st.tenST, trong: CGRect(x: colX_Ten, y: ry, width: colW_Ten, height: rowH), font: .systemFont(ofSize: 13.5, weight: .semibold), mau: UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1), canLe: .left)
                    let bossNgan = st.boss.replacingOccurrences(of: "BOSS_", with: "")
                    veChu(bossNgan, trong: CGRect(x: colX_Boss, y: ry, width: colW_Boss, height: rowH), font: .systemFont(ofSize: 12.5, weight: .medium), mau: UIColor(red: 0.35, green: 0.42, blue: 0.52, alpha: 1), canLe: .left)
                    veChu(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(st.dkHTChinh), trong: CGRect(x: colX_DK1, y: ry, width: colW_DK1, height: rowH), font: .systemFont(ofSize: 13.5, weight: .heavy), mau: mauXH, canLe: .right)
                    if coCotDK111, let dk2 = st.dkHTPhu {
                        veChu(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(dk2), trong: CGRect(x: colX_DK2, y: ry, width: colW_DK2, height: rowH), font: .systemFont(ofSize: 13.0, weight: .bold), mau: UIColor(red: 0.22, green: 0.28, blue: 0.38, alpha: 1), canLe: .right)
                    }

                    let badgeRect = CGRect(x: colX_Badge + 4, y: ry + 7, width: colW_Badge - 8, height: 24)
                    switch st.loaiXepHang {
                    case .top:
                        vePill(ctx, text: "TOP 35%", rect: badgeRect, mauNen: UIColor(red: 0.10, green: 0.62, blue: 0.29, alpha: 1), mauChu: .white, font: .systemFont(ofSize: 11.5, weight: .heavy))
                    case .bottom:
                        vePill(ctx, text: "BOT 35%", rect: badgeRect, mauNen: UIColor(red: 0.85, green: 0.16, blue: 0.18, alpha: 1), mauChu: .white, font: .systemFont(ofSize: 11.5, weight: .heavy))
                    case .giua:
                        veChu("—", trong: badgeRect, font: .systemFont(ofSize: 13, weight: .medium), mau: UIColor(red: 0.55, green: 0.60, blue: 0.68, alpha: 1), canLe: .center)
                    }
                }
                ctx.restoreGState()

                // Viền khung kênh
                UIColor(red: 0.78, green: 0.84, blue: 0.93, alpha: 1.0).setStroke()
                boxPath.lineWidth = 1.5
                boxPath.stroke()

                y += boxH + 18
            }

            // Footer
            veChu(
                "Xếp hạng doanh thu siêu thị • \(nhanKenh) • \(tinh) • DMX V2",
                trong: CGRect(x: pad, y: tongChieuCao - footerH, width: width - pad * 2, height: 24),
                font: .systemFont(ofSize: 12.5, weight: .semibold),
                mau: UIColor(red: 0.45, green: 0.52, blue: 0.62, alpha: 1.0),
                canLe: .center
            )
        }
    }

    /// Vẽ ảnh báo cáo Sheet VTB (Tổng tỉnh + 3 kênh TGD, ĐMX, ĐMS)
    static func veAnhVTBTinh(
        dongTinh: DongVTBTinh,
        cacKenh: [DongVTBKenh],
        nhanCot: NhanCotVTB,
        cheDo: CheDoDuLieuVTB,
        thoiGian: String,
        coCotQD: Bool = true
    ) -> UIImage {
        let width: CGFloat = 820
        let pad: CGFloat = 24
        let headerH: CGFloat = 104
        let tongCardH: CGFloat = coCotQD ? 176 : 116
        let kenhCardH: CGFloat = coCotQD ? 148 : 108
        let gap: CGFloat = 14
        let tongH = headerH + 18 + tongCardH + 16 + CGFloat(cacKenh.count) * (kenhCardH + gap) + 34

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: tongH), format: format)

        return renderer.image { context in
            let ctx = context.cgContext
            UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: tongH))

            // Header
            UIColor(red: 0.0, green: 0.25, blue: 0.66, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: headerH))
            UIColor(red: 1.0, green: 0.83, blue: 0.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: headerH - 6, width: width, height: 6))

            veChu(
                "DOANH THU VTB — \(dongTinh.tinh.uppercased()) (\(cheDo.tenHienThi.uppercased()))",
                trong: CGRect(x: pad, y: 18, width: width - pad * 2, height: 34),
                font: .systemFont(ofSize: 23, weight: .heavy),
                mau: UIColor(red: 1.0, green: 0.88, blue: 0.15, alpha: 1.0)
            )
            veChu(
                "SL Shop: \(dongTinh.slShop)  •  Cập nhật: \(thoiGian.isEmpty ? "Mới nhất" : thoiGian)",
                trong: CGRect(x: pad, y: 56, width: width - pad * 2, height: 26),
                font: .systemFont(ofSize: 15, weight: .semibold),
                mau: .white
            )

            func veTheChiSo(
                y: CGFloat,
                height: CGFloat,
                tieuDe: String,
                mauHeader: UIColor,
                targetThuc: Double,
                dtThuc: Double,
                dkThuc: Double,
                targetQD: Double,
                dtQD: Double,
                dkQD: Double
            ) {
                let rect = CGRect(x: pad, y: y, width: width - pad * 2, height: height)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 14)
                UIColor.white.setFill()
                path.fill()

                ctx.saveGState()
                path.addClip()
                mauHeader.setFill()
                ctx.fill(CGRect(x: pad, y: y, width: width - pad * 2, height: 38))
                veChu(tieuDe, trong: CGRect(x: pad + 16, y: y, width: width - pad * 2 - 32, height: 38), font: .systemFont(ofSize: 16, weight: .heavy), mau: .white)
                ctx.restoreGState()

                UIColor(red: 0.78, green: 0.84, blue: 0.93, alpha: 1.0).setStroke()
                path.lineWidth = 1.5
                path.stroke()

                let gridY = y + 46
                let cellW = (width - pad * 2 - 32) / 3.0
                let cellH = coCotQD ? (height - 54) / 2.0 : (height - 54)
                var items: [(String, String, UIColor)] = [
                    (nhanCot.targetThuc, BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(targetThuc), UIColor(red: 0.12, green: 0.18, blue: 0.30, alpha: 1)),
                    (nhanCot.dtThuc, BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(dtThuc), UIColor(red: 0.0, green: 0.31, blue: 0.72, alpha: 1)),
                    (nhanCot.dkHTThuc, BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(dkThuc), dkThuc >= 1.0 ? UIColor(red: 0.07, green: 0.56, blue: 0.25, alpha: 1) : UIColor(red: 0.82, green: 0.16, blue: 0.18, alpha: 1))
                ]
                if coCotQD {
                    items.append(contentsOf: [
                        (nhanCot.targetQD, BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(targetQD), UIColor(red: 0.12, green: 0.18, blue: 0.30, alpha: 1)),
                        (nhanCot.dtQD, BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(dtQD), UIColor(red: 0.0, green: 0.31, blue: 0.72, alpha: 1)),
                        (nhanCot.dkHTQD, BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(dkQD), dkQD >= 1.0 ? UIColor(red: 0.07, green: 0.56, blue: 0.25, alpha: 1) : UIColor(red: 0.82, green: 0.16, blue: 0.18, alpha: 1))
                    ])
                }

                for (i, it) in items.enumerated() {
                    let row = i / 3
                    let col = i % 3
                    let cx = pad + 16 + CGFloat(col) * cellW
                    let cy = gridY + CGFloat(row) * cellH
                    veChu(it.0, trong: CGRect(x: cx, y: cy + 4, width: cellW - 8, height: 18), font: .systemFont(ofSize: 12, weight: .semibold), mau: UIColor(red: 0.42, green: 0.48, blue: 0.58, alpha: 1))
                    veChu(it.1, trong: CGRect(x: cx, y: cy + 22, width: cellW - 8, height: 28), font: .systemFont(ofSize: 20, weight: .heavy), mau: it.2)
                }
            }

            var y = headerH + 18
            veTheChiSo(
                y: y,
                height: tongCardH,
                tieuDe: "TỔNG TỈNH \(dongTinh.tinh.uppercased())  •  \(dongTinh.slShop) SHOP",
                mauHeader: UIColor(red: 0.0, green: 0.25, blue: 0.66, alpha: 1.0),
                targetThuc: dongTinh.targetThuc,
                dtThuc: dongTinh.dtThuc,
                dkThuc: dongTinh.dkHTThuc,
                targetQD: dongTinh.targetQD,
                dtQD: dongTinh.dtQD,
                dkQD: dongTinh.dkHTQD
            )
            y += tongCardH + 16

            for k in cacKenh {
                let mauKenh: UIColor
                switch k.kenh.uppercased() {
                case "TGD": mauKenh = UIColor(red: 0.78, green: 0.52, blue: 0.0, alpha: 1.0)
                case "ĐMX", "DMX": mauKenh = UIColor(red: 0.02, green: 0.38, blue: 0.78, alpha: 1.0)
                default: mauKenh = UIColor(red: 0.07, green: 0.52, blue: 0.44, alpha: 1.0)
                }
                veTheChiSo(
                    y: y,
                    height: kenhCardH,
                    tieuDe: "KÊNH \(k.kenh.uppercased()) — \(k.tinh.uppercased())",
                    mauHeader: mauKenh,
                    targetThuc: k.targetThuc,
                    dtThuc: k.dtThuc,
                    dkThuc: k.dkHTThuc,
                    targetQD: k.targetQD,
                    dtQD: k.dtQD,
                    dkQD: k.dkHTQD
                )
                y += kenhCardH + gap
            }
        }
    }

    /// Vẽ ảnh báo cáo Sheet Thi Đua (Xếp hạng nhóm + Cảnh báo + Bảng % HT các môn của tỉnh)
    static func veAnhThiDuaTinh(
        tinh: DongThiDuaTinh,
        nhomXepHang: [DongThiDuaTinh],
        hangTrongNhom: Int,
        cheDo: CheDoDuLieuVTB,
        thoiGian: String
    ) -> UIImage {
        let width: CGFloat = 860
        let pad: CGFloat = 24
        let headerH: CGFloat = 104
        let alertH: CGFloat = 92
        let monKeo = tinh.cacMon.filter { $0.phanTram >= 0.70 && $0.phanTram < 1.0 }.sorted { $0.phanTram > $1.phanTram }
        let mon0 = tinh.cacMon.filter { $0.phanTram <= 0.00001 }
        let monDuoi50 = tinh.cacMon.filter { $0.phanTram > 0.00001 && $0.phanTram < 0.50 }.sorted { $0.phanTram < $1.phanTram }
        let warnBoxH: CGFloat = 112
        let rowH: CGFloat = 34
        let tableH = 38 + CGFloat(tinh.cacMon.count) * rowH
        let tongH = headerH + 16 + alertH + 14 + warnBoxH + 16 + tableH + 34

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: tongH), format: format)

        return renderer.image { context in
            let ctx = context.cgContext
            UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: tongH))

            // Header
            UIColor(red: 0.0, green: 0.25, blue: 0.66, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: headerH))
            UIColor(red: 1.0, green: 0.83, blue: 0.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: headerH - 6, width: width, height: 6))

            veChu(
                "THI ĐUA NGÀNH HÀNG — \(tinh.tinh.uppercased()) (\(cheDo.tenHienThi.uppercased()))",
                trong: CGRect(x: pad, y: 18, width: width - pad * 2, height: 34),
                font: .systemFont(ofSize: 23, weight: .heavy),
                mau: UIColor(red: 1.0, green: 0.88, blue: 0.15, alpha: 1.0)
            )
            veChu(
                "\(tinh.tenNhom)  •  Đạt: \(tinh.nhDatText) môn  •  Cập nhật: \(thoiGian.isEmpty ? "Mới nhất" : thoiGian)",
                trong: CGRect(x: pad, y: 56, width: width - pad * 2, height: 26),
                font: .systemFont(ofSize: 15, weight: .semibold),
                mau: .white
            )

            // Banner cảnh báo xếp hạng trong nhóm
            var y = headerH + 16
            let tongNhom = max(1, nhomXepHang.count)
            let mauBanner: UIColor = (hangTrongNhom == 1)
                ? UIColor(red: 0.08, green: 0.56, blue: 0.27, alpha: 1)
                : (hangTrongNhom == tongNhom ? UIColor(red: 0.82, green: 0.15, blue: 0.17, alpha: 1) : UIColor(red: 0.85, green: 0.48, blue: 0.04, alpha: 1))

            let bannerRect = CGRect(x: pad, y: y, width: width - pad * 2, height: alertH)
            let bannerPath = UIBezierPath(roundedRect: bannerRect, cornerRadius: 14)
            mauBanner.withAlphaComponent(0.12).setFill()
            bannerPath.fill()
            mauBanner.setStroke()
            bannerPath.lineWidth = 2.0
            bannerPath.stroke()

            veChu(
                "CẢNH BÁO XẾP HẠNG \(tinh.tenNhom): \(tinh.tinh.uppercased()) ĐANG HẠNG \(hangTrongNhom)/\(tongNhom) TỈNH (\(tinh.nhDatText))",
                trong: CGRect(x: pad + 16, y: y + 12, width: width - pad * 2 - 32, height: 28),
                font: .systemFont(ofSize: 16.5, weight: .heavy),
                mau: mauBanner
            )
            let dongSoSanh = nhomXepHang.enumerated().map { idx, item in
                "#\(idx + 1) \(item.tinh) (\(item.nhDatText))"
            }.joined(separator: "   |   ")
            veChu(
                dongSoSanh,
                trong: CGRect(x: pad + 16, y: y + 46, width: width - pad * 2 - 32, height: 32),
                font: .systemFont(ofSize: 14, weight: .bold),
                mau: UIColor(red: 0.15, green: 0.20, blue: 0.30, alpha: 1)
            )

            // 2 hộp cảnh báo: Cần kéo (>=70%) & Dưới 50% / 0%
            y += alertH + 14
            let halfW = (width - pad * 2 - 14) / 2.0
            let leftRect = CGRect(x: pad, y: y, width: halfW, height: warnBoxH)
            let leftPath = UIBezierPath(roundedRect: leftRect, cornerRadius: 12)
            UIColor(red: 1.0, green: 0.96, blue: 0.86, alpha: 1).setFill()
            leftPath.fill()
            UIColor(red: 0.86, green: 0.56, blue: 0.04, alpha: 0.6).setStroke()
            leftPath.lineWidth = 1.5
            leftPath.stroke()

            veChu("TẬP TRUNG KÉO MÔN (70% - <100%): \(monKeo.count) MÔN", trong: CGRect(x: pad + 12, y: y + 8, width: halfW - 24, height: 22), font: .systemFont(ofSize: 12.5, weight: .heavy), mau: UIColor(red: 0.68, green: 0.40, blue: 0.0, alpha: 1))
            let txtKeo = monKeo.isEmpty ? "Không có môn nào trong khoảng 70%-99%" : monKeo.map { "\($0.tenMon) (\(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So($0.phanTram)))" }.joined(separator: ", ")
            veChu(txtKeo, trong: CGRect(x: pad + 12, y: y + 32, width: halfW - 24, height: warnBoxH - 40), font: .systemFont(ofSize: 12, weight: .semibold), mau: UIColor(red: 0.22, green: 0.18, blue: 0.10, alpha: 1), lineBreak: .byWordWrapping)

            let rightRect = CGRect(x: pad + halfW + 14, y: y, width: halfW, height: warnBoxH)
            let rightPath = UIBezierPath(roundedRect: rightRect, cornerRadius: 12)
            UIColor(red: 1.0, green: 0.92, blue: 0.92, alpha: 1).setFill()
            rightPath.fill()
            UIColor(red: 0.84, green: 0.16, blue: 0.18, alpha: 0.6).setStroke()
            rightPath.lineWidth = 1.5
            rightPath.stroke()

            veChu("CẢNH BÁO 0% (\(mon0.count)) & DƯỚI 50% (\(monDuoi50.count))", trong: CGRect(x: rightRect.minX + 12, y: y + 8, width: halfW - 24, height: 22), font: .systemFont(ofSize: 12.5, weight: .heavy), mau: UIColor(red: 0.78, green: 0.12, blue: 0.14, alpha: 1))
            let ds0 = mon0.map { "\($0.tenMon) (0%)" }
            let ds50 = monDuoi50.map { "\($0.tenMon) (\(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So($0.phanTram)))" }
            let txtYeu = (ds0 + ds50).isEmpty ? "Không có môn dưới 50%" : (ds0 + ds50).joined(separator: ", ")
            veChu(txtYeu, trong: CGRect(x: rightRect.minX + 12, y: y + 32, width: halfW - 24, height: warnBoxH - 40), font: .systemFont(ofSize: 12, weight: .semibold), mau: UIColor(red: 0.35, green: 0.08, blue: 0.10, alpha: 1), lineBreak: .byWordWrapping)

            // Bảng % HT các môn của tỉnh
            y += warnBoxH + 16
            let boxRect = CGRect(x: pad, y: y, width: width - pad * 2, height: tableH)
            let boxPath = UIBezierPath(roundedRect: boxRect, cornerRadius: 12)
            UIColor.white.setFill()
            boxPath.fill()

            ctx.saveGState()
            boxPath.addClip()
            UIColor(red: 0.04, green: 0.31, blue: 0.72, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: pad, y: y, width: width - pad * 2, height: 38))
            veChu("MÔN THI ĐUA (\(tinh.tinh.uppercased()))", trong: CGRect(x: pad + 14, y: y, width: 260, height: 38), font: .systemFont(ofSize: 13.5, weight: .heavy), mau: .white)
            veChu("TIẾN ĐỘ", trong: CGRect(x: pad + 290, y: y, width: 250, height: 38), font: .systemFont(ofSize: 13.5, weight: .heavy), mau: .white)
            veChu("% HT", trong: CGRect(x: pad + 550, y: y, width: 90, height: 38), font: .systemFont(ofSize: 13.5, weight: .heavy), mau: .white, canLe: .right)
            veChu("CẢNH BÁO", trong: CGRect(x: width - pad - 156, y: y, width: 144, height: 38), font: .systemFont(ofSize: 13.5, weight: .heavy), mau: .white, canLe: .center)

            let dsMon = tinh.cacMon.sorted { $0.phanTram > $1.phanTram }
            for (i, mon) in dsMon.enumerated() {
                let ry = y + 38 + CGFloat(i) * rowH
                let pct = mon.phanTram

                let bg: UIColor
                let barColor: UIColor
                let nhanBadge: String
                if pct >= 1.0 {
                    bg = UIColor(red: 0.90, green: 0.98, blue: 0.93, alpha: 1)
                    barColor = UIColor(red: 0.10, green: 0.62, blue: 0.29, alpha: 1)
                    nhanBadge = "ĐẠT"
                } else if pct >= 0.70 {
                    bg = UIColor(red: 1.0, green: 0.97, blue: 0.88, alpha: 1)
                    barColor = UIColor(red: 0.86, green: 0.54, blue: 0.04, alpha: 1)
                    nhanBadge = "KÉO MÔN ≥70%"
                } else if pct <= 0.00001 {
                    bg = UIColor(red: 1.0, green: 0.88, blue: 0.88, alpha: 1)
                    barColor = UIColor(red: 0.78, green: 0.08, blue: 0.12, alpha: 1)
                    nhanBadge = "0% NGUY HIỂM"
                } else if pct < 0.50 {
                    bg = UIColor(red: 1.0, green: 0.93, blue: 0.93, alpha: 1)
                    barColor = UIColor(red: 0.86, green: 0.22, blue: 0.20, alpha: 1)
                    nhanBadge = "DƯỚI 50%"
                } else {
                    bg = (i % 2 == 0) ? .white : UIColor(red: 0.975, green: 0.985, blue: 1.0, alpha: 1)
                    barColor = UIColor(red: 0.20, green: 0.45, blue: 0.82, alpha: 1)
                    nhanBadge = "50% - 69%"
                }

                bg.setFill()
                ctx.fill(CGRect(x: pad, y: ry, width: width - pad * 2, height: rowH))
                UIColor(red: 0.88, green: 0.91, blue: 0.95, alpha: 1).setFill()
                ctx.fill(CGRect(x: pad, y: ry + rowH - 1, width: width - pad * 2, height: 1))

                veChu(mon.tenMon, trong: CGRect(x: pad + 14, y: ry, width: 266, height: rowH), font: .systemFont(ofSize: 13.5, weight: .bold), mau: UIColor(red: 0.10, green: 0.14, blue: 0.22, alpha: 1))

                // Thanh tiến độ
                let trackRect = CGRect(x: pad + 290, y: ry + 11, width: 245, height: 12)
                UIColor(red: 0.88, green: 0.91, blue: 0.95, alpha: 1).setFill()
                UIBezierPath(roundedRect: trackRect, cornerRadius: 6).fill()
                let fillRatio = min(1.0, max(0.0, pct))
                if fillRatio > 0 {
                    barColor.setFill()
                    UIBezierPath(roundedRect: CGRect(x: trackRect.minX, y: trackRect.minY, width: trackRect.width * CGFloat(fillRatio), height: trackRect.height), cornerRadius: 6).fill()
                }

                veChu(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(pct), trong: CGRect(x: pad + 550, y: ry, width: 90, height: rowH), font: .systemFont(ofSize: 13.5, weight: .heavy), mau: barColor, canLe: .right)
                vePill(ctx, text: nhanBadge, rect: CGRect(x: width - pad - 152, y: ry + 6, width: 138, height: 22), mauNen: barColor, mauChu: .white, font: .systemFont(ofSize: 11, weight: .heavy))
            }
            ctx.restoreGState()

            UIColor(red: 0.78, green: 0.84, blue: 0.93, alpha: 1.0).setStroke()
            boxPath.lineWidth = 1.5
            boxPath.stroke()
        }
    }

    /// Vẽ ảnh bảng Xếp hạng 7 Tỉnh (Màu sắc chuẩn bảng Siêu thị: Top xanh lá + vạch trái, Giữa trắng, Cuối đỏ nhạt + vạch trái, không ghi chữ Top/Bottom)
    static func veAnhXepHang7Tinh(
        dsTinh: [DongVTBTinh],
        tinhDangChon: String,
        nhanCot: NhanCotVTB,
        cheDo: CheDoDuLieuVTB,
        thoiGian: String,
        xepTheoQD: Bool,
        coCotQD: Bool = true
    ) -> UIImage {
        let width: CGFloat = 780
        let pad: CGFloat = 24
        let headerH: CGFloat = 56
        let colHeaderH: CGFloat = 38
        let rowH: CGFloat = 54
        let footerH: CGFloat = 34
        let boxH = headerH + colHeaderH + CGFloat(dsTinh.count) * rowH
        let tongH = pad + boxH + footerH + 10

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: tongH), format: format)

        let soTop = max(1, Int((Double(dsTinh.count) * 0.35).rounded(.down))) // 7 tỉnh -> 2 tỉnh đầu
        let soBot = max(1, Int((Double(dsTinh.count) * 0.35).rounded(.down))) // 7 tỉnh -> 2 tỉnh cuối

        return renderer.image { context in
            let ctx = context.cgContext
            UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: tongH))

            let y = pad
            let boxRect = CGRect(x: pad, y: y, width: width - pad * 2, height: boxH)
            let boxPath = UIBezierPath(roundedRect: boxRect, cornerRadius: 16)
            UIColor.white.setFill()
            boxPath.fill()

            ctx.saveGState()
            boxPath.addClip()

            // Header Xanh ĐMX + Chữ Vàng
            UIColor(red: 0.04, green: 0.34, blue: 0.80, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: pad, y: y, width: width - pad * 2, height: headerH))

            veChu(
                "XẾP HẠNG \(dsTinh.count) TỈNH VTB — \(cheDo.tenHienThi.uppercased())",
                trong: CGRect(x: pad + 18, y: y, width: 460, height: headerH),
                font: .systemFont(ofSize: 19, weight: .heavy),
                mau: UIColor(red: 1.0, green: 0.86, blue: 0.15, alpha: 1.0),
                canLe: .left
            )
            let tieuChi = (coCotQD && xepTheoQD) ? "% HT QĐ" : "% HT Thực"
            veChu(
                thoiGian.isEmpty ? "Xếp theo \(tieuChi)" : thoiGian,
                trong: CGRect(x: width - pad - 240, y: y, width: 222, height: headerH),
                font: .systemFont(ofSize: 14, weight: .bold),
                mau: .white,
                canLe: .right
            )

            // Subheader xám nhạt
            let hy = y + headerH
            UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: pad, y: hy, width: width - pad * 2, height: colHeaderH))

            let colX_Hang: CGFloat = pad + 16
            let colW_Hang: CGFloat = 76
            let colX_Tinh: CGFloat = colX_Hang + colW_Hang + 10
            let colW_Tinh: CGFloat = coCotQD ? 310 : 440
            let colX_Thuc: CGFloat = colX_Tinh + colW_Tinh + 10
            let colW_Thuc: CGFloat = coCotQD ? 140 : 160
            let colX_QD: CGFloat = colX_Thuc + colW_Thuc + 10
            let colW_QD: CGFloat = 140

            let hFont = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
            let hColor = UIColor(red: 0.34, green: 0.40, blue: 0.50, alpha: 1.0)
            veChu("HẠNG", trong: CGRect(x: colX_Hang, y: hy, width: colW_Hang, height: colHeaderH), font: hFont, mau: hColor, canLe: .center)
            veChu("TỈNH / TP", trong: CGRect(x: colX_Tinh, y: hy, width: colW_Tinh, height: colHeaderH), font: hFont, mau: hColor, canLe: .left)
            veChu("% HT THỰC", trong: CGRect(x: colX_Thuc, y: hy, width: colW_Thuc, height: colHeaderH), font: hFont, mau: hColor, canLe: .right)
            if coCotQD {
                veChu("% HT QĐ", trong: CGRect(x: colX_QD, y: hy, width: colW_QD, height: colHeaderH), font: hFont, mau: hColor, canLe: .right)
            }

            let xanhChu = UIColor(red: 0.08, green: 0.53, blue: 0.24, alpha: 1.0)
            let xanhNen = UIColor(red: 0.91, green: 0.98, blue: 0.93, alpha: 1.0)
            let doChu = UIColor(red: 0.78, green: 0.14, blue: 0.16, alpha: 1.0)
            let doNen = UIColor(red: 1.0, green: 0.93, blue: 0.93, alpha: 1.0)
            let chuThuong = UIColor(red: 0.12, green: 0.16, blue: 0.24, alpha: 1.0)

            for (i, d) in dsTinh.enumerated() {
                let ry = hy + colHeaderH + CGFloat(i) * rowH
                let laTop = (i < soTop)
                let laBot = (i >= dsTinh.count - soBot) && !laTop
                let laChon = BoPhanTichExcelThiDuaTinh.khopTinh(d.tinh, tuKhoa: tinhDangChon)

                let bg: UIColor
                let mauNhan: UIColor
                if laTop {
                    bg = xanhNen
                    mauNhan = xanhChu
                } else if laBot {
                    bg = doNen
                    mauNhan = doChu
                } else {
                    bg = (i % 2 == 0) ? .white : UIColor(red: 0.98, green: 0.985, blue: 0.995, alpha: 1.0)
                    mauNhan = chuThuong
                }
                bg.setFill()
                ctx.fill(CGRect(x: pad, y: ry, width: width - pad * 2, height: rowH))

                // Vạch màu bên trái 6pt cho nhóm đầu (xanh lá) và nhóm cuối (đỏ)
                if laTop || laBot {
                    mauNhan.setFill()
                    ctx.fill(CGRect(x: pad, y: ry, width: 6, height: rowH))
                }

                // Đường kẻ ngang mờ
                UIColor(red: 0.89, green: 0.91, blue: 0.95, alpha: 1.0).setFill()
                ctx.fill(CGRect(x: pad, y: ry + rowH - 1, width: width - pad * 2, height: 1))

                veChu("\(i + 1)/\(dsTinh.count)", trong: CGRect(x: colX_Hang, y: ry, width: colW_Hang, height: rowH), font: .systemFont(ofSize: 16, weight: .heavy), mau: mauNhan, canLe: .center)
                veChu(laChon ? "\(d.tinh) ★" : d.tinh, trong: CGRect(x: colX_Tinh, y: ry, width: colW_Tinh, height: rowH), font: .systemFont(ofSize: 16.5, weight: laChon ? .heavy : .bold), mau: chuThuong, canLe: .left)
                veChu(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc), trong: CGRect(x: colX_Thuc, y: ry, width: colW_Thuc, height: rowH), font: .systemFont(ofSize: 17, weight: .heavy), mau: mauNhan, canLe: .right)
                if coCotQD {
                    veChu(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD), trong: CGRect(x: colX_QD, y: ry, width: colW_QD, height: rowH), font: .systemFont(ofSize: 17, weight: .heavy), mau: mauNhan, canLe: .right)
                }
            }
            ctx.restoreGState()

            UIColor(red: 0.82, green: 0.86, blue: 0.92, alpha: 1.0).setStroke()
            boxPath.lineWidth = 1.5
            boxPath.stroke()

            veChu(
                "Xếp hạng % hoàn thành \(dsTinh.count) Tỉnh VTB • DMX V2",
                trong: CGRect(x: pad, y: tongH - footerH + 4, width: width - pad * 2, height: 22),
                font: .systemFont(ofSize: 12, weight: .semibold),
                mau: UIColor(red: 0.45, green: 0.52, blue: 0.62, alpha: 1.0),
                canLe: .center
            )
        }
    }

    /// Sắp xếp siêu thị theo 3 nhóm kênh chuẩn: TGD (xám) -> ĐML/ĐMM (xanh dương) -> ĐMS (xanh lá)
    static func nhomKenhBangXH(_ kenh: String) -> Int {
        let k = kenh.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if k == "TGD" { return 0 }
        if k == "ĐMS" || k == "DMS" { return 2 }
        return 1 // ĐML, ĐMM, ĐMX
    }

    static func veAnhBangXHSieuThiTinh(
        tinh: String,
        cot3Header: String,
        cot4Header: String,
        cacDong: [(maKho: String, tenST: String, kenh: String, cot3: String, cot4: String, cot3Bang0: Bool, cot4Bang0: Bool, cot4Bang1: Bool)],
        tenKenhLoc: String = "",
        cheDo: CheDoDuLieuVTB? = nil,
        thoiGian: String = ""
    ) -> UIImage {
        let width: CGFloat = 920
        let pad: CGFloat = 24
        let headerH: CGFloat = 108
        let cardHeaderH: CGFloat = 46
        let colHeaderH: CGFloat = 34
        let rowH: CGFloat = 44
        let footerH: CGFloat = 34

        let nhomTheoKenh = Dictionary(grouping: cacDong, by: { $0.kenh.isEmpty ? "KHÁC" : $0.kenh })
        let cacKenh = sapXepTenKenh(Array(nhomTheoKenh.keys))
        let nhanKenh = tenKenhLoc.isEmpty
            ? (cacKenh.count == 1 ? "Kênh \(cacKenh[0])" : "Tất cả kênh")
            : tenKenhLoc

        var tongH: CGFloat = headerH + 18
        for kenh in cacKenh {
            let ds = nhomTheoKenh[kenh] ?? []
            tongH += cardHeaderH + colHeaderH + CGFloat(ds.count) * rowH + 18
        }
        tongH += footerH + 8

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: tongH), format: format)

        let xanhChu = UIColor(red: 0.08, green: 0.53, blue: 0.24, alpha: 1.0)
        let xanhNen = UIColor(red: 0.91, green: 0.98, blue: 0.93, alpha: 1.0)
        let doChu = UIColor(red: 0.78, green: 0.14, blue: 0.16, alpha: 1.0)
        let doNen = UIColor(red: 1.0, green: 0.93, blue: 0.93, alpha: 1.0)
        let chuThuong = UIColor(red: 0.10, green: 0.14, blue: 0.22, alpha: 1.0)

        return renderer.image { context in
            let ctx = context.cgContext
            UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: tongH))

            // Header Xanh ĐMX + Vạch Vàng đồng bộ
            UIColor(red: 0.0, green: 0.25, blue: 0.66, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: headerH))
            UIColor(red: 1.0, green: 0.83, blue: 0.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: headerH - 6, width: width, height: 6))

            let cheDoText = cheDo.map { " (\($0.tenHienThi.uppercased()))" } ?? ""
            let tieuDe = "XẾP HẠNG THI ĐUA — \(nhanKenh.uppercased()) • \(tinh.uppercased())\(cheDoText)"
            veChu(
                tieuDe,
                trong: CGRect(x: pad, y: 16, width: width - pad * 2, height: 36),
                font: .systemFont(ofSize: 21.5, weight: .heavy),
                mau: UIColor(red: 1.0, green: 0.88, blue: 0.15, alpha: 1.0)
            )
            let capNhatText = thoiGian.isEmpty ? "" : "  •  Cập nhật: \(thoiGian)"
            let phuDe = "Phạm vi: \(tinh)  •  \(nhanKenh)  •  \(cacDong.count) siêu thị\(capNhatText)"
            veChu(
                phuDe,
                trong: CGRect(x: pad, y: 56, width: width - pad * 2, height: 28),
                font: .systemFont(ofSize: 14.5, weight: .semibold),
                mau: .white
            )

            var y: CGFloat = headerH + 18
            let innerW = width - pad * 2

            for kenh in cacKenh {
                let ds = nhomTheoKenh[kenh] ?? []
                let boxH = cardHeaderH + colHeaderH + CGFloat(ds.count) * rowH
                let boxRect = CGRect(x: pad, y: y, width: innerW, height: boxH)
                let boxPath = UIBezierPath(roundedRect: boxRect, cornerRadius: 16)
                UIColor.white.setFill()
                boxPath.fill()

                ctx.saveGState()
                boxPath.addClip()

                // Header xanh ĐMX + chữ vàng
                UIColor(red: 0.04, green: 0.34, blue: 0.80, alpha: 1.0).setFill()
                ctx.fill(CGRect(x: pad, y: y, width: innerW, height: cardHeaderH))

                veChu(
                    "KÊNH \(kenh.uppercased()) — \(ds.count) ST",
                    trong: CGRect(x: pad + 16, y: y, width: 420, height: cardHeaderH),
                    font: .systemFont(ofSize: 17.5, weight: .heavy),
                    mau: UIColor(red: 1.0, green: 0.86, blue: 0.15, alpha: 1.0),
                    canLe: .left
                )
                veChu(
                    tinh,
                    trong: CGRect(x: width - pad - 240, y: y, width: 224, height: cardHeaderH),
                    font: .systemFont(ofSize: 14, weight: .bold),
                    mau: .white,
                    canLe: .right
                )

                // Subheader cột nền xám nhạt
                let hy = y + cardHeaderH
                UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1.0).setFill()
                ctx.fill(CGRect(x: pad, y: hy, width: innerW, height: colHeaderH))

                let colX1: CGFloat = pad + 14
                let colW1: CGFloat = 86
                let colX2: CGFloat = colX1 + colW1 + 10
                let colW2: CGFloat = innerW - 86 - 110 - 110 - 44
                let colX3: CGFloat = colX2 + colW2 + 8
                let colW3: CGFloat = 104
                let colX4: CGFloat = colX3 + colW3 + 6
                let colW4: CGFloat = 104

                let hFont = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
                let hColor = UIColor(red: 0.34, green: 0.40, blue: 0.50, alpha: 1.0)
                veChu("MÃ KHO", trong: CGRect(x: colX1, y: hy, width: colW1, height: colHeaderH), font: hFont, mau: hColor, canLe: .center)
                veChu("TÊN SIÊU THỊ", trong: CGRect(x: colX2, y: hy, width: colW2, height: colHeaderH), font: hFont, mau: hColor, canLe: .left)
                veChu(cot3Header.replacingOccurrences(of: "\n", with: " ").uppercased(), trong: CGRect(x: colX3, y: hy, width: colW3, height: colHeaderH), font: hFont, mau: hColor, canLe: .center)
                veChu(cot4Header.replacingOccurrences(of: "\n", with: " ").uppercased(), trong: CGRect(x: colX4, y: hy, width: colW4, height: colHeaderH), font: hFont, mau: hColor, canLe: .center)

                let soTop = max(1, Int((Double(ds.count) * 0.35).rounded(.down)))
                let soBot = max(1, Int((Double(ds.count) * 0.35).rounded(.down)))

                for (rIdx, d) in ds.enumerated() {
                    let ry = hy + colHeaderH + CGFloat(rIdx) * rowH
                    let laBot = d.cot4Bang0 || (ds.count >= 2 && rIdx >= ds.count - soBot)
                    let laTop = !laBot && (rIdx < soTop)

                    let bg: UIColor
                    let mauNhan: UIColor
                    if laTop {
                        bg = xanhNen
                        mauNhan = xanhChu
                    } else if laBot {
                        bg = doNen
                        mauNhan = doChu
                    } else {
                        bg = (rIdx % 2 == 0) ? .white : UIColor(red: 0.98, green: 0.985, blue: 0.995, alpha: 1.0)
                        mauNhan = chuThuong
                    }

                    bg.setFill()
                    ctx.fill(CGRect(x: pad, y: ry, width: innerW, height: rowH))

                    if laTop || laBot {
                        mauNhan.setFill()
                        ctx.fill(CGRect(x: pad, y: ry, width: 6, height: rowH))
                    }

                    UIColor(red: 0.89, green: 0.91, blue: 0.95, alpha: 1.0).setFill()
                    ctx.fill(CGRect(x: pad, y: ry + rowH - 1, width: innerW, height: 1))

                    veChu(d.maKho, trong: CGRect(x: colX1, y: ry, width: colW1, height: rowH), font: .systemFont(ofSize: 14.5, weight: .heavy), mau: mauNhan, canLe: .center)
                    veChu(d.tenST, trong: CGRect(x: colX2, y: ry, width: colW2, height: rowH), font: .systemFont(ofSize: 15, weight: .bold), mau: chuThuong, canLe: .left)
                    veChu(d.cot3, trong: CGRect(x: colX3, y: ry, width: colW3, height: rowH), font: .systemFont(ofSize: 15.5, weight: .heavy), mau: d.cot3Bang0 ? doChu : mauNhan, canLe: .center)
                    veChu(d.cot4, trong: CGRect(x: colX4, y: ry, width: colW4, height: rowH), font: .systemFont(ofSize: 16, weight: .heavy), mau: mauNhan, canLe: .center)
                }

                ctx.restoreGState()
                UIColor(red: 0.82, green: 0.86, blue: 0.92, alpha: 1.0).setStroke()
                boxPath.lineWidth = 1.5
                boxPath.stroke()

                y += boxH + 18
            }

            veChu(
                "Bảng xếp hạng thi đua siêu thị • \(nhanKenh) • \(tinh) • DMX V2",
                trong: CGRect(x: pad, y: tongH - footerH + 4, width: innerW, height: 22),
                font: .systemFont(ofSize: 12, weight: .semibold),
                mau: UIColor(red: 0.45, green: 0.52, blue: 0.62, alpha: 1.0),
                canLe: .center
            )
        }
    }

    /// Vẽ ảnh báo cáo Xếp hạng Top/Bottom theo từng kênh của 1 Môn thi đua (sheet DATA THIDUA)
    static func veAnhLocMonThiDua(
        tenMon: String,
        phamVi: String,
        cheDo: CheDoDuLieuVTB,
        thoiGian: String,
        tieuDeLoc: String,
        cacNhomKenh: [(kenh: String, tongST: Int, soTop: Int, soBot: Int, dsHienThi: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)])]
    ) -> UIImage {
        let width: CGFloat = 1080
        let pad: CGFloat = 24
        let headerH: CGFloat = 108
        let channelHeaderH: CGFloat = 44
        let tableHeaderH: CGFloat = 34
        let rowH: CGFloat = 46

        var tongChieuCao: CGFloat = pad + headerH + 16
        for nhom in cacNhomKenh where !nhom.dsHienThi.isEmpty {
            tongChieuCao += channelHeaderH + tableHeaderH + CGFloat(nhom.dsHienThi.count) * rowH + 18
        }
        tongChieuCao += 24

        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 2.0
        fmt.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: tongChieuCao), format: fmt)

        return renderer.image { ctxObj in
            let ctx = ctxObj.cgContext
            UIColor(red: 0.96, green: 0.97, blue: 0.99, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: tongChieuCao))

            // Header banner
            let headerRect = CGRect(x: pad, y: pad, width: width - pad * 2, height: headerH)
            let headerPath = UIBezierPath(roundedRect: headerRect, cornerRadius: 16)
            BangMauBCTD.xanhChuDao.setFill()
            headerPath.fill()

            veChu(
                "🎯 XẾP HẠNG \(tieuDeLoc) MÔN: \(tenMon.uppercased())",
                trong: CGRect(x: pad + 18, y: pad + 14, width: width - pad * 2 - 36, height: 42),
                font: .systemFont(ofSize: 23, weight: .heavy),
                mau: BangMauBCTD.vangSang,
                canLe: .left
            )

            let tongAll = cacNhomKenh.reduce(0) { $0 + $1.tongST }
            let tongTop = cacNhomKenh.reduce(0) { $0 + $1.soTop }
            let tongBot = cacNhomKenh.reduce(0) { $0 + $1.soBot }
            let subText = "\(phamVi) • \(cheDo.tenHienThi) • Tổng \(tongAll) ST (Top \(tongTop) • Bot \(tongBot)) • \(thoiGian.isEmpty ? "Mới nhất" : thoiGian)"
            veChu(
                subText,
                trong: CGRect(x: pad + 18, y: pad + 60, width: width - pad * 2 - 36, height: 32),
                font: .systemFont(ofSize: 15, weight: .semibold),
                mau: .white,
                canLe: .left
            )

            var y: CGFloat = pad + headerH + 16
            let colW_XH: CGFloat = 68
            let colW_Badge: CGFloat = 110
            let colW_HT: CGFloat = 115
            let colW_Boss: CGFloat = 220
            let colW_Ten: CGFloat = (width - pad * 2) - colW_XH - colW_Boss - colW_HT - colW_Badge

            let colX_XH = pad
            let colX_Ten = colX_XH + colW_XH
            let colX_Boss = colX_Ten + colW_Ten
            let colX_HT = colX_Boss + colW_Boss
            let colX_Badge = colX_HT + colW_HT

            for nhom in cacNhomKenh where !nhom.dsHienThi.isEmpty {
                let boxH = channelHeaderH + tableHeaderH + CGFloat(nhom.dsHienThi.count) * rowH
                let boxRect = CGRect(x: pad, y: y, width: width - pad * 2, height: boxH)
                let boxPath = UIBezierPath(roundedRect: boxRect, cornerRadius: 12)
                UIColor.white.setFill()
                boxPath.fill()

                ctx.saveGState()
                boxPath.addClip()

                // Channel bar
                BangMauBCTD.xanhChuDaoDam.setFill()
                ctx.fill(CGRect(x: pad, y: y, width: width - pad * 2, height: channelHeaderH))
                veChu(
                    "🏷️ KÊNH \(nhom.kenh.uppercased()) — \(nhom.dsHienThi.count)/\(nhom.tongST) ST (Top \(nhom.soTop) • Bot \(nhom.soBot))",
                    trong: CGRect(x: pad + 14, y: y + 9, width: width - pad * 2 - 28, height: 26),
                    font: .systemFont(ofSize: 16.5, weight: .heavy),
                    mau: BangMauBCTD.vangSang,
                    canLe: .left
                )

                // Table header
                let hy = y + channelHeaderH
                UIColor(red: 0.92, green: 0.94, blue: 0.98, alpha: 1.0).setFill()
                ctx.fill(CGRect(x: pad, y: hy, width: width - pad * 2, height: tableHeaderH))
                let hFont = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
                let hColor = BangMauBCTD.xanhChuDaoDam
                veChu("XH", trong: CGRect(x: colX_XH, y: hy + 8, width: colW_XH, height: 20), font: hFont, mau: hColor, canLe: .center)
                veChu("TÊN SIÊU THỊ", trong: CGRect(x: colX_Ten + 8, y: hy + 8, width: colW_Ten - 12, height: 20), font: hFont, mau: hColor, canLe: .left)
                veChu("BOSS / MÃ", trong: CGRect(x: colX_Boss + 6, y: hy + 8, width: colW_Boss - 12, height: 20), font: hFont, mau: hColor, canLe: .left)
                veChu("% HT", trong: CGRect(x: colX_HT, y: hy + 8, width: colW_HT - 10, height: 20), font: hFont, mau: hColor, canLe: .right)
                veChu("XẾP HẠNG", trong: CGRect(x: colX_Badge, y: hy + 8, width: colW_Badge, height: 20), font: hFont, mau: hColor, canLe: .center)

                for (rIdx, row) in nhom.dsHienThi.enumerated() {
                    let ry = hy + tableHeaderH + CGFloat(rIdx) * rowH
                    let mauNhan: UIColor
                    let tenBadge: String
                    let nenRow: UIColor
                    switch row.loai {
                    case .top:
                        mauNhan = BangMauBCTD.xanhDatChu
                        tenBadge = "TOP"
                        nenRow = BangMauBCTD.xanhDatNenDong
                    case .bottom:
                        mauNhan = BangMauBCTD.doYeuChu
                        tenBadge = "BOT"
                        nenRow = BangMauBCTD.doYeuNenDong
                    case .giua:
                        mauNhan = BangMauBCTD.vangKhaChu
                        tenBadge = "GIỮA"
                        nenRow = (rIdx % 2 == 0) ? .white : UIColor(red: 0.97, green: 0.98, blue: 0.995, alpha: 1.0)
                    }
                    nenRow.setFill()
                    ctx.fill(CGRect(x: pad, y: ry, width: width - pad * 2, height: rowH))

                    UIColor(red: 0.86, green: 0.89, blue: 0.94, alpha: 1.0).setFill()
                    ctx.fill(CGRect(x: pad, y: ry + rowH - 0.8, width: width - pad * 2, height: 0.8))

                    veChu("#\(row.hang)", trong: CGRect(x: colX_XH, y: ry + 13, width: colW_XH, height: 22), font: .monospacedDigitSystemFont(ofSize: 15, weight: .heavy), mau: mauNhan, canLe: .center)
                    veChu(row.item.tenST, trong: CGRect(x: colX_Ten + 8, y: ry + 13, width: colW_Ten - 12, height: 22), font: .systemFont(ofSize: 14.5, weight: .bold), mau: BangMauBCTD.chuChinh, canLe: .left)

                    var bossText = row.item.boss
                    if bossText.isEmpty && !row.item.maKho.isEmpty { bossText = "Mã \(row.item.maKho)" }
                    veChu(bossText, trong: CGRect(x: colX_Boss + 6, y: ry + 13, width: colW_Boss - 12, height: 22), font: .systemFont(ofSize: 13, weight: .medium), mau: BangMauBCTD.chuPhu, canLe: .left)

                    let pctStr = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(row.item.phanTramHT)
                    veChu(pctStr, trong: CGRect(x: colX_HT, y: ry + 13, width: colW_HT - 10, height: 22), font: .monospacedDigitSystemFont(ofSize: 15.5, weight: .heavy), mau: mauNhan, canLe: .right)

                    let badgeRect = CGRect(x: colX_Badge + 18, y: ry + 11, width: colW_Badge - 36, height: 24)
                    mauNhan.setFill()
                    UIBezierPath(roundedRect: badgeRect, cornerRadius: 6).fill()
                    veChu(tenBadge, trong: CGRect(x: badgeRect.minX, y: badgeRect.minY + 3, width: badgeRect.width, height: 18), font: .systemFont(ofSize: 12.5, weight: .heavy), mau: .white, canLe: .center)
                }

                ctx.restoreGState()
                UIColor(red: 0.80, green: 0.85, blue: 0.92, alpha: 1.0).setStroke()
                boxPath.lineWidth = 1.2
                boxPath.stroke()

                y += boxH + 18
            }
        }
    }
}

// MARK: - Màn Hình Tab Mới: Thi Đua Tỉnh (VTB • Siêu Thị • Thi Đua)
