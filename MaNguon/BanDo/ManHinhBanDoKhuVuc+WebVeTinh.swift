import UIKit
import MapKit
import CoreLocation
import Security

extension ManHinhBanDoKhuVuc {
    // MARK: - Cụm Web Vệ Tinh Riêng & Bản Nháp Tuyến

    func capNhatTrangThaiQuyenChotTuyen() {
        let duocDungWeb = DichVuDongBo.dungChung.choDungWeb
        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh
        let soTuyenHienTai = keHoachMaTran?.cacTuyen.count ?? 0

        if duocDungWeb {
            khungQuyenChotTuyen.backgroundColor = BangMauBCTD.xanhDatNenDong
            khungQuyenChotTuyen.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.5).cgColor
            nhanQuyenChotTuyen.textColor = BangMauBCTD.xanhDatChu
            nhanQuyenChotTuyen.text = "🌐 Web riêng: ?w=\(tenant)  •  🛣️ \(soTuyenHienTai) tuyến (tự đồng bộ độc lập)"

            hangNutQuyen.isHidden = false
            hangNutQuyenDuoi.isHidden = false
            nutPhatHanhHoacGuiNhap.isHidden = false
            nutPhatHanhHoacGuiNhap.setTitle("🚀 Đẩy tuyến Web", for: .normal)
            nutPhatHanhHoacGuiNhap.setTitleColor(.white, for: .normal)
            nutPhatHanhHoacGuiNhap.backgroundColor = BangMauBCTD.xanhLaDam
            nutPhatHanhHoacGuiNhap.layer.borderWidth = 0

            nutMoBanNhapTuyen.isHidden = false
            nutMoBanNhapTuyen.setTitle("👥 PG/NV & Web", for: .normal)
            nutMoBanNhapTuyen.setTitleColor(.white, for: .normal)
            nutMoBanNhapTuyen.backgroundColor = BangMauBCTD.xanhChuDao
            nutMoBanNhapTuyen.layer.borderWidth = 0

            nutDanLichNVNhanh.isHidden = false
        } else {
            khungQuyenChotTuyen.backgroundColor = BangMauBCTD.nenThePhu
            khungQuyenChotTuyen.layer.borderColor = BangMauBCTD.vienThe.cgColor
            nhanQuyenChotTuyen.textColor = BangMauBCTD.chuPhu
            nhanQuyenChotTuyen.text = "🔒 Chưa cấp quyền Web vệ tinh • Liên hệ Admin bật 🌐 Web vệ tinh để có cụm PG & Check-in riêng"

            hangNutQuyen.isHidden = true
            hangNutQuyenDuoi.isHidden = true
            nutPhatHanhHoacGuiNhap.isHidden = true
            nutMoBanNhapTuyen.isHidden = true
            nutDanLichNVNhanh.isHidden = true
        }

        if duocDungWeb, let khWeb = keHoachChinhThucTuWeb, !khWeb.cacTuyen.isEmpty {
            nutTaiBanChinhThucTuWeb.isHidden = false
            nutTaiBanChinhThucTuWeb.setTitle("⬇️ Web (\(khWeb.cacTuyen.count)T)", for: .normal)
        } else {
            nutTaiBanChinhThucTuWeb.isHidden = true
        }

        if let preview = banNhapDangXemThu {
            khungXemThuBanNhap.isHidden = false
            nhanXemThuBanNhap.text = "👁️ Đang xem thử bản nháp “\(preview.draft.tieuDe)” của \(preview.draft.nguoiGuiTen) (\(preview.draft.soTuyen) tuyến • \(preview.draft.soBuoi) buổi)"
            nutDuyetBanNhapXemThu.isHidden = !duocDungWeb
        } else {
            khungXemThuBanNhap.isHidden = true
        }

