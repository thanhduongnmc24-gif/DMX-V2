import UIKit
import Photos
import PhotosUI
import WebKit
import SafariServices
import AVFoundation
import AVKit
import UserNotifications

struct MucSanPhamPoster {
    var anhMau: UIImage? = nil
    var tenSanPham: String = ""
    var giaNiemYet: String = ""
    var giaKhuyenMai: String = ""
    var uuDai: String = ""
    var diemNoiBat: String = ""

    var coDuLieu: Bool {
        return anhMau != nil
            || !tenSanPham.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !giaKhuyenMai.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !giaNiemYet.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !uuDai.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !diemNoiBat.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct ThongTinSanPhamTruyenThong {
    var tenSanPham: String
    var giaNiemYet: String
    var giaKhuyenMai: String
    var uuDai: String
    var diemNoiBat: String
    var lienHe: String
    var tyLeAnh: String
    var modelFlow: String
    var phongCachAnh: String
    var moTaPhongCachMacDinh: String = ""
    var moTaBoCucPhongCach: String = ""
    var toneMauChuDe: String = ""
    var danhSachSanPham: [MucSanPhamPoster] = []
}

struct KetQua3BaiDangFacebook {
    var haiHuoc: String = ""
    var chuyenNghiep: String = ""
    var chotSale: String = ""
}

struct PhongCachThietKe: Codable, Equatable {
    var id: String
    var ten: String
    var moTaMacDinh: String
    var moTaBoCucKhiCoChuDe: String
    var laMacDinh: Bool
}

final class KhoPhongCachThietKe {
    static let dungChung = KhoPhongCachThietKe()
    private init() {}

    static let danhSachMacDinh: [PhongCachThietKe] = [
        PhongCachThietKe(
            id: "don_gian",
            ten: "Đơn giản",
            moTaMacDinh: "Phong cách Poster Quảng Cáo Bán Lẻ & Điện Máy gọn gàng, sạch sẽ, hiện đại: nền xanh dương sâu (Deep Royal Blue) chuyển sắc mượt kết hợp điểm nhấn vàng kim nhẹ nhàng và khung thẻ trắng tinh khiết, ánh sáng studio 3D sắc nét, bố cục cân đối thoáng mắt, cực kỳ dễ đọc trên màn hình điện thoại.",
            moTaBoCucKhiCoChuDe: "bố cục Poster Quảng Cáo Bán Lẻ đơn giản, gọn gàng, thoáng mắt, khung thẻ sạch sẽ, ánh sáng studio 3D sắc nét và cực kỳ dễ đọc trên điện thoại",
            laMacDinh: true
        ),
        PhongCachThietKe(
            id: "ruc_ro",
            ten: "Rực rỡ",
            moTaMacDinh: "Phong cách Poster 3D Quảng Cáo Thương Mại Siêu Rực Rỡ chuẩn Điện Máy Xanh / Thế Giới Di Động: nền sân khấu xanh dương hoàng gia (Deep Royal Blue) tỏa tia sáng năng lượng rực rỡ kèm 2 cột ánh sáng viền vàng kim sang trọng hai bên; tiêu đề lớn chữ 3D ánh kim vàng nổi khối kết hợp dải ruy-băng đỏ bóng uốn cong bắt mắt; sản phẩm đặt nổi bật trên bục trưng bày tròn 3D mạ vàng phát sáng có hào quang ánh sáng chân bục; khung giá khuyến mãi dạng thẻ mũi tên/viên thuốc màu đỏ rực viền vàng phát sáng chứa chữ giá to đậm nổi bật (giá gốc in nghiêng gạch ngang gọn gàng phía trên); chân poster bố trí các thẻ ưu đãi bo góc nền tối viền neon vàng phát sáng kèm icon 3D vàng sắc nét; tổng thể rực rỡ, hào nhoáng, tương phản cực cao chuẩn Key Visual bán lẻ Việt Nam.",
            moTaBoCucKhiCoChuDe: "bố cục Poster 3D Quảng Cáo Thương Mại Siêu Rực Rỡ chuẩn bán lẻ Việt Nam: sân khấu tỏa tia sáng năng lượng và cột ánh sáng viền hai bên, tiêu đề chữ 3D ánh kim nổi khối kết hợp dải ruy-băng uốn cong bắt mắt, sản phẩm đặt trên bục tròn 3D phát sáng có hào quang chân bục, khung giá dạng thẻ nổi viền phát sáng và các thẻ ưu đãi bo góc viền neon kèm icon 3D sắc nét ở chân poster",
            laMacDinh: true
        ),
        PhongCachThietKe(
            id: "flash_sale",
            ten: "Flash Sale",
            moTaMacDinh: "Phong cách Đại Tiệc Khuyến Mãi / Flash Sale bùng nổ: nền chuyển sắc đỏ ruby - cam rực rỡ kết hợp tia sáng năng lượng 3D hiện đại, huy hiệu giá sốc tương phản cực mạnh, thu hút thị giác tức thì khi lướt bảng tin Facebook.",
            moTaBoCucKhiCoChuDe: "bố cục Đại Tiệc Khuyến Mãi / Flash Sale năng động, tia sáng năng lượng 3D hiện đại, huy hiệu giá sốc tương phản cực mạnh, thu hút thị giác tức thì trên bảng tin Facebook",
            laMacDinh: true
        )
    ]

    private var tepLuuTuyChinh: URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("DMX_TruyenThong_Session", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent("phong_cach_tuy_chinh.json")
    }

    func layDanhSachTuyChinh() -> [PhongCachThietKe] {
        guard let data = try? Data(contentsOf: tepLuuTuyChinh),
              let ds = try? JSONDecoder().decode([PhongCachThietKe].self, from: data) else {
            return []
        }
        return ds
    }

    func layTatCaPhongCach() -> [PhongCachThietKe] {
        return Self.danhSachMacDinh + layDanhSachTuyChinh()
    }

    func themPhongCachTuyChinh(_ pc: PhongCachThietKe) {
        var ds = layDanhSachTuyChinh()
        ds.append(pc)
        if let data = try? JSONEncoder().encode(ds) {
            try? data.write(to: tepLuuTuyChinh, options: .atomic)
        }
    }

    func xoaPhongCachTuyChinh(id: String) {
        var ds = layDanhSachTuyChinh()
        ds.removeAll { $0.id == id }
        if let data = try? JSONEncoder().encode(ds) {
            try? data.write(to: tepLuuTuyChinh, options: .atomic)
        }
    }
}

/// Dịch vụ gọi Gemini API tạo ảnh truyền thông sản phẩm và viết 3 phong cách bài đăng Facebook.
final class DichVuTruyenThongGemini {
    static let dungChung = DichVuTruyenThongGemini()
    private init() {}

    private let cacModelTaoAnh: [String] = [
        "gemini-nano-banana-2.1",
        "gemini-3.1-flash-image-preview",
        "gemini-3.1-flash-image",
        "gemini-3-pro-image-preview",
        "gemini-2.5-flash-image"
    ]

    private let cacModelVietBai: [String] = [
        "gemini-3.5-flash",
        "gemini-3.6-flash",
        "gemini-3.5-flash-lite",
        "gemini-3.7-flash",
        "gemini-2.5-flash"
    ]

    private func thuGonAnhMau(_ anh: UIImage) -> Data? {
        return autoreleasepool {
            let maxSide: CGFloat = 3072
            let w = anh.size.width
            let h = anh.size.height
            guard w > 10, h > 10 else { return anh.jpegData(compressionQuality: 0.85) }
            let canhLon = max(w, h)
            if canhLon <= maxSide {
                return anh.jpegData(compressionQuality: 0.85)
            }
            let tiLe = maxSide / canhLon
            let kichThuoc = CGSize(width: (w * tiLe).rounded(), height: (h * tiLe).rounded())
            let dinhDang = UIGraphicsImageRendererFormat.default()
            dinhDang.scale = 1.0
            dinhDang.opaque = true
            let boVe = UIGraphicsImageRenderer(size: kichThuoc, format: dinhDang)
            let anhGon = boVe.image { _ in
                anh.draw(in: CGRect(origin: .zero, size: kichThuoc))
            }
            return anhGon.jpegData(compressionQuality: 0.85)
        }
    }

    private func thongDiepLoiHTTP(data: Data?, status: Int, error: Error?) -> String {
        if let data,
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let errObj = root["error"] as? [String: Any],
           let msg = errObj["message"] as? String, !msg.isEmpty {
            if status == 429 {
                return "Gemini đang quá tải hoặc hết hạn mức (HTTP 429). Vui lòng đợi vài giây hoặc kiểm tra API Key."
            }
            if status == 401 || status == 403 {
                return "API Key Gemini không hợp lệ hoặc không có quyền dùng model tạo ảnh (HTTP \(status))."
            }
            return "Gemini lỗi (HTTP \(status)): \(msg)"
        }
        if status == 0 {
            return error?.localizedDescription ?? "Không kết nối được máy chủ Gemini. Vui lòng kiểm tra mạng."
        }
        return "Gemini trả về lỗi HTTP \(status)."
    }

    // MARK: - 1. Tạo ảnh truyền thông chứa giá cả & ưu đãi

    func taoAnhTruyenThong(
        anhMau: UIImage?,
        thongTin: ThongTinSanPhamTruyenThong,
        hoanTat: @escaping (Result<UIImage, Error>) -> Void
    ) {
        let danhSachKey = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachGeminiApiKeyHieuLuc
        guard !danhSachKey.isEmpty else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: 400, userInfo: [NSLocalizedDescriptionKey: "Chưa có Gemini API Key trong Cài đặt."])))
            }
            return
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let anhData = anhMau.flatMap { self.thuGonAnhMau($0) }
            let promptAnh = self.taoPromptAnh(thongTin: thongTin, coAnhMau: anhData != nil)
            var cacCap: [(model: String, key: String)] = []
            for model in self.cacModelTaoAnh {
                for key in danhSachKey.prefix(3) {
                    cacCap.append((model, key))
                }
            }
            self.goiTaoAnh(cacCap: cacCap, chiSo: 0, prompt: promptAnh, anhData: anhData, tyLe: thongTin.tyLeAnh, hoanTat: hoanTat)
        }
    }

    func taoPromptChoGoogleFlow(thongTin: ThongTinSanPhamTruyenThong, coAnhMau: Bool) -> String {
        return taoPromptAnh(thongTin: thongTin, coAnhMau: coAnhMau)
    }

    func taoPromptVideoChoGoogleFlow(thongTin: ThongTinSanPhamTruyenThong, coAnhMau: Bool) -> String {
        let cacSP = thongTin.danhSachSanPham.filter { $0.coDuLieu }
        let tenSP: String
        if cacSP.count >= 2 {
            tenSP = cacSP.compactMap { $0.tenSanPham.isEmpty ? nil : $0.tenSanPham }.joined(separator: ", ")
        } else {
            tenSP = thongTin.tenSanPham.isEmpty ? "sản phẩm điện máy nổi bật" : thongTin.tenSanPham
        }
        let chuDe = thongTin.toneMauChuDe.trimmingCharacters(in: .whitespacesAndNewlines)
        let moTaChuDe = chuDe.isEmpty
            ? "bối cảnh studio thương mại hiện đại ánh sáng xanh dương - vàng kim sang trọng, tia sáng năng lượng mượt mà"
            : "bối cảnh & ánh sáng theo chủ đề \"\(chuDe)\" rực rỡ, chuyên nghiệp"
        let moTaGia = thongTin.giaKhuyenMai.isEmpty ? "" : " (ưu đãi nổi bật \(thongTin.giaKhuyenMai))"
        let nguon = coAnhMau
            ? "Giữ nguyên 100% kiểu dáng, màu sắc và chi tiết sản phẩm từ ảnh tham chiếu đính kèm, đặt sản phẩm trên bục trưng bày 3D phát sáng ở trung tâm."
            : "Dựng hình 3D chân thực chuẩn nhiếp ảnh thương mại cho sản phẩm \(tenSP) đặt trên bục trưng bày phát sáng."

        return """
        Video quảng cáo thương mại 4K mượt mà, điện ảnh giới thiệu \(tenSP)\(moTaGia) cho cửa hàng Điện Máy Xanh.
        \(nguon)
        Không gian \(moTaChuDe).
        Chuyển động camera dolly-in chậm và xoay vòng 360 độ nhẹ nhàng quanh sản phẩm, ánh sáng rim-light quét bóng mượt trên bề mặt sản phẩm, hạt ánh sáng lung linh tinh tế, nhịp điệu hiện đại thu hút người xem Facebook Reels / TikTok. Không sinh chữ tiếng Anh vô nghĩa hay ký tự lỗi.
        """
    }

    func taoPromptAnh(thongTin: ThongTinSanPhamTruyenThong, coAnhMau: Bool) -> String {
        let chuDeNhap = thongTin.toneMauChuDe.trimmingCharacters(in: .whitespacesAndNewlines)
        let pcMacDinh = KhoPhongCachThietKe.danhSachMacDinh.first(where: { $0.ten == thongTin.phongCachAnh }) ?? KhoPhongCachThietKe.danhSachMacDinh[0]
        let moTaGoc = thongTin.moTaPhongCachMacDinh.isEmpty ? pcMacDinh.moTaMacDinh : thongTin.moTaPhongCachMacDinh
        let boCucGoc = thongTin.moTaBoCucPhongCach.isEmpty ? pcMacDinh.moTaBoCucKhiCoChuDe : thongTin.moTaBoCucPhongCach
        let moTaPhongCach: String
        let dongChuDe = ""
        if chuDeNhap.isEmpty {
            moTaPhongCach = moTaGoc
        } else {
            moTaPhongCach = "Chủ đề & Tone màu thiết kế BẮT BUỘC: \"\(chuDeNhap)\". Hãy thiết kế TOÀN BỘ bảng màu nền, ánh sáng, khung giá và họa tiết trang trí 3D phù hợp tự nhiên và đặc trưng nhất với chủ đề \"\(chuDeNhap)\" (KHÔNG dùng bảng màu mặc định nếu không hợp với chủ đề này); kết hợp \(boCucGoc), đảm bảo chữ tên sản phẩm và mức giá tương phản cao, nổi bật sắc nét."
        }

        let cacSP = thongTin.danhSachSanPham.filter { $0.coDuLieu }
        if cacSP.count >= 2 {
            var moTaTungKhoi: [String] = []
            for sp in cacSP {
                var dong: [String] = []
                let tenHienThi = sp.tenSanPham.isEmpty ? "Mặt hàng khuyến mãi" : sp.tenSanPham
                dong.append("• Nhóm thông tin đi kèm của \"\(tenHienThi)\":")
                if !sp.tenSanPham.isEmpty {
                    dong.append("  - Tên hiển thị rõ nét: \"\(sp.tenSanPham)\"")
                }
                if !sp.giaKhuyenMai.isEmpty {
                    dong.append("  - Giá ưu đãi (cỡ chữ lớn, in đậm nổi bật trong khung giá): \"\(sp.giaKhuyenMai)\"")
                }
                if !sp.giaNiemYet.isEmpty {
                    dong.append("  - Giá gốc (cỡ chữ nhỏ hơn, gạch ngang gọn gàng): \"\(sp.giaNiemYet)\"")
                }
                if !sp.uuDai.isEmpty {
                    dong.append("  - Huy hiệu ưu đãi / quà tặng: \"\(sp.uuDai)\"")
                }
                if !sp.diemNoiBat.isEmpty {
                    dong.append("  - Điểm nổi bật ngắn gọn: \"\(sp.diemNoiBat)\"")
                }
                moTaTungKhoi.append(dong.joined(separator: "\n"))
            }
            if !thongTin.lienHe.isEmpty {
                moTaTungKhoi.append("• Thanh thông tin cửa hàng / hotline ở chân poster: \"\(thongTin.lienHe)\"")
            }

            let soAnh = cacSP.filter { $0.anhMau != nil }.count
            let huongDanXuLyAnh = (coAnhMau || soAnh > 0)
                ? "Xử lý hình ảnh từ ảnh tham chiếu đính kèm: Tự động tách bỏ hoàn toàn bàn tay người cầm, phông nền tạp phía sau và phần viền đen/khung thừa của ảnh chụp màn hình. Chỉ trích xuất đúng từng sản phẩm/mã QR thật, tái tạo ánh sáng studio thương mại sắc nét, giữ nguyên 100% kiểu dáng, logo, màu sắc bao bì và chi tiết mã QR của từng món. Tuyệt đối KHÔNG giữ lại khung ghép chia ô thô của ảnh gốc mà hãy hòa trộn tất cả vào chung một không gian sân khấu poster 3D thống nhất, sang trọng."
                : "Dựng hình ảnh 3D studio chân thực, sắc nét chuẩn nhiếp ảnh thương mại cho toàn bộ các mặt hàng và bố trí hài hòa trên cùng một sân khấu poster quảng cáo thống nhất."

            return """
            Thiết kế 01 Poster Quảng Cáo Thương Mại chất lượng cao (4K Commercial Advertising Key Visual) đăng Facebook bằng tiếng Việt có dấu chuẩn xác 100%, chữ in sắc nét, không sai chính tả, không đè chữ.
            \(huongDanXuLyAnh)
            \(moTaPhongCach)\(dongChuDe)
            Nội dung chữ BẮT BUỘC hiển thị chính xác từng ký tự, đặt đúng cạnh từng mặt hàng tương ứng:
            \(moTaTungKhoi.joined(separator: "\n"))
            Quy tắc thẩm mỹ & bố cục bắt buộc:
            - Tuyệt đối KHÔNG viết các chữ đánh số thứ tự như "Sản phẩm 1", "Sản phẩm 2", "SP 1", "SP 2", "Mặt hàng 1" lên ảnh poster; chỉ hiển thị trực tiếp tên thật và mức giá của từng món.
            - Nếu có hình mã QR trong ảnh mẫu, hãy đặt mã QR trong khung thẻ trắng bo góc tinh tế, sắc nét, phẳng phiu ở vị trí cân đối để khách hàng quét được ngay.
            - Sử dụng phông chữ không chân (modern geometric bold sans-serif) dày dặn, rõ dấu tiếng Việt, độ tương phản cao, không sinh chữ tiếng Anh vô nghĩa và không chèn watermark lạ.
            """
        }

        var chiTiet: [String] = []
        if !thongTin.tenSanPham.isEmpty { chiTiet.append("- Tiêu đề tên sản phẩm nổi bật: \"\(thongTin.tenSanPham)\"") }
        if !thongTin.giaKhuyenMai.isEmpty { chiTiet.append("- Giá khuyến mãi / Giá ưu đãi (cỡ chữ lớn, in đậm nổi bật nhất trong khung giá): \"\(thongTin.giaKhuyenMai)\"") }
        if !thongTin.giaNiemYet.isEmpty { chiTiet.append("- Giá niêm yết (cỡ chữ nhỏ hơn, có đường gạch ngang gọn gàng): \"\(thongTin.giaNiemYet)\"") }
        if !thongTin.uuDai.isEmpty { chiTiet.append("- Huy hiệu ưu đãi / Quà tặng: \"\(thongTin.uuDai)\"") }
        if !thongTin.diemNoiBat.isEmpty { chiTiet.append("- Điểm nổi bật (2-3 cụm từ ngắn gọn, súc tích): \"\(thongTin.diemNoiBat)\"") }
        if !thongTin.lienHe.isEmpty { chiTiet.append("- Thanh thông tin cửa hàng / liên hệ ở chân poster: \"\(thongTin.lienHe)\"") }

        let nguonSanPham = coAnhMau
            ? "Xử lý hình ảnh từ ảnh mẫu đính kèm: Tự động tách bỏ hoàn toàn bàn tay người cầm, phông nền tạp phía sau hoặc viền thừa chụp màn hình; chỉ giữ lại đúng sản phẩm thật, làm phẳng và tái tạo ánh sáng studio thương mại 3D sắc nét, giữ nguyên 100% hình dáng, màu sắc, tem nhãn bao bì và đặt sản phẩm trên bục trưng bày nổi bật ở trung tâm poster."
            : "Dựng hình ảnh sản phẩm chân thực, sắc nét chuẩn nhiếp ảnh studio thương mại (commercial product photography) đặt trên bục trưng bày nổi bật ở trung tâm poster."

        return """
        Thiết kế 01 Poster Quảng Cáo Thương Mại chất lượng cao (4K Commercial Advertising Key Visual) đăng Facebook bằng tiếng Việt có dấu chuẩn xác 100%, chữ in sắc nét, không sai chính tả, không bị chồng chữ.
        \(nguonSanPham)
        \(moTaPhongCach)\(dongChuDe)
        Nội dung chữ BẮT BUỘC hiển thị rõ ràng, chính xác từng ký tự trên poster:
        \(chiTiet.joined(separator: "\n"))
        Quy tắc thẩm mỹ & bố cục bắt buộc:
        - Phân cấp thị giác 3 tầng chuẩn mực: Sản phẩm sắc nét có ánh sáng viền (rim-light) và đổ bóng tự nhiên ở trung tâm; cụm tiêu đề & bảng giá khuyến mãi tương phản cao cực kỳ dễ đọc; chân poster gọn gàng.
        - Tuyệt đối KHÔNG viết các chữ thừa như "Sản phẩm 1", "SP 1" lên ảnh; sử dụng phông chữ sans-serif hiện đại, dày dặn, rõ dấu tiếng Việt, không thêm chữ tiếng Anh vô nghĩa hay watermark lạ.
        """
    }

    private func goiTaoAnh(
        cacCap: [(model: String, key: String)],
        chiSo: Int,
        prompt: String,
        anhData: Data?,
        tyLe: String,
        hoanTat: @escaping (Result<UIImage, Error>) -> Void
    ) {
        guard chiSo < cacCap.count else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: 503, userInfo: [NSLocalizedDescriptionKey: "Không tạo được ảnh từ Gemini. Hãy kiểm tra kết nối mạng hoặc hạn mức API Key (lưu ý gói tạo ảnh có thể cần bật billing trên Google AI Studio)."])))
            }
            return
        }
        let cap = cacCap[chiSo]
        guard var comp = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models/\(cap.model):generateContent") else {
            goiTaoAnh(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, tyLe: tyLe, hoanTat: hoanTat)
            return
        }
        comp.queryItems = [URLQueryItem(name: "key", value: cap.key)]
        guard let url = comp.url else {
            goiTaoAnh(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, tyLe: tyLe, hoanTat: hoanTat)
            return
        }

        var parts: [[String: Any]] = [["text": prompt]]
        if let anhData {
            parts.append(["inline_data": ["mime_type": "image/jpeg", "data": anhData.base64EncodedString()]])
        }
        var genConfig: [String: Any] = [
            "responseModalities": ["TEXT", "IMAGE"]
        ]
        if !tyLe.isEmpty {
            genConfig["imageConfig"] = ["aspectRatio": tyLe]
        }
        let bodyObj: [String: Any] = [
            "contents": [["parts": parts]],
            "generationConfig": genConfig
        ]
        guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyObj) else {
            goiTaoAnh(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, tyLe: tyLe, hoanTat: hoanTat)
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 45)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = bodyData

        URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
            guard let self else { return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if error == nil, status == 200, let data, let anhKetQua = self.trichAnhTuPhanHoi(data) {
                DispatchQueue.main.async {
                    hoanTat(.success(anhKetQua))
                }
                return
            }

            if chiSo + 1 < cacCap.count {
                let chiSoTiep: Int
                if status == 404 {
                    chiSoTiep = cacCap[(chiSo + 1)...].firstIndex(where: { $0.model != cap.model }) ?? cacCap.count
                } else {
                    chiSoTiep = chiSo + 1
                }
                if chiSoTiep < cacCap.count {
                    let delay: TimeInterval = (status == 503) ? 1.2 : ((status == 429) ? 0.6 : 0.05)
                    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) {
                        self.goiTaoAnh(cacCap: cacCap, chiSo: chiSoTiep, prompt: prompt, anhData: anhData, tyLe: tyLe, hoanTat: hoanTat)
                    }
                    return
                }
            }

            let thongDiep = self.thongDiepLoiHTTP(data: data, status: status, error: error)
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: status, userInfo: [NSLocalizedDescriptionKey: thongDiep])))
            }
        }.resume()
    }

    private func trichAnhTuPhanHoi(_ data: Data) -> UIImage? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]] else { return nil }
        for cand in candidates {
            guard let content = cand["content"] as? [String: Any],
                  let parts = content["parts"] as? [[String: Any]] else { continue }
            for part in parts {
                if let inline = (part["inlineData"] as? [String: Any]) ?? (part["inline_data"] as? [String: Any]),
                   let b64 = inline["data"] as? String,
                   let imgData = Data(base64Encoded: b64, options: .ignoreUnknownCharacters),
                   let img = UIImage(data: imgData) {
                    return img
                }
            }
        }
        return nil
    }

    // MARK: - 2. Viết 3 phong cách bài đăng Facebook

    func tao3BaiDangFacebook(
        anhMau: UIImage?,
        thongTin: ThongTinSanPhamTruyenThong,
        hoanTat: @escaping (Result<KetQua3BaiDangFacebook, Error>) -> Void
    ) {
        let danhSachKey = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachGeminiApiKeyHieuLuc
        guard !danhSachKey.isEmpty else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: 400, userInfo: [NSLocalizedDescriptionKey: "Chưa có Gemini API Key trong Cài đặt."])))
            }
            return
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let anhData = anhMau.flatMap { self.thuGonAnhMau($0) }
            let cacSP = thongTin.danhSachSanPham.filter { $0.coDuLieu }
            let moTaSanPhamBai: String
            if cacSP.count >= 2 {
                var ds: [String] = ["Danh sách \(cacSP.count) sản phẩm trong chương trình khuyến mãi:"]
                for (idx, sp) in cacSP.enumerated() {
                    ds.append("""
                    * Sản phẩm \(idx + 1): \(sp.tenSanPham.isEmpty ? "(xem từ ảnh)" : sp.tenSanPham)
                      - Giá niêm yết: \(sp.giaNiemYet.isEmpty ? "(không có)" : sp.giaNiemYet) | Giá khuyến mãi: \(sp.giaKhuyenMai.isEmpty ? "(không có)" : sp.giaKhuyenMai)
                      - Ưu đãi / Quà tặng: \(sp.uuDai.isEmpty ? "(không có)" : sp.uuDai)
                      - Điểm nổi bật: \(sp.diemNoiBat.isEmpty ? "(không có)" : sp.diemNoiBat)
                    """)
                }
                if !thongTin.toneMauChuDe.isEmpty {
                    ds.append("- Chủ đề / Dịp chương trình: \(thongTin.toneMauChuDe)")
                }
                ds.append("- Siêu thị / Liên hệ: \(thongTin.lienHe.isEmpty ? "(nhắn tin hoặc bình luận để được tư vấn)" : thongTin.lienHe)")
                moTaSanPhamBai = ds.joined(separator: "\n")
            } else {
                let dongChuDeBai = thongTin.toneMauChuDe.isEmpty ? "" : "\n                - Chủ đề / Dịp chương trình: \(thongTin.toneMauChuDe)"
                moTaSanPhamBai = """
                - Tên sản phẩm: \(thongTin.tenSanPham.isEmpty ? "(xem từ ảnh)" : thongTin.tenSanPham)
                - Giá niêm yết: \(thongTin.giaNiemYet.isEmpty ? "(không có)" : thongTin.giaNiemYet)
                - Giá khuyến mãi: \(thongTin.giaKhuyenMai.isEmpty ? "(không có)" : thongTin.giaKhuyenMai)
                - Ưu đãi / Quà tặng: \(thongTin.uuDai.isEmpty ? "(không có)" : thongTin.uuDai)
                - Điểm nổi bật / Ghi chú: \(thongTin.diemNoiBat.isEmpty ? "(không có)" : thongTin.diemNoiBat)\(dongChuDeBai)
                - Siêu thị / Liên hệ: \(thongTin.lienHe.isEmpty ? "(nhắn tin hoặc bình luận để được tư vấn)" : thongTin.lienHe)
                """
            }
            let promptBai = """
            Bạn là chuyên gia viết nội dung bán hàng Facebook cho siêu thị Điện Máy Xanh.
            Dựa vào ảnh sản phẩm (nếu có) và thông tin dưới đây, hãy viết 3 bài đăng Facebook hoàn chỉnh bằng tiếng Việt, tự nhiên, trình bày thoáng đẹp, có emoji hợp lý và 3-5 hashtag cuối bài:
            \(moTaSanPhamBai)

            Trả về ĐÚNG 1 đối tượng JSON (không bọc markdown, không giải thích thêm) gồm 3 khóa:
            {
              "haiHuoc": "Bài đăng phong cách HÀI HƯỚC, dí dỏm, bắt trend gần gũi, dễ tạo tương tác bình luận, vẫn đầy đủ giá và ưu đãi.",
              "chuyenNghiep": "Bài đăng phong cách CHUYÊN NGHIỆP, tư vấn rõ lợi ích thực tế, độ bền, tiết kiệm, tạo uy tín và tin cậy.",
              "chotSale": "Bài đăng phong cách CHỐT SALE MẠNH, nhấn mạnh mức giá hời, ưu đãi sốc, cảm giác số lượng có hạn và lời kêu gọi inbox/ghé siêu thị ngay."
            }
            """
            var cacCap: [(model: String, key: String)] = []
            for model in self.cacModelVietBai {
                for key in danhSachKey.prefix(3) {
                    cacCap.append((model, key))
                }
            }
            self.goiVietBai(cacCap: cacCap, chiSo: 0, prompt: promptBai, anhData: anhData, hoanTat: hoanTat)
        }
    }

    private func goiVietBai(
        cacCap: [(model: String, key: String)],
        chiSo: Int,
        prompt: String,
        anhData: Data?,
        hoanTat: @escaping (Result<KetQua3BaiDangFacebook, Error>) -> Void
    ) {
        guard chiSo < cacCap.count else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: 503, userInfo: [NSLocalizedDescriptionKey: "Không tạo được bài đăng từ Gemini. Vui lòng kiểm tra mạng hoặc API Key."])))
            }
            return
        }
        let cap = cacCap[chiSo]
        guard var comp = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models/\(cap.model):generateContent") else {
            goiVietBai(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, hoanTat: hoanTat)
            return
        }
        comp.queryItems = [URLQueryItem(name: "key", value: cap.key)]
        guard let url = comp.url else {
            goiVietBai(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, hoanTat: hoanTat)
            return
        }

        var parts: [[String: Any]] = [["text": prompt]]
        if let anhData {
            parts.append(["inline_data": ["mime_type": "image/jpeg", "data": anhData.base64EncodedString()]])
        }
        let bodyObj: [String: Any] = [
            "contents": [["parts": parts]],
            "generationConfig": [
                "temperature": 0.9,
                "maxOutputTokens": 6144,
                "responseMimeType": "application/json"
            ]
        ]
        guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyObj) else {
            goiVietBai(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, hoanTat: hoanTat)
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 45)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = bodyData

        URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
            guard let self else { return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if error == nil, status == 200, let data, let kq = self.trich3BaiTuPhanHoi(data) {
                DispatchQueue.main.async {
                    hoanTat(.success(kq))
                }
                return
            }

            if chiSo + 1 < cacCap.count {
                let chiSoTiep: Int
                if status == 404 {
                    chiSoTiep = cacCap[(chiSo + 1)...].firstIndex(where: { $0.model != cap.model }) ?? cacCap.count
                } else {
                    chiSoTiep = chiSo + 1
                }
                if chiSoTiep < cacCap.count {
                    let delay: TimeInterval = (status == 429 || status == 503) ? 0.4 : 0.05
                    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) {
                        self.goiVietBai(cacCap: cacCap, chiSo: chiSoTiep, prompt: prompt, anhData: anhData, hoanTat: hoanTat)
                    }
                    return
                }
            }

            let thongDiep = self.thongDiepLoiHTTP(data: data, status: status, error: error)
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: status, userInfo: [NSLocalizedDescriptionKey: thongDiep])))
            }
        }.resume()
    }

    private func trich3BaiTuPhanHoi(_ data: Data) -> KetQua3BaiDangFacebook? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else { return nil }

        let nonThought = parts.filter { ($0["thought"] as? Bool) != true }
        let useParts = nonThought.isEmpty ? parts : nonThought
        let rawText = useParts.compactMap { $0["text"] as? String }
            .joined(separator: "\n")
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let dau = rawText.firstIndex(of: "{"),
              let cuoi = rawText.lastIndex(of: "}"), dau <= cuoi,
              let jsonData = String(rawText[dau...cuoi]).data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else { return nil }

        let hh = (obj["haiHuoc"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let cn = (obj["chuyenNghiep"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let cs = (obj["chotSale"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !hh.isEmpty || !cn.isEmpty || !cs.isEmpty else { return nil }
        return KetQua3BaiDangFacebook(haiHuoc: hh, chuyenNghiep: cn, chotSale: cs)
    }

    // MARK: - 3. Phân tích phong cách thiết kế từ ảnh mẫu người dùng tải lên

    func phanTichPhongCachTuAnh(
        _ anh: UIImage,
        hoanTat: @escaping (Result<(moTaMacDinh: String, moTaBoCuc: String), Error>) -> Void
    ) {
        let danhSachKey = KhoDuLieu.dungChung.layCaiDatAnToan().danhSachGeminiApiKeyHieuLuc
        guard !danhSachKey.isEmpty else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: 400, userInfo: [NSLocalizedDescriptionKey: "Chưa có Gemini API Key trong Cài đặt."])))
            }
            return
        }

        DispatchQueue.global(qos: .userInitiated).async {
            guard let anhData = self.thuGonAnhMau(anh) else {
                DispatchQueue.main.async {
                    hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: 422, userInfo: [NSLocalizedDescriptionKey: "Không đọc được dữ liệu ảnh mẫu."])))
                }
                return
            }
            let promptPhanTich = """
            Bạn là Giám đốc Mỹ thuật (Art Director) chuyên thiết kế Poster quảng cáo thương mại.
            Hãy phân tích PHONG CÁCH THIẾT KẾ của ảnh poster đính kèm (bỏ qua hoàn toàn tên sản phẩm cụ thể, giá tiền cụ thể hay nội dung chữ riêng trong ảnh; chỉ mô tả phong cách mỹ thuật để tái sử dụng cho bất kỳ sản phẩm nào khác).
            Trả về ĐÚNG 1 đối tượng JSON (không bọc markdown, không giải thích thêm) gồm 2 khóa tiếng Việt:
            {
              "moTaMacDinh": "Mô tả chi tiết phong cách thiết kế, bảng màu chủ đạo, ánh sáng, phông nền, kiểu chữ 3D/tiêu đề, dải ruy-băng, bục trưng bày, khung giá và thẻ ưu đãi (3-5 câu giàu chi tiết dùng trực tiếp làm prompt tạo ảnh poster).",
              "moTaBoCuc": "Mô tả riêng bố cục, ánh sáng, kiểu chữ, bục trưng bày, khung giá và hiệu ứng 3D của phong cách này NHƯNG KHÔNG nhắc đến màu sắc cụ thể để có thể phối lại màu theo chủ đề khác (2-3 câu)."
            }
            """
            var cacCap: [(model: String, key: String)] = []
            for model in self.cacModelVietBai {
                for key in danhSachKey.prefix(3) {
                    cacCap.append((model, key))
                }
            }
            self.goiPhanTichPhongCach(cacCap: cacCap, chiSo: 0, prompt: promptPhanTich, anhData: anhData, hoanTat: hoanTat)
        }
    }

    private func goiPhanTichPhongCach(
        cacCap: [(model: String, key: String)],
        chiSo: Int,
        prompt: String,
        anhData: Data,
        hoanTat: @escaping (Result<(moTaMacDinh: String, moTaBoCuc: String), Error>) -> Void
    ) {
        guard chiSo < cacCap.count else {
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: 503, userInfo: [NSLocalizedDescriptionKey: "Không phân tích được phong cách từ ảnh."])))
            }
            return
        }
        let cap = cacCap[chiSo]
        guard var comp = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models/\(cap.model):generateContent") else {
            goiPhanTichPhongCach(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, hoanTat: hoanTat)
            return
        }
        comp.queryItems = [URLQueryItem(name: "key", value: cap.key)]
        guard let url = comp.url else {
            goiPhanTichPhongCach(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, hoanTat: hoanTat)
            return
        }

        let bodyObj: [String: Any] = [
            "contents": [["parts": [
                ["text": prompt],
                ["inline_data": ["mime_type": "image/jpeg", "data": anhData.base64EncodedString()]]
            ]]],
            "generationConfig": [
                "temperature": 0.4,
                "maxOutputTokens": 2048,
                "responseMimeType": "application/json"
            ]
        ]
        guard let bodyData = try? JSONSerialization.data(withJSONObject: bodyObj) else {
            goiPhanTichPhongCach(cacCap: cacCap, chiSo: chiSo + 1, prompt: prompt, anhData: anhData, hoanTat: hoanTat)
            return
        }

        var req = URLRequest(url: url, timeoutInterval: 45)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = bodyData

        URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
            guard let self else { return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if error == nil, status == 200, let data, let kq = self.trichPhongCachTuPhanHoi(data) {
                DispatchQueue.main.async {
                    hoanTat(.success(kq))
                }
                return
            }
            if chiSo + 1 < cacCap.count {
                let chiSoTiep = (status == 404)
                    ? (cacCap[(chiSo + 1)...].firstIndex(where: { $0.model != cap.model }) ?? cacCap.count)
                    : (chiSo + 1)
                if chiSoTiep < cacCap.count {
                    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.2) {
                        self.goiPhanTichPhongCach(cacCap: cacCap, chiSo: chiSoTiep, prompt: prompt, anhData: anhData, hoanTat: hoanTat)
                    }
                    return
                }
            }
            let thongDiep = self.thongDiepLoiHTTP(data: data, status: status, error: error)
            DispatchQueue.main.async {
                hoanTat(.failure(NSError(domain: "TruyenThongGemini", code: status, userInfo: [NSLocalizedDescriptionKey: thongDiep])))
            }
        }.resume()
    }

    private func trichPhongCachTuPhanHoi(_ data: Data) -> (moTaMacDinh: String, moTaBoCuc: String)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else { return nil }
        let nonThought = parts.filter { ($0["thought"] as? Bool) != true }
        let useParts = nonThought.isEmpty ? parts : nonThought
        let rawText = useParts.compactMap { $0["text"] as? String }
            .joined(separator: "\n")
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let dau = rawText.firstIndex(of: "{"),
              let cuoi = rawText.lastIndex(of: "}"), dau <= cuoi,
              let jsonData = String(rawText[dau...cuoi]).data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else { return nil }
        let md = (obj["moTaMacDinh"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let bc = (obj["moTaBoCuc"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !md.isEmpty else { return nil }
        return (md, bc.isEmpty ? md : bc)
    }
}

// MARK: - Bộ giữ chạy nền khi tắt màn hình & thông báo cục bộ

final class BoGiuChayNenTruyenThong {
    static let dungChung = BoGiuChayNenTruyenThong()

    private var maTacVuNen: UIBackgroundTaskIdentifier = .invalid
    private var trinhPhatImLang: AVAudioPlayer?
    private var henGioTuTat: DispatchWorkItem?
    private(set) var dangGiuNen: Bool = false
    private var daXinQuyenThongBao: Bool = false
    private var daGuiThongBaoPhienNay: Bool = false

    private init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(xuLyGianDoanAmThanh(_:)),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
    }

    func batDauGiuNen(toiDaGiay: TimeInterval = 300) {
        DispatchQueue.main.async {
            self.henGioTuTat?.cancel()
            self.dangGiuNen = true
            self.daGuiThongBaoPhienNay = false
            self.xinQuyenThongBaoNeuCan()

            if self.maTacVuNen != .invalid {
                UIApplication.shared.endBackgroundTask(self.maTacVuNen)
                self.maTacVuNen = .invalid
            }
            self.maTacVuNen = UIApplication.shared.beginBackgroundTask(withName: "DMXGoogleFlowChayNen") { [weak self] in
                self?.ketThucGiuNen()
            }

            self.batAmThanhImLang()

            let congViecTat = DispatchWorkItem { [weak self] in
                self?.ketThucGiuNen()
            }
            self.henGioTuTat = congViecTat
            DispatchQueue.main.asyncAfter(deadline: .now() + toiDaGiay, execute: congViecTat)
        }
    }

    func ketThucGiuNen() {
        DispatchQueue.main.async {
            self.henGioTuTat?.cancel()
            self.henGioTuTat = nil
            self.dangGiuNen = false

            self.trinhPhatImLang?.stop()
            self.trinhPhatImLang = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])

            if self.maTacVuNen != .invalid {
                UIApplication.shared.endBackgroundTask(self.maTacVuNen)
                self.maTacVuNen = .invalid
            }
        }
    }

    func guiThongBaoNeuDangTatManHinh(tieuDe: String, noiDung: String) {
        DispatchQueue.main.async {
            guard !self.daGuiThongBaoPhienNay else { return }
            guard UIApplication.shared.applicationState != .active else { return }
            self.daGuiThongBaoPhienNay = true
            let content = UNMutableNotificationContent()
            content.title = tieuDe
            content.body = noiDung
            content.sound = .default
            let req = UNNotificationRequest(
                identifier: "dmx_flow_ket_qua_duy_nhat",
                content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 0.4, repeats: false)
            )
            UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
        }
    }

    private func xinQuyenThongBaoNeuCan() {
        guard !daXinQuyenThongBao else { return }
        daXinQuyenThongBao = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func batAmThanhImLang() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            if trinhPhatImLang == nil {
                let wavData = taoDuLieuWavImLang1Giay()
                let player = try AVAudioPlayer(data: wavData)
                player.numberOfLoops = -1
                player.volume = 0.01
                player.prepareToPlay()
                trinhPhatImLang = player
            }
            if trinhPhatImLang?.isPlaying != true {
                trinhPhatImLang?.play()
            }
        } catch {
            // Nếu thiết bị không cho bật phiên âm thanh, vẫn giữ UIBackgroundTask bình thường
        }
    }

    @objc private func xuLyGianDoanAmThanh(_ note: Notification) {
        guard dangGiuNen,
              let info = note.userInfo,
              let rawType = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
        if type == .ended {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self, self.dangGiuNen else { return }
                self.batAmThanhImLang()
            }
        }
    }

    /// Tạo buffer WAV PCM 16-bit mono 8kHz hoàn toàn im lặng (1 giây, ~16KB) trong RAM để giữ tiến trình chạy nền khi tắt màn hình.
    private func taoDuLieuWavImLang1Giay() -> Data {
        let sampleRate: UInt32 = 8000
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let numSamples: UInt32 = sampleRate
        let dataSize: UInt32 = numSamples * UInt32(channels) * UInt32(bitsPerSample / 8)
        let chunkSize: UInt32 = 36 + dataSize
        let byteRate: UInt32 = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign: UInt16 = channels * (bitsPerSample / 8)

        var data = Data()
        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        var leChunk = chunkSize.littleEndian
        data.append(Data(bytes: &leChunk, count: 4))
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        var leSub1: UInt32 = UInt32(16).littleEndian
        data.append(Data(bytes: &leSub1, count: 4))
        var leAudioFmt: UInt16 = UInt16(1).littleEndian
        data.append(Data(bytes: &leAudioFmt, count: 2))
        var leChan = channels.littleEndian
        data.append(Data(bytes: &leChan, count: 2))
        var leRate = sampleRate.littleEndian
        data.append(Data(bytes: &leRate, count: 4))
        var leByteRate = byteRate.littleEndian
        data.append(Data(bytes: &leByteRate, count: 4))
        var leBlockAlign = blockAlign.littleEndian
        data.append(Data(bytes: &leBlockAlign, count: 2))
        var leBits = bitsPerSample.littleEndian
        data.append(Data(bytes: &leBits, count: 2))
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        var leDataSize = dataSize.littleEndian
        data.append(Data(bytes: &leDataSize, count: 4))
        data.append(Data(count: Int(dataSize)))
        return data
    }
}

