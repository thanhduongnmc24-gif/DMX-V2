import UIKit
import UniformTypeIdentifiers

// MARK: - Mô Hình Dữ Liệu Đơn Hàng Theo Xã / Phường

struct DongDonHangChiTiet {
    let maVanDon: String
    let maDonHang: String
    let ngayGiao: String
    let xaPhuong: String
    let tinhTP: String
    let loaiYCVC: String
    let nganhHang: String
    let nhomHang: String
    let tenSanPham: String
    let soLuong: Int
    let donGia: Double?       // nil nếu file Excel không có cột Đơn giá / Giá bán
    let thanhTien: Double?    // nil nếu file Excel không có cột Thành tiền / Doanh thu
    let daHuy: Bool
}

struct ThongKeSanPhamTheoXa {
    let tenSanPham: String
    let nganhHang: String
    let nhomHang: String
    let soDon: Int
    let tongSoLuong: Int
    let donGiaTB: Double?
    let donGiaMin: Double?
    let donGiaMax: Double?
    let tongDoanhThu: Double?
    let xaNhieuNhat: String
}

struct ThongKeXaPhuong {
    let xaPhuong: String
    let soDon: Int
    let tongSoLuong: Int
    let tongDoanhThu: Double?
    let donGiaTB: Double?
    let donGiaMin: Double?
    let donGiaMax: Double?
    let topNganhHang: [(nganh: String, soDon: Int)]
    let cacSanPham: [ThongKeSanPhamTheoXa]
}

struct DuLieuDonHangDiaChi {
    let tenFile: String
    let tieuDeBaoCao: String
    let coCotDonGia: Bool
    let cacDonHang: [DongDonHangChiTiet]
    let danhSachNganhHang: [String]
}

// MARK: - Bộ Phân Tích File Excel Đơn Hàng Theo Địa Chỉ

enum BoPhanTichDonHangDiaChi {

    private static func norm(_ s: String) -> String {
        BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(s)
    }

    private static func oTai(_ dong: [String], _ cot: Int) -> String {
        guard cot >= 0 && cot < dong.count else { return "" }
        return dong[cot].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func docSo(_ raw: String?) -> Double? {
        guard var s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
        if s.hasPrefix("#") { return nil }
        s = s.replacingOccurrences(of: "đ", with: "")
            .replacingOccurrences(of: "Đ", with: "")
            .replacingOccurrences(of: "VND", with: "")
            .replacingOccurrences(of: "vnd", with: "")
            .replacingOccurrences(of: " ", with: "")
        // Hỗ trợ cả kiểu 1,234,567 lẫn 1.234.567
        if s.contains(",") && s.contains(".") {
            s = s.replacingOccurrences(of: ",", with: "")
        } else if s.components(separatedBy: ".").count > 2 {
            s = s.replacingOccurrences(of: ".", with: "")
        } else if s.components(separatedBy: ",").count > 2 {
            s = s.replacingOccurrences(of: ",", with: "")
        } else if s.contains(",") {
            let parts = s.components(separatedBy: ",")
            if parts.count == 2 && parts[1].count == 3 {
                s = s.replacingOccurrences(of: ",", with: "")
            } else {
                s = s.replacingOccurrences(of: ",", with: ".")
            }
        }
        return Double(s)
    }

    private static func dinhDangNgayExcel(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }
        if s.contains("/") || s.contains("-") { return s }
        if let serial = Double(s), serial > 30000 && serial < 70000 {
            var comps = DateComponents()
            comps.year = 1899
            comps.month = 12
            comps.day = 30
            let cal = Calendar(identifier: .gregorian)
            if let moc = cal.date(from: comps),
               let ngay = cal.date(byAdding: .day, value: Int(serial), to: moc) {
                let df = DateFormatter()
                df.dateFormat = "dd/MM/yyyy"
                return df.string(from: ngay)
            }
        }
        return s
    }

    static func dinhDangTien(_ v: Double) -> String {
        if v >= 1_000_000 {
            let trieu = v / 1_000_000.0
            if abs(trieu - trieu.rounded()) < 0.05 {
                return String(format: "%.0f tr", trieu)
            }
            return String(format: "%.1f tr", trieu)
        }
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        fmt.groupingSeparator = "."
        fmt.decimalSeparator = ","
        let str = fmt.string(from: NSNumber(value: Int64(v.rounded()))) ?? "\(Int64(v.rounded()))"
        return "\(str)đ"
    }

