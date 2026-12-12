import UIKit
import UniformTypeIdentifiers
import Photos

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