// MARK: - Kho lưu trữ phiên làm việc Tab Truyền thông (ổ đĩa bền vững)

struct MucSanPhamLuuTru: Codable {
    var tenSanPham: String
    var giaNiemYet: String
    var giaKhuyenMai: String
    var uuDai: String
    var diemNoiBat: String
    var tenFileAnhMau: String?
}

struct DuLieuPhienTruyenThong: Codable {
    var danhSachSanPham: [MucSanPhamLuuTru]
    var chiSoSanPhamHienTai: Int
    var lienHe: String
    var chiSoTyLe: Int
    var chiSoModelFlow: Int
    var chiSoPhongCachAnh: Int
    var idPhongCachDangChon: String?
    var toneMauChuDe: String?
    var promptFlow: String
    var promptFlowTuTaoGanNhat: String
    var baiDangHaiHuoc: String
    var baiDangChuyenNghiep: String
    var baiDangChotSale: String
    var chiSoPhongCachBai: Int
    var trangThaiCuoi: String
    var coAnhKetQua: Bool
    var coVideoKetQua: Bool?
    var thoiGianLuu: Date
}

struct PhienTruyenThongDaTai {
    var duLieu: DuLieuPhienTruyenThong
    var danhSachSanPham: [MucSanPhamPoster]
    var anhKetQua: UIImage?
    var videoKetQuaURL: URL?
}

