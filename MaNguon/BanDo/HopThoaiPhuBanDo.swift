import UIKit
import MapKit
import CoreLocation
import Security

final class HopXemLichCaDaQuetViewController: UITableViewController {
    private let cacNhom: [(tieuDe: String, danhSach: [LichTuanMotNguoi])]
    private let khiBamDanLichNV: (() -> Void)?

    init(
        dsPG: [LichTuanMotNguoi],
        dsNV: [LichTuanMotNguoi],
        tieuDePG: String,
        tieuDeNV: String,
        khiBamDanLichNV: (() -> Void)? = nil
    ) {
        var nhom: [(String, [LichTuanMotNguoi])] = []
        if !dsPG.isEmpty { nhom.append((tieuDePG, dsPG)) }
        if !dsNV.isEmpty { nhom.append((tieuDeNV, dsNV)) }
        self.cacNhom = nhom
        self.khiBamDanLichNV = khiBamDanLichNV
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let tong = cacNhom.reduce(0) { $0 + $1.danhSach.count }
        title = "Lịch ca (\(tong) người)"
        if khiBamDanLichNV != nil {
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                title: "📋 Dán lịch NV",
                style: .plain,
                target: self,
                action: #selector(bamDanLichNV)
            )
        }
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 104
    }

    @objc private func bamDanLichNV() {
        let cb = khiBamDanLichNV
        dismiss(animated: true) {
            cb?()
        }
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return cacNhom.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return cacNhom[section].tieuDe
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return cacNhom[section].danhSach.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellXemLichCa"
        let cell = tableView.dequeueReusableCell(withIdentifier: id)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        let nguoi = cacNhom[indexPath.section].danhSach[indexPath.row]
        let nganh = nguoi.nganhHang.isEmpty ? nguoi.nhom.rawValue : "\(nguoi.nhom.rawValue) • \(nguoi.nganhHang)"
        cell.textLabel?.text = "\(nguoi.ten) (\(nganh))"
        cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        cell.textLabel?.textColor = BangMauBCTD.chuChinh
        cell.textLabel?.numberOfLines = 0
        cell.textLabel?.lineBreakMode = .byWordWrapping
        cell.textLabel?.adjustsFontSizeToFitWidth = false

        let tenThuNgan = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
        var dongChiTiet: [String] = []
        for (i, ca) in nguoi.lich7Ngay.enumerated() where i < tenThuNgan.count {
            let caText = [ca.nhanCaGoc, ca.gioLamGoc].filter { !$0.isEmpty }.joined(separator: " ")
            let ranhTag: String
            if ca.dangLamSang && ca.dangLamChieu { ranhTag = "→ Sáng & Chiều" }
            else if ca.dangLamSang { ranhTag = "→ Sáng" }
            else if ca.dangLamChieu { ranhTag = "→ Chiều" }
            else { ranhTag = "(OFF)" }
            let noiDungCa = caText.isEmpty ? "Trống" : caText
            dongChiTiet.append("\(tenThuNgan[i]): \(noiDungCa) \(ranhTag)")
        }

        cell.detailTextLabel?.text = dongChiTiet.joined(separator: "\n")
        cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .medium)
        cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
        cell.detailTextLabel?.numberOfLines = 0
        cell.detailTextLabel?.lineBreakMode = .byWordWrapping
        cell.detailTextLabel?.adjustsFontSizeToFitWidth = false
        cell.selectionStyle = .none
        return cell
    }
}


// MARK: - Sổ Theo Dõi Xoay Tua Theo Tháng (Đảm Bảo 100% PG/NV Đều Đi Phát, Không Bỏ Sót Ai)

final class HopSoXoayTuaThangViewController: UITableViewController {
    private var danhSach: [BanGhiXoayTuaThang]
    private let khiCapNhat: () -> Void

