import UIKit
import MapKit
import CoreLocation

// MARK: - 1. Mô Hình Bản Ghi Check-in & Đồng Bộ 2 Chiều DMX275 (Cloudflare D1 + R2) <-> DMX-V2

struct BanGhiCheckInPWA: Codable, Equatable {
    let stt: String
    let thoiGian: String
    let ngay: String
    let nhom: String
    let hoTen: String
    let boPhan: String
    let tuyen: String
    let diaDiem: String
    let toaDo: String
    let lat: Double?
    let lng: Double?
    let linkMaps: String
    let linkDrive: String
    let linkAnh: String
    let fileId: String
    let ghiChu: String

    var idDuyNhat: String {
        return "\(stt)_\(thoiGian)_\(hoTen)"
    }

    var tenSachKhongNgoac: String {
        return hoTen.components(separatedBy: "(").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? hoTen
    }

    var tenChuanHoa: String {
        return BoPhanTichLichCaExcel.chuanHoa(tenSachKhongNgoac)
    }

    var soThuTuTuyen: Int? {
        let low = BoPhanTichLichCaExcel.chuanHoa(tuyen)
        guard let regex = try? NSRegularExpression(pattern: #"tuyen\s*(\d+)"#),
              let m = regex.firstMatch(in: low, range: NSRange(low.startIndex..., in: low)),
              let r = Range(m.range(at: 1), in: low) else { return nil }
        return Int(low[r])
    }

    var toaDoHopLe: CLLocationCoordinate2D? {
        if let la = lat, let lo = lng, BoPhanTichLinkGoogleMaps.toaDoHopLe(lat: la, lon: lo) {
            return CLLocationCoordinate2D(latitude: la, longitude: lo)
        }
        if let c = BoPhanTichLinkGoogleMaps.trichToaDoTrucTiep(tu: toaDo) {
            return c
        }
        if let c = BoPhanTichLinkGoogleMaps.trichToaDoTrucTiep(tu: linkMaps) {
            return c
        }
        return nil
    }

    var driveFileIdTrichXuat: String {
        if !fileId.isEmpty { return fileId }
        for src in [linkAnh, linkDrive] {
            if let rx1 = try? NSRegularExpression(pattern: #"/d/([a-zA-Z0-9_-]{15,})"#),
               let m = rx1.firstMatch(in: src, range: NSRange(src.startIndex..., in: src)),
               let r = Range(m.range(at: 1), in: src) {
                return String(src[r])
            }
            if let rx2 = try? NSRegularExpression(pattern: #"[?&]id=([a-zA-Z0-9_-]{15,})"#),
               let m = rx2.firstMatch(in: src, range: NSRange(src.startIndex..., in: src)),
               let r = Range(m.range(at: 1), in: src) {
                return String(src[r])
            }
        }
        return ""
    }

    var cacURLAnhDuPhong: [URL] {
        var urls: [URL] = []
        let fid = driveFileIdTrichXuat
        if !fid.isEmpty {
            if let u1 = URL(string: "https://drive.google.com/thumbnail?id=\(fid)&sz=w1000") { urls.append(u1) }
            if let u2 = URL(string: "https://lh3.googleusercontent.com/d/\(fid)=w1000") { urls.append(u2) }
            if let u3 = URL(string: "https://drive.google.com/uc?export=view&id=\(fid)") { urls.append(u3) }
        }
        if let uRaw = URL(string: linkAnh), !urls.contains(uRaw) {
            urls.append(uRaw)
        }
        return urls
    }

    init(
        stt: String,
        thoiGian: String,
        ngay: String,
        nhom: String,
        hoTen: String,
        boPhan: String,
        tuyen: String,
        diaDiem: String,
        toaDo: String,
        lat: Double?,
        lng: Double?,
        linkMaps: String,
        linkDrive: String,
        linkAnh: String,
        fileId: String,
        ghiChu: String
    ) {
        self.stt = stt
        self.thoiGian = thoiGian
        self.ngay = ngay
        self.nhom = nhom
        self.hoTen = hoTen
        self.boPhan = boPhan
        self.tuyen = tuyen
        self.diaDiem = diaDiem
        self.toaDo = toaDo
        self.lat = lat
        self.lng = lng
        self.linkMaps = linkMaps
        self.linkDrive = linkDrive
        self.linkAnh = linkAnh
        self.fileId = fileId
        self.ghiChu = ghiChu
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let s = try? c.decode(String.self, forKey: .stt) {
            stt = s
        } else if let n = try? c.decode(Int.self, forKey: .stt) {
            stt = "\(n)"
        } else {
            stt = ""
        }
        thoiGian = (try? c.decode(String.self, forKey: .thoiGian)) ?? ""
        ngay = (try? c.decode(String.self, forKey: .ngay)) ?? ""
        nhom = (try? c.decode(String.self, forKey: .nhom)) ?? ""
        hoTen = (try? c.decode(String.self, forKey: .hoTen)) ?? ""
        boPhan = (try? c.decode(String.self, forKey: .boPhan)) ?? ""
        tuyen = (try? c.decode(String.self, forKey: .tuyen)) ?? ""
        diaDiem = (try? c.decode(String.self, forKey: .diaDiem)) ?? ""
        toaDo = (try? c.decode(String.self, forKey: .toaDo)) ?? ""
        lat = try? c.decode(Double.self, forKey: .lat)
        lng = try? c.decode(Double.self, forKey: .lng)
        linkMaps = (try? c.decode(String.self, forKey: .linkMaps)) ?? ""
        linkDrive = (try? c.decode(String.self, forKey: .linkDrive)) ?? ""
        linkAnh = (try? c.decode(String.self, forKey: .linkAnh)) ?? ""
        fileId = (try? c.decode(String.self, forKey: .fileId)) ?? ""
        ghiChu = (try? c.decode(String.self, forKey: .ghiChu)) ?? ""
    }
}

// MARK: - 1B. Bộ Kiểm Tra GPS Phát Sai Tuyến / Lệch Điểm (So Khớp Ma Trận Phân Công & Tọa Độ Tuyến)

enum TrangThaiViTriCheckIn: Equatable {
    /// GPS nằm trong ngưỡng hợp lệ của tuyến được phân (hoặc tuyến đã chọn nếu chưa có phân công)
    case dungDiem
    /// Được phân Tuyến A nhưng GPS thực tế đang đứng tại Tuyến B
    case saiTuyenSangTuyenKhac
    /// GPS lệch xa ngoài ngưỡng hợp lệ của tuyến được phân và không thuộc tuyến nào khác
    case lechNgoaiTuyen
    /// Không có tọa độ GPS nhưng chọn nhầm tuyến khác với tuyến được phân trong lịch
    case chonNhamTuyen
    /// Chưa có tọa độ GPS hoặc chưa có dữ liệu tuyến/lịch để đối chiếu
    case chuaCoDuLieu
}

struct KetQuaKiemTraViTriCheckIn {
    let trangThai: TrangThaiViTriCheckIn
    /// Tuyến mục tiêu cần phát (ưu tiên lấy từ lịch phân công Ma trận; dự phòng lấy theo tuyến nhân sự chọn trên PWA)
    let tuyenDuocPhan: TuyenPhatToRoiMaTran?
    /// Ô lịch phân công khớp với nhân sự (nếu tìm thấy trong Ma trận tuần)
    let oPhanCong: OMaTranPhatToRoi?
    /// True nếu tuyến mục tiêu xác định từ lịch Ma trận; False nếu lấy dự phòng từ nhãn tuyến trên PWA
    let laTuPhanCong: Bool
    /// Tuyến khác mà GPS thực tế đang đứng gần nhất (khi phát sai sang tuyến khác)
    let tuyenThucTeGanNhat: TuyenPhatToRoiMaTran?
    /// Khoảng cách ngắn nhất (mét) từ vị trí check-in tới tuyến được phân
    let kcDenTuyenPhanMet: Double?
    /// Khoảng cách ngắn nhất (mét) từ vị trí check-in tới tuyến thực tế (khi sai tuyến)
    let kcDenTuyenThucTeMet: Double?
    /// Điểm gần nhất trên tuyến được phân (dùng để vẽ đường nét đứt cảnh báo từ ghim lệch về đúng tuyến)
    let diemGanNhatTrenTuyenPhan: CLLocationCoordinate2D?
    /// Ngưỡng hợp lệ (mét) đã áp dụng khi kiểm tra
    let nguongMet: Double
    /// Ghi chú phụ khi GPS đúng tuyến được phân nhưng nhân sự chọn nhầm nhãn tuyến trên web PWA
    let ghiChuNhanTuyen: String?

    var laSaiViTri: Bool {
        switch trangThai {
        case .saiTuyenSangTuyenKhac, .lechNgoaiTuyen, .chonNhamTuyen:
            return true
        case .dungDiem, .chuaCoDuLieu:
            return false
        }
    }

    var laSaiSangTuyenKhac: Bool {
        return trangThai == .saiTuyenSangTuyenKhac
    }

    /// Nhãn cực gọn hiển thị ngay trên ghim bản đồ (VD: "T1→T2", "Lệch T1", "T1")
    var nhanGhimNgan: String {
        let tenPhan = tuyenDuocPhan.map { "T\($0.soThuTu)" } ?? ""
        switch trangThai {
        case .saiTuyenSangTuyenKhac:
            let tenThuc = tuyenThucTeGanNhat.map { "T\($0.soThuTu)" } ?? "T?"
            return tenPhan.isEmpty ? "Sai→\(tenThuc)" : "\(tenPhan)→\(tenThuc)"
        case .lechNgoaiTuyen:
            if let kc = kcDenTuyenPhanMet {
                return "Lệch \(tenPhan) (\(BoKiemTraViTriPhatToRoi.dinhDangMet(kc)))"
            }
            return "Lệch \(tenPhan)"
        case .chonNhamTuyen:
            return "Nhầm \(tenPhan)"
        case .dungDiem:
            return tenPhan
        case .chuaCoDuLieu:
            return tenPhan
        }
    }

    /// Dòng tiêu đề trạng thái hiển thị trên thẻ danh sách & chi tiết
    var tieuDeTrangThai: String {
        let tenPhan = tuyenDuocPhan.map { "Tuyến \($0.soThuTu)" } ?? "tuyến phân công"
        switch trangThai {
        case .dungDiem:
            if let kc = kcDenTuyenPhanMet {
                return "🟢 Đúng điểm trên \(tenPhan) (cách \(BoKiemTraViTriPhatToRoi.dinhDangMet(kc)))"
            }
            return "🟢 Đúng \(tenPhan)"
        case .saiTuyenSangTuyenKhac:
            let tenThuc = tuyenThucTeGanNhat.map { "Tuyến \($0.soThuTu)" } ?? "tuyến khác"
            let hanhDong = laTuPhanCong ? "Phân" : "Chọn"
            return "🚨 PHÁT SAI TUYẾN: \(hanhDong) \(tenPhan) → GPS đang ở \(tenThuc)"
        case .lechNgoaiTuyen:
            let kcStr = kcDenTuyenPhanMet.map { BoKiemTraViTriPhatToRoi.dinhDangMet($0) } ?? "xa"
            return "⚠️ LỆCH ĐIỂM: Cách \(tenPhan) \(kcStr) (ngưỡng \(Int(nguongMet))m)"
        case .chonNhamTuyen:
            return "⚠️ CHỌN NHẦM TUYẾN: Được phân \(tenPhan) (thiếu GPS)"
        case .chuaCoDuLieu:
            return "ℹ️ Chưa đủ dữ liệu GPS/tuyến để đối chiếu"
        }
    }

    /// Diễn giải chi tiết hiển thị trong Popup Chi tiết Check-in
    var moTaChiTiet: String {
        let tenPhan = tuyenDuocPhan.map { "Tuyến \($0.soThuTu) (\($0.ten))" } ?? "Chưa xác định"
        let nguonPhan = laTuPhanCong ? "Theo lịch phân công" : "Theo tuyến nhân sự chọn trên PWA"
        switch trangThai {
        case .dungDiem:
            let kcStr = kcDenTuyenPhanMet.map { BoKiemTraViTriPhatToRoi.dinhDangMet($0) } ?? "0 m"
            var dong = [
                "• \(nguonPhan): \(tenPhan)",
                "• Khoảng cách tới tuyến: \(kcStr) (đạt chuẩn ≤ \(Int(nguongMet)) m)"
            ]
            if let ghiChu = ghiChuNhanTuyen, !ghiChu.isEmpty {
                dong.append("• Lưu ý: \(ghiChu)")
            }
            return dong.joined(separator: "\n")
        case .saiTuyenSangTuyenKhac:
            let tenThuc = tuyenThucTeGanNhat.map { "Tuyến \($0.soThuTu) (\($0.ten))" } ?? "tuyến khác"
            let kcPhanStr = kcDenTuyenPhanMet.map { BoKiemTraViTriPhatToRoi.dinhDangMet($0) } ?? "rất xa"
            let kcThucStr = kcDenTuyenThucTeMet.map { BoKiemTraViTriPhatToRoi.dinhDangMet($0) } ?? "gần"
            return [
                "• \(nguonPhan): \(tenPhan)",
                "• GPS thực tế đang đứng tại: \(tenThuc) (cách chỉ \(kcThucStr))",
                "• Lệch khỏi tuyến được phân: \(kcPhanStr) (vượt ngưỡng \(Int(nguongMet)) m)"
            ].joined(separator: "\n")
        case .lechNgoaiTuyen:
            let kcPhanStr = kcDenTuyenPhanMet.map { BoKiemTraViTriPhatToRoi.dinhDangMet($0) } ?? "xa"
            var dong = [
                "• \(nguonPhan): \(tenPhan)",
                "• GPS lệch khỏi tuyến mục tiêu: \(kcPhanStr) (ngưỡng hợp lệ ≤ \(Int(nguongMet)) m)"
            ]
            if let tKhac = tuyenThucTeGanNhat, let kcKhac = kcDenTuyenThucTeMet {
                dong.append("• Tuyến gần vị trí GPS nhất: Tuyến \(tKhac.soThuTu) (cách \(BoKiemTraViTriPhatToRoi.dinhDangMet(kcKhac)))")
            }
            return dong.joined(separator: "\n")
        case .chonNhamTuyen:
            return [
                "• \(nguonPhan): \(tenPhan)",
                "• Bản ghi không có tọa độ GPS nhưng nhãn tuyến trên PWA khác với lịch phân công."
            ].joined(separator: "\n")
        case .chuaCoDuLieu:
            return "Bản ghi chưa có tọa độ GPS hợp lệ hoặc bản đồ chưa có danh sách tuyến phát tờ rơi để đối chiếu."
        }
    }
}

enum BoKiemTraViTriPhatToRoi {
    static let nguongMacDinhMet: Double = 300.0

    static func dinhDangMet(_ met: Double) -> String {
        if met >= 1000.0 {
            return String(format: "%.2f km", met / 1000.0).replacingOccurrences(of: ".", with: ",")
        }
        return "\(Int(round(met))) m"
    }

    /// Trích thứ trong tuần (0 = Thứ 2 ... 6 = Chủ nhật) và buổi ("Sáng"/"Chiều") từ chuỗi ngay / thoiGian của check-in PWA
    static func phanTichThoiDiem(ngay: String, thoiGian: String) -> (thuIndex: Int?, buoi: String?) {
        var thuIdx: Int? = nil
        var buoi: String? = nil

        let nguonNgay = "\(ngay) \(thoiGian)"
        var ngayDate: Date? = nil
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .current

        // 1. Dạng ISO yyyy-MM-dd hoặc yyyy/MM/dd
        if let rxIso = try? NSRegularExpression(pattern: #"\b(20\d{2})[-/](\d{1,2})[-/](\d{1,2})\b"#),
           let m = rxIso.firstMatch(in: nguonNgay, range: NSRange(nguonNgay.startIndex..., in: nguonNgay)),
           let rY = Range(m.range(at: 1), in: nguonNgay),
           let rM = Range(m.range(at: 2), in: nguonNgay),
           let rD = Range(m.range(at: 3), in: nguonNgay),
           let y = Int(nguonNgay[rY]), let mo = Int(nguonNgay[rM]), let d = Int(nguonNgay[rD]) {
            var comp = DateComponents()
            comp.year = y; comp.month = mo; comp.day = d; comp.hour = 12
            ngayDate = cal.date(from: comp)
        }
        // 2. Dạng Việt Nam dd/MM/yyyy hoặc dd-MM-yyyy
        if ngayDate == nil,
           let rxVN = try? NSRegularExpression(pattern: #"\b(\d{1,2})[-/](\d{1,2})[-/](20\d{2})\b"#),
           let m = rxVN.firstMatch(in: nguonNgay, range: NSRange(nguonNgay.startIndex..., in: nguonNgay)),
           let rD = Range(m.range(at: 1), in: nguonNgay),
           let rM = Range(m.range(at: 2), in: nguonNgay),
           let rY = Range(m.range(at: 3), in: nguonNgay),
           let d = Int(nguonNgay[rD]), let mo = Int(nguonNgay[rM]), let y = Int(nguonNgay[rY]) {
            var comp = DateComponents()
            comp.year = y; comp.month = mo; comp.day = d; comp.hour = 12
            ngayDate = cal.date(from: comp)
        }

        if let date = ngayDate {
            // Gregorian weekday: 1 = CN, 2 = T2 ... 7 = T7 -> quy về 0 = T2 ... 6 = CN
            let wd = cal.component(.weekday, from: date)
            thuIdx = (wd + 5) % 7
        }

        // Trích giờ HH:mm
        if let rxGio = try? NSRegularExpression(pattern: #"\b(\d{1,2}):(\d{2})\b"#),
           let m = rxGio.firstMatch(in: thoiGian, range: NSRange(thoiGian.startIndex..., in: thoiGian)),
           let rH = Range(m.range(at: 1), in: thoiGian),
           let gio = Int(thoiGian[rH]), gio >= 0 && gio <= 23 {
            buoi = (gio < 13) ? "Sáng" : "Chiều"
        }

        return (thuIdx, buoi)
    }

    static func khopTen(_ tenA: String, _ tenB: String) -> Bool {
        let a = KhoCheckInPWADongBo.tenChuanHoaKhongCa(tenA)
        let b = KhoCheckInPWADongBo.tenChuanHoaKhongCa(tenB)
        guard !a.isEmpty, !b.isEmpty else { return false }
        return a == b || a.contains(b) || b.contains(a)
    }

    /// Tính khoảng cách ngắn nhất (mét) từ 1 tọa độ GPS tới toàn bộ điểm mục tiêu & đường đi của 1 tuyến.
    /// Khi `boQuaDiemXuatPhat == true`, bỏ qua vùng 130m quanh điểm xuất phát chung (siêu thị) để tránh nhận nhầm tuyến khác ngay trước cửa siêu thị.
    static func khoangCachDenTuyenMet(
        toaDo: CLLocationCoordinate2D,
        tuyen: TuyenPhatToRoiMaTran,
        boQuaDiemXuatPhat: Bool = false
    ) -> (met: Double, diemGanNhat: CLLocationCoordinate2D?)? {
        let p = MKMapPoint(toaDo)
        let diemGoc: MKMapPoint? = {
            if let dau = tuyen.cacToaDo.first, dau.count >= 2,
               BoPhanTichLinkGoogleMaps.toaDoHopLe(lat: dau[0], lon: dau[1]) {
                return MKMapPoint(CLLocationCoordinate2D(latitude: dau[0], longitude: dau[1]))
            }
            return nil
        }()

        func doToanBo(locGoc: Bool) -> (met: Double, diemGanNhat: CLLocationCoordinate2D?)? {
            var bestDist = Double.greatestFiniteMagnitude
            var bestCoord: CLLocationCoordinate2D? = nil
            let banKinhLoaiGoc = 130.0

            func capNhat(_ d: Double, _ coord: CLLocationCoordinate2D) {
                if d < bestDist {
                    bestDist = d
                    bestCoord = coord
                }
            }

            // 1. Đo tới từng điểm mục tiêu của tuyến
            for diem in tuyen.cacDiemMucTieu {
                guard BoPhanTichLinkGoogleMaps.toaDoHopLe(lat: diem.viDo, lon: diem.kinhDo) else { continue }
                let c = CLLocationCoordinate2D(latitude: diem.viDo, longitude: diem.kinhDo)
                let mp = MKMapPoint(c)
                if locGoc, let g = diemGoc, mp.distance(to: g) < banKinhLoaiGoc { continue }
                capNhat(p.distance(to: mp), c)
            }

            // 2. Đo tới các tọa độ điểm dừng gốc (bỏ điểm đầu nếu locGoc)
            let dsDung = tuyen.cacToaDo.compactMap { pt -> CLLocationCoordinate2D? in
                guard pt.count >= 2, BoPhanTichLinkGoogleMaps.toaDoHopLe(lat: pt[0], lon: pt[1]) else { return nil }
                return CLLocationCoordinate2D(latitude: pt[0], longitude: pt[1])
            }
            for (idx, c) in dsDung.enumerated() {
                if locGoc && idx == 0 { continue }
                let mp = MKMapPoint(c)
                if locGoc, let g = diemGoc, mp.distance(to: g) < banKinhLoaiGoc { continue }
                capNhat(p.distance(to: mp), c)
            }

            // 3. Đo khoảng cách vuông góc tới từng đoạn thẳng trên polyline tuyến đường thực tế
            let poly = tuyen.toaDoVeBanDo.compactMap { pt -> CLLocationCoordinate2D? in
                guard pt.count >= 2, BoPhanTichLinkGoogleMaps.toaDoHopLe(lat: pt[0], lon: pt[1]) else { return nil }
                return CLLocationCoordinate2D(latitude: pt[0], longitude: pt[1])
            }
            if poly.count >= 2 {
                for i in 0..<(poly.count - 1) {
                    let a = MKMapPoint(poly[i])
                    let b = MKMapPoint(poly[i + 1])
                    if locGoc, let g = diemGoc {
                        let mid = MKMapPoint(x: (a.x + b.x) * 0.5, y: (a.y + b.y) * 0.5)
                        if mid.distance(to: g) < banKinhLoaiGoc && a.distance(to: g) < banKinhLoaiGoc && b.distance(to: g) < banKinhLoaiGoc {
                            continue
                        }
                    }
                    let dx = b.x - a.x
                    let dy = b.y - a.y
                    let lenSq = dx * dx + dy * dy
                    let proj: MKMapPoint
                    if lenSq <= 1e-9 {
                        proj = a
                    } else {
                        let t = max(0.0, min(1.0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / lenSq))
                        proj = MKMapPoint(x: a.x + t * dx, y: a.y + t * dy)
                    }
                    if locGoc, let g = diemGoc, proj.distance(to: g) < banKinhLoaiGoc { continue }
                    capNhat(p.distance(to: proj), proj.coordinate)
                }
            }

            guard bestDist < Double.greatestFiniteMagnitude else { return nil }
            return (bestDist, bestCoord)
        }

        if boQuaDiemXuatPhat, let kqLoc = doToanBo(locGoc: true) {
            return kqLoc
        }
        return doToanBo(locGoc: false)
    }

    /// Đối chiếu 1 lượt check-in PWA với Ma trận phân công & các tuyến trên bản đồ để phát hiện sai tuyến / lệch điểm.
    static func phanTich(
        banGhi bc: BanGhiCheckInPWA,
        trong keHoach: KeHoachMaTranTuan?,
        oPhanCongCuThe: OMaTranPhatToRoi? = nil,
        nguongMet: Double = nguongMacDinhMet
    ) -> KetQuaKiemTraViTriCheckIn {
        let nguong = max(50.0, min(2000.0, nguongMet))
        guard let kh = keHoach, !kh.cacTuyen.isEmpty else {
            return KetQuaKiemTraViTriCheckIn(
                trangThai: .chuaCoDuLieu,
                tuyenDuocPhan: nil,
                oPhanCong: oPhanCongCuThe,
                laTuPhanCong: false,
                tuyenThucTeGanNhat: nil,
                kcDenTuyenPhanMet: nil,
                kcDenTuyenThucTeMet: nil,
                diemGanNhatTrenTuyenPhan: nil,
                nguongMet: nguong,
                ghiChuNhanTuyen: nil
            )
        }

        let td = phanTichThoiDiem(ngay: bc.ngay, thoiGian: bc.thoiGian)
        let toaDo = bc.toaDoHopLe

        // Xác định ô phân công (và tuyến được phân)
        let oChon: OMaTranPhatToRoi? = {
            if let cuThe = oPhanCongCuThe { return cuThe }
            let tenKey = bc.tenChuanHoa
            guard !tenKey.isEmpty else { return nil }
            let cacOCuaNguoi = kh.cacO.filter { o in
                (o.danhSachPG + o.danhSachNV).contains { khopTen($0, tenKey) }
            }
            guard !cacOCuaNguoi.isEmpty else { return nil }
            if cacOCuaNguoi.count == 1 { return cacOCuaNguoi[0] }

            // Ưu tiên 1: Khớp cả Thứ và Buổi
            if let thu = td.thuIndex, let buoi = td.buoi,
               let exact = cacOCuaNguoi.first(where: { $0.thuIndex == thu && $0.buoi == buoi }) {
                return exact
            }
            // Ưu tiên 2: Khớp Thứ trong tuần
            if let thu = td.thuIndex {
                let cungThu = cacOCuaNguoi.filter { $0.thuIndex == thu }
                if cungThu.count == 1 { return cungThu[0] }
                if !cungThu.isEmpty {
                    if let c = toaDo,
                       let khopGPS = cungThu.first(where: { o in
                           guard let t = kh.cacTuyen.first(where: { $0.id == o.tuyenId }),
                                 let kc = khoangCachDenTuyenMet(toaDo: c, tuyen: t, boQuaDiemXuatPhat: false) else { return false }
                           return kc.met <= nguong
                       }) {
                        return khopGPS
                    }
                    if let stt = bc.soThuTuTuyen,
                       let khopStt = cungThu.first(where: { o in
                           kh.cacTuyen.first(where: { $0.id == o.tuyenId })?.soThuTu == stt
                       }) {
                        return khopStt
                    }
                    return cungThu[0]
                }
            }
            // Ưu tiên 3: Nếu nhân sự phát nhiều tuyến trong tuần mà không tách được ngày -> ưu tiên tuyến đang đứng đúng GPS
            if let c = toaDo,
               let khopGPS = cacOCuaNguoi.first(where: { o in
                   guard let t = kh.cacTuyen.first(where: { $0.id == o.tuyenId }),
                         let kc = khoangCachDenTuyenMet(toaDo: c, tuyen: t, boQuaDiemXuatPhat: false) else { return false }
                   return kc.met <= nguong
               }) {
                return khopGPS
            }
            if let stt = bc.soThuTuTuyen,
               let khopStt = cacOCuaNguoi.first(where: { o in
                   kh.cacTuyen.first(where: { $0.id == o.tuyenId })?.soThuTu == stt
               }) {
                return khopStt
            }
            return cacOCuaNguoi[0]
        }()

        let tuyenTuLich = oChon.flatMap { o in kh.cacTuyen.first(where: { $0.id == o.tuyenId }) }
        let tuyenTuPWA = bc.soThuTuTuyen.flatMap { stt in kh.cacTuyen.first(where: { $0.soThuTu == stt }) }
        let tuyenMucTieu = tuyenTuLich ?? tuyenTuPWA
        let laTuPhanCong = (tuyenTuLich != nil)

        guard let tuyenPhan = tuyenMucTieu else {
            return KetQuaKiemTraViTriCheckIn(
                trangThai: .chuaCoDuLieu,
                tuyenDuocPhan: nil,
                oPhanCong: oChon,
                laTuPhanCong: false,
                tuyenThucTeGanNhat: nil,
                kcDenTuyenPhanMet: nil,
                kcDenTuyenThucTeMet: nil,
                diemGanNhatTrenTuyenPhan: nil,
                nguongMet: nguong,
                ghiChuNhanTuyen: nil
            )
        }

        // Trường hợp không có tọa độ GPS nhưng chọn khác tuyến được phân
        guard let c = toaDo else {
            if laTuPhanCong, let sttChon = bc.soThuTuTuyen, sttChon != tuyenPhan.soThuTu {
                let tuyenChon = kh.cacTuyen.first(where: { $0.soThuTu == sttChon })
                return KetQuaKiemTraViTriCheckIn(
                    trangThai: .chonNhamTuyen,
                    tuyenDuocPhan: tuyenPhan,
                    oPhanCong: oChon,
                    laTuPhanCong: true,
                    tuyenThucTeGanNhat: tuyenChon,
                    kcDenTuyenPhanMet: nil,
                    kcDenTuyenThucTeMet: nil,
                    diemGanNhatTrenTuyenPhan: nil,
                    nguongMet: nguong,
                    ghiChuNhanTuyen: nil
                )
            }
            return KetQuaKiemTraViTriCheckIn(
                trangThai: .chuaCoDuLieu,
                tuyenDuocPhan: tuyenPhan,
                oPhanCong: oChon,
                laTuPhanCong: laTuPhanCong,
                tuyenThucTeGanNhat: nil,
                kcDenTuyenPhanMet: nil,
                kcDenTuyenThucTeMet: nil,
                diemGanNhatTrenTuyenPhan: nil,
                nguongMet: nguong,
                ghiChuNhanTuyen: nil
            )
        }

        guard let kqPhan = khoangCachDenTuyenMet(toaDo: c, tuyen: tuyenPhan, boQuaDiemXuatPhat: false) else {
            return KetQuaKiemTraViTriCheckIn(
                trangThai: .chuaCoDuLieu,
                tuyenDuocPhan: tuyenPhan,
                oPhanCong: oChon,
                laTuPhanCong: laTuPhanCong,
                tuyenThucTeGanNhat: nil,
                kcDenTuyenPhanMet: nil,
                kcDenTuyenThucTeMet: nil,
                diemGanNhatTrenTuyenPhan: nil,
                nguongMet: nguong,
                ghiChuNhanTuyen: nil
            )
        }

        // 1. QUY TẮC CHỐNG BÁO NHẦM: Nếu GPS nằm trong ngưỡng hợp lệ của tuyến được phân -> LUÔN là ĐÚNG ĐIỂM!
        if kqPhan.met <= nguong {
            var ghiChuNhan: String? = nil
            if laTuPhanCong, let sttChon = bc.soThuTuTuyen, sttChon != tuyenPhan.soThuTu {
                ghiChuNhan = "Nhân sự bấm nhầm nhãn Tuyến \(sttChon) trên web, nhưng GPS thực tế vẫn đúng Tuyến \(tuyenPhan.soThuTu)."
            }
            return KetQuaKiemTraViTriCheckIn(
                trangThai: .dungDiem,
                tuyenDuocPhan: tuyenPhan,
                oPhanCong: oChon,
                laTuPhanCong: laTuPhanCong,
                tuyenThucTeGanNhat: tuyenPhan,
                kcDenTuyenPhanMet: kqPhan.met,
                kcDenTuyenThucTeMet: kqPhan.met,
                diemGanNhatTrenTuyenPhan: kqPhan.diemGanNhat,
                nguongMet: nguong,
                ghiChuNhanTuyen: ghiChuNhan
            )
        }

        // 2. GPS vượt ngưỡng của tuyến được phân -> kiểm tra xem GPS có đang đứng trên 1 tuyến KHÁC hay không
        var tuyenKhacGanNhat: TuyenPhatToRoiMaTran? = nil
        var kcKhacGanNhat = Double.greatestFiniteMagnitude
        for tuyenKhac in kh.cacTuyen where tuyenKhac.id != tuyenPhan.id {
            if let kqKhac = khoangCachDenTuyenMet(toaDo: c, tuyen: tuyenKhac, boQuaDiemXuatPhat: true),
               kqKhac.met < kcKhacGanNhat {
                kcKhacGanNhat = kqKhac.met
                tuyenKhacGanNhat = tuyenKhac
            }
        }

        let nguongNhanDienTuyenKhac = max(nguong * 1.5, 450.0)
        if let tKhac = tuyenKhacGanNhat,
           kcKhacGanNhat <= nguongNhanDienTuyenKhac,
           kcKhacGanNhat < kqPhan.met * 0.65 {
            return KetQuaKiemTraViTriCheckIn(
                trangThai: .saiTuyenSangTuyenKhac,
                tuyenDuocPhan: tuyenPhan,
                oPhanCong: oChon,
                laTuPhanCong: laTuPhanCong,
                tuyenThucTeGanNhat: tKhac,
                kcDenTuyenPhanMet: kqPhan.met,
                kcDenTuyenThucTeMet: kcKhacGanNhat,
                diemGanNhatTrenTuyenPhan: kqPhan.diemGanNhat,
                nguongMet: nguong,
                ghiChuNhanTuyen: nil
            )
        }

        // 3. Không thuộc tuyến nào khác -> Lệch điểm ngoài tuyến
        return KetQuaKiemTraViTriCheckIn(
            trangThai: .lechNgoaiTuyen,
            tuyenDuocPhan: tuyenPhan,
            oPhanCong: oChon,
            laTuPhanCong: laTuPhanCong,
            tuyenThucTeGanNhat: tuyenKhacGanNhat,
            kcDenTuyenPhanMet: kqPhan.met,
            kcDenTuyenThucTeMet: tuyenKhacGanNhat != nil ? kcKhacGanNhat : nil,
            diemGanNhatTrenTuyenPhan: kqPhan.diemGanNhat,
            nguongMet: nguong,
            ghiChuNhanTuyen: nil
        )
    }

    /// Lọc toàn bộ check-in gắn với 1 buổi trong Ma trận (BAO GỒM CẢ lượt đi phát nhầm sang tuyến khác để cảnh báo quản lý!)
    static func locCheckInChoBuoi(
        o: OMaTranPhatToRoi,
        keHoach: KeHoachMaTranTuan?,
        trong ds: [BanGhiCheckInPWA],
        nguongMet: Double = nguongMacDinhMet
    ) -> [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)] {
        let cacTuyen = keHoach?.cacTuyen ?? []
        let sttTuyen = cacTuyen.first(where: { $0.id == o.tuyenId })?.soThuTu
        let tatCaTen = (o.danhSachPG + o.danhSachNV).map { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) }.filter { !$0.isEmpty }
        let tatCaO = keHoach?.cacO ?? []

        let dsLoc: [BanGhiCheckInPWA]
        if tatCaTen.isEmpty {
            dsLoc = ds.filter { bc in
                guard let stt = sttTuyen, bc.soThuTuTuyen == stt else { return false }
                let td = phanTichThoiDiem(ngay: bc.ngay, thoiGian: bc.thoiGian)
                if let thu = td.thuIndex, thu != o.thuIndex { return false }
                return true
            }
        } else {
            dsLoc = ds.filter { bc in
                let k = bc.tenChuanHoa
                guard !k.isEmpty else { return false }
                guard tatCaTen.contains(where: { $0 == k || $0.contains(k) || k.contains($0) }) else { return false }

                let cacOCuaNguoi = tatCaO.filter { slot in
                    (slot.danhSachPG + slot.danhSachNV).contains { khopTen($0, k) }
                }
                if cacOCuaNguoi.count <= 1 {
                    return true
                }

                let td = phanTichThoiDiem(ngay: bc.ngay, thoiGian: bc.thoiGian)
                if let thu = td.thuIndex {
                    let coLichDungThu = cacOCuaNguoi.contains { $0.thuIndex == thu }
                    if coLichDungThu {
                        if o.thuIndex != thu { return false }
                        let cungThu = cacOCuaNguoi.filter { $0.thuIndex == thu }
                        if cungThu.count > 1, let buoi = td.buoi,
                           cungThu.contains(where: { $0.buoi == buoi }) {
                            return o.buoi == buoi
                        }
                        return true
                    }
                }

                // Nếu nhân sự có nhiều buổi trong tuần nhưng check-in không trùng ngày lịch -> đối chiếu tuyến
                if let stt = sttTuyen, let bcStt = bc.soThuTuTuyen {
                    return bcStt == stt
                }
                return true
            }
        }

        return dsLoc.map { bc in
            let kq = phanTich(banGhi: bc, trong: keHoach, oPhanCongCuThe: o, nguongMet: nguongMet)
            return (bc, kq)
        }
    }

    /// Thống kê nhanh tất cả lượt check-in bị sai tuyến / lệch điểm
    static func locCacCheckInSaiDiem(
        trong ds: [BanGhiCheckInPWA],
        keHoach: KeHoachMaTranTuan?,
        nguongMet: Double = nguongMacDinhMet
    ) -> [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)] {
        return ds.compactMap { bc in
            let kq = phanTich(banGhi: bc, trong: keHoach, nguongMet: nguongMet)
            return kq.laSaiViTri ? (bc, kq) : nil
        }
    }
}

// MARK: - 2. Kho Lưu Đệm & Dịch Vụ Đồng Bộ 2 Chiều DMX-V2 <-> Cloudflare (D1 + R2 DMX275)

final class KhoCheckInPWADongBo {
    static let dungChung = KhoCheckInPWADongBo()
    private init() {}

    private let khoaDanhSach = "dmx_checkin_pwa_dongbo_v1"
    private let khoaThoiGianCuoi = "dmx_checkin_pwa_thoigian_v1"

    private var maTaiKhoanLuu: String {
        DichVuDongBo.dungChung.maCumWebVeTinh
    }

    private var khoaDanhSachRieng: String { "\(khoaDanhSach)_u_\(maTaiKhoanLuu)" }
    private var khoaThoiGianRieng: String { "\(khoaThoiGianCuoi)_u_\(maTaiKhoanLuu)" }

    func taiDanhSachLuu() -> [BanGhiCheckInPWA] {
        let ud = UserDefaults.standard
        var data = ud.data(forKey: khoaDanhSachRieng)
        if data == nil && maTaiKhoanLuu == "dung", let cu = ud.data(forKey: khoaDanhSach) {
            ud.set(cu, forKey: khoaDanhSachRieng)
            ud.removeObject(forKey: khoaDanhSach)
            data = cu
        }
        guard let data,
              let ds = try? JSONDecoder().decode([BanGhiCheckInPWA].self, from: data) else {
            return []
        }
        return ds
    }

    func luuDanhSach(_ ds: [BanGhiCheckInPWA]) {
        if let data = try? JSONEncoder().encode(ds) {
            UserDefaults.standard.set(data, forKey: khoaDanhSachRieng)
        }
        let df = DateFormatter()
        df.locale = Locale(identifier: "vi_VN")
        df.dateFormat = "HH:mm dd/MM"
        UserDefaults.standard.set(df.string(from: Date()), forKey: khoaThoiGianRieng)
    }

    var lanDongBoCuoi: String {
        let ud = UserDefaults.standard
        if let s = ud.string(forKey: khoaThoiGianRieng) { return s }
        if maTaiKhoanLuu == "dung", let cu = ud.string(forKey: khoaThoiGianCuoi) {
            ud.set(cu, forKey: khoaThoiGianRieng)
            ud.removeObject(forKey: khoaThoiGianCuoi)
            return cu
        }
        return ""
    }

    static func tenChuanHoaKhongCa(_ chuoiNguoi: String) -> String {
        let sach = chuoiNguoi.components(separatedBy: "(").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? chuoiNguoi
        return BoPhanTichLichCaExcel.chuanHoa(sach)
    }

    /// Khớp các lượt check-in từ PWA cho 1 nhân sự cụ thể (và tùy chọn số thứ tự tuyến)
    static func locCheckIn(choTenNguoi ten: String, soThuTuTuyen: Int?, trong ds: [BanGhiCheckInPWA]) -> [BanGhiCheckInPWA] {
        let key = tenChuanHoaKhongCa(ten)
        guard !key.isEmpty else { return [] }
        let theoTen = ds.filter { bc in
            let k = bc.tenChuanHoa
            return !k.isEmpty && (k == key || k.contains(key) || key.contains(k))
        }
        guard let sttTuyen = soThuTuTuyen else { return theoTen }
        let khopTuyen = theoTen.filter { $0.soThuTuTuyen == sttTuyen || $0.soThuTuTuyen == nil }
        return khopTuyen.isEmpty ? theoTen : khopTuyen
    }

    /// Khớp các lượt check-in từ PWA cho 1 buổi trong Ma trận phát tờ rơi
    static func locCheckIn(choO o: OMaTranPhatToRoi, cacTuyen: [TuyenPhatToRoiMaTran], trong ds: [BanGhiCheckInPWA]) -> [BanGhiCheckInPWA] {
        let sttTuyen = cacTuyen.first(where: { $0.id == o.tuyenId })?.soThuTu
        let tatCaTen = (o.danhSachPG + o.danhSachNV).map { tenChuanHoaKhongCa($0) }.filter { !$0.isEmpty }
        guard !tatCaTen.isEmpty else {
            if let stt = sttTuyen {
                return ds.filter { $0.soThuTuTuyen == stt }
            }
            return []
        }
        return ds.filter { bc in
            let k = bc.tenChuanHoa
            guard !k.isEmpty else { return false }
            let tenKhop = tatCaTen.contains(where: { $0 == k || $0.contains(k) || k.contains($0) })
            if !tenKhop { return false }
            if let stt = sttTuyen, let bcStt = bc.soThuTuTuyen {
                return bcStt == stt
            }
            return true
        }
    }
}

struct KetQuaDongBoVanHanhDMX275 {
    let dsKhoiPG: [KhoiLichTuanExcel]
    let dsKhoiNV: [KhoiLichTuanExcel]
    let khoiPGMacDinh: KhoiLichTuanExcel?
    let khoiNVMacDinh: KhoiLichTuanExcel?
    let dsCheckIn: [BanGhiCheckInPWA]
    let choDungWeb: Bool?
    let webTenant: String?
    let webUrl: String?
    let choChotTuyenToRoi: Bool?
    let nguoiChotTuyen: String?
    let soBanNhapChoDuyet: Int
    let keHoachTrenWeb: KeHoachMaTranTuan?
    let nguoiCapNhatTrenWeb: String?
}

final class BoDongBoCheckInPWA {
    static let dungChung = BoDongBoCheckInPWA()
    private init() {}

    private struct PhanHoiDongBoVanHanhDMX275: Decodable {
        let ok: Bool?
        let syncedAt: Double?
        let pg: DuLieuPGDMX275?
        let staff: DuLieuNVDMX275?
        let checkins: [BanGhiCheckInPWA]?
        let flyerPlan: KeHoachWebDMX275?
        let choDungWeb: Bool?
        let webTenant: String?
        let webUrl: String?
        let choChotTuyenToRoi: Bool?
        let nguoiChotTuyen: String?
        let soBanNhapChoDuyet: Int?

        struct KeHoachWebDMX275: Decodable {
            let tuan: String?
            let updatedBy: String?
            let approvedFrom: String?
            let capNhatLuc: String?
            let keHoachAppBase64: String?
        }

        struct DuLieuPGDMX275: Decodable {
            let updatedAt: Double?
            let staff: [NhanSuPG]?
            let weeks: [TuanPG]?

            struct NhanSuPG: Decodable {
                let ten: String?
                let boPhan: String?
            }
            struct NgayPG: Decodable {
                let ca: String?
                let gio: String?
            }
            struct DongPG: Decodable {
                let ten: String?
                let nganh: String?
                let days: [NgayPG]?
            }
            struct TuanPG: Decodable {
                let kind: String?
                let badge: String?
                let weekKey: String?
                let label: String?
                let khoangNgay: String?
                let rows: [DongPG]?
            }
        }

        struct DuLieuNVDMX275: Decodable {
            let updatedAt: Double?
            let weeks: [TuanNV]?

            struct NgayNV: Decodable {
                let ca_label: String?
                let gio: String?
                let kind: String?
                let has_sang: Bool?
                let has_chieu: Bool?
            }
            struct DongNV: Decodable {
                let bo_phan: String?
                let user_code: String?
                let ho_ten: String?
                let days: [NgayNV]?
            }
            struct TuanNV: Decodable {
                let week_key: String?
                let week_label: String?
                let has_dates: Bool?
                let rows: [DongNV]?
            }
        }
    }

    private static func soSerialTuWeekKey(_ key: String) -> Int {
        let sach = key.replacingOccurrences(of: "-", with: "")
        return Int(sach) ?? 0
    }

    private static func chuyenTrangThaiCaPG(thu: Int, ca: String, gio: String) -> TrangThaiCaNgay {
        let caSach = ca.trimmingCharacters(in: .whitespacesAndNewlines)
        let gioSach = gio.trimmingCharacters(in: .whitespacesAndNewlines)
        let up = caSach.uppercased()
        if up.isEmpty || up == "OFF" || up.hasPrefix("ST") {
            return TrangThaiCaNgay(thuIndex: thu, nhanCaGoc: caSach, gioLamGoc: gioSach, dangLamSang: false, dangLamChieu: false, laNghiOff: true)
        }
        if up.contains("GÃY") || up.contains("GAY") || up.contains("FULL") || up == "HC" {
            return TrangThaiCaNgay(thuIndex: thu, nhanCaGoc: caSach, gioLamGoc: gioSach.isEmpty ? "8h-20h" : gioSach, dangLamSang: true, dangLamChieu: true, laNghiOff: false)
        }
        if up == "SÁNG" || up == "SANG" || up.contains("SÁNG") || up.contains("SANG") {
            return TrangThaiCaNgay(thuIndex: thu, nhanCaGoc: caSach, gioLamGoc: gioSach.isEmpty ? "8h-16h" : gioSach, dangLamSang: true, dangLamChieu: false, laNghiOff: false)
        }
        if up == "CHIỀU" || up == "CHIEU" || up.contains("CHIỀU") || up.contains("CHIEU") {
            return TrangThaiCaNgay(thuIndex: thu, nhanCaGoc: caSach, gioLamGoc: gioSach.isEmpty ? "15h-20h" : gioSach, dangLamSang: false, dangLamChieu: true, laNghiOff: false)
        }
        return TrangThaiCaNgay(thuIndex: thu, nhanCaGoc: caSach, gioLamGoc: gioSach, dangLamSang: true, dangLamChieu: false, laNghiOff: false)
    }

    private static func chuyenKhoiPGTuDMX275(_ pg: PhanHoiDongBoVanHanhDMX275.DuLieuPGDMX275?) -> [KhoiLichTuanExcel] {
        guard let weeks = pg?.weeks, !weeks.isEmpty else { return [] }
        return weeks.enumerated().map { idx, wk in
            let weekKey = (wk.weekKey ?? "tuan_\(idx)").trimmingCharacters(in: .whitespacesAndNewlines)
            let kind = wk.kind ?? ""
            let khoang = (wk.khoangNgay ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let tenTuan: String
            if kind == "current" {
                tenTuan = khoang.isEmpty ? "📍 Tuần hiện tại" : "📍 Tuần hiện tại (\(khoang))"
            } else if kind == "next" {
                tenTuan = khoang.isEmpty ? "⏭️ Tuần tiếp theo" : "⏭️ Tuần tiếp theo (\(khoang))"
            } else {
                tenTuan = (wk.label ?? "Tuần \(idx + 1)").trimmingCharacters(in: .whitespacesAndNewlines)
            }

            var dsNguoi: [LichTuanMotNguoi] = []
            for row in wk.rows ?? [] {
                let ten = (row.ten ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !ten.isEmpty else { continue }
                let nganh = (row.nganh ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let rawDays = row.days ?? []
                var lich7: [TrangThaiCaNgay] = []
                var coDuLieu = false
                for d in 0..<7 {
                    let item = d < rawDays.count ? rawDays[d] : nil
                    let ca = (item?.ca ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let gio = (item?.gio ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !ca.isEmpty { coDuLieu = true }
                    lich7.append(chuyenTrangThaiCaPG(thu: d, ca: ca, gio: gio))
                }
                if coDuLieu {
                    dsNguoi.append(LichTuanMotNguoi(ten: ten, nganhHang: nganh, nhom: .pg, lich7Ngay: lich7))
                }
            }

            return KhoiLichTuanExcel(
                id: "cf_pg_\(weekKey)",
                tenSheet: "DMX275 • PG",
                tenTuan: tenTuan,
                nhom: .pg,
                danhSachNguoi: dsNguoi,
                ngaySerialSapXep: soSerialTuWeekKey(weekKey)
            )
        }
    }

    private static func chuyenKhoiNVTuDMX275(_ staff: PhanHoiDongBoVanHanhDMX275.DuLieuNVDMX275?) -> [KhoiLichTuanExcel] {
        guard let weeks = staff?.weeks, !weeks.isEmpty else { return [] }
        return weeks.enumerated().compactMap { idx, wk in
            let weekKey = (wk.week_key ?? "nv_\(idx)").trimmingCharacters(in: .whitespacesAndNewlines)
            let label = (wk.week_label ?? "Lịch NV").trimmingCharacters(in: .whitespacesAndNewlines)
            var dsNguoi: [LichTuanMotNguoi] = []

            for row in wk.rows ?? [] {
                let ten = (row.ho_ten ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !ten.isEmpty else { continue }
                let boPhan = (row.bo_phan ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let rawDays = row.days ?? []
                var lich7: [TrangThaiCaNgay] = []
                var coCa = false
                for d in 0..<7 {
                    let item = d < rawDays.count ? rawDays[d] : nil
                    let caLabel = (item?.ca_label ?? "OFF").trimmingCharacters(in: .whitespacesAndNewlines)
                    let gio = (item?.gio ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let kind = (item?.kind ?? "off").lowercased()
                    let lamSang = item?.has_sang ?? false
                    let lamChieu = item?.has_chieu ?? false
                    let laOff = (kind == "off") || (!lamSang && !lamChieu)
                    if !laOff { coCa = true }
                    lich7.append(TrangThaiCaNgay(
                        thuIndex: d,
                        nhanCaGoc: laOff ? "OFF" : caLabel,
                        gioLamGoc: laOff ? "" : gio,
                        dangLamSang: lamSang,
                        dangLamChieu: lamChieu,
                        laNghiOff: laOff
                    ))
                }
                if coCa {
                    dsNguoi.append(LichTuanMotNguoi(ten: ten, nganhHang: boPhan, nhom: .nhanVien, lich7Ngay: lich7))
                }
            }
            guard !dsNguoi.isEmpty else { return nil }
            return KhoiLichTuanExcel(
                id: "cf_nv_\(weekKey)",
                tenSheet: "DMX275 • NV",
                tenTuan: label,
                nhom: .nhanVien,
                danhSachNguoi: dsNguoi,
                ngaySerialSapXep: soSerialTuWeekKey(weekKey)
            )
        }
    }

    /// Đồng bộ trọn gói 1 chạm từ DMX275 (Cloudflare D1 + R2): Lịch PG 2 tuần + Lịch Nhân viên (Ca 1-6) + Lịch sử Check-in (ảnh R2 ký tạm 1h).
    func dongBoToanBoTuDMX275(hoanTat: @escaping (Result<KetQuaDongBoVanHanhDMX275, Error>) -> Void) {
        DichVuDongBo.dungChung.taiDuLieuVanHanhDMX275 { (res: Result<PhanHoiDongBoVanHanhDMX275, Error>) in
            DispatchQueue.main.async {
                switch res {
                case .failure(let loi):
                    hoanTat(.failure(loi))
                case .success(let data):
                    let dsPG = Self.chuyenKhoiPGTuDMX275(data.pg)
                    let dsNV = Self.chuyenKhoiNVTuDMX275(data.staff)
                    let pgMacDinh = dsPG.first(where: { !$0.danhSachNguoi.isEmpty }) ?? dsPG.first
                    let pgKey = pgMacDinh?.id.replacingOccurrences(of: "cf_pg_", with: "") ?? ""
                    let nvMacDinh = dsNV.first(where: { !pgKey.isEmpty && $0.id == "cf_nv_\(pgKey)" }) ?? dsNV.first
                    let dsCheckIn = data.checkins ?? []
                    KhoCheckInPWADongBo.dungChung.luuDanhSach(dsCheckIn)
                    if let quyenWeb = data.choDungWeb {
                        DichVuDongBo.dungChung.capNhatQuyenDungWebTuServer(quyenWeb)
                    }
                    if let quyenChot = data.choChotTuyenToRoi {
                        DichVuDongBo.dungChung.capNhatQuyenChotTuyenTuServer(quyenChot)
                    }
                    let khWeb = Self.giaiMaKeHoachTuBase64(data.flyerPlan?.keHoachAppBase64)
                    hoanTat(.success(KetQuaDongBoVanHanhDMX275(
                        dsKhoiPG: dsPG,
                        dsKhoiNV: dsNV,
                        khoiPGMacDinh: pgMacDinh,
                        khoiNVMacDinh: nvMacDinh,
                        dsCheckIn: dsCheckIn,
                        choDungWeb: data.choDungWeb,
                        webTenant: data.webTenant,
                        webUrl: data.webUrl,
                        choChotTuyenToRoi: data.choChotTuyenToRoi,
                        nguoiChotTuyen: data.nguoiChotTuyen,
                        soBanNhapChoDuyet: data.soBanNhapChoDuyet ?? 0,
                        keHoachTrenWeb: khWeb,
                        nguoiCapNhatTrenWeb: data.flyerPlan?.updatedBy
                    )))
                }
            }
        }
    }

    /// Tải toàn bộ lượt check-in nhân viên/PG đã nộp từ cổng DMX275 (Cloudflare D1 + R2)
    func taiDanhSachCheckIn(limit: Int = 200, hoanTat: @escaping (Result<[BanGhiCheckInPWA], Error>) -> Void) {
        dongBoToanBoTuDMX275 { res in
            switch res {
            case .success(let kq):
                hoanTat(.success(Array(kq.dsCheckIn.prefix(limit))))
            case .failure(let loi):
                hoanTat(.failure(loi))
            }
        }
    }

    static func giaiMaKeHoachTuBase64(_ b64: String?) -> KeHoachMaTranTuan? {
        guard let str = b64?.trimmingCharacters(in: .whitespacesAndNewlines), !str.isEmpty,
              let data = Data(base64Encoded: str) else { return nil }
        return try? JSONDecoder().decode(KeHoachMaTranTuan.self, from: data)
    }

    static func giaiMaKeHoachTuPayloadJson(_ payloadJson: String) -> KeHoachMaTranTuan? {
        guard let rawData = payloadJson.data(using: .utf8),
              let dict = (try? JSONSerialization.jsonObject(with: rawData)) as? [String: Any] else { return nil }
        if let b64 = dict["keHoachAppBase64"] as? String,
           let kh = giaiMaKeHoachTuBase64(b64) {
            return kh
        }
        return nil
    }

    /// Đóng gói payload đồng bộ DMX275 (bao gồm đầy đủ `cacTuyen` để Web hiển thị đúng số tuyến + `keHoachAppBase64` để xem thử/duyệt chuẩn xác trên App)
    static func taoPayloadKeHoachToRoi(
        keHoach: KeHoachMaTranTuan,
        tamToaDo: CLLocationCoordinate2D
    ) -> [String: Any] {
        let origin = "\(tamToaDo.latitude),\(tamToaDo.longitude)"
        let cacTuyenJSON: [[String: Any]] = keHoach.cacTuyen.map { t in
            var mapsUrl = ""
            if let cuoi = t.cacDiemMucTieu.last {
                let dest = "\(cuoi.viDo),\(cuoi.kinhDo)"
                let wp = Array(t.cacDiemMucTieu.dropLast().prefix(9)).map { "\($0.viDo),\($0.kinhDo)" }.joined(separator: "|")
                var u = "https://www.google.com/maps/dir/?api=1&origin=\(origin)&destination=\(dest)&travelmode=driving"
                if !wp.isEmpty, let enc = wp.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                    u += "&waypoints=\(enc)"
                }
                mapsUrl = u
            }
            let diemArr: [[String: Any]] = t.cacDiemMucTieu.prefix(12).map { d in
                ["ten": d.ten, "loai": d.loaiRaw, "lat": d.viDo, "lng": d.kinhDo]
            }
            let stepsArr: [String] = t.chiDanTungBuoc.prefix(8).map { "\($0.hanhDong): \($0.noiDung)" }
            return [
                "id": t.id,
                "soThuTu": t.soThuTu,
                "ten": t.ten,
                "moTaDiemNong": t.moTaDiemNong,
                "tongQuangDuongMet": Int(round(t.tongQuangDuongMet)),
                "thoiGianXeMayPhut": t.thoiGianXeMayPhut,
                "thoiGianDiBoPhut": t.thoiGianDiBoPhut,
                "cacDiemMucTieu": diemArr,
                "chiDanTomTat": stepsArr,
                "googleMapsUrl": mapsUrl
            ]
        }

        let cacPhanCongJSON: [[String: Any]] = keHoach.cacO.map { o in
            let thuTen = (o.thuIndex >= 0 && o.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[o.thuIndex] : "Thứ"
            return [
                "id": o.id,
                "thuIndex": o.thuIndex,
                "thuTen": thuTen,
                "buoi": o.buoi,
                "tuyenId": o.tuyenId,
                "tenTuyen": o.tenTuyen,
                "moTaTuyen": o.moTaTuyen,
                "danhSachPG": o.danhSachPG,
                "danhSachNV": o.danhSachNV,
                "daPhat": o.daPhat
            ]
        }

        var payload: [String: Any] = [
            "tuan": keHoach.nhanTuan,
            "cacTuyen": cacTuyenJSON,
            "cacPhanCong": cacPhanCongJSON
        ]
        // Đính kèm bản đầy đủ KeHoachMaTranTuan (tọa độ bám đường thực tế + chỉ dẫn) nếu dung lượng gọn < 340KB
        if let appData = try? JSONEncoder().encode(keHoach) {
            let b64 = appData.base64EncodedString()
            if b64.count <= 340_000 {
                payload["keHoachAppBase64"] = b64
            } else {
                // Giảm nhẹ đường bám chi tiết nếu quá nhiều điểm nhưng giữ nguyên toàn bộ điểm mục tiêu & lịch
                var khGon = keHoach
                for i in 0..<khGon.cacTuyen.count {
                    if khGon.cacTuyen[i].toaDoDuongThucTe.count > 120 {
                        let pts = khGon.cacTuyen[i].toaDoDuongThucTe
                        let buoc = max(1, pts.count / 100)
                        var rutGon: [[Double]] = []
                        for j in stride(from: 0, to: pts.count, by: buoc) { rutGon.append(pts[j]) }
                        if let cuoi = pts.last, rutGon.last != cuoi { rutGon.append(cuoi) }
                        khGon.cacTuyen[i].toaDoDuongThucTe = rutGon
                    }
                }
                if let gonData = try? JSONEncoder().encode(khGon) {
                    payload["keHoachAppBase64"] = gonData.base64EncodedString()
                }
            }
        }
        return payload
    }

    /// Đẩy ma trận phân tuyến & lịch phát tờ rơi chính thức lên Cloudflare D1 của DMX275 (chỉ tài khoản được phân quyền Chốt tuyến duy nhất)
    func dongBoLichPhanTuyenLenDMX275(
        keHoach: KeHoachMaTranTuan,
        tamToaDo: CLLocationCoordinate2D,
        hoanTat: ((Result<String, Error>) -> Void)? = nil
    ) {
        let payload = Self.taoPayloadKeHoachToRoi(keHoach: keHoach, tamToaDo: tamToaDo)
        DichVuDongBo.dungChung.dayKeHoachPhatToRoiDMX275(payload: payload) { res in
            DispatchQueue.main.async {
                switch res {
                case .success(let ph):
                    let tg = ph.capNhatLuc ?? ""
                    hoanTat?(.success("Đã phát hành chính thức \(keHoach.cacTuyen.count) tuyến & \(keHoach.cacO.count) buổi lên web DMX275 (\(tg))."))
                case .failure(let loi):
                    hoanTat?(.failure(loi))
                }
            }
        }
    }

    /// Gửi bản nháp chia tuyến lên hệ thống để người giữ quyền Chốt tuyến xem xét và duyệt áp dụng
    func guiBanNhapLichPhanTuyen(
        keHoach: KeHoachMaTranTuan,
        tamToaDo: CLLocationCoordinate2D,
        tieuDe: String,
        ghiChu: String,
        hoanTat: @escaping (Result<String, Error>) -> Void
    ) {
        let payload = Self.taoPayloadKeHoachToRoi(keHoach: keHoach, tamToaDo: tamToaDo)
        DichVuDongBo.dungChung.guiBanNhapToRoi(tieuDe: tieuDe, ghiChu: ghiChu, payload: payload) { res in
            DispatchQueue.main.async {
                switch res {
                case .success(let ph):
                    let nguoiDuyet = ph.nguoiChotTuyen ?? DichVuDongBo.taiKhoanAdminGoc
                    hoanTat(.success("Đã lưu bản nháp (\(keHoach.cacTuyen.count) tuyến • \(keHoach.cacO.count) buổi) và gửi chờ “\(nguoiDuyet)” xem xét & áp dụng."))
                case .failure(let loi):
                    hoanTat(.failure(loi))
                }
            }
        }
    }
}

// MARK: - 3. Bộ Tải Ảnh Minh Chứng Cloudflare R2 Có Cache Bộ Nhớ

final class BoTaiAnhCheckInPWA {
    static let dungChung = BoTaiAnhCheckInPWA()
    private init() {}

    private let cache = NSCache<NSString, UIImage>()

    func taiAnh(cho banGhi: BanGhiCheckInPWA, hoanTat: @escaping (UIImage?) -> Void) {
        let key = banGhi.idDuyNhat as NSString
        if let san = cache.object(forKey: key) {
            DispatchQueue.main.async { hoanTat(san) }
            return
        }
        let urls = banGhi.cacURLAnhDuPhong
        guard !urls.isEmpty else {
            DispatchQueue.main.async { hoanTat(nil) }
            return
        }
        thuTaiLanLuot(urls: urls, index: 0, cacheKey: key, hoanTat: hoanTat)
    }

    private func thuTaiLanLuot(urls: [URL], index: Int, cacheKey: NSString, hoanTat: @escaping (UIImage?) -> Void) {
        guard index < urls.count else {
            DispatchQueue.main.async { hoanTat(nil) }
            return
        }
        var req = URLRequest(url: urls[index], cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 18)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { [weak self] data, _, _ in
            if let data, let img = UIImage(data: data) {
                self?.cache.setObject(img, forKey: cacheKey)
                DispatchQueue.main.async { hoanTat(img) }
                return
            }
            self?.thuTaiLanLuot(urls: urls, index: index + 1, cacheKey: cacheKey, hoanTat: hoanTat)
        }.resume()
    }
}

// MARK: - 4. Ghim Bản Đồ Hiển Thị Luôn Tên Nhân Viên / PG Đã Check-in

final class GhimCheckInPWAAnnotation: NSObject, MKAnnotation {
    let banGhi: BanGhiCheckInPWA
    let ketQuaKiemTra: KetQuaKiemTraViTriCheckIn?
    let coordinate: CLLocationCoordinate2D

    var laSaiViTri: Bool {
        return ketQuaKiemTra?.laSaiViTri == true
    }

    var title: String? {
        if let kq = ketQuaKiemTra, kq.laSaiViTri {
            return "🚨 \(banGhi.tenSachKhongNgoac) • \(kq.nhanGhimNgan)"
        }
        return "✅ \(banGhi.tenSachKhongNgoac) (\(banGhi.nhom))"
    }

    var subtitle: String? {
        if let kq = ketQuaKiemTra, kq.laSaiViTri {
            return "\(kq.tieuDeTrangThai) • \(banGhi.thoiGian)"
        }
        return "\(banGhi.tuyen) • \(banGhi.diaDiem) • \(banGhi.thoiGian)"
    }

    init?(banGhi: BanGhiCheckInPWA, ketQuaKiemTra: KetQuaKiemTraViTriCheckIn? = nil) {
        guard let c = banGhi.toaDoHopLe else { return nil }
        self.banGhi = banGhi
        self.ketQuaKiemTra = ketQuaKiemTra
        self.coordinate = c
    }
}

final class KhungGhimCheckInPWAView: MKAnnotationView {
    static let maTaiSuDung = "KhungGhimCheckInPWAView"

    private let chamTron = UIView()
    private let bieuTuong = UIImageView()
    private let khungNhan = UIView()
    private let nhanTen = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        thietLapGiaoDien()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        thietLapGiaoDien()
    }

    private func thietLapGiaoDien() {
        canShowCallout = false
        displayPriority = .required
        collisionMode = .none

        chamTron.backgroundColor = BangMauBCTD.xanhLaDam
        chamTron.layer.cornerRadius = 13
        chamTron.layer.borderWidth = 2.2
        chamTron.layer.borderColor = UIColor.white.cgColor
        chamTron.layer.shadowColor = UIColor.black.cgColor
        chamTron.layer.shadowOpacity = 0.28
        chamTron.layer.shadowRadius = 4
        chamTron.layer.shadowOffset = CGSize(width: CGFloat(0), height: CGFloat(2))
        addSubview(chamTron)

        let cfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .heavy)
        bieuTuong.image = UIImage(systemName: "checkmark", withConfiguration: cfg)
        bieuTuong.tintColor = .white
        bieuTuong.contentMode = .scaleAspectFit
        chamTron.addSubview(bieuTuong)

        khungNhan.backgroundColor = UIColor.white.withAlphaComponent(0.96)
        khungNhan.layer.cornerRadius = 9
        khungNhan.layer.borderWidth = 1.4
        khungNhan.layer.borderColor = BangMauBCTD.xanhLaDam.cgColor
        khungNhan.layer.shadowColor = UIColor.black.cgColor
        khungNhan.layer.shadowOpacity = 0.22
        khungNhan.layer.shadowRadius = 3
        khungNhan.layer.shadowOffset = CGSize(width: CGFloat(0), height: CGFloat(1.5))
        addSubview(khungNhan)

        nhanTen.font = .systemFont(ofSize: 11, weight: .heavy)
        nhanTen.textColor = BangMauBCTD.xanhDatChu
        nhanTen.textAlignment = .center
        nhanTen.numberOfLines = 1
        khungNhan.addSubview(nhanTen)
    }

    func capNhat(voi ann: GhimCheckInPWAAnnotation, mauTuyen: UIColor?) {
        let cfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .heavy)
        let tenNgan = ann.banGhi.tenSachKhongNgoac

        if let kq = ann.ketQuaKiemTra, kq.laSaiViTri {
            let mauCanhBao: UIColor = kq.laSaiSangTuyenKhac
                ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
                : UIColor(red: 0.92, green: 0.35, blue: 0.05, alpha: 1.0)
            chamTron.backgroundColor = mauCanhBao
            bieuTuong.image = UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: cfg)
            khungNhan.backgroundColor = mauCanhBao
            khungNhan.layer.borderColor = UIColor.white.cgColor
            khungNhan.layer.borderWidth = 1.8
            nhanTen.textColor = .white
            let icon = kq.laSaiSangTuyenKhac ? "🚨" : "⚠️"
            nhanTen.text = "\(icon) \(tenNgan) • \(kq.nhanGhimNgan)"
            zPriority = .max
        } else {
            let mau = mauTuyen ?? BangMauBCTD.xanhLaDam
            chamTron.backgroundColor = mau
            bieuTuong.image = UIImage(systemName: "checkmark", withConfiguration: cfg)
            khungNhan.backgroundColor = UIColor.white.withAlphaComponent(0.96)
            khungNhan.layer.borderColor = mau.cgColor
            khungNhan.layer.borderWidth = 1.4
            nhanTen.textColor = BangMauBCTD.chuChinh
            let tuyenNgan = ann.ketQuaKiemTra?.tuyenDuocPhan.map { "T\($0.soThuTu)" }
                ?? ann.banGhi.soThuTuTuyen.map { "T\($0)" }
                ?? ann.banGhi.nhom
            nhanTen.text = "✅ \(tenNgan) • \(tuyenNgan)"
            zPriority = .defaultUnselected
        }

        let sizeChu = (nhanTen.text ?? "").size(withAttributes: [.font: nhanTen.font as Any])
        let wNhan = min(CGFloat(238), max(CGFloat(78), ceil(sizeChu.width) + CGFloat(14)))
        let hNhan = CGFloat(23)
        let dCham = CGFloat(26)
        let tongW = max(wNhan, dCham)
        let tongH = hNhan + CGFloat(3) + dCham

        bounds = CGRect(x: CGFloat(0), y: CGFloat(0), width: tongW, height: tongH)
        centerOffset = CGPoint(x: CGFloat(0), y: -(tongH / CGFloat(2) - dCham / CGFloat(2)))

        khungNhan.frame = CGRect(x: (tongW - wNhan) / CGFloat(2), y: CGFloat(0), width: wNhan, height: hNhan)
        nhanTen.frame = khungNhan.bounds.insetBy(dx: CGFloat(5), dy: CGFloat(1))

        chamTron.frame = CGRect(x: (tongW - dCham) / CGFloat(2), y: hNhan + CGFloat(3), width: dCham, height: dCham)
        bieuTuong.frame = CGRect(x: CGFloat(5), y: CGFloat(5), width: dCham - CGFloat(10), height: dCham - CGFloat(10))
    }
}

// MARK: - 5. Popup Xem Ảnh & Vị Trí Chi Tiết Của 1 Lượt Check-in PWA

final class HopChiTietCheckInPWAViewController: UIViewController {
    private let banGhi: BanGhiCheckInPWA
    private let ketQuaKiemTra: KetQuaKiemTraViTriCheckIn?
    private let khiXemTrenBanDo: ((BanGhiCheckInPWA) -> Void)?

    private let anhView = UIImageView()
    private let vongQuay = UIActivityIndicatorView(style: .medium)
    private let nhanTrangThaiAnh = UILabel()

    init(
        banGhi: BanGhiCheckInPWA,
        ketQuaKiemTra: KetQuaKiemTraViTriCheckIn? = nil,
        khiXemTrenBanDo: ((BanGhiCheckInPWA) -> Void)? = nil
    ) {
        self.banGhi = banGhi
        self.ketQuaKiemTra = ketQuaKiemTra
        self.khiXemTrenBanDo = khiXemTrenBanDo
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = "📸 Chi tiết Check-in"
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
        dungGiaoDien()
        taiAnhMinhChung()
    }

    private func dungGiaoDien() {
        let cuon = UIScrollView()
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(stack)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -28)
        ])

        // Khung ảnh minh chứng
        let khungAnh = UIView()
        khungAnh.backgroundColor = BangMauBCTD.nenThePhu
        khungAnh.layer.cornerRadius = 14
        khungAnh.layer.borderWidth = 1
        khungAnh.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungAnh.clipsToBounds = true
        khungAnh.heightAnchor.constraint(equalToConstant: 300).isActive = true

        anhView.contentMode = .scaleAspectFit
        anhView.backgroundColor = UIColor.black.withAlphaComponent(0.06)
        anhView.translatesAutoresizingMaskIntoConstraints = false
        khungAnh.addSubview(anhView)

        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        khungAnh.addSubview(vongQuay)

        nhanTrangThaiAnh.text = "Đang tải ảnh minh chứng từ Cloudflare R2..."
        nhanTrangThaiAnh.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTrangThaiAnh.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiAnh.textAlignment = .center
        nhanTrangThaiAnh.numberOfLines = 0
        nhanTrangThaiAnh.lineBreakMode = .byWordWrapping
        nhanTrangThaiAnh.adjustsFontSizeToFitWidth = false
        nhanTrangThaiAnh.translatesAutoresizingMaskIntoConstraints = false
        khungAnh.addSubview(nhanTrangThaiAnh)

        NSLayoutConstraint.activate([
            anhView.topAnchor.constraint(equalTo: khungAnh.topAnchor),
            anhView.leadingAnchor.constraint(equalTo: khungAnh.leadingAnchor),
            anhView.trailingAnchor.constraint(equalTo: khungAnh.trailingAnchor),
            anhView.bottomAnchor.constraint(equalTo: khungAnh.bottomAnchor),

            vongQuay.centerXAnchor.constraint(equalTo: khungAnh.centerXAnchor),
            vongQuay.centerYAnchor.constraint(equalTo: khungAnh.centerYAnchor, constant: -14),

            nhanTrangThaiAnh.topAnchor.constraint(equalTo: vongQuay.bottomAnchor, constant: 8),
            nhanTrangThaiAnh.leadingAnchor.constraint(equalTo: khungAnh.leadingAnchor, constant: 16),
            nhanTrangThaiAnh.trailingAnchor.constraint(equalTo: khungAnh.trailingAnchor, constant: -16)
        ])
        stack.addArrangedSubview(khungAnh)

        // Thẻ đối chiếu GPS đúng/sai tuyến
        if let kq = ketQuaKiemTra, kq.trangThai != .chuaCoDuLieu {
            let theKiemTra = UIView()
            theKiemTra.layer.cornerRadius = 12
            theKiemTra.layer.borderWidth = kq.laSaiViTri ? 1.6 : 1.2
            switch kq.trangThai {
            case .dungDiem:
                theKiemTra.backgroundColor = BangMauBCTD.xanhDatNenDong
                theKiemTra.layer.borderColor = BangMauBCTD.xanhDatVach.cgColor
            case .saiTuyenSangTuyenKhac:
                theKiemTra.backgroundColor = BangMauBCTD.doYeuNenDong
                theKiemTra.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
            case .lechNgoaiTuyen, .chonNhamTuyen:
                theKiemTra.backgroundColor = BangMauBCTD.vangKhaNenDong
                theKiemTra.layer.borderColor = BangMauBCTD.vangKhaVach.cgColor
            case .chuaCoDuLieu:
                theKiemTra.backgroundColor = BangMauBCTD.nenHeaderPhu
                theKiemTra.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            }

            let lbTT = UILabel()
            lbTT.text = kq.tieuDeTrangThai
            lbTT.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbTT.textColor = (kq.trangThai == .dungDiem)
                ? BangMauBCTD.xanhDatChu
                : (kq.laSaiSangTuyenKhac ? BangMauBCTD.doYeuChu : BangMauBCTD.vangKhaChu)
            lbTT.numberOfLines = 0
            lbTT.lineBreakMode = .byWordWrapping
            lbTT.adjustsFontSizeToFitWidth = false

            let lbMoTaKT = UILabel()
            lbMoTaKT.text = kq.moTaChiTiet
            lbMoTaKT.font = .systemFont(ofSize: 12.5, weight: .semibold)
            lbMoTaKT.textColor = BangMauBCTD.chuChinh
            lbMoTaKT.numberOfLines = 0
            lbMoTaKT.lineBreakMode = .byWordWrapping
            lbMoTaKT.adjustsFontSizeToFitWidth = false

            let stKT = UIStackView(arrangedSubviews: [lbTT, lbMoTaKT])
            stKT.axis = .vertical
            stKT.spacing = 5
            stKT.translatesAutoresizingMaskIntoConstraints = false
            theKiemTra.addSubview(stKT)
            NSLayoutConstraint.activate([
                stKT.topAnchor.constraint(equalTo: theKiemTra.topAnchor, constant: 11),
                stKT.leadingAnchor.constraint(equalTo: theKiemTra.leadingAnchor, constant: 12),
                stKT.trailingAnchor.constraint(equalTo: theKiemTra.trailingAnchor, constant: -12),
                stKT.bottomAnchor.constraint(equalTo: theKiemTra.bottomAnchor, constant: -11)
            ])
            stack.addArrangedSubview(theKiemTra)
        }

        // Thẻ thông tin nhân sự & vị trí
        let theInfo = UIView()
        theInfo.backgroundColor = BangMauBCTD.nenThe
        theInfo.layer.cornerRadius = 12
        theInfo.layer.borderWidth = 1
        theInfo.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let bieuTuongTen = (ketQuaKiemTra?.laSaiViTri == true) ? "🚨" : "✅"
        let lbTen = UILabel()
        lbTen.text = "\(bieuTuongTen) \(banGhi.hoTen) (\(banGhi.nhom)\(banGhi.boPhan.isEmpty ? "" : " • \(banGhi.boPhan)"))"
        lbTen.font = .systemFont(ofSize: 15, weight: .heavy)
        lbTen.textColor = (ketQuaKiemTra?.laSaiViTri == true) ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhChuDaoDam
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        lbTen.adjustsFontSizeToFitWidth = false

        var dong: [String] = [
            "🕒 Thời gian: \(banGhi.thoiGian)",
            "🛣️ Tuyến: \(banGhi.tuyen)",
            "📍 Địa điểm: \(banGhi.diaDiem)",
            "🛰️ Tọa độ GPS: \(banGhi.toaDo)"
        ]
        if !banGhi.ghiChu.isEmpty {
            dong.append("💬 Ghi chú: \(banGhi.ghiChu)")
        }
        let lbChiTiet = UILabel()
        lbChiTiet.text = dong.joined(separator: "\n")
        lbChiTiet.font = .systemFont(ofSize: 13, weight: .medium)
        lbChiTiet.textColor = BangMauBCTD.chuChinh
        lbChiTiet.numberOfLines = 0
        lbChiTiet.lineBreakMode = .byWordWrapping
        lbChiTiet.adjustsFontSizeToFitWidth = false

        let stInfo = UIStackView(arrangedSubviews: [lbTen, lbChiTiet])
        stInfo.axis = .vertical
        stInfo.spacing = 7
        stInfo.translatesAutoresizingMaskIntoConstraints = false
        theInfo.addSubview(stInfo)
        NSLayoutConstraint.activate([
            stInfo.topAnchor.constraint(equalTo: theInfo.topAnchor, constant: 12),
            stInfo.leadingAnchor.constraint(equalTo: theInfo.leadingAnchor, constant: 12),
            stInfo.trailingAnchor.constraint(equalTo: theInfo.trailingAnchor, constant: -12),
            stInfo.bottomAnchor.constraint(equalTo: theInfo.bottomAnchor, constant: -12)
        ])
        stack.addArrangedSubview(theInfo)

        // Các nút hành động
        if khiXemTrenBanDo != nil && banGhi.toaDoHopLe != nil {
            let nutBanDo = UIButton(type: .system)
            nutBanDo.setTitle("📍 Xem vị trí check-in trên bản đồ app", for: .normal)
            nutBanDo.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
            nutBanDo.setTitleColor(.white, for: .normal)
            nutBanDo.backgroundColor = BangMauBCTD.xanhLaDam
            nutBanDo.layer.cornerRadius = 11
            nutBanDo.contentEdgeInsets = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
            nutBanDo.addTarget(self, action: #selector(bamXemTrenBanDo), for: .touchUpInside)
            stack.addArrangedSubview(nutBanDo)
        }

        let hangLink = UIStackView()
        hangLink.axis = .horizontal
        hangLink.spacing = 8
        hangLink.distribution = .fillEqually

        let nutMaps = UIButton(type: .system)
        nutMaps.setTitle("🗺️ Mở Google Maps", for: .normal)
        nutMaps.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutMaps.setTitleColor(.white, for: .normal)
        nutMaps.backgroundColor = BangMauBCTD.xanhChuDao
        nutMaps.layer.cornerRadius = 10
        nutMaps.contentEdgeInsets = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        nutMaps.addTarget(self, action: #selector(bamMoGoogleMaps), for: .touchUpInside)

        let nutAnhGoc = UIButton(type: .system)
        nutAnhGoc.setTitle("🖼️ Mở ảnh gốc", for: .normal)
        nutAnhGoc.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutAnhGoc.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutAnhGoc.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutAnhGoc.layer.cornerRadius = 10
        nutAnhGoc.layer.borderWidth = 1
        nutAnhGoc.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutAnhGoc.contentEdgeInsets = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        nutAnhGoc.addTarget(self, action: #selector(bamMoDrive), for: .touchUpInside)

        hangLink.addArrangedSubview(nutMaps)
        hangLink.addArrangedSubview(nutAnhGoc)
        stack.addArrangedSubview(hangLink)
    }

    private func taiAnhMinhChung() {
        vongQuay.startAnimating()
        BoTaiAnhCheckInPWA.dungChung.taiAnh(cho: banGhi) { [weak self] img in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            if let img {
                self.anhView.image = img
                self.nhanTrangThaiAnh.isHidden = true
            } else {
                self.nhanTrangThaiAnh.text = "Không tải trực tiếp được ảnh thu nhỏ. Hãy bấm “🖼️ Mở ảnh gốc” bên dưới."
                self.nhanTrangThaiAnh.isHidden = false
            }
        }
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamXemTrenBanDo() {
        let cb = khiXemTrenBanDo
        let bg = banGhi
        dismiss(animated: true) {
            cb?(bg)
        }
    }

    @objc private func bamMoGoogleMaps() {
        if let url = URL(string: banGhi.linkMaps), !banGhi.linkMaps.isEmpty {
            UIApplication.shared.open(url)
        } else if let c = banGhi.toaDoHopLe, let url = URL(string: "https://www.google.com/maps?q=\(c.latitude),\(c.longitude)") {
            UIApplication.shared.open(url)
        }
    }

    @objc private func bamMoDrive() {
        let str = !banGhi.linkDrive.isEmpty ? banGhi.linkDrive : banGhi.linkAnh
        if let url = URL(string: str) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - 6. Bảng Quản Lý Kiểm Soát Hoàn Thành / Chưa Hoàn Thành & Ảnh Check-in PWA

final class HopQuanLyCheckInPWAViewController: UIViewController {
    private var keHoach: KeHoachMaTranTuan?
    private var dsCheckIn: [BanGhiCheckInPWA]
    private let nguongKiemSoatMet: Double
    private let khiCapNhatCheckIn: ([BanGhiCheckInPWA]) -> Void
    private let khiXemTrenBanDo: (BanGhiCheckInPWA) -> Void

    private let khungTomTat = UIView()
    private let nhanTomTat = UILabel()
    private let chonTab = UISegmentedControl(items: ["Tất cả", "✅ Đúng", "🚨 Sai điểm", "⏳ Chưa", "📸 PWA"])
    private let cuon = UIScrollView()
    private let ngan = UIStackView()
    private let vongQuay = UIActivityIndicatorView(style: .medium)

    init(
        keHoach: KeHoachMaTranTuan?,
        dsCheckIn: [BanGhiCheckInPWA],
        nguongKiemSoatMet: Double = BoKiemTraViTriPhatToRoi.nguongMacDinhMet,
        khiCapNhatCheckIn: @escaping ([BanGhiCheckInPWA]) -> Void,
        khiXemTrenBanDo: @escaping (BanGhiCheckInPWA) -> Void
    ) {
        self.keHoach = keHoach
        self.dsCheckIn = dsCheckIn
        self.nguongKiemSoatMet = nguongKiemSoatMet
        self.khiCapNhatCheckIn = khiCapNhatCheckIn
        self.khiXemTrenBanDo = khiXemTrenBanDo
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = "🛡️ Quản lý Check-in PWA"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "🔄 Đồng bộ", style: .plain, target: self, action: #selector(bamDongBo))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
        dungGiaoDien()
        capNhatDanhSach()
        bamDongBo()
    }

    private func dungGiaoDien() {
        nhanTomTat.font = .systemFont(ofSize: 12.5, weight: .bold)
        nhanTomTat.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTomTat.backgroundColor = .clear
        nhanTomTat.numberOfLines = 0
        nhanTomTat.lineBreakMode = .byWordWrapping
        nhanTomTat.adjustsFontSizeToFitWidth = false
        nhanTomTat.translatesAutoresizingMaskIntoConstraints = false

        khungTomTat.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungTomTat.layer.cornerRadius = 10
        khungTomTat.layer.borderWidth = 1.2
        khungTomTat.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        khungTomTat.translatesAutoresizingMaskIntoConstraints = false
        khungTomTat.addSubview(nhanTomTat)
        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.hidesWhenStopped = true
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        khungTomTat.addSubview(vongQuay)
        view.addSubview(khungTomTat)

        chonTab.selectedSegmentIndex = (keHoach == nil) ? 4 : 0
        chonTab.apportionsSegmentWidthsByContent = true
        chonTab.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11, weight: .bold)], for: .normal)
        chonTab.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11, weight: .heavy)], for: .selected)
        chonTab.addTarget(self, action: #selector(doiTab), for: .valueChanged)
        chonTab.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(chonTab)

        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        ngan.axis = .vertical
        ngan.spacing = 9
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            khungTomTat.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            khungTomTat.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungTomTat.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            nhanTomTat.topAnchor.constraint(equalTo: khungTomTat.topAnchor, constant: 9),
            nhanTomTat.leadingAnchor.constraint(equalTo: khungTomTat.leadingAnchor, constant: 10),
            nhanTomTat.trailingAnchor.constraint(equalTo: vongQuay.leadingAnchor, constant: -6),
            nhanTomTat.bottomAnchor.constraint(equalTo: khungTomTat.bottomAnchor, constant: -9),

            vongQuay.centerYAnchor.constraint(equalTo: khungTomTat.centerYAnchor),
            vongQuay.trailingAnchor.constraint(equalTo: khungTomTat.trailingAnchor, constant: -10),

            chonTab.topAnchor.constraint(equalTo: khungTomTat.bottomAnchor, constant: 10),
            chonTab.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            chonTab.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            cuon.topAnchor.constraint(equalTo: chonTab.bottomAnchor, constant: 10),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 2),
            ngan.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            ngan.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func doiTab() {
        capNhatDanhSach()
    }

    @objc private func bamDongBo() {
        vongQuay.startAnimating()
        BoDongBoCheckInPWA.dungChung.taiDanhSachCheckIn { [weak self] res in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch res {
            case .success(let ds):
                self.dsCheckIn = ds
                self.khiCapNhatCheckIn(ds)
                self.capNhatDanhSach()
            case .failure(let loi):
                self.nhanTomTat.text = "⚠️ Lỗi đồng bộ DMX275: \(loi.localizedDescription)"
            }
        }
    }

    private func capNhatDanhSach() {
        ngan.arrangedSubviews.forEach {
            ngan.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let cacO = keHoach?.cacO ?? []
        let ketQuaTheoBuoi: [(o: OMaTranPhatToRoi, ds: [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)])] = cacO.map { o in
            let ds = BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(
                o: o,
                keHoach: keHoach,
                trong: dsCheckIn,
                nguongMet: nguongKiemSoatMet
            )
            return (o, ds)
        }

        let dsSaiToanBo = BoKiemTraViTriPhatToRoi.locCacCheckInSaiDiem(
            trong: dsCheckIn,
            keHoach: keHoach,
            nguongMet: nguongKiemSoatMet
        )
        let soSai = dsSaiToanBo.count
        let soHoanThanhDung = ketQuaTheoBuoi.filter { item in
            let coDung = item.ds.contains { !$0.ketQua.laSaiViTri }
            return item.o.daPhat || coDung
        }.count
        let soChua = max(0, cacO.count - soHoanThanhDung)
        let tgCuoi = KhoCheckInPWADongBo.dungChung.lanDongBoCuoi

        chonTab.setTitle(soSai > 0 ? "🚨 Sai (\(soSai))" : "🚨 Sai điểm", forSegmentAt: 2)

        if soSai > 0 {
            nhanTomTat.text = "✅ Đúng tuyến: \(soHoanThanhDung)/\(cacO.count) buổi • ⏳ Chưa xong: \(soChua)\n🚨 Phát hiện \(soSai) lượt sai tuyến/lệch điểm • 📸 Tổng PWA: \(dsCheckIn.count)\(tgCuoi.isEmpty ? "" : " • \(tgCuoi)")"
            nhanTomTat.textColor = BangMauBCTD.doYeuChu
            khungTomTat.backgroundColor = BangMauBCTD.doYeuNenDong
            khungTomTat.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
        } else {
            nhanTomTat.text = "✅ Hoàn thành: \(soHoanThanhDung)/\(cacO.count) buổi • ⏳ Chưa hoàn thành: \(soChua) buổi\n🟢 0 lượt sai điểm • 📸 Ảnh PWA (R2): \(dsCheckIn.count)\(tgCuoi.isEmpty ? "" : " • \(tgCuoi)")"
            nhanTomTat.textColor = BangMauBCTD.xanhChuDaoDam
            khungTomTat.backgroundColor = BangMauBCTD.nenHeaderPhu
            khungTomTat.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        }

        // Tab 2: Danh sách toàn bộ lượt check-in phát sai tuyến / lệch điểm
        if chonTab.selectedSegmentIndex == 2 {
            if dsSaiToanBo.isEmpty {
                ngan.addArrangedSubview(taoNhanTrong("🟢 Tuyệt vời! Không có lượt check-in nào bị phát sai tuyến hoặc lệch điểm (ngưỡng \(Int(nguongKiemSoatMet))m)."))
                return
            }
            for item in dsSaiToanBo {
                ngan.addArrangedSubview(taoTheCheckInPWA(item.banGhi, ketQua: item.ketQua))
            }
            return
        }

        // Tab 4: Tất cả ảnh PWA kèm phân tích GPS
        if chonTab.selectedSegmentIndex == 4 {
            if dsCheckIn.isEmpty {
                ngan.addArrangedSubview(taoNhanTrong("Chưa có lượt check-in nào từ cổng DMX275."))
                return
            }
            for bc in dsCheckIn {
                let kq = BoKiemTraViTriPhatToRoi.phanTich(banGhi: bc, trong: keHoach, nguongMet: nguongKiemSoatMet)
                ngan.addArrangedSubview(taoTheCheckInPWA(bc, ketQua: kq))
            }
            return
        }

        if cacO.isEmpty {
            ngan.addArrangedSubview(taoNhanTrong("Chưa có Ma trận tuần. Bấm sang mục “📸 PWA” để xem các ảnh nhân viên đã nộp."))
            return
        }

        var daThem = 0
        for item in ketQuaTheoBuoi {
            let coDung = item.ds.contains { !$0.ketQua.laSaiViTri }
            let coSai = item.ds.contains { $0.ketQua.laSaiViTri }
            let hoanThanh = item.o.daPhat || coDung
            if chonTab.selectedSegmentIndex == 1 && !hoanThanh { continue }
            if chonTab.selectedSegmentIndex == 3 && hoanThanh { continue }
            daThem += 1
            ngan.addArrangedSubview(taoTheTrangThaiBuoi(o: item.o, checkIns: item.ds, hoanThanh: hoanThanh, coSaiDiem: coSai))
        }

        if daThem == 0 {
            ngan.addArrangedSubview(taoNhanTrong("Không có buổi nào thuộc bộ lọc này."))
        }
    }

    private func taoNhanTrong(_ text: String) -> UILabel {
        let lb = UILabel()
        lb.text = text
        lb.font = .systemFont(ofSize: 13, weight: .medium)
        lb.textColor = BangMauBCTD.chuMo
        lb.textAlignment = .center
        lb.numberOfLines = 0
        lb.lineBreakMode = .byWordWrapping
        lb.adjustsFontSizeToFitWidth = false
        return lb
    }

    private func taoTheTrangThaiBuoi(
        o: OMaTranPhatToRoi,
        checkIns: [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)],
        hoanThanh: Bool,
        coSaiDiem: Bool
    ) -> UIView {
        let the = UIView()
        if coSaiDiem {
            the.backgroundColor = BangMauBCTD.doYeuNenDong
            the.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
            the.layer.borderWidth = 1.5
        } else {
            the.backgroundColor = hoanThanh ? BangMauBCTD.xanhDatNenDong : BangMauBCTD.nenThe
            the.layer.borderColor = (hoanThanh ? BangMauBCTD.xanhLaDam.withAlphaComponent(0.5) : BangMauBCTD.vienThe).cgColor
            the.layer.borderWidth = 1.1
        }
        the.layer.cornerRadius = 11

        let thu = (o.thuIndex >= 0 && o.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[o.thuIndex] : "Thứ"
        let bieuTuong = coSaiDiem ? "🚨" : (hoanThanh ? "✅" : "⏳")
        let lbTieuDe = UILabel()
        lbTieuDe.text = "\(bieuTuong) \(thu) • \(o.buoi) — \(o.tenTuyen)\(coSaiDiem ? " (CÓ SAI ĐIỂM)" : "")"
        lbTieuDe.font = .systemFont(ofSize: 13, weight: .heavy)
        lbTieuDe.textColor = coSaiDiem ? BangMauBCTD.doYeuChu : (hoanThanh ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu)
        lbTieuDe.numberOfLines = 0
        lbTieuDe.lineBreakMode = .byWordWrapping
        lbTieuDe.adjustsFontSizeToFitWidth = false

        var nsList: [String] = []
        if !o.danhSachPG.isEmpty { nsList.append("PG: \(o.danhSachPG.joined(separator: ", "))") }
        if !o.danhSachNV.isEmpty { nsList.append("NV: \(o.danhSachNV.joined(separator: ", "))") }
        let lbNS = UILabel()
        lbNS.text = nsList.isEmpty ? "Chưa phân nhân sự" : nsList.joined(separator: "\n")
        lbNS.font = .systemFont(ofSize: 12, weight: .semibold)
        lbNS.textColor = BangMauBCTD.chuChinh
        lbNS.numberOfLines = 0
        lbNS.lineBreakMode = .byWordWrapping
        lbNS.adjustsFontSizeToFitWidth = false

        var views: [UIView] = [lbTieuDe, lbNS]
        if checkIns.isEmpty {
            let lbTT = UILabel()
            lbTT.text = hoanThanh ? "Đã đánh dấu hoàn thành thủ công (chưa có ảnh từ PWA)." : "Chưa có nhân viên/PG nào check-in trên PWA."
            lbTT.font = .systemFont(ofSize: 11.5, weight: .medium)
            lbTT.textColor = BangMauBCTD.chuPhu
            lbTT.numberOfLines = 0
            lbTT.lineBreakMode = .byWordWrapping
            lbTT.adjustsFontSizeToFitWidth = false
            views.append(lbTT)
        } else {
            for item in checkIns {
                views.append(taoTheCheckInPWA(item.banGhi, ketQua: item.ketQua))
            }
        }

        let st = UIStackView(arrangedSubviews: views)
        st.axis = .vertical
        st.spacing = 6
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 10),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 10),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])
        return the
    }

    private func taoTheCheckInPWA(_ bc: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn? = nil) -> UIView {
        let kq = ketQua ?? BoKiemTraViTriPhatToRoi.phanTich(banGhi: bc, trong: keHoach, nguongMet: nguongKiemSoatMet)
        let laSai = kq.laSaiViTri

        let the = UIControl()
        the.backgroundColor = laSai ? BangMauBCTD.doYeuNenDong : BangMauBCTD.nenThe
        the.layer.cornerRadius = 10
        the.layer.borderWidth = laSai ? 1.5 : 1
        the.layer.borderColor = (laSai ? BangMauBCTD.doYeuVach : BangMauBCTD.vienXanhNhat).cgColor

        let thumb = UIImageView()
        thumb.backgroundColor = BangMauBCTD.nenThePhu
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 8
        thumb.translatesAutoresizingMaskIntoConstraints = false
        thumb.widthAnchor.constraint(equalToConstant: 66).isActive = true
        thumb.heightAnchor.constraint(equalToConstant: 66).isActive = true
        BoTaiAnhCheckInPWA.dungChung.taiAnh(cho: bc) { img in
            thumb.image = img ?? UIImage(systemName: "photo")
        }

        let lbTen = UILabel()
        lbTen.text = "\(laSai ? "🚨" : "✅") \(bc.hoTen) (\(bc.nhom)) • \(bc.tuyen)"
        lbTen.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbTen.textColor = laSai ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhChuDaoDam
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        lbTen.adjustsFontSizeToFitWidth = false

        var cotViews: [UIView] = [lbTen]

        if kq.trangThai != .chuaCoDuLieu {
            let lbKiemTra = UILabel()
            lbKiemTra.text = kq.tieuDeTrangThai
            lbKiemTra.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbKiemTra.textColor = (kq.trangThai == .dungDiem)
                ? BangMauBCTD.xanhDatChu
                : (kq.laSaiSangTuyenKhac ? BangMauBCTD.doYeuChu : BangMauBCTD.vangKhaChu)
            lbKiemTra.numberOfLines = 0
            lbKiemTra.lineBreakMode = .byWordWrapping
            lbKiemTra.adjustsFontSizeToFitWidth = false
            cotViews.append(lbKiemTra)
        }

        let lbChiTiet = UILabel()
        lbChiTiet.text = "🕒 \(bc.thoiGian)\n📍 \(bc.diaDiem)\(bc.ghiChu.isEmpty ? "" : "\n💬 \(bc.ghiChu)")"
        lbChiTiet.font = .systemFont(ofSize: 11.5, weight: .medium)
        lbChiTiet.textColor = BangMauBCTD.chuPhu
        lbChiTiet.numberOfLines = 0
        lbChiTiet.lineBreakMode = .byWordWrapping
        lbChiTiet.adjustsFontSizeToFitWidth = false
        cotViews.append(lbChiTiet)

        let nutXemAnh = UIButton(type: .system)
        nutXemAnh.setTitle("🖼️ Xem ảnh & vị trí", for: .normal)
        nutXemAnh.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutXemAnh.setTitleColor(.white, for: .normal)
        nutXemAnh.backgroundColor = laSai ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.xanhChuDao
        nutXemAnh.layer.cornerRadius = 7
        nutXemAnh.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutXemAnh.addAction(UIAction { [weak self] _ in
            self?.moChiTiet(bc, ketQua: kq)
        }, for: .touchUpInside)

        let nutBanDo = UIButton(type: .system)
        nutBanDo.setTitle("📍 Bản đồ", for: .normal)
        nutBanDo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutBanDo.setTitleColor(laSai ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhDatChu, for: .normal)
        nutBanDo.backgroundColor = laSai ? BangMauBCTD.doYeuPill : BangMauBCTD.xanhDatPill
        nutBanDo.layer.cornerRadius = 7
        nutBanDo.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutBanDo.isEnabled = (bc.toaDoHopLe != nil)
        nutBanDo.alpha = (bc.toaDoHopLe != nil) ? 1.0 : 0.45
        nutBanDo.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let cb = self.khiXemTrenBanDo
            self.dismiss(animated: true) { cb(bc) }
        }, for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutXemAnh, nutBanDo])
        hangNut.axis = .horizontal
        hangNut.spacing = 6
        cotViews.append(hangNut)

        let cotChu = UIStackView(arrangedSubviews: cotViews)
        cotChu.axis = .vertical
        cotChu.spacing = 4

        let hang = UIStackView(arrangedSubviews: [thumb, cotChu])
        hang.axis = .horizontal
        hang.spacing = 9
        hang.alignment = .top
        hang.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: the.topAnchor, constant: 8),
            hang.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 8),
            hang.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -8),
            hang.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -8)
        ])

        the.addAction(UIAction { [weak self] _ in
            self?.moChiTiet(bc, ketQua: kq)
        }, for: .touchUpInside)

        return the
    }

    private func moChiTiet(_ bc: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn? = nil) {
        let kq = ketQua ?? BoKiemTraViTriPhatToRoi.phanTich(banGhi: bc, trong: keHoach, nguongMet: nguongKiemSoatMet)
        let vc = HopChiTietCheckInPWAViewController(banGhi: bc, ketQuaKiemTra: kq) { [weak self] bg in
            guard let self else { return }
            let cb = self.khiXemTrenBanDo
            self.dismiss(animated: true) { cb(bg) }
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }
}

