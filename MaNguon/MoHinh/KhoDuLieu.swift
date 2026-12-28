import UIKit
import Security

/// Lưu trữ bảo mật các Gemini API Key trong iOS Keychain (không lưu dạng rõ ở UserDefaults hay file JSON Documents).
enum KhoKeychainGemini {
    private static let dichVu = "com.thanhduong.v2dmx.gemini-keys"
    private static let taiKhoan1 = "geminiApiKey"
    private static let taiKhoan2 = "geminiApiKey2"
    private static let taiKhoan3 = "geminiApiKey3"

    private static func doc(taiKhoan: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: dichVu,
            kSecAttrAccount as String: taiKhoan,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &ref) == errSecSuccess,
              let data = ref as? Data,
              let str = String(data: data, encoding: .utf8) else {
            return nil
        }
        return str
    }

    private static func luu(_ giaTri: String, taiKhoan: String) {
        let sach = giaTri.trimmingCharacters(in: .whitespacesAndNewlines)
        let xoaQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: dichVu,
            kSecAttrAccount as String: taiKhoan
        ]
        SecItemDelete(xoaQuery as CFDictionary)
        guard !sach.isEmpty, let data = sach.data(using: .utf8) else { return }
        let themQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: dichVu,
            kSecAttrAccount as String: taiKhoan,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemAdd(themQuery as CFDictionary, nil)
    }

    static func luuCacKey(k1: String, k2: String, k3: String) {
        luu(k1, taiKhoan: taiKhoan1)
        luu(k2, taiKhoan: taiKhoan2)
        luu(k3, taiKhoan: taiKhoan3)
        UserDefaults.standard.removeObject(forKey: "dmx.caiDat.geminiApiKey")
        UserDefaults.standard.removeObject(forKey: "dmx.caiDat.geminiApiKey2")
        UserDefaults.standard.removeObject(forKey: "dmx.caiDat.geminiApiKey3")
    }

    static func napHoacDiChuyenVao(_ cd: inout CaiDatDMX) {
        let kc1 = doc(taiKhoan: taiKhoan1)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let kc2 = doc(taiKhoan: taiKhoan2)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let kc3 = doc(taiKhoan: taiKhoan3)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        let ud1 = UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let ud2 = UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey2")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let ud3 = UserDefaults.standard.string(forKey: "dmx.caiDat.geminiApiKey3")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        let json1 = cd.geminiApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let json2 = cd.geminiApiKey2.trimmingCharacters(in: .whitespacesAndNewlines)
        let json3 = cd.geminiApiKey3.trimmingCharacters(in: .whitespacesAndNewlines)

        let k1 = !kc1.isEmpty ? kc1 : (!ud1.isEmpty ? ud1 : json1)
        let k2 = !kc2.isEmpty ? kc2 : (!ud2.isEmpty ? ud2 : json2)
        let k3 = !kc3.isEmpty ? kc3 : (!ud3.isEmpty ? ud3 : json3)

        if !ud1.isEmpty || !ud2.isEmpty || !ud3.isEmpty ||
           (kc1.isEmpty && !json1.isEmpty) ||
           (kc2.isEmpty && !json2.isEmpty) ||
           (kc3.isEmpty && !json3.isEmpty) {
            luuCacKey(k1: k1, k2: k2, k3: k3)
        }

        if !k1.isEmpty { cd.geminiApiKey = k1 }
        if !k2.isEmpty { cd.geminiApiKey2 = k2 }
        if !k3.isEmpty { cd.geminiApiKey3 = k3 }
    }

    static func loaiBoKeyKhiGhiDia(_ cd: CaiDatDMX) -> CaiDatDMX {
        var banSach = cd
        banSach.geminiApiKey = ""
        banSach.geminiApiKey2 = ""
        banSach.geminiApiKey3 = ""
        return banSach
    }
}

final class ThuMucDuLieu {
    static let dungChung = ThuMucDuLieu()

    let thuMuc: URL
    func tepNgay(choSieuThi id: String) -> URL {
        guard !id.isEmpty else { return thuMuc.appendingPathComponent("du-lieu-dmx-v3.json") }
        return thuMuc.appendingPathComponent("du-lieu-dmx-\(BoNhoSieuThiDMX.tenTepAnToan(id))-v4.json")
    }
    func tepCaiDat(choSieuThi id: String) -> URL {
        guard !id.isEmpty else { return thuMuc.appendingPathComponent("cai-dat-dmx-v3.json") }
        return thuMuc.appendingPathComponent("cai-dat-dmx-\(BoNhoSieuThiDMX.tenTepAnToan(id))-v4.json")
    }
    var tepNgay: URL {
        tepNgay(choSieuThi: BoNhoSieuThiDMX.idDangChon)
    }
    var tepCaiDat: URL {
        tepCaiDat(choSieuThi: BoNhoSieuThiDMX.idDangChon)
    }

    /// Không dùng prettyPrinted / sortedKeys để mã hoá JSON nhanh gấp 4 lần, không gây nghẽn CPU
    private let maHoa = JSONEncoder()
    private let giaiMa = JSONDecoder()
    private let hangDoiGhiFile = DispatchQueue(label: "com.thanhduong.tonghopdmx.ghifile", qos: .utility)
    private var congViecGhiNgay: DispatchWorkItem?
    private var congViecGhiCaiDat: DispatchWorkItem?

    private init() {
        let documents = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first!

        thuMuc = documents.appendingPathComponent("DuLieuDMX", isDirectory: true)
        try? FileManager.default.createDirectory(at: thuMuc, withIntermediateDirectories: true)
    }

    /// Bản trước lưu chung ở file v3. Khi nâng cấp, sao chép (không di chuyển/xóa)
    /// sang siêu thị mặc định để dữ liệu lịch sử luôn có đường lui cứu hộ.
    @discardableResult
    func khoiPhucDuLieuCuNeuCan(choSieuThi id: String, laMacDinh: Bool) -> Bool {
        guard laMacDinh, !id.isEmpty else { return false }
        let tepNgayCu = thuMuc.appendingPathComponent("du-lieu-dmx-v3.json")
        let tepCaiDatCu = thuMuc.appendingPathComponent("cai-dat-dmx-v3.json")
        let tepNgayMoi = tepNgay(choSieuThi: id)
        let tepCaiDatMoi = tepCaiDat(choSieuThi: id)
        guard let ngayCu = doc([String: DuLieuNgayDMX].self, tu: tepNgayCu), !ngayCu.isEmpty else { return false }

        let ngayMoi = doc([String: DuLieuNgayDMX].self, tu: tepNgayMoi)
        guard ngayMoi == nil || ngayMoi?.isEmpty == true else { return false }
        let daGhiNgay = ghi(ngayCu, vao: tepNgayMoi)
        if var caiDatCu = doc(CaiDatDMX.self, tu: tepCaiDatCu) {
            KhoKeychainGemini.napHoacDiChuyenVao(&caiDatCu)
            _ = ghi(KhoKeychainGemini.loaiBoKeyKhiGhiDia(caiDatCu), vao: tepCaiDatMoi)
        }
        return daGhiNgay
    }

    func doc<T: Decodable>(_ loai: T.Type, tu tep: URL) -> T? {
        guard let duLieu = try? Data(contentsOf: tep) else { return nil }
        return try? giaiMa.decode(loai, from: duLieu)
    }

