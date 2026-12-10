import UIKit

final class ManHinhCaiDat: UIViewController, UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate {
    var khiThayDoiCaiDat: (() -> Void)?
    private var ngay: Date
    private let nhanHopThuThongBao = UILabel()
    private let nutDongBoNgay = UIButton(type: .system)

    private let chonKieuHienThi = UISegmentedControl(items: ["Bảng 8 cột", "Thẻ tiến độ", "Bảng tiến độ"])
    private let chonSoCotXuat = UISegmentedControl(items: ["1 cột", "2 cột", "3 cột", "4 cột"])

    // Cấu hình 3 ô nhập Gemini Flash API Key (nhập 1 dùng 1, nhập 2 dùng 2, nhập 3 dùng 3)
    private let nhanTrangThaiGeminiKey = UILabel()
    private let oNhapGeminiKey = UITextField()
    private let oNhapGeminiKey2 = UITextField()
    private let oNhapGeminiKey3 = UITextField()
    private let nutLuuGeminiKey = UIButton(type: .system)
    private let nutDungKeyCoSan = UIButton(type: .system)
    private let nutKiemTraGeminiKey = UIButton(type: .system)

    // Cấu hình Kho ảnh báo cáo (chuyển từ tab Báo cáo sang tab Cài đặt)
    private let chonKhoAnh = UISegmentedControl(items: KhoAnhBaoCaoBot.allCases.map(\.tieuDe))
    private let oApiKeyImgBB = UITextField()
    private let nganCauHinhApiKey = UIStackView()
    private let oDriveClientId = UITextField()
    private let oDriveClientSecret = UITextField()
    private let oDriveRefreshToken = UITextField()
    private let oURLAppsScript = UITextField()
    private let oKhoaDrive = UITextField()
    private let oFolderId = UITextField()
    private let nganCauHinhDrive = UIStackView()
    private let nhanTrangThaiKhoAnh = UILabel()

    private let oNhapCumTu = UITextField()
    private let bangCumTu = UITableView(frame: .zero, style: .plain)
    private var danhSachCumTu: [String] = []
    private var theChonGiaoDien: [GiaoDienHienThi: UIControl] = [:]

    init(ngay: Date = Date()) {
        self.ngay = ngay
        super.init(nibName: nil, bundle: nil)
    }