// MARK: - 7. Hộp Quản Lý & Duyệt Bản Nháp Phân Tuyến Phát Tờ Rơi (1 Người Duy Nhất Chốt Tuyến)

final class HopBanNhapTuyenToRoiViewController: UIViewController {
    private var dsBanNhap: [DichVuDongBo.BanNhapTuyenToRoiDMX] = []
    private var duocChotTuyen: Bool = DichVuDongBo.dungChung.choChotTuyenToRoi
    private var nguoiChotTuyen: String = DichVuDongBo.taiKhoanAdminGoc

    private let khiXemThuBanNhap: (DichVuDongBo.BanNhapTuyenToRoiDMX, KeHoachMaTranTuan) -> Void
    private let khiDuyetThanhCong: (DichVuDongBo.BanNhapTuyenToRoiDMX, KeHoachMaTranTuan?) -> Void

    private let nhanTomTat = UILabel()
    private let vongQuay = UIActivityIndicatorView(style: .medium)
    private let cuon = UIScrollView()
    private let ngan = UIStackView()

    init(
        khiXemThuBanNhap: @escaping (DichVuDongBo.BanNhapTuyenToRoiDMX, KeHoachMaTranTuan) -> Void,
        khiDuyetThanhCong: @escaping (DichVuDongBo.BanNhapTuyenToRoiDMX, KeHoachMaTranTuan?) -> Void
    ) {
        self.khiXemThuBanNhap = khiXemThuBanNhap
        self.khiDuyetThanhCong = khiDuyetThanhCong
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = duocChotTuyen ? "📥 Bản nháp chờ duyệt" : "📋 Bản nháp đã gửi"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "🔄 Tải lại", style: .plain, target: self, action: #selector(taiDanhSach))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
        dungGiaoDien()
        taiDanhSach()
    }

