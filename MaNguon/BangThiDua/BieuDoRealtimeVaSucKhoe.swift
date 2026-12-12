import UIKit

final class VeBieuDoCotRealtimeView: UIView {
    var danhSachNgay: [DuLieuRealtimeNgayTrongThang] = [] {
        didSet { setNeedsDisplay() }
    }
    var ngayDangChon: Int = 1 {
        didSet { setNeedsDisplay() }
    }
    var khiChonNgay: ((DuLieuRealtimeNgayTrongThang) -> Void)?

    private let leTrai: CGFloat = 46
    private let lePhai: CGFloat = 14
    private let leTren: CGFloat = 26
    private let leDuoi: CGFloat = 34
    let chieuRongMoiNgay: CGFloat = 58

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        let tap = UITapGestureRecognizer(target: self, action: #selector(xuLyCham(_:)))
        addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    @objc private func xuLyCham(_ g: UITapGestureRecognizer) {
        guard !danhSachNgay.isEmpty else { return }
        let diem = g.location(in: self)
        guard diem.x >= leTrai else { return }
        let idx = Int((diem.x - leTrai) / chieuRongMoiNgay)
        if idx >= 0 && idx < danhSachNgay.count {
            khiChonNgay?(danhSachNgay[idx])
        }
    }

    override func draw(_ rect: CGRect) {
        guard rect.width.isFinite, rect.height.isFinite, rect.width > 10, rect.height > 10,
              let ctx = UIGraphicsGetCurrentContext() else { return }
        let caoVe = max(40, rect.height - leTren - leDuoi)
        let rongVe = max(60, rect.width - leTrai - lePhai)

        let maxValRaw = danhSachNgay.reduce(0.0) { acc, item in
            let v = item.doanhThuQuyDoi.isFinite ? item.doanhThuQuyDoi : 0
            return max(acc, v)
        }
        let maxVal = (maxValRaw.isFinite && maxValRaw > 0) ? maxValRaw * 1.15 : 100.0

        let fontTruc = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold)
        let mauChuPhu = UIColor.secondaryLabel
        let mauLuoi = UIColor.separator.withAlphaComponent(0.45)

        let soMucLuoi = 4
        for i in 0...soMucLuoi {
            let tyLe = CGFloat(i) / CGFloat(soMucLuoi)
            let y = leTren + caoVe * (1.0 - tyLe)
            let giaTri = maxVal * Double(tyLe)

            ctx.setStrokeColor(mauLuoi.cgColor)
            ctx.setLineWidth(i == 0 ? 1.0 : 0.6)
            if i > 0 {
                ctx.setLineDash(phase: 0, lengths: [3, 3])
            } else {
                ctx.setLineDash(phase: 0, lengths: [])
            }
            ctx.move(to: CGPoint(x: leTrai, y: y))
            ctx.addLine(to: CGPoint(x: leTrai + rongVe, y: y))
            ctx.strokePath()

            let chuY = giaTri >= 1000 ? String(format: "%.0f", giaTri) : giaTri.chuoiSoGonVN
            let attrY: [NSAttributedString.Key: Any] = [
                .font: fontTruc,
                .foregroundColor: mauChuPhu
            ]
            let sizeY = (chuY as NSString).size(withAttributes: attrY)
            (chuY as NSString).draw(
                at: CGPoint(x: max(2, leTrai - sizeY.width - 5), y: y - sizeY.height / 2),
                withAttributes: attrY
            )
        }
        ctx.setLineDash(phase: 0, lengths: [])

        guard !danhSachNgay.isEmpty else {
            let pCenter = NSMutableParagraphStyle()
            pCenter.alignment = .center
            pCenter.lineBreakMode = .byWordWrapping
            let thongBao = "Chưa có dữ liệu Realtime ngày nào trong tháng — chạm vào ngày bên dưới để thêm."
            let attr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: mauChuPhu,
                .paragraphStyle: pCenter
            ]
            (thongBao as NSString).draw(
                in: CGRect(x: leTrai + 8, y: leTren + caoVe / 2 - 20, width: max(100, rongVe - 16), height: 44),
                withAttributes: attr
            )
            return
        }

