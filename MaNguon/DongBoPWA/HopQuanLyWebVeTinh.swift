import UIKit
import MapKit
import CoreLocation

final class HopQuanLyWebVeTinhViewController: UIViewController {
    private var dsPG: [DichVuDongBo.NhanSuPGWebDMX] = []
    private var dsNV: [DichVuDongBo.NhanSuNVWebDMX] = []
    private var weekKeyNV: String = ""
    private var weekLabelNV: String = ""
    private var dsTaiKhoanWeb: [DichVuDongBo.TaiKhoanWebVeTinhDMX] = []
    private var webUrl: String
    private var webSsoUrl: String? = nil
    private var tenantId: String
    private var coThayDoi: Bool = false
    private let khiDongCoThayDoi: () -> Void

    private let nhanLinkWeb = UILabel()
    private let chonTab = UISegmentedControl(items: ["👥 PG", "🧑‍🔧 NV", "🔑 TK Web"])
    private let vongQuay = UIActivityIndicatorView(style: .medium)
    private let cuon = UIScrollView()
    private let ngan = UIStackView()

    init(webUrlMacDinh: String, khiDongCoThayDoi: @escaping () -> Void) {
        self.tenantId = DichVuDongBo.dungChung.maCumWebVeTinh
        self.webUrl = webUrlMacDinh
        self.khiDongCoThayDoi = khiDongCoThayDoi
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BangMauBCTD.nenTrang
        title = "🌐 Web Vệ Tinh Riêng"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "🔄 Tải lại", style: .plain, target: self, action: #selector(taiTatCa))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Xong", style: .done, target: self, action: #selector(bamDong))
        dungGiaoDien()
        taiTatCa()
    }