    @discardableResult
    func ghi<T: Encodable>(_ giaTri: T, vao tep: URL) -> Bool {
        do {
            let duLieu = try maHoa.encode(giaTri)
            try duLieu.write(to: tep, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Ghi dữ liệu các ngày xuống đĩa trên luồng nền (debounce 0.35s) để tuyệt đối không làm đơ giao diện chính
    func ghiNgayBatDongBo(_ cacNgay: [String: DuLieuNgayDMX]) {
        let banSao = cacNgay
        let tep = tepNgay
        hangDoiGhiFile.async { [weak self] in
            guard let self else { return }
            self.congViecGhiNgay?.cancel()
            let cv = DispatchWorkItem { [weak self] in
                guard let self else { return }
                _ = self.ghi(banSao, vao: tep)
            }
            self.congViecGhiNgay = cv
            self.hangDoiGhiFile.asyncAfter(deadline: .now() + 0.35, execute: cv)
        }
    }

    /// Ghi dữ liệu cài đặt xuống đĩa trên luồng nền (debounce 0.25s) — luôn loại bỏ Gemini API Key khỏi file JSON trên đĩa
    func ghiCaiDatBatDongBo(_ caiDat: CaiDatDMX) {
        let banSao = KhoKeychainGemini.loaiBoKeyKhiGhiDia(caiDat)
        let tep = tepCaiDat
        hangDoiGhiFile.async { [weak self] in
            guard let self else { return }
            self.congViecGhiCaiDat?.cancel()
            let cv = DispatchWorkItem { [weak self] in
                guard let self else { return }
                _ = self.ghi(banSao, vao: tep)
            }
            self.congViecGhiCaiDat = cv
            self.hangDoiGhiFile.asyncAfter(deadline: .now() + 0.25, execute: cv)
        }
    }
}

final class KhoDuLieu {
    static func chuyenChuoiThanhSo(_ s: String) -> Double? {
        var chuoi = s
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if chuoi.contains(",") && chuoi.contains(".") {
            if let viTriPhay = chuoi.lastIndex(of: ","), let viTriCham = chuoi.lastIndex(of: "."), viTriPhay > viTriCham {
                chuoi = chuoi.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                chuoi = chuoi.replacingOccurrences(of: ",", with: "")
            }
        } else if chuoi.contains(",") {
            chuoi = chuoi.replacingOccurrences(of: ",", with: ".")
        }
        return Double(chuoi)
    }

    static let dungChung = KhoDuLieu()

    let khoaTruyCap = NSRecursiveLock()
    var cacNgay: [String: DuLieuNgayDMX] = [:]
    var caiDat = CaiDatDMX()

    /// Bộ nhớ đệm trong RAM giúp chuyển đổi qua lại giữa các tab tức thì (0ms), không phải chạy lại Regex hay vòng lặp tổng hợp nhiều ngày
    var phienBanDuLieu: Int = 1
    var boNhoDemDuLieuNgay: [String: DuLieuNgayDMX] = [:]
    var boNhoDemMatHangThang: [String: [DongThiDua]] = [:]
    var boNhoDemThucHienNVThang: [String: [String: [String: Double]]] = [:]
    var boNhoDemTongHopNV: [String: [TongHopNhanVien]] = [:]
    var boNhoDemBaoCaoSucKhoe: [String: BaoCaoSucKhoeDoiNgu] = [:]
    var boNhoDemRealtimeThang: [String: [DuLieuRealtimeNgayTrongThang]] = [:]
    var boNhoDemDuBaoThang: [String: DuBaoQuyDoiThang] = [:]
    var boNhoDemDTLuyKeThang: [String: ThongTinDoanhThu] = [:]
    var boNhoDemDTNVLuyKeThang: [String: [DoanhThuNhanVienItem]] = [:]
    var boNhoSieuThi: [String: (caiDat: CaiDatDMX, cacNgay: [String: DuLieuNgayDMX])] = [:]

    static let khoaBoNhoDemTinh = NSLock()
    static var danhSachCumTuLocBoTinh: [String] = []
    static var boNhoDemKhoaSoSanh: [String: String] = [:]
    static var boNhoDemLocTen: [String: String] = [:]
    static var boNhoDemTenChuan: [String: String] = [:]
    static var boNhoDemKhoaCoBan: [String: String] = [:]
    static var boNhoDemKhoaLienMach: [String: String] = [:]
    static var boNhoDemKhoaLMKhongThang: [String: String] = [:]

    static let khoaLuuMucDaXoa = "dmx.cacKhoaMucDaXoa.v1"
    var cacKhoaMucDaXoa: Set<String> = {
        let mang = UserDefaults.standard.stringArray(forKey: "dmx.cacKhoaMucDaXoa.v1") ?? []
        return Set(mang)
    }()

    func luuTapKhoaMucDaXoa() {
        UserDefaults.standard.set(Array(cacKhoaMucDaXoa), forKey: Self.khoaLuuMucDaXoa)
    }

    func apDungCoXoa(vao dl: inout DuLieuNgayDMX) {
        guard !cacKhoaMucDaXoa.isEmpty else { return }
        let khoa = dl.khoaNgay
        let tienTo = String(khoa.prefix(7))
        if cacKhoaMucDaXoa.contains("dt_lk|\(tienTo)") {
            dl.doanhThu = ThongTinDoanhThu()
        }
        if cacKhoaMucDaXoa.contains("dt_rt|\(khoa)") {
            dl.doanhThuRealtime = ThongTinDoanhThu()
        }
        if cacKhoaMucDaXoa.contains("td_0|\(tienTo)") {
            dl.danhSachThiDua = []
        }
        if cacKhoaMucDaXoa.contains("td_1|\(khoa)") {
            dl.danhSachThiDuaRealtime = []
        }
        if cacKhoaMucDaXoa.contains("nv_dt|\(tienTo)") {
            dl.doanhThuNhanVien = []
            dl.doanhThuNhanVienRealtime = []
            dl.sucKhoeBoSungNhanVien = [:]
        }
        if cacKhoaMucDaXoa.contains("nv_td|\(tienTo)") {
            dl.thiDuaNhanVien = [:]
            dl.thiDuaNhanVienRealtime = [:]
        }
        let tienToNVOne = "nv_one|\(tienTo)|"
        let maNVDaXoa = cacKhoaMucDaXoa.compactMap { item -> String? in
            guard item.hasPrefix(tienToNVOne) else { return nil }
            return String(item.dropFirst(tienToNVOne.count))
        }
        if !maNVDaXoa.isEmpty {
            let tapMaXoa = Set(maNVDaXoa)
            dl.doanhThuNhanVien.removeAll { tapMaXoa.contains(Self.chuanHoaMaNV($0.maNV)) }
            dl.doanhThuNhanVienRealtime.removeAll { tapMaXoa.contains(Self.chuanHoaMaNV($0.maNV)) }
            for ma in tapMaXoa {
                dl.sucKhoeBoSungNhanVien.removeValue(forKey: ma)
                for kMon in Array(dl.thiDuaNhanVien.keys) {
                    dl.thiDuaNhanVien[kMon]?.removeValue(forKey: ma)
                }
                for kMon in Array(dl.thiDuaNhanVienRealtime.keys) {
                    dl.thiDuaNhanVienRealtime[kMon]?.removeValue(forKey: ma)
                }
            }
        }
    }

    init() {
        doc()
    }

    /// Lấy bản sao an toàn của toàn bộ dữ liệu để đồng bộ nền mà không tranh chấp bộ nhớ với luồng chính
    func layBanSaoAnToan() -> (caiDat: CaiDatDMX, cacNgay: [String: DuLieuNgayDMX]) {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        return (caiDat, cacNgay)
    }

    /// Lấy bản sao cài đặt an toàn cho các luồng quét ảnh OCR nền
    func layCaiDatAnToan() -> CaiDatDMX {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        return caiDat
    }

    func xoaBoNhoDem(xoaonLocTen: Bool = false) {
        khoaTruyCap.lock()
        phienBanDuLieu &+= 1
        let cumTuHienTai = caiDat.danhSachCumTuLocBo
        boNhoDemDuLieuNgay.removeAll(keepingCapacity: true)
        boNhoDemMatHangThang.removeAll(keepingCapacity: true)
        boNhoDemThucHienNVThang.removeAll(keepingCapacity: true)
        boNhoDemTongHopNV.removeAll(keepingCapacity: true)
        boNhoDemBaoCaoSucKhoe.removeAll(keepingCapacity: true)
        boNhoDemRealtimeThang.removeAll(keepingCapacity: true)
        boNhoDemDuBaoThang.removeAll(keepingCapacity: true)
        boNhoDemDTLuyKeThang.removeAll(keepingCapacity: true)
        boNhoDemDTNVLuyKeThang.removeAll(keepingCapacity: true)
        khoaTruyCap.unlock()
        Self.khoaBoNhoDemTinh.lock()
        Self.danhSachCumTuLocBoTinh = cumTuHienTai
        if xoaonLocTen {
            Self.boNhoDemLocTen.removeAll(keepingCapacity: true)
        }
        Self.khoaBoNhoDemTinh.unlock()
    }

    func doc() {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let thuMuc = ThuMucDuLieu.dungChung
        if var cd = thuMuc.doc(CaiDatDMX.self, tu: thuMuc.tepCaiDat) {
            let coKeyTrongJson = !cd.geminiApiKey.isEmpty || !cd.geminiApiKey2.isEmpty || !cd.geminiApiKey3.isEmpty
            KhoKeychainGemini.napHoacDiChuyenVao(&cd)
            caiDat = cd
            if coKeyTrongJson {
                thuMuc.ghiCaiDatBatDongBo(cd)
            }
        } else {
            var cd = CaiDatDMX()
            KhoKeychainGemini.napHoacDiChuyenVao(&cd)
            caiDat = cd
        }
        Self.khoaBoNhoDemTinh.lock()
        Self.danhSachCumTuLocBoTinh = caiDat.danhSachCumTuLocBo
        Self.boNhoDemLocTen.removeAll(keepingCapacity: true)
        Self.khoaBoNhoDemTinh.unlock()

        if var giaTri = thuMuc.doc([String: DuLieuNgayDMX].self, tu: thuMuc.tepNgay) {
            for (khoa, var dl) in giaTri {
                dl.khoaNgay = khoa
                apDungCoXoa(vao: &dl)
                giaTri[khoa] = dl
            }
            cacNgay = giaTri
        } else {
            cacNgay = [:]
        }
        xoaBoNhoDem(xoaonLocTen: true)
    }

    /// Chuyển dữ liệu bằng RAM/ổ máy trước, không chờ mạng. Mỗi lần rời một siêu thị
    /// đều cập nhật snapshot mới nhất nên quay lại gần như tức thời.
    func chuyenSieuThiNhanh(tu idCu: String, sang idMoi: String, laMacDinh: Bool) {
        let thuMuc = ThuMucDuLieu.dungChung
        let daKhoiPhuc = thuMuc.khoiPhucDuLieuCuNeuCan(choSieuThi: idMoi, laMacDinh: laMacDinh)

        khoaTruyCap.lock()
        if !idCu.isEmpty && idCu != idMoi {
            boNhoSieuThi[idCu] = (caiDat, cacNgay)
        }
        if !daKhoiPhuc, let daCo = boNhoSieuThi[idMoi] {
            caiDat = daCo.caiDat
            cacNgay = daCo.cacNgay
            xoaBoNhoDem(xoaonLocTen: true)
            khoaTruyCap.unlock()
            return
        }
        khoaTruyCap.unlock()

        var cd = thuMuc.doc(CaiDatDMX.self, tu: thuMuc.tepCaiDat(choSieuThi: idMoi)) ?? CaiDatDMX()
        KhoKeychainGemini.napHoacDiChuyenVao(&cd)
        let ngay = thuMuc.doc([String: DuLieuNgayDMX].self, tu: thuMuc.tepNgay(choSieuThi: idMoi)) ?? [:]
        khoaTruyCap.lock()
        caiDat = cd
        cacNgay = ngay
        boNhoSieuThi[idMoi] = (cd, ngay)
        xoaBoNhoDem(xoaonLocTen: true)
        khoaTruyCap.unlock()
    }

    /// Đọc trước các siêu thị chưa mở trên luồng nền để lần chọn đầu tiên cũng nhanh.
    func napTruocSieuThi(id: String, laMacDinh: Bool) {
        guard !id.isEmpty else { return }
        khoaTruyCap.lock()
        let daCo = boNhoSieuThi[id] != nil
        khoaTruyCap.unlock()
        guard !daCo else { return }
        let thuMuc = ThuMucDuLieu.dungChung
        _ = thuMuc.khoiPhucDuLieuCuNeuCan(choSieuThi: id, laMacDinh: laMacDinh)
        var cd = thuMuc.doc(CaiDatDMX.self, tu: thuMuc.tepCaiDat(choSieuThi: id)) ?? CaiDatDMX()
        KhoKeychainGemini.napHoacDiChuyenVao(&cd)
        let ngay = thuMuc.doc([String: DuLieuNgayDMX].self, tu: thuMuc.tepNgay(choSieuThi: id)) ?? [:]
        khoaTruyCap.lock()
        if boNhoSieuThi[id] == nil { boNhoSieuThi[id] = (cd, ngay) }
        khoaTruyCap.unlock()
    }

    /// Lấy Doanh thu Lũy kế cố định của tháng (mỗi lần nhập ở ngày mới sẽ thay thế cho ngày hôm trước)
    func doanhThuLuyKeThang(cho ngay: Date) -> ThongTinDoanhThu {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoa = TienIchNgay.khoa.string(from: ngay)
        if let daDem = boNhoDemDTLuyKeThang[khoa] {
            return daDem
        }
        let tienTo = String(khoa.prefix(7))
        if let hienTai = cacNgay[khoa]?.doanhThu, hienTai.coDuLieu {
            boNhoDemDTLuyKeThang[khoa] = hienTai
            return hienTai
        }
        for k in cacNgay.keys.filter({ $0.hasPrefix(tienTo) }).sorted(by: >) {
            if let dt = cacNgay[k]?.doanhThu, dt.coDuLieu {
                boNhoDemDTLuyKeThang[khoa] = dt
                return dt
            }
        }
        let trong = ThongTinDoanhThu()
        boNhoDemDTLuyKeThang[khoa] = trong
        return trong
    }

    /// Lấy thông số Sức khỏe bổ sung của nhân viên trong tháng
    func sucKhoeBoSungNhanVienThang(cho ngay: Date) -> [String: DuLieuSucKhoeBoSungNV] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoa = TienIchNgay.khoa.string(from: ngay)
        let tienTo = String(khoa.prefix(7))
        var ketQua: [String: DuLieuSucKhoeBoSungNV] = [:]
        for k in cacNgay.keys.filter({ $0.hasPrefix(tienTo) && $0 <= khoa }).sorted() {
            guard let bang = cacNgay[k]?.sucKhoeBoSungNhanVien, !bang.isEmpty else { continue }
            for (ma, info) in bang {
                if let cu = ketQua[ma] {
                    ketQua[ma] = cu.gop(voi: info)
                } else {
                    ketQua[ma] = info
                }
            }
        }
        return ketQua
    }

    /// Lấy Doanh thu QĐ từng tháng trong 6 tháng gần nhất (kết thúc tại tháng của `ngay`) cho 1 nhân viên
    func layDoanhThuQDTheo6ThangGanNhat(
        maNV: String,
        den ngay: Date,
        doanhThuThangHienTai: Double,
        boSung: DuLieuSucKhoeBoSungNV? = nil
    ) -> [(nhanThang: String, giaTri: Double?)] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let lich = TienIchNgay.lich
        let maChuan = Self.chuanHoaMaNV(maNV)
        var ketQua: [(nhanThang: String, giaTri: Double?)] = []

        for offset in stride(from: -5, through: 0, by: 1) {
            guard let ngayThang = lich.date(byAdding: .month, value: offset, to: ngay) else { continue }
            let nam = lich.component(.year, from: ngayThang)
            let thang = lich.component(.month, from: ngayThang)
            let tienTo = String(format: "%04d-%02d", nam, thang)
            let nhan = String(format: "%02d/%04d", thang, nam)

            if let valBoSung = boSung?.doanhThuQDTungThang[nhan], valBoSung > 0 {
                ketQua.append((nhan, valBoSung))
                continue
            }
            if offset == 0 && doanhThuThangHienTai > 0 {
                ketQua.append((nhan, doanhThuThangHienTai))
                continue
            }

            var giaTriTimThay: Double?
            for k in cacNgay.keys.filter({ $0.hasPrefix(tienTo) }).sorted(by: >) {
                if let ds = cacNgay[k]?.doanhThuNhanVien,
                   let item = ds.first(where: { Self.chuanHoaMaNV($0.maNV) == maChuan }),
                   item.doanhThuQD > 0 {
                    giaTriTimThay = item.doanhThuQD
                    break
                }
            }
            ketQua.append((nhan, giaTriTimThay))
        }
        return ketQua
    }

    /// Kiểm tra và loại bỏ dữ liệu Doanh thu NV bị nhiễm từ bảng Ma trận Thi đua Nhân viên (ví dụ SỐ LƯỢNG có số lẻ thập phân 5.24, 16.43). Tuyệt đối giữ nguyên nhân viên có ít đơn nhưng tỉ trọng cao (như Nguyễn Ngọc Đẩu 23986: SL=2, DTQĐ=117, Tỉ trọng=62.5%)
    static func laItemDTNVBiNhiemMaTran(_ it: DoanhThuNhanVienItem) -> Bool {
        if abs(it.soLuong - it.soLuong.rounded()) > 0.01 { return true }
        return false
    }

    static func locSachDanhSachDTNV(_ ds: [DoanhThuNhanVienItem]) -> [DoanhThuNhanVienItem] {
        guard !ds.isEmpty else { return [] }
        let dsHopLe = ds.filter { !laItemDTNVBiNhiemMaTran($0) }
        guard !dsHopLe.isEmpty else { return [] }
        var mapTheoMa: [String: DoanhThuNhanVienItem] = [:]
        var thuTu: [String] = []
        for it in dsHopLe {
            let ma = chuanHoaMaNV(it.maNV)
            let khoa = ma.isEmpty ? it.hoTen : ma
            guard !khoa.isEmpty else { continue }
            if let cu = mapTheoMa[khoa] {
                let diemCu = abs(cu.doanhThuQD) * 1000 + abs(cu.soLuong) * 10 + abs(cu.phanTramQuyDoi)
                let diemMoi = abs(it.doanhThuQD) * 1000 + abs(it.soLuong) * 10 + abs(it.phanTramQuyDoi)
                var gop = (diemMoi >= diemCu) ? it : cu
                let phu = (diemMoi >= diemCu) ? cu : it
                if abs(gop.doanhThuQD) < 0.0001 && abs(phu.doanhThuQD) > 0.0001 { gop.doanhThuQD = phu.doanhThuQD }
                if abs(gop.soLuong) < 0.0001 && abs(phu.soLuong) > 0.0001 { gop.soLuong = phu.soLuong }
                if abs(gop.dtQDKhoanVay) < 0.0001 && abs(phu.dtQDKhoanVay) > 0.0001 { gop.dtQDKhoanVay = phu.dtQDKhoanVay }
                if abs(gop.phanTramQuyDoi) < 0.0001 && abs(phu.phanTramQuyDoi) > 0.0001 { gop.phanTramQuyDoi = phu.phanTramQuyDoi }
                if gop.gioCong <= 0.0001 && phu.gioCong > 0.0001 { gop.gioCong = phu.gioCong }
                if gop.gioCongHoTro <= 0.0001 && phu.gioCongHoTro > 0.0001 { gop.gioCongHoTro = phu.gioCongHoTro }
                mapTheoMa[khoa] = gop
            } else {
                mapTheoMa[khoa] = it
                thuTu.append(khoa)
            }
        }
        return thuTu.compactMap { mapTheoMa[$0] }
    }

    /// Lấy Doanh thu Lũy kế Nhân viên của tháng (khi nhập mới sẽ thay thế dữ liệu cũ)
    func doanhThuNhanVienLuyKeThang(cho ngay: Date) -> [DoanhThuNhanVienItem] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoa = TienIchNgay.khoa.string(from: ngay)
        if let daDem = boNhoDemDTNVLuyKeThang[khoa] {
            return daDem
        }
        let tienTo = String(khoa.prefix(7))
        if let hienTai = cacNgay[khoa]?.doanhThuNhanVien {
            let sach = Self.locSachDanhSachDTNV(hienTai)
            if !sach.isEmpty {
                boNhoDemDTNVLuyKeThang[khoa] = sach
                return sach
            }
        }
        for k in cacNgay.keys.filter({ $0.hasPrefix(tienTo) }).sorted(by: >) {
            if let ds = cacNgay[k]?.doanhThuNhanVien {
                let sach = Self.locSachDanhSachDTNV(ds)
                if !sach.isEmpty {
                    boNhoDemDTNVLuyKeThang[khoa] = sach
                    return sach
                }
            }
        }
        boNhoDemDTNVLuyKeThang[khoa] = []
        return []
    }

