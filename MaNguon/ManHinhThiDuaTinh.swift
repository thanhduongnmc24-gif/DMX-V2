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

struct DongThiDuaSieuThi {
    let tinh: String
    let boss: String
    let kenh: String
    let maST: String
    let tenST: String
    let soNHDat: Int
    let tongNH: Int
    let tyLeDat: Double
    let slST: Int
    let xhST: Int
    let xepHangThiDua: String
    let cacMon: [MonThiDuaTinh]
}

struct DongXHSieuThiRT {
    let tinh: String
    let kenh: String
    let maKho: String
    let tenST: String
    let soMonRT: Int
    let soMonDK: Int
}

struct DongDataThiDuaMon {
    let tinh: String
    let kenh: String
    let boss: String
    let maKho: String
    let tenST: String
    let tenMon: String
    let target: Double?
    let thucHien: Double?
    let phanTramHT: Double
    let phanTramDK: Double?
    let xepHangGoc: String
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
    let thiDuaSieuThi: [DongThiDuaSieuThi]
    let xhSieuThiRT: [DongXHSieuThiRT]
    let dataThiDuaMon: [DongDataThiDuaMon]
    let coCotDK111: Bool
    let coCotQD: Bool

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
        if laPhanTram && !raw.contains(".") && raw.contains(",") {
            raw = raw.replacingOccurrences(of: ",", with: ".")
        } else {
            raw = raw.replacingOccurrences(of: ",", with: "")
        }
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

    static func suyDoanKenhTuTenST(_ tenST: String) -> String {
        let up = tenST.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if up.hasPrefix("TGD") { return "TGD" }
        if up.hasPrefix("ĐML") || up.hasPrefix("DML") { return "ĐML" }
        if up.hasPrefix("ĐMM") || up.hasPrefix("DMM") { return "ĐMM" }
        if up.hasPrefix("ĐMS") || up.hasPrefix("DMS") { return "ĐMS" }
        if up.hasPrefix("ĐMX") || up.hasPrefix("DMX") { return "ĐMX" }
        if up.hasPrefix("AAR") { return "AAR" }
        if up.hasPrefix("TOPZONE") || up.hasPrefix("TZ_") { return "Topzone" }
        return ""
    }

    static func phanTich(data: Data, tenFile: String, cheDo: CheDoDuLieuVTB) throws -> DuLieuFileThiDuaTinh {
        let sheetCanDoc: Set<String> = [
            "vtb", "sieuthi", "rt_dthu", "rtst",
            "thidua", "boss", "rt_thidua",
            "data_thidua", "datathidua", "datathiduart"
        ]
        let cacSheet = try BoDocExcelXLSX.docTatCaSheet(tuData: data, chiDocTenSheet: sheetCanDoc)

        var sheetVTB: BangSheetExcel?
        var sheetST: BangSheetExcel?
        var sheetTD: BangSheetExcel?
        var sheetBoss: BangSheetExcel?
        var sheetDataTD: BangSheetExcel?

        for sh in cacSheet {
            let tenChuan = chuanHoaTimKiem(sh.tenSheet).replacingOccurrences(of: " ", with: "")
            if tenChuan == "vtb" {
                sheetVTB = sh
            } else if tenChuan == "sieuthi" || tenChuan == "rt_dthu" || tenChuan == "rtst" {
                sheetST = sh
            } else if tenChuan == "thidua" {
                sheetTD = sh
            } else if tenChuan == "boss" || tenChuan == "rt_thidua" {
                sheetBoss = sh
            } else if tenChuan == "data_thidua" || tenChuan == "datathidua" || tenChuan == "datathiduart" {
                sheetDataTD = sh
            }
        }

        var thoiGian = ""
        let ketQuaVTB = phanTichSheetVTB(sheetVTB, cheDo: cheDo)
        if !ketQuaVTB.thoiGian.isEmpty { thoiGian = ketQuaVTB.thoiGian }

        let ketQuaST = phanTichSheetSieuThi(sheetST)
        if !ketQuaST.thoiGian.isEmpty { thoiGian = ketQuaST.thoiGian }

        let ketQuaTD = phanTichSheetThiDua(sheetTD)
        if thoiGian.isEmpty && !ketQuaTD.thoiGian.isEmpty { thoiGian = ketQuaTD.thoiGian }

        // Nếu sheet VTB không có bảng Kênh (form Realtime mới bỏ bảng 2), tự tổng hợp theo Kênh từ sheet RT ST
        var vtbKenh = ketQuaVTB.kenh
        if vtbKenh.isEmpty, let stSheet = sheetST {
            vtbKenh = tongHopVTBKenhTuSheetSieuThi(
                stSheet,
                tienDoGio: ketQuaVTB.tienDoGio,
                vtbTinh: ketQuaVTB.tinh
            )
        }

        // Tạo bảng tra cứu Kênh & BOSS từ sheet Siêu thị / RT ST để bổ sung cho Data thidua RT (form mới bỏ cột Kênh & BOSS)
        var mapSTTheoMa: [String: (kenh: String, boss: String)] = [:]
        var mapSTTheoTen: [String: (kenh: String, boss: String)] = [:]
        for st in ketQuaST.danhSach {
            let kenhChuan = st.kenh.isEmpty ? st.kenhXepHang : st.kenh
            let info = (kenh: kenhChuan, boss: st.boss)
            if !st.maChiNhanh.isEmpty {
                mapSTTheoMa[st.maChiNhanh] = info
            }
            let keyTen = chuanHoaTimKiem(st.tenST)
            if !keyTen.isEmpty {
                mapSTTheoTen[keyTen] = info
            }
        }

        let ketQuaBoss = phanTichSheetBossThiDua(sheetBoss)
        let ketQuaDataTD = (cheDo == .realtime)
            ? phanTichSheetDataThiDuaRT(sheetDataTD, mapSTTheoMa: mapSTTheoMa, mapSTTheoTen: mapSTTheoTen)
            : []
        let ketQuaDataTDMon = phanTichSheetDataThiDuaChiTiet(sheetDataTD, mapSTTheoMa: mapSTTheoMa, mapSTTheoTen: mapSTTheoTen)

        return DuLieuFileThiDuaTinh(
            cheDo: cheDo,
            tenFile: tenFile,
            thoiGianBaoCao: thoiGian,
            nhanCotVTB: ketQuaVTB.nhanCot,
            vtbTinh: ketQuaVTB.tinh,
            vtbKenh: vtbKenh,
            sieuThi: ketQuaST.danhSach,
            nhomThiDua: ketQuaTD.cacNhom,
            thiDuaSieuThi: ketQuaBoss,
            xhSieuThiRT: ketQuaDataTD,
            dataThiDuaMon: ketQuaDataTDMon,
            coCotDK111: ketQuaST.coCotDK111,
            coCotQD: ketQuaVTB.coCotQD
        )
    }

    // MARK: - Parse Sheet VTB
    private static func phanTichSheetVTB(
        _ sheet: BangSheetExcel?,
        cheDo: CheDoDuLieuVTB
    ) -> (tinh: [DongVTBTinh], kenh: [DongVTBKenh], nhanCot: NhanCotVTB, thoiGian: String, coCotQD: Bool, tienDoGio: Double?) {
        let nhanMacDinh = (cheDo == .luyKe) ? NhanCotVTB.macDinhLuyKe : NhanCotVTB.macDinhRealtime
        guard let cacDong = sheet?.cacDong, !cacDong.isEmpty else {
            return ([], [], nhanMacDinh, "", true, nil)
        }

        var thoiGian = ""
        var dsTinh: [DongVTBTinh] = []
        var dsKenh: [DongVTBKenh] = []
        var nhanCot = nhanMacDinh
        var coCotQD = true
        var tienDoGio: Double? = nil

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

                // Quét toàn bộ các dòng phía trên header để lấy ngày/giờ & Tiến độ giờ (form mới có thêm dòng Target BI ngày Vùng ở R1)
                if idx > 0 {
                    for rTruoc in 0..<idx {
                        let dongTren = cacDong[rTruoc]
                        for (c, val) in dongTren.enumerated() {
                            let s = val.trimmingCharacters(in: .whitespacesAndNewlines)
                            if s.isEmpty { continue }
                            let norm = chuanHoaTimKiem(s)
                            if norm.contains("tien do gio"), let td = docSo(oTai(dongTren, c + 1)), td > 0 {
                                tienDoGio = td
                            }
                            if thoiGian.isEmpty {
                                let ngayDep = dinhDangNgayTuExcel(s)
                                if ngayDep.contains("/") {
                                    thoiGian = ngayDep
                                }
                            }
                        }
                    }
                }

                // Kiểm tra xem sheet VTB có 3 cột Doanh thu Quy đổi (QĐ) hay chỉ có DT Thực
                let rawTGQD = oTai(dong, cShop + 4)
                let rawDTQD = oTai(dong, cShop + 5)
                let rawDKQD = oTai(dong, cShop + 6)
                coCotQD = !rawTGQD.isEmpty || !rawDTQD.isEmpty || !rawDKQD.isEmpty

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

        return (dsTinh, dsKenh, nhanCot, thoiGian, coCotQD, tienDoGio)
    }