    private func dungGiaoDien() {
        // 1. Thẻ đường dẫn Web vệ tinh riêng
        let khungLink = UIView()
        khungLink.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungLink.layer.cornerRadius = 12
        khungLink.layer.borderWidth = 1
        khungLink.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        khungLink.translatesAutoresizingMaskIntoConstraints = false

        nhanLinkWeb.font = .systemFont(ofSize: 12, weight: .bold)
        nhanLinkWeb.textColor = BangMauBCTD.xanhChuDaoDam
        nhanLinkWeb.numberOfLines = 0
        nhanLinkWeb.text = "🏢 Cụm riêng: \(tenantId.uppercased())\n🔗 \(webUrl)"

        let nutCopy = UIButton(type: .system)
        nutCopy.setTitle("📋 Copy link gửi PG/NV", for: .normal)
        nutCopy.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
        nutCopy.setTitleColor(.white, for: .normal)
        nutCopy.backgroundColor = BangMauBCTD.xanhChuDao
        nutCopy.layer.cornerRadius = 8
        nutCopy.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        nutCopy.addTarget(self, action: #selector(bamCopyLink), for: .touchUpInside)

        let nutMo = UIButton(type: .system)
        nutMo.setTitle("🌐 Mở Web", for: .normal)
        nutMo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutMo.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutMo.backgroundColor = BangMauBCTD.nenThe
        nutMo.layer.cornerRadius = 8
        nutMo.layer.borderWidth = 1
        nutMo.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutMo.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        nutMo.setContentHuggingPriority(.required, for: .horizontal)
        nutMo.addTarget(self, action: #selector(bamMoWeb), for: .touchUpInside)

        let hangLink = UIStackView(arrangedSubviews: [nutCopy, nutMo])
        hangLink.axis = .horizontal
        hangLink.spacing = 7

        let stackLink = UIStackView(arrangedSubviews: [nhanLinkWeb, hangLink])
        stackLink.axis = .vertical
        stackLink.spacing = 7
        stackLink.translatesAutoresizingMaskIntoConstraints = false
        khungLink.addSubview(stackLink)
        NSLayoutConstraint.activate([
            stackLink.topAnchor.constraint(equalTo: khungLink.topAnchor, constant: 9),
            stackLink.leadingAnchor.constraint(equalTo: khungLink.leadingAnchor, constant: 10),
            stackLink.trailingAnchor.constraint(equalTo: khungLink.trailingAnchor, constant: -10),
            stackLink.bottomAnchor.constraint(equalTo: khungLink.bottomAnchor, constant: -9)
        ])
        view.addSubview(khungLink)

        // 2. Thanh chuyển 2 tab: Bộ PG riêng | Tài khoản Web
        chonTab.selectedSegmentIndex = 0
        chonTab.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonTab.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .normal)
        chonTab.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .heavy)], for: .selected)
        chonTab.translatesAutoresizingMaskIntoConstraints = false
        chonTab.addTarget(self, action: #selector(doiTab), for: .valueChanged)
        view.addSubview(chonTab)

        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.hidesWhenStopped = true
        vongQuay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(vongQuay)

        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cuon)

        ngan.axis = .vertical
        ngan.spacing = 8
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            khungLink.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            khungLink.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            khungLink.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            chonTab.topAnchor.constraint(equalTo: khungLink.bottomAnchor, constant: 10),
            chonTab.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            chonTab.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            chonTab.heightAnchor.constraint(equalToConstant: 36),

            vongQuay.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            vongQuay.topAnchor.constraint(equalTo: chonTab.bottomAnchor, constant: 6),

            cuon.topAnchor.constraint(equalTo: chonTab.bottomAnchor, constant: 10),
            cuon.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 2),
            ngan.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24),
            ngan.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24)
        ])
    }

    @objc private func bamDong() {
        let canDongBo = coThayDoi
        let cb = khiDongCoThayDoi
        dismiss(animated: true) {
            if canDongBo { cb() }
        }
    }

    @objc private func bamCopyLink() {
        UIPasteboard.general.string = webUrl
        hienThongBao(
            tieuDe: "✅ Đã copy link Web riêng",
            noiDung: "\(webUrl)\n\nGửi link này cùng tài khoản đăng nhập cho PG/NV của bạn. Khi mở link, Web tự vào đúng cụm \(tenantId.uppercased())."
        )
    }

    @objc private func bamMoWeb() {
        let target = (webSsoUrl?.isEmpty == false) ? webSsoUrl! : webUrl
        if let u = URL(string: target) {
            UIApplication.shared.open(u)
        }
    }

    @objc private func doiTab() {
        veNoiDungTab()
    }

    @objc private func taiTatCa() {
        vongQuay.startAnimating()
        let nhom = DispatchGroup()
        var loiDau: Error? = nil

        nhom.enter()
        DichVuDongBo.dungChung.taiDanhSachPGWeb { [weak self] res in
            defer { nhom.leave() }
            guard let self else { return }
            switch res {
            case .success(let ph):
                self.dsPG = ph.staff ?? []
                if let t = ph.tenantId, !t.isEmpty { self.tenantId = t }
            case .failure(let loi):
                if loiDau == nil { loiDau = loi }
            }
        }

        nhom.enter()
        DichVuDongBo.dungChung.taiDanhSachNVWeb { [weak self] res in
            defer { nhom.leave() }
            guard let self else { return }
            switch res {
            case .success(let ph):
                self.dsNV = ph.staff ?? []
                self.weekKeyNV = ph.week_key ?? ""
                self.weekLabelNV = ph.week_label ?? ""
                if let t = ph.tenantId, !t.isEmpty { self.tenantId = t }
            case .failure(let loi):
                if loiDau == nil { loiDau = loi }
            }
        }

        nhom.enter()
        DichVuDongBo.dungChung.taiDanhSachTaiKhoanWeb { [weak self] res in
            defer { nhom.leave() }
            guard let self else { return }
            switch res {
            case .success(let ph):
                self.dsTaiKhoanWeb = (ph.users ?? []).filter { $0.username.lowercased() != DichVuDongBo.taiKhoanAdminGoc }
                if let t = ph.tenantId, !t.isEmpty { self.tenantId = t }
                if let u = ph.webUrl, !u.isEmpty { self.webUrl = u }
                if let sso = ph.webSsoUrl, !sso.isEmpty { self.webSsoUrl = sso }
            case .failure(let loi):
                if loiDau == nil { loiDau = loi }
            }
        }

        nhom.notify(queue: .main) { [weak self] in
            guard let self else { return }
            self.vongQuay.stopAnimating()
            self.nhanLinkWeb.text = "🏢 Cụm riêng: \(self.tenantId.uppercased())\n🔗 \(self.webUrl)"
            self.chonTab.setTitle("👥 PG (\(self.dsPG.count))", forSegmentAt: 0)
            self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
            self.chonTab.setTitle("🔑 TK (\(self.dsTaiKhoanWeb.count))", forSegmentAt: 2)
            self.veNoiDungTab()
            if let loi = loiDau {
                self.hienThongBao(tieuDe: "Chưa tải được Web vệ tinh", noiDung: loi.localizedDescription)
            }
        }
    }

    private func veNoiDungTab() {
        ngan.arrangedSubviews.forEach {
            ngan.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        if chonTab.selectedSegmentIndex == 0 {
            veTabPG()
        } else if chonTab.selectedSegmentIndex == 1 {
            veTabNhanVien()
        } else {
            veTabTaiKhoanWeb()
        }
    }

    private func veTabPG() {
        let nutThem1 = UIButton(type: .system)
        nutThem1.setTitle("＋ Thêm 1 PG", for: .normal)
        nutThem1.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutThem1.setTitleColor(.white, for: .normal)
        nutThem1.backgroundColor = BangMauBCTD.xanhLaDam
        nutThem1.layer.cornerRadius = 9
        nutThem1.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutThem1.addTarget(self, action: #selector(bamThemMotPG), for: .touchUpInside)

        let nutDanNhieu = UIButton(type: .system)
        nutDanNhieu.setTitle("📋 Dán nhiều PG", for: .normal)
        nutDanNhieu.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutDanNhieu.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutDanNhieu.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutDanNhieu.layer.cornerRadius = 9
        nutDanNhieu.layer.borderWidth = 1
        nutDanNhieu.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutDanNhieu.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutDanNhieu.addTarget(self, action: #selector(bamDanNhieuPG), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutThem1, nutDanNhieu])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        ngan.addArrangedSubview(hangNut)

        if dsPG.isEmpty {
            let lb = UILabel()
            lb.text = "Chưa có PG nào trong cụm \(tenantId.uppercased()).\nBấm “＋ Thêm 1 PG” hoặc “📋 Dán nhiều PG” để tạo bộ PG riêng — hệ thống sẽ tự đồng bộ lên Web vệ tinh ngay lập tức!"
            lb.font = .systemFont(ofSize: 12.5, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            ngan.addArrangedSubview(lb)
            return
        }

        for (idx, pg) in dsPG.enumerated() {
            let the = UIView()
            the.backgroundColor = BangMauBCTD.nenThe
            the.layer.cornerRadius = 10
            the.layer.borderWidth = 1
            the.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let lbTen = UILabel()
            lbTen.text = "\(idx + 1). \(pg.ten)"
            lbTen.font = .systemFont(ofSize: 13.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh

            let lbNganh = UILabel()
            let nganh = (pg.boPhan ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            lbNganh.text = nganh.isEmpty ? "PG" : nganh
            lbNganh.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbNganh.textColor = BangMauBCTD.chuPhu

            let cotChu = UIStackView(arrangedSubviews: [lbTen, lbNganh])
            cotChu.axis = .vertical
            cotChu.spacing = 2

            let nutXoa = UIButton(type: .system)
            nutXoa.setTitle("🗑️", for: .normal)
            nutXoa.titleLabel?.font = .systemFont(ofSize: 14)
            nutXoa.backgroundColor = BangMauBCTD.doYeuPill
            nutXoa.layer.cornerRadius = 7
            nutXoa.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
            nutXoa.setContentHuggingPriority(.required, for: .horizontal)
            nutXoa.addAction(UIAction { [weak self] _ in
                self?.xacNhanXoaPG(pg)
            }, for: .touchUpInside)

            let row = UIStackView(arrangedSubviews: [cotChu, nutXoa])
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .center
            row.translatesAutoresizingMaskIntoConstraints = false
            the.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: the.topAnchor, constant: 9),
                row.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
                row.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
                row.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -9)
            ])
            ngan.addArrangedSubview(the)
        }
    }

    private func veTabNhanVien() {
        let nutThem1 = UIButton(type: .system)
        nutThem1.setTitle("＋ Thêm 1 NV", for: .normal)
        nutThem1.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutThem1.setTitleColor(.white, for: .normal)
        nutThem1.backgroundColor = BangMauBCTD.xanhLaDam
        nutThem1.layer.cornerRadius = 9
        nutThem1.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutThem1.addTarget(self, action: #selector(bamThemMotNV), for: .touchUpInside)

        let nutDan = UIButton(type: .system)
        nutDan.setTitle("📋 Dán lịch / DS NV", for: .normal)
        nutDan.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutDan.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutDan.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutDan.layer.cornerRadius = 9
        nutDan.layer.borderWidth = 1
        nutDan.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutDan.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutDan.addTarget(self, action: #selector(bamDanNhanVien), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutThem1, nutDan])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually
        ngan.addArrangedSubview(hangNut)

        let dsAppNV = NhanVienQuanLy.sapXepAZ(KhoDuLieu.dungChung.caiDat.danhSachNhanVien)
        if !dsAppNV.isEmpty {
            let nutLayTuApp = UIButton(type: .system)
            nutLayTuApp.setTitle("📥 Nhập từ DS Nhân viên trên App (\(dsAppNV.count) người)", for: .normal)
            nutLayTuApp.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .heavy)
            nutLayTuApp.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
            nutLayTuApp.backgroundColor = BangMauBCTD.vangSang
            nutLayTuApp.layer.cornerRadius = 9
            nutLayTuApp.layer.borderWidth = 1.2
            nutLayTuApp.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
            nutLayTuApp.contentEdgeInsets = UIEdgeInsets(top: 9, left: 10, bottom: 9, right: 10)
            nutLayTuApp.addTarget(self, action: #selector(bamNhapNVTuApp), for: .touchUpInside)
            ngan.addArrangedSubview(nutLayTuApp)
        }

        let goiY = UILabel()
        goiY.text = "💡 Danh sách & lịch Nhân viên ở đây chỉ thuộc riêng cụm \(tenantId.uppercased()), đồng bộ trực tiếp sang mục Lịch NV, Check-in trên Web và Ma trận phát tờ rơi."
        goiY.font = .systemFont(ofSize: 11.5, weight: .medium)
        goiY.textColor = BangMauBCTD.chuPhu
        goiY.numberOfLines = 0
        ngan.addArrangedSubview(goiY)

        if dsNV.isEmpty {
            let lb = UILabel()
            lb.text = "Cụm \(tenantId.uppercased()) chưa có Nhân viên nào trên Web riêng.\nBấm “＋ Thêm 1 NV”, “📋 Dán lịch / DS NV” (hỗ trợ cả bảng phân ca Excel 6 ca) hoặc “📥 Nhập từ DS Nhân viên trên App”."
            lb.font = .systemFont(ofSize: 12.0, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            ngan.addArrangedSubview(lb)
            return
        }

        if !weekLabelNV.isEmpty {
            let lbTuan = UILabel()
            lbTuan.text = "📅 \(weekLabelNV) • \(dsNV.count) nhân viên"
            lbTuan.font = .systemFont(ofSize: 12.0, weight: .bold)
            lbTuan.textColor = BangMauBCTD.xanhChuDaoDam
            lbTuan.numberOfLines = 0

            let nutXoaTuan = UIButton(type: .system)
            nutXoaTuan.setTitle("🗑️ Xóa tuần", for: .normal)
            nutXoaTuan.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nutXoaTuan.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
            nutXoaTuan.backgroundColor = BangMauBCTD.doYeuPill
            nutXoaTuan.layer.cornerRadius = 7
            nutXoaTuan.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
            nutXoaTuan.setContentHuggingPriority(.required, for: .horizontal)
            nutXoaTuan.addTarget(self, action: #selector(bamXoaCaTuanNV), for: .touchUpInside)

            let hangTuan = UIStackView(arrangedSubviews: [lbTuan, UIView(), nutXoaTuan])
            hangTuan.axis = .horizontal
            hangTuan.spacing = 6
            hangTuan.alignment = .center
            ngan.addArrangedSubview(hangTuan)
        }

        for (idx, nv) in dsNV.enumerated() {
            let the = UIView()
            the.backgroundColor = BangMauBCTD.nenThe
            the.layer.cornerRadius = 10
            the.layer.borderWidth = 1
            the.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let lbTen = UILabel()
            lbTen.text = "\(idx + 1). \(nv.ho_ten)"
            lbTen.font = .systemFont(ofSize: 13.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh

            let bp = (nv.bo_phan ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let ma = (nv.user_code ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            var phu: [String] = []
            if !bp.isEmpty { phu.append(bp) }
            if !ma.isEmpty { phu.append("Mã NV: \(ma)") }

            let lbPhu = UILabel()
            lbPhu.text = phu.isEmpty ? "Nhân viên" : phu.joined(separator: " • ")
            lbPhu.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbPhu.textColor = BangMauBCTD.chuPhu

            let cotChu = UIStackView(arrangedSubviews: [lbTen, lbPhu])
            cotChu.axis = .vertical
            cotChu.spacing = 2

            let nutXoa = UIButton(type: .system)
            nutXoa.setTitle("🗑️", for: .normal)
            nutXoa.titleLabel?.font = .systemFont(ofSize: 14)
            nutXoa.backgroundColor = BangMauBCTD.doYeuPill
            nutXoa.layer.cornerRadius = 7
            nutXoa.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
            nutXoa.setContentHuggingPriority(.required, for: .horizontal)
            nutXoa.addAction(UIAction { [weak self] _ in
                self?.xacNhanXoaNV(nv)
            }, for: .touchUpInside)

            let row = UIStackView(arrangedSubviews: [cotChu, nutXoa])
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .center
            row.translatesAutoresizingMaskIntoConstraints = false
            the.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: the.topAnchor, constant: 9),
                row.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
                row.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -10),
                row.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -9)
            ])
            ngan.addArrangedSubview(the)
        }
    }

    @objc private func bamThemMotNV() {
        hienHopThoaiDMX(
            tieuDe: "＋ Thêm Nhân viên vào cụm \(tenantId.uppercased())",
            huongDan: "Nhân viên này chỉ thuộc riêng cụm Web \(tenantId.uppercased()) và tự hiện ở mục Lịch NV, Check-in & Ma trận phát tờ rơi.",
            cacTruong: [
                TruongNhapDMX(nhan: "Họ tên Nhân viên", goiY: "VD: Nguyễn Văn A"),
                TruongNhapDMX(nhan: "Bộ phận (tùy chọn)", goiY: "VD: Tư vấn, Thu ngân, Kho..."),
                TruongNhapDMX(nhan: "Mã NV (tùy chọn)", goiY: "VD: 65255", khongVietHoa: true)
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(
                    tieuDe: "Thêm & Đồng bộ",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let ten = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        return ten.isEmpty ? "⚠️ Vui lòng nhập họ tên nhân viên." : nil
                    },
                    khiBam: { [weak self] vals in
                        guard let self else { return }
                        let ten = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let bp = (vals.count > 1 ? vals[1] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let ma = (vals.count > 2 ? vals[2] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                        self.vongQuay.startAnimating()
                        DichVuDongBo.dungChung.themNVWeb(ten: ten, boPhan: bp, userCode: ma) { [weak self] res in
                            guard let self else { return }
                            self.vongQuay.stopAnimating()
                            switch res {
                            case .success(let ph):
                                self.coThayDoi = true
                                self.dsNV = ph.staff ?? self.dsNV
                                self.weekKeyNV = ph.week_key ?? self.weekKeyNV
                                self.weekLabelNV = ph.week_label ?? self.weekLabelNV
                                self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                                self.veNoiDungTab()
                            case .failure(let loi):
                                self.hienThongBao(tieuDe: "Chưa thêm được NV", noiDung: loi.localizedDescription)
                            }
                        }
                    }
                )
            ]
        )
    }

    @objc private func bamDanNhanVien() {
        var sanCo = ""
        if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           !clip.isEmpty && clip.count < 80000 && !clip.hasPrefix("http") {
            sanCo = clip
        }
        let kiemTraDan: ([String]) -> String? = { vals in
            let raw = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return raw.isEmpty ? "⚠️ Vui lòng dán bảng phân ca hoặc nhập ít nhất 1 tên nhân viên." : nil
        }
        let thucHienDan: (String, String) -> Void = { [weak self] raw, fallbackWeek in
            guard let self, !raw.isEmpty else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.themNVWeb(bulkText: raw, fallbackWeek: fallbackWeek) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsNV = ph.staff ?? self.dsNV
                    self.weekKeyNV = ph.week_key ?? self.weekKeyNV
                    self.weekLabelNV = ph.week_label ?? self.weekLabelNV
                    self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                    self.veNoiDungTab()
                    let cheDo = (ph.mode == "tsv") ? "bảng phân ca Excel" : "danh sách nhân viên"
                    let nhanTuan = self.weekLabelNV.isEmpty ? "" : " (\(self.weekLabelNV))"
                    self.hienThongBao(
                        tieuDe: "✅ Đã đồng bộ Lịch Nhân viên",
                        noiDung: "Đã cập nhật \(cheDo)\(nhanTuan) với \(self.dsNV.count) nhân viên lên cụm \(self.tenantId.uppercased())."
                    )
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa đồng bộ được lịch NV", noiDung: loi.localizedDescription)
                }
            }
        }
        hienHopThoaiDMX(
            tieuDe: "📋 Dán lịch làm việc Nhân viên",
            huongDan: "• Copy trực tiếp bảng phân ca 6 ca (Excel) từ MWG/ĐMX rồi dán vào ô dưới (tự nhận ngày nếu có dòng ngày đầu).\n• Hoặc dán danh sách tên NV (cách nhau dấu phẩy / xuống dòng).\n• Nếu bảng không có ngày tháng, chọn Tuần hiện tại hoặc Tuần tiếp theo.",
            cacTruong: [
                TruongNhapDMX(
                    nhan: "Bảng phân ca Excel hoặc danh sách tên NV",
                    goiY: "Dán bảng phân ca từ Excel hoặc nhập từng tên NV...",
                    giaTriMacDinh: sanCo,
                    laNhieuDong: true
                )
            ],
            cacNut: [
                NutHopThoaiDMX(
                    tieuDe: "📅 Lưu — Tuần hiện tại",
                    kieu: .chinh,
                    kiemTra: kiemTraDan,
                    khiBam: { vals in
                        thucHienDan((vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines), "current")
                    }
                ),
                NutHopThoaiDMX(
                    tieuDe: "⏭️ Lưu — Tuần tiếp theo",
                    kieu: .xanh,
                    kiemTra: kiemTraDan,
                    khiBam: { vals in
                        thucHienDan((vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines), "next")
                    }
                ),
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy)
            ]
        )
    }

    @objc private func bamNhapNVTuApp() {
        let dsAppNV = NhanVienQuanLy.sapXepAZ(KhoDuLieu.dungChung.caiDat.danhSachNhanVien)
        guard !dsAppNV.isEmpty else { return }
        hienHopXacNhanDMX(
            tieuDe: "📥 Nhập \(dsAppNV.count) Nhân viên từ App?",
            noiDung: "Chuyển toàn bộ \(dsAppNV.count) nhân viên đang có ở mục Nhân viên của tài khoản bạn lên Web vệ tinh riêng cụm \(tenantId.uppercased()).",
            nutXacNhan: "Nhập ngay"
        ) { [weak self] in
            guard let self else { return }
            let items: [[String: String]] = dsAppNV.map { nv in
                ["ho_ten": nv.hoTen, "bo_phan": "Nhân viên", "user_code": nv.maNV]
            }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.themNVWeb(items: items) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsNV = ph.staff ?? self.dsNV
                    self.weekKeyNV = ph.week_key ?? self.weekKeyNV
                    self.weekLabelNV = ph.week_label ?? self.weekLabelNV
                    self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                    self.veNoiDungTab()
                    self.hienThongBao(
                        tieuDe: "✅ Đã nhập danh sách NV",
                        noiDung: "Cụm \(self.tenantId.uppercased()) hiện có \(self.dsNV.count) nhân viên trên Web vệ tinh."
                    )
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa nhập được NV", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    private func xacNhanXoaNV(_ nv: DichVuDongBo.NhanSuNVWebDMX) {
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa nhân viên \"\(nv.ho_ten)\"?",
            noiDung: "Nhân viên này sẽ bị gỡ khỏi danh sách & lịch trên Web cụm \(tenantId.uppercased()).",
            nutXacNhan: "Xóa",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaNVWeb(ten: nv.ho_ten, weekKey: self.weekKeyNV) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsNV = ph.staff ?? []
                    self.weekKeyNV = ph.week_key ?? ""
                    self.weekLabelNV = ph.week_label ?? ""
                    self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                    self.veNoiDungTab()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa xóa được NV", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    @objc private func bamXoaCaTuanNV() {
        guard !weekKeyNV.isEmpty else { return }
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa toàn bộ lịch tuần NV?",
            noiDung: "Xóa toàn bộ \(dsNV.count) nhân viên của \(weekLabelNV) khỏi Web cụm \(tenantId.uppercased())?",
            nutXacNhan: "Xóa tuần",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaNVWeb(weekKey: self.weekKeyNV) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsNV = ph.staff ?? []
                    self.weekKeyNV = ph.week_key ?? ""
                    self.weekLabelNV = ph.week_label ?? ""
                    self.chonTab.setTitle("🧑‍🔧 NV (\(self.dsNV.count))", forSegmentAt: 1)
                    self.veNoiDungTab()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa xóa được tuần NV", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    private func veTabTaiKhoanWeb() {
        let nutTao = UIButton(type: .system)
        nutTao.setTitle("＋ Tạo tài khoản đăng nhập Web (PG / NV / Admin)", for: .normal)
        nutTao.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutTao.setTitleColor(.white, for: .normal)
        nutTao.backgroundColor = BangMauBCTD.xanhChuDao
        nutTao.layer.cornerRadius = 9
        nutTao.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        nutTao.addTarget(self, action: #selector(bamTaoTaiKhoanWeb), for: .touchUpInside)
        ngan.addArrangedSubview(nutTao)

        let goiY = UILabel()
        goiY.text = "💡 Bạn có thể tạo 1 tài khoản Khách (PG) dùng chung cho nhóm PG (VD: pg / 123456) và các tài khoản Nhân viên / Admin cho siêu thị mình."
        goiY.font = .systemFont(ofSize: 11.5, weight: .medium)
        goiY.textColor = BangMauBCTD.chuPhu
        goiY.numberOfLines = 0
        ngan.addArrangedSubview(goiY)

        if dsTaiKhoanWeb.isEmpty {
            let lb = UILabel()
            lb.text = "Cụm \(tenantId.uppercased()) chưa có tài khoản đăng nhập Web nào.\nHãy bấm nút trên để tạo tài khoản PG/NV/Admin đầu tiên!"
            lb.font = .systemFont(ofSize: 12.5, weight: .medium)
            lb.textColor = BangMauBCTD.chuMo
            lb.textAlignment = .center
            lb.numberOfLines = 0
            ngan.addArrangedSubview(lb)
            return
        }

        for u in dsTaiKhoanWeb {
            let the = UIView()
            the.backgroundColor = BangMauBCTD.nenThe
            the.layer.cornerRadius = 11
            the.layer.borderWidth = 1
            the.layer.borderColor = BangMauBCTD.vienThe.cgColor

            let tenHien = (u.display_name?.isEmpty == false) ? "\(u.display_name!) (\(u.username))" : u.username
            let lbTen = UILabel()
            lbTen.text = (u.is_active == 0 ? "🔒 " : "") + tenHien
            lbTen.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbTen.textColor = (u.is_active == 0) ? BangMauBCTD.chuMo : BangMauBCTD.chuChinh
            lbTen.numberOfLines = 0

            let msnvHien = (u.ma_nv ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let duoiMSNV = msnvHien.isEmpty ? "" : " • MSNV: \(msnvHien)"
            let lbRole = UILabel()
            lbRole.text = "Vai trò: \(Self.tenVaiTroWeb(u.role))\(duoiMSNV) • Trạng thái: \(u.is_active == 0 ? "Đã khóa" : "Đang mở")"
            lbRole.font = .systemFont(ofSize: 11.5, weight: .semibold)
            lbRole.textColor = BangMauBCTD.chuPhu
            lbRole.numberOfLines = 0

            let nutSua = UIButton(type: .system)
            nutSua.setTitle("✏️ Đổi MK / Quyền", for: .normal)
            nutSua.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nutSua.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutSua.backgroundColor = BangMauBCTD.nenHeaderPhu
            nutSua.layer.cornerRadius = 7
            nutSua.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
            nutSua.addAction(UIAction { [weak self] _ in
                self?.moMenuSuaTaiKhoanWeb(u)
            }, for: .touchUpInside)

            let nutXoa = UIButton(type: .system)
            nutXoa.setTitle("🗑️ Xóa", for: .normal)
            nutXoa.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nutXoa.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
            nutXoa.backgroundColor = BangMauBCTD.doYeuPill
            nutXoa.layer.cornerRadius = 7
            nutXoa.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
            nutXoa.addAction(UIAction { [weak self] _ in
                self?.xacNhanXoaTaiKhoanWeb(u)
            }, for: .touchUpInside)

            let hangNut = UIStackView(arrangedSubviews: [nutSua, nutXoa])
            hangNut.axis = .horizontal
            hangNut.spacing = 6
            hangNut.distribution = .fillEqually

            let st = UIStackView(arrangedSubviews: [lbTen, lbRole, hangNut])
            st.axis = .vertical
            st.spacing = 5
            st.translatesAutoresizingMaskIntoConstraints = false
            the.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: the.topAnchor, constant: 9),
                st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
                st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -11),
                st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -9)
            ])
            ngan.addArrangedSubview(the)
        }
    }

    private static func tenVaiTroWeb(_ role: String) -> String {
        switch role {
        case "admin": return "🛡️ Admin Web"
        case "manager": return "🧭 Quản trị viên"
        case "pg_manager": return "📋 Quản lý PG"
        case "guest": return "👤 Khách (PG)"
        default: return "🧑‍💼 Nhân viên"
        }
    }

    @objc private func bamThemMotPG() {
        hienHopThoaiDMX(
            tieuDe: "＋ Thêm PG vào cụm \(tenantId.uppercased())",
            huongDan: "Nhập tên PG và ngành hàng (không bắt buộc). Hệ thống tự đồng bộ lên Web vệ tinh ngay lập tức.",
            cacTruong: [
                TruongNhapDMX(nhan: "Tên PG", goiY: "VD: LỆ SH, MAI SAMSUNG"),
                TruongNhapDMX(nhan: "Ngành hàng (tùy chọn)", goiY: "VD: GIA DỤNG, ĐIỆN TỬ, ICT")
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(
                    tieuDe: "Thêm & Đồng bộ",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let ten = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        return ten.isEmpty ? "⚠️ Vui lòng nhập tên PG." : nil
                    },
                    khiBam: { [weak self] vals in
                        guard let self else { return }
                        let ten = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let nganh = (vals.count > 1 ? vals[1] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !ten.isEmpty else { return }
                        self.vongQuay.startAnimating()
                        DichVuDongBo.dungChung.themPGWeb(ten: ten, boPhan: nganh) { [weak self] res in
                            guard let self else { return }
                            self.vongQuay.stopAnimating()
                            switch res {
                            case .success(let ph):
                                self.coThayDoi = true
                                self.dsPG = ph.staff ?? self.dsPG
                                self.chonTab.setTitle("👥 PG (\(self.dsPG.count))", forSegmentAt: 0)
                                self.veNoiDungTab()
                            case .failure(let loi):
                                self.hienThongBao(tieuDe: "Chưa thêm được PG", noiDung: loi.localizedDescription)
                            }
                        }
                    }
                )
            ]
        )
    }

    @objc private func bamDanNhieuPG() {
        var sanCo = ""
        if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           !clip.isEmpty && clip.count < 1500 && !clip.hasPrefix("http") {
            sanCo = clip
        }
        hienHopThoaiDMX(
            tieuDe: "📋 Thêm nhanh nhiều PG",
            huongDan: "Nhập danh sách cách nhau bằng dấu phẩy (,) hoặc mỗi PG 1 dòng.\nCó thể ghi dạng: Tên PG - Ngành (VD: Lệ SH - Gia dụng, Mai SS - Điện tử).",
            cacTruong: [
                TruongNhapDMX(
                    nhan: "Danh sách PG",
                    goiY: "VD: Lệ SH - Gia dụng, Mai SS - Điện tử, Tài - ICT...",
                    giaTriMacDinh: sanCo,
                    laNhieuDong: true
                )
            ],
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(
                    tieuDe: "Thêm tất cả",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let raw = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        return raw.isEmpty ? "⚠️ Vui lòng nhập ít nhất 1 tên PG." : nil
                    },
                    khiBam: { [weak self] vals in
                        guard let self else { return }
                        let raw = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !raw.isEmpty else { return }
                        let normalized = raw.contains("\n") ? raw : raw.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
                        self.vongQuay.startAnimating()
                        DichVuDongBo.dungChung.themPGWeb(bulkText: normalized) { [weak self] res in
                            guard let self else { return }
                            self.vongQuay.stopAnimating()
                            switch res {
                            case .success(let ph):
                                self.coThayDoi = true
                                self.dsPG = ph.staff ?? self.dsPG
                                self.chonTab.setTitle("👥 PG (\(self.dsPG.count))", forSegmentAt: 0)
                                self.veNoiDungTab()
                                self.hienThongBao(tieuDe: "✅ Đã đồng bộ bộ PG", noiDung: "Đã thêm \(ph.added_count ?? 0) PG lên Web vệ tinh cụm \(self.tenantId.uppercased()).")
                            case .failure(let loi):
                                self.hienThongBao(tieuDe: "Chưa thêm được PG", noiDung: loi.localizedDescription)
                            }
                        }
                    }
                )
            ]
        )
    }

    private func xacNhanXoaPG(_ pg: DichVuDongBo.NhanSuPGWebDMX) {
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa PG \"\(pg.ten)\"?",
            noiDung: "PG này sẽ bị gỡ khỏi danh sách đăng ký & check-in trên Web cụm \(tenantId.uppercased()).",
            nutXacNhan: "Xóa",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaPGWeb(id: pg.id) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success(let ph):
                    self.coThayDoi = true
                    self.dsPG = ph.staff ?? self.dsPG
                    self.chonTab.setTitle("👥 PG (\(self.dsPG.count))", forSegmentAt: 0)
                    self.veNoiDungTab()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa xóa được PG", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    @objc private func bamTaoTaiKhoanWeb() {
        let roles: [(String, String)] = [
            ("👤 Khách (PG) — Đăng ký ca PG & Check-in", "guest"),
            ("📋 Quản lý PG — Khóa/mở lịch PG & Check-in", "pg_manager"),
            ("🧑‍💼 Nhân viên — Bài viết, Coupon, Lịch NV, Check-in", "user"),
            ("🧭 Quản trị viên — Thêm xem Bản đồ khu vực", "manager"),
            ("🛡️ Admin Web — Toàn quyền trên Web cụm này", "admin"),
        ]
        var cacMuc: [MucChonDMX] = roles.map { label, roleKey in
            MucChonDMX(tieuDe: label) { [weak self] in
                self?.moHopNhapTaiKhoanWebMoi(role: roleKey, tenVaiTro: label)
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Huỷ", kieu: .huy))
        hienMenuChon(
            tieuDe: "Chọn loại tài khoản Web muốn tạo",
            thongDiep: "Tài khoản chỉ truy cập đúng cụm \(tenantId.uppercased()).",
            cacMuc: cacMuc
        )
    }

    private func moHopNhapTaiKhoanWebMoi(role: String, tenVaiTro: String) {
        let choGanMSNV = (role != "guest" && role != "pg_manager")
        var cacTruong: [TruongNhapDMX] = [
            TruongNhapDMX(nhan: "Tên đăng nhập", goiY: "VD: pg, nv01, \(tenantId)", khongVietHoa: true),
            TruongNhapDMX(nhan: "Tên hiển thị (tùy chọn)", goiY: "VD: Nhóm PG, Nguyễn Văn A"),
            TruongNhapDMX(nhan: "Mật khẩu (tối thiểu 6 ký tự)", goiY: "Nhập mật khẩu", laMatKhau: true)
        ]
        if choGanMSNV {
            cacTruong.append(
                TruongNhapDMX(
                    nhan: "Mã nhân viên MSNV (để xem KPI cá nhân)",
                    goiY: "VD: 24939 (bỏ trống nếu không cần)",
                    khongVietHoa: true
                )
            )
        }
        hienHopThoaiDMX(
            tieuDe: "＋ Tạo tài khoản Web",
            huongDan: "\(tenVaiTro)\nCụm riêng: \(tenantId.uppercased())",
            cacTruong: cacTruong,
            cacNut: [
                NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                NutHopThoaiDMX(
                    tieuDe: "Tạo tài khoản",
                    kieu: .chinh,
                    kiemTra: { vals in
                        let un = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let pw = vals.count > 2 ? vals[2] : ""
                        if un.isEmpty { return "⚠️ Vui lòng nhập tên đăng nhập." }
                        if pw.count < 6 { return "⚠️ Mật khẩu cần có ít nhất 6 ký tự." }
                        return nil
                    },
                    khiBam: { [weak self] vals in
                        guard let self else { return }
                        let un = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let dn = (vals.count > 1 ? vals[1] : "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let pw = vals.count > 2 ? vals[2] : ""
                        let maNV = (choGanMSNV && vals.count > 3) ? vals[3].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                        self.vongQuay.startAnimating()
                        DichVuDongBo.dungChung.taoTaiKhoanWeb(
                            username: un,
                            displayName: dn.isEmpty ? un : dn,
                            password: pw,
                            role: role,
                            maNV: maNV.isEmpty ? nil : maNV
                        ) { [weak self] res in
                            guard let self else { return }
                            self.vongQuay.stopAnimating()
                            switch res {
                            case .success:
                                self.coThayDoi = true
                                self.taiTatCa()
                                self.hienThongBao(
                                    tieuDe: "✅ Đã tạo tài khoản Web",
                                    noiDung: "Tài khoản \"\(un)\" đã sẵn sàng đăng nhập tại:\n\(self.webUrl)"
                                )
                            case .failure(let loi):
                                self.hienThongBao(tieuDe: "Chưa tạo được tài khoản", noiDung: loi.localizedDescription)
                            }
                        }
                    }
                )
            ]
        )
    }

    private func moMenuSuaTaiKhoanWeb(_ u: DichVuDongBo.TaiKhoanWebVeTinhDMX) {
        let dangMo = (u.is_active ?? 1) == 1
        let msnvCu = (u.ma_nv ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var cacMuc: [MucChonDMX] = []
        if u.role != "guest" && u.role != "pg_manager" {
            cacMuc.append(
                MucChonDMX(tieuDe: msnvCu.isEmpty ? "🪪 Gắn Mã nhân viên (MSNV)" : "🪪 Sửa MSNV (\(msnvCu))") { [weak self] in
                    guard let self else { return }
                    self.hienHopThoaiDMX(
                        tieuDe: "🪪 Mã nhân viên: \(u.username)",
                        huongDan: "Nhập đúng Mã nhân viên (MSNV trên BI Điện Máy Xanh) để nhân viên xem KPI, sức khỏe & lời khích lệ AI cá nhân trên mọi siêu thị có đóng góp. Xóa trống để gỡ.",
                        cacTruong: [
                            TruongNhapDMX(nhan: "Mã nhân viên (MSNV)", goiY: "VD: 24939", giaTriMacDinh: msnvCu, khongVietHoa: true)
                        ],
                        cacNut: [
                            NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                            NutHopThoaiDMX(
                                tieuDe: "Lưu MSNV",
                                kieu: .chinh,
                                khiBam: { [weak self] vals in
                                    guard let self else { return }
                                    let maMoi = (vals.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                                    self.vongQuay.startAnimating()
                                    DichVuDongBo.dungChung.capNhatTaiKhoanWeb(id: u.id, maNV: maMoi) { [weak self] res in
                                        guard let self else { return }
                                        self.vongQuay.stopAnimating()
                                        switch res {
                                        case .success:
                                            self.coThayDoi = true
                                            self.taiTatCa()
                                        case .failure(let loi):
                                            self.hienThongBao(tieuDe: "Lỗi lưu MSNV", noiDung: loi.localizedDescription)
                                        }
                                    }
                                }
                            )
                        ]
                    )
                }
            )
        }
        cacMuc.append(contentsOf: [
            MucChonDMX(tieuDe: "🔑 Đặt mật khẩu mới") { [weak self] in
                guard let self else { return }
                self.hienHopThoaiDMX(
                    tieuDe: "🔑 Đổi mật khẩu Web: \(u.username)",
                    huongDan: "Nhập mật khẩu mới tối thiểu 6 ký tự cho tài khoản Web này.",
                    cacTruong: [
                        TruongNhapDMX(nhan: "Mật khẩu mới", goiY: "Tối thiểu 6 ký tự", laMatKhau: true)
                    ],
                    cacNut: [
                        NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy),
                        NutHopThoaiDMX(
                            tieuDe: "Lưu mật khẩu",
                            kieu: .chinh,
                            kiemTra: { vals in
                                let pw = vals.first ?? ""
                                return pw.count < 6 ? "⚠️ Mật khẩu cần có ít nhất 6 ký tự." : nil
                            },
                            khiBam: { [weak self] vals in
                                guard let self, let pw = vals.first, pw.count >= 6 else { return }
                                self.vongQuay.startAnimating()
                                DichVuDongBo.dungChung.capNhatTaiKhoanWeb(id: u.id, password: pw) { [weak self] res in
                                    guard let self else { return }
                                    self.vongQuay.stopAnimating()
                                    switch res {
                                    case .success:
                                        self.hienThongBao(tieuDe: "✅ Đã đổi mật khẩu", noiDung: "Đã cập nhật mật khẩu cho \"\(u.username)\".")
                                    case .failure(let loi):
                                        self.hienThongBao(tieuDe: "Lỗi đổi mật khẩu", noiDung: loi.localizedDescription)
                                    }
                                }
                            }
                        )
                    ]
                )
            },
            MucChonDMX(tieuDe: dangMo ? "🔒 Khóa tài khoản này" : "🔓 Mở khóa tài khoản này") { [weak self] in
                guard let self else { return }
                self.vongQuay.startAnimating()
                DichVuDongBo.dungChung.capNhatTaiKhoanWeb(id: u.id, isActive: !dangMo) { [weak self] res in
                    guard let self else { return }
                    self.vongQuay.stopAnimating()
                    switch res {
                    case .success:
                        self.coThayDoi = true
                        self.taiTatCa()
                    case .failure(let loi):
                        self.hienThongBao(tieuDe: "Lỗi cập nhật", noiDung: loi.localizedDescription)
                    }
                }
            },
            MucChonDMX(tieuDe: "Huỷ", kieu: .huy)
        ])
        hienMenuChon(
            tieuDe: "Tài khoản Web: \(u.username)",
            thongDiep: "Vai trò: \(Self.tenVaiTroWeb(u.role))\(msnvCu.isEmpty ? "" : " • MSNV: \(msnvCu)") • Trạng thái: \(dangMo ? "Đang mở" : "Đã khóa")",
            cacMuc: cacMuc
        )
    }

    private func xacNhanXoaTaiKhoanWeb(_ u: DichVuDongBo.TaiKhoanWebVeTinhDMX) {
        hienHopXacNhanDMX(
            tieuDe: "🗑️ Xóa tài khoản Web \"\(u.username)\"?",
            noiDung: "Tài khoản này sẽ không thể đăng nhập vào cụm Web \(tenantId.uppercased()) nữa.",
            nutXacNhan: "Xóa",
            nguyHiem: true
        ) { [weak self] in
            guard let self else { return }
            self.vongQuay.startAnimating()
            DichVuDongBo.dungChung.xoaTaiKhoanWeb(id: u.id) { [weak self] res in
                guard let self else { return }
                self.vongQuay.stopAnimating()
                switch res {
                case .success:
                    self.coThayDoi = true
                    self.taiTatCa()
                case .failure(let loi):
                    self.hienThongBao(tieuDe: "Chưa xóa được", noiDung: loi.localizedDescription)
                }
            }
        }
    }

    private func hienThongBao(tieuDe: String, noiDung: String) {
        hienHopThongBaoDMX(tieuDe: tieuDe, noiDung: noiDung, nutDong: "Đóng")
    }
}
