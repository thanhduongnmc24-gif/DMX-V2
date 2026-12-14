import UIKit

// MARK: - 1. Màn hình Quản lý Nhân viên (Thêm / Sửa / Xoá / Dán nhanh nhiều NV / Nạp 16 NV mẫu)

final class ManHinhQuanLyNhanVien: UITableViewController {
    private var danhSach = NhanVienQuanLy.sapXepAZ(KhoDuLieu.dungChung.caiDat.danhSachNhanVien)
    private var lenhBotDuocDung = Set(KhoDuLieu.dungChung.caiDat.lenhBotNhanVienDuocDung)
    var khiLuuXong: (([NhanVienQuanLy]) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Nhân viên (\(danhSach.count))"
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(title: "Lưu", style: .done, target: self, action: #selector(luu)),
            UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(them)),
            UIBarButtonItem(image: UIImage(systemName: "doc.on.clipboard"), style: .plain, target: self, action: #selector(moMenuTienIch))
        ]
    }

    @objc private func moMenuTienIch() {
        hienMenuChon(
            tieuDe: "Quản lý danh sách nhân viên",
            cacMuc: [
                MucChonDMX(tieuDe: "🤖 Quyền lệnh Bot nhân viên (\(lenhBotDuocDung.count)/\(CaiDatDMX.tatCaLenhBotNhanVien.count))") { [weak self] in
                    self?.moPopupChonLenhBot()
                },
                MucChonDMX(tieuDe: "📋 Dán nhanh ID / Nhân viên") { [weak self] in
                    self?.hienDanNhanhNhanVien()
                },
                MucChonDMX(tieuDe: "👥 Nạp 16 NV mẫu siêu thị") { [weak self] in
                    self?.napMau()
                },
                MucChonDMX(tieuDe: "Đóng", kieu: .huy)
            ]
        )
    }

    private func moPopupChonLenhBot() {
        let popup = ManHinhChonLenhBotNhanVien(lenhDangBat: lenhBotDuocDung) { [weak self] ketQua in
            guard let self else { return }
            self.lenhBotDuocDung = ketQua
            self.tableView.reloadSections(IndexSet(integer: 0), with: .none)
        }
        let nav = UINavigationController(rootViewController: popup)
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        2
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 0 { return nil }
        return "👥 Danh sách nhân viên (\(danhSach.count))"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 { return 1 }
        return max(1, danhSach.count)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 0 {
            let cell = tableView.dequeueReusableCell(withIdentifier: "LenhPopupBtn") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "LenhPopupBtn")
            cell.textLabel?.numberOfLines = 1
            cell.detailTextLabel?.numberOfLines = 1
            cell.textLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
            cell.textLabel?.textColor = .systemBlue
            cell.textLabel?.text = "🤖 Quyền lệnh Bot nhân viên (\(lenhBotDuocDung.count)/\(CaiDatDMX.tatCaLenhBotNhanVien.count))"
            let dsBat = CaiDatDMX.tatCaLenhBotNhanVien
                .map(\.maLenh)
                .filter { lenhBotDuocDung.contains($0) }
            cell.detailTextLabel?.text = dsBat.isEmpty
                ? "Đang khóa toàn bộ • Bấm để tick chọn lệnh"
                : "Đang bật: \(dsBat.joined(separator: ", "))"
            cell.detailTextLabel?.textColor = .secondaryLabel
            cell.accessoryType = .disclosureIndicator
            return cell
        }