    /// Xoá toàn bộ dữ liệu Nhân viên (Sức khỏe 27 điểm, Doanh thu NV & Thi đua NV) của tháng để dữ liệu cũ không còn tồn đọng
    func xoaDoanhThuNhanVienLuyKeThang(cho ngay: Date, xoaCaThiDuaNV: Bool = true) {
        khoaTruyCap.lock()
        let khoa = TienIchNgay.khoa.string(from: ngay)
        let tienTo = String(khoa.prefix(7))
        cacKhoaMucDaXoa.insert("nv_dt|\(tienTo)")
        if xoaCaThiDuaNV {
            cacKhoaMucDaXoa.insert("nv_td|\(tienTo)")
        }
        luuTapKhoaMucDaXoa()
        var khoaCanDongBo = Set(cacNgay.keys.filter { $0.hasPrefix(tienTo) })
        khoaCanDongBo.insert(khoa)
        for k in khoaCanDongBo {
            if cacNgay[k] == nil {
                cacNgay[k] = DuLieuNgayDMX(
                    khoaNgay: k,
                    capNhatLuc: "",
                    thongTinDonVi: "",
                    doanhThu: ThongTinDoanhThu(),
                    danhSachThiDua: []
                )
            }
            cacNgay[k]?.doanhThuNhanVien = []
            cacNgay[k]?.doanhThuNhanVienRealtime = []
            cacNgay[k]?.sucKhoeBoSungNhanVien = [:]
            if xoaCaThiDuaNV {
                cacNgay[k]?.thiDuaNhanVien = [:]
                cacNgay[k]?.thiDuaNhanVienRealtime = [:]
            }
        }
        xoaBoNhoDem()
        let banSaoNgay = cacNgay
        khoaTruyCap.unlock()

        ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgay)
        for k in khoaCanDongBo {
            if let dlDaXoa = banSaoNgay[k] {
                DichVuDongBo.dungChung.dayDuLieuNgay(dlDaXoa)
            }
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .duLieuDMXDaThayDoiTaiMay, object: khoa)
        }
    }

    /// Xoá riêng dữ liệu Doanh thu Nhân viên Realtime của ngày đang chọn
    func xoaDoanhThuNhanVienRealtime(cho ngay: Date) {
        khoaTruyCap.lock()
        let khoa = TienIchNgay.khoa.string(from: ngay)
        if var dl = cacNgay[khoa] {
            dl.doanhThuNhanVienRealtime = []
            dl.thiDuaNhanVienRealtime = [:]
            cacNgay[khoa] = dl
        }
        xoaBoNhoDem()
        let banSaoNgay = cacNgay
        let dlDaXoa = cacNgay[khoa]
        khoaTruyCap.unlock()

        ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgay)
        if let dlDaXoa {
            DichVuDongBo.dungChung.dayDuLieuNgay(dlDaXoa)
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .duLieuDMXDaThayDoiTaiMay, object: khoa)
        }
    }

    /// Xoá dữ liệu đã quét của riêng 1 nhân viên cụ thể trong toàn bộ tháng
    func xoaDuLieuMotNhanVien(maNV: String, cho ngay: Date) {
        let maChuan = Self.chuanHoaMaNV(maNV)
        guard !maChuan.isEmpty else { return }
        khoaTruyCap.lock()
        let khoa = TienIchNgay.khoa.string(from: ngay)
        let tienTo = String(khoa.prefix(7))
        cacKhoaMucDaXoa.insert("nv_one|\(tienTo)|\(maChuan)")
        luuTapKhoaMucDaXoa()
        var khoaCanDongBo = Set(cacNgay.keys.filter { $0.hasPrefix(tienTo) })
        khoaCanDongBo.insert(khoa)

        for k in khoaCanDongBo {
            guard var dl = cacNgay[k] else { continue }
            dl.doanhThuNhanVien.removeAll { Self.chuanHoaMaNV($0.maNV) == maChuan }
            dl.doanhThuNhanVienRealtime.removeAll { Self.chuanHoaMaNV($0.maNV) == maChuan }
            dl.sucKhoeBoSungNhanVien.removeValue(forKey: maChuan)
            dl.sucKhoeBoSungNhanVien.removeValue(forKey: maNV)
            for kMon in Array(dl.thiDuaNhanVien.keys) {
                dl.thiDuaNhanVien[kMon]?.removeValue(forKey: maChuan)
                dl.thiDuaNhanVien[kMon]?.removeValue(forKey: maNV)
            }
            for kMon in Array(dl.thiDuaNhanVienRealtime.keys) {
                dl.thiDuaNhanVienRealtime[kMon]?.removeValue(forKey: maChuan)
                dl.thiDuaNhanVienRealtime[kMon]?.removeValue(forKey: maNV)
            }
            cacNgay[k] = dl
        }
        xoaBoNhoDem()
        let banSaoNgay = cacNgay
        khoaTruyCap.unlock()

        ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgay)
        for k in khoaCanDongBo {
            if let dlDaXoa = banSaoNgay[k] {
                DichVuDongBo.dungChung.dayDuLieuNgay(dlDaXoa)
            }
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .duLieuDMXDaThayDoiTaiMay, object: khoa)
        }
    }

    /// Xoá danh sách Thi đua ngành hàng theo chế độ (Lũy kế xoá toàn tháng + xoá luôn thi đua NV để số môn NV về 0; Realtime xoá ngày đang chọn)
    func xoaThiDuaTheoCheDo(cho ngay: Date, cheDo: LoaiCheDoDoanhThu) {
        khoaTruyCap.lock()
        let khoa = TienIchNgay.khoa.string(from: ngay)
        let tienTo = String(khoa.prefix(7))
        cacKhoaMucDaXoa.insert("td_\(cheDo.rawValue)|\(cheDo == .luyKe ? tienTo : khoa)")
        if cheDo == .luyKe {
            cacKhoaMucDaXoa.insert("nv_td|\(tienTo)")
        }
        luuTapKhoaMucDaXoa()
        var khoaCanDongBo = Set<String>([khoa])
        if cheDo == .luyKe {
            for k in cacNgay.keys where k.hasPrefix(tienTo) {
                khoaCanDongBo.insert(k)
            }
        }
        for k in khoaCanDongBo {
            if cacNgay[k] == nil {
                cacNgay[k] = DuLieuNgayDMX(
                    khoaNgay: k,
                    capNhatLuc: "",
                    thongTinDonVi: "",
                    doanhThu: ThongTinDoanhThu(),
                    danhSachThiDua: []
                )
            }
            if cheDo == .luyKe {
                cacNgay[k]?.danhSachThiDua = []
                cacNgay[k]?.thiDuaNhanVien = [:]
                if var bangSK = cacNgay[k]?.sucKhoeBoSungNhanVien, !bangSK.isEmpty {
                    for ma in Array(bangSK.keys) {
                        bangSK[ma]?.phanTramThiDuaCaNhan = nil
                    }
                    cacNgay[k]?.sucKhoeBoSungNhanVien = bangSK
                }
            } else {
                cacNgay[k]?.danhSachThiDuaRealtime = []
                cacNgay[k]?.thiDuaNhanVienRealtime = [:]
            }
        }
        var banSaoCaiDatCanLuu: CaiDatDMX?
        if cheDo == .luyKe && !caiDat.monThiDuaTheoDoiLuyKe.isEmpty {
            caiDat.monThiDuaTheoDoiLuyKe = []
            banSaoCaiDatCanLuu = caiDat
        }
        xoaBoNhoDem()
        let banSaoNgay = cacNgay
        khoaTruyCap.unlock()

        if let cdMoi = banSaoCaiDatCanLuu {
            ThuMucDuLieu.dungChung.ghiCaiDatBatDongBo(cdMoi)
            DichVuDongBo.dungChung.dayCaiDat(cdMoi)
        }

        ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgay)
        for k in khoaCanDongBo {
            if let dlDaXoa = banSaoNgay[k] {
                DichVuDongBo.dungChung.dayDuLieuNgay(dlDaXoa)
            }
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .duLieuDMXDaThayDoiTaiMay, object: khoa)
        }
    }

    /// Xoá Doanh thu Lũy kế cố định của tháng
    func xoaDoanhThuLuyKeThang(cho ngay: Date) {
        khoaTruyCap.lock()
        let khoa = TienIchNgay.khoa.string(from: ngay)
        let tienTo = String(khoa.prefix(7))
        cacKhoaMucDaXoa.insert("dt_lk|\(tienTo)")
        luuTapKhoaMucDaXoa()
        let doanhThuTrong = ThongTinDoanhThu()
        var khoaCanDongBo = Set(cacNgay.keys.filter { k in
            k.hasPrefix(tienTo) && cacNgay[k]?.doanhThu != doanhThuTrong
        })
        khoaCanDongBo.insert(khoa)
        for k in khoaCanDongBo {
            cacNgay[k]?.doanhThu = ThongTinDoanhThu()
        }
        xoaBoNhoDem()
        var dl = duLieu(cho: ngay)
        dl.doanhThu = ThongTinDoanhThu()
        cacNgay[khoa] = dl
        xoaBoNhoDem()
        let banSaoNgay = cacNgay
        khoaTruyCap.unlock()

        ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgay)
        for k in khoaCanDongBo {
            if let ngayDaXoa = banSaoNgay[k] {
                DichVuDongBo.dungChung.dayDuLieuNgay(ngayDaXoa)
            }
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .duLieuDMXDaThayDoiTaiMay, object: khoa)
        }
    }

    /// Xoá Doanh thu Realtime của ngày đang chọn
    func xoaDoanhThuRealtime(cho ngay: Date) {
        khoaTruyCap.lock()
        let khoa = TienIchNgay.khoa.string(from: ngay)
        cacKhoaMucDaXoa.insert("dt_rt|\(khoa)")
        luuTapKhoaMucDaXoa()
        var dl = duLieu(cho: ngay)
        dl.doanhThuRealtime = ThongTinDoanhThu()
        cacNgay[khoa] = dl
        xoaBoNhoDem()
        let banSaoNgay = cacNgay
        khoaTruyCap.unlock()

        ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgay)
        if let ngayDaXoa = banSaoNgay[khoa] {
            DichVuDongBo.dungChung.dayDuLieuNgay(ngayDaXoa)
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .duLieuDMXDaThayDoiTaiMay, object: khoa)
        }
    }

    /// Khóa tháng dạng "yyyy-MM"
    func khoaThang(cho ngay: Date) -> String {
        let k = TienIchNgay.khoa.string(from: ngay)
        return String(k.prefix(7))
    }

    /// Số ngày thực tế của tháng (28, 29, 30 hoặc 31)
    func soNgayTrongThang(cho ngay: Date) -> Int {
        TienIchNgay.lich.range(of: .day, in: .month, for: ngay)?.count ?? 30
    }

    /// Lấy Mục tiêu Doanh thu Quy đổi tháng từ Target QĐ Lũy kế đã quét
    func mucTieuDoanhThuQDThang(cho ngay: Date) -> Double {
        let lk = doanhThuLuyKeThang(cho: ngay)
        if lk.targetQuyDoi > 0 {
            return lk.targetQuyDoi
        }
        return 0
    }

    /// Tính toán Dự báo Doanh thu QĐ cuối tháng, % HT QĐ dự kiến & % Quy đổi dự kiến cho bảng Biểu đồ tháng.
    func tinhDuBaoQuyDoiTuRealtime(cho ngay: Date, cheDoDangXem: LoaiCheDoDoanhThu = .realtime) -> DuBaoQuyDoiThang {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoaDem = "\(TienIchNgay.khoa.string(from: ngay))|\(cheDoDangXem.rawValue)"
        if let daDem = boNhoDemDuBaoThang[khoaDem] {
            return daDem
        }
        let soNgay = max(1, soNgayTrongThang(cho: ngay))
        let lk = doanhThuLuyKeThang(cho: ngay)
        let mucTieuThang = lk.targetQuyDoi
        let mucTieuNgay = mucTieuThang > 0 ? (mucTieuThang / Double(soNgay)) : 0

        let khoaDen = TienIchNgay.khoa.string(from: ngay)
        let tatCaNgay = danhSachRealtimeTheoNgayTrongThang(cho: ngay)
        let cacNgayCoRTDenNgay = tatCaNgay.filter { $0.khoaNgay <= khoaDen && ($0.doanhThuQuyDoi > 0 || $0.doanhThuThuc > 0) }
        let cacNgayCoRTTrongThang = tatCaNgay.filter { $0.doanhThuQuyDoi > 0 || $0.doanhThuThuc > 0 }
        let cacNgayCoRT = !cacNgayCoRTDenNgay.isEmpty ? cacNgayCoRTDenNgay : cacNgayCoRTTrongThang

        let dlNgayChon = duLieu(cho: ngay)

        var soNgayTinh = cacNgayCoRT.count
        var tongQD = cacNgayCoRT.reduce(0.0) { $0 + $1.doanhThuQuyDoi }
        var tongThuc = cacNgayCoRT.reduce(0.0) { $0 + $1.doanhThuThuc }

        let tbQDMoiNgay: Double
        let tbThucMoiNgay: Double

        if soNgayTinh > 0 {
            tbQDMoiNgay = tongQD / Double(soNgayTinh)
            tbThucMoiNgay = tongThuc / Double(soNgayTinh)
        } else if lk.coDuLieu {
            let ngayDaQua = lk.soNgayDaQua > 0 ? lk.soNgayDaQua : max(1, TienIchNgay.lich.component(.day, from: ngay))
            soNgayTinh = ngayDaQua
            tongQD = lk.doanhThuQuyDoi
            tongThuc = lk.doanhThuThuc
            tbQDMoiNgay = ngayDaQua > 0 ? (lk.doanhThuQuyDoi / Double(ngayDaQua)) : 0
            tbThucMoiNgay = ngayDaQua > 0 ? (lk.doanhThuThuc / Double(ngayDaQua)) : 0
        } else {
            tbQDMoiNgay = 0
            tbThucMoiNgay = 0
        }

        let duKienQDCuoiThang = lk.duKienQuyDoi > 0 ? lk.duKienQuyDoi : (tbQDMoiNgay * Double(soNgay))
        let duKienThucCuoiThang = lk.duKienThuc > 0 ? lk.duKienThuc : (tbThucMoiNgay * Double(soNgay))

        let phanTramHTQDDuKien: Double
        if lk.phanTramHTQuyDoi > 0 {
            phanTramHTQDDuKien = lk.phanTramHTQuyDoi
        } else if dlNgayChon.doanhThuRealtime.phanTramHTQuyDoi > 0 {
            phanTramHTQDDuKien = dlNgayChon.doanhThuRealtime.phanTramHTQuyDoi
        } else if mucTieuThang > 0, duKienQDCuoiThang > 0 {
            phanTramHTQDDuKien = (duKienQDCuoiThang / mucTieuThang) * 100.0
        } else if dlNgayChon.doanhThuRealtime.targetQuyDoi > 0, tbQDMoiNgay > 0 {
            phanTramHTQDDuKien = (tbQDMoiNgay / dlNgayChon.doanhThuRealtime.targetQuyDoi) * 100.0
        } else {
            phanTramHTQDDuKien = 0
        }

        let phanTramQDDuKien: Double
        if duKienThucCuoiThang > 0, duKienQDCuoiThang > 0 {
            phanTramQDDuKien = ((duKienQDCuoiThang - duKienThucCuoiThang) / duKienThucCuoiThang) * 100.0
        } else {
            let dt = (cheDoDangXem == .luyKe) ? dlNgayChon.doanhThu : dlNgayChon.doanhThuRealtime
            phanTramQDDuKien = dt.phanTramQuyDoi
        }

        let ketQua = DuBaoQuyDoiThang(
            mucTieuThang: mucTieuThang,
            soNgayTrongThang: soNgay,
            mucTieuMoiNgay: mucTieuNgay,
            soNgayCoRealtime: soNgayTinh,
            tongDTThucRealtime: tongThuc,
            tongDTQDRealtime: tongQD,
            trungBinhThucMoiNgay: tbThucMoiNgay,
            trungBinhQDMoiNgay: tbQDMoiNgay,
            duKienThucCuoiThang: duKienThucCuoiThang,
            duKienQDCuoiThang: duKienQDCuoiThang,
            phanTramHTQDDuKien: phanTramHTQDDuKien,
            phanTramQuyDoiDuKien: phanTramQDDuKien
        )
        boNhoDemDuBaoThang[khoaDem] = ketQua
        return ketQua
    }

    /// Danh sách Doanh thu Realtime (Thực & Quy đổi) theo từng ngày trong tháng để vẽ đồ thị cột và bảng tổng hợp
    func danhSachRealtimeTheoNgayTrongThang(cho ngay: Date) -> [DuLieuRealtimeNgayTrongThang] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let lich = TienIchNgay.lich
        let nam = lich.component(.year, from: ngay)
        let thang = lich.component(.month, from: ngay)
        let khoaThangDem = String(format: "%04d-%02d", nam, thang)
        if let daDem = boNhoDemRealtimeThang[khoaThangDem] {
            return daDem
        }
        let soNgay = lich.range(of: .day, in: .month, for: ngay)?.count ?? 30

        var ketQua: [DuLieuRealtimeNgayTrongThang] = []
        ketQua.reserveCapacity(soNgay)
        for d in 1...soNgay {
            var comp = DateComponents()
            comp.year = nam
            comp.month = thang
            comp.day = d
            let ngayD = lich.date(from: comp) ?? ngay
            let khoa = String(format: "%04d-%02d-%02d", nam, thang, d)
            let rt = cacNgay[khoa]?.doanhThuRealtime ?? ThongTinDoanhThu()
            ketQua.append(
                DuLieuRealtimeNgayTrongThang(
                    ngay: ngayD,
                    khoaNgay: khoa,
                    ngayTrongThang: d,
                    doanhThu: rt
                )
            )
        }
        boNhoDemRealtimeThang[khoaThangDem] = ketQua
        return ketQua
    }

    /// Thông tin tóm tắt 1 tháng lưu trữ dữ liệu lũy kế (tháng nào ra tháng ấy)
    struct TomTatThangLuuTru {
        let tienToThang: String      // "yyyy-MM"
        let thang: Int
        let nam: Int
        let ngayDaiDien: Date
        let soNgayCoDuLieu: Int
        let dtQuyDoiLuyKe: Double
        let soNVCoDuLieu: Int
        let soMonThiDua: Int
        let laThangHienTai: Bool

        var nhanNgan: String { String(format: "T%02d/%04d", thang, nam) }
        var nhanDayDu: String { String(format: "Tháng %02d/%04d", thang, nam) }
    }

    static func tienToThang(cua ngay: Date) -> String {
        String(TienIchNgay.khoa.string(from: ngay).prefix(7))
    }

    static func laThangHienTai(_ ngay: Date) -> Bool {
        tienToThang(cua: ngay) == tienToThang(cua: Date())
    }

    /// Trả về ngày đại diện khi người dùng chọn xem lại 1 tháng (`yyyy-MM`):
    /// - Nếu là tháng hiện tại: trả về hôm nay.
    /// - Nếu là tháng trước: trả về ngày mới nhất có dữ liệu lũy kế trong tháng đó (hoặc ngày cuối tháng đó).
    func ngayDaiDienChoThang(_ tienToThang: String) -> Date {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        return ngayDaiDienChoThangKhongKhoa(tienToThang)
    }

    func ngayDaiDienChoThangKhongKhoa(_ tienToThang: String) -> Date {
        let lich = TienIchNgay.lich
        let homNay = lich.startOfDay(for: Date())
        if Self.tienToThang(cua: homNay) == tienToThang {
            return homNay
        }

        let cacKhoaThang = cacNgay.keys.filter { $0.hasPrefix(tienToThang) }.sorted(by: >)
        if let khoaUuTien = cacKhoaThang.first(where: { k in
            guard let dl = cacNgay[k] else { return false }
            return !dl.doanhThuNhanVien.isEmpty || !dl.thiDuaNhanVien.isEmpty || !dl.danhSachThiDua.isEmpty || dl.doanhThu.coDuLieu
        }), let d = TienIchNgay.khoa.date(from: khoaUuTien) {
            return d
        }
        if let khoaMoiNhat = cacKhoaThang.first, let d = TienIchNgay.khoa.date(from: khoaMoiNhat) {
            return d
        }

        let parts = tienToThang.split(separator: "-")
        if parts.count == 2, let nam = Int(parts[0]), let thang = Int(parts[1]),
           let dauThang = lich.date(from: DateComponents(year: nam, month: thang, day: 1)),
           let soNgay = lich.range(of: .day, in: .month, for: dauThang)?.count,
           let cuoiThang = lich.date(from: DateComponents(year: nam, month: thang, day: soNgay)) {
            return cuoiThang
        }
        return homNay
    }

    /// Danh sách tất cả các tháng có dữ liệu lưu trữ (luôn gồm tháng hiện tại và tháng liền trước) để xem lại lịch sử từng tháng.
    func danhSachThangLuuTru() -> [TomTatThangLuuTru] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }

        let lich = TienIchNgay.lich
        let homNay = lich.startOfDay(for: Date())
        let tienToHienTai = Self.tienToThang(cua: homNay)
        var tapThang = Set<String>([tienToHienTai])
        if let thangTruocDate = lich.date(byAdding: .month, value: -1, to: homNay) {
            tapThang.insert(Self.tienToThang(cua: thangTruocDate))
        }
        for khoa in cacNgay.keys where khoa.count >= 7 {
            tapThang.insert(String(khoa.prefix(7)))
        }

        return tapThang.sorted(by: >).compactMap { tienTo -> TomTatThangLuuTru? in
            let parts = tienTo.split(separator: "-")
            guard parts.count == 2, let nam = Int(parts[0]), let thang = Int(parts[1]) else { return nil }
            let cacKhoa = cacNgay.keys.filter { $0.hasPrefix(tienTo) }.sorted(by: >)
            var dtQD: Double = 0
            var soNV: Int = 0
            var soMon: Int = 0
            var soNgayCoSo: Int = 0
            for k in cacKhoa {
                guard let dl = cacNgay[k] else { continue }
                let coSo = dl.doanhThu.coDuLieu || dl.doanhThuRealtime.coDuLieu || !dl.danhSachThiDua.isEmpty || !dl.doanhThuNhanVien.isEmpty || !dl.thiDuaNhanVien.isEmpty
                if coSo { soNgayCoSo += 1 }
                if dtQD <= 0, dl.doanhThu.doanhThuQuyDoi > 0 { dtQD = dl.doanhThu.doanhThuQuyDoi }
                if soNV == 0 {
                    let nvSach = Self.locSachDanhSachDTNV(dl.doanhThuNhanVien)
                    if !nvSach.isEmpty {
                        soNV = nvSach.count
                    } else if !dl.sucKhoeBoSungNhanVien.isEmpty {
                        soNV = dl.sucKhoeBoSungNhanVien.count
                    }
                }
                if soMon == 0, !dl.danhSachThiDua.isEmpty {
                    soMon = dl.danhSachThiDua.count
                }
            }
            return TomTatThangLuuTru(
                tienToThang: tienTo,
                thang: thang,
                nam: nam,
                ngayDaiDien: ngayDaiDienChoThangKhongKhoa(tienTo),
                soNgayCoDuLieu: soNgayCoSo,
                dtQuyDoiLuyKe: dtQD,
                soNVCoDuLieu: soNV,
                soMonThiDua: soMon,
                laThangHienTai: tienTo == tienToHienTai
            )
        }
    }

    func duLieu(cho ngay: Date) -> DuLieuNgayDMX {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoa = TienIchNgay.khoa.string(from: ngay)
        if let daDem = boNhoDemDuLieuNgay[khoa] {
            return daDem
        }

        let tienTo = String(khoa.prefix(7))
        let luyKeThang = doanhThuLuyKeThang(cho: ngay)
        let dtNVLuyKeThang = doanhThuNhanVienLuyKeThang(cho: ngay)
        let skBoSungThang = sucKhoeBoSungNhanVienThang(cho: ngay)

        // Tìm target Lũy kế & Realtime gần nhất trong tháng (tách biệt hoàn toàn giữa Lũy kế và Realtime)
        var targetTheoKhoaTrongThang: [String: Double] = [:]
        var targetRealtimeTheoKhoaTrongThang: [String: Double] = [:]
        for kNgay in cacNgay.keys.filter({ $0.hasPrefix(tienTo) && $0 <= khoa }).sorted() {
            guard let dlNgay = cacNgay[kNgay] else { continue }
            for d in dlNgay.danhSachThiDua where d.target > 0 {
                let k1 = Self.chuanHoaKhoaSoSanh(Self.apDungLocTuCaiDat(d.tenNganhHangGoc))
                let k2 = Self.chuanHoaKhoaSoSanh(d.tenNganhHangGoc)
                if !k1.isEmpty { targetTheoKhoaTrongThang[k1] = d.target }
                if !k2.isEmpty { targetTheoKhoaTrongThang[k2] = d.target }
            }
            for d in dlNgay.danhSachThiDuaRealtime where d.target > 0 {
                let k1 = Self.chuanHoaKhoaSoSanh(Self.apDungLocTuCaiDat(d.tenNganhHangGoc))
                let k2 = Self.chuanHoaKhoaSoSanh(d.tenNganhHangGoc)
                if !k1.isEmpty { targetRealtimeTheoKhoaTrongThang[k1] = d.target }
                if !k2.isEmpty { targetRealtimeTheoKhoaTrongThang[k2] = d.target }
            }
        }

        // Kế thừa danh sách Thi đua Lũy kế gần nhất trong cùng tháng (trừ khi đã bấm xoá thủ công)
        // để khi qua ngày mới hoặc vừa mở app, bảng Thi đua hiện ngay lập tức không phải chờ đồng bộ mạng.
        let thiDuaLuyKeGanNhatThang: [DongThiDua] = {
            if cacKhoaMucDaXoa.contains("td_0|\(tienTo)") { return [] }
            let khoaGanNhat = cacNgay.keys
                .filter { $0.hasPrefix(tienTo) && $0 <= khoa && (cacNgay[$0]?.danhSachThiDua.isEmpty == false) }
                .max()
            guard let k = khoaGanNhat, var ds = cacNgay[k]?.danhSachThiDua, !ds.isEmpty else { return [] }
            for i in ds.indices {
                ds[i].tenNganhHang = KhoDuLieu.apDungLocTuCaiDat(ds[i].tenNganhHangGoc)
            }
            return Self.gopDanhSachThiDua(cu: [], moi: ds)
        }()

        if var coSan = cacNgay[khoa] {
            if !coSan.doanhThu.coDuLieu && luyKeThang.coDuLieu {
                coSan.doanhThu = luyKeThang
            }
            if coSan.danhSachThiDua.isEmpty && !thiDuaLuyKeGanNhatThang.isEmpty {
                coSan.danhSachThiDua = thiDuaLuyKeGanNhatThang
            }
            if coSan.doanhThuNhanVien.isEmpty && !dtNVLuyKeThang.isEmpty {
                coSan.doanhThuNhanVien = dtNVLuyKeThang
            }
            if !skBoSungThang.isEmpty {
                var gopSK = skBoSungThang
                for (ma, skNgay) in coSan.sucKhoeBoSungNhanVien {
                    if let cu = gopSK[ma] {
                        gopSK[ma] = cu.gop(voi: skNgay)
                    } else {
                        gopSK[ma] = skNgay
                    }
                }
                coSan.sucKhoeBoSungNhanVien = gopSK
            }
            for i in coSan.danhSachThiDua.indices {
                let goc = coSan.danhSachThiDua[i].tenNganhHangGoc
                coSan.danhSachThiDua[i].tenNganhHang = KhoDuLieu.apDungLocTuCaiDat(goc)
                if coSan.danhSachThiDua[i].target <= 0 {
                    let k1 = Self.chuanHoaKhoaSoSanh(coSan.danhSachThiDua[i].tenNganhHang)
                    let k2 = Self.chuanHoaKhoaSoSanh(goc)
                    if let t = targetTheoKhoaTrongThang[k1] ?? targetTheoKhoaTrongThang[k2], t > 0 {
                        coSan.danhSachThiDua[i].target = t
                    }
                }
            }
            coSan.danhSachThiDua = Self.gopDanhSachThiDua(cu: [], moi: coSan.danhSachThiDua)

            for i in coSan.danhSachThiDuaRealtime.indices {
                let goc = coSan.danhSachThiDuaRealtime[i].tenNganhHangGoc
                coSan.danhSachThiDuaRealtime[i].tenNganhHang = KhoDuLieu.apDungLocTuCaiDat(goc)
                if coSan.danhSachThiDuaRealtime[i].target <= 0 {
                    let k1 = Self.chuanHoaKhoaSoSanh(coSan.danhSachThiDuaRealtime[i].tenNganhHang)
                    let k2 = Self.chuanHoaKhoaSoSanh(goc)
                    if let t = targetRealtimeTheoKhoaTrongThang[k1] ?? targetRealtimeTheoKhoaTrongThang[k2], t > 0 {
                        coSan.danhSachThiDuaRealtime[i].target = t
                    }
                }
            }
            coSan.danhSachThiDuaRealtime = Self.gopDanhSachThiDua(cu: [], moi: coSan.danhSachThiDuaRealtime)
            boNhoDemDuLieuNgay[khoa] = coSan
            return coSan
        }

        let moi = DuLieuNgayDMX(
            khoaNgay: khoa,
            capNhatLuc: "",
            thongTinDonVi: "",
            doanhThu: luyKeThang,
            doanhThuRealtime: ThongTinDoanhThu(),
            danhSachThiDua: thiDuaLuyKeGanNhatThang,
            danhSachThiDuaRealtime: [],
            doanhThuNhanVien: dtNVLuyKeThang,
            sucKhoeBoSungNhanVien: skBoSungThang
        )
        boNhoDemDuLieuNgay[khoa] = moi
        return moi
    }

    func luu(_ duLieu: DuLieuNgayDMX) {
        khoaTruyCap.lock()
        var banLuu = duLieu
        let tienTo = String(banLuu.khoaNgay.prefix(7))
        var coThayDoiCoXoa = false
        if banLuu.doanhThu.coDuLieu && cacKhoaMucDaXoa.remove("dt_lk|\(tienTo)") != nil { coThayDoiCoXoa = true }
        if banLuu.doanhThuRealtime.coDuLieu && cacKhoaMucDaXoa.remove("dt_rt|\(banLuu.khoaNgay)") != nil { coThayDoiCoXoa = true }
        if !banLuu.danhSachThiDua.isEmpty && cacKhoaMucDaXoa.remove("td_0|\(tienTo)") != nil { coThayDoiCoXoa = true }
        if !banLuu.danhSachThiDuaRealtime.isEmpty && cacKhoaMucDaXoa.remove("td_1|\(banLuu.khoaNgay)") != nil { coThayDoiCoXoa = true }
        if !banLuu.doanhThuNhanVien.isEmpty || !banLuu.doanhThuNhanVienRealtime.isEmpty || !banLuu.sucKhoeBoSungNhanVien.isEmpty {
            if cacKhoaMucDaXoa.remove("nv_dt|\(tienTo)") != nil { coThayDoiCoXoa = true }
            for item in banLuu.doanhThuNhanVien + banLuu.doanhThuNhanVienRealtime {
                let ma = Self.chuanHoaMaNV(item.maNV)
                if !ma.isEmpty && cacKhoaMucDaXoa.remove("nv_one|\(tienTo)|\(ma)") != nil { coThayDoiCoXoa = true }
            }
            for ma in banLuu.sucKhoeBoSungNhanVien.keys {
                let maChuan = Self.chuanHoaMaNV(ma)
                if !maChuan.isEmpty && cacKhoaMucDaXoa.remove("nv_one|\(tienTo)|\(maChuan)") != nil { coThayDoiCoXoa = true }
            }
        }
        if !banLuu.thiDuaNhanVien.isEmpty || !banLuu.thiDuaNhanVienRealtime.isEmpty {
            if cacKhoaMucDaXoa.remove("nv_td|\(tienTo)") != nil { coThayDoiCoXoa = true }
        }
        if coThayDoiCoXoa { luuTapKhoaMucDaXoa() }

        for i in banLuu.danhSachThiDua.indices {
            let goc = banLuu.danhSachThiDua[i].tenNganhHangGoc
            banLuu.danhSachThiDua[i].tenNganhHang = Self.apDungLocTuCaiDat(goc)
        }
        banLuu.danhSachThiDua = Self.gopDanhSachThiDua(cu: [], moi: banLuu.danhSachThiDua)

        // Danh sách môn Thi đua Lũy kế là danh sách chung của tháng: đồng bộ sang các ngày cùng tháng để xoá/thay đổi môn có hiệu lực ngay
        if !banLuu.danhSachThiDua.isEmpty {
            for k in cacNgay.keys where k.hasPrefix(tienTo) && k != banLuu.khoaNgay {
                cacNgay[k]?.danhSachThiDua = banLuu.danhSachThiDua
            }
        } else if cacKhoaMucDaXoa.contains("td_0|\(tienTo)") {
            for k in cacNgay.keys where k.hasPrefix(tienTo) && k != banLuu.khoaNgay {
                cacNgay[k]?.danhSachThiDua = []
            }
        }

        for i in banLuu.danhSachThiDuaRealtime.indices {
            let goc = banLuu.danhSachThiDuaRealtime[i].tenNganhHangGoc
            banLuu.danhSachThiDuaRealtime[i].tenNganhHang = Self.apDungLocTuCaiDat(goc)
        }
        banLuu.danhSachThiDuaRealtime = Self.gopDanhSachThiDua(cu: [], moi: banLuu.danhSachThiDuaRealtime)

        // Doanh thu Lũy kế là cố định của tháng: khi người dùng nhập vào mỗi ngày sẽ thay thế cho ngày hôm trước trong cùng tháng
        if banLuu.doanhThu.coDuLieu {
            for k in cacNgay.keys where k.hasPrefix(tienTo) {
                cacNgay[k]?.doanhThu = banLuu.doanhThu
            }
        } else if !cacKhoaMucDaXoa.contains("dt_lk|\(tienTo)") {
            for k in cacNgay.keys.filter({ $0.hasPrefix(tienTo) && $0 != banLuu.khoaNgay }).sorted(by: >) {
                if let dtCu = cacNgay[k]?.doanhThu, dtCu.coDuLieu {
                    banLuu.doanhThu = dtCu
                    break
                }
            }
        }

        // Doanh thu Lũy kế nhân viên: mỗi khi nhập mới sẽ thay thế hoàn toàn dữ liệu cũ của tháng
        if !banLuu.doanhThuNhanVien.isEmpty {
            for k in cacNgay.keys where k.hasPrefix(tienTo) {
                cacNgay[k]?.doanhThuNhanVien = banLuu.doanhThuNhanVien
            }
        } else if !cacKhoaMucDaXoa.contains("nv_dt|\(tienTo)") {
            for k in cacNgay.keys.filter({ $0.hasPrefix(tienTo) && $0 != banLuu.khoaNgay }).sorted(by: >) {
                if let dsCu = cacNgay[k]?.doanhThuNhanVien, !dsCu.isEmpty {
                    banLuu.doanhThuNhanVien = dsCu
                    break
                }
            }
        }

        if !banLuu.sucKhoeBoSungNhanVien.isEmpty {
            for k in cacNgay.keys where k.hasPrefix(tienTo) && k != banLuu.khoaNgay {
                var skCu = cacNgay[k]?.sucKhoeBoSungNhanVien ?? [:]
                for (ma, skMoi) in banLuu.sucKhoeBoSungNhanVien {
                    if let cu = skCu[ma] {
                        skCu[ma] = cu.gop(voi: skMoi)
                    } else {
                        skCu[ma] = skMoi
                    }
                }
                cacNgay[k]?.sucKhoeBoSungNhanVien = skCu
            }
        }

        cacNgay[banLuu.khoaNgay] = banLuu
        xoaBoNhoDem()
        let banSaoNgay = cacNgay
        khoaTruyCap.unlock()

        ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgay)
        DichVuDongBo.dungChung.dayDuLieuNgay(banLuu)
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .duLieuDMXDaThayDoiTaiMay, object: banLuu.khoaNgay)
        }
    }

    /// Tập hợp toàn bộ môn thi đua đã biết từ danh sách hiện tại + dữ liệu Lũy kế & Realtime đã lưu.
    func tatCaMonThiDuaDaBiet(themTu danhSachHienTai: [DongThiDua] = []) -> [(khoa: String, ten: String)] {
        var banDo: [String: String] = [:]
        func them(_ ds: [DongThiDua]) {
            for d in ds {
                let k = Self.chuanHoaKhoaLienMachThiDua(d.tenNganhHangGoc.isEmpty ? d.tenNganhHang : d.tenNganhHangGoc)
                guard !k.isEmpty else { continue }
                if banDo[k] == nil {
                    banDo[k] = d.tenNganhHang
                }
            }
        }
        them(danhSachHienTai)
        khoaTruyCap.lock()
        let khoaMoiNhat = cacNgay.keys.sorted(by: >).prefix(14)
        for kNgay in khoaMoiNhat {
            if let dl = cacNgay[kNgay] {
                them(dl.danhSachThiDua)
                them(dl.danhSachThiDuaRealtime)
            }
        }
        khoaTruyCap.unlock()
        return banDo.map { (khoa: $0.key, ten: $0.value) }.sorted {
            let t1 = $0.ten.replacingOccurrences(of: "^T\\d{1,2}\\s*[-–]\\s*", with: "", options: .regularExpression)
            let t2 = $1.ten.replacingOccurrences(of: "^T\\d{1,2}\\s*[-–]\\s*", with: "", options: .regularExpression)
            return t1.localizedCaseInsensitiveCompare(t2) == .orderedAscending
        }
    }

    func luuCaiDat(_ moi: CaiDatDMX) {
        khoaTruyCap.lock()
        var moi = moi
        moi.danhSachNhanVien = NhanVienQuanLy.sapXepAZ(moi.danhSachNhanVien)
        let doiCumTu = (caiDat.danhSachCumTuLocBo != moi.danhSachCumTuLocBo)
        UserDefaults.standard.set(moi.phuongPhapQuetThiDua.rawValue, forKey: "dmx.caiDat.phuongPhapQuetThiDua.v2")
        UserDefaults.standard.set(moi.phuongPhapQuetThiDua.rawValue, forKey: "dmx.caiDat.phuongPhapQuetThiDua")
        KhoKeychainGemini.luuCacKey(k1: moi.geminiApiKey, k2: moi.geminiApiKey2, k3: moi.geminiApiKey3)
        UserDefaults.standard.set(moi.hienThiNangSuatNhanVien, forKey: "dmx.caiDat.hienThiNangSuatNhanVien")
        caiDat = moi
        xoaBoNhoDem(xoaonLocTen: doiCumTu)
        let banSaoCaiDat = moi
        var banSaoNgayCanLuu: [String: DuLieuNgayDMX]?
        if doiCumTu {
            for (khoa, var dl) in cacNgay {
                for i in dl.danhSachThiDua.indices {
                    let goc = dl.danhSachThiDua[i].tenNganhHangGoc
                    dl.danhSachThiDua[i].tenNganhHang = KhoDuLieu.apDungLocTuCaiDat(goc)
                }
                dl.danhSachThiDua = Self.gopDanhSachThiDua(cu: [], moi: dl.danhSachThiDua)

                for i in dl.danhSachThiDuaRealtime.indices {
                    let goc = dl.danhSachThiDuaRealtime[i].tenNganhHangGoc
                    dl.danhSachThiDuaRealtime[i].tenNganhHang = KhoDuLieu.apDungLocTuCaiDat(goc)
                }
                dl.danhSachThiDuaRealtime = Self.gopDanhSachThiDua(cu: [], moi: dl.danhSachThiDuaRealtime)
                cacNgay[khoa] = dl
            }
            xoaBoNhoDem()
            banSaoNgayCanLuu = cacNgay
        }
        khoaTruyCap.unlock()

        ThuMucDuLieu.dungChung.ghiCaiDatBatDongBo(banSaoCaiDat)
        if let banSaoNgayCanLuu {
            ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgayCanLuu)
        }
        DichVuDongBo.dungChung.dayCaiDat(moi)
    }

    /// Chuẩn hoá dữ liệu tải về từ đám mây trên luồng nền rồi gán nhanh vào bộ nhớ để tránh làm khựng giao diện người dùng
    func nhapDuLieuDamMay(caiDat moi: CaiDatDMX?, cacNgay ngayMoi: [String: DuLieuNgayDMX]) {
        khoaTruyCap.lock()
        if var moi {
            moi.danhSachNhanVien = NhanVienQuanLy.sapXepAZ(moi.danhSachNhanVien)
            if UserDefaults.standard.object(forKey: "dmx.caiDat.phuongPhapQuetThiDua.v2") != nil,
               let luuPP = PhuongPhapQuetThiDua(rawValue: UserDefaults.standard.integer(forKey: "dmx.caiDat.phuongPhapQuetThiDua.v2")) {
                moi.phuongPhapQuetThiDua = luuPP
            }
            KhoKeychainGemini.napHoacDiChuyenVao(&moi)
            caiDat = moi
        }
        xoaBoNhoDem(xoaonLocTen: true)
        for (khoa, var duLieu) in ngayMoi {
            duLieu.khoaNgay = khoa
            for i in duLieu.danhSachThiDua.indices {
                let goc = duLieu.danhSachThiDua[i].tenNganhHangGoc
                duLieu.danhSachThiDua[i].tenNganhHang = KhoDuLieu.apDungLocTuCaiDat(goc)
            }
            duLieu.danhSachThiDua = Self.gopDanhSachThiDua(cu: [], moi: duLieu.danhSachThiDua)

            for i in duLieu.danhSachThiDuaRealtime.indices {
                let goc = duLieu.danhSachThiDuaRealtime[i].tenNganhHangGoc
                duLieu.danhSachThiDuaRealtime[i].tenNganhHang = KhoDuLieu.apDungLocTuCaiDat(goc)
            }
            duLieu.danhSachThiDuaRealtime = Self.gopDanhSachThiDua(cu: [], moi: duLieu.danhSachThiDuaRealtime)
            apDungCoXoa(vao: &duLieu)
            cacNgay[khoa] = duLieu
        }
        xoaBoNhoDem()
        let banSaoCaiDat = caiDat
        let banSaoNgay = cacNgay
        khoaTruyCap.unlock()

        ThuMucDuLieu.dungChung.ghiCaiDatBatDongBo(banSaoCaiDat)
        ThuMucDuLieu.dungChung.ghiNgayBatDongBo(banSaoNgay)
    }

    func datLaiSauDangXuat() {
        khoaTruyCap.lock()
        caiDat = CaiDatDMX()
        cacNgay = [:]
        boNhoSieuThi.removeAll()
        xoaBoNhoDem(xoaonLocTen: true)
        khoaTruyCap.unlock()
        // Chỉ xóa RAM. Không ghi file rỗng đè lên dữ liệu của tài khoản vừa đăng xuất;
        // khi đăng nhập lại app có thể mở ngay cache cũ rồi mới đồng bộ phần mới nhất.
    }

    /// Danh sách mặt hàng đồng bộ theo chế độ đang xem (Lũy kế hoặc Realtime)
    func danhSachMatHangThang(den ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) -> [DongThiDua] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoaDen = TienIchNgay.khoa.string(from: ngay)
        let khoaDem = "\(khoaDen)|\(cheDo.rawValue)"
        if let daDem = boNhoDemMatHangThang[khoaDem] {
            return daDem
        }
        let dlNgay = duLieu(cho: ngay)
        if cheDo == .realtime {
            if !dlNgay.danhSachThiDuaRealtime.isEmpty {
                boNhoDemMatHangThang[khoaDem] = dlNgay.danhSachThiDuaRealtime
                return dlNgay.danhSachThiDuaRealtime
            }
            let tienTo = String(khoaDen.prefix(7))
            let cacKhoa = cacNgay.keys.filter { $0.hasPrefix(tienTo) && $0 <= khoaDen }.sorted(by: >)
            for khoa in cacKhoa {
                if let dl = cacNgay[khoa], !dl.danhSachThiDuaRealtime.isEmpty {
                    var ds = dl.danhSachThiDuaRealtime
                    for i in ds.indices {
                        ds[i].tenNganhHang = Self.apDungLocTuCaiDat(ds[i].tenNganhHangGoc)
                    }
                    let kq = Self.gopDanhSachThiDua(cu: [], moi: ds)
                    boNhoDemMatHangThang[khoaDem] = kq
                    return kq
                }
            }
            if !dlNgay.danhSachThiDua.isEmpty {
                boNhoDemMatHangThang[khoaDem] = dlNgay.danhSachThiDua
                return dlNgay.danhSachThiDua
            }
        } else {
            if !dlNgay.danhSachThiDua.isEmpty {
                var ds = dlNgay.danhSachThiDua
                for i in ds.indices {
                    let chuanGoc = Self.chuanHoaTenMonThiDuaChuan(ds[i].tenNganhHangGoc)
                    if !chuanGoc.isEmpty { ds[i].tenNganhHangGoc = chuanGoc }
                    ds[i].tenNganhHang = Self.apDungLocTuCaiDat(ds[i].tenNganhHangGoc)
                }
                let kq = Self.gopDanhSachThiDua(cu: [], moi: ds)
                boNhoDemMatHangThang[khoaDem] = kq
                return kq
            }
            let tienTo = String(khoaDen.prefix(7))
            let cacKhoa = cacNgay.keys.filter { $0.hasPrefix(tienTo) && $0 <= khoaDen }.sorted(by: >)
            for khoa in cacKhoa {
                if let dl = cacNgay[khoa], !dl.danhSachThiDua.isEmpty {
                    var ds = dl.danhSachThiDua
                    for i in ds.indices {
                        ds[i].tenNganhHang = Self.apDungLocTuCaiDat(ds[i].tenNganhHangGoc)
                    }
                    let kq = Self.gopDanhSachThiDua(cu: [], moi: ds)
                    boNhoDemMatHangThang[khoaDem] = kq
                    return kq
                }
            }
        }
        boNhoDemMatHangThang[khoaDem] = []
        return []
    }

    /// Lấy danh sách mã NV được chia Target cho 1 ngành hàng (đồng bộ cả khóa tên đã lọc và khóa tên gốc)
    func danhSachMaNVChiaTarget(cho dong: DongThiDua, trong tapCaiDat: CaiDatDMX? = nil) -> [String] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let cd = tapCaiDat ?? caiDat
        let tatCaMa = cd.danhSachNhanVien.map(\.maNV)
        let k1 = Self.chuanHoaKhoaSoSanh(dong.tenNganhHang)
        let k2 = Self.chuanHoaKhoaSoSanh(dong.tenNganhHangGoc)
        if let ds = cd.chiaTargetNganhHang[k1] ?? cd.chiaTargetNganhHang[k2] {
            let loc = ds.filter { tatCaMa.contains($0) }
            if loc.count >= 14 || loc.isEmpty {
                return tatCaMa
            }
            return loc
        }
        return tatCaMa
    }

    /// Đồng bộ cập nhật Target & ĐVT (DT/SL) của 1 ngành hàng từ màn hình Chia Target (Cài đặt) sang Bảng Thi Đua
    func capNhatTargetNganhHang(dongGoc: DongThiDua, targetMoi: Double, loaiChiTieuMoi: LoaiChiTieuThiDua? = nil, cho ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) {
        khoaTruyCap.lock()
        let k1 = Self.chuanHoaKhoaSoSanh(dongGoc.tenNganhHang)
        let k2 = Self.chuanHoaKhoaSoSanh(dongGoc.tenNganhHangGoc)
        var dl = duLieu(cho: ngay)
        var ds = dl.danhSachThiDua(theo: cheDo)
        var daCapNhat = false
        for i in ds.indices {
            let dk1 = Self.chuanHoaKhoaSoSanh(ds[i].tenNganhHang)
            let dk2 = Self.chuanHoaKhoaSoSanh(ds[i].tenNganhHangGoc)
            if ds[i].id == dongGoc.id || dk1 == k1 || dk2 == k2 {
                ds[i].target = targetMoi
                if let loai = loaiChiTieuMoi {
                    ds[i].loaiChiTieu = loai
                }
                daCapNhat = true
            }
        }
        if daCapNhat {
            dl.ganDanhSachThiDua(ds, theo: cheDo)
            khoaTruyCap.unlock()
            luu(dl)
        } else {
            let khoaDen = TienIchNgay.khoa.string(from: ngay)
            let tienTo = String(khoaDen.prefix(7))
            let cacKhoa = cacNgay.keys.filter { $0.hasPrefix(tienTo) && $0 <= khoaDen }.sorted(by: >)
            var dlCanLuu: DuLieuNgayDMX?
            for khoa in cacKhoa {
                guard var dlCu = cacNgay[khoa] else { continue }
                var dsCu = dlCu.danhSachThiDua(theo: cheDo)
                guard !dsCu.isEmpty else { continue }
                for i in dsCu.indices {
                    let dk1 = Self.chuanHoaKhoaSoSanh(Self.apDungLocTuCaiDat(dsCu[i].tenNganhHangGoc))
                    let dk2 = Self.chuanHoaKhoaSoSanh(dsCu[i].tenNganhHangGoc)
                    if dk1 == k1 || dk2 == k2 {
                        dsCu[i].target = targetMoi
                        if let loai = loaiChiTieuMoi {
                            dsCu[i].loaiChiTieu = loai
                        }
                    }
                }
                dlCu.ganDanhSachThiDua(dsCu, theo: cheDo)
                dlCanLuu = dlCu
                break
            }
            khoaTruyCap.unlock()
            if let dlCanLuu {
                luu(dlCanLuu)
            }
        }
    }

    /// Tổng hợp số thực hiện của từng nhân viên theo từng mặt hàng theo chế độ Lũy kế hoặc Realtime
    func thucHienNhanVienTheoMatHangThang(den ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) -> [String: [String: Double]] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoaDen = TienIchNgay.khoa.string(from: ngay)
        let khoaDem = "\(khoaDen)|\(cheDo.rawValue)"
        if let daDem = boNhoDemThucHienNVThang[khoaDem] {
            return daDem
        }
        if cheDo == .realtime {
            let kq = duLieu(cho: ngay).thiDuaNhanVienRealtime
            boNhoDemThucHienNVThang[khoaDem] = kq
            return kq
        }

        let tienTo = String(khoaDen.prefix(7))
        var cacKhoa = cacNgay.keys.filter { $0.hasPrefix(tienTo) && $0 <= khoaDen }.sorted()
        if !cacKhoa.contains(khoaDen) {
            cacKhoa.append(khoaDen)
        }

        var ketQua: [String: [String: Double]] = [:]
        for khoa in cacKhoa {
            let dl = (khoa == khoaDen) ? duLieu(cho: ngay) : cacNgay[khoa]
            guard let bangNganh = dl?.thiDuaNhanVien else { continue }
            for (khoaNganh, bangNV) in bangNganh {
                ketQua[khoaNganh, default: [:]].merge(bangNV) { cu, moi in
                    abs(moi) > 0.0001 ? moi : cu
                }
                let kLM = Self.chuanHoaKhoaLienMachThiDua(khoaNganh)
                if !kLM.isEmpty {
                    ketQua[kLM, default: [:]].merge(bangNV) { cu, moi in
                        abs(moi) > 0.0001 ? moi : cu
                    }
                }
            }
        }
        boNhoDemThucHienNVThang[khoaDem] = ketQua
        return ketQua
    }

    /// Danh sách xếp hạng nhân viên cho 1 ngành hàng cụ thể (chia theo Lũy kế hoặc Realtime)
    /// So khớp 2 khóa liền mạch thi đua, xử lý trường hợp tên môn trên bảng Siêu thị bị cắt ngắn cuối dòng
    /// (VD: "Hút bụi / Máy Lọc KK / Hút Ẩm" ↔ "Hút bụi / Máy Lọc KK / Hút Ẩm / Tạo Ẩm",
    /// "Trả chậm (Không tính HC) & Ví" ↔ "Trả chậm (Không tính HC) & Ví trả sau").
    /// Yêu cầu khóa ngắn hơn dài >= 12 ký tự để tránh khớp nhầm môn ngắn ("Điện tử" vs "Điện tử Samsung").
    static func khoaLienMachThiDuaKhop(_ a: String, _ b: String) -> Bool {
        guard !a.isEmpty, !b.isEmpty else { return false }
        if a == b { return true }
        let minLen = min(a.count, b.count)
        guard minLen >= 12 else { return false }
        return a.hasPrefix(b) || b.hasPrefix(a)
    }

    static func timBangThucHienNganh(
        trong bangTong: [String: [String: Double]],
        tenHienThi: String,
        tenGoc: String
    ) -> [String: Double] {
        let k1 = chuanHoaKhoaSoSanh(tenHienThi)
        let k2 = chuanHoaKhoaSoSanh(tenGoc)
        let kLM1 = chuanHoaKhoaLienMachThiDua(tenHienThi)
        let kLM2 = chuanHoaKhoaLienMachThiDua(tenGoc)
        if let v = bangTong[k1] ?? bangTong[k2] ?? bangTong[kLM1] ?? bangTong[kLM2] {
            return v
        }
        let cacKLM = [kLM2, kLM1].filter { $0.count >= 12 }
        guard !cacKLM.isEmpty else { return [:] }
        for (k, v) in bangTong {
            let kLMKey = chuanHoaKhoaLienMachThiDua(k)
            if cacKLM.contains(where: { khoaLienMachThiDuaKhop($0, kLMKey) }) {
                return v
            }
        }
        return [:]
    }

    func danhSachXepHangNhanVien(cho dong: DongThiDua, den ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) -> [DongXepHangNhanVienNganh] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoaNganh = Self.chuanHoaKhoaSoSanh(dong.tenNganhHang)
        let dsMaDuocChon = danhSachMaNVChiaTarget(cho: dong)
        let soNV = dsMaDuocChon.count
        guard soNV > 0 else { return [] }

        let bangAllTH = thucHienNhanVienTheoMatHangThang(den: ngay, cheDo: cheDo)
        let bangTH = Self.timBangThucHienNganh(trong: bangAllTH, tenHienThi: dong.tenNganhHang, tenGoc: dong.tenNganhHangGoc)
        let targetCaNhanChung = (bangTH["__target_ca_nhan__"] ?? 0) > 0.0001
            ? (bangTH["__target_ca_nhan__"] ?? 0)
            : (dong.target / Double(soNV))
        let bangSK = sucKhoeBoSungNhanVienThang(cho: ngay)
        let khoaLM = Self.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc)

        return dsMaDuocChon.map { maNV in
            let nv = caiDat.danhSachNhanVien.first(where: { $0.maNV == maNV }) ?? NhanVienQuanLy(maNV: maNV, hoTen: "NV \(maNV)")
            let targetCaNhan = (bangTH["__target_\(maNV)__"] ?? 0) > 0.0001
                ? (bangTH["__target_\(maNV)__"] ?? 0)
                : targetCaNhanChung
            let thTuBang = bangTH[maNV]
            let ptTuSK = bangSK[maNV]?.phanTramThiDuaCaNhan?[khoaLM] ?? bangSK[maNV]?.phanTramThiDuaCaNhan?[khoaNganh]
            let thucHien: Double
            let phanTramHT: Double
            if let ptSK = ptTuSK {
                if targetCaNhan > 0.0001 {
                    if let th = thTuBang, abs(th) > 0.0001 {
                        thucHien = th
                        let htTinh = (th / targetCaNhan) * 100.0
                        phanTramHT = abs(htTinh - ptSK) <= 2.5 ? ptSK : htTinh
                    } else if abs(ptSK) > 0.0001 {
                        thucHien = ((targetCaNhan * ptSK / 100.0) * 100.0).rounded() / 100.0
                        phanTramHT = ptSK
                    } else {
                        thucHien = 0
                        phanTramHT = 0
                    }
                } else {
                    thucHien = thTuBang ?? 0
                    phanTramHT = ptSK
                }
            } else {
                thucHien = thTuBang ?? 0
                phanTramHT = targetCaNhan > 0.0001 ? (thucHien / targetCaNhan) * 100.0 : 0
            }
            return DongXepHangNhanVienNganh(
                maNV: maNV,
                hoTen: nv.hoTen,
                thucHien: thucHien,
                targetCaNhan: targetCaNhan,
                phanTramHT: phanTramHT
            )
        }.sorted {
            if abs($0.phanTramHT - $1.phanTramHT) > 0.001 {
                return $0.phanTramHT > $1.phanTramHT
            }
            if abs($0.thucHien - $1.thucHien) > 0.001 {
                return $0.thucHien > $1.thucHien
            }
            return NhanVienQuanLy.soSanhAZ(
                NhanVienQuanLy(maNV: $0.maNV, hoTen: $0.hoTen),
                NhanVienQuanLy(maNV: $1.maNV, hoTen: $1.hoTen)
            )
        }
    }

    /// Bảng tổng hợp nhân viên (chia theo Lũy kế hoặc Realtime).
    /// Target doanh thu QĐ của siêu thị (đã áp dụng % điều chỉnh target) chia đều cho tổng số nhân viên.
    /// Khi % target siêu thị thay đổi trong Cài đặt, giá trị trả về tự động cập nhật theo.
    func targetDoanhThuMoiNhanVien(
        cho ngay: Date,
        cheDo: LoaiCheDoDoanhThu,
        soNhanVien: Int? = nil
    ) -> (targetSieuThi: Double, targetMoiNV: Double, soNV: Int, phanTramDieuChinh: Double) {
        let dl = duLieu(cho: ngay)
        let dtGoc = (cheDo == .luyKe) ? dl.doanhThu : dl.doanhThuRealtime
        let ptDieuChinh = caiDat.phanTramTarget(cho: cheDo)
        let dtHienThi = dtGoc.apDungPhanTramTarget(ptDieuChinh, cheDo: cheDo)
        let targetST = dtHienThi.targetQuyDoi > 0 ? dtHienThi.targetQuyDoi : dtHienThi.targetThuc
        let tongNV = soNhanVien ?? caiDat.danhSachNhanVien.count
        let moiNV = (tongNV > 0 && targetST > 0) ? (targetST / Double(tongNV)) : 0
        return (targetST, moiNV, tongNV, ptDieuChinh)
    }

    /// Tên đơn vị hiển thị ở chân ảnh xuất báo cáo và trong nội dung báo cáo.
    /// Ưu tiên lấy tên siêu thị đang chọn chứa dữ liệu (nếu đã đặt tên khác "Siêu thị mặc định");
    /// chỉ dùng `thongTinDonVi` quét từ ảnh làm dự phòng.
    func tenDonViHienThi(cho dl: DuLieuNgayDMX? = nil) -> String {
        let chuanHoa: (String) -> String = { raw in
            raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                .lowercased()
                .replacingOccurrences(of: "đ", with: "d")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }
        let laMacDinh: (String) -> Bool = { raw in
            let s = chuanHoa(raw)
            return s.isEmpty || s == "sieu thi mac dinh" || s == "default" || s == "dmx hub"
        }

        if let st = DichVuDongBo.dungChung.sieuThiDangChon {
            let tenST = st.tenSieuThi.trimmingCharacters(in: .whitespacesAndNewlines)
            if !laMacDinh(tenST) {
                return tenST
            }
        }
        if let tuDuLieu = dl?.thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines), !tuDuLieu.isEmpty {
            return tuDuLieu
        }
        if let st = DichVuDongBo.dungChung.sieuThiDangChon {
            let maST = st.maSieuThi.trimmingCharacters(in: .whitespacesAndNewlines)
            if !laMacDinh(maST) {
                return maST
            }
        }
        return "ĐIỆN MÁY XANH"
    }

    // MARK: - Event Doanh thu Nhân viên (Tổng hợp Realtime theo từng ngày diễn ra Event)
}