    // Tự tổng hợp bảng Kênh (TGD / ĐMX / ĐMS / AAR) từ sheet RT ST khi sheet VTB không còn bảng Kênh
    private static func tongHopVTBKenhTuSheetSieuThi(
        _ sheet: BangSheetExcel,
        tienDoGio: Double?,
        vtbTinh: [DongVTBTinh]
    ) -> [DongVTBKenh] {
        let cacDong = sheet.cacDong
        guard cacDong.count > 2 else { return [] }

        var dongHeader = -1
        var colTinh = -1
        var colKenh = -1
        var colTarget = -1
        var colDT = -1

        for (idx, dong) in cacDong.prefix(10).enumerated() {
            var cTinh = -1
            var cKenh = -1
            var cTG = -1
            var cDT = -1
            for (c, val) in dong.enumerated() {
                let norm = chuanHoaTimKiem(val)
                if norm == "tinh" { cTinh = c }
                else if norm == "kenh" { cKenh = c }
                else if norm.contains("target") && !norm.contains("qd") { if cTG < 0 { cTG = c } }
                else if norm.contains("rt dt") || norm.contains("dt thuc") { if cDT < 0 { cDT = c } }
            }
            if cTinh >= 0 && cKenh >= 0 && cTG >= 0 && cDT >= 0 {
                dongHeader = idx
                colTinh = cTinh
                colKenh = cKenh
                colTarget = cTG
                colDT = cDT
                break
            }
        }
        guard dongHeader >= 0 else { return [] }

        // Suy ra tiến độ giờ nếu sheet VTB không ghi rõ ô Tiến độ giờ
        var heSoTienDo = tienDoGio
        if heSoTienDo == nil {
            for t in vtbTinh where t.targetThuc > 0 && t.dtThuc > 0 && t.dkHTThuc > 0 {
                heSoTienDo = (t.dtThuc / t.targetThuc) / t.dkHTThuc
                break
            }
        }

        func gomNhomKenh(_ raw: String) -> String {
            let up = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if up == "ĐML" || up == "DML" || up == "ĐMM" || up == "DMM" { return "ĐMX" }
            if up == "DMS" { return "ĐMS" }
            return up
        }

        var thuTuKhoa: [String] = []
        var mapTong: [String: (tinh: String, kenh: String, target: Double, dt: Double)] = [:]
        for r in (dongHeader + 1)..<cacDong.count {
            let dong = cacDong[r]
            let tinh = oTai(dong, colTinh)
            let kenhRaw = oTai(dong, colKenh)
            if tinh.isEmpty || kenhRaw.isEmpty { continue }
            let kenh = gomNhomKenh(kenhRaw)
            let tg = docSo(oTai(dong, colTarget)) ?? 0
            let dt = docSo(oTai(dong, colDT)) ?? 0
            let khoa = "\(chuanHoaTimKiem(tinh))|\(kenh)"
            if mapTong[khoa] == nil {
                thuTuKhoa.append(khoa)
                mapTong[khoa] = (tinh, kenh, 0, 0)
            }
            mapTong[khoa]?.target += tg
            mapTong[khoa]?.dt += dt
        }

        return thuTuKhoa.compactMap { k in
            guard let item = mapTong[k], item.target > 0 || item.dt != 0 else { return nil }
            let dk: Double
            if item.target > 0, let td = heSoTienDo, td > 0 {
                dk = (item.dt / item.target) / td
            } else if item.target > 0 {
                dk = item.dt / item.target
            } else {
                dk = 0
            }
            return DongVTBKenh(
                tinh: item.tinh,
                kenh: item.kenh,
                targetThuc: item.target,
                dtThuc: item.dt,
                dkHTThuc: dk,
                targetQD: 0,
                dtQD: 0,
                dkHTQD: 0
            )
        }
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

    // MARK: - Parse Sheet BOSS (Lũy kế) & RT_THIDUA (Realtime) — Số môn đạt & Thi đua từng siêu thị
    private static func rutGonTenMon(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = s.range(of: " - "), s.prefix(4).lowercased().hasPrefix("t") {
            let sau = String(s[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !sau.isEmpty { return sau }
        }
        return s
    }

    private static func phanTichSheetBossThiDua(_ sheet: BangSheetExcel?) -> [DongThiDuaSieuThi] {
        guard let cacDong = sheet?.cacDong, !cacDong.isEmpty else { return [] }

        var dongHeader = -1
        var colTinh = -1
        var colBoss = -1
        var colKenh = -1
        var colMaST = -1
        var colTenST = -1
        var colSoNHDat = -1
        var colTongNH = -1
        var colTyLeDat = -1
        var colSLST = -1
        var colXHST = -1
        var colXepHangTD = -1
        var cotMon: [(cot: Int, ten: String)] = []

        for (idx, dong) in cacDong.prefix(10).enumerated() {
            var cST = -1
            var cSoDat = -1
            for (c, val) in dong.enumerated() {
                let norm = chuanHoaTimKiem(val)
                if norm == "sieu thi" || norm.contains("ten st") { cST = c }
                if norm.contains("so nh dat") { cSoDat = c }
            }
            if cST >= 0 && cSoDat >= 0 {
                dongHeader = idx
                colTenST = cST
                colSoNHDat = cSoDat
                for (c, val) in dong.enumerated() {
                    let norm = chuanHoaTimKiem(val)
                    if norm == "tinh" { colTinh = c }
                    else if norm == "boss" { colBoss = c }
                    else if norm == "kenh" { colKenh = c }
                    else if norm == "ma st" || norm.contains("ma chi nhanh") || norm.contains("ma kho") { colMaST = c }
                    else if norm == "tong nh" { colTongNH = c }
                    else if norm.contains("ty le dat") { colTyLeDat = c }
                    else if norm == "sl st" { colSLST = c }
                    else if norm == "xh st" { colXHST = c }
                    else if norm.contains("xep hang thi dua") { colXepHangTD = c }
                }
                let cotBatDauMon = max(colTyLeDat, colXepHangTD, colTongNH, colSoNHDat) + 1
                for c in cotBatDauMon..<dong.count {
                    let rawTen = dong[c].trimmingCharacters(in: .whitespacesAndNewlines)
                    if !rawTen.isEmpty && rawTen != "0" && !rawTen.hasPrefix("#") {
                        cotMon.append((c, rutGonTenMon(rawTen)))
                    }
                }
                break
            }
        }

        guard dongHeader >= 0, colTenST >= 0, colSoNHDat >= 0 else { return [] }

        var ketQua: [DongThiDuaSieuThi] = []
        var daCo = Set<String>()
        for r in (dongHeader + 1)..<cacDong.count {
            let dong = cacDong[r]
            let tenST = oTai(dong, colTenST)
            if tenST.isEmpty { continue }
            let khoa = chuanHoaTimKiem(tenST)
            if daCo.contains(khoa) { continue }

            let soDatVal = docSo(oTai(dong, colSoNHDat))
            let tongNHVal = colTongNH >= 0 ? docSo(oTai(dong, colTongNH)) : nil
            if soDatVal == nil && tongNHVal == nil { continue }

            var cacMon: [MonThiDuaTinh] = []
            for (c, tenMon) in cotMon {
                let rawVal = oTai(dong, c)
                if rawVal.isEmpty { continue }
                if let val = docSo(rawVal) {
                    cacMon.append(MonThiDuaTinh(tenMon: tenMon, phanTram: val))
                }
            }

            let soDat = Int((soDatVal ?? 0).rounded())
            let tongNH = Int((tongNHVal ?? Double(cacMon.count)).rounded())
            let tyLe = colTyLeDat >= 0 ? (docSo(oTai(dong, colTyLeDat)) ?? (tongNH > 0 ? Double(soDat) / Double(tongNH) : 0)) : (tongNH > 0 ? Double(soDat) / Double(tongNH) : 0)
            let slST = colSLST >= 0 ? Int((docSo(oTai(dong, colSLST)) ?? 0).rounded()) : 0
            let xhST = colXHST >= 0 ? Int((docSo(oTai(dong, colXHST)) ?? 0).rounded()) : 0
            let xhTD = colXepHangTD >= 0 ? oTai(dong, colXepHangTD) : ""

            daCo.insert(khoa)
            ketQua.append(DongThiDuaSieuThi(
                tinh: colTinh >= 0 ? oTai(dong, colTinh) : "",
                boss: colBoss >= 0 ? oTai(dong, colBoss) : "",
                kenh: colKenh >= 0 ? oTai(dong, colKenh) : "",
                maST: colMaST >= 0 ? oTai(dong, colMaST) : "",
                tenST: tenST,
                soNHDat: soDat,
                tongNH: tongNH,
                tyLeDat: tyLe,
                slST: slST,
                xhST: xhST,
                xepHangThiDua: xhTD,
                cacMon: cacMon
            ))
        }
        return ketQua
    }

    // MARK: - Parse Sheet DATA_THIDUA / Data thidua RT (Realtime) — Đếm số môn đạt % HT RT & % DK cuối ngày theo từng siêu thị
    private static func phanTichSheetDataThiDuaRT(
        _ sheet: BangSheetExcel?,
        mapSTTheoMa: [String: (kenh: String, boss: String)],
        mapSTTheoTen: [String: (kenh: String, boss: String)]
    ) -> [DongXHSieuThiRT] {
        guard let cacDong = sheet?.cacDong, cacDong.count > 1 else { return [] }

        var dongHeader = -1
        var colTinh = -1
        var colKenh = -1
        var colMaKho = -1
        var colTenST = -1
        var colRT = -1
        var colDK = -1

        for (idx, dong) in cacDong.prefix(5).enumerated() {
            var cMa = -1
            var cTen = -1
            for (c, val) in dong.enumerated() {
                let norm = chuanHoaTimKiem(val)
                if norm == "tinh" || norm == "tinh/tp" { colTinh = c }
                else if norm == "kenh" { colKenh = c }
                else if norm == "ma kho" || norm == "ma st" || norm.contains("ma chi nhanh") { cMa = c }
                else if norm.contains("ten sieu thi") || norm == "sieu thi" || norm.contains("ten st") { cTen = c }
                else if norm.contains("dk % ht") || norm.contains("dk ht") || norm.contains("dk cuoi ngay") || norm.contains("% dk") {
                    if colDK < 0 { colDK = c }
                }
                else if norm.contains("hoan thanh realtime") || norm.contains("% ht rt") || norm == "ht rt" || norm.contains("ht realtime") || norm == "% ht" {
                    if colRT < 0 { colRT = c }
                }
            }
            if cMa >= 0 && cTen >= 0 {
                dongHeader = idx
                colMaKho = cMa
                colTenST = cTen
                break
            }
        }

        guard dongHeader >= 0, colMaKho >= 0, colTenST >= 0, (colRT >= 0 || colDK >= 0) else { return [] }

        var thuTuKhoa: [String] = []
        var mapInfo: [String: (tinh: String, kenh: String, maKho: String, tenST: String, rt: Int, dk: Int)] = [:]

        for r in (dongHeader + 1)..<cacDong.count {
            let dong = cacDong[r]
            let maKho = oTai(dong, colMaKho)
            let tenST = oTai(dong, colTenST)
            if maKho.isEmpty && tenST.isEmpty { continue }
            let khoa = maKho.isEmpty ? chuanHoaTimKiem(tenST) : maKho

            if mapInfo[khoa] == nil {
                let tinh = colTinh >= 0 ? oTai(dong, colTinh) : ""
                var kenh = colKenh >= 0 ? oTai(dong, colKenh) : ""
                if kenh.isEmpty {
                    let info = mapSTTheoMa[maKho] ?? mapSTTheoTen[chuanHoaTimKiem(tenST)]
                    kenh = info?.kenh ?? ""
                }
                if kenh.isEmpty {
                    kenh = suyDoanKenhTuTenST(tenST)
                }
                thuTuKhoa.append(khoa)
                mapInfo[khoa] = (tinh, kenh, maKho, tenST, 0, 0)
            }

            if colRT >= 0, let vRT = docSo(oTai(dong, colRT)), vRT >= 1.0 {
                mapInfo[khoa]?.rt += 1
            }
            if colDK >= 0, let vDK = docSo(oTai(dong, colDK)), vDK >= 1.0 {
                mapInfo[khoa]?.dk += 1
            }
        }

        return thuTuKhoa.compactMap { k in
            guard let info = mapInfo[k] else { return nil }
            return DongXHSieuThiRT(
                tinh: info.tinh,
                kenh: info.kenh,
                maKho: info.maKho,
                tenST: info.tenST,
                soMonRT: info.rt,
                soMonDK: info.dk
            )
        }
    }

    // MARK: - Parse Sheet DATA_THIDUA / Data thidua RT chi tiết từng môn thi đua của từng siêu thị
    private static func phanTichSheetDataThiDuaChiTiet(
        _ sheet: BangSheetExcel?,
        mapSTTheoMa: [String: (kenh: String, boss: String)],
        mapSTTheoTen: [String: (kenh: String, boss: String)]
    ) -> [DongDataThiDuaMon] {
        guard let cacDong = sheet?.cacDong, cacDong.count > 1 else { return [] }

        var dongHeader = -1
        var colTinh = -1
        var colKenh = -1
        var colBoss = -1
        var colMaKho = -1
        var colTenST = -1
        var colMon = -1
        var colTarget = -1
        var colThucHien = -1
        var colRT = -1
        var colDK = -1
        var colXH = -1

        for (idx, dong) in cacDong.prefix(6).enumerated() {
            var cMa = -1
            var cTen = -1
            var cMon = -1
            var cTinh = -1
            var cKenh = -1
            var cBoss = -1
            var cTarget = -1
            var cThucHien = -1
            var cRT = -1
            var cDK = -1
            var cXH = -1

            for (c, val) in dong.enumerated() {
                let norm = chuanHoaTimKiem(val)
                if norm.isEmpty { continue }
                if norm == "tinh" || norm == "tinh/tp" { cTinh = c }
                else if norm == "khu vuc" { if cTinh < 0 { cTinh = c } }
                else if norm == "kenh" { cKenh = c }
                else if norm == "boss" || norm == "qlst" || norm == "am" || norm.contains("quan ly") { cBoss = c }
                else if norm == "ma kho" || norm == "ma st" || norm == "ma sieu thi" || norm.contains("ma chi nhanh") { cMa = c }
                else if norm.contains("ten sieu thi") || norm == "sieu thi" || norm.contains("ten st") || norm == "ten kho" { cTen = c }
                else if norm.contains("chuong trinh") || norm.contains("nganh hang") || norm.contains("mon thi dua") || norm == "mon" || norm.contains("ten mon") || norm.contains("nhom hang") || norm.contains("hang muc") || norm == "thi dua" || norm.contains("tieu chi") {
                    if cMon < 0 { cMon = c }
                }
                else if norm.contains("% ht du kien") || norm.contains("ht du kien") || norm.contains("dk % ht") || norm.contains("dk ht") || norm.contains("dk cuoi ngay") || norm.contains("% dk") || norm.contains("du kien % ht") || norm.contains("du kien hoan thanh") || norm.contains("du kien luy ke") || (norm.contains("du kien") && !norm.contains("target")) {
                    if cDK < 0 { cDK = c }
                }
                else if norm.contains("hoan thanh realtime") || norm.contains("% ht rt") || norm == "ht rt" || norm.contains("ht realtime") || norm == "% ht" || norm == "ht" || norm.contains("% hoan thanh") || norm.contains("ty le ht") || norm.contains("hoan thanh") {
                    if cRT < 0 { cRT = c }
                }
                else if norm.contains("target") || norm.contains("chi tieu") || norm.contains("ke hoach") || norm.contains("muc tieu") {
                    if cTarget < 0 { cTarget = c }
                }
                else if norm.contains("thuc hien") || norm.contains("luy ke") || norm == "dt" || norm == "sl" || norm.contains("ket qua") || norm.contains("doanh thu") {
                    if cThucHien < 0 { cThucHien = c }
                }
                else if norm.contains("xep hang") || norm == "xh" || norm.contains("top") || norm.contains("phan loai") {
                    if cXH < 0 { cXH = c }
                }
            }

            if cTen >= 0 && (cMon >= 0 || cRT >= 0 || cDK >= 0) {
                dongHeader = idx
                colTinh = cTinh
                colKenh = cKenh
                colBoss = cBoss
                colMaKho = cMa
                colTenST = cTen
                colMon = cMon
                colTarget = cTarget
                colThucHien = cThucHien
                colRT = cRT
                colDK = cDK
                colXH = cXH
                break
            }
        }

        guard dongHeader >= 0, colTenST >= 0 else { return [] }

        // Fallback tìm cột Môn thi đua nếu header đặt tên lạ: lấy cột chữ đầu tiên không trùng các cột đã nhận diện
        if colMon < 0 {
            let daDung: Set<Int> = [colTinh, colKenh, colBoss, colMaKho, colTenST, colTarget, colThucHien, colRT, colDK, colXH]
            let headerRow = cacDong[dongHeader]
            let sampleRow = dongHeader + 1 < cacDong.count ? cacDong[dongHeader + 1] : []
            for c in 0..<headerRow.count where !daDung.contains(c) {
                let sampleVal = oTai(sampleRow, c)
                if !sampleVal.isEmpty && docSo(sampleVal) == nil {
                    colMon = c
                    break
                }
            }
        }

        guard colMon >= 0 else { return [] }

        // Fallback cột J (index 9) cho % HT Dự kiến nếu tiêu đề cột bị viết tắt/khác chuẩn
        if colDK < 0 && colRT < 0 {
            let daDung: Set<Int> = [colTinh, colKenh, colBoss, colMaKho, colTenST, colMon, colTarget, colXH]
            if !daDung.contains(9) {
                colDK = 9
            }
        }

        var ketQua: [DongDataThiDuaMon] = []
        for r in (dongHeader + 1)..<cacDong.count {
            let dong = cacDong[r]
            let tenST = oTai(dong, colTenST)
            let tenMon = oTai(dong, colMon)
            if tenST.isEmpty || tenMon.isEmpty { continue }

            let maKho = colMaKho >= 0 ? oTai(dong, colMaKho) : ""
            let tinh = colTinh >= 0 ? oTai(dong, colTinh) : ""
            var kenh = colKenh >= 0 ? oTai(dong, colKenh) : ""
            var boss = colBoss >= 0 ? oTai(dong, colBoss) : ""
            if kenh.isEmpty || boss.isEmpty {
                let info = mapSTTheoMa[maKho] ?? mapSTTheoTen[chuanHoaTimKiem(tenST)]
                if kenh.isEmpty { kenh = info?.kenh ?? "" }
                if boss.isEmpty { boss = info?.boss ?? "" }
            }
            if kenh.isEmpty {
                kenh = suyDoanKenhTuTenST(tenST)
            }
            let target = colTarget >= 0 ? docSo(oTai(dong, colTarget)) : nil
            let thucHien = colThucHien >= 0 ? docSo(oTai(dong, colThucHien)) : nil

            let rawRT = colRT >= 0 ? docSo(oTai(dong, colRT)) : nil
            let rawDK = colDK >= 0 ? docSo(oTai(dong, colDK)) : nil
            // Ưu tiên lấy cột Dự kiến hoàn thành (% HT Dự kiến Lũy kế + Realtime / DK % HT)
            let ht: Double
            if let v = rawDK {
                ht = v
            } else if let v = rawRT {
                ht = v
            } else if let tg = target, tg > 0, let th = thucHien {
                ht = th / tg
            } else {
                ht = 0
            }

            // Bỏ qua các siêu thị/kênh không được giao chỉ tiêu môn này (Target = 0/trống và % HT = 0)
            if colTarget >= 0, (target ?? 0) <= 0.00001, ht <= 0.00001 {
                continue
            }

            let xhGoc = colXH >= 0 ? oTai(dong, colXH) : ""
            ketQua.append(DongDataThiDuaMon(
                tinh: tinh,
                kenh: kenh,
                boss: boss,
                maKho: maKho,
                tenST: tenST,
                tenMon: tenMon,
                target: target,
                thucHien: thucHien,
                phanTramHT: ht,
                phanTramDK: rawDK,
                xepHangGoc: xhGoc
            ))
        }
        return ketQua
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

final class ManHinhThiDuaTinh: UIViewController, UIDocumentPickerDelegate, UITextFieldDelegate, UIScrollViewDelegate {

    private enum LoaiFileChon {
        case luyKe
        case realtime
    }

    private enum TabCon: Int {
        case vtb = 0
        case xepHangTinh = 1
        case thiDua = 2
    }

    private enum BoLocSieuThi: Int {
        case tatCa = 0
        case top35 = 1
        case bot35 = 2
    }

    // Khoá lưu trữ cục bộ
    private static let khoaTinhDaChon = "dmx.vtbTinh.tinhDangChon"
    private static let nhanTatCaTinh = "Tất cả tỉnh"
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
    private var kenhSieuThiDangChon: String = "ALL" // "ALL", "DIEN_MAY", hoặc tên kênh cụ thể
    private var anhSieuThiHienTai: UIImage?
    private var danhSachSTDangHien: [DongSieuThiTinh] = []
    private var xepHang7TinhTheoQD: Bool = false
    private enum CheDoTabThiDua: Int {
        case thiDuaTinh = 0
        case xepHangThiDua = 1
        case xepHangDoanhThu = 2
        case locTheoMon = 3
    }
    private var cheDoTabThiDua: CheDoTabThiDua = .thiDuaTinh
    private var monThiDuaDangChon: String = ""
    private var boLocTopBotMon: Int = 0 // 0: Tất cả, 1: Top, 2: Bottom
    private var kenhLocMonDangChon: String = "ALL"

    // UI chính
    private let khungGhimTinh = UIView()
    private let khungGhimMon = UIView()
    private let nutComboMonGhim = UIButton(type: .system)
    private weak var nutComboMonTrongNoiDung: UIButton?
    private let cuonChinh = UIScrollView()
    private let nganChinh = UIStackView()

    // Khung nguồn dữ liệu (hiển thị trong bảng modal khi bấm nút Nguồn)
    private let khungNguon = UIView()
    private let nutMoNguon = UIButton(type: .system)
    private weak var hopThoaiNguon: UIViewController?
    private let nhanFileLK = UILabel()
    private let nhanFileRT = UILabel()
    private let oLinkGSheetLK = UITextField()
    private let oLinkGSheetRT = UITextField()
    private let nhanTrangThaiNguon = UILabel()
    private let vongQuayTai = UIActivityIndicatorView(style: .medium)

    // Thanh điều khiển: Chế độ + Gõ tỉnh + Chip tỉnh + 3 Tab con
    private let segCheDo = UISegmentedControl(items: ["📊 Lũy kế", "⚡ Realtime"])
    private var tinhDangChon: String = "Quảng Ngãi"
    private let nutComboTinh = UIButton(type: .system)
    private let segTabCon = UISegmentedControl(items: ["1. VTB", "2. XH 7 Tỉnh", "3. Thi đua"])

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
        // Thanh cố định trên cùng: Hàng 1 (Chọn Tỉnh + Nguồn) & Hàng 2 (Lũy kế / Realtime + Tìm ST) sát nhau tiết kiệm diện tích
        khungGhimTinh.backgroundColor = BangMauBCTD.nenTrang
        khungGhimTinh.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungGhimTinh)

        nutComboTinh.backgroundColor = BangMauBCTD.nenThe
        nutComboTinh.layer.cornerRadius = 10
        nutComboTinh.layer.borderWidth = 1.3
        nutComboTinh.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.45).cgColor
        nutComboTinh.contentHorizontalAlignment = .fill
        nutComboTinh.contentEdgeInsets = UIEdgeInsets(top: 7, left: 11, bottom: 7, right: 11)
        nutComboTinh.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutComboTinh.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutComboTinh.showsMenuAsPrimaryAction = true

        nutMoNguon.setTitle("📂 Nguồn", for: .normal)
        nutMoNguon.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        nutMoNguon.backgroundColor = BangMauBCTD.xanhChuDao
        nutMoNguon.setTitleColor(.white, for: .normal)
        nutMoNguon.layer.cornerRadius = 10
        nutMoNguon.contentEdgeInsets = UIEdgeInsets(top: 7, left: 11, bottom: 7, right: 11)
        nutMoNguon.setContentHuggingPriority(.required, for: .horizontal)
        nutMoNguon.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutMoNguon.addTarget(self, action: #selector(bamMoNguonDuLieu), for: .touchUpInside)

        let hangGhimTinh = UIStackView(arrangedSubviews: [nutComboTinh, nutMoNguon])
        hangGhimTinh.axis = .horizontal
        hangGhimTinh.spacing = 8
        hangGhimTinh.alignment = .fill

        // Chuyển Lũy kế / Realtime + Nút Tìm kiếm Siêu thị (đặt sát dưới hàng chọn Tỉnh)
        segCheDo.selectedSegmentIndex = 0
        segCheDo.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segCheDo.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 13, weight: .bold)], for: .selected)
        segCheDo.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 13, weight: .semibold)], for: .normal)
        segCheDo.addTarget(self, action: #selector(doiCheDo), for: .valueChanged)

        let nutTimST = UIButton(type: .system)
        nutTimST.setTitle("🔍 Tìm ST", for: .normal)
        nutTimST.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        nutTimST.backgroundColor = BangMauBCTD.vangSang
        nutTimST.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutTimST.layer.cornerRadius = 9
        nutTimST.layer.borderWidth = 1.2
        nutTimST.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutTimST.contentEdgeInsets = UIEdgeInsets(top: 6, left: 11, bottom: 6, right: 11)
        nutTimST.setContentHuggingPriority(.required, for: .horizontal)
        nutTimST.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutTimST.addTarget(self, action: #selector(bamMoTimSieuThi), for: .touchUpInside)

        let hangCheDo = UIStackView(arrangedSubviews: [segCheDo, nutTimST])
        hangCheDo.axis = .horizontal
        hangCheDo.spacing = 8
        hangCheDo.alignment = .fill

        let nganGhimTren = UIStackView(arrangedSubviews: [hangGhimTinh, hangCheDo])
        nganGhimTren.axis = .vertical
        nganGhimTren.spacing = 6
        nganGhimTren.translatesAutoresizingMaskIntoConstraints = false
        khungGhimTinh.addSubview(nganGhimTren)

        let vachDuoiTinh = UIView()
        vachDuoiTinh.backgroundColor = BangMauBCTD.vienThe
        vachDuoiTinh.translatesAutoresizingMaskIntoConstraints = false
        khungGhimTinh.addSubview(vachDuoiTinh)

        cuonChinh.alwaysBounceVertical = true
        cuonChinh.keyboardDismissMode = .onDrag
        cuonChinh.clipsToBounds = true
        cuonChinh.delegate = self
        cuonChinh.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuonChinh)

        nganChinh.axis = .vertical
        nganChinh.spacing = 10
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        cuonChinh.addSubview(nganChinh)

        // Thanh ghim chọn môn thi đua (chỉ hiện khi đang ở Thi đua -> Lọc theo môn và cuộn qua ô chọn môn)
        khungGhimMon.backgroundColor = BangMauBCTD.nenTrang
        khungGhimMon.isHidden = true
        khungGhimMon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungGhimMon)

        nutComboMonGhim.backgroundColor = BangMauBCTD.nenThe
        nutComboMonGhim.layer.cornerRadius = 10
        nutComboMonGhim.layer.borderWidth = 1.4
        nutComboMonGhim.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.55).cgColor
        nutComboMonGhim.contentHorizontalAlignment = .fill
        nutComboMonGhim.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        nutComboMonGhim.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutComboMonGhim.titleLabel?.lineBreakMode = .byTruncatingTail
        nutComboMonGhim.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutComboMonGhim.showsMenuAsPrimaryAction = true
        nutComboMonGhim.translatesAutoresizingMaskIntoConstraints = false
        khungGhimMon.addSubview(nutComboMonGhim)

        let vachDuoiMon = UIView()
        vachDuoiMon.backgroundColor = BangMauBCTD.vienThe
        vachDuoiMon.translatesAutoresizingMaskIntoConstraints = false
        khungGhimMon.addSubview(vachDuoiMon)

        NSLayoutConstraint.activate([
            khungGhimTinh.topAnchor.constraint(equalTo: view.topAnchor),
            khungGhimTinh.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungGhimTinh.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            nganGhimTren.topAnchor.constraint(equalTo: khungGhimTinh.topAnchor, constant: 6),
            nganGhimTren.leadingAnchor.constraint(equalTo: khungGhimTinh.leadingAnchor, constant: 12),
            nganGhimTren.trailingAnchor.constraint(equalTo: khungGhimTinh.trailingAnchor, constant: -12),
            nganGhimTren.bottomAnchor.constraint(equalTo: khungGhimTinh.bottomAnchor, constant: -6),

            vachDuoiTinh.leadingAnchor.constraint(equalTo: khungGhimTinh.leadingAnchor),
            vachDuoiTinh.trailingAnchor.constraint(equalTo: khungGhimTinh.trailingAnchor),
            vachDuoiTinh.bottomAnchor.constraint(equalTo: khungGhimTinh.bottomAnchor),
            vachDuoiTinh.heightAnchor.constraint(equalToConstant: 0.8),

            cuonChinh.topAnchor.constraint(equalTo: khungGhimTinh.bottomAnchor),
            cuonChinh.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuonChinh.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuonChinh.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            khungGhimMon.topAnchor.constraint(equalTo: khungGhimTinh.bottomAnchor),
            khungGhimMon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungGhimMon.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            nutComboMonGhim.topAnchor.constraint(equalTo: khungGhimMon.topAnchor, constant: 6),
            nutComboMonGhim.leadingAnchor.constraint(equalTo: khungGhimMon.leadingAnchor, constant: 12),
            nutComboMonGhim.trailingAnchor.constraint(equalTo: khungGhimMon.trailingAnchor, constant: -12),
            nutComboMonGhim.bottomAnchor.constraint(equalTo: khungGhimMon.bottomAnchor, constant: -6),

            vachDuoiMon.leadingAnchor.constraint(equalTo: khungGhimMon.leadingAnchor),
            vachDuoiMon.trailingAnchor.constraint(equalTo: khungGhimMon.trailingAnchor),
            vachDuoiMon.bottomAnchor.constraint(equalTo: khungGhimMon.bottomAnchor),
            vachDuoiMon.heightAnchor.constraint(equalToConstant: 0.8),

            nganChinh.topAnchor.constraint(equalTo: cuonChinh.contentLayoutGuide.topAnchor, constant: 8),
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

        // Dòng tiêu đề + vòng quay tải trong bảng modal
        let lbTitle = UILabel()
        lbTitle.text = "Chọn file Excel (.xlsx) hoặc dán link Google Sheet"
        lbTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
        lbTitle.textColor = BangMauBCTD.xanhChuDaoDam
        lbTitle.numberOfLines = 0

        vongQuayTai.hidesWhenStopped = true
        vongQuayTai.color = BangMauBCTD.xanhChuDao

        let hangTieuDe = UIStackView(arrangedSubviews: [lbTitle, vongQuayTai])
        hangTieuDe.axis = .horizontal
        hangTieuDe.alignment = .center
        hangTieuDe.spacing = 8
        stack.addArrangedSubview(hangTieuDe)

        // 2 nút chọn file Excel: Lũy kế & Realtime
        let nutChonLK = taoNutChinh(tieuDe: "📊 Nhập Excel Lũy kế", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutChonLK.addTarget(self, action: #selector(bamChonFileLK), for: .touchUpInside)

        let nutChonRT = taoNutChinh(tieuDe: "⚡ Nhập Excel Realtime", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutChonRT.addTarget(self, action: #selector(bamChonFileRT), for: .touchUpInside)

        let hangNutExcel = UIStackView(arrangedSubviews: [nutChonLK, nutChonRT])
        hangNutExcel.axis = .horizontal
        hangNutExcel.spacing = 8
        hangNutExcel.distribution = .fillEqually
        stack.addArrangedSubview(hangNutExcel)

        // Trạng thái 2 file đã nạp
        nhanFileLK.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanFileLK.textColor = BangMauBCTD.chuPhu
        nhanFileLK.text = "Lũy kế: Chưa chọn file (.xlsx)"
        nhanFileLK.numberOfLines = 0

        nhanFileRT.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanFileRT.textColor = BangMauBCTD.chuPhu
        nhanFileRT.text = "Realtime: Chưa chọn file (.xlsx)"
        nhanFileRT.numberOfLines = 0

        let khungTenFile = UIStackView(arrangedSubviews: [nhanFileLK, nhanFileRT])
        khungTenFile.axis = .vertical
        khungTenFile.spacing = 4
        stack.addArrangedSubview(khungTenFile)

        // Chừa sẵn chỗ nhập Link Google Sheet (Lũy kế & Realtime)
        let lbGSheet = UILabel()
        lbGSheet.text = "🔗 Link Google Sheet (tùy chọn — dán link để tải trực tiếp)"
        lbGSheet.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbGSheet.textColor = BangMauBCTD.chuChinh
        lbGSheet.numberOfLines = 0
        stack.addArrangedSubview(lbGSheet)

        stack.addArrangedSubview(taoHangLinkGSheet(
            field: oLinkGSheetLK,
            placeholder: "Dán link Google Sheet Lũy kế...",
            action: #selector(bamTaiGSheetLK)
        ))
        stack.addArrangedSubview(taoHangLinkGSheet(
            field: oLinkGSheetRT,
            placeholder: "Dán link Google Sheet Realtime...",
            action: #selector(bamTaiGSheetRT)
        ))

        nhanTrangThaiNguon.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTrangThaiNguon.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTrangThaiNguon.numberOfLines = 0
        nhanTrangThaiNguon.isHidden = true
        stack.addArrangedSubview(nhanTrangThaiNguon)
    }

    private func taoHangLinkGSheet(field: UITextField, placeholder: String, action: Selector) -> UIView {
        BangMauBCTD.apDungONhap(field, placeholder: placeholder)
        field.font = .systemFont(ofSize: 13, weight: .medium)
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
        // 3 tab con: 1. VTB | 2. XH 7 Tỉnh | 3. Thi đua (gọn nhẹ ngay dưới thanh ghim)
        segTabCon.selectedSegmentIndex = 0
        segTabCon.selectedSegmentTintColor = BangMauBCTD.vangSang
        segTabCon.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuTrenNenVang, .font: UIFont.systemFont(ofSize: 12, weight: .heavy)], for: .selected)
        segTabCon.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        segTabCon.addTarget(self, action: #selector(doiTabCon), for: .valueChanged)
        nganChinh.addArrangedSubview(segTabCon)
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
        tinhDangChon = tinhLuu.isEmpty ? "Quảng Ngãi" : tinhLuu
        capNhatChipTinh()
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
    @objc private func bamMoNguonDuLieu() {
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
        let nguoiTrinhBay = hopThoaiNguon ?? self
        nguoiTrinhBay.present(picker, animated: true)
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
        hopThoaiNguon?.view.endEditing(true)
        let link = (oLinkGSheetLK.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(link, forKey: Self.khoaLinkGSheetLK)
        taiTuGoogleSheet(link: link, loai: .luyKe)
    }

    @objc private func bamTaiGSheetRT() {
        view.endEditing(true)
        hopThoaiNguon?.view.endEditing(true)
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
        let t = tinhDangChon.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Quảng Ngãi" : t
    }

    private var dangChonTatCaTinh: Bool {
        tinhDangChon == Self.nhanTatCaTinh
    }

    private func capNhatChipTinh() {
        let dsTinh = duLieuDangXem?.danhSachTinh ?? ["Quảng Ngãi", "Quảng Nam", "Đà Nẵng", "Bình Định", "Thành phố Huế", "Kon Tum", "Gia Lai"]
        let dangChon = tuKhoaTinhHienTai
        let tieuDeNut = dangChonTatCaTinh ? "🌐  Tất cả tỉnh   ⌄" : "📍  Tỉnh: \(dangChon)   ⌄"
        nutComboTinh.setTitle(tieuDeNut, for: .normal)

        var actions: [UIAction] = [
            UIAction(
                title: "🌐 Tất cả tỉnh",
                state: dangChonTatCaTinh ? .on : .off
            ) { [weak self] _ in
                guard let self = self else { return }
                self.tinhDangChon = Self.nhanTatCaTinh
                UserDefaults.standard.set(Self.nhanTatCaTinh, forKey: Self.khoaTinhDaChon)
                self.view.endEditing(true)
                self.capNhatChipTinh()
                self.veNoiDungHienTai()
            }
        ]

        for tinh in dsTinh {
            actions.append(UIAction(
                title: tinh,
                state: !dangChonTatCaTinh && BoPhanTichExcelThiDuaTinh.khopTinh(tinh, tuKhoa: dangChon) ? .on : .off
            ) { [weak self] _ in
                guard let self = self else { return }
                self.tinhDangChon = tinh
                UserDefaults.standard.set(tinh, forKey: Self.khoaTinhDaChon)
                self.view.endEditing(true)
                self.capNhatChipTinh()
                self.veNoiDungHienTai()
            })
        }
        nutComboTinh.menu = UIMenu(title: "Chọn tỉnh", children: actions)
    }

    // MARK: - Ghim Cố Định Ô Chọn Môn Khi Cuộn (Thi đua -> Lọc theo môn)
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView == cuonChinh else { return }
        capNhatTrangThaiGhimMon()
    }

    private func capNhatTrangThaiGhimMon() {
        guard tabConHienTai == .thiDua,
              cheDoTabThiDua == .locTheoMon,
              let nutGoc = nutComboMonTrongNoiDung,
              nutGoc.superview != nil,
              nutGoc.bounds.height > 0 else {
            khungGhimMon.isHidden = true
            return
        }
        let rectTrongView = nutGoc.convert(nutGoc.bounds, to: view)
        let nenGhim = rectTrongView.minY <= khungGhimTinh.frame.maxY + 4
        if khungGhimMon.isHidden == nenGhim {
            khungGhimMon.isHidden = !nenGhim
        }
    }

    // MARK: - Vẽ Nội Dung Theo Tab Con
    private func veNoiDungHienTai() {
        nutComboMonTrongNoiDung = nil
        khungGhimMon.isHidden = true
        nganNoiDung.arrangedSubviews.forEach {
            nganNoiDung.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard let dl = duLieuDangXem else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có file Excel \(cheDoHienTai.tenHienThi)",
                noiDung: "Bấm nút “📂 Nguồn” bên cạnh ô chọn tỉnh để nhập file Excel \(cheDoHienTai.tenHienThi) hoặc dán link Google Sheet."
            ))
            return
        }

        switch tabConHienTai {
        case .vtb:
            veTabVTB(dl)
        case .xepHangTinh:
            veTabXepHang7Tinh(dl)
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

        let kenhThuTu = ["TGD", "ĐMX", "ĐMS", "AAR"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: dongTinh.tinh) }
            .sorted { a, b in
                let ia = kenhThuTu.firstIndex(of: a.kenh.uppercased()) ?? 99
                let ib = kenhThuTu.firstIndex(of: b.kenh.uppercased()) ?? 99
                return ia < ib
            }

        // Nút Copy Text VTB (Xuất ảnh đã gộp vào nút icon góc phải trên cùng)
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy Text VTB", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyVTB), for: .touchUpInside)
        nganNoiDung.addArrangedSubview(nutCopy)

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
            dkQD: dongTinh.dkHTQD,
            coCotQD: dl.coCotQD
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
                dkQD: k.dkHTQD,
                coCotQD: dl.coCotQD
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
        dkQD: Double,
        coCotQD: Bool = true
    ) -> UIView {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true

        let mauH = BangMauBCTD.mauHeaderVTB(cho: mauHeader)
        let header = UIView()
        header.backgroundColor = mauH.nen
        header.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(header)

        let lbTitle = UILabel()
        lbTitle.text = tieuDe
        lbTitle.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbTitle.textColor = mauH.tieuDe
        lbTitle.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbTitle)

        let lbSub = UILabel()
        lbSub.text = phuDe
        lbSub.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbSub.textColor = mauH.phuDe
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
        if coCotQD {
            grid.addArrangedSubview(hang2)
        }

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
        let kenhThuTu = ["TGD", "ĐMX", "ĐMS", "AAR"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: d.tinh) }
            .sorted { (kenhThuTu.firstIndex(of: $0.kenh.uppercased()) ?? 99) < (kenhThuTu.firstIndex(of: $1.kenh.uppercased()) ?? 99) }

        let nc = dl.nhanCotVTB
        var lines: [String] = [
            "\(d.tinh) (\(dl.cheDo.tenHienThi)\(dl.thoiGianBaoCao.isEmpty ? "" : " - \(dl.thoiGianBaoCao)"))",
            "SL shop: \(d.slShop)",
            "\(nc.targetThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.targetThuc))",
            "\(nc.dtThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.dtThuc))",
            "\(nc.dkHTThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc))"
        ]
        if dl.coCotQD {
            lines.append("\(nc.targetQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.targetQD))")
            lines.append("\(nc.dtQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(d.dtQD))")
            lines.append("\(nc.dkHTQD): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD))")
        }
        for k in cacKenh {
            lines.append("")
            lines.append("* Kênh \(k.kenh):")
            lines.append("\(nc.targetThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.targetThuc))")
            lines.append("\(nc.dtThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.dtThuc))")
            lines.append("\(nc.dkHTThuc): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(k.dkHTThuc))")
            if dl.coCotQD {
                lines.append("\(nc.targetQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.targetQD))")
                lines.append("\(nc.dtQD): \(BoPhanTichExcelThiDuaTinh.dinhDangSoNguyen(k.dtQD))")
                lines.append("\(nc.dkHTQD): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(k.dkHTQD))")
            }
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy báo cáo VTB \(d.tinh)!")
    }

    @objc private func bamXuatAnhVTB() {
        guard let dl = duLieuDangXem,
              let d = dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }) else { return }
        let kenhThuTu = ["TGD", "ĐMX", "ĐMS", "AAR"]
        let cacKenh = dl.vtbKenh
            .filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: d.tinh) }
            .sorted { (kenhThuTu.firstIndex(of: $0.kenh.uppercased()) ?? 99) < (kenhThuTu.firstIndex(of: $1.kenh.uppercased()) ?? 99) }
        let img = BoVeAnhThiDuaTinh.veAnhVTBTinh(dongTinh: d, cacKenh: cacKenh, nhanCot: dl.nhanCotVTB, cheDo: dl.cheDo, thoiGian: dl.thoiGianBaoCao, coCotQD: dl.coCotQD)
        chiaSeAnh(img)
    }

    // MARK: - TAB 2: XẾP HẠNG 7 TỈNH VTB (CHỈ HIỂN THỊ % HOÀN THÀNH, KHÔNG HIỂN THỊ SỐ CHI TIẾT)
    private func danhSach7TinhSapXep(_ dl: DuLieuFileThiDuaTinh) -> [DongVTBTinh] {
        let dungQD = dl.coCotQD && xepHang7TinhTheoQD
        return dl.vtbTinh.sorted { a, b in
            if dungQD {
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

        // Nút Copy XH 7 tỉnh (Xuất ảnh đã gộp vào nút icon góc phải trên cùng)
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy XH 7 Tỉnh", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyXH7Tinh), for: .touchUpInside)
        nganNoiDung.addArrangedSubview(nutCopy)

        // Chọn tiêu chí xếp hạng (% HT Thực / % HT QĐ) — chỉ hiện khi file có cột QĐ
        if dl.coCotQD {
            let segTieuChi = UISegmentedControl(items: ["Xếp theo % HT Thực", "Xếp theo % HT QĐ"])
            segTieuChi.selectedSegmentIndex = xepHang7TinhTheoQD ? 1 : 0
            segTieuChi.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
            segTieuChi.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12.5, weight: .bold)], for: .selected)
            segTieuChi.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12.5, weight: .semibold)], for: .normal)
            segTieuChi.addTarget(self, action: #selector(doiTieuChiXH7Tinh(_:)), for: .valueChanged)
            nganNoiDung.addArrangedSubview(segTieuChi)
        }

        // Bảng xếp hạng 7 tỉnh (màu sắc chuẩn bảng Siêu thị: Top xanh lá + vạch trái, Giữa trắng, Cuối đỏ nhạt + vạch trái, không ghi Top/Bottom)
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

        // Header xanh ĐMX + tiêu đề vàng tươi (y hệt bảng Kênh TGD)
        let headerBar = UIView()
        headerBar.backgroundColor = BangMauBCTD.xanhChuDao

        let lbTitleBar = UILabel()
        lbTitleBar.text = "XẾP HẠNG \(dsSapXep.count) TỈNH — \(dl.cheDo.tenHienThi.uppercased())"
        lbTitleBar.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbTitleBar.textColor = BangMauBCTD.vangSang

        let lbSubBar = UILabel()
        lbSubBar.text = dl.thoiGianBaoCao.isEmpty ? ((dl.coCotQD && xepHang7TinhTheoQD) ? "Theo % QĐ" : "Theo % Thực") : dl.thoiGianBaoCao
        lbSubBar.font = .systemFont(ofSize: 12, weight: .bold)
        lbSubBar.textColor = .white
        lbSubBar.setContentHuggingPriority(.required, for: .horizontal)

        let hangBar = UIStackView(arrangedSubviews: [lbTitleBar, lbSubBar])
        hangBar.axis = .horizontal
        hangBar.spacing = 8
        hangBar.alignment = .center
        hangBar.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(hangBar)
        NSLayoutConstraint.activate([
            hangBar.topAnchor.constraint(equalTo: headerBar.topAnchor, constant: 10),
            hangBar.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 12),
            hangBar.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor, constant: -12),
            hangBar.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: -10)
        ])
        st.addArrangedSubview(headerBar)

        // Subheader cột nền xám nhạt
        let header = UIView()
        header.backgroundColor = BangMauBCTD.nenThePhu

        let lbH1 = UILabel()
        lbH1.text = "XH"
        lbH1.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH1.textColor = BangMauBCTD.chuPhu
        lbH1.textAlignment = .center
        lbH1.widthAnchor.constraint(equalToConstant: 44).isActive = true

        let lbH2 = UILabel()
        lbH2.text = "TỈNH / TP"
        lbH2.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH2.textColor = BangMauBCTD.chuPhu

        let lbH3 = UILabel()
        lbH3.text = "% HT THỰC"
        lbH3.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbH3.textColor = BangMauBCTD.chuPhu
        lbH3.textAlignment = .right
        lbH3.widthAnchor.constraint(equalToConstant: 74).isActive = true

        var subHeaders: [UIView] = [lbH1, lbH2, lbH3]
        if dl.coCotQD {
            let lbH4 = UILabel()
            lbH4.text = "% HT QĐ"
            lbH4.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbH4.textColor = BangMauBCTD.chuPhu
            lbH4.textAlignment = .right
            lbH4.widthAnchor.constraint(equalToConstant: 70).isActive = true
            subHeaders.append(lbH4)
        }

        let hangH = UIStackView(arrangedSubviews: subHeaders)
        hangH.axis = .horizontal
        hangH.spacing = 6
        hangH.alignment = .center
        hangH.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(hangH)
        NSLayoutConstraint.activate([
            hangH.topAnchor.constraint(equalTo: header.topAnchor, constant: 7),
            hangH.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 10),
            hangH.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -10),
            hangH.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -7)
        ])
        st.addArrangedSubview(header)

        let tuKhoa = tuKhoaTinhHienTai
        let soTop = max(1, Int((Double(dsSapXep.count) * 0.35).rounded(.down))) // 7 tỉnh -> 2 tỉnh đầu xanh lá
        let soBot = max(1, Int((Double(dsSapXep.count) * 0.35).rounded(.down))) // 7 tỉnh -> 2 tỉnh cuối đỏ nhạt

        for (idx, d) in dsSapXep.enumerated() {
            let laTop = (idx < soTop)
            let laBot = (idx >= dsSapXep.count - soBot) && !laTop
            let laChon = BoPhanTichExcelThiDuaTinh.khopTinh(d.tinh, tuKhoa: tuKhoa)

            let mauNen: UIColor
            let mauNhan: UIColor
            if laTop {
                mauNen = BangMauBCTD.xanhDatNenDong
                mauNhan = BangMauBCTD.xanhDatChu
            } else if laBot {
                mauNen = BangMauBCTD.doYeuNenDong
                mauNhan = BangMauBCTD.doYeuChu
            } else {
                mauNen = (idx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
                mauNhan = BangMauBCTD.chuChinh
            }

            let dong = UIView()
            dong.backgroundColor = mauNen

            // Vạch màu bên trái 4pt cho nhóm đầu & nhóm cuối (y hệt bảng Siêu thị, không ghi chữ Top/Bottom)
            if laTop || laBot {
                let vach = UIView()
                vach.backgroundColor = mauNhan
                vach.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(vach)
                NSLayoutConstraint.activate([
                    vach.topAnchor.constraint(equalTo: dong.topAnchor),
                    vach.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                    vach.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                    vach.widthAnchor.constraint(equalToConstant: 4)
                ])
            }

            let lbHang = UILabel()
            lbHang.text = "\(idx + 1)/\(dsSapXep.count)"
            lbHang.font = .systemFont(ofSize: 13, weight: .heavy)
            lbHang.textColor = mauNhan
            lbHang.textAlignment = .center
            lbHang.widthAnchor.constraint(equalToConstant: 44).isActive = true

            let lbTinh = UILabel()
            lbTinh.text = laChon ? "\(d.tinh) 👈" : d.tinh
            lbTinh.font = .systemFont(ofSize: 14, weight: laChon ? .heavy : .bold)
            lbTinh.textColor = BangMauBCTD.chuChinh
            lbTinh.numberOfLines = 1

            let lbThuc = UILabel()
            lbThuc.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc)
            lbThuc.font = .systemFont(ofSize: 14.5, weight: .heavy)
            lbThuc.textColor = mauNhan
            lbThuc.textAlignment = .right
            lbThuc.widthAnchor.constraint(equalToConstant: 74).isActive = true

            var rowViews: [UIView] = [lbHang, lbTinh, lbThuc]
            if dl.coCotQD {
                let lbQD = UILabel()
                lbQD.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD)
                lbQD.font = .systemFont(ofSize: 14.5, weight: .heavy)
                lbQD.textColor = mauNhan
                lbQD.textAlignment = .right
                lbQD.widthAnchor.constraint(equalToConstant: 70).isActive = true
                rowViews.append(lbQD)
            }

            let hangDong = UIStackView(arrangedSubviews: rowViews)
            hangDong.axis = .horizontal
            hangDong.spacing = 6
            hangDong.alignment = .center
            hangDong.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(hangDong)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                hangDong.topAnchor.constraint(equalTo: dong.topAnchor, constant: 12),
                hangDong.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 10),
                hangDong.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                hangDong.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -12),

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
        let tieuChi = (dl.coCotQD && xepHang7TinhTheoQD) ? "% HT QĐ" : "% HT Thực"
        var lines: [String] = [
            "🏆 XẾP HẠNG \(ds.count) TỈNH VTB — \(dl.cheDo.tenHienThi.uppercased())\(dl.thoiGianBaoCao.isEmpty ? "" : " (\(dl.thoiGianBaoCao))")",
            "(Xếp theo \(tieuChi) • Chỉ hiển thị % hoàn thành)"
        ]
        for (i, d) in ds.enumerated() {
            let pThuc = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTThuc)
            if dl.coCotQD {
                let pQD = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(d.dkHTQD)
                lines.append("#\(i + 1) \(d.tinh): HT Thực \(pThuc) | HT QĐ \(pQD)")
            } else {
                lines.append("#\(i + 1) \(d.tinh): HT Thực \(pThuc)")
            }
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
            xepTheoQD: dl.coCotQD && xepHang7TinhTheoQD,
            coCotQD: dl.coCotQD
        )
        chiaSeAnh(img)
    }

    // MARK: - XẾP HẠNG DOANH THU SIÊU THỊ (THEO KÊNH — NẰM TRONG TAB THI ĐUA)
    private func laKenhDienMay(_ kenh: String) -> Bool {
        let up = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(kenh)
        return up.contains("dml") || up.contains("dmm") || up.contains("dms") || up.contains("dmx") || up.contains("dien may")
    }

    private func khopBoLocKenhST(_ kenh: String) -> Bool {
        if kenhSieuThiDangChon == "ALL" { return true }
        if kenhSieuThiDangChon == "DIEN_MAY" { return laKenhDienMay(kenh) }
        return chuanTenKenhMon(kenh) == kenhSieuThiDangChon
    }

    private func nhanKenhSieuThiHienTai(cacKenhThucTe: [String]) -> String {
        if kenhSieuThiDangChon == "ALL" {
            if cacKenhThucTe.count == 1, let k = cacKenhThucTe.first {
                return "Kênh \(k)"
            }
            return "Tất cả kênh"
        }
        if kenhSieuThiDangChon == "DIEN_MAY" {
            return "Kênh Điện máy"
        }
        return "Kênh \(kenhSieuThiDangChon)"
    }

    private func taoNutComboKenhSieuThi(cacKenh: [String]) -> UIButton {
        let nut = UIButton(type: .system)
        nut.backgroundColor = BangMauBCTD.nenThe
        nut.layer.cornerRadius = 10
        nut.layer.borderWidth = 1.2
        nut.layer.borderColor = BangMauBCTD.vienThe.cgColor
        nut.contentHorizontalAlignment = .fill
        nut.contentEdgeInsets = UIEdgeInsets(top: 9, left: 12, bottom: 9, right: 12)
        nut.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nut.setTitleColor(BangMauBCTD.chuChinh, for: .normal)

        let nhan: String
        if kenhSieuThiDangChon == "ALL" {
            nhan = "🏷️  Kênh: Tất cả kênh   ⌄"
        } else if kenhSieuThiDangChon == "DIEN_MAY" {
            nhan = "⚡  Kênh: Điện máy (ĐML • ĐMM • ĐMS)   ⌄"
        } else {
            nhan = "🏷️  Kênh: \(kenhSieuThiDangChon)   ⌄"
        }
        nut.setTitle(nhan, for: .normal)

        var actions: [UIAction] = [
            UIAction(title: "Tất cả kênh", state: kenhSieuThiDangChon == "ALL" ? .on : .off) { [weak self] _ in
                self?.kenhSieuThiDangChon = "ALL"
                self?.veNoiDungHienTai()
            },
            UIAction(title: "⚡ Kênh Điện máy (ĐML, ĐMM, ĐMS)", state: kenhSieuThiDangChon == "DIEN_MAY" ? .on : .off) { [weak self] _ in
                self?.kenhSieuThiDangChon = "DIEN_MAY"
                self?.veNoiDungHienTai()
            }
        ]
        for k in cacKenh {
            actions.append(UIAction(title: "Kênh \(k)", state: kenhSieuThiDangChon == k ? .on : .off) { [weak self] _ in
                self?.kenhSieuThiDangChon = k
                self?.veNoiDungHienTai()
            })
        }
        nut.menu = UIMenu(title: "Chọn kênh siêu thị", children: actions)
        nut.showsMenuAsPrimaryAction = true
        return nut
    }

    private func veTabXepHangDoanhThu(_ dl: DuLieuFileThiDuaTinh) {
        let tuKhoa = tuKhoaTinhHienTai

        let dsTheoTinh = dangChonTatCaTinh
            ? dl.sieuThi
            : dl.sieuThi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }

        guard !dsTheoTinh.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không có dữ liệu siêu thị cho “\(tuKhoa)”",
                noiDung: "Kiểm tra lại tên tỉnh hoặc file Excel có chứa sheet Sieuthi / RT_DTHU."
            ))
            return
        }

        let cacKenhCo = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(Set(dsTheoTinh.map { chuanTenKenhMon($0.kenhXepHang) })))
        if kenhSieuThiDangChon != "ALL" && kenhSieuThiDangChon != "DIEN_MAY" && !cacKenhCo.contains(kenhSieuThiDangChon) {
            kenhSieuThiDangChon = "ALL"
        }
        nganNoiDung.addArrangedSubview(taoNutComboKenhSieuThi(cacKenh: cacKenhCo))

        let dsFull = dsTheoTinh.filter { khopBoLocKenhST($0.kenhXepHang) }
        let tenTinhChuan = dangChonTatCaTinh ? "Tất cả tỉnh" : (dsFull.first?.tinh ?? tuKhoa)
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

        // Thanh tóm tắt Top / Giữa / Bot
        let lbTomTat = UILabel()
        lbTomTat.text = "📍 \(tenTinhChuan) (\(dl.cheDo.tenHienThi)): \(dsFull.count) ST  •  Top 35%: \(soTop)  •  Giữa: \(soGiua)  •  Bot 35%: \(soBot)"
        lbTomTat.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbTomTat.textColor = BangMauBCTD.xanhChuDaoDam
        lbTomTat.numberOfLines = 0
        nganNoiDung.addArrangedSubview(lbTomTat)

        // Hiển thị BẢNG siêu thị theo từng kênh (thay thế ảnh xem trước, chạm từng dòng để xem chi tiết)
        let dsHien = dsLoc
        danhSachSTDangHien = []
        if dsHien.isEmpty {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không có siêu thị phù hợp bộ lọc",
                noiDung: "Thử chọn lại bộ lọc Full / Top 35% / Bot 35% ở phía trên."
            ))
            return
        }

        let nhomTheoKenh = Dictionary(grouping: dsHien, by: { $0.kenhXepHang })
        let cacKenh = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(nhomTheoKenh.keys))

        for kenh in cacKenh {
            let dsKenh = (nhomTheoKenh[kenh] ?? []).sorted { a, b in
                if a.xepHangSo != b.xepHangSo { return a.xepHangSo < b.xepHangSo }
                return a.dkHTChinh > b.dkHTChinh
            }
            let topKenh = dsKenh.filter { $0.loaiXepHang == .top }.count
            let botKenh = dsKenh.filter { $0.loaiXepHang == .bottom }.count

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

            // Header Kênh
            let hKenh = UIView()
            hKenh.backgroundColor = BangMauBCTD.xanhChuDao
            let lbKenh = UILabel()
            lbKenh.text = "KÊNH \(kenh.uppercased()) — \(dsKenh.count) ST"
            lbKenh.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbKenh.textColor = BangMauBCTD.vangSang

            let lbTopBot = UILabel()
            lbTopBot.text = "Top: \(topKenh) • Bot: \(botKenh)"
            lbTopBot.font = .systemFont(ofSize: 12, weight: .bold)
            lbTopBot.textColor = .white
            lbTopBot.setContentHuggingPriority(.required, for: .horizontal)

            let hangHKenh = UIStackView(arrangedSubviews: [lbKenh, lbTopBot])
            hangHKenh.axis = .horizontal
            hangHKenh.spacing = 8
            hangHKenh.alignment = .center
            hangHKenh.translatesAutoresizingMaskIntoConstraints = false
            hKenh.addSubview(hangHKenh)
            NSLayoutConstraint.activate([
                hangHKenh.topAnchor.constraint(equalTo: hKenh.topAnchor, constant: 9),
                hangHKenh.leadingAnchor.constraint(equalTo: hKenh.leadingAnchor, constant: 12),
                hangHKenh.trailingAnchor.constraint(equalTo: hKenh.trailingAnchor, constant: -12),
                hangHKenh.bottomAnchor.constraint(equalTo: hKenh.bottomAnchor, constant: -9)
            ])
            st.addArrangedSubview(hKenh)

            // Header cột bảng
            let hCot = UIView()
            hCot.backgroundColor = BangMauBCTD.nenThePhu
            let c1 = UILabel(); c1.text = "XH"; c1.font = .systemFont(ofSize: 11, weight: .heavy); c1.textColor = BangMauBCTD.chuPhu; c1.textAlignment = .center; c1.widthAnchor.constraint(equalToConstant: 44).isActive = true
            let c2 = UILabel(); c2.text = "SIÊU THỊ / BOSS"; c2.font = .systemFont(ofSize: 11, weight: .heavy); c2.textColor = BangMauBCTD.chuPhu
            let c3 = UILabel(); c3.text = dl.coCotDK111 ? "DK T12" : "DK %"; c3.font = .systemFont(ofSize: 11, weight: .heavy); c3.textColor = BangMauBCTD.chuPhu; c3.textAlignment = .right; c3.widthAnchor.constraint(equalToConstant: 58).isActive = true
            let c4 = UILabel(); c4.text = "HẠNG"; c4.font = .systemFont(ofSize: 11, weight: .heavy); c4.textColor = BangMauBCTD.chuPhu; c4.textAlignment = .center; c4.widthAnchor.constraint(equalToConstant: 56).isActive = true

            let hangHCot = UIStackView(arrangedSubviews: [c1, c2, c3, c4])
            hangHCot.axis = .horizontal
            hangHCot.spacing = 6
            hangHCot.alignment = .center
            hangHCot.translatesAutoresizingMaskIntoConstraints = false
            hCot.addSubview(hangHCot)
            NSLayoutConstraint.activate([
                hangHCot.topAnchor.constraint(equalTo: hCot.topAnchor, constant: 6),
                hangHCot.leadingAnchor.constraint(equalTo: hCot.leadingAnchor, constant: 8),
                hangHCot.trailingAnchor.constraint(equalTo: hCot.trailingAnchor, constant: -8),
                hangHCot.bottomAnchor.constraint(equalTo: hCot.bottomAnchor, constant: -6)
            ])
            st.addArrangedSubview(hCot)

            // Các dòng siêu thị
            for (rIdx, item) in dsKenh.enumerated() {
                let globalIdx = danhSachSTDangHien.count
                danhSachSTDangHien.append(item)

                let dong = UIControl()
                dong.tag = globalIdx
                dong.addTarget(self, action: #selector(bamDongSieuThi(_:)), for: .touchUpInside)

                let mauNen: UIColor
                let mauChuXH: UIColor
                switch item.loaiXepHang {
                case .top:
                    mauNen = BangMauBCTD.xanhDatNenDong
                    mauChuXH = BangMauBCTD.xanhDatChu
                case .bottom:
                    mauNen = BangMauBCTD.doYeuNenDong
                    mauChuXH = BangMauBCTD.doYeuChu
                case .giua:
                    mauNen = (rIdx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
                    mauChuXH = BangMauBCTD.chuChinh
                }
                dong.backgroundColor = mauNen

                if item.loaiXepHang != .giua {
                    let vach = UIView()
                    vach.backgroundColor = mauChuXH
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

                let lbXH = UILabel()
                lbXH.text = item.slSTTrongKenh > 0 ? "\(item.xepHangSo)/\(item.slSTTrongKenh)" : "\(item.xepHangSo)"
                lbXH.font = .systemFont(ofSize: 12, weight: .heavy)
                lbXH.textColor = mauChuXH
                lbXH.textAlignment = .center
                lbXH.widthAnchor.constraint(equalToConstant: 44).isActive = true

                let lbTen = UILabel()
                lbTen.text = item.tenST
                lbTen.font = .systemFont(ofSize: 12.5, weight: .bold)
                lbTen.textColor = BangMauBCTD.chuChinh
                lbTen.numberOfLines = 2

                let bossNgan = item.boss.replacingOccurrences(of: "BOSS_", with: "")
                let tdST = dl.thiDuaSieuThi.first { td in
                    (!item.maChiNhanh.isEmpty && td.maST == item.maChiNhanh) ||
                    BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(td.tenST) == BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(item.tenST)
                }
                let chuoiTD: String
                if let td = tdST {
                    let xhTDStr = (td.xhST > 0 && td.slST > 0) ? " • XH TD: \(td.xhST)/\(td.slST)" : ""
                    chuoiTD = " • Đạt \(td.soNHDat)/\(td.tongNH) môn\(xhTDStr)"
                } else {
                    chuoiTD = ""
                }
                let lbBoss = UILabel()
                lbBoss.text = bossNgan + chuoiTD
                lbBoss.font = .systemFont(ofSize: 11, weight: .semibold)
                lbBoss.textColor = BangMauBCTD.chuPhu
                lbBoss.numberOfLines = 2

                let cotTen = UIStackView(arrangedSubviews: [lbTen, lbBoss])
                cotTen.axis = .vertical
                cotTen.spacing = 2

                let lbDK = UILabel()
                lbDK.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(item.dkHTChinh)
                lbDK.font = .systemFont(ofSize: 12.5, weight: .heavy)
                lbDK.textColor = mauChuXH
                lbDK.textAlignment = .right

                let cotDK = UIStackView(arrangedSubviews: [lbDK])
                cotDK.axis = .vertical
                cotDK.spacing = 1
                cotDK.widthAnchor.constraint(equalToConstant: 58).isActive = true
                if let dk2 = item.dkHTPhu {
                    let lbDK2 = UILabel()
                    lbDK2.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(dk2)
                    lbDK2.font = .systemFont(ofSize: 10.5, weight: .semibold)
                    lbDK2.textColor = BangMauBCTD.chuPhu
                    lbDK2.textAlignment = .right
                    cotDK.addArrangedSubview(lbDK2)
                }

                let lbBadge = UILabel()
                lbBadge.font = .systemFont(ofSize: 10.5, weight: .heavy)
                lbBadge.textAlignment = .center
                lbBadge.layer.cornerRadius = 6
                lbBadge.clipsToBounds = true
                lbBadge.widthAnchor.constraint(equalToConstant: 56).isActive = true
                lbBadge.heightAnchor.constraint(equalToConstant: 22).isActive = true
                switch item.loaiXepHang {
                case .top:
                    lbBadge.text = "TOP 35%"
                    lbBadge.backgroundColor = BangMauBCTD.xanhDatChu
                    lbBadge.textColor = .white
                case .bottom:
                    lbBadge.text = "BOT 35%"
                    lbBadge.backgroundColor = BangMauBCTD.doYeuChu
                    lbBadge.textColor = .white
                case .giua:
                    lbBadge.text = "—"
                    lbBadge.backgroundColor = .clear
                    lbBadge.textColor = BangMauBCTD.chuPhu
                }

                let hangDong = UIStackView(arrangedSubviews: [lbXH, cotTen, cotDK, lbBadge])
                hangDong.axis = .horizontal
                hangDong.spacing = 6
                hangDong.alignment = .center
                hangDong.isUserInteractionEnabled = false
                hangDong.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(hangDong)

                let ke = UIView()
                ke.backgroundColor = BangMauBCTD.vienThe
                ke.isUserInteractionEnabled = false
                ke.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(ke)

                NSLayoutConstraint.activate([
                    hangDong.topAnchor.constraint(equalTo: dong.topAnchor, constant: 8),
                    hangDong.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 8),
                    hangDong.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -8),
                    hangDong.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -8),

                    ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                    ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                    ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                    ke.heightAnchor.constraint(equalToConstant: 0.7)
                ])

                st.addArrangedSubview(dong)
            }

            nganNoiDung.addArrangedSubview(the)
        }
    }

    private func taoAnhSieuThiHienTai() -> UIImage? {
        guard let dl = duLieuDangXem else { return nil }
        let dsTheoTinh = dangChonTatCaTinh ? dl.sieuThi : dl.sieuThi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
        let dsFull = dsTheoTinh.filter { khopBoLocKenhST($0.kenhXepHang) }
        guard !dsFull.isEmpty else { return nil }
        let dsLoc: [DongSieuThiTinh]
        switch boLocSTHienTai {
        case .tatCa: dsLoc = dsFull
        case .top35: dsLoc = dsFull.filter { $0.loaiXepHang == .top }
        case .bot35: dsLoc = dsFull.filter { $0.loaiXepHang == .bottom }
        }
        let tenTinhChuan = dangChonTatCaTinh ? "Tất cả tỉnh" : (dsFull.first?.tinh ?? tuKhoaTinhHienTai)
        let dsVe = dsLoc.isEmpty ? dsFull : dsLoc
        let cacKenhVe = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(Set(dsVe.map { $0.kenhXepHang })))
        let tenKenh = nhanKenhSieuThiHienTai(cacKenhThucTe: cacKenhVe)
        let anh = BoVeAnhThiDuaTinh.veAnhSieuThiTheoKenh(
            tinh: tenTinhChuan,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            sieuThi: dsVe,
            coCotDK111: dl.coCotDK111,
            tenKenhLoc: tenKenh
        )
        anhSieuThiHienTai = anh
        return anh
    }

    @objc private func bamDongSieuThi(_ sender: UIControl) {
        let idx = sender.tag
        guard idx >= 0 && idx < danhSachSTDangHien.count else { return }
        let st = danhSachSTDangHien[idx]
        moManHinhTimSieuThi(chonTruocTenST: st.tenST)
    }

    @objc private func bamMoTimSieuThi() {
        moManHinhTimSieuThi(chonTruocTenST: nil)
    }

    private func moManHinhTimSieuThi(chonTruocTenST: String?) {
        guard duLieuLK != nil || duLieuRT != nil else {
            hienToast("⚠️ Anh hai nhập file Excel Lũy kế hoặc Realtime trước nhé!")
            return
        }
        let vc = ManHinhTimSieuThiVTB(
            duLieuLK: duLieuLK,
            duLieuRT: duLieuRT,
            cheDoUuTien: cheDoHienTai,
            chonTruocTenST: chonTruocTenST
        )
        present(vc, animated: true)
    }

    @objc private func doiBoLocST(_ sender: UISegmentedControl) {
        boLocSTHienTai = BoLocSieuThi(rawValue: sender.selectedSegmentIndex) ?? .tatCa
        veNoiDungHienTai()
    }

    @objc private func bamLuuAnhSieuThi() {
        guard let anh = taoAnhSieuThiHienTai() else { return }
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
        guard let anh = taoAnhSieuThiHienTai() else { return }
        chiaSeAnh(anh)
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
        // Thanh chuyển nhanh: Thi đua Tỉnh | Xếp hạng thi đua | Xếp hạng doanh thu | Lọc theo môn
        let segTDMode = UISegmentedControl(items: ["Thi đua Tỉnh", "XH Thi đua", "XH Doanh thu", "Lọc theo môn"])
        segTDMode.apportionsSegmentWidthsByContent = true
        segTDMode.selectedSegmentIndex = cheDoTabThiDua.rawValue
        segTDMode.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segTDMode.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 11.0, weight: .bold)], for: .selected)
        segTDMode.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 11.0, weight: .semibold)], for: .normal)
        segTDMode.addTarget(self, action: #selector(doiCheDoTabThiDua(_:)), for: .valueChanged)
        nganNoiDung.addArrangedSubview(segTDMode)

        switch cheDoTabThiDua {
        case .xepHangThiDua:
            veBangXHSieuThiTinh(dl)
            return
        case .xepHangDoanhThu:
            veTabXepHangDoanhThu(dl)
            return
        case .locTheoMon:
            veTabLocMonThiDua(dl)
            return
        case .thiDuaTinh:
            break
        }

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

        // Nút Copy cảnh báo Thi đua (Xuất ảnh đã gộp vào nút icon góc phải trên cùng)
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy Cảnh Báo Thi Đua", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyThiDua), for: .touchUpInside)
        nganNoiDung.addArrangedSubview(nutCopy)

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

    @objc private func doiCheDoTabThiDua(_ sender: UISegmentedControl) {
        cheDoTabThiDua = CheDoTabThiDua(rawValue: sender.selectedSegmentIndex) ?? .thiDuaTinh
        veNoiDungHienTai()
    }

    // MARK: - Lọc Môn Thi Đua Theo Môn (Sheet DATA THIDUA / DATA_THIDUA) — Xếp Hạng Top & Bottom
    private func nguonDataThiDuaMon(_ dl: DuLieuFileThiDuaTinh) -> [DongDataThiDuaMon] {
        if !dl.dataThiDuaMon.isEmpty {
            return dl.dataThiDuaMon
        }
        // Fallback nếu file không có sheet DATA_THIDUA nhưng có sheet BOSS / RT_THIDUA chứa danh sách môn từng siêu thị
        var fallback: [DongDataThiDuaMon] = []
        for st in dl.thiDuaSieuThi {
            for mon in st.cacMon {
                fallback.append(DongDataThiDuaMon(
                    tinh: st.tinh,
                    kenh: st.kenh,
                    boss: st.boss,
                    maKho: st.maST,
                    tenST: st.tenST,
                    tenMon: mon.tenMon,
                    target: nil,
                    thucHien: nil,
                    phanTramHT: mon.phanTram,
                    phanTramDK: nil,
                    xepHangGoc: st.xepHangThiDua
                ))
            }
        }
        return fallback
    }

    private func xepHangTopBotChoMon(_ ds: [DongDataThiDuaMon]) -> [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)] {
        let sorted = ds.sorted { a, b in
            if abs(a.phanTramHT - b.phanTramHT) > 0.00001 { return a.phanTramHT > b.phanTramHT }
            let dkA = a.phanTramDK ?? -1
            let dkB = b.phanTramDK ?? -1
            if abs(dkA - dkB) > 0.00001 { return dkA > dkB }
            return a.tenST.localizedCaseInsensitiveCompare(b.tenST) == .orderedAscending
        }
        let n = sorted.count
        let soTop = n >= 3 ? max(1, Int(round(Double(n) * 0.35))) : (n > 0 ? 1 : 0)
        let soBot = n >= 3 ? max(1, Int(round(Double(n) * 0.35))) : (n >= 2 ? 1 : 0)

        return sorted.enumerated().map { idx, item in
            let loai: LoaiXepHangST
            if idx < soTop && item.phanTramHT > 0.00001 {
                loai = .top
            } else if idx >= n - soBot {
                loai = .bottom
            } else {
                loai = .giua
            }
            return (hang: idx + 1, item: item, loai: loai)
        }
    }

    private func chuanTenKenhMon(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? "KHÁC" : s
    }

    private func nhomVaXepHangTheoKenh(
        _ dsCuaMon: [DongDataThiDuaMon]
    ) -> [(kenh: String, dsXepHang: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)])] {
        let grouped = Dictionary(grouping: dsCuaMon, by: { chuanTenKenhMon($0.kenh) })
        let cacKenh = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(grouped.keys))
        return cacKenh.map { kenh in
            let ds = grouped[kenh] ?? []
            return (kenh: kenh, dsXepHang: xepHangTopBotChoMon(ds))
        }
    }

    private func veTabLocMonThiDua(_ dl: DuLieuFileThiDuaTinh) {
        let tatCaBanGhi = nguonDataThiDuaMon(dl)
        guard !tatCaBanGhi.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có dữ liệu sheet DATA THIDUA",
                noiDung: "Hãy nạp file Excel có chứa sheet DATA_THIDUA (hoặc DATA THIDUA) để lọc môn thi đua theo từng siêu thị."
            ))
            return
        }

        let cacTinhCo = Set(tatCaBanGhi.map { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tinh) }.filter { !$0.isEmpty })
        let coNhieuTinh = cacTinhCo.count > 1

        let duLieuTheoPhamVi: [DongDataThiDuaMon]
        if coNhieuTinh && !dangChonTatCaTinh {
            let locTinh = tatCaBanGhi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
            duLieuTheoPhamVi = locTinh.isEmpty ? tatCaBanGhi : locTinh
        } else {
            duLieuTheoPhamVi = tatCaBanGhi
        }

        var dsMon: [String] = []
        var daCoMon = Set<String>()
        for r in duLieuTheoPhamVi {
            let key = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(r.tenMon)
            if !key.isEmpty && !daCoMon.contains(key) {
                daCoMon.insert(key)
                dsMon.append(r.tenMon)
            }
        }

        guard !dsMon.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không tìm thấy cột môn thi đua",
                noiDung: "Không nhận diện được danh sách môn thi đua trong sheet DATA THIDUA."
            ))
            return
        }

        if monThiDuaDangChon.isEmpty || !dsMon.contains(where: { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0) == BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon) }) {
            monThiDuaDangChon = dsMon[0]
        }

        let khoaMon = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon)
        let dsCuaMon = duLieuTheoPhamVi.filter { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenMon) == khoaMon }
        let tatCaNhomKenh = nhomVaXepHangTheoKenh(dsCuaMon)
        let dsTenKenh = tatCaNhomKenh.map { $0.kenh }

        if kenhLocMonDangChon != "ALL" && !dsTenKenh.contains(kenhLocMonDangChon) {
            kenhLocMonDangChon = "ALL"
        }

        let nhomKenhDangXem = kenhLocMonDangChon == "ALL"
            ? tatCaNhomKenh
            : tatCaNhomKenh.filter { $0.kenh == kenhLocMonDangChon }

        let tongST = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.count }
        let tongTop = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.filter { $0.loai == .top }.count }
        let tongGiua = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.filter { $0.loai == .giua }.count }
        let tongBot = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.filter { $0.loai == .bottom }.count }
        let tongDat = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.filter { $0.item.phanTramHT >= 1.0 }.count }

        // 1. Thẻ điều khiển: Combobox chọn môn + Combobox chọn kênh + Top/Bottom
        let theDieuKhien = UIView()
        theDieuKhien.backgroundColor = BangMauBCTD.nenThe
        theDieuKhien.layer.cornerRadius = 14
        theDieuKhien.layer.borderWidth = 1
        theDieuKhien.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let stDK = UIStackView()
        stDK.axis = .vertical
        stDK.spacing = 10
        stDK.translatesAutoresizingMaskIntoConstraints = false
        theDieuKhien.addSubview(stDK)
        NSLayoutConstraint.activate([
            stDK.topAnchor.constraint(equalTo: theDieuKhien.topAnchor, constant: 12),
            stDK.leadingAnchor.constraint(equalTo: theDieuKhien.leadingAnchor, constant: 12),
            stDK.trailingAnchor.constraint(equalTo: theDieuKhien.trailingAnchor, constant: -12),
            stDK.bottomAnchor.constraint(equalTo: theDieuKhien.bottomAnchor, constant: -12)
        ])

        let lbChonMon = UILabel()
        lbChonMon.text = "🎯 Chọn môn thi đua (\(dsMon.count) môn • chia theo kênh ST)"
        lbChonMon.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbChonMon.textColor = BangMauBCTD.chuPhu
        stDK.addArrangedSubview(lbChonMon)

        let nutComboMon = UIButton(type: .system)
        nutComboMon.backgroundColor = BangMauBCTD.nenThePhu
        nutComboMon.layer.cornerRadius = 10
        nutComboMon.layer.borderWidth = 1.4
        nutComboMon.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.55).cgColor
        nutComboMon.contentHorizontalAlignment = .fill
        nutComboMon.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutComboMon.titleLabel?.font = .systemFont(ofSize: 14, weight: .heavy)
        nutComboMon.titleLabel?.lineBreakMode = .byTruncatingTail
        nutComboMon.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutComboMon.setTitle("📌  \(monThiDuaDangChon)   ⌄", for: .normal)

        let menuActions = dsMon.map { tenMon in
            UIAction(
                title: tenMon,
                state: BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(tenMon) == BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon) ? .on : .off
            ) { [weak self] _ in
                self?.monThiDuaDangChon = tenMon
                self?.veNoiDungHienTai()
            }
        }
        nutComboMon.menu = UIMenu(title: "Chọn môn thi đua", children: menuActions)
        nutComboMon.showsMenuAsPrimaryAction = true
        stDK.addArrangedSubview(nutComboMon)

        // Đồng bộ nút ghim chọn môn cố định khi cuộn xuống
        nutComboMonTrongNoiDung = nutComboMon
        nutComboMonGhim.setTitle("📌  \(monThiDuaDangChon)   ⌄", for: .normal)
        nutComboMonGhim.menu = UIMenu(title: "Chọn môn thi đua", children: menuActions)
        DispatchQueue.main.async { [weak self] in
            self?.capNhatTrangThaiGhimMon()
        }

        // Combobox lọc nhanh theo Kênh (Tất cả kênh / ĐML / ĐMM / ĐMS / TGD...)
        if dsTenKenh.count > 1 {
            let nutComboKenh = UIButton(type: .system)
            nutComboKenh.backgroundColor = BangMauBCTD.nenThePhu
            nutComboKenh.layer.cornerRadius = 10
            nutComboKenh.layer.borderWidth = 1.2
            nutComboKenh.layer.borderColor = BangMauBCTD.vienThe.cgColor
            nutComboKenh.contentHorizontalAlignment = .fill
            nutComboKenh.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
            nutComboKenh.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
            nutComboKenh.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            let nhanKenh = kenhLocMonDangChon == "ALL"
                ? "🏷️  Kênh: Tất cả (\(dsTenKenh.joined(separator: ", ")))   ⌄"
                : "🏷️  Kênh: \(kenhLocMonDangChon)   ⌄"
            nutComboKenh.setTitle(nhanKenh, for: .normal)

            var kenhActions: [UIAction] = [
                UIAction(title: "Tất cả kênh (\(dsTenKenh.count) kênh)", state: kenhLocMonDangChon == "ALL" ? .on : .off) { [weak self] _ in
                    self?.kenhLocMonDangChon = "ALL"
                    self?.veNoiDungHienTai()
                }
            ]
            for nk in tatCaNhomKenh {
                kenhActions.append(UIAction(
                    title: "Kênh \(nk.kenh) (\(nk.dsXepHang.count) ST)",
                    state: kenhLocMonDangChon == nk.kenh ? .on : .off
                ) { [weak self] _ in
                    self?.kenhLocMonDangChon = nk.kenh
                    self?.veNoiDungHienTai()
                })
            }
            nutComboKenh.menu = UIMenu(title: "Lọc theo kênh siêu thị", children: kenhActions)
            nutComboKenh.showsMenuAsPrimaryAction = true
            stDK.addArrangedSubview(nutComboKenh)
        }

        let segTopBot = UISegmentedControl(items: [
            "Tất cả (\(tongST))",
            "🏆 Top (\(tongTop))",
            "🔻 Bottom (\(tongBot))"
        ])
        segTopBot.selectedSegmentIndex = boLocTopBotMon
        segTopBot.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segTopBot.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .selected)
        segTopBot.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        segTopBot.addTarget(self, action: #selector(doiBoLocTopBotMon(_:)), for: .valueChanged)
        stDK.addArrangedSubview(segTopBot)

        let lbTomTat = UILabel()
        lbTomTat.text = "📊 Đạt ≥100%: \(tongDat)/\(tongST) ST  •  Top: \(tongTop)  •  Giữa: \(tongGiua)  •  Bottom: \(tongBot)"
        lbTomTat.font = .systemFont(ofSize: 12, weight: .semibold)
        lbTomTat.textColor = BangMauBCTD.chuPhu
        lbTomTat.numberOfLines = 0
        stDK.addArrangedSubview(lbTomTat)

        let nutCopyMon = taoNutChinh(tieuDe: "📋 Copy Xếp Hạng Top/Bottom Theo Kênh", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutCopyMon.addTarget(self, action: #selector(bamCopyXepHangMonThiDua), for: .touchUpInside)
        stDK.addArrangedSubview(nutCopyMon)

        nganNoiDung.addArrangedSubview(theDieuKhien)

        // 2. Render từng bảng xếp hạng riêng cho mỗi kênh siêu thị (ĐML, ĐMM, ĐMS, TGD...)
        let tieuDeLoc = boLocTopBotMon == 1 ? "TOP" : (boLocTopBotMon == 2 ? "BOTTOM" : "TOP & BOTTOM")

        for nhom in nhomKenhDangXem {
            let dsHienThi: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]
            if boLocTopBotMon == 1 {
                dsHienThi = nhom.dsXepHang.filter { $0.loai == .top }
            } else if boLocTopBotMon == 2 {
                dsHienThi = nhom.dsXepHang.filter { $0.loai == .bottom }.reversed()
            } else {
                dsHienThi = nhom.dsXepHang
            }
            if dsHienThi.isEmpty { continue }

            let kTop = nhom.dsXepHang.filter { $0.loai == .top }.count
            let kBot = nhom.dsXepHang.filter { $0.loai == .bottom }.count

            let theBang = UIView()
            theBang.backgroundColor = BangMauBCTD.nenThe
            theBang.layer.cornerRadius = 14
            theBang.layer.borderWidth = 1
            theBang.layer.borderColor = BangMauBCTD.vienThe.cgColor
            theBang.clipsToBounds = true

            let stBang = UIStackView()
            stBang.axis = .vertical
            stBang.spacing = 0
            stBang.translatesAutoresizingMaskIntoConstraints = false
            theBang.addSubview(stBang)
            NSLayoutConstraint.activate([
                stBang.topAnchor.constraint(equalTo: theBang.topAnchor),
                stBang.leadingAnchor.constraint(equalTo: theBang.leadingAnchor),
                stBang.trailingAnchor.constraint(equalTo: theBang.trailingAnchor),
                stBang.bottomAnchor.constraint(equalTo: theBang.bottomAnchor)
            ])

            let header = UIView()
            header.backgroundColor = BangMauBCTD.xanhChuDao
            let lbH = UILabel()
            lbH.text = "🏷️ KÊNH \(nhom.kenh.uppercased()) • \(tieuDeLoc) (\(dsHienThi.count)/\(nhom.dsXepHang.count) ST • Top \(kTop) • Bot \(kBot))"
            lbH.font = .systemFont(ofSize: 12.5, weight: .heavy)
            lbH.textColor = BangMauBCTD.vangSang
            lbH.numberOfLines = 0
            lbH.translatesAutoresizingMaskIntoConstraints = false
            header.addSubview(lbH)
            NSLayoutConstraint.activate([
                lbH.topAnchor.constraint(equalTo: header.topAnchor, constant: 9),
                lbH.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
                lbH.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),
                lbH.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -9)
            ])
            stBang.addArrangedSubview(header)

            for (idx, row) in dsHienThi.enumerated() {
                let item = row.item
                let dong = UIView()
                let mauNhan: UIColor
                let tenBadge: String
                let nenDong: UIColor
                switch row.loai {
                case .top:
                    mauNhan = BangMauBCTD.xanhDatChu
                    tenBadge = "TOP"
                    nenDong = BangMauBCTD.xanhDatNenDong
                case .bottom:
                    mauNhan = BangMauBCTD.doYeuChu
                    tenBadge = "BOT"
                    nenDong = BangMauBCTD.doYeuNenDong
                case .giua:
                    mauNhan = BangMauBCTD.vangKhaChu
                    tenBadge = "GIỮA"
                    nenDong = (idx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
                }
                dong.backgroundColor = nenDong

                let lbXH = UILabel()
                lbXH.text = "#\(row.hang)"
                lbXH.font = .monospacedDigitSystemFont(ofSize: 13, weight: .heavy)
                lbXH.textColor = mauNhan
                lbXH.textAlignment = .center
                lbXH.widthAnchor.constraint(equalToConstant: 34).isActive = true

                let lbTen = UILabel()
                lbTen.text = item.tenST
                lbTen.font = .systemFont(ofSize: 13, weight: .bold)
                lbTen.textColor = BangMauBCTD.chuChinh
                lbTen.numberOfLines = 2

                var phuParts: [String] = []
                if !item.maKho.isEmpty { phuParts.append("Mã \(item.maKho)") }
                if !item.boss.isEmpty { phuParts.append(item.boss) }
                if dangChonTatCaTinh && !item.tinh.isEmpty { phuParts.append(item.tinh) }
                if let dk = item.phanTramDK {
                    phuParts.append("DK \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(dk))")
                }

                let lbPhu = UILabel()
                lbPhu.text = phuParts.joined(separator: " • ")
                lbPhu.font = .systemFont(ofSize: 11, weight: .medium)
                lbPhu.textColor = BangMauBCTD.chuPhu
                lbPhu.numberOfLines = 1

                let cotTen = UIStackView(arrangedSubviews: phuParts.isEmpty ? [lbTen] : [lbTen, lbPhu])
                cotTen.axis = .vertical
                cotTen.spacing = 2

                let lbPct = UILabel()
                lbPct.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(item.phanTramHT)
                lbPct.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
                lbPct.textColor = mauNhan
                lbPct.textAlignment = .right
                lbPct.setContentHuggingPriority(.required, for: .horizontal)

                let badge = UILabel()
                badge.text = " \(tenBadge) "
                badge.font = .systemFont(ofSize: 10.5, weight: .heavy)
                badge.textColor = .white
                badge.backgroundColor = mauNhan
                badge.layer.cornerRadius = 5
                badge.clipsToBounds = true
                badge.textAlignment = .center
                badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 40).isActive = true

                let cotPhai = UIStackView(arrangedSubviews: [lbPct, badge])
                cotPhai.axis = .vertical
                cotPhai.spacing = 3
                cotPhai.alignment = .trailing
                cotPhai.setContentHuggingPriority(.required, for: .horizontal)

                let hang = UIStackView(arrangedSubviews: [lbXH, cotTen, cotPhai])
                hang.axis = .horizontal
                hang.spacing = 8
                hang.alignment = .center
                hang.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(hang)
                NSLayoutConstraint.activate([
                    hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 8),
                    hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 8),
                    hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                    hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -8)
                ])

                stBang.addArrangedSubview(dong)
                if idx < dsHienThi.count - 1 {
                    let line = UIView()
                    line.backgroundColor = BangMauBCTD.vienThe
                    line.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                    stBang.addArrangedSubview(line)
                }
            }

            nganNoiDung.addArrangedSubview(theBang)
        }
    }

    @objc private func doiBoLocTopBotMon(_ sender: UISegmentedControl) {
        boLocTopBotMon = sender.selectedSegmentIndex
        veNoiDungHienTai()
    }

    @objc private func bamCopyXepHangMonThiDua() {
        guard let dl = duLieuDangXem else { return }
        let tatCa = nguonDataThiDuaMon(dl)
        let cacTinhCo = Set(tatCa.map { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tinh) }.filter { !$0.isEmpty })
        let theoPhamVi = (cacTinhCo.count > 1 && !dangChonTatCaTinh)
            ? tatCa.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
            : tatCa
        let khoaMon = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon)
        let dsCuaMon = theoPhamVi.filter { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenMon) == khoaMon }
        let tatCaNhomKenh = nhomVaXepHangTheoKenh(dsCuaMon)
        let nhomCanCopy = kenhLocMonDangChon == "ALL"
            ? tatCaNhomKenh
            : tatCaNhomKenh.filter { $0.kenh == kenhLocMonDangChon }
        guard !nhomCanCopy.isEmpty else { return }

        let phamViText = (cacTinhCo.count > 1 && !dangChonTatCaTinh) ? tuKhoaTinhHienTai : "Tất cả ST"
        var lines: [String] = [
            "🎯 XẾP HẠNG MÔN: \(monThiDuaDangChon.uppercased()) (\(phamViText) • \(dl.cheDo.tenHienThi))"
        ]
        for nhom in nhomCanCopy {
            let topList = nhom.dsXepHang.filter { $0.loai == .top }
            let botList = nhom.dsXepHang.filter { $0.loai == .bottom }.reversed()
            lines.append("")
            lines.append("🏷️ KÊNH \(nhom.kenh.uppercased()) (\(nhom.dsXepHang.count) ST):")
            lines.append("  🏆 TOP (\(topList.count) ST):")
            for r in topList {
                lines.append("    #\(r.hang) \(r.item.tenST): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(r.item.phanTramHT))")
            }
            lines.append("  🔻 BOTTOM (\(botList.count) ST):")
            for r in botList {
                lines.append("    #\(r.hang) \(r.item.tenST): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(r.item.phanTramHT))")
            }
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy Top/Bottom theo kênh môn \(monThiDuaDangChon)!")
    }

    @objc private func bamXuatAnhLocMonThiDua() {
        guard let dl = duLieuDangXem else { return }
        let tatCa = nguonDataThiDuaMon(dl)
        let cacTinhCo = Set(tatCa.map { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tinh) }.filter { !$0.isEmpty })
        let theoPhamVi = (cacTinhCo.count > 1 && !dangChonTatCaTinh)
            ? tatCa.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
            : tatCa
        let khoaMon = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon)
        let dsCuaMon = theoPhamVi.filter { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenMon) == khoaMon }
        let tatCaNhomKenh = nhomVaXepHangTheoKenh(dsCuaMon)
        let nhomDangXem = kenhLocMonDangChon == "ALL"
            ? tatCaNhomKenh
            : tatCaNhomKenh.filter { $0.kenh == kenhLocMonDangChon }

        let tieuDeLoc = boLocTopBotMon == 1 ? "TOP" : (boLocTopBotMon == 2 ? "BOTTOM" : "TOP & BOTTOM")
        let phamViText = (cacTinhCo.count > 1 && !dangChonTatCaTinh) ? "Tỉnh \(tuKhoaTinhHienTai)" : "Tất cả siêu thị"

        let duLieuAnh = nhomDangXem.map { nhom -> (kenh: String, tongST: Int, soTop: Int, soBot: Int, dsHienThi: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]) in
            let dsHien: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]
            if boLocTopBotMon == 1 {
                dsHien = nhom.dsXepHang.filter { $0.loai == .top }
            } else if boLocTopBotMon == 2 {
                dsHien = nhom.dsXepHang.filter { $0.loai == .bottom }.reversed()
            } else {
                dsHien = nhom.dsXepHang
            }
            return (
                kenh: nhom.kenh,
                tongST: nhom.dsXepHang.count,
                soTop: nhom.dsXepHang.filter { $0.loai == .top }.count,
                soBot: nhom.dsXepHang.filter { $0.loai == .bottom }.count,
                dsHienThi: dsHien
            )
        }.filter { !$0.dsHienThi.isEmpty }

        guard !duLieuAnh.isEmpty else {
            hienToast("⚠️ Không có dữ liệu để xuất ảnh.")
            return
        }

        let img = BoVeAnhThiDuaTinh.veAnhLocMonThiDua(
            tenMon: monThiDuaDangChon,
            phamVi: phamViText,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            tieuDeLoc: tieuDeLoc,
            cacNhomKenh: duLieuAnh
        )
        chiaSeAnh(img)
    }

    private func layDuLieuBangXHSTTinh(_ dl: DuLieuFileThiDuaTinh) -> (
        tinh: String,
        cot3Header: String,
        cot4Header: String,
        cacDong: [(maKho: String, tenST: String, kenh: String, cot3: String, cot4: String, cot3Bang0: Bool, cot4Bang0: Bool, cot4Bang1: Bool)]
    ) {
        let tuKhoa = tuKhoaTinhHienTai

        // Ưu tiên dùng DATA_THIDUA (Realtime: đúng 4 cột Mã Kho | Tên Siêu Thị | % Hoàn thành Realtime | DK % HT)
        let dsRT = dangChonTatCaTinh ? dl.xhSieuThiRT : dl.xhSieuThiRT.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }
        if !dsRT.isEmpty {
            let tenTinh = dangChonTatCaTinh ? "Tất cả tỉnh" : (dsRT.first?.tinh ?? tuKhoa)
            let sorted = dsRT.sorted { a, b in
                let na = BoVeAnhThiDuaTinh.nhomKenhBangXH(a.kenh)
                let nb = BoVeAnhThiDuaTinh.nhomKenhBangXH(b.kenh)
                if na != nb { return na < nb }
                if a.soMonDK != b.soMonDK { return a.soMonDK > b.soMonDK }
                if a.soMonRT != b.soMonRT { return a.soMonRT > b.soMonRT }
                return a.tenST < b.tenST
            }
            let rows = sorted.map { item in
                (
                    maKho: item.maKho,
                    tenST: item.tenST,
                    kenh: item.kenh,
                    cot3: "\(item.soMonRT)",
                    cot4: "\(item.soMonDK)",
                    cot3Bang0: item.soMonRT == 0,
                    cot4Bang0: item.soMonDK == 0,
                    cot4Bang1: item.soMonDK == 1
                )
            }
            return (tenTinh, "% Hoàn thành\nRealtime", "DK % HT", rows)
        }

        // Nếu đang xem file Lũy kế -> dùng sheet BOSS (Mã ST | Tên Siêu Thị | Số NH Đạt | Tỷ lệ Đạt)
        let dsBoss = dangChonTatCaTinh ? dl.thiDuaSieuThi : dl.thiDuaSieuThi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }
        let tenTinh = dangChonTatCaTinh ? "Tất cả tỉnh" : (dsBoss.first?.tinh ?? tuKhoa)
        let sorted = dsBoss.sorted { a, b in
            let na = BoVeAnhThiDuaTinh.nhomKenhBangXH(a.kenh)
            let nb = BoVeAnhThiDuaTinh.nhomKenhBangXH(b.kenh)
            if na != nb { return na < nb }
            if a.soNHDat != b.soNHDat { return a.soNHDat > b.soNHDat }
            return a.tyLeDat > b.tyLeDat
        }
        let rows = sorted.map { item in
            (
                maKho: item.maST,
                tenST: item.tenST,
                kenh: item.kenh,
                cot3: "\(item.soNHDat)/\(item.tongNH)",
                cot4: BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(item.tyLeDat),
                cot3Bang0: item.soNHDat == 0,
                cot4Bang0: item.soNHDat == 0,
                cot4Bang1: item.soNHDat == 1
            )
        }
        return (tenTinh, "Số NH\nĐạt (LK)", "Tỷ lệ\nĐạt", rows)
    }

    private func veBangXHSieuThiTinh(_ dl: DuLieuFileThiDuaTinh) {
        let data = layDuLieuBangXHSTTinh(dl)
        guard !data.cacDong.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có dữ liệu bảng xếp hạng thi đua cho “\(tuKhoaTinhHienTai)”",
                noiDung: "Nhập file Excel Realtime (có sheet Data thidua RT / DATA_THIDUA) hoặc file Lũy kế (có sheet BOSS) để xem bảng này."
            ))
            return
        }

        let cacKenhCo = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(Set(data.cacDong.map { chuanTenKenhMon($0.kenh) })))
        if kenhSieuThiDangChon != "ALL" && kenhSieuThiDangChon != "DIEN_MAY" && !cacKenhCo.contains(kenhSieuThiDangChon) {
            kenhSieuThiDangChon = "ALL"
        }
        if !cacKenhCo.isEmpty {
            nganNoiDung.addArrangedSubview(taoNutComboKenhSieuThi(cacKenh: cacKenhCo))
        }

        let dongLocKenh = data.cacDong.filter { khopBoLocKenhST($0.kenh) }
        guard !dongLocKenh.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không có siêu thị thuộc kênh đang chọn",
                noiDung: "Thử chọn lại bộ lọc kênh ở phía trên."
            ))
            return
        }

        // Phân theo từng kênh siêu thị (y hệt giao diện thẻ KÊNH TGD: top đầu xanh lá + vạch trái, giữa trắng, top cuối đỏ nhạt + vạch trái, không ghi Top/Bottom)
        let nhomTheoKenh = Dictionary(grouping: dongLocKenh, by: { $0.kenh.isEmpty ? "KHÁC" : $0.kenh })
        let cacKenh = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(nhomTheoKenh.keys))

        for kenh in cacKenh {
            let dsKenh = nhomTheoKenh[kenh] ?? []
            guard !dsKenh.isEmpty else { continue }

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

            // Header Kênh màu xanh ĐMX + chữ vàng
            let hKenh = UIView()
            hKenh.backgroundColor = BangMauBCTD.xanhChuDao
            let lbKenh = UILabel()
            lbKenh.text = "KÊNH \(kenh.uppercased()) — \(dsKenh.count) ST"
            lbKenh.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbKenh.textColor = BangMauBCTD.vangSang

            let lbTinh = UILabel()
            lbTinh.text = "\(data.tinh) • \(dl.cheDo.tenHienThi)"
            lbTinh.font = .systemFont(ofSize: 12, weight: .bold)
            lbTinh.textColor = .white
            lbTinh.setContentHuggingPriority(.required, for: .horizontal)

            let hangHKenh = UIStackView(arrangedSubviews: [lbKenh, lbTinh])
            hangHKenh.axis = .horizontal
            hangHKenh.spacing = 8
            hangHKenh.alignment = .center
            hangHKenh.translatesAutoresizingMaskIntoConstraints = false
            hKenh.addSubview(hangHKenh)
            NSLayoutConstraint.activate([
                hangHKenh.topAnchor.constraint(equalTo: hKenh.topAnchor, constant: 9),
                hangHKenh.leadingAnchor.constraint(equalTo: hKenh.leadingAnchor, constant: 12),
                hangHKenh.trailingAnchor.constraint(equalTo: hKenh.trailingAnchor, constant: -12),
                hangHKenh.bottomAnchor.constraint(equalTo: hKenh.bottomAnchor, constant: -9)
            ])
            st.addArrangedSubview(hKenh)

            // Header cột nền xám nhạt
            let hCot = UIView()
            hCot.backgroundColor = BangMauBCTD.nenThePhu
            let h1 = UILabel(); h1.text = "MÃ KHO"; h1.font = .systemFont(ofSize: 11, weight: .heavy); h1.textColor = BangMauBCTD.chuPhu; h1.textAlignment = .center; h1.widthAnchor.constraint(equalToConstant: 48).isActive = true
            let h2 = UILabel(); h2.text = "TÊN SIÊU THỊ"; h2.font = .systemFont(ofSize: 11, weight: .heavy); h2.textColor = BangMauBCTD.chuPhu
            let h3 = UILabel(); h3.text = data.cot3Header.replacingOccurrences(of: "\n", with: " "); h3.font = .systemFont(ofSize: 10.5, weight: .heavy); h3.textColor = BangMauBCTD.chuPhu; h3.textAlignment = .center; h3.numberOfLines = 2; h3.widthAnchor.constraint(equalToConstant: 58).isActive = true
            let h4 = UILabel(); h4.text = data.cot4Header.replacingOccurrences(of: "\n", with: " "); h4.font = .systemFont(ofSize: 10.5, weight: .heavy); h4.textColor = BangMauBCTD.chuPhu; h4.textAlignment = .center; h4.numberOfLines = 2; h4.widthAnchor.constraint(equalToConstant: 52).isActive = true

            let hangHCot = UIStackView(arrangedSubviews: [h1, h2, h3, h4])
            hangHCot.axis = .horizontal
            hangHCot.spacing = 6
            hangHCot.alignment = .center
            hangHCot.translatesAutoresizingMaskIntoConstraints = false
            hCot.addSubview(hangHCot)
            NSLayoutConstraint.activate([
                hangHCot.topAnchor.constraint(equalTo: hCot.topAnchor, constant: 6),
                hangHCot.leadingAnchor.constraint(equalTo: hCot.leadingAnchor, constant: 8),
                hangHCot.trailingAnchor.constraint(equalTo: hCot.trailingAnchor, constant: -8),
                hangHCot.bottomAnchor.constraint(equalTo: hCot.bottomAnchor, constant: -6)
            ])
            st.addArrangedSubview(hCot)

            let soTop = max(1, Int((Double(dsKenh.count) * 0.35).rounded(.down)))
            let soBot = max(1, Int((Double(dsKenh.count) * 0.35).rounded(.down)))

            for (rIdx, d) in dsKenh.enumerated() {
                let laBot = d.cot4Bang0 || (dsKenh.count >= 2 && rIdx >= dsKenh.count - soBot)
                let laTop = !laBot && (rIdx < soTop)

                let mauNen: UIColor
                let mauNhan: UIColor
                if laTop {
                    mauNen = BangMauBCTD.xanhDatNenDong
                    mauNhan = BangMauBCTD.xanhDatChu
                } else if laBot {
                    mauNen = BangMauBCTD.doYeuNenDong
                    mauNhan = BangMauBCTD.doYeuChu
                } else {
                    mauNen = (rIdx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
                    mauNhan = BangMauBCTD.chuChinh
                }

                let dong = UIControl()
                dong.backgroundColor = mauNen
                dong.accessibilityLabel = d.tenST
                dong.addTarget(self, action: #selector(bamDongBangXHST(_:)), for: .touchUpInside)

                // Vạch màu bên trái 4pt cho top đầu (xanh lá) & top cuối (đỏ)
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

                let c1 = UILabel()
                c1.text = d.maKho
                c1.font = .systemFont(ofSize: 12, weight: .heavy)
                c1.textColor = mauNhan
                c1.textAlignment = .center
                c1.widthAnchor.constraint(equalToConstant: 48).isActive = true

                let c2 = UILabel()
                c2.text = d.tenST
                c2.font = .systemFont(ofSize: 12.5, weight: .bold)
                c2.textColor = BangMauBCTD.chuChinh
                c2.numberOfLines = 2

                let c3 = UILabel()
                c3.text = d.cot3
                c3.font = .systemFont(ofSize: 13.5, weight: .heavy)
                c3.textColor = d.cot3Bang0 ? BangMauBCTD.doYeuChu : mauNhan
                c3.textAlignment = .center
                c3.widthAnchor.constraint(equalToConstant: 58).isActive = true

                let c4 = UILabel()
                c4.text = d.cot4
                c4.font = .systemFont(ofSize: 14, weight: .heavy)
                c4.textColor = mauNhan
                c4.textAlignment = .center
                c4.widthAnchor.constraint(equalToConstant: 52).isActive = true

                let hang = UIStackView(arrangedSubviews: [c1, c2, c3, c4])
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
    }

    @objc private func bamDongBangXHST(_ sender: UIControl) {
        guard let tenST = sender.accessibilityLabel, !tenST.isEmpty else { return }
        moManHinhTimSieuThi(chonTruocTenST: tenST)
    }

    private func taoAnhBangXHSTHienTai() -> UIImage? {
        guard let dl = duLieuDangXem else { return nil }
        let data = layDuLieuBangXHSTTinh(dl)
        let loc = data.cacDong.filter { khopBoLocKenhST($0.kenh) }
        guard !loc.isEmpty else { return nil }
        let cacKenhVe = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(Set(loc.map { $0.kenh.isEmpty ? "KHÁC" : $0.kenh })))
        let tenKenh = nhanKenhSieuThiHienTai(cacKenhThucTe: cacKenhVe)
        return BoVeAnhThiDuaTinh.veAnhBangXHSieuThiTinh(
            tinh: dangChonTatCaTinh ? "Tất cả tỉnh" : data.tinh,
            cot3Header: data.cot3Header,
            cot4Header: data.cot4Header,
            cacDong: loc,
            tenKenhLoc: tenKenh,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao
        )
    }

    @objc private func bamLuuAnhBangXHST() {
        guard let img = taoAnhBangXHSTHienTai() else { return }
        UIImageWriteToSavedPhotosAlbum(img, self, #selector(ketQuaLuuAnh(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc private func bamChiaSeAnhBangXHST() {
        guard let img = taoAnhBangXHSTHienTai() else { return }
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

    // MARK: - Nút Icon Xuất / Chia Sẻ Ảnh Chung Trên Thanh Tiêu Đề Đầu Tab
    func moMenuXuatAnhTrenThanhTieuDe(tu nut: UIView) {
        guard let img = taoAnhChoTabHienTai() else {
            hienToast("⚠️ Chưa có dữ liệu ở tab hiện tại để xuất ảnh.")
            return
        }
        let alert = UIAlertController(title: "Xuất ảnh báo cáo", message: nil, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "📤 Chia sẻ ảnh", style: .default) { [weak self] _ in
            self?.chiaSeAnh(img)
        })
        alert.addAction(UIAlertAction(title: "💾 Lưu ảnh vào máy", style: .default) { [weak self] _ in
            UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
            self?.hienToast("✅ Đã lưu ảnh báo cáo vào Thư viện ảnh!")
        })
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = alert.popoverPresentationController {
            pop.sourceView = nut
            pop.sourceRect = nut.bounds
        }
        present(alert, animated: true)
    }

    private func taoAnhChoTabHienTai() -> UIImage? {
        guard let dl = duLieuDangXem else { return nil }
        switch tabConHienTai {
        case .vtb:
            let d = dangChonTatCaTinh
                ? dl.vtbTinh.first
                : dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) })
            guard let row = d else { return nil }
            let kenh = dl.vtbKenh.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: row.tinh) }
            return BoVeAnhThiDuaTinh.veAnhVTBTinh(
                dongTinh: row,
                cacKenh: kenh,
                nhanCot: dl.nhanCotVTB,
                cheDo: dl.cheDo,
                thoiGian: dl.thoiGianBaoCao,
                coCotQD: dl.coCotQD
            )
        case .xepHangTinh:
            let ds = danhSach7TinhSapXep(dl)
            guard !ds.isEmpty else { return nil }
            return BoVeAnhThiDuaTinh.veAnhXepHang7Tinh(
                dsTinh: ds,
                tinhDangChon: tuKhoaTinhHienTai,
                nhanCot: dl.nhanCotVTB,
                cheDo: dl.cheDo,
                thoiGian: dl.thoiGianBaoCao,
                xepTheoQD: dl.coCotQD && xepHang7TinhTheoQD,
                coCotQD: dl.coCotQD
            )
        case .thiDua:
            switch cheDoTabThiDua {
            case .thiDuaTinh:
                guard let info = timThongTinThiDua(dl) else { return nil }
                return BoVeAnhThiDuaTinh.veAnhThiDuaTinh(
                    tinh: info.tinh,
                    nhomXepHang: info.nhomSorted,
                    hangTrongNhom: info.hang,
                    cheDo: dl.cheDo,
                    thoiGian: dl.thoiGianBaoCao
                )
            case .xepHangThiDua:
                return taoAnhBangXHSTHienTai()
            case .xepHangDoanhThu:
                return taoAnhSieuThiHienTai()
            case .locTheoMon:
                return taoAnhLocMonThiDuaHienTai(dl)
            }
        }
    }

    private func taoAnhLocMonThiDuaHienTai(_ dl: DuLieuFileThiDuaTinh) -> UIImage? {
        let tatCa = nguonDataThiDuaMon(dl)
        let cacTinhCo = Set(tatCa.map { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tinh) }.filter { !$0.isEmpty })
        let theoPhamVi = (cacTinhCo.count > 1 && !dangChonTatCaTinh)
            ? tatCa.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
            : tatCa
        let khoaMon = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon)
        let dsCuaMon = theoPhamVi.filter { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenMon) == khoaMon }
        let tatCaNhomKenh = nhomVaXepHangTheoKenh(dsCuaMon)
        let nhomDangXem = kenhLocMonDangChon == "ALL"
            ? tatCaNhomKenh
            : tatCaNhomKenh.filter { $0.kenh == kenhLocMonDangChon }

        let tieuDeLoc = boLocTopBotMon == 1 ? "TOP" : (boLocTopBotMon == 2 ? "BOTTOM" : "TOP & BOTTOM")
        let phamViText = (cacTinhCo.count > 1 && !dangChonTatCaTinh) ? "Tỉnh \(tuKhoaTinhHienTai)" : "Tất cả siêu thị"

        let duLieuAnh = nhomDangXem.map { nhom -> (kenh: String, tongST: Int, soTop: Int, soBot: Int, dsHienThi: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]) in
            let dsHien: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]
            if boLocTopBotMon == 1 {
                dsHien = nhom.dsXepHang.filter { $0.loai == .top }
            } else if boLocTopBotMon == 2 {
                dsHien = nhom.dsXepHang.filter { $0.loai == .bottom }.reversed()
            } else {
                dsHien = nhom.dsXepHang
            }
            return (
                kenh: nhom.kenh,
                tongST: nhom.dsXepHang.count,
                soTop: nhom.dsXepHang.filter { $0.loai == .top }.count,
                soBot: nhom.dsXepHang.filter { $0.loai == .bottom }.count,
                dsHienThi: dsHien
            )
        }.filter { !$0.dsHienThi.isEmpty }

        guard !duLieuAnh.isEmpty else { return nil }
        return BoVeAnhThiDuaTinh.veAnhLocMonThiDua(
            tenMon: monThiDuaDangChon,
            phamVi: phamViText,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            tieuDeLoc: tieuDeLoc,
            cacNhomKenh: duLieuAnh
        )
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


