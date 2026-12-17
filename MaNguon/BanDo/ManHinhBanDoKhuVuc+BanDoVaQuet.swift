import UIKit
import MapKit
import CoreLocation
import Security

extension ManHinhBanDoKhuVuc {
    // MARK: - Xử Lý Bản Đồ & Google Maps Tile Layer

    func apDungLopNenBanDo() {
        if let cu = lopTileGoogle {
            banDo.removeOverlay(cu)
            lopTileGoogle = nil
        }

        switch kieuNenBanDo {
        case .googleDuongPho:
            let tile = MKTileOverlay(urlTemplate: "https://mt1.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}")
            tile.canReplaceMapContent = true
            tile.maximumZ = 20
            lopTileGoogle = tile
            banDo.insertOverlay(tile, at: 0, level: .aboveLabels)
        case .googleVeTinh:
            let tile = MKTileOverlay(urlTemplate: "https://mt1.google.com/vt/lyrs=y&hl=vi&x={x}&y={y}&z={z}")
            tile.canReplaceMapContent = true
            tile.maximumZ = 20
            lopTileGoogle = tile
            banDo.insertOverlay(tile, at: 0, level: .aboveLabels)
        case .appleMap:
            banDo.mapType = .standard
        }
    }

    func capNhatTamVaVongTronTrenBanDo(diChuyenCamera: Bool) {
        let vongCu = banDo.overlays.filter { $0 is MKCircle }
        banDo.removeOverlays(vongCu)

        let ghimTamCu = banDo.annotations.filter { $0 is GhimTamQuetAnnotation }
        banDo.removeAnnotations(ghimTamCu)

        // Khi bật chế độ "Trạng thái phát tờ rơi", ẩn toàn bộ vòng tròn & ghim tâm quét để bản đồ CHỈ hiện Tuyến + Check-in!
        if cheDoTrangThaiPhat {
            return
        }

        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        let hienVongPhatRieng = (cauHinhPhanTuyen.banKinhPhatToRoiMet >= 200 && abs(bkPhat - banKinhMet) >= 10)

        let cacTam = danhSachTamDangChonDeQuet()
        for t in cacTam {
            let moTaVong = hienVongPhatRieng
                ? "Quét: \(Int(banKinhMet))m • Phát tờ rơi: \(Int(bkPhat))m"
                : "Bán kính quét & phát: \(Int(banKinhMet))m"
            let ghim = GhimTamQuetAnnotation(
                coordinate: t.toaDo,
                title: t.ten,
                subtitle: moTaVong,
                laSieuThiDaLuu: t.laSieuThiLuu
            )
            banDo.addAnnotation(ghim)

            let vongQuet = MKCircle(center: t.toaDo, radius: banKinhMet)
            banDo.addOverlay(vongQuet, level: .aboveLabels)

            if hienVongPhatRieng {
                let vongPhat = VongBanKinhToRoiCircle(center: t.toaDo, radius: bkPhat)
                banDo.addOverlay(vongPhat, level: .aboveLabels)
            }
        }

        if diChuyenCamera {
            let bkHien = max(banKinhMet, bkPhat)
            if cacTam.count == 1, let dau = cacTam.first {
                let spanMet = max(600, bkHien * 2.55)
                let region = MKCoordinateRegion(center: dau.toaDo, latitudinalMeters: spanMet, longitudinalMeters: spanMet)
                banDo.setRegion(region, animated: true)
            } else if cacTam.count > 1 {
                var minLat = Double.greatestFiniteMagnitude
                var maxLat = -Double.greatestFiniteMagnitude
                var minLon = Double.greatestFiniteMagnitude
                var maxLon = -Double.greatestFiniteMagnitude
                for t in cacTam {
                    minLat = min(minLat, t.toaDo.latitude)
                    maxLat = max(maxLat, t.toaDo.latitude)
                    minLon = min(minLon, t.toaDo.longitude)
                    maxLon = max(maxLon, t.toaDo.longitude)
                }
                let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2.0, longitude: (minLon + maxLon) / 2.0)
                let latDelta = max((maxLat - minLat) * 1.45, (bkHien * 2.6) / 111000.0)
                let lonDelta = max((maxLon - minLon) * 1.45, (bkHien * 2.6) / 111000.0)
                let region = MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta))
                banDo.setRegion(region, animated: true)
            }
        }
    }

    func danhSachTuyenIdCuaNhanSuDangLoc() -> Set<String>? {
        guard let tenLoc = tenNhanSuDangLoc, !tenLoc.isEmpty, let kh = keHoachMaTran else { return nil }
        let key = KhoCheckInPWADongBo.tenChuanHoaKhongCa(tenLoc)
        var ids = Set<String>()
        for o in kh.cacO {
            let ds = (o.danhSachPG + o.danhSachNV).map { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) }
            if ds.contains(where: { $0 == key || $0.contains(key) || key.contains($0) }) {
                ids.insert(o.tuyenId)
            }
        }
        return ids.isEmpty ? nil : ids
    }

    func veLaiGhimVaTuyenTrenBanDo() {
        let ghimCu = banDo.annotations.filter { $0 is GhimDiaDiemAnnotation }
        banDo.removeAnnotations(ghimCu)

        let ghimDiemTuyenCu = banDo.annotations.filter { $0 is GhimDiemTuyenAnnotation }
        banDo.removeAnnotations(ghimDiemTuyenCu)

        let duongCu = banDo.overlays.filter { $0 is MKPolyline }
        banDo.removeOverlays(duongCu)

        let nhanTuyenCu = banDo.annotations.filter { $0 is GhimNhanTuyenAnnotation }
        banDo.removeAnnotations(nhanTuyenCu)

        let ghimBangChungCu = banDo.annotations.filter { $0 is GhimBangChungAnnotation }
        banDo.removeAnnotations(ghimBangChungCu)

        let ghimPWACu = banDo.annotations.filter { $0 is GhimCheckInPWAAnnotation }
        banDo.removeAnnotations(ghimPWACu)

        let tapTuyenNhanSu = danhSachTuyenIdCuaNhanSuDangLoc()

        // Bản đồ khu vực CHỈ hiển thị các tuyến đường phát tờ rơi (không hiển thị ghim đối thủ, chợ, trường học, ĐMX/TGDĐ, khác)
        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        if !cacTuyen.isEmpty {
            let locHieuLuc = dangChinhSuaTuyen ? tuyenDangChinhId : tuyenDangLocTrenBanDo
            for tuyen in cacTuyen {
                if let locID = locHieuLuc, locID != tuyen.id { continue }
                if locHieuLuc == nil, let tapNS = tapTuyenNhanSu, !tapNS.contains(tuyen.id) { continue }

                let dangChinhNay = dangChinhSuaTuyen && (tuyenDangChinhId == tuyen.id)
                let coords = tuyen.toaDoVeBanDo.compactMap { pair -> CLLocationCoordinate2D? in
                    guard pair.count >= 2 else { return nil }
                    return CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
                }
                if coords.count >= 2 {
                    let vien = TuyenPhatToRoiPolyline(coordinates: coords, count: coords.count)
                    vien.laVienNen = true
                    vien.mauTuyen = tuyen.mauTuyen
                    vien.dangChinhSua = dangChinhNay
                    let loi = TuyenPhatToRoiPolyline(coordinates: coords, count: coords.count)
                    loi.laVienNen = false
                    loi.mauTuyen = tuyen.mauTuyen
                    loi.dangChinhSua = dangChinhNay
                    banDo.addOverlay(vien, level: .aboveLabels)
                    banDo.addOverlay(loi, level: .aboveLabels)

                    // Đặt nhãn T1 / T2 / T3... ở điểm giữa tuyến khi không ở chế độ kéo thả chỉnh điểm
                    if !dangChinhNay {
                        let midIdx = max(1, coords.count / 2)
                        let kmStr = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)
                        let xmStr = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianXeMayPhut)
                        let dbStr = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianDiBoPhut)
                        let nhanAnn = GhimNhanTuyenAnnotation(
                            tuyenId: tuyen.id,
                            soThuTu: tuyen.soThuTu,
                            tenTuyen: tuyen.ten,
                            moTa: "\(kmStr) • 🛵 \(xmStr) • 🚶 \(dbStr)",
                            mauTuyen: tuyen.mauTuyen,
                            coordinate: coords[midIdx]
                        )
                        banDo.addAnnotation(nhanAnn)
                    }
                }

                // Hiển thị các điểm dừng đánh số 1, 2, 3... của tuyến khi đang chọn riêng 1 tuyến hoặc đang chỉnh tuyến
                if dangChinhNay || locHieuLuc == tuyen.id {
                    let dsGhimDiem: [GhimDiemTuyenAnnotation] = tuyen.cacDiemMucTieu.enumerated().map { idx, d in
                        GhimDiemTuyenAnnotation(
                            tuyenId: tuyen.id,
                            diemId: d.id,
                            soThuTu: idx + 1,
                            tenDiem: d.ten,
                            diaChi: d.diaChi,
                            mauTuyen: tuyen.mauTuyen,
                            dangChinhSua: dangChinhNay,
                            coordinate: CLLocationCoordinate2D(latitude: d.viDo, longitude: d.kinhDo)
                        )
                    }
                    if !dsGhimDiem.isEmpty {
                        banDo.addAnnotations(dsGhimDiem)
                    }
                }
            }
        } else if let tuyen = ketQuaTuyen, tuyen.toaDoDuongDi.count >= 2 {
            let vien = TuyenPhatToRoiPolyline(coordinates: tuyen.toaDoDuongDi, count: tuyen.toaDoDuongDi.count)
            vien.laVienNen = true
            let loi = TuyenPhatToRoiPolyline(coordinates: tuyen.toaDoDuongDi, count: tuyen.toaDoDuongDi.count)
            loi.laVienNen = false
            banDo.addOverlay(vien, level: .aboveLabels)
            banDo.addOverlay(loi, level: .aboveLabels)
        }

        // Tạm ẩn các ghim check-in khi đang chỉnh tuyến để không che cản thao tác chạm/kéo ghim
        if !dangChinhSuaTuyen {
            let sttTuyenLoc: Int? = {
                if let locID = tuyenDangLocTrenBanDo {
                    return keHoachMaTran?.cacTuyen.first(where: { $0.id == locID })?.soThuTu
                }
                return nil
            }()
            let tenNSLocKey = tenNhanSuDangLoc.map { KhoCheckInPWADongBo.tenChuanHoaKhongCa($0) }
            let nguongGPS = cauHinhPhanTuyen.nguongKiemSoatMet
            var dsGhimPWA: [GhimCheckInPWAAnnotation] = []
            var dsDuongCanhBao: [DuongCanhBaoSaiTuyenPolyline] = []

            for bc in dsCheckInPWA {
                if let tenKey = tenNSLocKey, !tenKey.isEmpty {
                    let k = bc.tenChuanHoa
                    if !(k == tenKey || k.contains(tenKey) || tenKey.contains(k)) { continue }
                }
                let kq = BoKiemTraViTriPhatToRoi.phanTich(
                    banGhi: bc,
                    trong: keHoachMaTran,
                    nguongMet: nguongGPS
                )
                if let locID = tuyenDangLocTrenBanDo {
                    let khopTuyenPhan = (kq.tuyenDuocPhan?.id == locID)
                    let khopTuyenThucTe = (kq.tuyenThucTeGanNhat?.id == locID)
                    let khopNhanPWA = (sttTuyenLoc != nil && bc.soThuTuTuyen == sttTuyenLoc)
                    if !khopTuyenPhan && !khopTuyenThucTe && !khopNhanPWA {
                        continue
                    }
                }
                if let ann = GhimCheckInPWAAnnotation(banGhi: bc, ketQuaKiemTra: kq) {
                    dsGhimPWA.append(ann)
                    if kq.laSaiViTri, let diemDung = kq.diemGanNhatTrenTuyenPhan {
                        let toaDoNoi = [ann.coordinate, diemDung]
                        let polyCanhBao = DuongCanhBaoSaiTuyenPolyline(coordinates: toaDoNoi, count: 2)
                        polyCanhBao.laSaiSangTuyenKhac = kq.laSaiSangTuyenKhac
                        dsDuongCanhBao.append(polyCanhBao)
                    }
                }
            }
            if !dsDuongCanhBao.isEmpty {
                banDo.addOverlays(dsDuongCanhBao, level: .aboveLabels)
            }
            if !dsGhimPWA.isEmpty {
                banDo.addAnnotations(dsGhimPWA)
            }

            if let kh = keHoachMaTran {
                let idsO = Set(kh.cacO.map { $0.id })
                let dsBC = KhoBangChungPhatToRoi.dungChung.layTatCa().filter { bc in
                    guard idsO.contains(bc.oMaTranId) else { return false }
                    if let locID = tuyenDangLocTrenBanDo, locID != bc.tuyenId { return false }
                    return true
                }
                if !dsBC.isEmpty {
                    banDo.addAnnotations(dsBC.map { GhimBangChungAnnotation(bangChung: $0) })
                }
            }
        }
    }

    // MARK: - Hành Động Người Dùng (Lưu / Chọn Nhiều Siêu Thị & Quét)

    @objc func anBanPhim() {
        view.endEditing(true)
    }

    @objc func bamLuuViTriSieuThi() {
        view.endEditing(true)
        let goiYTen: String
        let tuTim = (oTimDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !tuTim.isEmpty {
            goiYTen = tuTim
        } else if !tenTamQuet.isEmpty && !tenTamQuet.hasPrefix("Tâm quét") {
            goiYTen = tenTamQuet
        } else {
            goiYTen = "Siêu thị ĐMX #\(dsSieuThiDaLuu.count + 1)"
        }

        let ac = UIAlertController(
            title: "Lưu vị trí siêu thị / điểm quét",
            message: "Đặt tên cho vị trí đang ghim trên bản đồ (bạn có thể lưu và chọn nhiều điểm để quét cùng lúc).",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = "VD: ĐMX 275 Quang Trung"
            tf.text = goiYTen
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu & Chọn", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let ten = (ac.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let tenChuan = ten.isEmpty ? goiYTen : ten
            let moi = DiaDiemSieuThiLuu(
                id: UUID().uuidString,
                ten: tenChuan,
                viDo: self.tamQuet.latitude,
                kinhDo: self.tamQuet.longitude,
                dangChon: true
            )
            self.dsSieuThiDaLuu.append(moi)
            KhoDiaDiemSieuThi.dungChung.luuDanhSach(self.dsSieuThiDaLuu)
            self.dungLaiThanhSieuThiDaLuu()
            self.capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
            let soChon = self.dsSieuThiDaLuu.filter { $0.dangChon }.count
            self.nhanTrangThaiQuet.text = "Đã lưu \"\(tenChuan)\". Đang chọn \(soChon) vị trí siêu thị để quét."
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    @objc func bamChonSieuThiDaLuu(_ sender: UIButton) {
        let idx = sender.tag
        guard idx >= 0 && idx < dsSieuThiDaLuu.count else { return }
        dsSieuThiDaLuu[idx].dangChon.toggle()
        if dsSieuThiDaLuu[idx].dangChon {
            tamQuet = dsSieuThiDaLuu[idx].toaDo
            tenTamQuet = dsSieuThiDaLuu[idx].ten
        }
        KhoDiaDiemSieuThi.dungChung.luuDanhSach(dsSieuThiDaLuu)
        dungLaiThanhSieuThiDaLuu()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)

        let soChon = dsSieuThiDaLuu.filter { $0.dangChon }.count
        if soChon > 0 {
            nhanTrangThaiQuet.text = "Đang chọn \(soChon) vị trí siêu thị. Bấm \"Quét khu vực\" để quét tất cả vùng đã chọn."
        } else {
            nhanTrangThaiQuet.text = "Đã bỏ chọn siêu thị đã lưu — sẽ quét quanh ghim hiện tại trên bản đồ."
        }
    }

    @objc func giuXoaSieuThiDaLuu(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let btn = gesture.view as? UIButton else { return }
        let idx = btn.tag
        guard idx >= 0 && idx < dsSieuThiDaLuu.count else { return }
        let item = dsSieuThiDaLuu[idx]

        let ac = UIAlertController(title: item.ten, message: "Bạn muốn xóa vị trí đã lưu này?", preferredStyle: .actionSheet)
        ac.addAction(UIAlertAction(title: "Xóa vị trí này", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            self.dsSieuThiDaLuu.remove(at: idx)
            KhoDiaDiemSieuThi.dungChung.luuDanhSach(self.dsSieuThiDaLuu)
            self.dungLaiThanhSieuThiDaLuu()
            self.capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = ac.popoverPresentationController {
            pop.sourceView = btn
            pop.sourceRect = btn.bounds
        }
        present(ac, animated: true)
    }

    @objc func banKinhThayDoi() {
        let so = Double((oNhapBanKinh.text ?? "").filter { $0.isNumber }) ?? 0
        if so >= 100 && so <= 20000 {
            banKinhMet = so
            capNhatNutBanKinhNhanh()
            capNhatMenuCauHinhPhanTuyen()
            capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        }
    }

    @objc func bamChonBanKinhNhanh(_ sender: UIButton) {
        view.endEditing(true)
        banKinhMet = Double(sender.tag)
        oNhapBanKinh.text = "\(sender.tag)"
        capNhatNutBanKinhNhanh()
        luuTrangThaiTamVaBanKinh()
        capNhatMenuCauHinhPhanTuyen()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
    }

    func capNhatNutBanKinhNhanh() {
        for btn in cacNutBanKinhNhanh {
            let dangChon = (Double(btn.tag) == banKinhMet)
            btn.backgroundColor = dangChon ? BangMauBCTD.vangSang : BangMauBCTD.nenThePhu
            btn.setTitleColor(dangChon ? BangMauBCTD.chuChinh : BangMauBCTD.chuPhu, for: .normal)
            btn.layer.borderColor = (dangChon ? BangMauBCTD.vangChuDao : BangMauBCTD.vienThe).cgColor
        }
    }

    @objc func bamChonBanKinhPhatNhanh(_ sender: UIButton) {
        view.endEditing(true)
        apDungBanKinhPhatToRoi(Double(sender.tag))
    }

    func capNhatNutBanKinhPhatNhanh() {
        let giaTriLuu = cauHinhPhanTuyen.banKinhPhatToRoiMet
        for btn in cacNutBanKinhPhatNhanh {
            let tagMet = Double(btn.tag)
            let dangChon = (tagMet == 0 && giaTriLuu <= 0) || (tagMet > 0 && abs(giaTriLuu - tagMet) < 1)
            btn.backgroundColor = dangChon ? BangMauBCTD.xanhDatVach : BangMauBCTD.nenThe
            btn.setTitleColor(dangChon ? .white : BangMauBCTD.xanhDatChu, for: .normal)
            btn.layer.borderColor = (dangChon ? BangMauBCTD.xanhDatVach : BangMauBCTD.xanhDatVach.withAlphaComponent(0.4)).cgColor
        }
    }

    @objc func bamChonSoTuyenQuetNhanh(_ sender: UIButton) {
        view.endEditing(true)
        apDungSoTuyenChiaTuDong(sender.tag)
    }

    func capNhatNutSoTuyenQuetNhanh() {
        let giaTri = cauHinhPhanTuyen.soTuyenMongMuon
        for btn in cacNutSoTuyenQuetNhanh {
            let dangChon = (btn.tag == giaTri)
            btn.backgroundColor = dangChon ? BangMauBCTD.xanhChuDao : BangMauBCTD.nenThe
            btn.setTitleColor(dangChon ? .white : BangMauBCTD.xanhChuDaoDam, for: .normal)
            btn.layer.borderColor = (dangChon ? BangMauBCTD.vangChuDao : BangMauBCTD.vienXanhNhat).cgColor
        }
    }

    func apDungSoTuyenChiaTuDong(_ st: Int) {
        let apDung = {
            self.cauHinhPhanTuyen.soTuyenMongMuon = st
            KhoMaTranPhatToRoi.dungChung.luuCauHinhPhanTuyen(self.cauHinhPhanTuyen)
            self.capNhatMenuCauHinhPhanTuyen()
            if !self.tatCaDiaDiem.isEmpty || !(self.keHoachMaTran?.cacTuyen.isEmpty ?? true) {
                self.datCoDaChinhTuyenThuCong(false)
                self.taoMaTranXoayVong(buocTaoLaiTuyenTuDong: true)
            }
        }
        if daChinhSuaTuyenThuCong, let cu = keHoachMaTran, !cu.cacTuyen.isEmpty {
            hienHopXacNhanDMX(
                tieuDe: "🛣️ Chia lại số tuyến tự động?",
                noiDung: "Bạn đã chỉnh sửa tuyến thủ công. Đổi chế độ chia số tuyến sẽ tạo lại các tuyến mới theo số tuyến vừa chọn.",
                nutXacNhan: "Chia lại tuyến",
                nguyHiem: true,
                nutHuy: "Giữ tuyến cũ"
            ) {
                apDung()
            }
        } else {
            apDung()
        }
    }

    @objc func doiKieuBanDo() {
        kieuNenBanDo = KieuNenBanDo(rawValue: chonKieuBanDo.selectedSegmentIndex) ?? .googleDuongPho
        apDungLopNenBanDo()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        veLaiGhimVaTuyenTrenBanDo()
    }

    @objc func bamBatTatTuyen() {
        bamChinhSuaTuyenTrenBanDo()
    }

    @objc func bamCheDoTrangThaiPhat() {
        if dangChinhSuaTuyen {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
        }
        cheDoTrangThaiPhat.toggle()
        if cheDoTrangThaiPhat {
            hienTuyenToRoi = true
        }
        capNhatNutCheDoTrangThaiPhat()
        capNhatNutChinhTuyenBanDo()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        veLaiGhimVaTuyenTrenBanDo()
        if cheDoTrangThaiPhat {
            dongBoToanBoTuDMX275(imLang: true)
            zoomToanCanhTrangThaiPhat()
        }
    }

    func capNhatNutCheDoTrangThaiPhat() {
        let soCheckIn = dsCheckInPWA.count
        let soSai = BoKiemTraViTriPhatToRoi.locCacCheckInSaiDiem(
            trong: dsCheckInPWA,
            keHoach: keHoachMaTran,
            nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
        ).count
        let mauDoCanhBao = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 0.96)
        if cheDoTrangThaiPhat {
            if soSai > 0 {
                nutCheDoTrangThaiPhat.setTitle("🚨 Check-in (\(soCheckIn) • \(soSai) sai) • Tắt", for: .normal)
                nutCheDoTrangThaiPhat.backgroundColor = mauDoCanhBao
            } else {
                nutCheDoTrangThaiPhat.setTitle("✅ Đang xem Check-in (\(soCheckIn)) • Tắt", for: .normal)
                nutCheDoTrangThaiPhat.backgroundColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.96)
            }
            nutCheDoTrangThaiPhat.setTitleColor(.white, for: .normal)
            nutCheDoTrangThaiPhat.layer.borderColor = UIColor.white.cgColor
        } else {
            if soSai > 0 {
                nutCheDoTrangThaiPhat.setTitle("🚨 Trạng thái phát (\(soCheckIn) • \(soSai) sai)", for: .normal)
                nutCheDoTrangThaiPhat.setTitleColor(.white, for: .normal)
                nutCheDoTrangThaiPhat.backgroundColor = mauDoCanhBao
                nutCheDoTrangThaiPhat.layer.borderColor = UIColor.white.cgColor
            } else {
                let nhanSo = soCheckIn > 0 ? " (\(soCheckIn))" : ""
                nutCheDoTrangThaiPhat.setTitle("📍 Trạng thái phát\(nhanSo)", for: .normal)
                nutCheDoTrangThaiPhat.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
                nutCheDoTrangThaiPhat.backgroundColor = UIColor.white.withAlphaComponent(0.96)
                nutCheDoTrangThaiPhat.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
            }
        }
    }

    func zoomToanCanhTrangThaiPhat() {
        var tatCaToaDo: [CLLocationCoordinate2D] = []
        for bc in dsCheckInPWA {
            if let c = bc.toaDoHopLe { tatCaToaDo.append(c) }
        }
        for tuyen in (keHoachMaTran?.cacTuyen ?? []) {
            if let locID = tuyenDangLocTrenBanDo, locID != tuyen.id { continue }
            for p in tuyen.toaDoVeBanDo where p.count >= 2 {
                tatCaToaDo.append(CLLocationCoordinate2D(latitude: p[0], longitude: p[1]))
            }
        }
        guard tatCaToaDo.count >= 2 else {
            if let mot = tatCaToaDo.first {
                banDo.setRegion(MKCoordinateRegion(center: mot, latitudinalMeters: 900, longitudinalMeters: 900), animated: true)
            }
            return
        }
        var minLat = Double.greatestFiniteMagnitude
        var maxLat = -Double.greatestFiniteMagnitude
        var minLon = Double.greatestFiniteMagnitude
        var maxLon = -Double.greatestFiniteMagnitude
        for c in tatCaToaDo {
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2.0, longitude: (minLon + maxLon) / 2.0)
        let span = MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.45, 0.008), longitudeDelta: max((maxLon - minLon) * 1.45, 0.008))
        banDo.setRegion(MKCoordinateRegion(center: center, span: span), animated: true)
    }

    func zoomDenGhimCheckInPWA(_ bc: BanGhiCheckInPWA) {
        cheDoTrangThaiPhat = true
        hienTuyenToRoi = true
        capNhatNutCheDoTrangThaiPhat()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        veLaiGhimVaTuyenTrenBanDo()
        if let c = bc.toaDoHopLe {
            let kq = BoKiemTraViTriPhatToRoi.phanTich(
                banGhi: bc,
                trong: keHoachMaTran,
                nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
            )
            if kq.laSaiViTri, let diemDung = kq.diemGanNhatTrenTuyenPhan,
               let kc = kq.kcDenTuyenPhanMet, kc <= 15000.0 {
                let midLat = (c.latitude + diemDung.latitude) / 2.0
                let midLon = (c.longitude + diemDung.longitude) / 2.0
                let dLat = max(abs(c.latitude - diemDung.latitude) * 1.7, 0.006)
                let dLon = max(abs(c.longitude - diemDung.longitude) * 1.7, 0.006)
                banDo.setRegion(
                    MKCoordinateRegion(
                        center: CLLocationCoordinate2D(latitude: midLat, longitude: midLon),
                        span: MKCoordinateSpan(latitudeDelta: dLat, longitudeDelta: dLon)
                    ),
                    animated: true
                )
            } else {
                banDo.setRegion(MKCoordinateRegion(center: c, latitudinalMeters: 650, longitudinalMeters: 650), animated: true)
            }
        }
        chuyenSangTabBanDoVaCuonDenBanDo()
    }

    func dongBoToanBoTuDMX275(imLang: Bool) {
        guard !dangDongBoPWA else { return }
        if imLang && !DichVuDongBo.dungChung.choDungWeb {
            capNhatTrangThaiQuyenChotTuyen()
            return
        }
        dangDongBoPWA = true
        if !imLang {
            nutDongBoDMX275.isEnabled = false
            nutDongBoDMX275.setTitle("⏳ Đang tải", for: .normal)
            nutDongBoNhanhBanDo.isEnabled = false
            nutDongBoNhanhBanDo.alpha = 0.55
            vongQuayDMX275.startAnimating()
        }
        BoDongBoCheckInPWA.dungChung.dongBoToanBoTuDMX275 { [weak self] res in
            guard let self else { return }
            self.dangDongBoPWA = false
            self.nutDongBoDMX275.isEnabled = true
            self.nutDongBoDMX275.setTitle("🔄 Đồng bộ", for: .normal)
            self.nutDongBoNhanhBanDo.isEnabled = true
            self.nutDongBoNhanhBanDo.alpha = 1.0
            self.vongQuayDMX275.stopAnimating()

            switch res {
            case .success(let kq):
                self.dsCheckInPWA = kq.dsCheckIn
                if let urlW = kq.webUrl, !urlW.isEmpty {
                    self.webUrlCaNhan = urlW
                }
                self.webSsoUrlCaNhan = kq.webSsoUrl
                if let tenChot = kq.nguoiChotTuyen, !tenChot.isEmpty {
                    self.nguoiChotTuyenHienTai = tenChot
                }
                self.soBanNhapChoDuyet = kq.soBanNhapChoDuyet
                if let khWeb = kq.keHoachTrenWeb {
                    self.keHoachChinhThucTuWeb = khWeb
                }
                if let tenCapNhat = kq.nguoiCapNhatTrenWeb, !tenCapNhat.isEmpty {
                    self.nguoiCapNhatWebGanNhat = tenCapNhat
                }

                // Luôn ghi đè danh sách PG & NV theo đúng cụm Web riêng hiện tại (xóa sạch dữ liệu cũ nếu cụm mới chưa có PG/NV)
                let prevPGId = self.khoiLichPG?.id
                self.danhSachKhoiPG = kq.dsKhoiPG
                KhoMaTranPhatToRoi.dungChung.luuDanhSachKhoiPG(kq.dsKhoiPG)
                let pgChon = kq.dsKhoiPG.first(where: { $0.id == prevPGId }) ?? kq.khoiPGMacDinh
                self.khoiLichPG = pgChon
                KhoMaTranPhatToRoi.dungChung.luuKhoiPG(pgChon)

                self.danhSachKhoiNV = kq.dsKhoiNV
                KhoMaTranPhatToRoi.dungChung.luuDanhSachKhoiNV(kq.dsKhoiNV)
                let pgKey = (self.khoiLichPG?.id ?? "").replacingOccurrences(of: "cf_pg_", with: "")
                let nvChon = kq.dsKhoiNV.first(where: { !pgKey.isEmpty && $0.id == "cf_nv_\(pgKey)" }) ?? kq.khoiNVMacDinh
                self.khoiLichNV = nvChon
                KhoMaTranPhatToRoi.dungChung.luuKhoiNV(nvChon)

                // Nếu máy chưa có kế hoạch chia tuyến và web DMX275 đã có bản chính thức -> tự nạp về máy!
                if self.keHoachMaTran == nil && self.banNhapDangXemThu == nil, let khWeb = kq.keHoachTrenWeb {
                    self.keHoachMaTran = khWeb
                    KhoMaTranPhatToRoi.dungChung.luuKeHoach(khWeb)
                }

                // Tự động đánh dấu hoàn thành những buổi đã có PG/NV check-in ĐÚNG ĐIỂM trên cổng DMX275
                if self.banNhapDangXemThu == nil, var kh = self.keHoachMaTran {
                    var coDoi = false
                    for i in 0..<kh.cacO.count {
                        if !kh.cacO[i].daPhat {
                            let khop = BoKiemTraViTriPhatToRoi.locCheckInChoBuoi(
                                o: kh.cacO[i],
                                keHoach: kh,
                                trong: kq.dsCheckIn,
                                nguongMet: self.cauHinhPhanTuyen.nguongKiemSoatMet
                            )
                            if khop.contains(where: { !$0.ketQua.laSaiViTri }) {
                                kh.cacO[i].daPhat = true
                                coDoi = true
                            }
                        }
                    }
                    if coDoi {
                        self.keHoachMaTran = kh
                        KhoMaTranPhatToRoi.dungChung.luuKeHoach(kh)
                    }
                } else if !imLang && self.keHoachMaTran == nil && (self.khoiLichPG != nil || self.khoiLichNV != nil) {
                    self.bamTaoMaTranXoayVong()
                }

                // Chỉ tài khoản được cấp Web vệ tinh mới đẩy tuyến lên cụm Web riêng của mình
                if !imLang && self.keHoachMaTran != nil && DichVuDongBo.dungChung.choDungWeb && self.banNhapDangXemThu == nil {
                    self.dongBoLichLenDMX275Nen(hienKetQua: false)
                }

                self.capNhatNutCheDoTrangThaiPhat()
                self.capNhatGiaoDienMaTran()
                self.capNhatTrangThaiQuyenChotTuyen()

                if !imLang {
                    let soPG = self.khoiLichPG?.danhSachNguoi.count ?? 0
                    let soNV = self.khoiLichNV?.danhSachNguoi.count ?? 0
                    let soCI = kq.dsCheckIn.count
                    let dsSai = BoKiemTraViTriPhatToRoi.locCacCheckInSaiDiem(
                        trong: kq.dsCheckIn,
                        keHoach: self.keHoachMaTran,
                        nguongMet: self.cauHinhPhanTuyen.nguongKiemSoatMet
                    )
                    var dong: [String] = [
                        "• Cụm Web riêng: \(DichVuDongBo.dungChung.maCumWebVeTinh.uppercased())",
                        "• PG: \(soPG) người (\(self.khoiLichPG?.tenTuan ?? "Chưa có lịch"))",
                        "• Nhân viên: \(soNV) người (\(self.khoiLichNV?.tenTuan ?? "Chưa có lịch"))",
                        "• Check-in (R2): \(soCI) lượt từ cổng Web riêng"
                    ]
                    if !dsSai.isEmpty {
                        let mauTen = dsSai.prefix(3).map { "\($0.banGhi.tenSachKhongNgoac) (\($0.ketQua.nhanGhimNgan))" }.joined(separator: ", ")
                        dong.append("• 🚨 Cảnh báo: \(dsSai.count) lượt phát sai tuyến/lệch điểm (\(mauTen))")
                    }
                    if soPG == 0 || soNV == 0 {
                        dong.append("\n💡 Bấm “👥 PG/NV & Web” để thêm bộ PG, danh sách/lịch Nhân viên và tài khoản Web riêng cho siêu thị của bạn.")
                    } else {
                        dong.append("\nBấm “⚡ Phân lịch xoay vòng” nếu muốn chia lại ma trận theo lịch mới nhất.")
                    }
                    self.hienThongBao(tieuDe: "☁️ Đã đồng bộ Web riêng", noiDung: dong.joined(separator: "\n"))
                }
            case .failure(let loi):
                if !imLang {
                    self.hienThongBao(tieuDe: "Chưa đồng bộ được DMX275", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    func dongBoLichLenDMX275Nen(hienKetQua: Bool = false) {
        if banNhapDangXemThu != nil {
            if hienKetQua {
                hienThongBao(
                    tieuDe: "Đang xem thử bản nháp",
                    noiDung: "Hãy bấm “✅ Duyệt & Áp dụng” trên thanh xem thử để phát hành bản nháp này, hoặc “✖️ Thoát xem thử” để quay về tuyến của bạn."
                )
            }
            return
        }
        guard let kh = keHoachMaTran, !kh.cacTuyen.isEmpty else { return }

        // Chỉ tài khoản đã được Admin cấp quyền Web vệ tinh mới đẩy lên cụm Web riêng
        guard DichVuDongBo.dungChung.choDungWeb else {
            nhanTrangThaiDongBo.text = "🔒 Chưa bật Web vệ tinh — tuyến chỉ lưu nội bộ trên máy"
            if hienKetQua {
                hienThongBao(
                    tieuDe: "🔒 Chưa cấp quyền Web vệ tinh",
                    noiDung: "Tài khoản \"\(DichVuDongBo.dungChung.tenDangNhap)\" chưa được Admin bật quyền dùng Web vệ tinh riêng. Hãy liên hệ Admin bật quyền 🌐 Web vệ tinh trong mục Quản trị tài khoản."
                )
            }
            return
        }

        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        BoDongBoCheckInPWA.dungChung.dongBoLichPhanTuyenLenDMX275(keHoach: kh, tamToaDo: dau) { [weak self] res in
            guard let self else { return }
            switch res {
            case .success(let msg):
                self.keHoachChinhThucTuWeb = kh
                self.capNhatTrangThaiQuyenChotTuyen()
                let df = DateFormatter()
                df.locale = Locale(identifier: "vi_VN")
                df.dateFormat = "HH:mm"
                let gio = df.string(from: Date())
                self.nhanTrangThaiDongBo.text = "☁️ Đã chốt & đẩy \(kh.cacTuyen.count) tuyến lên web DMX275 (\(gio))"
                if hienKetQua {
                    self.hienThongBao(tieuDe: "🚀 Đã chốt tuyến lên DMX275", noiDung: msg + "\n\nPG/NV mở cổng DMX275 mục Check-in sẽ thấy đúng \(kh.cacTuyen.count) tuyến này.")
                }
            case .failure(let loi):
                if hienKetQua {
                    self.hienThongBao(tieuDe: "Chưa đẩy được lên DMX275", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    @objc func bamPhongToBanDo() {
        dangPhongToBanDo.toggle()
        rangBuocChieuCaoBanDo?.constant = dangPhongToBanDo ? 540 : 380
        nutPhongToBanDo.setTitle(dangPhongToBanDo ? "⤡ Thu gọn" : "⤢ Rộng", for: .normal)
        UIView.animate(withDuration: 0.22) {
            self.view.layoutIfNeeded()
        }
    }

    @objc func xuLyChamGiuBanDo(_ gesture: UILongPressGestureRecognizer) {
        guard !dangChinhSuaTuyen else { return }
        guard gesture.state == .began else { return }
        let diem = gesture.location(in: banDo)
        let toaDo = banDo.convert(diem, toCoordinateFrom: banDo)
        tamQuet = toaDo
        tenTamQuet = String(format: "Điểm chọn (%.4f, %.4f)", toaDo.latitude, toaDo.longitude)
        luuTrangThaiTamVaBanKinh()

        // Nếu đang có danh sách siêu thị đã lưu, hỏi nhanh có muốn thêm thẳng điểm vừa chạm vào danh sách hay chỉ dời ghim
        if dsSieuThiDaLuu.contains(where: { $0.dangChon }) {
            hienMenuChon(
                tieuDe: "Đã chọn vị trí trên bản đồ",
                thongDiep: "Bạn muốn thêm vị trí này vào danh sách siêu thị đang quét hay chỉ đặt làm 1 tâm duy nhất?",
                cacMuc: [
                    MucChonDMX(tieuDe: "＋ Thêm vào danh sách siêu thị") { [weak self] in
                        self?.bamLuuViTriSieuThi()
                    },
                    MucChonDMX(tieuDe: "📍 Chỉ quét 1 tâm tại điểm này") { [weak self] in
                        guard let self = self else { return }
                        for i in 0..<self.dsSieuThiDaLuu.count { self.dsSieuThiDaLuu[i].dangChon = false }
                        KhoDiaDiemSieuThi.dungChung.luuDanhSach(self.dsSieuThiDaLuu)
                        self.dungLaiThanhSieuThiDaLuu()
                        self.capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
                        self.nhanTrangThaiQuet.text = "Đã dời tâm quét tới vị trí mới. Bấm \"Quét khu vực\" để quét."
                    },
                    MucChonDMX(tieuDe: "Huỷ", kieu: .huy)
                ]
            )
        } else {
            capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
            nhanTrangThaiQuet.text = "Đã đặt ghim tại vị trí mới. Bấm \"＋ Lưu siêu thị\" để lưu hoặc bấm \"Quét khu vực\"."
        }
    }

    @objc func bamLayViTriHienTai() {
        view.endEditing(true)
        let status = quanLyViTri.authorizationStatus
        switch status {
        case .notDetermined:
            quanLyViTri.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            nhanTrangThaiQuet.text = "Đang lấy vị trí GPS hiện tại..."
            quanLyViTri.requestLocation()
        case .denied, .restricted:
            hienThongBao(
                tieuDe: "Chưa bật quyền Vị trí",
                noiDung: "Vui lòng vào Cài đặt iPhone > V2 ĐMX > Vị trí để cho phép định vị GPS, hoặc nhập địa chỉ / chạm giữ trực tiếp trên bản đồ."
            )
        @unknown default:
            break
        }
    }

    @objc func anDanhSachKetQuaTimDiaChi() {
        dsGoiYTimKiem = []
        dsKetQuaTimDiaChi = []
        nganKetQuaTimDiaChi.arrangedSubviews.forEach {
            nganKetQuaTimDiaChi.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        khungKetQuaTimDiaChi.isHidden = true
    }

    @objc func tuKhoaTimDiaChiThayDoi() {
        let tuKhoa = (oTimDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard tuKhoa.count >= 2 else {
            anDanhSachKetQuaTimDiaChi()
            return
        }
        if let toaDoTrucTiep = BoPhanTichLinkGoogleMaps.trichToaDoTrucTiep(tu: tuKhoa) {
            hienDanhSachToaDoTrucTiep(toaDoTrucTiep, nguonText: tuKhoa)
            return
        }
        boGoiYDiaChi.region = MKCoordinateRegion(center: tamQuet, latitudinalMeters: 150000, longitudinalMeters: 150000)
        boGoiYDiaChi.queryFragment = tuKhoa
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let tuKhoa = (oTimDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard tuKhoa.count >= 2 else {
            anDanhSachKetQuaTimDiaChi()
            return
        }
        let goiY = Array(completer.results.prefix(7))
        guard !goiY.isEmpty else {
            if dsKetQuaTimDiaChi.isEmpty {
                khungKetQuaTimDiaChi.isHidden = true
            }
            return
        }
        dsKetQuaTimDiaChi = []
        dsGoiYTimKiem = goiY
        dungDanhSachGoiYTimDiaChi()
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        // Không làm phiền người dùng khi đang gõ; người dùng vẫn có thể bấm nút "Tìm"
    }

    func hienDanhSachToaDoTrucTiep(_ toaDo: CLLocationCoordinate2D, nguonText: String) {
        dsGoiYTimKiem = []
        dsKetQuaTimDiaChi = []
        nganKetQuaTimDiaChi.arrangedSubviews.forEach {
            nganKetQuaTimDiaChi.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        nhanTieuDeKetQuaTim.text = "📍 Tọa độ trích xuất — chạm để bắt đầu quét:"
        let ten = String(format: "Vị trí (%.5f, %.5f)", toaDo.latitude, toaDo.longitude)
        let dong = taoDongKetQuaTimDiaChi(tieuDe: ten, diaChi: nguonText) { [weak self] in
            self?.apDungDiaDiemDaChonVaQuet(ten: ten, toaDo: toaDo)
        }
        nganKetQuaTimDiaChi.addArrangedSubview(dong)
        khungKetQuaTimDiaChi.isHidden = false
    }

    func dungDanhSachGoiYTimDiaChi() {
        nganKetQuaTimDiaChi.arrangedSubviews.forEach {
            nganKetQuaTimDiaChi.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        nhanTieuDeKetQuaTim.text = "📍 Gợi ý địa điểm (\(dsGoiYTimKiem.count)) — chạm chọn để quét:"
        for item in dsGoiYTimKiem {
            let dong = taoDongKetQuaTimDiaChi(tieuDe: item.title, diaChi: item.subtitle) { [weak self] in
                self?.chonDiaDiemTuGoiY(item)
            }
            nganKetQuaTimDiaChi.addArrangedSubview(dong)
        }
        khungKetQuaTimDiaChi.isHidden = dsGoiYTimKiem.isEmpty
    }

    func dungDanhSachKetQuaMapItems(tuKhoa: String) {
        nganKetQuaTimDiaChi.arrangedSubviews.forEach {
            nganKetQuaTimDiaChi.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        nhanTieuDeKetQuaTim.text = "📍 Kết quả cho “\(tuKhoa)” (\(dsKetQuaTimDiaChi.count)) — chạm chọn để quét:"
        for item in dsKetQuaTimDiaChi {
            let ten = item.name?.trimmingCharacters(in: .whitespacesAndNewlines)
            let tieuDe = (ten?.isEmpty == false) ? ten! : (item.placemark.title ?? tuKhoa)
            let diaChi = diaChiDayDu(tu: item.placemark)
            let dong = taoDongKetQuaTimDiaChi(tieuDe: tieuDe, diaChi: diaChi) { [weak self] in
                self?.apDungDiaDiemDaChonVaQuet(ten: tieuDe, toaDo: item.placemark.coordinate)
            }
            nganKetQuaTimDiaChi.addArrangedSubview(dong)
        }
        khungKetQuaTimDiaChi.isHidden = dsKetQuaTimDiaChi.isEmpty
    }

    func diaChiDayDu(tu pm: MKPlacemark) -> String {
        if let title = pm.title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title
        }
        let phan = [pm.subThoroughfare, pm.thoroughfare, pm.subLocality, pm.locality, pm.administrativeArea]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return phan.joined(separator: ", ")
    }

    func taoDongKetQuaTimDiaChi(tieuDe: String, diaChi: String, khiChon: @escaping () -> Void) -> UIControl {
        let dong = UIControl()
        dong.backgroundColor = BangMauBCTD.nenThe
        dong.layer.cornerRadius = 8
        dong.layer.borderWidth = 1
        dong.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let lbTen = UILabel()
        lbTen.text = "📍 \(tieuDe)"
        lbTen.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbTen.textColor = BangMauBCTD.chuChinh
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        lbTen.isUserInteractionEnabled = false

        let cotText = UIStackView(arrangedSubviews: [lbTen])
        cotText.axis = .vertical
        cotText.spacing = 2
        cotText.isUserInteractionEnabled = false

        let dcSach = diaChi.trimmingCharacters(in: .whitespacesAndNewlines)
        if !dcSach.isEmpty && dcSach != tieuDe {
            let lbDC = UILabel()
            lbDC.text = dcSach
            lbDC.font = .systemFont(ofSize: 11, weight: .medium)
            lbDC.textColor = BangMauBCTD.chuPhu
            lbDC.numberOfLines = 2
            lbDC.lineBreakMode = .byTruncatingTail
            lbDC.isUserInteractionEnabled = false
            cotText.addArrangedSubview(lbDC)
        }

        let nhanChon = UILabel()
        nhanChon.text = "Chọn ›"
        nhanChon.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nhanChon.textColor = BangMauBCTD.xanhChuDaoDam
        nhanChon.setContentHuggingPriority(.required, for: .horizontal)
        nhanChon.setContentCompressionResistancePriority(.required, for: .horizontal)
        nhanChon.isUserInteractionEnabled = false

        let hang = UIStackView(arrangedSubviews: [cotText, nhanChon])
        hang.axis = .horizontal
        hang.spacing = 8
        hang.alignment = .center
        hang.isUserInteractionEnabled = false
        hang.translatesAutoresizingMaskIntoConstraints = false
        dong.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 7),
            hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 9),
            hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -9),
            hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -7)
        ])

        dong.addAction(UIAction { _ in khiChon() }, for: .touchUpInside)
        return dong
    }

    func chonDiaDiemTuGoiY(_ goiY: MKLocalSearchCompletion) {
        view.endEditing(true)
        nhanTrangThaiQuet.text = "Đang lấy tọa độ “\(goiY.title)”..."
        let req = MKLocalSearch.Request(completion: goiY)
        MKLocalSearch(request: req).start { [weak self] resp, err in
            DispatchQueue.main.async {
                guard let self else { return }
                if let item = resp?.mapItems.first {
                    let ten = item.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                    let tenChuan = (ten?.isEmpty == false) ? ten! : goiY.title
                    self.apDungDiaDiemDaChonVaQuet(ten: tenChuan, toaDo: item.placemark.coordinate)
                } else {
                    self.nhanTrangThaiQuet.text = "Không lấy được tọa độ cho “\(goiY.title)” (\(err?.localizedDescription ?? "thử chọn kết quả khác"))."
                }
            }
        }
    }

    func apDungDiaDiemDaChonVaQuet(ten: String, toaDo: CLLocationCoordinate2D) {
        view.endEditing(true)
        anDanhSachKetQuaTimDiaChi()

        // Bỏ chọn các siêu thị đã lưu trước đó để chắc chắn quét đúng địa điểm vừa chọn
        var coBoChon = false
        for i in 0..<dsSieuThiDaLuu.count {
            if dsSieuThiDaLuu[i].dangChon {
                dsSieuThiDaLuu[i].dangChon = false
                coBoChon = true
            }
        }
        if coBoChon {
            KhoDiaDiemSieuThi.dungChung.luuDanhSach(dsSieuThiDaLuu)
            dungLaiThanhSieuThiDaLuu()
        }

        tamQuet = toaDo
        tenTamQuet = ten
        oTimDiaChi.text = ten
        luuTrangThaiTamVaBanKinh()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
        capNhatThanhTomTatBanDo()
        nhanTrangThaiQuet.text = "Đã chọn “\(ten)” — đang bắt đầu quét khu vực..."
        bamQuetKhuVuc()
    }

    @objc func bamTimDiaChi() {
        view.endEditing(true)
        let tuKhoa = (oTimDiaChi.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tuKhoa.isEmpty else {
            anDanhSachKetQuaTimDiaChi()
            return
        }

        if let toaDoTrucTiep = BoPhanTichLinkGoogleMaps.trichToaDoTrucTiep(tu: tuKhoa) {
            hienDanhSachToaDoTrucTiep(toaDoTrucTiep, nguonText: tuKhoa)
            nhanTrangThaiQuet.text = "Đã nhận diện tọa độ. Chạm vào dòng kết quả bên trên để bắt đầu quét."
            return
        }

        nhanTrangThaiQuet.text = "Đang tìm danh sách địa điểm cho “\(tuKhoa)”..."
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = tuKhoa
        req.region = MKCoordinateRegion(center: tamQuet, latitudinalMeters: 150000, longitudinalMeters: 150000)
        MKLocalSearch(request: req).start { [weak self] resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let items = Array((resp?.mapItems ?? []).prefix(8))
                if !items.isEmpty {
                    self.dsGoiYTimKiem = []
                    self.dsKetQuaTimDiaChi = items
                    self.dungDanhSachKetQuaMapItems(tuKhoa: tuKhoa)
                    self.nhanTrangThaiQuet.text = "Tìm thấy \(items.count) địa điểm cho “\(tuKhoa)”. Hãy chạm chọn 1 địa điểm để bắt đầu quét!"
                } else {
                    self.anDanhSachKetQuaTimDiaChi()
                    self.nhanTrangThaiQuet.text = "Không tìm thấy “\(tuKhoa)”. Thử nhập tên đường kèm quận/tỉnh rõ hơn (\(err?.localizedDescription ?? "không có kết quả"))."
                }
            }
        }
    }

    @objc func bamQuetKhuVuc() {
        view.endEditing(true)
        guard !dangQuet else { return }

        if dangChinhSuaTuyen {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
        }

        if daChinhSuaTuyenThuCong, let kh = keHoachMaTran, !kh.cacTuyen.isEmpty {
            let ac = UIAlertController(
                title: "Tạo lại tuyến phát tờ rơi gợi ý?",
                message: "Bạn đang có \(kh.cacTuyen.count) tuyến đã chỉnh sửa thủ công. Quét tạo tuyến gợi ý mới sẽ thay thế các tuyến hiện tại.",
                preferredStyle: .alert
            )
            ac.addAction(UIAlertAction(title: "Giữ tuyến hiện tại", style: .cancel))
            ac.addAction(UIAlertAction(title: "Tạo tuyến gợi ý mới", style: .destructive) { [weak self] _ in
                guard let self else { return }
                self.datCoDaChinhTuyenThuCong(false)
                self.thucHienQuetTaoTuyenGoiY()
            })
            present(ac, animated: true)
            return
        }

        thucHienQuetTaoTuyenGoiY()
    }

    func thucHienQuetTaoTuyenGoiY() {
        let soNhap = Double((oNhapBanKinh.text ?? "").filter { $0.isNumber }) ?? banKinhMet
        guard soNhap >= 100 && soNhap <= 20000 else {
            hienThongBao(tieuDe: "Bán kính chưa hợp lệ", noiDung: "Vui lòng nhập bán kính từ 100 mét đến 20.000 mét (20 km).")
            return
        }

        banKinhMet = soNhap
        oNhapBanKinh.text = "\(Int(banKinhMet))"
        capNhatNutBanKinhNhanh()
        luuTrangThaiTamVaBanKinh()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)

        let cacTamInfo = danhSachTamDangChonDeQuet()
        let cacTamToaDo = cacTamInfo.map { $0.toaDo }
        let diemXuatPhat = cacTamToaDo.first ?? tamQuet

        dangQuet = true
        nutQuetKhuVuc.isEnabled = false
        nutQuetKhuVuc.alpha = 0.65
        vongQuayQuet.startAnimating()
        nhanTrangThaiQuet.text = "Đang tìm điểm dừng & tạo tuyến phát tờ rơi gợi ý trong bán kính \(Int(banKinhMet)) m..."

        DichVuQuetKhuVuc.dungChung.quetNhieuTam(
            cacTam: cacTamToaDo,
            banKinhMet: banKinhMet,
            capNhatTrangThai: { [weak self] _ in
                self?.nhanTrangThaiQuet.text = "Đang tính toán lộ trình phát tờ rơi quanh siêu thị..."
            },
            hoanThanh: { [weak self] dsKetQua, nguon in
                guard let self = self else { return }
                self.tatCaDiaDiem = dsKetQua
                self.nguonQuetGanNhat = nguon
                let df = DateFormatter()
                df.locale = Locale(identifier: "vi_VN")
                df.dateFormat = "HH:mm dd/MM/yyyy"
                self.thoiGianQuetGanNhat = df.string(from: Date())
                self.capNhatThongKeKPI()

                if dsKetQua.isEmpty {
                    self.ketQuaTuyen = nil
                    self.ketThucQuet(thongBao: "Chưa tự động tạo được tuyến gợi ý trong \(Int(self.banKinhMet)) m. Bạn có thể bấm \"✏️ Chỉnh tuyến\" để tự chấm tuyến trên bản đồ!")
                    return
                }

                let bkPhat = self.cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: self.banKinhMet)
                let tenXuatPhat = self.tenXuatPhatHienTai()
                self.nhanTrangThaiQuet.text = "Đang tối ưu & bám sát đường đi thực tế cho tuyến phát tờ rơi (bán kính \(Int(bkPhat))m)..."
                BoToiUuTuyenPhatToRoi.dungChung.tinhTuyenHieuQuaNhat(
                    tam: diemXuatPhat,
                    tenDiemXuatPhat: tenXuatPhat,
                    danhSach: dsKetQua,
                    banKinhMet: bkPhat
                ) { [weak self] tuyen in
                    guard let self = self else { return }
                    self.ketQuaTuyen = tuyen
                    let nhanTam = cacTamInfo.count > 1 ? "\(cacTamInfo.count) siêu thị, bán kính \(Int(self.banKinhMet))m" : "bán kính \(Int(self.banKinhMet))m"
                    self.ketThucQuet(
                        thongBao: "✅ Đã tạo tuyến phát tờ rơi gợi ý lúc \(self.thoiGianQuetGanNhat) (\(nhanTam)). Bấm \"✏️ Chỉnh tuyến\" để tùy chỉnh thêm/dời/xóa điểm."
                    )
                }
            }
        )
    }

    func luuKetQuaQuetVaoBoNho(thongBao: String) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let banLuu = KetQuaQuetKhuVucLuu(
            tatCaDiaDiem: tatCaDiaDiem,
            banKinhQuetMet: banKinhMet,
            tenTamQuet: tenXuatPhatHienTai(),
            tamLat: dau.latitude,
            tamLon: dau.longitude,
            nguonQuet: nguonQuetGanNhat,
            thoiGianQuet: thoiGianQuetGanNhat,
            thongBaoTrangThai: thongBao,
            ketQuaTuyen: ketQuaTuyen?.sangBanLuu()
        )
        thongBaoQuetLuu = thongBao
        KhoKetQuaQuetKhuVuc.dungChung.luuKetQua(banLuu)
    }

    func ketThucQuet(thongBao: String) {
        dangQuet = false
        nutQuetKhuVuc.isEnabled = true
        nutQuetKhuVuc.alpha = 1.0
        vongQuayQuet.stopAnimating()
        nhanTrangThaiQuet.text = thongBao
        luuKetQuaQuetVaoBoNho(thongBao: thongBao)
        veLaiGhimVaTuyenTrenBanDo()
        capNhatKhungTuyenPhatToRoi()
        if !tatCaDiaDiem.isEmpty {
            taoMaTranXoayVong(buocTaoLaiTuyenTuDong: true)
        }
        capNhatThanhTomTatBanDo()
    }

    func capNhatThongKeKPI() {
        let soDT = tatCaDiaDiem.filter { $0.loai == .doiThu }.count
        let soMWG = tatCaDiaDiem.filter { $0.loai == .heThongMWG }.count
        let soTH = tatCaDiaDiem.filter { $0.loai == .truongHoc }.count
        let soCho = tatCaDiaDiem.filter { $0.loai == .cho }.count
        let soKhac = tatCaDiaDiem.filter { $0.loai == .khac }.count

        nhanSoTatCa.text = "\(tatCaDiaDiem.count)"
        nhanSoDoiThu.text = "\(soDT)"
        nhanSoMWG.text = "\(soMWG)"
        nhanSoTruongHoc.text = "\(soTH)"
        nhanSoCho.text = "\(soCho)"
        nhanSoKhac.text = "\(soKhac)"
    }

    func capNhatKhungTuyenPhatToRoi() {
        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        let coTuyenDon = (ketQuaTuyen != nil && !(ketQuaTuyen?.cacDiemDung.isEmpty ?? true))

        guard !cacTuyen.isEmpty || coTuyenDon else {
            khungTuyenToRoi.isHidden = true
            capNhatThanhTomTatBanDo()
            return
        }

        khungTuyenToRoi.isHidden = false
        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
        nhanKhungGioVang.text = "  ⏰ Giờ vàng phát tờ rơi: Sáng 06:30–09:00 • Chiều 16:00–18:00"

        if !cacTuyen.isEmpty {
            if let locID = tuyenDangLocTrenBanDo,
               let tuyenChon = cacTuyen.first(where: { $0.id == locID }) {
                let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyenChon.tongQuangDuongMet)
                let xm = BoDanDuongTuyenThucTe.dinhDangPhut(tuyenChon.thoiGianXeMayPhut)
                let db = BoDanDuongTuyenThucTe.dinhDangPhut(tuyenChon.thoiGianDiBoPhut)
                let dsQua = tuyenChon.cacDiemMucTieu.isEmpty
                    ? "Chưa có điểm dừng — bấm “✏️ Chỉnh tuyến” rồi chạm bản đồ để thêm"
                    : tuyenChon.cacDiemMucTieu.prefix(4).map { $0.ten }.joined(separator: " → ") + (tuyenChon.cacDiemMucTieu.count > 4 ? " (+\(tuyenChon.cacDiemMucTieu.count - 4))" : "")

                nhanTieuDeKhungTuyen.text = "🛣️ \(tuyenChon.ten.uppercased()) • \(km) • 🛵 ~\(xm) • 🚶 ~\(db)"
                nhanTieuDeKhungTuyen.textColor = tuyenChon.mauTuyen
                khungTuyenToRoi.layer.borderColor = tuyenChon.mauTuyen.withAlphaComponent(0.7).cgColor
                nhanTomTatTuyen.text = "📍 \(tuyenChon.cacDiemMucTieu.count) điểm: \(dsQua)"
                nutChinhSuaTuyenTrongKhung.setTitle("✏️ Sửa \(tuyenChon.ten)", for: .normal)
                nutChiDanTuyenToiUu.setTitle("🧭 Chỉ dẫn rẽ", for: .normal)
                nutChiDanTuyenToiUu.backgroundColor = tuyenChon.mauTuyen
                nutMoGoogleMapsTuyen.setTitle("🗺️ GG Maps", for: .normal)
            } else {
                nhanTieuDeKhungTuyen.text = "🛣️ \(cacTuyen.count) TUYẾN PHÁT TỜ RƠI • Bán kính \(BoDanDuongTuyenThucTe.dinhDangKhoangCach(bkPhat))"
                nhanTieuDeKhungTuyen.textColor = BangMauBCTD.xanhDatChu
                khungTuyenToRoi.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.45).cgColor
                nhanTomTatTuyen.text = "👆 Chạm 1 chip tuyến ở trên (\(cacTuyen.map { "T\($0.soThuTu)" }.joined(separator: ", "))) để xem chi tiết, chỉ dẫn đường đi hoặc chỉnh điểm dừng."
                nutChinhSuaTuyenTrongKhung.setTitle("✏️ Chỉnh / Thêm tuyến", for: .normal)
                nutChiDanTuyenToiUu.setTitle("🧭 Chỉ dẫn rẽ", for: .normal)
                nutChiDanTuyenToiUu.backgroundColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.78)
                nutMoGoogleMapsTuyen.setTitle("🗺️ GG Maps", for: .normal)
            }
        } else if let tuyen = ketQuaTuyen {
            let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)
            let xm = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianXeMayPhut)
            let db = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianDiBoPhut)
            nhanTieuDeKhungTuyen.text = "🛣️ TUYẾN GỢI Ý • \(km) • 🛵 ~\(xm) • 🚶 ~\(db)"
            nhanTieuDeKhungTuyen.textColor = BangMauBCTD.xanhDatChu
            nhanTomTatTuyen.text = "📍 Đi qua \(tuyen.cacDiemDung.count) điểm dừng quanh \(tenXuatPhatHienTai())"
            nutChinhSuaTuyenTrongKhung.setTitle("✏️ Chỉnh tuyến", for: .normal)
            nutChiDanTuyenToiUu.setTitle("🧭 Chỉ dẫn rẽ", for: .normal)
            nutChiDanTuyenToiUu.backgroundColor = BangMauBCTD.xanhChuDao
            nutMoGoogleMapsTuyen.setTitle("🗺️ GG Maps", for: .normal)
        }
        capNhatThanhTomTatBanDo()
    }

    @objc func bamChonTuyenTrongKhungChiDan(_ sender: UIButton) {
        guard let id = sender.accessibilityIdentifier else { return }
        if dangChinhSuaTuyen && tuyenDangChinhId != id {
            ketThucCheDoChinhSuaTuyen(luuVaDongBo: true)
        }
        tuyenDangLocTrenBanDo = (tuyenDangLocTrenBanDo == id) ? nil : id
        hienTuyenToRoi = true
        dungLaiThanhChuThichTuyen()
        capNhatKhungChiTietTuyenDangChon()
        capNhatKhungTuyenPhatToRoi()
        veLaiGhimVaTuyenTrenBanDo()
        if let loc = tuyenDangLocTrenBanDo {
            zoomVaoTuyen(id: loc)
        }
    }

    @objc func bamTheKPI(_ sender: UIControl) {
        let loc = BoLocPopupKhuVuc(rawValue: sender.tag) ?? .tatCa
        moPopupChiTietKhuVuc(boLocMacDinh: loc)
    }

    func moPopupChiTietKhuVuc(boLocMacDinh: BoLocPopupKhuVuc) {
        guard !tatCaDiaDiem.isEmpty else {
            hienThongBao(
                tieuDe: "Chưa có dữ liệu quét khu vực",
                noiDung: "Hãy nhập bán kính rồi bấm “🔍 Quét khu vực”. Dữ liệu sau khi quét sẽ được lưu giữ cố định cho những lần mở app tiếp theo."
            )
            return
        }
        let tg = thoiGianQuetGanNhat.isEmpty ? "Mới nhất" : thoiGianQuetGanNhat
        let vc = HopChiTietKhuVucQuetViewController(
            tatCaDiaDiem: tatCaDiaDiem,
            tenTamQuet: tenXuatPhatHienTai(),
            banKinhMet: banKinhMet,
            thoiGianQuet: tg,
            boLocMacDinh: boLocMacDinh,
            khiChonDiaDiem: { [weak self] diem in
                self?.focusDiaDiemTrenBanDo(diem)
            },
            khiMoGoogleMaps: { [weak self] diem in
                self?.moGoogleMapsDanDuong(den: diem.toaDo)
            },
            khiThayDoiLoaiTruDoiThu: { [weak self] in
                self?.apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: [])
            },
            khiMoQuanLyLocDoiThu: { [weak self] in
                self?.bamQuanLyLocDoiThu()
            }
        )
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    func focusDiaDiemTrenBanDo(_ diem: DiaDiemQuet) {
        let region = MKCoordinateRegion(center: diem.toaDo, latitudinalMeters: 650, longitudinalMeters: 650)
        banDo.setRegion(region, animated: true)

        if let ann = banDo.annotations.compactMap({ $0 as? GhimDiaDiemAnnotation }).first(where: { $0.diaDiem.id == diem.id }) {
            banDo.selectAnnotation(ann, animated: true)
        }
        chuyenSangTabBanDoVaCuonDenBanDo()
    }

    @objc func bamChonDongDiaDiem(_ sender: UIControl) {
        guard let id = sender.accessibilityIdentifier,
              let diem = tatCaDiaDiem.first(where: { $0.id == id }) else { return }
        focusDiaDiemTrenBanDo(diem)
    }

    func moGoogleMapsDanDuong(den: CLLocationCoordinate2D) {
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let origin = "\(dau.latitude),\(dau.longitude)"
        let dest = "\(den.latitude),\(den.longitude)"
        let webStr = "https://www.google.com/maps/dir/?api=1&origin=\(origin)&destination=\(dest)&travelmode=driving"
        if let url = URL(string: webStr) {
            UIApplication.shared.open(url)
        }
    }

    func moGoogleMapsChoTuyen(_ tuyen: TuyenPhatToRoiMaTran) {
        guard !tuyen.cacDiemMucTieu.isEmpty else { return }
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let origin = "\(dau.latitude),\(dau.longitude)"
        let ds = tuyen.cacDiemMucTieu
        guard let diemCuoi = ds.last else { return }
        let dest = "\(diemCuoi.viDo),\(diemCuoi.kinhDo)"
        let trungGian = Array(ds.dropLast().prefix(9))
        var urlStr = "https://www.google.com/maps/dir/?api=1&origin=\(origin)&destination=\(dest)&travelmode=driving"
        if !trungGian.isEmpty {
            let wp = trungGian.map { "\($0.viDo),\($0.kinhDo)" }.joined(separator: "|")
            if let encodedWP = wp.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                urlStr += "&waypoints=\(encodedWP)"
            }
        }
        if let url = URL(string: urlStr) {
            UIApplication.shared.open(url)
        }
    }

    @objc func bamXemChiDanTuyenToiUu() {
        let tatCaTuyen = keHoachMaTran?.cacTuyen ?? []
        if let locID = tuyenDangLocTrenBanDo,
           let tuyenChon = tatCaTuyen.first(where: { $0.id == locID }) {
            if tuyenChon.cacToaDo.count < 2 || tuyenChon.cacDiemMucTieu.isEmpty {
                hienThongBao(
                    tieuDe: "Tuyến chưa có điểm dừng",
                    noiDung: "“\(tuyenChon.ten)” hiện chưa có điểm dừng nào. Hãy bấm “✏️ Chỉnh tuyến” và chạm trực tiếp lên bản đồ để thêm điểm dừng phát tờ rơi."
                )
                return
            }
            moPopupChiTietTuyen(tuyenChon)
            return
        }
        let cacTuyen = tatCaTuyen.filter { $0.cacToaDo.count >= 2 }
        if !cacTuyen.isEmpty {
            let ac = UIAlertController(
                title: "Chọn tuyến xem chỉ dẫn rẽ trái/phải",
                message: "Hãy chọn 1 tuyến phát tờ rơi bên dưới để xem lộ trình chi tiết (xuất phát, rẽ trái/rẽ phải, xe máy/đi bộ).",
                preferredStyle: .actionSheet
            )
            for t in cacTuyen {
                let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(t.tongQuangDuongMet)
                ac.addAction(UIAlertAction(title: "🛣️ \(t.ten) (\(km) • \(t.cacDiemMucTieu.count) điểm)", style: .default) { [weak self] _ in
                    guard let self else { return }
                    self.tuyenDangLocTrenBanDo = t.id
                    self.dungLaiThanhChuThichTuyen()
                    self.capNhatKhungTuyenPhatToRoi()
                    self.veLaiGhimVaTuyenTrenBanDo()
                    self.zoomVaoTuyen(id: t.id)
                    self.moPopupChiTietTuyen(t)
                })
            }
            ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
            if let pop = ac.popoverPresentationController {
                pop.sourceView = nutChiDanTuyenToiUu
                pop.sourceRect = nutChiDanTuyenToiUu.bounds
            }
            present(ac, animated: true)
            return
        }

        guard let kq = ketQuaTuyen, !kq.cacDiemDung.isEmpty else { return }
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let dsDiem = kq.cacDiemDung.map {
            DiemMucTieuTuyen(id: $0.id, ten: $0.ten, diaChi: $0.diaChi, loaiRaw: $0.loai.tieuDe, viDo: $0.viDo, kinhDo: $0.kinhDo)
        }
        var waypoints: [[Double]] = [[dau.latitude, dau.longitude]]
        waypoints.append(contentsOf: dsDiem.map { [$0.viDo, $0.kinhDo] })
        let tuyenAo = TuyenPhatToRoiMaTran(
            id: "tuyen_toi_uu",
            soThuTu: 1,
            ten: "Tuyến hiệu quả nhất",
            moTaDiemNong: "\(dsDiem.count) điểm nóng tối ưu",
            soDiemNong: dsDiem.count,
            cacToaDo: waypoints,
            cacDiemMucTieu: dsDiem,
            tenDiemXuatPhat: tenXuatPhatHienTai(),
            toaDoDuongThucTe: kq.toaDoDuongDi.map { [$0.latitude, $0.longitude] },
            laDuongThucTe: kq.laDuongThucTe,
            tongQuangDuongMet: kq.tongQuangDuongMet,
            thoiGianXeMayPhut: kq.thoiGianXeMayPhut,
            thoiGianDiBoPhut: kq.thoiGianDiBoPhut,
            chiDanTungBuoc: kq.chiDanTungBuoc
        )
        moPopupChiTietTuyen(tuyenAo)
    }

    @objc func bamMoGoogleMapsTuyen() {
        if let locID = tuyenDangLocTrenBanDo,
           let tuyenChon = keHoachMaTran?.cacTuyen.first(where: { $0.id == locID }) {
            moGoogleMapsChoTuyen(tuyenChon)
            return
        }
        guard let tuyen = ketQuaTuyen, !tuyen.cacDiemDung.isEmpty else { return }
        let dau = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
        let origin = "\(dau.latitude),\(dau.longitude)"
        let ds = tuyen.cacDiemDung
        guard let diemCuoi = ds.last else { return }
        let dest = "\(diemCuoi.viDo),\(diemCuoi.kinhDo)"

        let trungGian = Array(ds.dropLast().prefix(9))
        var urlStr = "https://www.google.com/maps/dir/?api=1&origin=\(origin)&destination=\(dest)&travelmode=driving"
        if !trungGian.isEmpty {
            let wp = trungGian.map { "\($0.viDo),\($0.kinhDo)" }.joined(separator: "|")
            if let encodedWP = wp.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                urlStr += "&waypoints=\(encodedWP)"
            }
        }
        if let url = URL(string: urlStr) {
            UIApplication.shared.open(url)
        }
    }

    @objc func bamCopyKeHoach() {
        let dsTenTam = danhSachTamDangChonDeQuet().map { $0.ten }.joined(separator: ", ")
        let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)

        var dong: [String] = [
            "🛣️ KẾ HOẠCH TUYẾN ĐƯỜNG PHÁT TỜ RƠI",
            "• Xuất phát: \(dsTenTam)",
            "• Bán kính phát tờ rơi: \(BoDanDuongTuyenThucTe.dinhDangKhoangCach(bkPhat))"
        ]

        let cacTuyen = keHoachMaTran?.cacTuyen ?? []
        if !cacTuyen.isEmpty {
            let danhSachCopy: [TuyenPhatToRoiMaTran]
            if let locID = tuyenDangLocTrenBanDo,
               let mot = cacTuyen.first(where: { $0.id == locID }) {
                danhSachCopy = [mot]
            } else {
                danhSachCopy = cacTuyen
            }
            for t in danhSachCopy {
                let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(t.tongQuangDuongMet)
                let xm = BoDanDuongTuyenThucTe.dinhDangPhut(t.thoiGianXeMayPhut)
                let db = BoDanDuongTuyenThucTe.dinhDangPhut(t.thoiGianDiBoPhut)
                dong.append("")
                dong.append("📍 \(t.ten) (\(km) • 🛵 ~\(xm) • 🚶 ~\(db)):")
                if t.cacDiemMucTieu.isEmpty {
                    dong.append("   • \(t.moTaDiemNong)")
                } else {
                    for (idx, d) in t.cacDiemMucTieu.enumerated() {
                        let dc = d.diaChi.isEmpty ? "" : " — \(d.diaChi)"
                        dong.append("   \(idx + 1). \(d.ten)\(dc)")
                    }
                }
            }
        } else if let tuyen = ketQuaTuyen, !tuyen.cacDiemDung.isEmpty {
            dong.append("")
            dong.append("🛣️ TUYẾN PHÁT TỜ RƠI (\(BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)) • 🛵 ~\(BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianXeMayPhut)) • 🚶 ~\(BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianDiBoPhut))):")
            for (idx, d) in tuyen.cacDiemDung.enumerated() {
                dong.append("   \(idx + 1). \(d.ten)")
            }
        }
        dong.append("")
        dong.append("⏰ Khung giờ vàng: Sáng 06:30–09:00 | Chiều 16:00–18:00")

        UIPasteboard.general.string = dong.joined(separator: "\n")
        hienThongBao(tieuDe: "Đã sao chép", noiDung: "Đã sao chép danh sách tuyến đường phát tờ rơi để gửi vào nhóm LINE/Zalo.")
    }

    @objc func bamCaiDatGoogleKey() {
        hienHopThoaiDMX(
            tieuDe: "🔑 Google Places API Key (Tùy chọn)",
            huongDan: "Ứng dụng đã tự động quét miễn phí qua Bản đồ địa điểm & OpenStreetMap. Nếu có Google Maps Places API Key, nhập vào đây để tăng độ phủ dữ liệu.",
            cacTruong: [
                TruongNhapDMX(
                    nhan: "Google API Key",
                    goiY: "AIzaSy...",
                    giaTriMacDinh: DichVuQuetKhuVuc.dungChung.googleApiKey,
                    khongVietHoa: true
                )
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Lưu Key", kieu: .chinh, khiBam: { vals in
                    DichVuQuetKhuVuc.dungChung.googleApiKey = vals.first ?? ""
                }),
                NutHopThoaiDMX(tieuDe: "Xóa Key", kieu: .nguyHiem, khiBam: { _ in
                    DichVuQuetKhuVuc.dungChung.googleApiKey = ""
                }),
                NutHopThoaiDMX(tieuDe: "Đóng", kieu: .huy)
            ]
        )
    }

    func hienThongBao(tieuDe: String, noiDung: String) {
        hienHopThongBaoDMX(tieuDe: tieuDe, noiDung: noiDung, nutDong: "OK")
    }

    // MARK: - UITextFieldDelegate

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField === oTimDiaChi {
            bamTimDiaChi()
            return true
        }
        textField.resignFirstResponder()
        return true
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        tamQuet = loc.coordinate
        tenTamQuet = "Vị trí hiện tại của bạn"
        luuTrangThaiTamVaBanKinh()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: true)
        nhanTrangThaiQuet.text = "Đã định vị GPS thành công. Bấm \"＋ Lưu siêu thị\" hoặc \"Quét khu vực\"."
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        nhanTrangThaiQuet.text = "Không lấy được GPS lúc này (\(error.localizedDescription)). Bạn có thể tìm địa chỉ hoặc chạm giữ bản đồ."
    }

    // MARK: - UIGestureRecognizerDelegate

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if gestureRecognizer === chamThemDiemBanDo {
            guard dangChinhSuaTuyen else { return false }
            var v: UIView? = touch.view
            while let cur = v {
                if cur is MKAnnotationView || cur is UIControl {
                    return false
                }
                if cur === banDo { break }
                v = cur.superview
            }
            return true
        }
        return true
    }

    // MARK: - MKMapViewDelegate

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let tile = overlay as? MKTileOverlay {
            return MKTileOverlayRenderer(tileOverlay: tile)
        }
        if let circle = overlay as? VongBanKinhToRoiCircle {
            let r = MKCircleRenderer(circle: circle)
            r.fillColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.08)
            r.strokeColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.95)
            r.lineWidth = 2.6
            r.lineDashPattern = [8, 5]
            return r
        }
        if let circle = overlay as? MKCircle {
            let r = MKCircleRenderer(circle: circle)
            r.fillColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.11)
            r.strokeColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.85)
            r.lineWidth = 2.2
            r.lineDashPattern = [6, 4]
            return r
        }
        if let poly = overlay as? DuongCanhBaoSaiTuyenPolyline {
            let r = MKPolylineRenderer(polyline: poly)
            r.strokeColor = poly.laSaiSangTuyenKhac
                ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 0.92)
                : UIColor(red: 0.92, green: 0.35, blue: 0.05, alpha: 0.90)
            r.lineWidth = 2.8
            r.lineDashPattern = [7, 5]
            r.lineCap = .round
            return r
        }
        if let poly = overlay as? TuyenPhatToRoiPolyline {
            let r = MKPolylineRenderer(polyline: poly)
            if poly.laVienNen {
                r.strokeColor = UIColor.white.withAlphaComponent(0.96)
                r.lineWidth = poly.dangChinhSua ? 9.2 : 7.5
            } else {
                r.strokeColor = poly.mauTuyen
                r.lineWidth = poly.dangChinhSua ? 5.6 : 4.6
            }
            r.lineJoin = .round
            r.lineCap = .round
            return r
        }
        if let poly = overlay as? MKPolyline {
            let r = MKPolylineRenderer(polyline: poly)
            r.strokeColor = BangMauBCTD.xanhDatVach
            r.lineWidth = 4.2
            return r
        }
        return MKOverlayRenderer(overlay: overlay)
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        if annotation is MKUserLocation { return nil }

        if let pwaAnn = annotation as? GhimCheckInPWAAnnotation {
            let id = KhungGhimCheckInPWAView.maTaiSuDung
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? KhungGhimCheckInPWAView)
                ?? KhungGhimCheckInPWAView(annotation: pwaAnn, reuseIdentifier: id)
            view.annotation = pwaAnn
            let mauTuyen: UIColor? = {
                if let tPhan = pwaAnn.ketQuaKiemTra?.tuyenDuocPhan {
                    return tPhan.mauTuyen
                }
                if let stt = pwaAnn.banGhi.soThuTuTuyen {
                    return keHoachMaTran?.cacTuyen.first(where: { $0.soThuTu == stt })?.mauTuyen
                }
                return nil
            }()
            view.capNhat(voi: pwaAnn, mauTuyen: mauTuyen)
            return view
        }

        if let bcAnn = annotation as? GhimBangChungAnnotation {
            let id = "GhimBangChungToRoi"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: bcAnn, reuseIdentifier: id)
            view.annotation = bcAnn
            let hopLe = bcAnn.bangChung.trangThaiViTri.hopLe
            view.markerTintColor = hopLe ? BangMauBCTD.xanhLaDam : .systemRed
            view.glyphTintColor = .white
            view.glyphText = nil
            view.glyphImage = UIImage(systemName: hopLe ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
            view.displayPriority = .required
            view.canShowCallout = true
            return view
        }

        if let diemAnn = annotation as? GhimDiemTuyenAnnotation {
            let id = "GhimDiemTuyenPhat"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: diemAnn, reuseIdentifier: id)
            view.annotation = diemAnn
            view.markerTintColor = diemAnn.mauTuyen
            view.glyphTintColor = .white
            view.glyphText = "\(diemAnn.soThuTu)"
            view.glyphImage = nil
            view.displayPriority = .required
            view.canShowCallout = true
            view.isDraggable = diemAnn.dangChinhSua

            let nutSua = UIButton(type: .system)
            nutSua.tag = 950
            let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
            nutSua.setImage(UIImage(systemName: diemAnn.dangChinhSua ? "pencil.circle.fill" : "ellipsis.circle.fill", withConfiguration: cfg), for: .normal)
            nutSua.tintColor = diemAnn.mauTuyen
            nutSua.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
            view.rightCalloutAccessoryView = nutSua
            view.leftCalloutAccessoryView = nil
            return view
        }

        if let nhanTuyen = annotation as? GhimNhanTuyenAnnotation {
            let id = "GhimNhanTuyen"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: nhanTuyen, reuseIdentifier: id)
            view.annotation = nhanTuyen
            view.markerTintColor = nhanTuyen.mauTuyen
            view.glyphTintColor = .white
            view.glyphText = "T\(nhanTuyen.soThuTu)"
            view.glyphImage = nil
            view.displayPriority = .required
            view.canShowCallout = true
            if !nhanTuyen.tuyenId.isEmpty {
                let nutSuaTuyen = UIButton(type: .system)
                nutSuaTuyen.tag = 960
                let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
                nutSuaTuyen.setImage(UIImage(systemName: "pencil.circle.fill", withConfiguration: cfg), for: .normal)
                nutSuaTuyen.tintColor = nhanTuyen.mauTuyen
                nutSuaTuyen.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
                view.rightCalloutAccessoryView = nutSuaTuyen
            } else {
                view.rightCalloutAccessoryView = nil
            }
            return view
        }

        if let tamAnn = annotation as? GhimTamQuetAnnotation {
            let id = "GhimTamQuet"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: tamAnn, reuseIdentifier: id)
            view.annotation = tamAnn
            view.markerTintColor = BangMauBCTD.vangChuDao
            view.glyphTintColor = BangMauBCTD.xanhChuDaoDam
            view.glyphImage = UIImage(systemName: tamAnn.laSieuThiDaLuu ? "building.2.fill" : "star.fill")
            view.displayPriority = .required
            view.canShowCallout = true
            return view
        }

        return nil
    }

    func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, didChange newState: MKAnnotationView.DragState, fromOldState oldState: MKAnnotationView.DragState) {
        guard let diemAnn = view.annotation as? GhimDiemTuyenAnnotation else { return }
        switch newState {
        case .starting:
            dangKeoGhimDiem = true
            view.dragState = .dragging
        case .ending:
            dangKeoGhimDiem = false
            view.dragState = .none
            capNhatToaDoDiemSauKhiKeo(tuyenId: diemAnn.tuyenId, diemId: diemAnn.diemId, toaDoMoi: diemAnn.coordinate)
        case .canceling:
            dangKeoGhimDiem = false
            view.dragState = .none
        default:
            break
        }
    }

    func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, calloutAccessoryControlTapped control: UIControl) {
        if let diemAnn = view.annotation as? GhimDiemTuyenAnnotation {
            moMenuThaoTacDiemTuyen(tuyenId: diemAnn.tuyenId, diemId: diemAnn.diemId, nguonView: view)
            return
        }
        if let nhanTuyen = view.annotation as? GhimNhanTuyenAnnotation, !nhanTuyen.tuyenId.isEmpty {
            mapView.deselectAnnotation(nhanTuyen, animated: false)
            batCheDoChinhSuaTuyen(id: nhanTuyen.tuyenId)
            return
        }
        if let ddAnn = view.annotation as? GhimDiaDiemAnnotation {
            if control.tag == 901 && ddAnn.diaDiem.loai == .doiThu {
                hienMenuThaoTacDoiThu(ddAnn.diaDiem, nguonView: view)
            } else if ddAnn.diaDiem.loai == .doiThu {
                hienMenuThaoTacDoiThu(ddAnn.diaDiem, nguonView: view)
            } else {
                moGoogleMapsDanDuong(den: ddAnn.diaDiem.toaDo)
            }
        }
    }

    // MARK: - Quản Lý Từ Khóa & Loại Trừ Đối Thủ

    func capNhatNutLocDoiThu() {
        let tong = KhoLoaiTruDoiThu.dungChung.tongSoMucDangLoc
        let nhan = tong > 0 ? "🚫 Lọc ĐT (\(tong))" : "🚫 Lọc ĐT"
        nutLocDoiThu.setTitle(nhan, for: .normal)
    }

    @objc func bamQuanLyLocDoiThu() {
        let vc = HopQuanLyLoaiTruDoiThuViewController { [weak self] cacDiemKhoiPhuc in
            self?.apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: cacDiemKhoiPhuc)
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    func hienMenuThaoTacDoiThu(_ diem: DiaDiemQuet, nguonView: UIView?) {
        let kc = Int(round(diem.khoangCachMet))
        let dc = diem.diaChi.isEmpty ? "" : "\n\(diem.diaChi)"
        let ac = UIAlertController(
            title: diem.ten,
            message: "Đối thủ • Cách \(kc) m\(dc)",
            preferredStyle: .actionSheet
        )
        ac.addAction(UIAlertAction(title: "🚫 Loại trừ đối thủ này", style: .destructive) { [weak self] _ in
            guard let self else { return }
            KhoLoaiTruDoiThu.dungChung.loaiTruDiaDiem(diem)
            self.apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: [])
            self.hienThongBao(
                tieuDe: "Đã loại trừ đối thủ",
                noiDung: "Đã bỏ \"\(diem.ten)\" khỏi danh sách đối thủ. Bạn có thể xem hoặc khôi phục bất kỳ lúc nào trong nút \"🚫 Lọc ĐT\"."
            )
        })
        ac.addAction(UIAlertAction(title: "🏷️ Thêm từ khóa loại trừ (VD: điện cơ)...", style: .default) { [weak self] _ in
            self?.moHopThemTuKhoaLoaiTru(goiYTuTen: diem.ten)
        })
        ac.addAction(UIAlertAction(title: "🗺️ Dẫn đường Google Maps", style: .default) { [weak self] _ in
            self?.moGoogleMapsDanDuong(den: diem.toaDo)
        })
        ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = ac.popoverPresentationController {
            pop.sourceView = nguonView ?? view
            pop.sourceRect = nguonView?.bounds ?? CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(ac, animated: true)
    }

    func moHopThemTuKhoaLoaiTru(goiYTuTen: String) {
        let ac = UIAlertController(
            title: "Thêm từ khóa loại trừ đối thủ",
            message: "Các cửa hàng có tên chứa từ khóa này sẽ tự động không đưa vào mục Đối thủ (có thể nhập nhiều từ khóa cách nhau bởi dấu phẩy).",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = "VD: điện cơ, sửa chữa, cầm đồ..."
            tf.text = goiYTuTen
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu & Áp dụng ngay", style: .default) { [weak self] _ in
            guard let self else { return }
            let raw = ac.textFields?.first?.text ?? ""
            let daThem = KhoLoaiTruDoiThu.dungChung.themTuKhoa(raw)
            self.apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: [])
            if daThem > 0 {
                self.hienThongBao(
                    tieuDe: "Đã thêm \(daThem) từ khóa loại trừ",
                    noiDung: "Đã tự động lọc bỏ các đối thủ trùng từ khóa khỏi bản đồ và thống kê."
                )
            }
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    func apDungLaiBoLocLoaiTruDoiThu(cacDiemKhoiPhuc: [DiaDiemQuet]) {
        // 1. Nạp lại các đối thủ vừa được người dùng khôi phục (nếu chưa có và vẫn trong bán kính)
        for diem in cacDiemKhoiPhuc {
            guard !KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru(diem) else { continue }
            guard diem.khoangCachMet <= banKinhMet + 25 else { continue }
            if !tatCaDiaDiem.contains(where: { $0.id == diem.id }) {
                tatCaDiaDiem.append(diem)
            }
        }
        // 2. Loại bỏ toàn bộ đối thủ khớp từ khóa hoặc danh sách loại trừ riêng
        tatCaDiaDiem = tatCaDiaDiem
            .filter { !KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru($0) }
            .sorted { $0.khoangCachMet < $1.khoangCachMet }

        capNhatNutLocDoiThu()
        capNhatThongKeKPI()

        let soDT = tatCaDiaDiem.filter { $0.loai == .doiThu }.count
        let soMWG = tatCaDiaDiem.filter { $0.loai == .heThongMWG }.count
        let soTH = tatCaDiaDiem.filter { $0.loai == .truongHoc }.count
        let soCho = tatCaDiaDiem.filter { $0.loai == .cho }.count
        let soKhac = tatCaDiaDiem.filter { $0.loai == .khac }.count
        let thongBaoMoi = tatCaDiaDiem.isEmpty
            ? nhanTrangThaiQuet.text ?? ""
            : "Đã lọc đối thủ: còn \(soDT) đối thủ, \(soMWG) ĐMX/TGDĐ, \(soTH) trường, \(soCho) chợ, \(soKhac) khác."
        if !tatCaDiaDiem.isEmpty {
            nhanTrangThaiQuet.text = thongBaoMoi
        }

        // Nếu tuyến tối ưu đang chứa đối thủ vừa bị loại, cập nhật lại danh sách điểm dừng tuyến
        if let tuyenCu = ketQuaTuyen {
            let coBiLoai = tuyenCu.cacDiemDung.contains { KhoLoaiTruDoiThu.dungChung.laDiaDiemBiLoaiTru($0) }
            if coBiLoai {
                let bkPhat = cauHinhPhanTuyen.banKinhPhatHieuLuc(banKinhQuetMet: banKinhMet)
                let diemXuatPhat = danhSachTamDangChonDeQuet().first?.toaDo ?? tamQuet
                BoToiUuTuyenPhatToRoi.dungChung.tinhTuyenHieuQuaNhat(
                    tam: diemXuatPhat,
                    tenDiemXuatPhat: tenXuatPhatHienTai(),
                    danhSach: tatCaDiaDiem,
                    banKinhMet: bkPhat
                ) { [weak self] tuyenMoi in
                    guard let self else { return }
                    self.ketQuaTuyen = tuyenMoi
                    self.veLaiGhimVaTuyenTrenBanDo()
                    self.capNhatKhungTuyenPhatToRoi()
                    self.luuKetQuaQuetVaoBoNho(thongBao: thongBaoMoi)
                }
                return
            }
        }

        veLaiGhimVaTuyenTrenBanDo()
        capNhatKhungTuyenPhatToRoi()
        if !tatCaDiaDiem.isEmpty {
            luuKetQuaQuetVaoBoNho(thongBao: thongBaoMoi)
        }
    }

    func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
        if let pwaAnn = view.annotation as? GhimCheckInPWAAnnotation {
            mapView.deselectAnnotation(pwaAnn, animated: false)
            moChiTietCheckInPWA(pwaAnn.banGhi, ketQua: pwaAnn.ketQuaKiemTra)
        }
    }

    func moChiTietCheckInPWA(_ bc: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn? = nil) {
        let kq = ketQua ?? BoKiemTraViTriPhatToRoi.phanTich(
            banGhi: bc,
            trong: keHoachMaTran,
            nguongMet: cauHinhPhanTuyen.nguongKiemSoatMet
        )
        let vc = HopChiTietCheckInPWAViewController(banGhi: bc, ketQuaKiemTra: kq) { [weak self] bg in
            self?.zoomDenGhimCheckInPWA(bg)
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }
}
