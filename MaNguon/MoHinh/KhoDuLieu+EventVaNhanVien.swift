import UIKit

extension KhoDuLieu {
    func danhSachEventNhanVien() -> [DotEventNhanVien] {
        khoaTruyCap.lock()
        let ds = caiDat.danhSachEventNhanVien
        khoaTruyCap.unlock()
        return ds.sorted { a, b in
            if a.ngayBatDau != b.ngayBatDau { return a.ngayBatDau > b.ngayBatDau }
            return a.ngayTao > b.ngayTao
        }
    }

    // MARK: - Theo dõi Thi đua theo khoảng ngày (Realtime X → Y, target riêng từng môn)

    func danhSachDotThiDua() -> [DotThiDuaKhoangNgay] {
        khoaTruyCap.lock()
        let ds = caiDat.danhSachDotThiDua
        khoaTruyCap.unlock()
        return ds.sorted { a, b in
            if a.ngayBatDau != b.ngayBatDau { return a.ngayBatDau > b.ngayBatDau }
            return a.ngayTao > b.ngayTao
        }
    }

    func dotThiDuaDangChon() -> DotThiDuaKhoangNgay? {
        khoaTruyCap.lock()
        let idChon = caiDat.idDotThiDuaDangChon
        let ds = caiDat.danhSachDotThiDua
        khoaTruyCap.unlock()
        if let idChon, let khop = ds.first(where: { $0.id == idChon }) {
            return khop
        }
        return danhSachDotThiDua().first
    }

    func luuDotThiDua(_ dot: DotThiDuaKhoangNgay, chonLamHienTai: Bool = true) {
        var cd = caiDat
        if let idx = cd.danhSachDotThiDua.firstIndex(where: { $0.id == dot.id }) {
            cd.danhSachDotThiDua[idx] = dot
        } else {
            cd.danhSachDotThiDua.append(dot)
        }
        if chonLamHienTai || cd.idDotThiDuaDangChon == nil {
            cd.idDotThiDuaDangChon = dot.id
        }
        luuCaiDat(cd)
    }

    func chonDotThiDua(id: String) {
        var cd = caiDat
        cd.idDotThiDuaDangChon = id
        luuCaiDat(cd)
    }

    func xoaDotThiDua(id: String) {
        var cd = caiDat
        cd.danhSachDotThiDua.removeAll { $0.id == id }
        if cd.idDotThiDuaDangChon == id {
            cd.idDotThiDuaDangChon = cd.danhSachDotThiDua.first?.id
        }
        luuCaiDat(cd)
    }

    /// Chỉ lấy đúng các môn đang có thi đua trong tháng của ngày tham chiếu (ưu tiên ngày mới nhất có bảng Lũy kế / Realtime trong tháng)
    func danhSachMonThiDuaCoSan(den ngay: Date = Date()) -> [MonTheoDoiThiDua] {
        khoaTruyCap.lock()
        let banSaoCacNgay = cacNgay
        khoaTruyCap.unlock()

        let tienToThang = String(TienIchNgay.khoa.string(from: ngay).prefix(7))
        let khoaTrongThang = banSaoCacNgay.keys
            .filter { $0.hasPrefix(tienToThang) }
            .sorted(by: >)

        var nguonDong: [DongThiDua] = []
        if let khoaLuyKeMoiNhat = khoaTrongThang.first(where: { !(banSaoCacNgay[$0]?.danhSachThiDua.isEmpty ?? true) }),
           let dlLK = banSaoCacNgay[khoaLuyKeMoiNhat] {
            nguonDong.append(contentsOf: dlLK.danhSachThiDua)
        }
        if let khoaRTMoiNhat = khoaTrongThang.first(where: { !(banSaoCacNgay[$0]?.danhSachThiDuaRealtime.isEmpty ?? true) }),
           let dlRT = banSaoCacNgay[khoaRTMoiNhat] {
            nguonDong.append(contentsOf: dlRT.danhSachThiDuaRealtime)
        }

        var map: [String: MonTheoDoiThiDua] = [:]
        for dong in nguonDong {
            let tenGoc = dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc
            let khoa = Self.chuanHoaKhoaLienMachThiDua(tenGoc)
            guard !khoa.isEmpty else { continue }
            if map[khoa] == nil {
                map[khoa] = MonTheoDoiThiDua(
                    khoaMon: khoa,
                    tenMon: dong.tenNganhHang.isEmpty ? tenGoc : dong.tenNganhHang,
                    loaiChiTieu: dong.loaiChiTieu,
                    targetRieng: 0
                )
            }
        }
        return map.values.sorted {
            $0.tenMon.localizedCaseInsensitiveCompare($1.tenMon) == .orderedAscending
        }
    }

    /// Tổng hợp thực hiện Realtime của từng môn trong khoảng từ ngayBatDau đến ngayKetThuc
    func tongHopThiDuaKhoangNgay(_ dot: DotThiDuaKhoangNgay, ngayThamChieu: Date = Date()) -> KetQuaThiDuaKhoangNgay {
        let cal = Calendar.current
        let bd = TienIchNgay.khoa.date(from: dot.ngayBatDau) ?? cal.startOfDay(for: ngayThamChieu)
        let ktRaw = TienIchNgay.khoa.date(from: dot.ngayKetThuc) ?? bd
        let ngayBD = cal.startOfDay(for: min(bd, ktRaw))
        let ngayKT = cal.startOfDay(for: max(bd, ktRaw))

        var cacKhoaNgay: [String] = []
        var cur = ngayBD
        while cur <= ngayKT && cacKhoaNgay.count < 366 {
            cacKhoaNgay.append(TienIchNgay.khoa.string(from: cur))
            guard let tiep = cal.date(byAdding: .day, value: 1, to: cur) else { break }
            cur = tiep
        }

        let tongSoNgay = max(1, cacKhoaNgay.count)
        let homNay = cal.startOfDay(for: ngayThamChieu)
        let daKetThuc = homNay > ngayKT
        let soNgayConLai: Int
        if homNay < ngayBD {
            soNgayConLai = tongSoNgay
        } else if homNay <= ngayKT {
            soNgayConLai = max(1, (cal.dateComponents([.day], from: homNay, to: ngayKT).day ?? 0) + 1)
        } else {
            soNgayConLai = 0
        }

        khoaTruyCap.lock()
        let banSaoCacNgay = cacNgay
        khoaTruyCap.unlock()

        var soNgayCoSoChung = 0
        var tongTheoKhoa: [String: Double] = [:]
        var ngayCoSoTheoKhoa: [String: Int] = [:]
        var loaiMoiNhatTheoKhoa: [String: LoaiChiTieuThiDua] = [:]

        for khoaNgay in cacKhoaNgay {
            guard let dl = banSaoCacNgay[khoaNgay], !dl.danhSachThiDuaRealtime.isEmpty else { continue }
            soNgayCoSoChung += 1
            var daCongTrongNgay = Set<String>()
            for dong in dl.danhSachThiDuaRealtime {
                let tenGoc = dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc
                let k1 = Self.chuanHoaKhoaLienMachThiDua(tenGoc)
                let k2 = Self.chuanHoaKhoaSoSanh(dong.tenNganhHang)
                for mon in dot.danhSachMon {
                    let khop = (mon.khoaMon == k1) || (!k2.isEmpty && Self.chuanHoaKhoaSoSanh(mon.tenMon) == k2)
                    if khop {
                        tongTheoKhoa[mon.khoaMon, default: 0] += dong.thucHien
                        loaiMoiNhatTheoKhoa[mon.khoaMon] = dong.loaiChiTieu
                        if !daCongTrongNgay.contains(mon.khoaMon) {
                            daCongTrongNgay.insert(mon.khoaMon)
                            ngayCoSoTheoKhoa[mon.khoaMon, default: 0] += 1
                        }
                        break
                    }
                }
            }
        }

        let cacDong: [DongKetQuaThiDuaKhoangNgay] = dot.danhSachMon.map { mon in
            let daDat = tongTheoKhoa[mon.khoaMon] ?? 0
            let target = max(0, mon.targetRieng)
            let conThieu = max(0, target - daDat)
            let phanTramHT = target > 0 ? (daDat / target) * 100.0 : (daDat > 0 ? 100.0 : 0)
            let canChay: Double = (conThieu > 0 && soNgayConLai > 0) ? (conThieu / Double(soNgayConLai)) : 0
            var monCapNhat = mon
            if let loaiMoi = loaiMoiNhatTheoKhoa[mon.khoaMon] {
                monCapNhat.loaiChiTieu = loaiMoi
            }
            return DongKetQuaThiDuaKhoangNgay(
                mon: monCapNhat,
                daDat: daDat,
                target: target,
                conThieu: conThieu,
                phanTramHT: phanTramHT,
                canChayMoiNgay: canChay,
                soNgayConLai: soNgayConLai,
                soNgayCoSo: ngayCoSoTheoKhoa[mon.khoaMon] ?? 0,
                daKetThuc: daKetThuc
            )
        }

        return KetQuaThiDuaKhoangNgay(
            dot: dot,
            tongSoNgay: tongSoNgay,
            soNgayCoSoRealtime: soNgayCoSoChung,
            soNgayConLai: soNgayConLai,
            daKetThuc: daKetThuc,
            cacDong: cacDong
        )
    }

