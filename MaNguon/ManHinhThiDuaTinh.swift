import UIKit
import UniformTypeIdentifiers
import Photos

// MARK: - Mô Hình Dữ Liệu Thi Đua Tỉnh (VTB - Siêu Thị - Thi Đua)

enum CheDoDuLieuVTB: Int {
    case luyKe = 0
    case realtime = 1

    var tenHienThi: String {
        switch self {
        case .luyKe: return "Lũy kế"
        case .realtime: return "Realtime"
        }
    }
}

struct NhanCotVTB {
    let targetThuc: String
    let dtThuc: String
    let dkHTThuc: String
    let targetQD: String
    let dtQD: String
    let dkHTQD: String

    static let macDinhLuyKe = NhanCotVTB(
        targetThuc: "Target 111% T12",
        dtThuc: "DT thực LK",
        dkHTThuc: "Dự kiến HT",
        targetQD: "Target 111% T12 QĐ",
        dtQD: "DTQĐ LK",
        dkHTQD: "DK HT"
    )

    static let macDinhRealtime = NhanCotVTB(
        targetThuc: "Target Ngày (DT Thực)",
        dtThuc: "RT DT Thực",
        dkHTThuc: "Dự kiến % DT Thực",
        targetQD: "Target Ngày QĐ",
        dtQD: "RT DT QĐ",
        dkHTQD: "Dự kiến % DT QĐ"
    )
}

struct DongVTBTinh {
    let tinh: String
    let slShop: Int
    let targetThuc: Double
    let dtThuc: Double
    let dkHTThuc: Double
    let targetQD: Double
    let dtQD: Double
    let dkHTQD: Double
}

struct DongVTBKenh {
    let tinh: String
    let kenh: String
    let targetThuc: Double
    let dtThuc: Double
    let dkHTThuc: Double
    let targetQD: Double
    let dtQD: Double
    let dkHTQD: Double
}

enum LoaiXepHangST: Int {
    case top = 0
    case giua = 1
    case bottom = 2

    var nhanHienThi: String {
        switch self {
        case .top: return "Top 35%"
        case .giua: return "Trung bình"
        case .bottom: return "Bot 35%"
        }
    }
}

struct DongSieuThiTinh {
    let tinh: String
    let boss: String
    let kenhXepHang: String
    let kenh: String
    let maChiNhanh: String
    let tenST: String
    let dkHTChinh: Double
    let dkHTPhu: Double?
    let slSTTrongKenh: Int
    let xepHangSo: Int
    let xepHangText: String
    let loaiXepHang: LoaiXepHangST
}

struct MonThiDuaTinh {
    let tenMon: String
    let phanTram: Double // Dạng thập phân: 0.75 = 75%, 1.2 = 120%
}

struct DongThiDuaTinh {
    let tinh: String
    let tenNhom: String
    let nhDatText: String
    let soMonDat: Int
    let tongSoMon: Int
    let cacMon: [MonThiDuaTinh]

    var trungBinhPhanTram: Double {
        guard !cacMon.isEmpty else { return 0 }
        let tong = cacMon.reduce(0.0) { $0 + $1.phanTram }
        return tong / Double(cacMon.count)
    }
}

struct NhomThiDuaTinh {
    let tenNhom: String
    let cacTinh: [DongThiDuaTinh]
}

struct DuLieuFileThiDuaTinh {
    let cheDo: CheDoDuLieuVTB
    let tenFile: String
    let thoiGianBaoCao: String
    let nhanCotVTB: NhanCotVTB
    let vtbTinh: [DongVTBTinh]
    let vtbKenh: [DongVTBKenh]
    let sieuThi: [DongSieuThiTinh]
    let nhomThiDua: [NhomThiDuaTinh]
    let coCotDK111: Bool

    var danhSachTinh: [String] {
        var ketQua: [String] = []
        var daCo = Set<String>()
        for d in vtbTinh {
            let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(d.tinh)
            if !khoa.isEmpty && !daCo.contains(khoa) {
                daCo.insert(khoa)
                ketQua.append(d.tinh)
            }
        }
        if ketQua.isEmpty {
            for n in nhomThiDua {
                for d in n.cacTinh {
                    let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(d.tinh)
                    if !khoa.isEmpty && !daCo.contains(khoa) {
                        daCo.insert(khoa)
                        ketQua.append(d.tinh)
                    }
                }
            }
        }
        return ketQua
    }
}

// MARK: - Bộ Phân Tích File Excel Lũy Kế & Realtime (Sheet VTB, Sieuthi/RT_DTHU, Thidua/THIDUA)

enum BoPhanTichExcelThiDuaTinh {

