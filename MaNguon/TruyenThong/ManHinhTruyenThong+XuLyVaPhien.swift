import UIKit
import Photos
import PhotosUI
import WebKit
import SafariServices
import AVFoundation
import AVKit
import UserNotifications

extension ManHinhTruyenThong {
    // MARK: - Chọn ảnh mẫu

    func capNhatComboboxTyLeVaModel() {
        let idxTyLe = max(0, min(chiSoTyLeDangChon, danhSachTyLe.count - 1))
        chiSoTyLeDangChon = idxTyLe
        nutChonTyLe.setTitle("📐 \(danhSachTyLe[idxTyLe])  ▾", for: .normal)
        nutChonTyLe.menu = UIMenu(title: "Chọn tỷ lệ ảnh", children: danhSachTyLe.enumerated().map { idx, tl in
            UIAction(title: tl, state: (idx == idxTyLe) ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.chiSoTyLeDangChon = idx
                self.capNhatComboboxTyLeVaModel()
                self.lenLichLuuPhien()
            }
        })

        let idxModel = max(0, min(chiSoModelFlowDangChon, danhSachModelFlow.count - 1))
        chiSoModelFlowDangChon = idxModel
        let tenNganModel = danhSachModelFlow[idxModel].replacingOccurrences(of: "Nano ", with: "")
        nutChonModelFlow.setTitle("🍌 \(tenNganModel)  ▾", for: .normal)
        nutChonModelFlow.menu = UIMenu(title: "Chọn Model Google Flow", children: danhSachModelFlow.enumerated().map { idx, md in
            UIAction(title: md, state: (idx == idxModel) ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.chiSoModelFlowDangChon = idx
                self.capNhatComboboxTyLeVaModel()
                self.lenLichLuuPhien()
            }
        })
    }

    func layPhongCachDangChon() -> PhongCachThietKe {
        return danhSachPhongCach.first(where: { $0.id == idPhongCachDangChon })
            ?? danhSachPhongCach.first
            ?? KhoPhongCachThietKe.danhSachMacDinh[0]
    }

    func capNhatComboboxPhongCach() {
        danhSachPhongCach = KhoPhongCachThietKe.dungChung.layTatCaPhongCach()
        let dangChon = layPhongCachDangChon()
        idPhongCachDangChon = dangChon.id
        let nhanHienThi = (dangChon.laMacDinh ? "🎨 " : "✨ ") + dangChon.ten + "  ▾"
        nutChonPhongCach.setTitle(nhanHienThi, for: .normal)
        nutXoaPhongCachTuyChinh.isHidden = dangChon.laMacDinh

        var cacAction: [UIMenuElement] = danhSachPhongCach.map { pc in
            UIAction(
                title: pc.laMacDinh ? pc.ten : "✨ \(pc.ten)",
                state: (pc.id == idPhongCachDangChon) ? .on : .off
            ) { [weak self] _ in
                guard let self else { return }
                self.idPhongCachDangChon = pc.id
                self.capNhatComboboxPhongCach()
                self.dongBoPromptTuDongNeuChuaSuaTay()
                self.lenLichLuuPhien()
            }
        }
        cacAction.append(UIAction(
            title: "＋ Thêm ảnh để tạo phong cách mới...",
            image: UIImage(systemName: "photo.badge.plus")
        ) { [weak self] _ in
            self?.bamThemPhongCachTuAnh()
        })
        nutChonPhongCach.menu = UIMenu(title: "Chọn phong cách thiết kế", children: cacAction)
    }