    init(danhSach: [BanGhiXoayTuaThang], khiCapNhat: @escaping () -> Void) {
        self.danhSach = danhSach
        self.khiCapNhat = khiCapNhat
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Xoay tua \(KhoSoXoayTuaThang.nhanThangHienTai())"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Reset tháng", style: .plain, target: self, action: #selector(bamResetThang))
        navigationItem.leftBarButtonItem?.tintColor = BangMauBCTD.doYeuChu
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Đóng", style: .done, target: self, action: #selector(bamDong))
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamResetThang() {
        let ac = UIAlertController(title: "Reset sổ xoay tua tháng?", message: "Xóa bộ đếm lượt phát của \(KhoSoXoayTuaThang.nhanThangHienTai()) để tính lại từ đầu.", preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "Xóa & tính lại", style: .destructive) { [weak self] _ in
            KhoSoXoayTuaThang.dungChung.xoaSoThang()
            self?.danhSach = []
            self?.tableView.reloadData()
            self?.khiCapNhat()
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let chua = danhSach.filter { $0.cacTuanDaPhat.isEmpty }.count
        return "Người 0 lượt xếp trên cùng & tự động được ưu tiên vào tuần tiếp theo (Chưa phát: \(chua)/\(danhSach.count))"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return danhSach.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellSoThang"
        let cell = tableView.dequeueReusableCell(withIdentifier: id)
            ?? UITableViewCell(style: .value1, reuseIdentifier: id)
        let rec = danhSach[indexPath.row]
        let soLan = rec.cacTuanDaPhat.count
        cell.textLabel?.text = "\(rec.tenGoc) (\(rec.nhom.rawValue))"
        cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        cell.textLabel?.textColor = BangMauBCTD.chuChinh

        if soLan == 0 {
            cell.detailTextLabel?.text = "⚠️ 0 lượt (ưu tiên)"
            cell.detailTextLabel?.textColor = BangMauBCTD.doYeuChu
        } else {
            cell.detailTextLabel?.text = "✅ \(soLan) lượt"
            cell.detailTextLabel?.textColor = BangMauBCTD.xanhDatChu
        }
        cell.detailTextLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        cell.selectionStyle = .none
        return cell
    }
}

// MARK: - Hộp Quản Lý Từ Khóa & Đối Thủ Đã Loại Trừ

final class HopQuanLyLoaiTruDoiThuViewController: UITableViewController {
    private let khiThayDoi: ([DiaDiemQuet]) -> Void
    private var dsTuKhoa: [String] = []
    private var dsDiaDiem: [DoiThuBiLoaiTru] = []

    init(khiThayDoi: @escaping ([DiaDiemQuet]) -> Void) {
        self.khiThayDoi = khiThayDoi
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError("Khong ho tro coder") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "🚫 Lọc & Loại Trừ Đối Thủ"
        view.backgroundColor = BangMauBCTD.nenTrang
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "+ Từ khóa", style: .plain, target: self, action: #selector(bamThemTuKhoa))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Xong", style: .done, target: self, action: #selector(bamDong))
        taiDuLieu()
    }

    private func taiDuLieu() {
        dsTuKhoa = KhoLoaiTruDoiThu.dungChung.layDanhSachTuKhoa()
        dsDiaDiem = KhoLoaiTruDoiThu.dungChung.layDanhSachDiaDiemBiLoai()
        tableView.reloadData()
    }

    @objc private func bamDong() {
        dismiss(animated: true)
    }

    @objc private func bamThemTuKhoa() {
        let ac = UIAlertController(
            title: "Thêm từ khóa loại trừ đối thủ",
            message: "Nhập 1 hoặc nhiều từ khóa cách nhau bởi dấu phẩy (VD: điện cơ, sửa chữa, cầm đồ). Mọi cửa hàng chứa từ khóa này sẽ không đưa vào mục Đối thủ.",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = "VD: điện cơ, sửa chữa, cầm đồ..."
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Thêm", style: .default) { [weak self] _ in
            guard let self else { return }
            let raw = ac.textFields?.first?.text ?? ""
            let daThem = KhoLoaiTruDoiThu.dungChung.themTuKhoa(raw)
            if daThem > 0 {
                self.taiDuLieu()
                self.khiThayDoi([])
            }
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 3
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0:
            return "🏷️ Từ khóa loại trừ tự động (\(dsTuKhoa.count)) — vuốt trái để xóa"
        case 1:
            return "🚫 Đối thủ đã loại trừ riêng (\(dsDiaDiem.count)) — bấm hoặc vuốt để khôi phục"
        default:
            return "Thao tác nhanh"
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 0 {
            return "Mặc định có sẵn từ khóa \"điện cơ\". Bạn có thể thêm nhiều từ khóa bất kỳ (không phân biệt hoa/thường hay dấu tiếng Việt)."
        }
        if section == 1 {
            return "Khi bấm vào 1 đối thủ trên bản đồ hoặc trong bảng chi tiết, bạn có thể chọn \"Loại trừ đối thủ này\" — các lần quét sau vẫn tự động ghi nhớ."
        }
        return nil
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return max(1, dsTuKhoa.count)
        case 1: return max(1, dsDiaDiem.count)
        default: return 2
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellLocDoiThu"
        let cell = tableView.dequeueReusableCell(withIdentifier: id)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        cell.accessoryType = .none
        cell.accessoryView = nil

        if indexPath.section == 0 {
            if dsTuKhoa.isEmpty {
                cell.textLabel?.text = "Chưa có từ khóa loại trừ nào (bấm \"+ Từ khóa\" ở góc trên trái)."
                cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
                cell.textLabel?.textColor = BangMauBCTD.chuMo
                cell.textLabel?.numberOfLines = 0
                cell.detailTextLabel?.text = nil
                cell.selectionStyle = .none
            } else {
                cell.textLabel?.text = "🏷️  \(dsTuKhoa[indexPath.row])"
                cell.textLabel?.font = .systemFont(ofSize: 14.5, weight: .bold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                cell.textLabel?.numberOfLines = 0
                cell.detailTextLabel?.text = "Vuốt sang trái để xóa từ khóa"
                cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .regular)
                cell.detailTextLabel?.textColor = BangMauBCTD.chuMo
                cell.selectionStyle = .none
            }
            return cell
        }

        if indexPath.section == 1 {
            if dsDiaDiem.isEmpty {
                cell.textLabel?.text = "Chưa loại trừ riêng đối thủ nào."
                cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
                cell.textLabel?.textColor = BangMauBCTD.chuMo
                cell.textLabel?.numberOfLines = 0
                cell.detailTextLabel?.text = nil
                cell.selectionStyle = .none
            } else {
                let item = dsDiaDiem[indexPath.row]
                cell.textLabel?.text = item.ten
                cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                cell.textLabel?.numberOfLines = 0
                let dc = item.diaChi.isEmpty ? "" : "\(item.diaChi) • "
                cell.detailTextLabel?.text = "\(dc)Đã loại lúc \(item.ngayLoaiTru) (chạm để khôi phục)"
                cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .regular)
                cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
                cell.detailTextLabel?.numberOfLines = 0
                cell.selectionStyle = .default
            }
            return cell
        }

        cell.detailTextLabel?.text = nil
        cell.selectionStyle = .default
        if indexPath.row == 0 {
            cell.textLabel?.text = "➕ Thêm từ khóa loại trừ mới"
            cell.textLabel?.font = .systemFont(ofSize: 14.5, weight: .bold)
            cell.textLabel?.textColor = BangMauBCTD.xanhChuDao
        } else {
            cell.textLabel?.text = "♻️ Khôi phục tất cả đối thủ đã loại (\(dsDiaDiem.count))"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
            cell.textLabel?.textColor = dsDiaDiem.isEmpty ? BangMauBCTD.chuMo : BangMauBCTD.doYeuChu
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1 && !dsDiaDiem.isEmpty {
            let item = dsDiaDiem[indexPath.row]
            let ac = UIAlertController(
                title: "Khôi phục đối thủ?",
                message: "Đưa \"\(item.ten)\" quay lại danh sách Đối thủ.",
                preferredStyle: .alert
            )
            ac.addAction(UIAlertAction(title: "Khôi phục", style: .default) { [weak self] _ in
                guard let self else { return }
                if let kp = KhoLoaiTruDoiThu.dungChung.khoiPhucDiaDiem(id: item.id) {
                    self.taiDuLieu()
                    self.khiThayDoi([kp.thanhDiaDiemQuet()])
                }
            })
            ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
            present(ac, animated: true)
            return
        }

        if indexPath.section == 2 {
            if indexPath.row == 0 {
                bamThemTuKhoa()
            } else if !dsDiaDiem.isEmpty {
                let ac = UIAlertController(
                    title: "Khôi phục tất cả \(dsDiaDiem.count) đối thủ?",
                    message: "Toàn bộ đối thủ đã loại trừ riêng sẽ được đưa trở lại danh sách (các từ khóa loại trừ vẫn giữ nguyên).",
                    preferredStyle: .alert
                )
                ac.addAction(UIAlertAction(title: "Khôi phục tất cả", style: .destructive) { [weak self] _ in
                    guard let self else { return }
                    let tatCa = KhoLoaiTruDoiThu.dungChung.xoaTatCaDiaDiemBiLoai().map { $0.thanhDiaDiemQuet() }
                    self.taiDuLieu()
                    self.khiThayDoi(tatCa)
                })
                ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
                present(ac, animated: true)
            }
        }
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        if indexPath.section == 0 && !dsTuKhoa.isEmpty {
            let xoa = UIContextualAction(style: .destructive, title: "Xóa") { [weak self] _, _, done in
                guard let self else { done(false); return }
                KhoLoaiTruDoiThu.dungChung.xoaTuKhoa(tai: indexPath.row)
                self.taiDuLieu()
                self.khiThayDoi([])
                done(true)
            }
            return UISwipeActionsConfiguration(actions: [xoa])
        }
        if indexPath.section == 1 && !dsDiaDiem.isEmpty {
            let item = dsDiaDiem[indexPath.row]
            let kp = UIContextualAction(style: .normal, title: "Khôi phục") { [weak self] _, _, done in
                guard let self else { done(false); return }
                if let restored = KhoLoaiTruDoiThu.dungChung.khoiPhucDiaDiem(id: item.id) {
                    self.taiDuLieu()
                    self.khiThayDoi([restored.thanhDiaDiemQuet()])
                }
                done(true)
            }
            kp.backgroundColor = BangMauBCTD.xanhLaDam
            return UISwipeActionsConfiguration(actions: [kp])
        }
        return nil
    }
}

// MARK: - Hộp Chỉnh Sửa Tuyến Đường & Danh Sách Điểm Dừng Phát Tờ Rơi

final class HopChinhSuaTuyenPhatToRoiViewController: UITableViewController {
    private var tuyen: TuyenPhatToRoiMaTran
    private let tamToaDo: CLLocationCoordinate2D
    private let coTheXoaTuyen: Bool
    private let khiLuu: (TuyenPhatToRoiMaTran) -> Void
    private let khiChinhTrenBanDo: (TuyenPhatToRoiMaTran) -> Void
    private let khiXoaTuyen: () -> Void

    init(
        tuyen: TuyenPhatToRoiMaTran,
        tamToaDo: CLLocationCoordinate2D,
        coTheXoaTuyen: Bool,
        khiLuu: @escaping (TuyenPhatToRoiMaTran) -> Void,
        khiChinhTrenBanDo: @escaping (TuyenPhatToRoiMaTran) -> Void,
        khiXoaTuyen: @escaping () -> Void
    ) {
        self.tuyen = tuyen
        self.tamToaDo = tamToaDo
        self.coTheXoaTuyen = coTheXoaTuyen
        self.khiLuu = khiLuu
        self.khiChinhTrenBanDo = khiChinhTrenBanDo
        self.khiXoaTuyen = khiXoaTuyen
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError("Khong ho tro coder") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "✏️ Chỉnh sửa tuyến"
        view.backgroundColor = BangMauBCTD.nenTrang
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Hủy", style: .plain, target: self, action: #selector(bamHuy))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Lưu", style: .done, target: self, action: #selector(bamLuu))
        tableView.setEditing(true, animated: false)
        tableView.allowsSelectionDuringEditing = true
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
    }

    @objc private func bamHuy() {
        dismiss(animated: true)
    }

    @objc private func bamLuu() {
        dongBoToaDoVaThongKe()
        let ketQua = tuyen
        let luuCallback = khiLuu
        dismiss(animated: true) {
            luuCallback(ketQua)
        }
    }

    private func dongBoToaDoVaThongKe(giuDuongThucTe: Bool = false) {
        var coords: [[Double]] = [[tamToaDo.latitude, tamToaDo.longitude]]
        for d in tuyen.cacDiemMucTieu {
            coords.append([d.viDo, d.kinhDo])
        }
        tuyen.cacToaDo = coords
        tuyen.soDiemNong = tuyen.cacDiemMucTieu.count
        if tuyen.cacDiemMucTieu.isEmpty {
            tuyen.moTaDiemNong = "Chạm bản đồ để thêm điểm dừng phát tờ rơi"
        } else if tuyen.moTaDiemNong.isEmpty || tuyen.moTaDiemNong.hasPrefix("Chạm bản đồ") {
            let top = tuyen.cacDiemMucTieu.prefix(4).map { $0.ten }.joined(separator: ", ")
            tuyen.moTaDiemNong = tuyen.cacDiemMucTieu.count > 4 ? "\(top) (+\(tuyen.cacDiemMucTieu.count - 4) điểm)" : top
        }
        if !giuDuongThucTe {
            tuyen.toaDoDuongThucTe = []
            tuyen.laDuongThucTe = false
            var tongMet = 0.0
            for i in 1..<coords.count {
                let p1 = CLLocation(latitude: coords[i - 1][0], longitude: coords[i - 1][1])
                let p2 = CLLocation(latitude: coords[i][0], longitude: coords[i][1])
                tongMet += p1.distance(from: p2) * 1.28
            }
            tuyen.tongQuangDuongMet = tongMet
            tuyen.thoiGianXeMayPhut = tuyen.cacDiemMucTieu.isEmpty ? 0 : BoDanDuongTuyenThucTe.tinhThoiGianXeMayPhut(quangDuongMet: tongMet)
            tuyen.thoiGianDiBoPhut = tuyen.cacDiemMucTieu.isEmpty ? 0 : BoDanDuongTuyenThucTe.tinhThoiGianDiBoPhut(quangDuongMet: tongMet)
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 3
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0:
            return "Thông tin tuyến phát tờ rơi"
        case 1:
            return "📍 Các điểm dừng theo thứ tự (\(tuyen.cacDiemMucTieu.count)) — Kéo ≡ để đổi thứ tự"
        default:
            return "Thao tác tuyến"
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 1 {
            return "Chạm vào 1 điểm dừng để đổi tên. Kéo biểu tượng ≡ bên phải để sắp xếp lại thứ tự đi. Bấm nút đỏ bên trái để xóa điểm."
        }
        return nil
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return 3
        case 1: return max(1, tuyen.cacDiemMucTieu.count)
        default: return coTheXoaTuyen ? 4 : 3
        }
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        return indexPath.section == 1 && !tuyen.cacDiemMucTieu.isEmpty
    }

    override func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        return indexPath.section == 1 && tuyen.cacDiemMucTieu.count > 1
    }

    override func tableView(_ tableView: UITableView, targetIndexPathForMoveFromRowAt sourceIndexPath: IndexPath, toProposedIndexPath proposedDestinationIndexPath: IndexPath) -> IndexPath {
        if proposedDestinationIndexPath.section != 1 {
            let row = proposedDestinationIndexPath.section < 1 ? 0 : max(0, tuyen.cacDiemMucTieu.count - 1)
            return IndexPath(row: row, section: 1)
        }
        return proposedDestinationIndexPath
    }

    override func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard sourceIndexPath.section == 1, destinationIndexPath.section == 1,
              sourceIndexPath.row < tuyen.cacDiemMucTieu.count else { return }
        let item = tuyen.cacDiemMucTieu.remove(at: sourceIndexPath.row)
        let dich = min(destinationIndexPath.row, tuyen.cacDiemMucTieu.count)
        tuyen.cacDiemMucTieu.insert(item, at: dich)
        dongBoToaDoVaThongKe()
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete && indexPath.section == 1 && indexPath.row < tuyen.cacDiemMucTieu.count {
            tuyen.cacDiemMucTieu.remove(at: indexPath.row)
            dongBoToaDoVaThongKe()
            tableView.reloadData()
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "CellChinhTuyen"
        let cell = tableView.dequeueReusableCell(withIdentifier: id)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        cell.accessoryType = .none
        cell.textLabel?.numberOfLines = 0
        cell.detailTextLabel?.numberOfLines = 0

        if indexPath.section == 0 {
            if indexPath.row == 0 {
                cell.textLabel?.text = "🏷️ Tên tuyến: \(tuyen.ten)"
                cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
                cell.textLabel?.textColor = tuyen.mauTuyen
                cell.detailTextLabel?.text = "Chạm để đổi tên tuyến"
                cell.detailTextLabel?.textColor = BangMauBCTD.chuMo
                cell.selectionStyle = .default
            } else if indexPath.row == 1 {
                cell.textLabel?.text = "📝 Ghi chú tuyến"
                cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                cell.detailTextLabel?.text = tuyen.moTaDiemNong.isEmpty ? "Chạm để nhập mô tả khu vực phát" : tuyen.moTaDiemNong
                cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
                cell.selectionStyle = .default
            } else {
                let km = BoDanDuongTuyenThucTe.dinhDangKhoangCach(tuyen.tongQuangDuongMet)
                let xm = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianXeMayPhut)
                let db = BoDanDuongTuyenThucTe.dinhDangPhut(tuyen.thoiGianDiBoPhut)
                cell.textLabel?.text = "🚩 Xuất phát: \(tuyen.tenDiemXuatPhat.isEmpty ? "Siêu thị" : tuyen.tenDiemXuatPhat)"
                cell.textLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                cell.detailTextLabel?.text = tuyen.cacDiemMucTieu.isEmpty
                    ? "Chưa có điểm dừng nào"
                    : "📏 \(km) • 🛵 ~\(xm) • 🚶 ~\(db)"
                cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
                cell.selectionStyle = .none
            }
            return cell
        }

        if indexPath.section == 1 {
            if tuyen.cacDiemMucTieu.isEmpty {
                cell.textLabel?.text = "Chưa có điểm dừng nào. Hãy chọn \"📍 Thêm điểm trên bản đồ\" hoặc \"🔍 Tìm đường/địa chỉ\" bên dưới."
                cell.textLabel?.font = .systemFont(ofSize: 13, weight: .medium)
                cell.textLabel?.textColor = BangMauBCTD.chuMo
                cell.detailTextLabel?.text = nil
                cell.selectionStyle = .none
            } else {
                let d = tuyen.cacDiemMucTieu[indexPath.row]
                cell.textLabel?.text = "#\(indexPath.row + 1)  \(d.ten)"
                cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
                cell.textLabel?.textColor = BangMauBCTD.chuChinh
                let toaDoText = String(format: "%.5f, %.5f", d.viDo, d.kinhDo)
                cell.detailTextLabel?.text = d.diaChi.isEmpty ? "Chạm để đổi tên • \(toaDoText)" : "\(d.diaChi) • Chạm để đổi tên"
                cell.detailTextLabel?.font = .systemFont(ofSize: 11.5, weight: .regular)
                cell.detailTextLabel?.textColor = BangMauBCTD.chuPhu
                cell.selectionStyle = .default
            }
            return cell
        }

        cell.detailTextLabel?.text = nil
        cell.selectionStyle = .default
        switch indexPath.row {
        case 0:
            cell.textLabel?.text = "🔍 Tìm tên đường / địa chỉ để thêm điểm"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
            cell.textLabel?.textColor = BangMauBCTD.xanhChuDao
        case 1:
            cell.textLabel?.text = "📍 Chấm / kéo điểm trực tiếp trên bản đồ"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
            cell.textLabel?.textColor = BangMauBCTD.xanhLaDam
        case 2:
            cell.textLabel?.text = "🔄 Đảo ngược chiều đi của tuyến"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
            cell.textLabel?.textColor = tuyen.cacDiemMucTieu.count >= 2 ? BangMauBCTD.chuChinh : BangMauBCTD.chuMo
        default:
            cell.textLabel?.text = "🗑️ Xóa tuyến này"
            cell.textLabel?.font = .systemFont(ofSize: 14, weight: .bold)
            cell.textLabel?.textColor = BangMauBCTD.doYeuChu
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        if indexPath.section == 0 {
            if indexPath.row == 0 {
                moHopSuaChuoi(tieuDe: "Đổi tên tuyến", giaTriCu: tuyen.ten, goiY: "VD: Tuyến 1 — Đường Quang Trung") { [weak self] moi in
                    guard let self, !moi.isEmpty else { return }
                    self.tuyen.ten = moi
                    self.tableView.reloadSections(IndexSet(integer: 0), with: .none)
                }
            } else if indexPath.row == 1 {
                moHopSuaChuoi(tieuDe: "Ghi chú / khu vực phát", giaTriCu: tuyen.moTaDiemNong, goiY: "VD: Trục đường chính & khu dân cư phía Đông") { [weak self] moi in
                    guard let self else { return }
                    self.tuyen.moTaDiemNong = moi
                    self.tableView.reloadSections(IndexSet(integer: 0), with: .none)
                }
            }
            return
        }

        if indexPath.section == 1 && indexPath.row < tuyen.cacDiemMucTieu.count {
            let d = tuyen.cacDiemMucTieu[indexPath.row]
            let ac = UIAlertController(title: "Sửa điểm dừng #\(indexPath.row + 1)", message: nil, preferredStyle: .alert)
            ac.addTextField { tf in
                tf.placeholder = "Tên điểm dừng..."
                tf.text = d.ten
                tf.clearButtonMode = .whileEditing
            }
            ac.addTextField { tf in
                tf.placeholder = "Địa chỉ / ghi chú (tùy chọn)..."
                tf.text = d.diaChi
                tf.clearButtonMode = .whileEditing
            }
            ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self, weak ac] _ in
                guard let self, indexPath.row < self.tuyen.cacDiemMucTieu.count else { return }
                let tenMoi = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let dcMoi = (ac?.textFields?.count ?? 0) > 1 ? (ac?.textFields?[1].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : d.diaChi
                if !tenMoi.isEmpty {
                    self.tuyen.cacDiemMucTieu[indexPath.row].ten = tenMoi
                }
                self.tuyen.cacDiemMucTieu[indexPath.row].diaChi = dcMoi
                self.tableView.reloadRows(at: [indexPath], with: .none)
            })
            ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
            present(ac, animated: true)
            return
        }

        if indexPath.section == 2 {
            switch indexPath.row {
            case 0:
                moHopTimDiaChiThemDiem()
            case 1:
                dongBoToaDoVaThongKe()
                let ketQua = tuyen
                let chinhCallback = khiChinhTrenBanDo
                dismiss(animated: true) {
                    chinhCallback(ketQua)
                }
            case 2:
                guard tuyen.cacDiemMucTieu.count >= 2 else { return }
                tuyen.cacDiemMucTieu.reverse()
                dongBoToaDoVaThongKe()
                tableView.reloadData()
            default:
                let ac = UIAlertController(
                    title: "Xóa “\(tuyen.ten)”?",
                    message: "Tuyến này và các lịch phân công gắn với tuyến này sẽ bị xóa khỏi bản đồ.",
                    preferredStyle: .alert
                )
                ac.addAction(UIAlertAction(title: "Xóa tuyến", style: .destructive) { [weak self] _ in
                    guard let self else { return }
                    let xoaCallback = self.khiXoaTuyen
                    self.dismiss(animated: true) {
                        xoaCallback()
                    }
                })
                ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
                present(ac, animated: true)
            }
        }
    }