    private func dungGiaoDien() {
        let khungDau = UIView()
        khungDau.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungDau.layer.cornerRadius = 11
        khungDau.layer.borderWidth = 1
        khungDau.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        khungDau.translatesAutoresizingMaskIntoConstraints = false

        nhanTomTat.font = .systemFont(ofSize: 12.5, weight: .bold)
        nhanTomTat.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTomTat.numberOfLines = 0
        nhanTomTat.lineBreakMode = .byWordWrapping
        nhanTomTat.text = "Đang tải danh sách bản nháp..."
        nhanTomTat.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(nhanTomTat)

        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.hidesWhenStopped = true
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(vongQuay)
        view.addSubview(khungDau)

        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        ngan.axis = .vertical
        ngan.spacing = 10
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            khungDau.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            khungDau.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungDau.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            nhanTomTat.topAnchor.constraint(equalTo: khungDau.topAnchor, constant: 10),
            nhanTomTat.leadingAnchor.constraint(equalTo: khungDau.leadingAnchor, constant: 11),
            nhanTomTat.trailingAnchor.constraint(equalTo: vongQuay.leadingAnchor, constant: -6),
            nhanTomTat.bottomAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: -10),

            vongQuay.centerYAnchor.constraint(equalTo: khungDau.centerYAnchor),
            vongQuay.trailingAnchor.constraint(equalTo: khungDau.trailingAnchor, constant: -10),

