import UIKit
import PhotosUI
import UniformTypeIdentifiers

final class ManHinhChiTietNhanVien: UIViewController {
    private var tongHop: TongHopNhanVien
    private let ngay: Date
    private var cheDo: LoaiCheDoDoanhThu

    private let nutChonNV = UIButton(type: .system)
    private let nutNVTruoc = UIButton(type: .system)
    private let nutNVSau = UIButton(type: .system)
    private let chonCheDo = UISegmentedControl(items: ["Lũy kế", "Realtime"])
    private let nutXoaDuLieuNV = UIButton(type: .system)
    private let cuonDoc = UIScrollView()
    private var bangThongSoView: BangThongSoSucKhoeNhanVienView!

    init(_ tongHop: TongHopNhanVien, ngay: Date = Date(), cheDo: LoaiCheDoDoanhThu = .luyKe) {
        self.ngay = ngay
        self.cheDo = cheDo
        self.tongHop = tongHop
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        capNhatTieuDe()
        view.backgroundColor = BangMauBCTD.nenTrang
        let nutChiaSe = UIBarButtonItem(
            image: UIImage(systemName: "square.and.arrow.up"),
            style: .plain,
            target: self,
            action: #selector(bamChiaSeAnhSucKhoe)
        )
        navigationItem.rightBarButtonItems = [nutChiaSe]
        taoGiaoDien()
    }

    private func capNhatTieuDe() {
        title = "Sức khỏe: \(tongHop.nhanVien.hoTen)"
    }

