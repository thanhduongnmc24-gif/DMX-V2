import UIKit
import Security

struct PhienDangNhapDMX: Codable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Int
    var userId: String?
    var tenDangNhap: String
    var laAdmin: Bool?
    var choDungBot: Bool?
    var choXemThiDuaTinh: Bool?
    var choXemDonHangXa: Bool?
    var choChotTuyenToRoi: Bool?
    var choDungWeb: Bool?
    var choGiaoViec: Bool?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresAt = "expires_at"
        case userId = "user_id"
        case tenDangNhap = "ten_dang_nhap"
        case laAdmin = "la_admin"
        case choDungBot = "cho_dung_bot"
        case choXemThiDuaTinh = "cho_xem_thi_dua_tinh"
        case choXemDonHangXa = "cho_xem_don_hang_xa"
        case choChotTuyenToRoi = "cho_chot_tuyen_to_roi"
        case choDungWeb = "cho_dung_web"
        case choGiaoViec = "cho_giao_viec"
    }
}

struct ThongTinTaiKhoanDMX: Codable, Hashable, Identifiable {
    var id: String
    var tenDangNhap: String
    var email: String
    var laAdmin: Bool
    var choDungBot: Bool?
    var choXemThiDuaTinh: Bool?
    var choXemDonHangXa: Bool?
    var choChotTuyenToRoi: Bool?
    var choDungWeb: Bool?
    var choGiaoViec: Bool?
    var ngayTao: String
    var dangNhapCuoi: String
    var duLieuGanNhat: String?
    var duLieuGanNhatIso: String?
    var soNgayDuLieu: Int?

    var coPhatSinhDuLieu: Bool {
        let s = (duLieuGanNhat ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return !s.isEmpty && s != "--"
    }

    var hienThiDuLieuGanNhat: String {
        coPhatSinhDuLieu ? (duLieuGanNhat ?? "--") : "Chưa phát sinh"
    }

    var soNgayTuLanDungGanNhat: Int? {
        guard coPhatSinhDuLieu else { return nil }
        var ngayTimDuoc: Date?
        if let iso = duLieuGanNhatIso?.trimmingCharacters(in: .whitespacesAndNewlines), !iso.isEmpty {
            let fmtFrac = ISO8601DateFormatter()
            fmtFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = fmtFrac.date(from: iso) {
                ngayTimDuoc = d
            } else {
                let fmtPlain = ISO8601DateFormatter()
                fmtPlain.formatOptions = [.withInternetDateTime]
                ngayTimDuoc = fmtPlain.date(from: iso)
            }
        }
        if ngayTimDuoc == nil, let ngayVN = duLieuGanNhat {
            ngayTimDuoc = TienIchNgay.hienThiNgay.date(from: ngayVN)
        }
        guard let ngayDL = ngayTimDuoc else { return nil }
        let homNay = TienIchNgay.lich.startOfDay(for: Date())
        let ngayStart = TienIchNgay.lich.startOfDay(for: ngayDL)
        let delta = TienIchNgay.lich.dateComponents([.day], from: ngayStart, to: homNay).day
        return delta.map { max(0, $0) }
    }

    var laAdminGoc: Bool {
        tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == DichVuDongBo.taiKhoanAdminGoc
    }

    var duocDungBotLine: Bool {
        laAdminGoc || (choDungBot ?? laAdmin)
    }

    var duocXemThiDuaTinh: Bool {
        laAdminGoc || (choXemThiDuaTinh ?? laAdmin)
    }

    var duocXemDonHangXa: Bool {
        laAdminGoc || (choXemDonHangXa ?? laAdmin)
    }

    var duocChotTuyenToRoi: Bool {
        if let q = choChotTuyenToRoi { return q }
        return laAdminGoc
    }

    var duocDungWeb: Bool {
        laAdminGoc || (choDungWeb == true)
    }

    var duocGiaoViec: Bool {
        laAdminGoc || (choGiaoViec == true)
    }
}

private struct LoiMayChu: Codable { var loi: String? }

private struct DuLieuDamMay: Codable {
    var caiDat: CaiDatDMX?
    var cacNgay: [String: DuLieuNgayDMX]?
}

private struct GoiDayDuLieuDMX: Encodable {
    var sieu_thi_id: String
    var cai_dat: CaiDatDMX?
    var cac_ngay: [String: DuLieuNgayDMX]?
}

private struct ThongTinMeDMX: Decodable {
    var id: String
    var tenDangNhap: String?
    var email: String?
    var laAdmin: Bool?
    var choDungBot: Bool?
    var choXemThiDuaTinh: Bool?
    var choXemDonHangXa: Bool?
    var choChotTuyenToRoi: Bool?
    var choDungWeb: Bool?
    var choGiaoViec: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case tenDangNhap = "ten_dang_nhap"
        case email
        case laAdmin = "la_admin"
        case choDungBot = "cho_dung_bot"
        case choXemThiDuaTinh = "cho_xem_thi_dua_tinh"
        case choXemDonHangXa = "cho_xem_don_hang_xa"
        case choChotTuyenToRoi = "cho_chot_tuyen_to_roi"
        case choDungWeb = "cho_dung_web"
        case choGiaoViec = "cho_giao_viec"
    }
}

private struct PhanHoiDoiMatKhauDMX: Decodable {
    var ok: Bool?
    var accessToken: String?
    var refreshToken: String?
    var expiresAt: Int?
    var userId: String?
    var tenDangNhap: String?
    var laAdmin: Bool?
    var choDungBot: Bool?
    var choXemThiDuaTinh: Bool?
    var choXemDonHangXa: Bool?
    var choChotTuyenToRoi: Bool?
    var choDungWeb: Bool?
    var choGiaoViec: Bool?

    enum CodingKeys: String, CodingKey {
        case ok
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresAt = "expires_at"
        case userId = "user_id"
        case tenDangNhap = "ten_dang_nhap"
        case laAdmin = "la_admin"
        case choDungBot = "cho_dung_bot"
        case choXemThiDuaTinh = "cho_xem_thi_dua_tinh"
        case choXemDonHangXa = "cho_xem_don_hang_xa"
        case choChotTuyenToRoi = "cho_chot_tuyen_to_roi"
        case choDungWeb = "cho_dung_web"
        case choGiaoViec = "cho_giao_viec"
    }
}

private struct PhanHoiLienKetLine: Codable {
    var ok: Bool?
    var tenDangNhap: String?
    var thongBao: String?
}

struct BanTinSangDMX: Codable {
    var ngay: String
    var tieuDe: String
    var noiDung: String
    var tomTat: String?
    var nguon: String?
    var soTin: Int?
    var taoLuc: String?
    var ngayCapNhat: String?

    enum CodingKeys: String, CodingKey {
        case ngay
        case tieuDe = "tieu_de"
        case noiDung = "noi_dung"
        case tomTat = "tom_tat"
        case nguon
        case soTin = "so_tin"
        case taoLuc = "tao_luc"
        case ngayCapNhat = "ngay_cap_nhat"
    }
}

struct BaoCaoAIVPSDMX: Codable {
    var id: String
    var loai: String
    var nguoiDungId: String?
    var sieuThiId: String?
    var tenSieuThi: String?
    var ngay: String
    var fingerprint: String?
    var status: String
    var tieuDe: String?
    var noiDung: String?
    var tomTat: String?
    var nguon: String?
    var soTin: Int?
    var loi: String?
    var daXem: Int?
    var ngayTao: String?
    var ngayCapNhat: String?

    enum CodingKeys: String, CodingKey {
        case id
        case loai
        case nguoiDungId = "nguoi_dung_id"
        case sieuThiId = "sieu_thi_id"
        case tenSieuThi = "ten_sieu_thi"
        case ngay
        case fingerprint
        case status
        case tieuDe = "tieu_de"
        case noiDung = "noi_dung"
        case tomTat = "tom_tat"
        case nguon
        case soTin = "so_tin"
        case loi
        case daXem = "da_xem"
        case ngayTao = "ngay_tao"
        case ngayCapNhat = "ngay_cap_nhat"
    }
}

private struct PhanHoiBanTinSangDMX: Decodable {
    var ok: Bool?
    var briefing: BanTinSangDMX?
    var activeJob: BaoCaoAIVPSDMX?
    var job: BaoCaoAIVPSDMX?
    var queued: Bool?
    var ngayHomNay: String?
    var laHomNay: Bool?

    enum CodingKeys: String, CodingKey {
        case ok
        case briefing
        case activeJob = "active_job"
        case job
        case queued
        case ngayHomNay = "ngay_hom_nay"
        case laHomNay = "la_hom_nay"
    }
}

private struct PhanHoiGuiBaoCaoAIVPS: Decodable {
    var ok: Bool?
    var queued: Bool?
    var cached: Bool?
    var job: BaoCaoAIVPSDMX?
}

private struct PhanHoiBaoCaoAIMoiNhatVPS: Decodable {
    var ok: Bool?
    var latestDone: BaoCaoAIVPSDMX?
    var activeJob: BaoCaoAIVPSDMX?

    enum CodingKeys: String, CodingKey {
        case ok
        case latestDone = "latest_done"
        case activeJob = "active_job"
    }
}

private struct PhanHoiBaoCaoAIChuaXemVPS: Decodable {
    var ok: Bool?
    var job: BaoCaoAIVPSDMX?
    var pendingCount: Int?

    enum CodingKeys: String, CodingKey {
        case ok
        case job
        case pendingCount = "pending_count"
    }
}

struct NhomLineDMX: Codable, Hashable {
    var lineGroupId: String
    var tenNhom: String
    var dangHoatDong: Bool
    var batNhacPhanHoi: Bool?
    var soPhutCho: Int?
    enum CodingKeys: String, CodingKey {
        case lineGroupId = "line_group_id"
        case tenNhom = "ten_nhom"
        case dangHoatDong = "dang_hoat_dong"
        case batNhacPhanHoi = "bat_nhac_phan_hoi"
        case soPhutCho = "so_phut_cho"
    }
}

struct LichGuiBaoCaoDMX: Codable, Hashable, Identifiable {
    static let tienToVanBanTuyChinh = "dmx_text_v1:"
    static let maNoiDungTongQuanDauCa = "__TONG_QUAN_DAU_CA__"
    static let maTongQuanDauCa = "\(tienToVanBanTuyChinh)\(maNoiDungTongQuanDauCa)"
    static let gioiHanKyTuVanBan = 5000

    var id: String
    var lineGroupId: String
    var gio: String
    var cacThu: [Int]
    var cacNoiDung: [String]
    var kieuGui: String?
    var dangHoatDong: Bool
    var sieuThiId: String? = nil

    static func maHoaVanBanTuyChinh(_ vanBan: String) -> String {
        return "\(tienToVanBanTuyChinh)\(vanBan)"
    }

    var noiDungVanBanTuyChinh: String? {
        guard let dau = cacNoiDung.first, dau.hasPrefix(Self.tienToVanBanTuyChinh) else { return nil }
        return String(dau.dropFirst(Self.tienToVanBanTuyChinh.count))
    }

    var laTongQuanDauCa: Bool {
        noiDungVanBanTuyChinh?.trimmingCharacters(in: .whitespacesAndNewlines) == Self.maNoiDungTongQuanDauCa
    }

    enum CodingKeys: String, CodingKey {
        case id
        case lineGroupId = "line_group_id"
        case gio
        case cacThu = "cac_thu"
        case cacNoiDung = "cac_noi_dung"
        case kieuGui = "kieu_gui"
        case dangHoatDong = "dang_hoat_dong"
        case sieuThiId = "sieu_thi_id"
    }
}

private struct PhanHoiDanhSachSieuThi: Codable {
    var sieuThi: [SieuThiDMX]
    var sieuThiDangChon: String?
}

private struct YeuCauSieuThi: Codable {
    var hanhDong: String
    var sieuThiId: String?
    var maSieuThi: String?
    var tenSieuThi: String?
}

private struct PhanHoiMaGanNhom: Codable { var ok: Bool?; var ma: String; var soPhut: Int }
private struct PhanHoiDanhSachNhom: Codable {
    var nhom: [NhomLineDMX]
    var lich: [LichGuiBaoCaoDMX]
    var choDungBot: Bool?
    enum CodingKeys: String, CodingKey {
        case nhom
        case lich
        case choDungBot = "cho_dung_bot"
    }
}
private struct PhanHoiThaoTacNhom: Codable { var ok: Bool?; var lich: LichGuiBaoCaoDMX? }

struct PhienTaiAnhBaoCaoDMX {
    var signedURL: URL
    var duongDanLuuTru: String
}

final class DichVuDongBo {
    static let dungChung = DichVuDongBo()
    static let taiKhoanAdminGoc = "duongnt"

    /// Toàn bộ xác thực, cơ sở dữ liệu (Cloudflare D1) và kho ảnh báo cáo (Cloudflare R2) chạy qua Cloudflare Worker duy nhất.
    private let diaChiWorker = URL(string: "https://dmx-line-bot.thanhduongnmc24.workers.dev")!

    private let khoaKeychain = "com.thanhduong.tonghopdmx.phien-dang-nhap"
    private let hangDoi = DispatchQueue(label: "com.thanhduong.tonghopdmx.dongbo", qos: .utility)
    private let hangDoiDocSieuThi = DispatchQueue(label: "com.thanhduong.tonghopdmx.sieuthi", qos: .userInitiated)
    private let khoaTrangThai = NSLock()
    private(set) var phien: PhienDangNhapDMX?