        let mauQuyDoi = BangMauBCTD.xanhDatVach
        let fontSo = UIFont.monospacedDigitSystemFont(ofSize: 9.0, weight: .bold)
        let fontNgay = UIFont.systemFont(ofSize: 10, weight: .bold)

        let rongCot: CGFloat = 24

        for (i, item) in danhSachNgay.enumerated() {
            let xTam = leTrai + CGFloat(i) * chieuRongMoiNgay + chieuRongMoiNgay / 2
            let yDay = leTren + caoVe

            if item.ngayTrongThang == ngayDangChon {
                let khungChon = CGRect(
                    x: xTam - chieuRongMoiNgay / 2 + 2,
                    y: leTren - 4,
                    width: chieuRongMoiNgay - 4,
                    height: caoVe + leDuoi
                )
                let pathNen = UIBezierPath(roundedRect: khungChon, cornerRadius: 8)
                UIColor.systemBlue.withAlphaComponent(0.08).setFill()
                pathNen.fill()
            }

            let caoQD = item.doanhThuQuyDoi > 0 ? max(4, CGFloat(item.doanhThuQuyDoi / maxVal) * caoVe) : 0
            let xQD = xTam - rongCot / 2
            if caoQD > 0 {
                let rectQD = CGRect(x: xQD, y: yDay - caoQD, width: rongCot, height: caoQD)
                let pathQD = UIBezierPath(
                    roundedRect: rectQD,
                    byRoundingCorners: [.topLeft, .topRight],
                    cornerRadii: CGSize(width: 5, height: 5)
                )
                mauQuyDoi.setFill()
                pathQD.fill()

                let chuQD = item.doanhThuQuyDoi.chuoiSoGonVN
                let attrQD: [NSAttributedString.Key: Any] = [.font: fontSo, .foregroundColor: mauQuyDoi]
                let szQD = (chuQD as NSString).size(withAttributes: attrQD)
                let yNhanQD = max(2, yDay - caoQD - szQD.height - 2)
                (chuQD as NSString).draw(
                    at: CGPoint(x: xQD + (rongCot - szQD.width) / 2, y: yNhanQD),
                    withAttributes: attrQD
                )
            }

            let chuNgay = String(format: "%02d/%02d", item.ngayTrongThang, TienIchNgay.lich.component(.month, from: item.ngay))
            let laChon = (item.ngayTrongThang == ngayDangChon)
            let attrNgay: [NSAttributedString.Key: Any] = [
                .font: fontNgay,
                .foregroundColor: laChon ? UIColor.systemBlue : UIColor.label
            ]
            let szNgay = (chuNgay as NSString).size(withAttributes: attrNgay)
            (chuNgay as NSString).draw(
                at: CGPoint(x: xTam - szNgay.width / 2, y: yDay + 8),
                withAttributes: attrNgay
            )
        }
    }
}

// MARK: - Biểu Đồ Thanh Ngang Trực Quan Sức Khỏe ~16 Nhân Viên + Chuỗi Ngày Yếu Liên Tục

final class VeBieuDoSucKhoeNhanVienView: UIView {
    var danhSachHoSo: [HoSoSucKhoeNhanVien] = [] {
        didSet { setNeedsDisplay() }
    }
    var khiChonNhanVien: ((HoSoSucKhoeNhanVien) -> Void)?