    @objc func bamThemPhongCachTuAnh() {
        view.endEditing(true)
        dangChonAnhChoPhongCach = true
        dangChonAnhDangFB = false
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.selectionLimit = 1
        config.filter = .images
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc func bamXoaPhongCachDangChon() {
        let dangChon = layPhongCachDangChon()
        guard !dangChon.laMacDinh else { return }
        let tb = UIAlertController(
            title: "Xoá phong cách “\(dangChon.ten)”?",
            message: "Phong cách tùy chỉnh này sẽ bị xoá khỏi danh sách combobox.",
            preferredStyle: .alert
        )
        tb.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        tb.addAction(UIAlertAction(title: "Xoá", style: .destructive) { [weak self] _ in
            guard let self else { return }
            KhoPhongCachThietKe.dungChung.xoaPhongCachTuyChinh(id: dangChon.id)
            self.idPhongCachDangChon = "don_gian"
            self.capNhatComboboxPhongCach()
            self.dongBoPromptTuDongNeuChuaSuaTay()
            self.lenLichLuuPhien()
        })
        present(tb, animated: true)
    }

    func xuLyAnhTaoPhongCachMoi(_ img: UIImage) {
        let soTuyChinh = KhoPhongCachThietKe.dungChung.layDanhSachTuyChinh().count + 1
        let tb = UIAlertController(
            title: "Đặt tên phong cách mới",
            message: "AI sẽ phân tích bố cục, ánh sáng, khung giá và màu sắc từ ảnh bạn vừa chọn để lưu vào combobox.",
            preferredStyle: .alert
        )
        tb.addTextField { tf in
            tf.placeholder = "VD: Phong cách \(soTuyChinh) (Tết, Noel, TGDĐ...)"
            tf.text = "Phong cách \(soTuyChinh)"
            tf.clearButtonMode = .whileEditing
        }
        tb.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        tb.addAction(UIAlertAction(title: "Phân tích & Lưu", style: .default) { [weak self] _ in
            guard let self else { return }
            let tenNhap = (tb.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let tenFinal = tenNhap.isEmpty ? "Phong cách \(soTuyChinh)" : tenNhap
            self.vongQuay.startAnimating()
            self.nhanTrangThai.text = "🎨 Đang phân tích phong cách thiết kế “\(tenFinal)” từ ảnh mẫu..."
            self.nhanTrangThai.textColor = BangMauBCTD.xanhChuDao

            DichVuTruyenThongGemini.dungChung.phanTichPhongCachTuAnh(img) { [weak self] res in
                guard let self else { return }
                if !self.dangChayFlowNen && !self.dangVietBaiNen {
                    self.vongQuay.stopAnimating()
                }
                let pcMoi: PhongCachThietKe
                switch res {
                case .success(let kq):
                    pcMoi = PhongCachThietKe(
                        id: "custom_\(UUID().uuidString.prefix(8))",
                        ten: tenFinal,
                        moTaMacDinh: kq.moTaMacDinh,
                        moTaBoCucKhiCoChuDe: kq.moTaBoCuc,
                        laMacDinh: false
                    )
                    self.nhanTrangThai.text = "✅ Đã tạo và chọn phong cách mới “\(tenFinal)” từ ảnh mẫu!"
                    self.nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
                case .failure(let err):
                    pcMoi = PhongCachThietKe(
                        id: "custom_\(UUID().uuidString.prefix(8))",
                        ten: tenFinal,
                        moTaMacDinh: "Phong cách Poster Quảng Cáo Thương Mại 3D nổi bật theo cảm hứng “\(tenFinal)”: ánh sáng studio sắc nét, tiêu đề nổi khối bắt mắt, khung giá khuyến mãi tương phản cao, bố cục cân đối dễ đọc trên màn hình điện thoại.",
                        moTaBoCucKhiCoChuDe: "bố cục Poster Quảng Cáo 3D theo cảm hứng “\(tenFinal)” với tiêu đề nổi khối, khung giá tương phản cao và ánh sáng studio sắc nét",
                        laMacDinh: false
                    )
                    self.nhanTrangThai.text = "⚠️ Đã lưu phong cách “\(tenFinal)” (chưa phân tích chi tiết AI: \(err.localizedDescription))."
                    self.nhanTrangThai.textColor = .systemOrange
                }
                KhoPhongCachThietKe.dungChung.themPhongCachTuyChinh(pcMoi)
                self.idPhongCachDangChon = pcMoi.id
                self.capNhatComboboxPhongCach()
                self.dongBoPromptTuDongNeuChuaSuaTay()
                self.luuPhienLamViec(ngayLapTuc: true)
            }
        })
        present(tb, animated: true)
    }

    @objc func bamNhapAnhMau() {
        view.endEditing(true)
        dangChonAnhChoPhongCach = false
        dangChonAnhDangFB = false
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.selectionLimit = 1
        config.filter = .images
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc func bamXoaAnhMau() {
        anhMau = nil
        anhMauView.image = nil
        nhanChuaCoAnhMau.isHidden = false
        nutXoaAnhMau.isHidden = true
        luuDuLieuTabHienTai()
        capNhatGiaoDienThanhTabSanPham()
        dongBoPromptTuDongNeuChuaSuaTay()
        lenLichLuuPhien()
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        let laChonAnhPhongCach = dangChonAnhChoPhongCach
        let laChonAnhDangFB = dangChonAnhDangFB
        dangChonAnhChoPhongCach = false
        dangChonAnhDangFB = false
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self) else { return }
        provider.loadObject(ofClass: UIImage.self) { [weak self] obj, _ in
            guard let img = obj as? UIImage else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                if laChonAnhPhongCach {
                    self.xuLyAnhTaoPhongCachMoi(img)
                    return
                }
                if laChonAnhDangFB {
                    self.anhKetQua = img
                    self.anhKetQuaView.image = img
                    self.theAnhKetQua.isHidden = false
                    self.chonLoaiDinhKemFB.selectedSegmentIndex = 0
                    self.dongBoXemTruocDangBaiFB()
                    self.luuPhienLamViec(ngayLapTuc: true)
                    return
                }
                self.anhMau = img
                self.anhMauView.image = img
                self.nhanChuaCoAnhMau.isHidden = true
                self.nutXoaAnhMau.isHidden = false
                self.luuDuLieuTabHienTai()
                self.capNhatGiaoDienThanhTabSanPham()
                self.dongBoPromptTuDongNeuChuaSuaTay()
                self.lenLichLuuPhien()
            }
        }
    }

    // MARK: - Đọc dữ liệu nhập & gọi Gemini

    func thuThapThongTin() -> ThongTinSanPhamTruyenThong {
        luuDuLieuTabHienTai()

        let idxTyLe = max(0, min(chiSoTyLeDangChon, danhSachTyLe.count - 1))
        let tyLe = danhSachTyLe[idxTyLe]

        let idxModel = max(0, min(chiSoModelFlowDangChon, danhSachModelFlow.count - 1))
        let modelFlow = danhSachModelFlow[idxModel]

        let pc = layPhongCachDangChon()
        let spChinh = danhSachSanPham.first(where: { $0.coDuLieu }) ?? danhSachSanPham[chiSoSanPhamHienTai]
        return ThongTinSanPhamTruyenThong(
            tenSanPham: spChinh.tenSanPham,
            giaNiemYet: spChinh.giaNiemYet,
            giaKhuyenMai: spChinh.giaKhuyenMai,
            uuDai: spChinh.uuDai,
            diemNoiBat: spChinh.diemNoiBat,
            lienHe: (oLienHe.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            tyLeAnh: tyLe,
            modelFlow: modelFlow,
            phongCachAnh: pc.ten,
            moTaPhongCachMacDinh: pc.moTaMacDinh,
            moTaBoCucPhongCach: pc.moTaBoCucKhiCoChuDe,
            toneMauChuDe: (oToneMauChuDe.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            danhSachSanPham: danhSachSanPham
        )
    }

    func kiemTraHopLe(_ tt: ThongTinSanPhamTruyenThong) -> Bool {
        let coBatKySP = tt.danhSachSanPham.contains { $0.coDuLieu }
        if !coBatKySP && anhMau == nil && tt.tenSanPham.isEmpty && tt.giaKhuyenMai.isEmpty && tt.giaNiemYet.isEmpty {
            hienThongBao(tieuDe: "Thiếu thông tin", noiDung: "Hãy nhập ít nhất Tên sản phẩm / Giá bán hoặc chọn Ảnh mẫu ở ít nhất 1 tab sản phẩm trước khi tạo.")
            return false
        }
        return true
    }

    func datTrangThaiDangTai(_ dangTai: Bool, thongDiep: String, mau: UIColor? = nil) {
        nutTaoTatCa.isEnabled = !dangTai
        nutChiTaoAnh.isEnabled = !dangTai
        nutChiVietBai.isEnabled = !dangTai
        nutTaoTatCa.alpha = dangTai ? 0.65 : 1.0
        if dangTai { vongQuay.startAnimating() } else { vongQuay.stopAnimating() }
        nhanTrangThai.text = thongDiep
        nhanTrangThai.textColor = mau ?? BangMauBCTD.chuPhu
    }

    func chuanBiPromptGoogleFlow() -> String? {
        let tt = thuThapThongTin()
        guard kiemTraHopLe(tt) else { return nil }
        let promptHienTai = oPromptFlow.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !promptHienTai.isEmpty && promptHienTai != promptFlowTuTaoGanNhat {
            return promptHienTai
        }
        let coAnh = tt.danhSachSanPham.contains { $0.anhMau != nil }
        let promptMoi = DichVuTruyenThongGemini.dungChung.taoPromptChoGoogleFlow(
            thongTin: tt,
            coAnhMau: coAnh
        )
        promptFlowTuTaoGanNhat = promptMoi
        oPromptFlow.text = promptMoi
        return promptMoi
    }

    func capNhatTrangThaiNutChayNen() {
        nutHuyChayNen.isHidden = !dangChayFlowNen
        nutMoGoogleFlow.isEnabled = !dangChayFlowNen
        nutTaoVideoFlow.isEnabled = !dangChayFlowNen
        if dangChayFlowNen {
            if cheDoVideoFlowNen {
                nutTaoVideoFlow.setTitle("⏳ Đang tạo Video Google Flow chạy nền...", for: .normal)
                nutTaoVideoFlow.alpha = 0.78
                nutMoGoogleFlow.alpha = 0.55
            } else {
                nutMoGoogleFlow.setTitle("⏳ Đang tạo ảnh Google Flow chạy nền...", for: .normal)
                nutMoGoogleFlow.alpha = 0.78
                nutTaoVideoFlow.alpha = 0.55
            }
        } else {
            nutMoGoogleFlow.setTitle("🌊 Tạo ảnh Google Flow (chạy nền) + 3 bài", for: .normal)
            nutTaoVideoFlow.setTitle("🎬 Tạo Video Google Flow (chạy nền)", for: .normal)
            nutMoGoogleFlow.alpha = 1.0
            nutTaoVideoFlow.alpha = 1.0
        }
    }

    func kiemTraKetThucGiuNen(tieuDeThongBao: String? = nil, noiDungThongBao: String? = nil) {
        if !dangChayFlowNen && !dangVietBaiNen {
            if let td = tieuDeThongBao, let nd = noiDungThongBao {
                BoGiuChayNenTruyenThong.dungChung.guiThongBaoNeuDangTatManHinh(tieuDe: td, noiDung: nd)
            }
            BoGiuChayNenTruyenThong.dungChung.ketThucGiuNen()
        }
    }

    func ketThucFlowNenDoLoi(_ thongDiep: String) {
        maPhienChoAnhFlow += 1
        dangChayFlowNen = false
        cheDoVideoFlowNen = false
        dangBomPromptFlow = false
        vongQuayFlow.stopAnimating()
        capNhatTrangThaiNutChayNen()
        if !dangVietBaiNen {
            vongQuay.stopAnimating()
        }
        nhanTrangThai.text = "⚠️ " + thongDiep
        nhanTrangThai.textColor = .systemRed
        luuPhienLamViec(ngayLapTuc: true)
        kiemTraKetThucGiuNen(
            tieuDeThongBao: "⚠️ Google Flow chạy nền tạm dừng",
            noiDungThongBao: thongDiep
        )
    }

    @objc func bamHuyChayNenFlow() {
        congViecBomPromptTuDong?.cancel()
        maPhienChoAnhFlow += 1
        dangChayFlowNen = false
        cheDoVideoFlowNen = false
        dangBomPromptFlow = false
        vongQuayFlow.stopAnimating()
        capNhatTrangThaiNutChayNen()
        if !dangVietBaiNen {
            vongQuay.stopAnimating()
        }
        nhanTrangThai.text = "Đã dừng tiến trình Google Flow chạy nền."
        nhanTrangThai.textColor = BangMauBCTD.chuPhu
        kiemTraKetThucGiuNen()
    }

    @objc func bamMoGoogleFlow() {
        view.endEditing(true)
        let tt = thuThapThongTin()
        guard let prompt = chuanBiPromptGoogleFlow() else { return }
        let anhTongHop = layAnhMauTongHopChoPoster()

        promptChoDienFlow = prompt
        UIPasteboard.general.string = prompt
        soLanThuLaiTimOFlow = 0
        cheDoVideoFlowNen = false
        dangChayFlowNen = true
        capNhatTrangThaiNutChayNen()

        // Kích hoạt chế độ giữ chạy nền (âm thanh im lặng + BackgroundTask) để tắt màn hình vẫn chạy tới khi lấy xong ảnh
        BoGiuChayNenTruyenThong.dungChung.batDauGiuNen(toiDaGiay: 300)
        luuPhienLamViec(ngayLapTuc: false)

        // Giữ nguyên người dùng ở tab Tạo nội dung, tuyệt đối KHÔNG mở giao diện Google Flow
        if thanhChuyenCheDo.selectedSegmentIndex != 0 {
            thanhChuyenCheDo.selectedSegmentIndex = 0
            doiCheDoTab()
        } else {
            khungTaoNoiDung.isHidden = false
            khungGoogleFlow.isHidden = false
            khungGoogleFlow.isUserInteractionEnabled = false
            view.bringSubviewToFront(khungTaoNoiDung)
            view.bringSubviewToFront(thanhChuyenCheDo)
        }

        let soSP = max(1, tt.danhSachSanPham.filter { $0.coDuLieu }.count)
        let nhanSP = (soSP >= 2) ? "gộp \(soSP) SP · " : ""

        if kiemTraHopLe(tt) {
            dangVietBaiNen = true
            oBaiDangFB.text = "✍️ Đang tự động viết 3 phong cách bài đăng Facebook mới..."
            datTrangThaiDangTai(true, thongDiep: "🌊 [Chạy nền 1/4] Đang kết nối Google Flow (\(nhanSP)\(tt.modelFlow) · \(tt.tyLeAnh)) & viết 3 bài mẫu... (có thể tắt màn hình)", mau: BangMauBCTD.xanhChuDao)
            DichVuTruyenThongGemini.dungChung.tao3BaiDangFacebook(anhMau: anhTongHop, thongTin: tt) { [weak self] kq in
                guard let self else { return }
                self.dangVietBaiNen = false
                switch kq {
                case .success(let baiMoi):
                    self.baiDang = baiMoi
                    self.hienThiBaiDangTheoPhongCachHienTai()
                    self.luuPhienLamViec(ngayLapTuc: true)
                    if self.dangChayFlowNen {
                        self.nutTaoTatCa.isEnabled = true
                        self.nutChiTaoAnh.isEnabled = true
                        self.nutChiVietBai.isEnabled = true
                        self.nutTaoTatCa.alpha = 1.0
                        self.vongQuay.startAnimating()
                        self.nhanTrangThai.text = "✓ Đã xong 3 bài mẫu! 🌊 Google Flow vẫn đang vẽ ảnh chạy nền (có thể tắt màn hình)..."
                        self.nhanTrangThai.textColor = BangMauBCTD.xanhChuDao
                    } else {
                        self.datTrangThaiDangTai(false, thongDiep: "✅ Đã hoàn tất ảnh kết quả & 3 bài viết mẫu (đã tự lưu phiên)!", mau: BangMauBCTD.xanhLaDam)
                    }
                    if self.thanhChuyenCheDo.selectedSegmentIndex == 1 {
                        self.hienToastFlow("✓ Đã viết xong 3 bài FB (xem ở tab Tạo nội dung)", mauNen: BangMauBCTD.xanhLaDam.withAlphaComponent(0.92), giuLau: 2.5)
                    }
                case .failure(let err):
                    if self.dangChayFlowNen {
                        self.nutTaoTatCa.isEnabled = true
                        self.nutChiTaoAnh.isEnabled = true
                        self.nutChiVietBai.isEnabled = true
                        self.nutTaoTatCa.alpha = 1.0
                        self.vongQuay.startAnimating()
                        self.nhanTrangThai.text = "⚠️ Lỗi viết bài: \(err.localizedDescription) · 🌊 Google Flow vẫn đang chạy nền..."
                        self.nhanTrangThai.textColor = .systemOrange
                    } else {
                        self.datTrangThaiDangTai(false, thongDiep: "⚠️ Lỗi viết bài nền: \(err.localizedDescription)", mau: .systemRed)
                    }
                }
                self.kiemTraKetThucGiuNen(
                    tieuDeThongBao: "✅ Đã hoàn thành tab Truyền thông",
                    noiDungThongBao: "Ảnh kết quả và 3 bài viết mẫu đã sẵn sàng trong ứng dụng."
                )
            }
        } else {
            vongQuay.startAnimating()
            nhanTrangThai.text = "🌊 [Chạy nền 1/4] Đang kết nối Google Flow (\(nhanSP)\(tt.modelFlow) · \(tt.tyLeAnh))... (có thể tắt màn hình)"
            nhanTrangThai.textColor = BangMauBCTD.xanhChuDao
        }

        canTaoDuAnMoiFlow = true
        let urlHienTai = webViewFlow.url?.absoluteString.lowercased() ?? ""
        if daTaiTrangFlow && (urlHienTai == "https://flow.google.com/" || urlHienTai == "https://flow.google.com") {
            canTaoDuAnMoiFlow = false
            nhanTrangThai.text = "🌊 [Chạy nền 2/4] Đang tạo dự án mới, gửi ảnh mẫu & điền prompt vào Google Flow..."
            nhanTrangThai.textColor = BangMauBCTD.xanhChuDao
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self, self.dangChayFlowNen else { return }
                self.bomPromptVaoWebViewFlow(prompt, tuDong: true, tuTaoDuAnMoi: true)
            }
        } else {
            taiTrangGoogleFlow()
        }
    }

    @objc func bamTaoVideoGoogleFlow() {
        view.endEditing(true)
        let tt = thuThapThongTin()
        guard kiemTraHopLe(tt) || anhKetQua != nil else { return }

        let promptHienTai = oPromptFlow.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let coAnh = tt.danhSachSanPham.contains { $0.anhMau != nil } || anhKetQua != nil
        let promptVideo: String
        if !promptHienTai.isEmpty && promptHienTai != promptFlowTuTaoGanNhat {
            promptVideo = promptHienTai
        } else {
            promptVideo = DichVuTruyenThongGemini.dungChung.taoPromptVideoChoGoogleFlow(thongTin: tt, coAnhMau: coAnh)
        }

        promptChoDienFlow = promptVideo
        UIPasteboard.general.string = promptVideo
        soLanThuLaiTimOFlow = 0
        cheDoVideoFlowNen = true
        dangChayFlowNen = true
        capNhatTrangThaiNutChayNen()

        BoGiuChayNenTruyenThong.dungChung.batDauGiuNen(toiDaGiay: 420)
        luuPhienLamViec(ngayLapTuc: false)

        if thanhChuyenCheDo.selectedSegmentIndex != 0 {
            thanhChuyenCheDo.selectedSegmentIndex = 0
            doiCheDoTab()
        } else {
            khungTaoNoiDung.isHidden = false
            khungGoogleFlow.isHidden = false
            khungGoogleFlow.isUserInteractionEnabled = false
            view.bringSubviewToFront(khungTaoNoiDung)
            view.bringSubviewToFront(thanhChuyenCheDo)
        }

        vongQuay.startAnimating()
        let tyLeVideo = (tt.tyLeAnh == "16:9" || tt.tyLeAnh == "4:3") ? "16:9" : "9:16"
        nhanTrangThai.text = "🎬 [Video nền 1/4] Đang kết nối Google Flow (Video \(tyLeVideo))... (có thể tắt màn hình)"
        nhanTrangThai.textColor = .systemIndigo

        canTaoDuAnMoiFlow = true
        let urlHienTai = webViewFlow.url?.absoluteString.lowercased() ?? ""
        if daTaiTrangFlow && (urlHienTai == "https://flow.google.com/" || urlHienTai == "https://flow.google.com") {
            canTaoDuAnMoiFlow = false
            nhanTrangThai.text = "🎬 [Video nền 2/4] Đang tạo dự án mới, chuyển tab Video & gửi prompt..."
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self, self.dangChayFlowNen else { return }
                self.bomPromptVaoWebViewFlow(promptVideo, tuDong: true, tuTaoDuAnMoi: true)
            }
        } else {
            taiTrangGoogleFlow()
        }
    }

    @objc func bamXemVideo() {
        guard let url = videoKetQuaURL, FileManager.default.fileExists(atPath: url.path) else { return }
        let player = AVPlayer(url: url)
        let vc = AVPlayerViewController()
        vc.player = player
        present(vc, animated: true) {
            player.play()
        }
    }

    @objc func bamLuuVideo() {
        guard let url = videoKetQuaURL, FileManager.default.fileExists(atPath: url.path) else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard let self else { return }
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    self.hienThongBao(tieuDe: "Chưa có quyền Thư viện ảnh", noiDung: "Vào Cài đặt → V2 ĐMX → Ảnh để cấp quyền lưu video.")
                }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { ok, err in
                DispatchQueue.main.async {
                    if ok {
                        self.hienThongBao(tieuDe: "Đã lưu video", noiDung: "Video truyền thông đã được lưu vào Thư viện ảnh.")
                    } else {
                        self.hienThongBao(tieuDe: "Không lưu được video", noiDung: err?.localizedDescription ?? "Lỗi lưu video.")
                    }
                }
            }
        }
    }

    @objc func bamChiaSeVideo() {
        guard let url = videoKetQuaURL, FileManager.default.fileExists(atPath: url.path) else { return }
        let caption = (oBaiDangFB.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !caption.isEmpty {
            UIPasteboard.general.string = caption
        }
        var items: [Any] = [url]
        if !caption.isEmpty { items.append(caption) }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.sourceView = nutChiaSeVideo
            pop.sourceRect = nutChiaSeVideo.bounds
        }
        present(vc, animated: true)
    }

    @objc func bamCopyPromptFlow() {
        view.endEditing(true)
        guard let prompt = chuanBiPromptGoogleFlow() else { return }
        UIPasteboard.general.string = prompt
        nhanTrangThai.text = "Đã tạo & sao chép prompt Google Flow vào bộ nhớ tạm."
        nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
    }

    @objc func bamHuongDanFlow() {
        view.endEditing(true)
        if let prompt = chuanBiPromptGoogleFlow() {
            promptChoDienFlow = prompt
            UIPasteboard.general.string = prompt
        }
        bamMoSafariTrongApp()
    }

    @objc func bamTaoTatCa() {
        view.endEditing(true)
        let tt = thuThapThongTin()
        guard kiemTraHopLe(tt) else { return }
        let anhTongHop = layAnhMauTongHopChoPoster()

        datTrangThaiDangTai(true, thongDiep: "⚡ Gemini đang tạo ảnh truyền thông & viết 3 phong cách bài đăng...")

        let nhom = DispatchGroup()
        var kqAnh: Result<UIImage, Error>?
        var kqBai: Result<KetQua3BaiDangFacebook, Error>?

        nhom.enter()
        DichVuTruyenThongGemini.dungChung.taoAnhTruyenThong(anhMau: anhTongHop, thongTin: tt) { res in
            kqAnh = res
            nhom.leave()
        }

        nhom.enter()
        DichVuTruyenThongGemini.dungChung.tao3BaiDangFacebook(anhMau: anhTongHop, thongTin: tt) { res in
            kqBai = res
            nhom.leave()
        }

        nhom.notify(queue: .main) { [weak self] in
            guard let self else { return }
            var cacLoi: [String] = []
            if case .success(let img) = kqAnh {
                let anhSach = self.nangCapLen1KNeuCan(self.catVienTrangTuDong(img))
                self.anhKetQua = anhSach
                self.anhKetQuaView.image = anhSach
                self.theAnhKetQua.isHidden = false
                self.dongBoXemTruocDangBaiFB()
            } else if case .failure(let err) = kqAnh {
                cacLoi.append("Ảnh: \(err.localizedDescription)")
            }

            if case .success(let bai) = kqBai {
                self.baiDang = bai
                self.hienThiBaiDangTheoPhongCachHienTai()
            } else if case .failure(let err) = kqBai {
                cacLoi.append("Bài đăng: \(err.localizedDescription)")
            }

            if cacLoi.isEmpty {
                self.datTrangThaiDangTai(false, thongDiep: "✅ Đã tạo xong ảnh truyền thông và 3 phong cách bài đăng Facebook!", mau: BangMauBCTD.xanhLaDam)
            } else {
                self.datTrangThaiDangTai(false, thongDiep: "⚠️ " + cacLoi.joined(separator: "\n"), mau: .systemRed)
            }
            self.luuPhienLamViec(ngayLapTuc: true)
        }
    }

    @objc func bamChiTaoAnh() {
        view.endEditing(true)
        let tt = thuThapThongTin()
        guard kiemTraHopLe(tt) else { return }
        let anhTongHop = layAnhMauTongHopChoPoster()

        datTrangThaiDangTai(true, thongDiep: "🎨 Gemini đang tạo ảnh truyền thông...")
        DichVuTruyenThongGemini.dungChung.taoAnhTruyenThong(anhMau: anhTongHop, thongTin: tt) { [weak self] res in
            guard let self else { return }
            switch res {
            case .success(let img):
                let anhSach = self.nangCapLen1KNeuCan(self.catVienTrangTuDong(img))
                self.anhKetQua = anhSach
                self.anhKetQuaView.image = anhSach
                self.theAnhKetQua.isHidden = false
                self.dongBoXemTruocDangBaiFB()
                self.datTrangThaiDangTai(false, thongDiep: "✅ Đã tạo xong ảnh truyền thông mới!", mau: BangMauBCTD.xanhLaDam)
                self.luuPhienLamViec(ngayLapTuc: true)
            case .failure(let err):
                self.datTrangThaiDangTai(false, thongDiep: "⚠️ Lỗi tạo ảnh: \(err.localizedDescription)", mau: .systemRed)
            }
        }
    }

    @objc func bamChiVietBai() {
        view.endEditing(true)
        let tt = thuThapThongTin()
        guard kiemTraHopLe(tt) else { return }
        let anhTongHop = layAnhMauTongHopChoPoster()

        _ = chuanBiPromptGoogleFlow()
        oBaiDangFB.text = "✍️ Đang viết lại 3 phong cách bài đăng Facebook mới..."
        datTrangThaiDangTai(true, thongDiep: "✍️ Gemini Flash-Lite đang viết 3 phong cách bài đăng Facebook...")
        DichVuTruyenThongGemini.dungChung.tao3BaiDangFacebook(anhMau: anhTongHop, thongTin: tt) { [weak self] res in
            guard let self else { return }
            switch res {
            case .success(let bai):
                self.baiDang = bai
                self.hienThiBaiDangTheoPhongCachHienTai()
                self.oBaiDangFB.setContentOffset(.zero, animated: false)
                self.datTrangThaiDangTai(false, thongDiep: "✅ Đã cập nhật 3 phong cách bài đăng Facebook mới ở bên dưới!", mau: BangMauBCTD.xanhLaDam)
                self.luuPhienLamViec(ngayLapTuc: true)
            case .failure(let err):
                self.hienThiBaiDangTheoPhongCachHienTai()
                self.datTrangThaiDangTai(false, thongDiep: "⚠️ Lỗi viết bài: \(err.localizedDescription)", mau: .systemRed)
            }
        }
    }

    // MARK: - Chuyển đổi 3 phong cách bài đăng & Lưu / Chia sẻ

    static let vanBanChoBaiDang = "Nội dung bài đăng Facebook theo 3 phong cách (Hài hước, Chuyên nghiệp, Chốt sale) sẽ hiển thị ở đây sau khi tạo."

    func luuLaiBaiDangHienTaiTuTextView() {
        let text = oBaiDangFB.text ?? ""
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == Self.vanBanChoBaiDang
            || trimmed.hasPrefix("✍️ Đang tự động viết")
            || trimmed.hasPrefix("✍️ Đang viết lại") {
            return
        }
        switch chiSoPhongCachHienTai {
        case 0: baiDang.haiHuoc = text
        case 1: baiDang.chuyenNghiep = text
        default: baiDang.chotSale = text
        }
    }

    func hienThiBaiDangTheoPhongCachHienTai() {
        chiSoPhongCachHienTai = chonPhongCachBai.selectedSegmentIndex
        switch chiSoPhongCachHienTai {
        case 0: oBaiDangFB.text = baiDang.haiHuoc
        case 1: oBaiDangFB.text = baiDang.chuyenNghiep
        default: oBaiDangFB.text = baiDang.chotSale
        }
        dongBoXemTruocDangBaiFB()
    }

    @objc func doiPhongCachBai() {
        luuLaiBaiDangHienTaiTuTextView()
        hienThiBaiDangTheoPhongCachHienTai()
        lenLichLuuPhien()
    }

    func textViewDidChange(_ textView: UITextView) {
        if textView === oBaiDangFB {
            luuLaiBaiDangHienTaiTuTextView()
            if !dangDongBoTextFB {
                dangDongBoTextFB = true
                oNoiDungDangFB.text = layNoiDungBaiDangThucTe()
                dangDongBoTextFB = false
            }
            lenLichLuuPhien()
        } else if textView === oNoiDungDangFB {
            if !dangDongBoTextFB {
                dangDongBoTextFB = true
                oBaiDangFB.text = oNoiDungDangFB.text
                dangDongBoTextFB = false
                luuLaiBaiDangHienTaiTuTextView()
                lenLichLuuPhien()
            }
        } else if textView === oDiemNoiBat {
            khiThayDoiThongTinSanPham()
        } else if textView === oPromptFlow {
            lenLichLuuPhien()
        }
    }

    // MARK: - Lưu & Khôi phục phiên làm việc bền vững

    func lenLichLuuPhien() {
        congViecLuuPhien?.cancel()
        let cv = DispatchWorkItem { [weak self] in
            self?.luuPhienLamViec(ngayLapTuc: false)
        }
        congViecLuuPhien = cv
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: cv)
    }

    func luuPhienLamViec(ngayLapTuc: Bool) {
        congViecLuuPhien?.cancel()
        luuDuLieuTabHienTai()
        luuLaiBaiDangHienTaiTuTextView()
        KhoPhienTruyenThong.dungChung.luuPhien(
            danhSachSanPham: danhSachSanPham,
            chiSoSanPhamHienTai: chiSoSanPhamHienTai,
            lienHe: oLienHe.text ?? "",
            chiSoTyLe: chiSoTyLeDangChon,
            chiSoModelFlow: chiSoModelFlowDangChon,
            chiSoPhongCachAnh: danhSachPhongCach.firstIndex(where: { $0.id == idPhongCachDangChon }) ?? 0,
            idPhongCachDangChon: idPhongCachDangChon,
            toneMauChuDe: oToneMauChuDe.text ?? "",
            promptFlow: oPromptFlow.text ?? "",
            promptFlowTuTaoGanNhat: promptFlowTuTaoGanNhat,
            baiDang: baiDang,
            chiSoPhongCachBai: chonPhongCachBai.selectedSegmentIndex,
            trangThaiCuoi: nhanTrangThai.text ?? "",
            anhKetQua: anhKetQua,
            ngayLapTuc: ngayLapTuc
        )
    }

    func khoiPhucPhienLamViec() {
        guard let phien = KhoPhienTruyenThong.dungChung.taiPhien() else { return }
        let dl = phien.duLieu
        danhSachSanPham = phien.danhSachSanPham
        chiSoSanPhamHienTai = max(0, min(dl.chiSoSanPhamHienTai, danhSachSanPham.count - 1))

        oLienHe.text = dl.lienHe
        if dl.chiSoTyLe >= 0 && dl.chiSoTyLe < danhSachTyLe.count {
            chiSoTyLeDangChon = dl.chiSoTyLe
        }
        if dl.chiSoModelFlow >= 0 && dl.chiSoModelFlow < danhSachModelFlow.count {
            chiSoModelFlowDangChon = dl.chiSoModelFlow
        }
        capNhatComboboxTyLeVaModel()
        danhSachPhongCach = KhoPhongCachThietKe.dungChung.layTatCaPhongCach()
        if let savedId = dl.idPhongCachDangChon, danhSachPhongCach.contains(where: { $0.id == savedId }) {
            idPhongCachDangChon = savedId
        } else if dl.chiSoPhongCachAnh == 2 {
            idPhongCachDangChon = "flash_sale"
        } else {
            idPhongCachDangChon = "don_gian"
        }
        capNhatComboboxPhongCach()
        oToneMauChuDe.text = dl.toneMauChuDe ?? ""
        promptFlowTuTaoGanNhat = dl.promptFlowTuTaoGanNhat
        oPromptFlow.text = dl.promptFlow

        napDuLieuTabHienTaiLenGiaoDien()
        if !dl.promptFlow.isEmpty {
            oPromptFlow.text = dl.promptFlow
        }

        if let imgKQ = phien.anhKetQua {
            anhKetQua = imgKQ
            anhKetQuaView.image = imgKQ
            theAnhKetQua.isHidden = false
        }
        if let vidURL = phien.videoKetQuaURL {
            videoKetQuaURL = vidURL
            capNhatGiaoDienVideoKetQua(url: vidURL)
        }

        baiDang = KetQua3BaiDangFacebook(
            haiHuoc: dl.baiDangHaiHuoc,
            chuyenNghiep: dl.baiDangChuyenNghiep,
            chotSale: dl.baiDangChotSale
        )
        if dl.chiSoPhongCachBai >= 0 && dl.chiSoPhongCachBai < chonPhongCachBai.numberOfSegments {
            chonPhongCachBai.selectedSegmentIndex = dl.chiSoPhongCachBai
        }
        let coBai = !baiDang.haiHuoc.isEmpty || !baiDang.chuyenNghiep.isEmpty || !baiDang.chotSale.isEmpty
        if coBai {
            hienThiBaiDangTheoPhongCachHienTai()
        }
        dongBoXemTruocDangBaiFB()

        if phien.anhKetQua != nil || phien.videoKetQuaURL != nil || coBai {
            let df = DateFormatter()
            df.dateFormat = "HH:mm dd/MM"
            nhanTrangThai.text = "♻️ Đã khôi phục phiên làm việc gần nhất (\(df.string(from: dl.thoiGianLuu))) — còn nguyên ảnh kết quả & bài viết mẫu."
            nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
        } else if !dl.trangThaiCuoi.isEmpty {
            nhanTrangThai.text = dl.trangThaiCuoi
        }
    }

    @objc func bamPhienMoi() {
        view.endEditing(true)
        let tb = UIAlertController(
            title: "Tạo phiên làm việc mới?",
            message: "Ảnh kết quả, 3 bài viết mẫu và thông tin sản phẩm của phiên cũ sẽ được xoá sạch để bắt đầu bài mới.",
            preferredStyle: .alert
        )
        tb.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        tb.addAction(UIAlertAction(title: "Xoá & Tạo mới", style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.bamHuyChayNenFlow()
            self.danhSachSanPham = [MucSanPhamPoster()]
            self.chiSoSanPhamHienTai = 0
            self.oLienHe.text = ""
            self.oToneMauChuDe.text = ""
            self.oPromptFlow.text = ""
            self.promptFlowTuTaoGanNhat = ""
            self.promptChoDienFlow = ""
            self.anhKetQua = nil
            self.anhKetQuaView.image = nil
            self.theAnhKetQua.isHidden = true
            self.videoKetQuaURL = nil
            self.capNhatGiaoDienVideoKetQua(url: nil)
            self.baiDang = KetQua3BaiDangFacebook()
            self.chonPhongCachBai.selectedSegmentIndex = 0
            self.chiSoPhongCachHienTai = 0
            self.oBaiDangFB.text = "Nội dung bài đăng Facebook theo 3 phong cách (Hài hước, Chuyên nghiệp, Chốt sale) sẽ hiển thị ở đây sau khi tạo."
            self.dongBoXemTruocDangBaiFB()
            self.napDuLieuTabHienTaiLenGiaoDien()
            self.nhanTrangThai.text = "Đã tạo phiên làm việc mới."
            self.nhanTrangThai.textColor = BangMauBCTD.chuPhu
            KhoPhienTruyenThong.dungChung.xoaPhien()
        })
        present(tb, animated: true)
    }

    @objc func bamCopyBaiDang() {
        view.endEditing(true)
        let text = (oBaiDangFB.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        UIPasteboard.general.string = text
        nhanTrangThai.text = "📋 Đã sao chép bài đăng vào bộ nhớ tạm!"
        nhanTrangThai.textColor = BangMauBCTD.xanhLaDam
    }

    func chuanHoaDuLieuAnhDeLuu(_ img: UIImage) -> Data? {
        return autoreleasepool {
            // Vẽ lại ra CGImage chuẩn sRGB rồi xuất PNG (tránh lỗi -1 "Lỗi không xác định" của iOS khi lưu ảnh WebP/dữ liệu từ WebView)
            let w = max(1, Int((img.size.width * img.scale).rounded()))
            let h = max(1, Int((img.size.height * img.scale).rounded()))
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1.0
            fmt.opaque = false
            let anhChuan = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: fmt).image { _ in
                img.draw(in: CGRect(x: 0, y: 0, width: w, height: h))
            }
            return anhChuan.pngData() ?? anhChuan.jpegData(compressionQuality: 0.96)
        }
    }

    @objc func bamLuuAnh() {
        guard let img = anhKetQua else { return }
        guard let dataAnh = chuanHoaDuLieuAnhDeLuu(img) else {
            hienThongBao(tieuDe: "Không lưu được ảnh", noiDung: "Không chuyển đổi được dữ liệu ảnh để lưu.")
            return
        }

        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard let self else { return }
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    self.hienThongBao(
                        tieuDe: "Chưa có quyền Thư viện ảnh",
                        noiDung: "Vào Cài đặt → Tổng Hợp ĐMX → Ảnh và chọn “Chỉ thêm ảnh” hoặc “Truy cập đầy đủ” để lưu ảnh."
                    )
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: dataAnh, options: nil)
            }) { thanhCong, loi in
                DispatchQueue.main.async {
                    if thanhCong {
                        self.hienThongBao(tieuDe: "Đã lưu ảnh", noiDung: "Ảnh truyền thông đã được lưu vào Thư viện ảnh của bạn.")
                    } else {
                        self.hienThongBao(tieuDe: "Không lưu được ảnh", noiDung: loi?.localizedDescription ?? "Không ghi được vào Thư viện ảnh.")
                    }
                }
            }
        }
    }

    @objc func bamChiaSeAnh() {
        guard let img = anhKetQua else { return }
        let caption = (oBaiDangFB.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !caption.isEmpty {
            UIPasteboard.general.string = caption
        }
        var items: [Any] = [img]
        if !caption.isEmpty { items.append(caption) }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.sourceView = nutChiaSeAnh
            pop.sourceRect = nutChiaSeAnh.bounds
        }
        present(vc, animated: true)
    }

    func hienThongBao(tieuDe: String, noiDung: String) {
        let tb = UIAlertController(title: tieuDe, message: noiDung, preferredStyle: .alert)
        tb.addAction(UIAlertAction(title: "Đóng", style: .default))
        present(tb, animated: true)
    }
}