    static func phanTich(data: Data, tenFile: String) throws -> DuLieuDonHangDiaChi {
        let cacSheet = try BoDocExcelXLSX.docTatCaSheet(tuData: data)

        var sheetChiTiet: BangSheetExcel?
        var sheetTongHop: BangSheetExcel?
        var tieuDe = ""

        for sh in cacSheet {
            let n = norm(sh.tenSheet).replacingOccurrences(of: " ", with: "")
            if n.contains("chitiet") || n.contains("detail") || n.contains("data") {
                sheetChiTiet = sh
            } else if n.contains("tonghop") || n.contains("summary") {
                sheetTongHop = sh
                if let first = sh.cacDong.first?.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                    tieuDe = first.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }
        if sheetChiTiet == nil {
            sheetChiTiet = cacSheet.first(where: { sh in
                sh.cacDong.prefix(5).contains { row in
                    row.contains { norm($0).contains("ten san pham") || norm($0).contains("dia chi") }
                }
            }) ?? cacSheet.last
        }

        var ketQua: [DongDonHangChiTiet] = []
        var coCotGia = false

        if let sh = sheetChiTiet {
            let parsed = phanTichSheetChiTiet(sh)
            ketQua = parsed.donHang
            coCotGia = parsed.coCotGia
        }

        // Nếu không có sheet Chi tiết hợp lệ -> fallback sang sheet Tổng hợp
        if ketQua.isEmpty, let shTH = sheetTongHop {
            ketQua = phanTichSheetTongHopFallback(shTH)
        }

        var nganhSet = Set<String>()
        var dsNganh: [String] = []
        for d in ketQua where !d.nganhHang.isEmpty {
            let k = norm(d.nganhHang)
            if !nganhSet.contains(k) {
                nganhSet.insert(k)
                dsNganh.append(d.nganhHang)
            }
        }
        dsNganh.sort()

        return DuLieuDonHangDiaChi(
            tenFile: tenFile,
            tieuDeBaoCao: tieuDe.isEmpty ? tenFile : tieuDe,
            coCotDonGia: coCotGia,
            cacDonHang: ketQua,
            danhSachNganhHang: dsNganh
        )
    }

    private static func phanTichSheetChiTiet(_ sheet: BangSheetExcel) -> (donHang: [DongDonHangChiTiet], coCotGia: Bool) {
        let cacDong = sheet.cacDong
        guard cacDong.count > 1 else { return ([], false) }

        var dongHeader = -1
        var colMaVD = -1
        var colMaDH = -1
        var colNgay = -1
        var colDiaChi = -1
        var colTinh = -1
        var colYCVC = -1
        var colNganh = -1
        var colNhom = -1
        var colTenSP = -1
        var colSL = -1
        var colHuy = -1
        var colDonGia = -1
        var colThanhTien = -1

        for (idx, dong) in cacDong.prefix(10).enumerated() {
            var cDC = -1
            var cSP = -1
            for (c, val) in dong.enumerated() {
                let n = norm(val)
                if n.contains("dia chi") || n == "xa" || n == "phuong" || n.contains("xa/phuong") || n.contains("phuong/xa") { cDC = c }
                if n.contains("ten san pham") || n == "san pham" || n.contains("ten sp") { cSP = c }
            }
            if cDC >= 0 || cSP >= 0 {
                dongHeader = idx
                colDiaChi = cDC
                colTenSP = cSP
                for (c, val) in dong.enumerated() {
                    let n = norm(val)
                    if n.contains("ma van don") { colMaVD = c }
                    else if n.contains("ma don hang") || n == "ma don" { colMaDH = c }
                    else if n.contains("ngay giao") || n.contains("ngay tao") || n == "ngay" { colNgay = c }
                    else if n.contains("tinh/tp") || n == "tinh" { colTinh = c }
                    else if n.contains("loai ycvc") || n.contains("ycvc") { colYCVC = c }
                    else if n.contains("nganh hang") { colNganh = c }
                    else if n.contains("nhom hang") { colNhom = c }
                    else if n.contains("so luong") || n == "sl" { colSL = c }
                    else if n.contains("huy") || n.contains("trang thai") { colHuy = c }
                    else if n.contains("don gia") || n.contains("gia ban") || n == "gia" { colDonGia = c }
                    else if n.contains("thanh tien") || n.contains("tong tien") || n.contains("doanh thu") { colThanhTien = c }
                }
                break
            }
        }

        guard dongHeader >= 0, colDiaChi >= 0 else { return ([], false) }
        let coCotGia = (colDonGia >= 0 || colThanhTien >= 0)

        var ketQua: [DongDonHangChiTiet] = []
        for r in (dongHeader + 1)..<cacDong.count {
            let dong = cacDong[r]
            let xa = oTai(dong, colDiaChi)
            let tenSP = colTenSP >= 0 ? oTai(dong, colTenSP) : ""
            if xa.isEmpty && tenSP.isEmpty { continue }

            let sl = max(1, Int((colSL >= 0 ? (docSo(oTai(dong, colSL)) ?? 1) : 1).rounded()))
            let rawDonGia = colDonGia >= 0 ? docSo(oTai(dong, colDonGia)) : nil
            let rawThanhTien = colThanhTien >= 0 ? docSo(oTai(dong, colThanhTien)) : nil

            let donGia: Double?
            let thanhTien: Double?
            if let dg = rawDonGia {
                donGia = dg
                thanhTien = rawThanhTien ?? (dg * Double(sl))
            } else if let tt = rawThanhTien {
                thanhTien = tt
                donGia = sl > 0 ? (tt / Double(sl)) : tt
            } else {
                donGia = nil
                thanhTien = nil
            }

            let huyStr = colHuy >= 0 ? norm(oTai(dong, colHuy)) : ""
            let daHuy = huyStr.contains("huy") || huyStr == "co" || huyStr == "yes" || huyStr == "true"

            ketQua.append(DongDonHangChiTiet(
                maVanDon: colMaVD >= 0 ? oTai(dong, colMaVD) : "",
                maDonHang: colMaDH >= 0 ? oTai(dong, colMaDH) : "",
                ngayGiao: colNgay >= 0 ? dinhDangNgayExcel(oTai(dong, colNgay)) : "",
                xaPhuong: xa.isEmpty ? "Chưa rõ địa chỉ" : xa,
                tinhTP: colTinh >= 0 ? oTai(dong, colTinh) : "",
                loaiYCVC: colYCVC >= 0 ? oTai(dong, colYCVC) : "",
                nganhHang: colNganh >= 0 ? oTai(dong, colNganh) : "",
                nhomHang: colNhom >= 0 ? oTai(dong, colNhom) : "",
                tenSanPham: tenSP.isEmpty ? (colNganh >= 0 ? oTai(dong, colNganh) : "Sản phẩm") : tenSP,
                soLuong: sl,
                donGia: donGia,
                thanhTien: thanhTien,
                daHuy: daHuy
            ))
        }
        return (ketQua, coCotGia)
    }

    private static func phanTichSheetTongHopFallback(_ sheet: BangSheetExcel) -> [DongDonHangChiTiet] {
        let cacDong = sheet.cacDong
        var dongHeader = -1
        var colDC = -1
        var cotNganh: [(Int, String)] = []

        for (idx, dong) in cacDong.prefix(10).enumerated() {
            for (c, val) in dong.enumerated() {
                if norm(val).contains("dia chi") {
                    dongHeader = idx
                    colDC = c
                    for c2 in (c + 1)..<dong.count {
                        let ten = dong[c2].trimmingCharacters(in: .whitespacesAndNewlines)
                        let n = norm(ten)
                        if !ten.isEmpty && n != "tong" && n != "total" {
                            cotNganh.append((c2, ten))
                        }
                    }
                    break
                }
            }
            if dongHeader >= 0 { break }
        }
        guard dongHeader >= 0, colDC >= 0 else { return [] }

        var ketQua: [DongDonHangChiTiet] = []
        for r in (dongHeader + 1)..<cacDong.count {
            let dong = cacDong[r]
            let xa = oTai(dong, colDC)
            let nXa = norm(xa)
            if nXa.isEmpty || nXa == "tong" || nXa == "total" || nXa.hasPrefix("2.") { break }
            for (c, tenNganh) in cotNganh {
                let so = Int((docSo(oTai(dong, c)) ?? 0).rounded())
                if so > 0 {
                    for _ in 0..<so {
                        ketQua.append(DongDonHangChiTiet(
                            maVanDon: "",
                            maDonHang: "",
                            ngayGiao: "",
                            xaPhuong: xa,
                            tinhTP: "",
                            loaiYCVC: "",
                            nganhHang: tenNganh,
                            nhomHang: "",
                            tenSanPham: tenNganh,
                            soLuong: 1,
                            donGia: nil,
                            thanhTien: nil,
                            daHuy: false
                        ))
                    }
                }
            }
        }
        return ketQua
    }

    static func tongHopTheoXa(_ cacDon: [DongDonHangChiTiet]) -> [ThongKeXaPhuong] {
        let nhomXa = Dictionary(grouping: cacDon, by: { $0.xaPhuong })
        var ketQua: [ThongKeXaPhuong] = []

        for (xa, dsDon) in nhomXa {
            let soDon = dsDon.count
            let tongSL = dsDon.reduce(0) { $0 + $1.soLuong }

            let giaList = dsDon.compactMap { $0.donGia }
            let dtList = dsDon.compactMap { $0.thanhTien }
            let tongDT: Double? = dtList.isEmpty ? nil : dtList.reduce(0, +)
            let dgTB: Double? = giaList.isEmpty ? nil : (giaList.reduce(0, +) / Double(giaList.count))
            let dgMin = giaList.min()
            let dgMax = giaList.max()

            // Top ngành hàng
            let nhomNganh = Dictionary(grouping: dsDon.filter { !$0.nganhHang.isEmpty }, by: { $0.nganhHang })
            let topNganh = nhomNganh.map { (nganh: $0.key, soDon: $0.value.count) }
                .sorted { a, b in
                    if a.soDon != b.soDon { return a.soDon > b.soDon }
                    return a.nganh < b.nganh
                }

            let cacSP = tongHopTheoSanPham(dsDon)

            ketQua.append(ThongKeXaPhuong(
                xaPhuong: xa,
                soDon: soDon,
                tongSoLuong: tongSL,
                tongDoanhThu: tongDT,
                donGiaTB: dgTB,
                donGiaMin: dgMin,
                donGiaMax: dgMax,
                topNganhHang: topNganh,
                cacSanPham: cacSP
            ))
        }

        return ketQua.sorted { a, b in
            if a.soDon != b.soDon { return a.soDon > b.soDon }
            if a.tongSoLuong != b.tongSoLuong { return a.tongSoLuong > b.tongSoLuong }
            return a.xaPhuong < b.xaPhuong
        }
    }

    static func tongHopTheoSanPham(_ cacDon: [DongDonHangChiTiet]) -> [ThongKeSanPhamTheoXa] {
        let nhomSP = Dictionary(grouping: cacDon, by: { $0.tenSanPham })
        var ketQua: [ThongKeSanPhamTheoXa] = []

        for (tenSP, ds) in nhomSP {
            let soDon = ds.count
            let tongSL = ds.reduce(0) { $0 + $1.soLuong }
            let nganh = ds.first?.nganhHang ?? ""
            let nhom = ds.first?.nhomHang ?? ""
            let giaList = ds.compactMap { $0.donGia }
            let dtList = ds.compactMap { $0.thanhTien }
            let dgTB: Double? = giaList.isEmpty ? nil : (giaList.reduce(0, +) / Double(giaList.count))
            let tongDT: Double? = dtList.isEmpty ? nil : dtList.reduce(0, +)

            let demXa = Dictionary(grouping: ds, by: { $0.xaPhuong }).mapValues { $0.count }
            let xaTop = demXa.max(by: { $0.value < $1.value })?.key ?? ""

            ketQua.append(ThongKeSanPhamTheoXa(
                tenSanPham: tenSP,
                nganhHang: nganh,
                nhomHang: nhom,
                soDon: soDon,
                tongSoLuong: tongSL,
                donGiaTB: dgTB,
                donGiaMin: giaList.min(),
                donGiaMax: giaList.max(),
                tongDoanhThu: tongDT,
                xaNhieuNhat: xaTop
            ))
        }

        return ketQua.sorted { a, b in
            if a.tongSoLuong != b.tongSoLuong { return a.tongSoLuong > b.tongSoLuong }
            if a.soDon != b.soDon { return a.soDon > b.soDon }
            return a.tenSanPham < b.tenSanPham
        }
    }
}

// MARK: - Bộ Vẽ Ảnh Xếp Hạng Xã / Phường

private enum BoVeAnhDonHangXa {
    private static func veChu(_ text: String, trong rect: CGRect, font: UIFont, mau: UIColor, canLe: NSTextAlignment = .left) {
        let style = NSMutableParagraphStyle()
        style.alignment = canLe
        style.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: mau, .paragraphStyle: style]
        let size = (text as NSString).boundingRect(with: CGSize(width: rect.width, height: rect.height), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
        let yCanGiua = rect.minY + max(0, (rect.height - size.height) / 2.0)
        (text as NSString).draw(in: CGRect(x: rect.minX, y: yCanGiua, width: rect.width, height: min(rect.height, size.height + 2)), withAttributes: attrs)
    }

    static func veAnhBangXa(tieuDe: String, boLocNganh: String, dsXa: [ThongKeXaPhuong], coCotGia: Bool) -> UIImage {
        let width: CGFloat = 860
        let pad: CGFloat = 24
        let headerH: CGFloat = 56
        let colH: CGFloat = 34
        let rowH: CGFloat = 46
        let footerH: CGFloat = 32
        let boxH = headerH + colH + CGFloat(dsXa.count) * rowH
        let tongH = pad + boxH + footerH + 10

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: tongH), format: format)

        let xanhChu = UIColor(red: 0.08, green: 0.53, blue: 0.24, alpha: 1.0)
        let xanhNen = UIColor(red: 0.91, green: 0.98, blue: 0.93, alpha: 1.0)
        let doChu = UIColor(red: 0.78, green: 0.14, blue: 0.16, alpha: 1.0)
        let doNen = UIColor(red: 1.0, green: 0.93, blue: 0.93, alpha: 1.0)
        let chuThuong = UIColor(red: 0.10, green: 0.14, blue: 0.22, alpha: 1.0)

        let soTop = max(1, min(5, Int((Double(dsXa.count) * 0.25).rounded(.down))))
        let soBot = max(1, min(5, Int((Double(dsXa.count) * 0.25).rounded(.down))))