    func eventNhanVienDangChon() -> DotEventNhanVien? {
        khoaTruyCap.lock()
        let idChon = caiDat.idEventNhanVienDangChon
        let ds = caiDat.danhSachEventNhanVien
        khoaTruyCap.unlock()
        if let idChon, let khop = ds.first(where: { $0.id == idChon }) {
            return khop
        }
        return danhSachEventNhanVien().first
    }

    func luuEventNhanVien(_ event: DotEventNhanVien, chonLamHienTai: Bool = true) {
        var cd = caiDat
        if let idx = cd.danhSachEventNhanVien.firstIndex(where: { $0.id == event.id }) {
            cd.danhSachEventNhanVien[idx] = event
        } else {
            cd.danhSachEventNhanVien.append(event)
        }
        if chonLamHienTai || cd.idEventNhanVienDangChon == nil {
            cd.idEventNhanVienDangChon = event.id
        }
        luuCaiDat(cd)
    }

    func xoaEventNhanVien(id: String) {
        var cd = caiDat
        cd.danhSachEventNhanVien.removeAll { $0.id == id }
        if cd.idEventNhanVienDangChon == id {
            let conLai = cd.danhSachEventNhanVien.sorted {
                if $0.ngayBatDau != $1.ngayBatDau { return $0.ngayBatDau > $1.ngayBatDau }
                return $0.ngayTao > $1.ngayTao
            }
            cd.idEventNhanVienDangChon = conLai.first?.id
        }
        luuCaiDat(cd)
    }

    func chonEventNhanVien(id: String) {
        var cd = caiDat
        guard cd.danhSachEventNhanVien.contains(where: { $0.id == id }) else { return }
        cd.idEventNhanVienDangChon = id
        luuCaiDat(cd)
    }

    func tongHopXepHangEvent(_ event: DotEventNhanVien) -> (
        cacNgay: [NgayTrongEventNV],
        danhSach: [DongXepHangEventNhanVien],
        tongDoanhThuSieuThi: Double,
        tongTargetSieuThi: Double,
        soNgayConLai: Int
    ) {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }

        let lich = TienIchNgay.lich
        let dsNV = NhanVienQuanLy.sapXepAZ(caiDat.danhSachNhanVien)
        let tatCaMaSet = Set(dsNV.map(\.maNV))

        let danhSachNgayEvent: [NgayTrongEventNV] = event.danhSachNgay.map { d in
            let khoa = TienIchNgay.khoa.string(from: d)
            let day = lich.component(.day, from: d)
            let month = lich.component(.month, from: d)
            let wd = lich.component(.weekday, from: d) // 1 = CN, 2 = T2...
            let thu = (wd == 1) ? "CN" : "T\(wd)"
            return NgayTrongEventNV(
                khoaNgay: khoa,
                ngay: d,
                nhanNgan: String(format: "%02d/%02d", day, month),
                thuNgan: thu
            )
        }

        // Bản đồ maNV -> [khoaNgay: doanhThuQD] và tập ngày thực sự có số
        var bangDTTheoNV: [String: [String: Double]] = [:]
        var dsNVBoSung: [String: NhanVienQuanLy] = [:]
        var tapKhoaNgayCoSo = Set<String>()

        for ngayItem in danhSachNgayEvent {
            guard let dlNgay = self.cacNgay[ngayItem.khoaNgay] else { continue }
            let dsRT = Self.locSachDanhSachDTNV(dlNgay.doanhThuNhanVienRealtime)
            guard !dsRT.isEmpty else { continue }

            var mapNgay: [String: Double] = [:]
            for item in dsRT {
                let maChuan = Self.chuanHoaMaNV(item.maNV)
                let maDich: String
                if tatCaMaSet.contains(maChuan) {
                    maDich = maChuan
                } else if let khop = Self.khopNhanVienQuetVoiQuanLy(maQuet: item.maNV, tenQuet: item.hoTen, dsQuanLy: dsNV) {
                    maDich = khop.maNV
                } else if !maChuan.isEmpty {
                    maDich = maChuan
                    if dsNVBoSung[maDich] == nil {
                        let tenHienThi = item.hoTen.trimmingCharacters(in: .whitespacesAndNewlines)
                        dsNVBoSung[maDich] = NhanVienQuanLy(maNV: maDich, hoTen: tenHienThi.isEmpty ? maDich : tenHienThi)
                    }
                } else {
                    continue
                }

                let giaTri = item.doanhThuQD
                if let cu = mapNgay[maDich] {
                    if abs(giaTri) > abs(cu) {
                        mapNgay[maDich] = giaTri
                    }
                } else {
                    mapNgay[maDich] = giaTri
                }
            }

            var ngayCoSo = false
            for (ma, dt) in mapNgay {
                var theoNgay = bangDTTheoNV[ma] ?? [:]
                theoNgay[ngayItem.khoaNgay] = dt
                bangDTTheoNV[ma] = theoNgay
                if abs(dt) > 0.0001 {
                    ngayCoSo = true
                }
            }
            if ngayCoSo {
                tapKhoaNgayCoSo.insert(ngayItem.khoaNgay)
            }
        }

        // Chỉ giữ lại các ngày trong khoảng Event thực sự có số liệu Realtime
        let cacNgayCoSo = danhSachNgayEvent.filter { tapKhoaNgayCoSo.contains($0.khoaNgay) }

        // Tính số ngày còn lại của Event (tính theo ngày thực tế hôm nay)
        let homNay = lich.startOfDay(for: Date())
        let khoaHomNay = TienIchNgay.khoa.string(from: homNay)
        let soNgayConLai: Int
        if let d1 = event.dateBatDau, let d2 = event.dateKetThuc {
            let bd = lich.startOfDay(for: min(d1, d2))
            let kt = lich.startOfDay(for: max(d1, d2))
            if homNay < bd {
                soNgayConLai = event.soNgay
            } else if homNay > kt {
                soNgayConLai = 0
            } else {
                let tuHomNayDenKetThuc = max(1, (lich.dateComponents([.day], from: homNay, to: kt).day ?? 0) + 1)
                if tapKhoaNgayCoSo.contains(khoaHomNay) && tuHomNayDenKetThuc > 1 {
                    soNgayConLai = tuHomNayDenKetThuc - 1
                } else {
                    soNgayConLai = tuHomNayDenKetThuc
                }
            }
        } else {
            soNgayConLai = max(0, event.soNgay - cacNgayCoSo.count)
        }

        var tatCaNV = dsNV
        for nvPhu in dsNVBoSung.values.sorted(by: { $0.hoTen.localizedCaseInsensitiveCompare($1.hoTen) == .orderedAscending }) {
            if !tatCaMaSet.contains(nvPhu.maNV) {
                tatCaNV.append(nvPhu)
            }
        }

        var ketQua: [DongXepHangEventNhanVien] = []
        var tongST: Double = 0
        var tongTarget: Double = 0
        for nv in tatCaNV {
            let theoNgay = bangDTTheoNV[nv.maNV] ?? [:]
            var tongNV: Double = 0
            var soNgayCoSo = 0
            for ngayItem in cacNgayCoSo {
                if let v = theoNgay[ngayItem.khoaNgay] {
                    tongNV += v
                    if abs(v) > 0.0001 {
                        soNgayCoSo += 1
                    }
                }
            }
            let targetNV = event.targetCuaNhanVien(maNV: nv.maNV)
            tongST += tongNV
            tongTarget += targetNV
            ketQua.append(DongXepHangEventNhanVien(
                nhanVien: nv,
                doanhThuTheoNgay: theoNgay,
                tongDoanhThu: tongNV,
                soNgayCoSo: soNgayCoSo,
                targetEvent: targetNV,
                soNgayConLai: soNgayConLai
            ))
        }

        ketQua.sort { a, b in
            if abs(a.tongDoanhThu - b.tongDoanhThu) > 0.0001 {
                return a.tongDoanhThu > b.tongDoanhThu
            }
            return a.nhanVien.hoTen.localizedCaseInsensitiveCompare(b.nhanVien.hoTen) == .orderedAscending
        }

