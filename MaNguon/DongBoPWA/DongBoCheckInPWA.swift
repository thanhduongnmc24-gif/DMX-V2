import UIKit
import MapKit
import CoreLocation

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
        let webSsoUrl: String?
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
                        webSsoUrl: data.webSsoUrl,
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
                    let nguoiDuyet = ph.nguoiChotTuyen ?? "Admin"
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