            cuon.topAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: 10),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 2),
            ngan.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            ngan.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func taiDanhSach() {
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.taiDanhSachBanNhapToRoi { [weak self] res in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch res {
            case .success(let ph):
                self.dsBanNhap = ph.drafts
                if let q = ph.choChotTuyenToRoi {
                    self.duocChotTuyen = q
                    DichVuDongBo.dungChung.capNhatQuyenChotTuyenTuServer(q)
                }
                if let ten = ph.nguoiChotTuyen, !ten.isEmpty {
                    self.nguoiChotTuyen = ten
                }
                self.title = self.duocChotTuyen ? "📥 Bản nháp chờ duyệt" : "📋 Bản nháp đã gửi"
                self.capNhatDanhSach()
            case .failure(let loi):
                self.nhanTomTat.text = "⚠️ Không tải được bản nháp: \(loi.localizedDescription)"
            }
        }
    }

    private func capNhatDanhSach() {
        ngan.arrangedSubviews.forEach {
            ngan.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let soCho = dsBanNhap.filter { $0.trangThai == "pending" }.count
        if duocChotTuyen {
            nhanTomTat.text = "👑 Bạn giữ quyền Chốt tuyến duy nhất.\n📥 Có \(soCho) bản nháp chờ duyệt (tổng \(dsBanNhap.count) bản đã lưu)."
        } else {
            nhanTomTat.text = "📝 Bạn đang ở chế độ tạo Bản nháp (Người chốt chính thức: \(nguoiChotTuyen)).\nĐã gửi \(dsBanNhap.count) bản nháp (\(soCho) đang chờ duyệt)."
        }

        if dsBanNhap.isEmpty {
            let lb = UILabel()
            lb.text = duocChotTuyen
                ? "Chưa có bản nháp phân tuyến nào được gửi lên."
                : "Bạn chưa gửi bản nháp nào. Hãy chia tuyến xong rồi bấm “📝 Gửi bản nháp”."
            lb.font = .systemFont(ofSize: 13, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            ngan.addArrangedSubview(lb)
            return
        }

        for item in dsBanNhap {
            ngan.addArrangedSubview(taoTheBanNhap(item))
        }
    }

    private func taoTheBanNhap(_ item: DichVuDongBo.BanNhapTuyenToRoiDMX) -> UIView {
        let daDuyet = (item.trangThai == "approved")
        let the = UIView()
        the.backgroundColor = daDuyet ? BangMauBCTD.xanhDatNenDong : BangMauBCTD.nenThe
        the.layer.cornerRadius = 12
        the.layer.borderWidth = 1.2
        the.layer.borderColor = (daDuyet ? BangMauBCTD.xanhDatVach.withAlphaComponent(0.55) : BangMauBCTD.vangChuDao).cgColor

        let lbTieuDe = UILabel()
        lbTieuDe.text = "\(daDuyet ? "✅" : "⏳") \(item.tieuDe)"
        lbTieuDe.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbTieuDe.textColor = daDuyet ? BangMauBCTD.xanhDatChu : BangMauBCTD.chuTieuDe
        lbTieuDe.numberOfLines = 0

        let trangThaiStr = daDuyet
            ? "Đã duyệt & áp dụng bởi \(item.duyetBoi.isEmpty ? nguoiChotTuyen : item.duyetBoi)"
            : "Đang chờ \(nguoiChotTuyen) xem xét"
        var dongInfo = [
            "👤 Người gửi: \(item.nguoiGuiTen)  •  🕒 \(item.ngayTao)",
            "🛣️ \(item.soTuyen) tuyến  •  📅 \(item.soBuoi) buổi phân công",
            "📌 Trạng thái: \(trangThaiStr)"
        ]
        if !item.ghiChu.isEmpty {
            dongInfo.append("💬 Ghi chú: \(item.ghiChu)")
        }

        let lbInfo = UILabel()
        lbInfo.text = dongInfo.joined(separator: "\n")
        lbInfo.font = .systemFont(ofSize: 12, weight: .semibold)
        lbInfo.textColor = BangMauBCTD.chuPhu
        lbInfo.numberOfLines = 0

        let khGiaiMa = BoDongBoCheckInPWA.giaiMaKeHoachTuPayloadJson(item.payloadJson)

        let hangNut = UIStackView()
        hangNut.axis = .horizontal
        hangNut.spacing = 6
        hangNut.distribution = .fillEqually

        if let kh = khGiaiMa {
            let nutXem = UIButton(type: .system)
            nutXem.setTitle("👁️ Xem bản đồ", for: .normal)
            nutXem.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nutXem.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutXem.backgroundColor = BangMauBCTD.nenHeaderPhu
            nutXem.layer.cornerRadius = 8
            nutXem.layer.borderWidth = 1
            nutXem.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            nutXem.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            nutXem.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                let cb = self.khiXemThuBanNhap
                self.dismiss(animated: true) { cb(item, kh) }
            }, for: .touchUpInside)
            hangNut.addArrangedSubview(nutXem)
        }

        if duocChotTuyen {
            let nutDuyet = UIButton(type: .system)
            nutDuyet.setTitle(daDuyet ? "🔁 Áp dụng lại" : "✅ Duyệt & Áp dụng", for: .normal)
            nutDuyet.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
            nutDuyet.setTitleColor(.white, for: .normal)
            nutDuyet.backgroundColor = BangMauBCTD.xanhLaDam
            nutDuyet.layer.cornerRadius = 8
            nutDuyet.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            nutDuyet.addAction(UIAction { [weak self] _ in
                self?.xacNhanDuyet(item, keHoach: khGiaiMa)
            }, for: .touchUpInside)
            hangNut.addArrangedSubview(nutDuyet)
        }

        let nutXoa = UIButton(type: .system)
        nutXoa.setTitle("🗑️ Xóa", for: .normal)
        nutXoa.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutXoa.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutXoa.backgroundColor = BangMauBCTD.doYeuPill
        nutXoa.layer.cornerRadius = 8
        nutXoa.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
        nutXoa.addAction(UIAction { [weak self] _ in
            self?.xacNhanXoa(item)
        }, for: .touchUpInside)
        hangNut.addArrangedSubview(nutXoa)

        let st = UIStackView(arrangedSubviews: [lbTieuDe, lbInfo, hangNut])
        st.axis = .vertical
        st.spacing = 7
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)

        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 10),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -11),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])
        return the
    }

    private func xacNhanDuyet(_ item: DichVuDongBo.BanNhapTuyenToRoiDMX, keHoach: KeHoachMaTranTuan?) {
        hienHopXacNhanDMX(
            tieuDe: "✅ Duyệt & Áp dụng chính thức?",
            noiDung: "Bản nháp “\(item.tieuDe)” (\(item.soTuyen) tuyến • do \(item.nguoiGuiTen) gửi) sẽ được đẩy lên web DMX275 làm tuyến chính thức cho toàn bộ PG/NV.",
            nutXacNhan: "Duyệt & Phát hành"
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.duyetBanNhapToRoi(draftId: item.id) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success:
                    let cb = self.khiDuyetThanhCong
                    self.dismiss(animated: true) { cb(item, keHoach) }
                case .failure(let loi):
                    self.hienHopThongBaoDMX(tieuDe: "Chưa duyệt được", noiDung: loi.localizedDescription, nutDong: "Đóng")
                }
            }
        }
    }

    private func xacNhanXoa(_ item: DichVuDongBo.BanNhapTuyenToRoiDMX) {
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa bản nháp?",
            noiDung: "Xóa bản nháp “\(item.tieuDe)” khỏi danh sách lưu?",
            nutXacNhan: "Xóa",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaBanNhapToRoi(draftId: item.id) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success:
                    self.taiDanhSach()
                case .failure(let loi):
                    self.hienHopThongBaoDMX(tieuDe: "Không xóa được", noiDung: loi.localizedDescription, nutDong: "Đóng")
                }
            }
        }
    }
}