        capNhatMenuCongDMX275()
        capNhatThanhTomTatBanDo()
    }

    @objc func bamPhatHanhHoacGuiBanNhap() {
        guard DichVuDongBo.dungChung.choDungWeb else {
            hienThongBao(
                tieuDe: "🔒 Chưa cấp quyền Web vệ tinh",
                noiDung: "Tài khoản \"\(DichVuDongBo.dungChung.tenDangNhap)\" chưa được Admin bật quyền dùng Web vệ tinh riêng."
            )
            return
        }
        guard let kh = keHoachMaTran, !kh.cacTuyen.isEmpty else {
            hienThongBao(
                tieuDe: "Chưa có tuyến phát tờ rơi",
                noiDung: "Hãy bấm “⚡ Phân lịch xoay vòng” hoặc quét điểm & tạo tuyến trước."
            )
            return
        }
        if banNhapDangXemThu != nil {
            hienThongBao(
                tieuDe: "Đang xem thử bản nháp",
                noiDung: "Hãy bấm “✅ Duyệt & Áp dụng” hoặc “✖️ Thoát xem thử” trên thanh vàng ở Tab Bản đồ trước."
            )
            return
        }

        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh.uppercased()
        hienHopXacNhanDMX(
            tieuDe: "🚀 Đẩy \(kh.cacTuyen.count) tuyến lên Web riêng (\(tenant))?",
            noiDung: "Web vệ tinh cụm \(tenant) sẽ cập nhật đúng \(kh.cacTuyen.count) tuyến và \(kh.cacO.count) buổi phân công cho PG/NV check-in (không ảnh hưởng các tài khoản khác).",
            nutXacNhan: "Đẩy lên Web riêng"
        ) { [weak self] in
            self?.dongBoLichLenDMX275Nen(hienKetQua: true)
        }
    }

    func moHopGuiBanNhap() {
        guard let kh = keHoachMaTran, !kh.cacTuyen.isEmpty else {
            hienThongBao(tieuDe: "Chưa có tuyến để gửi nháp", noiDung: "Hãy chia tuyến trước rồi bấm gửi bản nháp.")
            return
        }
        let macDinhTD = kh.nhanTuan.isEmpty ? "Bản nháp \(kh.cacTuyen.count) tuyến" : "\(kh.nhanTuan) (\(kh.cacTuyen.count) tuyến)"
        hienHopThoaiDMX(
            tieuDe: "📝 Gửi bản nháp chia tuyến",
            huongDan: "Gửi \(kh.cacTuyen.count) tuyến • \(kh.cacO.count) buổi để “\(nguoiChotTuyenHienTai)” xem trên bản đồ và duyệt áp dụng lên web DMX275.",
            cacTruong: [
                TruongNhapDMX(nhan: "Tiêu đề bản nháp", goiY: "VD: Bản nháp chia \(kh.cacTuyen.count) tuyến tuần này", giaTriMacDinh: macDinhTD),
                TruongNhapDMX(nhan: "Ghi chú thêm (tùy chọn)", goiY: "Ghi chú cho \(nguoiChotTuyenHienTai)")
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(tieuDe: "Gửi bản nháp", kieu: .chinh, khiBam: { [weak self] vals in
                    guard let self else { return }
                    let tieuDe = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let ghiChu = (vals.count > 1 ? vals[1] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let dau = self.danhSachTamDangChonDeQuet().first?.toaDo ?? self.tamQuet
                    self.vongQuayDMX275.startAnimating()
                    BoDongBoCheckInPWA.dungChung.guiBanNhapLichPhanTuyen(
                        keHoach: kh,
                        tamToaDo: dau,
                        tieuDe: tieuDe.isEmpty ? "Bản nháp \(kh.cacTuyen.count) tuyến" : tieuDe,
                        ghiChu: ghiChu
                    ) { [weak self] res in
                        guard let self else { return }
                        self.vongQuayDMX275.stopAnimating()
                        switch res {
                        case .success(let msg):
                            self.nhanTrangThaiDongBo.text = "📝 Đã gửi bản nháp (\(kh.cacTuyen.count) tuyến) chờ \(self.nguoiChotTuyenHienTai) duyệt"
                            self.hienThongBao(tieuDe: "✅ Đã gửi bản nháp", noiDung: msg)
                        case .failure(let loi):
                            self.hienThongBao(tieuDe: "Chưa gửi được bản nháp", noiDung: loi.localizedDescription)
                        }
                    }
                })
            ]
        )
    }

    @objc func bamMoHopBanNhapTuyen() {
        let vc = HopBanNhapTuyenToRoiViewController(
            khiXemThuBanNhap: { [weak self] draft, kh in
                self?.batDauXemThuBanNhap(draft: draft, keHoach: kh)
            },
            khiDuyetThanhCong: { [weak self] draft, kh in
                self?.apDungBanNhapDaDuyet(draft: draft, keHoach: kh)
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    func batDauXemThuBanNhap(draft: DichVuDongBo.BanNhapTuyenToRoiDMX, keHoach: KeHoachMaTranTuan) {
        let banGocTruocDo = banNhapDangXemThu?.keHoachTruocDo ?? keHoachMaTran
        banNhapDangXemThu = (draft: draft, keHoachTruocDo: banGocTruocDo)
        keHoachMaTran = keHoach
        tuyenDangLocTrenBanDo = nil
        capNhatGiaoDienMaTran()
        capNhatTrangThaiQuyenChotTuyen()
        chuyenSangTabBanDoVaCuonDenBanDo()
    }

    @objc func bamThoatXemThuBanNhap() {
        guard let preview = banNhapDangXemThu else { return }
        banNhapDangXemThu = nil
        keHoachMaTran = preview.keHoachTruocDo
        if let khCu = preview.keHoachTruocDo {
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khCu)
        }
        tuyenDangLocTrenBanDo = nil
        capNhatGiaoDienMaTran()
    }

    @objc func bamDuyetBanNhapDangXemThu() {
        guard let preview = banNhapDangXemThu else { return }
        let draft = preview.draft
        let khXem = keHoachMaTran
        let ac = UIAlertController(
            title: "✅ Duyệt & Áp dụng bản nháp này?",
            message: "Bản nháp “\(draft.tieuDe)” (\(draft.soTuyen) tuyến • do \(draft.nguoiGuiTen) gửi) sẽ trở thành tuyến chính thức trên web DMX275 ngay lập tức.",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "Duyệt & Phát hành", style: .default) { [weak self] _ in
            guard let self else { return }
            self.vongQuayDMX275.startAnimating()
            DichVuDongBo.dungChung.duyetBanNhapToRoi(draftId: draft.id) { [weak self] res in
                guard let self else { return }
                self.vongQuayDMX275.stopAnimating()
                switch res {
                case .success:
                    self.apDungBanNhapDaDuyet(draft: draft, keHoach: khXem)
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa duyệt được", noiDung: loi.localizedDescription)
                }
            }
        })
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(ac, animated: true)
    }

    func apDungBanNhapDaDuyet(draft: DichVuDongBo.BanNhapTuyenToRoiDMX, keHoach: KeHoachMaTranTuan?) {
        banNhapDangXemThu = nil
        if let kh = keHoach {
            keHoachMaTran = kh
            keHoachChinhThucTuWeb = kh
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
        }
        tuyenDangLocTrenBanDo = nil
        capNhatGiaoDienMaTran()
        capNhatTrangThaiQuyenChotTuyen()
        dongBoToanBoTuDMX275(imLang: true)
        hienThongBao(
            tieuDe: "✅ Đã duyệt & Áp dụng lên Web",
            noiDung: "Bản nháp “\(draft.tieuDe)” (\(draft.soTuyen) tuyến • do \(draft.nguoiGuiTen) gửi) đã được phát hành chính thức lên web DMX275."
        )
    }

    @objc func bamTaiBanChinhThucTuWeb() {
        guard let khWeb = keHoachChinhThucTuWeb, !khWeb.cacTuyen.isEmpty else {
            hienThongBao(tieuDe: "Chưa có bản chính thức trên web", noiDung: "Hãy bấm “🔄 Đồng bộ” để kiểm tra lại tuyến đang phát hành trên DMX275.")
            return
        }
        let nguoiStr = (nguoiCapNhatWebGanNhat?.isEmpty == false) ? nguoiCapNhatWebGanNhat! : nguoiChotTuyenHienTai
        let ac = UIAlertController(
            title: "⬇️ Tải bản tuyến chính thức từ web?",
            message: "Thay thế tuyến hiện tại trên máy bằng \(khWeb.cacTuyen.count) tuyến chính thức đang chạy trên DMX275 (cập nhật bởi \(nguoiStr)).",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "Tải về máy", style: .default) { [weak self] _ in
            guard let self else { return }
            self.banNhapDangXemThu = nil
            self.keHoachMaTran = khWeb
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khWeb)
            self.tuyenDangLocTrenBanDo = nil
            self.capNhatGiaoDienMaTran()
            self.capNhatTrangThaiQuyenChotTuyen()
            self.chuyenSangTabBanDoVaCuonDenBanDo()
        })
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(ac, animated: true)
    }

    func moHopDoiLinkCongDMX275() {
        let ac = UIAlertController(
            title: "Địa chỉ cổng DMX275",
            message: "Nhập link Cloudflare Pages hoặc tên miền riêng của DMX275 để copy/mở nhanh cho PG & NV.",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = KhoMaTranPhatToRoi.linkCongDMX275MacDinh
            tf.text = KhoMaTranPhatToRoi.dungChung.layLinkCongDMX275()
            tf.keyboardType = .URL
            tf.autocapitalizationType = .none
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self, weak ac] _ in
            let raw = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if raw.isEmpty || raw.lowercased().hasPrefix("https://") {
                KhoMaTranPhatToRoi.dungChung.luuLinkCongDMX275(raw)
                self?.capNhatMenuCongDMX275()
            } else {
                self?.hienThongBao(tieuDe: "Đường dẫn chưa hợp lệ", noiDung: "Vui lòng nhập link bắt đầu bằng https://")
            }
        })
        ac.addAction(UIAlertAction(title: "Mặc định", style: .default) { [weak self] _ in
            KhoMaTranPhatToRoi.dungChung.luuLinkCongDMX275("")
            self?.capNhatMenuCongDMX275()
        })
        ac.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(ac, animated: true)
    }

    func capNhatMenuChonTuanPG() {
        if !danhSachKhoiPG.isEmpty {
            nutChonTuanPG.isHidden = false
            let dangChon = khoiLichPG?.tenTuan ?? danhSachKhoiPG.first?.tenTuan ?? "Chọn tuần"
            let slChon = khoiLichPG?.danhSachNguoi.count ?? 0
            nutChonTuanPG.setTitle("\(dangChon) (\(slChon) PG) ▾", for: .normal)
            nutChonTuanPG.menu = UIMenu(title: "Chọn tuần lịch PG (DMX275)", children: danhSachKhoiPG.map { khoi in
                let isSelected = (khoi.id == khoiLichPG?.id)
                let moTaSL = khoi.danhSachNguoi.isEmpty ? "Chưa đăng ký ca" : "\(khoi.danhSachNguoi.count) PG"
                let title = "\(khoi.tenTuan) — \(moTaSL)"
                return UIAction(title: title, state: isSelected ? .on : .off) { [weak self] _ in
                    guard let self else { return }
                    self.khoiLichPG = khoi
                    KhoMaTranPhatToRoi.dungChung.luuKhoiPG(khoi)
                    let pgKey = khoi.id.replacingOccurrences(of: "cf_pg_", with: "")
                    if let nvKhop = self.danhSachKhoiNV.first(where: { !pgKey.isEmpty && $0.id == "cf_nv_\(pgKey)" }) {
                        self.khoiLichNV = nvKhop
                        KhoMaTranPhatToRoi.dungChung.luuKhoiNV(nvKhop)
                    }
                    if khoi.danhSachNguoi.isEmpty {
                        self.capNhatGiaoDienMaTran()
                        self.hienThongBao(
                            tieuDe: "Tuần này chưa có PG đăng ký",
                            noiDung: "\(khoi.tenTuan) hiện chưa có PG đăng ký ca trên cổng DMX275. Hãy nhắc PG vào web DMX275 đăng ký rồi bấm “🔄 Đồng bộ”."
                        )
                    } else {
                        self.bamTaoMaTranXoayVong()
                    }
                }
            })
        } else {
            nutChonTuanPG.isHidden = true
        }
    }

    func capNhatMenuCauHinhPhanTuyen() {
        capNhatMenuChonTuanPG()
        capNhatMenuCongDMX275()

        nutChonSoPG.setTitle("👩‍💼 PG: \(cauHinhPhanTuyen.soPGMoiTuyen)/tuyến ▾", for: .normal)
        nutChonSoPG.menu = UIMenu(title: "Số PG phát trên mỗi tuyến", children: (0...5).map { so in
            UIAction(title: so == 0 ? "0 PG (không gán PG)" : "\(so) PG / tuyến", state: (so == cauHinhPhanTuyen.soPGMoiTuyen) ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.cauHinhPhanTuyen.soPGMoiTuyen = so
                KhoMaTranPhatToRoi.dungChung.luuCauHinhPhanTuyen(self.cauHinhPhanTuyen)
                self.bamTaoMaTranXoayVong()
            }
        })

        nutChonSoNV.setTitle("🧑‍🔧 NV: \(cauHinhPhanTuyen.soNVMoiTuyen)/tuyến ▾", for: .normal)
        nutChonSoNV.menu = UIMenu(title: "Số NV siêu thị phát trên mỗi tuyến", children: (0...5).map { so in
            UIAction(title: so == 0 ? "0 NV (không gán NV)" : "\(so) NV / tuyến", state: (so == cauHinhPhanTuyen.soNVMoiTuyen) ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.cauHinhPhanTuyen.soNVMoiTuyen = so
                KhoMaTranPhatToRoi.dungChung.luuCauHinhPhanTuyen(self.cauHinhPhanTuyen)
                self.bamTaoMaTranXoayVong()
            }
        })

        let tieuDeTuyen = cauHinhPhanTuyen.soTuyenMongMuon == 0
            ? "Tự động"
            : "\(cauHinhPhanTuyen.soTuyenMongMuon) tuyến"
        nutChonSoTuyen.setTitle("🛣️ \(tieuDeTuyen) ▾", for: .normal)
        let cacMucTuyen = [0, 1, 2, 3, 4, 5, 6, 8]
        let actionSoTuyen: [UIAction] = cacMucTuyen.map { st in
            let title = st == 0 ? "Tự động theo số nhân sự/tuyến" : "Chia \(st) tuyến quanh siêu thị"
            return UIAction(title: title, state: (st == cauHinhPhanTuyen.soTuyenMongMuon) ? .on : .off) { [weak self] _ in
                self?.apDungSoTuyenChiaTuDong(st)
            }
        }
        nutChonSoTuyen.menu = UIMenu(title: "Chế độ chia tuyến phát tờ rơi", children: actionSoTuyen)
        nutChonSoTuyenQuet.setTitle("\(tieuDeTuyen) ▾", for: .normal)
        nutChonSoTuyenQuet.menu = UIMenu(title: "Chọn số tuyến chia tự động khi quét", children: actionSoTuyen)
        capNhatNutSoTuyenQuetNhanh()

        let bkPhatHieuLuc = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        let nhanBanKinhPhat = cauHinhPhanTuyen.banKinhPhatToRoiMet <= 0
            ? "Quét (\(BoDanDuongTuyenThucTe.dinhDangKhoangCach(banKinhMet)))"
            : BoDanDuongTuyenThucTe.dinhDangKhoangCach(bkPhatHieuLuc)
        nutChonBanKinhToRoi.setTitle("🎯 \(nhanBanKinhPhat) ▾", for: .normal)
        let cacMucBanKinh: [(Double, String)] = [
            (0, "Theo bán kính quét (\(BoDanDuongTuyenThucTe.dinhDangKhoangCach(banKinhMet)))"),
            (500, "500 m (quanh sát siêu thị)"),
            (1000, "1 km"),
            (1500, "1.5 km"),
            (2000, "2 km"),
            (3000, "3 km"),
            (5000, "5 km")
        ]
        var actionBanKinh: [UIAction] = cacMucBanKinh.map { (giaTri, tieuDe) in
            let dangChon = (giaTri == 0 && cauHinhPhanTuyen.banKinhPhatToRoiMet <= 0)
                || (giaTri > 0 && abs(cauHinhPhanTuyen.banKinhPhatToRoiMet - giaTri) < 1)
            return UIAction(title: tieuDe, state: dangChon ? .on : .off) { [weak self] _ in
                self?.apDungBanKinhPhatToRoi(giaTri)
            }
        }
        actionBanKinh.append(UIAction(title: "✏️ Nhập bán kính phát tùy chỉnh (mét)...") { [weak self] _ in
            self?.moHopNhapBanKinhPhatTuyChinh()
        })
        nutChonBanKinhToRoi.menu = UIMenu(title: "Chọn bán kính phát tờ rơi", children: actionBanKinh)
        nutChonBanKinhPhatQuet.setTitle("\(nhanBanKinhPhat) ▾", for: .normal)
        nutChonBanKinhPhatQuet.menu = UIMenu(title: "Chọn bán kính phát tờ rơi", children: actionBanKinh)
        capNhatNutBanKinhPhatNhanh()
        capNhatTrangThaiThuGonCauHinhTuyen(dongBoHoa: false)
        capNhatThanhTomTatBanDo()
    }

    func apDungBanKinhPhatToRoi(_ met: Double) {
        cauHinhPhanTuyen.banKinhPhatToRoiMet = (met <= 0) ? 0 : max(200, min(20000, met))
        KhoMaTranPhatToRoi.dungChung.luuCauHinhPhanTuyen(cauHinhPhanTuyen)
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)

        if !tatCaDiaDiem.isEmpty {
            let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
            let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
            BoToiUuTuyenPhatToRoi.dungChung.tinhTuyenHieuQuaNhat(
                tam: dau,
                tenDiemXuatPhat: tenXuatPhatHienTai(),
                danhSach: tatCaDiaDiem,
                banKinhMet: bkPhat
            ) { [weak self] tuyen in
                guard let self else { return }
                self.ketQuaTuyen = tuyen
                self.capNhatKhungTuyenPhatToRoi()
                self.luuKetQuaQuetVaoBoNho(thongBao: self.nhanTrangThaiQuet.text ?? self.thongBaoQuetLuu)
            }
        }
        bamTaoMaTranXoayVong()
    }

    func moHopNhapBanKinhPhatTuyChinh() {
        let bkHien = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        hienHopThoaiDMX(
            tieuDe: "🎯 Bán kính phát tờ rơi (mét)",
            huongDan: "Nhập phạm vi phát tờ rơi quanh siêu thị từ 200m đến 20.000m (có thể nhỏ hơn bán kính quét để gom tuyến tập trung hơn).",
            cacTruong: [
                TruongNhapDMX(nhan: "Bán kính (mét)", goiY: "VD: 1200", giaTriMacDinh: "\(Int(bkHien))", khongVietHoa: true)
            ],
            cacNut: [
                NutHopThoaiDMX(
                    tieuDe: "Áp dụng",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let so = Double((vals.first ?? "").filter { $0.isNumber }) ?? 0
                        return (so >= 200 && so <= 20000) ? nil : "⚠️ Vui lòng nhập từ 200m đến 20.000m."
                    },
                    khiBam: { [weak self] vals in
                        let so = Double((vals.first ?? "").filter { $0.isNumber }) ?? 0
                        self?.apDungBanKinhPhatToRoi(so)
                    }
                ),
                NutHopThoaiDMX(tieuDe: "Dùng theo bán kính quét", kieu: .xanh, khiBam: { [weak self] _ in
                    self?.apDungBanKinhPhatToRoi(0)
                }),
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy)
            ]
        )
    }

    @objc func bamTaoMaTranXoayVong() {
        taoMaTranXoayVong(buocTaoLaiTuyenTuDong: false)
    }

    func taoMaTranXoayVong(buocTaoLaiTuyenTuDong: Bool) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let tenXuatPhat = tenXuatPhatHienTai()
        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        let soDiemNong = tatCaDiaDiem.filter { $0.loai != .heThongMWG && $0.khoangCachMet <= bkPhat + 25.0 }.count
        let soTuyenCanChia = BoLapMaTranToRoiXoayVong.tinhSoTuyenTuDong(
            khoiPG: khoiLichPG,
            khoiNV: khoiLichNV,
            cauHinh: cauHinhPhanTuyen,
            soDiemNong: soDiemNong
        )

        let cacTuyen: [TuyenPhatToRoiMaTran]
        if !buocTaoLaiTuyenTuDong, daChinhSuaTuyenThuCong, let cu = keHoachMaTran, !cu.cacTuyen.isEmpty {
            // Bảo toàn 100% các tuyến phát tờ rơi người dùng đã tự chỉnh sửa!
            cacTuyen = cu.cacTuyen
        } else if !tatCaDiaDiem.isEmpty {
            cacTuyen = BoLapMaTranToRoiXoayVong.taoCacTuyenTuKetQuaQuet(
                tamLat: dau.latitude,
                tamLon: dau.longitude,
                danhSach: tatCaDiaDiem,
                banKinhMet: bkPhat,
                soTuyenMongMuon: soTuyenCanChia,
                tenDiemXuatPhat: tenXuatPhat
            )
        } else if let cu = keHoachMaTran, !cu.cacTuyen.isEmpty, (daChinhSuaTuyenThuCong || cu.cacTuyen.count == soTuyenCanChia) {
            cacTuyen = cu.cacTuyen
        } else {
            cacTuyen = BoLapMaTranToRoiXoayVong.taoCacTuyenTuKetQuaQuet(
                tamLat: dau.latitude,
                tamLon: dau.longitude,
                danhSach: [],
                banKinhMet: bkPhat,
                soTuyenMongMuon: soTuyenCanChia,
                tenDiemXuatPhat: tenXuatPhat
            )
        }

        let kh = BoLapMaTranToRoiXoayVong.lapMaTranTuan(
            cacTuyen: cacTuyen,
            khoiPG: khoiLichPG,
            khoiNV: khoiLichNV,
            cauHinh: cauHinhPhanTuyen,
            giuTrangThaiCu: keHoachMaTran
        )
        keHoachMaTran = kh
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        capNhatKhungTuyenPhatToRoi()
        capNhatGiaoDienMaTran()
        dongBoDuongThucTeChoCacTuyen()
        dongBoLichLenDMX275Nen()
    }

    /// Tự động bám sát đường đi thực tế trên bản đồ + chỉ dẫn rẽ trái/phải + thời gian xe máy/đi bộ cho toàn bộ tuyến
    func dongBoDuongThucTeChoCacTuyen() {
        guard let kh = keHoachMaTran else { return }
        let canCapNhat = kh.cacTuyen.filter { $0.cacToaDo.count >= 2 && !$0.laDuongThucTe }
        guard !canCapNhat.isEmpty else { return }

        phienDanDuongID += 1
        let phienHienTai = phienDanDuongID
        let tenXuatPhat = tenXuatPhatHienTai()

        BoDanDuongTuyenThucTe.dungChung.capNhatDuongThucTeChoTatCaTuyen(
            cacTuyen: canCapNhat,
            tenDiemXuatPhat: tenXuatPhat,
            capNhatTungTuyen: { [weak self] tuyenDaBamDuong in
                guard let self, self.phienDanDuongID == phienHienTai,
                      var khMoi = self.keHoachMaTran,
                      let idx = khMoi.cacTuyen.firstIndex(where: { $0.id == tuyenDaBamDuong.id }) else { return }
                khMoi.cacTuyen[idx] = tuyenDaBamDuong
                self.keHoachMaTran = khMoi
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(khMoi)
                self.veLaiGhimVaTuyenTrenBanDo()
                self.capNhatKhungTuyenPhatToRoi()
            },
            hoanTatTatCa: { [weak self] in
                guard let self, self.phienDanDuongID == phienHienTai else { return }
                self.capNhatKhungTuyenPhatToRoi()
                self.capNhatGiaoDienMaTran()
                self.dongBoLichLenDMX275Nen()
            }
        )
    }

    @objc func doiBoLocMaTran() {
        capNhatGiaoDienMaTran()
    }

    @objc func bamDanhDauDaPhat(_ sender: UIButton) {
        guard var kh = keHoachMaTran, let idO = sender.accessibilityIdentifier,
              let idx = kh.cacO.firstIndex(where: { $0.id == idO }) else { return }
        kh.cacO[idx].daPhat.toggle()
        keHoachMaTran = kh
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
        capNhatGiaoDienMaTran()
        dongBoLichLenDMX275Nen()
    }

    func capNhatGiaoDienMaTran() {
        capNhatNutNhacChuNhat()
        capNhatMenuCauHinhPhanTuyen()
        capNhatTrangThaiQuyenChotTuyen()

        let soPG = khoiLichPG?.danhSachNguoi.count ?? 0
        let soNV = khoiLichNV?.danhSachNguoi.count ?? 0
        let soCI = dsCheckInPWA.count
        let tgCuoi = KhoCheckInPWADongBo.dungChung.lanDongBoCuoi
        if soPG == 0 && soNV == 0 && soCI == 0 {
            nhanTrangThaiDongBo.text = "Chưa có dữ liệu lịch — bấm Đồng bộ"
        } else {
            let mocTG = tgCuoi.isEmpty ? "" : " • \(tgCuoi)"
            nhanTrangThaiDongBo.text = "\(soPG) PG • \(soNV) NV • \(soCI) check-in\(mocTG)"
        }

        let nguongGPS = cauHinhPhanTuyen.nguongKiemSoatMet
        let dsSaiToanBo = BoKiemTraViTriPhatToRoi.locCacCheckInSaiDiem(
            trong: dsCheckInPWA,
            keHoach: keHoachMaTran,
            nguongMet: nguongGPS
        )
        let soSai = dsSaiToanBo.count
        if soSai > 0 {
            nutKiemSoatTuan.setTitle("📋 Theo buổi (\(soSai) sai)", for: .normal)
            nutKiemSoatTuan.backgroundColor = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
        } else {
            nutKiemSoatTuan.setTitle("📋 Theo buổi", for: .normal)
            nutKiemSoatTuan.backgroundColor = BangMauBCTD.xanhLaDam
        }
        chonLocMaTran.setTitle(soSai > 0 ? "🚨 Sai (\(soSai))" : "🚨 Sai điểm", forSegmentAt: 3)
        capNhatNutCheDoTrangThaiPhat()
        capNhatThanhTomTatBanDo()
        capNhatTabKiemSoat()

        let bangThang = KhoSoXoayTuaThang.dungChung.layBangThang()
        let daPhatThang = bangThang.filter { !$0.cacTuanDaPhat.isEmpty }.count
        let chuaPhatThang = bangThang.filter { $0.cacTuanDaPhat.isEmpty }
        var phanTomTat: [String] = []
        if let kh = keHoachMaTran, kh.tongPGCoLich > 0 {
            phanTomTat.append("✅ Đã phân \(kh.tongPGDaPhan)/\(kh.tongPGCoLich) PG")
        }
        if !bangThang.isEmpty {
            if chuaPhatThang.isEmpty {
                phanTomTat.append("🏆 \(KhoSoXoayTuaThang.nhanThangHienTai()): đủ 100% (\(daPhatThang)/\(bangThang.count))")
            } else {
                phanTomTat.append("📊 \(KhoSoXoayTuaThang.nhanThangHienTai()): \(daPhatThang)/\(bangThang.count) người (còn \(chuaPhatThang.count))")
            }
        }
        let laChuNhat = (Calendar(identifier: .gregorian).component(.weekday, from: Date()) == 1)
        if laChuNhat {
            phanTomTat.append("📌 Chủ nhật: bấm Đồng bộ lấy lịch tuần tới")
        }
        nhanTomTatXoayVong.text = phanTomTat.joined(separator: " • ")
        nhanTomTatXoayVong.isHidden = phanTomTat.isEmpty

        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatKhungChiTietTuyenDangChon()
        capNhatMenuVaKhungLocNhanSu()
        veLaiGhimVaTuyenTrenBanDo()

        nganDanhSachMaTran.arrangedSubviews.forEach {
            nganDanhSachMaTran.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        guard let kh = keHoachMaTran else {
            nhanNhacTuyenChuaPhat.text = "☁️ Bấm “🔄 Đồng bộ” để tải lịch PG, NV & Check-in từ DMX275 (Cloudflare D1 + R2)."
            nhanNhacTuyenChuaPhat.textColor = BangMauBCTD.xanhChuDaoDam
            khungNhacTuyen.backgroundColor = BangMauBCTD.nenHeaderPhu
            return
        }

        // Tính các tuyến chưa phát (chỉ tính hoàn thành nếu đã tick thủ công hoặc có check-in PWA ĐÚNG điểm!)
        let checkInTheoO: [String: [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)]] = Dictionary(
            kh.cacO.map { o in
                (o.id, BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(o: o, keHoach: kh, trong: self.dsCheckInPWA, nguongMet: nguongGPS))
            },
            uniquingKeysWith: { dau, _ in dau }
        )
        let oHoanThanh: (OMaTranPhatToRoi) -> Bool = { o in
            let ds = checkInTheoO[o.id] ?? []
            return o.daPhat || ds.contains(where: { !$0.ketQua.laSaiViTri })
        }
        let oCoSaiDiem: (OMaTranPhatToRoi) -> Bool = { o in
            let ds = checkInTheoO[o.id] ?? []
            if ds.contains(where: { $0.ketQua.laSaiViTri }) { return true }
            let dsBC = KhoBangChungPhatToRoi.dungChung.layBangChung(choOId: o.id)
            return dsBC.contains(where: { !$0.trangThaiViTri.hopLe })
        }
        let tuyenDaPhatIDs = Set(kh.cacO.filter(oHoanThanh).map { $0.tuyenId })
        let tuyenChuaPhat = kh.cacTuyen.filter { !tuyenDaPhatIDs.contains($0.id) }
        let soBuoiChuaPhat = kh.cacO.filter { !oHoanThanh($0) }.count

        let canhBaoSaiStr: String? = {
            guard !dsSaiToanBo.isEmpty else { return nil }
            let tomTatTen = dsSaiToanBo.prefix(3).map { "\($0.banGhi.tenSachKhongNgoac) (\($0.ketQua.nhanGhimNgan))" }.joined(separator: ", ")
            let them = dsSaiToanBo.count > 3 ? " +\(dsSaiToanBo.count - 3) nữa" : ""
            return "🚨 Phát hiện \(dsSaiToanBo.count) lượt phát SAI TUYẾN/LỆCH ĐIỂM: \(tomTatTen)\(them)"
        }()

        if let cb = canhBaoSaiStr {
            let dongPhu = tuyenChuaPhat.isEmpty
                ? "✅ Đã phủ đủ \(kh.cacTuyen.count) tuyến, nhưng cần kiểm tra các điểm sai trên."
                : "⚠️ Còn \(tuyenChuaPhat.count)/\(kh.cacTuyen.count) tuyến chưa xong (\(soBuoiChuaPhat) buổi)."
            nhanNhacTuyenChuaPhat.text = "\(cb)\n\(dongPhu)"
            nhanNhacTuyenChuaPhat.textColor = BangMauBCTD.doYeuChu
            khungNhacTuyen.backgroundColor = BangMauBCTD.doYeuPill
        } else if tuyenChuaPhat.isEmpty {
            nhanNhacTuyenChuaPhat.text = "✅ Đã phủ kín toàn bộ \(kh.cacTuyen.count) tuyến tờ rơi tuần này! (0 lượt sai điểm)"
            nhanNhacTuyenChuaPhat.textColor = BangMauBCTD.xanhDatChu
            khungNhacTuyen.backgroundColor = BangMauBCTD.xanhDatPill
        } else {
            let tenChuaPhat = tuyenChuaPhat.map { $0.ten }.joined(separator: " • ")
            nhanNhacTuyenChuaPhat.text = "⚠️ Còn \(tuyenChuaPhat.count)/\(kh.cacTuyen.count) tuyến chưa xong (\(soBuoiChuaPhat) buổi): \(tenChuaPhat)"
            nhanNhacTuyenChuaPhat.textColor = BangMauBCTD.doYeuChu
            khungNhacTuyen.backgroundColor = BangMauBCTD.doYeuPill
        }

        var dsHien: [OMaTranPhatToRoi]
        switch chonLocMaTran.selectedSegmentIndex {
        case 1: dsHien = kh.cacO.filter { !oHoanThanh($0) }
        case 2: dsHien = kh.cacO.filter { oHoanThanh($0) }
        case 3: dsHien = kh.cacO.filter { oCoSaiDiem($0) }
        default: dsHien = kh.cacO
        }

        if let tenLoc = tenNhanSuDangLoc, !tenLoc.isEmpty {
            let key = KhoCheckInPWADongBo.tenChuanHoaKhongCa(tenLoc)
            dsHien = dsHien.filter { o in
                let all = (o.danhSachPG + o.danhSachNV).map { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) }
                return all.contains(where: { $0 == key || $0.contains(key) || key.contains($0) })
            }
        }

        if dsHien.isEmpty {
            let lb = UILabel()
            lb.text = tenNhanSuDangLoc != nil ? "Không có buổi nào của nhân sự này trong bộ lọc." : "Không có buổi nào thuộc bộ lọc này."
            lb.font = .systemFont(ofSize: 12, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            lb.lineBreakMode = .byWordWrapping
            lb.adjustsFontSizeToFitWidth = false
            nganDanhSachMaTran.addArrangedSubview(lb)
            return
        }

        for o in dsHien {
            nganDanhSachMaTran.addArrangedSubview(taoDongMaTran(o))
        }
    }

    func capNhatMenuVaKhungLocNhanSu() {
        var dsTenPG: [String] = []
        var dsTenNV: [String] = []
        var daCo = Set<String>()

        func themTen(_ raw: String, laPG: Bool) {
            let sach = raw.components(separatedBy: "(").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? raw
            let k = BoPhanTichLichCaExcel.chuanHoa(sach)
            guard !k.isEmpty, !daCo.contains(k) else { return }
            daCo.insert(k)
            if laPG { dsTenPG.append(sach) } else { dsTenNV.append(sach) }
        }

        if let kh = keHoachMaTran {
            for o in kh.cacO {
                for p in o.danhSachPG { themTen(p, laPG: true) }
                for n in o.danhSachNV { themTen(n, laPG: false) }
            }
        }
        for p in (khoiLichPG?.danhSachNguoi ?? []) { themTen(p.ten, laPG: true) }
        for n in (khoiLichNV?.danhSachNguoi ?? []) { themTen(n.ten, laPG: false) }

        var actions: [UIAction] = [
            UIAction(title: "👥 Tất cả PG & Nhân viên", state: (tenNhanSuDangLoc == nil) ? .on : .off) { [weak self] _ in
                self?.chonNhanSuXemLich(nil)
            }
        ]

        let kh = keHoachMaTran
        for ten in dsTenPG {
            let key = BoPhanTichLichCaExcel.chuanHoa(ten)
            let buoi = kh?.cacO.filter { o in o.danhSachPG.contains(where: { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) == key }) } ?? []
            let moTa = buoi.isEmpty ? "Chưa phân buổi" : buoi.map { $0.tenTuyen }.joined(separator: ", ")
            actions.append(UIAction(title: "👩‍💼 [PG] \(ten) — \(moTa)", state: (tenNhanSuDangLoc == ten) ? .on : .off) { [weak self] _ in
                self?.chonNhanSuXemLich(ten)
            })
        }
        for ten in dsTenNV {
            let key = BoPhanTichLichCaExcel.chuanHoa(ten)
            let buoi = kh?.cacO.filter { o in o.danhSachNV.contains(where: { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) == key }) } ?? []
            let moTa = buoi.isEmpty ? "Chưa phân buổi" : buoi.map { $0.tenTuyen }.joined(separator: ", ")
            actions.append(UIAction(title: "🧑‍🔧 [NV] \(ten) — \(moTa)", state: (tenNhanSuDangLoc == ten) ? .on : .off) { [weak self] _ in
                self?.chonNhanSuXemLich(ten)
            })
        }

        nutLocNhanSuMaTran.menu = UIMenu(title: "Chọn PG / Nhân viên xem tuyến & lịch phát", children: actions)
        if let ten = tenNhanSuDangLoc {
            let tenNgan = ten.components(separatedBy: " ").last ?? ten
            nutLocNhanSuMaTran.setTitle("👤 \(tenNgan) ▾", for: .normal)
        } else {
            nutLocNhanSuMaTran.setTitle("👤 Lọc PG/NV ▾", for: .normal)
        }

        // Dựng thẻ lịch & tuyến riêng cho nhân sự đang chọn
        nganLichNhanSuChon.arrangedSubviews.forEach {
            nganLichNhanSuChon.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        guard let tenChon = tenNhanSuDangLoc, !tenChon.isEmpty else {
            khungLichNhanSuChon.isHidden = true
            return
        }

        khungLichNhanSuChon.isHidden = false
        let key = KhoCheckInPWADongBo.tenChuanHoaKhongCa(tenChon)
        let cacBuoi = (kh?.cacO ?? []).filter { o in
            (o.danhSachPG + o.danhSachNV).contains { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) == key }
        }
        let dsCheckInNguoi = KhoCheckInPWADongBo.locCheckIn(choTenNguoi: tenChon, soThuTuTuyen: nil, trong: dsCheckInPWA)

        let lbHead = UILabel()
        lbHead.text = "👤 LỊCH & TUYẾN PHÁT TỜ RƠI CỦA \(tenChon.uppercased())"
        lbHead.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbHead.textColor = BangMauBCTD.xanhChuDaoDam
        lbHead.numberOfLines = 0
        lbHead.lineBreakMode = .byWordWrapping
        lbHead.adjustsFontSizeToFitWidth = false

        let nutBoLoc = UIButton(type: .system)
        nutBoLoc.setTitle("✖️ Bỏ lọc", for: .normal)
        nutBoLoc.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutBoLoc.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutBoLoc.backgroundColor = BangMauBCTD.doYeuPill
        nutBoLoc.layer.cornerRadius = 7
        nutBoLoc.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutBoLoc.setContentHuggingPriority(.required, for: .horizontal)
        nutBoLoc.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutBoLoc.addAction(UIAction { [weak self] _ in
            self?.chonNhanSuXemLich(nil)
        }, for: .touchUpInside)

        let hangHead = UIStackView(arrangedSubviews: [lbHead, UIView(), nutBoLoc])
        hangHead.axis = .horizontal
        hangHead.alignment = .center
        hangHead.spacing = 6
        nganLichNhanSuChon.addArrangedSubview(hangHead)

        if cacBuoi.isEmpty {
            let lbTrong = UILabel()
            lbTrong.text = "Tuần này \(tenChon) chưa có buổi phân công trong ma trận (hiện đã check-in PWA: \(dsCheckInNguoi.count) lượt)."
            lbTrong.font = .systemFont(ofSize: 12, weight: .medium)
            lbTrong.textColor = BangMauBCTD.chuPhu
            lbTrong.numberOfLines = 0
            lbTrong.lineBreakMode = .byWordWrapping
            lbTrong.adjustsFontSizeToFitWidth = false
            nganLichNhanSuChon.addArrangedSubview(lbTrong)
        } else {
            for buoi in cacBuoi {
                let thu = (buoi.thuIndex >= 0 && buoi.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[buoi.thuIndex] : "Thứ"
                let khungGio = (buoi.buoi == "Sáng") ? "07:00–09:00" : "16:30–18:30"
                let tuyen = kh?.cacTuyen.first(where: { $0.id == buoi.tuyenId })
                let checkInsPhanTich = BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(
                    o: buoi,
                    keHoach: kh,
                    trong: dsCheckInPWA,
                    nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
                ).filter { BoKiemTraViTriPhatToRoi.khopTen($0.banGhi.hoTen, tenChon) }
                let itemSaiDau = checkInsPhanTich.first(where: { $0.ketQua.laSaiViTri })
                let itemHienDau = itemSaiDau ?? checkInsPhanTich.first
                let coSai = (itemSaiDau != nil)
                let daXong = buoi.daPhat || checkInsPhanTich.contains(where: { !$0.ketQua.laSaiViTri })
                let ttStr: String
                if let sai = itemSaiDau {
                    ttStr = "\(sai.ketQua.tieuDeTrangThai) (\(sai.banGhi.thoiGian))"
                } else if let ok = checkInsPhanTich.first {
                    ttStr = "✅ Đã check-in PWA lúc \(ok.banGhi.thoiGian) • \(ok.ketQua.tieuDeTrangThai)"
                } else {
                    ttStr = daXong ? "✅ Đã hoàn thành" : "⏳ Chưa hoàn thành"
                }
                let kmStr = tuyen.map { " • \(BoDanDuongTuyenThucTe.dinhDangKhoangCach($0.tongQuangDuongMet)) • 🛵 ~\(BoDanDuongTuyenThucTe.dinhDangPhut($0.thoiGianXeMayPhut))" } ?? ""

                let theBuoi = UIView()
                theBuoi.backgroundColor = coSai ? BangMauBCTD.doYeuNenDong : BangMauBCTD.nenThe
                theBuoi.layer.cornerRadius = 9
                theBuoi.layer.borderWidth = coSai ? 1.5 : 1
                theBuoi.layer.borderColor = (coSai ? BangMauBCTD.doYeuVach : (daXong ? BangMauBCTD.xanhLaDam : BangMauBCTD.vienXanhNhat).withAlphaComponent(0.6)).cgColor

                let lb = UILabel()
                lb.text = "🗓️ \(thu) • \(buoi.buoi) (\(khungGio))\n🛣️ \(buoi.tenTuyen)\(kmStr)\n📍 \(buoi.moTaTuyen)\n\(ttStr)"
                lb.font = .systemFont(ofSize: 12, weight: .semibold)
                lb.textColor = coSai ? BangMauBCTD.doYeuChu : BangMauBCTD.chuChinh
                lb.numberOfLines = 0
                lb.lineBreakMode = .byWordWrapping
                lb.adjustsFontSizeToFitWidth = false

                let hangNut = UIStackView()
                hangNut.axis = .horizontal
                hangNut.spacing = 6
                hangNut.distribution = .fillEqually

                if let t = tuyen {
                    let nutChiDan = UIButton(type: .system)
                    nutChiDan.setTitle("🧭 Chỉ dẫn rẽ trái/phải", for: .normal)
                    nutChiDan.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
                    nutChiDan.setTitleColor(.white, for: .normal)
                    nutChiDan.backgroundColor = t.mauTuyen
                    nutChiDan.layer.cornerRadius = 8
                    nutChiDan.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
                    nutChiDan.addAction(UIAction { [weak self] _ in
                        self?.moPopupChiTietTuyen(t)
                    }, for: .touchUpInside)
                    hangNut.addArrangedSubview(nutChiDan)
                }

                if let itemDau = itemHienDau {
                    let nutAnh = UIButton(type: .system)
                    nutAnh.setTitle(coSai ? "🚨 Xem vị trí sai" : "🖼️ Xem ảnh & vị trí", for: .normal)
                    nutAnh.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
                    nutAnh.setTitleColor(.white, for: .normal)
                    nutAnh.backgroundColor = coSai ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.xanhLaDam
                    nutAnh.layer.cornerRadius = 8
                    nutAnh.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
                    nutAnh.addAction(UIAction { [weak self] _ in
                        self?.moChiTietCheckInPWA(itemDau.banGhi, ketQua: itemDau.ketQua)
                    }, for: .touchUpInside)
                    hangNut.addArrangedSubview(nutAnh)
                } else {
                    let nutBanDo = UIButton(type: .system)
                    nutBanDo.setTitle("🗺️ Hiện trên bản đồ", for: .normal)
                    nutBanDo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
                    nutBanDo.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
                    nutBanDo.backgroundColor = BangMauBCTD.nenHeaderPhu
                    nutBanDo.layer.cornerRadius = 8
                    nutBanDo.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
                    nutBanDo.addAction(UIAction { [weak self] _ in
                        guard let self else { return }
                        self.tuyenDangLocTrenBanDo = buoi.tuyenId
                        self.dungLaiThanhChuThichTuyen()
                        self.capNhatKhungTuyenPhatToRoi()
                        self.veLaiGhimVaTuyenTrenBanDo()
                        self.zoomVaoTuyen(id: buoi.tuyenId)
                        self.chuyenSangTabBanDoVaCuonDenBanDo()
                    }, for: .touchUpInside)
                    hangNut.addArrangedSubview(nutBanDo)
                }

                let st = UIStackView(arrangedSubviews: [lb, hangNut])
                st.axis = .vertical
                st.spacing = 6
                st.translatesAutoresizingMaskIntoConstraints = false
                theBuoi.addSubview(st)
                NSLayoutConstraint.activate([
                    st.topAnchor.constraint(equalTo: theBuoi.topAnchor, constant: 8),
                    st.leadingAnchor.constraint(equalTo: theBuoi.leadingAnchor, constant: 9),
                    st.trailingAnchor.constraint(equalTo: theBuoi.trailingAnchor, constant: -9),
                    st.bottomAnchor.constraint(equalTo: theBuoi.bottomAnchor, constant: -8)
                ])
                nganLichNhanSuChon.addArrangedSubview(theBuoi)
            }
        }
    }

    func chonNhanSuXemLich(_ ten: String?) {
        tenNhanSuDangLoc = ten
        if let ten, !ten.isEmpty, let kh = keHoachMaTran {
            let key = KhoCheckInPWADongBo.tenChuanHoaKhongCa(ten)
            if let buoiDau = kh.cacO.first(where: { o in
                (o.danhSachPG + o.danhSachNV).contains { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) == key }
            }) {
                tuyenDangLocTrenBanDo = buoiDau.tuyenId
                hienTuyenToRoi = true
            }
        } else {
            tuyenDangLocTrenBanDo = nil
        }
        capNhatGiaoDienMaTran()
        if let loc = tuyenDangLocTrenBanDo {
            zoomVaoTuyen(id: loc)
        }
    }

    func taoDongMaTran(_ o: OMaTranPhatToRoi) -> UIView {
        let the = UIControl()
        the.accessibilityIdentifier = o.tuyenId
        the.addTarget(self, action: #selector(bamXemTuyenTrenBanDoTuMaTran(_:)), for: .touchUpInside)
        the.backgroundColor = o.daPhat ? BangMauBCTD.xanhDatNenDong : BangMauBCTD.nenThePhu
        the.layer.cornerRadius = 10
        the.layer.borderWidth = 1
        the.layer.borderColor = (o.daPhat ? BangMauBCTD.xanhDatVach.withAlphaComponent(0.45) : BangMauBCTD.vienThe).cgColor

        let tenThu = (o.thuIndex >= 0 && o.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[o.thuIndex] : "Thứ"
        let khungGio = (o.buoi == "Sáng") ? "07:00–09:00" : "16:30–18:30"

        let lbThu = UILabel()
        lbThu.text = "\(tenThu) • \(o.buoi) (\(khungGio))"
        lbThu.font = .systemFont(ofSize: 12, weight: .heavy)
        lbThu.textColor = (o.buoi == "Sáng") ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.camPhanTich

        let nutCheck = UIButton(type: .system)
        nutCheck.setTitle(o.daPhat ? "✅ Đã phát" : "☐ Chưa phát", for: .normal)
        nutCheck.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        nutCheck.setTitleColor(o.daPhat ? BangMauBCTD.xanhDatChu : BangMauBCTD.doYeuChu, for: .normal)
        nutCheck.backgroundColor = o.daPhat ? BangMauBCTD.xanhDatPill : BangMauBCTD.doYeuPill
        nutCheck.layer.cornerRadius = 7
        nutCheck.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutCheck.accessibilityIdentifier = o.id
        nutCheck.setContentHuggingPriority(.required, for: .horizontal)
        nutCheck.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutCheck.addTarget(self, action: #selector(bamDanhDauDaPhat(_:)), for: .touchUpInside)

        let hangTren = UIStackView(arrangedSubviews: [lbThu, UIView(), nutCheck])
        hangTren.axis = .horizontal
        hangTren.alignment = .center

        let lbTuyen = UILabel()
        lbTuyen.text = "🛣️ \(o.tenTuyen)"
        lbTuyen.font = .systemFont(ofSize: 13, weight: .bold)
        lbTuyen.textColor = BangMauBCTD.chuChinh
        lbTuyen.numberOfLines = 0

        let lbMoTa = UILabel()
        let tuyenTuongUngDau = keHoachMaTran?.cacTuyen.first(where: { $0.id == o.tuyenId })
        if let t = tuyenTuongUngDau, t.tongQuangDuongMet > 0 {
            let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(t.tongQuangDuongMet)
            let xm = BoDanDuongTuyenThucTe.dinhDangPhut(t.thoiGianXeMayPhut)
            let db = BoDanDuongTuyenThucTe.dinhDangPhut(t.thoiGianDiBoPhut)
            lbMoTa.text = "\(o.moTaTuyen)\n📏 \(km) • 🛵 Xe máy ~\(xm) • 🚶 Đi bộ ~\(db)"
        } else {
            lbMoTa.text = o.moTaTuyen
        }
        lbMoTa.font = .systemFont(ofSize: 11.5, weight: .medium)
        lbMoTa.textColor = BangMauBCTD.chuPhu
        lbMoTa.numberOfLines = 0
        lbMoTa.lineBreakMode = .byWordWrapping
        lbMoTa.adjustsFontSizeToFitWidth = false

        var dongNhanSu: [String] = []
        if !o.danhSachPG.isEmpty {
            dongNhanSu.append("👩‍💼 PG (\(o.danhSachPG.count)): \(o.danhSachPG.joined(separator: ", "))")
        } else if khoiLichPG != nil && cauHinhPhanTuyen.soPGMoiTuyen > 0 {
            dongNhanSu.append("👩‍💼 PG: Đã hết PG chưa phát trong ca này (bấm Sửa nhân sự để gán thêm)")
        }
        if !o.danhSachNV.isEmpty {
            dongNhanSu.append("🧑‍🔧 NV (\(o.danhSachNV.count)): \(o.danhSachNV.joined(separator: ", "))")
        } else if khoiLichNV != nil && cauHinhPhanTuyen.soNVMoiTuyen > 0 {
            dongNhanSu.append("🧑‍🔧 NV: Đã hết NV chưa phát trong ca này (bấm Sửa nhân sự để gán thêm)")
        }
        if dongNhanSu.isEmpty {
            dongNhanSu.append("ℹ️ Bấm “🔄 Đồng bộ” để tải lịch PG/NV từ DMX275 hoặc bấm “👥 Sửa nhân sự”.")
        }

        let lbNS = UILabel()
        lbNS.text = dongNhanSu.joined(separator: "\n")
        lbNS.font = .systemFont(ofSize: 11.5, weight: .semibold)
        lbNS.textColor = BangMauBCTD.xanhLaDam
        lbNS.numberOfLines = 0
        lbNS.lineBreakMode = .byWordWrapping
        lbNS.adjustsFontSizeToFitWidth = false

        // Trạng thái kiểm soát bằng chứng vị trí Google Maps + Ảnh minh chứng (gộp cả PWA đồng bộ & nội bộ + phát hiện sai tuyến)
        let dsBangChung = KhoBangChungPhatToRoi.dungChung.layBangChung(choOId: o.id)
        let dsPWAPhanTich = BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(
            o: o,
            keHoach: keHoachMaTran,
            trong: dsCheckInPWA,
            nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
        )
        let dsPWASai = dsPWAPhanTich.filter { $0.ketQua.laSaiViTri }
        let coSaiPWA = !dsPWASai.isEmpty
        let tuyenTuongUng = keHoachMaTran?.cacTuyen.first(where: { $0.id == o.tuyenId })
        let tongDiem = tuyenTuongUng?.cacDiemMucTieu.count ?? 0
        let soDiemCheck = Set(dsBangChung.map { $0.diemId }).count
        let soHopLe = dsBangChung.filter { $0.trangThaiViTri.hopLe }.count
        let coLech = dsBangChung.contains(where: { !$0.trangThaiViTri.hopLe })
        let tongMinhChung = dsPWAPhanTich.count + dsBangChung.count

        if coSaiPWA || coLech {
            the.backgroundColor = BangMauBCTD.doYeuNenDong
            the.layer.borderWidth = 1.5
            the.layer.borderColor = BangMauBCTD.doYeuVach.cgColor
        }

        let lbKiemSoat = UILabel()
        lbKiemSoat.font = .systemFont(ofSize: 11.5, weight: .bold)
        lbKiemSoat.numberOfLines = 0
        lbKiemSoat.lineBreakMode = .byWordWrapping
        lbKiemSoat.adjustsFontSizeToFitWidth = false
        if coSaiPWA {
            let chiTietSai = dsPWASai.prefix(2).map { item -> String in
                let ten = item.banGhi.tenSachKhongNgoac
                let nhan = item.ketQua.nhanGhimNgan
                let kc = item.ketQua.kcDenTuyenPhanMet.map { " • cách \(BoKiemTraViTriPhatToRoi.dinhDangMet($0))" } ?? ""
                return "\(ten) (\(nhan)\(kc))"
            }.joined(separator: ", ")
            lbKiemSoat.text = "🚨 CẢNH BÁO SAI ĐIỂM: \(chiTietSai)"
            lbKiemSoat.textColor = BangMauBCTD.doYeuChu
        } else if !dsPWAPhanTich.isEmpty {
            let tenNop = dsPWAPhanTich.map { "\($0.banGhi.tenSachKhongNgoac) (\($0.banGhi.thoiGian))" }.prefix(2).joined(separator: ", ")
            lbKiemSoat.text = "✅ Hoàn thành (PWA): \(dsPWAPhanTich.count) ảnh/GPS • 🟢 Đúng tuyến • \(tenNop)"
            lbKiemSoat.textColor = BangMauBCTD.xanhLaDam
        } else if dsBangChung.isEmpty {
            lbKiemSoat.text = "⏳ Chưa hoàn thành: Chưa có check-in & ảnh từ PWA"
            lbKiemSoat.textColor = BangMauBCTD.chuMo
        } else if coLech {
            let phanDiem = tongDiem > 0 ? " (\(soDiemCheck)/\(tongDiem) điểm)" : ""
            lbKiemSoat.text = "⚠️ Kiểm soát: \(dsBangChung.count) ảnh/GPS\(phanDiem) • \(soHopLe) đúng vị trí, có điểm lệch xa!"
            lbKiemSoat.textColor = .systemRed
        } else {
            let phanDiem = tongDiem > 0 ? " (\(soDiemCheck)/\(tongDiem) điểm)" : ""
            lbKiemSoat.text = "🛡️ Kiểm soát: Đã xác minh \(dsBangChung.count) ảnh/GPS\(phanDiem) • 🟢 Đúng vị trí"
            lbKiemSoat.textColor = BangMauBCTD.xanhLaDam
        }

        let nutLoTrinh = UIButton(type: .system)
        nutLoTrinh.setTitle("🧭 Lộ trình", for: .normal)
        nutLoTrinh.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutLoTrinh.titleLabel?.numberOfLines = 0
        nutLoTrinh.titleLabel?.lineBreakMode = .byWordWrapping
        nutLoTrinh.titleLabel?.adjustsFontSizeToFitWidth = false
        nutLoTrinh.setTitleColor(tuyenTuongUng?.mauTuyen ?? BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutLoTrinh.backgroundColor = BangMauBCTD.nenThe
        nutLoTrinh.layer.cornerRadius = 8
        nutLoTrinh.layer.borderWidth = 1.2
        nutLoTrinh.layer.borderColor = (tuyenTuongUng?.mauTuyen ?? BangMauBCTD.xanhChuDao).withAlphaComponent(0.55).cgColor
        nutLoTrinh.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        nutLoTrinh.accessibilityIdentifier = o.tuyenId
        nutLoTrinh.addTarget(self, action: #selector(bamMoChiTietTuyenTuNut(_:)), for: .touchUpInside)

        let nutSuaNhanSu = UIButton(type: .system)
        nutSuaNhanSu.setTitle("👥 Nhân sự", for: .normal)
        nutSuaNhanSu.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutSuaNhanSu.titleLabel?.numberOfLines = 0
        nutSuaNhanSu.titleLabel?.lineBreakMode = .byWordWrapping
        nutSuaNhanSu.titleLabel?.adjustsFontSizeToFitWidth = false
        nutSuaNhanSu.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutSuaNhanSu.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutSuaNhanSu.layer.cornerRadius = 8
        nutSuaNhanSu.layer.borderWidth = 1
        nutSuaNhanSu.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutSuaNhanSu.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        nutSuaNhanSu.accessibilityIdentifier = o.id
        nutSuaNhanSu.addTarget(self, action: #selector(bamSuaNhanSuTuyen(_:)), for: .touchUpInside)

        let nutKiemSoat = UIButton(type: .system)
        let tieuDeNutKS: String
        if tongMinhChung == 0 {
            tieuDeNutKS = "📍 Check-in"
        } else if coSaiPWA || coLech {
            tieuDeNutKS = "🚨 Xem sai (\(tongMinhChung))"
        } else {
            tieuDeNutKS = "🖼️ Xem ảnh (\(tongMinhChung))"
        }
        nutKiemSoat.setTitle(tieuDeNutKS, for: .normal)
        nutKiemSoat.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutKiemSoat.titleLabel?.numberOfLines = 0
        nutKiemSoat.titleLabel?.lineBreakMode = .byWordWrapping
        nutKiemSoat.titleLabel?.adjustsFontSizeToFitWidth = false
        nutKiemSoat.setTitleColor(.white, for: .normal)
        nutKiemSoat.backgroundColor = tongMinhChung == 0 ? BangMauBCTD.xanhChuDao : ((coSaiPWA || coLech) ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.xanhLaDam)
        nutKiemSoat.layer.cornerRadius = 8
        nutKiemSoat.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        if let pwaUuTien = dsPWASai.first ?? dsPWAPhanTich.first {
            nutKiemSoat.addAction(UIAction { [weak self] _ in
                self?.moChiTietCheckInPWA(pwaUuTien.banGhi, ketQua: pwaUuTien.ketQua)
            }, for: .touchUpInside)
        } else {
            nutKiemSoat.accessibilityIdentifier = o.id
            nutKiemSoat.addTarget(self, action: #selector(bamMoKiemSoatPhat(_:)), for: .touchUpInside)
        }

        let hangThaoTacO = UIStackView(arrangedSubviews: [nutLoTrinh, nutSuaNhanSu, nutKiemSoat])
        hangThaoTacO.axis = .horizontal
        hangThaoTacO.spacing = 6
        hangThaoTacO.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [hangTren, lbTuyen, lbMoTa, lbNS, lbKiemSoat, hangThaoTacO])
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 9),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -9)
        ])

        return the
    }

    @objc func bamSuaNhanSuTuyen(_ sender: UIButton) {
        guard let kh = keHoachMaTran,
              let idO = sender.accessibilityIdentifier,
              let o = kh.cacO.first(where: { $0.id == idO }) else { return }

        let vc = HopChinhSuaNhanSuTuyenViewController(
            oMaTran: o,
            khoiPG: khoiLichPG,
            khoiNV: khoiLichNV,
            keHoachTuan: kh
        ) { [weak self] oMoi in
            guard let self, var khCapNhat = self.keHoachMaTran,
                  let idx = khCapNhat.cacO.firstIndex(where: { $0.id == oMoi.id }) else { return }
            khCapNhat.cacO[idx] = oMoi
            self.keHoachMaTran = khCapNhat
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khCapNhat)
            KhoSoXoayTuaThang.dungChung.capNhatTuKeHoachTuan(khCapNhat)
            self.capNhatGiaoDienMaTran()
            self.dongBoLichLenDMX275Nen()
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc func bamMoKiemSoatPhat(_ sender: UIButton) {
        guard let kh = keHoachMaTran,
              let idO = sender.accessibilityIdentifier,
              let o = kh.cacO.first(where: { $0.id == idO }) else { return }
        moManHinhKiemSoat(cho: o)
    }

    func moManHinhKiemSoat(cho o: OMaTranPhatToRoi) {
        let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == o.tuyenId })
        let vc = ManHinhKiemSoatPhatToRoiViewController(
            oMaTran: o,
            tuyen: tuyen,
            nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
        ) { [weak self] coBangChungMoi in
            guard let self else { return }
            if coBangChungMoi, var kh = self.keHoachMaTran,
               let idx = kh.cacO.firstIndex(where: { $0.id == o.id }) {
                kh.cacO[idx].daPhat = true
                self.keHoachMaTran = kh
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
            }
            self.capNhatGiaoDienMaTran()
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc func bamXemKiemSoatTuan() {
        let vc = HopQuanLyCheckInPWAViewController(
            keHoach: keHoachMaTran,
            dsCheckIn: dsCheckInPWA,
            nguongKiemSoatMet: cauHinhPhanTuyen.nguongKiemSoatMet,
            khiCapNhatCheckIn: { [weak self] dsMoi in
                guard let self else { return }
                self.dsCheckInPWA = dsMoi
                self.capNhatNutCheDoTrangThaiPhat()
                self.capNhatGiaoDienMaTran()
            },
            khiXemTrenBanDo: { [weak self] banGhi in
                self?.zoomDenGhimCheckInPWA(banGhi)
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc func bamXemLichCaDaQuet() {
        let dsPG = khoiLichPG?.danhSachNguoi ?? []
        let dsNV = khoiLichNV?.danhSachNguoi ?? []
        guard !dsPG.isEmpty || !dsNV.isEmpty else {
            if DichVuDongBo.dungChung.choDungWeb {
                hienHopXacNhanDMX(
                    tieuDe: "Chưa có dữ liệu lịch ca",
                    noiDung: "Cụm \(DichVuDongBo.dungChung.maCumWebVeTinh.uppercased()) chưa có lịch PG hoặc Nhân viên. Bạn có muốn dán bảng lịch Nhân viên ngay bây giờ không?",
                    nutXacNhan: "📋 Dán lịch NV ngay",
                    nutHuy: "Để sau"
                ) { [weak self] in
                    self?.bamDanLichNhanVienNhanh()
                }
            } else {
                hienThongBao(tieuDe: "Chưa có dữ liệu lịch ca", noiDung: "Hãy bấm “🔄 Đồng bộ” để tải lịch PG & Nhân viên từ cổng DMX275.")
            }
            return
        }
        let tieuDePG = khoiLichPG.map { "👩‍💼 Lịch PG — \($0.tenTuan) (\($0.danhSachNguoi.count) người)" } ?? "👩‍💼 Lịch PG"
        let tieuDeNV = khoiLichNV.map { "🧑‍🔧 Lịch Nhân viên (\($0.tenSheet)) — \($0.tenTuan) (\($0.danhSachNguoi.count) người)" } ?? "🧑‍🔧 Lịch Nhân viên"
        let onDanNV: (() -> Void)? = DichVuDongBo.dungChung.choDungWeb ? { [weak self] in
            self?.bamDanLichNhanVienNhanh()
        } : nil
        let vc = HopXemLichCaDaQuetViewController(
            dsPG: dsPG,
            dsNV: dsNV,
            tieuDePG: tieuDePG,
            tieuDeNV: tieuDeNV,
            khiBamDanLichNV: onDanNV
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    func taoThanhChuThichTuyenBanDo() -> UIView {
        cuonChuThichTuyen.showsHorizontalScrollIndicator = false
        cuonChuThichTuyen.translatesAutoresizingMaskIntoConstraints = false
        cuonChuThichTuyen.heightAnchor.constraint(equalToConstant: 34).isActive = true

        nganChuThichTuyen.axis = .horizontal
        nganChuThichTuyen.spacing = 6
        nganChuThichTuyen.alignment = .center
        nganChuThichTuyen.translatesAutoresizingMaskIntoConstraints = false
        cuonChuThichTuyen.addSubview(nganChuThichTuyen)

        NSLayoutConstraint.activate([
            nganChuThichTuyen.topAnchor.constraint(equalTo: cuonChuThichTuyen.contentLayoutGuide.topAnchor),
            nganChuThichTuyen.bottomAnchor.constraint(equalTo: cuonChuThichTuyen.contentLayoutGuide.bottomAnchor),
            nganChuThichTuyen.leadingAnchor.constraint(equalTo: cuonChuThichTuyen.contentLayoutGuide.leadingAnchor),
            nganChuThichTuyen.trailingAnchor.constraint(equalTo: cuonChuThichTuyen.contentLayoutGuide.trailingAnchor),
            nganChuThichTuyen.heightAnchor.constraint(equalTo: cuonChuThichTuyen.frameLayoutGuide.heightAnchor)
        ])
        return cuonChuThichTuyen
    }

    func dungLaiThanhChuThichTuyen() {
        nganChuThichTuyen.arrangedSubviews.forEach {
            nganChuThichTuyen.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        cuonChuThichTuyen.isHidden = false

        if !cacTuyen.isEmpty {
            let nutTatCa = UIButton(type: .system)
            let dangChonAll = (tuyenDangLocTrenBanDo == nil)
            nutTatCa.setTitle("Tất cả (\(cacTuyen.count) tuyến)", for: .normal)
            nutTatCa.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            nutTatCa.setTitleColor(dangChonAll ? .white : BangMauBCTD.chuChinh, for: .normal)
            nutTatCa.backgroundColor = dangChonAll ? BangMauBCTD.xanhChuDao : BangMauBCTD.nenThe
            nutTatCa.layer.cornerRadius = 9
            nutTatCa.layer.borderWidth = 1
            nutTatCa.layer.borderColor = (dangChonAll ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.vienDam).cgColor
            nutTatCa.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
            nutTatCa.accessibilityIdentifier = "ALL"
            nutTatCa.addTarget(self, action: #selector(bamLocTuyenTrenBanDo(_:)), for: .touchUpInside)
            nganChuThichTuyen.addArrangedSubview(nutTatCa)

            for t in cacTuyen {
                let dangChon = (tuyenDangLocTrenBanDo == t.id)
                let nut = UIButton(type: .system)
                nut.setTitle("● Tuyến \(t.soThuTu)", for: .normal)
                nut.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
                nut.setTitleColor(dangChon ? .white : t.mauTuyen, for: .normal)
                nut.backgroundColor = dangChon ? t.mauTuyen : BangMauBCTD.nenThe
                nut.layer.cornerRadius = 9
                nut.layer.borderWidth = 1.4
                nut.layer.borderColor = t.mauTuyen.cgColor
                nut.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
                nut.accessibilityIdentifier = t.id
                nut.addTarget(self, action: #selector(bamLocTuyenTrenBanDo(_:)), for: .touchUpInside)
                nganChuThichTuyen.addArrangedSubview(nut)
            }
        }

        let nutThemChip = UIButton(type: .system)
        nutThemChip.setTitle("＋ Tuyến mới", for: .normal)
        nutThemChip.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nutThemChip.setTitleColor(BangMauBCTD.xanhDatChu, for: .normal)
        nutThemChip.backgroundColor = BangMauBCTD.xanhDatPill
        nutThemChip.layer.cornerRadius = 9
        nutThemChip.layer.borderWidth = 1.2
        nutThemChip.layer.borderColor = BangMauBCTD.xanhDatVach.cgColor
        nutThemChip.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nutThemChip.addTarget(self, action: #selector(bamThemTuyenPhatMoi), for: .touchUpInside)
        nganChuThichTuyen.addArrangedSubview(nutThemChip)
    }

    func capNhatKhungChiTietTuyenDangChon() {
        // Đã gộp gọn chỉ dẫn tuyến đang chọn vào thẻ Chọn tuyến chính bên dưới 1 dòng KPI để tránh lặp thẻ
        khungChiTietTuyenChon.isHidden = true
    }

    @objc func bamMoChiTietTuyenDangChon() {
        guard let locID = tuyenDangLocTrenBanDo,
              let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == locID }) else { return }
        moPopupChiTietTuyen(tuyen)
    }

    @objc func bamMoGGMapsTuyenDangChon() {
        guard let locID = tuyenDangLocTrenBanDo,
              let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == locID }) else { return }
        moGoogleMapsChoTuyen(tuyen)
    }

    @objc func bamMoChiTietTuyenTuNut(_ sender: UIButton) {
        guard let id = sender.accessibilityIdentifier,
              let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == id }) else { return }
        moPopupChiTietTuyen(tuyen)
    }

    func moPopupChiTietTuyen(_ tuyen: TuyenPhatToRoiMaTran) {
        let vc = HopChiTietTuyenDuongViewController(
            tuyen: tuyen,
            khiMoGoogleMaps: { [weak self] t in
                self?.moGoogleMapsChoTuyen(t)
            },
            khiCapNhatTuyen: { [weak self] tMoi in
                guard let self, var kh = self.keHoachMaTran,
                      let idx = kh.cacTuyen.firstIndex(where: { $0.id == tMoi.id }) else { return }
                kh.cacTuyen[idx] = tMoi
                self.keHoachMaTran = kh
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
                self.veLaiGhimVaTuyenTrenBanDo()
                self.capNhatKhungChiTietTuyenDangChon()
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc func bamLocTuyenTrenBanDo(_ sender: UIButton) {
        let id = sender.accessibilityIdentifier ?? "ALL"
        if dangChinhSuaTuyen {
            if id == "ALL" || tuyenDangChinhId != id {
                ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
            }
        }
        if id == "ALL" {
            tuyenDangLocTrenBanDo = nil
        } else {
            tuyenDangLocTrenBanDo = (tuyenDangLocTrenBanDo == id) ? nil : id
        }
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatKhungChiTietTuyenDangChon()
        veLaiGhimVaTuyenTrenBanDo()
        if let loc = tuyenDangLocTrenBanDo {
            zoomVaoTuyen(id: loc)
        }
    }

    @objc func bamXemTuyenTrenBanDoTuMaTran(_ sender: UIControl) {
        guard let id = sender.accessibilityIdentifier else { return }
        if dangChinhSuaTuyen && tuyenDangChinhId != id {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
        }
        tuyenDangLocTrenBanDo = id
        hienTuyenToRoi = true
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatKhungChiTietTuyenDangChon()
        veLaiGhimVaTuyenTrenBanDo()
        zoomVaoTuyen(id: id)
        chuyenSangTabBanDoVaCuonDenBanDo()
    }

    func zoomVaoTuyen(id: String) {
        guard let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == id }),
              tuyen.toaDoVeBanDo.count >= 2 else { return }
        var minLat = Double.greatestFiniteMagnitude
        var maxLat = -Double.greatestFiniteMagnitude
        var minLon = Double.greatestFiniteMagnitude
        var maxLon = -Double.greatestFiniteMagnitude
        for pair in tuyen.toaDoVeBanDo where pair.count >= 2 {
            minLat = min(minLat, pair[0]); maxLat = max(maxLat, pair[0])
            minLon = min(minLon, pair[1]); maxLon = max(maxLon, pair[1])
        }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2.0, longitude: (minLon + maxLon) / 2.0)
        let span = MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.55, 0.007), longitudeDelta: max((maxLon - minLon) * 1.55, 0.007))
        banDo.setRegion(MKCoordinateRegion(center: center, span: span), animated: true)
    }

    @objc func bamXemSoXoayTuaThang() {
        let bang = KhoSoXoayTuaThang.dungChung.layBangThang()
        guard !bang.isEmpty else {
            hienThongBao(tieuDe: "Chưa có sổ xoay tua tháng", noiDung: "Hãy bấm “🔄 Đồng bộ” để tải lịch PG & NV từ DMX275 rồi bấm “⚡ Phân lịch xoay vòng”.")
            return
        }
        let vc = HopSoXoayTuaThangViewController(danhSach: bang) { [weak self] in
            self?.capNhatGiaoDienMaTran()
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc func bamCopyMaTranTuan() {
        guard let kh = keHoachMaTran else {
            hienThongBao(tieuDe: "Chưa có ma trận", noiDung: "Hãy bấm \"⚡ Phân lịch xoay vòng\" trước khi sao chép.")
            return
        }
        let tuyenDaPhatIDs = Set(kh.cacO.filter { $0.daPhat }.map { $0.tuyenId })
        let tuyenChuaPhat = kh.cacTuyen.filter { !tuyenDaPhatIDs.contains($0.id) }

        var dong: [String] = [
            "📅 MA TRẬN PHÁT TỜ RƠI XOAY VÒNG (\(kh.nhanTuan))",
            "• Nguồn PG: \(kh.tenNguonPG)",
            "• Nguồn NV: \(kh.tenNguonNV)"
        ]
        if !tuyenChuaPhat.isEmpty {
            dong.append("⚠️ Tuyến chưa phát: \(tuyenChuaPhat.map { $0.ten }.joined(separator: ", "))")
        } else {
            dong.append("✅ Đã phát đủ tất cả \(kh.cacTuyen.count) tuyến!")
        }
        dong.append("")

        for o in kh.cacO {
            let thu = (o.thuIndex >= 0 && o.thuIndex < BoPhanTichLichCaExcel.tenThu.count) ? BoPhanTichLichCaExcel.tenThu[o.thuIndex] : ""
            let tt = o.daPhat ? "[ĐÃ PHÁT]" : "[CHƯA PHÁT]"
            var ns: [String] = []
            if !o.danhSachPG.isEmpty { ns.append("PG: \(o.danhSachPG.joined(separator: ", "))") }
            if !o.danhSachNV.isEmpty { ns.append("NV: \(o.danhSachNV.joined(separator: ", "))") }
            let chuoiNS = ns.isEmpty ? "Chưa phân nhân sự" : ns.joined(separator: " | ")
            dong.append("• \(thu) (\(o.buoi)) \(tt): \(o.tenTuyen) → \(chuoiNS)")
        }

        UIPasteboard.general.string = dong.joined(separator: "\n")
        hienThongBao(tieuDe: "Đã sao chép", noiDung: "Đã sao chép toàn bộ Ma trận phát tờ rơi xoay vòng tuần này để gửi nhóm LINE/Zalo.")
    }
}
