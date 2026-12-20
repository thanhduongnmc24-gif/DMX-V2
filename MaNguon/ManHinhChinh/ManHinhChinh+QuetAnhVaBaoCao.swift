import UIKit
import PhotosUI
import UniformTypeIdentifiers
import ImageIO

extension ManHinhChinh {
    // MARK: - Nút Nhập ảnh & Xoá

    @objc func bamThemAnhMoi() {
        if mucMenuChinh == .nhanVien {
            moMenuNhapDuLieuNhanVien()
            return
        }
        switch tabXemSo {
        case .luyKe, .realtime:
            moHuongDanQuetAnhThiDua()
        case .nhanVien:
            moMenuNhapDuLieuNhanVien()
        case .bieuDo:
            moChonAnh(cheDo: .doanhThu(.realtime), gioiHan: 2)
        case .theoDoiDot:
            moChonAnh(cheDo: .tatCaAnhTheoTab(.realtime), gioiHan: 0)
        case .tonKho:
            khungTonKho.kichHoatNeuCan()
        }
    }

    func moMenuNhapDuLieuNhanVien() {
        let cheDo = cheDoDoanhThu
        let tenCheDo = cheDo.tieuDe
        var cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "📥 Nhập tất cả ảnh \(tenCheDo)") { [weak self] in
                self?.moChonAnh(cheDo: .tatCaAnhTheoTab(cheDo), gioiHan: 0)
            }
        ]
        if cheDo == .luyKe {
            cacMuc.append(MucChonDMX(tieuDe: "👥 Ảnh Ma trận Thi đua Nhân viên") { [weak self] in
                self?.moChonAnh(cheDo: .thiDuaNhanVien(.luyKe), gioiHan: 0)
            })
            cacMuc.append(MucChonDMX(tieuDe: "💰 Ảnh Bảng Doanh thu Nhân viên") { [weak self] in
                self?.moChonAnh(cheDo: .doanhThuNhanVien(.luyKe), gioiHan: 0)
            })
            cacMuc.append(MucChonDMX(tieuDe: "⏱️ Ảnh Bảng Giờ công Nhân viên") { [weak self] in
                self?.moChonAnh(cheDo: .gioCongNhanVien(.luyKe), gioiHan: 0)
            })
            cacMuc.append(MucChonDMX(tieuDe: "🎯 Chia target mặt hàng cho nhân viên") { [weak self] in
                self?.moNhanhChiaTarget()
            })
        } else {
            cacMuc.append(MucChonDMX(tieuDe: "💰 Ảnh Bảng Doanh thu Nhân viên Realtime") { [weak self] in
                self?.moChonAnh(cheDo: .doanhThuNhanVien(.realtime), gioiHan: 0)
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "👤 Danh sách nhân viên quản lý") { [weak self] in
            self?.moNhanhQuanLyNV()
        })
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(
            tieuDe: "Nhập dữ liệu Nhân viên \(tenCheDo)",
            cacMuc: cacMuc
        )
    }

    @objc func bamNhapAnhDoanhThuNV() {
        moChonAnh(cheDo: .doanhThuNhanVien(cheDoDoanhThu), gioiHan: 0)
    }

    @objc func bamNhapAnhGioCongNV() {
        moChonAnh(cheDo: .gioCongNhanVien(.luyKe), gioiHan: 0)
    }

    func moHuongDanQuetAnhThiDua(cheDo: LoaiCheDoDoanhThu? = nil) {
        let cheDoMucTieu = cheDo ?? cheDoDoanhThu
        if cheDoDoanhThu != cheDoMucTieu {
            cheDoDoanhThu = cheDoMucTieu
            napDuLieu()
        }
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let dsHienTai = dl.danhSachThiDua(theo: cheDoMucTieu)
        let tenCheDo = cheDoMucTieu.tieuDe
        let cheDoKhac: LoaiCheDoDoanhThu = (cheDoMucTieu == .luyKe) ? .realtime : .luyKe
        let bieuTuongKhac = (cheDoKhac == .luyKe) ? "📊" : "⚡"

        if dsHienTai.isEmpty {
            thayTheBangThiDuaKhiQuet = true
            moChonAnh(cheDo: .thiDua(cheDoMucTieu), gioiHan: 0)
            return
        }

        hienMenuChon(
            tieuDe: "Nhập ảnh Thi đua (\(tenCheDo))",
            cacMuc: [
                MucChonDMX(tieuDe: "🖼️ Quét mới từ Thư viện Ảnh (lấy danh sách mới)") { [weak self] in
                    self?.thayTheBangThiDuaKhiQuet = true
                    self?.moThuVienAnh(cheDo: .thiDua(cheDoMucTieu), gioiHan: 0)
                },
                MucChonDMX(tieuDe: "📁 Quét mới từ Tệp / Files (lấy danh sách mới)") { [weak self] in
                    self?.thayTheBangThiDuaKhiQuet = true
                    self?.moChonTepAnh(cheDo: .thiDua(cheDoMucTieu), gioiHan: 0)
                },
                MucChonDMX(tieuDe: "➕ Quét bổ sung thêm môn (cộng dồn vào bảng hiện tại)") { [weak self] in
                    self?.thayTheBangThiDuaKhiQuet = false
                    self?.moChonAnh(cheDo: .thiDua(cheDoMucTieu), gioiHan: 0)
                },
                MucChonDMX(tieuDe: "\(bieuTuongKhac) Chuyển sang nhập Thi đua \(cheDoKhac.tieuDe)") { [weak self] in
                    self?.moHuongDanQuetAnhThiDua(cheDo: cheDoKhac)
                },
                MucChonDMX(tieuDe: "Đóng", kieu: .huy)
            ]
        )
    }

    @objc func bamXoaQuetLai() {
        let cheDoXoa = cheDoDoanhThu
        let tenCheDo = cheDoXoa.tieuDe

        if tabXemSo == .nhanVien {
            if cheDoXoa == .realtime {
                hienMenuChon(
                    tieuDe: "Xoá Doanh thu Nhân viên Realtime?",
                    thongDiep: "Sẽ xoá sạch bảng Doanh thu Nhân viên Realtime của ngày đang chọn:",
                    cacMuc: [
                        MucChonDMX(tieuDe: "🗑️ Xoá Doanh thu Nhân viên Realtime", kieu: .nguyHiem) { [weak self] in
                            guard let self = self else { return }
                            KhoDuLieu.dungChung.xoaDoanhThuNhanVienRealtime(cho: self.ngayHienTai)
                            self.dsThiDuaDaNapUI = nil
                            self.khoaCumChiSoDaNapUI = ""
                            self.napDuLieu()
                        },
                        MucChonDMX(tieuDe: "Huỷ", kieu: .huy)
                    ]
                )
            } else {
                hienMenuChon(
                    tieuDe: "Xoá dữ liệu Nhân viên Lũy kế?",
                    thongDiep: "Chọn phần dữ liệu Nhân viên Lũy kế muốn xoá:",
                    cacMuc: [
                        MucChonDMX(tieuDe: "🗑️ Xoá Doanh thu & Sức khỏe NV Lũy kế", kieu: .nguyHiem) { [weak self] in
                            guard let self = self else { return }
                            KhoDuLieu.dungChung.xoaDoanhThuNhanVienLuyKeThang(cho: self.ngayHienTai, xoaCaThiDuaNV: false)
                            self.dsThiDuaDaNapUI = nil
                            self.khoaCumChiSoDaNapUI = ""
                            self.napDuLieu()
                        },
                        MucChonDMX(tieuDe: "🗑️ Xoá TẤT CẢ Doanh thu, Sức khỏe & Thi đua NV", kieu: .nguyHiem) { [weak self] in
                            guard let self = self else { return }
                            KhoDuLieu.dungChung.xoaDoanhThuNhanVienLuyKeThang(cho: self.ngayHienTai, xoaCaThiDuaNV: true)
                            self.dsThiDuaDaNapUI = nil
                            self.khoaCumChiSoDaNapUI = ""
                            self.napDuLieu()
                        },
                        MucChonDMX(tieuDe: "Huỷ", kieu: .huy)
                    ]
                )
            }
            return
        }

        guard tabXemSo == .luyKe || tabXemSo == .realtime else { return }
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let dsHienTai = dl.danhSachThiDua(theo: cheDoXoa)

        if dsHienTai.isEmpty {
            moHuongDanQuetAnhThiDua(cheDo: cheDoXoa)
            return
        }

        hienMenuChon(
            tieuDe: "Xoá bảng Thi đua \(tenCheDo)?",
            thongDiep: "Toàn bộ \(dsHienTai.count) ngành hàng trong bảng Thi đua \(tenCheDo) sẽ được xoá sạch.",
            cacMuc: [
                MucChonDMX(tieuDe: "🗑️ Xoá sạch Thi đua \(tenCheDo) & Quét lại ngay", kieu: .nguyHiem) { [weak self] in
                    guard let self = self else { return }
                    KhoDuLieu.dungChung.xoaThiDuaTheoCheDo(cho: self.ngayHienTai, cheDo: cheDoXoa)
                    self.dsThiDuaDaNapUI = nil
                    self.khoaCumChiSoDaNapUI = ""
                    self.napDuLieu()
                    self.moChonAnh(cheDo: .thiDua(cheDoXoa), gioiHan: 0)
                },
                MucChonDMX(tieuDe: "Chỉ xoá sạch danh sách Thi đua \(tenCheDo)", kieu: .nguyHiem) { [weak self] in
                    guard let self = self else { return }
                    KhoDuLieu.dungChung.xoaThiDuaTheoCheDo(cho: self.ngayHienTai, cheDo: cheDoXoa)
                    self.dsThiDuaDaNapUI = nil
                    self.khoaCumChiSoDaNapUI = ""
                    self.napDuLieu()
                },
                MucChonDMX(tieuDe: "Huỷ", kieu: .huy)
            ]
        )
    }

    // MARK: - Tương tác cụm Doanh thu & Menu Xóa dữ liệu

    @objc func moMenuXoaDuLieu() {
        let ngay = ngayHienTai
        let ngayChu = TienIchNgay.hienThiNgay.string(from: ngay)
        let luaChon: [(ten: String, doanhThu: Bool, cheDo: LoaiCheDoDoanhThu)] = [
            ("Doanh thu Realtime", true, .realtime),
            ("Doanh thu Lũy kế", true, .luyKe),
            ("Thi đua Realtime", false, .realtime),
            ("Thi đua Lũy kế", false, .luyKe)
        ]
        var cacNut: [(tieuDe: String, hanhDong: () -> Void)] = luaChon.map { muc in
            (tieuDe: "🗑️ Xóa \(muc.ten)", hanhDong: { [weak self] in
                self?.xacNhanXoaDuLieu(muc.ten, doanhThu: muc.doanhThu, cheDo: muc.cheDo, ngay: ngay)
            })
        }
        cacNut.append((
            tieuDe: "🗑️ Xóa Doanh thu & Thi đua Nhân viên",
            hanhDong: { [weak self] in
                self?.xacNhanXoaDuLieuNhanVien(ngay: ngay)
            }
        ))
        cacNut.append((
            tieuDe: "🔥 Xóa TẤT CẢ dữ liệu đã quét",
            hanhDong: { [weak self] in
                self?.xacNhanXoaTatCaDuLieu(ngay: ngay)
            }
        ))
        hienBangNut(tieuDe: "Xóa dữ liệu", huongDan: "Chọn phần dữ liệu đã quét cần xóa (Ngày \(ngayChu)):", cacNut: cacNut, nguyHiem: true)
    }

    func xacNhanXoaDuLieu(_ ten: String, doanhThu: Bool, cheDo: LoaiCheDoDoanhThu, ngay: Date) {
        let ngayChu = TienIchNgay.hienThiNgay.string(from: ngay)
        let theoThang = (cheDo == .luyKe)
        let phamVi = theoThang ? "toàn bộ tháng chứa ngày \(ngayChu)" : "ngày \(ngayChu)"
        let hop = UIAlertController(title: "Xóa \(ten)?", message: "Sẽ xóa sạch dữ liệu \(ten) của \(phamVi).", preferredStyle: .alert)
        hop.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        hop.addAction(UIAlertAction(title: "Xóa", style: .destructive) { [weak self] _ in
            guard let self else { return }
            let kho = KhoDuLieu.dungChung
            if doanhThu {
                if cheDo == .luyKe {
                    kho.xoaDoanhThuLuyKeThang(cho: ngay)
                } else {
                    kho.xoaDoanhThuRealtime(cho: ngay)
                }
            } else {
                kho.xoaThiDuaTheoCheDo(cho: ngay, cheDo: cheDo)
            }
            self.dsThiDuaDaNapUI = nil
            self.khoaCumChiSoDaNapUI = ""
            self.napDuLieu()
        })
        present(hop, animated: true)
    }

    func xacNhanXoaDuLieuNhanVien(ngay: Date) {
        let ngayChu = TienIchNgay.hienThiNgay.string(from: ngay)
        let hop = UIAlertController(
            title: "Xóa dữ liệu Nhân viên?",
            message: "Sẽ xóa toàn bộ Doanh thu, Sức khỏe 27 điểm và Thi đua Nhân viên đã quét trong tháng chứa ngày \(ngayChu).",
            preferredStyle: .alert
        )
        hop.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        hop.addAction(UIAlertAction(title: "Xóa sạch", style: .destructive) { [weak self] _ in
            guard let self else { return }
            KhoDuLieu.dungChung.xoaDoanhThuNhanVienLuyKeThang(cho: ngay, xoaCaThiDuaNV: true)
            self.dsThiDuaDaNapUI = nil
            self.khoaCumChiSoDaNapUI = ""
            self.napDuLieu()
        })
        present(hop, animated: true)
    }

    func xacNhanXoaTatCaDuLieu(ngay: Date) {
        let ngayChu = TienIchNgay.hienThiNgay.string(from: ngay)
        let hop = UIAlertController(
            title: "Xóa TẤT CẢ dữ liệu đã quét?",
            message: "Sẽ xóa sạch Doanh thu (Lũy kế & Realtime), Thi đua ngành hàng (Lũy kế & Realtime) và toàn bộ Doanh thu / Sức khỏe / Thi đua Nhân viên của tháng chứa ngày \(ngayChu).",
            preferredStyle: .alert
        )
        hop.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        hop.addAction(UIAlertAction(title: "Xóa tất cả", style: .destructive) { [weak self] _ in
            guard let self else { return }
            let kho = KhoDuLieu.dungChung
            kho.xoaDoanhThuLuyKeThang(cho: ngay)
            kho.xoaDoanhThuRealtime(cho: ngay)
            kho.xoaThiDuaTheoCheDo(cho: ngay, cheDo: .luyKe)
            kho.xoaThiDuaTheoCheDo(cho: ngay, cheDo: .realtime)
            kho.xoaDoanhThuNhanVienLuyKeThang(cho: ngay, xoaCaThiDuaNV: true)
            self.dsThiDuaDaNapUI = nil
            self.khoaCumChiSoDaNapUI = ""
            self.napDuLieu()
        })
        present(hop, animated: true)
    }

    @objc func bamTheDoanhThu() {
        let cheDo = cheDoDoanhThu
        let tenCheDo = cheDo.tieuDe
        let ptTarget = KhoDuLieu.dungChung.caiDat.phanTramTarget(cho: cheDo)

        var cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "🎚️ Target hiển thị: \(Int(ptTarget))%") { [weak self] in
                self?.moDieuChinhPhanTramTarget()
            },
            MucChonDMX(tieuDe: "🎯 Tùy chỉnh target các môn thi đua") { [weak self] in
                self?.moDieuChinhTargetMonThiDua()
            }
        ]
        if cheDo == .realtime {
            cacMuc.append(MucChonDMX(tieuDe: "📥 Nhập tất cả ảnh \(tenCheDo)") { [weak self] in
                self?.moChonAnh(cheDo: .tatCaAnhTheoTab(cheDo), gioiHan: 0)
            })
            cacMuc.append(MucChonDMX(tieuDe: "📷 Ảnh doanh thu (Quy đổi)") { [weak self] in
                self?.moChonAnh(cheDo: .doanhThu(cheDo), gioiHan: 2)
            })
            cacMuc.append(MucChonDMX(tieuDe: "📋 Ảnh thi đua ngành hàng") { [weak self] in
                self?.moHuongDanQuetAnhThiDua(cheDo: cheDo)
            })
            cacMuc.append(MucChonDMX(tieuDe: "👥 Ảnh Bảng Doanh thu Nhân viên") { [weak self] in
                self?.moChonAnh(cheDo: .doanhThuNhanVien(.realtime), gioiHan: 0)
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "✏️ Nhập / Sửa tay Doanh thu & Lượt khách") { [weak self] in
            self?.moHopThoaiNhapDoanhThu()
        })
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(
            tieuDe: cheDo == .luyKe ? "Tùy chỉnh & Sửa tay \(tenCheDo)" : "Nhập dữ liệu \(tenCheDo)",
            cacMuc: cacMuc
        )
    }

    func moDieuChinhPhanTramTarget() {
        let cheDo = cheDoDoanhThu
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let goc = cheDo == .luyKe ? dl.doanhThu : dl.doanhThuRealtime
        let vc = ManHinhDieuChinhTarget(
            cheDo: cheDo,
            phanTram: KhoDuLieu.dungChung.caiDat.phanTramTarget(cho: cheDo),
            targetGoc: goc
        )
        vc.khiLuu = { [weak self] phanTram in
            guard let self else { return }
            var cd = KhoDuLieu.dungChung.caiDat
            if cheDo == .luyKe { cd.phanTramTargetLuyKe = phanTram }
            else { cd.phanTramTargetRealtime = phanTram }
            KhoDuLieu.dungChung.luuCaiDat(cd)
            NotificationCenter.default.post(name: .yeuCauTaoLaiAnhBaoCaoBot, object: nil)
            self.napDuLieu()
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController { sheet.detents = [.medium()] }
        present(nav, animated: true)
    }

    func moDieuChinhTargetMonThiDua() {
        let cheDo = cheDoDoanhThu
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let danhSach = dl.danhSachThiDua(theo: cheDo)
        guard !danhSach.isEmpty else {
            let hop = UIAlertController(
                title: "Chưa có môn thi đua",
                message: "Hãy quét hoặc nhập bảng thi đua trước khi điều chỉnh target.",
                preferredStyle: .alert
            )
            hop.addAction(UIAlertAction(title: "Đóng", style: .default))
            present(hop, animated: true)
            return
        }

        let vc = ManHinhDieuChinhTargetThiDua(cheDo: cheDo, danhSach: danhSach)
        vc.khiLuu = { [weak self] tyLeTheoId in
            guard let self else { return }
            var duLieu = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
            var danhSachMoi = duLieu.danhSachThiDua(theo: cheDo)
            for index in danhSachMoi.indices {
                guard let tyLe = tyLeTheoId[danhSachMoi[index].id] else { continue }
                let tyLeHopLe = min(200, max(50, tyLe))
                let goc = danhSachMoi[index].targetGocHieuLuc
                danhSachMoi[index].targetGoc = goc
                danhSachMoi[index].phanTramDieuChinhTarget = tyLeHopLe
                danhSachMoi[index].target = goc * (tyLeHopLe / 100.0)
                // Target đã đổi nên các tỷ lệ OCR cũ không còn đúng; để model tự tính lại.
                danhSachMoi[index].phanTramHTGoc = nil
                danhSachMoi[index].phanTramDuBaoGoc = nil
            }
            duLieu.ganDanhSachThiDua(danhSachMoi, theo: cheDo)
            KhoDuLieu.dungChung.luu(duLieu)
            self.dsThiDuaDaNapUI = nil
            self.khoaCumChiSoDaNapUI = ""
            NotificationCenter.default.post(name: .yeuCauTaoLaiAnhBaoCaoBot, object: nil)
            self.napDuLieu()
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController { sheet.detents = [.large()] }
        present(nav, animated: true)
    }

    func moHopThoaiNhapDoanhThu() {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let dt = (cheDoDoanhThu == .luyKe) ? dl.doanhThu : dl.doanhThuRealtime
        let tenCheDo = cheDoDoanhThu.tieuDe

        let hop = UIAlertController(
            title: "Số liệu Doanh thu (\(tenCheDo))",
            message: "Nhập Doanh thu quy đổi, Target quy đổi và Lượt khách:",
            preferredStyle: .alert
        )
        hop.addTextField { tf in
            tf.placeholder = "Doanh thu quy đổi (VD: 15199)"
            tf.keyboardType = .decimalPad
            if dt.doanhThuQuyDoi > 0 { tf.text = String(dt.doanhThuQuyDoi) }
        }
        hop.addTextField { tf in
            tf.placeholder = "Target quy đổi (VD: 14957)"
            tf.keyboardType = .decimalPad
            if dt.targetQuyDoi > 0 { tf.text = String(dt.targetQuyDoi) }
        }
        hop.addTextField { tf in
            tf.placeholder = "Lượt khách (từ ô TLPVTC, VD: 19149)"
            tf.keyboardType = .numberPad
            if dt.luotKhach > 0 { tf.text = String(Int(dt.luotKhach)) }
        }

        hop.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
            guard let self = self, let tfs = hop.textFields, tfs.count >= 3 else { return }
            var moi = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
            let nhap = ThongTinDoanhThu(
                doanhThuQuyDoi: self.docSoTuO(tfs[0].text),
                targetQuyDoi: self.docSoTuO(tfs[1].text),
                luotKhach: self.docSoTuO(tfs[2].text)
            )
            if self.cheDoDoanhThu == .luyKe {
                moi.doanhThu = moi.doanhThu.gop(voi: nhap, laRealtime: false)
            } else {
                moi.doanhThuRealtime = moi.doanhThuRealtime.gop(voi: nhap, laRealtime: true)
            }
            KhoDuLieu.dungChung.luu(moi)
            self.napDuLieu()
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hop, animated: true)
    }

    func moMenuRealtimeChoNgay(_ item: DuLieuRealtimeNgayTrongThang) {
        let ngayStr = TienIchNgay.hienThiNgay.string(from: item.ngay)
        var cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "📷 Chọn ảnh Realtime ngày \(ngayStr)") { [weak self] in
                guard let self = self else { return }
                self.ngayHienTai = item.ngay
                self.napDuLieu()
                self.moChonAnh(cheDo: .doanhThu(.realtime), gioiHan: 2)
            },
            MucChonDMX(tieuDe: "✏️ Nhập / Sửa tay Realtime ngày \(ngayStr)") { [weak self] in
                guard let self = self else { return }
                self.ngayHienTai = item.ngay
                self.cheDoDoanhThu = .realtime
                self.napDuLieu()
                self.moHopThoaiNhapDoanhThu()
            }
        ]
        if item.coDuLieu {
            cacMuc.append(MucChonDMX(tieuDe: "🗑️ Xoá Realtime ngày \(ngayStr)", kieu: .nguyHiem) { [weak self] in
                guard let self = self else { return }
                var dl = KhoDuLieu.dungChung.duLieu(cho: item.ngay)
                dl.doanhThuRealtime = ThongTinDoanhThu()
                KhoDuLieu.dungChung.luu(dl)
                self.napDuLieu()
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(
            tieuDe: ngayStr,
            thongDiep: item.coDuLieu
                ? "DT Quy đổi: \(item.doanhThuQuyDoi.chuoiSoVN)"
                : nil,
            cacMuc: cacMuc
        )
    }

    func docSoTuO(_ text: String?) -> Double {
        let s = (text ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        return Double(s) ?? 0
    }

    // MARK: - Chọn ảnh từ Thư viện Ảnh hoặc Nhập ảnh từ Tệp (Files) & Quét dữ liệu

    func moChonAnh(cheDo: CheDoQuetAnh, gioiHan: Int, nguon: NguonChonAnh? = nil) {
        cheDoQuet = cheDo
        if let nguon {
            switch nguon {
            case .thuVienAnh:
                moThuVienAnh(cheDo: cheDo, gioiHan: gioiHan)
            case .tepTin:
                moChonTepAnh(cheDo: cheDo, gioiHan: gioiHan)
            }
            return
        }

        hienMenuChon(
            tieuDe: "Chọn nguồn nhập ảnh",
            cacMuc: [
                MucChonDMX(tieuDe: "🖼️ Chọn ảnh từ Thư viện Ảnh") { [weak self] in
                    self?.moThuVienAnh(cheDo: cheDo, gioiHan: gioiHan)
                },
                MucChonDMX(tieuDe: "📁 Nhập ảnh từ Tệp (Files)") { [weak self] in
                    self?.moChonTepAnh(cheDo: cheDo, gioiHan: gioiHan)
                },
                MucChonDMX(tieuDe: "Đóng", kieu: .huy)
            ]
        )
    }

    func moThuVienAnh(cheDo: CheDoQuetAnh, gioiHan: Int) {
        cheDoQuet = cheDo
        URLCache.shared.removeAllCachedResponses()
        var cauHinh = PHPickerConfiguration()
        cauHinh.filter = .images
        cauHinh.preferredAssetRepresentationMode = .current
        cauHinh.selectionLimit = (gioiHan <= 0 || gioiHan == 10) ? 30 : max(gioiHan, 30)
        if #available(iOS 15.0, *) {
            cauHinh.selection = .ordered
        }
        let picker = PHPickerViewController(configuration: cauHinh)
        picker.delegate = self
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if let dangHien = self.presentedViewController {
                dangHien.dismiss(animated: false) { [weak self] in
                    self?.present(picker, animated: true)
                }
            } else {
                self.present(picker, animated: true)
            }
        }
    }

    /// Giải mã ảnh từ Data với ImageIO + autoreleasepool (giới hạn cạnh tối đa 2200px) để chống tràn RAM khi chọn nhiều ảnh
    static func giaiMaAnhAnToan(tu data: Data, maxPixel: CGFloat = 2200) -> UIImage? {
        autoreleasepool {
            guard let src = CGImageSourceCreateWithData(data as CFData, nil) else {
                return UIImage(data: data)
            }
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel
            ]
            if let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
                return UIImage(cgImage: cg)
            }
            return UIImage(data: data)
        }
    }

    func moChonTepAnh(cheDo: CheDoQuetAnh, gioiHan: Int) {
        cheDoQuet = cheDo
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.image], asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = (gioiHan != 1)
        present(picker, animated: true)
    }

    func xuLyDanhSachAnhDaChon(_ cacAnh: [UIImage], theo cheDo: CheDoQuetAnh) {
        guard !cacAnh.isEmpty else { return }
        switch cheDo {
        case .doanhThu(let loaiDT):
            self.xuLyQuetDoanhThu(cacAnh, loai: loaiDT)
        case .thiDua(let loaiTD):
            self.xuLyQuetThiDua(cacAnh, loai: loaiTD)
        case .thiDuaNhanVien(let loaiTDNV):
            self.xuLyQuetThiDuaNhanVien(cacAnh, loai: loaiTDNV)
        case .doanhThuNhanVien(let loaiNV):
            self.xuLyQuetDoanhThuNhanVien(cacAnh, loai: loaiNV)
        case .gioCongNhanVien(let loaiGC):
            self.xuLyQuetGioCongNhanVien(cacAnh, loai: loaiGC)
        case .tatCaAnhTheoTab(let cheDoTab):
            self.xuLyQuetTatCaAnhTheoTab(cacAnh, cheDoTab: cheDoTab)
        }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        controller.dismiss(animated: true)
        guard !urls.isEmpty else { return }
        let cheDo = cheDoQuet

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var cacAnh: [UIImage] = []
            for url in urls {
                let daMoQuyen = url.startAccessingSecurityScopedResource()
                defer {
                    if daMoQuyen { url.stopAccessingSecurityScopedResource() }
                }
                if let data = try? Data(contentsOf: url), let img = UIImage(data: data) {
                    cacAnh.append(img)
                } else if let img = UIImage(contentsOfFile: url.path) {
                    cacAnh.append(img)
                }
            }
            DispatchQueue.main.async {
                guard let self = self, !cacAnh.isEmpty else { return }
                self.xuLyDanhSachAnhDaChon(cacAnh, theo: cheDo)
            }
        }
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        controller.dismiss(animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !results.isEmpty else { return }

        let cheDo = cheDoQuet
        // Đọc tuần tự từng ảnh qua ImageIO + autoreleasepool để tránh nổ RAM (Jetsam crash) khi chọn nhiều ảnh
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var cacAnh: [UIImage] = []
            cacAnh.reserveCapacity(results.count)
            for r in results {
                let provider = r.itemProvider
                let sem = DispatchSemaphore(value: 0)
                var anhNhan: UIImage?
                if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                    provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                        if let data = data {
                            anhNhan = Self.giaiMaAnhAnToan(tu: data)
                        }
                        sem.signal()
                    }
                    _ = sem.wait(timeout: .now() + 15)
                }
                if anhNhan == nil && provider.canLoadObject(ofClass: UIImage.self) {
                    let sem2 = DispatchSemaphore(value: 0)
                    provider.loadObject(ofClass: UIImage.self) { obj, _ in
                        anhNhan = obj as? UIImage
                        sem2.signal()
                    }
                    _ = sem2.wait(timeout: .now() + 15)
                }
                if let img = anhNhan {
                    cacAnh.append(img)
                }
            }
            DispatchQueue.main.async { [weak self] in
                guard let self = self, !cacAnh.isEmpty else { return }
                self.xuLyDanhSachAnhDaChon(cacAnh, theo: cheDo)
            }
        }
    }

    func xuLyQuetTatCaAnhTheoTab(_ cacAnh: [UIImage], cheDoTab: LoaiCheDoDoanhThu) {
        let tenCheDo = cheDoTab.tieuDe
        let cd = KhoDuLieu.dungChung.caiDat

        if cd.quetAnhQuaVPS && DichVuDongBo.dungChung.daDangNhap {
            hienTienTrinh("☁️ Đang gửi \(cacAnh.count) ảnh gốc lên VPS (\(tenCheDo))...")
            DichVuDongBo.dungChung.guiPhienQuetAnhLenVPS(
                cacAnh: cacAnh,
                ngay: ngayHienTai,
                cheDo: cheDoTab,
                apiKeys: cd.danhSachKeyNguoiDungNhap,
                preferredModel: cd.geminiModel,
                tienTrinh: { [weak self] tt in
                    self?.nhanTienTrinh.text = tt
                },
                hoanTat: { [weak self] kq in
                    guard let self = self else { return }
                    self.anTienTrinh()
                    switch kq {
                    case .success:
                        let tb = UIAlertController(
                            title: "☁️ Đã gửi \(cacAnh.count) ảnh gốc lên VPS",
                            message: "VPS đang dùng API Key của tài khoản bạn để quét ngầm cho mục \(tenCheDo).\n\nBạn có thể tắt màn hình hoặc làm việc khác — khi quét xong app sẽ tự động cập nhật số liệu và hiện thông báo.",
                            preferredStyle: .alert
                        )
                        tb.addAction(UIAlertAction(title: "Đã hiểu", style: .default))
                        self.present(tb, animated: true)
                        self.batDauTheoDoiKetQuaQuetVPS(soLanConLai: 30)
                    case .failure(let err):
                        let tb = UIAlertController(
                            title: "Chưa gửi được ảnh lên VPS",
                            message: err.localizedDescription,
                            preferredStyle: .alert
                        )
                        tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                        self.present(tb, animated: true)
                    }
                }
            )
            return
        }

        hienTienTrinh("Đang đọc & phân loại \(cacAnh.count) ảnh cho \(tenCheDo)...")
        DichVuDocAnh.dungChung.quetVaPhanLoaiTatCaAnh(
            danhSachAnh: cacAnh,
            ngay: ngayHienTai,
            cheDoDangChon: cheDoTab,
            tienTrinh: { [weak self] tt in
                self?.nhanTienTrinh.text = tt
            },
            hoanTat: { [weak self] kq in
                guard let self = self else { return }
                self.anTienTrinh()

                guard kq.coDuLieu else {
                    let loi = DichVuDocAnh.dungChung.loiGeminiGanNhat
                    let tb = UIAlertController(
                        title: loi != nil ? "Quét Gemini thất bại" : "Chưa nhận diện được dữ liệu",
                        message: loi ?? "Không tìm thấy bảng Doanh thu, Thi đua hay Nhân viên hợp lệ trong các ảnh vừa chọn.",
                        preferredStyle: .alert
                    )
                    tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                    self.present(tb, animated: true)
                    return
                }

                self.apDungKetQuaQuetTatCaAnh(kq, ngay: self.ngayHienTai, cheDoTab: cheDoTab)
            }
        )
    }

    private func apDungKetQuaQuetTatCaAnh(
        _ kq: KetQuaQuetTatCaAnh,
        ngay: Date,
        cheDoTab: LoaiCheDoDoanhThu,
        tieuDePopup: String? = nil,
        dongMoDau: String? = nil
    ) {
        var cacNhomCanNap: [(LoaiCheDoDoanhThu, KetQuaQuetTatCaAnh)] = []
        if !kq.ketQuaPhanLoaiTheoCheDo.isEmpty {
            for cheDoMuc in [LoaiCheDoDoanhThu.luyKe, .realtime] {
                if let kqMuc = kq.ketQuaPhanLoaiTheoCheDo[cheDoMuc], kqMuc.coDuLieu {
                    cacNhomCanNap.append((cheDoMuc, kqMuc))
                }
            }
        }
        if cacNhomCanNap.isEmpty {
            cacNhomCanNap = [(kq.cheDoAnhNhanDien ?? cheDoTab, kq)]
        }

        var dl = KhoDuLieu.dungChung.duLieu(cho: ngay)
        var cacMucDaDien: [String] = []
        if let dongMoDau, !dongMoDau.isEmpty {
            cacMucDaDien.append(dongMoDau)
        }

        let coNhieuCheDo = cacNhomCanNap.count > 1
        for (cheDoMuc, kqMuc) in cacNhomCanNap {
            let tenCheDo = cheDoMuc.tieuDe
            let laRT = (cheDoMuc == .realtime)
            if coNhieuCheDo {
                cacMucDaDien.append("— \(tenCheDo.uppercased()) —")
            }

            if let dt = kqMuc.doanhThu, dt.coDuLieu {
                if laRT {
                    dl.doanhThuRealtime = dl.doanhThuRealtime.gop(voi: dt, laRealtime: true)
                    cacMucDaDien.append("• Doanh thu Realtime (\(kqMuc.soAnhDoanhThu) ảnh): QĐ \(dl.doanhThuRealtime.doanhThuQuyDoi.chuoiSoGonVN) | HT \(dl.doanhThuRealtime.phanTramHTQDDuKienHienThi.chuoiPhanTram)")
                } else {
                    dl.doanhThu = dl.doanhThu.gop(voi: dt, laRealtime: false)
                    cacMucDaDien.append("• Doanh thu Lũy kế (\(kqMuc.soAnhDoanhThu) ảnh): QĐ \(dl.doanhThu.doanhThuQuyDoi.chuoiSoGonVN) | HT \(dl.doanhThu.phanTramHTQDDuKienHienThi.chuoiPhanTram)")
                }
            }

            if !kqMuc.danhSachThiDua.isEmpty {
                let gop = KhoDuLieu.gopDanhSachThiDua(cu: [], moi: kqMuc.danhSachThiDua)
                dl.ganDanhSachThiDua(gop, theo: cheDoMuc)
                KhoDuLieu.dungChung.dongBoThiDuaNhanVienTheoDanhSachMon(vao: &dl, cheDo: cheDoMuc)
                var cd = KhoDuLieu.dungChung.caiDat
                let dangTheoDoi = cd.khoaMonTheoDoi(cho: cheDoMuc)
                if !dangTheoDoi.isEmpty && dangTheoDoi != [CaiDatDMX.khoaKhongChonMonThiDua] {
                    cd.ganKhoaMonTheoDoi([], cho: cheDoMuc)
                    KhoDuLieu.dungChung.luuCaiDat(cd)
                }
                cacMucDaDien.append("• Thi đua \(tenCheDo) (\(kqMuc.soAnhThiDua) ảnh): \(gop.count) ngành hàng (danh sách mới)")
            }

            if !kqMuc.doanhThuNhanVien.isEmpty {
                let dsQuanLy = KhoDuLieu.dungChung.caiDat.danhSachNhanVien
                var mapDTNV: [String: DoanhThuNhanVienItem] = [:]
                if kqMuc.doanhThuNhanVien.count < max(15, dsQuanLy.count - 1) {
                    for item in KhoDuLieu.locSachDanhSachDTNV(dl.doanhThuNhanVien(theo: cheDoMuc)) {
                        let ma = KhoDuLieu.chuanHoaMaNV(item.maNV)
                        if !ma.isEmpty { mapDTNV[ma] = item }
                    }
                }
                var daQuetTrongDot = Set<String>()
                for item in kqMuc.doanhThuNhanVien {
                    let ma: String
                    let ten: String
                    if !dsQuanLy.isEmpty {
                        guard let nvKhop = KhoDuLieu.khopNhanVienQuetVoiQuanLy(maQuet: item.maNV, tenQuet: item.hoTen, dsQuanLy: dsQuanLy) else { continue }
                        ma = nvKhop.maNV
                        ten = nvKhop.hoTen
                    } else {
                        ma = KhoDuLieu.chuanHoaMaNV(item.maNV)
                        ten = item.hoTen
                    }
                    guard !ma.isEmpty else { continue }
                    var capNhat = item
                    capNhat.maNV = ma
                    capNhat.hoTen = ten
                    if daQuetTrongDot.contains(ma), let daCo = mapDTNV[ma] {
                        let daCoSo = abs(daCo.doanhThuQD) > 0.001 || abs(daCo.soLuong) > 0.001 || abs(daCo.phanTramQuyDoi) > 0.01
                        let moiCoSo = abs(capNhat.doanhThuQD) > 0.001 || abs(capNhat.soLuong) > 0.001 || abs(capNhat.phanTramQuyDoi) > 0.01
                        if daCoSo && !moiCoSo { continue }
                        if abs(daCo.doanhThuQD) > abs(capNhat.doanhThuQD) && abs(daCo.phanTramQuyDoi) >= abs(capNhat.phanTramQuyDoi) {
                            continue
                        }
                    }
                    if let cu = mapDTNV[ma] {
                        if capNhat.gioCong <= 0.0001 && cu.gioCong > 0.0001 { capNhat.gioCong = cu.gioCong }
                        if capNhat.gioCongHoTro <= 0.0001 && cu.gioCongHoTro > 0.0001 { capNhat.gioCongHoTro = cu.gioCongHoTro }
                    }
                    daQuetTrongDot.insert(ma)
                    mapDTNV[ma] = capNhat
                    if cheDoMuc == .luyKe {
                        var skNV = dl.sucKhoeBoSungNhanVien[ma] ?? DuLieuSucKhoeBoSungNV()
                        skNV.doanhThuQDSucKhoe = capNhat.doanhThuQD
                        skNV.soLuotBillBanHang = capNhat.soLuong
                        skNV.phanTramQuyDoi = capNhat.phanTramQuyDoi
                        if capNhat.gioCong > 0.0001 { skNV.gioCongTaiST = capNhat.gioCong }
                        if capNhat.gioCongHoTro > 0.0001 { skNV.gioCongHoTroSTKhac = capNhat.gioCongHoTro }
                        dl.sucKhoeBoSungNhanVien[ma] = skNV
                    }
                }
                dl.ganDoanhThuNhanVien(Array(mapDTNV.values), theo: cheDoMuc)
                cacMucDaDien.append("• Doanh thu Nhân viên \(tenCheDo) (\(kqMuc.soAnhDoanhThuNV) ảnh): \(mapDTNV.count) NV (Đã thay thế dữ liệu cũ)")
            }

            if !kqMuc.gioCongNhanVien.isEmpty {
                let soNVGC = KhoDuLieu.dungChung.apDungGioCongNhanVienQuetDuoc(
                    kqMuc.gioCongNhanVien,
                    vao: &dl,
                    ngay: ngay,
                    cheDo: cheDoMuc
                )
                cacMucDaDien.append("• Giờ công Nhân viên \(tenCheDo) (\(max(1, kqMuc.soAnhGioCongNV)) ảnh): \(soNVGC) NV (Giờ công tại ST & Hỗ trợ ST khác)")
            }

            if !kqMuc.thiDuaNhanVien.isEmpty {
                KhoDuLieu.dungChung.boSungDanhSachThiDuaTuKhoiNhanVien(
                    mangKhoiNV: kqMuc.thiDuaNhanVien,
                    vao: &dl,
                    cheDo: cheDoMuc
                )
                let bangNVMoi = KhoDuLieu.dungChung.gopKetQuaThiDuaNhanVien(
                    hienTai: dl.thiDuaNhanVien(theo: cheDoMuc),
                    mangKhoiNV: kqMuc.thiDuaNhanVien,
                    ngay: ngay,
                    cheDo: cheDoMuc
                )
                dl.ganThiDuaNhanVien(bangNVMoi, theo: cheDoMuc)
                let soMonDuyNhat = Set(kqMuc.thiDuaNhanVien.map { KhoDuLieu.chuanHoaKhoaSoSanh($0.tenNganhHang) }).count
                cacMucDaDien.append("• Thi đua Nhân viên \(tenCheDo) (\(kqMuc.soAnhThiDuaNV) ảnh): \(soMonDuyNhat) chương trình")
            }

            if !kqMuc.sucKhoeNhanVien.isEmpty {
                KhoDuLieu.dungChung.apDungSucKhoeNhanVienQuetDuoc(
                    kqMuc.sucKhoeNhanVien,
                    vao: &dl,
                    ngay: ngay,
                    cheDo: cheDoMuc
                )
                cacMucDaDien.append("• Sức khỏe & Thi đua cá nhân NV (\(kqMuc.soAnhSucKhoeNV) ảnh): \(kqMuc.sucKhoeNhanVien.count) NV (Đủ 6 mục Doanh thu, 3 mục Năng suất & các môn Thi đua)")
            }

            if !kqMuc.capNhatLuc.isEmpty { dl.capNhatLuc = kqMuc.capNhatLuc }
            if !kqMuc.thongTinDonVi.isEmpty { dl.thongTinDonVi = kqMuc.thongTinDonVi }
        }

        KhoDuLieu.dungChung.luu(dl)
        self.napDuLieu()

        let tieuDeMacDinh: String = {
            if cacNhomCanNap.count > 1 {
                return "✅ Đã nạp Lũy kế & Realtime"
            }
            let tenCheDo = (cacNhomCanNap.first?.0 ?? cheDoTab).tieuDe
            return "✅ Đã nạp vào phần \(tenCheDo)"
        }()

        let tb = UIAlertController(
            title: tieuDePopup ?? tieuDeMacDinh,
            message: cacMucDaDien.joined(separator: "\n"),
            preferredStyle: .alert
        )
        tb.addAction(UIAlertAction(title: "Hoàn tất", style: .default))
        if self.presentedViewController == nil {
            self.present(tb, animated: true)
        } else {
            self.presentedViewController?.dismiss(animated: false) {
                self.present(tb, animated: true)
            }
        }
    }

    func batDauTheoDoiKetQuaQuetVPS(soLanConLai: Int) {
        guard soLanConLai > 0, DichVuDongBo.dungChung.daDangNhap else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            guard let self else { return }
            self.kiemTraVaHienPopupKetQuaQuetVPS { daNhanKetQua, soDangCho in
                if !daNhanKetQua && soDangCho > 0 {
                    self.batDauTheoDoiKetQuaQuetVPS(soLanConLai: soLanConLai - 1)
                }
            }
        }
    }

    func kiemTraVaHienPopupKetQuaQuetVPS(hoanTat: ((Bool, Int) -> Void)? = nil) {
        guard DichVuDongBo.dungChung.daDangNhap else {
            hoanTat?(false, 0)
            return
        }
        DichVuDongBo.dungChung.kiemTraKetQuaQuetVPSChuaXem { [weak self] job, pendingCount in
            guard let self else {
                hoanTat?(false, pendingCount)
                return
            }
            guard let job else {
                hoanTat?(false, pendingCount)
                return
            }
            DichVuDongBo.dungChung.xacNhanDaXemKetQuaVPS(jobId: job.id)

            if job.status == "error" {
                let tb = UIAlertController(
                    title: "⚠️ Quét ảnh trên VPS chưa thành công",
                    message: [job.tom_tat, job.loi].filter { !$0.isEmpty }.joined(separator: "\n"),
                    preferredStyle: .alert
                )
                tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                if self.presentedViewController == nil {
                    self.present(tb, animated: true)
                }
                hoanTat?(true, pendingCount)
                return
            }

            let cheDoJob: LoaiCheDoDoanhThu = (job.che_do == "realtime") ? .realtime : .luyKe
            let ngayJob = TienIchNgay.khoa.date(from: job.ngay) ?? self.ngayHienTai
            if let data = job.ket_qua_json.data(using: .utf8),
               let rawJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let kq = DichVuQuetAnhGemini.dungChung.chuyenKetQuaTuJsonVPS(rawJson, cheDo: cheDoJob)
                if kq.coDuLieu {
                    self.apDungKetQuaQuetTatCaAnh(
                        kq,
                        ngay: ngayJob,
                        cheDoTab: cheDoJob,
                        tieuDePopup: "✅ Kết quả quét ảnh từ VPS",
                        dongMoDau: "Đã hoàn tất quét ngầm \(job.so_anh) ảnh ngày \(TienIchNgay.hienThiNgay.string(from: ngayJob)):"
                    )
                    hoanTat?(true, pendingCount)
                    return
                }
            }

            let tb = UIAlertController(
                title: "✅ Thông báo quét ảnh từ VPS",
                message: job.tom_tat.isEmpty ? "Phiên quét trên VPS đã hoàn tất." : job.tom_tat,
                preferredStyle: .alert
            )
            tb.addAction(UIAlertAction(title: "Hoàn tất", style: .default))
            if self.presentedViewController == nil {
                self.present(tb, animated: true)
            }
            hoanTat?(true, pendingCount)
        }
    }

    func xuLyQuetGioCongNhanVien(_ cacAnh: [UIImage], loai: LoaiCheDoDoanhThu) {
        let tenCheDo = loai.tieuDe
        hienTienTrinh("Đang đọc \(cacAnh.count) ảnh Bảng Giờ công Nhân viên (\(tenCheDo))...")
        DichVuDocAnh.dungChung.quetAnhGioCongNhanVien(
            danhSachAnh: cacAnh,
            cheDo: loai,
            tienTrinh: { [weak self] tt in
                self?.nhanTienTrinh.text = tt
            },
            hoanTat: { [weak self] dsQuet in
                guard let self = self else { return }
                self.anTienTrinh()
                guard !dsQuet.isEmpty else {
                    let loi = DichVuDocAnh.dungChung.loiGeminiGanNhat
                    let tb = UIAlertController(
                        title: loi != nil ? "Quét Gemini thất bại" : "Chưa đọc được dữ liệu Giờ công NV",
                        message: loi ?? "Hãy chọn ảnh Bảng Giờ công Nhân viên (có 3 cột: NHÂN VIÊN | GIỜ CÔNG TẠI ST LÀM VIỆC | GIỜ CÔNG HỖ TRỢ ST KHÁC) rồi thử lại.",
                        preferredStyle: .alert
                    )
                    tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                    self.present(tb, animated: true)
                    return
                }

                var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                let soNVCapNhat = KhoDuLieu.dungChung.apDungGioCongNhanVienQuetDuoc(
                    dsQuet,
                    vao: &dl,
                    ngay: self.ngayHienTai,
                    cheDo: loai
                )
                KhoDuLieu.dungChung.luu(dl)
                self.napDuLieu()

                let tongGCTaiST = dsQuet.reduce(0.0) { $0 + $1.gioCong }
                let tongGCHoTro = dsQuet.reduce(0.0) { $0 + $1.gioCongHoTro }
                let tb = UIAlertController(
                    title: "✅ Đã nhập Giờ công Nhân viên (\(tenCheDo))",
                    message: "Đã cập nhật Giờ công tại ST làm việc (Tổng: \(tongGCTaiST.chuoiSoMotLeVN)h) & Giờ công hỗ trợ ST khác (Tổng: \(tongGCHoTro.chuoiSoMotLeVN)h) cho \(soNVCapNhat) nhân viên. Số liệu đã hiển thị trên Bảng xếp hạng và Bảng chi tiết nhân viên.",
                    preferredStyle: .alert
                )
                tb.addAction(UIAlertAction(title: "Hoàn tất", style: .default))
                self.present(tb, animated: true)
            }
        )
    }

    func xuLyQuetThiDua(_ cacAnh: [UIImage], loai: LoaiCheDoDoanhThu) {
        cheDoDoanhThu = loai
        let tenCheDo = loai.tieuDe
        let laRT = (loai == .realtime)
        let dlHienTai = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let dsHienCo = thayTheBangThiDuaKhiQuet ? [] : dlHienTai.danhSachThiDua(theo: loai)
        hienTienTrinh("Đang đọc \(cacAnh.count) ảnh Thi đua (\(tenCheDo))...")
        DichVuDocAnh.dungChung.quetAnhThiDua(
            danhSachAnh: cacAnh,
            danhSachHienCo: dsHienCo,
            laRealtime: laRT,
            tienTrinh: { [weak self] tt in
                self?.nhanTienTrinh.text = tt
            },
            hoanTat: { [weak self] kq in
                guard let self = self else { return }
                self.anTienTrinh()
                let coDuLieuThiDua = !kq.danhSach.isEmpty || !kq.thiDuaNhanVien.isEmpty || (kq.doanhThuQuetDuoc?.coDuLieu ?? false) || !kq.sucKhoeNhanVien.isEmpty
                guard coDuLieuThiDua else {
                    self.thayTheBangThiDuaKhiQuet = true
                    let loi = DichVuDocAnh.dungChung.loiGeminiGanNhat
                    let tb = UIAlertController(
                        title: loi != nil ? "Quét Gemini thất bại" : "Chưa đọc được bảng Thi đua",
                        message: loi ?? "Gemini không tìm thấy bảng số liệu Thi đua hợp lệ trong ảnh vừa chọn.",
                        preferredStyle: .alert
                    )
                    tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                    self.present(tb, animated: true)
                    return
                }
                var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                if let dtMoi = kq.doanhThuQuetDuoc, dtMoi.coDuLieu {
                    if laRT {
                        dl.doanhThuRealtime = dl.doanhThuRealtime.gop(voi: dtMoi, laRealtime: true)
                    } else {
                        dl.doanhThu = dl.doanhThu.gop(voi: dtMoi, laRealtime: false)
                    }
                }
                let dangThayThe = self.thayTheBangThiDuaKhiQuet
                if !kq.danhSach.isEmpty {
                    let cu = dangThayThe ? [] : dl.danhSachThiDua(theo: loai)
                    let gop = KhoDuLieu.gopDanhSachThiDua(cu: cu, moi: kq.danhSach)
                    dl.ganDanhSachThiDua(gop, theo: loai)
                    if dangThayThe {
                        KhoDuLieu.dungChung.dongBoThiDuaNhanVienTheoDanhSachMon(vao: &dl, cheDo: loai)
                    }
                    var cd = KhoDuLieu.dungChung.caiDat
                    let dangTheoDoi = cd.khoaMonTheoDoi(cho: loai)
                    if !dangTheoDoi.isEmpty && dangTheoDoi != [CaiDatDMX.khoaKhongChonMonThiDua] {
                        cd.ganKhoaMonTheoDoi([], cho: loai)
                        KhoDuLieu.dungChung.luuCaiDat(cd)
                    }
                }
                self.thayTheBangThiDuaKhiQuet = true
                if !kq.thiDuaNhanVien.isEmpty {
                    KhoDuLieu.dungChung.boSungDanhSachThiDuaTuKhoiNhanVien(
                        mangKhoiNV: kq.thiDuaNhanVien,
                        vao: &dl,
                        cheDo: loai
                    )
                    let bangNVMoi = KhoDuLieu.dungChung.gopKetQuaThiDuaNhanVien(
                        hienTai: dl.thiDuaNhanVien(theo: loai),
                        mangKhoiNV: kq.thiDuaNhanVien,
                        ngay: self.ngayHienTai,
                        cheDo: loai
                    )
                    dl.ganThiDuaNhanVien(bangNVMoi, theo: loai)
                }
                if !kq.sucKhoeNhanVien.isEmpty {
                    KhoDuLieu.dungChung.apDungSucKhoeNhanVienQuetDuoc(
                        kq.sucKhoeNhanVien,
                        vao: &dl,
                        ngay: self.ngayHienTai,
                        cheDo: loai
                    )
                }
                dl.capNhatLuc = kq.capNhatLuc
                if !kq.thongTinDonVi.isEmpty { dl.thongTinDonVi = kq.thongTinDonVi }
                KhoDuLieu.dungChung.luu(dl)
                self.napDuLieu()
            }
        )
    }

    func xuLyQuetThiDuaNhanVien(_ cacAnh: [UIImage], loai: LoaiCheDoDoanhThu) {
        let tenCheDo = loai.tieuDe
        hienTienTrinh("Đang đọc \(cacAnh.count) ảnh Thi đua / Sức khỏe Nhân viên (\(tenCheDo))...")
        var skQuetDuoc: [String: DuLieuSucKhoeBoSungNV] = [:]
        DichVuDocAnh.dungChung.quetAnhThiDuaNhanVien(
            danhSachAnh: cacAnh,
            tenNganhGoiY: nil,
            tienTrinh: { [weak self] tt in
                self?.nhanTienTrinh.text = tt
            },
            hoanTatSucKhoe: { bangSK in
                skQuetDuoc = bangSK
            },
            hoanTat: { [weak self] cacKhoi in
                guard let self = self else { return }
                self.anTienTrinh()
                guard !cacKhoi.isEmpty || !skQuetDuoc.isEmpty else {
                    let loi = DichVuDocAnh.dungChung.loiGeminiGanNhat
                    let tb = UIAlertController(
                        title: loi != nil ? "Quét Gemini thất bại" : "Chưa đọc được dữ liệu Thi đua NV",
                        message: loi ?? "Hãy chọn ảnh Phiếu Sức Khỏe / Thi Đua Cá Nhân Nhân Viên (27 điểm) hoặc bảng Thực hiện Thi đua Nhân viên rồi thử lại.",
                        preferredStyle: .alert
                    )
                    tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                    self.present(tb, animated: true)
                    return
                }

                var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                if !cacKhoi.isEmpty {
                    KhoDuLieu.dungChung.boSungDanhSachThiDuaTuKhoiNhanVien(
                        mangKhoiNV: cacKhoi,
                        vao: &dl,
                        cheDo: loai
                    )
                    let bangNVMoi = KhoDuLieu.dungChung.gopKetQuaThiDuaNhanVien(
                        hienTai: dl.thiDuaNhanVien(theo: loai),
                        mangKhoiNV: cacKhoi,
                        ngay: self.ngayHienTai,
                        cheDo: loai
                    )
                    dl.ganThiDuaNhanVien(bangNVMoi, theo: loai)
                }
                if !skQuetDuoc.isEmpty {
                    KhoDuLieu.dungChung.apDungSucKhoeNhanVienQuetDuoc(
                        skQuetDuoc,
                        vao: &dl,
                        ngay: self.ngayHienTai,
                        cheDo: loai
                    )
                }
                KhoDuLieu.dungChung.luu(dl)
                self.napDuLieu()
                let soMonDuyNhat = Set(cacKhoi.map { KhoDuLieu.chuanHoaKhoaSoSanh($0.tenNganhHang) }).count
                let tb = UIAlertController(
                    title: "✅ Đã nạp Thi đua Nhân viên (\(tenCheDo))",
                    message: "Đã cập nhật số Thực hiện & Target cá nhân của \(soMonDuyNhat) chương trình từ \(cacAnh.count) ảnh.",
                    preferredStyle: .alert
                )
                tb.addAction(UIAlertAction(title: "Hoàn tất", style: .default))
                self.present(tb, animated: true)
            }
        )
    }

    func xuLyQuetDoanhThuNhanVien(_ cacAnh: [UIImage], loai: LoaiCheDoDoanhThu) {
        xuLyQuetDoanhThuNhanVienCu(cacAnh, loai: loai)
    }

    func xuLyQuetDoanhThuNhanVienCu(_ cacAnh: [UIImage], loai: LoaiCheDoDoanhThu) {
        let tenCheDo = loai.tieuDe
        hienTienTrinh("Đang đọc \(cacAnh.count) ảnh Doanh thu Nhân viên (\(tenCheDo))...")
        var skQuetDuoc: [String: DuLieuSucKhoeBoSungNV] = [:]
        DichVuDocAnh.dungChung.quetAnhDoanhThuNhanVien(
            danhSachAnh: cacAnh,
            cheDo: loai,
            tienTrinh: { [weak self] tt in
                self?.nhanTienTrinh.text = tt
            },
            hoanTatSucKhoe: { bangSK in
                skQuetDuoc = bangSK
            },
            hoanTat: { [weak self] dsQuet in
                guard let self = self else { return }
                self.anTienTrinh()
                guard !dsQuet.isEmpty else {
                    let loi = DichVuDocAnh.dungChung.loiGeminiGanNhat
                    let tb = UIAlertController(
                        title: loi != nil ? "Quét Gemini thất bại" : "Chưa đọc được dòng nhân viên",
                        message: loi ?? "Hãy chụp rõ bảng Doanh thu hợp nhất theo Nhân viên rồi thử lại.",
                        preferredStyle: .alert
                    )
                    tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                    self.present(tb, animated: true)
                    return
                }

                var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                let chiLaAnhGioCong = dsQuet.allSatisfy {
                    abs($0.doanhThuQD) < 0.0001 && abs($0.soLuong) < 0.0001 && ($0.gioCong > 0.0001 || $0.gioCongHoTro > 0.0001)
                }
                if chiLaAnhGioCong {
                    let soNVGC = KhoDuLieu.dungChung.apDungGioCongNhanVienQuetDuoc(
                        dsQuet,
                        vao: &dl,
                        ngay: self.ngayHienTai,
                        cheDo: loai
                    )
                    KhoDuLieu.dungChung.luu(dl)
                    self.napDuLieu()
                    let tb = UIAlertController(
                        title: "✅ Đã nhập Giờ công Nhân viên (\(tenCheDo))",
                        message: "Đã cập nhật Giờ công tại ST làm việc & Giờ công hỗ trợ ST khác cho \(soNVGC) nhân viên.",
                        preferredStyle: .alert
                    )
                    tb.addAction(UIAlertAction(title: "Hoàn tất", style: .default))
                    self.present(tb, animated: true)
                    return
                }
                let dsQuanLy = KhoDuLieu.dungChung.caiDat.danhSachNhanVien
                var mapDTNV: [String: DoanhThuNhanVienItem] = [:]
                for item in KhoDuLieu.locSachDanhSachDTNV(dl.doanhThuNhanVien(theo: loai)) {
                    let ma = KhoDuLieu.chuanHoaMaNV(item.maNV)
                    if !ma.isEmpty { mapDTNV[ma] = item }
                }
                var daQuetTrongDot = Set<String>()
                for item in dsQuet {
                    let ma: String
                    let ten: String
                    if !dsQuanLy.isEmpty {
                        guard let nvKhop = KhoDuLieu.khopNhanVienQuetVoiQuanLy(maQuet: item.maNV, tenQuet: item.hoTen, dsQuanLy: dsQuanLy) else { continue }
                        ma = nvKhop.maNV
                        ten = nvKhop.hoTen
                    } else {
                        ma = KhoDuLieu.chuanHoaMaNV(item.maNV)
                        ten = item.hoTen
                    }
                    guard !ma.isEmpty else { continue }
                    var capNhat = item
                    capNhat.maNV = ma
                    capNhat.hoTen = ten
                    if let cu = mapDTNV[ma] {
                        if capNhat.gioCong <= 0.0001 && cu.gioCong > 0.0001 { capNhat.gioCong = cu.gioCong }
                        if capNhat.gioCongHoTro <= 0.0001 && cu.gioCongHoTro > 0.0001 { capNhat.gioCongHoTro = cu.gioCongHoTro }
                    }
                    if daQuetTrongDot.contains(ma), let daCo = mapDTNV[ma] {
                        let daCoSo = abs(daCo.doanhThuQD) > 0.001 || abs(daCo.soLuong) > 0.001 || abs(daCo.phanTramQuyDoi) > 0.01
                        let moiCoSo = abs(capNhat.doanhThuQD) > 0.001 || abs(capNhat.soLuong) > 0.001 || abs(capNhat.phanTramQuyDoi) > 0.01
                        if daCoSo && !moiCoSo { continue }
                        if abs(daCo.doanhThuQD) > abs(capNhat.doanhThuQD) && abs(daCo.phanTramQuyDoi) >= abs(capNhat.phanTramQuyDoi) {
                            continue
                        }
                    }
                    daQuetTrongDot.insert(ma)
                    mapDTNV[ma] = capNhat
                    if loai == .luyKe {
                        var skNV = dl.sucKhoeBoSungNhanVien[ma] ?? DuLieuSucKhoeBoSungNV()
                        skNV.doanhThuQDSucKhoe = capNhat.doanhThuQD
                        skNV.soLuotBillBanHang = capNhat.soLuong
                        if abs(capNhat.phanTramQuyDoi) > 0.0001 {
                            skNV.phanTramQuyDoi = capNhat.phanTramQuyDoi
                        }
                        if capNhat.gioCong > 0.0001 { skNV.gioCongTaiST = capNhat.gioCong }
                        if capNhat.gioCongHoTro > 0.0001 { skNV.gioCongHoTroSTKhac = capNhat.gioCongHoTro }
                        dl.sucKhoeBoSungNhanVien[ma] = skNV
                    }
                }
                dl.ganDoanhThuNhanVien(Array(mapDTNV.values), theo: loai)
                if !skQuetDuoc.isEmpty {
                    KhoDuLieu.dungChung.apDungSucKhoeNhanVienQuetDuoc(
                        skQuetDuoc,
                        vao: &dl,
                        ngay: self.ngayHienTai,
                        cheDo: loai
                    )
                }
                KhoDuLieu.dungChung.luu(dl)
                self.napDuLieu()
                let tb = UIAlertController(
                    title: "Đã nhập Doanh thu Nhân viên (\(tenCheDo))",
                    message: "Đã cập nhật doanh thu cho \(daQuetTrongDot.count) nhân viên và đồng bộ lên Bảng sức khỏe nhân viên.",
                    preferredStyle: .alert
                )
                tb.addAction(UIAlertAction(title: "Hoàn tất", style: .default))
                self.present(tb, animated: true)
            }
        )
    }

    func xuLyQuetDoanhThu(_ cacAnh: [UIImage], loai: LoaiCheDoDoanhThu) {
        let tenCheDo = loai.tieuDe
        let laRT = (loai == .realtime)
        hienTienTrinh("Đang đọc \(cacAnh.count) ảnh Doanh thu (\(tenCheDo))...")
        DichVuDocAnh.dungChung.quetAnhDoanhThu(
            danhSachAnh: cacAnh,
            laRealtime: laRT,
            tienTrinh: { [weak self] tt in
                self?.nhanTienTrinh.text = tt
            },
            hoanTat: { [weak self] dtMoi in
                guard let self = self else { return }
                self.anTienTrinh()

                if dtMoi.doanhThuThuc <= 0 && dtMoi.doanhThuQuyDoi <= 0 {
                    let loi = DichVuDocAnh.dungChung.loiGeminiGanNhat
                    let tb = UIAlertController(
                        title: loi != nil ? "Quét Gemini thất bại" : "Chưa đọc được số liệu Doanh thu",
                        message: loi ?? "Vui lòng chọn ảnh chụp màn hình Doanh thu quy đổi của phần \(tenCheDo).",
                        preferredStyle: .alert
                    )
                    tb.addAction(UIAlertAction(title: "Chọn lại ảnh", style: .default) { [weak self] _ in
                        self?.moChonAnh(cheDo: .doanhThu(loai), gioiHan: 2)
                    })
                    tb.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
                    self.present(tb, animated: true)
                    return
                }

                var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                if loai == .luyKe {
                    dl.doanhThu = dl.doanhThu.gop(voi: dtMoi, laRealtime: false)
                } else {
                    dl.doanhThuRealtime = dl.doanhThuRealtime.gop(voi: dtMoi, laRealtime: true)
                }
                KhoDuLieu.dungChung.luu(dl)
                self.napDuLieu()
            }
        )
    }

    func hienTienTrinh(_ chu: String) {
        nhanTienTrinh.text = chu
        lopPhuTai.isHidden = false
        vongQuay.startAnimating()
    }

    func anTienTrinh() {
        vongQuay.stopAnimating()
        lopPhuTai.isHidden = true
    }

    // MARK: - Sửa / Thêm / Xoá Ngành hàng Thi đua

    @objc func bamThemDongThuCong() {
        let moi = DongThiDua(tenNganhHang: "T11 - ", loaiChiTieu: .doanhThu, thucHien: 0, target: 0)
        moHopThoaiSuaDong(moi, laThemMoi: true)
    }

    func moHopThoaiSuaDong(_ dong: DongThiDua, laThemMoi: Bool = false) {
        let cheDoSua = cheDoDoanhThu
        let hop = UIAlertController(
            title: laThemMoi ? "Thêm ngành hàng (\(cheDoSua.tieuDe))" : "Sửa ngành hàng (\(cheDoSua.tieuDe))",
            message: nil,
            preferredStyle: .alert
        )
        hop.addTextField { tf in
            tf.placeholder = "Tên ngành hàng (VD: T11 - Cáp sạc)"
            tf.text = dong.tenNganhHang
        }
        hop.addTextField { tf in
            tf.placeholder = "ĐVT: DT hoặc SL"
            tf.text = dong.loaiChiTieu.maBang
            tf.autocapitalizationType = .allCharacters
        }
        hop.addTextField { tf in
            tf.placeholder = "Thực hiện (VD: 12.73 hoặc -0.94)"
            tf.keyboardType = .numbersAndPunctuation
            if !laThemMoi { tf.text = String(dong.thucHien) }
        }
        hop.addTextField { tf in
            tf.placeholder = "Target (VD: 127.66)"
            tf.keyboardType = .decimalPad
            if !laThemMoi { tf.text = String(dong.target) }
        }
        if cheDoSua == .luyKe {
            hop.addTextField { tf in
                tf.placeholder = "DT/SL Dự kiến cuối tháng (VD: 169.87)"
                tf.keyboardType = .decimalPad
                if !laThemMoi, let dk = dong.duKienGoc, dk > 0 {
                    tf.text = String(dk)
                }
            }
            hop.addTextField { tf in
                tf.placeholder = "% Dự kiến hoàn thành (VD: 133.1)"
                tf.keyboardType = .decimalPad
                if !laThemMoi, let ptDB = dong.phanTramDuBaoGoc, ptDB > 0 {
                    tf.text = String(ptDB)
                }
            }
        }

        hop.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
            guard let self = self, let tfs = hop.textFields, tfs.count >= 4 else { return }
            let tenNhap = (tfs[0].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tenNhap.isEmpty else { return }
            let dvt = (tfs[1].text ?? "DT").uppercased()
            let loai: LoaiChiTieuThiDua = dvt.contains("SL") ? .soLuong : .doanhThu
            let th = self.docSoTuO(tfs[2].text)
            let tg = self.docSoTuO(tfs[3].text)

            var dkMoi = dong.duKienGoc
            var ptDBMoi = dong.phanTramDuBaoGoc
            if cheDoSua == .luyKe && tfs.count >= 6 {
                let vDK = self.docSoTuO(tfs[4].text)
                let vPTDB = self.docSoTuO(tfs[5].text)
                dkMoi = vDK > 0 ? vDK : nil
                ptDBMoi = vPTDB > 0 ? vPTDB : nil
            }

            let ptHTGocMoi: Double? = {
                if abs(th - dong.thucHien) > 0.0001 || abs(tg - dong.target) > 0.0001 {
                    return tg > 0.0001 ? ((th / tg) * 100.0) : nil
                }
                return dong.phanTramHTGoc
            }()
            let capNhat = DongThiDua(
                id: dong.id,
                tenNganhHangGoc: tenNhap,
                tenNganhHang: tenNhap,
                loaiChiTieu: loai,
                thucHien: th,
                target: tg,
                phanTramHTGoc: ptHTGocMoi,
                phanTramDuBaoGoc: ptDBMoi,
                duKienGoc: dkMoi
            )

            var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
            var ds = dl.danhSachThiDua(theo: cheDoSua)
            if laThemMoi {
                ds.append(capNhat)
            } else if let idx = ds.firstIndex(where: { $0.id == dong.id }) {
                ds[idx] = capNhat
            }
            dl.ganDanhSachThiDua(ds, theo: cheDoSua)
            KhoDuLieu.dungChung.luu(dl)
            self.napDuLieu()
        })

        if !laThemMoi {
            hop.addAction(UIAlertAction(title: "Xoá ngành hàng này", style: .destructive) { [weak self] _ in
                guard let self = self else { return }
                var dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                var ds = dl.danhSachThiDua(theo: cheDoSua)
                ds.removeAll { $0.id == dong.id }
                dl.ganDanhSachThiDua(ds, theo: cheDoSua)
                KhoDuLieu.dungChung.luu(dl)
                self.napDuLieu()
            })
        }

        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hop, animated: true)
    }

    // MARK: - Chọn ngày & Xuất báo cáo (Yêu cầu 2 & 4: các dòng text có cỡ chữ bằng nhau, dài tự xuống dòng, không có dấu "...")

    @objc func moLichSuNgay() {
        let lich = TienIchNgay.lich
        let homNay = lich.startOfDay(for: Date())
        let khoaHienTai = TienIchNgay.khoa.string(from: ngayHienTai)
        let tienToDangXem = KhoDuLieu.tienToThang(cua: ngayHienTai)

        var cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "📂 Chọn tháng xem lại Lũy kế (Tháng trước...)") { [weak self] in
                self?.moMenuChonThangLuuTru()
            }
        ]
        if !KhoDuLieu.laThangHienTai(ngayHienTai) {
            cacMuc.append(MucChonDMX(tieuDe: "📅 Quay về hôm nay (\(TienIchNgay.hienThiNgay.string(from: homNay)))") { [weak self] in
                guard let self else { return }
                self.ngayHienTai = homNay
                self.dsThiDuaDaNapUI = nil
                self.khoaCumChiSoDaNapUI = ""
                self.napDuLieu()
            })
        }

        var tapKhoaNgay = Set<String>()
        if KhoDuLieu.laThangHienTai(ngayHienTai) {
            for i in 0..<15 {
                if let d = lich.date(byAdding: .day, value: -i, to: homNay) {
                    let k = TienIchNgay.khoa.string(from: d)
                    if k.hasPrefix(tienToDangXem) { tapKhoaNgay.insert(k) }
                }
            }
        }
        for khoa in KhoDuLieu.dungChung.cacNgay.keys where khoa.hasPrefix(tienToDangXem) {
            tapKhoaNgay.insert(khoa)
        }
        tapKhoaNgay.insert(khoaHienTai)

        for khoa in tapKhoaNgay.sorted(by: >).prefix(31) {
            guard let d = TienIchNgay.khoa.date(from: khoa) else { continue }
            let tieuDeNgay = TienIchNgay.hienThiNgay.string(from: d)
            cacMuc.append(MucChonDMX(tieuDe: tieuDeNgay, dangChon: khoa == khoaHienTai) { [weak self] in
                guard let self else { return }
                self.ngayHienTai = d
                self.dsThiDuaDaNapUI = nil
                self.khoaCumChiSoDaNapUI = ""
                self.napDuLieu()
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(tieuDe: "Chọn ngày / tháng xem báo cáo", cacMuc: cacMuc, canGiuaText: true)
    }

    func moMenuChonThangLuuTru() {
        let tienToDangXem = KhoDuLieu.tienToThang(cua: ngayHienTai)
        let dsThang = KhoDuLieu.dungChung.danhSachThangLuuTru()

        var cacMuc: [MucChonDMX] = dsThang.map { item in
            var phanPhu: [String] = []
            if item.laThangHienTai { phanPhu.append("Hiện tại") }
            if item.dtQuyDoiLuyKe > 0 { phanPhu.append("QĐ: \(item.dtQuyDoiLuyKe.chuoiSoGonVN)") }
            if item.soNVCoDuLieu > 0 { phanPhu.append("\(item.soNVCoDuLieu) NV") }
            if item.soMonThiDua > 0 { phanPhu.append("\(item.soMonThiDua) môn") }
            if phanPhu.isEmpty || (phanPhu.count == 1 && item.laThangHienTai) {
                phanPhu.append("Chưa có số")
            }
            let icon = item.laThangHienTai ? "📅" : "📂"
            let tieuDe = "\(icon) \(item.nhanDayDu)  •  \(phanPhu.joined(separator: " • "))"
            return MucChonDMX(tieuDe: tieuDe, dangChon: item.tienToThang == tienToDangXem) { [weak self] in
                guard let self else { return }
                self.ngayHienTai = item.ngayDaiDien
                self.dsThiDuaDaNapUI = nil
                self.khoaCumChiSoDaNapUI = ""
                self.napDuLieu()
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(
            tieuDe: "Chọn tháng xem lại Lũy kế",
            thongDiep: "Dữ liệu lũy kế của siêu thị & nhân viên được tách riêng từng tháng. Qua ngày 01 tháng mới sẽ tự động reset về 0.",
            cacMuc: cacMuc
        )
    }

    @objc func bamMoNguonDonHangXaNav() {
        guard mucMenuChinh == .donHangDiaChi && DichVuDongBo.dungChung.choXemDonHangXa else { return }
        damBaoDaNhungManHinhCon(cho: .donHangDiaChi)
        manHinhDonHangDiaChiNhung.moBangNguonDuLieu()
    }

    @objc func moMenuXuatBaoCao() {
        if mucMenuChinh == .thiDuaTinh && DichVuDongBo.dungChung.choXemThiDuaTinh {
            manHinhThiDuaTinhNhung.moMenuXuatAnhTrenThanhTieuDe(tu: nutXuatNav)
            return
        }
        if mucMenuChinh == .donHangDiaChi && DichVuDongBo.dungChung.choXemDonHangXa {
            manHinhDonHangDiaChiNhung.moMenuXuatAnhTrenThanhTieuDe(tu: nutXuatNav)
            return
        }
        if mucMenuChinh == .nhanVien || (mucMenuChinh == .doSoXemSo && mucConDoSo == .xemSo && tabXemSo == .nhanVien) {
            moMenuChiaSeAnhNhanVien()
            return
        }
        hienBangNutXuatAnh()
    }

    func moMenuChiaSeAnhNhanVien() {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let tenDonVi = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)
        let cheDoNV = cheDoDoanhThu
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngayHienTai, sapXep: .tenAZ, cheDo: cheDoNV)

        let cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "📊 Bảng xếp hạng Nhân viên — Lũy kế") { [weak self] in
                guard let self = self,
                      let anh = self.bangNhanVien.taoAnhBaoCaoNhanVien(
                          ngay: self.ngayHienTai,
                          cheDo: .luyKe,
                          thongTinDonVi: tenDonVi,
                          capNhatLuc: dl.capNhatLuc
                      ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "⚡ Bảng xếp hạng Nhân viên — Realtime") { [weak self] in
                guard let self = self,
                      let anh = self.bangNhanVien.taoAnhBaoCaoNhanVien(
                          ngay: self.ngayHienTai,
                          cheDo: .realtime,
                          thongTinDonVi: tenDonVi,
                          capNhatLuc: dl.capNhatLuc
                      ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: {
                if let ev = KhoDuLieu.dungChung.eventNhanVienDangChon() {
                    return "🏆 Bảng xếp hạng Event — \(ev.tenEvent)"
                }
                return "🏆 Bảng xếp hạng Event"
            }()) { [weak self] in
                guard let self = self else { return }
                guard let ev = KhoDuLieu.dungChung.eventNhanVienDangChon() else {
                    let alert = UIAlertController(
                        title: "Chưa có đợt Event",
                        message: "Vui lòng vào mục Event để tạo đợt Event trước khi xuất ảnh bảng xếp hạng.",
                        preferredStyle: .alert
                    )
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(alert, animated: true)
                    return
                }
                guard let anh = self.bangEventNhanVien.taoAnhBaoCaoEvent(
                    event: ev,
                    thongTinDonVi: tenDonVi,
                    capNhatLuc: dl.capNhatLuc
                ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "❤️‍🩹 Biểu đồ sức khỏe \(dsNV.count) NV & Top 5 yếu") { [weak self] in
                guard let self = self,
                      let anh = self.bangRealtimeThang.taoAnhBaoCaoSucKhoeNhanVien(
                          ngay: self.ngayHienTai,
                          thongTinDonVi: tenDonVi,
                          capNhatLuc: dl.capNhatLuc
                      ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "🖼️ Ảnh gộp chi tiết \(dsNV.count) NV (\(cheDoNV.tieuDe))") { [weak self] in
                guard let self = self,
                      let anhGop = ManHinhChiTietNhanVien.taoAnhGopTatCaSucKhoe(cho: self.ngayHienTai, cheDo: cheDoNV) else { return }
                self.chiaSe([anhGop])
            },
            MucChonDMX(tieuDe: "📚 Xuất bộ \(dsNV.count) ảnh rời từng NV (\(cheDoNV.tieuDe))") { [weak self] in
                guard let self = self else { return }
                let cacAnh = ManHinhChiTietNhanVien.taoTatCaAnhSucKhoe(cho: self.ngayHienTai, cheDo: cheDoNV)
                guard !cacAnh.isEmpty else { return }
                self.chiaSe(cacAnh)
            },
            MucChonDMX(tieuDe: "👤 Chọn 1 nhân viên để xuất ảnh (\(cheDoNV.tieuDe))") { [weak self] in
                self?.moChonNhanVienChiaSeAnh(cheDo: cheDoNV)
            },
            MucChonDMX(tieuDe: "Đóng", kieu: .huy)
        ]

        hienMenuChon(
            tieuDe: "Xuất ảnh Nhân viên",
            cacMuc: cacMuc
        )
    }

    func moMenuXuatBaoCaoCu() {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let tenDonVi = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)
        let kieu = KhoDuLieu.dungChung.caiDat.kieuHienThi
        let moTaKieu = (kieu == .bangChiTiet) ? "Bảng 8 cột" : ((kieu == .bangTienDoNhom) ? "Bảng tiến độ" : "Thẻ \(KhoDuLieu.dungChung.caiDat.soCotXuatAnh) cột")
        let cheDoNV = cheDoDoanhThu
        let cheDoCSV = cheDoDoanhThu
        let dtDangChon = (cheDoCSV == .luyKe) ? dl.doanhThu : dl.doanhThuRealtime
        let dsDangChon = dl.danhSachThiDua(theo: cheDoCSV)

        let cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "🖼️ Mở mục 3. Xuất ảnh (Có ô Text báo cáo + Copy gửi LINE)") { [weak self] in
                self?.mucMenuChinh = .doSoXemSo
                self?.mucConDoSo = .xuatAnh
                self?.napDuLieu()
            },
            MucChonDMX(tieuDe: "📋 Copy JSON + câu lệnh tạo Excel / PowerPoint bằng AI khác") { [weak self] in
                self?.saoChepGoiJSONXuatFile()
            },
            MucChonDMX(tieuDe: "📊 Ảnh Thi đua Lũy kế — Thực hiện & Target (\(moTaKieu))") { [weak self] in
                guard let self = self,
                      let anh = self.bangThiDua.taoAnhBaoCao(
                          ngay: self.ngayHienTai,
                          doanhThu: self.doanhThuHienThi(dl.doanhThu, cheDo: .luyKe),
                          danhSach: dl.danhSachThiDua,
                          cheDoDoanhThu: .luyKe,
                          xemDuKien: false,
                          thongTinDonVi: tenDonVi,
                          capNhatLuc: dl.capNhatLuc
                      ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "📈 Ảnh Thi đua Lũy kế — % Dự kiến cuối tháng (\(moTaKieu))") { [weak self] in
                guard let self = self,
                      let anh = self.bangThiDua.taoAnhBaoCao(
                          ngay: self.ngayHienTai,
                          doanhThu: self.doanhThuHienThi(dl.doanhThu, cheDo: .luyKe),
                          danhSach: dl.danhSachThiDua,
                          cheDoDoanhThu: .luyKe,
                          xemDuKien: true,
                          thongTinDonVi: tenDonVi,
                          capNhatLuc: dl.capNhatLuc
                      ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "⚡ Ảnh Thi đua — Realtime (\(moTaKieu))") { [weak self] in
                guard let self = self,
                      let anh = self.bangThiDua.taoAnhBaoCao(
                          ngay: self.ngayHienTai,
                          doanhThu: self.doanhThuHienThi(dl.doanhThuRealtime, cheDo: .realtime),
                          danhSach: dl.danhSachThiDuaRealtime,
                          cheDoDoanhThu: .realtime,
                          xemDuKien: false,
                          thongTinDonVi: tenDonVi,
                          capNhatLuc: dl.capNhatLuc
                      ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "👥 Ảnh Bảng Xếp Hạng Nhân Viên (\(cheDoNV.tieuDe))") { [weak self] in
                guard let self = self else { return }
                self.bangNhanVien.capNhat(cho: self.ngayHienTai, cheDo: cheDoNV)
                guard let anh = self.bangNhanVien.taoAnhBaoCaoNhanVien(
                    ngay: self.ngayHienTai,
                    cheDo: cheDoNV,
                    thongTinDonVi: tenDonVi,
                    capNhatLuc: dl.capNhatLuc
                ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "❤️‍🩹 Ảnh Biểu Đồ Sức Khỏe 16 NV & Cảnh Báo Top 5 Yếu") { [weak self] in
                guard let self = self,
                      let anh = self.bangRealtimeThang.taoAnhBaoCaoSucKhoeNhanVien(
                          ngay: self.ngayHienTai,
                          thongTinDonVi: tenDonVi,
                          capNhatLuc: dl.capNhatLuc
                      ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "👤 Ảnh Chi Tiết Từng Nhân Viên (\(cheDoNV.tieuDe))") { [weak self] in
                self?.moChonNhanVienChiaSeAnh(cheDo: cheDoNV)
            },
            MucChonDMX(tieuDe: "📈 Ảnh Biểu Đồ & Tổng Hợp Realtime Tháng (Toàn bộ bảng)") { [weak self] in
                guard let self = self,
                      let anh = self.bangRealtimeThang.taoAnhBaoCaoRealtimeThang(
                          ngay: self.ngayHienTai,
                          thongTinDonVi: tenDonVi,
                          capNhatLuc: dl.capNhatLuc
                      ) else { return }
                self.chiaSe([anh])
            },
            MucChonDMX(tieuDe: "📑 Xuất file Biểu Đồ & Realtime Tháng (.csv)") { [weak self] in
                guard let self = self else { return }
                let csv = self.bangRealtimeThang.taoChuoiExcelCSVBieuDoThang(
                    ngay: self.ngayHienTai,
                    thongTinDonVi: tenDonVi,
                    capNhatLuc: dl.capNhatLuc
                )
                let tenTep = "BieuDo-RealtimeThang-\(dl.khoaNgay.prefix(7)).csv"
                let duongDan = FileManager.default.temporaryDirectory.appendingPathComponent(tenTep)
                try? csv.write(to: duongDan, atomically: true, encoding: .utf8)
                self.chiaSe([duongDan])
            },
            MucChonDMX(tieuDe: "📄 Xuất file Excel (.csv) (\(cheDoCSV.tieuDe) + Biểu đồ)") { [weak self] in
                guard let self = self else { return }
                let csvThiDua = self.bangThiDua.taoChuoiExcelCSV(doanhThu: dtDangChon, danhSach: dsDangChon, cheDo: cheDoCSV, ngay: self.ngayHienTai)
                let csvBieuDo = self.bangRealtimeThang.taoChuoiExcelCSVBieuDoThang(
                    ngay: self.ngayHienTai,
                    thongTinDonVi: tenDonVi,
                    capNhatLuc: dl.capNhatLuc
                ).replacingOccurrences(of: "\u{FEFF}", with: "")
                let csvGop = csvThiDua + "\n\n" + csvBieuDo
                let hauTo = (cheDoCSV == .luyKe) ? "LuyKe" : "Realtime"
                let tenTep = "TongHopDMX-\(dl.khoaNgay)-\(hauTo).csv"
                let duongDan = FileManager.default.temporaryDirectory.appendingPathComponent(tenTep)
                try? csvGop.write(to: duongDan, atomically: true, encoding: .utf8)
                self.chiaSe([duongDan])
            },
            MucChonDMX(tieuDe: "Đóng", kieu: .huy)
        ]

        hienMenuChon(
            tieuDe: "Chia sẻ ảnh & Xuất báo cáo",
            thongDiep: "Chọn loại ảnh hoặc file dữ liệu báo cáo bạn muốn chia sẻ hoặc lưu về máy:",
            cacMuc: cacMuc
        )
    }

    func hienBangNutXuatAnh() {
        let cheDoNV = cheDoDoanhThu
        var cacNut: [(tieuDe: String, hanhDong: () -> Void)] = []
        cacNut.append(contentsOf: LoaiBaoCaoXuatAnh.allCases.map { loai in
            (tieuDe: loai.tieuDeNgan, hanhDong: { [weak self] in
                guard let self, let anh = self.taoAnhTheoLoaiBaoCao(loai) else { return }
                self.chiaSe([anh])
            })
        })
        let dotThiDuaHienTai = KhoDuLieu.dungChung.dotThiDuaDangChon()
        let tieuDeDot = dotThiDuaHienTai.map { "🎯 Thi đua theo đợt — \($0.tenDot)" } ?? "🎯 Thi đua theo đợt (Ngày X → Y)"
        cacNut.append((
            tieuDe: tieuDeDot,
            hanhDong: { [weak self] in
                guard let self else { return }
                guard let dot = KhoDuLieu.dungChung.dotThiDuaDangChon() else {
                    let ac = UIAlertController(
                        title: "Chưa có đợt theo dõi thi đua",
                        message: "Bạn chưa tạo đợt theo dõi nào. Mở màn hình tạo đợt ngay bây giờ?",
                        preferredStyle: .alert
                    )
                    ac.addAction(UIAlertAction(title: "Đóng", style: .cancel))
                    ac.addAction(UIAlertAction(title: "Tạo đợt ngay", style: .default) { [weak self] _ in
                        guard let self else { return }
                        self.mucMenuChinh = .doSoXemSo
                        self.mucConDoSo = .xemSo
                        self.tabXemSo = .theoDoiDot
                        self.napDuLieu()
                        self.bangThiDuaKhoangNgay.moTaoDotMoi()
                    })
                    self.present(ac, animated: true)
                    return
                }
                let dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                guard let anh = BangThiDuaKhoangNgayRenderer.taoAnhBaoCao(
                    dot: dot,
                    thongTinDonVi: KhoDuLieu.dungChung.tenDonViHienThi(cho: dl),
                    capNhatLuc: dl.capNhatLuc
                ) else {
                    let ac = UIAlertController(
                        title: "Chưa có môn nào trong đợt",
                        message: "Hãy chọn ít nhất 1 môn thi đua trong đợt \"\(dot.tenDot)\" trước khi xuất ảnh.",
                        preferredStyle: .alert
                    )
                    ac.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(ac, animated: true)
                    return
                }
                self.chiaSe([anh])
            }
        ))
        cacNut.append((
            tieuDe: "👤 Chọn 1 nhân viên để xuất ảnh (\(cheDoNV.tieuDe))",
            hanhDong: { [weak self] in
                self?.moChonNhanVienChiaSeAnh(cheDo: cheDoNV)
            }
        ))
        hienBangNut(tieuDe: "Xuất ảnh báo cáo", huongDan: "", cacNut: cacNut)
    }

    func hienBangNut(tieuDe: String, huongDan: String, cacNut: [(tieuDe: String, hanhDong: () -> Void)], nguyHiem: Bool = false) {
        let kieuMuc: MucChonDMX.KieuMuc = nguyHiem ? .nguyHiem : .macDinh
        var cacMuc: [MucChonDMX] = cacNut.map { muc in
            MucChonDMX(tieuDe: muc.tieuDe, kieu: kieuMuc) {
                muc.hanhDong()
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))
        hienMenuChon(tieuDe: tieuDe, cacMuc: cacMuc)
    }

    func saoChepGoiJSONXuatFile() {
        let s = KhoDuLieu.dungChung.taoSoLieuBanTin(cho: ngayHienTai, khung: KhungBanTin.theoGio())
        let yc = DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai
        let noiDung = BoVietBanTin(soLieu: s, giong: .binhThuong).vietTheoMauAnhChup()
        UIPasteboard.general.string = GoiDuLieuXuatAI.tao(soLieu: s, noiDungBaoCao: noiDung, yeuCau: yc)
        let thongBao = UIAlertController(title: "Đã copy JSON", message: "Đã sao chép toàn bộ số liệu và câu lệnh. Hãy mở Copilot hoặc ứng dụng AI khác, dán vào rồi yêu cầu tạo Excel/PowerPoint.", preferredStyle: .alert)
        thongBao.addAction(UIAlertAction(title: "Đóng", style: .default))
        present(thongBao, animated: true)
    }

    @objc func bamCopyJSONXuatFileTuMenu() {
        saoChepGoiJSONXuatFile()
    }

    func moChonNhanVienChiaSeAnh(cheDo: LoaiCheDoDoanhThu) {
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngayHienTai, sapXep: .tenAZ, cheDo: cheDo)
        guard !dsNV.isEmpty else { return }

        var cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: "📚 Xuất bộ \(dsNV.count) ảnh rời tất cả NV") { [weak self] in
                guard let self = self else { return }
                let cacAnh = ManHinhChiTietNhanVien.taoTatCaAnhSucKhoe(cho: self.ngayHienTai, cheDo: cheDo)
                guard !cacAnh.isEmpty else { return }
                self.chiaSe(cacAnh)
            },
            MucChonDMX(tieuDe: "🖼️ Xuất 1 ảnh gộp tất cả \(dsNV.count) NV") { [weak self] in
                guard let self = self,
                      let anhGop = ManHinhChiTietNhanVien.taoAnhGopTatCaSucKhoe(cho: self.ngayHienTai, cheDo: cheDo) else { return }
                self.chiaSe([anhGop])
            }
        ]

        for (i, item) in dsNV.enumerated() {
            let tieuDe = "👤 \(i + 1). \(item.nhanVien.hoTen) (\(item.soMonDat)/\(item.tongMonGiao) môn • \(String(format: "%.1f%%", item.phanTramHTTB)))"
            cacMuc.append(MucChonDMX(tieuDe: tieuDe) { [weak self] in
                guard let self = self,
                      let anh = ManHinhChiTietNhanVien.taoAnhSucKhoe(cho: item, ngay: self.ngayHienTai, cheDo: cheDo) else { return }
                self.chiaSe([anh])
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(
            tieuDe: "Xuất ảnh Sức khoẻ Nhân viên (\(cheDo.tieuDe))",
            cacMuc: cacMuc
        )
    }

    func chiaSe(_ muc: [Any]) {
        let vc = UIActivityViewController(activityItems: muc, applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: 80, width: 1, height: 1)
        }
        present(vc, animated: true)
    }
}