        return renderer.image { context in
            let ctx = context.cgContext
            UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: tongH))

            let innerW = width - pad * 2
            let boxRect = CGRect(x: pad, y: pad, width: innerW, height: boxH)
            let boxPath = UIBezierPath(roundedRect: boxRect, cornerRadius: 16)
            UIColor.white.setFill()
            boxPath.fill()

            ctx.saveGState()
            boxPath.addClip()

            UIColor(red: 0.04, green: 0.34, blue: 0.80, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: pad, y: pad, width: innerW, height: headerH))
            veChu("ĐƠN HÀNG THEO XÃ / PHƯỜNG (\(dsXa.count) XÃ)", trong: CGRect(x: pad + 16, y: pad, width: 480, height: headerH), font: .systemFont(ofSize: 18, weight: .heavy), mau: UIColor(red: 1.0, green: 0.86, blue: 0.15, alpha: 1.0))
            veChu("Ngành: \(boLocNganh)", trong: CGRect(x: width - pad - 280, y: pad, width: 264, height: headerH), font: .systemFont(ofSize: 13.5, weight: .bold), mau: .white, canLe: .right)

            let hy = pad + headerH
            UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: pad, y: hy, width: innerW, height: colH))

            let cX1: CGFloat = pad + 12; let cW1: CGFloat = 56
            let cX2: CGFloat = cX1 + cW1 + 8; let cW2: CGFloat = coCotGia ? 280 : 340
            let cX3: CGFloat = cX2 + cW2 + 8; let cW3: CGFloat = coCotGia ? 170 : 210
            let cX4: CGFloat = cX3 + cW3 + 8; let cW4: CGFloat = 76
            let cX5: CGFloat = cX4 + cW4 + 6; let cW5: CGFloat = coCotGia ? 150 : 80

            let hFont = UIFont.systemFont(ofSize: 12, weight: .heavy)
            let hCol = UIColor(red: 0.34, green: 0.40, blue: 0.50, alpha: 1.0)
            veChu("HẠNG", trong: CGRect(x: cX1, y: hy, width: cW1, height: colH), font: hFont, mau: hCol, canLe: .center)
            veChu("XÃ / PHƯỜNG", trong: CGRect(x: cX2, y: hy, width: cW2, height: colH), font: hFont, mau: hCol, canLe: .left)
            veChu("NGÀNH NHIỀU NHẤT", trong: CGRect(x: cX3, y: hy, width: cW3, height: colH), font: hFont, mau: hCol, canLe: .left)
            veChu("SỐ ĐƠN", trong: CGRect(x: cX4, y: hy, width: cW4, height: colH), font: hFont, mau: hCol, canLe: .right)
            veChu(coCotGia ? "ĐƠN GIÁ TB" : "SL SP", trong: CGRect(x: cX5, y: hy, width: cW5, height: colH), font: hFont, mau: hCol, canLe: .right)

            for (i, x) in dsXa.enumerated() {
                let ry = hy + colH + CGFloat(i) * rowH
                let laTop = i < soTop
                let laBot = !laTop && (i >= dsXa.count - soBot)

                let bg: UIColor
                let mauNhan: UIColor
                if laTop { bg = xanhNen; mauNhan = xanhChu }
                else if laBot { bg = doNen; mauNhan = doChu }
                else { bg = (i % 2 == 0) ? .white : UIColor(red: 0.98, green: 0.985, blue: 0.995, alpha: 1.0); mauNhan = chuThuong }

                bg.setFill()
                ctx.fill(CGRect(x: pad, y: ry, width: innerW, height: rowH))
                if laTop || laBot {
                    mauNhan.setFill()
                    ctx.fill(CGRect(x: pad, y: ry, width: 6, height: rowH))
                }
                UIColor(red: 0.89, green: 0.91, blue: 0.95, alpha: 1.0).setFill()
                ctx.fill(CGRect(x: pad, y: ry + rowH - 1, width: innerW, height: 1))

                let topNganhStr = x.topNganhHang.first.map { "\($0.nganh) (\($0.soDon))" } ?? "—"
                veChu("#\(i + 1)", trong: CGRect(x: cX1, y: ry, width: cW1, height: rowH), font: .systemFont(ofSize: 14.5, weight: .heavy), mau: mauNhan, canLe: .center)
                veChu(x.xaPhuong, trong: CGRect(x: cX2, y: ry, width: cW2, height: rowH), font: .systemFont(ofSize: 15, weight: .bold), mau: chuThuong, canLe: .left)
                veChu(topNganhStr, trong: CGRect(x: cX3, y: ry, width: cW3, height: rowH), font: .systemFont(ofSize: 13, weight: .semibold), mau: UIColor(red: 0.34, green: 0.40, blue: 0.50, alpha: 1), canLe: .left)
                veChu("\(x.soDon)", trong: CGRect(x: cX4, y: ry, width: cW4, height: rowH), font: .systemFont(ofSize: 16, weight: .heavy), mau: mauNhan, canLe: .right)
                let col5Text = coCotGia ? (x.donGiaTB.map { BoPhanTichDonHangDiaChi.dinhDangTien($0) } ?? "—") : "\(x.tongSoLuong)"
                veChu(col5Text, trong: CGRect(x: cX5, y: ry, width: cW5, height: rowH), font: .systemFont(ofSize: 14.5, weight: .bold), mau: mauNhan, canLe: .right)
            }
            ctx.restoreGState()

            UIColor(red: 0.82, green: 0.86, blue: 0.92, alpha: 1.0).setStroke()
            boxPath.lineWidth = 1.5
            boxPath.stroke()

            veChu("\(tieuDe) • DMX V2", trong: CGRect(x: pad, y: tongH - footerH + 4, width: innerW, height: 22), font: .systemFont(ofSize: 11.5, weight: .semibold), mau: UIColor(red: 0.45, green: 0.52, blue: 0.62, alpha: 1), canLe: .center)
        }
    }
}

// MARK: - Màn Hình Tab Mới: Đơn Hàng Theo Xã (Xã nhiều/ít nhất • Sản phẩm • Đơn giá)

final class ManHinhDonHangDiaChi: UIViewController, UIDocumentPickerDelegate, UITextFieldDelegate {

    private enum TabCon: Int {
        case xepHangXa = 0
        case topSanPham = 1
        case chiTietDon = 2
    }

    private static let khoaTenFile = "dmx.donHangXa.tenFile"
    private static let khoaLinkGSheet = "dmx.donHangXa.linkGSheet"

    private var duLieu: DuLieuDonHangDiaChi?
    private var tabCon: TabCon = .xepHangXa
    private var nganhDangLoc: String = "__ALL__"
    private var sapXepItNhatLenDau: Bool = false
    private var anDonDaHuy: Bool = true
    private var tuKhoaTimDon: String = ""
    private var danhSachXaDangHien: [ThongKeXaPhuong] = []

    // UI
    private let khungGhimTren = UIView()
    private let cuonChinh = UIScrollView()
    private let nganChinh = UIStackView()

    private let khungNguon = UIView()
    private weak var hopThoaiNguon: UIViewController?
    private let nhanTenFile = UILabel()
    private let oLinkGSheet = UITextField()
    private let swAnDonHuy = UISwitch()
    private let nhanTrangThai = UILabel()
    private let vongQuay = UIActivityIndicatorView(style: .medium)

