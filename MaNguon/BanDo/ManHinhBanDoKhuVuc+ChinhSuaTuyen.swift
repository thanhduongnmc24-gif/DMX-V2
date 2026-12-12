import UIKit
import MapKit
import CoreLocation
import Security

extension ManHinhBanDoKhuVuc {
    // MARK: - Chỉnh Sửa Tuyến Đường Phát Tờ Rơi Trực Tiếp Trên Bản Đồ & Sheet Chi Tiết

    func datCoDaChinhTuyenThuCong(_ giaTri: Bool) {
        daChinhSuaTuyenThuCong = giaTri
        UserDefaults.standard.set(giaTri, forKey: Self.khoaDaChinhTuyenThuCong)
    }

    func capNhatNutChinhTuyenBanDo() {
        if dangChinhSuaTuyen {
            nutBatTatTuyen.setTitle("✅ Xong chỉnh", for: .normal)
            nutBatTatTuyen.setTitleColor(.white, for: .normal)
            nutBatTatTuyen.backgroundColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.96)
            nutBatTatTuyen.layer.borderColor = UIColor.white.cgColor
        } else {
            nutBatTatTuyen.setTitle("✏️ Chỉnh tuyến", for: .normal)
            nutBatTatTuyen.setTitleColor(.white, for: .normal)
            nutBatTatTuyen.backgroundColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.95)
            nutBatTatTuyen.layer.borderColor = UIColor.white.withAlphaComponent(0.85).cgColor
        }
    }

    func capNhatThanhChinhSuaTuyen() {
        khungThanhChinhTuyen.isHidden = !dangChinhSuaTuyen
        capNhatNutChinhTuyenBanDo()
        guard dangChinhSuaTuyen,
              let editId = tuyenDangChinhId,
              let tuyen = keHoachMaTran?.cacTuyen.first(where: { $0.id == editId }) else {
            return
        }
        let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)
        let soDiem = tuyen.cacDiemMucTieu.count
        let trangThai = dangBamDuongChinhTuyen
            ? " • Đang bám đường..."
            : (soDiem > 0 ? " • \(km)" : " • Chưa có điểm")
        nhanTieuDeChinhTuyen.text = "✏️ Đang chỉnh: \(tuyen.ten) (\(soDiem) điểm\(trangThai))"
        khungThanhChinhTuyen.layer.borderColor = tuyen.mauTuyen.cgColor

        nutHoanTacChinh.isEnabled = !lichSuChinhTuyen.isEmpty
        nutHoanTacChinh.alpha = lichSuChinhTuyen.isEmpty ? 0.45 : 1.0
        nutBamDuongChinh.isEnabled = (soDiem >= 1 && !dangBamDuongChinhTuyen)
        nutBamDuongChinh.alpha = (soDiem >= 1 && !dangBamDuongChinhTuyen) ? 1.0 : 0.5
        if dangBamDuongChinhTuyen {
            vongQuayChinhTuyen.startAnimating()
        } else {
            vongQuayChinhTuyen.stopAnimating()
        }
    }

    func damBaoCoKeHoachDeChinh() -> KeHoachMaTranTuan {
        if let kh = keHoachMaTran, !kh.cacTuyen.isEmpty {
            return kh
        }
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let tuyenDau = TuyenPhatToRoiMaTran(
            id: "tuyen_tuy_chinh_\(Int(Date().timeIntervalSince1970))",
            soThuTu: 1,
            ten: "Tuyến 1 — Tự chỉnh",
            moTaDiemNong: "Chạm bản đồ để thêm điểm dừng phát tờ rơi",
            soDiemNong: 0,
            cacToaDo: [[dau.latitude, dau.longitude]],
            cacDiemMucTieu: [],
            tenDiemXuatPhat: tenXuatPhatHienTai()
        )
        let khMoi = BoLapMaTranToRoiXoayVong.lapMaTranTuan(
            cacTuyen: [tuyenDau],
            khoiPG: khoiLichPG,
            khoiNV: khoiLichNV,
            cauHinh: cauHinhPhanTuyen,
            giuTrangThaiCu: keHoachMaTran
        )
        keHoachMaTran = khMoi
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(khMoi)
        return khMoi
    }

    @objc func bamThemTuyenPhatMoi() {
        let ac = UIAlertController(
            title: "Tạo tuyến phát tờ rơi mới",
            message: "Đặt tên cho tuyến đường mới (sau khi tạo bạn chạm trực tiếp lên bản đồ để chấm các điểm phát).",
            preferredStyle: .alert
        )
        let sttMoi = (keHoachMaTran?.cacTuyen.count ?? 0) + 1
        ac.addTextField { tf in
            tf.placeholder = "VD: Tuyến \(sttMoi) — Đường Quang Trung"
            tf.text = "Tuyến \(sttMoi)"
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Tạo & Chấm điểm ngay", style: .default) { [weak self, weak ac] _ in
            guard let self else { return }
            let tenRaw = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let tenChuan = tenRaw.isEmpty ? "Tuyến \(sttMoi)" : tenRaw
            self.taoTuyenPhatMoiVaChinh(ten: tenChuan)
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    func taoTuyenPhatMoiVaChinh(ten: String) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let sttMoi = (keHoachMaTran?.cacTuyen.count ?? 0) + 1
        let tuyenMoi = TuyenPhatToRoiMaTran(
            id: "tuyen_tc_\(UUID().uuidString.prefix(8))",
            soThuTu: sttMoi,
            ten: ten,
            moTaDiemNong: "Chạm bản đồ để thêm điểm dừng phát tờ rơi",
            soDiemNong: 0,
            cacToaDo: [[dau.latitude, dau.longitude]],
            cacDiemMucTieu: [],
            tenDiemXuatPhat: tenXuatPhatHienTai()
        )
        if var khCu = keHoachMaTran {
            khCu.cacTuyen.append(tuyenMoi)
            keHoachMaTran = khCu
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khCu)
        } else {
            let khMoi = BoLapMaTranToRoiXoayVong.lapMaTranTuan(
                cacTuyen: [tuyenMoi],
                khoiPG: khoiLichPG,
                khoiNV: khoiLichNV,
                cauHinh: cauHinhPhanTuyen,
                giuTrangThaiCu: nil
            )
            keHoachMaTran = khMoi
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(khMoi)
        }
        datCoDaChinhTuyenThuCong(true)
        capNhatGiaoDienMaTran()
        batCheDoChinhSuaTuyen(id: tuyenMoi.id)
    }

    @objc func bamChinhSuaTuyenTrenBanDo() {
        if dangChinhSuaTuyen {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
            return
        }
        moMenuChonTuyenDeChinh(nguonView: nutBatTatTuyen)
    }

    @objc func bamChinhSuaTuyenTrongKhung() {
        if let locID = tuyenDangLocTrenBanDo,
           let kh = keHoachMaTran,
           kh.cacTuyen.contains(where: { $0.id == locID }) {
            batCheDoChinhSuaTuyen(id: locID)
            return
        }
        moMenuChonTuyenDeChinh(nguonView: nutChinhSuaTuyenTrongKhung)
    }

    func moMenuChonTuyenDeChinh(nguonView: UIView) {
        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        if cacTuyen.isEmpty {
            let kh = damBaoCoKeHoachDeChinh()
            if let dau = kh.cacTuyen.first {
                batCheDoChinhSuaTuyen(id: dau.id)
            }
            return
        }
        if let locID = tuyenDangLocTrenBanDo,
           cacTuyen.contains(where: { $0.id == locID }) {
            batCheDoChinhSuaTuyen(id: locID)
            return
        }

        let ac = UIAlertController(
            title: "Chỉnh sửa tuyến phát tờ rơi",
            message: "Chọn 1 tuyến để thêm/dời/xóa điểm dừng trực tiếp trên bản đồ hoặc tạo tuyến mới.",
            preferredStyle: .actionSheet
        )
        for t in cacTuyen {
            let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(t.tongQuangDuongMet)
            let moTa = t.cacDiemMucTieu.isEmpty ? "chưa có điểm" : "\(t.cacDiemMucTieu.count) điểm • \(km)"
            ac.addAction(UIAlertAction(title: "✏️ \(t.ten) (\(moTa))", style: .default) { [weak self] _ in
                self?.batCheDoChinhSuaTuyen(id: t.id)
            })
        }
        ac.addAction(UIAlertAction(title: "＋ Tạo tuyến phát tờ rơi mới", style: .default) { [weak self] _ in
            self?.bamThemTuyenPhatMoi()
        })
        ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = ac.popoverPresentationController {
            pop.sourceView = nguonView
            pop.sourceRect = nguonView.bounds
        }
        present(ac, animated: true)
    }

    func batCheDoChinhSuaTuyen(id: String) {
        guard let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == id }) else { return }
        if cheDoTrangThaiPhat {
            cheDoTrangThaiPhat = false
            capNhatNutCheDoTrangThaiPhat()
            capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        }
        dangChinhSuaTuyen = true
        tuyenDangChinhId = tuyen.id
        tuyenDangLocTrenBanDo = tuyen.id
        lichSuChinhTuyen = []
        if !dangPhongToBanDo {
            rangBuocChieuCaoBanDo?.constant = 440
            UIView.animate(withDuration: 0.22) {
                self.view.layoutIfNeeded()
            }
        }
        capNhatThanhChinhSuaTuyen()
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        veLaiGhimVaTuyenTrenBanDo()
        if tuyen.toaDoVeBanDo.count >= 2 {
            zoomVaoTuyen(id: tuyen.id)
        }
        chuyenSangTabBanDoVaCuonDenBanDo()
        nhanTrangThaiQuet.text = "✏️ Đang chỉnh “\(tuyen.ten)”: Chạm bản đồ để thêm điểm • Giữ & kéo ghim số để dời • Chạm ghim để đổi tên / xóa."
    }

    func ketThucCheDoChinhSuaTuyen(luuVaDongBo: Bool) {
        guard dangChinhSuaTuyen else { return }
        let idVuaChinh = tuyenDangChinhId
        henBamDuongWorkItem?.cancel()
        henBamDuongWorkItem = nil
        dangChinhSuaTuyen = false
        tuyenDangChinhId = nil
        lichSuChinhTuyen = []
        dangBamDuongChinhTuyen = false
        vongQuayChinhTuyen.stopAnimating()

        if !dangPhongToBanDo {
            rangBuocChieuCaoBanDo?.constant = 380
            UIView.animate(withDuration: 0.2) {
                self.view.layoutIfNeeded()
            }
        }

        capNhatThanhChinhSuaTuyen()
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        veLaiGhimVaTuyenTrenBanDo()

        if luuVaDongBo, let id = idVuaChinh, var kh = keHoachMaTran {
            dongBoTenTuyenVaoCacO(trong: &kh)
            keHoachMaTran = kh
            KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
            capNhatGiaoDienMaTran()
            if let t = kh.cacTuyen.first(where: { $0.id == id }), !t.laDuongThucTe, t.cacToaDo.count >= 2 {
                chayBamDuongChoTuyen(id: id, dongBoDMXSauKhiXong: true)
            } else {
                dongBoLichLenDMX275Nen()
            }
            nhanTrangThaiQuet.text = "✅ Đã lưu thay đổi tuyến phát tờ rơi và tự động đồng bộ lên DMX275."
        }
    }

    @objc func bamLuuXongChinhTuyen() {
        ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
    }

    @objc func bamHoanTacChinhTuyen() {
        guard dangChinhSuaTuyen,
              let banTruoc = lichSuChinhTuyen.popLast() else { return }
        capNhatTuyenSauChinhSua(banTruoc, luuLichSu: false, henBamDuong: true)
    }

    @objc func bamBamDuongTuyenDangChinh() {
        guard let editId = tuyenDangChinhId else { return }
        chayBamDuongChoTuyen(id: editId, dongBoDMXSauKhiXong: false)
    }

    @objc func bamMoSheetChinhTuyenDangChinh() {
        guard let editId = tuyenDangChinhId ?? tuyenDangLocTrenBanDo,
              let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == editId }) else { return }
        moSheetChinhSuaTuyen(tuyen)
    }

    func moSheetChinhSuaTuyen(_ tuyen: TuyenPhatToRoiMaTran) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let tongTuyen = keHoachMaTran?.cacTuyen.count ?? 1
        let vc = HopChinhSuaTuyenPhatToRoiViewController(
            tuyen: tuyen,
            tamToaDo: dau,
            coTheXoaTuyen: tongTuyen > 1,
            khiLuu: { [weak self] tuyenMoi in
                guard let self else { return }
                self.capNhatTuyenSauChinhSua(tuyenMoi, luuLichSu: true, henBamDuong: false)
                self.capNhatGiaoDienMaTran()
                if tuyenMoi.cacToaDo.count >= 2 {
                    self.chayBamDuongChoTuyen(id: tuyenMoi.id, dongBoDMXSauKhiXong: true)
                } else {
                    self.dongBoLichLenDMX275Nen()
                }
            },
            khiChinhTrenBanDo: { [weak self] tuyenMoi in
                guard let self else { return }
                self.capNhatTuyenSauChinhSua(tuyenMoi, luuLichSu: true, henBamDuong: true)
                self.batCheDoChinhSuaTuyen(id: tuyenMoi.id)
            },
            khiXoaTuyen: { [weak self] in
                self?.xoaTuyenPhat(id: tuyen.id)
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc func xuLyChamBanDoThemDiem(_ gesture: UITapGestureRecognizer) {
        guard dangChinhSuaTuyen,
              gesture.state == .ended,
              let editId = tuyenDangChinhId,
              let kh = keHoachMaTran,
              var tuyen = kh.cacTuyen.first(where: { $0.id == editId }) else { return }

        let diemTap = gesture.location(in: banDo)
        let toaDo = banDo.convert(diemTap, toCoordinateFrom: banDo)
        let sttMoi = tuyen.cacDiemMucTieu.count + 1
        let diemIdMoi = "diem_\(UUID().uuidString.prefix(8))"
        let tenTam = "Điểm #\(sttMoi)"
        let diemMoi = DiemMucTieuTuyen(
            id: diemIdMoi,
            ten: tenTam,
            diaChi: "",
            loaiRaw: "Tự chọn",
            viDo: toaDo.latitude,
            kinhDo: toaDo.longitude
        )

        let banTruoc = tuyen
        tuyen.cacDiemMucTieu.append(diemMoi)
        tinhUocLuongNhanhChoTuyen(&tuyen)
        lichSuChinhTuyen.append(banTruoc)
        if lichSuChinhTuyen.count > 25 { lichSuChinhTuyen.removeFirst() }
        capNhatTuyenSauChinhSua(tuyen, luuLichSu: false, henBamDuong: true)

        // Tự động tra tên đường / khu vực chạy nền để hiển thị tên đẹp thay cho "Điểm #N"
        traTenDiaChiChoDiem(tuyenId: editId, diemId: diemIdMoi, tenMacDinhCu: tenTam, toaDo: toaDo)
    }

    func capNhatToaDoDiemSauKhiKeo(tuyenId: String, diemId: String, toaDoMoi: CLLocationCoordinate2D) {
        guard let kh = keHoachMaTran,
              var tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }),
              let idxDiem = tuyen.cacDiemMucTieu.firstIndex(where: { $0.id == diemId }) else { return }

        let banTruoc = tuyen
        let tenCu = tuyen.cacDiemMucTieu[idxDiem].ten
        tuyen.cacDiemMucTieu[idxDiem].viDo = toaDoMoi.latitude
        tuyen.cacDiemMucTieu[idxDiem].kinhDo = toaDoMoi.longitude
        tinhUocLuongNhanhChoTuyen(&tuyen)
        lichSuChinhTuyen.append(banTruoc)
        if lichSuChinhTuyen.count > 25 { lichSuChinhTuyen.removeFirst() }
        capNhatTuyenSauChinhSua(tuyen, luuLichSu: false, henBamDuong: true)

        if tenCu.hasPrefix("Điểm #") || tuyen.cacDiemMucTieu[idxDiem].loaiRaw == "Tự chọn" {
            traTenDiaChiChoDiem(tuyenId: tuyenId, diemId: diemId, tenMacDinhCu: tenCu, toaDo: toaDoMoi)
        }
    }

    func traTenDiaChiChoDiem(tuyenId: String, diemId: String, tenMacDinhCu: String, toaDo: CLLocationCoordinate2D) {
        let loc = CLLocation(latitude: toaDo.latitude, longitude: toaDo.longitude)
        CLGeocoder().reverseGeocodeLocation(loc) { [weak self] placemarks, _ in
            guard let self, let pm = placemarks?.first else { return }
            let tenDuong = [pm.subThoroughfare, pm.thoroughfare].compactMap { $0 }.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            let khuVuc = [pm.subLocality, pm.locality].compactMap { $0 }.joined(separator: ", ").trimmingCharacters(in: .whitespacesAndNewlines)
            let tenMoi = !tenDuong.isEmpty ? tenDuong : (!khuVuc.isEmpty ? khuVuc : (pm.name ?? ""))
            guard !tenMoi.isEmpty else { return }

            DispatchQueue.main.async {
                guard var kh = self.keHoachMaTran,
                      let tIdx = kh.cacTuyen.firstIndex(where: { $0.id == tuyenId }),
                      let dIdx = kh.cacTuyen[tIdx].cacDiemMucTieu.firstIndex(where: { $0.id == diemId }) else { return }
                // Chỉ tự đổi tên nếu người dùng chưa tự đặt tên riêng
                if kh.cacTuyen[tIdx].cacDiemMucTieu[dIdx].ten == tenMacDinhCu {
                    kh.cacTuyen[tIdx].cacDiemMucTieu[dIdx].ten = tenMoi
                }
                if kh.cacTuyen[tIdx].cacDiemMucTieu[dIdx].diaChi.isEmpty && !khuVuc.isEmpty {
                    kh.cacTuyen[tIdx].cacDiemMucTieu[dIdx].diaChi = khuVuc
                }
                let tenCacDiem = kh.cacTuyen[tIdx].cacDiemMucTieu.prefix(4).map { $0.ten }.joined(separator: ", ")
                if !tenCacDiem.isEmpty {
                    kh.cacTuyen[tIdx].moTaDiemNong = tenCacDiem
                }
                self.dongBoTenTuyenVaoCacO(trong: &kh)
                self.keHoachMaTran = kh
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
                if !self.dangKeoGhimDiem {
                    self.veLaiGhimVaTuyenTrenBanDo()
                }
                self.capNhatKhungTuyenPhatToRoi()
                self.capNhatThanhChinhSuaTuyen()
            }
        }
    }

    func moMenuThaoTacDiemTuyen(tuyenId: String, diemId: String, nguonView: UIView) {
        guard let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }),
              let idx = tuyen.cacDiemMucTieu.firstIndex(where: { $0.id == diemId }) else { return }
        let diem = tuyen.cacDiemMucTieu[idx]
        let dc = diem.diaChi.isEmpty ? "" : "\n\(diem.diaChi)"
        let ac = UIAlertController(
            title: "Điểm #\(idx + 1): \(diem.ten)",
            message: "\(tuyen.ten)\(dc)",
            preferredStyle: .actionSheet
        )
        ac.addAction(UIAlertAction(title: "✏️ Đổi tên điểm dừng", style: .default) { [weak self] _ in
            self?.moHopDoiTenDiemTuyen(tuyenId: tuyenId, diemId: diemId)
        })
        if idx > 0 {
            ac.addAction(UIAlertAction(title: "⬆️ Đưa lên trước (thành Điểm #\(idx))", style: .default) { [weak self] _ in
                self?.doiThuTuDiemTuyen(tuyenId: tuyenId, tu: idx, den: idx - 1)
            })
        }
        if idx < tuyen.cacDiemMucTieu.count - 1 {
            ac.addAction(UIAlertAction(title: "⬇️ Đưa xuống sau (thành Điểm #\(idx + 2))", style: .default) { [weak self] _ in
                self?.doiThuTuDiemTuyen(tuyenId: tuyenId, tu: idx, den: idx + 1)
            })
        }
        if !dangChinhSuaTuyen {
            ac.addAction(UIAlertAction(title: "✏️ Bật chế độ kéo / thêm điểm cho tuyến này", style: .default) { [weak self] _ in
                self?.batCheDoChinhSuaTuyen(id: tuyenId)
            })
        }
        ac.addAction(UIAlertAction(title: "🗺️ Dẫn đường Google Maps đến điểm này", style: .default) { [weak self] _ in
            self?.moGoogleMapsDanDuong(den: CLLocationCoordinate2D(latitude: diem.viDo, longitude: diem.kinhDo))
        })
        ac.addAction(UIAlertAction(title: "🗑️ Xóa điểm này khỏi tuyến", style: .destructive) { [weak self] _ in
            self?.xoaDiemKhoiTuyen(tuyenId: tuyenId, diemId: diemId)
        })
        ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = ac.popoverPresentationController {
            pop.sourceView = nguonView
            pop.sourceRect = nguonView.bounds
        }
        present(ac, animated: true)
    }

    func moHopDoiTenDiemTuyen(tuyenId: String, diemId: String) {
        guard let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }),
              let diem = tuyen.cacDiemMucTieu.first(where: { $0.id == diemId }) else { return }
        let ac = UIAlertController(title: "Đổi tên điểm dừng", message: "Nhập tên đường, khu dân cư hoặc mốc phát tờ rơi dễ nhớ.", preferredStyle: .alert)
        ac.addTextField { tf in
            tf.placeholder = "Tên điểm dừng..."
            tf.text = diem.ten
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self, weak ac] _ in
            guard let self,
                  let khMoi = self.keHoachMaTran,
                  var t = khMoi.cacTuyen.first(where: { $0.id == tuyenId }),
                  let i = t.cacDiemMucTieu.firstIndex(where: { $0.id == diemId }) else { return }
            let tenMoi = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tenMoi.isEmpty else { return }
            t.cacDiemMucTieu[i].ten = tenMoi
            self.tinhUocLuongNhanhChoTuyen(&t, giuDuongThucTe: true)
            self.capNhatTuyenSauChinhSua(t, luuLichSu: true, henBamDuong: false)
            self.capNhatGiaoDienMaTran()
            if !self.dangChinhSuaTuyen {
                self.dongBoLichLenDMX275Nen()
            }
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    func doiThuTuDiemTuyen(tuyenId: String, tu: Int, den: Int) {
        guard let kh = keHoachMaTran,
              var tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }),
              tu >= 0 && tu < tuyen.cacDiemMucTieu.count,
              den >= 0 && den < tuyen.cacDiemMucTieu.count else { return }
        let muc = tuyen.cacDiemMucTieu.remove(at: tu)
        tuyen.cacDiemMucTieu.insert(muc, at: den)
        tinhUocLuongNhanhChoTuyen(&tuyen)
        capNhatTuyenSauChinhSua(tuyen, luuLichSu: true, henBamDuong: true)
    }

    func xoaDiemKhoiTuyen(tuyenId: String, diemId: String) {
        guard let kh = keHoachMaTran,
              var tuyen = kh.cacTuyen.first(where: { $0.id == tuyenId }) else { return }
        tuyen.cacDiemMucTieu.removeAll { $0.id == diemId }
        tinhUocLuongNhanhChoTuyen(&tuyen)
        capNhatTuyenSauChinhSua(tuyen, luuLichSu: true, henBamDuong: true)
    }

    func xoaTuyenPhat(id: String) {
        guard var kh = keHoachMaTran, kh.cacTuyen.count > 1 else {
            hienThongBao(tieuDe: "Không thể xóa tuyến cuối", noiDung: "Cần giữ lại ít nhất 1 tuyến đường phát tờ rơi.")
            return
        }
        if dangChinhSuaTuyen && tuyenDangChinhId == id {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: false)
        }
        kh.cacTuyen.removeAll { $0.id == id }
        kh.cacO.removeAll { $0.tuyenId == id }
        // Đánh lại số thứ tự 1...N sạch đẹp
        kh.cacTuyen = kh.cacTuyen.enumerated().map { idx, t in
            TuyenPhatToRoiMaTran(
                id: t.id,
                soThuTu: idx + 1,
                ten: t.ten,
                moTaDiemNong: t.moTaDiemNong,
                soDiemNong: t.soDiemNong,
                cacToaDo: t.cacToaDo,
                cacDiemMucTieu: t.cacDiemMucTieu,
                tenDiemXuatPhat: t.tenDiemXuatPhat,
                toaDoDuongThucTe: t.toaDoDuongThucTe,
                laDuongThucTe: t.laDuongThucTe,
                tongQuangDuongMet: t.tongQuangDuongMet,
                thoiGianXeMayPhut: t.thoiGianXeMayPhut,
                thoiGianDiBoPhut: t.thoiGianDiBoPhut,
                chiDanTungBuoc: t.chiDanTungBuoc
            )
        }
        if tuyenDangLocTrenBanDo == id {
            tuyenDangLocTrenBanDo = nil
        }
        datCoDaChinhTuyenThuCong(true)
        keHoachMaTran = kh
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
        capNhatGiaoDienMaTran()
        dongBoLichLenDMX275Nen()
    }

    func tinhUocLuongNhanhChoTuyen(_ tuyen: inout TuyenPhatToRoiMaTran, giuDuongThucTe: Bool = false) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let tenXP = tenXuatPhatHienTai()
        tuyen.tenDiemXuatPhat = tenXP
        var coords: [[Double]] = [[dau.latitude, dau.longitude]]
        for d in tuyen.cacDiemMucTieu {
            coords.append([d.viDo, d.kinhDo])
        }
        tuyen.cacToaDo = coords
        tuyen.soDiemNong = tuyen.cacDiemMucTieu.count
        if tuyen.cacDiemMucTieu.isEmpty {
            tuyen.moTaDiemNong = "Chạm bản đồ để thêm điểm dừng phát tờ rơi"
        } else {
            let dsTen = tuyen.cacDiemMucTieu.prefix(4).map { $0.ten }.joined(separator: ", ")
            tuyen.moTaDiemNong = tuyen.cacDiemMucTieu.count > 4 ? "\(dsTen) (+\(tuyen.cacDiemMucTieu.count - 4) điểm)" : dsTen
        }

        if !giuDuongThucTe {
            tuyen.toaDoDuongThucTe = []
            tuyen.laDuongThucTe = false
            var tongMet = 0.0
            var buoc: [BuocChiDanTuyen] = [
                BuocChiDanTuyen(stt: 1, hanhDong: "🚩 Xuất phát", noiDung: "Bắt đầu từ \(tenXP)", khoangCachMet: 0, laDiemDung: false)
            ]
            for i in 1..<coords.count {
                let p1 = CLLocation(latitude: coords[i - 1][0], longitude: coords[i - 1][1])
                let p2 = CLLocation(latitude: coords[i][0], longitude: coords[i][1])
                let seg = p1.distance(from: p2) * 1.28
                tongMet += seg
                if i - 1 < tuyen.cacDiemMucTieu.count {
                    let d = tuyen.cacDiemMucTieu[i - 1]
                    buoc.append(BuocChiDanTuyen(
                        stt: buoc.count + 1,
                        hanhDong: "📍 Điểm #\(i)",
                        noiDung: "Đến \(d.ten) • ước lượng \(BoDanDuongTuyenThucTe.dinhDangKhoangCach(seg))",
                        khoangCachMet: seg,
                        laDiemDung: true
                    ))
                }
            }
            tuyen.tongQuangDuongMet = tongMet
            tuyen.thoiGianXeMayPhut = tuyen.cacDiemMucTieu.isEmpty ? 0 : BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: tongMet)
            tuyen.thoiGianDiBoPhut = tuyen.cacDiemMucTieu.isEmpty ? 0 : BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: tongMet)
            tuyen.chiDanTungBuoc = buoc
        }
    }

    func dongBoTenTuyenVaoCacO(trong kh: inout KeHoachMaTranTuan) {
        let banDoTuyen = Dictionary(uniqueKeysWithValues: kh.cacTuyen.map { ($0.id, $0) })
        kh.cacO = kh.cacO.map { o in
            guard let t = banDoTuyen[o.tuyenId] else { return o }
            return OMaTranPhatToRoi(
                id: o.id,
                thuIndex: o.thuIndex,
                buoi: o.buoi,
                tuyenId: o.tuyenId,
                tenTuyen: t.ten,
                moTaTuyen: t.moTaDiemNong,
                danhSachPG: o.danhSachPG,
                danhSachNV: o.danhSachNV,
                daPhat: o.daPhat
            )
        }
    }

    func capNhatTuyenSauChinhSua(_ tuyenMoi: TuyenPhatToRoiMaTran, luuLichSu: Bool, henBamDuong: Bool) {
        guard var kh = keHoachMaTran,
              let idx = kh.cacTuyen.firstIndex(where: { $0.id == tuyenMoi.id }) else { return }
        if luuLichSu && dangChinhSuaTuyen && tuyenDangChinhId == tuyenMoi.id {
            lichSuChinhTuyen.append(kh.cacTuyen[idx])
            if lichSuChinhTuyen.count > 25 { lichSuChinhTuyen.removeFirst() }
        }
        kh.cacTuyen[idx] = tuyenMoi
        dongBoTenTuyenVaoCacO(trong: &kh)
        keHoachMaTran = kh
        datCoDaChinhTuyenThuCong(true)
        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)

        veLaiGhimVaTuyenTrenBanDo()
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatThanhChinhSuaTuyen()

        if henBamDuong && tuyenMoi.cacToaDo.count >= 2 {
            henBamDuongWorkItem?.cancel()
            let idCanBam = tuyenMoi.id
            let work = DispatchWorkItem { [weak self] in
                self?.chayBamDuongChoTuyen(id: idCanBam, dongBoDMXSauKhiXong: false)
            }
            henBamDuongWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
        }
    }

    func chayBamDuongChoTuyen(id: String, dongBoDMXSauKhiXong: Bool) {
        guard let kh = keHoachMaTran,
              let tuyen = kh.cacTuyen.first(where: { $0.id == id }),
              tuyen.cacToaDo.count >= 2 else { return }

        phienDanDuongID += 1
        let phienHienTai = phienDanDuongID
        let tenXP = tenXuatPhatHienTai()
        let soToaDoGoc = tuyen.cacToaDo

        if dangChinhSuaTuyen && tuyenDangChinhId == id {
            dangBamDuongChinhTuyen = true
            capNhatThanhChinhSuaTuyen()
        }

        BoDanDuongTuyenThucTe.dungChung.tinhDuongThucTeChoMotTuyen(
            tuyen: tuyen,
            tenDiemXuatPhat: tenXP
        ) { [weak self] daBamDuong in
            DispatchQueue.main.async {
                guard let self else { return }
                if self.dangChinhSuaTuyen && self.tuyenDangChinhId == id {
                    self.dangBamDuongChinhTuyen = false
                }
                guard self.phienDanDuongID == phienHienTai,
                      var khMoi = self.keHoachMaTran,
                      let idx = khMoi.cacTuyen.firstIndex(where: { $0.id == id }),
                      khMoi.cacTuyen[idx].cacToaDo == soToaDoGoc else {
                    self.capNhatThanhChinhSuaTuyen()
                    return
                }
                // Giữ tên & tên điểm mới nhất nếu người dùng hoặc geocoder vừa cập nhật trong lúc đang tính đường
                var banHopNhat = daBamDuong
                banHopNhat.ten = khMoi.cacTuyen[idx].ten
                banHopNhat.moTaDiemNong = khMoi.cacTuyen[idx].moTaDiemNong
                banHopNhat.cacDiemMucTieu = khMoi.cacTuyen[idx].cacDiemMucTieu
                khMoi.cacTuyen[idx] = banHopNhat
                self.keHoachMaTran = khMoi
                KhoMaTranPhatToRoi.dungChung.luuKeHoach(khMoi)
                if !self.dangKeoGhimDiem {
                    self.veLaiGhimVaTuyenTrenBanDo()
                }
                self.capNhatKhungTuyenPhatToRoi()
                self.capNhatThanhChinhSuaTuyen()
                if dongBoDMXSauKhiXong {
                    self.dongBoLichLenDMX275Nen()
                }
            }
        }
    }
}