// MARK: - Màn Hình Tìm Kiếm Siêu Thị (Gõ tới đâu hiện tới đó + Lịch sử có nút Xóa + Chi tiết Doanh thu & Thi đua BOSS)

private final class ManHinhTimSieuThiVTB: UIViewController, UITextFieldDelegate, UITableViewDataSource, UITableViewDelegate {

    private static let khoaLichSu = "dmx.vtbTinh.lichSuTimSieuThi"

    private let duLieuLK: DuLieuFileThiDuaTinh?
    private let duLieuRT: DuLieuFileThiDuaTinh?
    private let cheDoUuTien: CheDoDuLieuVTB
    private let chonTruocTenST: String?

    private var tatCaST: [DongSieuThiTinh] = []
    private var ketQuaLoc: [DongSieuThiTinh] = []
    private var lichSuTenST: [String] = []
    private var stDangXemChiTiet: DongSieuThiTinh?
    private var cheDoXemThiDuaST: CheDoDuLieuVTB = .luyKe

    private let oTimKiem = UITextField()
    private let cuonChiTiet = UIScrollView()
    private let khungChiTiet = UIView()
    private let nganChiTiet = UIStackView()
    private let hangTieuDeDS = UIStackView()
    private let nhanTieuDeDS = UILabel()
    private let nutXoaHetLichSu = UIButton(type: .system)
    private let bangDanhSach = UITableView(frame: .zero, style: .plain)