        let cell = tableView.dequeueReusableCell(withIdentifier: "NV") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "NV")
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.lineBreakMode = .byWordWrapping
        cell.textLabel?.adjustsFontSizeToFitWidth = false
        cell.detailTextLabel?.numberOfLines = 0
        cell.detailTextLabel?.lineBreakMode = .byWordWrapping
        cell.detailTextLabel?.adjustsFontSizeToFitWidth = false

        guard !danhSach.isEmpty else {
            cell.textLabel?.text = "Chưa có nhân viên nào. Hãy thêm hoặc nạp mẫu."
            cell.detailTextLabel?.text = nil
            cell.accessoryType = .none
            return cell
        }
        let nv = danhSach[indexPath.row]
        cell.textLabel?.text = "\(indexPath.row + 1). \(nv.hoTen)"
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        let lineId = NhanVienQuanLy.chuanHoaTaiKhoanLine(nv.taiKhoanLine)
        if lineId.isEmpty {
            cell.detailTextLabel?.text = "Mã số: \(nv.maNV) • Bot VPS: Chưa gắn LINE"
            cell.detailTextLabel?.textColor = .secondaryLabel
        } else {
            cell.detailTextLabel?.text = "Mã số: \(nv.maNV) • 🤖 LINE: \(lineId)"
            cell.detailTextLabel?.textColor = .systemBlue
        }
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        indexPath.section == 1 && !danhSach.isEmpty
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 0 {
            moPopupChonLenhBot()
            return
        }
        guard indexPath.row < danhSach.count else { return }
        sua(indexPath.row)
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if indexPath.section == 1, editingStyle == .delete, indexPath.row < danhSach.count {
            danhSach.remove(at: indexPath.row)
            title = "Nhân viên (\(danhSach.count))"
            tableView.reloadData()
        }
    }

    @objc private func them() { hienForm(index: nil) }
    private func sua(_ index: Int) { hienForm(index: index) }

    private func hienForm(index: Int?) {
        let cu = index.map { danhSach[$0] }
        let hop = UIAlertController(
            title: cu == nil ? "Thêm nhân viên" : "Sửa nhân viên",
            message: "Ô thứ 3 nhập LINE ID (u..., gõ /myid trong nhóm để lấy) hoặc đúng Tên hiển thị LINE để Bot VPS chỉ trả số liệu cho đúng nhân viên này.",
            preferredStyle: .alert
        )
        hop.addTextField {
            $0.placeholder = "Mã số (VD: 24939)"
            $0.text = cu?.maNV
            $0.keyboardType = .numberPad
        }
        hop.addTextField {
            $0.placeholder = "Họ và tên (VD: Phan Hoàng Sơn)"
            $0.text = cu?.hoTen
            $0.autocapitalizationType = .words
        }
        hop.addTextField {
            $0.placeholder = "ID LINE (u...) hoặc Tên LINE (Bot VPS)"
            $0.text = cu?.taiKhoanLine
            $0.autocapitalizationType = .none
            $0.autocorrectionType = .no
            $0.clearButtonMode = .whileEditing
        }
        hop.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
            guard let self, let fields = hop.textFields, fields.count >= 3 else { return }
            let ma = (fields[0].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let ten = (fields[1].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let lineId = NhanVienQuanLy.chuanHoaTaiKhoanLine(fields[2].text ?? "")
            guard !ma.isEmpty, !ten.isEmpty else { return }

            if !lineId.isEmpty {
                let normMoi = lineId.lowercased()
                if let trung = self.danhSach.enumerated().first(where: { idx, item in
                    if let index, idx == index { return false }
                    if item.maNV == ma { return false }
                    let normCu = NhanVienQuanLy.chuanHoaTaiKhoanLine(item.taiKhoanLine).lowercased()
                    return !normCu.isEmpty && normCu == normMoi
                })?.element {
                    let canhBao = UIAlertController(
                        title: "Trùng tài khoản Bot VPS",
                        message: "ID/Tên LINE \"\(lineId)\" đang được gắn cho \(trung.hoTen) (\(trung.maNV)). Mỗi nhân viên cần 1 ID LINE riêng để Bot không nhầm số liệu.",
                        preferredStyle: .alert
                    )
                    canhBao.addAction(UIAlertAction(title: "Đã hiểu", style: .default))
                    self.present(canhBao, animated: true)
                    return
                }
            }

            let moi = NhanVienQuanLy(maNV: ma, hoTen: ten, taiKhoanLine: lineId)
            if let index {
                self.danhSach[index] = moi
            } else if let viTri = self.danhSach.firstIndex(where: { $0.maNV == ma }) {
                self.danhSach[viTri] = moi
            } else {
                self.danhSach.append(moi)
            }
            self.danhSach = NhanVienQuanLy.sapXepAZ(self.danhSach)
            self.title = "Nhân viên (\(self.danhSach.count))"
            self.tableView.reloadData()
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hop, animated: true)
    }

    private func hienDanNhanhNhanVien() {
        let hop = UIAlertController(
            title: "Dán nhanh ID / Nhân viên",
            message: "Dán nguyên tin nhắn từ lệnh /layid của Bot OA (dạng MSNV | LINE_ID) để tự động khớp mã số và điền ID cho nhân viên có sẵn, hoặc dán MSNV - Họ tên để thêm mới.",
            preferredStyle: .alert
        )
        hop.addTextField { tf in
            tf.placeholder = "24939 | u123456... hoặc 24939 - Phan Hoàng Sơn"
            if let clip = UIPasteboard.general.string, !clip.isEmpty {
                tf.text = clip
            }
        }
        hop.addAction(UIAlertAction(title: "Nhập từ ô / Clipboard", style: .default) { [weak self] _ in
            guard let self else { return }
            let raw = (hop.textFields?.first?.text ?? UIPasteboard.general.string ?? "")
            self.xuLyChuoiDanNhanh(raw)
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hop, animated: true)
    }

    private func laLineId(_ chuoi: String) -> Bool {
        let sach = chuoi.trimmingCharacters(in: .whitespacesAndNewlines)
        return sach.range(of: "^[uU][0-9a-fA-F]{16,64}$", options: .regularExpression) != nil
    }

    private func xuLyChuoiDanNhanh(_ chuoi: String) {
        let cacDong = chuoi
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cacDong.isEmpty else { return }

        var capNhatIdTheoMa: [(ma: String, lineId: String)] = []
        var nvMoi: [NhanVienQuanLy] = []

        // Ưu tiên 1: Dạng 2 cột MSNV + LINE_ID (VD: 24939 | u1234..., 24939 - u1234..., 24939: u1234..., 24939 u1234...)
        let regMaVaId = try? NSRegularExpression(pattern: "^(\\d{3,10})\\s*(?:[-–:\\t|/,]\\s*|\\s+)([uU][0-9a-fA-F]{16,64})$")
        // Dạng đảo ngược LINE_ID + MSNV
        let regIdVaMa = try? NSRegularExpression(pattern: "^([uU][0-9a-fA-F]{16,64})\\s*(?:[-–:\\t|/,]\\s*|\\s+)(\\d{3,10})$")
        // Dạng 3 cột: MSNV | Họ tên | LINE_ID
        let regBaCotPipe = try? NSRegularExpression(pattern: "^(\\d{3,10})\\s*\\|\\s*(.+?)\\s*\\|\\s*(.+)$")
        let regBaCot = try? NSRegularExpression(pattern: "^(\\d{3,10})\\s*[-–:\\t|,]\\s*(.+?)\\s*[-–:\\t|,]\\s*(.+)$")
        // Dạng 2 cột: MSNV - Họ tên hoặc Họ tên - MSNV
        let regDau = try? NSRegularExpression(pattern: "^(\\d{3,10})\\s*[-–:\\t|/,]\\s*(.+)$")
        let regCuoi = try? NSRegularExpression(pattern: "^(.+?)\\s*[-–:\\t|/,]\\s*(\\d{3,10})$")

        for dong in cacDong {
            let ns = dong as NSString
            let range = NSRange(location: 0, length: ns.length)

            if let m = regMaVaId?.firstMatch(in: dong, range: range) {
                let ma = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
                let lineId = NhanVienQuanLy.chuanHoaTaiKhoanLine(ns.substring(with: m.range(at: 2)))
                capNhatIdTheoMa.append((ma: ma, lineId: lineId))
            } else if let m = regIdVaMa?.firstMatch(in: dong, range: range) {
                let lineId = NhanVienQuanLy.chuanHoaTaiKhoanLine(ns.substring(with: m.range(at: 1)))
                let ma = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
                capNhatIdTheoMa.append((ma: ma, lineId: lineId))
            } else if let m = regBaCotPipe?.firstMatch(in: dong, range: range) {
                let ma = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
                let ten = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
                let lineId = NhanVienQuanLy.chuanHoaTaiKhoanLine(ns.substring(with: m.range(at: 3)))
                nvMoi.append(NhanVienQuanLy(maNV: ma, hoTen: ten, taiKhoanLine: lineId))
            } else if let m = regBaCot?.firstMatch(in: dong, range: range) {
                let ma = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
                let ten = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
                let lineId = NhanVienQuanLy.chuanHoaTaiKhoanLine(ns.substring(with: m.range(at: 3)))
                nvMoi.append(NhanVienQuanLy(maNV: ma, hoTen: ten, taiKhoanLine: lineId))
            } else if let m = regDau?.firstMatch(in: dong, range: range) {
                let ma = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
                let phanHai = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
                if laLineId(phanHai) {
                    capNhatIdTheoMa.append((ma: ma, lineId: NhanVienQuanLy.chuanHoaTaiKhoanLine(phanHai)))
                } else {
                    nvMoi.append(NhanVienQuanLy(maNV: ma, hoTen: phanHai))
                }
            } else if let m = regCuoi?.firstMatch(in: dong, range: range) {
                let phanMot = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
                let ma = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
                if laLineId(phanMot) {
                    capNhatIdTheoMa.append((ma: ma, lineId: NhanVienQuanLy.chuanHoaTaiKhoanLine(phanMot)))
                } else {
                    nvMoi.append(NhanVienQuanLy(maNV: ma, hoTen: phanMot))
                }
            }
        }

        guard !capNhatIdTheoMa.isEmpty || !nvMoi.isEmpty else { return }

        var soDaDienId = 0
        var maKhongKhop: [String] = []
        for item in capNhatIdTheoMa {
            if let i = danhSach.firstIndex(where: { $0.maNV == item.ma }) {
                danhSach[i] = NhanVienQuanLy(
                    maNV: danhSach[i].maNV,
                    hoTen: danhSach[i].hoTen,
                    taiKhoanLine: item.lineId
                )
                soDaDienId += 1
            } else if !maKhongKhop.contains(item.ma) {
                maKhongKhop.append(item.ma)
            }
        }

        var soThemHoacCapNhat = 0
        for nv in nvMoi {
            if let i = danhSach.firstIndex(where: { $0.maNV == nv.maNV }) {
                let giuLine = nv.taiKhoanLine.isEmpty ? danhSach[i].taiKhoanLine : nv.taiKhoanLine
                let giuTen = danhSach[i].hoTen.isEmpty ? nv.hoTen : danhSach[i].hoTen
                danhSach[i] = NhanVienQuanLy(maNV: nv.maNV, hoTen: giuTen, taiKhoanLine: giuLine)
            } else {
                danhSach.append(nv)
            }
            soThemHoacCapNhat += 1
        }

        danhSach = NhanVienQuanLy.sapXepAZ(danhSach)
        title = "Nhân viên (\(danhSach.count))"
        tableView.reloadData()

        if !capNhatIdTheoMa.isEmpty {
            var thongBao = "Đã tự động khớp mã số và điền LINE ID cho \(soDaDienId) nhân viên."
            if soThemHoacCapNhat > 0 {
                thongBao += "\nĐã cập nhật thêm \(soThemHoacCapNhat) nhân viên."
            }
            if !maKhongKhop.isEmpty {
                thongBao += "\n\n⚠️ Bỏ qua \(maKhongKhop.count) mã chưa có trong danh sách: \(maKhongKhop.joined(separator: ", "))"
            }
            thongBao += "\n\n👉 Nhấn nút Lưu ở góc trên phải để đồng bộ lên Bot."
            let tb = UIAlertController(title: "Kết quả dán LINE ID", message: thongBao, preferredStyle: .alert)
            tb.addAction(UIAlertAction(title: "Đã hiểu", style: .default))
            present(tb, animated: true)
        }
    }

    @objc private func napMau() {
        danhSach = NhanVienQuanLy.sapXepAZ(CaiDatDMX.nhanVienMau)
        title = "Nhân viên (\(danhSach.count))"
        tableView.reloadData()
    }

    @objc private func luu() {
        danhSach = NhanVienQuanLy.sapXepAZ(danhSach)
        var cd = KhoDuLieu.dungChung.caiDat
        cd.danhSachNhanVien = danhSach
        cd.lenhBotNhanVienDuocDung = CaiDatDMX.tatCaLenhBotNhanVien
            .map(\.maLenh)
            .filter { lenhBotDuocDung.contains($0) }
        cd.chiaTargetNganhHang = cd.chiaTargetNganhHang.mapValues { ds in
            ds.filter { ma in danhSach.contains { $0.maNV == ma } }
        }
        KhoDuLieu.dungChung.luuCaiDat(cd)
        khiLuuXong?(danhSach)
        navigationController?.popViewController(animated: true)
    }
}

// MARK: - 1B. Popup Tick Chọn Lệnh Bot Nhân Viên Được Dùng

private final class ManHinhChonLenhBotNhanVien: UITableViewController {
    private var lenhDangBat: Set<String>
    private let khiXong: (Set<String>) -> Void

    init(lenhDangBat: Set<String>, khiXong: @escaping (Set<String>) -> Void) {
        self.lenhDangBat = lenhDangBat
        self.khiXong = khiXong
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        capNhatTieuDe()
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 54
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Mặc định",
            style: .plain,
            target: self,
            action: #selector(datMacDinh)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Xong",
            style: .done,
            target: self,
            action: #selector(xong)
        )
    }

    private func capNhatTieuDe() {
        title = "Lệnh Bot NV (\(lenhDangBat.count)/\(CaiDatDMX.tatCaLenhBotNhanVien.count))"
    }

    @objc private func datMacDinh() {
        lenhDangBat = Set(CaiDatDMX.lenhBotNhanVienMacDinh)
        capNhatTieuDe()
        tableView.reloadData()
    }

    @objc private func xong() {
        khiXong(lenhDangBat)
        dismiss(animated: true)
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        "Bot OA & Bot VPS chỉ trả lời các lệnh được tick chọn. Mọi lệnh khác sẽ báo không có quyền; nhắn nội dung không phải lệnh sẽ báo câu lệnh sai kèm gợi ý."
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        CaiDatDMX.tatCaLenhBotNhanVien.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let item = CaiDatDMX.tatCaLenhBotNhanVien[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "LenhPopupItem") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "LenhPopupItem")
        cell.textLabel?.numberOfLines = 0
        cell.detailTextLabel?.numberOfLines = 0
        let daTick = lenhDangBat.contains(item.maLenh)
        cell.textLabel?.text = item.tenHienThi
        cell.textLabel?.font = .systemFont(ofSize: 14.5, weight: daTick ? .semibold : .regular)
        cell.textLabel?.textColor = daTick ? .label : .secondaryLabel
        cell.detailTextLabel?.text = item.moTa
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.accessoryType = daTick ? .checkmark : .none
        cell.tintColor = .systemBlue
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let ma = CaiDatDMX.tatCaLenhBotNhanVien[indexPath.row].maLenh
        if lenhDangBat.contains(ma) {
            lenhDangBat.remove(ma)
        } else {
            lenhDangBat.insert(ma)
        }
        capNhatTieuDe()
        tableView.reloadRows(at: [indexPath], with: .none)
    }
}