final class KhoPhienTruyenThong {
    static let dungChung = KhoPhienTruyenThong()
    private let hangDoiIO = DispatchQueue(label: "com.thanhduong.v2dmx.truyenthong.session", qos: .utility)

    private init() {}

    private var thuMucPhien: URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("DMX_TruyenThong_Session", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var tepJsonPhien: URL {
        thuMucPhien.appendingPathComponent("phien.json")
    }

    private var tepAnhKetQua: URL {
        thuMucPhien.appendingPathComponent("anh_ket_qua.png")
    }

    var tepVideoKetQua: URL {
        thuMucPhien.appendingPathComponent("video_ket_qua.mp4")
    }

    func luuPhien(
        danhSachSanPham: [MucSanPhamPoster],
        chiSoSanPhamHienTai: Int,
        lienHe: String,
        chiSoTyLe: Int,
        chiSoModelFlow: Int,
        chiSoPhongCachAnh: Int,
        idPhongCachDangChon: String,
        toneMauChuDe: String,
        promptFlow: String,
        promptFlowTuTaoGanNhat: String,
        baiDang: KetQua3BaiDangFacebook,
        chiSoPhongCachBai: Int,
        trangThaiCuoi: String,
        anhKetQua: UIImage?,
        ngayLapTuc: Bool = false
    ) {
        let congViec = {
            autoreleasepool {
                let fm = FileManager.default
                let dir = self.thuMucPhien

                var cacMucLuu: [MucSanPhamLuuTru] = []
                var tapFileAnhGiuLai = Set<String>()

                for (idx, sp) in danhSachSanPham.enumerated() {
                    var tenFile: String? = nil
                    if let img = sp.anhMau, let data = img.jpegData(compressionQuality: 0.85) {
                        let name = "anh_mau_\(idx).jpg"
                        let url = dir.appendingPathComponent(name)
                        try? data.write(to: url, options: .atomic)
                        tenFile = name
                        tapFileAnhGiuLai.insert(name)
                    }
                    cacMucLuu.append(MucSanPhamLuuTru(
                        tenSanPham: sp.tenSanPham,
                        giaNiemYet: sp.giaNiemYet,
                        giaKhuyenMai: sp.giaKhuyenMai,
                        uuDai: sp.uuDai,
                        diemNoiBat: sp.diemNoiBat,
                        tenFileAnhMau: tenFile
                    ))
                }

                // Dọn các file ảnh mẫu thừa từ tab đã xoá
                if let files = try? fm.contentsOfDirectory(atPath: dir.path) {
                    for f in files where f.hasPrefix("anh_mau_") && !tapFileAnhGiuLai.contains(f) {
                        try? fm.removeItem(at: dir.appendingPathComponent(f))
                    }
                }

                var daLuuAnhKQ = false
                if let kqImg = anhKetQua,
                   let dataKQ = kqImg.pngData() ?? kqImg.jpegData(compressionQuality: 0.95) {
                    try? dataKQ.write(to: self.tepAnhKetQua, options: .atomic)
                    daLuuAnhKQ = true
                } else {
                    try? fm.removeItem(at: self.tepAnhKetQua)
                }

                let duLieu = DuLieuPhienTruyenThong(
                    danhSachSanPham: cacMucLuu,
                    chiSoSanPhamHienTai: chiSoSanPhamHienTai,
                    lienHe: lienHe,
                    chiSoTyLe: chiSoTyLe,
                    chiSoModelFlow: chiSoModelFlow,
                    chiSoPhongCachAnh: chiSoPhongCachAnh,
                    idPhongCachDangChon: idPhongCachDangChon,
                    toneMauChuDe: toneMauChuDe,
                    promptFlow: promptFlow,
                    promptFlowTuTaoGanNhat: promptFlowTuTaoGanNhat,
                    baiDangHaiHuoc: baiDang.haiHuoc,
                    baiDangChuyenNghiep: baiDang.chuyenNghiep,
                    baiDangChotSale: baiDang.chotSale,
                    chiSoPhongCachBai: chiSoPhongCachBai,
                    trangThaiCuoi: trangThaiCuoi,
                    coAnhKetQua: daLuuAnhKQ,
                    coVideoKetQua: fm.fileExists(atPath: self.tepVideoKetQua.path),
                    thoiGianLuu: Date()
                )
                if let encoded = try? JSONEncoder().encode(duLieu) {
                    try? encoded.write(to: self.tepJsonPhien, options: .atomic)
                }
            }
        }

        if ngayLapTuc {
            hangDoiIO.sync(execute: congViec)
        } else {
            hangDoiIO.async(execute: congViec)
        }
    }

    func taiPhien() -> PhienTruyenThongDaTai? {
        return hangDoiIO.sync {
            let dir = self.thuMucPhien
            guard let jsonData = try? Data(contentsOf: self.tepJsonPhien),
                  let duLieu = try? JSONDecoder().decode(DuLieuPhienTruyenThong.self, from: jsonData) else {
                return nil
            }

            var dsSP: [MucSanPhamPoster] = []
            for muc in duLieu.danhSachSanPham {
                var img: UIImage? = nil
                if let tenFile = muc.tenFileAnhMau,
                   let d = try? Data(contentsOf: dir.appendingPathComponent(tenFile)) {
                    img = UIImage(data: d)
                }
                dsSP.append(MucSanPhamPoster(
                    anhMau: img,
                    tenSanPham: muc.tenSanPham,
                    giaNiemYet: muc.giaNiemYet,
                    giaKhuyenMai: muc.giaKhuyenMai,
                    uuDai: muc.uuDai,
                    diemNoiBat: muc.diemNoiBat
                ))
            }
            if dsSP.isEmpty {
                dsSP = [MucSanPhamPoster()]
            }

            var anhKQ: UIImage? = nil
            if duLieu.coAnhKetQua, let dKQ = try? Data(contentsOf: self.tepAnhKetQua) {
                anhKQ = UIImage(data: dKQ)
            }

            let videoURL: URL? = FileManager.default.fileExists(atPath: self.tepVideoKetQua.path) ? self.tepVideoKetQua : nil
            return PhienTruyenThongDaTai(duLieu: duLieu, danhSachSanPham: dsSP, anhKetQua: anhKQ, videoKetQuaURL: videoURL)
        }
    }

    func xoaPhien() {
        hangDoiIO.async {
            try? FileManager.default.removeItem(at: self.thuMucPhien)
        }
    }
}

// MARK: - Màn hình Tab Truyền thông