    static func chuanHoaTimKiem(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .widthInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
            .lowercased()
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    static func khopTinh(_ tenTrongFile: String, tuKhoa: String) -> Bool {
        let a = chuanHoaTimKiem(tenTrongFile)
        let b = chuanHoaTimKiem(tuKhoa)
        guard !a.isEmpty && !b.isEmpty else { return false }
        if a == b { return true }
        return a.contains(b) || b.contains(a)
    }

    static func dinhDangSoNguyen(_ giaTri: Double) -> String {
        let lamTron = Int64(giaTri.rounded())
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        fmt.groupingSeparator = "."
        fmt.decimalSeparator = ","
        return fmt.string(from: NSNumber(value: lamTron)) ?? "\(lamTron)"
    }

    static func dinhDangPhanTramTron(_ giaTri: Double) -> String {
        let pct = Int((giaTri * 100.0).rounded())
        return "\(pct)%"
    }

    static func dinhDangPhanTram1So(_ giaTri: Double) -> String {
        let pct = giaTri * 100.0
        if abs(pct) < 0.05 { return "0%" }
        return String(format: "%.1f%%", pct)
    }

    private static func docSo(_ s: String?) -> Double? {
        guard var raw = s?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        if raw.hasPrefix("#") { return nil }
        let laPhanTram = raw.hasSuffix("%")
        if laPhanTram {
            raw = String(raw.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        raw = raw.replacingOccurrences(of: ",", with: "")
        guard let v = Double(raw) else { return nil }
        return laPhanTram ? (v / 100.0) : v
    }

    private static func oTai(_ dong: [String], _ cot: Int) -> String {
        guard cot >= 0 && cot < dong.count else { return "" }
        return dong[cot].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func dinhDangNgayTuExcel(_ raw: String) -> String {
        let sach = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sach.isEmpty else { return "" }
        if sach.contains("/") || sach.contains("-") { return sach }
        if let serial = Double(sach), serial > 30000 && serial < 70000 {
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
        return sach
    }

    static func phanTich(data: Data, tenFile: String, cheDo: CheDoDuLieuVTB) throws -> DuLieuFileThiDuaTinh {
        let sheetCanDoc: Set<String> = ["vtb", "sieuthi", "rt_dthu", "thidua"]
        let cacSheet = try BoDocExcelXLSX.docTatCaSheet(tuData: data, chiDocTenSheet: sheetCanDoc)

        var sheetVTB: BangSheetExcel?
        var sheetST: BangSheetExcel?
        var sheetTD: BangSheetExcel?

        for sh in cacSheet {
            let tenChuan = chuanHoaTimKiem(sh.tenSheet).replacingOccurrences(of: " ", with: "")
            if tenChuan == "vtb" {
                sheetVTB = sh
            } else if tenChuan == "sieuthi" || tenChuan == "rt_dthu" {
                sheetST = sh
            } else if tenChuan == "thidua" {
                sheetTD = sh
            }
        }

        var thoiGian = ""
        let ketQuaVTB = phanTichSheetVTB(sheetVTB, cheDo: cheDo)
        if !ketQuaVTB.thoiGian.isEmpty { thoiGian = ketQuaVTB.thoiGian }

        let ketQuaST = phanTichSheetSieuThi(sheetST)
        if !ketQuaST.thoiGian.isEmpty { thoiGian = ketQuaST.thoiGian }

        let ketQuaTD = phanTichSheetThiDua(sheetTD)
        if thoiGian.isEmpty && !ketQuaTD.thoiGian.isEmpty { thoiGian = ketQuaTD.thoiGian }

        return DuLieuFileThiDuaTinh(
            cheDo: cheDo,
            tenFile: tenFile,
            thoiGianBaoCao: thoiGian,
            nhanCotVTB: ketQuaVTB.nhanCot,
            vtbTinh: ketQuaVTB.tinh,
            vtbKenh: ketQuaVTB.kenh,
            sieuThi: ketQuaST.danhSach,
            nhomThiDua: ketQuaTD.cacNhom,
            coCotDK111: ketQuaST.coCotDK111
        )
    }

    // MARK: - Parse Sheet VTB
    private static func phanTichSheetVTB(
        _ sheet: BangSheetExcel?,
        cheDo: CheDoDuLieuVTB
    ) -> (tinh: [DongVTBTinh], kenh: [DongVTBKenh], nhanCot: NhanCotVTB, thoiGian: String) {
        let nhanMacDinh = (cheDo == .luyKe) ? NhanCotVTB.macDinhLuyKe : NhanCotVTB.macDinhRealtime
        guard let cacDong = sheet?.cacDong, !cacDong.isEmpty else {
            return ([], [], nhanMacDinh, "")
        }

        var thoiGian = ""
        var dsTinh: [DongVTBTinh] = []
        var dsKenh: [DongVTBKenh] = []
        var nhanCot = nhanMacDinh

        var dongHeader1 = -1
        var colTinh1 = -1
        var colShop1 = -1

        // 1. Tìm dòng header Bảng 1 (Tỉnh/TP + SL Shop)
        for (idx, dong) in cacDong.enumerated() {
            var cTinh = -1
            var cShop = -1
            for (c, val) in dong.enumerated() {
                let norm = chuanHoaTimKiem(val)
                if norm.contains("tinh/tp") || norm == "tinh" { cTinh = c }
                if norm.contains("sl shop") { cShop = c }
            }
            if cTinh >= 0 && cShop >= 0 {
                dongHeader1 = idx
                colTinh1 = cTinh
                colShop1 = cShop

                // Kiểm tra dòng ngay trên header để lấy ngày/giờ
                if idx > 0 {
                    let dongTren = cacDong[idx - 1]
                    let rawNgay = oTai(dongTren, cTinh)
                    let ngayDep = dinhDangNgayTuExcel(rawNgay)
                    if !ngayDep.isEmpty { thoiGian = ngayDep }
                }

                // Lấy nhãn cột động (làm gọn xuống dòng)
                func sachNhan(_ c: Int, macDinh: String) -> String {
                    let raw = oTai(dong, c).replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                    return raw.isEmpty ? macDinh : raw
                }
                nhanCot = NhanCotVTB(
                    targetThuc: sachNhan(cShop + 1, macDinh: nhanMacDinh.targetThuc),
                    dtThuc: sachNhan(cShop + 2, macDinh: nhanMacDinh.dtThuc),
                    dkHTThuc: sachNhan(cShop + 3, macDinh: nhanMacDinh.dkHTThuc),
                    targetQD: sachNhan(cShop + 4, macDinh: nhanMacDinh.targetQD),
                    dtQD: sachNhan(cShop + 5, macDinh: nhanMacDinh.dtQD),
                    dkHTQD: sachNhan(cShop + 6, macDinh: nhanMacDinh.dkHTQD)
                )
                break
            }
        }

        // Đọc dữ liệu Bảng 1
        var dongKetThucBang1 = dongHeader1
        if dongHeader1 >= 0 {
            for r in (dongHeader1 + 1)..<cacDong.count {
                let dong = cacDong[r]
                let tenTinh = oTai(dong, colTinh1)
                let normTinh = chuanHoaTimKiem(tenTinh)
                if normTinh.isEmpty { continue }
                if normTinh == "total" || normTinh.contains("vung trung bo") || normTinh == "tong" {
                    dongKetThucBang1 = r
                    break
                }
                if normTinh.contains("tinh/tp") || normTinh == "kenh" {
                    dongKetThucBang1 = r - 1
                    break
                }
                guard let slShop = docSo(oTai(dong, colShop1)),
                      let targetThuc = docSo(oTai(dong, colShop1 + 1)) else {
                    continue
                }
                let item = DongVTBTinh(
                    tinh: tenTinh,
                    slShop: Int(slShop.rounded()),
                    targetThuc: targetThuc,
                    dtThuc: docSo(oTai(dong, colShop1 + 2)) ?? 0,
                    dkHTThuc: docSo(oTai(dong, colShop1 + 3)) ?? 0,
                    targetQD: docSo(oTai(dong, colShop1 + 4)) ?? 0,
                    dtQD: docSo(oTai(dong, colShop1 + 5)) ?? 0,
                    dkHTQD: docSo(oTai(dong, colShop1 + 6)) ?? 0
                )
                dsTinh.append(item)
                dongKetThucBang1 = r
            }
        }

        // 2. Tìm dòng header Bảng 2 (Kênh: TGD / ĐMX / ĐMS)
        var dongHeader2 = -1
        var colKenh2 = -1
        var colTinh2 = -1

        let batDauTim2 = max(0, dongKetThucBang1 + 1)
        for r in batDauTim2..<cacDong.count {
            let dong = cacDong[r]
            for (c, val) in dong.enumerated() {
                if chuanHoaTimKiem(val) == "kenh" {
                    dongHeader2 = r
                    colKenh2 = c
                    colTinh2 = max(0, c - 1)
                    break
                }
            }
            if dongHeader2 >= 0 { break }
        }

        if dongHeader2 >= 0 && colKenh2 > 0 {
            for r in (dongHeader2 + 1)..<cacDong.count {
                let dong = cacDong[r]
                let tenTinh = oTai(dong, colTinh2)
                let tenKenh = oTai(dong, colKenh2)
                let normTinh = chuanHoaTimKiem(tenTinh)
                let normKenh = chuanHoaTimKiem(tenKenh)
                if normTinh.isEmpty && normKenh.isEmpty { continue }
                if normTinh == "total" || normTinh.contains("vung trung bo") || normTinh == "tong" {
                    break
                }
                if normKenh.isEmpty { continue }
                guard let targetThuc = docSo(oTai(dong, colKenh2 + 1)) else { continue }
                let item = DongVTBKenh(
                    tinh: tenTinh,
                    kenh: tenKenh,
                    targetThuc: targetThuc,
                    dtThuc: docSo(oTai(dong, colKenh2 + 2)) ?? 0,
                    dkHTThuc: docSo(oTai(dong, colKenh2 + 3)) ?? 0,
                    targetQD: docSo(oTai(dong, colKenh2 + 4)) ?? 0,
                    dtQD: docSo(oTai(dong, colKenh2 + 5)) ?? 0,
                    dkHTQD: docSo(oTai(dong, colKenh2 + 6)) ?? 0
                )
                dsKenh.append(item)
            }
        }

        return (dsTinh, dsKenh, nhanCot, thoiGian)
    }

    // MARK: - Parse Sheet Sieuthi / RT_DTHU
    private static func phanTichSheetSieuThi(
        _ sheet: BangSheetExcel?
    ) -> (danhSach: [DongSieuThiTinh], thoiGian: String, coCotDK111: Bool) {
        guard let cacDong = sheet?.cacDong, !cacDong.isEmpty else {
            return ([], "", false)
        }

        var thoiGian = ""
        var dongHeader = -1
        var colTinh = -1
        var colBoss = -1
        var colKenhXH = -1
        var colKenh = -1
        var colMaCN = -1
        var colTenST = -1
        var colDK1 = -1
        var colDK2 = -1
        var colSLST = -1
        var colXH = -1
        var colXepHang = -1

        for (idx, dong) in cacDong.prefix(10).enumerated() {
            var cTinh = -1
            var cTenST = -1
            for (c, val) in dong.enumerated() {
                let norm = chuanHoaTimKiem(val)
                if norm == "tinh" { cTinh = c }
                if norm.contains("ten st") || norm == "sieu thi" { cTenST = c }
            }
            if cTinh >= 0 && cTenST >= 0 {
                dongHeader = idx
                colTinh = cTinh
                colTenST = cTenST
                for (c, val) in dong.enumerated() {
                    let norm = chuanHoaTimKiem(val)
                    if norm.contains("boss") { colBoss = c }
                    else if norm.contains("kenh xep hang") { colKenhXH = c }
                    else if norm == "kenh" { colKenh = c }
                    else if norm.contains("ma chi nhanh") || norm.contains("ma kho") || norm.contains("ma st") { colMaCN = c }
                    else if norm.contains("111%") { colDK2 = c }
                    else if norm.contains("dk ht") || norm.contains("dk % ht") {
                        if colDK1 < 0 { colDK1 = c }
                    }
                    else if norm.contains("sl st") { colSLST = c }
                    else if norm == "xh" { colXH = c }
                    else if norm.contains("dk xh") || norm == "xep hang" { colXepHang = c }
                }
                if idx > 0 {
                    for val in cacDong[idx - 1] {
                        let s = val.trimmingCharacters(in: .whitespacesAndNewlines)
                        if s.contains("/") {
                            thoiGian = s
                            break
                        }
                    }
                }
                break
            }
        }

        guard dongHeader >= 0, colTinh >= 0, colTenST >= 0 else {
            return ([], thoiGian, false)
        }
        if colKenhXH < 0 { colKenhXH = colKenh }

        var ketQua: [DongSieuThiTinh] = []
        for r in (dongHeader + 1)..<cacDong.count {
            let dong = cacDong[r]
            let tinh = oTai(dong, colTinh)
            let tenST = oTai(dong, colTenST)
            if tinh.isEmpty || tenST.isEmpty { continue }

            let kenhXH = oTai(dong, colKenhXH)
            let kenh = colKenh >= 0 ? oTai(dong, colKenh) : kenhXH
            let boss = colBoss >= 0 ? oTai(dong, colBoss) : ""
            let maCN = colMaCN >= 0 ? oTai(dong, colMaCN) : ""
            let dk1 = colDK1 >= 0 ? (docSo(oTai(dong, colDK1)) ?? 0) : 0
            let dk2 = colDK2 >= 0 ? docSo(oTai(dong, colDK2)) : nil
            let slST = colSLST >= 0 ? Int((docSo(oTai(dong, colSLST)) ?? 0).rounded()) : 0
            let xhSo = colXH >= 0 ? Int((docSo(oTai(dong, colXH)) ?? 0).rounded()) : 0
            let xhText = colXepHang >= 0 ? oTai(dong, colXepHang) : ""

            let normXH = chuanHoaTimKiem(xhText)
            let loai: LoaiXepHangST
            if normXH.contains("top") {
                loai = .top
            } else if normXH.contains("bot") {
                loai = .bottom
            } else {
                loai = .giua
            }

            ketQua.append(DongSieuThiTinh(
                tinh: tinh,
                boss: boss,
                kenhXepHang: kenhXH.isEmpty ? kenh : kenhXH,
                kenh: kenh,
                maChiNhanh: maCN,
                tenST: tenST,
                dkHTChinh: dk1,
                dkHTPhu: dk2,
                slSTTrongKenh: slST,
                xepHangSo: xhSo,
                xepHangText: xhText,
                loaiXepHang: loai
            ))
        }

        return (ketQua, thoiGian, colDK2 >= 0)
    }

    // MARK: - Parse Sheet Thidua / THIDUA
    private static func phanTichSheetThiDua(
        _ sheet: BangSheetExcel?
    ) -> (cacNhom: [NhomThiDuaTinh], thoiGian: String) {
        guard let cacDong = sheet?.cacDong, !cacDong.isEmpty else {
            return ([], "")
        }

        var thoiGian = ""
        var dongHeader = -1
        var colTinh = -1
        var colNHDat = -1
        var cotMon: [(cot: Int, ten: String)] = []

        for (idx, dong) in cacDong.prefix(10).enumerated() {
            var cTinh = -1
            var cNHDat = -1
            for (c, val) in dong.enumerated() {
                let norm = chuanHoaTimKiem(val)
                if norm == "tinh" { cTinh = c }
                if norm.contains("nh") && norm.contains("dat") { cNHDat = c }
            }
            if cTinh >= 0 && cNHDat >= 0 {
                dongHeader = idx
                colTinh = cTinh
                colNHDat = cNHDat
                for c in (cNHDat + 1)..<dong.count {
                    let ten = dong[c].trimmingCharacters(in: .whitespacesAndNewlines)
                    if !ten.isEmpty && ten != "0" && !ten.hasPrefix("#") {
                        cotMon.append((c, ten))
                    }
                }
                if idx > 0 {
                    for rTruoc in 0..<idx {
                        for val in cacDong[rTruoc] {
                            let s = val.trimmingCharacters(in: .whitespacesAndNewlines)
                            if s.contains("/") {
                                thoiGian = s
                                break
                            }
                        }
                        if !thoiGian.isEmpty { break }
                    }
                }
                break
            }
        }

        guard dongHeader >= 0, colTinh >= 0, colNHDat >= 0 else {
            return ([], thoiGian)
        }

        var cacNhom: [NhomThiDuaTinh] = []
        var tenNhomHienTai = "NHÓM CHUNG"
        var cacTinhNhomHienTai: [DongThiDuaTinh] = []

        func luuNhomHienTai() {
            if !cacTinhNhomHienTai.isEmpty {
                cacNhom.append(NhomThiDuaTinh(tenNhom: tenNhomHienTai, cacTinh: cacTinhNhomHienTai))
                cacTinhNhomHienTai = []
            }
        }

        for r in (dongHeader + 1)..<cacDong.count {
            let dong = cacDong[r]
            let ten = oTai(dong, colTinh)
            let norm = chuanHoaTimKiem(ten)
            if norm.isEmpty { continue }

            if norm.contains("vung trung bo") || norm == "total" || norm == "tong" {
                break
            }

            if norm.hasPrefix("nhom ") || norm == "nhom1" || norm == "nhom2" || norm == "nhom3" {
                luuNhomHienTai()
                tenNhomHienTai = ten.uppercased()
                continue
            }

            let nhDatRaw = oTai(dong, colNHDat)
            var soDat = 0
            var tongMon = 0
            if nhDatRaw.contains("/") {
                let parts = nhDatRaw.split(separator: "/")
                if parts.count == 2 {
                    soDat = Int(parts[0].trimmingCharacters(in: .whitespaces)) ?? 0
                    tongMon = Int(parts[1].trimmingCharacters(in: .whitespaces)) ?? 0
                }
            }

            var cacMon: [MonThiDuaTinh] = []
            for (c, tenMon) in cotMon {
                let rawVal = oTai(dong, c)
                if rawVal.isEmpty { continue }
                if let val = docSo(rawVal) {
                    cacMon.append(MonThiDuaTinh(tenMon: tenMon, phanTram: val))
                }
            }

            if !cacMon.isEmpty || !nhDatRaw.isEmpty {
                if tongMon == 0 { tongMon = cacMon.count }
                cacTinhNhomHienTai.append(DongThiDuaTinh(
                    tinh: ten,
                    tenNhom: tenNhomHienTai,
                    nhDatText: nhDatRaw.isEmpty ? "\(soDat)/\(tongMon)" : nhDatRaw,
                    soMonDat: soDat,
                    tongSoMon: tongMon,
                    cacMon: cacMon
                ))
            }
        }
        luuNhomHienTai()

        return (cacNhom, thoiGian)
    }
}

// MARK: - Bộ Vẽ Ảnh Báo Cáo (1 Hình Siêu Thị Full Theo Kênh, Ảnh VTB, Ảnh Thi Đua)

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
        coCotDK111: Bool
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

            let tieuDe = "XẾP HẠNG SIÊU THỊ — \(tinh.uppercased()) (\(cheDo.tenHienThi.uppercased()))"
            veChu(
                tieuDe,
                trong: CGRect(x: pad, y: 18, width: width - pad * 2, height: 36),
                font: .systemFont(ofSize: 24, weight: .heavy),
                mau: UIColor(red: 1.0, green: 0.88, blue: 0.15, alpha: 1.0)
            )
            let phuDe = "Full \(sieuThi.count) siêu thị theo kênh (Top 35% / Bot 35%)  •  Cập nhật: \(thoiGian.isEmpty ? "Mới nhất" : thoiGian)"
            veChu(
                phuDe,
                trong: CGRect(x: pad, y: 58, width: width - pad * 2, height: 28),
                font: .systemFont(ofSize: 15, weight: .semibold),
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
                "Báo cáo tự động lọc theo Tỉnh • DMX V2",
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
        thoiGian: String
    ) -> UIImage {
        let width: CGFloat = 820
        let pad: CGFloat = 24
        let headerH: CGFloat = 104
        let tongCardH: CGFloat = 176
        let kenhCardH: CGFloat = 148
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
                let cellH = (height - 54) / 2.0
                let items: [(String, String, UIColor)] = [
                    (nhanCot.targetThuc, BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(targetThuc), UIColor(red: 0.12, green: 0.18, blue: 0.30, alpha: 1)),
                    (nhanCot.dtThuc, BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(dtThuc), UIColor(red: 0.0, green: 0.31, blue: 0.72, alpha: 1)),
                    (nhanCot.dkHTThuc, BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(dkThuc), dkThuc >= 1.0 ? UIColor(red: 0.07, green: 0.56, blue: 0.25, alpha: 1) : UIColor(red: 0.82, green: 0.16, blue: 0.18, alpha: 1)),
                    (nhanCot.targetQD, BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(targetQD), UIColor(red: 0.12, green: 0.18, blue: 0.30, alpha: 1)),
                    (nhanCot.dtQD, BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(dtQD), UIColor(red: 0.0, green: 0.31, blue: 0.72, alpha: 1)),
                    (nhanCot.dkHTQD, BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(dkQD), dkQD >= 1.0 ? UIColor(red: 0.07, green: 0.56, blue: 0.25, alpha: 1) : UIColor(red: 0.82, green: 0.16, blue: 0.18, alpha: 1))
                ]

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

    /// Vẽ ảnh bảng Xếp hạng 7 Tỉnh (CHỈ hiển thị % hoàn thành, KHÔNG hiển thị chi tiết số)
    static func veAnhXepHang7Tinh(
        dsTinh: [DongVTBTinh],
        tinhDangChon: String,
        nhanCot: NhanCotVTB,
        cheDo: CheDoDuLieuVTB,
        thoiGian: String,
        xepTheoQD: Bool
    ) -> UIImage {
        let width: CGFloat = 780
        let pad: CGFloat = 24
        let headerH: CGFloat = 104
        let tableHeaderH: CGFloat = 42
        let rowH: CGFloat = 52
        let footerH: CGFloat = 34
        let boxH = tableHeaderH + CGFloat(dsTinh.count) * rowH
        let tongH = headerH + 18 + boxH + footerH + 16

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: tongH), format: format)

        return renderer.image { context in
            let ctx = context.cgContext
            UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: tongH))

            // Header Xanh ĐMX + Vạch vàng
            UIColor(red: 0.0, green: 0.25, blue: 0.66, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: headerH))
            UIColor(red: 1.0, green: 0.83, blue: 0.0, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: headerH - 6, width: width, height: 6))

            veChu(
                "XẾP HẠNG \(dsTinh.count) TỈNH VTB — \(cheDo.tenHienThi.uppercased())",
                trong: CGRect(x: pad, y: 18, width: width - pad * 2, height: 34),
                font: .systemFont(ofSize: 23, weight: .heavy),
                mau: UIColor(red: 1.0, green: 0.88, blue: 0.15, alpha: 1.0)
            )
            let tieuChi = xepTheoQD ? "% HT QĐ" : "% HT Thực"
            veChu(
                "Chỉ hiển thị % hoàn thành (Xếp theo \(tieuChi))  •  Cập nhật: \(thoiGian.isEmpty ? "Mới nhất" : thoiGian)",
                trong: CGRect(x: pad, y: 56, width: width - pad * 2, height: 26),
                font: .systemFont(ofSize: 14.5, weight: .semibold),
                mau: .white
            )

            let y = headerH + 18
            let boxRect = CGRect(x: pad, y: y, width: width - pad * 2, height: boxH)
            let boxPath = UIBezierPath(roundedRect: boxRect, cornerRadius: 14)
            UIColor.white.setFill()
            boxPath.fill()

            ctx.saveGState()
            boxPath.addClip()

            // Header bảng
            UIColor(red: 0.04, green: 0.31, blue: 0.72, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: pad, y: y, width: width - pad * 2, height: tableHeaderH))