        return (cacNgayCoSo, ketQua, tongST, tongTarget, soNgayConLai)
    }

    func tongHopNhanVien(
        den ngay: Date,
        sapXep: KieuSapXepNhanVien = .tenAZ,
        cheDo: LoaiCheDoDoanhThu = .luyKe
    ) -> [TongHopNhanVien] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        let khoaNgay = TienIchNgay.khoa.string(from: ngay)
        let khoaDem = "\(khoaNgay)|\(cheDo.rawValue)|\(sapXep.rawValue)"
        if let daDem = boNhoDemTongHopNV[khoaDem] {
            return daDem
        }

        let dsNV = NhanVienQuanLy.sapXepAZ(caiDat.danhSachNhanVien)
        guard !dsNV.isEmpty else {
            boNhoDemTongHopNV[khoaDem] = []
            return []
        }

        // Nếu đã tính cho cùng ngày + chế độ ở kiểu sắp xếp khác thì chỉ cần sắp xếp lại mảng 16 NV (0ms)
        let tienToNgayCheDo = "\(khoaNgay)|\(cheDo.rawValue)|"
        if let daCoCungCheDo = boNhoDemTongHopNV.first(where: { $0.key.hasPrefix(tienToNgayCheDo) })?.value {
            let sapXepLai = Self.sapXepDanhSachTongHopNV(daCoCungCheDo, theo: sapXep)
            boNhoDemTongHopNV[khoaDem] = sapXepLai
            return sapXepLai
        }

        // Danh sách môn thi đua của nhân viên phải trùng khớp 100% với danh sách môn thi đua Lũy kế (không tự độn thêm 39 môn mặc định).
        // Nếu đã xoá hết môn thi đua Lũy kế thì số môn của nhân viên về 0.
        let matHangLuyKeRaw = danhSachMatHangThang(den: ngay, cheDo: .luyKe)
        let danhSachKhoaTheoDoi = Set(caiDat.khoaMonTheoDoi(cho: .luyKe))
        let khongChonMonNao = danhSachKhoaTheoDoi.contains(CaiDatDMX.khoaKhongChonMonThiDua)
        let matHangLuyKe: [DongThiDua]
        if khongChonMonNao {
            matHangLuyKe = []
        } else if !danhSachKhoaTheoDoi.isEmpty {
            matHangLuyKe = matHangLuyKeRaw.filter { mh in
                let k1 = Self.chuanHoaKhoaSoSanh(mh.tenNganhHang)
                let k2 = Self.chuanHoaKhoaSoSanh(mh.tenNganhHangGoc)
                let kLM = Self.chuanHoaKhoaLienMachThiDua(mh.tenNganhHangGoc)
                return danhSachKhoaTheoDoi.contains(k1) || danhSachKhoaTheoDoi.contains(k2) || danhSachKhoaTheoDoi.contains(kLM)
            }
        } else {
            matHangLuyKe = matHangLuyKeRaw
        }
        let matHang: [DongThiDua] = (cheDo == .luyKe) ? matHangLuyKe : danhSachMatHangThang(den: ngay, cheDo: cheDo)
        let thucHienTheoNganh = thucHienNhanVienTheoMatHangThang(den: ngay, cheDo: cheDo)
        let dlHienTai = duLieu(cho: ngay)
        let bangSucKhoeThang = dlHienTai.sucKhoeBoSungNhanVien.isEmpty
            ? sucKhoeBoSungNhanVienThang(cho: ngay)
            : dlHienTai.sucKhoeBoSungNhanVien

        let dtNVList: [DoanhThuNhanVienItem]
        if cheDo == .luyKe {
            let sachHienTai = Self.locSachDanhSachDTNV(dlHienTai.doanhThuNhanVien)
            dtNVList = !sachHienTai.isEmpty
                ? sachHienTai
                : doanhThuNhanVienLuyKeThang(cho: ngay)
        } else {
            dtNVList = Self.locSachDanhSachDTNV(dlHienTai.doanhThuNhanVienRealtime)
        }

        let tatCaMaSet = Set(dsNV.map(\.maNV))

        // Nếu ở chế độ Realtime mà chưa có thi đua nhân viên Realtime thì kế thừa bảng thi đua nhân viên Lũy kế (theo đúng các môn Lũy kế hiện có)
        let thucHienNganhSuDung: [String: [String: Double]] = {
            if cheDo == .realtime && thucHienTheoNganh.isEmpty {
                return thucHienNhanVienTheoMatHangThang(den: ngay, cheDo: .luyKe)
            }
            return thucHienTheoNganh
        }()
        let matHangSuDung: [DongThiDua] = {
            if cheDo == .realtime && matHang.allSatisfy({ $0.target <= 0.0001 && abs($0.thucHien) <= 0.0001 }) {
                return matHangLuyKe
            }
            return matHang
        }()

        // Tiền tính toán thông tin mặt hàng và chia Target 1 lần duy nhất thay vì lặp lại 16 x 35 lần
        let bangChiaTarget = caiDat.chiaTargetNganhHang
        struct ThongTinMatHangTienXuLy {
            let mh: DongThiDua
            let khoa: String
            let khoaLM: String
            let tapMaDuocGiao: Set<String>
            let targetCaNhan: Double
            let phanTramSieuThi: Double
            let bangTHNganh: [String: Double]
        }
        // Khử trùng lặp tuyệt đối danh sách môn thi đua theo khóa liền mạch kLM trước khi tổng hợp cho nhân viên
        var tapKLMDaXuLy = Set<String>()
        var matHangDuyNhat: [DongThiDua] = []
        for mh in matHangSuDung {
            let kLM = Self.chuanHoaKhoaLienMachThiDua(mh.tenNganhHangGoc.isEmpty ? mh.tenNganhHang : mh.tenNganhHangGoc)
            let khoaCheck = !kLM.isEmpty ? kLM : Self.chuanHoaKhoaSoSanh(mh.tenNganhHang)
            guard !khoaCheck.isEmpty, !tapKLMDaXuLy.contains(khoaCheck) else { continue }
            tapKLMDaXuLy.insert(khoaCheck)
            matHangDuyNhat.append(mh)
        }
        let danhSachMHTienXuLy: [ThongTinMatHangTienXuLy] = matHangDuyNhat.map { mh in
            let k1 = Self.chuanHoaKhoaSoSanh(mh.tenNganhHang)
            let k2 = Self.chuanHoaKhoaSoSanh(mh.tenNganhHangGoc)
            let kLM = Self.chuanHoaKhoaLienMachThiDua(mh.tenNganhHangGoc)
            let bangTHNganh = Self.timBangThucHienNganh(trong: thucHienNganhSuDung, tenHienThi: mh.tenNganhHang, tenGoc: mh.tenNganhHangGoc)
            let tapMa: Set<String>
            if let dsChon = bangChiaTarget[k1] ?? bangChiaTarget[k2] {
                let giao = Set(dsChon).intersection(tatCaMaSet)
                if giao.count >= 14 || giao.isEmpty {
                    tapMa = tatCaMaSet
                } else {
                    tapMa = giao.union(bangTHNganh.keys.filter { tatCaMaSet.contains($0) })
                }
            } else {
                tapMa = tatCaMaSet
            }
            let soNguoi = max(1, tapMa.count)
            let targetQuetChung = bangTHNganh["__target_ca_nhan__"] ?? 0
            let targetSTGoiY = mh.target > 0.0001 ? mh.target : (bangTHNganh["__target_sieu_thi__"] ?? 0)
            let thTuMaTranNV = bangTHNganh["__thuc_hien_sieu_thi__"] ?? 0
            let thucHienSTGoiY = thTuMaTranNV > 0.0001 ? thTuMaTranNV : mh.thucHien
            let targetCaNhanTinh = targetQuetChung > 0.0001 ? targetQuetChung : (targetSTGoiY / Double(soNguoi))
            return ThongTinMatHangTienXuLy(
                mh: mh,
                khoa: k1,
                khoaLM: kLM,
                tapMaDuocGiao: tapMa,
                targetCaNhan: targetCaNhanTinh,
                phanTramSieuThi: targetSTGoiY > 0.0001 ? (thucHienSTGoiY / targetSTGoiY) * 100.0 : mh.phanTramHT,
                bangTHNganh: bangTHNganh
            )
        }

        // Tự động khôi phục dữ liệu nếu lần quét trước bị lệch cột SỐ LƯỢNG sang dtTraThangQD / target
        func chuanHoaItemDTNV(_ rawItem: DoanhThuNhanVienItem) -> DoanhThuNhanVienItem {
            var it = rawItem
            if abs(it.soLuong) < 0.001 && it.dtTraThangQD >= 1.0 && abs(it.doanhThuThuc - it.dtTraThangQD) < 0.001 {
                it.soLuong = it.dtTraThangQD
                let ptThuc: Double
                if it.phanTramHT > 0 && it.phanTramHT <= 100 {
                    ptThuc = it.phanTramHT
                } else if it.target > 0 && it.target <= 100 {
                    ptThuc = it.target
                } else {
                    ptThuc = it.phanTramQuyDoi
                }
                it.phanTramQuyDoi = ptThuc
                it.dtTraThangQD = 0
                it.doanhThuThuc = 0
                it.target = 0
                it.phanTramHT = 0
            } else if it.target > 0 && it.target < 40 && abs(it.target - it.phanTramQuyDoi) < 0.01 {
                it.target = 0
            }
            return it
        }

        // Tiền ánh xạ doanh thu cá nhân theo mã NV 1 lần duy nhất (ưu tiên bản ghi có số liệu > 0 nếu trùng mã giữa 2 ảnh chụp giao nhau)
        var mapDTCaNhan: [String: DoanhThuNhanVienItem] = [:]
        for rawItem in dtNVList {
            let item = chuanHoaItemDTNV(rawItem)
            let maChuan = Self.chuanHoaMaNV(item.maNV)
            let maDich: String?
            if tatCaMaSet.contains(maChuan) {
                maDich = maChuan
            } else if let khop = Self.khopNhanVienQuetVoiQuanLy(maQuet: item.maNV, tenQuet: item.hoTen, dsQuanLy: dsNV) {
                maDich = khop.maNV
            } else {
                maDich = nil
            }
            if let ma = maDich {
                if let cu = mapDTCaNhan[ma] {
                    let diemCu = abs(cu.doanhThuQD) * 1000 + abs(cu.soLuong) * 10 + abs(cu.phanTramQuyDoi)
                    let diemMoi = abs(item.doanhThuQD) * 1000 + abs(item.soLuong) * 10 + abs(item.phanTramQuyDoi)
                    var gop = (diemMoi >= diemCu) ? item : cu
                    let phu = (diemMoi >= diemCu) ? cu : item
                    if abs(gop.doanhThuQD) < 0.0001 && abs(phu.doanhThuQD) > 0.0001 { gop.doanhThuQD = phu.doanhThuQD }
                    if abs(gop.soLuong) < 0.0001 && abs(phu.soLuong) > 0.0001 { gop.soLuong = phu.soLuong }
                    if abs(gop.dtQDKhoanVay) < 0.0001 && abs(phu.dtQDKhoanVay) > 0.0001 { gop.dtQDKhoanVay = phu.dtQDKhoanVay }
                    if abs(gop.phanTramQuyDoi) < 0.0001 && abs(phu.phanTramQuyDoi) > 0.0001 { gop.phanTramQuyDoi = phu.phanTramQuyDoi }
                    if gop.gioCong <= 0.0001 && phu.gioCong > 0.0001 { gop.gioCong = phu.gioCong }
                    if gop.gioCongHoTro <= 0.0001 && phu.gioCongHoTro > 0.0001 { gop.gioCongHoTro = phu.gioCongHoTro }
                    mapDTCaNhan[ma] = gop
                } else {
                    mapDTCaNhan[ma] = item
                }
            }
        }

        let ketQuaChuaXep: [TongHopNhanVien] = dsNV.map { nv in
            let boSungNV = (cheDo == .luyKe) ? bangSucKhoeThang[nv.maNV] : nil
            let mapPTThiDuaSK = boSungNV?.phanTramThiDuaCaNhan
            var cacMonGiao: [MonThiDuaNhanVien] = []
            cacMonGiao.reserveCapacity(danhSachMHTienXuLy.count)
            for info in danhSachMHTienXuLy {
                guard info.tapMaDuocGiao.contains(nv.maNV) else { continue }
                let targetCaNhanNV = (info.bangTHNganh["__target_\(nv.maNV)__"] ?? 0) > 0.0001
                    ? (info.bangTHNganh["__target_\(nv.maNV)__"] ?? 0)
                    : info.targetCaNhan
                let thTuBang = info.bangTHNganh[nv.maNV]
                let ptTuSK = mapPTThiDuaSK?[info.khoaLM] ?? mapPTThiDuaSK?[info.khoa]

                let thucHien: Double
                let phanTramHT: Double
                if let ptSK = ptTuSK {
                    if targetCaNhanNV > 0.0001 {
                        if let th = thTuBang, abs(th) > 0.0001 {
                            thucHien = th
                            let htTinh = (th / targetCaNhanNV) * 100.0
                            phanTramHT = abs(htTinh - ptSK) <= 2.5 ? ptSK : htTinh
                        } else if abs(ptSK) > 0.0001 {
                            let uocTH = (targetCaNhanNV * ptSK) / 100.0
                            thucHien = (uocTH * 100.0).rounded() / 100.0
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
                    phanTramHT = targetCaNhanNV > 0.0001 ? (thucHien / targetCaNhanNV) * 100.0 : 0
                }

                cacMonGiao.append(MonThiDuaNhanVien(
                    khoaNganh: info.khoa,
                    tenNganhHang: info.mh.tenNganhHang,
                    loaiChiTieu: info.mh.loaiChiTieu,
                    thucHien: thucHien,
                    targetCaNhan: targetCaNhanNV,
                    phanTramHT: phanTramHT,
                    phanTramSieuThi: info.phanTramSieuThi
                ))
            }

            cacMonGiao.sort {
                if abs($0.phanTramHT - $1.phanTramHT) > 0.01 { return $0.phanTramHT > $1.phanTramHT }
                if abs($0.thucHien - $1.thucHien) > 0.01 { return $0.thucHien > $1.thucHien }
                return $0.tenNganhHang < $1.tenNganhHang
            }
            let soMonDat = cacMonGiao.filter(\.daDat).count
            let tongMonGiao = cacMonGiao.count
            let phanTramHTTB = tongMonGiao > 0 ? cacMonGiao.map(\.phanTramHT).reduce(0, +) / Double(tongMonGiao) : 0
            let dtCaNhan = mapDTCaNhan[nv.maNV]
            let skBiNhiemMaTran: Bool = {
                guard let sk = boSungNV else { return false }
                let sl = sk.soLuotBillBanHang ?? 0
                if abs(sl - sl.rounded()) > 0.01 { return true }
                return false
            }()
            let boSungHopLe = skBiNhiemMaTran ? nil : boSungNV

            let dtQDCuoi: Double = {
                if let dt = dtCaNhan?.doanhThuQD, abs(dt) > 0.0001 { return dt }
                if let skDT = boSungHopLe?.doanhThuQDSucKhoe, abs(skDT) > 0.0001 { return skDT }
                return dtCaNhan?.doanhThuQD ?? 0
            }()
            let soDonCuoi: Double = {
                if let sl = dtCaNhan?.soLuong, abs(sl) > 0.0001 { return sl }
                if let skSL = boSungHopLe?.soLuotBillBanHang, abs(skSL) > 0.0001 { return skSL }
                return dtCaNhan?.soLuong ?? 0
            }()
            let tiTrongCuoi: Double = {
                if let dtCaNhan, abs(dtCaNhan.phanTramQuyDoi) > 0.0001 { return dtCaNhan.phanTramQuyDoi }
                if let skQD = boSungHopLe?.phanTramQuyDoi, abs(skQD) > 0.0001, abs(skQD - soDonCuoi) > 0.1 { return skQD }
                if let dtCaNhan, abs(dtCaNhan.dtTraThangQD) > 0.0001, abs(dtCaNhan.dtTraThangQD - soDonCuoi) > 0.1 { return dtCaNhan.dtTraThangQD }
                return 0
            }()
            let gioCongTaiSTCuoi: Double = {
                if let gc = dtCaNhan?.gioCong, gc > 0.0001 { return gc }
                if let skGC = boSungNV?.gioCongTaiST, skGC > 0.0001 { return skGC }
                return 0
            }()
            let gioCongHoTroCuoi: Double = {
                if let gcHT = dtCaNhan?.gioCongHoTro, gcHT > 0.0001 { return gcHT }
                if let skGCHT = boSungNV?.gioCongHoTroSTKhac, skGCHT > 0.0001 { return skGCHT }
                return 0
            }()

            return TongHopNhanVien(
                nhanVien: nv,
                soMonDat: soMonDat,
                tongMonGiao: tongMonGiao,
                phanTramHTTB: phanTramHTTB,
                doanhThuQD: dtQDCuoi,
                soLuongDon: soDonCuoi,
                dtQDKhoanVay: dtCaNhan?.dtQDKhoanVay ?? 0,
                dtTraThangQD: (dtCaNhan?.dtTraThangQD ?? 0) > 0 ? (dtCaNhan?.dtTraThangQD ?? 0) : (dtCaNhan?.doanhThuThuc ?? 0),
                phanTramTiTrong: tiTrongCuoi,
                gioCongTaiST: gioCongTaiSTCuoi,
                gioCongHoTro: gioCongHoTroCuoi,
                cacMonGiao: cacMonGiao,
                doanhThuCaNhan: dtCaNhan
            )
        }

        let sapXepAnToan: KieuSapXepNhanVien = (cheDo == .realtime && (sapXep == .soMonHoanThanh || sapXep == .phanTramTB)) ? .doanhThuQD : sapXep
        let ketQua = Self.sapXepDanhSachTongHopNV(ketQuaChuaXep, theo: sapXepAnToan)
        boNhoDemTongHopNV[khoaDem] = ketQua
        return ketQua
    }

    static func sapXepDanhSachTongHopNV(_ ds: [TongHopNhanVien], theo sapXep: KieuSapXepNhanVien) -> [TongHopNhanVien] {
        var ketQua = ds
        switch sapXep {
        case .tenAZ:
            ketQua.sort { NhanVienQuanLy.soSanhAZ($0.nhanVien, $1.nhanVien) }
        case .soMonHoanThanh:
            ketQua.sort {
                if $0.soMonDat != $1.soMonDat { return $0.soMonDat > $1.soMonDat }
                if abs($0.phanTramHTTB - $1.phanTramHTTB) > 0.001 { return $0.phanTramHTTB > $1.phanTramHTTB }
                if abs($0.doanhThuQD - $1.doanhThuQD) > 0.001 { return $0.doanhThuQD > $1.doanhThuQD }
                return NhanVienQuanLy.soSanhAZ($0.nhanVien, $1.nhanVien)
            }
        case .doanhThuQD:
            ketQua.sort {
                if abs($0.doanhThuQD - $1.doanhThuQD) > 0.001 { return $0.doanhThuQD > $1.doanhThuQD }
                if $0.soMonDat != $1.soMonDat { return $0.soMonDat > $1.soMonDat }
                return NhanVienQuanLy.soSanhAZ($0.nhanVien, $1.nhanVien)
            }
        case .phanTramTB:
            ketQua.sort {
                if abs($0.phanTramHTTB - $1.phanTramHTTB) > 0.001 { return $0.phanTramHTTB > $1.phanTramHTTB }
                if $0.soMonDat != $1.soMonDat { return $0.soMonDat > $1.soMonDat }
                return NhanVienQuanLy.soSanhAZ($0.nhanVien, $1.nhanVien)
            }
        case .gioCong:
            ketQua.sort {
                if abs($0.gioCongTaiST - $1.gioCongTaiST) > 0.001 { return $0.gioCongTaiST > $1.gioCongTaiST }
                if abs($0.gioCongHoTro - $1.gioCongHoTro) > 0.001 { return $0.gioCongHoTro > $1.gioCongHoTro }
                if abs($0.doanhThuQD - $1.doanhThuQD) > 0.001 { return $0.doanhThuQD > $1.doanhThuQD }
                return NhanVienQuanLy.soSanhAZ($0.nhanVien, $1.nhanVien)
            }
        }
        return ketQua
    }

    /// Gộp kết quả quét thực hiện nhân viên theo ngành hàng vào dữ liệu ngày (theo chế độ Lũy kế hoặc Realtime).
    /// Nếu ảnh quét theo mẫu chỉ có % nhân viên đạt được (`item.laPhanTram == true`), tự động quy đổi từ % và Target cá nhân được chia (`targetCaNhan = targetMon / soNVChia`) ra số lượng/doanh thu thực hiện.
    func gopKetQuaThiDuaNhanVien(
        hienTai: [String: [String: Double]],
        mangKhoiNV: [KetQuaThiDuaNhanVienKhoi],
        ngay: Date,
        cheDo: LoaiCheDoDoanhThu = .luyKe,
        khoaNganhMacDinh: String? = nil
    ) -> [String: [String: Double]] {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }
        var ketQua = hienTai
        var matHangThang = danhSachMatHangThang(den: ngay, cheDo: cheDo)
        if matHangThang.isEmpty {
            matHangThang = danhSachMatHangThang(den: ngay, cheDo: .luyKe)
        }
        let dlNgay = duLieu(cho: ngay)
        let dsThiDuaNgay = dlNgay.danhSachThiDua(theo: cheDo)

        for khoi in mangKhoiNV {
            let tenLoc = Self.apDungLocTuCaiDat(khoi.tenNganhHang)
            var khoaNganh = Self.chuanHoaKhoaSoSanh(tenLoc)
            let kLMKhoi = Self.chuanHoaKhoaLienMachThiDua(khoi.tenNganhHang)

            let laKhoiNhieuMon = mangKhoiNV.count > 1 || (!khoaNganh.isEmpty && khoi.tenNganhHang != "Ngành hàng" && matHangThang.contains(where: {
                Self.chuanHoaKhoaSoSanh($0.tenNganhHang) == khoaNganh ||
                Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHang) == kLMKhoi
            }))
            if let macDinh = khoaNganhMacDinh, !macDinh.isEmpty, (!laKhoiNhieuMon || khoaNganh.isEmpty) {
                // Khi người dùng bấm trực tiếp vào 1 môn thi đua để nhập ảnh riêng của 1 môn, gắn vào môn đang mở
                khoaNganh = macDinh
            } else if !khoaNganh.isEmpty {
                // ƯU TIÊN 1: Khớp chính xác tuyệt đối theo khóa liền mạch
                if let khopChinhXac = matHangThang.first(where: {
                    let klm1 = Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHang)
                    let klm2 = Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHangGoc)
                    return klm1 == kLMKhoi || klm2 == kLMKhoi
                }) {
                    khoaNganh = Self.chuanHoaKhoaSoSanh(khopChinhXac.tenNganhHang)
                } else if let khop = matHangThang.first(where: {
                    let k = Self.chuanHoaKhoaSoSanh($0.tenNganhHang)
                    let kGoc = Self.chuanHoaKhoaSoSanh($0.tenNganhHangGoc)
                    return k == khoaNganh || kGoc == khoaNganh
                }) {
                    khoaNganh = Self.chuanHoaKhoaSoSanh(khop.tenNganhHang)
                } else if kLMKhoi.count >= 12, let khopTienTo = matHangThang.first(where: {
                    let klm1 = Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHang)
                    let klm2 = Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHangGoc)
                    return Self.khoaLienMachThiDuaKhop(klm1, kLMKhoi) || Self.khoaLienMachThiDuaKhop(klm2, kLMKhoi)
                }) {
                    // ƯU TIÊN 2: Khớp tiền tố dài (>= 12 ký tự) khi bảng Siêu thị bị cắt ngắn cuối tên môn
                    khoaNganh = Self.chuanHoaKhoaSoSanh(khopTienTo.tenNganhHang)
                }
            }
            guard !khoaNganh.isEmpty else { continue }

            // Tìm thông tin môn thi đua để lấy Số đã thực hiện của môn đó (thucHienMon)
            let dongMon = dsThiDuaNgay.first(where: {
                let klm1 = Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHang)
                let klm2 = Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHangGoc)
                return klm1 == kLMKhoi || klm2 == kLMKhoi ||
                       Self.chuanHoaKhoaSoSanh($0.tenNganhHang) == khoaNganh ||
                       Self.chuanHoaKhoaSoSanh($0.tenNganhHangGoc) == khoaNganh
            }) ?? matHangThang.first(where: {
                let klm1 = Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHang)
                let klm2 = Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHangGoc)
                return klm1 == kLMKhoi || klm2 == kLMKhoi ||
                       Self.chuanHoaKhoaSoSanh($0.tenNganhHang) == khoaNganh ||
                       Self.chuanHoaKhoaSoSanh($0.tenNganhHangGoc) == khoaNganh
            })

            let thucHienMon: Double
            if let dongMon, abs(dongMon.thucHien) > 0.0001 {
                thucHienMon = dongMon.thucHien
            } else if abs(khoi.thucHienNganhGoiY) > 0.0001 {
                thucHienMon = khoi.thucHienNganhGoiY
            } else {
                thucHienMon = dongMon?.thucHien ?? 0
            }

            // Gom mọi khóa cũ có cùng khóa liền mạch kLMKhoi về 1 khóa duy nhất để không bao giờ bị trùng ngành hàng
            var bangCu = ketQua[khoaNganh] ?? [:]
            if !kLMKhoi.isEmpty {
                let cacKhoaTrung = ketQua.keys.filter { $0 != khoaNganh && Self.chuanHoaKhoaLienMachThiDua($0) == kLMKhoi }
                for kTrung in cacKhoaTrung {
                    if let duLieuCu = ketQua.removeValue(forKey: kTrung) {
                        for (kNV, vNV) in duLieuCu where bangCu[kNV] == nil {
                            bangCu[kNV] = vNV
                        }
                    }
                }
            }
            // Nếu là quét bảng ma trận nhiều nhân viên (>= 5 NV, không phải quét lẻ 1 phiếu sức khỏe), đặt lại số thực hiện cũ về 0 trước khi ghi số mới để các ô "—" không bị lưu số cũ
            if khoi.danhSach.count >= 5 && !khoi.danhSach.contains(where: { $0.laPhanTramTargetCaNhan }) {
                for k in Array(bangCu.keys) where !k.hasPrefix("__") {
                    bangCu[k] = 0
                }
            }
            if abs(khoi.thucHienNganhGoiY) > 0.0001 || khoi.danhSach.count >= 5 {
                bangCu["__thuc_hien_sieu_thi__"] = khoi.thucHienNganhGoiY
            }
            if khoi.targetNganhGoiY > 0 {
                bangCu["__target_sieu_thi__"] = khoi.targetNganhGoiY
            }
            for item in khoi.danhSach {
                let maLuu: String
                if !caiDat.danhSachNhanVien.isEmpty,
                   let nvKhop = Self.khopNhanVienQuetVoiQuanLy(
                       maQuet: item.maNV,
                       tenQuet: item.hoTen,
                       dsQuanLy: caiDat.danhSachNhanVien
                   ) {
                    maLuu = nvKhop.maNV
                } else {
                    maLuu = Self.chuanHoaMaNV(item.maNV)
                }
                guard !maLuu.isEmpty else { continue }
                if item.target > 0 {
                    bangCu["__target_\(maLuu)__"] = item.target
                    if (bangCu["__target_ca_nhan__"] ?? 0) <= 0 {
                        bangCu["__target_ca_nhan__"] = item.target
                    }
                }
                if item.laPhanTramTargetCaNhan {
                    let soNVChia = max(1, dongMon.map { danhSachMaNVChiaTarget(cho: $0).count } ?? max(1, caiDat.danhSachNhanVien.count))
                    let targetMon = (dongMon?.target ?? 0) > 0 ? (dongMon?.target ?? 0) : khoi.targetNganhGoiY
                    let targetCaNhan = (bangCu["__target_\(maLuu)__"] ?? bangCu["__target_ca_nhan__"] ?? 0) > 0
                        ? (bangCu["__target_\(maLuu)__"] ?? bangCu["__target_ca_nhan__"] ?? 0)
                        : (targetMon / Double(soNVChia))
                    if targetCaNhan > 0 && abs(item.thucHien) > 0.0001 {
                        let soLuongNV = (targetCaNhan * item.thucHien) / 100.0
                        bangCu[maLuu] = ((soLuongNV * 100.0).rounded()) / 100.0
                    } else {
                        bangCu[maLuu] = 0
                    }
                } else if item.laPhanTram {
                    if abs(thucHienMon) > 0.0001 {
                        let soLuongNV = (thucHienMon / 100.0) * item.thucHien
                        let lamTron = ((soLuongNV * 10000.0).rounded()) / 10000.0
                        bangCu[maLuu] = lamTron
                    } else {
                        let targetMon = (dongMon?.target ?? 0) > 0 ? (dongMon?.target ?? 0) : khoi.targetNganhGoiY
                        let soNVChia = max(1, dongMon.map { danhSachMaNVChiaTarget(cho: $0).count } ?? max(1, caiDat.danhSachNhanVien.count))
                        let targetCaNhan = (bangCu["__target_\(maLuu)__"] ?? bangCu["__target_ca_nhan__"] ?? 0) > 0
                            ? (bangCu["__target_\(maLuu)__"] ?? bangCu["__target_ca_nhan__"] ?? 0)
                            : (targetMon / Double(soNVChia))
                        if targetCaNhan > 0 && abs(item.thucHien) > 0.0001 {
                            let soLuongNV = (targetCaNhan * item.thucHien) / 100.0
                            bangCu[maLuu] = ((soLuongNV * 100.0).rounded()) / 100.0
                        } else {
                            bangCu[maLuu] = 0
                        }
                    }
                } else {
                    bangCu[maLuu] = item.thucHien
                }
            }
            ketQua[khoaNganh] = bangCu
        }
        return ketQua
    }

    /// Cập nhật số Thực hiện / Target siêu thị cho các môn ĐÃ CÓ trong bảng Thi đua từ cột TỔNG của ảnh Ma trận Thi đua Nhân viên.
    /// Không tự động thêm môn mới ngoài danh sách Thi đua Lũy kế để danh sách môn của nhân viên luôn trùng khớp với Lũy kế.
    func boSungDanhSachThiDuaTuKhoiNhanVien(
        mangKhoiNV: [KetQuaThiDuaNhanVienKhoi],
        vao dl: inout DuLieuNgayDMX,
        cheDo: LoaiCheDoDoanhThu = .luyKe
    ) {
        guard !mangKhoiNV.isEmpty else { return }
        var dsHienTai = dl.danhSachThiDua(theo: cheDo)
        guard !dsHienTai.isEmpty else { return }
        let thangSo = Int(dl.khoaNgay.dropFirst(5).prefix(2)) ?? TienIchNgay.lich.component(.month, from: Date())
        let tienToThangMacDinh = "T\(thangSo)"
        var coCapNhat = false
        for khoi in mangKhoiNV {
            guard khoi.targetNganhGoiY > 0 || abs(khoi.thucHienNganhGoiY) > 0.0001 else { continue }
            let tenChuan = Self.chuanHoaTenMonThiDuaChuan(khoi.tenNganhHang, tienToThangMacDinh: tienToThangMacDinh)
            guard !tenChuan.isEmpty, tenChuan != "Ngành hàng" else { continue }
            let kSoSanh = Self.chuanHoaKhoaSoSanh(tenChuan)
            let kLM = Self.chuanHoaKhoaLienMachThiDua(tenChuan)
            if let idx = dsHienTai.firstIndex(where: {
                (!kLM.isEmpty && (Self.khoaLienMachThiDuaKhop(Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHang), kLM) || Self.khoaLienMachThiDuaKhop(Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHangGoc), kLM))) ||
                Self.chuanHoaKhoaSoSanh($0.tenNganhHang) == kSoSanh ||
                Self.chuanHoaKhoaSoSanh($0.tenNganhHangGoc) == kSoSanh
            }) {
                if khoi.targetNganhGoiY > 0 {
                    dsHienTai[idx].target = khoi.targetNganhGoiY
                    coCapNhat = true
                }
                if abs(khoi.thucHienNganhGoiY) > 0.0001 || khoi.danhSach.count >= 5 {
                    dsHienTai[idx].thucHien = khoi.thucHienNganhGoiY
                    if dsHienTai[idx].target > 0 {
                        dsHienTai[idx].phanTramHTGoc = ((dsHienTai[idx].thucHien / dsHienTai[idx].target) * 1000.0).rounded() / 10.0
                    }
                    coCapNhat = true
                }
            }
        }
        if coCapNhat {
            dl.ganDanhSachThiDua(dsHienTai, theo: cheDo)
        }
    }

    /// Lọc bỏ các môn thi đua cũ trong `thiDuaNhanVien` & `sucKhoeBoSungNhanVien` không còn nằm trong danh sách môn Thi đua hiện tại
    func dongBoThiDuaNhanVienTheoDanhSachMon(
        vao dl: inout DuLieuNgayDMX,
        cheDo: LoaiCheDoDoanhThu = .luyKe
    ) {
        let dsMon = dl.danhSachThiDua(theo: cheDo)
        var tapKhoaHopLe = Set<String>()
        for mh in dsMon {
            let k1 = Self.chuanHoaKhoaSoSanh(mh.tenNganhHang)
            let k2 = Self.chuanHoaKhoaSoSanh(mh.tenNganhHangGoc)
            let kLM1 = Self.chuanHoaKhoaLienMachThiDua(mh.tenNganhHang)
            let kLM2 = Self.chuanHoaKhoaLienMachThiDua(mh.tenNganhHangGoc)
            for k in [k1, k2, kLM1, kLM2] where !k.isEmpty {
                tapKhoaHopLe.insert(k)
            }
        }

        let tapKLMHopLe = dsMon.flatMap { [Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHang), Self.chuanHoaKhoaLienMachThiDua($0.tenNganhHangGoc)] }.filter { !$0.isEmpty }
        func khopMonHopLe(_ khoa: String) -> Bool {
            guard !tapKhoaHopLe.isEmpty else { return false }
            let kS = Self.chuanHoaKhoaSoSanh(khoa)
            let kLM = Self.chuanHoaKhoaLienMachThiDua(khoa)
            if tapKhoaHopLe.contains(khoa) || tapKhoaHopLe.contains(kS) || (!kLM.isEmpty && tapKhoaHopLe.contains(kLM)) {
                return true
            }
            return !kLM.isEmpty && tapKLMHopLe.contains(where: { Self.khoaLienMachThiDuaKhop($0, kLM) })
        }

        if cheDo == .realtime {
            dl.thiDuaNhanVienRealtime = dl.thiDuaNhanVienRealtime.filter { khopMonHopLe($0.key) }
            return
        }

        dl.thiDuaNhanVien = dl.thiDuaNhanVien.filter { khopMonHopLe($0.key) }
        for ma in Array(dl.sucKhoeBoSungNhanVien.keys) {
            if var mapPT = dl.sucKhoeBoSungNhanVien[ma]?.phanTramThiDuaCaNhan {
                mapPT = mapPT.filter { khopMonHopLe($0.key) }
                dl.sucKhoeBoSungNhanVien[ma]?.phanTramThiDuaCaNhan = mapPT.isEmpty ? nil : mapPT
            }
        }

        khoaTruyCap.lock()
        let tienTo = String(dl.khoaNgay.prefix(7))
        let cacKhoaKhac = cacNgay.keys.filter { $0.hasPrefix(tienTo) && $0 != dl.khoaNgay }
        for kNgay in cacKhoaKhac {
            guard var dlCu = cacNgay[kNgay] else { continue }
            dlCu.thiDuaNhanVien = dlCu.thiDuaNhanVien.filter { khopMonHopLe($0.key) }
            if !dlCu.sucKhoeBoSungNhanVien.isEmpty {
                for ma in Array(dlCu.sucKhoeBoSungNhanVien.keys) {
                    if var mapPT = dlCu.sucKhoeBoSungNhanVien[ma]?.phanTramThiDuaCaNhan {
                        mapPT = mapPT.filter { khopMonHopLe($0.key) }
                        dlCu.sucKhoeBoSungNhanVien[ma]?.phanTramThiDuaCaNhan = mapPT.isEmpty ? nil : mapPT
                    }
                }
            }
            cacNgay[kNgay] = dlCu
        }
        khoaTruyCap.unlock()
    }

    /// Lưu kết quả quét ảnh Phiếu Sức Khỏe & Thi Đua Cá Nhân 27 điểm của nhân viên vào dữ liệu ngày (cập nhật cả Sức khỏe 6 mục Doanh thu + 3 mục Năng suất, Doanh thu NV và Thi đua NV)
    func apDungSucKhoeNhanVienQuetDuoc(
        _ dsSucKhoe: [String: DuLieuSucKhoeBoSungNV],
        vao dl: inout DuLieuNgayDMX,
        ngay: Date,
        cheDo: LoaiCheDoDoanhThu = .luyKe
    ) {
        guard !dsSucKhoe.isEmpty else { return }
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }

        let dsQuanLy = caiDat.danhSachNhanVien
        var matHang = danhSachMatHangThang(den: ngay, cheDo: cheDo)
        if matHang.isEmpty {
            matHang = danhSachMatHangThang(den: ngay, cheDo: .luyKe)
        }

        var mapDTNV: [String: DoanhThuNhanVienItem] = [:]
        for item in dl.doanhThuNhanVien(theo: cheDo) {
            let m = Self.chuanHoaMaNV(item.maNV)
            if !m.isEmpty { mapDTNV[m] = item }
        }
        var bangTDNV = dl.thiDuaNhanVien(theo: cheDo)

        for (maQuet, skMoi) in dsSucKhoe {
            let maChuan = Self.chuanHoaMaNV(maQuet)
            guard !maChuan.isEmpty else { continue }
            let nvKhop = dsQuanLy.first(where: { Self.chuanHoaMaNV($0.maNV) == maChuan })
            let maNV = nvKhop?.maNV ?? maChuan
            let hoTen = nvKhop?.hoTen ?? "NV \(maNV)"

            dl.sucKhoeBoSungNhanVien[maNV] = skMoi
            let tienToThang = String(dl.khoaNgay.prefix(7))
            for kNgay in cacNgay.keys where kNgay.hasPrefix(tienToThang) {
                cacNgay[kNgay]?.sucKhoeBoSungNhanVien[maNV] = skMoi
            }
            let skGop = skMoi

            // Cập nhật DoanhThuNhanVienItem nếu có số liệu Doanh thu QĐ / Số lượt bill / % Quy đổi
            if (skGop.doanhThuQDSucKhoe ?? 0) > 0 || (skGop.soLuotBillBanHang ?? 0) > 0 || (skGop.phanTramQuyDoi ?? 0) > 0 {
                var itemDT = mapDTNV[maNV] ?? DoanhThuNhanVienItem(maNV: maNV, hoTen: hoTen)
                itemDT.maNV = maNV
                itemDT.hoTen = hoTen
                if let dtQD = skGop.doanhThuQDSucKhoe, dtQD > 0 {
                    itemDT.doanhThuQD = dtQD
                }
                if let bill = skGop.soLuotBillBanHang, bill > 0 {
                    itemDT.soLuong = bill
                }
                if let ptQD = skGop.phanTramQuyDoi, ptQD > 0 {
                    itemDT.phanTramQuyDoi = ptQD
                    if itemDT.dtTraThangQD <= 0 { itemDT.dtTraThangQD = ptQD }
                }
                if let mt = skGop.mucTieuTargetQD, mt > 0 {
                    itemDT.target = mt
                }
                if let ptTG = skGop.phanTramTarget, ptTG > 0 {
                    itemDT.phanTramHT = ptTG
                }
                if let ptTC = skGop.phanTramTraCham, ptTC > 0 {
                    itemDT.phanTramTraGop = ptTC
                }
                mapDTNV[maNV] = itemDT
            }

            // Cập nhật bảng thi đua nhân viên cho tất cả các môn (môn nào chưa có mặc định để 0)
            if let bangPT = skGop.phanTramThiDuaCaNhan {
                for mh in matHang {
                    let k1 = Self.chuanHoaKhoaSoSanh(mh.tenNganhHang)
                    let kLM = Self.chuanHoaKhoaLienMachThiDua(mh.tenNganhHangGoc)
                    let pt = bangPT[kLM] ?? bangPT[k1] ?? 0
                    let soNVChia = max(1, danhSachMaNVChiaTarget(cho: mh).count)
                    let targetCaNhan = mh.target / Double(soNVChia)
                    if targetCaNhan > 0 && pt > 0 {
                        let uocTH = (targetCaNhan * pt) / 100.0
                        bangTDNV[k1, default: [:]][maNV] = (uocTH * 100.0).rounded() / 100.0
                    } else if pt <= 0 {
                        bangTDNV[k1, default: [:]][maNV] = 0
                    }
                }
            }
        }

        if !mapDTNV.isEmpty {
            dl.ganDoanhThuNhanVien(Array(mapDTNV.values), theo: cheDo)
        }
        dl.ganThiDuaNhanVien(bangTDNV, theo: cheDo)
    }

    /// Bộ dữ liệu chuẩn Bảng Giờ Công Nhân Viên Lũy Kế (3 cột: NHÂN VIÊN | GIỜ CÔNG TẠI ST LÀM VIỆC | GIỜ CÔNG HỖ TRỢ ST KHÁC)
    static let duLieuChuanGioCongNhanVienLuyKe: [String: (hoTen: String, gioCongTaiST: Double, gioCongHoTro: Double)] = [
        "285688": ("Lê Tuấn", 190.7, 14.0),
        "280417": ("Huỳnh Thành Đạt", 183.3, 14.0),
        "54453":  ("Nguyễn Thanh Dũng", 182.8, 0.0),
        "39665":  ("Nguyễn Hữu Kha", 172.8, 14.0),
        "194649": ("Nguyễn Hoàn Điện", 171.7, 14.0),
        "261423": ("Trần Nam Tùng", 167.8, 1.6),
        "23997":  ("Lê Thị Kim Phượng", 167.3, 23.5),
        "116719": ("Đinh Thị Quỳnh Nga", 164.7, 41.4),
        "207241": ("Huỳnh Tấn Thành", 163.5, 20.0),
        "285681": ("Hồ Ngọc Châu Ánh", 161.5, 20.5),
        "34922":  ("Đỗ Thị Chanh", 161.1, 14.0),
        "186532": ("Đỗ Thị Mỹ Linh", 160.1, 28.0),
        "201962": ("Nguyễn Thị Kim Loan", 155.7, 42.0),
        "293044": ("Võ Ngọc Vĩ", 153.4, 0.0),
        "24939":  ("Phan Hoàng Sơn", 151.8, 14.0),
        "23986":  ("Nguyễn Ngọc Đẩu", 151.7, 33.0),
        "65255":  ("Nguyễn Thị Thu Thảo", 135.1, 13.9),
        "65257":  ("Phan Thương Vĩnh", 105.4, 46.9)
    ]

    /// Gộp kết quả quét Bảng Giờ Công Nhân Viên (Giờ công tại ST làm việc & Giờ công hỗ trợ ST khác) vào dữ liệu tháng mà không làm mất Doanh thu QĐ / Số lượng đơn đã quét trước đó
    @discardableResult
    func apDungGioCongNhanVienQuetDuoc(
        _ dsGioCong: [DoanhThuNhanVienItem],
        vao dl: inout DuLieuNgayDMX,
        ngay: Date,
        cheDo: LoaiCheDoDoanhThu = .luyKe
    ) -> Int {
        guard !dsGioCong.isEmpty else { return 0 }
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }

        let dsQuanLy = caiDat.danhSachNhanVien
        var mapDTNV: [String: DoanhThuNhanVienItem] = [:]
        for item in Self.locSachDanhSachDTNV(dl.doanhThuNhanVien(theo: cheDo)) {
            let ma = Self.chuanHoaMaNV(item.maNV)
            if !ma.isEmpty { mapDTNV[ma] = item }
        }
        if mapDTNV.isEmpty && cheDo == .luyKe {
            for item in doanhThuNhanVienLuyKeThang(cho: ngay) {
                let ma = Self.chuanHoaMaNV(item.maNV)
                if !ma.isEmpty { mapDTNV[ma] = item }
            }
        }

        let tienToThang = String(dl.khoaNgay.prefix(7))
        var daCapNhat = Set<String>()

        for item in dsGioCong {
            let ma: String
            let ten: String
            if !dsQuanLy.isEmpty {
                guard let nvKhop = Self.khopNhanVienQuetVoiQuanLy(maQuet: item.maNV, tenQuet: item.hoTen, dsQuanLy: dsQuanLy) else { continue }
                ma = nvKhop.maNV
                ten = nvKhop.hoTen
            } else {
                ma = Self.chuanHoaMaNV(item.maNV)
                ten = item.hoTen
            }
            guard !ma.isEmpty else { continue }
            guard item.gioCong > 0.0001 || item.gioCongHoTro > 0.0001 || daCapNhat.contains(ma) == false else { continue }

            var hienTai = mapDTNV[ma] ?? DoanhThuNhanVienItem(maNV: ma, hoTen: ten)
            hienTai.maNV = ma
            if !ten.isEmpty { hienTai.hoTen = ten }
            if item.gioCong >= 0 {
                hienTai.gioCong = item.gioCong
            }
            if item.gioCongHoTro >= 0 {
                hienTai.gioCongHoTro = item.gioCongHoTro
            }
            if abs(hienTai.doanhThuQD) < 0.0001 && abs(item.doanhThuQD) > 0.0001 {
                hienTai.doanhThuQD = item.doanhThuQD
            }
            if abs(hienTai.soLuong) < 0.0001 && abs(item.soLuong) > 0.0001 {
                hienTai.soLuong = item.soLuong
            }
            if abs(hienTai.phanTramQuyDoi) < 0.0001 && abs(item.phanTramQuyDoi) > 0.0001 {
                hienTai.phanTramQuyDoi = item.phanTramQuyDoi
            }
            mapDTNV[ma] = hienTai
            daCapNhat.insert(ma)

            if cheDo == .luyKe {
                var skNV = dl.sucKhoeBoSungNhanVien[ma] ?? DuLieuSucKhoeBoSungNV()
                skNV.gioCongTaiST = hienTai.gioCong
                skNV.gioCongHoTroSTKhac = hienTai.gioCongHoTro
                if hienTai.gioCong > 0.001 && hienTai.doanhThuQD > 0.001 && (skNV.dtqdTrenGioCong ?? 0) <= 0.0001 {
                    skNV.dtqdTrenGioCong = ((hienTai.doanhThuQD / hienTai.gioCong) * 100.0).rounded() / 100.0
                }
                dl.sucKhoeBoSungNhanVien[ma] = skNV
                for kNgay in cacNgay.keys where kNgay.hasPrefix(tienToThang) {
                    var skNgay = cacNgay[kNgay]?.sucKhoeBoSungNhanVien[ma] ?? DuLieuSucKhoeBoSungNV()
                    skNgay.gioCongTaiST = hienTai.gioCong
                    skNgay.gioCongHoTroSTKhac = hienTai.gioCongHoTro
                    cacNgay[kNgay]?.sucKhoeBoSungNhanVien[ma] = skNgay
                }
            }
        }

        if !mapDTNV.isEmpty {
            dl.ganDoanhThuNhanVien(Array(mapDTNV.values), theo: cheDo)
        }
        return daCapNhat.count
    }

    /// Xóa dữ liệu thi đua nhân viên của riêng 1 môn (ngành hàng) cụ thể theo chế độ Lũy kế hoặc Realtime
    func xoaThiDuaNhanVienTheoMon(dong: DongThiDua, ngay: Date, cheDo: LoaiCheDoDoanhThu) {
        khoaTruyCap.lock()
        let k1 = Self.chuanHoaKhoaSoSanh(dong.tenNganhHang)
        let k2 = Self.chuanHoaKhoaSoSanh(dong.tenNganhHangGoc)
        let kLM1 = Self.chuanHoaKhoaLienMachThiDua(dong.tenNganhHang)
        let kLM2 = Self.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc)
        let cacKhoaMon = Set([k1, k2, kLM1, kLM2].filter { !$0.isEmpty })
        var dl = duLieu(cho: ngay)

        if cheDo == .realtime {
            for k in cacKhoaMon {
                dl.thiDuaNhanVienRealtime.removeValue(forKey: k)
            }
            khoaTruyCap.unlock()
            luu(dl)
            return
        }

        func laKhoaBiXoa(_ khoa: String) -> Bool {
            let kS = Self.chuanHoaKhoaSoSanh(khoa)
            let kLM = Self.chuanHoaKhoaLienMachThiDua(khoa)
            return cacKhoaMon.contains(khoa) || cacKhoaMon.contains(kS) || (!kLM.isEmpty && cacKhoaMon.contains(kLM))
        }

        dl.thiDuaNhanVien = dl.thiDuaNhanVien.filter { !laKhoaBiXoa($0.key) }
        for ma in Array(dl.sucKhoeBoSungNhanVien.keys) {
            if var mapPT = dl.sucKhoeBoSungNhanVien[ma]?.phanTramThiDuaCaNhan {
                mapPT = mapPT.filter { !laKhoaBiXoa($0.key) }
                dl.sucKhoeBoSungNhanVien[ma]?.phanTramThiDuaCaNhan = mapPT.isEmpty ? nil : mapPT
            }
        }

        let tienTo = String(dl.khoaNgay.prefix(7))
        var cacNgayCanDay: [DuLieuNgayDMX] = []
        for kNgay in cacNgay.keys where kNgay.hasPrefix(tienTo) && kNgay != dl.khoaNgay {
            guard var dlCu = cacNgay[kNgay] else { continue }
            var coXoa = false
            let truocCount = dlCu.thiDuaNhanVien.count
            dlCu.thiDuaNhanVien = dlCu.thiDuaNhanVien.filter { !laKhoaBiXoa($0.key) }
            if dlCu.thiDuaNhanVien.count != truocCount { coXoa = true }
            for ma in Array(dlCu.sucKhoeBoSungNhanVien.keys) {
                if var mapPT = dlCu.sucKhoeBoSungNhanVien[ma]?.phanTramThiDuaCaNhan {
                    let cTruoc = mapPT.count
                    mapPT = mapPT.filter { !laKhoaBiXoa($0.key) }
                    if mapPT.count != cTruoc {
                        dlCu.sucKhoeBoSungNhanVien[ma]?.phanTramThiDuaCaNhan = mapPT.isEmpty ? nil : mapPT
                        coXoa = true
                    }
                }
            }
            if coXoa {
                cacNgay[kNgay] = dlCu
                cacNgayCanDay.append(dlCu)
            }
        }
        khoaTruyCap.unlock()
        luu(dl)
        for dlCu in cacNgayCanDay {
            DichVuDongBo.dungChung.dayDuLieuNgay(dlCu)
        }
    }
}