    private let nutComboNganh = UIButton(type: .system)
    private let segTabCon = UISegmentedControl(items: ["1. Xã/Phường", "2. Sản phẩm", "3. Chi tiết"])
    private let oTimDon = UITextField()
    private let nganKetQuaChiTiet = UIStackView()
    private let nganNoiDung = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        taoGiaoDien()
        napFileDaLuu()
    }

    private static func duongDanFileLuu() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("DMX_DonHangDiaChi", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("don_hang_dia_chi.xlsx")
    }

    private func taoGiaoDien() {
        // Thanh cố định trên cùng: Combobox chọn ngành + 3 mục (Xã/Phường, Sản phẩm, Chi tiết)
        khungGhimTren.backgroundColor = BangMauBCTD.nenTrang
        khungGhimTren.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungGhimTren)

        nutComboNganh.backgroundColor = BangMauBCTD.nenThe
        nutComboNganh.layer.cornerRadius = 10
        nutComboNganh.layer.borderWidth = 1.3
        nutComboNganh.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.45).cgColor
        nutComboNganh.contentHorizontalAlignment = .fill
        nutComboNganh.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        nutComboNganh.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutComboNganh.titleLabel?.lineBreakMode = .byTruncatingTail
        nutComboNganh.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutComboNganh.showsMenuAsPrimaryAction = true

        segTabCon.selectedSegmentIndex = 0
        segTabCon.selectedSegmentTintColor = BangMauBCTD.vangSang
        segTabCon.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuTrenNenVang, .font: UIFont.systemFont(ofSize: 12, weight: .heavy)], for: .selected)
        segTabCon.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        segTabCon.addTarget(self, action: #selector(doiTabCon), for: .valueChanged)

        let nganGhim = UIStackView(arrangedSubviews: [nutComboNganh, segTabCon])
        nganGhim.axis = .vertical
        nganGhim.spacing = 6
        nganGhim.translatesAutoresizingMaskIntoConstraints = false
        khungGhimTren.addSubview(nganGhim)

        let vachDuoi = UIView()
        vachDuoi.backgroundColor = BangMauBCTD.vienThe
        vachDuoi.translatesAutoresizingMaskIntoConstraints = false
        khungGhimTren.addSubview(vachDuoi)

        cuonChinh.alwaysBounceVertical = true
        cuonChinh.keyboardDismissMode = .onDrag
        cuonChinh.clipsToBounds = true
        cuonChinh.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuonChinh)

        nganChinh.axis = .vertical
        nganChinh.spacing = 12
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        cuonChinh.addSubview(nganChinh)

        NSLayoutConstraint.activate([
            khungGhimTren.topAnchor.constraint(equalTo: view.topAnchor),
            khungGhimTren.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungGhimTren.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            nganGhim.topAnchor.constraint(equalTo: khungGhimTren.topAnchor, constant: 6),
            nganGhim.leadingAnchor.constraint(equalTo: khungGhimTren.leadingAnchor, constant: 12),
            nganGhim.trailingAnchor.constraint(equalTo: khungGhimTren.trailingAnchor, constant: -12),
            nganGhim.bottomAnchor.constraint(equalTo: khungGhimTren.bottomAnchor, constant: -6),

            vachDuoi.leadingAnchor.constraint(equalTo: khungGhimTren.leadingAnchor),
            vachDuoi.trailingAnchor.constraint(equalTo: khungGhimTren.trailingAnchor),
            vachDuoi.bottomAnchor.constraint(equalTo: khungGhimTren.bottomAnchor),
            vachDuoi.heightAnchor.constraint(equalToConstant: 0.8),

            cuonChinh.topAnchor.constraint(equalTo: khungGhimTren.bottomAnchor),
            cuonChinh.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuonChinh.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuonChinh.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            nganChinh.topAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.topAnchor, constant: 10),
            nganChinh.leadingAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.leadingAnchor, constant: 12),
            nganChinh.trailingAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.trailingAnchor, constant: -12),
            nganChinh.bottomAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.bottomAnchor, constant: -24),
            nganChinh.widthAnchor.constraint(equalTo: cuonChinh.frameLayoutGuide.widthAnchor, constant: -24)
        ])

        taoKhungNguon()
        capNhatChipNganh()

        oTimDon.placeholder = "🔍 Tìm theo xã/phường, tên sản phẩm, mã đơn..."
        oTimDon.font = .systemFont(ofSize: 13.5, weight: .semibold)
        oTimDon.textColor = BangMauBCTD.chuChinh
        oTimDon.backgroundColor = BangMauBCTD.nenThe
        oTimDon.layer.cornerRadius = 10
        oTimDon.layer.borderWidth = 1.2
        oTimDon.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.5).cgColor
        oTimDon.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        oTimDon.leftViewMode = .always
        oTimDon.clearButtonMode = .whileEditing
        oTimDon.returnKeyType = .search
        oTimDon.delegate = self
        oTimDon.heightAnchor.constraint(equalToConstant: 40).isActive = true
        oTimDon.addTarget(self, action: #selector(timDonThayDoi(_:)), for: .editingChanged)

        nganKetQuaChiTiet.axis = .vertical
        nganKetQuaChiTiet.spacing = 10

        nganNoiDung.axis = .vertical
        nganNoiDung.spacing = 12
        nganChinh.addArrangedSubview(nganNoiDung)
    }

    private func taoKhungNguon() {
        khungNguon.backgroundColor = BangMauBCTD.nenThe
        khungNguon.layer.cornerRadius = 14
        khungNguon.layer.borderWidth = 1.2
        khungNguon.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        khungNguon.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: khungNguon.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: khungNguon.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: khungNguon.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: khungNguon.bottomAnchor, constant: -12)
        ])

        let lbTitle = UILabel()
        lbTitle.text = "Chọn file Excel (.xlsx) hoặc dán link Google Sheet"
        lbTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
        lbTitle.textColor = BangMauBCTD.xanhChuDaoDam
        lbTitle.numberOfLines = 0

        vongQuay.hidesWhenStopped = true
        vongQuay.color = BangMauBCTD.xanhChuDao

        let hangTitle = UIStackView(arrangedSubviews: [lbTitle, vongQuay])
        hangTitle.axis = .horizontal
        hangTitle.alignment = .center
        hangTitle.spacing = 8
        stack.addArrangedSubview(hangTitle)

        let nutChonExcel = taoNutChinh(tieuDe: "📊 Nhập File Excel (.xlsx)", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutChonExcel.addTarget(self, action: #selector(bamChonFileExcel), for: .touchUpInside)
        stack.addArrangedSubview(nutChonExcel)

        nhanTenFile.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTenFile.textColor = BangMauBCTD.chuPhu
        nhanTenFile.text = "Chưa chọn file Excel đơn hàng theo địa chỉ"
        nhanTenFile.numberOfLines = 0
        stack.addArrangedSubview(nhanTenFile)

        // Link Google Sheet
        oLinkGSheet.placeholder = "Dán link Google Sheet đơn hàng (tùy chọn)..."
        oLinkGSheet.font = .systemFont(ofSize: 13, weight: .medium)
        oLinkGSheet.textColor = BangMauBCTD.chuChinh
        oLinkGSheet.backgroundColor = BangMauBCTD.nenThePhu
        oLinkGSheet.layer.cornerRadius = 9
        oLinkGSheet.layer.borderWidth = 1
        oLinkGSheet.layer.borderColor = BangMauBCTD.vienThe.cgColor
        oLinkGSheet.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        oLinkGSheet.leftViewMode = .always
        oLinkGSheet.clearButtonMode = .whileEditing
        oLinkGSheet.autocorrectionType = .no
        oLinkGSheet.autocapitalizationType = .none
        oLinkGSheet.keyboardType = .URL
        oLinkGSheet.returnKeyType = .done
        oLinkGSheet.delegate = self
        oLinkGSheet.heightAnchor.constraint(equalToConstant: 38).isActive = true

        let nutTai = UIButton(type: .system)
        nutTai.setTitle("Tải", for: .normal)
        nutTai.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        nutTai.backgroundColor = BangMauBCTD.xanhChuDao
        nutTai.setTitleColor(.white, for: .normal)
        nutTai.layer.cornerRadius = 9
        nutTai.contentEdgeInsets = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        nutTai.setContentHuggingPriority(.required, for: .horizontal)
        nutTai.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutTai.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutTai.addTarget(self, action: #selector(bamTaiGSheet), for: .touchUpInside)

        let hangGS = UIStackView(arrangedSubviews: [oLinkGSheet, nutTai])
        hangGS.axis = .horizontal
        hangGS.spacing = 8
        stack.addArrangedSubview(hangGS)

        // Gạt ẩn đơn đã hủy
        let lbHuy = UILabel()
        lbHuy.text = "Ẩn đơn đã hủy giao hàng"
        lbHuy.font = .systemFont(ofSize: 13, weight: .semibold)
        lbHuy.textColor = BangMauBCTD.chuChinh
        swAnDonHuy.isOn = true
        swAnDonHuy.onTintColor = BangMauBCTD.xanhChuDao
        swAnDonHuy.addTarget(self, action: #selector(doiAnDonHuy), for: .valueChanged)
        let hangHuy = UIStackView(arrangedSubviews: [lbHuy, UIView(), swAnDonHuy])
        hangHuy.axis = .horizontal
        hangHuy.alignment = .center
        stack.addArrangedSubview(hangHuy)

        nhanTrangThai.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTrangThai.textColor = BangMauBCTD.xanhDatChu
        nhanTrangThai.numberOfLines = 0
        nhanTrangThai.isHidden = true
        stack.addArrangedSubview(nhanTrangThai)
    }

    private func taoNutChinh(tieuDe: String, nen: UIColor, chu: UIColor) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(tieuDe, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        btn.titleLabel?.adjustsFontSizeToFitWidth = true
        btn.titleLabel?.minimumScaleFactor = 0.85
        btn.backgroundColor = nen
        btn.setTitleColor(chu, for: .normal)
        btn.layer.cornerRadius = 10
        btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        return btn
    }

    // MARK: - Nạp & Đọc File Excel / Google Sheet
    private func napFileDaLuu() {
        oLinkGSheet.text = UserDefaults.standard.string(forKey: Self.khoaLinkGSheet) ?? ""
        let url = Self.duongDanFileLuu()
        if let data = try? Data(contentsOf: url), !data.isEmpty {
            let ten = UserDefaults.standard.string(forKey: Self.khoaTenFile) ?? "don_hang_dia_chi.xlsx"
            docDuLieuExcel(data, tenFile: ten, luuFile: false)
        } else {
            veNoiDung()
        }
    }

    func moBangNguonDuLieu() {
        let vc = UIViewController()
        vc.title = "📂 Nguồn Excel & Google Sheet"
        vc.view.backgroundColor = BangMauBCTD.nenTrang
        vc.navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Đóng",
            style: .done,
            target: self,
            action: #selector(bamDongHopThoaiNguon)
        )

        let cuon = UIScrollView()
        cuon.alwaysBounceVertical = true
        cuon.keyboardDismissMode = .onDrag
        cuon.translatesAutoresizingMaskIntoConstraints = false
        vc.view.addSubview(cuon)

        khungNguon.removeFromSuperview()
        khungNguon.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(khungNguon)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: vc.view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor),

            khungNguon.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 12),
            khungNguon.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            khungNguon.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            khungNguon.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            khungNguon.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])

        let nav = UINavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.prefersScrollingExpandsWhenScrolledToEdge = true
        }
        hopThoaiNguon = nav
        present(nav, animated: true)
    }

    @objc private func bamDongHopThoaiNguon() {
        hopThoaiNguon?.dismiss(animated: true)
    }

    func moMenuXuatAnhTrenThanhTieuDe(tu nut: UIView) {
        guard let dl = duLieu else {
            hienToast("⚠️ Chưa có dữ liệu đơn hàng để xuất.")
            return
        }
        let dsGoc = BoPhanTichDonHangDiaChi.tongHopTheoXa(cacDonDaLoc)
        let ds = sapXepItNhatLenDau ? Array(dsGoc.reversed()) : dsGoc
        guard !ds.isEmpty else {
            hienToast("⚠️ Không có dữ liệu phù hợp bộ lọc hiện tại.")
            return
        }
        let nganhStr = (nganhDangLoc == "__ALL__") ? "Tất cả" : nganhDangLoc
        let img = BoVeAnhDonHangXa.veAnhBangXa(tieuDe: dl.tieuDeBaoCao, boLocNganh: nganhStr, dsXa: ds, coCotGia: dl.coCotDonGia)

        let alert = UIAlertController(title: "Xuất báo cáo Đơn hàng theo Xã", message: nil, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "📤 Chia sẻ ảnh bảng XH Xã", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let vc = UIActivityViewController(activityItems: [img], applicationActivities: nil)
            if let pop = vc.popoverPresentationController {
                pop.sourceView = nut
                pop.sourceRect = nut.bounds
            }
            self.present(vc, animated: true)
        })
        alert.addAction(UIAlertAction(title: "💾 Lưu ảnh vào máy", style: .default) { [weak self] _ in
            UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
            self?.hienToast("✅ Đã lưu ảnh Đơn hàng theo Xã vào Thư viện ảnh!")
        })
        alert.addAction(UIAlertAction(title: "📋 Copy báo cáo văn bản", style: .default) { [weak self] _ in
            self?.bamCopyBaoCaoXa()
        })
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = alert.popoverPresentationController {
            pop.sourceView = nut
            pop.sourceRect = nut.bounds
        }
        present(alert, animated: true)
    }

    @objc private func bamChonFileExcel() {
        var loaiTep: [UTType] = [.spreadsheet, .data]
        if let xlsx = UTType(filenameExtension: "xlsx") { loaiTep.insert(xlsx, at: 0) }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: loaiTep, asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        let nguoiTrinhBay = hopThoaiNguon ?? self
        nguoiTrinhBay.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        controller.dismiss(animated: true)
        guard let url = urls.first else { return }
        let ten = url.lastPathComponent
        let ok = url.startAccessingSecurityScopedResource()
        let data = try? Data(contentsOf: url)
        if ok { url.stopAccessingSecurityScopedResource() }
        guard let duLieu = data, !duLieu.isEmpty else {
            hienTrangThai("⚠️ Không đọc được file \(ten).", laLoi: true)
            return
        }
        docDuLieuExcel(duLieu, tenFile: ten, luuFile: true)
    }

    @objc private func bamTaiGSheet() {
        view.endEditing(true)
        hopThoaiNguon?.view.endEditing(true)
        let raw = (oLinkGSheet.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(raw, forKey: Self.khoaLinkGSheet)
        guard !raw.isEmpty else {
            hienTrangThai("⚠️ Vui lòng dán link Google Sheet trước.", laLoi: true)
            return
        }
        var urlStr = raw
        if raw.contains("docs.google.com/spreadsheets/d/"), let rangeD = raw.range(of: "/d/") {
            let sau = raw[rangeD.upperBound...]
            let id = sau.prefix { $0 != "/" && $0 != "?" && $0 != "#" }
            if !id.isEmpty { urlStr = "https://docs.google.com/spreadsheets/d/\(id)/export?format=xlsx" }
        }
        guard let url = URL(string: urlStr) else {
            hienTrangThai("⚠️ Link không hợp lệ.", laLoi: true)
            return
        }
        vongQuay.startAnimating()
        hienTrangThai("⏳ Đang tải Google Sheet...", laLoi: false)
        URLSession.shared.dataTask(with: url) { [weak self] data, _, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.vongQuay.stopAnimating()
                if let err = err {
                    self.hienTrangThai("⚠️ Lỗi tải: \(err.localizedDescription)", laLoi: true)
                    return
                }
                guard let data = data, data.count > 100, data[0] == 0x50, data[1] == 0x4B else {
                    self.hienTrangThai("⚠️ Không tải được file Excel từ link này (kiểm tra quyền chia sẻ công khai).", laLoi: true)
                    return
                }
                self.docDuLieuExcel(data, tenFile: "GoogleSheet_DonHangDiaChi.xlsx", luuFile: true)
            }
        }.resume()
    }

    private func docDuLieuExcel(_ data: Data, tenFile: String, luuFile: Bool) {
        if luuFile {
            try? data.write(to: Self.duongDanFileLuu(), options: .atomic)
            UserDefaults.standard.set(tenFile, forKey: Self.khoaTenFile)
        }
        vongQuay.startAnimating()
        hienTrangThai("⏳ Đang phân tích \(tenFile)...", laLoi: false)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let kq = try BoPhanTichDonHangDiaChi.phanTich(data: data, tenFile: tenFile)
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.vongQuay.stopAnimating()
                    self.duLieu = kq
                    self.nganhDangLoc = "__ALL__"
                    self.nhanTenFile.text = "✅ \(tenFile) (\(kq.cacDonHang.count) dòng đơn hàng)"
                    self.nhanTenFile.textColor = BangMauBCTD.xanhDatChu
                    let ghiChuGia = kq.coCotDonGia ? "Có cột Đơn giá" : "File chưa có cột Đơn giá"
                    self.hienTrangThai("✅ Đã nạp \(kq.cacDonHang.count) dòng • \(kq.danhSachNganhHang.count) ngành hàng • \(ghiChuGia).", laLoi: false)
                    self.capNhatChipNganh()
                    self.veNoiDung()
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.vongQuay.stopAnimating()
                    self.hienTrangThai("⚠️ Lỗi đọc file: \(error.localizedDescription)", laLoi: true)
                }
            }
        }
    }

    private func hienTrangThai(_ text: String, laLoi: Bool) {
        nhanTrangThai.text = text
        nhanTrangThai.textColor = laLoi ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhDatChu
        nhanTrangThai.isHidden = false
    }

    // MARK: - Bộ Lọc & Điều Khiển
    @objc private func doiAnDonHuy() {
        anDonDaHuy = swAnDonHuy.isOn
        veNoiDung()
    }

    @objc private func doiTabCon() {
        tabCon = TabCon(rawValue: segTabCon.selectedSegmentIndex) ?? .xepHangXa
        veNoiDung()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        if textField == oLinkGSheet {
            UserDefaults.standard.set(textField.text ?? "", forKey: Self.khoaLinkGSheet)
        }
        return true
    }

    private func capNhatChipNganh() {
        var ds: [(khoa: String, ten: String)] = [("__ALL__", "Tất cả ngành")]
        for n in (duLieu?.danhSachNganhHang ?? []) {
            ds.append((n, n))
        }
        if nganhDangLoc != "__ALL__" && !ds.contains(where: { $0.khoa == nganhDangLoc }) {
            nganhDangLoc = "__ALL__"
        }
        let tenDangChon = (nganhDangLoc == "__ALL__") ? "Tất cả ngành" : nganhDangLoc
        nutComboNganh.setTitle("🏷️  Ngành: \(tenDangChon)   ⌄", for: .normal)

        let actions = ds.map { item in
            UIAction(
                title: item.ten,
                state: (item.khoa == nganhDangLoc) ? .on : .off
            ) { [weak self] _ in
                guard let self = self else { return }
                self.nganhDangLoc = item.khoa
                self.capNhatChipNganh()
                self.veNoiDung()
            }
        }
        nutComboNganh.menu = UIMenu(title: "Chọn ngành hàng", children: actions)
    }

    private var cacDonDaLoc: [DongDonHangChiTiet] {
        guard let dl = duLieu else { return [] }
        return dl.cacDonHang.filter { d in
            if anDonDaHuy && d.daHuy { return false }
            if nganhDangLoc != "__ALL__" && d.nganhHang != nganhDangLoc { return false }
            return true
        }
    }

    // MARK: - Vẽ Nội Dung 3 Tab Con
    private func veNoiDung() {
        nganNoiDung.arrangedSubviews.forEach {
            nganNoiDung.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard let dl = duLieu else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có file Excel Đơn hàng theo địa chỉ",
                noiDung: "Bấm nút “📂 Nguồn” ở góc phải thanh tiêu đề để nhập file Excel hoặc dán link Google Sheet đơn hàng theo địa chỉ."
            ))
            return
        }

        let donLoc = cacDonDaLoc
        guard !donLoc.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không có đơn hàng nào phù hợp bộ lọc",
                noiDung: "Thử chọn lại ngành hàng “Tất cả ngành” hoặc tắt lọc ẩn đơn hủy."
            ))
            return
        }

        switch tabCon {
        case .xepHangXa:
            veTabXepHangXa(dl, donLoc: donLoc)
        case .topSanPham:
            veTabTopSanPham(dl, donLoc: donLoc)
        case .chiTietDon:
            veTabChiTietDon(dl, donLoc: donLoc)
        }
    }

    // MARK: - TAB 1: XẾP HẠNG XÃ / PHƯỜNG (NHIỀU NHẤT & ÍT NHẤT)
    private func veTabXepHangXa(_ dl: DuLieuDonHangDiaChi, donLoc: [DongDonHangChiTiet]) {
        let dsGoc = BoPhanTichDonHangDiaChi.tongHopTheoXa(donLoc)
        let dsHien = sapXepItNhatLenDau ? Array(dsGoc.reversed()) : dsGoc
        danhSachXaDangHien = dsHien

        // 2 thẻ tóm tắt: Nhiều đơn nhất & Ít đơn nhất
        let top3 = Array(dsGoc.prefix(3))
        let bot3 = Array(dsGoc.suffix(3).reversed())

        let theTop = taoTheTopBot(
            tieuDe: "🟢 XÃ / PHƯỜNG NHIỀU ĐƠN NHẤT",
            danhSach: top3,
            mauChu: BangMauBCTD.xanhDatChu,
            mauNen: BangMauBCTD.xanhDatNenDong
        )
        let theBot = taoTheTopBot(
            tieuDe: "🔴 XÃ / PHƯỜNG ÍT ĐƠN NHẤT",
            danhSach: bot3,
            mauChu: BangMauBCTD.doYeuChu,
            mauNen: BangMauBCTD.doYeuNenDong
        )
        nganNoiDung.addArrangedSubview(theTop)
        nganNoiDung.addArrangedSubview(theBot)

        // Hàng nút: Đổi chiều sắp xếp | Copy | Xuất Ảnh
        let nutDao = taoNutChinh(
            tieuDe: sapXepItNhatLenDau ? "⇅ Ít → Nhiều" : "⇅ Nhiều → Ít",
            nen: BangMauBCTD.nenThePhu,
            chu: BangMauBCTD.xanhChuDaoDam
        )
        nutDao.layer.borderWidth = 1
        nutDao.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.4).cgColor
        nutDao.addTarget(self, action: #selector(bamDaoSapXepXa), for: .touchUpInside)

        let nutCopy = taoNutChinh(tieuDe: "📋 Copy", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyBaoCaoXa), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutDao, nutCopy])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        nganNoiDung.addArrangedSubview(hangNut)

        // Bảng xếp hạng tất cả Xã / Phường (chạm từng xã xem chi tiết sản phẩm + đơn giá)
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 0
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor)
        ])

        // Header xanh ĐMX + chữ vàng
        let hBar = UIView()
        hBar.backgroundColor = BangMauBCTD.xanhChuDao
        let lbH = UILabel()
        lbH.text = "XẾP HẠNG \(dsHien.count) XÃ / PHƯỜNG"
        lbH.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbH.textColor = BangMauBCTD.vangSang
        let lbSub = UILabel()
        lbSub.text = "\(donLoc.count) đơn • Chạm xã xem SP"
        lbSub.font = .systemFont(ofSize: 11.5, weight: .bold)
        lbSub.textColor = .white
        lbSub.setContentHuggingPriority(.required, for: .horizontal)
        let hangHBar = UIStackView(arrangedSubviews: [lbH, lbSub])
        hangHBar.axis = .horizontal
        hangHBar.spacing = 8
        hangHBar.alignment = .center
        hangHBar.translatesAutoresizingMaskIntoConstraints = false
        hBar.addSubview(hangHBar)
        NSLayoutConstraint.activate([
            hangHBar.topAnchor.constraint(equalTo: hBar.topAnchor, constant: 9),
            hangHBar.leadingAnchor.constraint(equalTo: hBar.leadingAnchor, constant: 12),
            hangHBar.trailingAnchor.constraint(equalTo: hBar.trailingAnchor, constant: -12),
            hangHBar.bottomAnchor.constraint(equalTo: hBar.bottomAnchor, constant: -9)
        ])
        st.addArrangedSubview(hBar)

        // Subheader cột
        let hCot = UIView()
        hCot.backgroundColor = BangMauBCTD.nenThePhu
        let c1 = UILabel(); c1.text = "#"; c1.font = .systemFont(ofSize: 11, weight: .heavy); c1.textColor = BangMauBCTD.chuPhu; c1.textAlignment = .center; c1.widthAnchor.constraint(equalToConstant: 30).isActive = true
        let c2 = UILabel(); c2.text = "XÃ / PHƯỜNG • NGÀNH CHÍNH"; c2.font = .systemFont(ofSize: 11, weight: .heavy); c2.textColor = BangMauBCTD.chuPhu
        let c3 = UILabel(); c3.text = "SỐ ĐƠN"; c3.font = .systemFont(ofSize: 11, weight: .heavy); c3.textColor = BangMauBCTD.chuPhu; c3.textAlignment = .right; c3.widthAnchor.constraint(equalToConstant: 56).isActive = true
        let c4 = UILabel(); c4.text = dl.coCotDonGia ? "GIÁ TB" : "SL SP"; c4.font = .systemFont(ofSize: 11, weight: .heavy); c4.textColor = BangMauBCTD.chuPhu; c4.textAlignment = .right; c4.widthAnchor.constraint(equalToConstant: 62).isActive = true
        let hangCot = UIStackView(arrangedSubviews: [c1, c2, c3, c4])
        hangCot.axis = .horizontal
        hangCot.spacing = 6
        hangCot.translatesAutoresizingMaskIntoConstraints = false
        hCot.addSubview(hangCot)
        NSLayoutConstraint.activate([
            hangCot.topAnchor.constraint(equalTo: hCot.topAnchor, constant: 6),
            hangCot.leadingAnchor.constraint(equalTo: hCot.leadingAnchor, constant: 8),
            hangCot.trailingAnchor.constraint(equalTo: hCot.trailingAnchor, constant: -8),
            hangCot.bottomAnchor.constraint(equalTo: hCot.bottomAnchor, constant: -6)
        ])
        st.addArrangedSubview(hCot)

        let soTop = max(1, min(5, Int((Double(dsGoc.count) * 0.25).rounded(.down))))
        let soBot = max(1, min(5, Int((Double(dsGoc.count) * 0.25).rounded(.down))))
        let topNames = Set(dsGoc.prefix(soTop).map { $0.xaPhuong })
        let botNames = Set(dsGoc.suffix(soBot).map { $0.xaPhuong })

        for (idx, item) in dsHien.enumerated() {
            let laTop = topNames.contains(item.xaPhuong)
            let laBot = !laTop && botNames.contains(item.xaPhuong)

            let mauNen: UIColor
            let mauNhan: UIColor
            if laTop { mauNen = BangMauBCTD.xanhDatNenDong; mauNhan = BangMauBCTD.xanhDatChu }
            else if laBot { mauNen = BangMauBCTD.doYeuNenDong; mauNhan = BangMauBCTD.doYeuChu }
            else { mauNen = (idx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu; mauNhan = BangMauBCTD.chuChinh }

            let dong = UIControl()
            dong.tag = idx
            dong.backgroundColor = mauNen
            dong.addTarget(self, action: #selector(bamChonXa(_:)), for: .touchUpInside)

            if laTop || laBot {
                let vach = UIView()
                vach.backgroundColor = mauNhan
                vach.isUserInteractionEnabled = false
                vach.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(vach)
                NSLayoutConstraint.activate([
                    vach.topAnchor.constraint(equalTo: dong.topAnchor),
                    vach.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                    vach.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                    vach.widthAnchor.constraint(equalToConstant: 4)
                ])
            }

            let lbRank = UILabel()
            lbRank.text = "\(idx + 1)"
            lbRank.font = .systemFont(ofSize: 12.5, weight: .heavy)
            lbRank.textColor = mauNhan
            lbRank.textAlignment = .center
            lbRank.widthAnchor.constraint(equalToConstant: 30).isActive = true

            let lbXa = UILabel()
            lbXa.text = item.xaPhuong
            lbXa.font = .systemFont(ofSize: 13.5, weight: .bold)
            lbXa.textColor = BangMauBCTD.chuChinh
            lbXa.numberOfLines = 1

            let topNganh = item.topNganhHang.prefix(2).map { "\($0.nganh) (\($0.soDon))" }.joined(separator: " • ")
            let lbNganh = UILabel()
            lbNganh.text = topNganh.isEmpty ? "Chạm để xem sản phẩm" : topNganh
            lbNganh.font = .systemFont(ofSize: 11, weight: .medium)
            lbNganh.textColor = BangMauBCTD.chuPhu
            lbNganh.numberOfLines = 1

            let cotXa = UIStackView(arrangedSubviews: [lbXa, lbNganh])
            cotXa.axis = .vertical
            cotXa.spacing = 2

            let lbDon = UILabel()
            lbDon.text = "\(item.soDon) đơn"
            lbDon.font = .systemFont(ofSize: 13, weight: .heavy)
            lbDon.textColor = mauNhan
            lbDon.textAlignment = .right
            lbDon.widthAnchor.constraint(equalToConstant: 56).isActive = true

            let lbGiaOrSL = UILabel()
            if dl.coCotDonGia, let dg = item.donGiaTB {
                lbGiaOrSL.text = BoPhanTichDonHangDiaChi.dinhDangTien(dg)
            } else {
                lbGiaOrSL.text = "\(item.tongSoLuong) SP"
            }
            lbGiaOrSL.font = .systemFont(ofSize: 12.5, weight: .bold)
            lbGiaOrSL.textColor = mauNhan
            lbGiaOrSL.textAlignment = .right
            lbGiaOrSL.widthAnchor.constraint(equalToConstant: 62).isActive = true

            let hang = UIStackView(arrangedSubviews: [lbRank, cotXa, lbDon, lbGiaOrSL])
            hang.axis = .horizontal
            hang.spacing = 6
            hang.alignment = .center
            hang.isUserInteractionEnabled = false
            hang.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(hang)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.isUserInteractionEnabled = false
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 9),
                hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 8),
                hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -8),
                hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -9),

                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])
            st.addArrangedSubview(dong)
        }

        nganNoiDung.addArrangedSubview(the)
    }

    private func taoTheTopBot(tieuDe: String, danhSach: [ThongKeXaPhuong], mauChu: UIColor, mauNen: UIColor) -> UIView {
        let the = UIView()
        the.backgroundColor = mauNen
        the.layer.cornerRadius = 12
        the.layer.borderWidth = 1.2
        the.layer.borderColor = mauChu.withAlphaComponent(0.45).cgColor

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 4
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 10),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 12),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -12),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])

        let lbT = UILabel()
        lbT.text = tieuDe
        lbT.font = .systemFont(ofSize: 13, weight: .heavy)
        lbT.textColor = mauChu
        st.addArrangedSubview(lbT)

        for (i, x) in danhSach.enumerated() {
            let spTop = x.topNganhHang.first.map { " • Nhiều nhất: \($0.nganh) (\($0.soDon))" } ?? ""
            let giaStr = x.donGiaTB.map { " • Giá TB: \(BoPhanTichDonHangDiaChi.dinhDangTien($0))" } ?? ""
            let lb = UILabel()
            lb.text = "\(i + 1). \(x.xaPhuong): \(x.soDon) đơn (\(x.tongSoLuong) SP)\(spTop)\(giaStr)"
            lb.font = .systemFont(ofSize: 12.5, weight: .bold)
            lb.textColor = BangMauBCTD.chuChinh
            lb.numberOfLines = 0
            st.addArrangedSubview(lb)
        }
        return the
    }

    @objc private func bamDaoSapXepXa() {
        sapXepItNhatLenDau.toggle()
        veNoiDung()
    }

    @objc private func bamChonXa(_ sender: UIControl) {
        let idx = sender.tag
        guard idx >= 0 && idx < danhSachXaDangHien.count else { return }
        let xa = danhSachXaDangHien[idx]
        let vc = ManHinhChiTietXaDonHang(thongKeXa: xa, coCotDonGia: duLieu?.coCotDonGia ?? false)
        present(vc, animated: true)
    }

    @objc private func bamCopyBaoCaoXa() {
        guard let dl = duLieu else { return }
        let dsGoc = BoPhanTichDonHangDiaChi.tongHopTheoXa(cacDonDaLoc)
        guard !dsGoc.isEmpty else { return }
        let nganhStr = (nganhDangLoc == "__ALL__") ? "Tất cả ngành" : nganhDangLoc
        var lines: [String] = [
            "📍 THỐNG KÊ ĐƠN HÀNG THEO XÃ/PHƯỜNG (\(nganhStr))",
            "Tổng: \(cacDonDaLoc.count) đơn • \(dsGoc.count) xã/phường",
            "",
            "🟢 NHIỀU ĐƠN NHẤT:"
        ]
        for (i, x) in dsGoc.prefix(5).enumerated() {
            let sp = x.topNganhHang.first.map { " (\($0.nganh): \($0.soDon))" } ?? ""
            let gia = x.donGiaTB.map { " | Giá TB: \(BoPhanTichDonHangDiaChi.dinhDangTien($0))" } ?? ""
            lines.append("  \(i + 1). \(x.xaPhuong): \(x.soDon) đơn\(sp)\(gia)")
        }
        lines.append("")
        lines.append("🔴 ÍT ĐƠN NHẤT:")
        for (i, x) in dsGoc.suffix(5).reversed().enumerated() {
            let sp = x.topNganhHang.first.map { " (\($0.nganh): \($0.soDon))" } ?? ""
            lines.append("  \(i + 1). \(x.xaPhuong): \(x.soDon) đơn\(sp)")
        }
        if !dl.coCotDonGia {
            lines.append("")
            lines.append("(Lưu ý: File Excel hiện chưa có cột Đơn giá)")
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy báo cáo đơn hàng theo xã!")
    }

    @objc private func bamXuatAnhXa() {
        guard let dl = duLieu else { return }
        let ds = danhSachXaDangHien
        guard !ds.isEmpty else { return }
        let nganhStr = (nganhDangLoc == "__ALL__") ? "Tất cả" : nganhDangLoc
        let img = BoVeAnhDonHangXa.veAnhBangXa(tieuDe: dl.tieuDeBaoCao, boLocNganh: nganhStr, dsXa: ds, coCotGia: dl.coCotDonGia)
        let vc = UIActivityViewController(activityItems: [img], applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(vc, animated: true)
    }

    // MARK: - TAB 2: TOP SẢN PHẨM & ĐƠN GIÁ
    private func veTabTopSanPham(_ dl: DuLieuDonHangDiaChi, donLoc: [DongDonHangChiTiet]) {
        let dsSP = BoPhanTichDonHangDiaChi.tongHopTheoSanPham(donLoc)

        if !dl.coCotDonGia {
            let lbNote = UILabel()
            lbNote.text = "ℹ️ File Excel hiện tại chưa có cột Đơn giá / Thành tiền. Khi file có cột Đơn giá, app sẽ tự động hiển thị đơn giá TB & doanh thu từng sản phẩm."
            lbNote.font = .systemFont(ofSize: 12, weight: .semibold)
            lbNote.textColor = BangMauBCTD.vangKhaChu
            lbNote.numberOfLines = 0
            nganNoiDung.addArrangedSubview(lbNote)
        }

        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 0
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor)
        ])

        let hBar = UIView()
        hBar.backgroundColor = BangMauBCTD.xanhChuDao
        let lbH = UILabel()
        lbH.text = "📦 TOP SẢN PHẨM BÁN CHẠY (\(dsSP.count) MÃ)"
        lbH.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbH.textColor = BangMauBCTD.vangSang
        lbH.translatesAutoresizingMaskIntoConstraints = false
        hBar.addSubview(lbH)
        NSLayoutConstraint.activate([
            lbH.topAnchor.constraint(equalTo: hBar.topAnchor, constant: 9),
            lbH.leadingAnchor.constraint(equalTo: hBar.leadingAnchor, constant: 12),
            lbH.trailingAnchor.constraint(equalTo: hBar.trailingAnchor, constant: -12),
            lbH.bottomAnchor.constraint(equalTo: hBar.bottomAnchor, constant: -9)
        ])
        st.addArrangedSubview(hBar)

        for (idx, sp) in dsSP.prefix(60).enumerated() {
            let dong = UIView()
            dong.backgroundColor = (idx < 3) ? BangMauBCTD.xanhDatNenDong : (idx % 2 == 0 ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu)

            let lbTen = UILabel()
            lbTen.text = "#\(idx + 1) \(sp.tenSanPham)"
            lbTen.font = .systemFont(ofSize: 13, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh
            lbTen.numberOfLines = 2

            let giaStr = sp.donGiaTB.map { " • Đơn giá: \(BoPhanTichDonHangDiaChi.dinhDangTien($0))" } ?? ""
            let xaStr = sp.xaNhieuNhat.isEmpty ? "" : " • Nhiều ở: \(sp.xaNhieuNhat)"
            let lbSub = UILabel()
            lbSub.text = "\(sp.nganhHang)\(xaStr)\(giaStr)"
            lbSub.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbSub.textColor = BangMauBCTD.chuPhu
            lbSub.numberOfLines = 2

            let cotTrai = UIStackView(arrangedSubviews: [lbTen, lbSub])
            cotTrai.axis = .vertical
            cotTrai.spacing = 2

            let lbSL = UILabel()
            lbSL.text = "\(sp.tongSoLuong) SP\n(\(sp.soDon) đơn)"
            lbSL.font = .systemFont(ofSize: 12.5, weight: .heavy)
            lbSL.textColor = (idx < 3) ? BangMauBCTD.xanhDatChu : BangMauBCTD.xanhChuDaoDam
            lbSL.textAlignment = .right
            lbSL.numberOfLines = 2
            lbSL.widthAnchor.constraint(equalToConstant: 64).isActive = true

            let hang = UIStackView(arrangedSubviews: [cotTrai, lbSL])
            hang.axis = .horizontal
            hang.spacing = 8
            hang.alignment = .center
            hang.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(hang)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 8),
                hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 10),
                hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -8),
                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])
            st.addArrangedSubview(dong)
        }
        nganNoiDung.addArrangedSubview(the)
    }

    // MARK: - TAB 3: CHI TIẾT ĐƠN HÀNG (TÌM NHANH THEO XÃ / SP — GIỮ NGUYÊN BÀN PHÍM KHI GÕ)
    private func veTabChiTietDon(_ dl: DuLieuDonHangDiaChi, donLoc: [DongDonHangChiTiet]) {
        if oTimDon.text != tuKhoaTimDon {
            oTimDon.text = tuKhoaTimDon
        }
        nganNoiDung.addArrangedSubview(oTimDon)
        nganNoiDung.addArrangedSubview(nganKetQuaChiTiet)
        capNhatDanhSachChiTietDon(donLoc: donLoc)
    }

    private func capNhatDanhSachChiTietDon(donLoc: [DongDonHangChiTiet]? = nil) {
        nganKetQuaChiTiet.arrangedSubviews.forEach {
            nganKetQuaChiTiet.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let nguon = donLoc ?? cacDonDaLoc
        let q = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(tuKhoaTimDon)
        let dsHien: [DongDonHangChiTiet]
        if q.isEmpty {
            dsHien = nguon
        } else {
            let tokens = q.split(separator: " ").map(String.init)
            dsHien = nguon.filter { d in
                let hay = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem("\(d.xaPhuong) \(d.tenSanPham) \(d.nganhHang) \(d.nhomHang) \(d.maDonHang)")
                return tokens.allSatisfy { hay.contains($0) }
            }
        }

        let lbDem = UILabel()
        lbDem.text = "Hiển thị \(min(dsHien.count, 80))/\(dsHien.count) đơn hàng"
        lbDem.font = .systemFont(ofSize: 12, weight: .bold)
        lbDem.textColor = BangMauBCTD.chuPhu
        nganKetQuaChiTiet.addArrangedSubview(lbDem)

        guard !dsHien.isEmpty else {
            nganKetQuaChiTiet.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không tìm thấy đơn hàng phù hợp",
                noiDung: "Thử nhập từ khóa khác theo tên xã/phường, sản phẩm hoặc mã đơn."
            ))
            return
        }

        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 0
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor)
        ])

        for (idx, d) in dsHien.prefix(80).enumerated() {
            let dong = UIView()
            dong.backgroundColor = d.daHuy ? BangMauBCTD.doYeuNenDong : (idx % 2 == 0 ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu)

            let lbSP = UILabel()
            lbSP.text = d.tenSanPham
            lbSP.font = .systemFont(ofSize: 12.5, weight: .bold)
            lbSP.textColor = BangMauBCTD.chuChinh
            lbSP.numberOfLines = 2

            let giaStr = d.donGia.map { " • Giá: \(BoPhanTichDonHangDiaChi.dinhDangTien($0))" } ?? ""
            let huyStr = d.daHuy ? " • [ĐÃ HỦY]" : ""
            let lbMeta = UILabel()
            lbMeta.text = "📍 \(d.xaPhuong) • \(d.nganhHang) • SL: \(d.soLuong)\(giaStr)\(huyStr)"
            lbMeta.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbMeta.textColor = d.daHuy ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhChuDaoDam
            lbMeta.numberOfLines = 2

            let cot = UIStackView(arrangedSubviews: [lbSP, lbMeta])
            cot.axis = .vertical
            cot.spacing = 3
            cot.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(cot)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                cot.topAnchor.constraint(equalTo: dong.topAnchor, constant: 8),
                cot.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 10),
                cot.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                cot.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -8),
                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])
            st.addArrangedSubview(dong)
        }
        nganKetQuaChiTiet.addArrangedSubview(the)
    }

    @objc private func timDonThayDoi(_ sender: UITextField) {
        tuKhoaTimDon = sender.text ?? ""
        if tabCon == .chiTietDon {
            capNhatDanhSachChiTietDon()
        }
    }

    // MARK: - Tiện Ích UI
    private func taoTheThongBao(tieuDe: String, noiDung: String) -> UIView {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let l1 = UILabel()
        l1.text = tieuDe
        l1.font = .systemFont(ofSize: 15, weight: .heavy)
        l1.textColor = BangMauBCTD.xanhChuDaoDam
        l1.numberOfLines = 0
        l1.textAlignment = .center

        let l2 = UILabel()
        l2.text = noiDung
        l2.font = .systemFont(ofSize: 13, weight: .medium)
        l2.textColor = BangMauBCTD.chuPhu
        l2.numberOfLines = 0
        l2.textAlignment = .center

        let st = UIStackView(arrangedSubviews: [l1, l2])
        st.axis = .vertical
        st.spacing = 6
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 22),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 16),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -16),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -22)
        ])
        return the
    }

    private func hienToast(_ message: String) {
        let lb = UILabel()
        lb.text = "  \(message)  "
        lb.font = .systemFont(ofSize: 13, weight: .bold)
        lb.textColor = .white
        lb.backgroundColor = UIColor.black.withAlphaComponent(0.84)
        lb.layer.cornerRadius = 10
        lb.clipsToBounds = true
        lb.textAlignment = .center
        lb.numberOfLines = 2
        lb.alpha = 0
        lb.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(lb)
        NSLayoutConstraint.activate([
            lb.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            lb.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            lb.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            lb.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20),
            lb.heightAnchor.constraint(greaterThanOrEqualToConstant: 36)
        ])
        UIView.animate(withDuration: 0.2, animations: { lb.alpha = 1 }) { _ in
            UIView.animate(withDuration: 0.3, delay: 1.8, options: [], animations: { lb.alpha = 0 }) { _ in
                lb.removeFromSuperview()
            }
        }
    }
}