    private func moHopSuaChuoi(tieuDe: String, giaTriCu: String, goiY: String, khiLuu: @escaping (String) -> Void) {
        let ac = UIAlertController(title: tieuDe, message: nil, preferredStyle: .alert)
        ac.addTextField { tf in
            tf.placeholder = goiY
            tf.text = giaTriCu
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak ac] _ in
            let text = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            khiLuu(text)
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    private func moHopTimDiaChiThemDiem() {
        let ac = UIAlertController(
            title: "Thêm điểm dừng vào tuyến",
            message: "Nhập tên đường, khu dân cư, ngã tư hoặc địa chỉ gần siêu thị để tìm và thêm vào tuyến.",
            preferredStyle: .alert
        )
        ac.addTextField { tf in
            tf.placeholder = "VD: Đường Quang Trung, Ngã tư..."
            tf.clearButtonMode = .whileEditing
        }
        ac.addAction(UIAlertAction(title: "Tìm", style: .default) { [weak self, weak ac] _ in
            guard let self else { return }
            let tuKhoa = (ac?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tuKhoa.isEmpty else { return }
            self.timVaChonDiaChiThemDiem(tuKhoa: tuKhoa)
        })
        ac.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(ac, animated: true)
    }

    private func timVaChonDiaChiThemDiem(tuKhoa: String) {
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = tuKhoa
        req.region = MKCoordinateRegion(center: tamToaDo, latitudinalMeters: 10000, longitudinalMeters: 10000)
        MKLocalSearch(request: req).start { [weak self] resp, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let items = Array((resp?.mapItems ?? []).prefix(6))
                guard !items.isEmpty else {
                    let tb = UIAlertController(title: "Không tìm thấy địa điểm", message: "Thử nhập rõ hơn tên đường kèm quận/huyện, hoặc chọn \"Chấm điểm trực tiếp trên bản đồ\".", preferredStyle: .alert)
                    tb.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(tb, animated: true)
                    return
                }
                let chon = UIAlertController(title: "Chọn điểm dừng muốn thêm", message: "Kết quả cho “\(tuKhoa)”", preferredStyle: .actionSheet)
                for item in items {
                    let ten = item.name ?? tuKhoa
                    let dc = [item.placemark.thoroughfare, item.placemark.subLocality, item.placemark.locality].compactMap { $0 }.joined(separator: ", ")
                    let nhan = dc.isEmpty ? ten : "\(ten) — \(dc)"
                    chon.addAction(UIAlertAction(title: "📍 \(nhan)", style: .default) { [weak self] _ in
                        guard let self else { return }
                        let c = item.placemark.coordinate
                        let diemMoi = DiemMucTieuTuyen(
                            id: "diem_\(UUID().uuidString.prefix(8))",
                            ten: ten,
                            diaChi: dc,
                            loaiRaw: "Tự chọn",
                            viDo: c.latitude,
                            kinhDo: c.longitude
                        )
                        self.tuyen.cacDiemMucTieu.append(diemMoi)
                        self.dongBoToaDoVaThongKe()
                        self.tableView.reloadData()
                    })
                }
                chon.addAction(UIAlertAction(title: "Hủy", style: .cancel))
                if let pop = chon.popoverPresentationController {
                    pop.sourceView = self.view
                    pop.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
                }
                self.present(chon, animated: true)
            }
        }
    }
}