// MARK: - 2. Màn hình Chia Target Mặt Hàng Cho Nhân Viên

final class ManHinhChiaTarget: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let ngay: Date
    private var khoaNganhChonMacDinh: String?
    private var caiDat = KhoDuLieu.dungChung.caiDat
    private var danhSachMatHang: [DongThiDua] = []
    private var chiSoMatHangDangChon: Int = 0

    private let nutChonMatHang = UIButton(type: .system)
    private let nhanTomTat = UILabel()
    private let nutSuaTarget = UIButton(type: .system)
    private let bang = UITableView(frame: .zero, style: .insetGrouped)

    init(ngay: Date = Date(), khoaNganhChonMacDinh: String? = nil) {
        self.ngay = ngay
        self.khoaNganhChonMacDinh = khoaNganhChonMacDinh
        super.init(nibName: nil, bundle: nil)
        napLaiDanhSachMatHang()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func napLaiDanhSachMatHang() {
        caiDat = KhoDuLieu.dungChung.caiDat
        caiDat.danhSachNhanVien = NhanVienQuanLy.sapXepAZ(caiDat.danhSachNhanVien)
        let khoaDangChonHienTai = matHangHienTai.map { KhoDuLieu.chuanHoaKhoaSoSanh($0.tenNganhHang) } ?? khoaNganhChonMacDinh
        danhSachMatHang = KhoDuLieu.dungChung.danhSachMatHangThang(den: ngay)
        if let khoa = khoaDangChonHienTai,
           let idx = danhSachMatHang.firstIndex(where: {
               KhoDuLieu.chuanHoaKhoaSoSanh($0.tenNganhHang) == khoa ||
               KhoDuLieu.chuanHoaKhoaSoSanh($0.tenNganhHangGoc) == khoa
           }) {
            chiSoMatHangDangChon = idx
        } else if chiSoMatHangDangChon >= danhSachMatHang.count {
            chiSoMatHangDangChon = max(0, danhSachMatHang.count - 1)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Chia Target Mặt Hàng"
        view.backgroundColor = .systemGroupedBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Lưu", style: .done, target: self, action: #selector(luu))
        taoGiaoDien()
        capNhatGiaoDien()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        napLaiDanhSachMatHang()
        capNhatGiaoDien()
    }

    private func taoGiaoDien() {
        let khungTren = UIView()
        khungTren.backgroundColor = .secondarySystemGroupedBackground
        khungTren.layer.cornerRadius = 12

        nutChonMatHang.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutChonMatHang.titleLabel?.numberOfLines = 0
        nutChonMatHang.titleLabel?.lineBreakMode = .byWordWrapping
        nutChonMatHang.titleLabel?.adjustsFontSizeToFitWidth = false
        nutChonMatHang.contentHorizontalAlignment = .left
        nutChonMatHang.backgroundColor = .systemBackground
        nutChonMatHang.tintColor = .systemBlue
        nutChonMatHang.layer.cornerRadius = 10
        nutChonMatHang.layer.borderWidth = 1
        nutChonMatHang.layer.borderColor = UIColor.systemBlue.withAlphaComponent(0.3).cgColor
        nutChonMatHang.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutChonMatHang.addTarget(self, action: #selector(bamChonMatHang), for: .touchUpInside)

        nhanTomTat.font = .systemFont(ofSize: 13, weight: .semibold)
        nhanTomTat.textColor = .secondaryLabel
        nhanTomTat.numberOfLines = 0
        nhanTomTat.lineBreakMode = .byWordWrapping
        nhanTomTat.adjustsFontSizeToFitWidth = false

        nutSuaTarget.setImage(UIImage(systemName: "pencil.line"), for: .normal)
        nutSuaTarget.setTitle(" Sửa Target & ĐVT (Đồng bộ Thi đua)", for: .normal)
        nutSuaTarget.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutSuaTarget.titleLabel?.numberOfLines = 0
        nutSuaTarget.titleLabel?.lineBreakMode = .byWordWrapping
        nutSuaTarget.titleLabel?.adjustsFontSizeToFitWidth = false
        nutSuaTarget.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.14)
        nutSuaTarget.tintColor = .systemOrange
        nutSuaTarget.layer.cornerRadius = 8
        nutSuaTarget.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutSuaTarget.addTarget(self, action: #selector(bamSuaTargetMatHang), for: .touchUpInside)

        let nutChonHet = UIButton(type: .system)
        nutChonHet.setImage(UIImage(systemName: "checkmark.square.fill"), for: .normal)
        nutChonHet.setTitle(" Chọn tất cả", for: .normal)
        nutChonHet.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutChonHet.titleLabel?.numberOfLines = 0
        nutChonHet.titleLabel?.lineBreakMode = .byWordWrapping
        nutChonHet.titleLabel?.adjustsFontSizeToFitWidth = false
        nutChonHet.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.12)
        nutChonHet.tintColor = .systemBlue
        nutChonHet.layer.cornerRadius = 8
        nutChonHet.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        nutChonHet.addTarget(self, action: #selector(chonTatCa), for: .touchUpInside)

        let nutBoHet = UIButton(type: .system)
        nutBoHet.setImage(UIImage(systemName: "square"), for: .normal)
        nutBoHet.setTitle(" Bỏ chọn tất cả", for: .normal)
        nutBoHet.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutBoHet.titleLabel?.numberOfLines = 0
        nutBoHet.titleLabel?.lineBreakMode = .byWordWrapping
        nutBoHet.titleLabel?.adjustsFontSizeToFitWidth = false
        nutBoHet.backgroundColor = UIColor.systemGray5
        nutBoHet.tintColor = .label
        nutBoHet.layer.cornerRadius = 8
        nutBoHet.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        nutBoHet.addTarget(self, action: #selector(boChonTatCa), for: .touchUpInside)

        let hangNutNhanh = UIStackView(arrangedSubviews: [nutChonHet, nutBoHet])
        hangNutNhanh.axis = .horizontal
        hangNutNhanh.spacing = 8
        hangNutNhanh.distribution = .fillEqually

        let nganTren = UIStackView(arrangedSubviews: [nutChonMatHang, nhanTomTat, nutSuaTarget, hangNutNhanh])
        nganTren.axis = .vertical
        nganTren.spacing = 8
        nganTren.translatesAutoresizingMaskIntoConstraints = false
        khungTren.addSubview(nganTren)

        bang.dataSource = self
        bang.delegate = self
        bang.rowHeight = UITableView.automaticDimension
        bang.estimatedRowHeight = 56

        [khungTren, bang].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }

        NSLayoutConstraint.activate([
            khungTren.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            khungTren.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            khungTren.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            nganTren.topAnchor.constraint(equalTo: khungTren.topAnchor, constant: 12),
            nganTren.leadingAnchor.constraint(equalTo: khungTren.leadingAnchor, constant: 12),
            nganTren.trailingAnchor.constraint(equalTo: khungTren.trailingAnchor, constant: -12),
            nganTren.bottomAnchor.constraint(equalTo: khungTren.bottomAnchor, constant: -12),

            bang.topAnchor.constraint(equalTo: khungTren.bottomAnchor, constant: 4),
            bang.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bang.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bang.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private var matHangHienTai: DongThiDua? {
        guard chiSoMatHangDangChon >= 0 && chiSoMatHangDangChon < danhSachMatHang.count else { return nil }
        return danhSachMatHang[chiSoMatHangDangChon]
    }

    private func luuDanhSachMaNV(_ dsMa: [String], cho mh: DongThiDua) {
        let k1 = KhoDuLieu.chuanHoaKhoaSoSanh(mh.tenNganhHang)
        let k2 = KhoDuLieu.chuanHoaKhoaSoSanh(mh.tenNganhHangGoc)
        if !k1.isEmpty { caiDat.chiaTargetNganhHang[k1] = dsMa }
        if !k2.isEmpty { caiDat.chiaTargetNganhHang[k2] = dsMa }
        KhoDuLieu.dungChung.luuCaiDat(caiDat)
    }

    private func capNhatGiaoDien() {
        guard let mh = matHangHienTai else {
            nutChonMatHang.setTitle("Chưa có mặt hàng nào được quét trong Bảng Thi Đua", for: .normal)
            nhanTomTat.text = "Hãy quét ảnh Thi đua trước để đồng bộ Target chia cho nhân viên."
            nutSuaTarget.isHidden = true
            bang.reloadData()
            return
        }
        nutSuaTarget.isHidden = false
        let dsChon = KhoDuLieu.dungChung.danhSachMaNVChiaTarget(cho: mh, trong: caiDat)
        let soNV = dsChon.count
        let moiNV = soNV > 0 ? mh.target / Double(soNV) : 0

        nutChonMatHang.setTitle("📦 (\(chiSoMatHangDangChon + 1)/\(danhSachMatHang.count)) \(mh.tenNganhHang) [\(mh.loaiChiTieu.maBang)] ▾", for: .normal)
        nhanTomTat.text = "Target Thi đua: \(mh.target.chuoiSoGonVN) (\(mh.loaiChiTieu.maBang)) • Thực hiện: \(mh.thucHien.chuoiSoGonVN)\nĐã chọn: \(soNV)/\(caiDat.danhSachNhanVien.count) NV  →  Mỗi NV: \(moiNV.chuoiSoVN)"
        bang.reloadData()
    }

    @objc private func bamChonMatHang() {
        guard !danhSachMatHang.isEmpty else { return }
        var cacMuc: [MucChonDMX] = []
        for (i, mh) in danhSachMatHang.enumerated() {
            let dsChon = KhoDuLieu.dungChung.danhSachMaNVChiaTarget(cho: mh, trong: caiDat)
            let moiNV = dsChon.isEmpty ? 0 : mh.target / Double(dsChon.count)
            let tieuDe = "\(i + 1). \(mh.tenNganhHang) [\(mh.loaiChiTieu.maBang)] — Target: \(mh.target.chuoiSoGonVN) (\(dsChon.count) NV → \(moiNV.chuoiSoGonVN)/NV)"
            cacMuc.append(MucChonDMX(tieuDe: tieuDe, dangChon: i == chiSoMatHangDangChon) { [weak self] in
                self?.chiSoMatHangDangChon = i
                self?.capNhatGiaoDien()
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(
            tieuDe: "Chọn mặt hàng (\(danhSachMatHang.count) mặt hàng từ Thi đua)",
            cacMuc: cacMuc
        )
    }

    @objc private func bamSuaTargetMatHang() {
        guard let mh = matHangHienTai else { return }
        let hop = UIAlertController(
            title: "Sửa Target: \(mh.tenNganhHang)",
            message: "Target mới và đơn vị tính (DT / SL) sẽ được đồng bộ trực tiếp với Bảng Thi Đua ngoài màn hình chính:",
            preferredStyle: .alert
        )
        hop.addTextField { tf in
            tf.placeholder = "Target tổng (VD: 237.51)"
            tf.keyboardType = .decimalPad
            tf.text = mh.target > 0 ? mh.target.chuoiSoGonVN : ""
        }
        hop.addAction(UIAlertAction(title: "💾 Lưu (ĐVT: DT - Doanh thu)", style: .default) { [weak self] _ in
            self?.luuTargetMoiTuHopThoai(hop, loai: .doanhThu)
        })
        hop.addAction(UIAlertAction(title: "💾 Lưu (ĐVT: SL - Số lượng)", style: .default) { [weak self] _ in
            self?.luuTargetMoiTuHopThoai(hop, loai: .soLuong)
        })
        hop.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        present(hop, animated: true)
    }

    private func luuTargetMoiTuHopThoai(_ hop: UIAlertController, loai: LoaiChiTieuThiDua) {
        guard let mh = matHangHienTai else { return }
        let chuoi = (hop.textFields?.first?.text ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: ".")
        let giaTri: Double
        if let raw = hop.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) {
            if raw.contains(",") && !raw.contains(".") {
                giaTri = Double(raw.replacingOccurrences(of: ",", with: ".")) ?? mh.target
            } else {
                giaTri = Double(raw) ?? Double(chuoi) ?? mh.target
            }
        } else {
            giaTri = mh.target
        }

        KhoDuLieu.dungChung.capNhatTargetNganhHang(
            dongGoc: mh,
            targetMoi: max(0, giaTri),
            loaiChiTieuMoi: loai,
            cho: ngay
        )
        napLaiDanhSachMatHang()
        capNhatGiaoDien()
    }

    @objc private func chonTatCa() {
        guard let mh = matHangHienTai else { return }
        luuDanhSachMaNV(caiDat.danhSachNhanVien.map(\.maNV), cho: mh)
        capNhatGiaoDien()
    }

    @objc private func boChonTatCa() {
        guard let mh = matHangHienTai else { return }
        luuDanhSachMaNV([], cho: mh)
        capNhatGiaoDien()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        matHangHienTai == nil ? 0 : caiDat.danhSachNhanVien.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Chia") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "Chia")
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.lineBreakMode = .byWordWrapping
        cell.textLabel?.adjustsFontSizeToFitWidth = false
        cell.detailTextLabel?.numberOfLines = 0
        cell.detailTextLabel?.lineBreakMode = .byWordWrapping
        cell.detailTextLabel?.adjustsFontSizeToFitWidth = false

        guard let mh = matHangHienTai else { return cell }
        let nv = caiDat.danhSachNhanVien[indexPath.row]
        let ds = KhoDuLieu.dungChung.danhSachMaNVChiaTarget(cho: mh, trong: caiDat)
        let checked = ds.contains(nv.maNV)
        let moiNV = ds.isEmpty ? 0 : mh.target / Double(ds.count)

        cell.textLabel?.text = "\(nv.maNV) - \(nv.hoTen)"
        cell.textLabel?.font = .systemFont(ofSize: 14.5, weight: .bold)
        cell.detailTextLabel?.text = "Target cá nhân: \(checked ? moiNV.chuoiSoVN : "0") (\(mh.loaiChiTieu.maBang))"
        cell.detailTextLabel?.textColor = checked ? .systemBlue : .secondaryLabel
        cell.accessoryType = checked ? .checkmark : .none
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let mh = matHangHienTai, indexPath.row < caiDat.danhSachNhanVien.count else { return }
        let ma = caiDat.danhSachNhanVien[indexPath.row].maNV
        var ds = KhoDuLieu.dungChung.danhSachMaNVChiaTarget(cho: mh, trong: caiDat)
        if let i = ds.firstIndex(of: ma) {
            ds.remove(at: i)
        } else {
            ds.append(ma)
        }
        luuDanhSachMaNV(ds, cho: mh)
        capNhatGiaoDien()
    }

    @objc private func luu() {
        KhoDuLieu.dungChung.luuCaiDat(caiDat)
        navigationController?.popViewController(animated: true)
    }
}