// MARK: - Màn Hình Chi Tiết Sản Phẩm & Đơn Giá Của 1 Xã / Phường

private final class ManHinhChiTietXaDonHang: UIViewController {
    private let thongKeXa: ThongKeXaPhuong
    private let coCotDonGia: Bool

    init(thongKeXa: ThongKeXaPhuong, coCotDonGia: Bool) {
        self.thongKeXa = thongKeXa
        self.coCotDonGia = coCotDonGia
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if #available(iOS 15.0, *), let sheet = sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 20
        }
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        view.backgroundColor = BangMauBCTD.nenTrang

        let header = UIView()
        header.backgroundColor = BangMauBCTD.xanhChuDao
        header.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)

        let lbTitle = UILabel()
        lbTitle.text = "📍 \(thongKeXa.xaPhuong)"
        lbTitle.font = .systemFont(ofSize: 17, weight: .heavy)
        lbTitle.textColor = BangMauBCTD.vangSang
        lbTitle.numberOfLines = 0
        lbTitle.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbTitle)

        let nutDong = UIButton(type: .system)
        nutDong.setTitle("Đóng", for: .normal)
        nutDong.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutDong.backgroundColor = BangMauBCTD.vangSang
        nutDong.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutDong.layer.cornerRadius = 9
        nutDong.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        nutDong.translatesAutoresizingMaskIntoConstraints = false
        nutDong.addTarget(self, action: #selector(bamDong), for: .touchUpInside)
        header.addSubview(nutDong)

        let cuon = UIScrollView()
        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 12
        st.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(st)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            lbTitle.topAnchor.constraint(equalTo: header.topAnchor, constant: 16),
            lbTitle.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 16),
            lbTitle.trailingAnchor.constraint(lessThanOrEqualTo: nutDong.leadingAnchor, constant: -10),
            lbTitle.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -14),

            nutDong.centerYAnchor.constraint(equalTo: lbTitle.centerYAnchor),
            nutDong.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -14),

            cuon.topAnchor.constraint(equalTo: header.bottomAnchor),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            st.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 12),
            st.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            st.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            st.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            st.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])

        // 1. Thẻ tổng quan đơn hàng & đơn giá
        let boxTong = UIView()
        boxTong.backgroundColor = BangMauBCTD.nenThe
        boxTong.layer.cornerRadius = 12
        boxTong.layer.borderWidth = 1.2
        boxTong.layer.borderColor = BangMauBCTD.vienThe.cgColor

        var dongTong = "📦 Tổng: \(thongKeXa.soDon) đơn hàng  •  \(thongKeXa.tongSoLuong) sản phẩm"
        if coCotDonGia, let tb = thongKeXa.donGiaTB {
            let minS = thongKeXa.donGiaMin.map { BoPhanTichDonHangDiaChi.dinhDangTien($0) } ?? "—"
            let maxS = thongKeXa.donGiaMax.map { BoPhanTichDonHangDiaChi.dinhDangTien($0) } ?? "—"
            let dtS = thongKeXa.tongDoanhThu.map { BoPhanTichDonHangDiaChi.dinhDangTien($0) } ?? "—"
            dongTong += "\n💰 Đơn giá TB: \(BoPhanTichDonHangDiaChi.dinhDangTien(tb))  (Thấp nhất: \(minS) – Cao nhất: \(maxS))\n💵 Tổng doanh thu: \(dtS)"
        } else {
            dongTong += "\n💰 Đơn giá: File Excel hiện chưa có cột Đơn giá / Thành tiền"
        }

        let lbTong = UILabel()
        lbTong.text = dongTong
        lbTong.font = .systemFont(ofSize: 13, weight: .bold)
        lbTong.textColor = BangMauBCTD.xanhChuDaoDam
        lbTong.numberOfLines = 0
        lbTong.translatesAutoresizingMaskIntoConstraints = false
        boxTong.addSubview(lbTong)
        NSLayoutConstraint.activate([
            lbTong.topAnchor.constraint(equalTo: boxTong.topAnchor, constant: 12),
            lbTong.leadingAnchor.constraint(equalTo: boxTong.leadingAnchor, constant: 12),
            lbTong.trailingAnchor.constraint(equalTo: boxTong.trailingAnchor, constant: -12),
            lbTong.bottomAnchor.constraint(equalTo: boxTong.bottomAnchor, constant: -12)
        ])
        st.addArrangedSubview(boxTong)

        // 2. Cơ cấu Ngành hàng
        if !thongKeXa.topNganhHang.isEmpty {
            let boxNganh = UIView()
            boxNganh.backgroundColor = BangMauBCTD.nenThe
            boxNganh.layer.cornerRadius = 12
            boxNganh.layer.borderWidth = 1.2
            boxNganh.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let lbN = UILabel()
            let txtNganh = thongKeXa.topNganhHang.map { "• \($0.nganh): \($0.soDon) đơn" }.joined(separator: "\n")
            lbN.text = "🏷️ CƠ CẤU NGÀNH HÀNG:\n" + txtNganh
            lbN.font = .systemFont(ofSize: 13, weight: .semibold)
            lbN.textColor = BangMauBCTD.chuChinh
            lbN.numberOfLines = 0
            lbN.translatesAutoresizingMaskIntoConstraints = false
            boxNganh.addSubview(lbN)
            NSLayoutConstraint.activate([
                lbN.topAnchor.constraint(equalTo: boxNganh.topAnchor, constant: 12),
                lbN.leadingAnchor.constraint(equalTo: boxNganh.leadingAnchor, constant: 12),
                lbN.trailingAnchor.constraint(equalTo: boxNganh.trailingAnchor, constant: -12),
                lbN.bottomAnchor.constraint(equalTo: boxNganh.bottomAnchor, constant: -12)
            ])
            st.addArrangedSubview(boxNganh)
        }

        // 3. Danh sách sản phẩm & đơn giá trong xã
        let boxSP = UIView()
        boxSP.backgroundColor = BangMauBCTD.nenThe
        boxSP.layer.cornerRadius = 12
        boxSP.layer.borderWidth = 1.2
        boxSP.layer.borderColor = BangMauBCTD.vienThe.cgColor
        boxSP.clipsToBounds = true

        let stSP = UIStackView()
        stSP.axis = .vertical
        stSP.spacing = 0
        stSP.translatesAutoresizingMaskIntoConstraints = false
        boxSP.addSubview(stSP)
        NSLayoutConstraint.activate([
            stSP.topAnchor.constraint(equalTo: boxSP.topAnchor),
            stSP.leadingAnchor.constraint(equalTo: boxSP.leadingAnchor),
            stSP.trailingAnchor.constraint(equalTo: boxSP.trailingAnchor),
            stSP.bottomAnchor.constraint(equalTo: boxSP.bottomAnchor)
        ])

        let hSP = UIView()
        hSP.backgroundColor = BangMauBCTD.xanhChuDao
        let lbHSP = UILabel()
        lbHSP.text = "🛒 SẢN PHẨM ĐÃ BÁN (\(thongKeXa.cacSanPham.count) MÃ)"
        lbHSP.font = .systemFont(ofSize: 13, weight: .heavy)
        lbHSP.textColor = BangMauBCTD.vangSang
        lbHSP.translatesAutoresizingMaskIntoConstraints = false
        hSP.addSubview(lbHSP)
        NSLayoutConstraint.activate([
            lbHSP.topAnchor.constraint(equalTo: hSP.topAnchor, constant: 9),
            lbHSP.leadingAnchor.constraint(equalTo: hSP.leadingAnchor, constant: 12),
            lbHSP.trailingAnchor.constraint(equalTo: hSP.trailingAnchor, constant: -12),
            lbHSP.bottomAnchor.constraint(equalTo: hSP.bottomAnchor, constant: -9)
        ])
        stSP.addArrangedSubview(hSP)

        for (i, sp) in thongKeXa.cacSanPham.enumerated() {
            let row = UIView()
            row.backgroundColor = (i % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu

            let lbTen = UILabel()
            lbTen.text = sp.tenSanPham
            lbTen.font = .systemFont(ofSize: 12.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh
            lbTen.numberOfLines = 2

            let giaStr = sp.donGiaTB.map { " • Đơn giá: \(BoPhanTichDonHangDiaChi.dinhDangTien($0))" } ?? ""
            let lbSub = UILabel()
            lbSub.text = "\(sp.nganhHang)\(sp.nhomHang.isEmpty ? "" : " • \(sp.nhomHang)")\(giaStr)"
            lbSub.font = .systemFont(ofSize: 11.5, weight: .medium)
            lbSub.textColor = BangMauBCTD.chuPhu
            lbSub.numberOfLines = 2

            let cotL = UIStackView(arrangedSubviews: [lbTen, lbSub])
            cotL.axis = .vertical
            cotL.spacing = 2

            let lbSL = UILabel()
            lbSL.text = "\(sp.tongSoLuong) SP"
            lbSL.font = .systemFont(ofSize: 13, weight: .heavy)
            lbSL.textColor = BangMauBCTD.xanhChuDaoDam
            lbSL.textAlignment = .right
            lbSL.widthAnchor.constraint(equalToConstant: 52).isActive = true

            let hang = UIStackView(arrangedSubviews: [cotL, lbSL])
            hang.axis = .horizontal
            hang.spacing = 8
            hang.alignment = .center
            hang.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(hang)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(ke)

            NSLayoutConstraint.activate([
                hang.topAnchor.constraint(equalTo: row.topAnchor, constant: 8),
                hang.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 10),
                hang.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -10),
                hang.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -8),
                ke.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])
            stSP.addArrangedSubview(row)
        }
        st.addArrangedSubview(boxSP)
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }
}