            let colX_Hang: CGFloat = pad + 14
            let colW_Hang: CGFloat = 78
            let colX_Tinh: CGFloat = colX_Hang + colW_Hang + 8
            let colW_Tinh: CGFloat = 290
            let colX_Thuc: CGFloat = colX_Tinh + colW_Tinh + 10
            let colW_Thuc: CGFloat = 155
            let colX_QD: CGFloat = colX_Thuc + colW_Thuc + 10
            let colW_QD: CGFloat = 155

            let hFont = UIFont.systemFont(ofSize: 13.5, weight: .heavy)
            veChu("HẠNG", trong: CGRect(x: colX_Hang, y: y, width: colW_Hang, height: tableHeaderH), font: hFont, mau: .white, canLe: .center)
            veChu("TỈNH / TP", trong: CGRect(x: colX_Tinh, y: y, width: colW_Tinh, height: tableHeaderH), font: hFont, mau: .white, canLe: .left)
            veChu("% HT THỰC", trong: CGRect(x: colX_Thuc, y: y, width: colW_Thuc, height: tableHeaderH), font: hFont, mau: UIColor(red: 1.0, green: 0.92, blue: 0.45, alpha: 1), canLe: .center)
            veChu("% HT QĐ", trong: CGRect(x: colX_QD, y: y, width: colW_QD, height: tableHeaderH), font: hFont, mau: UIColor(red: 1.0, green: 0.92, blue: 0.45, alpha: 1), canLe: .center)

            for (i, d) in dsTinh.enumerated() {
                let ry = y + tableHeaderH + CGFloat(i) * rowH
                let laChon = BoPhanTichExcelThiDuaTinh.khopTinh(d.tinh, tuKhoa: tinhDangChon)
                let bg: UIColor
                if laChon {
                    bg = UIColor(red: 1.0, green: 0.97, blue: 0.84, alpha: 1.0)
                } else {
                    bg = (i % 2 == 0) ? .white : UIColor(red: 0.975, green: 0.985, blue: 1.0, alpha: 1.0)
                }
                bg.setFill()
                ctx.fill(CGRect(x: pad, y: ry, width: width - pad * 2, height: rowH))

                if laChon {
                    UIColor(red: 0.0, green: 0.31, blue: 0.72, alpha: 1.0).setFill()
                    ctx.fill(CGRect(x: pad, y: ry, width: 6, height: rowH))
                }

                UIColor(red: 0.88, green: 0.91, blue: 0.95, alpha: 1.0).setFill()
                ctx.fill(CGRect(x: pad, y: ry + rowH - 1, width: width - pad * 2, height: 1))

                let mauHang: UIColor
                switch i {
                case 0: mauHang = UIColor(red: 0.85, green: 0.55, blue: 0.0, alpha: 1.0)
                case 1: mauHang = UIColor(red: 0.35, green: 0.44, blue: 0.56, alpha: 1.0)
                case 2: mauHang = UIColor(red: 0.68, green: 0.38, blue: 0.12, alpha: 1.0)
                default: mauHang = UIColor(red: 0.25, green: 0.32, blue: 0.42, alpha: 1.0)
                }
                vePill(
                    ctx,
                    text: "#\(i + 1)",
                    rect: CGRect(x: colX_Hang + 14, y: ry + 12, width: colW_Hang - 28, height: 28),
                    mauNen: i < 3 ? mauHang : UIColor(red: 0.90, green: 0.93, blue: 0.97, alpha: 1.0),
                    mauChu: i < 3 ? .white : mauHang,
                    font: .systemFont(ofSize: 14, weight: .heavy)
                )

                veChu(
                    laChon ? "\(d.tinh) ★" : d.tinh,
                    trong: CGRect(x: colX_Tinh, y: ry, width: colW_Tinh, height: rowH),
                    font: .systemFont(ofSize: 16.5, weight: laChon ? .heavy : .bold),
                    mau: laChon ? UIColor(red: 0.0, green: 0.25, blue: 0.66, alpha: 1.0) : UIColor(red: 0.10, green: 0.14, blue: 0.22, alpha: 1.0),
                    canLe: .left
                )

                let mauThuc = d.dkHTThuc >= 1.0 ? UIColor(red: 0.07, green: 0.56, blue: 0.25, alpha: 1) : UIColor(red: 0.82, green: 0.16, blue: 0.18, alpha: 1)
                let nenThuc = d.dkHTThuc >= 1.0 ? UIColor(red: 0.88, green: 0.97, blue: 0.91, alpha: 1) : UIColor(red: 0.99, green: 0.90, blue: 0.90, alpha: 1)
                vePill(
                    ctx,
                    text: BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc),
                    rect: CGRect(x: colX_Thuc + 26, y: ry + 11, width: colW_Thuc - 52, height: 30),
                    mauNen: nenThuc,
                    mauChu: mauThuc,
                    font: .systemFont(ofSize: 16, weight: .heavy)
                )

                let mauQD = d.dkHTQD >= 1.0 ? UIColor(red: 0.07, green: 0.56, blue: 0.25, alpha: 1) : UIColor(red: 0.82, green: 0.16, blue: 0.18, alpha: 1)
                let nenQD = d.dkHTQD >= 1.0 ? UIColor(red: 0.88, green: 0.97, blue: 0.91, alpha: 1) : UIColor(red: 0.99, green: 0.90, blue: 0.90, alpha: 1)
                vePill(
                    ctx,
                    text: BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD),
                    rect: CGRect(x: colX_QD + 26, y: ry + 11, width: colW_QD - 52, height: 30),
                    mauNen: nenQD,
                    mauChu: mauQD,
                    font: .systemFont(ofSize: 16, weight: .heavy)
                )
            }
            ctx.restoreGState()

            UIColor(red: 0.78, green: 0.84, blue: 0.93, alpha: 1.0).setStroke()
            boxPath.lineWidth = 1.5
            boxPath.stroke()

            veChu(
                "Xếp hạng % hoàn thành 7 Tỉnh VTB • DMX V2",
                trong: CGRect(x: pad, y: tongH - footerH, width: width - pad * 2, height: 22),
                font: .systemFont(ofSize: 12, weight: .semibold),
                mau: UIColor(red: 0.45, green: 0.52, blue: 0.62, alpha: 1.0),
                canLe: .center
            )
        }
    }
}

// MARK: - Màn Hình Tab Mới: Thi Đua Tỉnh (VTB • Siêu Thị • Thi Đua)

final class ManHinhThiDuaTinh: UIViewController, UIDocumentPickerDelegate, UITextFieldDelegate {

    private enum LoaiFileChon {
        case luyKe
        case realtime
    }

    private enum TabCon: Int {
        case vtb = 0
        case xepHangTinh = 1
        case sieuThi = 2
        case thiDua = 3
    }

    private enum BoLocSieuThi: Int {
        case tatCa = 0
        case top35 = 1
        case bot35 = 2
    }

    // Khoá lưu trữ cục bộ
    private static let khoaTinhDaChon = "dmx.vtbTinh.tinhDangChon"
    private static let khoaTenFileLK = "dmx.vtbTinh.tenFileLK"
    private static let khoaTenFileRT = "dmx.vtbTinh.tenFileRT"
    private static let khoaLinkGSheetLK = "dmx.vtbTinh.linkGSheetLK"
    private static let khoaLinkGSheetRT = "dmx.vtbTinh.linkGSheetRT"

    // Trạng thái dữ liệu
    private var duLieuLK: DuLieuFileThiDuaTinh?
    private var duLieuRT: DuLieuFileThiDuaTinh?
    private var loaiFileDangMoPicker: LoaiFileChon = .luyKe
    private var cheDoHienTai: CheDoDuLieuVTB = .luyKe
    private var tabConHienTai: TabCon = .vtb
    private var boLocSTHienTai: BoLocSieuThi = .tatCa
    private var anhSieuThiHienTai: UIImage?
    private var dangThuGonNguon: Bool = false
    private var xepHang7TinhTheoQD: Bool = false

    // UI chính
    private let cuonChinh = UIScrollView()
    private let nganChinh = UIStackView()

    // Khung nguồn dữ liệu
    private let khungNguon = UIView()
    private let nutThuGonNguon = UIButton(type: .system)
    private let nganChiTietNguon = UIStackView()
    private let nhanFileLK = UILabel()
    private let nhanFileRT = UILabel()
    private let oLinkGSheetLK = UITextField()
    private let oLinkGSheetRT = UITextField()
    private let nhanTrangThaiNguon = UILabel()
    private let vongQuayTai = UIActivityIndicatorView(style: .medium)

    // Thanh điều khiển: Chế độ + Gõ tỉnh + Chip tỉnh + 3 Tab con
    private let segCheDo = UISegmentedControl(items: ["📊 Lũy kế", "⚡ Realtime"])
    private let oNhapTinh = UITextField()
    private let cuonChipTinh = UIScrollView()
    private let nganChipTinh = UIStackView()
    private let segTabCon = UISegmentedControl(items: ["1. VTB", "2. XH 7 Tỉnh", "3. Siêu thị", "4. Thi đua"])