    /// Phiên mạng chạy nền độc lập, ưu tiên thấp (.utility) để không bao giờ làm khựng giao diện người dùng.
    private lazy var phienMang: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 18
        cfg.timeoutIntervalForResource = 35
        cfg.waitsForConnectivity = false
        let opQueue = OperationQueue()
        opQueue.name = "com.thanhduong.tonghopdmx.network"
        opQueue.qualityOfService = .utility
        opQueue.maxConcurrentOperationCount = 3
        return URLSession(configuration: cfg, delegate: nil, delegateQueue: opQueue)
    }()

    // Bộ đệm gom nhóm & chống dội (debounce) khi đồng bộ dữ liệu lên Cloudflare D1
    private var cacNgayChoDay: [String: DuLieuNgayDMX] = [:]
    private var caiDatChoDay: CaiDatDMX?
    private var congViecDayNen: DispatchWorkItem?
    private var dangTaiDuLieu: Bool = false
    private var sieuThiDangTai: String = ""
    private var maLanTaiDuLieu = UUID()
    private var daXacMinhPhienTrongLanMo: Bool = false

    private static let khoaCacheDanhSachSieuThi = "dmx.danh-sach-sieu-thi-cache.v1"

    var daDangNhap: Bool { phien != nil }
    private(set) var danhSachSieuThi: [SieuThiDMX] = [] {
        didSet {
            if let data = try? JSONEncoder().encode(danhSachSieuThi) {
                UserDefaults.standard.set(data, forKey: Self.khoaCacheDanhSachSieuThi)
            }
        }
    }
    var sieuThiDangChonId: String { BoNhoSieuThiDMX.idDangChon }
    var sieuThiDangChon: SieuThiDMX? { danhSachSieuThi.first { $0.id == sieuThiDangChonId } }
    var tenDangNhap: String { phien?.tenDangNhap ?? "" }
    var laAdmin: Bool {
        let ten = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ten == Self.taiKhoanAdminGoc { return true }
        return phien?.laAdmin == true
    }
    var choDungBot: Bool {
        guard daDangNhap else { return false }
        let ten = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ten == Self.taiKhoanAdminGoc { return true }
        return phien?.choDungBot == true
    }
    var choXemThiDuaTinh: Bool {
        guard daDangNhap else { return false }
        let ten = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ten == Self.taiKhoanAdminGoc { return true }
        if let quyen = phien?.choXemThiDuaTinh { return quyen }
        return laAdmin
    }
    var choXemDonHangXa: Bool {
        guard daDangNhap else { return false }
        let ten = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ten == Self.taiKhoanAdminGoc { return true }
        if let quyen = phien?.choXemDonHangXa { return quyen }
        return laAdmin
    }
    /// Mỗi tài khoản được bật quyền Web vệ tinh sở hữu 1 cụm Web độc lập (?w=<username>) và tự chốt tuyến của riêng mình
    var choDungWeb: Bool {
        guard daDangNhap else { return false }
        let ten = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ten == Self.taiKhoanAdminGoc { return true }
        return phien?.choDungWeb == true
    }

    var maCumWebVeTinh: String {
        let tenHienTai = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789._-")
        if tenHienTai == Self.taiKhoanAdminGoc,
           sieuThiDangChon?.laCuaMinh == false,
           let chu = sieuThiDangChon?.chuTaiKhoan?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            let chuSach = String(chu.unicodeScalars.filter { allowed.contains($0) })
            if !chuSach.isEmpty {
                return String(chuSach.prefix(48))
            }
        }
        let filtered = String(tenHienTai.unicodeScalars.filter { allowed.contains($0) })
        return filtered.isEmpty ? Self.taiKhoanAdminGoc : String(filtered.prefix(48))
    }

    var choChotTuyenToRoi: Bool {
        guard daDangNhap else { return false }
        if choDungWeb { return true }
        if let quyen = phien?.choChotTuyenToRoi { return quyen }
        let ten = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return ten == Self.taiKhoanAdminGoc
    }

    func capNhatQuyenChotTuyenTuServer(_ duocChot: Bool) {
        guard var p = phien else { return }
        if p.choChotTuyenToRoi != duocChot {
            p.choChotTuyenToRoi = duocChot
            phien = p
            luuKeychain(p)
        }
    }

    func capNhatQuyenDungWebTuServer(_ duocDungWeb: Bool) {
        guard var p = phien else { return }
        if p.choDungWeb != duocDungWeb {
            p.choDungWeb = duocDungWeb
            phien = p
            luuKeychain(p)
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
            }
        }
    }

    func coQuyenMoMuc(_ muc: MucMenuChinh) -> Bool {
        switch muc {
        case .thiDuaTinh:
            return choXemThiDuaTinh
        case .donHangDiaChi:
            return choXemDonHangXa
        default:
            return true
        }
    }

    private init() {
        phien = docKeychain()
        if let cacheData = UserDefaults.standard.data(forKey: Self.khoaCacheDanhSachSieuThi),
           let dsCache = try? JSONDecoder().decode([SieuThiDMX].self, from: cacheData) {
            danhSachSieuThi = dsCache
        }
        if var p = phien, p.tenDangNhap.lowercased() == Self.taiKhoanAdminGoc,
           (p.laAdmin != true || p.choDungBot != true || p.choXemThiDuaTinh != true || p.choXemDonHangXa != true || p.choDungWeb != true) {
            p.laAdmin = true
            p.choDungBot = true
            p.choXemThiDuaTinh = true
            p.choXemDonHangXa = true
            p.choDungWeb = true
            phien = p
            luuKeychain(p)
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(dayNgayKhiUngDungAn),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
    }

    @objc private func dayNgayKhiUngDungAn() {
        hangDoi.async { [weak self] in
            guard let self else { return }
            self.congViecDayNen?.cancel()
            self.congViecDayNen = nil
            self.thucThiDayDuLieuGomNhom()
        }
    }

    func chuanHoaTenDangNhap(_ tenDangNhap: String) -> String {
        tenDangNhap
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "[^a-z0-9._-]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }

    // MARK: - 1. Đăng nhập & Phiên JWT (Cloudflare Worker + D1)

    func dangNhap(tenDangNhap: String, matKhau: String, hoanTat: @escaping (Result<Void, Error>) -> Void) {
        let tenChuan = chuanHoaTenDangNhap(tenDangNhap)
        let payload: [String: String] = [
            "ten_dang_nhap": tenChuan,
            "mat_khau": matKhau
        ]
        var req = URLRequest(url: diaChiWorker.appendingPathComponent("/api/dmx/auth/login"))
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = try? JSONEncoder().encode(payload)

        phienMang.dataTask(with: req) { [weak self] data, response, error in
            guard let self else { return }
            if let error {
                DispatchQueue.main.async { hoanTat(.failure(error)) }
                return
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let duLieu = data ?? Data()
            guard (200..<300).contains(status) else {
                let msg = (try? JSONDecoder().decode(LoiMayChu.self, from: duLieu).loi)
                    ?? "Tên đăng nhập hoặc mật khẩu chưa đúng."
                DispatchQueue.main.async { hoanTat(.failure(NSError.dmx(msg))) }
                return
            }
            do {
                var phienMoi = try JSONDecoder().decode(PhienDangNhapDMX.self, from: duLieu)
                if phienMoi.tenDangNhap.lowercased() == Self.taiKhoanAdminGoc {
                    phienMoi.laAdmin = true
                    phienMoi.choDungBot = true
                    phienMoi.choXemThiDuaTinh = true
                    phienMoi.choXemDonHangXa = true
                }
                self.phien = phienMoi
                self.luuKeychain(phienMoi)
                self.khoaTrangThai.lock()
                self.daXacMinhPhienTrongLanMo = true
                self.khoaTrangThai.unlock()
                DispatchQueue.main.async { hoanTat(.success(())) }
            } catch {
                DispatchQueue.main.async { hoanTat(.failure(NSError.dmx("Phản hồi đăng nhập từ máy chủ không hợp lệ."))) }
            }
        }.resume()
    }

    func dangKy(tenDangNhap: String, matKhau: String, hoanTat: @escaping (Result<Void, Error>) -> Void) {
        let tenChuan = chuanHoaTenDangNhap(tenDangNhap)
        let laAdminGoc = (tenChuan == Self.taiKhoanAdminGoc)
        adminTaoTaiKhoanMoi(tenDangNhap: tenChuan, matKhau: matKhau, laAdmin: laAdminGoc) { [weak self] kq in
            switch kq {
            case .success:
                self?.dangNhap(tenDangNhap: tenChuan, matKhau: matKhau, hoanTat: hoanTat)
            case .failure(let loi):
                hoanTat(.failure(loi))
            }
        }
    }

    func dangXuat() {
        khoaTrangThai.lock()
        cacNgayChoDay.removeAll()
        caiDatChoDay = nil
        congViecDayNen?.cancel()
        congViecDayNen = nil
        daXacMinhPhienTrongLanMo = false
        khoaTrangThai.unlock()

        phien = nil
        danhSachSieuThi = []
        xoaKeychain()
        KhoDuLieu.dungChung.datLaiSauDangXuat()
    }

    // MARK: - 2. Quản lý Tài khoản & Phân quyền Admin (Cloudflare Worker + D1)

    func thucHienKhoiTaoAdminVaXoaTaiKhoanCuNeuCan(batBuoc: Bool = false, hoanTat: (() -> Void)? = nil) {
        guard daDangNhap else {
            hoanTat?()
            return
        }
        khoaTrangThai.lock()
        if daXacMinhPhienTrongLanMo && !batBuoc {
            khoaTrangThai.unlock()
            hoanTat?()
            return
        }
        daXacMinhPhienTrongLanMo = true
        khoaTrangThai.unlock()

        truyVanUserIdTuMayChu { _ in
            hoanTat?()
        }
    }

    func layDanhSachTaiKhoan(hoanTat: @escaping (Result<[ThongTinTaiKhoanDMX], Error>) -> Void) {
        struct PhanHoiDS: Decodable { var users: [ThongTinTaiKhoanDMX] }
        guiWorkerDMX(path: "/api/dmx/admin/users", method: "GET") { (kq: Result<PhanHoiDS, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res): hoanTat(.success(res.users.filter { !$0.laAdminGoc }))
                case .failure(let loi): hoanTat(.failure(loi))
                }
            }
        }
    }

    func adminTaoTaiKhoanMoi(
        tenDangNhap: String,
        matKhau: String,
        laAdmin: Bool,
        hoanTat: @escaping (Result<ThongTinTaiKhoanDMX, Error>) -> Void
    ) {
        let tenChuan = chuanHoaTenDangNhap(tenDangNhap)
        guard tenChuan.range(of: "^[a-z0-9][a-z0-9._-]{2,39}$", options: .regularExpression) != nil else {
            hoanTat(.failure(NSError.dmx("Tên đăng nhập gồm 3–40 ký tự: chữ thường, số, dấu chấm, gạch ngang hoặc gạch dưới.")))
            return
        }
        guard matKhau.count >= 6 else {
            hoanTat(.failure(NSError.dmx("Mật khẩu cần có ít nhất 6 ký tự.")))
            return
        }

        let quyenAdmin = (tenChuan == Self.taiKhoanAdminGoc) ? true : laAdmin
        let payload: [String: Any] = [
            "ten_dang_nhap": tenChuan,
            "mat_khau": matKhau,
            "la_admin": quyenAdmin
        ]
        struct PhanHoiTao: Decodable { var user: ThongTinTaiKhoanDMX }
        guiWorkerDMX(path: "/api/dmx/admin/users", method: "POST", bodyDict: payload) { (kq: Result<PhanHoiTao, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res): hoanTat(.success(res.user))
                case .failure(let loi): hoanTat(.failure(loi))
                }
            }
        }
    }

    func adminDoiMatKhau(
        userId: String,
        tenDangNhap: String,
        matKhauMoi: String,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        guard matKhauMoi.count >= 6 else {
            hoanTat(.failure(NSError.dmx("Mật khẩu mới cần có ít nhất 6 ký tự.")))
            return
        }
        let payload: [String: Any] = [
            "user_id": userId,
            "ten_dang_nhap": tenDangNhap,
            "mat_khau_moi": matKhauMoi
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/admin/users", method: "PATCH", bodyDict: payload) { kq in
            DispatchQueue.main.async { hoanTat(kq) }
        }
    }

    func doiMatKhauCaNhan(matKhauCu: String, matKhauMoi: String, hoanTat: @escaping (Result<Void, Error>) -> Void) {
        guard !matKhauCu.isEmpty else {
            hoanTat(.failure(NSError.dmx("Vui lòng nhập mật khẩu hiện tại.")))
            return
        }
        guard matKhauMoi.count >= 6 else {
            hoanTat(.failure(NSError.dmx("Mật khẩu mới cần có ít nhất 6 ký tự.")))
            return
        }
        guiWorkerDMX(
            path: "/api/dmx/auth/password",
            method: "POST",
            bodyDict: ["mat_khau_cu": matKhauCu, "mat_khau_moi": matKhauMoi]
        ) { [weak self] (kq: Result<PhanHoiDoiMatKhauDMX, Error>) in
            guard let self else { return }
            switch kq {
            case .success(let res):
                if let access = res.accessToken, !access.isEmpty,
                   let refresh = res.refreshToken, !refresh.isEmpty {
                    let moi = PhienDangNhapDMX(
                        accessToken: access,
                        refreshToken: refresh,
                        expiresAt: res.expiresAt ?? (Int(Date().timeIntervalSince1970) + 7 * 86400),
                        userId: res.userId ?? self.phien?.userId,
                        tenDangNhap: res.tenDangNhap ?? self.tenDangNhap,
                        laAdmin: res.laAdmin ?? self.laAdmin,
                        choDungBot: res.choDungBot ?? self.choDungBot,
                        choXemThiDuaTinh: res.choXemThiDuaTinh ?? self.choXemThiDuaTinh,
                        choXemDonHangXa: res.choXemDonHangXa ?? self.choXemDonHangXa,
                        choChotTuyenToRoi: res.choChotTuyenToRoi ?? self.choChotTuyenToRoi,
                        choDungWeb: res.choDungWeb ?? self.choDungWeb
                    )
                    self.phien = moi
                    self.luuKeychain(moi)
                }
                DispatchQueue.main.async { hoanTat(.success(())) }
            case .failure(let loi):
                DispatchQueue.main.async { hoanTat(.failure(loi)) }
            }
        }
    }

    func adminDatQuyenAdmin(
        taiKhoan: ThongTinTaiKhoanDMX,
        laAdmin: Bool,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        if taiKhoan.laAdminGoc && !laAdmin {
            hoanTat(.failure(NSError.dmx("Tài khoản \"\(Self.taiKhoanAdminGoc)\" là Admin gốc của dự án, không thể gỡ quyền Admin.")))
            return
        }
        let quyenMoi = taiKhoan.laAdminGoc ? true : laAdmin
        let payload: [String: Any] = [
            "user_id": taiKhoan.id,
            "la_admin": quyenMoi
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/admin/users", method: "PATCH", bodyDict: payload) { [weak self] kq in
            guard let self else { return }
            var daDoiQuyenHienTai = false
            if case .success = kq,
               var p = self.phien,
               p.tenDangNhap.lowercased() == taiKhoan.tenDangNhap.lowercased() {
                p.laAdmin = quyenMoi
                if quyenMoi { p.choDungBot = true }
                p.choXemThiDuaTinh = quyenMoi
                p.choXemDonHangXa = quyenMoi
                self.phien = p
                self.luuKeychain(p)
                daDoiQuyenHienTai = true
            }
            DispatchQueue.main.async {
                if daDoiQuyenHienTai {
                    NotificationCenter.default.post(name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
                }
                hoanTat(kq)
            }
        }
    }

    func adminDatQuyenBotLine(
        taiKhoan: ThongTinTaiKhoanDMX,
        choDungBot: Bool,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        if taiKhoan.laAdminGoc && !choDungBot {
            hoanTat(.failure(NSError.dmx("Tài khoản \"\(Self.taiKhoanAdminGoc)\" là Admin gốc, không thể tắt quyền dùng Bot LINE.")))
            return
        }
        let quyenMoi = taiKhoan.laAdminGoc ? true : choDungBot
        let payload: [String: Any] = [
            "user_id": taiKhoan.id,
            "cho_dung_bot": quyenMoi
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/admin/users", method: "PATCH", bodyDict: payload) { [weak self] kq in
            guard let self else { return }
            if case .success = kq,
               var p = self.phien,
               p.tenDangNhap.lowercased() == taiKhoan.tenDangNhap.lowercased() {
                p.choDungBot = quyenMoi
                self.phien = p
                self.luuKeychain(p)
            }
            DispatchQueue.main.async { hoanTat(kq) }
        }
    }

    func adminDatQuyenThiDuaTinh(
        taiKhoan: ThongTinTaiKhoanDMX,
        choXemThiDuaTinh: Bool,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        if taiKhoan.laAdminGoc && !choXemThiDuaTinh {
            hoanTat(.failure(NSError.dmx("Tài khoản \"\(Self.taiKhoanAdminGoc)\" là Admin gốc, không thể tắt tab Thi đua Tỉnh (VTB).")))
            return
        }
        let quyenMoi = taiKhoan.laAdminGoc ? true : choXemThiDuaTinh
        let payload: [String: Any] = [
            "user_id": taiKhoan.id,
            "cho_xem_thi_dua_tinh": quyenMoi
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/admin/users", method: "PATCH", bodyDict: payload) { [weak self] kq in
            guard let self else { return }
            var daDoiQuyenHienTai = false
            if case .success = kq,
               var p = self.phien,
               p.tenDangNhap.lowercased() == taiKhoan.tenDangNhap.lowercased() {
                p.choXemThiDuaTinh = quyenMoi
                self.phien = p
                self.luuKeychain(p)
                daDoiQuyenHienTai = true
            }
            DispatchQueue.main.async {
                if daDoiQuyenHienTai {
                    NotificationCenter.default.post(name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
                }
                hoanTat(kq)
            }
        }
    }

    func adminDatQuyenDonHangXa(
        taiKhoan: ThongTinTaiKhoanDMX,
        choXemDonHangXa: Bool,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        if taiKhoan.laAdminGoc && !choXemDonHangXa {
            hoanTat(.failure(NSError.dmx("Tài khoản \"\(Self.taiKhoanAdminGoc)\" là Admin gốc, không thể tắt tab Đơn hàng theo Xã.")))
            return
        }
        let quyenMoi = taiKhoan.laAdminGoc ? true : choXemDonHangXa
        let payload: [String: Any] = [
            "user_id": taiKhoan.id,
            "cho_xem_don_hang_xa": quyenMoi
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/admin/users", method: "PATCH", bodyDict: payload) { [weak self] kq in
            guard let self else { return }
            var daDoiQuyenHienTai = false
            if case .success = kq,
               var p = self.phien,
               p.tenDangNhap.lowercased() == taiKhoan.tenDangNhap.lowercased() {
                p.choXemDonHangXa = quyenMoi
                self.phien = p
                self.luuKeychain(p)
                daDoiQuyenHienTai = true
            }
            DispatchQueue.main.async {
                if daDoiQuyenHienTai {
                    NotificationCenter.default.post(name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
                }
                hoanTat(kq)
            }
        }
    }

    func adminDatQuyenDungWeb(
        taiKhoan: ThongTinTaiKhoanDMX,
        choDungWeb: Bool,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        if taiKhoan.laAdminGoc && !choDungWeb {
            hoanTat(.failure(NSError.dmx("Tài khoản \"\(Self.taiKhoanAdminGoc)\" là Admin gốc, không thể tắt quyền dùng Web vệ tinh.")))
            return
        }
        let quyenMoi = taiKhoan.laAdminGoc ? true : choDungWeb
        let payload: [String: Any] = [
            "user_id": taiKhoan.id,
            "cho_dung_web": quyenMoi
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/admin/users", method: "PATCH", bodyDict: payload) { [weak self] kq in
            guard let self else { return }
            var daDoiQuyenHienTai = false
            if case .success = kq,
               var p = self.phien,
               p.tenDangNhap.lowercased() == taiKhoan.tenDangNhap.lowercased() {
                p.choDungWeb = quyenMoi
                self.phien = p
                self.luuKeychain(p)
                daDoiQuyenHienTai = true
            }
            DispatchQueue.main.async {
                if daDoiQuyenHienTai {
                    NotificationCenter.default.post(name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
                }
                hoanTat(kq)
            }
        }
    }

    func adminDatQuyenGiaoViec(
        taiKhoan: ThongTinTaiKhoanDMX,
        choGiaoViec: Bool,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        if taiKhoan.laAdminGoc && !choGiaoViec {
            hoanTat(.failure(NSError.dmx("Tài khoản \"\(Self.taiKhoanAdminGoc)\" là Admin gốc, không thể tắt quyền Giao việc.")))
            return
        }
        let quyenMoi = taiKhoan.laAdminGoc ? true : choGiaoViec
        let payload: [String: Any] = [
            "user_id": taiKhoan.id,
            "cho_giao_viec": quyenMoi
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/admin/users", method: "PATCH", bodyDict: payload) { kq in
            DispatchQueue.main.async { hoanTat(kq) }
        }
    }

    func adminGiaoQuyenChotTuyenToRoi(
        taiKhoan: ThongTinTaiKhoanDMX,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        let payload: [String: Any] = [
            "user_id": taiKhoan.id,
            "cho_chot_tuyen_to_roi": true
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/admin/users", method: "PATCH", bodyDict: payload) { [weak self] kq in
            guard let self else { return }
            if case .success = kq, var p = self.phien {
                let laChinhMinh = p.tenDangNhap.lowercased() == taiKhoan.tenDangNhap.lowercased()
                p.choChotTuyenToRoi = laChinhMinh
                self.phien = p
                self.luuKeychain(p)
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
                }
            }
            DispatchQueue.main.async {
                hoanTat(kq)
            }
        }
    }

    func adminXoaTaiKhoan(
        taiKhoan: ThongTinTaiKhoanDMX,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        if taiKhoan.laAdminGoc {
            hoanTat(.failure(NSError.dmx("Không thể xoá tài khoản Admin gốc \"\(Self.taiKhoanAdminGoc)\".")))
            return
        }
        guiWorkerDMXKhongCanDuLieu(
            path: "/api/dmx/admin/users",
            queryItems: [URLQueryItem(name: "user_id", value: taiKhoan.id)],
            method: "DELETE"
        ) { kq in
            DispatchQueue.main.async { hoanTat(kq) }
        }
    }

    func adminXoaTatCaTaiKhoanKhacGiuDuongnt(hoanTat: @escaping (Result<Int, Error>) -> Void) {
        struct PhanHoiDonDep: Decodable { var soDaXoa: Int? }
        guiWorkerDMX(path: "/api/dmx/admin/cleanup-users", method: "POST") { (kq: Result<PhanHoiDonDep, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res): hoanTat(.success(res.soDaXoa ?? 0))
                case .failure(let loi): hoanTat(.failure(loi))
                }
            }
        }
    }

    // MARK: - 3. Tải dữ liệu đồng bộ từ Cloudflare D1 (xử lý gộp trên luồng nền, tránh đơ máy)

    func taiDuLieu(hoanTat: ((Result<Void, Error>) -> Void)? = nil) {
        let sieuThiLucBatDau = BoNhoSieuThiDMX.idDangChon
        khoaTrangThai.lock()
        if dangTaiDuLieu && sieuThiDangTai == sieuThiLucBatDau {
            khoaTrangThai.unlock()
            hoanTat?(.success(()))
            return
        }
        let maLanTai = UUID()
        maLanTaiDuLieu = maLanTai
        sieuThiDangTai = sieuThiLucBatDau
        dangTaiDuLieu = true
        khoaTrangThai.unlock()

        let ketThucTai: (Result<Void, Error>) -> Void = { [weak self] kq in
            guard let self else { return }
            self.khoaTrangThai.lock()
            let laLanMoiNhat = self.maLanTaiDuLieu == maLanTai
            if laLanMoiNhat {
                self.dangTaiDuLieu = false
                self.sieuThiDangTai = ""
            }
            self.khoaTrangThai.unlock()
            guard laLanMoiNhat else { return }
            DispatchQueue.main.async {
                hoanTat?(kq)
            }
        }

        thucHienKhoiTaoAdminVaXoaTaiKhoanCuNeuCan { [weak self] in
            guard let self else { return }
            guard self.daDangNhap, !sieuThiLucBatDau.isEmpty else {
                ketThucTai(.success(()))
                return
            }
            self.guiWorkerDMX(
                path: "/api/dmx/data",
                queryItems: [URLQueryItem(name: "sid", value: sieuThiLucBatDau)],
                method: "GET",
                sieuThiId: sieuThiLucBatDau
            ) { [weak self] (kq: Result<DuLieuDamMay, Error>) in
                guard let self else { return }
                self.hangDoi.async {
                    self.khoaTrangThai.lock()
                    let conHieuLuc = self.maLanTaiDuLieu == maLanTai && BoNhoSieuThiDMX.idDangChon == sieuThiLucBatDau
                    self.khoaTrangThai.unlock()
                    guard conHieuLuc else {
                        ketThucTai(.success(()))
                        return
                    }

                    switch kq {
                    case .failure(let loi):
                        ketThucTai(.failure(loi))
                    case .success(let duLieuDamMay):
                        var cdCuoi = duLieuDamMay.caiDat
                        var ngayCuoi = duLieuDamMay.cacNgay ?? [:]

                        // Giữ nguyên các dữ liệu mới vừa quét/điền ở local đang chờ đẩy lên Cloudflare D1
                        self.khoaTrangThai.lock()
                        if let cdMoiLocal = self.caiDatChoDay {
                            cdCuoi = cdMoiLocal
                        }
                        for (kLocal, vLocal) in self.cacNgayChoDay {
                            ngayCuoi[kLocal] = vLocal
                        }
                        self.khoaTrangThai.unlock()

                        if cdCuoi != nil || !ngayCuoi.isEmpty {
                            KhoDuLieu.dungChung.nhapDuLieuDamMay(caiDat: cdCuoi, cacNgay: ngayCuoi)
                            DispatchQueue.main.async {
                                NotificationCenter.default.post(name: .duLieuDMXDaDongBo, object: nil)
                            }
                        }
                        ketThucTai(.success(()))
                    }
                }
            }
        }
    }

    // MARK: - 4. Đẩy dữ liệu ngày & cài đặt lên Cloudflare D1 (gom nhóm & chống dội trên luồng nền)

    func dayDuLieuNgay(_ duLieu: DuLieuNgayDMX) {
        guard daDangNhap else { return }
        khoaTrangThai.lock()
        cacNgayChoDay[duLieu.khoaNgay] = duLieu
        khoaTrangThai.unlock()
        lenLichDayDuLieuNen()
    }

    func dayCaiDat(_ caiDat: CaiDatDMX) {
        guard daDangNhap else { return }
        khoaTrangThai.lock()
        caiDatChoDay = caiDat
        khoaTrangThai.unlock()
        lenLichDayDuLieuNen()
    }

    /// Gom các thay đổi rất gần nhau trong 0.25 giây; dữ liệu mới sẵn sàng cho Bot gần như tức thời.
    private func lenLichDayDuLieuNen() {
        hangDoi.async { [weak self] in
            guard let self else { return }
            self.congViecDayNen?.cancel()
            let cv = DispatchWorkItem { [weak self] in
                self?.thucThiDayDuLieuGomNhom()
            }
            self.congViecDayNen = cv
            self.hangDoi.asyncAfter(deadline: .now() + 0.25, execute: cv)
        }
    }

    private func thucThiDayDuLieuGomNhom() {
        guard daDangNhap else { return }
        let sieuThiId = BoNhoSieuThiDMX.idDangChon
        guard !sieuThiId.isEmpty else { return }
        khoaTrangThai.lock()
        let dsNgayCanDay = cacNgayChoDay
        let cdCanDay = caiDatChoDay
        cacNgayChoDay.removeAll()
        caiDatChoDay = nil
        khoaTrangThai.unlock()

        guard cdCanDay != nil || !dsNgayCanDay.isEmpty else { return }

        let goi = GoiDayDuLieuDMX(
            sieu_thi_id: sieuThiId,
            cai_dat: cdCanDay,
            cac_ngay: dsNgayCanDay.isEmpty ? nil : dsNgayCanDay
        )
        guard let bodyData = try? JSONEncoder().encode(goi) else { return }
        guiWorkerDMXKhongCanDuLieu(
            path: "/api/dmx/data",
            method: "POST",
            bodyData: bodyData,
            sieuThiId: sieuThiId
        ) { _ in }
    }

    // MARK: - 5. Quản lý Siêu thị (Cloudflare D1)

    func taiDanhSachSieuThi(hoanTat: @escaping (Result<[SieuThiDMX], Error>) -> Void) {
        damBaoUserId { [weak self] uid in
            guard let self, let uid, !uid.isEmpty else {
                DispatchQueue.main.async { hoanTat(.failure(NSError.dmx("Hãy đăng nhập tài khoản DMX."))) }
                return
            }
            self.guiWorkerDMX(path: "/api/dmx/stores", method: "GET") { [weak self] (ketQua: Result<PhanHoiDanhSachSieuThi, Error>) in
                guard let self else { return }
                switch ketQua {
                case .success(let kq):
                    self.danhSachSieuThi = kq.sieuThi
                    let id = kq.sieuThiDangChon ?? kq.sieuThi.first?.id ?? ""
                    guard !id.isEmpty else {
                        DispatchQueue.main.async { hoanTat(.success(kq.sieuThi)) }
                        return
                    }
                    let idCu = BoNhoSieuThiDMX.idDangChon
                    self.chuyenDuLieuSieuThiTrenMay(tu: idCu, sang: id, danhSach: kq.sieuThi) {
                        DispatchQueue.main.async { hoanTat(.success(kq.sieuThi)) }
                    }
                case .failure(let loi):
                    DispatchQueue.main.async { hoanTat(.failure(loi)) }
                }
            }
        }
    }

    private func chuyenDuLieuSieuThiTrenMay(
        tu idCu: String,
        sang idMoi: String,
        danhSach: [SieuThiDMX],
        hoanTat: (() -> Void)? = nil
    ) {
        guard !idMoi.isEmpty else { hoanTat?(); return }
        let laMacDinh = danhSach.first { $0.id == idMoi }?.maSieuThi.uppercased() == "MAC_DINH"
        hangDoiDocSieuThi.async { [weak self] in
            KhoDuLieu.dungChung.chuyenSieuThiNhanh(tu: idCu, sang: idMoi, laMacDinh: laMacDinh)
            DispatchQueue.main.async {
                BoNhoSieuThiDMX.idDangChon = idMoi
                NotificationCenter.default.post(name: .sieuThiDMXDaThayDoi, object: idMoi)
                hoanTat?()
                self?.taiDuLieu()
            }
            for item in danhSach where item.id != idMoi {
                KhoDuLieu.dungChung.napTruocSieuThi(
                    id: item.id,
                    laMacDinh: item.maSieuThi.uppercased() == "MAC_DINH"
                )
            }
        }
    }

    func themSieuThi(ma: String, ten: String, hoanTat: @escaping (Result<[SieuThiDMX], Error>) -> Void) {
        let idCu = BoNhoSieuThiDMX.idDangChon
        thaoTacSieuThi(.init(hanhDong: "them", sieuThiId: nil, maSieuThi: ma, tenSieuThi: ten)) { [weak self] ketQua in
            if case .success(let ds) = ketQua, idCu != BoNhoSieuThiDMX.idDangChon {
                let idMoi = BoNhoSieuThiDMX.idDangChon
                self?.chuyenDuLieuSieuThiTrenMay(tu: idCu, sang: idMoi, danhSach: ds)
            }
            hoanTat(ketQua)
        }
    }

    func doiTenSieuThi(id: String, ma: String, ten: String, hoanTat: @escaping (Result<[SieuThiDMX], Error>) -> Void) {
        thaoTacSieuThi(.init(hanhDong: "doi_ten", sieuThiId: id, maSieuThi: ma, tenSieuThi: ten)) { ketQua in
            hoanTat(ketQua)
        }
    }

    func chonSieuThi(id: String, hoanTat: @escaping (Result<[SieuThiDMX], Error>) -> Void) {
        guard id != BoNhoSieuThiDMX.idDangChon else {
            hoanTat(.success(danhSachSieuThi))
            return
        }
        congViecDayNen?.cancel()
        thucThiDayDuLieuGomNhom()
        let idCu = BoNhoSieuThiDMX.idDangChon
        let dsHienTai = danhSachSieuThi
        chuyenDuLieuSieuThiTrenMay(tu: idCu, sang: id, danhSach: dsHienTai) {
            hoanTat(.success(dsHienTai))
        }
        thaoTacSieuThi(.init(hanhDong: "chon", sieuThiId: id, maSieuThi: nil, tenSieuThi: nil)) { [weak self] ketQua in
            if case .success(let ds) = ketQua { self?.danhSachSieuThi = ds }
        }
    }

    func laSieuThiCuaMinh(_ st: SieuThiDMX) -> Bool {
        if st.laCuaMinh == false { return false }
        if let chu = st.chuTaiKhoan?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !chu.isEmpty {
            let hienTai = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !hienTai.isEmpty && chu != hienTai { return false }
        }
        return true
    }

    func xoaSieuThi(id: String, hoanTat: @escaping (Result<[SieuThiDMX], Error>) -> Void) {
        if let st = danhSachSieuThi.first(where: { $0.id == id }) {
            guard laSieuThiCuaMinh(st) else {
                DispatchQueue.main.async {
                    hoanTat(.failure(NSError.dmx("Bạn chỉ có thể xóa siêu thị do chính mình quản lý. Không được phép xóa siêu thị của tài khoản khác.")))
                }
                return
            }
            let soCuaMinh = danhSachSieuThi.filter { laSieuThiCuaMinh($0) }.count
            if soCuaMinh <= 1 {
                DispatchQueue.main.async {
                    hoanTat(.failure(NSError.dmx("Tài khoản của bạn phải giữ lại ít nhất 1 siêu thị.")))
                }
                return
            }
        }
        let idCu = BoNhoSieuThiDMX.idDangChon
        thaoTacSieuThi(.init(hanhDong: "xoa", sieuThiId: id, maSieuThi: nil, tenSieuThi: nil)) { [weak self] ketQua in
            if case .success(let ds) = ketQua, idCu != BoNhoSieuThiDMX.idDangChon {
                let idMoi = BoNhoSieuThiDMX.idDangChon
                self?.chuyenDuLieuSieuThiTrenMay(tu: idCu, sang: idMoi, danhSach: ds)
            }
            hoanTat(ketQua)
        }
    }

    private func thaoTacSieuThi(_ body: YeuCauSieuThi, hoanTat: @escaping (Result<[SieuThiDMX], Error>) -> Void) {
        var payload: [String: Any] = ["hanhDong": body.hanhDong]
        if let sid = body.sieuThiId { payload["sieuThiId"] = sid }
        if let ma = body.maSieuThi { payload["maSieuThi"] = ma }
        if let ten = body.tenSieuThi { payload["tenSieuThi"] = ten }

        guiWorkerDMX(path: "/api/dmx/stores", method: "POST", bodyDict: payload) { [weak self] (kq: Result<PhanHoiDanhSachSieuThi, Error>) in
            guard let self else { return }
            DispatchQueue.main.async {
                switch kq {
                case .success(let ds):
                    self.danhSachSieuThi = ds.sieuThi
                    if let id = ds.sieuThiDangChon, !id.isEmpty {
                        BoNhoSieuThiDMX.idDangChon = id
                    }
                    hoanTat(.success(ds.sieuThi))
                case .failure(let loi):
                    hoanTat(.failure(loi))
                }
            }
        }
    }

    // MARK: - 6. Kết nối LINE Bot, Lịch gửi & Cloudflare R2

    func lienKetLine(ma: String, hoanTat: @escaping (Result<String, Error>) -> Void) {
        let maSach = ma.filter(\.isNumber)
        guard maSach.count == 6 else {
            hoanTat(.failure(NSError.dmx("Mã liên kết LINE phải gồm đúng 6 chữ số.")))
            return
        }
        guiWorkerDMX(path: "/api/dmx/line/link", method: "POST", bodyDict: ["ma": maSach]) { (kq: Result<PhanHoiLienKetLine, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    hoanTat(.success(res.thongBao ?? "Đã liên kết tài khoản LINE thành công."))
                case .failure(let loi):
                    hoanTat(.failure(loi))
                }
            }
        }
    }

    func taoMaGanNhomLine(hoanTat: @escaping (Result<(String, Int), Error>) -> Void) {
        guiWorkerDMX(path: "/api/dmx/line/group-code", method: "POST") { (kq: Result<PhanHoiMaGanNhom, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    hoanTat(.success((res.ma, res.soPhut)))
                case .failure(let loi):
                    hoanTat(.failure(loi))
                }
            }
        }
    }

    func taiCauHinhGuiBaoCao(hoanTat: @escaping (Result<([NhomLineDMX], [LichGuiBaoCaoDMX]), Error>) -> Void) {
        damBaoUserIdVaSieuThi { [weak self] ketQua in
            guard let self else { return }
            switch ketQua {
            case .failure(let loi):
                DispatchQueue.main.async { hoanTat(.failure(loi)) }
            case .success(let (_, sieuThiId)):
                self.guiWorkerDMX(
                    path: "/api/dmx/line/config",
                    queryItems: [URLQueryItem(name: "sid", value: sieuThiId)],
                    method: "GET",
                    sieuThiId: sieuThiId
                ) { [weak self] (kq: Result<PhanHoiDanhSachNhom, Error>) in
                    DispatchQueue.main.async {
                        switch kq {
                        case .success(let res):
                            if let self, let quyenBot = res.choDungBot, var p = self.phien {
                                let moi = (p.tenDangNhap.lowercased() == Self.taiKhoanAdminGoc) ? true : quyenBot
                                if p.choDungBot != moi {
                                    p.choDungBot = moi
                                    self.phien = p
                                    self.luuKeychain(p)
                                }
                            }
                            hoanTat(.success((res.nhom, res.lich)))
                        case .failure(let loi):
                            hoanTat(.failure(loi))
                        }
                    }
                }
            }
        }
    }

    func luuLichGuiBaoCao(
        id: String? = nil,
        groupId: String,
        gio: String,
        cacThu: [Int],
        cacNoiDung: [String],
        kieuGui: String,
        dangHoatDong: Bool = true,
        hoanTat: @escaping (Result<LichGuiBaoCaoDMX, Error>) -> Void
    ) {
        let gioSach = gio.trimmingCharacters(in: .whitespacesAndNewlines)
        let thuHopLe = cacThu.filter { (1...7).contains($0) }
        let laGuiVanBan = kieuGui == "text"
        let noiDungHopLe: [String]
        if laGuiVanBan {
            let raw = cacNoiDung.first ?? ""
            let vanBanGoc = raw.hasPrefix(LichGuiBaoCaoDMX.tienToVanBanTuyChinh)
                ? String(raw.dropFirst(LichGuiBaoCaoDMX.tienToVanBanTuyChinh.count))
                : raw
            let vanBanSach = vanBanGoc.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !vanBanSach.isEmpty else {
                hoanTat(.failure(NSError.dmx("Hãy nhập nội dung văn bản cần hẹn giờ gửi.")))
                return
            }
            guard vanBanSach.count <= LichGuiBaoCaoDMX.gioiHanKyTuVanBan else {
                hoanTat(.failure(NSError.dmx("Nội dung văn bản tối đa \(LichGuiBaoCaoDMX.gioiHanKyTuVanBan) ký tự.")))
                return
            }
            noiDungHopLe = [LichGuiBaoCaoDMX.maHoaVanBanTuyChinh(vanBanSach)]
        } else {
            noiDungHopLe = cacNoiDung.filter { !$0.isEmpty }
        }
        guard gioSach.range(of: "^([01]\\d|2[0-3]):[0-5]\\d$", options: .regularExpression) != nil,
              !thuHopLe.isEmpty, !noiDungHopLe.isEmpty, !groupId.isEmpty else {
            hoanTat(.failure(NSError.dmx("Hãy chọn nhóm, giờ, ngày gửi và ít nhất một nội dung.")))
            return
        }
        damBaoUserIdVaSieuThi { [weak self] ketQua in
            guard let self else { return }
            switch ketQua {
            case .failure(let loi):
                DispatchQueue.main.async { hoanTat(.failure(loi)) }
            case .success(let (_, sieuThiId)):
                var payload: [String: Any] = [
                    "line_group_id": groupId,
                    "sieu_thi_id": sieuThiId,
                    "gio": gioSach,
                    "cac_thu": thuHopLe,
                    "cac_noi_dung": noiDungHopLe,
                    "kieu_gui": kieuGui == "text" ? "text" : "anh",
                    "dang_hoat_dong": dangHoatDong
                ]
                if let id, !id.isEmpty {
                    payload["id"] = id
                }
                self.guiWorkerDMX(
                    path: "/api/dmx/line/schedule",
                    method: "POST",
                    bodyDict: payload,
                    sieuThiId: sieuThiId
                ) { (kq: Result<PhanHoiThaoTacNhom, Error>) in
                    DispatchQueue.main.async {
                        switch kq {
                        case .success(let res):
                            if let lich = res.lich {
                                hoanTat(.success(lich))
                            } else {
                                hoanTat(.failure(NSError.dmx("Máy chủ đã lưu nhưng chưa trả lại lịch.")))
                            }
                        case .failure(let loi):
                            hoanTat(.failure(loi))
                        }
                    }
                }
            }
        }
    }

    func xoaLichGuiBaoCao(id: String, hoanTat: @escaping (Result<Void, Error>) -> Void) {
        guiWorkerDMXKhongCanDuLieu(
            path: "/api/dmx/line/schedule",
            queryItems: [URLQueryItem(name: "id", value: id)],
            method: "DELETE"
        ) { kq in
            DispatchQueue.main.async { hoanTat(kq) }
        }
    }

    func luuNhacPhanHoiNhom(
        groupId: String,
        bat: Bool,
        soPhutCho: Int,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        let payload: [String: Any] = [
            "line_group_id": groupId,
            "bat_nhac_phan_hoi": bat,
            "so_phut_cho": max(1, min(1440, soPhutCho))
        ]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/line/reminder", method: "POST", bodyDict: payload) { kq in
            DispatchQueue.main.async { hoanTat(kq) }
        }
    }

    func luuAnhBaoCaoBot(
        loai: String,
        ngay: String,
        duLieuJPEG: Data? = nil,
        urlDrive: String? = nil,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        if let urlBenNgoai = urlDrive, !urlBenNgoai.isEmpty {
            ghiBanGhiAnhBaoCao(
                loai: loai,
                ngay: ngay,
                nhaCungCap: "google_drive",
                urlBenNgoai: urlBenNgoai,
                hoanTat: hoanTat
            )
            return
        }
        guard let jpeg = duLieuJPEG, !jpeg.isEmpty else {
            hoanTat(.failure(NSError.dmx("Thiếu dữ liệu ảnh.")))
            return
        }
        taiAnhLenCloudflareR2(jpeg: jpeg, loai: loai, ngay: ngay) { kq in
            hoanTat(kq.map { _ in () })
        }
    }

    /// Tải ảnh JPEG trực tiếp lên Cloudflare R2 thông qua Worker `dmx-line-bot` (miễn phí 10GB + 0đ băng thông tải ra).
    func taiAnhLenCloudflareR2(
        jpeg: Data,
        loai: String,
        ngay: String,
        thuLai: Bool = true,
        hoanTat: @escaping (Result<String, Error>) -> Void
    ) {
        damBaoUserIdVaSieuThi { [weak self] ketQua in
            guard let self else { return }
            switch ketQua {
            case .failure(let loi):
                DispatchQueue.main.async { hoanTat(.failure(loi)) }
            case .success(let (_, sieuThiId)):
                guard let token = self.phien?.accessToken, !token.isEmpty else {
                    DispatchQueue.main.async { hoanTat(.failure(NSError.dmx("Chưa có phiên đăng nhập DMX."))) }
                    return
                }
                var comp = URLComponents(url: self.diaChiWorker.appendingPathComponent("/r2/upload"), resolvingAgainstBaseURL: false)!
                comp.queryItems = [
                    URLQueryItem(name: "loai", value: loai),
                    URLQueryItem(name: "ngay", value: ngay),
                    URLQueryItem(name: "sid", value: sieuThiId)
                ]
                guard let url = comp.url else {
                    DispatchQueue.main.async { hoanTat(.failure(NSError.dmx("URL Cloudflare R2 không hợp lệ."))) }
                    return
                }
                var req = URLRequest(url: url)
                req.httpMethod = "POST"
                req.httpBody = jpeg
                req.timeoutInterval = 60
                req.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
                req.setValue("application/json", forHTTPHeaderField: "Accept")
                req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                req.setValue(sieuThiId, forHTTPHeaderField: "X-DMX-Store-ID")
                req.setValue(String(jpeg.count), forHTTPHeaderField: "Content-Length")

                struct PhanHoiR2: Decodable {
                    var ok: Bool?
                    var url: String?
                    var loi: String?
                }

                self.phienMang.dataTask(with: req) { [weak self] data, response, error in
                    guard let self else { return }
                    if let error {
                        DispatchQueue.main.async { hoanTat(.failure(error)) }
                        return
                    }
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    if status == 401, thuLai {
                        self.lamMoiPhien { thanhCong in
                            if thanhCong {
                                self.taiAnhLenCloudflareR2(jpeg: jpeg, loai: loai, ngay: ngay, thuLai: false, hoanTat: hoanTat)
                            } else {
                                self.thongBaoHetPhienVaDangXuat()
                                DispatchQueue.main.async { hoanTat(.failure(NSError.dmx("Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại."))) }
                            }
                        }
                        return
                    }
                    let duLieu = data ?? Data()
                    let phanHoi = try? JSONDecoder().decode(PhanHoiR2.self, from: duLieu)
                    guard (200..<300).contains(status), phanHoi?.ok == true, let urlAnh = phanHoi?.url else {
                        let msg = phanHoi?.loi ?? "Cloudflare R2 từ chối tải ảnh (HTTP \(status))."
                        DispatchQueue.main.async { hoanTat(.failure(NSError.dmx(msg))) }
                        return
                    }
                    DispatchQueue.main.async { hoanTat(.success(urlAnh)) }
                }.resume()
            }
        }
    }

    private func ghiBanGhiAnhBaoCao(
        sieuThiId: String? = nil,
        loai: String,
        ngay: String,
        nhaCungCap: String,
        urlBenNgoai: String,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        let thucThi: (String) -> Void = { [weak self] sid in
            guard let self else { return }
            let payload: [String: Any] = [
                "sieu_thi_id": sid,
                "loai": loai.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                "ngay": ngay,
                "nha_cung_cap": nhaCungCap,
                "url_ben_ngoai": urlBenNgoai
            ]
            self.guiWorkerDMXKhongCanDuLieu(
                path: "/api/dmx/bot/image-meta",
                method: "POST",
                bodyDict: payload,
                sieuThiId: sid
            ) { kq in
                DispatchQueue.main.async { hoanTat(kq) }
            }
        }

        if let sid = sieuThiId, !sid.isEmpty {
            thucThi(sid)
        } else {
            damBaoUserIdVaSieuThi { ketQua in
                switch ketQua {
                case .failure(let loi):
                    DispatchQueue.main.async { hoanTat(.failure(loi)) }
                case .success(let (_, sid)):
                    thucThi(sid)
                }
            }
        }
    }

    // MARK: - 7. Đồng Bộ Vận Hành DMX275 (Cloudflare D1 + R2) <-> Worker <-> App DMX-V2

    struct PhanHoiDayKeHoachToRoi: Decodable {
        let ok: Bool?
        let capNhatLuc: String?
    }

    struct BanNhapTuyenToRoiDMX: Decodable {
        let id: String
        let tieuDe: String
        let ghiChu: String
        let soTuyen: Int
        let soBuoi: Int
        let nguoiGuiTen: String
        let trangThai: String
        let duyetBoi: String
        let ngayTao: String
        let ngayTaoIso: String?
        let payloadJson: String
    }

    struct PhanHoiDanhSachBanNhapToRoi: Decodable {
        let drafts: [BanNhapTuyenToRoiDMX]
        let choChotTuyenToRoi: Bool?
        let nguoiChotTuyen: String?
    }

    struct PhanHoiGuiBanNhapToRoi: Decodable {
        let ok: Bool?
        let draftId: String?
        let tieuDe: String?
        let soTuyen: Int?
        let soBuoi: Int?
        let nguoiChotTuyen: String?
        let ngayTao: String?
    }

    struct PhanHoiDuyetBanNhapToRoi: Decodable {
        let ok: Bool?
        let capNhatLuc: String?
        let draftId: String?
        let nguoiGuiTen: String?
    }

    /// Tải toàn bộ lịch PG 2 tuần, lịch NV (Ca 1-6) và danh sách Check-in + link ảnh ký tạm 1h từ Cloudflare D1 & R2 (DMX275).
    func taiDuLieuVanHanhDMX275<T: Decodable>(hoanTat: @escaping (Result<T, Error>) -> Void) {
        guiWorkerDMX(path: "/api/dmx/ops/sync", method: "GET", hoanTat: hoanTat)
    }

    struct PhanHoiGuiPushBroadcast: Decodable {
        let ok: Bool?
        let sent_devices: Int?
        let total_devices: Int?
        let sent_users: Int?
    }

    /// Gửi thông báo Web Push từ App DMX-V2 tới các tài khoản đã bật thông báo trên cổng Web DMX275.
    func guiThongBaoPushDMX275(
        tieuDe: String,
        noiDung: String,
        guiChoChinhMinh: Bool = true,
        hoanTat: @escaping (Result<PhanHoiGuiPushBroadcast, Error>) -> Void
    ) {
        let body: [String: Any] = [
            "title": tieuDe,
            "message": noiDung,
            "includeSelf": guiChoChinhMinh
        ]
        guiWorkerDMX(path: "/api/dmx/ops/push-broadcast", method: "POST", bodyDict: body, hoanTat: hoanTat)
    }

    /// Đẩy ma trận phân tuyến & lịch phát tờ rơi chính thức lên Cloudflare D1 của DMX275 (chỉ người giữ quyền duy nhất Chốt tuyến).
    func dayKeHoachPhatToRoiDMX275(
        payload: [String: Any],
        hoanTat: @escaping (Result<PhanHoiDayKeHoachToRoi, Error>) -> Void
    ) {
        guiWorkerDMX(path: "/api/dmx/ops/flyer-plan", method: "POST", bodyDict: payload, hoanTat: hoanTat)
    }

    func taiDanhSachBanNhapToRoi(
        hoanTat: @escaping (Result<PhanHoiDanhSachBanNhapToRoi, Error>) -> Void
    ) {
        guiWorkerDMX(path: "/api/dmx/ops/flyer-drafts", method: "GET", hoanTat: hoanTat)
    }

    func guiBanNhapToRoi(
        tieuDe: String,
        ghiChu: String,
        payload: [String: Any],
        hoanTat: @escaping (Result<PhanHoiGuiBanNhapToRoi, Error>) -> Void
    ) {
        let body: [String: Any] = [
            "tieuDe": tieuDe,
            "ghiChu": ghiChu,
            "payload": payload
        ]
        guiWorkerDMX(path: "/api/dmx/ops/flyer-drafts", method: "POST", bodyDict: body, hoanTat: hoanTat)
    }

    func duyetBanNhapToRoi(
        draftId: String,
        hoanTat: @escaping (Result<PhanHoiDuyetBanNhapToRoi, Error>) -> Void
    ) {
        guiWorkerDMX(
            path: "/api/dmx/ops/flyer-drafts/approve",
            method: "POST",
            bodyDict: ["draft_id": draftId],
            hoanTat: hoanTat
        )
    }

    func xoaBanNhapToRoi(
        draftId: String,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        guiWorkerDMXKhongCanDuLieu(
            path: "/api/dmx/ops/flyer-drafts",
            queryItems: [URLQueryItem(name: "id", value: draftId)],
            method: "DELETE",
            hoanTat: hoanTat
        )
    }

    // MARK: - 7A. Quản Lý Bộ PG & Tài Khoản Web Vệ Tinh Riêng Theo Tài Khoản App

    struct NhanSuPGWebDMX: Decodable {
        let id: Int
        let ten: String
        let boPhan: String?
    }

    struct PhanHoiPGWebDMX: Decodable {
        let ok: Bool?
        let tenantId: String?
        let added_count: Int?
        let staff: [NhanSuPGWebDMX]?
    }

    struct NhanSuNVWebDMX: Decodable {
        let ho_ten: String
        let bo_phan: String?
        let user_code: String?
    }

    struct PhanHoiNVWebDMX: Decodable {
        let ok: Bool?
        let tenantId: String?
        let mode: String?
        let added_count: Int?
        let week_key: String?
        let week_label: String?
        let staff: [NhanSuNVWebDMX]?
    }

    struct TaiKhoanWebVeTinhDMX: Decodable {
        let id: Int
        let tenant_id: String?
        let username: String
        let display_name: String?
        let role: String
        let ma_nv: String?
        let can_post: Int?
        let is_active: Int?
        let created_at: Double?
    }

    struct PhanHoiDanhSachTaiKhoanWebDMX: Decodable {
        let ok: Bool?
        let tenantId: String?
        let webUrl: String?
        let webSsoUrl: String?
        let users: [TaiKhoanWebVeTinhDMX]?
    }

    struct PhanHoiMotTaiKhoanWebDMX: Decodable {
        let ok: Bool?
        let tenantId: String?
        let user: TaiKhoanWebVeTinhDMX?
    }

    func taiDanhSachPGWeb(
        hoanTat: @escaping (Result<PhanHoiPGWebDMX, Error>) -> Void
    ) {
        guiWorkerDMX(path: "/api/dmx/ops/pg-staff", method: "GET", hoanTat: hoanTat)
    }

    func themPGWeb(
        ten: String? = nil,
        boPhan: String? = nil,
        bulkText: String? = nil,
        hoanTat: @escaping (Result<PhanHoiPGWebDMX, Error>) -> Void
    ) {
        var body: [String: Any] = [:]
        if let bulk = bulkText, !bulk.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body["bulk_text"] = bulk
        } else {
            body["name"] = (ten ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            body["department"] = (boPhan ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guiWorkerDMX(path: "/api/dmx/ops/pg-staff", method: "POST", bodyDict: body, hoanTat: hoanTat)
    }

    func xoaPGWeb(
        id: Int,
        hoanTat: @escaping (Result<PhanHoiPGWebDMX, Error>) -> Void
    ) {
        guiWorkerDMX(
            path: "/api/dmx/ops/pg-staff",
            queryItems: [URLQueryItem(name: "id", value: "\(id)")],
            method: "DELETE",
            hoanTat: hoanTat
        )
    }

    func taiDanhSachNVWeb(
        hoanTat: @escaping (Result<PhanHoiNVWebDMX, Error>) -> Void
    ) {
        guiWorkerDMX(path: "/api/dmx/ops/staff-schedule", method: "GET", hoanTat: hoanTat)
    }

    func themNVWeb(
        ten: String? = nil,
        boPhan: String? = nil,
        userCode: String? = nil,
        bulkText: String? = nil,
        fallbackWeek: String = "current",
        items: [[String: String]]? = nil,
        hoanTat: @escaping (Result<PhanHoiNVWebDMX, Error>) -> Void
    ) {
        var body: [String: Any] = ["fallback_week": fallbackWeek]
        if let items, !items.isEmpty {
            body["items"] = items
        } else if let bulk = bulkText, !bulk.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body["bulk_text"] = bulk
        } else {
            body["ho_ten"] = (ten ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            body["bo_phan"] = (boPhan ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let code = userCode, !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                body["user_code"] = code.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        guiWorkerDMX(path: "/api/dmx/ops/staff-schedule", method: "POST", bodyDict: body, hoanTat: hoanTat)
    }

    func xoaNVWeb(
        ten: String? = nil,
        weekKey: String? = nil,
        hoanTat: @escaping (Result<PhanHoiNVWebDMX, Error>) -> Void
    ) {
        var q: [URLQueryItem] = []
        if let ten, !ten.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            q.append(URLQueryItem(name: "name", value: ten))
        }
        if let weekKey, !weekKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            q.append(URLQueryItem(name: "week", value: weekKey))
        }
        guiWorkerDMX(
            path: "/api/dmx/ops/staff-schedule",
            queryItems: q,
            method: "DELETE",
            hoanTat: hoanTat
        )
    }

    func taiDanhSachTaiKhoanWeb(
        hoanTat: @escaping (Result<PhanHoiDanhSachTaiKhoanWebDMX, Error>) -> Void
    ) {
        guiWorkerDMX(path: "/api/dmx/ops/web-users", method: "GET", hoanTat: hoanTat)
    }

    func taoTaiKhoanWeb(
        username: String,
        displayName: String,
        password: String,
        role: String,
        maNV: String? = nil,
        canPost: Bool = true,
        hoanTat: @escaping (Result<PhanHoiMotTaiKhoanWebDMX, Error>) -> Void
    ) {
        var body: [String: Any] = [
            "username": username,
            "display_name": displayName,
            "password": password,
            "role": role,
            "can_post": canPost
        ]
        if let ma = maNV?.trimmingCharacters(in: .whitespacesAndNewlines), !ma.isEmpty {
            body["ma_nv"] = ma
        }
        guiWorkerDMX(path: "/api/dmx/ops/web-users", method: "POST", bodyDict: body, hoanTat: hoanTat)
    }

    func capNhatTaiKhoanWeb(
        id: Int,
        displayName: String? = nil,
        role: String? = nil,
        maNV: String? = nil,
        isActive: Bool? = nil,
        password: String? = nil,
        hoanTat: @escaping (Result<PhanHoiMotTaiKhoanWebDMX, Error>) -> Void
    ) {
        var body: [String: Any] = ["id": id]
        if let dn = displayName { body["display_name"] = dn }
        if let r = role { body["role"] = r }
        if let ma = maNV { body["ma_nv"] = ma.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let act = isActive { body["is_active"] = act }
        if let pw = password, !pw.isEmpty { body["password"] = pw }
        guiWorkerDMX(path: "/api/dmx/ops/web-users", method: "PATCH", bodyDict: body, hoanTat: hoanTat)
    }

    func xoaTaiKhoanWeb(
        id: Int,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        guiWorkerDMXKhongCanDuLieu(
            path: "/api/dmx/ops/web-users",
            queryItems: [URLQueryItem(name: "id", value: "\(id)")],
            method: "DELETE",
            hoanTat: hoanTat
        )
    }

    // MARK: - 7B. AI Tự Trả Lời Tin Nhắn Khách Hàng Messenger Fanpage (Cloudflare Worker + D1 + Gemini)

    func taiCauHinhAIMessenger(
        hoanTat: @escaping (Result<PhanHoiDanhSachAIMessenger, Error>) -> Void
    ) {
        guiWorkerDMX(path: "/api/dmx/fb-messenger/pages", method: "GET", hoanTat: hoanTat)
    }

    func luuCauHinhAIMessenger(
        payload: [String: Any],
        hoanTat: @escaping (Result<PhanHoiLuuAIMessenger, Error>) -> Void
    ) {
        guiWorkerDMX(path: "/api/dmx/fb-messenger/pages", method: "POST", bodyDict: payload, hoanTat: hoanTat)
    }

    func xoaCauHinhAIMessenger(
        pageId: String,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        guiWorkerDMXKhongCanDuLieu(
            path: "/api/dmx/fb-messenger/pages",
            queryItems: [URLQueryItem(name: "page_id", value: pageId)],
            method: "DELETE",
            hoanTat: hoanTat
        )
    }

    func thuTraLoiAIMessenger(
        payload: [String: Any],
        hoanTat: @escaping (Result<PhanHoiThuAIMessenger, Error>) -> Void
    ) {
        guiWorkerDMX(path: "/api/dmx/fb-messenger/test", method: "POST", bodyDict: payload, hoanTat: hoanTat)
    }

    func dieuKhienHoiThoaiMessenger(
        pageId: String,
        senderPsid: String,
        hanhDong: String,
        soPhut: Int = 60,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        let payload: [String: Any] = [
            "page_id": pageId,
            "sender_psid": senderPsid,
            "hanh_dong": hanhDong,
            "so_phut": soPhut
        ]
        guiWorkerDMXKhongCanDuLieu(
            path: "/api/dmx/fb-messenger/thread-control",
            method: "POST",
            bodyDict: payload,
            hoanTat: hoanTat
        )
    }

    func dangBaiFacebookQuaMessengerToken(
        payload: [String: Any],
        hoanTat: @escaping (Result<PhanHoiDangBaiMessengerFB, Error>) -> Void
    ) {
        guiWorkerDMX(
            path: "/api/dmx/fb-messenger/publish",
            method: "POST",
            bodyDict: payload,
            timeout: 65,
            hoanTat: hoanTat
        )
    }

    // MARK: - 8. Quản lý Phiên, Token Refresh & HTTP Client cho Cloudflare Worker

    private func damBaoUserId(hoanTat: @escaping (String?) -> Void) {
        let bayGio = Int(Date().timeIntervalSince1970)
        if let exp = phien?.expiresAt, exp > 0, exp <= bayGio + 60 {
            lamMoiPhien { [weak self] ok in
                guard let self else { hoanTat(nil); return }
                if !ok {
                    self.thongBaoHetPhienVaDangXuat()
                    hoanTat(nil)
                    return
                }
                if let uid = self.phien?.userId, !uid.isEmpty {
                    hoanTat(uid)
                } else {
                    self.truyVanUserIdTuMayChu(hoanTat: hoanTat)
                }
            }
            return
        }
        if let uid = phien?.userId, !uid.isEmpty {
            hoanTat(uid)
            return
        }
        truyVanUserIdTuMayChu(hoanTat: hoanTat)
    }

    private func truyVanUserIdTuMayChu(hoanTat: @escaping (String?) -> Void) {
        guard let token = phien?.accessToken, !token.isEmpty else {
            hoanTat(nil)
            return
        }
        var req = URLRequest(url: diaChiWorker.appendingPathComponent("/api/dmx/auth/me"))
        req.httpMethod = "GET"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        phienMang.dataTask(with: req) { [weak self] data, response, _ in
            guard let self else { hoanTat(nil); return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401 || status == 403 || status == 404 {
                self.lamMoiPhien { ok in
                    if !ok {
                        self.thongBaoHetPhienVaDangXuat()
                    }
                    hoanTat(ok ? self.phien?.userId : nil)
                }
                return
            }
            if let data, let u = try? JSONDecoder().decode(ThongTinMeDMX.self, from: data), !u.id.isEmpty {
                if var p = self.phien {
                    p.userId = u.id
                    if let ten = u.tenDangNhap, !ten.isEmpty { p.tenDangNhap = ten }
                    let laAdminCu = self.laAdmin
                    let choBotCu = self.choDungBot
                    let choThiDuaCu = self.choXemThiDuaTinh
                    let choDonHangCu = self.choXemDonHangXa
                    let choChotTuyenCu = self.choChotTuyenToRoi
                    let choWebCu = self.choDungWeb

                    let laGoc = p.tenDangNhap.lowercased() == Self.taiKhoanAdminGoc
                    p.laAdmin = laGoc || (u.laAdmin == true)
                    if laGoc {
                        p.choDungBot = true
                        p.choXemThiDuaTinh = true
                        p.choXemDonHangXa = true
                        p.choDungWeb = true
                    } else {
                        if let quyenBot = u.choDungBot {
                            p.choDungBot = quyenBot
                        }
                        if let quyenThiDua = u.choXemThiDuaTinh {
                            p.choXemThiDuaTinh = quyenThiDua
                        }
                        if let quyenDonHang = u.choXemDonHangXa {
                            p.choXemDonHangXa = quyenDonHang
                        }
                        if let quyenWeb = u.choDungWeb {
                            p.choDungWeb = quyenWeb
                        }
                    }
                    if let quyenChotTuyen = u.choChotTuyenToRoi {
                        p.choChotTuyenToRoi = quyenChotTuyen
                    }
                    self.phien = p
                    self.luuKeychain(p)

                    if laAdminCu != self.laAdmin || choBotCu != self.choDungBot ||
                       choThiDuaCu != self.choXemThiDuaTinh || choDonHangCu != self.choXemDonHangXa ||
                       choChotTuyenCu != self.choChotTuyenToRoi || choWebCu != self.choDungWeb {
                        DispatchQueue.main.async {
                            NotificationCenter.default.post(name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
                        }
                    }
                }
                hoanTat(u.id)
            } else {
                hoanTat(self.phien?.userId)
            }
        }.resume()
    }

    private func damBaoUserIdVaSieuThi(hoanTat: @escaping (Result<(String, String), Error>) -> Void) {
        damBaoUserId { [weak self] uid in
            guard let self, let uid, !uid.isEmpty else {
                hoanTat(.failure(NSError.dmx("Hãy đăng nhập tài khoản DMX.")))
                return
            }
            let hienTai = BoNhoSieuThiDMX.idDangChon
            if !hienTai.isEmpty {
                hoanTat(.success((uid, hienTai)))
                return
            }
            self.guiWorkerDMX(path: "/api/dmx/stores", method: "GET") { (kq: Result<PhanHoiDanhSachSieuThi, Error>) in
                switch kq {
                case .success(let ds):
                    self.danhSachSieuThi = ds.sieuThi
                    if let chon = ds.sieuThiDangChon ?? ds.sieuThi.first?.id, !chon.isEmpty {
                        BoNhoSieuThiDMX.idDangChon = chon
                        hoanTat(.success((uid, chon)))
                    } else {
                        hoanTat(.failure(NSError.dmx("Tài khoản chưa chọn siêu thị.")))
                    }
                case .failure(let loi):
                    hoanTat(.failure(loi))
                }
            }
        }
    }

    private func thongBaoHetPhienVaDangXuat() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.daDangNhap else { return }
            self.dangXuat()
            NotificationCenter.default.post(name: .taiKhoanDMXBiDangXuat, object: nil)
        }
    }

    private func lamMoiPhien(hoanTat: @escaping (Bool) -> Void) {
        guard let refresh = phien?.refreshToken, !refresh.isEmpty else {
            hoanTat(false)
            return
        }
        var req = URLRequest(url: diaChiWorker.appendingPathComponent("/api/dmx/auth/refresh"))
        req.httpMethod = "POST"
        req.timeoutInterval = 18
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = try? JSONEncoder().encode(["refresh_token": refresh])

        phienMang.dataTask(with: req) { [weak self] data, response, _ in
            guard let self else { hoanTat(false); return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if (200..<300).contains(status),
               let data,
               var moi = try? JSONDecoder().decode(PhienDangNhapDMX.self, from: data),
               !moi.accessToken.isEmpty {
                if moi.tenDangNhap.lowercased() == Self.taiKhoanAdminGoc {
                    moi.laAdmin = true
                    moi.choDungBot = true
                    moi.choXemThiDuaTinh = true
                    moi.choXemDonHangXa = true
                }
                self.phien = moi
                self.luuKeychain(moi)
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .quyenTaiKhoanDMXDaThayDoi, object: nil)
                }
                hoanTat(true)
            } else {
                hoanTat(false)
            }
        }.resume()
    }

    private func guiWorkerDMX<T: Decodable>(
        path: String,
        queryItems: [URLQueryItem] = [],
        method: String,
        bodyDict: Any? = nil,
        bodyData: Data? = nil,
        sieuThiId: String? = nil,
        timeout: TimeInterval = 22,
        thuLai: Bool = true,
        hoanTat: @escaping (Result<T, Error>) -> Void
    ) {
        let traKetQua: (Result<T, Error>) -> Void = { kq in
            DispatchQueue.main.async { hoanTat(kq) }
        }
        guard let token = phien?.accessToken, !token.isEmpty else {
            traKetQua(.failure(NSError.dmx("Hãy đăng nhập tài khoản DMX.")))
            return
        }
        var comps = URLComponents(url: diaChiWorker.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !queryItems.isEmpty { comps.queryItems = queryItems }
        guard let url = comps.url else {
            traKetQua(.failure(NSError.dmx("URL máy chủ DMX không hợp lệ.")))
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let sid = sieuThiId ?? BoNhoSieuThiDMX.idDangChon
        if !sid.isEmpty { req.setValue(sid, forHTTPHeaderField: "X-DMX-Store-ID") }
        if let bodyData {
            req.httpBody = bodyData
        } else if let bodyDict {
            req.httpBody = try? JSONSerialization.data(withJSONObject: bodyDict)
        }
        phienMang.dataTask(with: req) { [weak self] data, response, error in
            if let error {
                traKetQua(.failure(error))
                return
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401, thuLai {
                self?.lamMoiPhien { ok in
                    guard ok else {
                        self?.thongBaoHetPhienVaDangXuat()
                        traKetQua(.failure(NSError.dmx("Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.")))
                        return
                    }
                    self?.guiWorkerDMX(
                        path: path,
                        queryItems: queryItems,
                        method: method,
                        bodyDict: bodyDict,
                        bodyData: bodyData,
                        sieuThiId: sieuThiId,
                        timeout: timeout,
                        thuLai: false,
                        hoanTat: hoanTat
                    )
                }
                return
            }
            let duLieu = data ?? Data()
            guard (200..<300).contains(status) else {
                let msg = (try? JSONDecoder().decode(LoiMayChu.self, from: duLieu).loi)
                    ?? "Máy chủ DMX từ chối yêu cầu (HTTP \(status))."
                traKetQua(.failure(NSError.dmx(msg)))
                return
            }
            do {
                let decoded = try JSONDecoder().decode(T.self, from: duLieu)
                traKetQua(.success(decoded))
            } catch {
                traKetQua(.failure(error))
            }
        }.resume()
    }

    private func guiWorkerDMXKhongCanDuLieu(
        path: String,
        queryItems: [URLQueryItem] = [],
        method: String,
        bodyDict: Any? = nil,
        bodyData: Data? = nil,
        sieuThiId: String? = nil,
        thuLai: Bool = true,
        hoanTat: @escaping (Result<Void, Error>) -> Void
    ) {
        let traKetQua: (Result<Void, Error>) -> Void = { kq in
            DispatchQueue.main.async { hoanTat(kq) }
        }
        guard let token = phien?.accessToken, !token.isEmpty else {
            traKetQua(.failure(NSError.dmx("Hãy đăng nhập tài khoản DMX.")))
            return
        }
        var comps = URLComponents(url: diaChiWorker.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !queryItems.isEmpty { comps.queryItems = queryItems }
        guard let url = comps.url else {
            traKetQua(.failure(NSError.dmx("URL máy chủ DMX không hợp lệ.")))
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 22
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let sid = sieuThiId ?? BoNhoSieuThiDMX.idDangChon
        if !sid.isEmpty { req.setValue(sid, forHTTPHeaderField: "X-DMX-Store-ID") }
        if let bodyData {
            req.httpBody = bodyData
        } else if let bodyDict {
            req.httpBody = try? JSONSerialization.data(withJSONObject: bodyDict)
        }
        phienMang.dataTask(with: req) { [weak self] data, response, error in
            if let error {
                traKetQua(.failure(error))
                return
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401, thuLai {
                self?.lamMoiPhien { ok in
                    guard ok else {
                        self?.thongBaoHetPhienVaDangXuat()
                        traKetQua(.failure(NSError.dmx("Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.")))
                        return
                    }
                    self?.guiWorkerDMXKhongCanDuLieu(
                        path: path,
                        queryItems: queryItems,
                        method: method,
                        bodyDict: bodyDict,
                        bodyData: bodyData,
                        sieuThiId: sieuThiId,
                        thuLai: false,
                        hoanTat: hoanTat
                    )
                }
                return
            }
            guard (200..<300).contains(status) else {
                let duLieu = data ?? Data()
                let msg = (try? JSONDecoder().decode(LoiMayChu.self, from: duLieu).loi)
                    ?? "Máy chủ DMX từ chối yêu cầu (HTTP \(status))."
                traKetQua(.failure(NSError.dmx(msg)))
                return
            }
            traKetQua(.success(()))
        }.resume()
    }

    // MARK: - 9. iOS Keychain (Lưu phiên đăng nhập bảo mật)

    private func docKeychain() -> PhienDangNhapDMX? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: khoaKeychain,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(PhienDangNhapDMX.self, from: data)
    }

    // MARK: - 7. Quét ảnh Gemini qua VPS (giữ nguyên độ phân giải gốc, cách ly tuyệt đối theo tài khoản)

    struct KetQuaPhienQuetVPS: Codable {
        let id: String
        let sieu_thi_id: String
        let ngay: String
        let che_do: String
        let so_anh: Int
        let status: String
        let tom_tat: String
        let ket_qua_json: String
        let loi: String
        let ngay_tao: String
        let ngay_cap_nhat: String
    }

    private struct PhanHoiTaoScanJob: Codable {
        let ok: Bool?
        let id: String?
        let loi: String?
    }

    private struct PhanHoiScanJobChuaXem: Codable {
        let job: KetQuaPhienQuetVPS?
        let pending_count: Int?
    }

    func guiPhienQuetAnhLenVPS(
        cacAnh: [UIImage],
        ngay: Date,
        cheDo: LoaiCheDoDoanhThu,
        apiKeys: [String],
        preferredModel: String,
        tienTrinh: @escaping (String) -> Void,
        hoanTat: @escaping (Result<String, Error>) -> Void
    ) {
        guard let token = phien?.accessToken, !token.isEmpty else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError.dmx("Bạn cần đăng nhập tài khoản DMX để dùng chế độ quét qua VPS.")))
            }
            return
        }
        let keysSach = apiKeys.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !keysSach.isEmpty else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError.dmx("Chưa nhập Gemini API Key trong Cài đặt. Vui lòng nhập Key cá nhân của tài khoản bạn.")))
            }
            return
        }
        guard !cacAnh.isEmpty else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError.dmx("Chưa chọn ảnh để gửi lên VPS.")))
            }
            return
        }

        let sieuThiId = sieuThiDangChonId.isEmpty ? "default" : sieuThiDangChonId
        let khoaNgay = TienIchNgay.khoa.string(from: ngay)
        let maCheDo = (cheDo == .realtime) ? "realtime" : "luy_ke"

        DispatchQueue.main.async {
            tienTrinh("☁️ Đang tạo phiên quét trên VPS (\(cacAnh.count) ảnh gốc)...")
        }

        let payload: [String: Any] = [
            "sieu_thi_id": sieuThiId,
            "ngay": khoaNgay,
            "che_do": maCheDo,
            "api_keys": keysSach,
            "preferred_model": preferredModel
        ]

        guiWorkerDMX(path: "/api/dmx/scan-jobs", method: "POST", bodyDict: payload) { [weak self] (kq: Result<PhanHoiTaoScanJob, Error>) in
            guard let self else { return }
            switch kq {
            case .failure(let err):
                DispatchQueue.main.async { hoanTat(.failure(err)) }
            case .success(let res):
                guard let jobId = res.id, !jobId.isEmpty else {
                    DispatchQueue.main.async { hoanTat(.failure(NSError.dmx(res.loi ?? "Không tạo được phiên quét VPS."))) }
                    return
                }
                DispatchQueue.global(qos: .userInitiated).async {
                    self.taiCacAnhGocChoJobVPS(
                        jobId: jobId,
                        token: token,
                        cacAnh: cacAnh,
                        tienTrinh: tienTrinh,
                        hoanTat: hoanTat
                    )
                }
            }
        }
    }

    private func taiCacAnhGocChoJobVPS(
        jobId: String,
        token: String,
        cacAnh: [UIImage],
        tienTrinh: @escaping (String) -> Void,
        hoanTat: @escaping (Result<String, Error>) -> Void
    ) {
        let tong = cacAnh.count
        var loiTai: Error?
        let sem = DispatchSemaphore(value: 0)

        for (idx, anh) in cacAnh.enumerated() {
            if loiTai != nil { break }
            DispatchQueue.main.async {
                tienTrinh("☁️ Đang tải ảnh gốc lên VPS (\(idx + 1)/\(tong))...")
            }

            // Giữ nguyên độ phân giải gốc (không thu nhỏ ảnh); ưu tiên PNG nếu <= 4MB, ngược lại JPEG 0.96
            let imgData: Data
            let mimeType: String
            if let png = anh.pngData(), png.count <= 4 * 1024 * 1024 {
                imgData = png
                mimeType = "image/png"
            } else if let jpg = anh.jpegData(compressionQuality: 0.96) {
                imgData = jpg
                mimeType = "image/jpeg"
            } else {
                loiTai = NSError.dmx("Không đọc được dữ liệu ảnh thứ \(idx + 1).")
                break
            }

            var comp = URLComponents(url: diaChiWorker.appendingPathComponent("/api/dmx/scan-jobs/upload-image"), resolvingAgainstBaseURL: false)!
            comp.queryItems = [
                URLQueryItem(name: "job_id", value: jobId),
                URLQueryItem(name: "idx", value: "\(idx)")
            ]
            guard let url = comp.url else {
                loiTai = NSError.dmx("URL tải ảnh không hợp lệ.")
                break
            }
            var req = URLRequest(url: url, timeoutInterval: 45)
            req.httpMethod = "POST"
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue(mimeType, forHTTPHeaderField: "Content-Type")
            req.httpBody = imgData

            URLSession.shared.dataTask(with: req) { _, resp, err in
                if let err {
                    loiTai = err
                } else if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    loiTai = NSError.dmx("Tải ảnh \(idx + 1) lên VPS thất bại (HTTP \(http.statusCode)).")
                }
                sem.signal()
            }.resume()
            sem.wait()
        }

        if let err = loiTai {
            DispatchQueue.main.async { hoanTat(.failure(err)) }
            return
        }

        DispatchQueue.main.async {
            tienTrinh("☁️ Đang gửi lệnh quét cho VPS...")
        }
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/scan-jobs/submit", method: "POST", bodyDict: ["job_id": jobId]) { kq in
            DispatchQueue.main.async {
                switch kq {
                case .success:
                    hoanTat(.success(jobId))
                case .failure(let err):
                    hoanTat(.failure(err))
                }
            }
        }
    }

    func kiemTraKetQuaQuetVPSChuaXem(hoanTat: @escaping (KetQuaPhienQuetVPS?, Int) -> Void) {
        guard daDangNhap else {
            DispatchQueue.main.async { hoanTat(nil, 0) }
            return
        }
        guiWorkerDMX(path: "/api/dmx/scan-jobs/latest-unread", method: "GET") { (kq: Result<PhanHoiScanJobChuaXem, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    hoanTat(res.job, res.pending_count ?? 0)
                case .failure:
                    hoanTat(nil, 0)
                }
            }
        }
    }

    func xacNhanDaXemKetQuaVPS(jobId: String) {
        guard daDangNhap, !jobId.isEmpty else { return }
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/scan-jobs/ack", method: "POST", bodyDict: ["job_id": jobId]) { _ in }
    }

    func taiBanTinSang(ngay: String? = nil, tuTaoNeuThieu: Bool = false, hoanTat: @escaping (Result<(BanTinSangDMX?, Bool, BaoCaoAIVPSDMX?), Error>) -> Void) {
        guard daDangNhap else {
            DispatchQueue.main.async { hoanTat(.success((nil, false, nil))) }
            return
        }
        var items: [URLQueryItem] = []
        if let ngay, !ngay.isEmpty {
            items.append(URLQueryItem(name: "ngay", value: ngay))
        }
        if tuTaoNeuThieu {
            items.append(URLQueryItem(name: "auto", value: "1"))
        }
        guiWorkerDMX(path: "/api/dmx/morning-briefing", queryItems: items, method: "GET", timeout: 22) { (kq: Result<PhanHoiBanTinSangDMX, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    hoanTat(.success((res.briefing, res.laHomNay ?? false, res.activeJob)))
                case .failure(let err):
                    hoanTat(.failure(err))
                }
            }
        }
    }

    func guiYeuCauBaoCaoAILenVPS(
        loai: String,
        sieuThiId: String? = nil,
        tenSieuThi: String = "",
        ngay: String = "",
        fingerprint: String = "",
        summary: [String: Any]? = nil,
        force: Bool = false,
        hoanTat: @escaping (Result<(BaoCaoAIVPSDMX?, Bool, Bool), Error>) -> Void
    ) {
        guard daDangNhap else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "DMXSync", code: 401, userInfo: [NSLocalizedDescriptionKey: "Chưa đăng nhập."])))
            }
            return
        }
        var body: [String: Any] = [
            "loai": loai,
            "force": force
        ]
        if let sieuThiId, !sieuThiId.isEmpty { body["sieu_thi_id"] = sieuThiId }
        if !tenSieuThi.isEmpty { body["ten_sieu_thi"] = tenSieuThi }
        if !ngay.isEmpty { body["ngay"] = ngay }
        if !fingerprint.isEmpty { body["fingerprint"] = fingerprint }
        if let summary { body["summary"] = summary }
        let prefModel = KhoDuLieu.dungChung.caiDat.geminiModel
        if !prefModel.isEmpty { body["preferred_model"] = prefModel }

        guiWorkerDMX(path: "/api/dmx/ai-reports/enqueue", method: "POST", bodyDict: body, sieuThiId: sieuThiId, timeout: 20) { (kq: Result<PhanHoiGuiBaoCaoAIVPS, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    hoanTat(.success((res.job, res.queued ?? false, res.cached ?? false)))
                case .failure(let err):
                    hoanTat(.failure(err))
                }
            }
        }
    }

    func layBaoCaoAIMoiNhatTuVPS(
        sieuThiId: String? = nil,
        ngay: String,
        hoanTat: @escaping (BaoCaoAIVPSDMX?, BaoCaoAIVPSDMX?) -> Void
    ) {
        guard daDangNhap else {
            DispatchQueue.main.async { hoanTat(nil, nil) }
            return
        }
        var items: [URLQueryItem] = [
            URLQueryItem(name: "loai", value: "secretary"),
            URLQueryItem(name: "ngay", value: ngay)
        ]
        if let sieuThiId, !sieuThiId.isEmpty {
            items.append(URLQueryItem(name: "sieu_thi_id", value: sieuThiId))
        }
        guiWorkerDMX(path: "/api/dmx/ai-reports/latest", queryItems: items, method: "GET", sieuThiId: sieuThiId, timeout: 18) { (kq: Result<PhanHoiBaoCaoAIMoiNhatVPS, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    hoanTat(res.latestDone, res.activeJob)
                case .failure:
                    hoanTat(nil, nil)
                }
            }
        }
    }

    func kiemTraBaoCaoAIVPSChuaXem(hoanTat: @escaping (BaoCaoAIVPSDMX?, Int) -> Void) {
        guard daDangNhap else {
            DispatchQueue.main.async { hoanTat(nil, 0) }
            return
        }
        guiWorkerDMX(path: "/api/dmx/ai-reports/latest-unread", method: "GET", timeout: 16) { (kq: Result<PhanHoiBaoCaoAIChuaXemVPS, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    hoanTat(res.job, res.pendingCount ?? 0)
                case .failure:
                    hoanTat(nil, 0)
                }
            }
        }
    }

    func xacNhanDaXemBaoCaoAIVPS(jobId: String) {
        guard daDangNhap, !jobId.isEmpty else { return }
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/ai-reports/ack", method: "POST", bodyDict: ["job_id": jobId]) { _ in }
    }

    func kiemTraTrangThaiBaoCaoAIVPS(jobId: String, hoanTat: @escaping (BaoCaoAIVPSDMX?) -> Void) {
        guard daDangNhap, !jobId.isEmpty else {
            DispatchQueue.main.async { hoanTat(nil) }
            return
        }
        let items = [URLQueryItem(name: "job_id", value: jobId)]
        guiWorkerDMX(path: "/api/dmx/ai-reports/status", queryItems: items, method: "GET", timeout: 16) { (kq: Result<PhanHoiBaoCaoAIChuaXemVPS, Error>) in
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    hoanTat(res.job)
                case .failure:
                    hoanTat(nil)
                }
            }
        }
    }

    // MARK: - Góp ý hệ thống (Mọi người gửi ảnh + nội dung; chỉ duongnt xem được)

    var laDuongNT: Bool {
        tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == Self.taiKhoanAdminGoc
    }

    func guiGopY(noiDung: String, anh: UIImage?, hoanTat: @escaping (Result<Void, Error>) -> Void) {
        var body: [String: Any] = [
            "noi_dung": noiDung,
            "sieu_thi_ten": sieuThiDangChon?.nhanHienThiMenu ?? ""
        ]
        if let anh {
            let maxSide: CGFloat = 1600
            let scale = min(1.0, maxSide / max(anh.size.width, anh.size.height, 1))
            let targetSize = CGSize(width: max(1, anh.size.width * scale), height: max(1, anh.size.height * scale))
            let resized: UIImage
            if scale < 0.99 {
                let renderer = UIGraphicsImageRenderer(size: targetSize)
                resized = renderer.image { _ in anh.draw(in: CGRect(origin: .zero, size: targetSize)) }
            } else {
                resized = anh
            }
            if let jpegData = resized.jpegData(compressionQuality: 0.78) {
                body["anh_base64"] = jpegData.base64EncodedString()
            }
        }
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/feedback", method: "POST", bodyDict: body, hoanTat: hoanTat)
    }

    func taiDanhSachGopY(hoanTat: @escaping (Result<[GopYDMX], Error>) -> Void) {
        guard laDuongNT else {
            DispatchQueue.main.async { hoanTat(.failure(NSError.dmx("Chỉ tài khoản duongnt mới có quyền xem góp ý."))) }
            return
        }
        guiWorkerDMX(path: "/api/dmx/feedback", method: "GET", timeout: 20) { (kq: Result<PhanHoiDanhSachGopY, Error>) in
            switch kq {
            case .success(let res):
                hoanTat(.success(res.items ?? []))
            case .failure(let err):
                hoanTat(.failure(err))
            }
        }
    }

    func taiAnhGopY(id: String, hoanTat: @escaping (UIImage?) -> Void) {
        guard laDuongNT, let token = phien?.accessToken, !token.isEmpty, !id.isEmpty else {
            DispatchQueue.main.async { hoanTat(nil) }
            return
        }
        var comps = URLComponents(url: diaChiWorker.appendingPathComponent("/api/dmx/feedback/image"), resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "id", value: id)]
        guard let url = comps.url else {
            DispatchQueue.main.async { hoanTat(nil) }
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 25
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        phienMang.dataTask(with: req) { data, resp, _ in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let img = (200...299).contains(code) ? data.flatMap { UIImage(data: $0) } : nil
            DispatchQueue.main.async { hoanTat(img) }
        }.resume()
    }

    func danhDauDaXemGopY(id: String? = nil, hoanTat: @escaping (Result<Void, Error>) -> Void) {
        guard laDuongNT else {
            DispatchQueue.main.async { hoanTat(.failure(NSError.dmx("Không có quyền."))) }
            return
        }
        let body: [String: Any] = id.map { ["id": $0] } ?? ["mark_all_read": true]
        guiWorkerDMXKhongCanDuLieu(path: "/api/dmx/feedback", method: "PATCH", bodyDict: body, hoanTat: hoanTat)
    }

    func xoaGopY(id: String, hoanTat: @escaping (Result<Void, Error>) -> Void) {
        guard laDuongNT else {
            DispatchQueue.main.async { hoanTat(.failure(NSError.dmx("Không có quyền."))) }
            return
        }
        guiWorkerDMXKhongCanDuLieu(
            path: "/api/dmx/feedback",
            queryItems: [URLQueryItem(name: "id", value: id)],
            method: "DELETE",
            hoanTat: hoanTat
        )
    }

    // MARK: - Tự động kiểm tra & tải phiên bản App mới nhất từ Cloudflare R2

    static var soBuildHienTai: Int {
        if let str = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
           let val = Int(str.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return val
        }
        return 0
    }

    private(set) var banCapNhatMoiNhat: PhienBanAppMoiNhatDMX?

    var coBanCapNhatMoi: Bool {
        guard let ban = banCapNhatMoiNhat, ban.urlTaiVe != nil else { return false }
        guard ban.build_number > Self.soBuildHienTai else { return false }
        return ban.daCongBoChoMoiNguoi
    }

    func kiemTraBanCapNhatApp(hoanTat: ((PhienBanAppMoiNhatDMX?) -> Void)? = nil) {
        guard daDangNhap else {
            DispatchQueue.main.async { hoanTat?(nil) }
            return
        }
        guiWorkerDMX(
            path: "/api/dmx/app-release/latest",
            queryItems: [URLQueryItem(name: "platform", value: "ios")],
            method: "GET",
            timeout: 16
        ) { [weak self] (kq: Result<PhanHoiBanCapNhatAppDMX, Error>) in
            guard let self else { return }
            switch kq {
            case .success(let res):
                self.banCapNhatMoiNhat = res.release
                NotificationCenter.default.post(name: .coBanCapNhatAppDMX, object: res.release)
                hoanTat?(res.release)
            case .failure:
                hoanTat?(self.banCapNhatMoiNhat)
            }
        }
    }

    func congBoThongBaoPhienBanMoi(
        bat: Bool,
        hoanTat: @escaping (Result<PhienBanAppMoiNhatDMX?, Error>) -> Void
    ) {
        guard laDuongNT else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError.dmx("Chỉ tài khoản siêu cấp duongnt mới có quyền phát hành thông báo phiên bản mới.")))
            }
            return
        }
        let body: [String: Any] = [
            "platform": "ios",
            "notify_enabled": bat
        ]
        guiWorkerDMX(
            path: "/api/dmx/app-release/publish",
            method: "POST",
            bodyDict: body,
            timeout: 18
        ) { [weak self] (kq: Result<PhanHoiBanCapNhatAppDMX, Error>) in
            guard let self else { return }
            DispatchQueue.main.async {
                switch kq {
                case .success(let res):
                    if let rel = res.release {
                        self.banCapNhatMoiNhat = rel
                        NotificationCenter.default.post(name: .coBanCapNhatAppDMX, object: rel)
                    }
                    hoanTat(.success(res.release))
                case .failure(let err):
                    hoanTat(.failure(err))
                }
            }
        }
    }

    private func luuKeychain(_ phien: PhienDangNhapDMX) {
        guard let data = try? JSONEncoder().encode(phien) else { return }
        xoaKeychain()
        SecItemAdd([
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: khoaKeychain,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ] as CFDictionary, nil)
    }

    private func xoaKeychain() {
        SecItemDelete([
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: khoaKeychain
        ] as CFDictionary)
    }
}