struct DoanhThuQDTungThangNV {
    let maThang: String      // yyyy-MM
    let nhanThang: String    // MM/yyyy
    let doanhThuQD: Double
}

extension KhoDuLieu {
    /// Trả về danh sách `soThang` tháng gần nhất (maThang: yyyy-MM, nhanThang: MM/yyyy) kết thúc ở tháng của `denNgay`.
    func cacNhanThangGanNhat(denNgay: Date, soThang: Int = 6) -> [(maThang: String, nhanThang: String)] {
        let lich = TienIchNgay.lich
        let dem = max(1, soThang)
        var ketQua: [(maThang: String, nhanThang: String)] = []
        for offset in stride(from: -(dem - 1), through: 0, by: 1) {
            guard let ngayThang = lich.date(byAdding: .month, value: offset, to: denNgay) else { continue }
            let nam = lich.component(.year, from: ngayThang)
            let thang = lich.component(.month, from: ngayThang)
            let ma = String(format: "%04d-%02d", nam, thang)
            let nhan = String(format: "%02d/%04d", thang, nam)
            ketQua.append((maThang: ma, nhanThang: nhan))
        }
        return ketQua
    }

    /// Tổng hợp doanh thu quy đổi lũy kế từng tháng (tối đa `soThang` tháng gần nhất có số, kết thúc ở tháng của `denNgay`),
    /// kết hợp dữ liệu tự động từ `cacNgay` và số liệu nhập tay trong `sucKhoeBoSungNhanVien.doanhThuQDTungThang`.
    func doanhThuQDTungThangCuaNhanVien(maNV: String, denNgay: Date, soThang: Int = 6) -> [DoanhThuQDTungThangNV] {
        let maChuan = KhoDuLieu.chuanHoaMaNV(maNV)
        guard !maChuan.isEmpty else { return [] }
        khoaTruyCap.lock()
        let banSaoCacNgay = cacNgay
        khoaTruyCap.unlock()

        let khoaDen = TienIchNgay.khoa.string(from: denNgay)
        let thangDen = String(khoaDen.prefix(7)) // yyyy-MM

        // 1. Gom ngày mới nhất có DTQĐ > 0 của nhân viên cho từng tháng yyyy-MM <= thangDen
        let tatCaKhoa = banSaoCacNgay.keys.filter { String($0.prefix(7)) <= thangDen }.sorted()
        var theoThang: [String: Double] = [:]
        for khoa in tatCaKhoa {
            guard let dl = banSaoCacNgay[khoa] else { continue }
            let thang = String(khoa.prefix(7))
            if let found = dl.doanhThuNhanVien.first(where: { KhoDuLieu.chuanHoaMaNV($0.maNV) == maChuan }), found.doanhThuQD > 0.0001 {
                theoThang[thang] = found.doanhThuQD
            }
        }

        // 2. Ưu tiên số liệu nhập tay / bổ sung trong sucKhoeBoSungNhanVien.doanhThuQDTungThang (key: "MM/yyyy")
        let bangBoSung = sucKhoeBoSungNhanVienThang(cho: denNgay)
        if let boSung = bangBoSung.first(where: { KhoDuLieu.chuanHoaMaNV($0.key) == maChuan })?.value {
            for (nhanThang, val) in boSung.doanhThuQDTungThang where val > 0.0001 {
                let parts = nhanThang.split(separator: "/")
                guard parts.count == 2, let mInt = Int(parts[0]), let yInt = Int(parts[1]) else { continue }
                let ma = String(format: "%04d-%02d", yInt, mInt)
                if ma <= thangDen {
                    theoThang[ma] = val
                }
            }
        }

        let cacThangCoSo = Array(theoThang.keys.sorted().suffix(max(1, soThang)))
        return cacThangCoSo.map { maThang in
            let parts = maThang.split(separator: "-")
            let nhan = parts.count == 2 ? "\(parts[1])/\(parts[0])" : maThang
            return DoanhThuQDTungThangNV(maThang: maThang, nhanThang: nhan, doanhThuQD: theoThang[maThang] ?? 0)
        }
    }