    let chieuCaoMoiDong: CGFloat = 54
    private let leTren: CGFloat = 30
    private let leDuoi: CGFloat = 10

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentMode = .redraw
        let tap = UITapGestureRecognizer(target: self, action: #selector(xuLyCham(_:)))
        addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    func chieuCaoCanThiet(cho soLuong: Int) -> CGFloat {
        guard soLuong > 0 else { return 110 }
        return leTren + CGFloat(soLuong) * chieuCaoMoiDong + leDuoi
    }

    @objc private func xuLyCham(_ g: UITapGestureRecognizer) {
        guard !danhSachHoSo.isEmpty else { return }
        let diem = g.location(in: self)
        guard diem.y >= leTren else { return }
        let idx = Int((diem.y - leTren) / chieuCaoMoiDong)
        if idx >= 0 && idx < danhSachHoSo.count {
            khiChonNhanVien?(danhSachHoSo[idx])
        }
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let rong = rect.width
        let cao = rect.height

        guard !danhSachHoSo.isEmpty else {
            let pCenter = NSMutableParagraphStyle()
            pCenter.alignment = .center
            pCenter.lineBreakMode = .byWordWrapping
            let thongBao = "Chưa có dữ liệu nhân viên để vẽ biểu đồ sức khỏe.\nHãy thêm nhân viên trong Cài đặt (⚙️) và quét ảnh Thi đua / Doanh thu NV."
            (thongBao as NSString).draw(
                in: CGRect(x: 16, y: max(16, cao / 2 - 26), width: max(100, rong - 32), height: 60),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 12.5, weight: .medium),
                    .foregroundColor: UIColor.secondaryLabel,
                    .paragraphStyle: pCenter
                ]
            )
            return
        }

        let rongCotTen: CGFloat = min(148, max(116, round(rong * 0.36)))
        let rongCotPhai: CGFloat = 82
        let xBatDauThanh: CGFloat = rongCotTen + 6
        let rongVungThanh: CGFloat = max(80, rong - xBatDauThanh - rongCotPhai - 6)