    // Khu vực nội dung kết quả
    private let nganNoiDung = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        taoGiaoDien()
        napTrangThaiVaFileDaLuu()
    }

    // MARK: - Đường Dẫn Lưu File Cục Bộ
    private static func thuMucLuuTru() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("DMX_ThiDuaTinh", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func duongDanFileLuu(_ loai: LoaiFileChon) -> URL {
        let ten = (loai == .luyKe) ? "vtb_luy_ke.xlsx" : "vtb_realtime.xlsx"
        return thuMucLuuTru().appendingPathComponent(ten)
    }

    // MARK: - Dựng Giao Diện
    private func taoGiaoDien() {
        cuonChinh.alwaysBounceVertical = true
        cuonChinh.keyboardDismissMode = .onDrag
        cuonChinh.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuonChinh)

        nganChinh.axis = .vertical
        nganChinh.spacing = 12
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        cuonChinh.addSubview(nganChinh)

        NSLayoutConstraint.activate([
            cuonChinh.topAnchor.constraint(equalTo: view.topAnchor),
            cuonChinh.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuonChinh.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuonChinh.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            nganChinh.topAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.topAnchor, constant: 10),
            nganChinh.leadingAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.leadingAnchor, constant: 12),
            nganChinh.trailingAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.trailingAnchor, constant: -12),
            nganChinh.bottomAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.bottomAnchor, constant: -24),
            nganChinh.widthAnchor.constraint(equalTo: cuonChinh.frameLayoutGuide.widthAnchor, constant: -24)
        ])

        taoKhungNguonDuLieu()
        taoKhungDieuKhien()

        nganNoiDung.axis = .vertical
        nganNoiDung.spacing = 12
        nganChinh.addArrangedSubview(nganNoiDung)
    }

    private func taoKhungNguonDuLieu() {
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

        // Dòng tiêu đề nguồn dữ liệu + nút thu gọn
        let lbTitle = UILabel()
        lbTitle.text = "📂 Nguồn Excel & Google Sheet"
        lbTitle.font = .systemFont(ofSize: 15, weight: .heavy)
        lbTitle.textColor = BangMauBCTD.xanhChuDaoDam

        vongQuayTai.hidesWhenStopped = true
        vongQuayTai.color = BangMauBCTD.xanhChuDao

        nutThuGonNguon.setTitle("Thu gọn ▲", for: .normal)
        nutThuGonNguon.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutThuGonNguon.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutThuGonNguon.addTarget(self, action: #selector(bamThuGonNguon), for: .touchUpInside)

        let hangTieuDe = UIStackView(arrangedSubviews: [lbTitle, vongQuayTai, UIView(), nutThuGonNguon])
        hangTieuDe.axis = .horizontal
        hangTieuDe.alignment = .center
        hangTieuDe.spacing = 8
        stack.addArrangedSubview(hangTieuDe)

        nganChiTietNguon.axis = .vertical
        nganChiTietNguon.spacing = 10
        stack.addArrangedSubview(nganChiTietNguon)

        // 2 nút chọn file Excel: Lũy kế & Realtime
        let nutChonLK = taoNutChinh(tieuDe: "📊 Nhập Excel Lũy kế", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutChonLK.addTarget(self, action: #selector(bamChonFileLK), for: .touchUpInside)

        let nutChonRT = taoNutChinh(tieuDe: "⚡ Nhập Excel Realtime", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutChonRT.addTarget(self, action: #selector(bamChonFileRT), for: .touchUpInside)

        let hangNutExcel = UIStackView(arrangedSubviews: [nutChonLK, nutChonRT])
        hangNutExcel.axis = .horizontal
        hangNutExcel.spacing = 8
        hangNutExcel.distribution = .fillEqually
        nganChiTietNguon.addArrangedSubview(hangNutExcel)

        // Trạng thái 2 file đã nạp
        nhanFileLK.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanFileLK.textColor = BangMauBCTD.chuPhu
        nhanFileLK.text = "Lũy kế: Chưa chọn file (.xlsx)"
        nhanFileLK.numberOfLines = 1

        nhanFileRT.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanFileRT.textColor = BangMauBCTD.chuPhu
        nhanFileRT.text = "Realtime: Chưa chọn file (.xlsx)"
        nhanFileRT.numberOfLines = 1

        let khungTenFile = UIStackView(arrangedSubviews: [nhanFileLK, nhanFileRT])
        khungTenFile.axis = .vertical
        khungTenFile.spacing = 3
        nganChiTietNguon.addArrangedSubview(khungTenFile)

        // Chừa sẵn chỗ nhập Link Google Sheet (Lũy kế & Realtime)
        let lbGSheet = UILabel()
        lbGSheet.text = "🔗 Link Google Sheet (tùy chọn — dán link để tải trực tiếp)"
        lbGSheet.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbGSheet.textColor = BangMauBCTD.chuChinh
        nganChiTietNguon.addArrangedSubview(lbGSheet)

        nganChiTietNguon.addArrangedSubview(taoHangLinkGSheet(
            field: oLinkGSheetLK,
            placeholder: "Dán link Google Sheet Lũy kế...",
            action: #selector(bamTaiGSheetLK)
        ))
        nganChiTietNguon.addArrangedSubview(taoHangLinkGSheet(
            field: oLinkGSheetRT,
            placeholder: "Dán link Google Sheet Realtime...",
            action: #selector(bamTaiGSheetRT)
        ))

        nhanTrangThaiNguon.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTrangThaiNguon.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTrangThaiNguon.numberOfLines = 0
        nhanTrangThaiNguon.isHidden = true
        stack.addArrangedSubview(nhanTrangThaiNguon)

        nganChinh.addArrangedSubview(khungNguon)
    }

    private func taoHangLinkGSheet(field: UITextField, placeholder: String, action: Selector) -> UIView {
        field.placeholder = placeholder
        field.font = .systemFont(ofSize: 13, weight: .medium)
        field.textColor = BangMauBCTD.chuChinh
        field.backgroundColor = BangMauBCTD.nenThePhu
        field.layer.cornerRadius = 9
        field.layer.borderWidth = 1
        field.layer.borderColor = BangMauBCTD.vienThe.cgColor
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        field.leftViewMode = .always
        field.clearButtonMode = .whileEditing
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.keyboardType = .URL
        field.returnKeyType = .done
        field.delegate = self
        field.heightAnchor.constraint(equalToConstant: 38).isActive = true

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
        nutTai.addTarget(self, action: action, for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [field, nutTai])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        return row
    }

    private func taoKhungDieuKhien() {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -12)
        ])

        // Chuyển Lũy kế / Realtime
        segCheDo.selectedSegmentIndex = 0
        segCheDo.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segCheDo.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 13.5, weight: .bold)], for: .selected)
        segCheDo.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 13.5, weight: .semibold)], for: .normal)
        segCheDo.addTarget(self, action: #selector(doiCheDo), for: .valueChanged)
        stack.addArrangedSubview(segCheDo)

        // Ô gõ tên Tỉnh
        let khungTim = UIView()
        khungTim.backgroundColor = BangMauBCTD.nenThePhu
        khungTim.layer.cornerRadius = 10
        khungTim.layer.borderWidth = 1.5
        khungTim.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.55).cgColor
        khungTim.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let icon = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)))
        icon.tintColor = BangMauBCTD.xanhChuDao
        icon.translatesAutoresizingMaskIntoConstraints = false
        khungTim.addSubview(icon)

        oNhapTinh.placeholder = "Gõ tên tỉnh (VD: Quảng Ngãi)..."
        oNhapTinh.font = .systemFont(ofSize: 14.5, weight: .bold)
        oNhapTinh.textColor = BangMauBCTD.chuChinh
        oNhapTinh.clearButtonMode = .whileEditing
        oNhapTinh.returnKeyType = .search
        oNhapTinh.delegate = self
        oNhapTinh.addTarget(self, action: #selector(tinhThayDoi), for: .editingChanged)
        oNhapTinh.translatesAutoresizingMaskIntoConstraints = false
        khungTim.addSubview(oNhapTinh)

        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: khungTim.leadingAnchor, constant: 12),
            icon.centerYAnchor.constraint(equalTo: khungTim.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),

            oNhapTinh.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            oNhapTinh.trailingAnchor.constraint(equalTo: khungTim.trailingAnchor, constant: -8),
            oNhapTinh.topAnchor.constraint(equalTo: khungTim.topAnchor),
            oNhapTinh.bottomAnchor.constraint(equalTo: khungTim.bottomAnchor)
        ])
        stack.addArrangedSubview(khungTim)

        // Thanh chip chọn nhanh Tỉnh
        cuonChipTinh.showsHorizontalScrollIndicator = false
        cuonChipTinh.heightAnchor.constraint(equalToConstant: 34).isActive = true
        nganChipTinh.axis = .horizontal
        nganChipTinh.spacing = 6
        nganChipTinh.translatesAutoresizingMaskIntoConstraints = false
        cuonChipTinh.addSubview(nganChipTinh)
        NSLayoutConstraint.activate([
            nganChipTinh.topAnchor.constraint(equalTo: cuonChipTinh.contentLayoutGuide.topAnchor),
            nganChipTinh.bottomAnchor.constraint(equalTo: cuonChipTinh.contentLayoutGuide.bottomAnchor),
            nganChipTinh.leadingAnchor.constraint(equalTo: cuonChipTinh.contentLayoutGuide.leadingAnchor),
            nganChipTinh.trailingAnchor.constraint(equalTo: cuonChipTinh.contentLayoutGuide.trailingAnchor),
            nganChipTinh.heightAnchor.constraint(equalTo: cuonChipTinh.frameLayoutGuide.heightAnchor)
        ])
        stack.addArrangedSubview(cuonChipTinh)

        // 3 tab con: 1. Sheet VTB | 2. Siêu thị | 3. Thi đua
        segTabCon.selectedSegmentIndex = 0
        segTabCon.selectedSegmentTintColor = BangMauBCTD.vangSang
        segTabCon.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuTrenNenVang, .font: UIFont.systemFont(ofSize: 11.5, weight: .heavy)], for: .selected)
        segTabCon.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold)], for: .normal)
        segTabCon.addTarget(self, action: #selector(doiTabCon), for: .valueChanged)
        stack.addArrangedSubview(segTabCon)

        nganChinh.addArrangedSubview(the)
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

    // MARK: - Nạp Dữ Liệu Đã Lưu
    private func napTrangThaiVaFileDaLuu() {
        let tinhLuu = UserDefaults.standard.string(forKey: Self.khoaTinhDaChon) ?? "Quảng Ngãi"
        oNhapTinh.text = tinhLuu.isEmpty ? "Quảng Ngãi" : tinhLuu
        oLinkGSheetLK.text = UserDefaults.standard.string(forKey: Self.khoaLinkGSheetLK) ?? ""
        oLinkGSheetRT.text = UserDefaults.standard.string(forKey: Self.khoaLinkGSheetRT) ?? ""

        let urlLK = Self.duongDanFileLuu(.luyKe)
        let urlRT = Self.duongDanFileLuu(.realtime)
        let tenLK = UserDefaults.standard.string(forKey: Self.khoaTenFileLK) ?? "luy_ke.xlsx"
        let tenRT = UserDefaults.standard.string(forKey: Self.khoaTenFileRT) ?? "realtime.xlsx"

        var coFile = false
        if let dataLK = try? Data(contentsOf: urlLK), !dataLK.isEmpty {
            coFile = true
            docDuLieuExcel(dataLK, tenFile: tenLK, loai: .luyKe, luuFile: false)
        }
        if let dataRT = try? Data(contentsOf: urlRT), !dataRT.isEmpty {
            coFile = true
            docDuLieuExcel(dataRT, tenFile: tenRT, loai: .realtime, luuFile: false)
        }
        if !coFile {
            veNoiDungHienTai()
        }
    }

    // MARK: - Hành Động Chọn File & Tải Google Sheet
    @objc private func bamThuGonNguon() {
        dangThuGonNguon.toggle()
        nganChiTietNguon.isHidden = dangThuGonNguon
        nutThuGonNguon.setTitle(dangThuGonNguon ? "Mở rộng ▼" : "Thu gọn ▲", for: .normal)
    }

    @objc private func bamChonFileLK() {
        loaiFileDangMoPicker = .luyKe
        moDocumentPicker()
    }

    @objc private func bamChonFileRT() {
        loaiFileDangMoPicker = .realtime
        moDocumentPicker()
    }

    private func moDocumentPicker() {
        var loaiTep: [UTType] = [.spreadsheet, .data]
        if let xlsx = UTType(filenameExtension: "xlsx") {
            loaiTep.insert(xlsx, at: 0)
        }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: loaiTep, asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        controller.dismiss(animated: true)
        guard let url = urls.first else { return }
        let tenFile = url.lastPathComponent
        let ok = url.startAccessingSecurityScopedResource()
        let data = try? Data(contentsOf: url)
        if ok { url.stopAccessingSecurityScopedResource() }

        guard let duLieu = data, !duLieu.isEmpty else {
            hienTrangThai("⚠️ Không đọc được file \(tenFile).", laLoi: true)
            return
        }
        docDuLieuExcel(duLieu, tenFile: tenFile, loai: loaiFileDangMoPicker, luuFile: true)
    }

    @objc private func bamTaiGSheetLK() {
        view.endEditing(true)
        let link = (oLinkGSheetLK.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(link, forKey: Self.khoaLinkGSheetLK)
        taiTuGoogleSheet(link: link, loai: .luyKe)
    }

    @objc private func bamTaiGSheetRT() {
        view.endEditing(true)
        let link = (oLinkGSheetRT.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(link, forKey: Self.khoaLinkGSheetRT)
        taiTuGoogleSheet(link: link, loai: .realtime)
    }

    private func chuyenLinkGSheetSangXLSX(_ raw: String) -> URL? {
        guard !raw.isEmpty else { return nil }
        if raw.contains("docs.google.com/spreadsheets/d/") {
            if let rangeD = raw.range(of: "/d/") {
                let phanSau = raw[rangeD.upperBound...]
                let sheetID = phanSau.prefix { $0 != "/" && $0 != "?" && $0 != "#" }
                if !sheetID.isEmpty {
                    return URL(string: "https://docs.google.com/spreadsheets/d/\(sheetID)/export?format=xlsx")
                }
            }
        }
        return URL(string: raw)
    }

    private func taiTuGoogleSheet(link: String, loai: LoaiFileChon) {
        guard let url = chuyenLinkGSheetSangXLSX(link) else {
            hienTrangThai("⚠️ Vui lòng dán link Google Sheet hợp lệ trước khi bấm Tải.", laLoi: true)
            return
        }
        vongQuayTai.startAnimating()
        hienTrangThai("⏳ Đang tải Google Sheet (\(loai == .luyKe ? "Lũy kế" : "Realtime"))...", laLoi: false)

        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.vongQuayTai.stopAnimating()
                if let err = error {
                    self.hienTrangThai("⚠️ Lỗi tải Google Sheet: \(err.localizedDescription)", laLoi: true)
                    return
                }
                guard let data = data, data.count > 100, data[0] == 0x50, data[1] == 0x4B else {
                    self.hienTrangThai("⚠️ Không tải được file Excel từ link này. Kiểm tra quyền chia sẻ 'Bất kỳ ai có đường liên kết đều xem được'.", laLoi: true)
                    return
                }
                let tenFile = (loai == .luyKe) ? "GoogleSheet_LuyKe.xlsx" : "GoogleSheet_Realtime.xlsx"
                self.docDuLieuExcel(data, tenFile: tenFile, loai: loai, luuFile: true)
            }
        }.resume()
    }

    private func docDuLieuExcel(_ data: Data, tenFile: String, loai: LoaiFileChon, luuFile: Bool) {
        if luuFile {
            try? data.write(to: Self.duongDanFileLuu(loai), options: .atomic)
            UserDefaults.standard.set(tenFile, forKey: loai == .luyKe ? Self.khoaTenFileLK : Self.khoaTenFileRT)
        }
        vongQuayTai.startAnimating()
        hienTrangThai("⏳ Đang đọc \(tenFile)...", laLoi: false)

        let cheDo: CheDoDuLieuVTB = (loai == .luyKe) ? .luyKe : .realtime
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let ketQua = try BoPhanTichExcelThiDuaTinh.phanTich(data: data, tenFile: tenFile, cheDo: cheDo)
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.vongQuayTai.stopAnimating()
                    if loai == .luyKe {
                        self.duLieuLK = ketQua
                        self.nhanFileLK.text = "✅ Lũy kế: \(tenFile) (\(ketQua.sieuThi.count) ST)"
                        self.nhanFileLK.textColor = BangMauBCTD.xanhDatChu
                    } else {
                        self.duLieuRT = ketQua
                        self.nhanFileRT.text = "✅ Realtime: \(tenFile) (\(ketQua.sieuThi.count) ST)"
                        self.nhanFileRT.textColor = BangMauBCTD.xanhDatChu
                    }
                    if luuFile {
                        self.cheDoHienTai = cheDo
                        self.segCheDo.selectedSegmentIndex = cheDo.rawValue
                    }
                    self.hienTrangThai("✅ Đã nạp \(tenFile) (\(ketQua.vtbTinh.count) tỉnh, \(ketQua.sieuThi.count) siêu thị).", laLoi: false)
                    self.capNhatChipTinh()
                    self.veNoiDungHienTai()
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.vongQuayTai.stopAnimating()
                    self.hienTrangThai("⚠️ Lỗi đọc file \(tenFile): \(error.localizedDescription)", laLoi: true)
                }
            }
        }
    }

    private func hienTrangThai(_ text: String, laLoi: Bool) {
        nhanTrangThaiNguon.text = text
        nhanTrangThaiNguon.textColor = laLoi ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhDatChu
        nhanTrangThaiNguon.isHidden = false
    }

    // MARK: - Điều Khiển Chế Độ / Tỉnh / Tab Con
    @objc private func doiCheDo() {
        cheDoHienTai = CheDoDuLieuVTB(rawValue: segCheDo.selectedSegmentIndex) ?? .luyKe
        capNhatChipTinh()
        veNoiDungHienTai()
    }

    @objc private func doiTabCon() {
        tabConHienTai = TabCon(rawValue: segTabCon.selectedSegmentIndex) ?? .vtb
        veNoiDungHienTai()
    }

    @objc private func tinhThayDoi() {
        let ten = (oNhapTinh.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !ten.isEmpty {
            UserDefaults.standard.set(ten, forKey: Self.khoaTinhDaChon)
        }
        capNhatChipTinh()
        veNoiDungHienTai()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        if textField == oLinkGSheetLK {
            UserDefaults.standard.set(textField.text ?? "", forKey: Self.khoaLinkGSheetLK)
        } else if textField == oLinkGSheetRT {
            UserDefaults.standard.set(textField.text ?? "", forKey: Self.khoaLinkGSheetRT)
        }
        return true
    }

    private var duLieuDangXem: DuLieuFileThiDuaTinh? {
        cheDoHienTai == .luyKe ? duLieuLK : duLieuRT
    }

    private var tuKhoaTinhHienTai: String {
        let t = (oNhapTinh.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Quảng Ngãi" : t
    }

    private func capNhatChipTinh() {
        nganChipTinh.arrangedSubviews.forEach {
            nganChipTinh.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let dsTinh = duLieuDangXem?.danhSachTinh ?? ["Quảng Ngãi", "Quảng Nam", "Đà Nẵng", "Bình Định", "Thành phố Huế", "Kon Tum", "Gia Lai"]
        let dangChon = tuKhoaTinhHienTai

        for tinh in dsTinh {
            let laDangChon = BoPhanTichExcelThiDuaTinh.khopTinh(tinh, tuKhoa: dangChon)
            let btn = UIButton(type: .system)
            btn.setTitle(tinh, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: laDangChon ? .heavy : .semibold)
            btn.backgroundColor = laDangChon ? BangMauBCTD.xanhChuDao : BangMauBCTD.nenThePhu
            btn.setTitleColor(laDangChon ? .white : BangMauBCTD.chuChinh, for: .normal)
            btn.layer.cornerRadius = 15
            btn.layer.borderWidth = 1
            btn.layer.borderColor = (laDangChon ? BangMauBCTD.xanhChuDao : BangMauBCTD.vienThe).cgColor
            btn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
            btn.accessibilityLabel = tinh
            btn.addTarget(self, action: #selector(bamChipTinh(_:)), for: .touchUpInside)
            nganChipTinh.addArrangedSubview(btn)
        }
    }

    @objc private func bamChipTinh(_ sender: UIButton) {
        guard let tinh = sender.accessibilityLabel else { return }
        oNhapTinh.text = tinh
        UserDefaults.standard.set(tinh, forKey: Self.khoaTinhDaChon)
        view.endEditing(true)
        capNhatChipTinh()
        veNoiDungHienTai()
    }

    // MARK: - Vẽ Nội Dung Theo Tab Con
    private func veNoiDungHienTai() {
        nganNoiDung.arrangedSubviews.forEach {
            nganNoiDung.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard let dl = duLieuDangXem else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có file Excel \(cheDoHienTai.tenHienThi)",
                noiDung: "Bấm nút “Nhập Excel \(cheDoHienTai.tenHienThi)” hoặc dán link Google Sheet ở phía trên để bắt đầu phân tích Sheet VTB, Siêu thị và Thi đua."
            ))
            return
        }

        switch tabConHienTai {
        case .vtb:
            veTabVTB(dl)
        case .xepHangTinh:
            veTabXepHang7Tinh(dl)
        case .sieuThi:
            veTabSieuThi(dl)
        case .thiDua:
            veTabThiDua(dl)
        }
    }

    // MARK: - TAB 1: SHEET VTB (TỔNG TỈNH + KÊNH TGD, ĐMX, ĐMS)
    private func veTabVTB(_ dl: DuLieuFileThiDuaTinh) {
        let tuKhoa = tuKhoaTinhHienTai
        guard let dongTinh = dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }) else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không tìm thấy tỉnh “\(tuKhoa)” trong Sheet VTB",
                noiDung: "Các tỉnh có trong file: \(dl.danhSachTinh.joined(separator: ", "))"
            ))
            return
        }

        let kenhThuTu = ["TGD", "ĐMX", "ĐMS"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: dongTinh.tinh) }
            .sorted { a, b in
                let ia = kenhThuTu.firstIndex(of: a.kenh.uppercased()) ?? 99
                let ib = kenhThuTu.firstIndex(of: b.kenh.uppercased()) ?? 99
                return ia < ib
            }

        // Hàng nút Copy Text & Xuất Ảnh VTB
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy Text VTB", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyVTB), for: .touchUpInside)

        let nutAnh = taoNutChinh(tieuDe: "🖼️ Xuất Ảnh VTB", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutAnh.addTarget(self, action: #selector(bamXuatAnhVTB), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutCopy, nutAnh])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        nganNoiDung.addArrangedSubview(hangNut)

        // Thẻ Tổng Tỉnh
        nganNoiDung.addArrangedSubview(taoTheVTB(
            tieuDe: "\(dongTinh.tinh.uppercased())  •  SL shop: \(dongTinh.slShop)",
            phuDe: "\(dl.cheDo.tenHienThi) • \(dl.thoiGianBaoCao.isEmpty ? dl.tenFile : dl.thoiGianBaoCao)",
            mauHeader: BangMauBCTD.xanhChuDao,
            nhanCot: dl.nhanCotVTB,
            targetThuc: dongTinh.targetThuc,
            dtThuc: dongTinh.dtThuc,
            dkThuc: dongTinh.dkHTThuc,
            targetQD: dongTinh.targetQD,
            dtQD: dongTinh.dtQD,
            dkQD: dongTinh.dkHTQD
        ))

        // 3 Thẻ Kênh: TGD, ĐMX, ĐMS
        for k in cacKenh {
            let mau: UIColor
            switch k.kenh.uppercased() {
            case "TGD": mau = UIColor(red: 0.78, green: 0.52, blue: 0.0, alpha: 1.0)
            case "ĐMX", "DMX": mau = UIColor(red: 0.02, green: 0.38, blue: 0.78, alpha: 1.0)
            default: mau = UIColor(red: 0.07, green: 0.52, blue: 0.44, alpha: 1.0)
            }
            nganNoiDung.addArrangedSubview(taoTheVTB(
                tieuDe: "* Kênh \(k.kenh)",
                phuDe: k.tinh,
                mauHeader: mau,
                nhanCot: dl.nhanCotVTB,
                targetThuc: k.targetThuc,
                dtThuc: k.dtThuc,
                dkThuc: k.dkHTThuc,
                targetQD: k.targetQD,
                dtQD: k.dtQD,
                dkQD: k.dkHTQD
            ))
        }
    }

    private func taoTheVTB(
        tieuDe: String,
        phuDe: String,
        mauHeader: UIColor,
        nhanCot: NhanCotVTB,
        targetThuc: Double,
        dtThuc: Double,
        dkThuc: Double,
        targetQD: Double,
        dtQD: Double,
        dkQD: Double
    ) -> UIView {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true

        let header = UIView()
        header.backgroundColor = mauHeader
        header.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(header)

        let lbTitle = UILabel()
        lbTitle.text = tieuDe
        lbTitle.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbTitle.textColor = .white
        lbTitle.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbTitle)

        let lbSub = UILabel()
        lbSub.text = phuDe
        lbSub.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbSub.textColor = UIColor.white.withAlphaComponent(0.88)
        lbSub.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbSub)

        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 8
        grid.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(grid)

        func taoO(nhan: String, giaTri: String, mauGiaTri: UIColor) -> UIView {
            let box = UIView()
            box.backgroundColor = BangMauBCTD.nenThePhu
            box.layer.cornerRadius = 9
            let l1 = UILabel()
            l1.text = nhan
            l1.font = .systemFont(ofSize: 11, weight: .semibold)
            l1.textColor = BangMauBCTD.chuPhu
            l1.numberOfLines = 2
            let l2 = UILabel()
            l2.text = giaTri
            l2.font = .systemFont(ofSize: 16.5, weight: .heavy)
            l2.textColor = mauGiaTri
            let st = UIStackView(arrangedSubviews: [l1, l2])
            st.axis = .vertical
            st.spacing = 3
            st.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
                st.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 9),
                st.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -9),
                st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8)
            ])
            return box
        }

        let hang1 = UIStackView(arrangedSubviews: [
            taoO(nhan: nhanCot.targetThuc, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(targetThuc), mauGiaTri: BangMauBCTD.chuChinh),
            taoO(nhan: nhanCot.dtThuc, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(dtThuc), mauGiaTri: BangMauBCTD.xanhChuDaoDam),
            taoO(nhan: nhanCot.dkHTThuc, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(dkThuc), mauGiaTri: dkThuc >= 1.0 ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu)
        ])
        hang1.axis = .horizontal
        hang1.spacing = 8
        hang1.distribution = .fillEqually

        let hang2 = UIStackView(arrangedSubviews: [
            taoO(nhan: nhanCot.targetQD, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(targetQD), mauGiaTri: BangMauBCTD.chuChinh),
            taoO(nhan: nhanCot.dtQD, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(dtQD), mauGiaTri: BangMauBCTD.xanhChuDaoDam),
            taoO(nhan: nhanCot.dkHTQD, giaTri: BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(dkQD), mauGiaTri: dkQD >= 1.0 ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu)
        ])
        hang2.axis = .horizontal
        hang2.spacing = 8
        hang2.distribution = .fillEqually

        grid.addArrangedSubview(hang1)
        grid.addArrangedSubview(hang2)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: the.topAnchor),
            header.leadingAnchor.constraint(equalTo: the.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: the.trailingAnchor),

            lbTitle.topAnchor.constraint(equalTo: header.topAnchor, constant: 10),
            lbTitle.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
            lbTitle.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),

            lbSub.topAnchor.constraint(equalTo: lbTitle.bottomAnchor, constant: 2),
            lbSub.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
            lbSub.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),
            lbSub.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -9),

            grid.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            grid.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 10),
            grid.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
            grid.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])

        return the
    }

    @objc private func bamCopyVTB() {
        guard let dl = duLieuDangXem,
              let d = dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }) else { return }
        let kenhThuTu = ["TGD", "ĐMX", "ĐMS"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: d.tinh) }
            .sorted { (kenhThuTu.firstIndex(of: $0.kenh.uppercased()) ?? 99) < (kenhThuTu.firstIndex(of: $1.kenh.uppercased()) ?? 99) }

        let nc = dl.nhanCotVTB
        var lines: [String] = [
            "\(d.tinh) (\(dl.cheDo.tenHienThi)\(dl.thoiGianBaoCao.isEmpty ? "" : " - \(dl.thoiGianBaoCao)"))",
            "SL shop: \(d.slShop)",
            "\(nc.targetThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.targetThuc))",
            "\(nc.dtThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.dtThuc))",
            "\(nc.dkHTThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc))",
            "\(nc.targetQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.targetQD))",
            "\(nc.dtQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.dtQD))",
            "\(nc.dkHTQD): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD))"
        ]
        for k in cacKenh {
            lines.append("")
            lines.append("* Kênh \(k.kenh):")
            lines.append("\(nc.targetThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.targetThuc))")
            lines.append("\(nc.dtThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.dtThuc))")
            lines.append("\(nc.dkHTThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(k.dkHTThuc))")
            lines.append("\(nc.targetQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.targetQD))")
            lines.append("\(nc.dtQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.dtQD))")
            lines.append("\(nc.dkHTQD): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(k.dkHTQD))")
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy báo cáo VTB \(d.tinh)!")
    }

    @objc private func bamXuatAnhVTB() {
        guard let dl = duLieuDangXem,
              let d = dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }) else { return }
        let kenhThuTu = ["TGD", "ĐMX", "ĐMS"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: d.tinh) }
            .sorted { (kenhThuTu.firstIndex(of: $0.kenh.uppercased()) ?? 99) < (kenhThuTu.firstIndex(of: $1.kenh.uppercased()) ?? 99) }
        let img = BoVeAnhThiDuaTinh.veAnhVTBTinh(dongTinh: d, cacKenh: cacKenh, nhanCot: dl.nhanCotVTB, cheDo: dl.cheDo, thoiGian: dl.thoiGianBaoCao)
        chiaSeAnh(img)
    }

    // MARK: - TAB 2: XẾP HẠNG 7 TỈNH VTB (CHỈ HIỂN THỊ % HOÀN THÀNH, KHÔNG HIỂN THỊ SỐ CHI TIẾT)
    private func danhSach7TinhSapXep(_ dl: DuLieuFileThiDuaTinh) -> [DongVTBTinh] {
        dl.vtbTinh.sorted { a, b in
            if xepHang7TinhTheoQD {
                if a.dkHTQD != b.dkHTQD { return a.dkHTQD > b.dkHTQD }
                return a.dkHTThuc > b.dkHTThuc
            } else {
                if a.dkHTThuc != b.dkHTThuc { return a.dkHTThuc > b.dkHTThuc }
                return a.dkHTQD > b.dkHTQD
            }
        }
    }

    private func veTabXepHang7Tinh(_ dl: DuLieuFileThiDuaTinh) {
        let dsSapXep = danhSach7TinhSapXep(dl)
        guard !dsSapXep.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có dữ liệu 7 tỉnh trong Sheet VTB",
                noiDung: "Vui lòng kiểm tra file Excel có chứa bảng tổng hợp tỉnh ở sheet VTB."
            ))
            return
        }

        // Nút Copy & Xuất ảnh XH 7 tỉnh
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy XH 7 Tỉnh", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyXH7Tinh), for: .touchUpInside)

        let nutAnh = taoNutChinh(tieuDe: "🖼️ Xuất Ảnh XH 7 Tỉnh", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutAnh.addTarget(self, action: #selector(bamXuatAnhXH7Tinh), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutCopy, nutAnh])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        nganNoiDung.addArrangedSubview(hangNut)

        // Chọn tiêu chí xếp hạng (% HT Thực / % HT QĐ)
        let segTieuChi = UISegmentedControl(items: ["Xếp theo % HT Thực", "Xếp theo % HT QĐ"])
        segTieuChi.selectedSegmentIndex = xepHang7TinhTheoQD ? 1 : 0
        segTieuChi.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segTieuChi.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12.5, weight: .bold)], for: .selected)
        segTieuChi.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12.5, weight: .semibold)], for: .normal)
        segTieuChi.addTarget(self, action: #selector(doiTieuChiXH7Tinh(_:)), for: .valueChanged)
        nganNoiDung.addArrangedSubview(segTieuChi)

        // Bảng xếp hạng 7 tỉnh (chỉ % hoàn thành)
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

        // Header bảng
        let header = UIView()
        header.backgroundColor = BangMauBCTD.xanhChuDao

        let lbH1 = UILabel()
        lbH1.text = "HẠNG"
        lbH1.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH1.textColor = .white
        lbH1.textAlignment = .center
        lbH1.widthAnchor.constraint(equalToConstant: 44).isActive = true

        let lbH2 = UILabel()
        lbH2.text = "TỈNH / TP (\(dl.cheDo.tenHienThi.uppercased()))"
        lbH2.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH2.textColor = .white

        let lbH3 = UILabel()
        lbH3.text = "% HT THỰC"
        lbH3.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH3.textColor = BangMauBCTD.vangSang
        lbH3.textAlignment = .right
        lbH3.widthAnchor.constraint(equalToConstant: 74).isActive = true

        let lbH4 = UILabel()
        lbH4.text = "% HT QĐ"
        lbH4.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH4.textColor = BangMauBCTD.vangSang
        lbH4.textAlignment = .right
        lbH4.widthAnchor.constraint(equalToConstant: 70).isActive = true

        let hangH = UIStackView(arrangedSubviews: [lbH1, lbH2, lbH3, lbH4])
        hangH.axis = .horizontal
        hangH.spacing = 6
        hangH.alignment = .center
        hangH.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(hangH)
        NSLayoutConstraint.activate([
            hangH.topAnchor.constraint(equalTo: header.topAnchor, constant: 10),
            hangH.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 10),
            hangH.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -10),
            hangH.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -10)
        ])
        st.addArrangedSubview(header)

        let tuKhoa = tuKhoaTinhHienTai
        let maxPct = max(1.0, dsSapXep.map { xepHang7TinhTheoQD ? $0.dkHTQD : $0.dkHTThuc }.max() ?? 1.0)

        for (idx, d) in dsSapXep.enumerated() {
            let laChon = BoPhanTichExcelThiDuaTinh.khopTinh(d.tinh, tuKhoa: tuKhoa)
            let dong = UIView()
            dong.backgroundColor = laChon ? BangMauBCTD.vangKhaNenDong : (idx % 2 == 0 ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu)

            let lbHang = UILabel()
            if idx == 0 { lbHang.text = "🥇 1" }
            else if idx == 1 { lbHang.text = "🥈 2" }
            else if idx == 2 { lbHang.text = "🥉 3" }
            else { lbHang.text = "#\(idx + 1)" }
            lbHang.font = .systemFont(ofSize: 13, weight: .heavy)
            lbHang.textColor = idx < 3 ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuPhu
            lbHang.textAlignment = .center
            lbHang.widthAnchor.constraint(equalToConstant: 44).isActive = true

            let lbTinh = UILabel()
            lbTinh.text = laChon ? "\(d.tinh) 👈" : d.tinh
            lbTinh.font = .systemFont(ofSize: 14, weight: laChon ? .heavy : .bold)
            lbTinh.textColor = laChon ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuChinh
            lbTinh.numberOfLines = 1

            let lbThuc = UILabel()
            lbThuc.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc)
            lbThuc.font = .systemFont(ofSize: 14.5, weight: .heavy)
            lbThuc.textColor = d.dkHTThuc >= 1.0 ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu
            lbThuc.textAlignment = .right
            lbThuc.widthAnchor.constraint(equalToConstant: 74).isActive = true

            let lbQD = UILabel()
            lbQD.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD)
            lbQD.font = .systemFont(ofSize: 14.5, weight: .heavy)
            lbQD.textColor = d.dkHTQD >= 1.0 ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu
            lbQD.textAlignment = .right
            lbQD.widthAnchor.constraint(equalToConstant: 70).isActive = true

            let hangTren = UIStackView(arrangedSubviews: [lbHang, lbTinh, lbThuc, lbQD])
            hangTren.axis = .horizontal
            hangTren.spacing = 6
            hangTren.alignment = .center

            // Thanh tiến độ trực quan theo tiêu chí xếp hạng
            let giaTriThanh = xepHang7TinhTheoQD ? d.dkHTQD : d.dkHTThuc
            let thanhNen = UIView()
            thanhNen.backgroundColor = UIColor.black.withAlphaComponent(0.07)
            thanhNen.layer.cornerRadius = 3
            thanhNen.heightAnchor.constraint(equalToConstant: 5).isActive = true

            let thanhDay = UIView()
            thanhDay.backgroundColor = giaTriThanh >= 1.0 ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu
            thanhDay.layer.cornerRadius = 3
            thanhDay.translatesAutoresizingMaskIntoConstraints = false
            thanhNen.addSubview(thanhDay)
            let ratio = CGFloat(min(1.0, max(0.02, giaTriThanh / maxPct)))
            NSLayoutConstraint.activate([
                thanhDay.topAnchor.constraint(equalTo: thanhNen.topAnchor),
                thanhDay.bottomAnchor.constraint(equalTo: thanhNen.bottomAnchor),
                thanhDay.leadingAnchor.constraint(equalTo: thanhNen.leadingAnchor),
                thanhDay.widthAnchor.constraint(equalTo: thanhNen.widthAnchor, multiplier: ratio)
            ])

            let cot = UIStackView(arrangedSubviews: [hangTren, thanhNen])
            cot.axis = .vertical
            cot.spacing = 6
            cot.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(cot)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                cot.topAnchor.constraint(equalTo: dong.topAnchor, constant: 10),
                cot.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 10),
                cot.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                cot.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -10),

                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])

            st.addArrangedSubview(dong)
        }

        nganNoiDung.addArrangedSubview(the)
    }

    @objc private func doiTieuChiXH7Tinh(_ sender: UISegmentedControl) {
        xepHang7TinhTheoQD = (sender.selectedSegmentIndex == 1)
        veNoiDungHienTai()
    }

    @objc private func bamCopyXH7Tinh() {
        guard let dl = duLieuDangXem else { return }
        let ds = danhSach7TinhSapXep(dl)
        guard !ds.isEmpty else { return }
        let tieuChi = xepHang7TinhTheoQD ? "% HT QĐ" : "% HT Thực"
        var lines: [String] = [
            "🏆 XẾP HẠNG \(ds.count) TỈNH VTB — \(dl.cheDo.tenHienThi.uppercased())\(dl.thoiGianBaoCao.isEmpty ? "" : " (\(dl.thoiGianBaoCao))")",
            "(Xếp theo \(tieuChi) • Chỉ hiển thị % hoàn thành)"
        ]
        for (i, d) in ds.enumerated() {
            let pThuc = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc)
            let pQD = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD)
            lines.append("#\(i + 1) \(d.tinh): HT Thực \(pThuc) | HT QĐ \(pQD)")
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy bảng xếp hạng 7 tỉnh!")
    }

    @objc private func bamXuatAnhXH7Tinh() {
        guard let dl = duLieuDangXem else { return }
        let ds = danhSach7TinhSapXep(dl)
        guard !ds.isEmpty else { return }
        let img = BoVeAnhThiDuaTinh.veAnhXepHang7Tinh(
            dsTinh: ds,
            tinhDangChon: tuKhoaTinhHienTai,
            nhanCot: dl.nhanCotVTB,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            xepTheoQD: xepHang7TinhTheoQD
        )
        chiaSeAnh(img)
    }

    // MARK: - TAB 2: SHEET SIÊU THỊ (FULL ST THEO TỈNH -> 1 HÌNH TOP / BOTTOM THEO KÊNH)
    private func veTabSieuThi(_ dl: DuLieuFileThiDuaTinh) {
        let tuKhoa = tuKhoaTinhHienTai
        let dsFull = dl.sieuThi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }

        guard !dsFull.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không có dữ liệu siêu thị cho “\(tuKhoa)”",
                noiDung: "Kiểm tra lại tên tỉnh hoặc file Excel có chứa sheet Sieuthi / RT_DTHU."
            ))
            return
        }

        let tenTinhChuan = dsFull.first?.tinh ?? tuKhoa
        let dsLoc: [DongSieuThiTinh]
        switch boLocSTHienTai {
        case .tatCa: dsLoc = dsFull
        case .top35: dsLoc = dsFull.filter { $0.loaiXepHang == .top }
        case .bot35: dsLoc = dsFull.filter { $0.loaiXepHang == .bottom }
        }

        let soTop = dsFull.filter { $0.loaiXepHang == .top }.count
        let soBot = dsFull.filter { $0.loaiXepHang == .bottom }.count
        let soGiua = dsFull.count - soTop - soBot

        // Bộ lọc nhanh Tất cả / Top 35% / Bot 35%
        let segLoc = UISegmentedControl(items: ["Full (\(dsFull.count))", "Top 35% (\(soTop))", "Bot 35% (\(soBot))"])
        segLoc.selectedSegmentIndex = boLocSTHienTai.rawValue
        segLoc.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segLoc.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12.5, weight: .bold)], for: .selected)
        segLoc.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12.5, weight: .semibold)], for: .normal)
        segLoc.addTarget(self, action: #selector(doiBoLocST(_:)), for: .valueChanged)
        nganNoiDung.addArrangedSubview(segLoc)

        // Render ra 1 hình FULL siêu thị của tỉnh theo kênh
        let anh = BoVeAnhThiDuaTinh.veAnhSieuThiTheoKenh(
            tinh: tenTinhChuan,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            sieuThi: dsLoc.isEmpty ? dsFull : dsLoc,
            coCotDK111: dl.coCotDK111
        )
        anhSieuThiHienTai = anh

        // Hàng nút Lưu ảnh & Chia sẻ ảnh
        let nutLuu = taoNutChinh(tieuDe: "💾 Lưu Ảnh Vào Máy", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutLuu.addTarget(self, action: #selector(bamLuuAnhSieuThi), for: .touchUpInside)

        let nutShare = taoNutChinh(tieuDe: "📤 Chia Sẻ Ảnh (Zalo/LINE)", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutShare.addTarget(self, action: #selector(bamChiaSeAnhSieuThi), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutLuu, nutShare])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        nganNoiDung.addArrangedSubview(hangNut)

        // Thẻ xem trước 1 hình tổng hợp (chạm để phóng to)
        let theAnh = UIView()
        theAnh.backgroundColor = BangMauBCTD.nenThe
        theAnh.layer.cornerRadius = 14
        theAnh.layer.borderWidth = 1.2
        theAnh.layer.borderColor = BangMauBCTD.vienThe.cgColor
        theAnh.clipsToBounds = true

        let lbGhiChu = UILabel()
        lbGhiChu.text = "🖼️ 1 Hình tổng hợp Full \(dsLoc.count) ST \(tenTinhChuan) (Top: \(soTop) • Giữa: \(soGiua) • Bot: \(soBot)) — Chạm ảnh để phóng to"
        lbGhiChu.font = .systemFont(ofSize: 12, weight: .bold)
        lbGhiChu.textColor = BangMauBCTD.xanhChuDaoDam
        lbGhiChu.numberOfLines = 0
        lbGhiChu.translatesAutoresizingMaskIntoConstraints = false
        theAnh.addSubview(lbGhiChu)

        let imgView = UIImageView(image: anh)
        imgView.contentMode = .scaleAspectFit
        imgView.isUserInteractionEnabled = true
        imgView.layer.cornerRadius = 8
        imgView.clipsToBounds = true
        imgView.translatesAutoresizingMaskIntoConstraints = false
        let tap = UITapGestureRecognizer(target: self, action: #selector(bamPhongToAnhST))
        imgView.addGestureRecognizer(tap)
        theAnh.addSubview(imgView)

        let tyLe = anh.size.height / max(1, anh.size.width)
        NSLayoutConstraint.activate([
            lbGhiChu.topAnchor.constraint(equalTo: theAnh.topAnchor, constant: 10),
            lbGhiChu.leadingAnchor.constraint(equalTo: theAnh.leadingAnchor, constant: 12),
            lbGhiChu.trailingAnchor.constraint(equalTo: theAnh.trailingAnchor, constant: -12),

            imgView.topAnchor.constraint(equalTo: lbGhiChu.bottomAnchor, constant: 8),
            imgView.leadingAnchor.constraint(equalTo: theAnh.leadingAnchor, constant: 8),
            imgView.trailingAnchor.constraint(equalTo: theAnh.trailingAnchor, constant: -8),
            imgView.bottomAnchor.constraint(equalTo: theAnh.bottomAnchor, constant: -10),
            imgView.heightAnchor.constraint(equalTo: imgView.widthAnchor, multiplier: tyLe)
        ])
        nganNoiDung.addArrangedSubview(theAnh)
    }

    @objc private func doiBoLocST(_ sender: UISegmentedControl) {
        boLocSTHienTai = BoLocSieuThi(rawValue: sender.selectedSegmentIndex) ?? .tatCa
        veNoiDungHienTai()
    }

    @objc private func bamLuuAnhSieuThi() {
        guard let anh = anhSieuThiHienTai else { return }
        UIImageWriteToSavedPhotosAlbum(anh, self, #selector(ketQuaLuuAnh(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc private func ketQuaLuuAnh(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer) {
        if let err = error {
            hienToast("⚠️ Lỗi lưu ảnh: \(err.localizedDescription)")
        } else {
            hienToast("✅ Đã lưu ảnh Siêu thị vào Thư viện ảnh!")
        }
    }

    @objc private func bamChiaSeAnhSieuThi() {
        guard let anh = anhSieuThiHienTai else { return }
        chiaSeAnh(anh)
    }

    @objc private func bamPhongToAnhST() {
        guard let anh = anhSieuThiHienTai else { return }
        let vc = ManHinhXemAnhPhongToVTB(anh: anh)
        present(vc, animated: true)
    }

    // MARK: - TAB 3: SHEET THI ĐUA (XẾP HẠNG NHÓM + CẢNH BÁO ≥70% / <50% / 0% + BẢNG % HT)
    private func timThongTinThiDua(_ dl: DuLieuFileThiDuaTinh) -> (tinh: DongThiDuaTinh, nhomSorted: [DongThiDuaTinh], hang: Int)? {
        let tuKhoa = tuKhoaTinhHienTai
        for nhom in dl.nhomThiDua {
            if let tinh = nhom.cacTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }) {
                let sorted = nhom.cacTinh.sorted { a, b in
                    if a.soMonDat != b.soMonDat { return a.soMonDat > b.soMonDat }
                    return a.trungBinhPhanTram > b.trungBinhPhanTram
                }
                let hang = (sorted.firstIndex(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tinh.tinh) }) ?? 0) + 1
                return (tinh, sorted, hang)
            }
        }
        return nil
    }

    private func veTabThiDua(_ dl: DuLieuFileThiDuaTinh) {
        guard let info = timThongTinThiDua(dl) else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không tìm thấy tỉnh “\(tuKhoaTinhHienTai)” trong Sheet Thi đua",
                noiDung: "Kiểm tra lại tên tỉnh hoặc file Excel có chứa sheet Thidua / THIDUA."
            ))
            return
        }

        let tinh = info.tinh
        let nhomSorted = info.nhomSorted
        let hang = info.hang
        let tongNhom = nhomSorted.count

        // Nút Copy cảnh báo & Xuất ảnh Thi đua
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy Cảnh Báo Thi Đua", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyThiDua), for: .touchUpInside)

        let nutAnh = taoNutChinh(tieuDe: "🖼️ Xuất Ảnh Thi Đua", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutAnh.addTarget(self, action: #selector(bamXuatAnhThiDua), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutCopy, nutAnh])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        nganNoiDung.addArrangedSubview(hangNut)

        // 1. Thẻ cảnh báo xếp hạng trong Nhóm
        let mauHang: UIColor
        let iconHang: String
        if hang == 1 {
            mauHang = BangMauBCTD.xanhDatChu
            iconHang = "🏆"
        } else if hang == tongNhom {
            mauHang = BangMauBCTD.doYeuChu
            iconHang = "🚨"
        } else {
            mauHang = BangMauBCTD.vangKhaChu
            iconHang = "⚠️"
        }

        let theHang = UIView()
        theHang.backgroundColor = mauHang.withAlphaComponent(0.10)
        theHang.layer.cornerRadius = 14
        theHang.layer.borderWidth = 1.8
        theHang.layer.borderColor = mauHang.cgColor

        let stHang = UIStackView()
        stHang.axis = .vertical
        stHang.spacing = 6
        stHang.translatesAutoresizingMaskIntoConstraints = false
        theHang.addSubview(stHang)
        NSLayoutConstraint.activate([
            stHang.topAnchor.constraint(equalTo: theHang.topAnchor, constant: 12),
            stHang.leadingAnchor.constraint(equalTo: theHang.leadingAnchor, constant: 12),
            stHang.trailingAnchor.constraint(equalTo: theHang.trailingAnchor, constant: -12),
            stHang.bottomAnchor.constraint(equalTo: theHang.bottomAnchor, constant: -12)
        ])

        let lbHangTitle = UILabel()
        lbHangTitle.text = "\(iconHang) \(tinh.tenNhom): \(tinh.tinh.uppercased()) ĐANG XẾP HẠNG \(hang)/\(tongNhom) TỈNH"
        lbHangTitle.font = .systemFont(ofSize: 15, weight: .heavy)
        lbHangTitle.textColor = mauHang
        lbHangTitle.numberOfLines = 0
        stHang.addArrangedSubview(lbHangTitle)

        let lbHangSub = UILabel()
        lbHangSub.text = "Đạt \(tinh.nhDatText) môn thi đua (\(dl.cheDo.tenHienThi))"
        lbHangSub.font = .systemFont(ofSize: 13, weight: .bold)
        lbHangSub.textColor = BangMauBCTD.chuChinh
        stHang.addArrangedSubview(lbHangSub)

        for (idx, item) in nhomSorted.enumerated() {
            let laMinh = BoPhanTichExcelThiDuaTinh.khopTinh(item.tinh, tuKhoa: tinh.tinh)
            let lb = UILabel()
            lb.text = "  #\(idx + 1)  \(item.tinh) — Đạt \(item.nhDatText) môn\(laMinh ? "  👈" : "")"
            lb.font = .systemFont(ofSize: 13, weight: laMinh ? .heavy : .semibold)
            lb.textColor = laMinh ? mauHang : BangMauBCTD.chuPhu
            stHang.addArrangedSubview(lb)
        }
        nganNoiDung.addArrangedSubview(theHang)

        // Phân loại các môn
        let monDat = tinh.cacMon.filter { $0.phanTram >= 1.0 }.sorted { $0.phanTram > $1.phanTram }
        let monKeo = tinh.cacMon.filter { $0.phanTram >= 0.70 && $0.phanTram < 1.0 }.sorted { $0.phanTram > $1.phanTram }
        let mon0 = tinh.cacMon.filter { $0.phanTram <= 0.00001 }
        let monDuoi50 = tinh.cacMon.filter { $0.phanTram > 0.00001 && $0.phanTram < 0.50 }.sorted { $0.phanTram < $1.phanTram }

        // 2. Cảnh báo môn từ 70% trở lên cần tập trung kéo môn
        nganNoiDung.addArrangedSubview(taoTheCanhBaoMon(
            tieuDe: "🔥 Cần tập trung kéo môn (70% – <100%): \(monKeo.count) môn",
            phuDe: "Đã đạt ≥100%: \(monDat.count) môn (\(monDat.map { $0.tenMon }.joined(separator: ", ")))",
            cacMon: monKeo,
            mauChu: BangMauBCTD.vangKhaChu,
            mauNen: BangMauBCTD.vangKhaNenDong
        ))

        // 3. Cảnh báo môn 0%
        nganNoiDung.addArrangedSubview(taoTheCanhBaoMon(
            tieuDe: "🚨 Cảnh báo môn 0% (Chưa có số): \(mon0.count) môn",
            phuDe: mon0.isEmpty ? "Tốt! Không có môn nào 0%." : "Cần kiểm tra và đẩy số ngay lập tức.",
            cacMon: mon0,
            mauChu: BangMauBCTD.doYeuChu,
            mauNen: BangMauBCTD.doYeuNenDong
        ))

        // 4. Cảnh báo môn dưới 50% (>0% - <50%)
        nganNoiDung.addArrangedSubview(taoTheCanhBaoMon(
            tieuDe: "⚠️ Cảnh báo môn dưới 50% (>0% – <50%): \(monDuoi50.count) môn",
            phuDe: monDuoi50.isEmpty ? "Không có môn nào dưới 50%." : "Các môn đang chậm tiến độ mạnh:",
            cacMon: monDuoi50,
            mauChu: UIColor(red: 0.78, green: 0.16, blue: 0.12, alpha: 1.0),
            mauNen: UIColor(red: 1.0, green: 0.94, blue: 0.93, alpha: 1.0)
        ))

        // 5. Bảng hiển thị % hoàn thành theo môn thi đua (Chỉ tỉnh đang chọn)
        nganNoiDung.addArrangedSubview(taoBangMonThiDua(tinh: tinh))
    }

    private func taoTheCanhBaoMon(
        tieuDe: String,
        phuDe: String,
        cacMon: [MonThiDuaTinh],
        mauChu: UIColor,
        mauNen: UIColor
    ) -> UIView {
        let the = UIView()
        the.backgroundColor = mauNen
        the.layer.cornerRadius = 12
        the.layer.borderWidth = 1.2
        the.layer.borderColor = mauChu.withAlphaComponent(0.45).cgColor

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 6
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 10),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 12),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -12),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])

        let lb1 = UILabel()
        lb1.text = tieuDe
        lb1.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lb1.textColor = mauChu
        lb1.numberOfLines = 0
        st.addArrangedSubview(lb1)

        if !phuDe.isEmpty {
            let lb2 = UILabel()
            lb2.text = phuDe
            lb2.font = .systemFont(ofSize: 12, weight: .semibold)
            lb2.textColor = BangMauBCTD.chuPhu
            lb2.numberOfLines = 0
            st.addArrangedSubview(lb2)
        }

        if !cacMon.isEmpty {
            let chuoi = cacMon.map { "• \($0.tenMon): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So($0.phanTram))" }.joined(separator: "\n")
            let lbList = UILabel()
            lbList.text = chuoi
            lbList.font = .systemFont(ofSize: 13, weight: .bold)
            lbList.textColor = BangMauBCTD.chuChinh
            lbList.numberOfLines = 0
            st.addArrangedSubview(lbList)
        }

        return the
    }

    private func taoBangMonThiDua(tinh: DongThiDuaTinh) -> UIView {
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

        // Header bảng
        let header = UIView()
        header.backgroundColor = BangMauBCTD.xanhChuDao
        let lbH = UILabel()
        lbH.text = "📊 % HOÀN THÀNH THEO MÔN THI ĐUA — \(tinh.tinh.uppercased())"
        lbH.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbH.textColor = BangMauBCTD.vangSang
        lbH.numberOfLines = 0
        lbH.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbH)
        NSLayoutConstraint.activate([
            lbH.topAnchor.constraint(equalTo: header.topAnchor, constant: 10),
            lbH.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
            lbH.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),
            lbH.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -10)
        ])
        st.addArrangedSubview(header)

        let dsMon = tinh.cacMon.sorted { $0.phanTram > $1.phanTram }
        for (idx, mon) in dsMon.enumerated() {
            let dong = UIView()
            let pct = mon.phanTram

            let mauChinh: UIColor
            let nhanTrangThai: String
            let nenDong: UIColor
            if pct >= 1.0 {
                mauChinh = BangMauBCTD.xanhDatChu
                nhanTrangThai = "Đạt"
                nenDong = BangMauBCTD.xanhDatNenDong
            } else if pct >= 0.70 {
                mauChinh = BangMauBCTD.vangKhaChu
                nhanTrangThai = "Kéo môn"
                nenDong = BangMauBCTD.vangKhaNenDong
            } else if pct <= 0.00001 {
                mauChinh = BangMauBCTD.doYeuChu
                nhanTrangThai = "0%"
                nenDong = BangMauBCTD.doYeuNenDong
            } else if pct < 0.50 {
                mauChinh = BangMauBCTD.doYeuChu
                nhanTrangThai = "<50%"
                nenDong = UIColor(red: 1.0, green: 0.94, blue: 0.94, alpha: 1.0)
            } else {
                mauChinh = BangMauBCTD.xanhChuDaoDam
                nhanTrangThai = "50-69%"
                nenDong = (idx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
            }
            dong.backgroundColor = nenDong

            let lbTen = UILabel()
            lbTen.text = mon.tenMon
            lbTen.font = .systemFont(ofSize: 13.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh
            lbTen.numberOfLines = 1

            let lbPct = UILabel()
            lbPct.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(pct)
            lbPct.font = .systemFont(ofSize: 14, weight: .heavy)
            lbPct.textColor = mauChinh
            lbPct.textAlignment = .right
            lbPct.setContentHuggingPriority(.required, for: .horizontal)

            let pill = UILabel()
            pill.text = " \(nhanTrangThai) "
            pill.font = .systemFont(ofSize: 11, weight: .heavy)
            pill.textColor = .white
            pill.backgroundColor = mauChinh
            pill.layer.cornerRadius = 6
            pill.clipsToBounds = true
            pill.textAlignment = .center
            pill.setContentHuggingPriority(.required, for: .horizontal)

            let hangTren = UIStackView(arrangedSubviews: [lbTen, lbPct, pill])
            hangTren.axis = .horizontal
            hangTren.spacing = 8
            hangTren.alignment = .center

            let thanhNen = UIView()
            thanhNen.backgroundColor = UIColor.black.withAlphaComponent(0.08)
            thanhNen.layer.cornerRadius = 3
            thanhNen.heightAnchor.constraint(equalToConstant: 6).isActive = true

            let thanhDay = UIView()
            thanhDay.backgroundColor = mauChinh
            thanhDay.layer.cornerRadius = 3
            thanhDay.translatesAutoresizingMaskIntoConstraints = false
            thanhNen.addSubview(thanhDay)
            let ratio = CGFloat(min(1.0, max(0.0, pct)))
            NSLayoutConstraint.activate([
                thanhDay.topAnchor.constraint(equalTo: thanhNen.topAnchor),
                thanhDay.bottomAnchor.constraint(equalTo: thanhNen.bottomAnchor),
                thanhDay.leadingAnchor.constraint(equalTo: thanhNen.leadingAnchor),
                thanhDay.widthAnchor.constraint(equalTo: thanhNen.widthAnchor, multiplier: max(0.001, ratio))
            ])
            thanhDay.isHidden = (ratio <= 0.0001)

            let cot = UIStackView(arrangedSubviews: [hangTren, thanhNen])
            cot.axis = .vertical
            cot.spacing = 5
            cot.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(cot)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                pill.widthAnchor.constraint(greaterThanOrEqualToConstant: 56),
                pill.heightAnchor.constraint(equalToConstant: 20),

                cot.topAnchor.constraint(equalTo: dong.topAnchor, constant: 8),
                cot.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 12),
                cot.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -12),
                cot.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -8),

                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])

            st.addArrangedSubview(dong)
        }

        return the
    }

    @objc private func bamCopyThiDua() {
        guard let dl = duLieuDangXem, let info = timThongTinThiDua(dl) else { return }
        let tinh = info.tinh
        let monKeo = tinh.cacMon.filter { $0.phanTram >= 0.70 && $0.phanTram < 1.0 }.sorted { $0.phanTram > $1.phanTram }
        let mon0 = tinh.cacMon.filter { $0.phanTram <= 0.00001 }
        let monDuoi50 = tinh.cacMon.filter { $0.phanTram > 0.00001 && $0.phanTram < 0.50 }.sorted { $0.phanTram < $1.phanTram }

        var lines: [String] = [
            "⚠️ CẢNH BÁO THI ĐUA \(tinh.tinh.uppercased()) (\(dl.cheDo.tenHienThi))",
            "• \(tinh.tenNhom): Xếp hạng \(info.hang)/\(info.nhomSorted.count) tỉnh (Đạt \(tinh.nhDatText) môn)",
            "• Bảng xếp hạng nhóm: " + info.nhomSorted.enumerated().map { "#\($0.offset + 1) \($0.element.tinh) (\($0.element.nhDatText))" }.joined(separator: " | "),
            "",
            "🔥 CẦN TẬP TRUNG KÉO MÔN (70% - <100%) [\(monKeo.count) môn]:"
        ]
        if monKeo.isEmpty {
            lines.append("  (Không có)")
        } else {
            for m in monKeo {
                lines.append("  - \(m.tenMon): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(m.phanTram))")
            }
        }
        lines.append("")
        lines.append("🚨 CẢNH BÁO MÔN 0% [\(mon0.count) môn]:")
        if mon0.isEmpty {
            lines.append("  (Không có)")
        } else {
            for m in mon0 { lines.append("  - \(m.tenMon): 0%") }
        }
        lines.append("")
        lines.append("⚠️ CẢNH BÁO MÔN DƯỚI 50% [\(monDuoi50.count) môn]:")
        if monDuoi50.isEmpty {
            lines.append("  (Không có)")
        } else {
            for m in monDuoi50 {
                lines.append("  - \(m.tenMon): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(m.phanTram))")
            }
        }

        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy cảnh báo Thi đua \(tinh.tinh)!")
    }

    @objc private func bamXuatAnhThiDua() {
        guard let dl = duLieuDangXem, let info = timThongTinThiDua(dl) else { return }
        let img = BoVeAnhThiDuaTinh.veAnhThiDuaTinh(
            tinh: info.tinh,
            nhomXepHang: info.nhomSorted,
            hangTrongNhom: info.hang,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao
        )
        chiaSeAnh(img)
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

    private func chiaSeAnh(_ image: UIImage) {
        let vc = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(vc, animated: true)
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

// MARK: - Màn Hình Phóng To Ảnh Siêu Thị

private final class ManHinhXemAnhPhongToVTB: UIViewController, UIScrollViewDelegate {
    private let anh: UIImage
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()

    init(anh: UIImage) {
        self.anh = anh
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        scrollView.delegate = self
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 4.0
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        imageView.image = anh
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(imageView)

        let nutDong = UIButton(type: .system)
        nutDong.setTitle("✕ Đóng", for: .normal)
        nutDong.titleLabel?.font = .systemFont(ofSize: 14, weight: .heavy)
        nutDong.backgroundColor = BangMauBCTD.vangSang
        nutDong.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutDong.layer.cornerRadius = 10
        nutDong.contentEdgeInsets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
        nutDong.translatesAutoresizingMaskIntoConstraints = false
        nutDong.addTarget(self, action: #selector(bamDong), for: .touchUpInside)
        view.addSubview(nutDong)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            imageView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            imageView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),

            nutDong.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            nutDong.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
        ])
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }
}