    /// Lưu doanh thu QĐ nhập tay từng tháng (`nhanThang: "MM/yyyy" -> Double`, <= 0 sẽ xoá số nhập tay của tháng đó).
    func capNhatDoanhThuQDTungThangNhanVien(maNV: String, cho ngay: Date, duLieuMoi: [String: Double]) {
        let maChuan = KhoDuLieu.chuanHoaMaNV(maNV)
        guard !maChuan.isEmpty else { return }

        var dl = duLieu(cho: ngay)
        let khoaGoc = dl.sucKhoeBoSungNhanVien.keys.first(where: { KhoDuLieu.chuanHoaMaNV($0) == maChuan }) ?? maNV
        let boSungThang = sucKhoeBoSungNhanVienThang(cho: ngay)
        let skHienCo = dl.sucKhoeBoSungNhanVien[khoaGoc]
            ?? boSungThang.first(where: { KhoDuLieu.chuanHoaMaNV($0.key) == maChuan })?.value
            ?? DuLieuSucKhoeBoSungNV()

        var skMoi = skHienCo
        for (nhanThang, val) in duLieuMoi {
            if val > 0.0001 {
                skMoi.doanhThuQDTungThang[nhanThang] = val
            } else {
                skMoi.doanhThuQDTungThang.removeValue(forKey: nhanThang)
            }
        }
        dl.sucKhoeBoSungNhanVien[khoaGoc] = skMoi

        // Đồng bộ sang các ngày khác trong cùng tháng để khi đổi ngày không bị mất số nhập tay
        let tienToThang = String(dl.khoaNgay.prefix(7))
        khoaTruyCap.lock()
        for kNgay in cacNgay.keys where kNgay.hasPrefix(tienToThang) && kNgay != dl.khoaNgay {
            var skNgay = cacNgay[kNgay]?.sucKhoeBoSungNhanVien[khoaGoc] ?? DuLieuSucKhoeBoSungNV()
            skNgay.doanhThuQDTungThang = skMoi.doanhThuQDTungThang
            cacNgay[kNgay]?.sucKhoeBoSungNhanVien[khoaGoc] = skNgay
        }
        khoaTruyCap.unlock()

        luu(dl)
    }
}