    func capNhatNgay(_ ngayMoi: Date) {
        self.ngay = ngayMoi
        guard isViewLoaded else { return }
        let cd = KhoDuLieu.dungChung.caiDat
        chonKieuHienThi.selectedSegmentIndex = cd.kieuHienThi.rawValue
        danhSachCumTu = cd.danhSachCumTuLocBo
        chonSoCotXuat.selectedSegmentIndex = max(0, min(3, cd.soCotXuatAnh - 1))
        capNhatHienThiGeminiKey(tu: cd)
        napCauHinhKhoAnh()
        bangCumTu.reloadData()
        capNhatThongBaoHeThong()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Cài đặt"
        view.backgroundColor = BangMauBCTD.nenTrang
        chonKieuHienThi.addTarget(self, action: #selector(thayDoiTuyChonHienThi), for: .valueChanged)
        chonSoCotXuat.addTarget(self, action: #selector(thayDoiTuyChonHienThi), for: .valueChanged)
        [oNhapGeminiKey, oNhapGeminiKey2, oNhapGeminiKey3].forEach { tf in
            tf.addTarget(self, action: #selector(dangGoGeminiKey), for: .editingChanged)
            tf.addTarget(self, action: #selector(thayDoiGeminiKey), for: .editingDidEnd)
        }

        let nutLuu = UIBarButtonItem(
            title: "Lưu",
            style: .done,
            target: self,
            action: #selector(luuCaiDat)
        )
        navigationItem.rightBarButtonItem = nutLuu

        let cd = KhoDuLieu.dungChung.caiDat
        chonKieuHienThi.selectedSegmentIndex = cd.kieuHienThi.rawValue
        danhSachCumTu = cd.danhSachCumTuLocBo
        let chiSoCot = max(0, min(3, cd.soCotXuatAnh - 1))
        chonSoCotXuat.selectedSegmentIndex = chiSoCot

        taoGiaoDien()
        capNhatHienThiGeminiKey(tu: cd)
        napCauHinhKhoAnh()
        capNhatThongBaoHeThong()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        dongBoTamCaiDat()
        khiThayDoiCaiDat?()
    }

    private func capNhatHienThiGeminiKey(tu cd: CaiDatDMX, giuNguyenONhap: Bool = false) {
        let key1 = cd.geminiApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let key2 = cd.geminiApiKey2.trimmingCharacters(in: .whitespacesAndNewlines)
        let key3 = cd.geminiApiKey3.trimmingCharacters(in: .whitespacesAndNewlines)

        if !giuNguyenONhap {
            if !oNhapGeminiKey.isFirstResponder {
                oNhapGeminiKey.text = (key1.isEmpty || key1 == CaiDatDMX.geminiKeyMacDinh) ? "" : key1
            }
            if !oNhapGeminiKey2.isFirstResponder {
                oNhapGeminiKey2.text = key2
            }
            if !oNhapGeminiKey3.isFirstResponder {
                oNhapGeminiKey3.text = key3
            }
        }

        let dsKeyNhap = cd.danhSachKeyNguoiDungNhap
        if dsKeyNhap.isEmpty {
            nhanTrangThaiGeminiKey.text = "🔑 Chưa nhập Gemini API Key (nhập Key cá nhân bên dưới để bật quét/phân tích AI)"
            nhanTrangThaiGeminiKey.textColor = BangMauBCTD.chuMo
        } else {
            let tomTat = dsKeyNhap.enumerated().map { "Key \($0.offset + 1) (...\(String($0.element.suffix(4))))" }.joined(separator: " · ")
            nhanTrangThaiGeminiKey.text = "🔑 Đang dùng đúng \(dsKeyNhap.count) Key Gemini Flash: \(tomTat)"
            nhanTrangThaiGeminiKey.textColor = BangMauBCTD.xanhChuDaoDam
        }
    }

    private func capNhatThongBaoHeThong() {
        let ten = DichVuDongBo.dungChung.tenDangNhap.isEmpty ? "Chưa đăng nhập" : DichVuDongBo.dungChung.tenDangNhap
        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        nhanHopThuThongBao.text = "📩 Hệ thống ĐMX (\(ngayStr)): Dữ liệu và cài đặt của tài khoản \(ten) được đồng bộ đám mây tự động."
    }

    @objc private func thayDoiTuyChonHienThi() {
        dongBoTamCaiDat()
        khiThayDoiCaiDat?()
    }

    @objc private func dangGoGeminiKey() {
        dongBoTamCaiDat()
        capNhatHienThiGeminiKey(tu: KhoDuLieu.dungChung.caiDat, giuNguyenONhap: true)
    }

    @objc private func thayDoiGeminiKey() {
        dongBoTamCaiDat()
        capNhatHienThiGeminiKey(tu: KhoDuLieu.dungChung.caiDat)
        khiThayDoiCaiDat?()
    }

    @objc private func bamLuuGeminiKey() {
        [oNhapGeminiKey, oNhapGeminiKey2, oNhapGeminiKey3].forEach { $0.resignFirstResponder() }
        dongBoTamCaiDat()
        let cd = KhoDuLieu.dungChung.caiDat
        capNhatHienThiGeminiKey(tu: cd)
        khiThayDoiCaiDat?()
        let dsKeyNhap = cd.danhSachKeyNguoiDungNhap
        if dsKeyNhap.isEmpty {
            hienThongBao(
                tieuDe: "⚠️ Chưa có Gemini API Key",
                noiDung: "Bạn đã xóa hết Key Gemini. Hãy nhập ít nhất 1 API Key cá nhân (từ Google AI Studio) nếu muốn dùng tính năng quét ảnh & phân tích AI."
            )
        } else {
            let chiTiet = dsKeyNhap.enumerated().map { "• Key \($0.offset + 1): ...\(String($0.element.suffix(6)))" }.joined(separator: "\n")
            hienThongBao(
                tieuDe: "✅ Đã lưu \(dsKeyNhap.count) API Key Gemini Flash",
                noiDung: "Hệ thống sẽ chạy đúng \(dsKeyNhap.count) Key đã nhập:\n\(chiTiet)"
            )
        }
    }

    @objc private func bamDungKeyCoSan() {
        [oNhapGeminiKey, oNhapGeminiKey2, oNhapGeminiKey3].forEach {
            $0.text = ""
            $0.resignFirstResponder()
        }
        dongBoTamCaiDat()
        capNhatHienThiGeminiKey(tu: KhoDuLieu.dungChung.caiDat)
        khiThayDoiCaiDat?()
        hienThongBao(
            tieuDe: "✅ Đã xóa Key Gemini",
            noiDung: "Đã xóa các API Key đang lưu trong Cài đặt. Nhập Key mới từ Google AI Studio khi cần dùng AI."
        )
    }

    @objc private func bamKiemTraGeminiKey() {
        [oNhapGeminiKey, oNhapGeminiKey2, oNhapGeminiKey3].forEach { $0.resignFirstResponder() }
        dongBoTamCaiDat()
        let cd = KhoDuLieu.dungChung.caiDat
        capNhatHienThiGeminiKey(tu: cd)
        let dsKey = cd.danhSachGeminiApiKeyHieuLuc
        let keyKiemTra = dsKey.first ?? cd.geminiApiKeyHieuLuc
        nutKiemTraGeminiKey.isEnabled = false
        nutKiemTraGeminiKey.setTitle("⏳ Đang kiểm tra...", for: .normal)
        DichVuGeminiAI.dungChung.kiemTraVaDungThuKey(apiKey: keyKiemTra, model: "gemini-3.5-flash") { [weak self] kq in
            guard let self else { return }
            self.nutKiemTraGeminiKey.isEnabled = true
            self.nutKiemTraGeminiKey.setTitle("⚡ Kiểm tra Key", for: .normal)
            switch kq {
            case .success(let info):
                self.hienThongBao(
                    tieuDe: "✅ Kết nối Gemini Flash thành công",
                    noiDung: "Số Key đang kích hoạt: \(dsKey.count) Key\nModel: \(info.modelThanhCong)\nPhản hồi: \(info.phanHoiMau)"
                )
            case .failure(let loi):
                self.hienThongBao(
                    tieuDe: "⚠️ Không kết nối được Key",
                    noiDung: loi.localizedDescription
                )
            }
        }
    }

    @objc private func bamDongBoDamMayNgay() {
        DichVuDongBo.dungChung.taiDuLieu()
        hienThongBao(tieuDe: "🔄 Đang đồng bộ", noiDung: "Đã gửi yêu cầu đồng bộ dữ liệu mới nhất từ đám mây.")
    }

    private func hienThongBao(tieuDe: String, noiDung: String) {
        let tb = UIAlertController(title: tieuDe, message: noiDung, preferredStyle: .alert)
        tb.addAction(UIAlertAction(title: "Đóng", style: .default))
        present(tb, animated: true)
    }

    private func dongBoTamCaiDat() {
        if let dangGo = oNhapCumTu.text?.trimmingCharacters(in: .whitespacesAndNewlines), !dangGo.isEmpty {
            if !danhSachCumTu.contains(where: { $0.caseInsensitiveCompare(dangGo) == .orderedSame }) {
                danhSachCumTu.insert(dangGo, at: 0)
            }
            oNhapCumTu.text = ""
        }

        let kieu = KieuHienThiBaoCao(rawValue: chonKieuHienThi.selectedSegmentIndex) ?? .bangChiTiet
        let soCot = chonSoCotXuat.selectedSegmentIndex + 1
        let keyNhap1 = (oNhapGeminiKey.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let keyNhap2 = (oNhapGeminiKey2.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let keyNhap3 = (oNhapGeminiKey3.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        var moi = KhoDuLieu.dungChung.caiDat
        moi.phuongPhapQuetThiDua = .gemini
        moi.kieuHienThi = kieu
        moi.danhSachCumTuLocBo = danhSachCumTu
        moi.soCotXuatAnh = soCot
        moi.geminiApiKey = keyNhap1.isEmpty ? CaiDatDMX.geminiKeyMacDinh : keyNhap1
        moi.geminiApiKey2 = keyNhap2
        moi.geminiApiKey3 = keyNhap3
        moi.geminiModel = CaiDatDMX.geminiModelMacDinh
        moi.dungGeminiQuetAnh = true
        moi.giaoDienHienThi = BangMauBCTD.giaoDienHienTai.rawValue
        KhoDuLieu.dungChung.luuCaiDat(moi)
    }

    private func taoGiaoDien() {
        let cuon = UIScrollView()
        cuon.alwaysBounceVertical = true
        cuon.keyboardDismissMode = .interactive
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        let nganTong = UIStackView()
        nganTong.axis = .vertical
        nganTong.spacing = 10
        nganTong.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(nganTong)

        // 1. HỘP THƯ & ĐỒNG BỘ
        let tieuDeHopThu = taoTieuDeNhom("📬 HỘP THƯ & THÔNG BÁO HỆ THỐNG")
        let khungHopThu = UIView()
        khungHopThu.backgroundColor = BangMauBCTD.nenThe
        khungHopThu.layer.cornerRadius = 12
        khungHopThu.layer.borderWidth = 1
        khungHopThu.layer.borderColor = BangMauBCTD.vienThe.cgColor

        nhanHopThuThongBao.font = .systemFont(ofSize: 13, weight: .medium)
        nhanHopThuThongBao.textColor = BangMauBCTD.chuChinh
        nhanHopThuThongBao.numberOfLines = 0
        nhanHopThuThongBao.lineBreakMode = .byWordWrapping
        nhanHopThuThongBao.adjustsFontSizeToFitWidth = false

        nutDongBoNgay.setTitle("🔄 Đồng bộ dữ liệu đám mây ngay", for: .normal)
        nutDongBoNgay.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutDongBoNgay.titleLabel?.numberOfLines = 0
        nutDongBoNgay.titleLabel?.lineBreakMode = .byWordWrapping
        nutDongBoNgay.titleLabel?.adjustsFontSizeToFitWidth = false
        nutDongBoNgay.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutDongBoNgay.tintColor = BangMauBCTD.xanhChuDaoDam
        nutDongBoNgay.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutDongBoNgay.layer.cornerRadius = 9
        nutDongBoNgay.layer.borderWidth = 1
        nutDongBoNgay.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutDongBoNgay.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutDongBoNgay.addTarget(self, action: #selector(bamDongBoDamMayNgay), for: .touchUpInside)

        let nganHopThu = UIStackView(arrangedSubviews: [nhanHopThuThongBao, nutDongBoNgay])
        nganHopThu.axis = .vertical
        nganHopThu.spacing = 8
        nganHopThu.translatesAutoresizingMaskIntoConstraints = false
        khungHopThu.addSubview(nganHopThu)

        // 0. CHỌN GIAO DIỆN HIỂN THỊ (Sáng / Tối Neon)
        let tieuDeGiaoDien = taoTieuDeNhom("CHỌN GIAO DIỆN HIỂN THỊ")
        let nganChonGiaoDien = taoKhoiChonGiaoDien()

        let tieuDeKieu = taoTieuDeNhom("QUÉT ẢNH & KIỂU HIỂN THỊ")
        let khungKieu = UIView()
        khungKieu.backgroundColor = BangMauBCTD.nenThe
        khungKieu.layer.cornerRadius = 12
        khungKieu.layer.borderWidth = 1
        khungKieu.layer.borderColor = BangMauBCTD.vienThe.cgColor

        // Cài đặt quét ảnh gọn gàng: chỉ hiển thị 1 thông báo đang quét với Gemini
        let khungThongBaoGemini = UIView()
        khungThongBaoGemini.backgroundColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.10)
        khungThongBaoGemini.layer.cornerRadius = 10
        khungThongBaoGemini.layer.borderWidth = 1
        khungThongBaoGemini.layer.borderColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.32).cgColor

        let nhanThongBaoQuetGemini = UILabel()
        nhanThongBaoQuetGemini.text = "✨ Đang quét ảnh với Gemini"
        nhanThongBaoQuetGemini.font = .systemFont(ofSize: 13.5, weight: .bold)
        nhanThongBaoQuetGemini.textColor = BangMauBCTD.xanhLaDam
        nhanThongBaoQuetGemini.numberOfLines = 0
        nhanThongBaoQuetGemini.translatesAutoresizingMaskIntoConstraints = false
        khungThongBaoGemini.addSubview(nhanThongBaoQuetGemini)

        // Khối cấu hình API Key Gemini Flash
        let khungGemini = UIView()
        khungGemini.backgroundColor = BangMauBCTD.nenThePhu
        khungGemini.layer.cornerRadius = 10
        khungGemini.layer.borderWidth = 1
        khungGemini.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let nhanTieuDeGemini = UILabel()
        nhanTieuDeGemini.text = "🤖 3 API Key Gemini (nên thuộc 3 project khác nhau):"
        nhanTieuDeGemini.font = .systemFont(ofSize: 12.5, weight: .bold)
        nhanTieuDeGemini.textColor = BangMauBCTD.chuChinh
        nhanTieuDeGemini.numberOfLines = 0

        nhanTrangThaiGeminiKey.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTrangThaiGeminiKey.numberOfLines = 0

        let cacONhap: [(UITextField, String)] = [
            (oNhapGeminiKey, "🔑 Key 1: Nhập Gemini API Key 1"),
            (oNhapGeminiKey2, "🔑 Key 2: Nhập Gemini API Key 2 (tùy chọn)"),
            (oNhapGeminiKey3, "🔑 Key 3: Nhập Gemini API Key 3 (tùy chọn)")
        ]
        for (tf, ph) in cacONhap {
            BangMauBCTD.apDungONhap(tf, placeholder: ph)
            tf.font = .systemFont(ofSize: 12.5)
            tf.isSecureTextEntry = true
            tf.textContentType = .password
            tf.clearButtonMode = .whileEditing
            tf.autocapitalizationType = .none
            tf.autocorrectionType = .no
            tf.returnKeyType = .done
            tf.delegate = self
        }

        nutLuuGeminiKey.setTitle("💾 Lưu Key", for: .normal)
        nutLuuGeminiKey.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutLuuGeminiKey.backgroundColor = BangMauBCTD.laToiNeon ? BangMauBCTD.xanhDatPill : BangMauBCTD.xanhLaDam
        nutLuuGeminiKey.setTitleColor(BangMauBCTD.laToiNeon ? BangMauBCTD.xanhDatChu : .white, for: .normal)
        nutLuuGeminiKey.layer.cornerRadius = 8
        nutLuuGeminiKey.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        nutLuuGeminiKey.addTarget(self, action: #selector(bamLuuGeminiKey), for: .touchUpInside)

        nutDungKeyCoSan.setTitle("🗑️ Xóa Key", for: .normal)
        nutDungKeyCoSan.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutDungKeyCoSan.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutDungKeyCoSan.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutDungKeyCoSan.layer.cornerRadius = 8
        nutDungKeyCoSan.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        nutDungKeyCoSan.addTarget(self, action: #selector(bamDungKeyCoSan), for: .touchUpInside)

        nutKiemTraGeminiKey.setTitle("⚡ Kiểm tra Key", for: .normal)
        nutKiemTraGeminiKey.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutKiemTraGeminiKey.backgroundColor = BangMauBCTD.xanhChuDao
        nutKiemTraGeminiKey.setTitleColor(.white, for: .normal)
        nutKiemTraGeminiKey.layer.cornerRadius = 8
        nutKiemTraGeminiKey.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        nutKiemTraGeminiKey.addTarget(self, action: #selector(bamKiemTraGeminiKey), for: .touchUpInside)

        let hangNutGemini = UIStackView(arrangedSubviews: [nutLuuGeminiKey, nutDungKeyCoSan, nutKiemTraGeminiKey])
        hangNutGemini.axis = .horizontal
        hangNutGemini.spacing = 6
        hangNutGemini.distribution = .fillProportionally

        let nganGemini = UIStackView(arrangedSubviews: [
            nhanTieuDeGemini,
            nhanTrangThaiGeminiKey,
            oNhapGeminiKey,
            oNhapGeminiKey2,
            oNhapGeminiKey3,
            hangNutGemini
        ])
        nganGemini.axis = .vertical
        nganGemini.spacing = 6
        nganGemini.translatesAutoresizingMaskIntoConstraints = false
        khungGemini.addSubview(nganGemini)

        let nhanMoTaKieu = UILabel()
        nhanMoTaKieu.text = "Chọn 1 trong 2 mẫu hiển thị trên màn hình và khi xuất ảnh:"
        nhanMoTaKieu.font = .systemFont(ofSize: 13)
        nhanMoTaKieu.textColor = BangMauBCTD.chuPhu
        nhanMoTaKieu.numberOfLines = 0
        nhanMoTaKieu.lineBreakMode = .byWordWrapping
        nhanMoTaKieu.adjustsFontSizeToFitWidth = false

        let nhanMoTaCot = UILabel()
        nhanMoTaCot.text = "Số cột khi xuất ảnh (áp dụng cho mẫu Thẻ tiến độ):"
        nhanMoTaCot.font = .systemFont(ofSize: 13)
        nhanMoTaCot.textColor = BangMauBCTD.chuPhu
        nhanMoTaCot.numberOfLines = 0
        nhanMoTaCot.lineBreakMode = .byWordWrapping
        nhanMoTaCot.adjustsFontSizeToFitWidth = false

        [chonKieuHienThi, chonSoCotXuat, chonKhoAnh].forEach { seg in
            seg.backgroundColor = BangMauBCTD.nenThePhu
            seg.selectedSegmentTintColor = BangMauBCTD.vangSang
            seg.setTitleTextAttributes([
                .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold),
                .foregroundColor: BangMauBCTD.chuPhu
            ], for: .normal)
            seg.setTitleTextAttributes([
                .font: UIFont.systemFont(ofSize: 11.5, weight: .bold),
                .foregroundColor: BangMauBCTD.chuTrenNenVang
            ], for: .selected)
            seg.damBaoHienThiDayDuText()
        }

        let nganKieu = UIStackView(arrangedSubviews: [
            khungThongBaoGemini,
            khungGemini,
            nhanMoTaKieu,
            chonKieuHienThi,
            nhanMoTaCot,
            chonSoCotXuat
        ])
        nganKieu.axis = .vertical
        nganKieu.spacing = 8
        nganKieu.translatesAutoresizingMaskIntoConstraints = false
        khungKieu.addSubview(nganKieu)

        // KHO ẢNH BÁO CÁO (chuyển từ Tab Báo cáo sang Tab Cài đặt)
        let tieuDeKhoAnh = taoTieuDeNhom("☁️ CÀI ĐẶT KHO ẢNH BÁO CÁO")
        let khungKhoAnh = UIView()
        khungKhoAnh.backgroundColor = BangMauBCTD.nenThe
        khungKhoAnh.layer.cornerRadius = 12
        khungKhoAnh.layer.borderWidth = 1
        khungKhoAnh.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let nhanMoTaKhoAnhVPS = UILabel()
        nhanMoTaKhoAnhVPS.text = "🖥️ Ảnh báo cáo Bot LINE hiện được dựng tự động trực tiếp trên VPS từ dữ liệu đã đồng bộ (không cần tải ảnh từ ứng dụng). Tùy chọn kho ảnh dự phòng:"
        nhanMoTaKhoAnhVPS.font = .systemFont(ofSize: 12.5, weight: .medium)
        nhanMoTaKhoAnhVPS.textColor = BangMauBCTD.chuPhu
        nhanMoTaKhoAnhVPS.numberOfLines = 0
        nhanMoTaKhoAnhVPS.lineBreakMode = .byWordWrapping

        chonKhoAnh.addTarget(self, action: #selector(doiKhoAnh), for: .valueChanged)

        nganCauHinhApiKey.axis = .vertical
        nganCauHinhApiKey.spacing = 7
        let lbApiImgBB = UILabel()
        lbApiImgBB.text = "⚡ API Key ImgBB (lấy miễn phí tại api.imgbb.com):"
        lbApiImgBB.font = .systemFont(ofSize: 12.5)
        lbApiImgBB.textColor = BangMauBCTD.chuPhu
        lbApiImgBB.numberOfLines = 0
        cauHinhOKhoAnh(oApiKeyImgBB, goiY: "Nhập API Key ImgBB", baoMat: true)
        nganCauHinhApiKey.addArrangedSubview(lbApiImgBB)
        nganCauHinhApiKey.addArrangedSubview(oApiKeyImgBB)

        nganCauHinhDrive.axis = .vertical
        nganCauHinhDrive.spacing = 7
        let lbDrive1 = UILabel()
        lbDrive1.text = "⚡ Google Drive API v3 (OAuth):"
        lbDrive1.font = .systemFont(ofSize: 12.5)
        lbDrive1.textColor = BangMauBCTD.chuPhu
        lbDrive1.numberOfLines = 0
        cauHinhOKhoAnh(oDriveClientId, goiY: "Google OAuth Client ID (trống nếu dùng ya29...)")
        cauHinhOKhoAnh(oDriveClientSecret, goiY: "Google OAuth Client Secret", baoMat: true)
        cauHinhOKhoAnh(oDriveRefreshToken, goiY: "Google OAuth Refresh Token (1//...) hoặc Access Token", baoMat: true)
        let lbDrive2 = UILabel()
        lbDrive2.text = "🌐 Hoặc Google Apps Script Web App:"
        lbDrive2.font = .systemFont(ofSize: 12.5)
        lbDrive2.textColor = BangMauBCTD.chuPhu
        lbDrive2.numberOfLines = 0
        cauHinhOKhoAnh(oURLAppsScript, goiY: "URL Google Apps Script Web App")
        cauHinhOKhoAnh(oKhoaDrive, goiY: "Khóa bí mật Apps Script", baoMat: true)
        cauHinhOKhoAnh(oFolderId, goiY: "ID thư mục Google Drive")
        [lbDrive1, oDriveClientId, oDriveClientSecret, oDriveRefreshToken, lbDrive2, oURLAppsScript, oKhoaDrive, oFolderId].forEach {
            nganCauHinhDrive.addArrangedSubview($0)
        }

        let nutLuuKhoAnh = UIButton(type: .system)
        nutLuuKhoAnh.setTitle("💾 Lưu cấu hình kho ảnh", for: .normal)
        nutLuuKhoAnh.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutLuuKhoAnh.backgroundColor = BangMauBCTD.xanhChuDao
        nutLuuKhoAnh.setTitleColor(.white, for: .normal)
        nutLuuKhoAnh.layer.cornerRadius = 9
        nutLuuKhoAnh.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutLuuKhoAnh.addTarget(self, action: #selector(luuCauHinhKhoAnh), for: .touchUpInside)

        nhanTrangThaiKhoAnh.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nhanTrangThaiKhoAnh.textColor = BangMauBCTD.xanhLaDam
        nhanTrangThaiKhoAnh.numberOfLines = 0

        let nganKhoAnh = UIStackView(arrangedSubviews: [
            nhanMoTaKhoAnhVPS,
            chonKhoAnh,
            nganCauHinhApiKey,
            nganCauHinhDrive,
            nutLuuKhoAnh,
            nhanTrangThaiKhoAnh
        ])
        nganKhoAnh.axis = .vertical
        nganKhoAnh.spacing = 8
        nganKhoAnh.translatesAutoresizingMaskIntoConstraints = false
        khungKhoAnh.addSubview(nganKhoAnh)

        let tieuDeLoc = taoTieuDeNhom("CỤM TỪ LỌC BỎ TRONG TẤT CẢ NGÀNH HÀNG")
        let khungLoc = UIView()
        khungLoc.backgroundColor = BangMauBCTD.nenThe
        khungLoc.layer.cornerRadius = 12
        khungLoc.layer.borderWidth = 1
        khungLoc.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungLoc.clipsToBounds = true

        oNhapCumTu.placeholder = "Nhập cụm từ muốn lọc bỏ (VD: 275 Quang Trung)"
        oNhapCumTu.borderStyle = .roundedRect
        oNhapCumTu.font = .systemFont(ofSize: 14)
        oNhapCumTu.clearButtonMode = .whileEditing
        oNhapCumTu.returnKeyType = .done
        oNhapCumTu.delegate = self

        let nutThem = UIButton(type: .system)
        nutThem.setTitle(" + Thêm ", for: .normal)
        nutThem.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutThem.titleLabel?.numberOfLines = 0
        nutThem.titleLabel?.lineBreakMode = .byWordWrapping
        nutThem.titleLabel?.adjustsFontSizeToFitWidth = false
        nutThem.backgroundColor = BangMauBCTD.xanhChuDao
        nutThem.tintColor = .white
        nutThem.layer.cornerRadius = 8
        nutThem.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        nutThem.addTarget(self, action: #selector(bamThemCumTu), for: .touchUpInside)
        nutThem.setContentHuggingPriority(.required, for: .horizontal)

        let hangNhap = UIStackView(arrangedSubviews: [oNhapCumTu, nutThem])
        hangNhap.axis = .horizontal
        hangNhap.spacing = 8

        let vachNgan = UIView()
        vachNgan.backgroundColor = BangMauBCTD.vienThe

        bangCumTu.dataSource = self
        bangCumTu.delegate = self
        bangCumTu.rowHeight = UITableView.automaticDimension
        bangCumTu.estimatedRowHeight = 44
        bangCumTu.backgroundColor = .clear
        bangCumTu.separatorInset = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)

        [hangNhap, vachNgan, bangCumTu].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            khungLoc.addSubview($0)
        }

        [
            tieuDeGiaoDien, nganChonGiaoDien,
            tieuDeKieu, khungKieu,
            tieuDeKhoAnh, khungKhoAnh,
            tieuDeLoc, khungLoc,
            tieuDeHopThu, khungHopThu
        ].forEach {
            nganTong.addArrangedSubview($0)
        }

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            nganTong.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 10),
            nganTong.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 14),
            nganTong.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -14),
            nganTong.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -16),
            nganTong.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -28),

            nhanThongBaoQuetGemini.topAnchor.constraint(equalTo: khungThongBaoGemini.topAnchor, constant: 10),
            nhanThongBaoQuetGemini.leadingAnchor.constraint(equalTo: khungThongBaoGemini.leadingAnchor, constant: 12),
            nhanThongBaoQuetGemini.trailingAnchor.constraint(equalTo: khungThongBaoGemini.trailingAnchor, constant: -12),
            nhanThongBaoQuetGemini.bottomAnchor.constraint(equalTo: khungThongBaoGemini.bottomAnchor, constant: -10),

            nganHopThu.topAnchor.constraint(equalTo: khungHopThu.topAnchor, constant: 10),
            nganHopThu.leadingAnchor.constraint(equalTo: khungHopThu.leadingAnchor, constant: 12),
            nganHopThu.trailingAnchor.constraint(equalTo: khungHopThu.trailingAnchor, constant: -12),
            nganHopThu.bottomAnchor.constraint(equalTo: khungHopThu.bottomAnchor, constant: -10),

            nganGemini.topAnchor.constraint(equalTo: khungGemini.topAnchor, constant: 10),
            nganGemini.leadingAnchor.constraint(equalTo: khungGemini.leadingAnchor, constant: 10),
            nganGemini.trailingAnchor.constraint(equalTo: khungGemini.trailingAnchor, constant: -10),
            nganGemini.bottomAnchor.constraint(equalTo: khungGemini.bottomAnchor, constant: -10),

            nganKieu.topAnchor.constraint(equalTo: khungKieu.topAnchor, constant: 10),
            nganKieu.leadingAnchor.constraint(equalTo: khungKieu.leadingAnchor, constant: 12),
            nganKieu.trailingAnchor.constraint(equalTo: khungKieu.trailingAnchor, constant: -12),
            nganKieu.bottomAnchor.constraint(equalTo: khungKieu.bottomAnchor, constant: -10),

            nganKhoAnh.topAnchor.constraint(equalTo: khungKhoAnh.topAnchor, constant: 10),
            nganKhoAnh.leadingAnchor.constraint(equalTo: khungKhoAnh.leadingAnchor, constant: 12),
            nganKhoAnh.trailingAnchor.constraint(equalTo: khungKhoAnh.trailingAnchor, constant: -12),
            nganKhoAnh.bottomAnchor.constraint(equalTo: khungKhoAnh.bottomAnchor, constant: -10),

            hangNhap.topAnchor.constraint(equalTo: khungLoc.topAnchor, constant: 10),
            hangNhap.leadingAnchor.constraint(equalTo: khungLoc.leadingAnchor, constant: 12),
            hangNhap.trailingAnchor.constraint(equalTo: khungLoc.trailingAnchor, constant: -12),

            vachNgan.topAnchor.constraint(equalTo: hangNhap.bottomAnchor, constant: 10),
            vachNgan.leadingAnchor.constraint(equalTo: khungLoc.leadingAnchor),
            vachNgan.trailingAnchor.constraint(equalTo: khungLoc.trailingAnchor),
            vachNgan.heightAnchor.constraint(equalToConstant: 0.5),

            bangCumTu.topAnchor.constraint(equalTo: vachNgan.bottomAnchor),
            bangCumTu.leadingAnchor.constraint(equalTo: khungLoc.leadingAnchor),
            bangCumTu.trailingAnchor.constraint(equalTo: khungLoc.trailingAnchor),
            bangCumTu.bottomAnchor.constraint(equalTo: khungLoc.bottomAnchor),
            bangCumTu.heightAnchor.constraint(equalToConstant: 210)
        ])
    }

    private func taoKhoiChonGiaoDien() -> UIStackView {
        theChonGiaoDien.removeAll()
        let ngan = UIStackView()
        ngan.axis = .vertical
        ngan.spacing = 10
        for gd in GiaoDienHienThi.allCases {
            let the = taoTheGiaoDien(gd)
            theChonGiaoDien[gd] = the
            ngan.addArrangedSubview(the)
        }
        capNhatTrangThaiTheGiaoDien()
        return ngan
    }

    private func taoTheGiaoDien(_ giaoDien: GiaoDienHienThi) -> UIControl {
        let the = UIControl()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 13
        the.layer.borderWidth = 1.5
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true
        the.tag = (giaoDien == .toiNeon) ? 1 : 0
        the.addTarget(self, action: #selector(bamChonGiaoDien(_:)), for: .touchUpInside)

        let xemTruoc = taoHinhXemTruocGiaoDien(giaoDien)
        xemTruoc.isUserInteractionEnabled = false

        let lbTen = UILabel()
        lbTen.text = giaoDien.tieuDe
        lbTen.font = .systemFont(ofSize: 15, weight: .bold)
        lbTen.textColor = BangMauBCTD.chuChinh
        lbTen.numberOfLines = 1

        let lbMoTa = UILabel()
        lbMoTa.text = giaoDien.moTa
        lbMoTa.font = .systemFont(ofSize: 12.5, weight: .regular)
        lbMoTa.textColor = BangMauBCTD.chuPhu
        lbMoTa.numberOfLines = 0
        lbMoTa.lineBreakMode = .byWordWrapping

        let nganChu = UIStackView(arrangedSubviews: [lbTen, lbMoTa])
        nganChu.axis = .vertical
        nganChu.spacing = 3
        nganChu.isUserInteractionEnabled = false

        let hang = UIStackView(arrangedSubviews: [xemTruoc, nganChu])
        hang.axis = .horizontal
        hang.spacing = 12
        hang.alignment = .center
        hang.isUserInteractionEnabled = false
        hang.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: the.topAnchor, constant: 12),
            hang.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 12),
            hang.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -12),
            hang.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -12)
        ])
        return the
    }

    private func taoHinhXemTruocGiaoDien(_ giaoDien: GiaoDienHienThi) -> UIView {
        BangMauBCTD.taoAnhXemTruocGiaoDien(giaoDien)
    }

    @objc private func bamChonGiaoDien(_ sender: UIControl) {
        let moi: GiaoDienHienThi = (sender.tag == 1) ? .toiNeon : .sang
        guard moi != BangMauBCTD.giaoDienHienTai else { return }
        BangMauBCTD.giaoDienHienTai = moi
        dongBoTamCaiDat()
        capNhatTrangThaiTheGiaoDien()
        let rung = UIImpactFeedbackGenerator(style: .light)
        rung.impactOccurred()
        (UIApplication.shared.delegate as? UyQuyenUngDung)?.apDungGiaoDien(giuMuc: .caiDat)
    }

    private func capNhatTrangThaiTheGiaoDien() {
        let dangChon = BangMauBCTD.giaoDienHienTai
        for (gd, the) in theChonGiaoDien {
            let active = (gd == dangChon)
            the.layer.borderWidth = active ? 2.0 : 1.0
            the.layer.borderColor = (active ? BangMauBCTD.vangChuDao : BangMauBCTD.vienThe).cgColor
            the.backgroundColor = active ? BangMauBCTD.nenThePhu : BangMauBCTD.nenThe
        }
    }

    private func cauHinhOKhoAnh(_ o: UITextField, goiY: String, baoMat: Bool = false) {
        o.placeholder = goiY
        o.font = .systemFont(ofSize: 13)
        o.textColor = BangMauBCTD.chuChinh
        o.backgroundColor = BangMauBCTD.nenThePhu
        o.layer.cornerRadius = 8
        o.layer.borderWidth = 1
        o.layer.borderColor = BangMauBCTD.vienDam.cgColor
        o.isSecureTextEntry = baoMat
        o.autocapitalizationType = .none
        o.autocorrectionType = .no
        o.clearButtonMode = .whileEditing
        o.returnKeyType = .done
        o.delegate = self
        o.heightAnchor.constraint(equalToConstant: 40).isActive = true
        let dem = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 1))
        o.leftView = dem
        o.leftViewMode = .always
    }

    private func khoDangChonTrenGiaoDien() -> KhoAnhBaoCaoBot {
        let tatCa = KhoAnhBaoCaoBot.allCases
        let idx = chonKhoAnh.selectedSegmentIndex
        guard tatCa.indices.contains(idx) else { return .supabase }
        return tatCa[idx]
    }

    private func docCauHinhKhoAnhTuCacO() -> CauHinhKhoAnhBaoCaoBot {
        var cfg = DichVuAnhBaoCaoBot.dungChung.cauHinh
        cfg.kho = khoDangChonTrenGiaoDien()
        cfg.apiKeyImgBB = (oApiKeyImgBB.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.driveClientId = (oDriveClientId.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.driveClientSecret = (oDriveClientSecret.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.driveRefreshToken = (oDriveRefreshToken.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.urlAppsScript = (oURLAppsScript.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.khoaBiMat = (oKhoaDrive.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        cfg.folderId = (oFolderId.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return cfg
    }

    @objc private func doiKhoAnh() {
        let kho = khoDangChonTrenGiaoDien()
        nganCauHinhApiKey.isHidden = kho != .apiKey
        nganCauHinhDrive.isHidden = kho != .googleDrive
        let cfg = docCauHinhKhoAnhTuCacO()
        if kho == .supabase || (kho == .apiKey && cfg.apiKeyDaSanSang) || (kho == .googleDrive && cfg.driveDaSanSang) {
            DichVuAnhBaoCaoBot.dungChung.cauHinh = cfg
        }
        capNhatNhanTrangThaiKhoAnh(cfg: DichVuAnhBaoCaoBot.dungChung.cauHinh)
    }

    @objc private func luuCauHinhKhoAnh() {
        let cfg = docCauHinhKhoAnhTuCacO()
        switch cfg.kho {
        case .supabase:
            break
        case .apiKey:
            if !cfg.apiKeyDaSanSang {
                hienThongBao(tieuDe: "Thiếu API Key", noiDung: "Vui lòng nhập API Key ImgBB trước khi lưu.")
                return
            }
        case .googleDrive:
            if !cfg.driveDaSanSang {
                hienThongBao(
                    tieuDe: "Thiếu thông tin Drive",
                    noiDung: "Google Drive cần nhập bộ OAuth (Client ID + Secret + Refresh Token) HOẶC bộ Apps Script (URL + Khóa bí mật + Folder ID)."
                )
                return
            }
        }
        DichVuAnhBaoCaoBot.dungChung.cauHinh = cfg
        capNhatNhanTrangThaiKhoAnh(cfg: cfg)
        view.endEditing(true)
        hienThongBao(tieuDe: "✅ Đã lưu kho ảnh", noiDung: "Đã lưu cấu hình kho ảnh: \(cfg.tenKhoHieuLuc). Ảnh báo cáo Bot LINE được dựng tự động trực tiếp trên VPS.")
    }

    private func capNhatNhanTrangThaiKhoAnh(cfg: CauHinhKhoAnhBaoCaoBot) {
        nhanTrangThaiKhoAnh.textColor = BangMauBCTD.xanhLaDam
        switch cfg.kho {
        case .supabase:
            nhanTrangThaiKhoAnh.text = "🟢 Kho đang dùng: Cloudflare R2 (ảnh Bot LINE do VPS tự dựng & đồng bộ)."
        case .apiKey:
            if cfg.apiKeyDaSanSang {
                nhanTrangThaiKhoAnh.text = "🟢 Kho đang dùng: API Key (ImgBB)."
            } else {
                nhanTrangThaiKhoAnh.textColor = .systemOrange
                nhanTrangThaiKhoAnh.text = "🟠 Đang chọn API Key (ImgBB) nhưng chưa nhập khóa."
            }
        case .googleDrive:
            if cfg.driveTrucTiepDaSanSang {
                nhanTrangThaiKhoAnh.text = "🟢 Kho đang dùng: Google Drive (API trực tiếp)."
            } else if cfg.driveAppsScriptDaSanSang {
                nhanTrangThaiKhoAnh.text = "🟢 Kho đang dùng: Google Drive (qua Apps Script)."
            } else {
                nhanTrangThaiKhoAnh.textColor = .systemOrange
                nhanTrangThaiKhoAnh.text = "🟠 Đang chọn Google Drive nhưng chưa đủ thông tin xác thực."
            }
        }
    }

    private func napCauHinhKhoAnh() {
        let cfg = DichVuAnhBaoCaoBot.dungChung.cauHinh
        if let idx = KhoAnhBaoCaoBot.allCases.firstIndex(of: cfg.kho) {
            chonKhoAnh.selectedSegmentIndex = idx
        } else {
            chonKhoAnh.selectedSegmentIndex = 0
        }
        oApiKeyImgBB.text = cfg.apiKeyImgBB
        oDriveClientId.text = cfg.driveClientId
        oDriveClientSecret.text = cfg.driveClientSecret
        oDriveRefreshToken.text = cfg.driveRefreshToken
        oURLAppsScript.text = cfg.urlAppsScript
        oKhoaDrive.text = cfg.khoaBiMat
        oFolderId.text = cfg.folderId
        let kho = khoDangChonTrenGiaoDien()
        nganCauHinhApiKey.isHidden = kho != .apiKey
        nganCauHinhDrive.isHidden = kho != .googleDrive
        capNhatNhanTrangThaiKhoAnh(cfg: cfg)
    }

    @objc private func bamThemCumTu() {
        let chu = oNhapCumTu.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !chu.isEmpty else { return }
        if !danhSachCumTu.contains(where: { $0.caseInsensitiveCompare(chu) == .orderedSame }) {
            danhSachCumTu.insert(chu, at: 0)
            bangCumTu.reloadData()
        }
        oNhapCumTu.text = ""
        dongBoTamCaiDat()
        khiThayDoiCaiDat?()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField === oNhapGeminiKey || textField === oNhapGeminiKey2 || textField === oNhapGeminiKey3 {
            textField.resignFirstResponder()
            thayDoiGeminiKey()
            return true
        }
        if textField === oNhapCumTu {
            bamThemCumTu()
        }
        textField.resignFirstResponder()
        return true
    }

    @objc private func luuCaiDat() {
        dongBoTamCaiDat()
        capNhatHienThiGeminiKey(tu: KhoDuLieu.dungChung.caiDat)
        khiThayDoiCaiDat?()
        navigationController?.popViewController(animated: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        max(1, danhSachCumTu.count)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ma = "CumTuLocCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: ma) ?? UITableViewCell(style: .value1, reuseIdentifier: ma)
        cell.backgroundColor = .clear
        cell.selectionStyle = .none
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.lineBreakMode = .byWordWrapping
        cell.textLabel?.adjustsFontSizeToFitWidth = false

        if danhSachCumTu.isEmpty {
            cell.textLabel?.text = "Chưa có cụm từ lọc bỏ nào"
            cell.textLabel?.textColor = BangMauBCTD.chuMo
            cell.textLabel?.font = .systemFont(ofSize: 13)
            cell.detailTextLabel?.text = nil
            cell.accessoryView = nil
        } else {
            let cumTu = danhSachCumTu[indexPath.row]
            cell.textLabel?.text = "\"\(cumTu)\""
            cell.textLabel?.textColor = BangMauBCTD.chuChinh
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .semibold)

            let nutXoa = UIButton(type: .system)
            nutXoa.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
            nutXoa.tintColor = BangMauBCTD.doYeuChu
            nutXoa.tag = indexPath.row
            nutXoa.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
            nutXoa.addTarget(self, action: #selector(xoaCumTuTai(_:)), for: .touchUpInside)
            cell.accessoryView = nutXoa
        }
        return cell
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard !danhSachCumTu.isEmpty else { return nil }
        let xoa = UIContextualAction(style: .destructive, title: "Xoá") { [weak self] _, _, hoanTat in
            self?.danhSachCumTu.remove(at: indexPath.row)
            self?.bangCumTu.reloadData()
            hoanTat(true)
        }
        return UISwipeActionsConfiguration(actions: [xoa])
    }

    @objc private func xoaCumTuTai(_ sender: UIButton) {
        let idx = sender.tag
        guard idx >= 0 && idx < danhSachCumTu.count else { return }
        danhSachCumTu.remove(at: idx)
        bangCumTu.reloadData()
        dongBoTamCaiDat()
        khiThayDoiCaiDat?()
    }

    private func taoTieuDeNhom(_ chu: String) -> UILabel {
        let nhan = UILabel()
        nhan.text = chu
        nhan.font = .systemFont(ofSize: 12.0, weight: .heavy)
        nhan.textColor = BangMauBCTD.xanhChuDaoDam
        nhan.numberOfLines = 0
        nhan.lineBreakMode = .byWordWrapping
        nhan.adjustsFontSizeToFitWidth = false
        return nhan
    }
}

// MARK: - Màn hình Quản trị Tài khoản (Dành cho Admin)

final class ManHinhQuanLyTaiKhoan: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private var danhSach: [ThongTinTaiKhoanDMX] = []
    private let nganTongQuan = UIStackView()
    private let nutThemTaiKhoan = UIButton(type: .system)
    private let bang = UITableView(frame: .zero, style: .grouped)
    private let vongQuay = UIActivityIndicatorView(style: .medium)
    private let nutDoiMatKhauCaNhan = UIButton(type: .system)
    private let oTongQuan = UITableViewCell(style: .default, reuseIdentifier: "TongQuanQuanTriCell")
    private let lamMoiKeo = UIRefreshControl()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Quản lý Tài khoản"
        view.backgroundColor = BangMauBCTD.nenTrang

        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(bamThemTaiKhoanMoi)),
            UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(taiDanhSach))
        ]

        taoGiaoDien()
        if DichVuDongBo.dungChung.laAdmin {
            capNhatTongQuan()
            taiDanhSach()
        } else {
            navigationItem.rightBarButtonItems = nil
            nutThemTaiKhoan.isHidden = true
            capNhatTongQuan()
        }
    }

    private func taoGiaoDien() {
        let khungDau = UIView()
        khungDau.backgroundColor = BangMauBCTD.nenThe
        khungDau.layer.cornerRadius = 12
        khungDau.layer.borderWidth = 1
        khungDau.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungDau.translatesAutoresizingMaskIntoConstraints = false

        nganTongQuan.axis = .vertical
        nganTongQuan.spacing = 6

        nutDoiMatKhauCaNhan.setTitle("🔑 Đổi mật khẩu", for: .normal)
        nutDoiMatKhauCaNhan.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutDoiMatKhauCaNhan.titleLabel?.numberOfLines = 1
        nutDoiMatKhauCaNhan.titleLabel?.adjustsFontSizeToFitWidth = true
        nutDoiMatKhauCaNhan.titleLabel?.minimumScaleFactor = 0.85
        nutDoiMatKhauCaNhan.layer.cornerRadius = 9
        nutDoiMatKhauCaNhan.layer.borderWidth = 1
        nutDoiMatKhauCaNhan.layer.borderColor = BangMauBCTD.vienThe.cgColor
        nutDoiMatKhauCaNhan.backgroundColor = BangMauBCTD.nenThePhu
        nutDoiMatKhauCaNhan.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutDoiMatKhauCaNhan.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutDoiMatKhauCaNhan.addTarget(self, action: #selector(bamDoiMatKhauCaNhan), for: .touchUpInside)

        nutThemTaiKhoan.setImage(UIImage(systemName: "person.badge.plus"), for: .normal)
        nutThemTaiKhoan.setTitle(" Thêm tài khoản mới", for: .normal)
        nutThemTaiKhoan.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutThemTaiKhoan.titleLabel?.numberOfLines = 0
        nutThemTaiKhoan.titleLabel?.lineBreakMode = .byWordWrapping
        nutThemTaiKhoan.titleLabel?.adjustsFontSizeToFitWidth = false
        nutThemTaiKhoan.backgroundColor = BangMauBCTD.xanhChuDao
        nutThemTaiKhoan.tintColor = .white
        nutThemTaiKhoan.setTitleColor(.white, for: .normal)
        nutThemTaiKhoan.layer.cornerRadius = 9
        nutThemTaiKhoan.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutThemTaiKhoan.addTarget(self, action: #selector(bamThemTaiKhoanMoi), for: .touchUpInside)

        let vachNut = UIView()
        vachNut.backgroundColor = BangMauBCTD.vienThe
        vachNut.heightAnchor.constraint(equalToConstant: 0.7).isActive = true

        let nganDau = UIStackView(arrangedSubviews: [nganTongQuan, vachNut, nutDoiMatKhauCaNhan, nutThemTaiKhoan, vongQuay])
        nganDau.axis = .vertical
        nganDau.spacing = 8
        nganDau.translatesAutoresizingMaskIntoConstraints = false
        khungDau.addSubview(nganDau)

        oTongQuan.backgroundColor = .clear
        oTongQuan.contentView.backgroundColor = .clear
        oTongQuan.selectionStyle = .none
        oTongQuan.contentView.addSubview(khungDau)

        NSLayoutConstraint.activate([
            khungDau.topAnchor.constraint(equalTo: oTongQuan.contentView.topAnchor, constant: 6),
            khungDau.leadingAnchor.constraint(equalTo: oTongQuan.contentView.leadingAnchor, constant: 14),
            khungDau.trailingAnchor.constraint(equalTo: oTongQuan.contentView.trailingAnchor, constant: -14),
            khungDau.bottomAnchor.constraint(equalTo: oTongQuan.contentView.bottomAnchor, constant: -4),

            nganDau.topAnchor.constraint(equalTo: khungDau.topAnchor, constant: 12),
            nganDau.leadingAnchor.constraint(equalTo: khungDau.leadingAnchor, constant: 12),
            nganDau.trailingAnchor.constraint(equalTo: khungDau.trailingAnchor, constant: -12),
            nganDau.bottomAnchor.constraint(equalTo: khungDau.bottomAnchor, constant: -12)
        ])

        bang.dataSource = self
        bang.delegate = self
        bang.backgroundColor = .clear
        bang.separatorStyle = .none
        bang.rowHeight = UITableView.automaticDimension
        bang.estimatedRowHeight = 176
        bang.tableHeaderView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 4))
        bang.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 18))
        if #available(iOS 15.0, *) {
            bang.sectionHeaderTopPadding = 6
        }
        bang.register(TaiKhoanQuanTriCell.self, forCellReuseIdentifier: TaiKhoanQuanTriCell.ma)

        if DichVuDongBo.dungChung.laAdmin {
            lamMoiKeo.addTarget(self, action: #selector(taiDanhSach), for: .valueChanged)
            bang.refreshControl = lamMoiKeo
        }

        bang.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bang)

        NSLayoutConstraint.activate([
            bang.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            bang.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bang.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bang.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func taoDongTongQuan(tieuDe: String, giaTri: String, noiBat: Bool = false, laPill: Bool = false) -> UIView {
        let lbTieuDe = UILabel()
        lbTieuDe.text = tieuDe
        lbTieuDe.font = .systemFont(ofSize: 13, weight: noiBat ? .bold : .semibold)
        lbTieuDe.textColor = noiBat ? BangMauBCTD.chuChinh : BangMauBCTD.chuPhu
        lbTieuDe.numberOfLines = 1
        lbTieuDe.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let lbGiaTri = UILabel()
        lbGiaTri.text = laPill ? "  \(giaTri)  " : giaTri
        lbGiaTri.font = .systemFont(ofSize: noiBat ? 13 : 12, weight: .bold)
        lbGiaTri.textAlignment = .right
        lbGiaTri.numberOfLines = 1
        lbGiaTri.setContentHuggingPriority(.required, for: .horizontal)
        lbGiaTri.setContentCompressionResistancePriority(.required, for: .horizontal)

        if laPill {
            lbGiaTri.backgroundColor = BangMauBCTD.tagNen
            lbGiaTri.textColor = BangMauBCTD.xanhChuDaoDam
            lbGiaTri.layer.cornerRadius = 6
            lbGiaTri.clipsToBounds = true
            lbGiaTri.textAlignment = .center
            lbGiaTri.heightAnchor.constraint(equalToConstant: 22).isActive = true
        } else {
            lbGiaTri.textColor = noiBat ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuChinh
        }

        let row = UIStackView(arrangedSubviews: [lbTieuDe, UIView(), lbGiaTri])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        return row
    }

    private func capNhatTongQuan() {
        nganTongQuan.arrangedSubviews.forEach {
            nganTongQuan.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard DichVuDongBo.dungChung.laAdmin else {
            let tenHienTai = DichVuDongBo.dungChung.tenDangNhap
            nganTongQuan.addArrangedSubview(
                taoDongTongQuan(
                    tieuDe: "👤 Tài khoản hiện tại",
                    giaTri: tenHienTai.isEmpty ? "Chưa đăng nhập" : tenHienTai,
                    noiBat: true
                )
            )
            return
        }

        guard !danhSach.isEmpty else {
            let tenHienTai = DichVuDongBo.dungChung.tenDangNhap
            nganTongQuan.addArrangedSubview(
                taoDongTongQuan(
                    tieuDe: "👤 Tài khoản hiện tại",
                    giaTri: tenHienTai.isEmpty ? "Chưa đăng nhập" : tenHienTai,
                    noiBat: true
                )
            )
            return
        }

        let tong = danhSach.count
        let soAdmin = danhSach.filter(\.laAdmin).count
        let soThuong = tong - soAdmin
        let soDungBot = danhSach.filter(\.duocDungBotLine).count
        let soThiDuaTinh = danhSach.filter(\.duocXemThiDuaTinh).count
        let soDonHangXa = danhSach.filter(\.duocXemDonHangXa).count
        let soDungWeb = danhSach.filter(\.duocDungWeb).count

        nganTongQuan.addArrangedSubview(
            taoDongTongQuan(
                tieuDe: "👥 Tổng tài khoản",
                giaTri: "\(tong) (\(soAdmin) Admin · \(soThuong) thường)",
                noiBat: true
            )
        )

        let vach = UIView()
        vach.backgroundColor = BangMauBCTD.vienThe
        vach.heightAnchor.constraint(equalToConstant: 0.6).isActive = true
        nganTongQuan.addArrangedSubview(vach)

        nganTongQuan.addArrangedSubview(taoDongTongQuan(tieuDe: "🤖 Bot LINE (OA & VPS)", giaTri: "\(soDungBot) / \(tong) TK", laPill: true))
        nganTongQuan.addArrangedSubview(taoDongTongQuan(tieuDe: "📊 Thi đua Tỉnh (VTB)", giaTri: "\(soThiDuaTinh) / \(tong) TK", laPill: true))
        nganTongQuan.addArrangedSubview(taoDongTongQuan(tieuDe: "📍 Đơn hàng theo Xã", giaTri: "\(soDonHangXa) / \(tong) TK", laPill: true))
        nganTongQuan.addArrangedSubview(taoDongTongQuan(tieuDe: "🌐 Web vệ tinh riêng", giaTri: "\(soDungWeb) / \(tong) TK", laPill: true))
    }

    @objc private func bamDoiMatKhauCaNhan() {
        let hop = UIAlertController(title: "Đổi mật khẩu", message: "Nhập mật khẩu mới tối thiểu 6 ký tự.", preferredStyle: .alert)
        hop.addTextField { tf in tf.placeholder = "Mật khẩu mới"; tf.isSecureTextEntry = true }
        hop.addTextField { tf in tf.placeholder = "Nhập lại mật khẩu"; tf.isSecureTextEntry = true }
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        hop.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
            let mk1 = hop.textFields?[0].text ?? ""
            let mk2 = hop.textFields?[1].text ?? ""
            guard mk1.count >= 6, mk1 == mk2 else {
                self?.hienThongBao(tieuDe: "Chưa hợp lệ", noiDung: "Mật khẩu phải có ít nhất 6 ký tự và hai lần nhập phải giống nhau.")
                return
            }
            DichVuDongBo.dungChung.doiMatKhauCaNhan(matKhauMoi: mk1) { [weak self] kq in
                switch kq {
                case .success: self?.hienThongBao(tieuDe: "Thành công", noiDung: "Đã đổi mật khẩu.")
                case .failure(let loi): self?.hienThongBao(tieuDe: "Không đổi được mật khẩu", noiDung: loi.localizedDescription)
                }
            }
        })
        present(hop, animated: true)
    }

    @objc private func taiDanhSach() {
        if !lamMoiKeo.isRefreshing {
            vongQuay.startAnimating()
        }
        DichVuDongBo.dungChung.layDanhSachTaiKhoan { [weak self] kq in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            self.lamMoiKeo.endRefreshing()
            switch kq {
            case .success(let ds):
                self.danhSach = ds
                self.capNhatTongQuan()
                self.bang.reloadData()
            case .failure(let loi):
                self.hienThongBao(tieuDe: "Lỗi tải danh sách", noiDung: loi.localizedDescription)
            }
        }
    }

    @objc private func bamThemTaiKhoanMoi() {
        let hop = HopThemTaiKhoanDMXController { [weak self] ten, mk, laAdmin in
            self?.thucHienTaoTaiKhoan(tenDangNhap: ten, matKhau: mk, laAdmin: laAdmin)
        }
        present(hop, animated: true)
    }

    private func thucHienTaoTaiKhoan(tenDangNhap: String, matKhau: String, laAdmin: Bool) {
        let ten = tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.adminTaoTaiKhoanMoi(tenDangNhap: ten, matKhau: matKhau, laAdmin: laAdmin) { [weak self] kq in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch kq {
            case .success(let tkMoi):
                self.taiDanhSach()
                self.hienThongBao(
                    tieuDe: "✅ Đã tạo tài khoản",
                    noiDung: "Tài khoản \"\(tkMoi.tenDangNhap)\" (\(tkMoi.laAdmin ? "Admin" : "Tài khoản thường")) đã sẵn sàng đăng nhập."
                )
            case .failure(let loi):
                self.hienThongBao(tieuDe: "Chưa tạo được tài khoản", noiDung: loi.localizedDescription)
            }
        }
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        DichVuDongBo.dungChung.laAdmin ? 2 : 1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 { return 1 }
        return max(1, danhSach.count)
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard section == 1 else { return nil }
        return "DANH SÁCH TÀI KHOẢN (\(danhSach.count))"
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        section == 0 ? 4 : UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        4
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 0 {
            return oTongQuan
        }
        guard !danhSach.isEmpty else {
            let ma = "TaiKhoanTrongCell"
            let cell = tableView.dequeueReusableCell(withIdentifier: ma) ?? UITableViewCell(style: .default, reuseIdentifier: ma)
            cell.backgroundColor = .clear
            cell.selectionStyle = .none
            cell.textLabel?.text = "Đang tải danh sách tài khoản..."
            cell.textLabel?.textColor = BangMauBCTD.chuPhu
            cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
            cell.textLabel?.textAlignment = .center
            return cell
        }

        let cell = tableView.dequeueReusableCell(withIdentifier: TaiKhoanQuanTriCell.ma, for: indexPath) as! TaiKhoanQuanTriCell
        cell.capNhat(voi: danhSach[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == 1, indexPath.row < danhSach.count else { return }
        let tk = danhSach[indexPath.row]
        moMenuTacVuChoTaiKhoan(tk)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard indexPath.section == 1, indexPath.row < danhSach.count else { return nil }
        let tk = danhSach[indexPath.row]
        guard !tk.laAdminGoc else { return nil }

        let xoa = UIContextualAction(style: .destructive, title: "Xoá") { [weak self] _, _, hoanTat in
            self?.xacNhanXoaTaiKhoan(tk)
            hoanTat(true)
        }
        let doiMK = UIContextualAction(style: .normal, title: "Đổi MK") { [weak self] _, _, hoanTat in
            self?.moHopThoaiDoiMatKhau(cho: tk)
            hoanTat(true)
        }
        doiMK.backgroundColor = BangMauBCTD.xanhChuDao
        return UISwipeActionsConfiguration(actions: [xoa, doiMK])
    }

    private func moMenuTacVuChoTaiKhoan(_ tk: ThongTinTaiKhoanDMX) {
        let vaiTro = tk.laAdmin ? "Admin" : "Tài khoản thường"
        let trangThaiBot = tk.duocDungBotLine ? "Đang bật" : "Đã khóa"
        let trangThaiThiDuaTinh = tk.duocXemThiDuaTinh ? "Đang hiện" : "Đang ẩn"
        let trangThaiDonHangXa = tk.duocXemDonHangXa ? "Đang hiện" : "Đang ẩn"
        let trangThaiWeb = tk.duocDungWeb ? "Đang bật (?w=\(tk.tenDangNhap))" : "Chưa cấp"
        let trangThaiDuLieu: String = {
            if tk.coPhatSinhDuLieu {
                let soNgay = tk.soNgayDuLieu ?? 0
                return soNgay > 0 ? "\(tk.hienThiDuLieuGanNhat) (\(soNgay) ngày DL)" : tk.hienThiDuLieuGanNhat
            }
            return "Chưa phát sinh"
        }()
        var cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "🔑 Đổi mật khẩu cho \"\(tk.tenDangNhap)\"") { [weak self] in
                self?.moHopThoaiDoiMatKhau(cho: tk)
            }
        ]

        if !tk.laAdminGoc {
            if tk.duocDungWeb {
                cacMuc.append(MucChonDMX(tieuDe: "🚫 Tắt quyền dùng Web vệ tinh riêng") { [weak self] in
                    self?.thucHienDoiQuyenDungWeb(cho: tk, choDungWeb: false)
                })
            } else {
                cacMuc.append(MucChonDMX(tieuDe: "🌐 Cấp quyền dùng Web vệ tinh riêng (PG & Check-in)") { [weak self] in
                    self?.thucHienDoiQuyenDungWeb(cho: tk, choDungWeb: true)
                })
            }

            if tk.duocDungBotLine {
                cacMuc.append(MucChonDMX(tieuDe: "🚫 Tắt quyền dùng Bot LINE (OA & VPS)") { [weak self] in
                    self?.thucHienDoiQuyenBotLine(cho: tk, choDungBot: false)
                })
            } else {
                cacMuc.append(MucChonDMX(tieuDe: "🤖 Cấp quyền dùng Bot LINE (OA & VPS)") { [weak self] in
                    self?.thucHienDoiQuyenBotLine(cho: tk, choDungBot: true)
                })
            }

            if tk.duocXemThiDuaTinh {
                cacMuc.append(MucChonDMX(tieuDe: "🙈 Tắt hiển thị tab Thi đua Tỉnh (VTB)") { [weak self] in
                    self?.thucHienDoiQuyenThiDuaTinh(cho: tk, choXem: false)
                })
            } else {
                cacMuc.append(MucChonDMX(tieuDe: "📊 Bật hiển thị tab Thi đua Tỉnh (VTB)") { [weak self] in
                    self?.thucHienDoiQuyenThiDuaTinh(cho: tk, choXem: true)
                })
            }

            if tk.duocXemDonHangXa {
                cacMuc.append(MucChonDMX(tieuDe: "🙈 Tắt hiển thị tab Đơn hàng theo Xã") { [weak self] in
                    self?.thucHienDoiQuyenDonHangXa(cho: tk, choXem: false)
                })
            } else {
                cacMuc.append(MucChonDMX(tieuDe: "📍 Bật hiển thị tab Đơn hàng theo Xã") { [weak self] in
                    self?.thucHienDoiQuyenDonHangXa(cho: tk, choXem: true)
                })
            }

            if tk.laAdmin {
                cacMuc.append(MucChonDMX(tieuDe: "👤 Gỡ quyền Admin (Chuyển về Tài khoản thường)") { [weak self] in
                    self?.thucHienDoiQuyenAdmin(cho: tk, laAdmin: false)
                })
            } else {
                cacMuc.append(MucChonDMX(tieuDe: "🛡️ Set quyền Admin cho \"\(tk.tenDangNhap)\"") { [weak self] in
                    self?.thucHienDoiQuyenAdmin(cho: tk, laAdmin: true)
                })
            }

            cacMuc.append(MucChonDMX(tieuDe: "🗑️ Xoá tài khoản \"\(tk.tenDangNhap)\"", kieu: .nguyHiem) { [weak self] in
                self?.xacNhanXoaTaiKhoan(tk)
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(
            tieuDe: "Tài khoản: \(tk.tenDangNhap)",
            thongDiep: "Quyền: \(vaiTro)  •  Bot LINE: \(trangThaiBot)\nThi đua Tỉnh: \(trangThaiThiDuaTinh)  •  Đơn hàng Xã: \(trangThaiDonHangXa)\nWeb vệ tinh: \(trangThaiWeb)\nPhát sinh DL gần nhất: \(trangThaiDuLieu)",
            cacMuc: cacMuc
        )
    }

    private func moHopThoaiDoiMatKhau(cho tk: ThongTinTaiKhoanDMX) {
        let hop = UIAlertController(
            title: "🔑 Đổi mật khẩu: \(tk.tenDangNhap)",
            message: "Nhập mật khẩu mới cho tài khoản \"\(tk.tenDangNhap)\" (tối thiểu 6 ký tự):",
            preferredStyle: .alert
        )
        hop.addTextField { tf in
            tf.placeholder = "Mật khẩu mới (tối thiểu 6 ký tự)"
            tf.isSecureTextEntry = true
        }
        hop.addAction(UIAlertAction(title: "Lưu mật khẩu mới", style: .default) { [weak self] _ in
            guard let self else { return }
            let mk = hop.textFields?.first?.text ?? ""
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.adminDoiMatKhau(userId: tk.id, tenDangNhap: tk.tenDangNhap, matKhauMoi: mk) { [weak self] kq in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch kq {
                case .success:
                    self.hienThongBao(tieuDe: "✅ Đã đổi mật khẩu", noiDung: "Đã cập nhật mật khẩu mới cho tài khoản \"\(tk.tenDangNhap)\".")
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Lỗi đổi mật khẩu", noiDung: loi.localizedDescription)
                }
            }
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hop, animated: true)
    }

    private func thucHienDoiQuyenAdmin(cho tk: ThongTinTaiKhoanDMX, laAdmin: Bool) {
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.adminDatQuyenAdmin(taiKhoan: tk, laAdmin: laAdmin) { [weak self] kq in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch kq {
            case .success:
                self.taiDanhSach()
                self.hienThongBao(
                    tieuDe: "✅ Đã cập nhật quyền",
                    noiDung: laAdmin
                        ? "Đã cấp quyền Admin cho tài khoản \"\(tk.tenDangNhap)\"."
                        : "Đã chuyển \"\(tk.tenDangNhap)\" về Tài khoản thường."
                )
            case .failure(let loi):
                self.hienThongBao(tieuDe: "Không thể đổi quyền", noiDung: loi.localizedDescription)
            }
        }
    }

    private func thucHienDoiQuyenBotLine(cho tk: ThongTinTaiKhoanDMX, choDungBot: Bool) {
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.adminDatQuyenBotLine(taiKhoan: tk, choDungBot: choDungBot) { [weak self] kq in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch kq {
            case .success:
                self.taiDanhSach()
                self.hienThongBao(
                    tieuDe: choDungBot ? "✅ Đã bật Bot LINE" : "🔒 Đã khóa Bot LINE",
                    noiDung: choDungBot
                        ? "Tài khoản \"\(tk.tenDangNhap)\" đã được cấp quyền dùng Bot OA và Bot VPS (hiệu lực trong ~10 giây)."
                        : "Đã tắt quyền dùng Bot OA và Bot VPS của tài khoản \"\(tk.tenDangNhap)\" (lịch gửi & nhắc @tag sẽ tự dừng trong ~10 giây)."
                )
            case .failure(let loi):
                self.hienThongBao(tieuDe: "Không cập nhật được quyền Bot LINE", noiDung: loi.localizedDescription)
            }
        }
    }

    private func thucHienDoiQuyenThiDuaTinh(cho tk: ThongTinTaiKhoanDMX, choXem: Bool) {
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.adminDatQuyenThiDuaTinh(taiKhoan: tk, choXemThiDuaTinh: choXem) { [weak self] kq in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch kq {
            case .success:
                self.taiDanhSach()
                self.hienThongBao(
                    tieuDe: choXem ? "✅ Đã bật tab Thi đua Tỉnh" : "🙈 Đã ẩn tab Thi đua Tỉnh",
                    noiDung: choXem
                        ? "Tài khoản \"\(tk.tenDangNhap)\" đã được bật hiển thị và sử dụng tab Thi đua Tỉnh (VTB)."
                        : "Đã tắt hiển thị tab Thi đua Tỉnh (VTB) của tài khoản \"\(tk.tenDangNhap)\"."
                )
            case .failure(let loi):
                self.hienThongBao(tieuDe: "Không cập nhật được quyền Thi đua Tỉnh", noiDung: loi.localizedDescription)
            }
        }
    }

    private func thucHienDoiQuyenDonHangXa(cho tk: ThongTinTaiKhoanDMX, choXem: Bool) {
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.adminDatQuyenDonHangXa(taiKhoan: tk, choXemDonHangXa: choXem) { [weak self] kq in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch kq {
            case .success:
                self.taiDanhSach()
                self.hienThongBao(
                    tieuDe: choXem ? "✅ Đã bật tab Đơn hàng theo Xã" : "🙈 Đã ẩn tab Đơn hàng theo Xã",
                    noiDung: choXem
                        ? "Tài khoản \"\(tk.tenDangNhap)\" đã được bật hiển thị và sử dụng tab Đơn hàng theo Xã."
                        : "Đã tắt hiển thị tab Đơn hàng theo Xã của tài khoản \"\(tk.tenDangNhap)\"."
                )
            case .failure(let loi):
                self.hienThongBao(tieuDe: "Không cập nhật được quyền Đơn hàng theo Xã", noiDung: loi.localizedDescription)
            }
        }
    }

    private func thucHienDoiQuyenDungWeb(cho tk: ThongTinTaiKhoanDMX, choDungWeb: Bool) {
        vongQuay.startAnimating()
        DichVuDongBo.dungChung.adminDatQuyenDungWeb(taiKhoan: tk, choDungWeb: choDungWeb) { [weak self] kq in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            switch kq {
            case .success:
                self.taiDanhSach()
                self.hienThongBao(
                    tieuDe: choDungWeb ? "🌐 Đã bật Web vệ tinh" : "🔒 Đã tắt Web vệ tinh",
                    noiDung: choDungWeb
                        ? "Tài khoản \"\(tk.tenDangNhap)\" đã có không gian Web riêng tại ?w=\(tk.tenDangNhap) (bộ PG riêng, tài khoản Web riêng, tuyến & check-in tách biệt hoàn toàn)."
                        : "Đã tắt quyền đồng bộ Web vệ tinh của tài khoản \"\(tk.tenDangNhap)\"."
                )
            case .failure(let loi):
                self.hienThongBao(tieuDe: "Không cập nhật được quyền Web", noiDung: loi.localizedDescription)
            }
        }
    }

    private func xacNhanGiaoQuyenChotTuyen(cho tk: ThongTinTaiKhoanDMX) {
        let nguoiCu = danhSach.first(where: \.duocChotTuyenToRoi)?.tenDangNhap ?? DichVuDongBo.taiKhoanAdminGoc
        let hoi = UIAlertController(
            title: "👑 Giao quyền Chốt tuyến cho \"\(tk.tenDangNhap)\"?",
            message: "Chỉ 1 tài khoản duy nhất được quyền chốt & đẩy tuyến chính thức lên web DMX275. Quyền này sẽ chuyển từ \"\(nguoiCu)\" sang \"\(tk.tenDangNhap)\" (các tài khoản khác chỉ tạo & gửi bản nháp).",
            preferredStyle: .alert
        )
        hoi.addAction(UIAlertAction(title: "Chuyển quyền ngay", style: .default) { [weak self] _ in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.adminGiaoQuyenChotTuyenToRoi(taiKhoan: tk) { [weak self] kq in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch kq {
                case .success:
                    self.taiDanhSach()
                    self.hienThongBao(
                        tieuDe: "👑 Đã chuyển quyền Chốt tuyến",
                        noiDung: "Từ giờ chỉ duy nhất \"\(tk.tenDangNhap)\" được chốt & duyệt bản nháp tuyến phát tờ rơi lên web DMX275."
                    )
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa chuyển được quyền", noiDung: loi.localizedDescription)
                }
            }
        })
        hoi.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hoi, animated: true)
    }

    private func xacNhanXoaTaiKhoan(_ tk: ThongTinTaiKhoanDMX) {
        guard !tk.laAdminGoc else { return }
        let hoi = UIAlertController(
            title: "Xoá tài khoản \"\(tk.tenDangNhap)\"?",
            message: "Tài khoản này và phiên đăng nhập của nó sẽ bị xoá khỏi hệ thống.",
            preferredStyle: .alert
        )
        hoi.addAction(UIAlertAction(title: "Xoá tài khoản", style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.adminXoaTaiKhoan(taiKhoan: tk) { [weak self] kq in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch kq {
                case .success:
                    self.taiDanhSach()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Lỗi xoá tài khoản", noiDung: loi.localizedDescription)
                }
            }
        })
        hoi.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hoi, animated: true)
    }

    private func hienThongBao(tieuDe: String, noiDung: String) {
        let tb = UIAlertController(title: tieuDe, message: noiDung, preferredStyle: .alert)
        tb.addAction(UIAlertAction(title: "Đóng", style: .default))
        present(tb, animated: true)
    }
}

// MARK: - Bảng Thêm Tài Khoản Mới Chuẩn Nhận Diện Điện Máy Xanh (Nền Xanh + Viền Vàng + Hướng Dẫn Chữ Nhỏ)

private final class HopThemTaiKhoanDMXController: UIViewController, UITextFieldDelegate, UIGestureRecognizerDelegate {
    private let khiXacNhan: (String, String, Bool) -> Void

    private let nenMo = UIControl()
    private let cuon = UIScrollView()
    private let khungDMX = UIView()
    private let oTenDangNhap = UITextField()
    private let oMatKhau = UITextField()
    private let nutHienMatKhau = UIButton(type: .system)
    private let nhanLoi = UILabel()
    private var rangBuocDayCuon: NSLayoutConstraint?

    init(khiXacNhan: @escaping (String, String, Bool) -> Void) {
        self.khiXacNhan = khiXacNhan
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        taoGiaoDien()
        dangKyBanPhim()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        oTenDangNhap.becomeFirstResponder()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func taoGiaoDien() {
        view.backgroundColor = .clear

        nenMo.backgroundColor = UIColor.black.withAlphaComponent(0.48)
        nenMo.addTarget(self, action: #selector(bamNenMo), for: .touchUpInside)
        nenMo.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(nenMo)

        cuon.showsVerticalScrollIndicator = false
        cuon.alwaysBounceVertical = false
        cuon.keyboardDismissMode = .interactive
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        let vungCanGiua = UIView()
        vungCanGiua.backgroundColor = .clear
        vungCanGiua.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(vungCanGiua)

        let tapNgoai = UITapGestureRecognizer(target: self, action: #selector(bamNenMo))
        tapNgoai.cancelsTouchesInView = false
        tapNgoai.delegate = self
        vungCanGiua.addGestureRecognizer(tapNgoai)

        // Khung thẻ chính phong cách thương hiệu Điện Máy Xanh (Nền Xanh + Viền Vàng đậm + Vạch Vàng trái)
        khungDMX.backgroundColor = BangMauBCTD.nenMenuToi
        khungDMX.layer.cornerRadius = 18
        khungDMX.layer.borderWidth = 2.5
        khungDMX.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        khungDMX.clipsToBounds = true
        khungDMX.translatesAutoresizingMaskIntoConstraints = false
        vungCanGiua.addSubview(khungDMX)

        let vachVangTrai = UIView()
        vachVangTrai.backgroundColor = BangMauBCTD.vangSang
        vachVangTrai.translatesAutoresizingMaskIntoConstraints = false
        khungDMX.addSubview(vachVangTrai)

        let lbTieuDe = UILabel()
        lbTieuDe.text = "➕ THÊM TÀI KHOẢN MỚI"
        lbTieuDe.font = .systemFont(ofSize: 15.0, weight: .heavy)
        lbTieuDe.textColor = BangMauBCTD.vangSang
        lbTieuDe.numberOfLines = 1
        lbTieuDe.adjustsFontSizeToFitWidth = true
        lbTieuDe.minimumScaleFactor = 0.85

        let nutDong = UIButton(type: .system)
        nutDong.setTitle("Đóng", for: .normal)
        nutDong.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutDong.backgroundColor = BangMauBCTD.vangSang
        nutDong.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutDong.layer.cornerRadius = 8
        nutDong.layer.borderWidth = 1.2
        nutDong.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutDong.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
        nutDong.setContentHuggingPriority(.required, for: .horizontal)
        nutDong.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutDong.addTarget(self, action: #selector(bamDong), for: .touchUpInside)

        let hangDau = UIStackView(arrangedSubviews: [lbTieuDe, nutDong])
        hangDau.axis = .horizontal
        hangDau.spacing = 8
        hangDau.alignment = .center

        // Bảng hướng dẫn tài khoản mới gọn gàng, chữ nhỏ rõ ràng
        let khungHuongDan = UIView()
        khungHuongDan.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        khungHuongDan.layer.cornerRadius = 9
        khungHuongDan.layer.borderWidth = 1.0
        khungHuongDan.layer.borderColor = BangMauBCTD.vangSang.withAlphaComponent(0.45).cgColor

        let lbHuongDan = UILabel()
        lbHuongDan.text = "• Tên đăng nhập 3–40 ký tự (chữ thường, số, ., -, _); mật khẩu ≥ 6 ký tự.\n• TK thường mặc định khóa Bot LINE, Web riêng và ẩn Thi đua Tỉnh, ĐH Xã (bật riêng sau khi tạo); Admin mặc định bật."
        lbHuongDan.font = .systemFont(ofSize: 11.0, weight: .medium)
        lbHuongDan.textColor = UIColor.white.withAlphaComponent(0.94)
        lbHuongDan.numberOfLines = 0
        lbHuongDan.lineBreakMode = .byWordWrapping
        lbHuongDan.translatesAutoresizingMaskIntoConstraints = false
        khungHuongDan.addSubview(lbHuongDan)

        NSLayoutConstraint.activate([
            lbHuongDan.topAnchor.constraint(equalTo: khungHuongDan.topAnchor, constant: 8),
            lbHuongDan.bottomAnchor.constraint(equalTo: khungHuongDan.bottomAnchor, constant: -8),
            lbHuongDan.leadingAnchor.constraint(equalTo: khungHuongDan.leadingAnchor, constant: 10),
            lbHuongDan.trailingAnchor.constraint(equalTo: khungHuongDan.trailingAnchor, constant: -10)
        ])

        // Khung trắng bên trong viền vàng chứa ô nhập & nút hành động
        let khungForm = UIView()
        khungForm.backgroundColor = BangMauBCTD.nenThe
        khungForm.layer.cornerRadius = 12
        khungForm.layer.borderWidth = 1.8
        khungForm.layer.borderColor = BangMauBCTD.vangSang.cgColor
        khungForm.clipsToBounds = true

        let lbTen = taoNhanTruong("Tên đăng nhập")
        oTenDangNhap.heightAnchor.constraint(equalToConstant: 42).isActive = true
        BangMauBCTD.apDungONhap(oTenDangNhap, placeholder: "VD: sieuthi275, nvbanhang...")
        oTenDangNhap.font = .systemFont(ofSize: 14.5, weight: .medium)
        oTenDangNhap.autocapitalizationType = .none
        oTenDangNhap.autocorrectionType = .no
        oTenDangNhap.spellCheckingType = .no
        oTenDangNhap.returnKeyType = .next
        oTenDangNhap.clearButtonMode = .whileEditing
        oTenDangNhap.delegate = self

        let lbMK = taoNhanTruong("Mật khẩu (tối thiểu 6 ký tự)")
        oMatKhau.heightAnchor.constraint(equalToConstant: 42).isActive = true
        BangMauBCTD.apDungONhap(oMatKhau, placeholder: "Nhập mật khẩu")
        oMatKhau.font = .systemFont(ofSize: 14.5, weight: .medium)
        oMatKhau.isSecureTextEntry = true
        oMatKhau.autocapitalizationType = .none
        oMatKhau.autocorrectionType = .no
        oMatKhau.returnKeyType = .done
        oMatKhau.delegate = self

        nutHienMatKhau.setImage(UIImage(systemName: "eye.slash"), for: .normal)
        nutHienMatKhau.tintColor = BangMauBCTD.chuMo
        nutHienMatKhau.frame = CGRect(x: 0, y: 0, width: 38, height: 38)
        nutHienMatKhau.addTarget(self, action: #selector(doiHienMatKhau), for: .touchUpInside)
        oMatKhau.rightView = nutHienMatKhau
        oMatKhau.rightViewMode = .always

        nhanLoi.font = .systemFont(ofSize: 11.5, weight: .semibold)
        nhanLoi.textColor = BangMauBCTD.doYeuChu
        nhanLoi.numberOfLines = 0
        nhanLoi.isHidden = true

        let nutTaoThuong = UIButton(type: .system)
        nutTaoThuong.setTitle("👤 Tạo Tài khoản thường", for: .normal)
        nutTaoThuong.titleLabel?.font = .systemFont(ofSize: 14.0, weight: .heavy)
        nutTaoThuong.backgroundColor = BangMauBCTD.vangSang
        nutTaoThuong.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutTaoThuong.layer.cornerRadius = 10
        nutTaoThuong.layer.borderWidth = 1.5
        nutTaoThuong.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutTaoThuong.contentEdgeInsets = UIEdgeInsets(top: 11, left: 12, bottom: 11, right: 12)
        nutTaoThuong.addTarget(self, action: #selector(bamTaoThuong), for: .touchUpInside)

        let nutTaoAdmin = UIButton(type: .system)
        nutTaoAdmin.setTitle("🛡️ Tạo & Set quyền Admin", for: .normal)
        nutTaoAdmin.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutTaoAdmin.backgroundColor = BangMauBCTD.xanhChuDao
        nutTaoAdmin.setTitleColor(.white, for: .normal)
        nutTaoAdmin.layer.cornerRadius = 10
        nutTaoAdmin.layer.borderWidth = 1.2
        nutTaoAdmin.layer.borderColor = BangMauBCTD.vangSang.withAlphaComponent(0.75).cgColor
        nutTaoAdmin.contentEdgeInsets = UIEdgeInsets(top: 11, left: 12, bottom: 11, right: 12)
        nutTaoAdmin.addTarget(self, action: #selector(bamTaoAdmin), for: .touchUpInside)

        let nutHuy = UIButton(type: .system)
        nutHuy.setTitle("Huỷ", for: .normal)
        nutHuy.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutHuy.backgroundColor = BangMauBCTD.nenThePhu
        nutHuy.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
        nutHuy.layer.cornerRadius = 10
        nutHuy.layer.borderWidth = 1.0
        nutHuy.layer.borderColor = BangMauBCTD.vienThe.cgColor
        nutHuy.contentEdgeInsets = UIEdgeInsets(top: 9, left: 12, bottom: 9, right: 12)
        nutHuy.addTarget(self, action: #selector(bamDong), for: .touchUpInside)

        let nganTen = UIStackView(arrangedSubviews: [lbTen, oTenDangNhap])
        nganTen.axis = .vertical
        nganTen.spacing = 4

        let nganMK = UIStackView(arrangedSubviews: [lbMK, oMatKhau])
        nganMK.axis = .vertical
        nganMK.spacing = 4

        let nganForm = UIStackView(arrangedSubviews: [nganTen, nganMK, nhanLoi, nutTaoThuong, nutTaoAdmin, nutHuy])
        nganForm.axis = .vertical
        nganForm.spacing = 9
        nganForm.translatesAutoresizingMaskIntoConstraints = false
        khungForm.addSubview(nganForm)

        NSLayoutConstraint.activate([
            nganForm.topAnchor.constraint(equalTo: khungForm.topAnchor, constant: 12),
            nganForm.bottomAnchor.constraint(equalTo: khungForm.bottomAnchor, constant: -12),
            nganForm.leadingAnchor.constraint(equalTo: khungForm.leadingAnchor, constant: 12),
            nganForm.trailingAnchor.constraint(equalTo: khungForm.trailingAnchor, constant: -12)
        ])

        let nganChinh = UIStackView(arrangedSubviews: [hangDau, khungHuongDan, khungForm])
        nganChinh.axis = .vertical
        nganChinh.spacing = 10
        nganChinh.translatesAutoresizingMaskIntoConstraints = false
        khungDMX.addSubview(nganChinh)

        let dayCuon = cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        rangBuocDayCuon = dayCuon

        let chieuCaoToiThieu = vungCanGiua.heightAnchor.constraint(greaterThanOrEqualTo: cuon.frameLayoutGuide.heightAnchor)
        chieuCaoToiThieu.priority = .defaultHigh

        NSLayoutConstraint.activate([
            nenMo.topAnchor.constraint(equalTo: view.topAnchor),
            nenMo.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            nenMo.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            nenMo.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            cuon.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dayCuon,

            vungCanGiua.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor),
            vungCanGiua.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor),
            vungCanGiua.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor),
            vungCanGiua.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor),
            vungCanGiua.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor),
            chieuCaoToiThieu,

            khungDMX.leadingAnchor.constraint(equalTo: vungCanGiua.leadingAnchor, constant: 18),
            khungDMX.trailingAnchor.constraint(equalTo: vungCanGiua.trailingAnchor, constant: -18),
            khungDMX.centerYAnchor.constraint(equalTo: vungCanGiua.centerYAnchor),
            khungDMX.topAnchor.constraint(greaterThanOrEqualTo: vungCanGiua.topAnchor, constant: 16),
            khungDMX.bottomAnchor.constraint(lessThanOrEqualTo: vungCanGiua.bottomAnchor, constant: -16),

            vachVangTrai.topAnchor.constraint(equalTo: khungDMX.topAnchor),
            vachVangTrai.bottomAnchor.constraint(equalTo: khungDMX.bottomAnchor),
            vachVangTrai.leadingAnchor.constraint(equalTo: khungDMX.leadingAnchor),
            vachVangTrai.widthAnchor.constraint(equalToConstant: 5),

            nganChinh.topAnchor.constraint(equalTo: khungDMX.topAnchor, constant: 14),
            nganChinh.bottomAnchor.constraint(equalTo: khungDMX.bottomAnchor, constant: -14),
            nganChinh.leadingAnchor.constraint(equalTo: vachVangTrai.trailingAnchor, constant: 11),
            nganChinh.trailingAnchor.constraint(equalTo: khungDMX.trailingAnchor, constant: -14)
        ])
    }

    private func taoNhanTruong(_ chu: String) -> UILabel {
        let lb = UILabel()
        lb.text = chu
        lb.font = .systemFont(ofSize: 12.0, weight: .bold)
        lb.textColor = BangMauBCTD.chuPhu
        return lb
    }

    private func dangKyBanPhim() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(banPhimThayDoi(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(banPhimAn(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @objc private func banPhimThayDoi(_ note: Notification) {
        guard let info = note.userInfo,
              let frameVal = info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
        let kbFrame = view.convert(frameVal.cgRectValue, from: view.window)
        let chieuCaoChe = max(0, view.bounds.maxY - kbFrame.minY)
        let duration = (info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        rangBuocDayCuon?.constant = -chieuCaoChe
        UIView.animate(withDuration: duration) {
            self.view.layoutIfNeeded()
        }
    }

    @objc private func banPhimAn(_ note: Notification) {
        let duration = (note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        rangBuocDayCuon?.constant = 0
        UIView.animate(withDuration: duration) {
            self.view.layoutIfNeeded()
        }
    }

    @objc private func bamNenMo() {
        if oTenDangNhap.isFirstResponder || oMatKhau.isFirstResponder {
            view.endEditing(true)
        } else {
            dismiss(animated: true)
        }
    }

    @objc private func doiHienMatKhau() {
        oMatKhau.isSecureTextEntry.toggle()
        let icon = oMatKhau.isSecureTextEntry ? "eye.slash" : "eye"
        nutHienMatKhau.setImage(UIImage(systemName: icon), for: .normal)
    }

    @objc private func bamDong() {
        view.endEditing(true)
        dismiss(animated: true)
    }

    @objc private func bamTaoThuong() {
        xacNhanTao(laAdmin: false)
    }

    @objc private func bamTaoAdmin() {
        xacNhanTao(laAdmin: true)
    }

    private func xacNhanTao(laAdmin: Bool) {
        let ten = (oTenDangNhap.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let mk = oMatKhau.text ?? ""
        if ten.range(of: "^[a-z0-9][a-z0-9._-]{2,39}$", options: .regularExpression) == nil {
            nhanLoi.text = "⚠️ Tên đăng nhập gồm 3–40 ký tự: chữ thường, số, dấu chấm, gạch ngang hoặc gạch dưới."
            nhanLoi.isHidden = false
            return
        }
        if mk.count < 6 {
            nhanLoi.text = "⚠️ Mật khẩu cần có ít nhất 6 ký tự."
            nhanLoi.isHidden = false
            return
        }
        nhanLoi.isHidden = true
        view.endEditing(true)
        dismiss(animated: true) { [khiXacNhan] in
            khiXacNhan(ten, mk, laAdmin)
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let diem = touch.location(in: khungDMX)
        return !khungDMX.bounds.contains(diem)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField === oTenDangNhap {
            oMatKhau.becomeFirstResponder()
        } else {
            oMatKhau.resignFirstResponder()
        }
        return true
    }
}


// MARK: - Thẻ Tài Khoản Quản Trị (Xếp dọc từng quyền thẳng hàng, kèm trạng thái phát sinh dữ liệu gần nhất)

private final class TaiKhoanQuanTriCell: UITableViewCell {
    static let ma = "TaiKhoanQuanTriCell"

    private let khungThe = UIView()
    private let nhanTen = UILabel()
    private let pillVaiTro = UILabel()
    private let iconMuiTen = UIImageView()

    private let badgeBot = UILabel()
    private let badgeThiDua = UILabel()
    private let badgeDonHang = UILabel()
    private let badgeChotTuyen = UILabel()
    private let badgeDuLieuGanNhat = UILabel()

    private let nhanNgayTao = UILabel()
    private let nhanDangNhap = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        taoGiaoDien()
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    private func taoGiaoDien() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        khungThe.backgroundColor = BangMauBCTD.nenThe
        khungThe.layer.cornerRadius = 12
        khungThe.layer.borderWidth = 1
        khungThe.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungThe.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(khungThe)

        // Hàng đầu: Tên đăng nhập + Pill vai trò + Mũi tên
        nhanTen.font = .systemFont(ofSize: 15.5, weight: .heavy)
        nhanTen.numberOfLines = 1

        pillVaiTro.font = .systemFont(ofSize: 11, weight: .bold)
        pillVaiTro.textAlignment = .center
        pillVaiTro.layer.cornerRadius = 6
        pillVaiTro.clipsToBounds = true
        pillVaiTro.setContentHuggingPriority(.required, for: .horizontal)
        pillVaiTro.setContentCompressionResistancePriority(.required, for: .horizontal)

        let cfgArrow = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        iconMuiTen.image = UIImage(systemName: "chevron.right", withConfiguration: cfgArrow)
        iconMuiTen.tintColor = BangMauBCTD.chuMo
        iconMuiTen.setContentHuggingPriority(.required, for: .horizontal)

        let hangDau = UIStackView(arrangedSubviews: [nhanTen, UIView(), pillVaiTro, iconMuiTen])
        hangDau.axis = .horizontal
        hangDau.spacing = 8
        hangDau.alignment = .center

        let vach1 = UIView()
        vach1.backgroundColor = BangMauBCTD.vienThe
        vach1.heightAnchor.constraint(equalToConstant: 0.7).isActive = true

        // 4 dòng quyền xếp dọc thẳng hàng (mỗi quyền 1 dòng, badge căn phải thẳng trục)
        let dongBot = taoHangQuyen(tieuDe: "🤖 Bot LINE", badge: badgeBot)
        let dongThiDua = taoHangQuyen(tieuDe: "📊 Thi đua Tỉnh", badge: badgeThiDua)
        let dongDonHang = taoHangQuyen(tieuDe: "📍 Đơn hàng Xã", badge: badgeDonHang)
        let dongChotTuyen = taoHangQuyen(tieuDe: "🌐 Web vệ tinh", badge: badgeChotTuyen)

        let nganQuyen = UIStackView(arrangedSubviews: [dongBot, dongThiDua, dongDonHang, dongChotTuyen])
        nganQuyen.axis = .vertical
        nganQuyen.spacing = 6

        let vach2 = UIView()
        vach2.backgroundColor = BangMauBCTD.vienThe
        vach2.heightAnchor.constraint(equalToConstant: 0.7).isActive = true

        // Hàng trạng thái sử dụng app gần nhất (có phát sinh dữ liệu)
        let lbDuLieu = UILabel()
        lbDuLieu.text = "📈 Phát sinh DL gần nhất"
        lbDuLieu.font = .systemFont(ofSize: 12.0, weight: .semibold)
        lbDuLieu.textColor = BangMauBCTD.chuPhu
        lbDuLieu.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        badgeDuLieuGanNhat.font = .systemFont(ofSize: 11.5, weight: .bold)
        badgeDuLieuGanNhat.textAlignment = .center
        badgeDuLieuGanNhat.layer.cornerRadius = 6
        badgeDuLieuGanNhat.clipsToBounds = true
        badgeDuLieuGanNhat.adjustsFontSizeToFitWidth = true
        badgeDuLieuGanNhat.minimumScaleFactor = 0.85
        badgeDuLieuGanNhat.heightAnchor.constraint(equalToConstant: 22).isActive = true
        badgeDuLieuGanNhat.setContentHuggingPriority(.required, for: .horizontal)
        badgeDuLieuGanNhat.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hangDuLieu = UIStackView(arrangedSubviews: [lbDuLieu, UIView(), badgeDuLieuGanNhat])
        hangDuLieu.axis = .horizontal
        hangDuLieu.spacing = 6
        hangDuLieu.alignment = .center

        // Chân thẻ: Ngày tạo + Đăng nhập cuối
        nhanNgayTao.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanNgayTao.textColor = BangMauBCTD.chuMo

        nhanDangNhap.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanDangNhap.textColor = BangMauBCTD.chuMo
        nhanDangNhap.textAlignment = .right

        let hangChan = UIStackView(arrangedSubviews: [nhanNgayTao, UIView(), nhanDangNhap])
        hangChan.axis = .horizontal
        hangChan.spacing = 6
        hangChan.alignment = .center

        let nganTong = UIStackView(arrangedSubviews: [hangDau, vach1, nganQuyen, vach2, hangDuLieu, hangChan])
        nganTong.axis = .vertical
        nganTong.spacing = 8
        nganTong.translatesAutoresizingMaskIntoConstraints = false
        khungThe.addSubview(nganTong)

        NSLayoutConstraint.activate([
            khungThe.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 5),
            khungThe.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            khungThe.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            khungThe.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -5),

            nganTong.topAnchor.constraint(equalTo: khungThe.topAnchor, constant: 11),
            nganTong.leadingAnchor.constraint(equalTo: khungThe.leadingAnchor, constant: 12),
            nganTong.trailingAnchor.constraint(equalTo: khungThe.trailingAnchor, constant: -12),
            nganTong.bottomAnchor.constraint(equalTo: khungThe.bottomAnchor, constant: -10),

            pillVaiTro.heightAnchor.constraint(equalToConstant: 22)
        ])
    }

    private func taoHangQuyen(tieuDe: String, badge: UILabel) -> UIView {
        let lb = UILabel()
        lb.text = tieuDe
        lb.font = .systemFont(ofSize: 13, weight: .semibold)
        lb.textColor = BangMauBCTD.chuPhu

        badge.font = .systemFont(ofSize: 11.5, weight: .bold)
        badge.textAlignment = .center
        badge.layer.cornerRadius = 6
        badge.clipsToBounds = true
        badge.widthAnchor.constraint(equalToConstant: 62).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 22).isActive = true
        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.setContentCompressionResistancePriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [lb, UIView(), badge])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        return row
    }

    private func toMauBadge(_ badge: UILabel, dangBat: Bool, chuBat: String, chuTat: String) {
        badge.text = dangBat ? chuBat : chuTat
        if dangBat {
            badge.backgroundColor = BangMauBCTD.xanhDatPill
            badge.textColor = BangMauBCTD.xanhDatChu
        } else {
            badge.backgroundColor = BangMauBCTD.nenThePhu
            badge.textColor = BangMauBCTD.chuMo
        }
    }

    func capNhat(voi tk: ThongTinTaiKhoanDMX) {
        nhanTen.text = tk.tenDangNhap
        nhanTen.textColor = tk.laAdmin ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuChinh

        if tk.laAdmin {
            pillVaiTro.text = "  🛡️ ADMIN  "
            pillVaiTro.backgroundColor = BangMauBCTD.tagNen
            pillVaiTro.textColor = BangMauBCTD.xanhChuDaoDam
        } else {
            pillVaiTro.text = "  👤 Thường  "
            pillVaiTro.backgroundColor = BangMauBCTD.nenThePhu
            pillVaiTro.textColor = BangMauBCTD.chuPhu
        }

        toMauBadge(badgeBot, dangBat: tk.duocDungBotLine, chuBat: "Bật", chuTat: "Khóa")
        toMauBadge(badgeThiDua, dangBat: tk.duocXemThiDuaTinh, chuBat: "Hiện", chuTat: "Ẩn")
        toMauBadge(badgeDonHang, dangBat: tk.duocXemDonHangXa, chuBat: "Hiện", chuTat: "Ẩn")
        toMauBadge(badgeChotTuyen, dangBat: tk.duocDungWeb, chuBat: "Bật", chuTat: "Tắt")

        if tk.coPhatSinhDuLieu {
            if let soNgay = tk.soNgayTuLanDungGanNhat {
                let nhanThoiGian: String
                if soNgay == 0 {
                    nhanThoiGian = "Hôm nay"
                } else if soNgay == 1 {
                    nhanThoiGian = "Hôm qua"
                } else {
                    nhanThoiGian = "\(soNgay) ngày"
                }
                badgeDuLieuGanNhat.text = "  \(tk.hienThiDuLieuGanNhat) · \(nhanThoiGian)  "
                if soNgay <= 3 {
                    badgeDuLieuGanNhat.backgroundColor = BangMauBCTD.xanhDatPill
                    badgeDuLieuGanNhat.textColor = BangMauBCTD.xanhDatChu
                } else if soNgay <= 14 {
                    badgeDuLieuGanNhat.backgroundColor = BangMauBCTD.vangKhaPill
                    badgeDuLieuGanNhat.textColor = BangMauBCTD.vangKhaChu
                } else {
                    badgeDuLieuGanNhat.backgroundColor = BangMauBCTD.doYeuPill
                    badgeDuLieuGanNhat.textColor = BangMauBCTD.doYeuChu
                }
            } else {
                badgeDuLieuGanNhat.text = "  \(tk.hienThiDuLieuGanNhat)  "
                badgeDuLieuGanNhat.backgroundColor = BangMauBCTD.tagNen
                badgeDuLieuGanNhat.textColor = BangMauBCTD.xanhChuDaoDam
            }
        } else {
            badgeDuLieuGanNhat.text = "  Chưa phát sinh  "
            badgeDuLieuGanNhat.backgroundColor = BangMauBCTD.nenThePhu
            badgeDuLieuGanNhat.textColor = BangMauBCTD.chuMo
        }

        nhanNgayTao.text = "Tạo: \(tk.ngayTao)"
        nhanDangNhap.text = "Đăng nhập: \(tk.dangNhapCuoi)"
    }
}
