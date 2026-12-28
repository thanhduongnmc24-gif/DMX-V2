import UIKit
import CryptoKit

/// Phân tích ảnh bảng số liệu bằng Gemini Flash (Phương pháp 3) với API Key tích hợp sẵn trong app hoặc API Key nhập mới ở Cài đặt.
final class DichVuQuetAnhGemini {
    static let dungChung = DichVuQuetAnhGemini()
    private let khoaModel404 = NSLock()
    private static let khoaCache404UD = "dmx.gemini.cache404.v1"
    private static let ttlCache404: TimeInterval = 24 * 3600
    /// Lưu khóa `"key|model"` trả về 404 theo từng key (có lưu bền trong UserDefaults 24h để lần mở app sau không phải thử lại model 404).
    private var cacCapKhongHoTro = Set<String>()
    private var thoiDiem404TheoCap: [String: TimeInterval] = [:]
    /// Phiên mạng riêng tối ưu tốc độ: mở tối đa 12 kết nối song song tới Google, timeout 28s đủ cho ảnh bảng lớn kết hợp hedge 14s.
    private let phienMang: URLSession

    private init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.httpMaximumConnectionsPerHost = 12
        cfg.timeoutIntervalForRequest = 28
        cfg.timeoutIntervalForResource = 65
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.waitsForConnectivity = false
        self.phienMang = URLSession(configuration: cfg)
        napCache404TuUserDefaults()
    }

    private static func taoKhoaCache404(key: String, model: String) -> String {
        let digest = SHA256.hash(data: Data(key.utf8))
        let hexPrefix = digest.prefix(8).map { String(format: "%02x", $0) }.joined()
        return "h:\(hexPrefix)|\(model)"
    }

    private func napCache404TuUserDefaults() {
        guard let raw = UserDefaults.standard.dictionary(forKey: Self.khoaCache404UD) as? [String: TimeInterval] else { return }
        let now = Date().timeIntervalSince1970
        let hopLe = raw.filter { $0.key.hasPrefix("h:") && (now - $0.value < Self.ttlCache404) }
        khoaModel404.lock()
        thoiDiem404TheoCap = hopLe
        cacCapKhongHoTro = Set(hopLe.keys)
        khoaModel404.unlock()
        if hopLe.count != raw.count {
            UserDefaults.standard.set(hopLe, forKey: Self.khoaCache404UD)
        }
    }

    private func ghiNhanCap404(_ khoaCap: String) {
        let now = Date().timeIntervalSince1970
        khoaModel404.lock()
        cacCapKhongHoTro.insert(khoaCap)
        thoiDiem404TheoCap[khoaCap] = now
        let snapshot = thoiDiem404TheoCap.filter { now - $0.value < Self.ttlCache404 }
        thoiDiem404TheoCap = snapshot
        khoaModel404.unlock()
        UserDefaults.standard.set(snapshot, forKey: Self.khoaCache404UD)
    }

    private enum CauHinhThinkingGemini {
        case khongDat
        case level(String)
        case budget(Int)
    }

    /// Bỏ gemini-2.5-flash (đã deprecated từ 01/12/2026); mặc định ưu tiên gemini-3.6-flash / gemini-3.5-flash-lite (thinkingLevel: "minimal"),
    /// đồng thời đưa model người dùng chọn trong Cài đặt lên vị trí đầu tiên nếu khác "auto".
    private func danhSachModelHopLe() -> [(model: String, thinking: CauHinhThinkingGemini)] {
        var ds: [(model: String, thinking: CauHinhThinkingGemini)] = [
            ("gemini-3.6-flash", .level("minimal")),
            ("gemini-3.5-flash-lite", .level("minimal")),
            ("gemini-3.5-flash", .level("minimal")),
            ("gemini-3.7-flash", .level("minimal")),
            ("gemini-3.8-flash", .level("minimal"))
        ]
        let uuTien = CaiDatDMX.chuanHoaModelQuetAnh(KhoDuLieu.dungChung.caiDat.geminiModel)
        if uuTien != CaiDatDMX.geminiModelMacDinh, let idx = ds.firstIndex(where: { $0.model == uuTien }), idx > 0 {
            let item = ds.remove(at: idx)
            ds.insert(item, at: 0)
        }
        return ds
    }

    private struct CauHinhThuGemini {
        let key: String
        let model: String
        let thinking: CauHinhThinkingGemini
    }

    /// Quản lý vòng đời 1 ảnh (hỗ trợ bắn yêu cầu dự phòng song song "hedged request" sau 7.5s nếu node Google bị treo ngầm,
    /// đảm bảo hoàn tất đúng 1 lần duy nhất và hủy ngay các kết nối còn lại khi đã có kết quả chuẩn).
    private final class PhienGoiMotAnh {
        private let khoa = NSLock()
        private var daKetThuc = false
        private var chiSoDangChay = 0
        private var daGuiHedge = false
        private var hedgeDangChay = false
        private var chiSoHedgeDangChay: Int?
        private var loiChuoiChinhChoHedge: Error?
        private var cacTask: [URLSessionDataTask] = []
        private var hedgeWorkItem: DispatchWorkItem?
        private let hoanTatGoc: (Result<KetQuaQuetTatCaAnh, Error>) -> Void

        init(hoanTat: @escaping (Result<KetQuaQuetTatCaAnh, Error>) -> Void) {
            self.hoanTatGoc = hoanTat
        }

        var daXong: Bool {
            khoa.lock()
            let v = daKetThuc
            khoa.unlock()
            return v
        }

        func chiSoHedgeHienTai() -> Int? {
            khoa.lock()
            let v = chiSoHedgeDangChay
            khoa.unlock()
            return v
        }

        func batDauChiSoChinh(_ chiSo: Int) -> Bool {
            khoa.lock()
            guard !daKetThuc else {
                khoa.unlock()
                return false
            }
            chiSoDangChay = chiSo
            hedgeWorkItem?.cancel()
            hedgeWorkItem = nil
            let coTheDatHedge = !daGuiHedge
            khoa.unlock()
            return coTheDatHedge
        }

        func datLichHedge(_ item: DispatchWorkItem) {
            khoa.lock()
            if daKetThuc || daGuiHedge {
                khoa.unlock()
                return
            }
            hedgeWorkItem?.cancel()
            hedgeWorkItem = item
            khoa.unlock()
        }

        func thuKichHoatHedge(choChiSoChinh chiSo: Int, chiSoHedge: Int) -> Bool {
            khoa.lock()
            guard !daKetThuc, !daGuiHedge, chiSoDangChay == chiSo else {
                khoa.unlock()
                return false
            }
            daGuiHedge = true
            hedgeDangChay = true
            chiSoHedgeDangChay = chiSoHedge
            hedgeWorkItem = nil
            khoa.unlock()
            return true
        }

        func themTask(_ task: URLSessionDataTask) -> Bool {
            khoa.lock()
            if daKetThuc {
                khoa.unlock()
                task.cancel()
                return false
            }
            cacTask.append(task)
            khoa.unlock()
            return true
        }

        /// Chuỗi thử chính đã hết ứng viên: nếu hedge dự phòng vẫn đang chạy thì chờ hedge xong trước khi báo lỗi.
        func baoLoiChuoiChinh(_ error: Error) {
            khoa.lock()
            guard !daKetThuc else {
                khoa.unlock()
                return
            }
            if hedgeDangChay {
                loiChuoiChinhChoHedge = error
                khoa.unlock()
                return
            }
            daKetThuc = true
            let tasks = cacTask
            cacTask.removeAll()
            let work = hedgeWorkItem
            hedgeWorkItem = nil
            khoa.unlock()

            work?.cancel()
            for t in tasks {
                t.cancel()
            }
            hoanTatGoc(.failure(error))
        }

        /// Hedge dự phòng kết thúc nhưng không có kết quả hợp lệ: chỉ báo lỗi nếu chuỗi chính cũng đã kết thúc hết ứng viên.
        func ketThucHedgeKhongThanhCong() {
            khoa.lock()
            hedgeDangChay = false
            guard !daKetThuc, let loiCho = loiChuoiChinhChoHedge else {
                khoa.unlock()
                return
            }
            daKetThuc = true
            let tasks = cacTask
            cacTask.removeAll()
            let work = hedgeWorkItem
            hedgeWorkItem = nil
            khoa.unlock()

            work?.cancel()
            for t in tasks {
                t.cancel()
            }
            hoanTatGoc(.failure(loiCho))
        }

        func hoanTatMotLan(_ ketQua: Result<KetQuaQuetTatCaAnh, Error>) {
            khoa.lock()
            guard !daKetThuc else {
                khoa.unlock()
                return
            }
            daKetThuc = true
            hedgeDangChay = false
            let tasks = cacTask
            cacTask.removeAll()
            let work = hedgeWorkItem
            hedgeWorkItem = nil
            khoa.unlock()

            work?.cancel()
            for t in tasks {
                t.cancel()
            }
            hoanTatGoc(ketQua)
        }

        func huyNeuChuaXong() {
            khoa.lock()
            guard !daKetThuc else {
                khoa.unlock()
                return
            }
            daKetThuc = true
            hedgeDangChay = false
            let tasks = cacTask
            cacTask.removeAll()
            let work = hedgeWorkItem
            hedgeWorkItem = nil
            khoa.unlock()

            work?.cancel()
            for t in tasks {
                t.cancel()
            }
        }
    }

    /// Phân làn thông minh theo cả 2 model nhanh nhất (3.5-flash & 3.6-flash) × tối đa 3 project key (= tối đa 6 làn độc lập tránh dồn RPM),
    /// đồng thời bỏ qua các cặp (key, model) đã báo 404 trước đó.
    private func taoDanhSachCapThu(chiSoAnh: Int, danhSachKey: [String], cacModel: [(model: String, thinking: CauHinhThinkingGemini)]) -> [CauHinhThuGemini] {
        guard !danhSachKey.isEmpty else { return [] }
        var keyXoayVong: [String] = []
        for offset in 0..<danhSachKey.count {
            let k = danhSachKey[(chiSoAnh + offset) % danhSachKey.count]
            if !keyXoayVong.contains(k) {
                keyXoayVong.append(k)
            }
        }
        let soKeyHieuLuc = max(1, min(3, keyXoayVong.count))
        var modelSapXep = cacModel
        if modelSapXep.count >= 2 {
            // Đảo xen kẽ 2 model chính ngang tốc độ (3.5-flash / 3.6-flash) sao cho tối đa 6 ảnh đầu đi vào 6 cặp (key, model) hoàn toàn tách biệt.
            let daoModelChinh: Bool = (soKeyHieuLuc == 2)
                ? (((chiSoAnh / 2) + chiSoAnh) % 2 == 1)
                : (chiSoAnh % 2 == 1)
            if daoModelChinh {
                modelSapXep.swapAt(0, 1)
            }
        }

        khoaModel404.lock()
        let ds404 = cacCapKhongHoTro
        khoaModel404.unlock()

        var cacCap: [CauHinhThuGemini] = []
        for model in modelSapXep {
            for key in keyXoayVong.prefix(3) {
                let khoaCap = Self.taoKhoaCache404(key: key, model: model.model)
                if !ds404.contains(khoaCap) {
                    cacCap.append(CauHinhThuGemini(key: key, model: model.model, thinking: model.thinking))
                }
            }
        }
        if cacCap.isEmpty {
            for model in modelSapXep {
                for key in keyXoayVong.prefix(3) {
                    cacCap.append(CauHinhThuGemini(key: key, model: model.model, thinking: model.thinking))
                }
            }
        }
        return cacCap
    }

    func quet(
        danhSachAnh: [UIImage],
        cheDo: LoaiCheDoDoanhThu,
        tienTrinh: @escaping (String) -> Void,
        hoanTat: @escaping (Result<KetQuaQuetTatCaAnh, Error>) -> Void
    ) {
        let cd = KhoDuLieu.dungChung.layCaiDatAnToan()
        let danhSachKey = cd.danhSachGeminiApiKeyHieuLuc

        guard !danhSachKey.isEmpty else {
            hoanTat(.failure(NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Chưa có Gemini API Key."])))
            return
        }
        guard !danhSachAnh.isEmpty else {
            hoanTat(.failure(NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Chưa chọn ảnh để quét."])))
            return
        }

        let cacModel = self.danhSachModelHopLe()
        let tongAnh = danhSachAnh.count
        let soLuongKey = max(1, min(3, danhSachKey.count))
        DispatchQueue.main.async {
            tienTrinh("⚡ Gemini Flash đang quét đồng thời \(tongAnh) ảnh (\(soLuongKey) project · 0/\(tongAnh))...")
        }

        let khoaKetQua = NSLock()
        var ketQuaTungAnh = Array<KetQuaQuetTatCaAnh?>(repeating: nil, count: tongAnh)
        var cacPhienDangChay: [PhienGoiMotAnh] = []
        var loiCuoiCung: Error?
        var soAnhDaXong = 0
        var daGoiHoanTat = false

        func ketThucNeuCan(doTimeout: Bool = false) {
            khoaKetQua.lock()
            if daGoiHoanTat || (!doTimeout && soAnhDaXong < tongAnh) {
                khoaKetQua.unlock()
                return
            }
            daGoiHoanTat = true
            let cacKetQua = ketQuaTungAnh.compactMap { $0 }
            let loi = loiCuoiCung
            let phienCanHuy = doTimeout ? cacPhienDangChay : []
            cacPhienDangChay.removeAll()
            khoaKetQua.unlock()

            for p in phienCanHuy {
                p.huyNeuChuaXong()
            }

            func gopDanhSachKetQua(_ ds: [KetQuaQuetTatCaAnh], cheDoMuc: LoaiCheDoDoanhThu) -> KetQuaQuetTatCaAnh {
                var kqGop = KetQuaQuetTatCaAnh()
                var dtGop = ThongTinDoanhThu()
                let laRT = (cheDoMuc == .realtime)
                for kq in ds {
                    if kqGop.capNhatLuc.isEmpty && !kq.capNhatLuc.isEmpty {
                        kqGop.capNhatLuc = kq.capNhatLuc
                    }
                    if kqGop.thongTinDonVi.isEmpty && !kq.thongTinDonVi.isEmpty {
                        kqGop.thongTinDonVi = kq.thongTinDonVi
                    }
                    if let dt = kq.doanhThu, dt.coDuLieu {
                        dtGop = dtGop.gop(voi: dt, laRealtime: laRT)
                        kqGop.soAnhDoanhThu += max(1, kq.soAnhDoanhThu)
                    }
                    if !kq.danhSachThiDua.isEmpty {
                        kqGop.danhSachThiDua = KhoDuLieu.gopDanhSachThiDua(cu: kqGop.danhSachThiDua, moi: kq.danhSachThiDua)
                        kqGop.soAnhThiDua += max(1, kq.soAnhThiDua)
                    }
                    if !kq.doanhThuNhanVien.isEmpty {
                        kqGop.doanhThuNhanVien.append(contentsOf: kq.doanhThuNhanVien)
                        kqGop.soAnhDoanhThuNV += max(1, kq.soAnhDoanhThuNV)
                    }
                    if !kq.gioCongNhanVien.isEmpty {
                        kqGop.gioCongNhanVien.append(contentsOf: kq.gioCongNhanVien)
                        kqGop.soAnhGioCongNV += max(1, kq.soAnhGioCongNV)
                    }
                    if !kq.thiDuaNhanVien.isEmpty {
                        kqGop.thiDuaNhanVien = self.gopVaLamSachKhoiThiDuaNhanVien(kqGop.thiDuaNhanVien + kq.thiDuaNhanVien)
                        kqGop.soAnhThiDuaNV += max(1, kq.soAnhThiDuaNV)
                    }
                    if !kq.sucKhoeNhanVien.isEmpty {
                        for (ma, sk) in kq.sucKhoeNhanVien {
                            if let cu = kqGop.sucKhoeNhanVien[ma] {
                                kqGop.sucKhoeNhanVien[ma] = cu.gop(voi: sk)
                            } else {
                                kqGop.sucKhoeNhanVien[ma] = sk
                            }
                        }
                        kqGop.soAnhSucKhoeNV += max(1, kq.soAnhSucKhoeNV)
                    }
                }
                if dtGop.coDuLieu {
                    kqGop.doanhThu = dtGop
                }
                kqGop.cheDoAnhNhanDien = cheDoMuc
                return kqGop
            }

            let dsLuyKe = cacKetQua.filter { ($0.cheDoAnhNhanDien ?? cheDo) == .luyKe }
            let dsRealtime = cacKetQua.filter { ($0.cheDoAnhNhanDien ?? cheDo) == .realtime }
            let kqLK = gopDanhSachKetQua(dsLuyKe, cheDoMuc: .luyKe)
            let kqRT = gopDanhSachKetQua(dsRealtime, cheDoMuc: .realtime)

            var kqTong: KetQuaQuetTatCaAnh
            if cheDo == .realtime {
                kqTong = kqRT.coDuLieu ? kqRT : kqLK
            } else {
                kqTong = kqLK.coDuLieu ? kqLK : kqRT
            }
            if kqLK.coDuLieu { kqTong.ketQuaPhanLoaiTheoCheDo[.luyKe] = kqLK }
            if kqRT.coDuLieu { kqTong.ketQuaPhanLoaiTheoCheDo[.realtime] = kqRT }

            DispatchQueue.main.async {
                if kqTong.coDuLieu {
                    hoanTat(.success(kqTong))
                } else {
                    hoanTat(.failure(loi ?? NSError(
                        domain: "GeminiVision",
                        code: 422,
                        userInfo: [NSLocalizedDescriptionKey: "Gemini Flash không tìm thấy bảng số liệu hợp lệ trong ảnh."]
                    )))
                }
            }
        }

        // Watchdog chống treo tuyệt đối sau 70 giây
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 70) {
            ketThucNeuCan(doTimeout: true)
        }

        // Tiền xử lý + gửi song song từng ảnh ngay lập tức (không chờ nén hết cả lô ảnh mới bắt đầu gọi mạng)
        for (idx, anh) in danhSachAnh.enumerated() {
            let cacCapAnh = self.taoDanhSachCapThu(chiSoAnh: idx, danhSachKey: danhSachKey, cacModel: cacModel)
            let doTreNhe: TimeInterval = (soLuongKey == 1) ? (Double(idx) * 0.08) : 0.0
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + doTreNhe) {
                guard let imageData = self.duLieuAnhGon(anh) else {
                    khoaKetQua.lock()
                    soAnhDaXong += 1
                    if loiCuoiCung == nil {
                        loiCuoiCung = NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Không thể đọc dữ liệu từ ảnh đã chọn."])
                    }
                    khoaKetQua.unlock()
                    ketThucNeuCan(doTimeout: false)
                    return
                }
                // Chỉ bỏ qua phân tích lưới ma trận 13 cột với ảnh dọc điện thoại rõ rệt (tỉ lệ rộng/cao < 0.85) để không bao giờ bỏ sót bảng ma trận vuông/ngang
                let luoiO: ThongTinLuoiMaTranAnh? = (anh.size.width >= anh.size.height * 0.85) ? self.phanTichLuoiOAnhMaTran(anh) : nil
                let luoiMaTran13: ThongTinLuoiMaTranAnh? = (luoiO?.soCotDuLieu == 13) ? luoiO : nil
                let promptMaTran: String? = (luoiMaTran13 != nil) ? self.taoPromptThiDuaNhanVien(luoiO: luoiMaTran13) : nil

                let phien = self.goiGeminiChoMotAnh(
                    cacCap: cacCapAnh,
                    cheDo: cheDo,
                    imageData: imageData,
                    promptTuChon: promptMaTran,
                    luoiOTuChon: luoiMaTran13
                ) { kqAnh in
                    khoaKetQua.lock()
                    soAnhDaXong += 1
                    let xongHienTai = soAnhDaXong
                    switch kqAnh {
                    case .success(let kq):
                        ketQuaTungAnh[idx] = kq
                    case .failure(let err):
                        loiCuoiCung = err
                    }
                    khoaKetQua.unlock()

                    DispatchQueue.main.async {
                        tienTrinh("⚡ Gemini Flash đã đọc xong \(xongHienTai)/\(tongAnh) ảnh (\(cheDo.tieuDe))...")
                    }
                    ketThucNeuCan(doTimeout: false)
                }
                khoaKetQua.lock()
                if daGoiHoanTat {
                    khoaKetQua.unlock()
                    phien.huyNeuChuaXong()
                } else {
                    cacPhienDangChay.append(phien)
                    khoaKetQua.unlock()
                }
            }
        }
    }

    /// Thu gọn ảnh giữ nguyên độ sắc nét chuẩn (1800px / JPEG 0.82; bảng ngang 4 dải 2200px / 0.85; ảnh cuộn siêu dài giữ ngang >= 720px),
    /// sau đó xóa sạch watermark chữ chìm rồi mới nén JPEG gửi Gemini.
    private func duLieuAnhGon(_ anh: UIImage) -> Data? {
        return autoreleasepool {
            let tyLeAnh = max(1.0, anh.scale)
            let w = anh.size.width * tyLeAnh
            let h = anh.size.height * tyLeAnh
            guard w > 10, h > 10 else {
                return DichVuDocAnh.xoaWatermarkChuChim(anh).jpegData(compressionQuality: 0.84)
            }

            // Nếu là ảnh Bảng ngang siêu rộng của Siêu thị (width > height * 11.5): cắt thành 4 dải ngang có chồng lấp 3% và xếp dọc trên 1 khung ảnh rộng 2200px
            if w > h * 11.5, let cg = anh.cgImage {
                let cw = CGFloat(cg.width)
                let ch = CGFloat(cg.height)
                let cacDai: [(CGFloat, CGFloat)] = [
                    (0.00, 0.27),
                    (0.24, 0.52),
                    (0.49, 0.77),
                    (0.74, 1.00)
                ]
                let rongDich: CGFloat = min(2200, max(1600, cw * 0.28))
                let demDoc: CGFloat = 20
                var cacAnhDai: [(img: CGImage, caoVe: CGFloat)] = []
                for (x0, x1) in cacDai {
                    let rect = CGRect(
                        x: (cw * x0).rounded(),
                        y: 0,
                        width: max(1, (cw * (x1 - x0)).rounded()),
                        height: ch
                    )
                    if let sub = cg.cropping(to: rect) {
                        let tyLe = rongDich / CGFloat(sub.width)
                        let caoVe = max(80, (CGFloat(sub.height) * tyLe).rounded())
                        cacAnhDai.append((sub, caoVe))
                    }
                }
                if !cacAnhDai.isEmpty {
                    let tongCao = cacAnhDai.reduce(CGFloat(0)) { $0 + $1.caoVe } + CGFloat(cacAnhDai.count + 1) * demDoc
                    let dinhDang = UIGraphicsImageRendererFormat.default()
                    dinhDang.scale = 1.0
                    dinhDang.opaque = true
                    let boVe = UIGraphicsImageRenderer(size: CGSize(width: rongDich, height: tongCao), format: dinhDang)
                    let anhGhep = boVe.image { ctx in
                        UIColor.white.setFill()
                        ctx.fill(CGRect(x: 0, y: 0, width: rongDich, height: tongCao))
                        var yHienTai = demDoc
                        for item in cacAnhDai {
                            UIImage(cgImage: item.img, scale: 1.0, orientation: anh.imageOrientation)
                                .draw(in: CGRect(x: 0, y: yHienTai, width: rongDich, height: item.caoVe))
                            yHienTai += item.caoVe + demDoc
                        }
                    }
                    let anhSach = DichVuDocAnh.xoaWatermarkChuChim(anhGhep)
                    return anhSach.jpegData(compressionQuality: 0.85)
                }
            }

            // Giữ nguyên độ phân giải gốc (không thu nhỏ ảnh, JPEG 0.95) để kết quả OCR sắc nét nhất
            let anhSach = DichVuDocAnh.xoaWatermarkChuChim(anh)
            return anhSach.jpegData(compressionQuality: 0.95)
        }
    }

    private func taoBodyData(base64Anh: String, noiDungPrompt: String, thinking: CauHinhThinkingGemini) -> Data? {
        let parts: [[String: Any]] = [
            ["text": noiDungPrompt],
            ["inline_data": ["mime_type": "image/jpeg", "data": base64Anh]]
        ]
        var genConfig: [String: Any] = [
            "temperature": 0.0,
            "maxOutputTokens": 32768,
            "responseMimeType": "application/json"
        ]
        switch thinking {
        case .khongDat:
            break
        case .level(let muc):
            genConfig["thinkingConfig"] = ["thinkingLevel": muc]
        case .budget(let nganSach):
            genConfig["thinkingConfig"] = ["thinkingBudget": nganSach]
        }
        let body: [String: Any] = [
            "contents": [["parts": parts]],
            "generationConfig": genConfig
        ]
        return try? JSONSerialization.data(withJSONObject: body)
    }

    @discardableResult
    private func goiGeminiChoMotAnh(
        cacCap: [CauHinhThuGemini],
        cheDo: LoaiCheDoDoanhThu,
        imageData: Data,
        promptTuChon: String? = nil,
        luoiOTuChon: ThongTinLuoiMaTranAnh? = nil,
        hoanTat: @escaping (Result<KetQuaQuetTatCaAnh, Error>) -> Void
    ) -> PhienGoiMotAnh {
        let phien = PhienGoiMotAnh(hoanTat: hoanTat)
        let base64Anh = imageData.base64EncodedString()
        let noiDungPrompt = promptTuChon ?? prompt(cheDo: cheDo)
        chayMotLanThu(
            cacCap: cacCap,
            chiSo: 0,
            cheDo: cheDo,
            base64Anh: base64Anh,
            noiDungPrompt: noiDungPrompt,
            luoiOTuChon: luoiOTuChon,
            phien: phien
        )
        return phien
    }

    private func chayMotLanThu(
        cacCap: [CauHinhThuGemini],
        chiSo: Int,
        cheDo: LoaiCheDoDoanhThu,
        base64Anh: String,
        noiDungPrompt: String,
        luoiOTuChon: ThongTinLuoiMaTranAnh?,
        phien: PhienGoiMotAnh
    ) {
        guard !phien.daXong else { return }
        guard chiSo < cacCap.count else {
            phien.baoLoiChuoiChinh(NSError(
                domain: "GeminiVision",
                code: 503,
                userInfo: [NSLocalizedDescriptionKey: "Không kết nối được Gemini Flash. Hãy kiểm tra mạng hoặc API Key trong Cài đặt."]
            ))
            return
        }

        let coTheDatHedge = phien.batDauChiSoChinh(chiSo)
        let cap = cacCap[chiSo]
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(cap.model):generateContent"),
              let bodyData = taoBodyData(base64Anh: base64Anh, noiDungPrompt: noiDungPrompt, thinking: cap.thinking) else {
            chayMotLanThu(cacCap: cacCap, chiSo: chiSo + 1, cheDo: cheDo, base64Anh: base64Anh, noiDungPrompt: noiDungPrompt, luoiOTuChon: luoiOTuChon, phien: phien)
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 28)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(cap.key, forHTTPHeaderField: "x-goog-api-key")
        req.httpBody = bodyData

        // Chống treo đuôi (tail latency): chỉ bắn thêm 1 yêu cầu dự phòng sau 14s khi có API key khác để tránh tự làm nghẽn mạng / dính 429.
        if coTheDatHedge, chiSo + 1 < cacCap.count {
            let chiSoHedge = cacCap[(chiSo + 1)...].firstIndex(where: { $0.model != cap.model && $0.key != cap.key })
            if let chiSoHedge {
                let workHedge = DispatchWorkItem { [weak self] in
                    guard let self, phien.thuKichHoatHedge(choChiSoChinh: chiSo, chiSoHedge: chiSoHedge) else { return }
                    self.chayHedgeDuPhong(
                        cap: cacCap[chiSoHedge],
                        cheDo: cheDo,
                        base64Anh: base64Anh,
                        noiDungPrompt: noiDungPrompt,
                        luoiOTuChon: luoiOTuChon,
                        phien: phien
                    )
                }
                phien.datLichHedge(workHedge)
                DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 14.0, execute: workHedge)
            }
        }

        let task = phienMang.dataTask(with: req) { [weak self] data, response, error in
            guard let self, !phien.daXong else { return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 404 {
                self.ghiNhanCap404(Self.taoKhoaCache404(key: cap.key, model: cap.model))
            }

            func timChiSoKeTiep(nhayModelKhac: Bool) -> Int {
                var idx: Int
                if nhayModelKhac {
                    idx = (chiSo + 1 < cacCap.count)
                        ? (cacCap[(chiSo + 1)...].firstIndex(where: { $0.model != cap.model }) ?? cacCap.count)
                        : cacCap.count
                } else {
                    idx = chiSo + 1
                }
                if let hIdx = phien.chiSoHedgeHienTai(), idx < cacCap.count {
                    if nhayModelKhac && cacCap[idx].model == cacCap[hIdx].model {
                        idx = (idx + 1 < cacCap.count)
                            ? (cacCap[(idx + 1)...].firstIndex(where: { $0.model != cacCap[hIdx].model }) ?? cacCap.count)
                            : cacCap.count
                    } else if idx == hIdx {
                        idx += 1
                    }
                }
                return idx
            }

            if error != nil || status != 200 {
                if chiSo + 1 < cacCap.count {
                    // 503/500/502/504 hoặc rớt/treo kết nối (status == 0) -> nhảy thẳng sang model khác.
                    // 429 là hết hạn mức RPM theo từng key -> xoay sang key tiếp theo.
                    let delay: TimeInterval = (status == 429) ? 0.20 : 0.05
                    let nhayModel = (status == 0 || status == 503 || status == 500 || status == 502 || status == 504)
                    let chiSoTiep = timChiSoKeTiep(nhayModelKhac: nhayModel)
                    guard chiSoTiep < cacCap.count else {
                        let loi = data.map { self.thongDiepLoi(tu: $0, status: status) } ?? (error?.localizedDescription ?? "Gemini Flash không phản hồi.")
                        phien.baoLoiChuoiChinh(NSError(domain: "GeminiVision", code: status, userInfo: [NSLocalizedDescriptionKey: loi]))
                        return
                    }
                    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) {
                        self.chayMotLanThu(cacCap: cacCap, chiSo: chiSoTiep, cheDo: cheDo, base64Anh: base64Anh, noiDungPrompt: noiDungPrompt, luoiOTuChon: luoiOTuChon, phien: phien)
                    }
                    return
                }
                let loi = data.map { self.thongDiepLoi(tu: $0, status: status) } ?? (error?.localizedDescription ?? "Gemini Flash không phản hồi.")
                phien.baoLoiChuoiChinh(NSError(domain: "GeminiVision", code: status, userInfo: [NSLocalizedDescriptionKey: loi]))
                return
            }

            guard let data, let json = self.layJSONKetQua(tu: data) else {
                let chiSoTiep = timChiSoKeTiep(nhayModelKhac: false)
                if chiSoTiep < cacCap.count {
                    self.chayMotLanThu(cacCap: cacCap, chiSo: chiSoTiep, cheDo: cheDo, base64Anh: base64Anh, noiDungPrompt: noiDungPrompt, luoiOTuChon: luoiOTuChon, phien: phien)
                    return
                }
                phien.baoLoiChuoiChinh(NSError(
                    domain: "GeminiVision",
                    code: 422,
                    userInfo: [NSLocalizedDescriptionKey: "Gemini Flash đã phản hồi nhưng nội dung không đúng định dạng JSON số liệu."]
                ))
                return
            }

            let ketQua = self.chuyen(json: json, cheDo: cheDo, luoiO: luoiOTuChon)
            guard ketQua.coDuLieu else {
                let chiSoTiep = timChiSoKeTiep(nhayModelKhac: false)
                if chiSoTiep < cacCap.count {
                    self.chayMotLanThu(cacCap: cacCap, chiSo: chiSoTiep, cheDo: cheDo, base64Anh: base64Anh, noiDungPrompt: noiDungPrompt, luoiOTuChon: luoiOTuChon, phien: phien)
                    return
                }
                phien.baoLoiChuoiChinh(NSError(
                    domain: "GeminiVision",
                    code: 422,
                    userInfo: [NSLocalizedDescriptionKey: "Gemini Flash không tìm thấy bảng số liệu phù hợp trong ảnh."]
                ))
                return
            }
            phien.hoanTatMotLan(.success(ketQua))
        }
        if phien.themTask(task) {
            task.resume()
        }
    }

    /// Yêu cầu dự phòng chạy song song (chỉ kích hoạt khi yêu cầu chính quá 7.5s chưa trả kết quả).
    /// Nếu thành công trước thì lập tức trả kết quả và hủy yêu cầu chính bị treo; nếu lỗi thì im lặng để chuỗi chính xử lý tiếp.
    private func chayHedgeDuPhong(
        cap: CauHinhThuGemini,
        cheDo: LoaiCheDoDoanhThu,
        base64Anh: String,
        noiDungPrompt: String,
        luoiOTuChon: ThongTinLuoiMaTranAnh?,
        phien: PhienGoiMotAnh
    ) {
        guard !phien.daXong else {
            phien.ketThucHedgeKhongThanhCong()
            return
        }
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(cap.model):generateContent"),
              let bodyData = taoBodyData(base64Anh: base64Anh, noiDungPrompt: noiDungPrompt, thinking: cap.thinking) else {
            phien.ketThucHedgeKhongThanhCong()
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 28)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(cap.key, forHTTPHeaderField: "x-goog-api-key")
        req.httpBody = bodyData

        let task = phienMang.dataTask(with: req) { [weak self] data, response, error in
            guard let self, !phien.daXong else {
                phien.ketThucHedgeKhongThanhCong()
                return
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 404 {
                self.ghiNhanCap404(Self.taoKhoaCache404(key: cap.key, model: cap.model))
            }
            guard error == nil, status == 200,
                  let data,
                  let json = self.layJSONKetQua(tu: data) else {
                phien.ketThucHedgeKhongThanhCong()
                return
            }
            let ketQua = self.chuyen(json: json, cheDo: cheDo, luoiO: luoiOTuChon)
            guard ketQua.coDuLieu else {
                phien.ketThucHedgeKhongThanhCong()
                return
            }
            phien.hoanTatMotLan(.success(ketQua))
        }
        if phien.themTask(task) {
            task.resume()
        } else {
            phien.ketThucHedgeKhongThanhCong()
        }
    }

    private func layJSONKetQua(tu data: Data) -> [String: Any]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else { return nil }

        // Bỏ qua các part suy nghĩ nội bộ (thought == true) của Gemini.
        let nonThoughtParts = parts.filter { ($0["thought"] as? Bool) != true }
        let useParts = nonThoughtParts.isEmpty ? parts : nonThoughtParts

        let text = useParts.compactMap { $0["text"] as? String }
            .joined(separator: "\n")
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Nếu phản hồi là mảng JSON gốc [...] thì bọc vào ["danhSach": arr]
        if let dauVuong = text.firstIndex(of: "["),
           (text.firstIndex(of: "{") == nil || dauVuong < text.firstIndex(of: "{")!),
           let cuoiVuong = text.lastIndex(of: "]"), dauVuong <= cuoiVuong {
            let subArr = String(text[dauVuong...cuoiVuong])
            if let arrData = subArr.data(using: .utf8),
               let arrObj = try? JSONSerialization.jsonObject(with: arrData) as? [[String: Any]] {
                return ["danhSach": arrObj]
            }
        }

        if let dau = text.firstIndex(of: "{"), let cuoi = text.lastIndex(of: "}"), dau <= cuoi {
            let sub = String(text[dau...cuoi])
            if let subData = sub.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: subData) as? [String: Any] {
                return obj
            }
        }

        // Khôi phục JSON nếu chẳng may bị cắt ở cuối
        if let dau = text.firstIndex(of: "{") {
            let tuDau = String(text[dau...])
            if let daSua = suaJSONBiCat(tuDau),
               let suaData = daSua.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: suaData) as? [String: Any] {
                return obj
            }
        }
        return nil
    }

    private func suaJSONBiCat(_ raw: String) -> String? {
        guard let viTriCuoiHopLe = raw.range(of: "}", options: .backwards)?.upperBound else { return nil }
        var s = String(raw[..<viTriCuoiHopLe])
        var ngoacVuong = 0
        var ngoacNhon = 0
        var trongChuoi = false
        var escape = false
        for ch in s {
            if escape { escape = false; continue }
            if ch == "\\" { escape = true; continue }
            if ch == "\"" { trongChuoi.toggle(); continue }
            if !trongChuoi {
                if ch == "[" { ngoacVuong += 1 }
                else if ch == "]" { ngoacVuong = max(0, ngoacVuong - 1) }
                else if ch == "{" { ngoacNhon += 1 }
                else if ch == "}" { ngoacNhon = max(0, ngoacNhon - 1) }
            }
        }
        if ngoacVuong > 0 { s += String(repeating: "]", count: ngoacVuong) }
        if ngoacNhon > 0 { s += String(repeating: "}", count: ngoacNhon) }
        return s
    }

    private func thongDiepLoi(tu data: Data, status: Int) -> String {
        let chiTiet: String? = {
            if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let error = root["error"] as? [String: Any],
               let message = error["message"] as? String, !message.isEmpty {
                return message
            }
            return nil
        }()
        switch status {
        case 429:
            return "Gemini đang quá tải hoặc hết hạn mức (HTTP 429). Vui lòng đợi vài giây hoặc kiểm tra API Key trong Cài đặt."
        case 401, 403:
            return "Gemini API Key không hợp lệ hoặc bị từ chối quyền truy cập (HTTP \(status)). Vui lòng kiểm tra lại API Key trong Cài đặt."
        case 500, 502, 503, 504:
            return "Máy chủ Gemini đang tạm thời gián đoạn (HTTP \(status)). Vui lòng bấm quét lại sau vài giây."
        case 0:
            return "Không kết nối được máy chủ Gemini. Vui lòng kiểm tra kết nối mạng rồi thử lại."
        default:
            if let chiTiet {
                return "Gemini lỗi (HTTP \(status)): \(chiTiet)"
            }
            return "Gemini Flash trả về lỗi HTTP \(status)."
        }
    }

    private func prompt(cheDo: LoaiCheDoDoanhThu) -> String {
        """
        Bạn là hệ thống OCR chuyên dụng đọc bảng số liệu Điện Máy Xanh (ĐMX). Hãy đọc ảnh được gửi, bỏ qua hoàn toàn chữ chìm watermark nghiêng (ví dụ: "54453", "Dũng Nguyễn Thanh"), giữ nguyên dấu âm, số thập phân và phần trăm. Chế độ gợi ý (nếu ảnh không ghi rõ): \(cheDo.tieuDe).
        Trả về ĐÚNG MỘT đối tượng JSON nén 1 dòng (minified, không xuống dòng, không thụt lề, không khoảng trắng thừa, không giải thích).
        BẮT BUỘC PHÂN LOẠI CHẾ ĐỘ (LŨY KẾ vs REALTIME) VÀ LOẠI ẢNH TRƯỚC KHI ĐỌC:
        - Bước 1: Đặt trường "cheDoAnh" bằng đúng 1 trong 2 giá trị DỰA TRÊN CHỮ THỰC TẾ TRONG ẢNH:
          + "realtime": Khi ảnh có BẤT KỲ dấu hiệu nào sau đây: tiêu đề chứa "Realtime" (vd: "BC Thi đua · Tháng 12/2026 · Realtime", "Doanh thu hợp nhất · Nhân viên · Realtime", "số trong ngày"), tab "Realtime" sáng xanh, thanh tiến độ ghi "THỜI GIAN LÀM VIỆC: 08:00 - 22:00", thẻ KPI ghi "DT dự kiến ngày" / "% HT target ngày" / "Target ngày ..." / "TLPVTC hôm nay" / "SSG hôm nay", hoặc bảng thi đua có cột "TARGET NGÀY" và "% HT NGÀY".
          + "luy_ke": Khi ảnh có tiêu đề chứa "Lũy kế" / "lũy kế tới hết ngày", tab "Lũy kế" sáng xanh, thanh "Quỹ thời gian: XX/31 ngày", thẻ KPI ghi "DT dự kiến" / "% HT target DT" / "TLPVTC lũy kế" / "SSG lũy kế", bảng thi đua có cột "TARGET" và "% DỰ KIẾN HOÀN THÀNH", hoặc là ảnh "Ma trận theo Nhân viên" / Giờ công NV / Sức khỏe NV.
        - Bước 2: Đặt trường "loaiAnh" bằng đúng 1 trong 7 giá trị: "doanh_thu" (màn hình Doanh thu hợp nhất / lưới thẻ KPI), "thi_dua" (bảng/lưới thẻ các môn thi đua siêu thị), "doanh_thu_nv" (bảng Doanh thu Nhân viên), "thi_dua_nv" (ma trận/bảng Thi đua Nhân viên), "suc_khoe_nv" (phiếu Sức khỏe cá nhân 1 NV), "gio_cong_nv" (bảng Giờ công NV 3 cột), hoặc "hon_hop" (chỉ khi 1 ảnh chứa từ 2 loại bảng khác nhau).
        - Bước 3: CHỈ xuất đúng đối tượng/mảng thuộc "loaiAnh" đó (tuyệt đối không suy diễn hay điền sang mục khác), nhưng BÊN TRONG mỗi dòng dữ liệu PHẢI giữ đầy đủ mọi cột và con số (kể cả số 0 như 0.00 và số âm):
        {"cheDoAnh":"luy_ke","loaiAnh":"","capNhatLuc":"","thongTinDonVi":"","doanhThu":{"doanhThuThuc":0,"targetThuc":0,"duKienThuc":0,"phanTramHTThuc":0,"doanhThuQuyDoi":0,"targetQuyDoi":0,"duKienQuyDoi":0,"phanTramHTQuyDoi":0,"phanTramTraGop":0,"luotKhach":0,"soBill":0,"phanTramPVTC":0,"tangGiamCungKy":0,"coTangGiam":false,"tb3Thang":0,"soNgayDaQua":0,"tongSoNgay":0,"phanTramTienDoThang":0},"nganhHang":[{"ten":"","loai":"DT hoặc SL","thucHien":0,"target":0,"phanTramHT":0,"duKien":0,"phanTramDuKien":0}],"nhanVien":[{"maNV":"","hoTen":"","soLuong":0,"doanhThuQD":0,"dtKhoanVay":0,"phanTramTiTrong":0,"gioCongTaiST":0,"gioCongHoTro":0}],"gioCongNhanVien":[{"maNV":"","hoTen":"","gioCongTaiST":0,"gioCongHoTro":0}],"maTranThiDuaNV":{"cot":[""],"tong":[0],"hang":[["maNV","hoTen",[0]]]},"thiDuaNhanVien":[{"tenNganhHang":"","danhSach":[{"maNV":"","hoTen":"","thucHien":0,"target":0}]}]}

        Quy tắc bắt buộc khi đọc Màn hình Doanh thu hợp nhất / Lưới thẻ KPI (đối tượng "doanhThu" — hỗ trợ cả Lũy kế và Realtime):
        0. Nếu ảnh là màn hình "Doanh thu hợp nhất" dạng lưới thẻ KPI (có các ô: DT quy đổi, DT dự kiến / DT dự kiến ngày, % HT target DT / % HT target ngày, TT vs TB 3 tháng, TLPVTC lũy kế / hôm nay, Tỷ trọng trả chậm, Quỹ thời gian / Thời gian làm việc...):
           - LƯU Ý SỐ HÀNG NGHÌN: trên màn hình này dấu phẩy "," là phân cách hàng nghìn (ví dụ "8,163" = 8163, "16,106" = 16106, "11,481" = 11481, "1,354" = 1354, "12,497" = 12497, "1,356" = 1356, "7,784" = 7784). Hãy xuất số thuần dạng JSON number KHÔNG có dấu phẩy hàng nghìn!
           - "DT quy đổi" -> "doanhThuQuyDoi" (nếu tab đang chọn "DT thực" thì đưa vào "doanhThuThuc").
           - "DT dự kiến" hoặc "DT dự kiến ngày" -> "duKienQuyDoi" (hoặc "duKienThuc" nếu là DT thực).
           - "% HT target DT" hoặc "% HT target ngày": con số % lớn (vd 140.3% hoặc 8.8%) -> "phanTramHTQuyDoi"; dòng phụ "Dự kiến · target 11,481" hoặc "Target ngày 320" -> "targetQuyDoi": 11481 hoặc 320.
           - "TT vs TB 3 tháng": con số % có dấu +/- (ví dụ +4.9% -> 4.9, -94.5% -> -94.5) -> "tangGiamCungKy" và đặt "coTangGiam": true; dòng phụ "TB3T cùng cửa sổ: 7,784" hoặc "519" -> "tb3Thang".
           - "TLPVTC lũy kế" hoặc "TLPVTC hôm nay": con số % lớn (vd 10.8% hoặc 13.5%) -> "phanTramPVTC"; dòng phụ "1,354 bill / 12,497 khách" hoặc "183 bill / 1,356 khách" -> "soBill", "luotKhach".
           - "Tỷ trọng trả chậm": nếu có số % -> "phanTramTraGop" (nếu là "—" thì 0).
           - Lũy kế "Quỹ thời gian: 15/31 ngày" và "48%" -> "soNgayDaQua": 15, "tongSoNgay": 31, "phanTramTienDoThang": 48; Realtime "THỜI GIAN LÀM VIỆC: 08:00 - 22:00" và "17%" -> "phanTramTienDoThang": 17.
           - "Cập nhật lúc: ..." ở góc trên -> "capNhatLuc".

        Quy tắc bắt buộc khi đọc Bảng Thi Đua (mảng "nganhHang"):
        1. Hỗ trợ đầy đủ 3 định dạng ảnh Thi Đua Lũy kế (Bảng ngang, Bảng dọc, Lưới thẻ) và Bảng Realtime:
           - ĐỊNH DẠNG A — BẢNG NGANG LŨY KẾ (Dữ liệu theo Siêu thị · các chương trình xếp ngang):
             + Hai cột đầu bên trái là [ĐƠN VỊ | SỐ CT ĐẠT], tiếp theo là toàn bộ các cột chương trình ngang (nếu ảnh rộng được cắt thành nhiều dải xếp dọc thì đọc lần lượt hết các cột từ dải trên xuống dải dưới, bỏ qua cột bị lặp ở mép nối).
             + Hàng tiêu đề trên của mỗi chương trình có dạng "<Tên môn> (DT)" hoặc "<Tên môn> (SL)" -> tách "DT"/"SL" vào "loai", tên môn vào "ten".
             + Hàng tiêu đề con bên dưới chia làm 2 cột: [THỰC HIỆN | TARGET]. Đọc con số ở dòng siêu thị (hoặc dòng TỔNG) đưa vào "thucHien" và "target", tính "phanTramHT" = (thucHien / target) * 100.
           - ĐỊNH DẠNG B — BẢNG DỌC LŨY KẾ (5 CỘT CÓ THANH TIẾN ĐỘ hoặc 6 CỘT):
             + Gồm [CHƯƠNG TRÌNH | THỰC HIỆN | TARGET | % DỰ KIẾN HOÀN THÀNH | HẠNG VÙNG].
             + Cột 1 (CHƯƠNG TRÌNH): Tách huy hiệu "DT"/"SL" vào "loai", giữ NGUYÊN VĂN tên chương trình sạch (bỏ dấu "+", ngôi sao ⭐) vào "ten".
             + Cột 2 (THỰC HIỆN): Đưa vào "thucHien".
             + Cột 3 (TARGET): Đưa vào "target" (lưu ý dấu phẩy hàng nghìn như 1,089.00 = 1089.00, 2,769.61 = 2769.61).
             + Cột 4 (% DỰ KIẾN HOÀN THÀNH): Con số % nhỏ nằm bên trái phía trên thanh tiến độ là "phanTramHT" (ví dụ 7.9%, 31.2%); con số % lớn in đậm màu đỏ/cam/xanh nằm bên phải thanh tiến độ là "phanTramDuKien" (ví dụ 22.6%, 88.7%, 300%).
             + Cột cuối (HẠNG VÙNG): Bỏ qua.
           - ĐỊNH DẠNG C — LƯỚI THẺ LŨY KẾ (Lưới nhiều cột thẻ):
             + Đọc lần lượt tất cả các thẻ có trên ảnh từ trái sang phải, từ trên xuống dưới.
             + Trong mỗi thẻ: góc trên trái là tên môn (ví dụ "T12 - ..."), góc trên phải là huy hiệu "DT" hoặc "SL", con số % lớn ở giữa bên trái là "phanTramDuKien" (DỰ KIẾN HOÀN THÀNH), và 4 ô số ở nửa dưới thẻ gồm: "THỰC HIỆN" -> "thucHien", "TARGET" -> "target", "% HT THÁNG" -> "phanTramHT", "DT DỰ KIẾN" / "SL DỰ KIẾN" -> "duKien".
           - ĐỊNH DẠNG D — BẢNG THI ĐUA THEO NGÀY / REALTIME (5 CỘT): [CHƯƠNG TRÌNH | THỰC HIỆN | TARGET NGÀY | % HT NGÀY | HẠNG VÙNG] -> đọc chính xác cột THỰC HIỆN vào "thucHien", TARGET NGÀY vào "target", con số phần trăm bên phải thanh tiến độ ở cột % HT NGÀY vào "phanTramHT", đặt "phanTramDuKien": 0 và "duKien": 0. ĐẶC BIỆT CHÚ Ý GIỮ NGUYÊN DẤU ÂM (-) của các số âm ở cả cột THỰC HIỆN và % HT NGÀY (ví dụ: thucHien: -0.94, target: 5.93, phanTramHT: -15.8).
        2. Đọc ĐẦY ĐỦ TẤT CẢ các dòng môn thi đua từ trên xuống dưới và GIỮ NGUYÊN VĂN TÊN CHƯƠNG TRÌNH IN TRÊN ẢNH (ví dụ: "T12 - Điện thoại Vivo & Realme", "T12 - CE Samsung", "T12 - Bảo hiểm NCC", "T12 - Sim + VAS", "T12 - Máy giặt, Máy sấy, Máy rửa chén"...). Tuyệt đối KHÔNG tự đổi tên, KHÔNG cắt bớt thương hiệu, KHÔNG gộp hay tách môn; giữ nguyên số âm (như -0.94, -15.8%) và dòng có Thực hiện = 0, Target = 0. Không đưa nhãn DT, SL, CE, ICT, DV hay dấu + vào trong "ten".
        3. Với bảng Doanh thu Nhân viên (hỗ trợ cả bảng 6 cột [NHÂN VIÊN / NGÀNH HÀNG BI / NHÓM HÀNG BI | SỐ LƯỢNG | DOANH THU QĐ | DT QĐ KHOẢN VAY | % TỈ TRỌNG | % HIỆU QUẢ TRẢ GÓP] và bảng 5 cột): đọc ĐẦY ĐỦ TẤT CẢ các dòng nhân viên bắt đầu từ DÒNG NHÂN VIÊN ĐẦU TIÊN ngay sát dưới thanh tiêu đề bảng (tuyệt đối không bỏ sót nhân viên đầu tiên ở đầu bảng như Nguyễn Ngọc Đẩu id: 23986 hay Hồ Ngọc Châu Ánh id: 285681) đến dòng cuối cùng của ảnh; trích đúng "maNV" (bỏ tiền tố id:), "hoTen", "soLuong", "doanhThuQD", "dtKhoanVay", "phanTramTiTrong" vào mảng "nhanVien".
        4. Với bảng Thi đua Nhân viên, hỗ trợ cả 2 mẫu:
           - MẪU 1 — MA TRẬN THEO NHÂN VIÊN ("Ma trận theo Nhân viên · 4/5/6/7/8/13 chương trình", có cột STT, NHÂN VIÊN, hàng TỔNG và nhiều cột chương trình Nhóm DV / Nhóm ICT / Nhóm CE):
             + KIỂU DỌC (mới): BẮT BUỘC xuất vào định dạng gọn "maTranThiDuaNV" (KHÔNG cần lặp vào "thiDuaNhanVien"):
               * "cot": mảng tên tất cả các cột chương trình từ trái sang phải (bỏ sao ⭐ và nhãn "(DT)"/"(SL)" ở cuối tên cột).
               * "tong": mảng số ở hàng TỔNG tương ứng đúng thứ tự từng cột trong "cot" (bỏ dấu phẩy hàng nghìn như 1,385.91 -> 1385.91).
               * "hang": mảng đầy đủ tất cả các hàng nhân viên từ STT 1 đến hết bảng (kể cả hàng 18..24), mỗi hàng dạng ["maNV","hoTen",[v1,v2,...]] với độ dài mảng số BẰNG ĐÚNG số cột trong "cot"; ô là dấu gạch ngang "—" hoặc trống đặt 0, GIỮ NGUYÊN SỐ ÂM (như -5.84, -0.54), tuyệt đối không lệch cột!
             + KIỂU NGANG (cũ): Các hàng là danh sách chương trình thi đua, các cột là từng nhân viên với 2 cột con [THỰC HIỆN | TARGET] -> xuất vào "thiDuaNhanVien".
           - MẪU 2 — BẢNG MỞ RỘNG 1 MÔN THI ĐUA (có các dòng nhân viên kèm "id: <mã NV>" ở cột 1 và cột 2 hiển thị % đóng góp): chỉ trích các hàng có cả tên nhân viên và id vào mảng "thiDuaNhanVien", đặt "laPhanTram": true, "thucHien" là con số phần trăm, kèm "thucHienNganhGoiY" và "targetNganhGoiY".
        5. Nếu ảnh là PHIẾU SỨC KHỎE & THI ĐUA CÁ NHÂN NHÂN VIÊN 27 ĐIỂM (có tên nhân viên, mã NV 6 số, khối DOANH THU 6 mục, khối NĂNG SUẤT 3 mục, khối THI ĐUA gồm lưới thẻ % các môn): hãy trả thêm trường "sucKhoeNhanVien": [{"maNV":"293044","hoTen":"Võ Ngọc Vĩ","doanhThuQD":97.1,"tbDoanhThuQD":228.7,"phanTramTarget":46,"tbPhanTramTarget":108,"mucTieuTargetQD":703.7,"soLuotBill":33,"tbSoLuotBill":35,"phanTramQuyDoi":64,"tbPhanTramQuyDoi":43,"phanTramTraCham":45,"tbPhanTramTraCham":53,"phanTramBanKem":100,"tbPhanTramBanKem":61,"diemThuongERP":1254937,"tbDiemThuongERP":1496937,"diemThuongGioCong":17317,"tbDiemThuongGioCong":20855,"dtqdGioCong":1.34,"tbDtqdGioCong":3.20,"thiDua":[{"ten":"Phụ kiện công nghệ","phanTram":107}]}] (các môn nằm ở phần "Chưa có số liệu" đặt phanTram: 0).
        6. Nếu ảnh là BẢNG GIỜ CÔNG NHÂN VIÊN 3 CỘT [NHÂN VIÊN | GIỜ CÔNG TẠI ST LÀM VIỆC | GIỜ CÔNG HỖ TRỢ ST KHÁC] (cột 1 có Tên nhân viên, dòng "id: <mã NV>" và dòng "ST làm việc: <mã ST>"): hãy đọc đầy đủ tất cả các dòng nhân viên từ đầu bảng đến cuối bảng vào mảng "gioCongNhanVien": [{"maNV":"285688","hoTen":"Lê Tuấn","gioCongTaiST":190.7,"gioCongHoTro":14.0}].
        """
    }

    private func chuyenChuoiThanhSo(_ s: String) -> Double? {
        var chuoi = s
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "﹣", with: "-")
            .replacingOccurrences(of: "－", with: "-")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if chuoi.contains(",") && chuoi.contains(".") {
            if let viTriPhay = chuoi.lastIndex(of: ","), let viTriCham = chuoi.lastIndex(of: "."), viTriPhay > viTriCham {
                chuoi = chuoi.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                chuoi = chuoi.replacingOccurrences(of: ",", with: "")
            }
        } else if chuoi.contains(",") {
            // Nếu khớp định dạng hàng nghìn kiểu Anh (VD: "8,163", "12,497", "1,234,567") thì bỏ dấu phẩy thay vì biến thành dấu thập phân
            if chuoi.range(of: #"^-?\d{1,3}(,\d{3})+$"#, options: .regularExpression) != nil {
                chuoi = chuoi.replacingOccurrences(of: ",", with: "")
            } else {
                chuoi = chuoi.replacingOccurrences(of: ",", with: ".")
            }
        }
        return Double(chuoi)
    }

    private func so(_ obj: [String: Any], _ key: String) -> Double {
        if let n = obj[key] as? NSNumber { return n.doubleValue }
        if let s = obj[key] as? String {
            return chuyenChuoiThanhSo(s) ?? 0
        }
        return 0
    }

    private func docCheDoAnh(tu json: [String: Any], macDinh: LoaiCheDoDoanhThu) -> LoaiCheDoDoanhThu {
        let raw = (json["cheDoAnh"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if raw == "realtime" || raw == "rt" || raw.contains("real") || raw.contains("ngay") || raw.contains("ngày") {
            return .realtime
        }
        if raw == "luy_ke" || raw == "luyke" || raw == "lk" || raw.contains("luy") || raw.contains("lũy") {
            return .luyKe
        }
        return macDinh
    }

    private func chuyenMotBucketTuJsonVPS(_ json: [String: Any], cheDo: LoaiCheDoDoanhThu) -> KetQuaQuetTatCaAnh {
        var kq = chuyen(json: json, cheDo: cheDo, luoiO: nil)
        kq.cheDoAnhNhanDien = cheDo
        if let n = json["soAnhDoanhThu"] as? Int, n > 0 { kq.soAnhDoanhThu = n }
        if let n = json["soAnhThiDua"] as? Int, n > 0 { kq.soAnhThiDua = n }
        if let n = json["soAnhDoanhThuNV"] as? Int, n > 0 { kq.soAnhDoanhThuNV = n }
        if let n = json["soAnhGioCongNV"] as? Int, n > 0 { kq.soAnhGioCongNV = n }
        if let n = json["soAnhThiDuaNV"] as? Int, n > 0 { kq.soAnhThiDuaNV = n }
        if let n = json["soAnhSucKhoeNV"] as? Int, n > 0 { kq.soAnhSucKhoeNV = n }
        return kq
    }

    func chuyenKetQuaTuJsonVPS(_ json: [String: Any], cheDo: LoaiCheDoDoanhThu) -> KetQuaQuetTatCaAnh {
        let jsonLK = json["luyKe"] as? [String: Any]
        let jsonRT = json["realtime"] as? [String: Any]
        if jsonLK != nil || jsonRT != nil {
            let kqLK = jsonLK.map { chuyenMotBucketTuJsonVPS($0, cheDo: .luyKe) }
            let kqRT = jsonRT.map { chuyenMotBucketTuJsonVPS($0, cheDo: .realtime) }
            var kqTong: KetQuaQuetTatCaAnh
            if cheDo == .realtime {
                kqTong = (kqRT?.coDuLieu == true ? kqRT : kqLK) ?? KetQuaQuetTatCaAnh()
            } else {
                kqTong = (kqLK?.coDuLieu == true ? kqLK : kqRT) ?? KetQuaQuetTatCaAnh()
            }
            if let kqLK, kqLK.coDuLieu { kqTong.ketQuaPhanLoaiTheoCheDo[.luyKe] = kqLK }
            if let kqRT, kqRT.coDuLieu { kqTong.ketQuaPhanLoaiTheoCheDo[.realtime] = kqRT }
            return kqTong
        }

        var kq = chuyenMotBucketTuJsonVPS(json, cheDo: cheDo)
        if kq.coDuLieu {
            kq.ketQuaPhanLoaiTheoCheDo[cheDo] = kq
        }
        return kq
    }

    private func chuyen(json: [String: Any], cheDo: LoaiCheDoDoanhThu, luoiO: ThongTinLuoiMaTranAnh? = nil) -> KetQuaQuetTatCaAnh {
        var kq = KetQuaQuetTatCaAnh()
        let cheDoHieuLuc = docCheDoAnh(tu: json, macDinh: cheDo)
        kq.cheDoAnhNhanDien = cheDoHieuLuc
        let loaiAnh = (json["loaiAnh"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let laAnhThuanNhanVien = (loaiAnh == "doanh_thu_nv" || loaiAnh == "thi_dua_nv" || loaiAnh == "gio_cong_nv" || loaiAnh == "suc_khoe_nv")
        let coMaTran = (json["maTranThiDuaNV"] as? [String: Any]) != nil
        let coThiDuaNVJson = !((json["thiDuaNhanVien"] as? [[String: Any]]) ?? []).isEmpty || coMaTran
        kq.capNhatLuc = json["capNhatLuc"] as? String ?? ""
        kq.thongTinDonVi = json["thongTinDonVi"] as? String ?? ""
        if !laAnhThuanNhanVien, let d = json["doanhThu"] as? [String: Any], !d.isEmpty {
            let tangGiam = so(d, "tangGiamCungKy")
            let coTG = (d["coTangGiam"] as? Bool) ?? (abs(tangGiam) > 0.0001)
            let dt = ThongTinDoanhThu(
                doanhThuThuc: so(d, "doanhThuThuc"),
                targetThuc: so(d, "targetThuc"),
                duKienThuc: so(d, "duKienThuc"),
                phanTramHTThuc: so(d, "phanTramHTThuc"),
                doanhThuQuyDoi: so(d, "doanhThuQuyDoi"),
                targetQuyDoi: so(d, "targetQuyDoi"),
                duKienQuyDoi: so(d, "duKienQuyDoi"),
                phanTramHTQuyDoi: so(d, "phanTramHTQuyDoi"),
                phanTramTraGop: so(d, "phanTramTraGop"),
                doanhThuTraGop: so(d, "doanhThuTraGop"),
                luotKhach: so(d, "luotKhach"),
                soBill: so(d, "soBill"),
                phanTramPVTC: so(d, "phanTramPVTC"),
                tangGiamCungKy: tangGiam,
                coTangGiam: coTG,
                tb3Thang: so(d, "tb3Thang"),
                soNgayDaQua: Int(so(d, "soNgayDaQua").rounded()),
                tongSoNgay: Int(so(d, "tongSoNgay").rounded()),
                phanTramTienDoThang: so(d, "phanTramTienDoThang")
            )
            if dt.coDuLieu { kq.doanhThu = dt; kq.soAnhDoanhThu = 1 }
        }
        if !(loaiAnh == "thi_dua_nv" && coThiDuaNVJson), let arr = json["nganhHang"] as? [[String: Any]] {
            let dsQuet = arr.compactMap { item -> DongThiDua? in
                guard let tenTho = item["ten"] as? String else { return nil }
                let tenSach = KhoDuLieu.chuanHoaTenMonThiDuaChuan(tenTho)
                guard !tenSach.isEmpty else { return nil }
                let loaiStr = ((item["loai"] as? String) ?? "DT").uppercased()
                let laTheTinDung = tenSach.uppercased().contains("VPBANK") && tenSach.uppercased().contains("EVO")
                let loai: LoaiChiTieuThiDua = (loaiStr.contains("SL") || laTheTinDung) ? .soLuong : .doanhThu
                var th = so(item, "thucHien")
                let tg = so(item, "target")
                var ht = so(item, "phanTramHT")
                if ht < -0.05 && th > 0 {
                    th = -abs(th)
                } else if th < -0.0001 && ht > 0 {
                    ht = -abs(ht)
                }
                if abs(ht) <= 0.0001 && tg > 0 && abs(th) > 0.0001 {
                    ht = ((th / tg) * 1000.0).rounded() / 10.0
                }
                let db = so(item, "phanTramDuKien")
                var dk = so(item, "duKien")

                let phanTramDuBaoGoc: Double?
                let duKienGoc: Double?
                if cheDoHieuLuc == .realtime || abs(db) <= 0.0001 {
                    phanTramDuBaoGoc = ht
                    duKienGoc = (dk > 0 && cheDoHieuLuc == .luyKe) ? dk : nil
                } else {
                    phanTramDuBaoGoc = db
                    if dk <= 0 && tg > 0 {
                        let uoc = tg * (db / 100.0)
                        dk = (loai == .soLuong) ? uoc.rounded() : ((uoc * 100).rounded() / 100)
                    }
                    duKienGoc = dk > 0 ? dk : nil
                }

                return DongThiDua(
                    tenNganhHangGoc: tenSach,
                    tenNganhHang: KhoDuLieu.apDungLocTuCaiDat(tenSach),
                    loaiChiTieu: loai,
                    thucHien: th,
                    target: tg,
                    phanTramHTGoc: ht,
                    phanTramDuBaoGoc: phanTramDuBaoGoc,
                    duKienGoc: duKienGoc
                )
            }
            kq.danhSachThiDua = KhoDuLieu.gopDanhSachThiDua(cu: [], moi: dsQuet)
            if !kq.danhSachThiDua.isEmpty { kq.soAnhThiDua = 1 }
        }
        if json["gioCongNhanVien"] is [[String: Any]] {
            let dsGC = locGioCongNhanVienTuJSON(json)
            if !dsGC.isEmpty {
                kq.gioCongNhanVien = dsGC
                kq.soAnhGioCongNV = 1
            }
        }
        if json["nhanVien"] is [[String: Any]] {
            let dsDT = locDoanhThuNhanVienTuJSON(json)
            if !dsDT.isEmpty {
                let chiCoGioCong = dsDT.allSatisfy { abs($0.doanhThuQD) < 0.0001 && abs($0.soLuong) < 0.0001 && ($0.gioCong > 0.0001 || $0.gioCongHoTro > 0.0001) }
                if chiCoGioCong {
                    kq.gioCongNhanVien.append(contentsOf: dsDT)
                    kq.soAnhGioCongNV = max(1, kq.soAnhGioCongNV)
                } else {
                    kq.doanhThuNhanVien = dsDT
                    kq.soAnhDoanhThuNV = 1
                    let dsCoGC = dsDT.filter { $0.gioCong > 0.0001 || $0.gioCongHoTro > 0.0001 }
                    if !dsCoGC.isEmpty && kq.gioCongNhanVien.isEmpty {
                        kq.gioCongNhanVien = dsCoGC
                        kq.soAnhGioCongNV = 1
                    }
                }
            }
        }
        // Ưu tiên mở rộng ma trận gọn "maTranThiDuaNV" (giảm ~8x token, chống cắt JSON và chống lệch cột dấu "—")
        var cacKhoiTDNV: [KetQuaThiDuaNhanVienKhoi] = []
        if let maTran = json["maTranThiDuaNV"] as? [String: Any],
           let dsCot = maTran["cot"] as? [String], !dsCot.isEmpty,
           let dsHang = maTran["hang"] as? [[Any]], !dsHang.isEmpty {
            let dsTong = maTran["tong"] as? [Any] ?? []
            let dsQuanLy = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachNhanVien
            let docSoAny: (Any) -> Double = { val in
                if let n = val as? NSNumber { return n.doubleValue }
                if let s = val as? String { return self.chuyenChuoiThanhSo(s) ?? 0 }
                return 0
            }
            for (cIdx, tenCotTho) in dsCot.enumerated() {
                let nganh = KhoDuLieu.chuanHoaTenMonThiDuaChuan(tenCotTho)
                guard !nganh.isEmpty else { continue }
                let thucHienGoiY = cIdx < dsTong.count ? docSoAny(dsTong[cIdx]) : 0
                var dsNV: [DongThiDuaNhanVienQuet] = []
                for row in dsHang {
                    guard row.count >= 3 else { continue }
                    let maTho = (row[0] as? String) ?? ((row[0] as? NSNumber)?.stringValue ?? "")
                    let tenTho = ((row[1] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let vals = row[2] as? [Any] ?? []
                    let nvKhop = KhoDuLieu.khopNhanVienQuetVoiQuanLy(maQuet: maTho, tenQuet: tenTho, dsQuanLy: dsQuanLy)
                    let ma = nvKhop?.maNV ?? KhoDuLieu.chuanHoaMaNV(maTho)
                    let ten = nvKhop?.hoTen ?? tenTho
                    guard !ma.isEmpty || !ten.isEmpty else { continue }
                    let thVal = cIdx < vals.count ? docSoAny(vals[cIdx]) : 0
                    dsNV.append(DongThiDuaNhanVienQuet(
                        maNV: ma,
                        hoTen: ten,
                        thucHien: thVal,
                        target: 0,
                        laPhanTram: false
                    ))
                }
                if !dsNV.isEmpty {
                    cacKhoiTDNV.append(KetQuaThiDuaNhanVienKhoi(
                        tenNganhHang: nganh,
                        danhSach: dsNV,
                        thucHienNganhGoiY: thucHienGoiY,
                        targetNganhGoiY: 0
                    ))
                }
            }
        }
        if cacKhoiTDNV.isEmpty, let arr = json["thiDuaNhanVien"] as? [[String: Any]] {
            cacKhoiTDNV = arr.compactMap { khoi in
                let nganh = KhoDuLieu.chuanHoaTenMonThiDuaChuan((khoi["tenNganhHang"] as? String) ?? "")
                let thucHienGoiY = so(khoi, "thucHienNganhGoiY")
                let targetGoiY = so(khoi, "targetNganhGoiY")
                let dsQuanLy = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachNhanVien
                let ds = (khoi["danhSach"] as? [[String: Any]] ?? []).compactMap { nv -> DongThiDuaNhanVienQuet? in
                    let maTho = (nv["maNV"] as? String) ?? ""
                    let tenTho = ((nv["hoTen"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let nvKhop = KhoDuLieu.khopNhanVienQuetVoiQuanLy(maQuet: maTho, tenQuet: tenTho, dsQuanLy: dsQuanLy)
                    let ma = nvKhop?.maNV ?? KhoDuLieu.chuanHoaMaNV(maTho)
                    let ten = nvKhop?.hoTen ?? tenTho
                    guard !ma.isEmpty || !ten.isEmpty else { return nil }
                    let laPT = (nv["laPhanTram"] as? Bool) ?? ((nv["thucHien"] as? String)?.contains("%") ?? false)
                    var thVal = so(nv, "thucHien")
                    var tgVal = so(nv, "target")
                    if let sTh = nv["thucHien"] as? String, sTh.contains("/") {
                        let parts = sTh.components(separatedBy: "/")
                        if let v1 = chuyenChuoiThanhSo(parts[0]) { thVal = v1 }
                        if tgVal <= 0, parts.count > 1, let v2 = chuyenChuoiThanhSo(parts[1]) { tgVal = v2 }
                    }
                    return DongThiDuaNhanVienQuet(
                        maNV: ma,
                        hoTen: ten,
                        thucHien: thVal,
                        target: tgVal,
                        laPhanTram: laPT
                    )
                }
                return ds.isEmpty ? nil : KetQuaThiDuaNhanVienKhoi(tenNganhHang: nganh, danhSach: ds, thucHienNganhGoiY: thucHienGoiY, targetNganhGoiY: targetGoiY)
            }
        }
        if !cacKhoiTDNV.isEmpty {
            kq.thiDuaNhanVien = gopVaLamSachKhoiThiDuaNhanVien(cacKhoiTDNV)
            kq.soAnhThiDuaNV = kq.thiDuaNhanVien.isEmpty ? 0 : 1
        }
        if let arrSK = json["sucKhoeNhanVien"] as? [[String: Any]] {
            let dsQuanLy = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachNhanVien
            for item in arrSK {
                let maTho = (item["maNV"] as? String) ?? ""
                let tenTho = (item["hoTen"] as? String) ?? ""
                let nvKhop = KhoDuLieu.khopNhanVienQuetVoiQuanLy(maQuet: maTho, tenQuet: tenTho, dsQuanLy: dsQuanLy)
                let ma = nvKhop?.maNV ?? KhoDuLieu.chuanHoaMaNV(maTho)
                let ten = nvKhop?.hoTen ?? (tenTho.isEmpty ? "NV \(ma)" : tenTho)
                guard !ma.isEmpty else { continue }

                var sk = DuLieuSucKhoeBoSungNV()
                let dtQD = so(item, "doanhThuQD")
                let tbDTQD = so(item, "tbDoanhThuQD")
                let ptTG = so(item, "phanTramTarget")
                let tbTG = so(item, "tbPhanTramTarget")
                let mtQD = so(item, "mucTieuTargetQD")
                let bill = so(item, "soLuotBill")
                let tbBill = so(item, "tbSoLuotBill")
                let ptQD = so(item, "phanTramQuyDoi")
                let tbQD = so(item, "tbPhanTramQuyDoi")
                let ptTC = so(item, "phanTramTraCham")
                let tbTC = so(item, "tbPhanTramTraCham")
                let ptBK = so(item, "phanTramBanKem")
                let tbBK = so(item, "tbPhanTramBanKem")
                let erp = so(item, "diemThuongERP")
                let tbErp = so(item, "tbDiemThuongERP")
                let erpGC = so(item, "diemThuongGioCong")
                let tbErpGC = so(item, "tbDiemThuongGioCong")
                let dtGC = so(item, "dtqdGioCong")
                let tbDtGC = so(item, "tbDtqdGioCong")

                if dtQD > 0 { sk.doanhThuQDSucKhoe = dtQD }
                if tbDTQD > 0 { sk.tbDoanhThuQDSieuThi = tbDTQD }
                if ptTG > 0 { sk.phanTramTarget = ptTG }
                if tbTG > 0 { sk.tbPhanTramTarget = tbTG }
                if mtQD > 0 { sk.mucTieuTargetQD = mtQD }
                if bill > 0 { sk.soLuotBillBanHang = bill }
                if tbBill > 0 { sk.tbSoLuotBillBanHang = tbBill }
                if ptQD > 0 { sk.phanTramQuyDoi = ptQD }
                if tbQD > 0 { sk.tbPhanTramQuyDoi = tbQD }
                if ptTC > 0 { sk.phanTramTraCham = ptTC }
                if tbTC > 0 { sk.tbPhanTramTraCham = tbTC }
                if ptBK > 0 { sk.phanTramBanKem = ptBK }
                if tbBK > 0 { sk.tbPhanTramBanKem = tbBK }
                if erp > 0 { sk.diemThuongERP = erp }
                if tbErp > 0 { sk.tbDiemThuongERP = tbErp }
                if erpGC > 0 { sk.diemThuongTrenGioCong = erpGC }
                if tbErpGC > 0 { sk.tbDiemThuongTrenGioCong = tbErpGC }
                if dtGC > 0 { sk.dtqdTrenGioCong = dtGC }
                if tbDtGC > 0 { sk.tbDtqdTrenGioCong = tbDtGC }

                var bangPT: [String: Double] = [:]
                var danhSachMonSK: [(tenMon: String, ptVal: Double)] = []
                if let dsTD = item["thiDua"] as? [[String: Any]] {
                    for td in dsTD {
                        let tenMon = KhoDuLieu.chuanHoaTenMonThiDuaChuan((td["ten"] as? String) ?? "")
                        guard !tenMon.isEmpty else { continue }
                        let ptVal = so(td, "phanTram")
                        let kLM = KhoDuLieu.chuanHoaKhoaLienMachThiDua(tenMon)
                        let kSS = KhoDuLieu.chuanHoaKhoaSoSanh(tenMon)
                        if !kLM.isEmpty { bangPT[kLM] = ptVal }
                        if !kSS.isEmpty { bangPT[kSS] = ptVal }
                        danhSachMonSK.append((tenMon: tenMon, ptVal: ptVal))
                    }
                }
                sk.phanTramThiDuaCaNhan = bangPT
                kq.sucKhoeNhanVien[ma] = sk
                kq.soAnhSucKhoeNV += 1

                kq.doanhThuNhanVien.append(DoanhThuNhanVienItem(
                    maNV: ma,
                    hoTen: ten,
                    soLuong: bill,
                    doanhThuThuc: 0,
                    doanhThuQD: dtQD,
                    target: mtQD,
                    dtQDKhoanVay: 0,
                    dtTraThangQD: ptQD,
                    phanTramHT: ptTG,
                    phanTramQuyDoi: ptQD,
                    phanTramTraGop: ptTC
                ))
                kq.soAnhDoanhThuNV += 1

                for mon in danhSachMonSK {
                    kq.thiDuaNhanVien.append(KetQuaThiDuaNhanVienKhoi(
                        tenNganhHang: mon.tenMon,
                        danhSach: [
                            DongThiDuaNhanVienQuet(
                                maNV: ma,
                                hoTen: ten,
                                thucHien: mon.ptVal,
                                target: 0,
                                laPhanTram: true,
                                laPhanTramTargetCaNhan: true
                            )
                        ]
                    ))
                }
                if !danhSachMonSK.isEmpty {
                    kq.soAnhThiDuaNV += 1
                }
            }
        }
        // Chỉ tách ma trận thi đua nhân viên khi JSON thực sự có cấu trúc ma trận cột
        // hoặc chưa có dữ liệu doanh thu / giờ công nhân viên (tránh nhận nhầm soLuong, doanhThuQD... thành môn thi đua rồi xóa sạch doanhThuNhanVien)
        let coCauTrucMaTran = (json["cotNganhHang"] != nil || json["cot_nganh_hang"] != nil || json["cacCot"] != nil || json["columns"] != nil)
        if kq.thiDuaNhanVien.isEmpty && (coCauTrucMaTran || (kq.doanhThuNhanVien.isEmpty && kq.gioCongNhanVien.isEmpty)) {
            let khoiTuBang = locThiDuaNhanVienTuJSON(json, luoiO: luoiO)
            if !khoiTuBang.isEmpty {
                kq.thiDuaNhanVien = khoiTuBang
                kq.soAnhThiDuaNV = khoiTuBang.count
            }
        }
        if kq.thiDuaNhanVien.isEmpty && kq.doanhThuNhanVien.isEmpty && !coCauTrucMaTran {
            let dsDTTuBang = locDoanhThuNhanVienTuJSON(json)
            if !dsDTTuBang.isEmpty {
                kq.doanhThuNhanVien = dsDTTuBang
                kq.soAnhDoanhThuNV = 1
            }
        }
        // Nếu là ảnh Ma trận Thi đua Nhân viên (không phải phiếu sức khỏe 27 điểm) thì tuyệt đối không sinh doanhThuNhanVien giả
        if !kq.thiDuaNhanVien.isEmpty && kq.sucKhoeNhanVien.isEmpty && coCauTrucMaTran {
            kq.doanhThuNhanVien = []
            kq.soAnhDoanhThuNV = 0
        }
        return kq
    }

    /// Thông tin lưới ô (4..6 cột hoặc 13 cột) × N dòng nhân viên được trích xuất trực tiếp từ pixel ảnh (chỉ ~2ms/ảnh)
    /// giúp xác định chính xác 100% ô nào trên ảnh là dấu gạch ngang "—" (0 pixel đậm) và ô nào thực sự có chữ số (>= 4 pixel đậm).
    struct ThongTinLuoiMaTranAnh {
        let soCotDuLieu: Int
        let soHangNhanVien: Int
        let coSoTheoCot: [[Bool]] // coSoTheoCot[colIdx 0..<soCot][rowIdx 0..<soHang]
        let chiSoBang7GoiY: Int?
    }

    /// Phân tích nhanh lưới ô của ảnh Ma trận Thi đua Nhân viên bằng độ đậm pixel (không cần chạy OCR):
    /// - Hỗ trợ cả mẫu 7 ảnh mới (4, 5 hoặc 6 cột chương trình / ảnh) và mẫu 3 ảnh 13 cột.
    /// - Chữ số thực tế trên bảng có độ xám < 165 (>= 4 pixel < 165).
    /// - Dấu gạch ngang "—" và chữ chìm watermark "54453 Dũng Nguyễn Thanh" có độ xám >= 170 (0 pixel < 165).
    func phanTichLuoiOAnhMaTran(_ anh: UIImage) -> ThongTinLuoiMaTranAnh? {
        return autoreleasepool {
            guard let cgGoc = anh.cgImage else { return nil }
            // Giữ nguyên 100% độ phân giải gốc (không resize) để vạch kẻ bảng mảnh 1px và pixel chữ số chính xác tuyệt đối như bản cũ;
            // chỉ tối ưu bằng mảng [UInt8] (giảm 8x RAM) và thoát vòng lặp sớm khi đủ pixel đậm.
            let w0 = cgGoc.width
            let h0 = cgGoc.height
            guard w0 >= 300, h0 >= 150 else { return nil }

            let colorSpace = CGColorSpaceCreateDeviceRGB()
            var raw = [UInt8](repeating: 255, count: w0 * h0 * 4)
            guard let ctx = CGContext(
                data: &raw,
                width: w0,
                height: h0,
                bitsPerComponent: 8,
                bytesPerRow: w0 * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }

            ctx.draw(cgGoc, in: CGRect(x: 0, y: 0, width: w0, height: h0))
            var gray = [UInt8](repeating: 255, count: w0 * h0)
            for y in 0..<h0 {
                let rOff = y * w0 * 4
                let gOff = y * w0
                for x in 0..<w0 {
                    let p = rOff + x * 4
                    gray[gOff + x] = UInt8((Int(raw[p]) + Int(raw[p + 1]) + Int(raw[p + 2])) / 3)
                }
            }

            let ySample0 = max(0, Int(Double(h0) * 0.16))
            let ySample1 = min(h0 - 1, Int(Double(h0) * 0.94))
            let yStep = max(1, (ySample1 - ySample0) / 120)
            var vRaw: [Int] = []
            var valsV: [UInt8] = []
            valsV.reserveCapacity(128)
            for x in 0..<w0 {
                valsV.removeAll(keepingCapacity: true)
                for y in stride(from: ySample0, through: ySample1, by: yStep) {
                    valsV.append(gray[y * w0 + x])
                }
                valsV.sort()
                let med = valsV[valsV.count / 2]
                if med <= 251 {
                    vRaw.append(x)
                }
            }

            var vCenters: [Int] = []
            var vGroup: [Int] = []
            for x in vRaw {
                if let last = vGroup.last, x - last > 3 {
                    vCenters.append(vGroup.reduce(0, +) / vGroup.count)
                    vGroup = [x]
                } else {
                    vGroup.append(x)
                }
            }
            if !vGroup.isEmpty {
                vCenters.append(vGroup.reduce(0, +) / vGroup.count)
            }

            var colEdges: [Int] = []
            let minColW = max(35, w0 / 25)
            for c in vCenters {
                if let last = colEdges.last {
                    if c - last >= minColW {
                        colEdges.append(c)
                    }
                } else {
                    colEdges.append(c)
                }
            }
            guard colEdges.count >= 4 else { return nil }

            var colBounds: [(x0: Int, x1: Int)] = []
            for i in 0..<(colEdges.count - 1) {
                colBounds.append((colEdges[i], colEdges[i + 1]))
            }
            // Bỏ cột STT hẹp ở đầu nếu theo sau là cột NHÂN VIÊN rộng (> 18% chiều rộng ảnh)
            if colBounds.count >= 5 && colBounds[0].x1 < Int(Double(w0) * 0.08) && (colBounds[1].x1 - colBounds[1].x0) > Int(Double(w0) * 0.18) {
                colBounds.removeFirst()
            } else if colBounds.count == 15 && colBounds[0].x1 < Int(Double(w0) * 0.075) {
                colBounds.removeFirst()
            }
            if let xVachSTT = vCenters.first(where: { $0 >= colBounds[0].x0 + 16 && $0 <= min(colBounds[0].x1 - 50, Int(Double(w0) * 0.068)) }) {
                colBounds[0].x0 = xVachSTT
            }
            if colBounds.count == 13 {
                let dataWidths = colBounds.dropFirst().map { $0.x1 - $0.x0 }.sorted()
                let medW = dataWidths[dataWidths.count / 2]
                varach: for i in 1..<colBounds.count {
                    let wCol = colBounds[i].x1 - colBounds[i].x0
                    if Double(wCol) > Double(medW) * 1.65 {
                        let mid = (colBounds[i].x0 + colBounds[i].x1) / 2
                        let c1 = (colBounds[i].x0, mid)
                        let c2 = (mid, colBounds[i].x1)
                        colBounds.replaceSubrange(i...i, with: [c1, c2])
                        break varach
                    }
                }
            }
            let soCotDuLieu = colBounds.count - 1
            guard (soCotDuLieu >= 3 && soCotDuLieu <= 6) || soCotDuLieu == 13 else { return nil }
            // Kiểm tra cột NHÂN VIÊN (colBounds[0]) đủ rộng (>= 22% chiều rộng ảnh) và các cột dữ liệu có bề rộng đồng đều
            guard (colBounds[0].x1 - colBounds[0].x0) >= Int(Double(w0) * 0.22) else { return nil }

            let xSample0 = max(0, colEdges.first! + 4)
            let xSample1 = min(w0 - 1, colEdges.last! - 4)
            let xStep = max(1, (xSample1 - xSample0) / 240)
            var rowMed = [UInt8](repeating: 255, count: h0)
            var rowP80 = [UInt8](repeating: 255, count: h0)
            var valsH: [UInt8] = []
            valsH.reserveCapacity(248)
            for y in 0..<h0 {
                valsH.removeAll(keepingCapacity: true)
                let gOff = y * w0
                for x in stride(from: xSample0, through: xSample1, by: xStep) {
                    valsH.append(gray[gOff + x])
                }
                valsH.sort()
                rowMed[y] = valsH[valsH.count / 2]
                rowP80[y] = valsH[min(valsH.count - 1, (valsH.count * 80) / 100)]
            }

            var yHeaderTop = max(0, Int(Double(h0) * 0.06))
            for y in max(0, Int(Double(h0) * 0.04))..<min(h0, Int(Double(h0) * 0.22)) {
                if rowMed[y] <= 243 {
                    yHeaderTop = y
                    break
                }
            }

            // Yêu cầu 4 dòng liên tiếp >= 242 để không bị dừng sớm tại đường kẻ ngang mỏng giữa Nhóm CE/DV/ICT và tiêu đề cột
            var yHeaderBot = min(h0 - 20, yHeaderTop + max(20, Int(Double(h0) * 0.06)))
            for y in (yHeaderTop + 15)..<min(h0 - 4, Int(Double(h0) * 0.34)) {
                if rowMed[y] >= 242 && rowMed[y + 1] >= 242 && rowMed[y + 2] >= 242 && rowMed[y + 3] >= 242 {
                    yHeaderBot = y
                    break
                }
            }

            var yDataStart = min(h0 - 10, yHeaderBot + 15)
            for y in (yHeaderBot + 8)..<min(h0 - 2, Int(Double(h0) * 0.40)) {
                if rowP80[y] >= 251 && rowP80[y + 1] >= 251 {
                    yDataStart = y
                    break
                }
            }

            var hRaw: [Int] = []
            for y in yDataStart..<h0 {
                if rowP80[y] <= 250 {
                    hRaw.append(y)
                }
            }
            var hCenters: [Int] = []
            var hGroup: [Int] = []
            for y in hRaw {
                if let last = hGroup.last, y - last > 3 {
                    hCenters.append(hGroup.reduce(0, +) / hGroup.count)
                    hGroup = [y]
                } else {
                    hGroup.append(y)
                }
            }
            if !hGroup.isEmpty {
                hCenters.append(hGroup.reduce(0, +) / hGroup.count)
            }

            let minRowH = max(14, h0 / 45)
            var rowEdges: [Int] = [yDataStart]
            for y in hCenters {
                if y - rowEdges.last! >= minRowH {
                    rowEdges.append(y)
                }
            }
            if h0 - 2 - rowEdges.last! >= minRowH {
                rowEdges.append(h0 - 2)
            }
            var rowBounds: [(y0: Int, y1: Int)] = []
            if rowEdges.count >= 2 {
                for i in 0..<(rowEdges.count - 1) {
                    rowBounds.append((rowEdges[i], rowEdges[i + 1]))
                }
            }
            let nvX0 = max(0, colBounds[0].x0 + 4)
            let nvX1 = min(w0 - 1, colBounds[0].x1 - 4)
            if nvX1 > nvX0 {
                rowBounds = rowBounds.filter { rb in
                    let ry0 = max(0, rb.y0 + 3)
                    let ry1 = min(h0 - 1, rb.y1 - 3)
                    guard ry1 > ry0 else { return false }
                    var dpNV = 0
                    for y in ry0...ry1 {
                        let gOff = y * w0
                        for x in nvX0...nvX1 {
                            if gray[gOff + x] < 178 {
                                dpNV += 1
                                if dpNV >= 20 { return true }
                            }
                        }
                    }
                    return dpNV >= 20
                }
            }
            guard rowBounds.count >= 10 else { return nil }

            var coSoTheoCot: [[Bool]] = []
            var soOActiveTheoCot: [Int] = []
            for colIdx in 1..<colBounds.count {
                let cb = colBounds[colIdx]
                let rx0 = max(0, cb.x0 + 4)
                let rx1 = min(w0 - 1, cb.x1 - 4)
                var cotBool: [Bool] = []
                var demActive = 0
                for rb in rowBounds {
                    let ry0 = max(0, rb.y0 + 3)
                    let ry1 = min(h0 - 1, rb.y1 - 3)
                    var dp = 0
                    if rx1 > rx0 && ry1 > ry0 {
                        quetO: for y in ry0...ry1 {
                            let gOff = y * w0
                            for x in rx0...rx1 {
                                if gray[gOff + x] < 165 {
                                    dp += 1
                                    if dp >= 4 { break quetO }
                                }
                            }
                        }
                    }
                    let coSo = (dp >= 4)
                    if coSo { demActive += 1 }
                    cotBool.append(coSo)
                }
                coSoTheoCot.append(cotBool)
                soOActiveTheoCot.append(demActive)
            }

            let chiSoBang7 = KhoDuLieu.nhanDienChiSoBang7MaTran(
                soCot: coSoTheoCot.count,
                soHangNV: rowBounds.count,
                soOActiveTheoCot: soOActiveTheoCot
            )

            return ThongTinLuoiMaTranAnh(
                soCotDuLieu: coSoTheoCot.count,
                soHangNhanVien: rowBounds.count,
                coSoTheoCot: coSoTheoCot,
                chiSoBang7GoiY: chiSoBang7
            )
        }
    }

    /// Tạo câu lệnh chuyên biệt cho từng ảnh Ma trận Thi đua Nhân viên (hỗ trợ cả mẫu 7 ảnh 4..6 cột lẫn mẫu 3 ảnh 13 cột), đính kèm bản đồ tọa độ ô có số thực tế trên từng cột
    private func taoPromptThiDuaNhanVien(luoiO: ThongTinLuoiMaTranAnh?) -> String {
        let soCot = luoiO?.soCotDuLieu ?? 6
        var goiYLuoi = ""
        if let luoiO, luoiO.soCotDuLieu >= 3 {
            var cacDongGoiY: [String] = []
            for c in 0..<luoiO.soCotDuLieu {
                let hangCoSo = luoiO.coSoTheoCot[c].enumerated().compactMap { $0.element ? "\($0.offset + 1)" : nil }
                if hangCoSo.isEmpty {
                    cacDongGoiY.append("  + Cột \(c + 1): tất cả các hàng nhân viên đều là \"—\" (bắt buộc điền 0 hết).")
                } else {
                    cacDongGoiY.append("  + Cột \(c + 1): chỉ các hàng nhân viên thứ [\(hangCoSo.joined(separator: ", "))] có số (tất cả các hàng còn lại là \"—\" = 0).")
                }
            }
            goiYLuoi = """

            BẢN ĐỒ TỌA ĐỘ Ô CÓ SỐ TRÊN ẢNH NÀY (tính theo đúng số thứ tự STT hàng nhân viên từ 1 đến \(luoiO.soHangNhanVien) từ trên xuống dưới, ngay sau hàng TỔNG):
            \(cacDongGoiY.joined(separator: "\n"))
            BẮT BUỘC tuân thủ đúng bản đồ trên:
            - Xuất ĐẦY ĐỦ ĐÚNG \(luoiO.soHangNhanVien) dòng nhân viên theo thứ tự STT từ 1 đến \(luoiO.soHangNhanVien) (kể cả các nhân viên ở cuối bảng có toàn dấu "—" hoặc 0.00).
            - Tại mỗi Cột k (1..\(luoiO.soCotDuLieu)), những hàng nhân viên nằm trong danh sách có số thì PHẢI đọc đúng con số in trên ảnh (bao gồm cả số âm như -0.54, tuyệt đối giữ nguyên dấu âm và không làm tròn về 0; nếu in 0 hoặc 0.00 thì ghi 0; nếu in số khác 0 thì tuyệt đối không được bỏ sót thành 0), còn những hàng không nằm trong danh sách thì BẮT BUỘC ghi 0!
            """
        }

        return """
        Đây là ảnh bảng "BC Thi đua · Lũy kế · Ma trận theo Nhân viên" (gồm \(soCot) cột chương trình thi đua từ trái sang phải, tính theo Doanh thu DT hoặc Số lượng SL) của từng nhân viên:
        - Hai cột đầu tiên bên trái: Cột "STT" (đánh số thứ tự 1, 2, 3... đến hết bảng) và Cột "NHÂN VIÊN" (hàng đầu tiên dưới tiêu đề là "TỔNG", các hàng tiếp theo từ trên xuống dưới tương ứng STT 1..N là từng nhân viên theo dạng "<Mã NV> - <Họ tên>"; tuyệt đối không đưa số STT vào maNV hay hoTen).
        - Phía trên các cột dữ liệu có thể có hàng tiêu đề nhóm ("Nhóm CE", "Nhóm DV", hoặc "Nhóm ICT"), bên dưới là các cột ngành hàng thi đua từ trái sang phải (Cột 1 đến Cột \(soCot)).
        Hãy lọc chính xác toàn bộ bảng thành một đoạn JSON.

        QUY TẮC BẮT BUỘC ĐỂ ĐỌC ĐÚNG 100% TẤT CẢ CÁC CỘT VÀ TẤT CẢ CÁC DÒNG NHÂN VIÊN:
        1. Bỏ qua hoàn toàn chữ chìm watermark nghiêng màu xám ("54453", "Dũng Nguyễn Thanh") kể cả khi chữ chìm đè lên tiêu đề cột hoặc con số.
        2. ĐỌC NGUYÊN VĂN & ĐÚNG THỨ TỰ CÁC CỘT THỰC TẾ TRÊN ẢNH TỪ TRÁI SANG PHẢI (Cột 1 -> Cột \(soCot)):
           - Bỏ nhãn "Nhóm CE"/"Nhóm DV"/"Nhóm ICT", bỏ ký hiệu ngôi sao "★", bỏ "(DT)", "(SL)".
           - GIỮ NGUYÊN VĂN tên chương trình thực tế in trên tiêu đề cột (ví dụ: "Điện thoại Vivo & Realme", "CE Samsung", "Bảo hiểm NCC", "Sim + VAS", "Máy giặt, Máy sấy, Máy rửa chén"...). Tuyệt đối KHÔNG tự đổi tên, KHÔNG cắt bớt thương hiệu hay gộp tên sang tháng cũ.
        3. PHÂN BIỆT RÕ CÁC CỘT CÓ TÊN GẦN GIỐNG NHAU (ví dụ "CE Samsung" / "Điện tử Samsung" và "Điện tử"):
           - Nếu 2 cột nằm riêng biệt trên ảnh thì PHẢI giữ nguyên đầy đủ con số thực tế ở CẢ 2 CỘT, kể cả khi cùng 1 nhân viên có giá trị giống nhau ở 2 cột!
        4. GIỮ ĐÚNG CỘT DỌC, ĐỌC ĐỦ TẤT CẢ CÁC DÒNG NHÂN VIÊN & KHÔNG NHẢY SỐ GIỮA CÁC CỘT:
           - Phải đọc đầy đủ tất cả các hàng nhân viên từ STT 1 đến hết bảng.
           - Mỗi mảng `soLieu` của từng nhân viên phải có ĐÚNG \(soCot) PHẦN TỬ tương ứng với \(soCot) cột từ trái sang phải (`Cột 1` đến `Cột \(soCot)`).
           - Nếu ô chứa SỐ ÂM (ví dụ: -0.54, -1.20) thì BẮT BUỘC giữ nguyên dấu trừ (-) và giá trị âm, TUYỆT ĐỐI KHÔNG làm tròn hay đổi về 0. Chỉ ô chỉ có duy nhất dấu gạch ngang "—" hoặc "-" đứng một mình (không kèm chữ số), ô trống hoặc 0.00 mới ghi 0 tại đúng vị trí cột đó.\(goiYLuoi)
        5. Trả về DUY NHẤT 1 đối tượng JSON nén 1 dòng (minified, không xuống dòng, không thụt lề, không khoảng trắng thừa) theo đúng cấu trúc:
        {"cotNganhHang":["Tên cột 1","Tên cột 2","..."],"hangTong":[0,0],"nhanVien":[{"stt":1,"maNV":"285688","hoTen":"Lê Tuấn","soLieu":[0,0]}]}
        """
    }

    private var promptThiDuaNhanVien: String {
        taoPromptThiDuaNhanVien(luoiO: nil)
    }

    /// Quét danh sách ảnh Thi đua Nhân viên bằng Gemini Flash (tiền xử lý + gửi song song theo tối đa 6 làn model × key)
    func quetThiDuaNhanVien(
        danhSachAnh: [UIImage],
        cheDo: LoaiCheDoDoanhThu = .luyKe,
        tienTrinh: ((String) -> Void)? = nil,
        hoanTat: @escaping (Result<[KetQuaThiDuaNhanVienKhoi], Error>) -> Void
    ) {
        let cd = KhoDuLieu.dungChung.layCaiDatAnToan()
        let danhSachKey = cd.danhSachGeminiApiKeyHieuLuc

        guard !danhSachKey.isEmpty, !danhSachAnh.isEmpty else {
            hoanTat(.failure(NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Chưa có ảnh hoặc API Key."])))
            return
        }

        let cacModel = self.danhSachModelHopLe()
        let tongAnh = danhSachAnh.count
        let soLuongKey = max(1, min(3, danhSachKey.count))
        let khoa = NSLock()
        var ketQuaTungAnh = Array<[KetQuaThiDuaNhanVienKhoi]>(repeating: [], count: tongAnh)
        var cacPhienDangChay: [PhienGoiMotAnh] = []
        var loiCuoi: Error?
        var soAnhDaXong = 0
        var daHoanTat = false

        DispatchQueue.main.async {
            tienTrinh?("⚡ Gemini Flash đang quét đồng thời \(tongAnh) ảnh Thi đua NV (\(soLuongKey) project · 0/\(tongAnh))...")
        }

        func ketThucTDNVNeuCan(doTimeout: Bool = false) {
            khoa.lock()
            if daHoanTat || (!doTimeout && soAnhDaXong < tongAnh) {
                khoa.unlock()
                return
            }
            daHoanTat = true
            let snapshotKhoi = ketQuaTungAnh.flatMap { $0 }
            let snapshotLoi = loiCuoi
            let phienCanHuy = doTimeout ? cacPhienDangChay : []
            cacPhienDangChay.removeAll()
            khoa.unlock()

            for p in phienCanHuy {
                p.huyNeuChuaXong()
            }

            let tatCaKhoi = self.gopVaLamSachKhoiThiDuaNhanVien(snapshotKhoi)
            DispatchQueue.main.async {
                if !tatCaKhoi.isEmpty {
                    hoanTat(.success(tatCaKhoi))
                } else {
                    hoanTat(.failure(snapshotLoi ?? NSError(domain: "GeminiVision", code: 422, userInfo: [NSLocalizedDescriptionKey: "Chưa lọc được bảng thi đua nhân viên từ JSON."])))
                }
            }
        }

        // Watchdog chống treo tuyệt đối sau 42 giây
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 42) {
            ketThucTDNVNeuCan(doTimeout: true)
        }

        // Tiền xử lý + gửi song song từng ảnh ngay lập tức (không chờ nén/phân tích lưới toàn bộ mới gọi mạng)
        for (idx, anh) in danhSachAnh.enumerated() {
            let cacCapAnh = self.taoDanhSachCapThu(chiSoAnh: idx, danhSachKey: danhSachKey, cacModel: cacModel)
            let doTreNhe: TimeInterval = (soLuongKey == 1) ? (Double(idx) * 0.08) : 0.0
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + doTreNhe) {
                guard let imageData = self.duLieuAnhGon(anh) else {
                    khoa.lock()
                    soAnhDaXong += 1
                    if loiCuoi == nil {
                        loiCuoi = NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Không đọc được dữ liệu ảnh."])
                    }
                    khoa.unlock()
                    ketThucTDNVNeuCan(doTimeout: false)
                    return
                }
                let luoiO = self.phanTichLuoiOAnhMaTran(anh)
                let promptAnh = self.taoPromptThiDuaNhanVien(luoiO: luoiO)
                let phien = self.goiGeminiChoMotAnh(
                    cacCap: cacCapAnh,
                    cheDo: cheDo,
                    imageData: imageData,
                    promptTuChon: promptAnh,
                    luoiOTuChon: luoiO
                ) { kqAnh in
                    khoa.lock()
                    soAnhDaXong += 1
                    let xongHienTai = soAnhDaXong
                    switch kqAnh {
                    case .success(let kq):
                        ketQuaTungAnh[idx] = kq.thiDuaNhanVien
                    case .failure(let err):
                        loiCuoi = err
                    }
                    khoa.unlock()
                    DispatchQueue.main.async {
                        tienTrinh?("⚡ Gemini Flash đã đọc xong \(xongHienTai)/\(tongAnh) ảnh Thi đua NV...")
                    }
                    ketThucTDNVNeuCan(doTimeout: false)
                }
                khoa.lock()
                if daHoanTat {
                    khoa.unlock()
                    phien.huyNeuChuaXong()
                } else {
                    cacPhienDangChay.append(phien)
                    khoa.unlock()
                }
            }
        }
    }

    /// Bộ lọc đa năng chuyển đổi kết quả JSON từ Gemini sang danh sách KetQuaThiDuaNhanVienKhoi của ứng dụng
    /// (tự động khôi phục tên cột bị đè watermark theo tập 13 ngành chuẩn và đối chiếu bản đồ pixel ô có số để không bao giờ mất cột "Điện tử" hoặc nhảy số sang cột "—")
    func locThiDuaNhanVienTuJSON(_ json: [String: Any], luoiO: ThongTinLuoiMaTranAnh? = nil) -> [KetQuaThiDuaNhanVienKhoi] {
        let dsQuanLy = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachNhanVien

        func docGiaTriSo(_ anyVal: Any?) -> Double {
            guard let anyVal else { return 0 }
            if let n = anyVal as? NSNumber { return n.doubleValue }
            if let s = anyVal as? String {
                let trim = s.trimmingCharacters(in: .whitespacesAndNewlines)
                let khongGach = trim.replacingOccurrences(of: "^[\\-–—_\\s]+$", with: "", options: .regularExpression)
                if khongGach.isEmpty { return 0 }
                return chuyenChuoiThanhSo(trim) ?? 0
            }
            if let dict = anyVal as? [String: Any] {
                for k in ["thucHien", "thuc_hien", "doanhThu", "doanh_thu", "soLuong", "so_luong", "giaTri", "gia_tri", "value", "so_lieu", "soLieu"] {
                    if let v = dict[k] {
                        return docGiaTriSo(v)
                    }
                }
            }
            return 0
        }

        func chuanHoaKhoaJSON(_ k: String) -> String {
            k.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
                .replacingOccurrences(of: "đ", with: "d")
                .lowercased()
                .replacingOccurrences(of: "[^a-z0-9]+", with: "_", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        }

        func tachMaVaTenNV(_ chuoi: String, maPhu: String = "") -> (maNV: String, hoTen: String)? {
            let clean = chuoi
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let u = clean.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN")).uppercased()
            if u == "TONG" || u == "TONG CONG" || u == "NHAN VIEN" || u == "TOTAL" || u == "STT" {
                return nil
            }
            var ma = ""
            if let rMaPhu = maPhu.range(of: "\\b\\d{4,7}\\b", options: .regularExpression) {
                ma = String(maPhu[rMaPhu])
            }
            var phanTen = clean
            if let rMaTrongChuoi = clean.range(of: "\\b\\d{4,7}\\b", options: .regularExpression) {
                if ma.isEmpty {
                    ma = String(clean[rMaTrongChuoi])
                }
                phanTen = String(clean[rMaTrongChuoi.upperBound...])
            } else if !ma.isEmpty {
                phanTen = clean.replacingOccurrences(of: ma, with: "")
            }
            let ten = phanTen
                .replacingOccurrences(of: "^(?:\\d{1,2}\\s*[.\\-–—:|]\\s*)+", with: "", options: .regularExpression)
                .replacingOccurrences(of: "^\\d{1,2}\\s+", with: "", options: .regularExpression)
                .replacingOccurrences(of: "^[\\s\\-–—:|_]+|[\\s\\-–—:|_]+$", with: "", options: .regularExpression)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !dsQuanLy.isEmpty,
               let nvKhop = KhoDuLieu.khopNhanVienQuetVoiQuanLy(maQuet: ma, tenQuet: ten.isEmpty ? clean : ten, dsQuanLy: dsQuanLy) {
                return (nvKhop.maNV, nvKhop.hoTen)
            }
            let maChuan = KhoDuLieu.chuanHoaMaNV(ma)
            if !maChuan.isEmpty, let nv24 = KhoDuLieu.danhSach24NVBMaTranChuan.first(where: { $0.maNV == maChuan }) {
                return (nv24.maNV, nv24.hoTen)
            }
            guard !maChuan.isEmpty || !ten.isEmpty else { return nil }
            return (maChuan, ten.isEmpty ? clean : ten)
        }

        // TRƯỜNG HỢP 0 (Chuẩn tối ưu theo chỉ số cột 0..<soCot): {"cotNganhHang": [...], "hangTong": [...], "nhanVien": [{"maNV": "...", "hoTen": "...", "soLieu": [...]}]}
        if let dsCot = (json["cotNganhHang"] as? [String]) ?? (json["cot_nganh_hang"] as? [String]) ?? (json["nganhHang"] as? [String]) ?? (json["columns"] as? [String]),
           !dsCot.isEmpty {
            let cotNganhTho = dsCot.filter {
                let u = chuanHoaKhoaJSON($0)
                return u != "nhan_vien" && u != "ho_ten" && u != "ma_nv"
            }
            let soCot = cotNganhTho.count
            var mangTong = Array<Double>(repeating: 0, count: soCot)
            if let arrTong = (json["hangTong"] as? [Any]) ?? (json["hang_tong"] as? [Any]) ?? (json["tong"] as? [Any]) {
                for i in 0..<min(soCot, arrTong.count) {
                    mangTong[i] = docGiaTriSo(arrTong[i])
                }
            } else if let dictTong = (json["hangTong"] as? [String: Any]) ?? (json["hang_tong"] as? [String: Any]) {
                for (i, tenCot) in cotNganhTho.enumerated() {
                    let v = dictTong["C\(i + 1)"] ?? dictTong["c\(i + 1)"] ?? dictTong[tenCot]
                    mangTong[i] = docGiaTriSo(v)
                }
            }

            // Làm sạch tên từng cột đúng nguyên văn như trên ảnh (không ép về danh sách 39 môn cũ)
            let soOActive = luoiO?.coSoTheoCot.map { $0.filter { $0 }.count } ?? []
            let cotNganhChuan = KhoDuLieu.hoanThien13CotMaTran(
                tenCacCotTho: cotNganhTho,
                hangTong: mangTong,
                tienToThang: "",
                soHangNV: luoiO?.soHangNhanVien ?? 0,
                soOActiveTheoCot: soOActive
            )

            var dsNhanVienDong: [(maNV: String, hoTen: String, soLieu: [Double])] = []
            if let dsNV = (json["nhanVien"] as? [[String: Any]]) ?? (json["nhan_vien"] as? [[String: Any]]) ?? (json["danhSach"] as? [[String: Any]]) ?? (json["data"] as? [[String: Any]]) {
                for item in dsNV {
                    let maTho = (item["maNV"] as? String) ?? (item["ma_nv"] as? String) ?? ((item["maNV"] as? NSNumber)?.stringValue) ?? ""
                    let tenTho = (item["hoTen"] as? String) ?? (item["ho_ten"] as? String) ?? (item["ten"] as? String) ?? (item["nhanVien"] as? String) ?? ""
                    let uCheck = (maTho + " " + tenTho).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN")).uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
                    let laTong = (uCheck == "TONG" || uCheck == "TONG CONG")
                    if laTong {
                        if let mangSo = (item["soLieu"] as? [Any]) ?? (item["so_lieu"] as? [Any]) ?? (item["giaTri"] as? [Any]) ?? (item["values"] as? [Any]) {
                            for i in 0..<min(soCot, mangSo.count) {
                                let v = docGiaTriSo(mangSo[i])
                                if abs(v) > 0.0001 { mangTong[i] = v }
                            }
                        }
                        continue
                    }
                    guard let nvInfo = tachMaVaTenNV(tenTho, maPhu: maTho), !nvInfo.maNV.isEmpty else { continue }
                    var soLieuNV = Array<Double>(repeating: 0, count: soCot)
                    if let mangSo = (item["soLieu"] as? [Any]) ?? (item["so_lieu"] as? [Any]) ?? (item["giaTri"] as? [Any]) ?? (item["values"] as? [Any]) {
                        for i in 0..<min(soCot, mangSo.count) {
                            soLieuNV[i] = docGiaTriSo(mangSo[i])
                        }
                    } else if let dictSo = (item["soLieu"] as? [String: Any]) ?? (item["so_lieu"] as? [String: Any]) ?? (item["nganhHang"] as? [String: Any]) ?? (item["nganh_hang"] as? [String: Any]) {
                        for (i, tenCot) in cotNganhTho.enumerated() {
                            if let v = dictSo["C\(i + 1)"] ?? dictSo["c\(i + 1)"] ?? dictSo[tenCot] ?? dictSo[cotNganhChuan[i]] {
                                soLieuNV[i] = docGiaTriSo(v)
                            }
                        }
                    }
                    dsNhanVienDong.append((maNV: nvInfo.maNV, hoTen: nvInfo.hoTen, soLieu: soLieuNV))
                }
            }

            // Đối chiếu với bản đồ pixel thực tế của ảnh (luoiO) theo đúng thứ tự dòng trên ảnh:
            if let luoiO, luoiO.soCotDuLieu == soCot,
               abs(dsNhanVienDong.count - luoiO.soHangNhanVien) <= 1 {
                let soHangKhop = min(dsNhanVienDong.count, luoiO.soHangNhanVien)
                for c in 0..<soCot {
                    for r in 0..<soHangKhop {
                        if !luoiO.coSoTheoCot[c][r] {
                            dsNhanVienDong[r].soLieu[c] = 0
                        }
                    }
                }
                for c in 0..<soCot where mangTong[c] > 0.01 {
                    var cacHangThieu: [Int] = []
                    var tongDaCo: Double = 0
                    for r in 0..<soHangKhop {
                        if luoiO.coSoTheoCot[c][r] {
                            let v = dsNhanVienDong[r].soLieu[c]
                            if abs(v) <= 0.0001 {
                                cacHangThieu.append(r)
                            } else {
                                tongDaCo += v
                            }
                        }
                    }
                    if cacHangThieu.count == 1 {
                        let rThieu = cacHangThieu[0]
                        let phanConThieu = ((mangTong[c] - tongDaCo) * 100.0).rounded() / 100.0
                        if phanConThieu >= 0.10 {
                            dsNhanVienDong[rThieu].soLieu[c] = phanConThieu
                        }
                    }
                }
            }

            // Hậu kiểm riêng cho cột "Điện tử" và "Điện tử Samsung" / "CE Samsung":
            // Nếu nhân viên có số ở cột Samsung và tổng cột "Điện tử" đang thiếu đúng bằng con số đó do Gemini tưởng nhầm là trùng cột mà gán 0, tự động khôi phục đúng số cho cột "Điện tử"
            let idxSamsung = cotNganhChuan.firstIndex {
                let k = KhoDuLieu.chuanHoaKhoaLienMachThiDua($0)
                return k == "DIENTUSAMSUNG" || k == "CESAMSUNG"
            }
            let idxDienTu = cotNganhChuan.firstIndex { KhoDuLieu.chuanHoaKhoaLienMachThiDua($0) == "DIENTU" }
            if let cSam = idxSamsung, let cDT = idxDienTu, mangTong[cDT] > 0.01 {
                var tongDT = dsNhanVienDong.reduce(0.0) { $0 + $1.soLieu[cDT] }
                if mangTong[cDT] - tongDT >= 0.5 {
                    for r in dsNhanVienDong.indices {
                        let vSam = dsNhanVienDong[r].soLieu[cSam]
                        let vDT = dsNhanVienDong[r].soLieu[cDT]
                        let coSoTrenAnh = (luoiO != nil && cDT < luoiO!.soCotDuLieu && r < luoiO!.soHangNhanVien) ? luoiO!.coSoTheoCot[cDT][r] : true
                        if coSoTrenAnh && abs(vDT) <= 0.0001 && vSam > 0.01 {
                            if abs((tongDT + vSam) - mangTong[cDT]) < abs(tongDT - mangTong[cDT]) + 0.15 {
                                dsNhanVienDong[r].soLieu[cDT] = vSam
                                tongDT += vSam
                            }
                        }
                    }
                }
            }

            var ketQuaCot: [KetQuaThiDuaNhanVienKhoi] = []
            for i in 0..<soCot {
                let tenChuan = cotNganhChuan[i]
                guard !tenChuan.isEmpty,
                      !KhoDuLieu.laTenDongNhanVienBiQuetNham(tenChuan) else { continue }
                let dsQuet = dsNhanVienDong.map { nv in
                    DongThiDuaNhanVienQuet(
                        maNV: nv.maNV,
                        hoTen: nv.hoTen,
                        thucHien: nv.soLieu[i],
                        target: 0,
                        laPhanTram: false,
                        laPhanTramTargetCaNhan: false
                    )
                }
                if !dsQuet.isEmpty {
                    ketQuaCot.append(KetQuaThiDuaNhanVienKhoi(
                        tenNganhHang: tenChuan,
                        danhSach: dsQuet,
                        thucHienNganhGoiY: mangTong[i],
                        targetNganhGoiY: 0
                    ))
                }
            }
            if !ketQuaCot.isEmpty {
                return gopVaLamSachKhoiThiDuaNhanVien(ketQuaCot)
            }
        }

        var bangMon: [String: (tenChuan: String, tong: Double, dsNV: [String: (hoTen: String, thucHien: Double)])] = [:]
        var thuTuMon: [String] = []

        let cacKhoaKhongPhaiMonThiDua: Set<String> = [
            "so_luong", "soluong", "so_luot_bill", "bill",
            "doanh_thu_qd", "doanhthuqd", "doanh_thu_thuc", "doanhthuthuc",
            "dt_khoan_vay", "dtkhoanvay", "dt_qd_khoan_vay", "dtqdkhoanvay", "khoan_vay", "khoanvay", "vay",
            "phan_tram_ti_trong", "phantramtitrong", "ti_trong", "titrong", "ty_trong", "tytrong",
            "phan_tram_tra_gop", "phantramtragop", "hieu_qua_tra_gop", "hieuquatragop", "phan_tram_hieu_qua_tra_gop",
            "gio_cong", "giocong", "gio_cong_tai_st", "giocongtaist", "gio_cong_ho_tro", "gioconghotro",
            "stt", "hang", "rank", "tong", "total",
            "thuc_hien", "thuchien", "target", "phan_tram_ht", "phantramht", "phan_tram_du_kien", "phantramdukien",
            "du_kien", "dukien", "loai", "don_vi", "donvi", "ghi_chu", "ghichu",
            "doanh_thu_quy_doi", "doanhthuquydoi", "target_quy_doi", "targetquydoi", "du_kien_quy_doi", "dukienquydoi",
            "phan_tram_ht_quy_doi", "phantramhtquydoi", "target_thuc", "targetthuc", "du_kien_thuc", "dukienthuc", "phan_tram_ht_thuc", "phantramhtthuc"
        ]

        func ghiNhanSoLieu(tenNganhTho: String, maNV: String, hoTen: String, giaTri: Double, laHangTong: Bool = false) {
            let kThoNorm = chuanHoaKhoaJSON(tenNganhTho)
            guard !kThoNorm.isEmpty, !cacKhoaKhongPhaiMonThiDua.contains(kThoNorm) else { return }
            let tenSach = tenNganhTho.replacingOccurrences(of: "_", with: " ")
            let tenChuan = KhoDuLieu.chuanHoaTenMonThiDuaChuan(tenSach)
            guard !tenChuan.isEmpty,
                  tenChuan != "Ngành hàng",
                  !KhoDuLieu.laTenDongNhanVienBiQuetNham(tenChuan) else { return }
            let kLM = KhoDuLieu.chuanHoaKhoaLienMachThiDua(tenChuan)
            guard !kLM.isEmpty else { return }

            if bangMon[kLM] == nil {
                bangMon[kLM] = (tenChuan: tenChuan, tong: 0, dsNV: [:])
                thuTuMon.append(kLM)
            }
            if laHangTong {
                if abs(giaTri) > 0.0001 {
                    bangMon[kLM]?.tong = giaTri
                }
            } else if !maNV.isEmpty {
                bangMon[kLM]?.dsNV[maNV] = (hoTen: hoTen, thucHien: giaTri)
            }
        }

        let cacKhoaNhanVien: Set<String> = [
            "nhan_vien", "nhanvien", "ten_nhan_vien", "tennhanvien", "ho_ten", "hoten",
            "employee", "name", "ten", "ma_va_ten", "nhan_su", "staff", "ho_va_ten"
        ]
        let cacKhoaMaNV: Set<String> = [
            "ma_nv", "manv", "ma_nhan_vien", "manhanvien", "id", "ma", "employee_id"
        ]
        let cacKhoaNganhLong: Set<String> = [
            "nganh_hang", "nganhhang", "doanh_thu", "doanhthu", "du_lieu", "dulieu",
            "chi_tiet", "chitiet", "cac_nganh_hang", "categories", "data", "mon_thi_dua", "values", "scores", "so_lieu", "solieu"
        ]
        let cacMangBoQua: Set<String> = [
            "nganhHang", "nganh_hang", "gioCongNhanVien", "gio_cong_nhan_vien", "sucKhoeNhanVien", "suc_khoe_nhan_vien", "thiDuaNhanVien", "thi_dua_nhan_vien"
        ]

        // TRƯỜNG HỢP 1: Mảng các dòng nhân viên (từ json["danhSach"], json["nhan_vien"], json["data"], json["rows"], ...)
        if bangMon.isEmpty {
            var mangDong: [[String: Any]] = []
            for (kTop, val) in json {
                if cacMangBoQua.contains(kTop) { continue }
                if let arr = val as? [[String: Any]], !arr.isEmpty {
                    if arr.first?["danhSach"] != nil { continue }
                    mangDong = arr
                    break
                }
            }

            if !mangDong.isEmpty {
                for dong in mangDong {
                    var chuoiTenNV = ""
                    var chuoiMaNV = ""
                    for (k, v) in dong {
                        let kNorm = chuanHoaKhoaJSON(k)
                        if cacKhoaNhanVien.contains(kNorm) || kNorm.contains("nhan_vien") || kNorm.contains("nhanvien") {
                            if let s = v as? String { chuoiTenNV = s }
                        } else if cacKhoaMaNV.contains(kNorm) {
                            if let s = v as? String { chuoiMaNV = s }
                            else if let n = v as? NSNumber { chuoiMaNV = n.stringValue }
                        }
                    }

                    let uTen = chuoiTenNV.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN")).uppercased()
                    let laTong = (uTen == "TONG" || uTen == "TONG CONG" || uTen == "TOTAL")
                    let nvInfo = laTong ? nil : tachMaVaTenNV(chuoiTenNV, maPhu: chuoiMaNV)
                    if !laTong && nvInfo == nil { continue }

                    var daTimThayDictCon = false
                    for (k, v) in dong {
                        let kNorm = chuanHoaKhoaJSON(k)
                        if cacKhoaNganhLong.contains(kNorm), let subDict = v as? [String: Any] {
                            daTimThayDictCon = true
                            for (tenMonKey, valMon) in subDict {
                                let gt = docGiaTriSo(valMon)
                                ghiNhanSoLieu(
                                    tenNganhTho: tenMonKey,
                                    maNV: nvInfo?.maNV ?? "",
                                    hoTen: nvInfo?.hoTen ?? "",
                                    giaTri: gt,
                                    laHangTong: laTong
                                )
                            }
                        } else if cacKhoaNganhLong.contains(kNorm), let subArr = v as? [[String: Any]] {
                            daTimThayDictCon = true
                            for itemMon in subArr {
                                let tenMonKey = (itemMon["ten"] as? String)
                                    ?? (itemMon["nganh_hang"] as? String)
                                    ?? (itemMon["nganhHang"] as? String)
                                    ?? (itemMon["mon"] as? String)
                                    ?? ""
                                let gt = docGiaTriSo(itemMon)
                                ghiNhanSoLieu(
                                    tenNganhTho: tenMonKey,
                                    maNV: nvInfo?.maNV ?? "",
                                    hoTen: nvInfo?.hoTen ?? "",
                                    giaTri: gt,
                                    laHangTong: laTong
                                )
                            }
                        }
                    }

                    if !daTimThayDictCon {
                        for (k, v) in dong {
                            let kNorm = chuanHoaKhoaJSON(k)
                            if cacKhoaNhanVien.contains(kNorm) || cacKhoaMaNV.contains(kNorm) || cacKhoaKhongPhaiMonThiDua.contains(kNorm) || kNorm.contains("nhan_vien") || kNorm.contains("nhanvien") {
                                continue
                            }
                            let gt = docGiaTriSo(v)
                            ghiNhanSoLieu(
                                tenNganhTho: k,
                                maNV: nvInfo?.maNV ?? "",
                                hoTen: nvInfo?.hoTen ?? "",
                                giaTri: gt,
                                laHangTong: laTong
                            )
                        }
                    }
                }
            }
        }

        // TRƯỜNG HỢP 2: JSON dạng Dictionary ánh xạ trực tiếp {"285688 - Lê Tuấn": {"Tivi TCL (DT)": 0, "CE LG (DT)": 83.70, ...}, "TỔNG": {...}}
        if bangMon.isEmpty {
            let dictNguon: [String: Any]
            if let sub = (json["du_lieu"] as? [String: Any]) ?? (json["data"] as? [String: Any]) ?? (json["nhan_vien"] as? [String: Any]) {
                dictNguon = sub
            } else {
                dictNguon = json
            }
            for (kOuter, vOuter) in dictNguon {
                guard let innerDict = vOuter as? [String: Any] else { continue }
                let uOuter = kOuter.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN")).uppercased()
                let laTong = (uOuter == "TONG" || uOuter == "TONG CONG" || uOuter == "TOTAL")
                if let nvInfo = laTong ? nil : tachMaVaTenNV(kOuter) {
                    for (tenMonKey, valMon) in innerDict {
                        let gt = docGiaTriSo(valMon)
                        ghiNhanSoLieu(
                            tenNganhTho: tenMonKey,
                            maNV: nvInfo.maNV,
                            hoTen: nvInfo.hoTen,
                            giaTri: gt,
                            laHangTong: false
                        )
                    }
                } else if laTong {
                    for (tenMonKey, valMon) in innerDict {
                        let gt = docGiaTriSo(valMon)
                        ghiNhanSoLieu(
                            tenNganhTho: tenMonKey,
                            maNV: "",
                            hoTen: "",
                            giaTri: gt,
                            laHangTong: true
                        )
                    }
                }
            }
        }

        var ketQua: [KetQuaThiDuaNhanVienKhoi] = []
        for kLM in thuTuMon {
            guard let info = bangMon[kLM], !info.dsNV.isEmpty else { continue }
            let dsQuet = info.dsNV.map { (ma, v) in
                DongThiDuaNhanVienQuet(
                    maNV: ma,
                    hoTen: v.hoTen,
                    thucHien: v.thucHien,
                    target: 0,
                    laPhanTram: false,
                    laPhanTramTargetCaNhan: false
                )
            }
            ketQua.append(KetQuaThiDuaNhanVienKhoi(
                tenNganhHang: info.tenChuan,
                danhSach: dsQuet,
                thucHienNganhGoiY: info.tong,
                targetNganhGoiY: 0
            ))
        }
        return gopVaLamSachKhoiThiDuaNhanVien(ketQua)
    }

    /// Gộp trùng các ngành hàng thi đua nhân viên theo khóa liền mạch và chỉ khử lỗi nhảy số giữa 2 cột KỀ NHAU khi tổng nhân viên vượt dòng TỔNG
    /// (TUYỆT ĐỐI bảo toàn các cột độc lập có số trùng hợp lệ như "Điện tử" = 5.57 và "Điện tử Samsung" = 5.57 của Lê Tuấn).
    func gopVaLamSachKhoiThiDuaNhanVien(_ danhSach: [KetQuaThiDuaNhanVienKhoi]) -> [KetQuaThiDuaNhanVienKhoi] {
        guard !danhSach.isEmpty else { return [] }
        var mapKhoi: [String: (tenChuan: String, tong: Double, target: Double, mapNV: [String: DongThiDuaNhanVienQuet], thuTuNV: [String])] = [:]
        var thuTuKhoi: [String] = []

        for khoi in danhSach {
            let tenChuan = KhoDuLieu.chuanHoaTenMonThiDuaChuan(khoi.tenNganhHang)
            let kLM = KhoDuLieu.chuanHoaKhoaLienMachThiDua(tenChuan.isEmpty ? khoi.tenNganhHang : tenChuan)
            guard !kLM.isEmpty else { continue }

            if mapKhoi[kLM] == nil {
                mapKhoi[kLM] = (
                    tenChuan: tenChuan.isEmpty ? khoi.tenNganhHang : tenChuan,
                    tong: khoi.thucHienNganhGoiY,
                    target: khoi.targetNganhGoiY,
                    mapNV: [:],
                    thuTuNV: []
                )
                thuTuKhoi.append(kLM)
            } else {
                let tongNVCu = mapKhoi[kLM]?.mapNV.values.reduce(0.0, { $0 + $1.thucHien }) ?? 0
                let tongNVMoi = khoi.danhSach.reduce(0.0, { $0 + $1.thucHien })
                let saiSoCu = mapKhoi[kLM]!.tong > 0.0001 ? abs(tongNVCu - mapKhoi[kLM]!.tong) : Double.greatestFiniteMagnitude
                let saiSoMoi = khoi.thucHienNganhGoiY > 0.0001 ? abs(tongNVMoi - khoi.thucHienNganhGoiY) : Double.greatestFiniteMagnitude
                if saiSoMoi + 0.05 < saiSoCu {
                    mapKhoi[kLM]?.tong = khoi.thucHienNganhGoiY
                    if khoi.targetNganhGoiY > 0.0001 { mapKhoi[kLM]?.target = khoi.targetNganhGoiY }
                    mapKhoi[kLM]?.mapNV.removeAll()
                    mapKhoi[kLM]?.thuTuNV.removeAll()
                } else {
                    if mapKhoi[kLM]!.tong <= 0.0001 && khoi.thucHienNganhGoiY > 0.0001 {
                        mapKhoi[kLM]?.tong = khoi.thucHienNganhGoiY
                    }
                    if mapKhoi[kLM]!.target <= 0.0001 && khoi.targetNganhGoiY > 0.0001 {
                        mapKhoi[kLM]?.target = khoi.targetNganhGoiY
                    }
                }
            }

            for item in khoi.danhSach {
                let ma = KhoDuLieu.chuanHoaMaNV(item.maNV)
                let khoaNV = !ma.isEmpty ? ma : item.hoTen.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !khoaNV.isEmpty else { continue }
                if let daCo = mapKhoi[kLM]?.mapNV[khoaNV] {
                    if abs(item.thucHien) > 0.0001 && abs(daCo.thucHien) <= 0.0001 {
                        mapKhoi[kLM]?.mapNV[khoaNV] = item
                    }
                } else {
                    mapKhoi[kLM]?.thuTuNV.append(khoaNV)
                    mapKhoi[kLM]?.mapNV[khoaNV] = item
                }
            }
        }

        // Hậu kiểm an toàn: CHỈ kiểm tra giữa 2 cột KỀ NHAU TRỰC TIẾP (i - 1 và i + 1) khi cột B có dòng TỔNG > 0
        // và tổng các dòng nhân viên của cột B vượt xa dòng TỔNG của chính cột B (tongNVB > tongGoiYB + max(0.35, tongGoiYB * 0.03)),
        // đồng thời khi trừ đi số bị nhảy thì tổng cột B KHÔNG BAO GIỜ tụt xuống dưới dòng TỔNG (tongNVB - val >= tongGoiYB - 0.25).
        // Nhờ đó không bao giờ xóa nhầm các ô có số thật như Lê Tuấn ở cột "Điện tử" (5.57, tổng cột = 342.47).
        let cacCapChaConKhongLoc: Set<String> = [
            "DIENTU|DIENTUSAMSUNG", "DIENTUSAMSUNG|DIENTU",
            "DIENTU|CESAMSUNG", "CESAMSUNG|DIENTU",
            "DIENTU|CELG", "CELG|DIENTU",
            "DIENTU|TIVITCL", "TIVITCL|DIENTU",
            "MAYGIAT|CELG", "CELG|MAYGIAT",
            "TULANHDONGMAT|CELG", "CELG|TULANHDONGMAT"
        ]

        for i in 0..<thuTuKhoi.count {
            let kB = thuTuKhoi[i]
            guard var infoB = mapKhoi[kB] else { continue }
            let tongGoiYB = infoB.tong
            var tongNVB = infoB.mapNV.values.reduce(0.0) { $0 + $1.thucHien }

            if tongGoiYB > 0.01 && tongNVB > tongGoiYB + max(0.35, tongGoiYB * 0.03) {
                let cacChiSoKe = [i - 1, i + 1].filter { $0 >= 0 && $0 < thuTuKhoi.count }
                for j in cacChiSoKe {
                    let kA = thuTuKhoi[j]
                    if cacCapChaConKhongLoc.contains("\(kB)|\(kA)") { continue }
                    guard let infoA = mapKhoi[kA] else { continue }
                    for (ma, var nvB) in infoB.mapNV where abs(nvB.thucHien) > 0.0001 {
                        guard let nvA = infoA.mapNV[ma],
                              abs(nvA.thucHien) > 0.0001,
                              abs(nvB.thucHien - nvA.thucHien) < 0.005 else { continue }
                        let tongSauKhiBo = tongNVB - nvB.thucHien
                        // Chỉ loại bỏ nếu sau khi bỏ, tổng cột B vẫn >= (tongGoiYB - 0.25) và gần với tongGoiYB hơn rõ rệt
                        if tongSauKhiBo >= tongGoiYB - max(0.25, tongGoiYB * 0.02) &&
                           abs(tongSauKhiBo - tongGoiYB) + 0.10 < abs(tongNVB - tongGoiYB) {
                            tongNVB = tongSauKhiBo
                            nvB.thucHien = 0
                            infoB.mapNV[ma] = nvB
                        }
                    }
                }
                mapKhoi[kB] = infoB
            }
        }

        return thuTuKhoi.compactMap { kLM in
            guard let info = mapKhoi[kLM] else { return nil }
            let ds = info.thuTuNV.compactMap { info.mapNV[$0] }
            guard !ds.isEmpty else { return nil }
            return KetQuaThiDuaNhanVienKhoi(
                tenNganhHang: info.tenChuan,
                danhSach: ds,
                thucHienNganhGoiY: info.tong,
                targetNganhGoiY: info.target
            )
        }
    }

    /// Câu lệnh chuyên biệt đã tối ưu cho Gemini để quét bảng Doanh thu hợp nhất theo Nhân viên (hỗ trợ cả bảng 6 cột và bảng 5 cột)
    private var promptDoanhThuNhanVien: String {
        """
        Đây là ảnh bảng "Doanh thu hợp nhất" theo Nhân viên (gồm 6 cột [NHÂN VIÊN / NGÀNH HÀNG BI / NHÓM HÀNG BI | SỐ LƯỢNG | DOANH THU QĐ | DT QĐ KHOẢN VAY | % TỈ TRỌNG | % HIỆU QUẢ TRẢ GÓP] hoặc 5 cột):
        - Cột 1 (NHÂN VIÊN / NGÀNH HÀNG BI / NHÓM HÀNG BI): Tên nhân viên ở dòng trên (có dấu + ở đầu dòng) và mã nhân viên "id: <mã số>" ở dòng dưới (ví dụ: "+ Nguyễn Ngọc Đầu / id: 23986", "+ Hồ Ngọc Châu Ánh / id: 285681", "+ Lê Tuấn / id: 285688").
        - Cột 2 (SỐ LƯỢNG): Số lượng đơn / lượt bill bán hàng (như 2, 3, 0, 4, 6, 1, 77, 64...).
        - Cột 3 (DOANH THU QĐ): Doanh thu quy đổi (đơn vị triệu đồng, như 117, 31, 13, 12, 6, 2, 0, 439, 433...).
        - Cột 4 (DT QĐ KHOẢN VAY): Doanh thu quy đổi khoản vay (như 0).
        - Cột 5 (% TỈ TRỌNG): Phần trăm tỉ trọng đóng góp có dấu % (như 62.5%, 16.7%, 6.8%, 6.3%, 3.4%, 3.1%, 1.2%, 0.0%).
        - Cột 6 (% HIỆU QUẢ TRẢ GÓP, nếu có): Nếu là dấu gạch ngang "—" hoặc "-" thì bỏ qua hoặc đặt bằng 0.
        QUY TẮC BẮT BUỘC:
        1. ĐẶC BIỆT CHÚ Ý: Phải đọc ĐẦY ĐỦ TẤT CẢ các dòng nhân viên bắt đầu từ DÒNG NHÂN VIÊN ĐẦU TIÊN ngay sát dưới thanh tiêu đề bảng (tuyệt đối không được bỏ sót bạn đầu tiên ở đầu bảng như "Nguyễn Ngọc Đầu / id: 23986" hay "Hồ Ngọc Châu Ánh / id: 285681") cho đến dòng cuối cùng của ảnh.
        2. Bỏ qua hoàn toàn chữ chìm watermark nghiêng ("54453", "Dũng Nguyễn Thanh"). Tuyệt đối không lấy nhầm số giữa các cột.
        Trả về DUY NHẤT 1 đối tượng JSON nén 1 dòng (minified, không xuống dòng, không thụt lề, không khoảng trắng thừa) theo đúng cấu trúc:
        {"nhanVien":[{"maNV":"23986","hoTen":"Nguyễn Ngọc Đẩu","soLuong":2,"doanhThuQD":117,"dtKhoanVay":0,"phanTramTiTrong":62.5}]}
        """
    }

    /// Quét danh sách ảnh Bảng Doanh thu Nhân viên bằng Gemini 3.5/3.6 Flash (tiền xử lý + gửi song song)
    func quetDoanhThuNhanVien(
        danhSachAnh: [UIImage],
        cheDo: LoaiCheDoDoanhThu = .luyKe,
        tienTrinh: ((String) -> Void)? = nil,
        hoanTat: @escaping (Result<[DoanhThuNhanVienItem], Error>) -> Void
    ) {
        let cd = KhoDuLieu.dungChung.layCaiDatAnToan()
        let danhSachKey = cd.danhSachGeminiApiKeyHieuLuc

        guard !danhSachKey.isEmpty, !danhSachAnh.isEmpty else {
            hoanTat(.failure(NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Chưa có ảnh hoặc API Key."])))
            return
        }

        let cacModel = self.danhSachModelHopLe()
        let tongAnh = danhSachAnh.count
        let soLuongKey = max(1, min(3, danhSachKey.count))
        let khoa = NSLock()
        var ketQuaTungAnh = Array<[DoanhThuNhanVienItem]>(repeating: [], count: tongAnh)
        var cacPhienDangChay: [PhienGoiMotAnh] = []
        var loiCuoi: Error?
        var soAnhDaXong = 0
        var daHoanTat = false

        DispatchQueue.main.async {
            tienTrinh?("⚡ Gemini Flash đang quét đồng thời \(tongAnh) ảnh Doanh thu NV (\(soLuongKey) project · 0/\(tongAnh))...")
        }

        func ketThucDTNVNeuCan(doTimeout: Bool = false) {
            khoa.lock()
            if daHoanTat || (!doTimeout && soAnhDaXong < tongAnh) {
                khoa.unlock()
                return
            }
            daHoanTat = true
            let tatCa = ketQuaTungAnh.flatMap { $0 }
            let snapshotLoi = loiCuoi
            let phienCanHuy = doTimeout ? cacPhienDangChay : []
            cacPhienDangChay.removeAll()
            khoa.unlock()

            for p in phienCanHuy {
                p.huyNeuChuaXong()
            }

            DispatchQueue.main.async {
                if !tatCa.isEmpty {
                    hoanTat(.success(tatCa))
                } else {
                    hoanTat(.failure(snapshotLoi ?? NSError(domain: "GeminiVision", code: 422, userInfo: [NSLocalizedDescriptionKey: "Chưa lọc được bảng doanh thu nhân viên từ JSON."])))
                }
            }
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 42) {
            ketThucDTNVNeuCan(doTimeout: true)
        }

        let promptDT = self.promptDoanhThuNhanVien
        for (idx, anh) in danhSachAnh.enumerated() {
            let cacCapAnh = self.taoDanhSachCapThu(chiSoAnh: idx, danhSachKey: danhSachKey, cacModel: cacModel)
            let doTreNhe: TimeInterval = (soLuongKey == 1) ? (Double(idx) * 0.08) : 0.0
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + doTreNhe) {
                guard let imgData = self.duLieuAnhGon(anh) else {
                    khoa.lock()
                    soAnhDaXong += 1
                    if loiCuoi == nil {
                        loiCuoi = NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Không đọc được dữ liệu ảnh."])
                    }
                    khoa.unlock()
                    ketThucDTNVNeuCan(doTimeout: false)
                    return
                }
                let phien = self.goiGeminiChoMotAnh(
                    cacCap: cacCapAnh,
                    cheDo: cheDo,
                    imageData: imgData,
                    promptTuChon: promptDT
                ) { kqAnh in
                    khoa.lock()
                    soAnhDaXong += 1
                    let xongHienTai = soAnhDaXong
                    switch kqAnh {
                    case .success(let kq):
                        ketQuaTungAnh[idx] = kq.doanhThuNhanVien
                    case .failure(let err):
                        loiCuoi = err
                    }
                    khoa.unlock()
                    DispatchQueue.main.async {
                        tienTrinh?("⚡ Gemini Flash đã đọc xong \(xongHienTai)/\(tongAnh) ảnh Doanh thu NV...")
                    }
                    ketThucDTNVNeuCan(doTimeout: false)
                }
                khoa.lock()
                if daHoanTat {
                    khoa.unlock()
                    phien.huyNeuChuaXong()
                } else {
                    cacPhienDangChay.append(phien)
                    khoa.unlock()
                }
            }
        }
    }

    func locDoanhThuNhanVienTuJSON(_ json: [String: Any]) -> [DoanhThuNhanVienItem] {
        if json["cotNganhHang"] != nil || json["cot_nganh_hang"] != nil || json["cacCot"] != nil || json["columns"] != nil {
            return []
        }
        let dsQuanLy = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachNhanVien
        var mangDong: [[String: Any]] = []
        for (k, v) in json {
            if k == "thiDuaNhanVien" || k == "nganhHang" || k == "cotNganhHang" || k == "sucKhoeNhanVien" { continue }
            if let arr = v as? [[String: Any]], !arr.isEmpty {
                if arr.first?["soLieu"] != nil || arr.first?["so_lieu"] != nil { continue }
                mangDong = arr
                break
            }
        }
        guard !mangDong.isEmpty else { return [] }

        func chuanKhoa(_ k: String) -> String {
            k.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
                .replacingOccurrences(of: "đ", with: "d")
                .lowercased()
                .replacingOccurrences(of: "[^a-z0-9]+", with: "_", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        }

        var ketQua: [DoanhThuNhanVienItem] = []
        var coCotDoanhThuHoacGioCong = false
        for item in mangDong {
            var maTho = ""
            var tenTho = ""
            var sl: Double = 0
            var dtQD: Double = 0
            var vay: Double = 0
            var tt: Double = 0
            var ptTraGop: Double = 0
            var gcTaiST: Double = 0
            var gcHoTro: Double = 0

            for (k, v) in item {
                let kn = chuanKhoa(k)
                if kn == "manv" || kn == "ma_nv" || kn == "id" || kn == "ma_nhan_vien" {
                    if let s = v as? String { maTho = s }
                    else if let n = v as? NSNumber { maTho = n.stringValue }
                } else if kn == "hoten" || kn == "ho_ten" || kn == "ten" || kn.hasPrefix("nhan_vien") || kn == "nhanvien" {
                    if let s = v as? String { tenTho = s }
                } else if kn == "soluong" || kn == "so_luong" || kn == "so_luot_bill" || kn == "bill" {
                    sl = so(item, k)
                    coCotDoanhThuHoacGioCong = true
                } else if kn == "doanhthuqd" || kn == "doanh_thu_qd" || kn == "doanhthu" || kn == "doanh_thu" {
                    dtQD = so(item, k)
                    coCotDoanhThuHoacGioCong = true
                } else if kn.contains("khoan_vay") || kn.contains("khoanvay") || kn == "vay" {
                    vay = so(item, k)
                    coCotDoanhThuHoacGioCong = true
                } else if kn.contains("ti_trong") || kn.contains("titrong") || kn.contains("ty_trong") || kn.contains("tytrong") || kn == "phan_tram" {
                    tt = so(item, k)
                    coCotDoanhThuHoacGioCong = true
                } else if kn.contains("tra_gop") || kn.contains("tragop") {
                    ptTraGop = so(item, k)
                    coCotDoanhThuHoacGioCong = true
                } else if kn.contains("ho_tro") || kn.contains("hotro") || kn.contains("st_khac") || kn.contains("stkhac") {
                    gcHoTro = so(item, k)
                    coCotDoanhThuHoacGioCong = true
                } else if kn.contains("gio_cong") || kn.contains("giocong") {
                    gcTaiST = so(item, k)
                    coCotDoanhThuHoacGioCong = true
                }
            }

            var ma = KhoDuLieu.chuanHoaMaNV(maTho)
            var ten = tenTho
                .replacingOccurrences(of: "(?i)\\bid\\s*:\\s*\\d+", with: "", options: .regularExpression)
                .replacingOccurrences(of: "(?i)\\bst\\s*l[àa]m\\s*vi[ệe]c\\s*:?\\s*\\d*", with: "", options: .regularExpression)
                .replacingOccurrences(of: "^[+\\-–—\\s]+", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if ma.isEmpty, let r = tenTho.range(of: "\\b\\d{4,7}\\b", options: .regularExpression) {
                ma = String(tenTho[r])
            }
            let tenU = ten.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN")).uppercased()
            if ma.isEmpty && (tenU.isEmpty || tenU == "N/A" || tenU == "TONG" || tenU == "TONG CONG") {
                continue
            }
            if !dsQuanLy.isEmpty, let khop = KhoDuLieu.khopNhanVienQuetVoiQuanLy(maQuet: ma, tenQuet: ten, dsQuanLy: dsQuanLy) {
                ma = khop.maNV
                ten = khop.hoTen
            }
            guard !ma.isEmpty || !ten.isEmpty else { continue }
            ketQua.append(DoanhThuNhanVienItem(
                maNV: ma,
                hoTen: ten,
                soLuong: sl,
                doanhThuThuc: 0,
                doanhThuQD: dtQD,
                target: 0,
                dtQDKhoanVay: vay,
                dtTraThangQD: 0,
                phanTramHT: 0,
                phanTramQuyDoi: tt,
                phanTramTraGop: ptTraGop,
                gioCong: gcTaiST,
                gioCongHoTro: gcHoTro
            ))
        }
        guard coCotDoanhThuHoacGioCong else { return [] }
        return ketQua
    }

    /// Câu lệnh chuyên biệt để Gemini quét bảng Giờ Công Nhân Viên Lũy Kế (3 cột: NHÂN VIÊN | GIỜ CÔNG TẠI ST LÀM VIỆC | GIỜ CÔNG HỖ TRỢ ST KHÁC)
    private var promptGioCongNhanVien: String {
        """
        Đây là ảnh bảng Giờ Công Nhân Viên Lũy Kế gồm 3 cột:
        - Cột 1 (NHÂN VIÊN): Gồm 3 dòng chữ trong mỗi ô:
          + Dòng 1: Họ và tên nhân viên (in đậm màu xanh dương, ví dụ: "Lê Tuấn", "Huỳnh Thành Đạt", "Nguyễn Hữu Kha", "Đinh Thị Quỳnh Nga", "Võ Ngọc Vĩ"...).
          + Dòng 2: Mã nhân viên có dạng "id: <mã số>" (ví dụ: "id: 285688", "id: 280417", "id: 39665", "id: 116719", "id: 293044"...).
          + Dòng 3: "ST làm việc: 76" (bỏ qua không đưa số 76 vào mã NV hay giờ công).
        - Cột 2 (GIỜ CÔNG TẠI ST LÀM VIỆC): Số giờ công làm việc tại siêu thị (số thập phân 1 chữ số sau dấu chấm như 190.7, 183.3, 172.8, 171.7, 167.8, 167.3, 164.7, 163.5, 161.5, 161.1, 160.1, 155.7, 153.4, 151.8, 151.7, 135.1, 105.4...).
        - Cột 3 (GIỜ CÔNG HỖ TRỢ ST KHÁC): Số giờ công hỗ trợ siêu thị khác (số thập phân 1 chữ số sau dấu chấm như 14.0, 0.0, 1.6, 23.5, 41.4, 20.0, 20.5, 28.0, 42.0, 33.0, 13.9, 46.9...).

        QUY TẮC BẮT BUỘC:
        1. Đọc ĐẦY ĐỦ TẤT CẢ các dòng nhân viên từ dòng đầu tiên ngay dưới tiêu đề đến dòng cuối cùng của ảnh.
        2. Bỏ qua hoàn toàn chữ chìm watermark nghiêng màu xám ("54453", "Dũng Nguyễn Thanh") đè lên các ô số (ví dụ ô 1.6 bị chữ chìm 544 đè lên vẫn phải đọc đúng là 1.6; ô 46.9 bị chữ chìm 5445 đè lên vẫn phải đọc đúng là 46.9; ô 155.7 bị chữ chìm 54453 đè lên vẫn phải đọc đúng là 155.7).
        3. Trả về DUY NHẤT 1 đối tượng JSON nén 1 dòng (minified, không xuống dòng, không thụt lề, không khoảng trắng thừa) theo đúng cấu trúc:
        {"gioCongNhanVien":[{"maNV":"285688","hoTen":"Lê Tuấn","gioCongTaiST":190.7,"gioCongHoTro":14.0}]}
        """
    }

    func locGioCongNhanVienTuJSON(_ json: [String: Any]) -> [DoanhThuNhanVienItem] {
        var mangDong: [[String: Any]] = []
        if let arr = json["gioCongNhanVien"] as? [[String: Any]], !arr.isEmpty {
            mangDong = arr
        } else if let arr = json["nhanVien"] as? [[String: Any]], !arr.isEmpty {
            mangDong = arr
        } else {
            for (k, v) in json {
                if k == "thiDuaNhanVien" || k == "nganhHang" || k == "cotNganhHang" { continue }
                if let arr = v as? [[String: Any]], !arr.isEmpty {
                    mangDong = arr
                    break
                }
            }
        }
        guard !mangDong.isEmpty else { return [] }
        let dsTam = locDoanhThuNhanVienTuJSON(["nhanVien": mangDong])
        return lamSachDanhSachGioCongNhanVien(dsTam)
    }

    func lamSachDanhSachGioCongNhanVien(_ danhSach: [DoanhThuNhanVienItem]) -> [DoanhThuNhanVienItem] {
        guard !danhSach.isEmpty else { return [] }
        let dsQuanLy = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachNhanVien
        var mapNV: [String: DoanhThuNhanVienItem] = [:]
        var thuTu: [String] = []

        for item in danhSach {
            var ma = KhoDuLieu.chuanHoaMaNV(item.maNV)
            var ten = item.hoTen
            if !dsQuanLy.isEmpty, let khop = KhoDuLieu.khopNhanVienQuetVoiQuanLy(maQuet: ma, tenQuet: ten, dsQuanLy: dsQuanLy) {
                ma = khop.maNV
                ten = khop.hoTen
            } else if let chuan = KhoDuLieu.duLieuChuanGioCongNhanVienLuyKe[ma] {
                ten = chuan.hoTen
            }
            guard !ma.isEmpty else { continue }

            var gcTaiST = item.gioCong
            var gcHoTro = item.gioCongHoTro
            // Chỉ loại giá trị bất hợp lệ do watermark (giờ công tháng hợp lệ nằm trong khoảng 0..400, KHÔNG ghi đè bằng số tháng cũ)
            if gcTaiST < 0 || gcTaiST > 400 { gcTaiST = 0 }
            if gcHoTro < 0 || gcHoTro > 300 { gcHoTro = 0 }

            var capNhat = item
            capNhat.maNV = ma
            capNhat.hoTen = ten
            capNhat.gioCong = gcTaiST
            capNhat.gioCongHoTro = gcHoTro
            if mapNV[ma] == nil {
                thuTu.append(ma)
            }
            mapNV[ma] = capNhat
        }
        return thuTu.compactMap { mapNV[$0] }
    }

    /// Quét danh sách ảnh Bảng Giờ Công Nhân Viên (Giờ công tại ST làm việc & Giờ công hỗ trợ ST khác) bằng Gemini Flash (tiền xử lý + gửi song song)
    func quetGioCongNhanVien(
        danhSachAnh: [UIImage],
        cheDo: LoaiCheDoDoanhThu = .luyKe,
        tienTrinh: ((String) -> Void)? = nil,
        hoanTat: @escaping (Result<[DoanhThuNhanVienItem], Error>) -> Void
    ) {
        let cd = KhoDuLieu.dungChung.layCaiDatAnToan()
        let danhSachKey = cd.danhSachGeminiApiKeyHieuLuc

        guard !danhSachKey.isEmpty, !danhSachAnh.isEmpty else {
            hoanTat(.failure(NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Chưa có ảnh hoặc API Key."])))
            return
        }

        let cacModel = self.danhSachModelHopLe()
        let tongAnh = danhSachAnh.count
        let soLuongKey = max(1, min(3, danhSachKey.count))
        let khoa = NSLock()
        var ketQuaTungAnh = Array<[DoanhThuNhanVienItem]>(repeating: [], count: tongAnh)
        var cacPhienDangChay: [PhienGoiMotAnh] = []
        var loiCuoi: Error?
        var soAnhDaXong = 0
        var daHoanTat = false

        DispatchQueue.main.async {
            tienTrinh?("⚡ Gemini Flash đang quét đồng thời \(tongAnh) ảnh Giờ công NV (\(soLuongKey) project · 0/\(tongAnh))...")
        }

        func ketThucGCNVNeuCan(doTimeout: Bool = false) {
            khoa.lock()
            if daHoanTat || (!doTimeout && soAnhDaXong < tongAnh) {
                khoa.unlock()
                return
            }
            daHoanTat = true
            let tatCa = self.lamSachDanhSachGioCongNhanVien(ketQuaTungAnh.flatMap { $0 })
            let snapshotLoi = loiCuoi
            let phienCanHuy = doTimeout ? cacPhienDangChay : []
            cacPhienDangChay.removeAll()
            khoa.unlock()

            for p in phienCanHuy {
                p.huyNeuChuaXong()
            }

            DispatchQueue.main.async {
                if !tatCa.isEmpty {
                    hoanTat(.success(tatCa))
                } else {
                    hoanTat(.failure(snapshotLoi ?? NSError(domain: "GeminiVision", code: 422, userInfo: [NSLocalizedDescriptionKey: "Chưa lọc được bảng giờ công nhân viên từ JSON."])))
                }
            }
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 42) {
            ketThucGCNVNeuCan(doTimeout: true)
        }

        let promptGC = self.promptGioCongNhanVien
        for (idx, anh) in danhSachAnh.enumerated() {
            let cacCapAnh = self.taoDanhSachCapThu(chiSoAnh: idx, danhSachKey: danhSachKey, cacModel: cacModel)
            let doTreNhe: TimeInterval = (soLuongKey == 1) ? (Double(idx) * 0.08) : 0.0
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + doTreNhe) {
                guard let imgData = self.duLieuAnhGon(anh) else {
                    khoa.lock()
                    soAnhDaXong += 1
                    if loiCuoi == nil {
                        loiCuoi = NSError(domain: "GeminiVision", code: 400, userInfo: [NSLocalizedDescriptionKey: "Không đọc được dữ liệu ảnh."])
                    }
                    khoa.unlock()
                    ketThucGCNVNeuCan(doTimeout: false)
                    return
                }
                let phien = self.goiGeminiChoMotAnh(
                    cacCap: cacCapAnh,
                    cheDo: cheDo,
                    imageData: imgData,
                    promptTuChon: promptGC
                ) { kqAnh in
                    khoa.lock()
                    soAnhDaXong += 1
                    let xongHienTai = soAnhDaXong
                    switch kqAnh {
                    case .success(let kq):
                        ketQuaTungAnh[idx] = !kq.gioCongNhanVien.isEmpty ? kq.gioCongNhanVien : kq.doanhThuNhanVien
                    case .failure(let err):
                        loiCuoi = err
                    }
                    khoa.unlock()
                    DispatchQueue.main.async {
                        tienTrinh?("⚡ Gemini Flash đã đọc xong \(xongHienTai)/\(tongAnh) ảnh Giờ công NV...")
                    }
                    ketThucGCNVNeuCan(doTimeout: false)
                }
                khoa.lock()
                if daHoanTat {
                    khoa.unlock()
                    phien.huyNeuChuaXong()
                } else {
                    cacPhienDangChay.append(phien)
                    khoa.unlock()
                }
            }
        }
    }
}