// MARK: - 8. Hộp Quản Lý Bộ PG Riêng & Tài Khoản Web Vệ Tinh (Theo Từng Tài Khoản App)

final class HopQuanLyWebVeTinhViewController: UIViewController {
    private var dsPG: [DichVuDongBo.NhanSuPGWebDMX] = []
    private var dsNV: [DichVuDongBo.NhanSuNVWebDMX] = []
    private var weekKeyNV: String = ""
    private var weekLabelNV: String = ""
    private var dsTaiKhoanWeb: [DichVuDongBo.TaiKhoanWebVeTinhDMX] = []
    private var webUrl: String
    private var tenantId: String
    private var coThayDoi: Bool = false
    private let khiDongCoThayDoi: () -> Void

    private let nhanLinkWeb = UILabel()
    private let chonTab = UISegmentedControl(items: ["👥 PG", "🧑‍🔧 NV", "🔑 TK Web"])
    private let vongQuay = UIActivityIndicatorView(style: .medium)
    private let cuon = UIScrollView()
    private let ngan = UIStackView()

    init(webUrlMacDinh: String, khiDongCoThayDoi: @escaping () -> Void) {
        self.tenantId = DichVuDongBo.dungChung.maCumWebVeTinh
        self.webUrl = webUrlMacDinh
        self.khiDongCoThayDoi = khiDongCoThayDoi
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = "🌐 Web Vệ Tinh Riêng"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "🔄 Tải lại", style: .plain, target: self, action: #selector(taiTatCa))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Xong", style: .done, target: self, action: #selector(bamDong))
        dungGiaoDien()
        taiTatCa()
    }