    init(duLieuLK: DuLieuFileThiDuaTinh?, duLieuRT: DuLieuFileThiDuaTinh?, cheDoUuTien: CheDoDuLieuVTB, chonTruocTenST: String? = nil) {
        self.duLieuLK = duLieuLK
        self.duLieuRT = duLieuRT
        self.cheDoUuTien = cheDoUuTien
        self.chonTruocTenST = chonTruocTenST
        self.cheDoXemThiDuaST = cheDoUuTien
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
        napDanhSachTatCaST()
        lichSuTenST = UserDefaults.standard.stringArray(forKey: Self.khoaLichSu) ?? []
        taoGiaoDien()

        if let ten = chonTruocTenST, let st = timST(theoTen: ten) {
            hienChiTiet(st, luuLichSu: true)
        } else {
            capNhatDanhSachHienThi()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if chonTruocTenST == nil {
            oTimKiem.becomeFirstResponder()
        }
    }

    private func napDanhSachTatCaST() {
        let nguonChinh = (cheDoUuTien == .luyKe ? (duLieuLK ?? duLieuRT) : (duLieuRT ?? duLieuLK))
        let nguonPhu = (cheDoUuTien == .luyKe ? duLieuRT : duLieuLK)
        var daCo = Set<String>()
        var ketQua: [DongSieuThiTinh] = []
        for ds in [nguonChinh?.sieuThi ?? [], nguonPhu?.sieuThi ?? []] {
            for st in ds {
                let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(st.tenST)
                if !khoa.isEmpty && !daCo.contains(khoa) {
                    daCo.insert(khoa)
                    ketQua.append(st)
                }
            }
        }
        tatCaST = ketQua
    }

    private func timST(theoTen ten: String) -> DongSieuThiTinh? {
        let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(ten)
        return tatCaST.first(where: { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenST) == khoa })
    }

