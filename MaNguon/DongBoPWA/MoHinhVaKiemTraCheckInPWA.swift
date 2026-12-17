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
    let webSsoUrl: String?
    let choChotTuyenToRoi: Bool?
    let nguoiChotTuyen: String?
    let soBanNhapChoDuyet: Int
    let keHoachTrenWeb: KeHoachMaTranTuan?
    let nguoiCapNhatTrenWeb: String?
}