    private func dungGiaoDien() {
        // 1. Thẻ đường dẫn Web vệ tinh riêng
        let khungLink = UIView()
        khungLink.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungLink.layer.cornerRadius = 12
        khungLink.layer.borderWidth = 1
        khungLink.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        khungLink.translatesAutoresizingMaskIntoConstraints = false

        nhanLinkWeb.font = .systemFont(ofSize: 12, weight: .bold)
        nhanLinkWeb.textColor = BangMauBCTD.xanhChuDaoDam
        nhanLinkWeb.numberOfLines = 0
        nhanLinkWeb.text = "🏢 Cụm riêng: \(tenantId.uppercased())\n🔗 \(webUrl)"

        let nutCopy = UIButton(type: .system)
        nutCopy.setTitle("📋 Copy link gửi PG/NV", for: .normal)
        nutCopy.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nutCopy.setTitleColor(.white, for: .normal)
        nutCopy.backgroundColor = BangMauBCTD.xanhChuDao
        nutCopy.layer.cornerRadius = 8
        nutCopy.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        nutCopy.addTarget(self, action: #selector(bamCopyLink), for: .touchUpInside)

        let nutMo = UIButton(type: .system)
        nutMo.setTitle("🌐 Mở Web", for: .normal)
        nutMo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutMo.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutMo.backgroundColor = BangMauBCTD.nenThe
        nutMo.layer.cornerRadius = 8
        nutMo.layer.borderWidth = 1
        nutMo.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutMo.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        nutMo.setContentHuggingPriority(.required, for: .horizontal)
        nutMo.addTarget(self, action: #selector(bamMoWeb), for: .touchUpInside)

        let hangLink = UIStackView(arrangedSubviews: [nutCopy, nutMo])
        hangLink.axis = .horizontal
        hangLink.spacing = 7

        let stackLink = UIStackView(arrangedSubviews: [nhanLinkWeb, hangLink])
        stackLink.axis = .vertical
        stackLink.spacing = 7
        stackLink.translatesAutoresizingMaskIntoConstraints = false
        khungLink.addSubview(stackLink)
        NSLayoutConstraint.activate([
            stackLink.topAnchor.constraint(equalTo: khungLink.topAnchor, constant: 9),
            stackLink.leadingAnchor.constraint(equalTo: khungLink.leadingAnchor, constant: 10),
            stackLink.trailingAnchor.constraint(equalTo: khungLink.trailingAnchor, constant: -10),
            stackLink.bottomAnchor.constraint(equalTo: khungLink.bottomAnchor, constant: -9)
        ])
        view.addSubview(khungLink)

        // 2. Thanh chuyển 2 tab: Bộ PG riêng | Tài khoản Web
        chonTab.selectedSegmentIndex = 0
        chonTab.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonTab.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .normal)
        chonTab.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .heavy)], for: .selected)
        chonTab.translatesAutoresizingMaskIntoConstraints = false
        chonTab.addTarget(self, action: #selector(doiTab), for: .valueChanged)
        view.addSubview(chonTab)

        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.hidesWhenStopped = true
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(vongQuay)

        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        ngan.axis = .vertical
        ngan.spacing = 8
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            khungLink.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            khungLink.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungLink.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            chonTab.topAnchor.constraint(equalTo: khungLink.bottomAnchor, constant: 10),
            chonTab.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            chonTab.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            chonTab.heightAnchor.constraint(equalToConstant: 36),

            vongQuay.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            vongQuay.topAnchor.constraint(equalTo: chonTab.bottomAnchor, constant: 6),

            cuon.topAnchor.constraint(equalTo: chonTab.bottomAnchor, constant: 10),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 2),
            ngan.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            ngan.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])
    }

    @objc private func bamDong() {
        let canDongBo = coThayDoi
        let cb = khiDongCoThayDoi
        dismiss(animated: true) {
            if canDongBo { cb() }
        }
    }

    @objc private func bamCopyLink() {
        UIPasteboard.general.string = webUrl
        hienThongBao(
            tieuDe: "✅ Đã copy link Web riêng",
            noiDung: "\(webUrl)\n\nGửi link này cùng tài khoản đăng nhập cho PG/NV của bạn. Khi mở link, Web tự vào đúng cụm \(tenantId.uppercased())."
        )
    }

    @objc private func bamMoWeb() {
        if let u = URL(string: webUrl) {
            UIApplication.shared.open(u)
        }
    }

    @objc private func doiTab() {
        veNoiDungTab()
    }

    @objc private func taiTatCa() {
        vongQuay.startAnimating()
        let nhom = DispatchGroup()
        var loiDau: Error? = nil

        nhom.enter()
        DichVuDongBo.dungChung.taiDanhSachPGWeb { [weak self] res in
            defer { nhom.leave() }
            guard let self else { return }
            switch res {
            case .success(let ph):
                self.dsPG = ph.staff ?? []
                if let t = ph.tenantId, !t.isEmpty { self.tenantId = t }
            case .failure(let loi):
                if loiDau == nil { loiDau = loi }
            }
        }

        nhom.enter()
        DichVuDongBo.dungChung.taiDanhSachNVWeb { [weak self] res in
            defer { nhom.leave() }
            guard let self else { return }
            switch res {
            case .success(let ph):
                self.dsNV = ph.staff ?? []
                self.weekKeyNV = ph.week_key ?? ""
                self.weekLabelNV = ph.week_label ?? ""
                if let t = ph.tenantId, !t.isEmpty { self.tenantId = t }
            case .failure(let loi):
                if loiDau == nil { loiDau = loi }
            }
        }

        nhom.enter()
        DichVuDongBo.dungChung.taiDanhSachTaiKhoanWeb { [weak self] res in
            defer { nhom.leave() }
            guard let self else { return }
            switch res {
            case .success(let ph):
                self.dsTaiKhoanWeb = ph.users ?? []
                if let t = ph.tenantId, !t.isEmpty { self.tenantId = t }
                if let u = ph.webUrl, !u.isEmpty { self.webUrl = u }
            case .failure(let loi):
                if loiDau == nil { loiDau = loi }
            }
        }

        nhom.notify(queue: .main) { [weak self] in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            self.nhanLinkWeb.text = "🏢 Cụm riêng: \(self.tenantId.uppercased())\n🔗 \(self.webUrl)"
            self.chonTab.setTitle("👥 PG (\(self.dsPG.count))", forSegmentAt: 0)
            self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
            self.chonTab.setTitle("🔑 TK (\(self.dsTaiKhoanWeb.count))", forSegmentAt: 2)
            self.veNoiDungTab()
            if let loi = loiDau {
                self.hienThongBao(tieuDe: "Chưa tải được Web vệ tinh", noiDung: loi.localizedDescription)
            }
        }
    }

    private func veNoiDungTab() {
        ngan.arrangedSubviews.forEach {
            ngan.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        if chonTab.selectedSegmentIndex == 0 {
            veTabPG()
        } else if chonTab.selectedSegmentIndex == 1 {
            veTabNhanVien()
        } else {
            veTabTaiKhoanWeb()
        }
    }

    private func veTabPG() {
        let nutThem1 = UIButton(type: .system)
        nutThem1.setTitle("＋ Thêm 1 PG", for: .normal)
        nutThem1.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutThem1.setTitleColor(.white, for: .normal)
        nutThem1.backgroundColor = BangMauBCTD.xanhLaDam
        nutThem1.layer.cornerRadius = 9
        nutThem1.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutThem1.addTarget(self, action: #selector(bamThemMotPG), for: .touchUpInside)

        let nutDanNhieu = UIButton(type: .system)
        nutDanNhieu.setTitle("📋 Dán nhiều PG", for: .normal)
        nutDanNhieu.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutDanNhieu.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutDanNhieu.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutDanNhieu.layer.cornerRadius = 9
        nutDanNhieu.layer.borderWidth = 1
        nutDanNhieu.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutDanNhieu.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutDanNhieu.addTarget(self, action: #selector(bamDanNhieuPG), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutThem1, nutDanNhieu])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        ngan.addArrangedSubview(hangNut)

        if dsPG.isEmpty {
            let lb = UILabel()
            lb.text = "Chưa có PG nào trong cụm \(tenantId.uppercased()).\nBấm “＋ Thêm 1 PG” hoặc “📋 Dán nhiều PG” để tạo bộ PG riêng — hệ thống sẽ tự đồng bộ lên Web vệ tinh ngay lập tức!"
            lb.font = .systemFont(ofSize: 12.5, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            ngan.addArrangedSubview(lb)
            return
        }

        for (idx, pg) in dsPG.enumerated() {
            let the = UIView()
            the.backgroundColor = BangMauBCTD.nenThe
            the.layer.cornerRadius = 10
            the.layer.borderWidth = 1
            the.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let lbTen = UILabel()
            lbTen.text = "\(idx + 1). \(pg.ten)"
            lbTen.font = .systemFont(ofSize: 13.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh

            let lbNganh = UILabel()
            let nganh = (pg.boPhan ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            lbNganh.text = nganh.isEmpty ? "PG" : nganh
            lbNganh.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbNganh.textColor = BangMauBCTD.chuPhu

            let cotChu = UIStackView(arrangedSubviews: [lbTen, lbNganh])
            cotChu.axis = .vertical
            cotChu.spacing = 2

            let nutXoa = UIButton(type: .system)
            nutXoa.setTitle("🗑️", for: .normal)
            nutXoa.titleLabel?.font = .systemFont(ofSize: 14)
            nutXoa.backgroundColor = BangMauBCTD.doYeuPill
            nutXoa.layer.cornerRadius = 7
            nutXoa.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
            nutXoa.setContentHuggingPriority(.required, for: .horizontal)
            nutXoa.addAction(UIAction { [weak self] _ in
                self?.xacNhanXoaPG(pg)
            }, for: .touchUpInside)

            let row = UIStackView(arrangedSubviews: [cotChu, nutXoa])
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .center
            row.translatesAutoresizingMaskIntoConstraints = false
            the.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: the.topAnchor, constant: 9),
                row.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
                row.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
                row.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -9)
            ])
            ngan.addArrangedSubview(the)
        }
    }

    private func veTabNhanVien() {
        let nutThem1 = UIButton(type: .system)
        nutThem1.setTitle("＋ Thêm 1 NV", for: .normal)
        nutThem1.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutThem1.setTitleColor(.white, for: .normal)
        nutThem1.backgroundColor = BangMauBCTD.xanhLaDam
        nutThem1.layer.cornerRadius = 9
        nutThem1.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutThem1.addTarget(self, action: #selector(bamThemMotNV), for: .touchUpInside)

        let nutDan = UIButton(type: .system)
        nutDan.setTitle("📋 Dán lịch / DS NV", for: .normal)
        nutDan.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutDan.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutDan.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutDan.layer.cornerRadius = 9
        nutDan.layer.borderWidth = 1
        nutDan.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutDan.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutDan.addTarget(self, action: #selector(bamDanNhanVien), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutThem1, nutDan])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        ngan.addArrangedSubview(hangNut)

        let dsAppNV = NhanVienQuanLy.sapXepAZ(KhoDuLieu.dungChung.caiDat.danhSachNhanVien)
        if !dsAppNV.isEmpty {
            let nutLayTuApp = UIButton(type: .system)
            nutLayTuApp.setTitle("📥 Nhập từ DS Nhân viên trên App (\(dsAppNV.count) người)", for: .normal)
            nutLayTuApp.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .heavy)
            nutLayTuApp.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
            nutLayTuApp.backgroundColor = BangMauBCTD.vangSang
            nutLayTuApp.layer.cornerRadius = 9
            nutLayTuApp.layer.borderWidth = 1.2
            nutLayTuApp.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
            nutLayTuApp.contentEdgeInsets = UIEdgeInsets(top: 9, left: 10, bottom: 9, right: 10)
            nutLayTuApp.addTarget(self, action: #selector(bamNhapNVTuApp), for: .touchUpInside)
            ngan.addArrangedSubview(nutLayTuApp)
        }

        let goiY = UILabel()
        goiY.text = "💡 Danh sách & lịch Nhân viên ở đây chỉ thuộc riêng cụm \(tenantId.uppercased()), đồng bộ trực tiếp sang mục Lịch NV, Check-in trên Web và Ma trận phát tờ rơi."
        goiY.font = .systemFont(ofSize: 11.5, weight: .medium)
        goiY.textColor = BangMauBCTD.chuPhu
        goiY.numberOfLines = 0
        ngan.addArrangedSubview(goiY)

        if dsNV.isEmpty {
            let lb = UILabel()
            lb.text = "Cụm \(tenantId.uppercased()) chưa có Nhân viên nào trên Web riêng.\nBấm “＋ Thêm 1 NV”, “📋 Dán lịch / DS NV” (hỗ trợ cả bảng phân ca Excel 6 ca) hoặc “📥 Nhập từ DS Nhân viên trên App”."
            lb.font = .systemFont(ofSize: 12.0, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            ngan.addArrangedSubview(lb)
            return
        }

        if !weekLabelNV.isEmpty {
            let lbTuan = UILabel()
            lbTuan.text = "📅 \(weekLabelNV) • \(dsNV.count) nhân viên"
            lbTuan.font = .systemFont(ofSize: 12.0, weight: .bold)
            lbTuan.textColor = BangMauBCTD.xanhChuDaoDam
            lbTuan.numberOfLines = 0

            let nutXoaTuan = UIButton(type: .system)
            nutXoaTuan.setTitle("🗑️ Xóa tuần", for: .normal)
            nutXoaTuan.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nutXoaTuan.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
            nutXoaTuan.backgroundColor = BangMauBCTD.doYeuPill
            nutXoaTuan.layer.cornerRadius = 7
            nutXoaTuan.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
            nutXoaTuan.setContentHuggingPriority(.required, for: .horizontal)
            nutXoaTuan.addTarget(self, action: #selector(bamXoaCaTuanNV), for: .touchUpInside)

            let hangTuan = UIStackView(arrangedSubviews: [lbTuan, UIView(), nutXoaTuan])
            hangTuan.axis = .horizontal
            hangTuan.spacing = 6
            hangTuan.alignment = .center
            ngan.addArrangedSubview(hangTuan)
        }

        for (idx, nv) in dsNV.enumerated() {
            let the = UIView()
            the.backgroundColor = BangMauBCTD.nenThe
            the.layer.cornerRadius = 10
            the.layer.borderWidth = 1
            the.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let lbTen = UILabel()
            lbTen.text = "\(idx + 1). \(nv.ho_ten)"
            lbTen.font = .systemFont(ofSize: 13.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh

            let bp = (nv.bo_phan ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let ma = (nv.user_code ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            var phu: [String] = []
            if !bp.isEmpty { phu.append(bp) }
            if !ma.isEmpty { phu.append("Mã NV: \(ma)") }

            let lbPhu = UILabel()
            lbPhu.text = phu.isEmpty ? "Nhân viên" : phu.joined(separator: " • ")
            lbPhu.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbPhu.textColor = BangMauBCTD.chuPhu

            let cotChu = UIStackView(arrangedSubviews: [lbTen, lbPhu])
            cotChu.axis = .vertical
            cotChu.spacing = 2

            let nutXoa = UIButton(type: .system)
            nutXoa.setTitle("🗑️", for: .normal)
            nutXoa.titleLabel?.font = .systemFont(ofSize: 14)
            nutXoa.backgroundColor = BangMauBCTD.doYeuPill
            nutXoa.layer.cornerRadius = 7
            nutXoa.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
            nutXoa.setContentHuggingPriority(.required, for: .horizontal)
            nutXoa.addAction(UIAction { [weak self] _ in
                self?.xacNhanXoaNV(nv)
            }, for: .touchUpInside)

            let row = UIStackView(arrangedSubviews: [cotChu, nutXoa])
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .center
            row.translatesAutoresizingMaskIntoConstraints = false
            the.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: the.topAnchor, constant: 9),
                row.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
                row.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
                row.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -9)
            ])
            ngan.addArrangedSubview(the)
        }
    }

    @objc private func bamThemMotNV() {
        hienHopThoaiDMX(
            tieuDe: "＋ Thêm Nhân viên vào cụm \(tenantId.uppercased())",
            huongDan: "Nhân viên này chỉ thuộc riêng cụm Web \(tenantId.uppercased()) và tự hiện ở mục Lịch NV, Check-in & Ma trận phát tờ rơi.",
            cacTruong: [
                TruongNhapDMX(nhan: "Họ tên Nhân viên", goiY: "VD: Nguyễn Văn A"),
                TruongNhapDMX(nhan: "Bộ phận (tùy chọn)", goiY: "VD: Tư vấn, Thu ngân, Kho..."),
                TruongNhapDMX(nhan: "Mã NV (tùy chọn)", goiY: "VD: 65255", khongVietHoa: true)
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(
                    tieuDe: "Thêm & Đồng bộ",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let ten = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        return ten.isEmpty ? "⚠️ Vui lòng nhập họ tên nhân viên." : nil
                    },
                    khiBam: { [weak self] vals in
                        guard let self else { return }
                        let ten = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let bp = (vals.count > 1 ? vals[1] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let ma = (vals.count > 2 ? vals[2] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                        self.vongQuay.startAnimating()
                        DichVuDongBo.dungChung.themNVWeb(ten: ten, boPhan: bp, userCode: ma) { [weak self] res in
                            guard let self else { return }
                            self.vongQuay.stopAnimating()
                            switch res {
                            case .success(let ph):
                                self.coThayDoi = true
                                self.dsNV = ph.staff ?? self.dsNV
                                self.weekKeyNV = ph.week_key ?? self.weekKeyNV
                                self.weekLabelNV = ph.week_label ?? self.weekLabelNV
                                self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                                self.veNoiDungTab()
                            case .failure(let loi):
                                self.hienThongBao(tieuDe: "Chưa thêm được NV", noiDung: loi.localizedDescription)
                            }
                        }
                    }
                )
            ]
        )
    }

    @objc private func bamDanNhanVien() {
        var sanCo = ""
        if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           !clip.isEmpty && clip.count < 80000 && !clip.hasPrefix("http") {
            sanCo = clip
        }
        let kiemTraDan: ([String]) -> String? = { vals in
            let raw = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return raw.isEmpty ? "⚠️ Vui lòng dán bảng phân ca hoặc nhập ít nhất 1 tên nhân viên." : nil
        }
        let thucHienDan: (String, String) -> Void = { [weak self] raw, fallbackWeek in
            guard let self, !raw.isEmpty else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.themNVWeb(bulkText: raw, fallbackWeek: fallbackWeek) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsNV = ph.staff ?? self.dsNV
                    self.weekKeyNV = ph.week_key ?? self.weekKeyNV
                    self.weekLabelNV = ph.week_label ?? self.weekLabelNV
                    self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                    self.veNoiDungTab()
                    let cheDo = (ph.mode == "tsv") ? "bảng phân ca Excel" : "danh sách nhân viên"
                    let nhanTuan = self.weekLabelNV.isEmpty ? "" : " (\(self.weekLabelNV))"
                    self.hienThongBao(
                        tieuDe: "✅ Đã đồng bộ Lịch Nhân viên",
                        noiDung: "Đã cập nhật \(cheDo)\(nhanTuan) với \(self.dsNV.count) nhân viên lên cụm \(self.tenantId.uppercased())."
                    )
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa đồng bộ được lịch NV", noiDung: loi.localizedDescription)
                }
            }
        }
        hienHopThoaiDMX(
            tieuDe: "📋 Dán lịch làm việc Nhân viên",
            huongDan: "• Copy trực tiếp bảng phân ca 6 ca (Excel) từ MWG/ĐMX rồi dán vào ô dưới (tự nhận ngày nếu có dòng ngày đầu).\n• Hoặc dán danh sách tên NV (cách nhau dấu phẩy / xuống dòng).\n• Nếu bảng không có ngày tháng, chọn Tuần hiện tại hoặc Tuần tiếp theo.",
            cacTruong: [
                TruongNhapDMX(
                    nhan: "Bảng phân ca Excel hoặc danh sách tên NV",
                    goiY: "Dán bảng phân ca từ Excel hoặc nhập từng tên NV...",
                    giaTriMacDinh: sanCo,
                    laNhieuDong: true
                )
            ],
            cacNut: [
                NutHopThoaiDMX(
                    tieuDe: "📅 Lưu — Tuần hiện tại",
                    kieu: .chinh,
                    kiemTra: kiemTraDan,
                    khiBam: { vals in
                        thucHienDan((vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines), "current")
                    }
                ),
                NutHopThoaiDMX(
                    tieuDe: "⏭️ Lưu — Tuần tiếp theo",
                    kieu: .xanh,
                    kiemTra: kiemTraDan,
                    khiBam: { vals in
                        thucHienDan((vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines), "next")
                    }
                ),
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy)
            ]
        )
    }

    @objc private func bamNhapNVTuApp() {
        let dsAppNV = NhanVienQuanLy.sapXepAZ(KhoDuLieu.dungChung.caiDat.danhSachNhanVien)
        guard !dsAppNV.isEmpty else { return }
        hienHopXacNhanDMX(
            tieuDe: "📥 Nhập \(dsAppNV.count) Nhân viên từ App?",
            noiDung: "Chuyển toàn bộ \(dsAppNV.count) nhân viên đang có ở mục Nhân viên của tài khoản bạn lên Web vệ tinh riêng cụm \(tenantId.uppercased()).",
            nutXacNhan: "Nhập ngay"
        ) { [weak self] in
            guard let self else { return }
            let items: [[String: String]] = dsAppNV.map { nv in
                ["ho_ten": nv.hoTen, "bo_phan": "Nhân viên", "user_code": nv.maNV]
            }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.themNVWeb(items: items) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsNV = ph.staff ?? self.dsNV
                    self.weekKeyNV = ph.week_key ?? self.weekKeyNV
                    self.weekLabelNV = ph.week_label ?? self.weekLabelNV
                    self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                    self.veNoiDungTab()
                    self.hienThongBao(
                        tieuDe: "✅ Đã nhập danh sách NV",
                        noiDung: "Cụm \(self.tenantId.uppercased()) hiện có \(self.dsNV.count) nhân viên trên Web vệ tinh."
                    )
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa nhập được NV", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    private func xacNhanXoaNV(_ nv: DichVuDongBo.NhanSuNVWebDMX) {
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa nhân viên \"\(nv.ho_ten)\"?",
            noiDung: "Nhân viên này sẽ bị gỡ khỏi danh sách & lịch trên Web cụm \(tenantId.uppercased()).",
            nutXacNhan: "Xóa",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaNVWeb(ten: nv.ho_ten, weekKey: self.weekKeyNV) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsNV = ph.staff ?? []
                    self.weekKeyNV = ph.week_key ?? ""
                    self.weekLabelNV = ph.week_label ?? ""
                    self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                    self.veNoiDungTab()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa xóa được NV", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    @objc private func bamXoaCaTuanNV() {
        guard !weekKeyNV.isEmpty else { return }
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa toàn bộ lịch tuần NV?",
            noiDung: "Xóa toàn bộ \(dsNV.count) nhân viên của \(weekLabelNV) khỏi Web cụm \(tenantId.uppercased())?",
            nutXacNhan: "Xóa tuần",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaNVWeb(weekKey: self.weekKeyNV) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsNV = ph.staff ?? []
                    self.weekKeyNV = ph.week_key ?? ""
                    self.weekLabelNV = ph.week_label ?? ""
                    self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                    self.veNoiDungTab()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa xóa được tuần NV", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    private func veTabTaiKhoanWeb() {
        let nutTao = UIButton(type: .system)
        nutTao.setTitle("＋ Tạo tài khoản đăng nhập Web (PG / NV / Admin)", for: .normal)
        nutTao.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutTao.setTitleColor(.white, for: .normal)
        nutTao.backgroundColor = BangMauBCTD.xanhChuDao
        nutTao.layer.cornerRadius = 9
        nutTao.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        nutTao.addTarget(self, action: #selector(bamTaoTaiKhoanWeb), for: .touchUpInside)
        ngan.addArrangedSubview(nutTao)

        let goiY = UILabel()
        goiY.text = "💡 Bạn có thể tạo 1 tài khoản Khách (PG) dùng chung cho nhóm PG (VD: pg / 123456) và các tài khoản Nhân viên / Admin cho siêu thị mình."
        goiY.font = .systemFont(ofSize: 11.5, weight: .medium)
        goiY.textColor = BangMauBCTD.chuPhu
        goiY.numberOfLines = 0
        ngan.addArrangedSubview(goiY)

        if dsTaiKhoanWeb.isEmpty {
            let lb = UILabel()
            lb.text = "Cụm \(tenantId.uppercased()) chưa có tài khoản đăng nhập Web nào.\nHãy bấm nút trên để tạo tài khoản PG/NV/Admin đầu tiên!"
            lb.font = .systemFont(ofSize: 12.5, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            ngan.addArrangedSubview(lb)
            return
        }

        for u in dsTaiKhoanWeb {
            let the = UIView()
            the.backgroundColor = BangMauBCTD.nenThe
            the.layer.cornerRadius = 11
            the.layer.borderWidth = 1
            the.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let tenHien = (u.display_name?.isEmpty == false) ? "\(u.display_name!) (\(u.username))" : u.username
            let lbTen = UILabel()
            lbTen.text = (u.is_active == 0 ? "🔒 " : "") + tenHien
            lbTen.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbTen.textColor = (u.is_active == 0) ? BangMauBCTD.chuMo : BangMauBCTD.chuChinh
            lbTen.numberOfLines = 0

            let lbRole = UILabel()
            lbRole.text = "Vai trò: \(Self.tenVaiTroWeb(u.role)) • Trạng thái: \(u.is_active == 0 ? "Đã khóa" : "Đang mở")"
            lbRole.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbRole.textColor = BangMauBCTD.chuPhu

            let nutSua = UIButton(type: .system)
            nutSua.setTitle("✏️ Đổi MK / Quyền", for: .normal)
            nutSua.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nutSua.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutSua.backgroundColor = BangMauBCTD.nenHeaderPhu
            nutSua.layer.cornerRadius = 7
            nutSua.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
            nutSua.addAction(UIAction { [weak self] _ in
                self?.moMenuSuaTaiKhoanWeb(u)
            }, for: .touchUpInside)

            let nutXoa = UIButton(type: .system)
            nutXoa.setTitle("🗑️ Xóa", for: .normal)
            nutXoa.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nutXoa.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
            nutXoa.backgroundColor = BangMauBCTD.doYeuPill
            nutXoa.layer.cornerRadius = 7
            nutXoa.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
            nutXoa.addAction(UIAction { [weak self] _ in
                self?.xacNhanXoaTaiKhoanWeb(u)
            }, for: .touchUpInside)

            let hangNut = UIStackView(arrangedSubviews: [nutSua, nutXoa])
            hangNut.axis = .horizontal
            hangNut.spacing = 6
            hangNut.distribution = .fillEqually

            let st = UIStackView(arrangedSubviews: [lbTen, lbRole, hangNut])
            st.axis = .vertical
            st.spacing = 5
            st.translatesAutoresizingMaskIntoConstraints = false
            the.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: the.topAnchor, constant: 9),
                st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
                st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -11),
                st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -9)
            ])
            ngan.addArrangedSubview(the)
        }
    }

    private static func tenVaiTroWeb(_ role: String) -> String {
        switch role {
        case "admin": return "🛡️ Admin Web"
        case "manager": return "🧭 Quản trị viên"
        case "pg_manager": return "📋 Quản lý PG"
        case "guest": return "👤 Khách (PG)"
        default: return "🧑‍💼 Nhân viên"
        }
    }

    @objc private func bamThemMotPG() {
        hienHopThoaiDMX(
            tieuDe: "＋ Thêm PG vào cụm \(tenantId.uppercased())",
            huongDan: "Nhập tên PG và ngành hàng (không bắt buộc). Hệ thống tự đồng bộ lên Web vệ tinh ngay lập tức.",
            cacTruong: [
                TruongNhapDMX(nhan: "Tên PG", goiY: "VD: LỆ SH, MAI SAMSUNG"),
                TruongNhapDMX(nhan: "Ngành hàng (tùy chọn)", goiY: "VD: GIA DỤNG, ĐIỆN TỬ, ICT")
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(
                    tieuDe: "Thêm & Đồng bộ",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let ten = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        return ten.isEmpty ? "⚠️ Vui lòng nhập tên PG." : nil
                    },
                    khiBam: { [weak self] vals in
                        guard let self else { return }
                        let ten = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let nganh = (vals.count > 1 ? vals[1] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !ten.isEmpty else { return }
                        self.vongQuay.startAnimating()
                        DichVuDongBo.dungChung.themPGWeb(ten: ten, boPhan: nganh) { [weak self] res in
                            guard let self else { return }
                            self.vongQuay.stopAnimating()
                            switch res {
                            case .success(let ph):
                                self.coThayDoi = true
                                self.dsPG = ph.staff ?? self.dsPG
                                self.chonTab.setTitle("👥 PG (\(self.dsPG.count))", forSegmentAt: 0)
                                self.veNoiDungTab()
                            case .failure(let loi):
                                self.hienThongBao(tieuDe: "Chưa thêm được PG", noiDung: loi.localizedDescription)
                            }
                        }
                    }
                )
            ]
        )
    }

    @objc private func bamDanNhieuPG() {
        var sanCo = ""
        if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           !clip.isEmpty && clip.count < 1500 && !clip.hasPrefix("http") {
            sanCo = clip
        }
        hienHopThoaiDMX(
            tieuDe: "📋 Thêm nhanh nhiều PG",
            huongDan: "Nhập danh sách cách nhau bằng dấu phẩy (,) hoặc mỗi PG 1 dòng.\nCó thể ghi dạng: Tên PG - Ngành (VD: Lệ SH - Gia dụng, Mai SS - Điện tử).",
            cacTruong: [
                TruongNhapDMX(
                    nhan: "Danh sách PG",
                    goiY: "VD: Lệ SH - Gia dụng, Mai SS - Điện tử, Tài - ICT...",
                    giaTriMacDinh: sanCo,
                    laNhieuDong: true
                )
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(
                    tieuDe: "Thêm tất cả",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let raw = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        return raw.isEmpty ? "⚠️ Vui lòng nhập ít nhất 1 tên PG." : nil
                    },
                    khiBam: { [weak self] vals in
                        guard let self else { return }
                        let raw = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !raw.isEmpty else { return }
                        let normalized = raw.contains("\n") ? raw : raw.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
                        self.vongQuay.startAnimating()
                        DichVuDongBo.dungChung.themPGWeb(bulkText: normalized) { [weak self] res in
                            guard let self else { return }
                            self.vongQuay.stopAnimating()
                            switch res {
                            case .success(let ph):
                                self.coThayDoi = true
                                self.dsPG = ph.staff ?? self.dsPG
                                self.chonTab.setTitle("👥 PG (\(self.dsPG.count))", forSegmentAt: 0)
                                self.veNoiDungTab()
                                self.hienThongBao(tieuDe: "✅ Đã đồng bộ bộ PG", noiDung: "Đã thêm \(ph.added_count ?? 0) PG lên Web vệ tinh cụm \(self.tenantId.uppercased()).")
                            case .failure(let loi):
                                self.hienThongBao(tieuDe: "Chưa thêm được PG", noiDung: loi.localizedDescription)
                            }
                        }
                    }
                )
            ]
        )
    }

    private func xacNhanXoaPG(_ pg: DichVuDongBo.NhanSuPGWebDMX) {
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa PG \"\(pg.ten)\"?",
            noiDung: "PG này sẽ bị gỡ khỏi danh sách đăng ký & check-in trên Web cụm \(tenantId.uppercased()).",
            nutXacNhan: "Xóa",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaPGWeb(id: pg.id) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsPG = ph.staff ?? self.dsPG
                    self.chonTab.setTitle("👥 PG (\(self.dsPG.count))", forSegmentAt: 0)
                    self.veNoiDungTab()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa xóa được PG", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    @objc private func bamTaoTaiKhoanWeb() {
        let roles: [(String, String)] = [
            ("👤 Khách (PG) — Đăng ký ca PG & Check-in", "guest"),
            ("📋 Quản lý PG — Khóa/mở lịch PG & Check-in", "pg_manager"),
            ("🧑‍💼 Nhân viên — Bài viết, Coupon, Lịch NV, Check-in", "user"),
            ("🧭 Quản trị viên — Thêm xem Bản đồ khu vực", "manager"),
            ("🛡️ Admin Web — Toàn quyền trên Web cụm này", "admin"),
        ]
        var cacMuc: [MucChonDMX] = roles.map { label, roleKey in
            MucChonDMX(tieuDe: label) { [weak self] in
                self?.moHopNhapTaiKhoanWebMoi(role: roleKey, tenVaiTro: label)
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Huỷ", kieu: .huy))
        hienMenuChon(
            tieuDe: "Chọn loại tài khoản Web muốn tạo",
            thongDiep: "Tài khoản chỉ truy cập đúng cụm \(tenantId.uppercased()).",
            cacMuc: cacMuc
        )
    }

    private func moHopNhapTaiKhoanWebMoi(role: String, tenVaiTro: String) {
        hienHopThoaiDMX(
            tieuDe: "＋ Tạo tài khoản Web",
            huongDan: "\(tenVaiTro)\nCụm riêng: \(tenantId.uppercased())",
            cacTruong: [
                TruongNhapDMX(nhan: "Tên đăng nhập", goiY: "VD: pg, nv01, \(tenantId)", khongVietHoa: true),
                TruongNhapDMX(nhan: "Tên hiển thị (tùy chọn)", goiY: "VD: Nhóm PG, Nguyễn Văn A"),
                TruongNhapDMX(nhan: "Mật khẩu (tối thiểu 6 ký tự)", goiY: "Nhập mật khẩu", laMatKhau: true)
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(
                    tieuDe: "Tạo tài khoản",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let un = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let pw = vals.count > 2 ? vals[2] : ""
                        if un.isEmpty { return "⚠️ Vui lòng nhập tên đăng nhập." }
                        if pw.count < 6 { return "⚠️ Mật khẩu cần có ít nhất 6 ký tự." }
                        return nil
                    },
                    khiBam: { [weak self] vals in
                        guard let self else { return }
                        let un = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let dn = (vals.count > 1 ? vals[1] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let pw = vals.count > 2 ? vals[2] : ""
                        self.vongQuay.startAnimating()
                        DichVuDongBo.dungChung.taoTaiKhoanWeb(
                            username: un,
                            displayName: dn.isEmpty ? un : dn,
                            password: pw,
                            role: role
                        ) { [weak self] res in
                            guard let self else { return }
                            self.vongQuay.stopAnimating()
                            switch res {
                            case .success:
                                self.coThayDoi = true
                                self.taiTatCa()
                                self.hienThongBao(
                                    tieuDe: "✅ Đã tạo tài khoản Web",
                                    noiDung: "Tài khoản \"\(un)\" đã sẵn sàng đăng nhập tại:\n\(self.webUrl)"
                                )
                            case .failure(let loi):
                                self.hienThongBao(tieuDe: "Chưa tạo được tài khoản", noiDung: loi.localizedDescription)
                            }
                        }
                    }
                )
            ]
        )
    }

    private func moMenuSuaTaiKhoanWeb(_ u: DichVuDongBo.TaiKhoanWebVeTinhDMX) {
        let dangMo = (u.is_active ?? 1) == 1
        let cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "🔑 Đặt mật khẩu mới") { [weak self] in
                guard let self else { return }
                self.hienHopThoaiDMX(
                    tieuDe: "🔑 Đổi mật khẩu Web: \(u.username)",
                    huongDan: "Nhập mật khẩu mới tối thiểu 6 ký tự cho tài khoản Web này.",
                    cacTruong: [
                        TruongNhapDMX(nhan: "Mật khẩu mới", goiY: "Tối thiểu 6 ký tự", laMatKhau: true)
                    ],
                    cacNut: [
                        NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                        NutHopThoaiDMX(
                            tieuDe: "Lưu mật khẩu",
                            kieu: .chinh,
                            kiemTra: { vals in
                                let pw = vals.first ?? ""
                                return pw.count < 6 ? "⚠️ Mật khẩu cần có ít nhất 6 ký tự." : nil
                            },
                            khiBam: { [weak self] vals in
                                guard let self, let pw = vals.first, pw.count >= 6 else { return }
                                self.vongQuay.startAnimating()
                                DichVuDongBo.dungChung.capNhatTaiKhoanWeb(id: u.id, password: pw) { [weak self] res in
                                    guard let self else { return }
                                    self.vongQuay.stopAnimating()
                                    switch res {
                                    case .success:
                                        self.hienThongBao(tieuDe: "✅ Đã đổi mật khẩu", noiDung: "Đã cập nhật mật khẩu cho \"\(u.username)\".")
                                    case .failure(let loi):
                                        self.hienThongBao(tieuDe: "Lỗi đổi mật khẩu", noiDung: loi.localizedDescription)
                                    }
                                }
                            }
                        )
                    ]
                )
            },
            MucChonDMX(tieuDe: dangMo ? "🔒 Khóa tài khoản này" : "🔓 Mở khóa tài khoản này") { [weak self] in
                guard let self else { return }
                self.vongQuay.startAnimating()
                DichVuDongBo.dungChung.capNhatTaiKhoanWeb(id: u.id, isActive: !dangMo) { [weak self] res in
                    guard let self else { return }
                    self.vongQuay.stopAnimating()
                    switch res {
                    case .success:
                        self.coThayDoi = true
                        self.taiTatCa()
                    case .failure(let loi):
                        self.hienThongBao(tieuDe: "Lỗi cập nhật", noiDung: loi.localizedDescription)
                    }
                }
            },
            MucChonDMX(tieuDe: "Huỷ", kieu: .huy)
        ]
        hienMenuChon(
            tieuDe: "Tài khoản Web: \(u.username)",
            thongDiep: "Vai trò: \(Self.tenVaiTroWeb(u.role)) • Trạng thái: \(dangMo ? "Đang mở" : "Đã khóa")",
            cacMuc: cacMuc
        )
    }

    private func xacNhanXoaTaiKhoanWeb(_ u: DichVuDongBo.TaiKhoanWebVeTinhDMX) {
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa tài khoản Web \"\(u.username)\"?",
            noiDung: "Tài khoản này sẽ không thể đăng nhập vào cụm Web \(tenantId.uppercased()) nữa.",
            nutXacNhan: "Xóa",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaTaiKhoanWeb(id: u.id) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success:
                    self.coThayDoi = true
                    self.taiTatCa()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa xóa được", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    private func hienThongBao(tieuDe: String, noiDung: String) {
        hienHopThongBaoDMX(tieuDe: tieuDe, noiDung: noiDung, nutDong: "Đóng")
    }
}