struct PhienBanAppMoiNhatDMX: Decodable {
    let platform: String
    let app_version: String
    let build_number: Int
    let tag_name: String
    let release_notes: String
    let ipa_filename: String
    let ipa_size_bytes: Int
    let download_url: String
    let release_url: String
    let released_at: String
    let notify_enabled: Bool?
    let published_build_number: Int?
    let published_at: String?

    var daCongBoChoMoiNguoi: Bool {
        guard notify_enabled == true else { return false }
        if let pub = published_build_number, pub > 0 {
            return pub >= build_number
        }
        return true
    }

    var urlTaiVe: URL? {
        if !download_url.isEmpty, let u = URL(string: download_url) { return u }
        if !release_url.isEmpty, let u = URL(string: release_url) { return u }
        return nil
    }

    var dungLuongMBText: String {
        guard ipa_size_bytes > 0 else { return "" }
        let mb = Double(ipa_size_bytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }
}

private struct PhanHoiBanCapNhatAppDMX: Decodable {
    let ok: Bool?
    let release: PhienBanAppMoiNhatDMX?
}

struct GopYDMX: Decodable {
    let id: String
    let nguon: String
    let tenant_id: String
    let username: String
    let display_name: String
    let role: String
    let sieu_thi_ten: String
    let noi_dung: String
    let has_image: Bool
    let da_xem: Bool
    let ngay_tao: String
}

private struct PhanHoiDanhSachGopY: Decodable {
    let ok: Bool?
    let items: [GopYDMX]?
    let unread_count: Int?
}

extension Notification.Name {
    static let duLieuDMXDaDongBo = Notification.Name("duLieuDMXDaDongBo")
    static let duLieuDMXDaThayDoiTaiMay = Notification.Name("duLieuDMXDaThayDoiTaiMay")
    static let yeuCauTaoLaiAnhBaoCaoBot = Notification.Name("yeuCauTaoLaiAnhBaoCaoBot")
    static let taiKhoanDMXBiDangXuat = Notification.Name("taiKhoanDMXBiDangXuat")
    static let moBanTinSangDMX = Notification.Name("moBanTinSangDMX")
    static let moBaoCaoThuKyAIDMX = Notification.Name("moBaoCaoThuKyAIDMX")
    static let sieuThiDMXDaThayDoi = Notification.Name("sieuThiDMXDaThayDoi")
    static let quyenTaiKhoanDMXDaThayDoi = Notification.Name("quyenTaiKhoanDMXDaThayDoi")
    static let cauHinhAIMessengerDaCapNhat = Notification.Name("cauHinhAIMessengerDaCapNhat")
    static let coBanCapNhatAppDMX = Notification.Name("coBanCapNhatAppDMX")
}

extension NSError {
    static func dmx(_ message: String) -> NSError {
        NSError(domain: "TongHopDMX", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