    private func taoGiaoDien() {
        let thanhDieuKhien = UIView()
        thanhDieuKhien.backgroundColor = BangMauBCTD.nenThe
        thanhDieuKhien.layer.cornerRadius = 12
        thanhDieuKhien.layer.borderWidth = 1
        thanhDieuKhien.layer.borderColor = BangMauBCTD.vienThe.cgColor

        for (nut, icon, action) in [
            (nutNVTruoc, "chevron.left", #selector(bamNVTruoc)),
            (nutNVSau, "chevron.right", #selector(bamNVSau))
        ] {
            nut.setImage(UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)), for: .normal)
            nut.tintColor = BangMauBCTD.xanhChuDaoDam
            nut.backgroundColor = BangMauBCTD.nenThePhu
            nut.layer.cornerRadius = 8
            nut.layer.borderWidth = 1
            nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
            nut.widthAnchor.constraint(equalToConstant: 34).isActive = true
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
            nut.addTarget(self, action: action, for: .touchUpInside)
        }

        nutChonNV.titleLabel?.font = .systemFont(ofSize: 13.0, weight: .bold)
        nutChonNV.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutChonNV.backgroundColor = BangMauBCTD.nenThePhu
        nutChonNV.layer.cornerRadius = 8
        nutChonNV.layer.borderWidth = 1
        nutChonNV.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutChonNV.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        nutChonNV.addTarget(self, action: #selector(bamMoDanhSachChonNV), for: .touchUpInside)

        chonCheDo.selectedSegmentIndex = (cheDo == .realtime) ? 1 : 0
        chonCheDo.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonCheDo.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 11.5, weight: .bold)], for: .selected)
        chonCheDo.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuPhu, .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold)], for: .normal)
        chonCheDo.addTarget(self, action: #selector(doiCheDo), for: .valueChanged)

        chonCheDo.isHidden = false
        let hangTren = UIStackView(arrangedSubviews: [nutNVTruoc, nutChonNV, nutNVSau])
        hangTren.axis = .horizontal
        hangTren.spacing = 6
        hangTren.alignment = .center

        nutXoaDuLieuNV.setImage(UIImage(systemName: "trash.fill"), for: .normal)
        nutXoaDuLieuNV.setTitle(" Xoá", for: .normal)
        nutXoaDuLieuNV.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .bold)
        nutXoaDuLieuNV.backgroundColor = BangMauBCTD.doYeuPill
        nutXoaDuLieuNV.tintColor = BangMauBCTD.doYeuChu
        nutXoaDuLieuNV.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutXoaDuLieuNV.layer.cornerRadius = 8
        nutXoaDuLieuNV.layer.borderWidth = 1
        nutXoaDuLieuNV.layer.borderColor = BangMauBCTD.doYeuVach.withAlphaComponent(0.35).cgColor
        nutXoaDuLieuNV.contentEdgeInsets = UIEdgeInsets(top: 7, left: 12, bottom: 7, right: 12)
        nutXoaDuLieuNV.setContentHuggingPriority(.required, for: .horizontal)
        nutXoaDuLieuNV.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutXoaDuLieuNV.addTarget(self, action: #selector(bamXoaDuLieuCuaNV), for: .touchUpInside)

        let hangCheDoVaXoa = UIStackView(arrangedSubviews: [chonCheDo, nutXoaDuLieuNV])
        hangCheDoVaXoa.axis = .horizontal
        hangCheDoVaXoa.spacing = 6
        hangCheDoVaXoa.alignment = .fill

        let nganDieuKhien = UIStackView(arrangedSubviews: [hangTren, hangCheDoVaXoa])
        nganDieuKhien.axis = .vertical
        nganDieuKhien.spacing = 6
        nganDieuKhien.translatesAutoresizingMaskIntoConstraints = false
        thanhDieuKhien.addSubview(nganDieuKhien)

        cuonDoc.alwaysBounceVertical = true
        cuonDoc.showsVerticalScrollIndicator = true
        cuonDoc.translatesAutoresizingMaskIntoConstraints = false

        bangThongSoView = BangThongSoSucKhoeNhanVienView(tongHop: tongHop, ngay: ngay, cheDo: cheDo)
        bangThongSoView.translatesAutoresizingMaskIntoConstraints = false
        bangThongSoView.khiYeuCauCapNhat = { [weak self] in
            self?.napLaiDuLieuHienTai()
        }
        cuonDoc.addSubview(bangThongSoView)

        thanhDieuKhien.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(thanhDieuKhien)
        view.addSubview(cuonDoc)

        NSLayoutConstraint.activate([
            thanhDieuKhien.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            thanhDieuKhien.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            thanhDieuKhien.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),

            nganDieuKhien.topAnchor.constraint(equalTo: thanhDieuKhien.topAnchor, constant: 6),
            nganDieuKhien.bottomAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor, constant: -6),
            nganDieuKhien.leadingAnchor.constraint(equalTo: thanhDieuKhien.leadingAnchor, constant: 8),
            nganDieuKhien.trailingAnchor.constraint(equalTo: thanhDieuKhien.trailingAnchor, constant: -8),

            cuonDoc.topAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor, constant: 4),
            cuonDoc.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cuonDoc.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cuonDoc.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            bangThongSoView.topAnchor.constraint(equalTo: cuonDoc.contentLayoutGuide.topAnchor),
            bangThongSoView.leadingAnchor.constraint(equalTo: cuonDoc.contentLayoutGuide.leadingAnchor),
            bangThongSoView.trailingAnchor.constraint(equalTo: cuonDoc.contentLayoutGuide.trailingAnchor),
            bangThongSoView.bottomAnchor.constraint(equalTo: cuonDoc.contentLayoutGuide.bottomAnchor),
            bangThongSoView.widthAnchor.constraint(equalTo: cuonDoc.frameLayoutGuide.widthAnchor)
        ])

        capNhatNutChonNV()
    }

    private func danhSachNVHienTai() -> [TongHopNhanVien] {
        KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .doanhThuQD, cheDo: cheDo)
    }

    private func capNhatNutChonNV() {
        let ds = danhSachNVHienTai()
        let idx = ds.firstIndex(where: { $0.nhanVien.maNV == tongHop.nhanVien.maNV }) ?? 0
        nutChonNV.setTitle("👤 \(idx + 1)/\(max(1, ds.count)). \(tongHop.nhanVien.hoTen) ▾", for: .normal)
        capNhatTieuDe()
    }

    private func napLaiDuLieuHienTai() {
        let ds = danhSachNVHienTai()
        if let moi = ds.first(where: { $0.nhanVien.maNV == tongHop.nhanVien.maNV }) ?? ds.first {
            tongHop = moi
        }
        capNhatNutChonNV()
        bangThongSoView.capNhat(tongHop: tongHop, ngay: ngay, cheDo: cheDo)
    }

    @objc private func doiCheDo() {
        cheDo = (chonCheDo.selectedSegmentIndex == 1) ? .realtime : .luyKe
        napLaiDuLieuHienTai()
    }

    @objc private func bamNVTruoc() {
        let ds = danhSachNVHienTai()
        guard !ds.isEmpty else { return }
        let idx = ds.firstIndex(where: { $0.nhanVien.maNV == tongHop.nhanVien.maNV }) ?? 0
        let moiIdx = (idx - 1 + ds.count) % ds.count
        tongHop = ds[moiIdx]
        capNhatNutChonNV()
        bangThongSoView.capNhat(tongHop: tongHop, ngay: ngay, cheDo: cheDo)
    }

    @objc private func bamNVSau() {
        let ds = danhSachNVHienTai()
        guard !ds.isEmpty else { return }
        let idx = ds.firstIndex(where: { $0.nhanVien.maNV == tongHop.nhanVien.maNV }) ?? 0
        let moiIdx = (idx + 1) % ds.count
        tongHop = ds[moiIdx]
        capNhatNutChonNV()
        bangThongSoView.capNhat(tongHop: tongHop, ngay: ngay, cheDo: cheDo)
    }

    @objc private func bamMoDanhSachChonNV() {
        let ds = danhSachNVHienTai()
        guard !ds.isEmpty else { return }
        var cacMuc: [MucChonDMX] = ds.enumerated().map { i, item in
            let dtStr = item.doanhThuQD > 0 ? "\(item.doanhThuQD.chuoiSoGonVN) tr" : "--"
            let gcStr = (item.gioCongTaiST > 0.001 || item.gioCongHoTro > 0.001)
                ? " • ⏱️ \(item.gioCongTaiST.chuoiSoMotLeVN)h (+\(item.gioCongHoTro.chuoiSoMotLeVN)h)"
                : ""
            return MucChonDMX(
                tieuDe: "\(i + 1). \(item.nhanVien.hoTen) (id: \(item.nhanVien.maNV)) • DT QĐ: \(dtStr)\(gcStr)",
                dangChon: item.nhanVien.maNV == tongHop.nhanVien.maNV
            ) { [weak self] in
                guard let self else { return }
                self.tongHop = item
                self.capNhatNutChonNV()
                self.bangThongSoView.capNhat(tongHop: item, ngay: self.ngay, cheDo: self.cheDo)
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))
        hienMenuChon(tieuDe: "Chọn nhân viên xem Sức khỏe", cacMuc: cacMuc)
    }

    // MARK: - Xuất / Chia sẻ ảnh Sức khoẻ chi tiết

    @objc private func bamXoaDuLieuCuaNV() {
        let tenNV = tongHop.nhanVien.hoTen
        let maNV = tongHop.nhanVien.maNV
        hienMenuChon(
            tieuDe: "Xoá dữ liệu nhân viên?",
            thongDiep: "Chọn phạm vi dữ liệu muốn xoá:",
            cacMuc: [
                MucChonDMX(tieuDe: "🗑️ Xoá dữ liệu đã quét của \(tenNV) (\(maNV))", kieu: .nguyHiem) { [weak self] in
                    guard let self else { return }
                    KhoDuLieu.dungChung.xoaDuLieuMotNhanVien(maNV: maNV, cho: self.ngay)
                    self.napLaiDuLieuHienTai()
                },
                MucChonDMX(tieuDe: "🗑️ Xoá TOÀN BỘ dữ liệu của tất cả nhân viên", kieu: .nguyHiem) { [weak self] in
                    guard let self else { return }
                    KhoDuLieu.dungChung.xoaDoanhThuNhanVienLuyKeThang(cho: self.ngay, xoaCaThiDuaNV: true)
                    self.napLaiDuLieuHienTai()
                },
                MucChonDMX(tieuDe: "Huỷ", kieu: .huy)
            ]
        )
    }

    @objc private func bamChiaSeAnhSucKhoe() {
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .tenAZ, cheDo: cheDo)
        let hienNS = KhoDuLieu.dungChung.caiDat.hienThiNangSuatNhanVien

        var cacMuc: [MucChonDMX] = [
            MucChonDMX(tieuDe: hienNS ? "☑️ Năng suất: Đang hiện số (Chạm để ẩn *)" : "⬜ Năng suất: Đang ẩn * (Chạm để hiện số)", dangChon: hienNS) { [weak self] in
                guard let self else { return }
                var cd = KhoDuLieu.dungChung.caiDat
                cd.hienThiNangSuatNhanVien.toggle()
                KhoDuLieu.dungChung.luuCaiDat(cd)
                self.napLaiDuLieuHienTai()
            },
            MucChonDMX(tieuDe: "👤 Xuất ảnh nhân viên: \(tongHop.nhanVien.hoTen)") { [weak self] in
                guard let self = self, let anh = self.taoAnhSucKhoeNhanVien() else { return }
                self.hienChiaSe([anh])
            }
        ]

        if !dsNV.isEmpty {
            cacMuc.append(MucChonDMX(tieuDe: "📚 Xuất bộ \(dsNV.count) ảnh rời tất cả NV") { [weak self] in
                guard let self = self else { return }
                let cacAnh = Self.taoTatCaAnhSucKhoe(cho: self.ngay, cheDo: self.cheDo)
                guard !cacAnh.isEmpty else { return }
                self.hienChiaSe(cacAnh)
            })
            cacMuc.append(MucChonDMX(tieuDe: "🖼️ Xuất 1 ảnh gộp tất cả \(dsNV.count) NV") { [weak self] in
                guard let self = self, let anhGop = Self.taoAnhGopTatCaSucKhoe(cho: self.ngay, cheDo: self.cheDo) else { return }
                self.hienChiaSe([anhGop])
            })
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))

        hienMenuChon(
            tieuDe: "Xuất ảnh Sức khoẻ Nhân viên (\(cheDo.tieuDe))",
            cacMuc: cacMuc
        )
    }

    private func hienChiaSe(_ muc: [Any]) {
        let vc = UIActivityViewController(activityItems: muc, applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            if let barItem = navigationItem.rightBarButtonItems?.first ?? navigationItem.rightBarButtonItem {
                pop.barButtonItem = barItem
            } else {
                pop.sourceView = view
                pop.sourceRect = CGRect(x: view.bounds.midX, y: 80, width: 1, height: 1)
            }
        }
        present(vc, animated: true)
    }

    static func taoAnhSucKhoe(cho tongHop: TongHopNhanVien, ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) -> UIImage? {
        BangThongSoSucKhoeNhanVienView.taoAnhBaoCao(cho: tongHop, ngay: ngay, cheDo: cheDo)
    }

    static func taoTatCaAnhSucKhoe(cho ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) -> [UIImage] {
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .tenAZ, cheDo: cheDo)
        return dsNV.compactMap { taoAnhSucKhoe(cho: $0, ngay: ngay, cheDo: cheDo) }
    }

    static func taoAnhGopTatCaSucKhoe(cho ngay: Date, cheDo: LoaiCheDoDoanhThu = .luyKe) -> UIImage? {
        let cacAnh = taoTatCaAnhSucKhoe(cho: ngay, cheDo: cheDo)
        guard !cacAnh.isEmpty else { return nil }
        if cacAnh.count == 1 { return cacAnh[0] }

        let soCot = cacAnh.count >= 4 ? 2 : 1
        let khoangCach: CGFloat = 16
        let rongMoiAnh = cacAnh.map { $0.size.width }.max() ?? 820
        let rong = CGFloat(soCot) * rongMoiAnh + CGFloat(soCot - 1) * khoangCach

        var cacHang: [[UIImage]] = []
        var idx = 0
        while idx < cacAnh.count {
            let cuoi = min(idx + soCot, cacAnh.count)
            cacHang.append(Array(cacAnh[idx..<cuoi]))
            idx = cuoi
        }

        let caoCacHang = cacHang.map { hang in hang.map { $0.size.height }.max() ?? 0 }
        let tongCao = caoCacHang.reduce(0, +) + CGFloat(max(0, cacHang.count - 1)) * khoangCach

        let fmt = UIGraphicsImageRendererFormat.default()
        fmt.scale = tongCao > 6000 ? 1.0 : 1.5
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: rong, height: tongCao), format: fmt).image { ctx in
            UIColor(red: 0.94, green: 0.95, blue: 0.97, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: rong, height: tongCao))
            var y: CGFloat = 0
            for (hIdx, hang) in cacHang.enumerated() {
                for (cIdx, anh) in hang.enumerated() {
                    let x = CGFloat(cIdx) * (rongMoiAnh + khoangCach)
                    anh.draw(in: CGRect(x: x, y: y, width: anh.size.width, height: anh.size.height))
                }
                y += caoCacHang[hIdx] + khoangCach
            }
        }
    }

    func taoAnhSucKhoeNhanVien() -> UIImage? {
        BangThongSoSucKhoeNhanVienView.taoAnhBaoCao(cho: tongHop, ngay: ngay, cheDo: cheDo)
    }
}