        // Vẽ thước đo phần trăm phía trên (0% - 55% Yếu - 75% Khỏe - 100%)
        let fontTruc = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .bold)
        let cacMoc: [(Double, String, UIColor)] = [
            (0, "0%", .secondaryLabel),
            (55, "55% (Yếu)", UIColor(red: 0.85, green: 0.16, blue: 0.16, alpha: 1)),
            (75, "75% (Khỏe)", UIColor(red: 0.08, green: 0.55, blue: 0.24, alpha: 1)),
            (100, "100%", .secondaryLabel)
        ]

        for (moc, nhan, mau) in cacMoc {
            let xMoc = xBatDauThanh + rongVungThanh * CGFloat(moc / 100.0)
            ctx.setStrokeColor(mau.withAlphaComponent(moc == 55 || moc == 75 ? 0.55 : 0.25).cgColor)
            ctx.setLineWidth(moc == 55 || moc == 75 ? 1.1 : 0.6)
            if moc == 55 || moc == 75 {
                ctx.setLineDash(phase: 0, lengths: [4, 3])
            } else {
                ctx.setLineDash(phase: 0, lengths: [])
            }
            ctx.move(to: CGPoint(x: xMoc, y: leTren - 4))
            ctx.addLine(to: CGPoint(x: xMoc, y: cao - leDuoi))
            ctx.strokePath()

            let attrMoc: [NSAttributedString.Key: Any] = [.font: fontTruc, .foregroundColor: mau]
            let sz = (nhan as NSString).size(withAttributes: attrMoc)
            let xText = min(max(xBatDauThanh, xMoc - sz.width / 2), xBatDauThanh + rongVungThanh - sz.width)
            (nhan as NSString).draw(at: CGPoint(x: xText, y: 8), withAttributes: attrMoc)
        }
        ctx.setLineDash(phase: 0, lengths: [])

        let pLeftWrap = NSMutableParagraphStyle()
        pLeftWrap.alignment = .left
        pLeftWrap.lineBreakMode = .byWordWrapping

        let pCenter = NSMutableParagraphStyle()
        pCenter.alignment = .center
        pCenter.lineBreakMode = .byWordWrapping

        let fontTen = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        let fontPhu = UIFont.systemFont(ofSize: 9.5, weight: .semibold)
        let fontDiem = UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .heavy)
        let fontBadge = UIFont.systemFont(ofSize: 9.5, weight: .bold)

        for (idx, hs) in danhSachHoSo.enumerated() {
            let yDong = leTren + CGFloat(idx) * chieuCaoMoiDong
            let khungDong = CGRect(x: 2, y: yDong + 2, width: rong - 4, height: chieuCaoMoiDong - 4)

            // Nền nổi bật cho 5 nhân viên cảnh báo yếu liên tục
            if hs.laCanhBaoTop5 {
                let mauNenCanhBao = UIColor(red: 1.0, green: 0.92, blue: 0.92, alpha: 0.75)
                mauNenCanhBao.setFill()
                let pathNen = UIBezierPath(roundedRect: khungDong, cornerRadius: 8)
                pathNen.fill()
                UIColor(red: 0.90, green: 0.20, blue: 0.20, alpha: 0.35).setStroke()
                pathNen.lineWidth = 1.0
                pathNen.stroke()
            } else if idx % 2 == 1 {
                UIColor.secondarySystemFill.withAlphaComponent(0.28).setFill()
                UIBezierPath(roundedRect: khungDong, cornerRadius: 8).fill()
            }

            // 1. Cột tên nhân viên bên trái (hiển thị đầy đủ tên, tự xuống dòng, không "...")
            let tienToHang = hs.laCanhBaoTop5 ? "🚨#\(hs.hangCanhBao ?? (idx + 1))" : "\(idx + 1)."
            let chuoiTen = "\(tienToHang) \(hs.nhanVien.hoTen)"
            let mauTen: UIColor = hs.laCanhBaoTop5 ? UIColor(red: 0.76, green: 0.10, blue: 0.10, alpha: 1) : .label
            (chuoiTen as NSString).draw(
                in: CGRect(x: 6, y: yDong + 4, width: rongCotTen - 8, height: 28),
                withAttributes: [
                    .font: fontTen,
                    .foregroundColor: mauTen,
                    .paragraphStyle: pLeftWrap
                ]
            )

            let dtText = hs.tongHopHienTai.doanhThuQD > 0 ? " • \(hs.tongHopHienTai.doanhThuQD.chuoiSoGonVN)tr" : ""
            let chuoiChiSoPhu = "\(hs.tongHopHienTai.soMonDat)/\(hs.tongHopHienTai.tongMonGiao) môn\(dtText)"
            (chuoiChiSoPhu as NSString).draw(
                in: CGRect(x: 6, y: yDong + 33, width: rongCotTen - 8, height: 15),
                withAttributes: [
                    .font: fontPhu,
                    .foregroundColor: UIColor.secondaryLabel,
                    .paragraphStyle: pLeftWrap
                ]
            )

            // 2. Vùng thanh ngang điểm sức khỏe ở giữa
            let yThanh = yDong + 7
            let caoThanh: CGFloat = 17
            let khungTrack = CGRect(x: xBatDauThanh, y: yThanh, width: rongVungThanh, height: caoThanh)
            UIColor.systemGray5.setFill()
            UIBezierPath(roundedRect: khungTrack, cornerRadius: 6).fill()

            let mauThanh: UIColor
            switch hs.mucDo {
            case .khoe:
                mauThanh = UIColor(red: 0.09, green: 0.62, blue: 0.28, alpha: 1)
            case .trungBinh:
                mauThanh = UIColor(red: 0.95, green: 0.56, blue: 0.04, alpha: 1)
            case .yeu:
                mauThanh = UIColor(red: 0.88, green: 0.18, blue: 0.18, alpha: 1)
            case .chuaCoSo:
                mauThanh = UIColor.systemGray3
            }

            let tyLe = CGFloat(min(1.0, max(0.04, hs.diemSucKhoe / 100.0)))
            let rongFill = max(8, rongVungThanh * tyLe)
            let khungFill = CGRect(x: xBatDauThanh, y: yThanh, width: rongFill, height: caoThanh)
            mauThanh.setFill()
            UIBezierPath(roundedRect: khungFill, cornerRadius: 6).fill()

            let chuDiem = "\(hs.diemSucKhoe.chuoiPhanTram) (HT TB: \(hs.tongHopHienTai.phanTramHTTB.chuoiPhanTram))"
            let szDiem = (chuDiem as NSString).size(withAttributes: [.font: fontDiem])
            if rongFill > szDiem.width + 12 {
                (chuDiem as NSString).draw(
                    at: CGPoint(x: xBatDauThanh + 6, y: yThanh + (caoThanh - szDiem.height) / 2),
                    withAttributes: [.font: fontDiem, .foregroundColor: UIColor.white]
                )
            } else {
                let xChu = min(xBatDauThanh + rongFill + 5, xBatDauThanh + rongVungThanh - szDiem.width - 2)
                (chuDiem as NSString).draw(
                    at: CGPoint(x: max(xBatDauThanh + 4, xChu), y: yThanh + (caoThanh - szDiem.height) / 2),
                    withAttributes: [.font: fontDiem, .foregroundColor: mauThanh]
                )
            }

            // Dải chấm lịch sử ngày gần nhất ngay dưới thanh ngang
            let lichSu = hs.lichSuNgay.suffix(6)
            var xCham = xBatDauThanh
            let yCham = yDong + 29
            for ng in lichSu {
                let mauCham: UIColor
                switch ng.mucDo {
                case .khoe: mauCham = UIColor(red: 0.09, green: 0.62, blue: 0.28, alpha: 1)
                case .trungBinh: mauCham = UIColor(red: 0.95, green: 0.56, blue: 0.04, alpha: 1)
                case .yeu: mauCham = UIColor(red: 0.88, green: 0.18, blue: 0.18, alpha: 1)
                case .chuaCoSo: mauCham = UIColor.systemGray3
                }
                let chuoiNg = "\(ng.nhanNgay.prefix(2)):"
                let szNg = (chuoiNg as NSString).size(withAttributes: [.font: fontPhu])
                if xCham + szNg.width + 12 <= xBatDauThanh + rongVungThanh {
                    (chuoiNg as NSString).draw(
                        at: CGPoint(x: xCham, y: yCham),
                        withAttributes: [.font: fontPhu, .foregroundColor: UIColor.secondaryLabel]
                    )
                    let rectDot = CGRect(x: xCham + szNg.width + 1, y: yCham + 2.5, width: 7, height: 7)
                    mauCham.setFill()
                    UIBezierPath(ovalIn: rectDot).fill()
                    xCham += szNg.width + 13
                }
            }

            // 3. Cột huy hiệu cảnh báo chuỗi ngày yếu bên phải
            let khungBadge = CGRect(x: rong - rongCotPhai - 4, y: yDong + 7, width: rongCotPhai - 2, height: 22)
            let bgBadge: UIColor
            let fgBadge: UIColor
            let chuBadge: String

            if hs.soNgayYeuLienTuc >= 2 {
                bgBadge = UIColor(red: 0.99, green: 0.86, blue: 0.86, alpha: 1)
                fgBadge = UIColor(red: 0.76, green: 0.10, blue: 0.10, alpha: 1)
                chuBadge = "🔥 Yếu \(hs.soNgayYeuLienTuc)N"
            } else if hs.soNgayYeuLienTuc == 1 || hs.mucDo == .yeu {
                bgBadge = UIColor(red: 1.0, green: 0.91, blue: 0.84, alpha: 1)
                fgBadge = UIColor(red: 0.78, green: 0.24, blue: 0.06, alpha: 1)
                chuBadge = "⚠️ Yếu 1N"
            } else if hs.mucDo == .khoe {
                bgBadge = UIColor(red: 0.86, green: 0.98, blue: 0.90, alpha: 1)
                fgBadge = UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1)
                chuBadge = "✅ Khỏe"
            } else {
                bgBadge = UIColor(red: 0.99, green: 0.95, blue: 0.78, alpha: 1)
                fgBadge = UIColor(red: 0.70, green: 0.35, blue: 0.04, alpha: 1)
                chuBadge = "⚡ TB"
            }

            bgBadge.setFill()
            UIBezierPath(roundedRect: khungBadge, cornerRadius: 6).fill()
            (chuBadge as NSString).draw(
                in: CGRect(x: khungBadge.minX + 2, y: khungBadge.minY + 4, width: khungBadge.width - 4, height: 15),
                withAttributes: [
                    .font: fontBadge,
                    .foregroundColor: fgBadge,
                    .paragraphStyle: pCenter
                ]
            )

            (hs.nhanXuHuong as NSString).draw(
                in: CGRect(x: khungBadge.minX, y: yDong + 31, width: khungBadge.width, height: 15),
                withAttributes: [
                    .font: fontPhu,
                    .foregroundColor: UIColor.secondaryLabel,
                    .paragraphStyle: pCenter
                ]
            )
        }
    }
}