    private func timSTTrongNguon(_ nguon: DuLieuFileThiDuaTinh?, cungVoi st: DongSieuThiTinh) -> DongSieuThiTinh? {
        guard let ds = nguon?.sieuThi else { return nil }
        if !st.maChiNhanh.isEmpty, let match = ds.first(where: { $0.maChiNhanh == st.maChiNhanh }) {
            return match
        }
        let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(st.tenST)
        return ds.first(where: { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenST) == khoa })
    }

    private func timThiDuaBOSS(_ nguon: DuLieuFileThiDuaTinh?, cungVoi st: DongSieuThiTinh) -> DongThiDuaSieuThi? {
        guard let ds = nguon?.thiDuaSieuThi else { return nil }
        if !st.maChiNhanh.isEmpty, let match = ds.first(where: { $0.maST == st.maChiNhanh }) {
            return match
        }
        let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(st.tenST)
        return ds.first(where: { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenST) == khoa })
    }

    private func taoGiaoDien() {
        // Header xanh ĐMX
        let header = UIView()
        header.backgroundColor = BangMauBCTD.xanhChuDao
        header.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)

        let lbTitle = UILabel()
        lbTitle.text = "🔍 Tìm Kiếm Siêu Thị"
        lbTitle.font = .systemFont(ofSize: 17, weight: .heavy)
        lbTitle.textColor = BangMauBCTD.vangSang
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

        // Ô tìm kiếm gõ tới đâu hiện tới đó
        let khungTim = UIView()
        khungTim.backgroundColor = .white
        khungTim.layer.cornerRadius = 11
        khungTim.layer.borderWidth = 1.8
        khungTim.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        khungTim.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungTim)

        let icon = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)))
        icon.tintColor = BangMauBCTD.xanhChuDao
        icon.translatesAutoresizingMaskIntoConstraints = false
        khungTim.addSubview(icon)

        oTimKiem.placeholder = "Gõ tên siêu thị, mã CN, BOSS hoặc tỉnh..."
        oTimKiem.font = .systemFont(ofSize: 14.5, weight: .bold)
        oTimKiem.textColor = BangMauBCTD.chuChinh
        oTimKiem.clearButtonMode = .whileEditing
        oTimKiem.returnKeyType = .search
        oTimKiem.autocorrectionType = .no
        oTimKiem.delegate = self
        oTimKiem.addTarget(self, action: #selector(tuKhoaThayDoi), for: .editingChanged)
        oTimKiem.translatesAutoresizingMaskIntoConstraints = false
        khungTim.addSubview(oTimKiem)

        // Khung cuộn chi tiết siêu thị (chiếm toàn bộ phần dưới khi đang xem chi tiết 1 siêu thị)
        cuonChiTiet.alwaysBounceVertical = true
        cuonChiTiet.isHidden = true
        cuonChiTiet.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuonChiTiet)

        khungChiTiet.backgroundColor = BangMauBCTD.nenThe
        khungChiTiet.layer.cornerRadius = 14
        khungChiTiet.layer.borderWidth = 1.5
        khungChiTiet.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        khungChiTiet.translatesAutoresizingMaskIntoConstraints = false
        cuonChiTiet.addSubview(khungChiTiet)

        nganChiTiet.axis = .vertical
        nganChiTiet.spacing = 8
        nganChiTiet.translatesAutoresizingMaskIntoConstraints = false
        khungChiTiet.addSubview(nganChiTiet)

        // Thanh tiêu đề danh sách (Kết quả / Lịch sử + nút Xóa hết)
        nhanTieuDeDS.font = .systemFont(ofSize: 13, weight: .heavy)
        nhanTieuDeDS.textColor = BangMauBCTD.xanhChuDaoDam

        nutXoaHetLichSu.setTitle("Xóa hết", for: .normal)
        nutXoaHetLichSu.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutXoaHetLichSu.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutXoaHetLichSu.addTarget(self, action: #selector(bamXoaHetLichSu), for: .touchUpInside)

        hangTieuDeDS.addArrangedSubview(nhanTieuDeDS)
        hangTieuDeDS.addArrangedSubview(UIView())
        hangTieuDeDS.addArrangedSubview(nutXoaHetLichSu)
        hangTieuDeDS.axis = .horizontal
        hangTieuDeDS.alignment = .center
        hangTieuDeDS.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hangTieuDeDS)

        // Bảng danh sách kết quả / lịch sử
        bangDanhSach.backgroundColor = .white
        bangDanhSach.layer.cornerRadius = 12
        bangDanhSach.layer.borderWidth = 1
        bangDanhSach.layer.borderColor = BangMauBCTD.vienThe.cgColor
        bangDanhSach.keyboardDismissMode = .onDrag
        bangDanhSach.dataSource = self
        bangDanhSach.delegate = self
        bangDanhSach.separatorInset = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        bangDanhSach.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bangDanhSach)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            lbTitle.topAnchor.constraint(equalTo: header.topAnchor, constant: 16),
            lbTitle.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 16),
            lbTitle.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -14),

            nutDong.centerYAnchor.constraint(equalTo: lbTitle.centerYAnchor),
            nutDong.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -14),

            khungTim.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            khungTim.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungTim.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            khungTim.heightAnchor.constraint(equalToConstant: 44),

            icon.leadingAnchor.constraint(equalTo: khungTim.leadingAnchor, constant: 12),
            icon.centerYAnchor.constraint(equalTo: khungTim.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),

            oTimKiem.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            oTimKiem.trailingAnchor.constraint(equalTo: khungTim.trailingAnchor, constant: -8),
            oTimKiem.topAnchor.constraint(equalTo: khungTim.topAnchor),
            oTimKiem.bottomAnchor.constraint(equalTo: khungTim.bottomAnchor),

            // Khi xem chi tiết -> cuộn toàn bộ phần dưới khungTim
            cuonChiTiet.topAnchor.constraint(equalTo: khungTim.bottomAnchor, constant: 10),
            cuonChiTiet.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            cuonChiTiet.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            cuonChiTiet.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),

            khungChiTiet.topAnchor.constraint(equalTo: cuonChiTiet.contentLayoutGuide.topAnchor),
            khungChiTiet.leadingAnchor.constraint(equalTo: cuonChiTiet.contentLayoutGuide.leadingAnchor),
            khungChiTiet.trailingAnchor.constraint(equalTo: cuonChiTiet.contentLayoutGuide.trailingAnchor),
            khungChiTiet.bottomAnchor.constraint(equalTo: cuonChiTiet.contentLayoutGuide.bottomAnchor, constant: -12),
            khungChiTiet.widthAnchor.constraint(equalTo: cuonChiTiet.frameLayoutGuide.widthAnchor),

            nganChiTiet.topAnchor.constraint(equalTo: khungChiTiet.topAnchor, constant: 12),
            nganChiTiet.leadingAnchor.constraint(equalTo: khungChiTiet.leadingAnchor, constant: 12),
            nganChiTiet.trailingAnchor.constraint(equalTo: khungChiTiet.trailingAnchor, constant: -12),
            nganChiTiet.bottomAnchor.constraint(equalTo: khungChiTiet.bottomAnchor, constant: -12),

            // Khi tìm kiếm / xem lịch sử -> danh sách chiếm toàn bộ phần dưới khungTim
            hangTieuDeDS.topAnchor.constraint(equalTo: khungTim.bottomAnchor, constant: 10),
            hangTieuDeDS.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            hangTieuDeDS.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            bangDanhSach.topAnchor.constraint(equalTo: hangTieuDeDS.bottomAnchor, constant: 8),
            bangDanhSach.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            bangDanhSach.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            bangDanhSach.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10)
        ])
    }

    private var dangCoTuKhoa: Bool {
        !(oTimKiem.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @objc private func tuKhoaThayDoi() {
        // Khi gõ tìm mới -> tự quay lại danh sách kết quả ngay
        cuonChiTiet.isHidden = true
        hangTieuDeDS.isHidden = false
        bangDanhSach.isHidden = false
        capNhatDanhSachHienThi()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    private func capNhatDanhSachHienThi() {
        let raw = (oTimKiem.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty {
            ketQuaLoc = []
            nhanTieuDeDS.text = lichSuTenST.isEmpty ? "🕒 Chưa có lịch sử tìm siêu thị" : "🕒 Lịch sử đã tìm (\(lichSuTenST.count))"
            nutXoaHetLichSu.isHidden = lichSuTenST.isEmpty
        } else {
            let normQ = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(raw)
            let tokens = normQ.split(separator: " ").map(String.init)
            ketQuaLoc = tatCaST.filter { st in
                let hay = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem("\(st.tenST) \(st.maChiNhanh) \(st.boss) \(st.tinh) \(st.kenhXepHang)")
                return tokens.allSatisfy { hay.contains($0) }
            }
            nhanTieuDeDS.text = "🔎 Kết quả tìm thấy (\(ketQuaLoc.count) siêu thị)"
            nutXoaHetLichSu.isHidden = true
        }
        bangDanhSach.reloadData()
    }

    private func luuVaoLichSu(_ tenST: String) {
        let khoaMoi = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(tenST)
        lichSuTenST.removeAll { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0) == khoaMoi }
        lichSuTenST.insert(tenST, at: 0)
        if lichSuTenST.count > 25 {
            lichSuTenST = Array(lichSuTenST.prefix(25))
        }
        UserDefaults.standard.set(lichSuTenST, forKey: Self.khoaLichSu)
    }

    private func hienChiTiet(_ st: DongSieuThiTinh, luuLichSu: Bool) {
        stDangXemChiTiet = st
        if luuLichSu {
            luuVaoLichSu(st.tenST)
        }
        view.endEditing(true)
        veNoiDungChiTiet(st)

        cuonChiTiet.isHidden = false
        hangTieuDeDS.isHidden = true
        bangDanhSach.isHidden = true
        cuonChiTiet.setContentOffset(.zero, animated: false)
    }

    private func veNoiDungChiTiet(_ st: DongSieuThiTinh) {
        nganChiTiet.arrangedSubviews.forEach {
            nganChiTiet.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let lk = timSTTrongNguon(duLieuLK, cungVoi: st)
        let rt = timSTTrongNguon(duLieuRT, cungVoi: st)
        let bossLK = timThiDuaBOSS(duLieuLK, cungVoi: st)
        let bossRT = timThiDuaBOSS(duLieuRT, cungVoi: st)

        // Hàng nút quay lại lịch sử + Copy
        let nutQuayLai = UIButton(type: .system)
        nutQuayLai.setTitle("← Lịch sử / Tìm khác", for: .normal)
        nutQuayLai.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutQuayLai.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutQuayLai.addTarget(self, action: #selector(bamAnChiTiet), for: .touchUpInside)

        let nutCopy = UIButton(type: .system)
        nutCopy.setTitle("📋 Copy đầy đủ", for: .normal)
        nutCopy.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nutCopy.backgroundColor = BangMauBCTD.xanhChuDao
        nutCopy.setTitleColor(.white, for: .normal)
        nutCopy.layer.cornerRadius = 7
        nutCopy.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nutCopy.setContentHuggingPriority(.required, for: .horizontal)
        nutCopy.addTarget(self, action: #selector(bamCopyChiTietST), for: .touchUpInside)

        let hangTren = UIStackView(arrangedSubviews: [nutQuayLai, UIView(), nutCopy])
        hangTren.axis = .horizontal
        hangTren.alignment = .center
        nganChiTiet.addArrangedSubview(hangTren)

        let lbTen = UILabel()
        lbTen.text = st.tenST
        lbTen.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbTen.textColor = BangMauBCTD.xanhChuDaoDam
        lbTen.numberOfLines = 0
        nganChiTiet.addArrangedSubview(lbTen)

        let lbMeta = UILabel()
        lbMeta.text = "Tỉnh: \(st.tinh)  •  Kênh: \(st.kenhXepHang)  •  Mã CN: \(st.maChiNhanh.isEmpty ? "—" : st.maChiNhanh)\nBOSS: \(st.boss.isEmpty ? "—" : st.boss)"
        lbMeta.font = .systemFont(ofSize: 12.5, weight: .semibold)
        lbMeta.textColor = BangMauBCTD.chuPhu
        lbMeta.numberOfLines = 0
        nganChiTiet.addArrangedSubview(lbMeta)

        // 1. Thẻ Doanh thu (Lũy kế & Realtime)
        func taoDongDoanhThu(tieuDe: String, duLieu: DongSieuThiTinh, laLK: Bool) -> UIView {
            let box = UIView()
            let mauChu: UIColor
            let mauNen: UIColor
            switch duLieu.loaiXepHang {
            case .top:
                mauChu = BangMauBCTD.xanhDatChu
                mauNen = BangMauBCTD.xanhDatNenDong
            case .bottom:
                mauChu = BangMauBCTD.doYeuChu
                mauNen = BangMauBCTD.doYeuNenDong
            case .giua:
                mauChu = BangMauBCTD.xanhChuDaoDam
                mauNen = BangMauBCTD.nenThePhu
            }
            box.backgroundColor = mauNen
            box.layer.cornerRadius = 9
            box.layer.borderWidth = 1
            box.layer.borderColor = mauChu.withAlphaComponent(0.35).cgColor

            let xhStr = duLieu.slSTTrongKenh > 0 ? "\(duLieu.xepHangSo)/\(duLieu.slSTTrongKenh)" : "\(duLieu.xepHangSo)"
            let dk1 = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(duLieu.dkHTChinh)
            let dk2Str = (laLK && duLieu.dkHTPhu != nil) ? "  •  DK 111%: \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(duLieu.dkHTPhu!))" : ""
            let xhLabel = duLieu.loaiXepHang == .giua ? "Trung bình" : duLieu.loaiXepHang.nhanHienThi

            let lb = UILabel()
            lb.text = "\(tieuDe) (Doanh thu): XH \(xhStr) (\(xhLabel))\n\(laLK ? "DK HT T12" : "DK % HT"): \(dk1)\(dk2Str)"
            lb.font = .systemFont(ofSize: 12.5, weight: .bold)
            lb.textColor = mauChu
            lb.numberOfLines = 0
            lb.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(lb)
            NSLayoutConstraint.activate([
                lb.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
                lb.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
                lb.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
                lb.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8)
            ])
            return box
        }

        if let lk = lk {
            nganChiTiet.addArrangedSubview(taoDongDoanhThu(tieuDe: "📊 Lũy kế", duLieu: lk, laLK: true))
        }
        if let rt = rt {
            nganChiTiet.addArrangedSubview(taoDongDoanhThu(tieuDe: "⚡ Realtime", duLieu: rt, laLK: false))
        }

        // 2. Thẻ Số môn hoàn thành & Thi đua từng môn (Sheet BOSS / RT_THIDUA)
        if bossLK != nil || bossRT != nil {
            let lbSec = UILabel()
            lbSec.text = "🏆 THI ĐUA NGÀNH HÀNG SIÊU THỊ (SHEET BOSS)"
            lbSec.font = .systemFont(ofSize: 13, weight: .heavy)
            lbSec.textColor = BangMauBCTD.xanhChuDaoDam
            nganChiTiet.addArrangedSubview(lbSec)

            // Tóm tắt số môn hoàn thành (cả LK & RT nếu có)
            func taoTheSoMon(nhan: String, td: DongThiDuaSieuThi) -> UIView {
                let box = UIView()
                let mau: UIColor
                let nen: UIColor
                let xhNorm = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(td.xepHangThiDua)
                if xhNorm.contains("top") {
                    mau = BangMauBCTD.xanhDatChu
                    nen = BangMauBCTD.xanhDatNenDong
                } else if xhNorm.contains("bot") {
                    mau = BangMauBCTD.doYeuChu
                    nen = BangMauBCTD.doYeuNenDong
                } else {
                    mau = BangMauBCTD.xanhChuDaoDam
                    nen = BangMauBCTD.vangKhaNenDong
                }
                box.backgroundColor = nen
                box.layer.cornerRadius = 9
                box.layer.borderWidth = 1
                box.layer.borderColor = mau.withAlphaComponent(0.4).cgColor

                let tyLeStr = BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(td.tyLeDat)
                let xhStr = (td.xhST > 0 && td.slST > 0) ? "  •  XH Thi đua: \(td.xhST)/\(td.slST)" : ""
                let xhBadge = td.xepHangThiDua.isEmpty ? "" : " (\(td.xepHangThiDua))"

                let lb = UILabel()
                lb.text = "\(nhan): Đạt \(td.soNHDat)/\(td.tongNH) môn (\(tyLeStr))\(xhStr)\(xhBadge)"
                lb.font = .systemFont(ofSize: 13, weight: .heavy)
                lb.textColor = mau
                lb.numberOfLines = 0
                lb.translatesAutoresizingMaskIntoConstraints = false
                box.addSubview(lb)
                NSLayoutConstraint.activate([
                    lb.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
                    lb.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
                    lb.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
                    lb.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8)
                ])
                return box
            }

            if let bLK = bossLK {
                nganChiTiet.addArrangedSubview(taoTheSoMon(nhan: "📊 Lũy kế", td: bLK))
            }
            if let bRT = bossRT {
                nganChiTiet.addArrangedSubview(taoTheSoMon(nhan: "⚡ Realtime", td: bRT))
            }

            // Nếu có cả 2 file LK & RT -> cho chọn nhanh xem chi tiết môn của LK hoặc RT
            if bossLK != nil && bossRT != nil {
                let segTD = UISegmentedControl(items: ["Môn Lũy kế (\(bossLK!.soNHDat)/\(bossLK!.tongNH))", "Môn Realtime (\(bossRT!.soNHDat)/\(bossRT!.tongNH))"])
                segTD.selectedSegmentIndex = cheDoXemThiDuaST.rawValue
                segTD.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
                segTD.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .selected)
                segTD.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
                segTD.addTarget(self, action: #selector(doiCheDoThiDuaST(_:)), for: .valueChanged)
                nganChiTiet.addArrangedSubview(segTD)
            }

            let tdDangXem: DongThiDuaSieuThi?
            if cheDoXemThiDuaST == .luyKe {
                tdDangXem = bossLK ?? bossRT
            } else {
                tdDangXem = bossRT ?? bossLK
            }

            if let td = tdDangXem, !td.cacMon.isEmpty {
                nganChiTiet.addArrangedSubview(taoBangCacMonCuaST(td))
            }
        }
    }

    private func taoBangCacMonCuaST(_ td: DongThiDuaSieuThi) -> UIView {
        let box = UIView()
        box.backgroundColor = .white
        box.layer.cornerRadius = 11
        box.layer.borderWidth = 1
        box.layer.borderColor = BangMauBCTD.vienThe.cgColor
        box.clipsToBounds = true

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 0
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor)
        ])

        let dsMon = td.cacMon.sorted { $0.phanTram > $1.phanTram }
        for (idx, mon) in dsMon.enumerated() {
            let dong = UIView()
            let pct = mon.phanTram
            let mauChinh: UIColor
            let nhanTT: String
            let nenDong: UIColor
            if pct >= 1.0 {
                mauChinh = BangMauBCTD.xanhDatChu
                nhanTT = "Đạt"
                nenDong = BangMauBCTD.xanhDatNenDong
            } else if pct >= 0.70 {
                mauChinh = BangMauBCTD.vangKhaChu
                nhanTT = "Kéo môn"
                nenDong = BangMauBCTD.vangKhaNenDong
            } else if pct <= 0.00001 {
                mauChinh = BangMauBCTD.doYeuChu
                nhanTT = "0%"
                nenDong = BangMauBCTD.doYeuNenDong
            } else if pct < 0.50 {
                mauChinh = BangMauBCTD.doYeuChu
                nhanTT = "<50%"
                nenDong = UIColor(red: 1.0, green: 0.94, blue: 0.94, alpha: 1.0)
            } else {
                mauChinh = BangMauBCTD.xanhChuDaoDam
                nhanTT = "50-69%"
                nenDong = (idx % 2 == 0) ? .white : BangMauBCTD.nenThePhu
            }
            dong.backgroundColor = nenDong

            let lbTen = UILabel()
            lbTen.text = mon.tenMon
            lbTen.font = .systemFont(ofSize: 12.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh
            lbTen.numberOfLines = 2

            let lbPct = UILabel()
            lbPct.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(pct)
            lbPct.font = .systemFont(ofSize: 13, weight: .heavy)
            lbPct.textColor = mauChinh
            lbPct.textAlignment = .right
            lbPct.setContentHuggingPriority(.required, for: .horizontal)
            lbPct.setContentCompressionResistancePriority(.required, for: .horizontal)

            let pill = UILabel()
            pill.text = " \(nhanTT) "
            pill.font = .systemFont(ofSize: 10.5, weight: .heavy)
            pill.textColor = .white
            pill.backgroundColor = mauChinh
            pill.layer.cornerRadius = 5
            pill.clipsToBounds = true
            pill.textAlignment = .center
            pill.setContentHuggingPriority(.required, for: .horizontal)
            pill.widthAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
            pill.heightAnchor.constraint(equalToConstant: 19).isActive = true

            let hang = UIStackView(arrangedSubviews: [lbTen, lbPct, pill])
            hang.axis = .horizontal
            hang.spacing = 6
            hang.alignment = .center
            hang.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(hang)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 7),
                hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 10),
                hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -7),

                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])
            st.addArrangedSubview(dong)
        }
        return box
    }

    @objc private func doiCheDoThiDuaST(_ sender: UISegmentedControl) {
        cheDoXemThiDuaST = CheDoDuLieuVTB(rawValue: sender.selectedSegmentIndex) ?? .luyKe
        if let st = stDangXemChiTiet {
            veNoiDungChiTiet(st)
        }
    }

    @objc private func bamAnChiTiet() {
        cuonChiTiet.isHidden = true
        hangTieuDeDS.isHidden = false
        bangDanhSach.isHidden = false
        stDangXemChiTiet = nil
        capNhatDanhSachHienThi()
    }

    @objc private func bamCopyChiTietST() {
        guard let st = stDangXemChiTiet else { return }
        let lk = timSTTrongNguon(duLieuLK, cungVoi: st)
        let rt = timSTTrongNguon(duLieuRT, cungVoi: st)
        let bossLK = timThiDuaBOSS(duLieuLK, cungVoi: st)
        let bossRT = timThiDuaBOSS(duLieuRT, cungVoi: st)

        var lines: [String] = [
            "🏪 \(st.tenST)",
            "Tỉnh: \(st.tinh) | Kênh: \(st.kenhXepHang) | Mã CN: \(st.maChiNhanh)",
            "BOSS: \(st.boss)"
        ]
        if let lk = lk {
            let xh = lk.slSTTrongKenh > 0 ? "\(lk.xepHangSo)/\(lk.slSTTrongKenh)" : "\(lk.xepHangSo)"
            let dk1 = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(lk.dkHTChinh)
            let dk2 = lk.dkHTPhu.map { " | DK 111%: \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So($0))" } ?? ""
            lines.append("📊 Doanh thu LK: XH \(xh) (\(lk.loaiXepHang.nhanHienThi)) | DK T12: \(dk1)\(dk2)")
        }
        if let rt = rt {
            let xh = rt.slSTTrongKenh > 0 ? "\(rt.xepHangSo)/\(rt.slSTTrongKenh)" : "\(rt.xepHangSo)"
            let dk1 = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(rt.dkHTChinh)
            lines.append("⚡ Doanh thu RT: XH \(xh) (\(rt.loaiXepHang.nhanHienThi)) | DK % HT: \(dk1)")
        }
        if let bLK = bossLK {
            let xhTD = (bLK.xhST > 0 && bLK.slST > 0) ? " | XH TD: \(bLK.xhST)/\(bLK.slST)" : ""
            lines.append("🏆 Thi đua LK: Đạt \(bLK.soNHDat)/\(bLK.tongNH) môn (\(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(bLK.tyLeDat)))\(xhTD)")
        }
        if let bRT = bossRT {
            lines.append("🏆 Thi đua RT: Đạt \(bRT.soNHDat)/\(bRT.tongNH) môn (\(BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(bRT.tyLeDat)))")
        }
        let tdChiTiet = (cheDoXemThiDuaST == .luyKe) ? (bossLK ?? bossRT) : (bossRT ?? bossLK)
        if let td = tdChiTiet, !td.cacMon.isEmpty {
            lines.append("")
            lines.append("📋 Chi tiết các môn thi đua:")
            for m in td.cacMon.sorted(by: { $0.phanTram > $1.phanTram }) {
                lines.append("- \(m.tenMon): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(m.phanTram))")
            }
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
    }

    @objc private func bamXoaHetLichSu() {
        lichSuTenST = []
        UserDefaults.standard.set(lichSuTenST, forKey: Self.khoaLichSu)
        capNhatDanhSachHienThi()
    }

    @objc private func bamXoaMotMucLichSu(_ sender: UIButton) {
        let idx = sender.tag
        guard idx >= 0 && idx < lichSuTenST.count else { return }
        lichSuTenST.remove(at: idx)
        UserDefaults.standard.set(lichSuTenST, forKey: Self.khoaLichSu)
        capNhatDanhSachHienThi()
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    // MARK: - UITableViewDataSource / Delegate
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        dangCoTuKhoa ? ketQuaLoc.count : lichSuTenST.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellTimSTVTB"
        let cell = tableView.dequeueReusableCell(withIdentifier: id) ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        cell.selectionStyle = .default
        cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        cell.textLabel?.textColor = BangMauBCTD.chuChinh
        cell.textLabel?.numberOfLines = 2
        cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .medium)
        cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu

        let nguonTD = (cheDoUuTien == .luyKe ? (duLieuLK ?? duLieuRT) : (duLieuRT ?? duLieuLK))

        if dangCoTuKhoa {
            let st = ketQuaLoc[indexPath.row]
            cell.textLabel?.text = st.tenST
            let xh = st.slSTTrongKenh > 0 ? "\(st.xepHangSo)/\(st.slSTTrongKenh)" : "\(st.xepHangSo)"
            let dk = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(st.dkHTChinh)
            let td = timThiDuaBOSS(nguonTD, cungVoi: st)
            let monStr = td.map { " • Đạt \($0.soNHDat)/\($0.tongNH) môn" } ?? ""
            cell.detailTextLabel?.text = "\(st.tinh) • \(st.kenhXepHang) • XH \(xh) • \(dk)\(monStr)"
            cell.accessoryView = nil
            cell.accessoryType = .disclosureIndicator
        } else {
            let ten = lichSuTenST[indexPath.row]
            cell.textLabel?.text = ten
            if let st = timST(theoTen: ten) {
                let xh = st.slSTTrongKenh > 0 ? "\(st.xepHangSo)/\(st.slSTTrongKenh)" : "\(st.xepHangSo)"
                let dk = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(st.dkHTChinh)
                let td = timThiDuaBOSS(nguonTD, cungVoi: st)
                let monStr = td.map { " • Đạt \($0.soNHDat)/\($0.tongNH) môn" } ?? ""
                cell.detailTextLabel?.text = "\(st.tinh) • \(st.kenhXepHang) • XH \(xh) • \(dk)\(monStr)"
            } else {
                cell.detailTextLabel?.text = "Chạm để xem chi tiết"
            }
            let nutXoa = UIButton(type: .system)
            nutXoa.setTitle("✕ Xóa", for: .normal)
            nutXoa.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            nutXoa.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
            nutXoa.backgroundColor = BangMauBCTD.doYeuNenDong
            nutXoa.layer.cornerRadius = 7
            nutXoa.frame = CGRect(x: 0, y: 0, width: 58, height: 28)
            nutXoa.tag = indexPath.row
            nutXoa.addTarget(self, action: #selector(bamXoaMotMucLichSu(_:)), for: .touchUpInside)
            cell.accessoryView = nutXoa
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if dangCoTuKhoa {
            let st = ketQuaLoc[indexPath.row]
            hienChiTiet(st, luuLichSu: true)
        } else {
            let ten = lichSuTenST[indexPath.row]
            if let st = timST(theoTen: ten) {
                hienChiTiet(st, luuLichSu: true)
            }
        }
    }
}
