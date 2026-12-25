import UIKit

final class BangThiDuaView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UITableViewDataSource, UITableViewDelegate {
    var khiChonDong: ((DongThiDua) -> Void)?
    var khiSuaDong: ((DongThiDua) -> Void)?
    var khiXoaDong: ((UUID) -> Void)?
    var khiBamQuetAnh: (() -> Void)?
    var khiDoiCheDoDuKien: ((Bool) -> Void)?

    private struct NhomHienThiThiDua {
        let tieuDe: String
        let maMau: MauNhomThiDua
        let danhSach: [DongThiDua]
        let sttBatDau: Int
    }

    private enum HangBang8Cot {
        case tieuDeNhom(NhomHienThiThiDua)
        case duLieu(stt: Int, dong: DongThiDua, maMauNhom: MauNhomThiDua?)
    }

    private var danhSachGoc: [DongThiDua] = []
    private var bangChenhLechLuyKe: [String: Double] = [:]
    private var danhSachHienThi: [DongThiDua] = []
    private var cacNhomHienThi: [NhomHienThiThiDua] = []
    private var hangBang8Cot: [HangBang8Cot] = []
    private(set) var cheDoDoanhThu: LoaiCheDoDoanhThu = .luyKe
    private(set) var dangXemDuKien: Bool = false
    var hieuLucXemDuKien: Bool {
        cheDoDoanhThu == .luyKe && dangXemDuKien
    }

    private var boLoc: BoLocThiDua = .tatCa
    private static let khoaKieuSapXepThiDua = "dmx.thiDua.kieuSapXep"
    private var kieuSapXep: KieuSapXepThiDua = {
        if UserDefaults.standard.object(forKey: BangThiDuaView.khoaKieuSapXepThiDua) != nil,
           let luu = KieuSapXepThiDua(rawValue: UserDefaults.standard.integer(forKey: BangThiDuaView.khoaKieuSapXepThiDua)) {
            return luu
        }
        return .phanTramCaoThap
    }()
    private static let khoaSoCotTrenDienThoai = "dmx.thiDua.soCotTrenDienThoai"
    private var soCotTrenDienThoai = UserDefaults.standard.integer(forKey: BangThiDuaView.khoaSoCotTrenDienThoai) == 2 ? 2 : 1
    private let tieuDeTrong = UILabel()
    private let phuDeTrong = UILabel()

    private let chieuRongCot: [CGFloat] = [42, 224, 52, 92, 92, 96, 88, 88]
    private var tongChieuRongBang: CGFloat { chieuRongCot.reduce(0, +) }
    private let rongBangTienDoXuatAnh: CGFloat = 710
    private var rangBuocRongBang: NSLayoutConstraint?
    private var kieuHienThiDangDung: KieuHienThiBaoCao {
        let kieuCaiDat = KhoDuLieu.dungChung.caiDat.kieuHienThi
        if kieuCaiDat == .bangTienDoNhom { return .bangTienDoNhom }
        return hieuLucXemDuKien ? .theGon : kieuCaiDat
    }

    private var rongBangTienDoManHinh: CGFloat {
        let w = cuonNgang.bounds.width > 10 ? cuonNgang.bounds.width : bounds.width
        return max(348, floor(w))
    }

    private func chieuRongCotTienDo(choRong rong: CGFloat) -> [CGFloat] {
        if rong >= 600 {
            let w0: CGFloat = 38
            let w2: CGFloat = 176
            let w3: CGFloat = 114
            let w4: CGFloat = 130
            let w1 = max(180, rong - w0 - w2 - w3 - w4)
            return [w0, w1, w2, w3, w4]
        } else {
            let w0: CGFloat = 26
            let w2: CGFloat = 94
            let w3: CGFloat = 50
            let w4: CGFloat = 66
            let w1 = max(104, rong - w0 - w2 - w3 - w4)
            return [w0, w1, w2, w3, w4]
        }
    }

    private var mauNavyDongBo: UIColor {
        BangMauBCTD.laToiNeon ? BangMauBCTD.nenMenuToi : UIColor(red: 0.05, green: 0.17, blue: 0.42, alpha: 1.0)
    }

    private var mauVangDongBo: UIColor {
        BangMauBCTD.laToiNeon ? BangMauBCTD.vangChuDao : UIColor(red: 1.0, green: 0.85, blue: 0.08, alpha: 1.0)
    }

    private var mauNenNutDongBo: UIColor {
        BangMauBCTD.laToiNeon ? BangMauBCTD.nenThePhu : UIColor(red: 0.94, green: 0.96, blue: 0.99, alpha: 1.0)
    }

    private var mauVienNutDongBo: UIColor {
        BangMauBCTD.laToiNeon ? BangMauBCTD.vienDam : UIColor(red: 0.77, green: 0.84, blue: 0.94, alpha: 1.0)
    }

    private var mauChuNutDongBo: UIColor {
        BangMauBCTD.laToiNeon ? BangMauBCTD.chuChinh : UIColor(red: 0.05, green: 0.17, blue: 0.42, alpha: 1.0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if kieuHienThiDangDung == .bangTienDoNhom {
            let rongMoi = rongBangTienDoManHinh
            if abs((rangBuocRongBang?.constant ?? 0) - rongMoi) > 1 {
                rangBuocRongBang?.constant = rongMoi
                bang8Cot.reloadData()
            }
        }
    }

    private let chonBoLoc = UISegmentedControl(items: ["Tất cả", "Đạt", "Chưa đạt"])
    private let nutChonMonTheoDoi = UIButton(type: .system)
    private let nutPhanTramDuKien = UIButton(type: .system)
    private let nutChiaNhom = UIButton(type: .system)
    private let nutSapXep = UIButton(type: .system)
    private let nutSoCot = UIButton(type: .system)

    private let cuonNgang = UIScrollView()
    private let bang8Cot = UITableView(frame: .zero, style: .plain)

    private lazy var luoi: UICollectionView = {
        let boCuc = UICollectionViewFlowLayout()
        boCuc.minimumLineSpacing = 5
        boCuc.minimumInteritemSpacing = 6
        let cv = UICollectionView(frame: .zero, collectionViewLayout: boCuc)
        cv.backgroundColor = .clear
        cv.dataSource = self
        cv.delegate = self
        cv.alwaysBounceVertical = true
        cv.register(OTheThiDuaCell.self, forCellWithReuseIdentifier: OTheThiDuaCell.ma)
        cv.register(
            HeaderNhomThiDuaCollectionView.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: HeaderNhomThiDuaCollectionView.ma
        )
        return cv
    }()

    private let khungTrong = UIControl()

    override init(frame: CGRect) {
        super.init(frame: frame)
        taoGiaoDien()
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    private func cauHinhNutDieuKhien(_ nut: UIButton) {
        nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nut.titleLabel?.numberOfLines = 0
        nut.titleLabel?.lineBreakMode = .byWordWrapping
        nut.titleLabel?.textAlignment = .center
        nut.titleLabel?.adjustsFontSizeToFitWidth = true
        nut.titleLabel?.minimumScaleFactor = 0.82
        nut.layer.cornerRadius = 8
        nut.layer.borderWidth = 1
        nut.contentEdgeInsets = UIEdgeInsets(top: 6, left: 5, bottom: 6, right: 5)
    }

    private func taoGiaoDien() {
        backgroundColor = .clear

        chonBoLoc.selectedSegmentIndex = 0
        chonBoLoc.apportionsSegmentWidthsByContent = true
        chonBoLoc.backgroundColor = BangMauBCTD.laToiNeon ? BangMauBCTD.nenThePhu : UIColor(red: 0.91, green: 0.94, blue: 0.98, alpha: 1.0)
        chonBoLoc.selectedSegmentTintColor = mauNavyDongBo
        chonBoLoc.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: mauChuNutDongBo
        ], for: .normal)
        chonBoLoc.setTitleTextAttributes([
            .font: UIFont.systemFont(ofSize: 11, weight: .bold),
            .foregroundColor: mauVangDongBo
        ], for: .selected)
        chonBoLoc.addTarget(self, action: #selector(doiBoLoc), for: .valueChanged)

        cauHinhNutDieuKhien(nutChonMonTheoDoi)
        nutChonMonTheoDoi.backgroundColor = mauNenNutDongBo
        nutChonMonTheoDoi.setTitleColor(mauChuNutDongBo, for: .normal)
        nutChonMonTheoDoi.layer.borderColor = mauVienNutDongBo.cgColor
        nutChonMonTheoDoi.showsMenuAsPrimaryAction = false
        nutChonMonTheoDoi.addTarget(self, action: #selector(moBangChonMonTheoDoi), for: .touchUpInside)
        nutChonMonTheoDoi.widthAnchor.constraint(equalToConstant: 108).isActive = true
        capNhatMenuMonTheoDoi()

        nutPhanTramDuKien.isHidden = true

        cauHinhNutDieuKhien(nutChiaNhom)
        nutChiaNhom.addTarget(self, action: #selector(moBangChiaNhomMon), for: .touchUpInside)
        capNhatNutChiaNhom()

        nutSapXep.setTitle("⇅ \(kieuSapXep.nhanNgan)", for: .normal)
        cauHinhNutDieuKhien(nutSapXep)
        nutSapXep.backgroundColor = mauNenNutDongBo
        nutSapXep.setTitleColor(mauChuNutDongBo, for: .normal)
        nutSapXep.tintColor = mauChuNutDongBo
        nutSapXep.layer.borderColor = mauVienNutDongBo.cgColor
        nutSapXep.addTarget(self, action: #selector(bamMoMenuSapXep), for: .touchUpInside)

        capNhatNutSoCot()
        cauHinhNutDieuKhien(nutSoCot)
        nutSoCot.backgroundColor = mauNenNutDongBo
        nutSoCot.setTitleColor(mauChuNutDongBo, for: .normal)
        nutSoCot.tintColor = mauChuNutDongBo
        nutSoCot.layer.borderColor = mauVienNutDongBo.cgColor
        nutSoCot.addTarget(self, action: #selector(doiSoCot), for: .touchUpInside)

        let hangNutPhu = UIStackView(arrangedSubviews: [nutChiaNhom, nutSapXep, nutSoCot])
        hangNutPhu.axis = .horizontal
        hangNutPhu.spacing = 6
        hangNutPhu.distribution = .fillEqually

        let hangLocVaMon = UIStackView(arrangedSubviews: [chonBoLoc, nutChonMonTheoDoi])
        hangLocVaMon.axis = .horizontal
        hangLocVaMon.spacing = 6

        let thanhDieuKhien = UIStackView(arrangedSubviews: [hangLocVaMon, hangNutPhu])
        thanhDieuKhien.axis = .vertical
        thanhDieuKhien.spacing = 6

        cuonNgang.showsHorizontalScrollIndicator = true
        cuonNgang.showsVerticalScrollIndicator = false
        cuonNgang.bounces = false
        cuonNgang.layer.cornerRadius = 12
        cuonNgang.clipsToBounds = true
        cuonNgang.backgroundColor = .systemBackground

        bang8Cot.dataSource = self
        bang8Cot.delegate = self
        bang8Cot.rowHeight = 56
        bang8Cot.sectionHeaderHeight = 42
        bang8Cot.separatorStyle = .singleLine
        bang8Cot.separatorInset = .zero
        bang8Cot.backgroundColor = .systemBackground
        if #available(iOS 15.0, *) {
            bang8Cot.sectionHeaderTopPadding = 0
        }
        bang8Cot.translatesAutoresizingMaskIntoConstraints = false
        cuonNgang.addSubview(bang8Cot)

        khungTrong.backgroundColor = .secondarySystemGroupedBackground
        khungTrong.layer.cornerRadius = 14
        khungTrong.addTarget(self, action: #selector(bamQuet), for: .touchUpInside)

        let iconTrong = UIImageView(image: UIImage(systemName: "camera.viewfinder"))
        iconTrong.tintColor = .systemBlue
        iconTrong.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 42, weight: .regular)

        tieuDeTrong.text = "Chưa có số Thi đua (Lũy kế)"
        tieuDeTrong.font = .systemFont(ofSize: 15, weight: .bold)
        tieuDeTrong.textAlignment = .center
        tieuDeTrong.numberOfLines = 0
        tieuDeTrong.lineBreakMode = .byWordWrapping

        phuDeTrong.text = "Chạm vào đây hoặc nút quét ảnh góc trên để nhập ảnh."
        phuDeTrong.font = .systemFont(ofSize: 12.5, weight: .regular)
        phuDeTrong.textColor = .secondaryLabel
        phuDeTrong.textAlignment = .center
        phuDeTrong.numberOfLines = 0
        phuDeTrong.lineBreakMode = .byWordWrapping

        let nganTrong = UIStackView(arrangedSubviews: [iconTrong, tieuDeTrong, phuDeTrong])
        nganTrong.axis = .vertical
        nganTrong.spacing = 8
        nganTrong.alignment = .center
        nganTrong.isUserInteractionEnabled = false
        nganTrong.translatesAutoresizingMaskIntoConstraints = false
        khungTrong.addSubview(nganTrong)

        [thanhDieuKhien, cuonNgang, luoi, khungTrong].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }

        NSLayoutConstraint.activate([
            chonBoLoc.heightAnchor.constraint(equalToConstant: 30),
            hangNutPhu.heightAnchor.constraint(greaterThanOrEqualToConstant: 32),

            thanhDieuKhien.topAnchor.constraint(equalTo: topAnchor),
            thanhDieuKhien.leadingAnchor.constraint(equalTo: leadingAnchor),
            thanhDieuKhien.trailingAnchor.constraint(equalTo: trailingAnchor),

            cuonNgang.topAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor, constant: 6),
            cuonNgang.leadingAnchor.constraint(equalTo: leadingAnchor),
            cuonNgang.trailingAnchor.constraint(equalTo: trailingAnchor),
            cuonNgang.bottomAnchor.constraint(equalTo: bottomAnchor),

            bang8Cot.topAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.topAnchor),
            bang8Cot.bottomAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.bottomAnchor),
            bang8Cot.leadingAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.leadingAnchor),
            bang8Cot.trailingAnchor.constraint(equalTo: cuonNgang.contentLayoutGuide.trailingAnchor),
            bang8Cot.heightAnchor.constraint(equalTo: cuonNgang.frameLayoutGuide.heightAnchor),
            {
                let c = bang8Cot.widthAnchor.constraint(equalToConstant: tongChieuRongBang)
                rangBuocRongBang = c
                return c
            }(),

            luoi.topAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor, constant: 6),
            luoi.leadingAnchor.constraint(equalTo: leadingAnchor),
            luoi.trailingAnchor.constraint(equalTo: trailingAnchor),
            luoi.bottomAnchor.constraint(equalTo: bottomAnchor),

            khungTrong.topAnchor.constraint(equalTo: thanhDieuKhien.bottomAnchor, constant: 6),
            khungTrong.leadingAnchor.constraint(equalTo: leadingAnchor),
            khungTrong.trailingAnchor.constraint(equalTo: trailingAnchor),
            khungTrong.bottomAnchor.constraint(equalTo: bottomAnchor),

            nganTrong.centerXAnchor.constraint(equalTo: khungTrong.centerXAnchor),
            nganTrong.centerYAnchor.constraint(equalTo: khungTrong.centerYAnchor),
            nganTrong.leadingAnchor.constraint(greaterThanOrEqualTo: khungTrong.leadingAnchor, constant: 20),
            nganTrong.trailingAnchor.constraint(lessThanOrEqualTo: khungTrong.trailingAnchor, constant: -20)
        ])

        capNhatDanhSach()
    }

    private func capNhatGiaoDienNutDuKien() {
        nutPhanTramDuKien.isHidden = true
        dangXemDuKien = false
        if hieuLucXemDuKien {
            nutPhanTramDuKien.backgroundColor = mauNavyDongBo
            nutPhanTramDuKien.setTitleColor(mauVangDongBo, for: .normal)
            nutPhanTramDuKien.tintColor = mauVangDongBo
            nutPhanTramDuKien.layer.borderColor = mauVangDongBo.cgColor
        } else {
            nutPhanTramDuKien.backgroundColor = mauNenNutDongBo
            nutPhanTramDuKien.setTitleColor(mauChuNutDongBo, for: .normal)
            nutPhanTramDuKien.tintColor = mauChuNutDongBo
            nutPhanTramDuKien.layer.borderColor = mauVienNutDongBo.cgColor
        }
    }

    @objc private func doiCheDoXemDuKien() {
        guard cheDoDoanhThu == .luyKe else { return }
        dangXemDuKien.toggle()
        capNhatGiaoDienNutDuKien()
        capNhatDanhSach()
        khiDoiCheDoDuKien?(hieuLucXemDuKien)
    }

    @objc private func bamMoMenuSapXep() {
        guard let vc = timViewControllerCha() else { return }
        var cacMuc: [MucChonDMX] = KieuSapXepThiDua.allCases.map { kieu in
            MucChonDMX(tieuDe: kieu.nhan, dangChon: kieu == kieuSapXep) { [weak self] in
                guard let self else { return }
                self.kieuSapXep = kieu
                UserDefaults.standard.set(kieu.rawValue, forKey: Self.khoaKieuSapXepThiDua)
                var cd = KhoDuLieu.dungChung.caiDat
                if cd.kieuSapXepThiDua != kieu.rawValue {
                    cd.kieuSapXepThiDua = kieu.rawValue
                    KhoDuLieu.dungChung.luuCaiDat(cd)
                }
                self.nutSapXep.setTitle("⇅ \(kieu.nhanNgan)", for: .normal)
                self.capNhatDanhSach()
            }
        }
        cacMuc.append(MucChonDMX(tieuDe: "Đóng", kieu: .huy))
        vc.hienMenuChon(tieuDe: "Sắp xếp ngành hàng", cacMuc: cacMuc)
    }

    private func napBangChenhLechLuyKe(tu dsLK: [DongThiDua]) {
        var map: [String: Double] = [:]
        for item in dsLK {
            let k = khoaTheoDoi(item)
            if !k.isEmpty {
                map[k] = item.chenhLech
            }
        }
        bangChenhLechLuyKe = map
    }

    private func thuaThieuLuyKeSauRealtime(cho dong: DongThiDua) -> Double? {
        let k = khoaTheoDoi(dong)
        guard let lkChenhLech = bangChenhLechLuyKe[k] else { return nil }
        return lkChenhLech + dong.thucHien
    }

    func ganDanhSach(_ ds: [DongThiDua], cheDo: LoaiCheDoDoanhThu = .luyKe, danhSachLuyKe: [DongThiDua]? = nil) {
        cheDoDoanhThu = cheDo
        if cheDo == .realtime {
            let dsLK = danhSachLuyKe ?? KhoDuLieu.dungChung.duLieu(cho: Date()).danhSachThiDua
            napBangChenhLechLuyKe(tu: dsLK)
        } else {
            bangChenhLechLuyKe = [:]
        }
        danhSachGoc = KhoDuLieu.gopDanhSachThiDua(cu: [], moi: ds)
        capNhatGiaoDienNutDuKien()
        capNhatMenuMonTheoDoi()
        capNhatDanhSach()
    }

    private func khoaTheoDoi(_ dong: DongThiDua) -> String {
        KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
    }

    private func locTheoMonDaChon(_ danhSach: [DongThiDua], cheDo: LoaiCheDoDoanhThu? = nil) -> [DongThiDua] {
        let tap = Set(KhoDuLieu.dungChung.caiDat.khoaMonTheoDoi(cho: cheDo ?? cheDoDoanhThu))
        guard !tap.isEmpty else { return danhSach }
        return danhSach.filter { tap.contains(khoaTheoDoi($0)) }
    }

    private func capNhatMenuMonTheoDoi() {
        let cacMon = Dictionary(grouping: danhSachGoc) { self.khoaTheoDoi($0) }
            .compactMap { khoa, ds -> (String, String)? in
                guard !khoa.isEmpty, let ten = ds.first?.tenNganhHang else { return nil }
                return (khoa, ten)
            }
            .sorted { tenDeSapXep($0.1).localizedCaseInsensitiveCompare(tenDeSapXep($1.1)) == .orderedAscending }
        let daLuu = Set(KhoDuLieu.dungChung.caiDat.khoaMonTheoDoi(cho: cheDoDoanhThu))
        let soChon = daLuu.isEmpty ? cacMon.count : daLuu.filter { $0 != CaiDatDMX.khoaKhongChonMonThiDua }.count
        let nhan = soChon >= cacMon.count ? "Tất cả môn" : "Đã chọn \(soChon)/\(cacMon.count)"
        nutChonMonTheoDoi.setTitle("\(nhan) ▾", for: .normal)
    }

    @objc private func moBangChonMonTheoDoi() {
        let cacMon = Dictionary(grouping: danhSachGoc) { self.khoaTheoDoi($0) }
            .compactMap { khoa, ds -> ManHinhChonMonThiDua.Muc? in
                guard !khoa.isEmpty, let ten = ds.first?.tenNganhHang else { return nil }
                return .init(khoa: khoa, ten: ten)
            }
            .sorted { tenDeSapXep($0.ten).localizedCaseInsensitiveCompare(tenDeSapXep($1.ten)) == .orderedAscending }
        guard !cacMon.isEmpty, let vcCha = timViewControllerCha() else { return }

        let daLuu = Set(KhoDuLieu.dungChung.caiDat.khoaMonTheoDoi(cho: cheDoDoanhThu))
        let dangChon = daLuu.isEmpty ? Set(cacMon.map(\.khoa)) : Set(daLuu.filter { $0 != CaiDatDMX.khoaKhongChonMonThiDua })
        let hop = ManHinhChonMonThiDua(cacMuc: cacMon, dangChon: dangChon, cheDo: cheDoDoanhThu)
        hop.khiThayDoi = { [weak self] tap in
            guard let self else { return }
            var cd = KhoDuLieu.dungChung.caiDat
            let tatCa = Set(cacMon.map(\.khoa))
            let giaTriLuu: [String]
            if tap == tatCa { giaTriLuu = [] }
            else if tap.isEmpty { giaTriLuu = [CaiDatDMX.khoaKhongChonMonThiDua] }
            else { giaTriLuu = Array(tap).sorted() }
            cd.ganKhoaMonTheoDoi(giaTriLuu, cho: self.cheDoDoanhThu)
            KhoDuLieu.dungChung.luuCaiDat(cd)
            NotificationCenter.default.post(name: .yeuCauTaoLaiAnhBaoCaoBot, object: nil)
            NotificationCenter.default.post(name: .duLieuDMXDaDongBo, object: nil)
            self.capNhatMenuMonTheoDoi()
            self.capNhatDanhSach()
        }
        if let sheet = hop.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        vcCha.present(hop, animated: true)
    }

    private func locVaSapXep(_ dsGoc: [DongThiDua], xemDuKien: Bool? = nil, cheDoLoc: LoaiCheDoDoanhThu? = nil) -> [DongThiDua] {
        let xemDK = xemDuKien ?? hieuLucXemDuKien
        var tam = locTheoMonDaChon(dsGoc, cheDo: cheDoLoc)
        switch boLoc {
        case .tatCa: break
        case .daDat: tam = tam.filter { xemDK ? $0.daHoanThanhDuBao : $0.daDat }
        case .chuaDat: tam = tam.filter { xemDK ? !$0.daHoanThanhDuBao : !$0.daDat }
        }

        switch kieuSapXep {
        case .phanTramCaoThap:
            tam.sort { (xemDK ? $0.phanTramDuBao : $0.phanTramHT) > (xemDK ? $1.phanTramDuBao : $1.phanTramHT) }
        case .phanTramThapCao:
            tam.sort { (xemDK ? $0.phanTramDuBao : $0.phanTramHT) < (xemDK ? $1.phanTramDuBao : $1.phanTramHT) }
        case .tenAZ:
            tam.sort { tenDeSapXep($0.tenNganhHang).localizedCaseInsensitiveCompare(tenDeSapXep($1.tenNganhHang)) == .orderedAscending }
        case .tenZA:
            tam.sort { tenDeSapXep($0.tenNganhHang).localizedCaseInsensitiveCompare(tenDeSapXep($1.tenNganhHang)) == .orderedDescending }
        case .thuTuGoc:
            break
        }
        return tam
    }

    private func capNhatNutChiaNhom() {
        let dangChiaNhom = !cacNhomHienThi.isEmpty
        if dangChiaNhom {
            nutChiaNhom.setTitle("📂 \(cacNhomHienThi.count) nhóm", for: .normal)
            nutChiaNhom.backgroundColor = mauNavyDongBo
            nutChiaNhom.setTitleColor(mauVangDongBo, for: .normal)
            nutChiaNhom.tintColor = mauVangDongBo
            nutChiaNhom.layer.borderColor = mauVangDongBo.cgColor
        } else {
            nutChiaNhom.setTitle("📂 Chia nhóm", for: .normal)
            nutChiaNhom.backgroundColor = mauNenNutDongBo
            nutChiaNhom.setTitleColor(mauChuNutDongBo, for: .normal)
            nutChiaNhom.tintColor = mauChuNutDongBo
            nutChiaNhom.layer.borderColor = mauVienNutDongBo.cgColor
        }
    }

    @objc private func moBangChiaNhomMon() {
        guard let vcCha = timViewControllerCha() else { return }
        // Chỉ lấy đúng các môn đã quét trong danh sách hiện tại
        let cacMuc = Dictionary(grouping: danhSachGoc) { self.khoaTheoDoi($0) }
            .compactMap { khoa, ds -> ManHinhChiaNhomThiDua.MucMon? in
                guard !khoa.isEmpty, let ten = ds.first?.tenNganhHang else { return nil }
                return .init(khoa: khoa, ten: ten)
            }
            .sorted { tenDeSapXep($0.ten).localizedCaseInsensitiveCompare(tenDeSapXep($1.ten)) == .orderedAscending }
        let hop = ManHinhChiaNhomThiDua(cacMon: cacMuc)
        hop.khiThayDoi = { [weak self] in
            self?.capNhatDanhSach()
        }
        if let sheet = hop.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        vcCha.present(hop, animated: true)
    }

    private func gomNhom(_ ds: [DongThiDua]) -> [NhomHienThiThiDua] {
        let cd = KhoDuLieu.dungChung.caiDat
        guard cd.batHienThiTheoNhomThiDua, !cd.phanNhomMonThiDua.isEmpty, !ds.isEmpty else {
            return []
        }
        let dsNhom = cd.nhomMonThiDua.isEmpty ? NhomMonThiDua.macDinh : cd.nhomMonThiDua
        let tapIDHopLe = Set(dsNhom.map(\.id))

        let coItNhatMotMonDuocGan = ds.contains { dong in
            guard let id = cd.phanNhomMonThiDua[khoaTheoDoi(dong)] else { return false }
            return tapIDHopLe.contains(id)
        }
        guard coItNhatMotMonDuocGan else { return [] }

        var ketQua: [NhomHienThiThiDua] = []
        var stt = 1
        var daXep = Set<UUID>()

        for nhom in dsNhom {
            let monTrongNhom = ds.filter { dong in
                cd.phanNhomMonThiDua[khoaTheoDoi(dong)] == nhom.id
            }
            guard !monTrongNhom.isEmpty else { continue }
            monTrongNhom.forEach { daXep.insert($0.id) }
            ketQua.append(NhomHienThiThiDua(
                tieuDe: nhom.ten,
                maMau: nhom.maMau,
                danhSach: monTrongNhom,
                sttBatDau: stt
            ))
            stt += monTrongNhom.count
        }

        let conLai = ds.filter { !daXep.contains($0.id) }
        if !conLai.isEmpty {
            ketQua.append(NhomHienThiThiDua(
                tieuDe: "CHƯA PHÂN NHÓM",
                maMau: .xam,
                danhSach: conLai,
                sttBatDau: stt
            ))
        }
        return ketQua
    }

    private func taoHeaderNhomView(
        nhom: NhomHienThiThiDua,
        rong: CGFloat,
        chieuCao: CGFloat,
        xemDuKien: Bool,
        boGoc: CGFloat,
        choXuatAnh: Bool
    ) -> UIView {
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: chieuCao))
        khung.backgroundColor = nhom.maMau.mauHeader(choXuatAnh: choXuatAnh)
        if boGoc > 0 {
            khung.layer.cornerRadius = boGoc
            khung.clipsToBounds = true
        }

        let soMon = nhom.danhSach.count
        let soDat = nhom.danhSach.filter { xemDuKien ? $0.daHoanThanhDuBao : $0.daDat }.count
        let textTrai = "\(nhom.tieuDe.uppercased()) (\(soMon) môn)"
        let textPhai = xemDuKien ? "DK đạt: \(soDat)/\(soMon) môn" : "Đạt: \(soDat)/\(soMon) môn"

        let laHep = (rong < 600)
        let padNgang: CGFloat = laHep ? 8 : 12
        let rongPhai: CGFloat = laHep ? 105 : 145
        let lbTrai = UILabel(frame: CGRect(x: padNgang, y: 0, width: max(60, rong - rongPhai - padNgang * 2 - 4), height: chieuCao))
        lbTrai.text = textTrai
        lbTrai.font = .systemFont(ofSize: laHep ? 11 : 12, weight: .heavy)
        lbTrai.textColor = .white
        lbTrai.lineBreakMode = .byTruncatingTail

        let lbPhai = UILabel(frame: CGRect(x: rong - rongPhai - padNgang, y: 0, width: rongPhai, height: chieuCao))
        lbPhai.text = textPhai
        lbPhai.font = .monospacedDigitSystemFont(ofSize: laHep ? 10.5 : 11.5, weight: .bold)
        lbPhai.textColor = UIColor.white.withAlphaComponent(0.96)
        lbPhai.textAlignment = .right

        khung.addSubview(lbTrai)
        khung.addSubview(lbPhai)
        return khung
    }

    private func capNhatDanhSach() {
        capNhatGiaoDienNutDuKien()
        let xemDK = hieuLucXemDuKien
        let danhSachTheoDoi = locTheoMonDaChon(danhSachGoc)
        let tong = danhSachTheoDoi.count
        let soDat = danhSachTheoDoi.filter { xemDK ? $0.daHoanThanhDuBao : $0.daDat }.count
        let soChuaDat = tong - soDat

        chonBoLoc.setTitle("Tất cả (\(tong))", forSegmentAt: 0)
        chonBoLoc.setTitle("Đạt (\(soDat))", forSegmentAt: 1)
        chonBoLoc.setTitle("Chưa đạt (\(soChuaDat))", forSegmentAt: 2)
        chonBoLoc.damBaoHienThiDayDuText()

        let nhanCheDo = (cheDoDoanhThu == .luyKe) ? "Lũy kế" : "Realtime"
        tieuDeTrong.text = "Chưa có số Thi đua (\(nhanCheDo))"

        danhSachHienThi = locVaSapXep(danhSachGoc, xemDuKien: xemDK)
        cacNhomHienThi = gomNhom(danhSachHienThi)
        if cacNhomHienThi.isEmpty {
            hangBang8Cot = danhSachHienThi.enumerated().map { idx, d in
                .duLieu(stt: idx + 1, dong: d, maMauNhom: nil)
            }
        } else {
            var dsHang: [HangBang8Cot] = []
            for nhom in cacNhomHienThi {
                dsHang.append(.tieuDeNhom(nhom))
                for (i, d) in nhom.danhSach.enumerated() {
                    dsHang.append(.duLieu(stt: nhom.sttBatDau + i, dong: d, maMauNhom: nhom.maMau))
                }
            }
            hangBang8Cot = dsHang
        }
        capNhatNutChiaNhom()

        let kieu = kieuHienThiDangDung
        let trong = danhSachGoc.isEmpty
        let laBang = (kieu == .bangChiTiet || kieu == .bangTienDoNhom)

        khungTrong.isHidden = !trong
        cuonNgang.isHidden = trong || !laBang
        luoi.isHidden = trong || (kieu != .theGon)
        nutSoCot.isHidden = (kieu != .theGon)
        rangBuocRongBang?.constant = (kieu == .bangTienDoNhom) ? rongBangTienDoManHinh : tongChieuRongBang
        bang8Cot.separatorStyle = (kieu == .bangTienDoNhom) ? .none : .singleLine

        // Luôn đồng bộ lại số dòng/ô của cả UITableView & UICollectionView (kể cả khi danh sách rỗng)
        // để tránh crash EXC_BREAKPOINT do indexPath cũ lệch với danhSachHienThi.
        bang8Cot.reloadData()
        luoi.collectionViewLayout.invalidateLayout()
        luoi.reloadData()
    }

    private func tenDeSapXep(_ ten: String) -> String {
        ten.replacingOccurrences(of: "^T\\d{1,2}\\s*[-–]\\s*", with: "", options: .regularExpression)
    }

    @objc private func doiBoLoc() {
        boLoc = BoLocThiDua(rawValue: chonBoLoc.selectedSegmentIndex) ?? .tatCa
        capNhatDanhSach()
    }

    @objc private func doiSoCot() {
        soCotTrenDienThoai = (soCotTrenDienThoai == 1) ? 2 : 1
        UserDefaults.standard.set(soCotTrenDienThoai, forKey: Self.khoaSoCotTrenDienThoai)
        capNhatNutSoCot()
        luoi.collectionViewLayout.invalidateLayout()
        luoi.reloadData()
    }

    private func capNhatNutSoCot() {
        let icon = (soCotTrenDienThoai == 1) ? "rectangle.grid.1x2" : "square.grid.2x2"
        nutSoCot.setTitle(" \(soCotTrenDienThoai) cột", for: .normal)
        nutSoCot.setImage(UIImage(systemName: icon), for: .normal)
    }

    @objc private func bamQuet() {
        khiBamQuetAnh?()
    }

    // MARK: - Mẫu 2: UICollectionView (Thẻ tiến độ — hỗ trợ chia nhóm)

    private func danhSachTrongSection(_ section: Int) -> [DongThiDua] {
        if cacNhomHienThi.isEmpty {
            return section == 0 ? danhSachHienThi : []
        }
        guard cacNhomHienThi.indices.contains(section) else { return [] }
        return cacNhomHienThi[section].danhSach
    }

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        cacNhomHienThi.isEmpty ? 1 : cacNhomHienThi.count
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        danhSachTrongSection(section).count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: OTheThiDuaCell.ma, for: indexPath) as! OTheThiDuaCell
        let dsSection = danhSachTrongSection(indexPath.section)
        guard dsSection.indices.contains(indexPath.item) else { return cell }
        let maMau: MauNhomThiDua? = cacNhomHienThi.indices.contains(indexPath.section) ? cacNhomHienThi[indexPath.section].maMau : nil
        cell.gan(dsSection[indexPath.item], xemDuKien: hieuLucXemDuKien, maMauNhom: maMau)
        return cell
    }

    func collectionView(
        _ collectionView: UICollectionView,
        viewForSupplementaryElementOfKind kind: String,
        at indexPath: IndexPath
    ) -> UICollectionReusableView {
        guard kind == UICollectionView.elementKindSectionHeader,
              let header = collectionView.dequeueReusableSupplementaryView(
                  ofKind: kind,
                  withReuseIdentifier: HeaderNhomThiDuaCollectionView.ma,
                  for: indexPath
              ) as? HeaderNhomThiDuaCollectionView else {
            return UICollectionReusableView()
        }
        guard cacNhomHienThi.indices.contains(indexPath.section) else { return header }
        let nhom = cacNhomHienThi[indexPath.section]
        let xemDK = hieuLucXemDuKien
        let soDat = nhom.danhSach.filter { xemDK ? $0.daHoanThanhDuBao : $0.daDat }.count
        header.gan(tieuDe: nhom.tieuDe, soMon: nhom.danhSach.count, soDat: soDat, xemDuKien: xemDK, maMau: nhom.maMau)
        return header
    }

    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        referenceSizeForHeaderInSection section: Int
    ) -> CGSize {
        guard !cacNhomHienThi.isEmpty, cacNhomHienThi.indices.contains(section) else { return .zero }
        return CGSize(width: max(120, collectionView.bounds.width), height: 34)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        insetForSectionAt section: Int
    ) -> UIEdgeInsets {
        cacNhomHienThi.isEmpty ? .zero : UIEdgeInsets(top: 6, left: 0, bottom: 10, right: 0)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let dsSection = danhSachTrongSection(indexPath.section)
        guard dsSection.indices.contains(indexPath.item) else { return }
        khiChonDong?(dsSection[indexPath.item])
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let rong = max(120, collectionView.bounds.width)
        let dsSection = danhSachTrongSection(indexPath.section)
        guard dsSection.indices.contains(indexPath.item) else {
            return CGSize(width: rong, height: 64)
        }
        let dong = dsSection[indexPath.item]
        let xemDK = hieuLucXemDuKien
        if soCotTrenDienThoai == 2 {
            let rongCot = floor((rong - 6) / 2.0)
            let chiSoDauHang = (indexPath.item / 2) * 2
            let chiSoCuoiHang = min(dsSection.count - 1, chiSoDauHang + 1)
            let cao1 = OTheThiDuaCell.tinhChieuCaoThe(cho: dsSection[chiSoDauHang], rongThe: rongCot, xemDuKien: xemDK)
            let cao2 = OTheThiDuaCell.tinhChieuCaoThe(cho: dsSection[chiSoCuoiHang], rongThe: rongCot, xemDuKien: xemDK)
            return CGSize(width: rongCot, height: max(cao1, cao2))
        }
        let cao = OTheThiDuaCell.tinhChieuCaoThe(cho: dong, rongThe: rong, xemDuKien: xemDK)
        return CGSize(width: rong, height: cao)
    }

    // MARK: - Mẫu 1: UITableView (Bảng 8 cột chi tiết — hỗ trợ chia nhóm)

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        hangBang8Cot.count
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        if kieuHienThiDangDung == .bangTienDoNhom {
            return rongBangTienDoManHinh < 600 ? 36 : 40
        }
        return 42
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        if kieuHienThiDangDung == .bangTienDoNhom {
            return taoDongTieuDeBangTienDo(rong: rongBangTienDoManHinh, cheDo: cheDoDoanhThu, choXuatAnh: false)
        }
        return taoDongTieuDeCot(cheDo: cheDoDoanhThu, xemDuKien: hieuLucXemDuKien)
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        guard hangBang8Cot.indices.contains(indexPath.row) else { return 44 }
        let laBangTienDo = (kieuHienThiDangDung == .bangTienDoNhom)
        switch hangBang8Cot[indexPath.row] {
        case .tieuDeNhom:
            return laBangTienDo ? 30 : 34
        case .duLieu(_, let dong, _):
            if laBangTienDo {
                return tinhChieuCaoDongBangTienDo(dong: dong, rong: rongBangTienDoManHinh)
            }
            return tinhChieuCaoDong8Cot(dong: dong, hienNhanNV: true)
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ma = "DongBang8CotCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: ma) ?? UITableViewCell(style: .default, reuseIdentifier: ma)
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        guard hangBang8Cot.indices.contains(indexPath.row) else { return cell }
        let laBangTienDo = (kieuHienThiDangDung == .bangTienDoNhom)
        let rongTD = rongBangTienDoManHinh
        let viewNoiDung: UIView
        switch hangBang8Cot[indexPath.row] {
        case .tieuDeNhom(let nhom):
            cell.selectionStyle = .none
            viewNoiDung = taoHeaderNhomView(
                nhom: nhom,
                rong: laBangTienDo ? rongTD : tongChieuRongBang,
                chieuCao: laBangTienDo ? 30 : 34,
                xemDuKien: laBangTienDo ? (cheDoDoanhThu == .luyKe) : hieuLucXemDuKien,
                boGoc: 0,
                choXuatAnh: false
            )
        case .duLieu(let stt, let dong, let maMauNhom):
            cell.selectionStyle = .default
            if laBangTienDo {
                let caoDong = tinhChieuCaoDongBangTienDo(dong: dong, rong: rongTD)
                viewNoiDung = taoViewDongBangTienDo(
                    stt: stt,
                    dong: dong,
                    rong: rongTD,
                    chieuCao: caoDong,
                    maMauNhom: maMauNhom,
                    choXuatAnh: false
                )
            } else {
                let caoDong = tinhChieuCaoDong8Cot(dong: dong, hienNhanNV: true)
                viewNoiDung = taoViewDongDuLieu8Cot(
                    stt: stt,
                    dong: dong,
                    chieuCao: caoDong,
                    hienNhanNV: true,
                    xemDuKien: hieuLucXemDuKien,
                    maMauNhom: maMauNhom,
                    choXuatAnh: false
                )
            }
        }
        viewNoiDung.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(viewNoiDung)

        NSLayoutConstraint.activate([
            viewNoiDung.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor),
            viewNoiDung.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor),
            viewNoiDung.topAnchor.constraint(equalTo: cell.contentView.topAnchor),
            viewNoiDung.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor)
        ])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard hangBang8Cot.indices.contains(indexPath.row) else { return }
        if case .duLieu(_, let dong, _) = hangBang8Cot[indexPath.row] {
            khiChonDong?(dong)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard hangBang8Cot.indices.contains(indexPath.row) else { return nil }
        guard case .duLieu(_, let dong, _) = hangBang8Cot[indexPath.row] else { return nil }
        let xoa = UIContextualAction(style: .destructive, title: "Xoá") { [weak self] _, _, hoanTat in
            self?.khiXoaDong?(dong.id)
            hoanTat(true)
        }
        let sua = UIContextualAction(style: .normal, title: "Sửa") { [weak self] _, _, hoanTat in
            self?.khiSuaDong?(dong)
            hoanTat(true)
        }
        sua.backgroundColor = .systemBlue
        return UISwipeActionsConfiguration(actions: [xoa, sua])
    }

    private func tinhChieuCaoDong8Cot(dong: DongThiDua, hienNhanNV: Bool) -> CGFloat {
        let rongTen = chieuRongCot[1] - 12
        let fontTen = UIFont.systemFont(ofSize: 14.5, weight: .bold)
        let rectTen = (dong.tenNganhHang as NSString).boundingRect(
            with: CGSize(width: rongTen, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTen],
            context: nil
        )
        let caoTen = ceil(rectTen.height)
        if hienNhanNV {
            let soNVGiao = KhoDuLieu.dungChung.danhSachMaNVChiaTarget(cho: dong).count
            let moiNV = soNVGiao > 0 ? (dong.target / Double(soNVGiao)) : 0
            let chuoiNV = "👥 \(soNVGiao) NV (\(String(format: "%.1f", moiNV))/NV)"
            let rectNV = (chuoiNV as NSString).boundingRect(
                with: CGSize(width: rongTen, height: CGFloat.greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: fontTen],
                context: nil
            )
            let caoNV = max(18, ceil(rectNV.height))
            return max(58, caoTen + caoNV + 16)
        } else {
            return max(52, caoTen + 18)
        }
    }

    private func taoDongTieuDeCot(cheDo: LoaiCheDoDoanhThu? = nil, xemDuKien: Bool = false) -> UIView {
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: tongChieuRongBang, height: 42))
        khung.backgroundColor = BangMauBCTD.nenHeaderBang

        let cheDoHienThi = cheDo ?? cheDoDoanhThu
        let tieuDe: [String]
        if cheDoHienThi == .luyKe && xemDuKien {
            tieuDe = ["STT", "NGÀNH HÀNG (BẤM XEM NV)", "ĐVT", "THỰC HIỆN", "TARGET", "% HT THÁNG", "DT/SL DỰ KIẾN", "% DỰ KIẾN"]
        } else {
            let cotHT = (cheDoHienThi == .luyKe) ? "% HT THÁNG" : "% HT NGÀY"
            let cotCuoi = (cheDoHienThi == .luyKe) ? "% DỰ KIẾN" : "THỪA/THIẾU LK"
            tieuDe = ["STT", "NGÀNH HÀNG (BẤM XEM NV)", "ĐVT", "THỰC HIỆN", "TARGET", "THIẾU/VƯỢT", cotHT, cotCuoi]
        }
        var xHienTai: CGFloat = 0

        for (i, chu) in tieuDe.enumerated() {
            let rong = chieuRongCot[i]
            let nhan = UILabel(frame: CGRect(x: xHienTai + 4, y: 2, width: rong - 8, height: 37))
            nhan.text = chu
            nhan.font = .systemFont(ofSize: 12.0, weight: .bold)
            nhan.textColor = ((xemDuKien && i == 7) || (!xemDuKien && i == 6)) ? BangMauBCTD.vangChuDao : .white
            nhan.numberOfLines = 0
            nhan.lineBreakMode = .byWordWrapping
            nhan.adjustsFontSizeToFitWidth = false
            nhan.textAlignment = (i == 1) ? .left : .center
            khung.addSubview(nhan)

            xHienTai += rong
            if i < tieuDe.count - 1 {
                let vach = UIView(frame: CGRect(x: xHienTai, y: 0, width: 0.5, height: 42))
                vach.backgroundColor = UIColor.white.withAlphaComponent(0.14)
                khung.addSubview(vach)
            }
        }

        let vachDuoi = UIView(frame: CGRect(x: 0, y: 39.5, width: tongChieuRongBang, height: 2.5))
        vachDuoi.backgroundColor = BangMauBCTD.vangChuDao
        khung.addSubview(vachDuoi)
        return khung
    }

    private func taoViewDongDuLieu8Cot(
        stt: Int,
        dong: DongThiDua,
        chieuCao: CGFloat = 52,
        hienNhanNV: Bool = false,
        xemDuKien: Bool = false,
        maMauNhom: MauNhomThiDua? = nil,
        choXuatAnh: Bool = false
    ) -> UIView {
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: tongChieuRongBang, height: chieuCao))
        let ttHT = BangMauBCTD.mauTrangThai(phanTram: dong.phanTramHT)
        let ttDuBao = BangMauBCTD.mauTrangThai(phanTram: dong.phanTramDuBao)
        let ttChinh = xemDuKien ? ttDuBao : ttHT

        if let maMauNhom {
            khung.backgroundColor = maMauNhom.mauNenDong(choXuatAnh: choXuatAnh)
        } else {
            khung.backgroundColor = ttChinh.pill.withAlphaComponent(0.58)
        }

        let mauChuChinh: UIColor = BangMauBCTD.chuChinh
        let mauChuHT: UIColor = ttHT.chu
        let mauNenHT: UIColor = ttHT.pill
        let mauChuDuBao: UIColor = ttDuBao.chu
        let mauNenDuBao: UIColor = ttDuBao.pill

        let giaTriCot: [String]
        if xemDuKien {
            giaTriCot = [
                "\(stt)",
                dong.tenNganhHang,
                dong.loaiChiTieu.maBang,
                dong.thucHien.chuoiSoLieu,
                dong.target.chuoiSoLieu,
                dong.phanTramHT.chuoiPhanTram,
                dong.duKien.chuoiSoLieu,
                dong.phanTramDuBao.chuoiPhanTram
            ]
        } else {
            let chuCotCuoi: String
            if cheDoDoanhThu == .realtime {
                if let ttLK = thuaThieuLuyKeSauRealtime(cho: dong) {
                    chuCotCuoi = ttLK >= -0.005 ? "+\(max(0, ttLK).chuoiSoLieu)" : "-\(abs(ttLK).chuoiSoLieu)"
                } else {
                    chuCotCuoi = "—"
                }
            } else {
                chuCotCuoi = dong.phanTramDuBao.chuoiPhanTram
            }
            giaTriCot = [
                "\(stt)",
                dong.tenNganhHang,
                dong.loaiChiTieu.maBang,
                dong.thucHien.chuoiSoLieu,
                dong.target.chuoiSoLieu,
                dong.chenhLech.chuoiChenhLech,
                dong.phanTramHT.chuoiPhanTram,
                chuCotCuoi
            ]
        }

        let soNVGiao = KhoDuLieu.dungChung.danhSachMaNVChiaTarget(cho: dong).count
        let moiNV = soNVGiao > 0 ? (dong.target / Double(soNVGiao)) : 0

        // Các cột dùng cỡ chữ lớn, đồng nhất, tự xuống dòng và không bao giờ "..."
        let fontDongNhat = UIFont.monospacedDigitSystemFont(ofSize: 14.5, weight: .bold)
        let fontChuDongNhat = UIFont.systemFont(ofSize: 14.5, weight: .bold)

        var xHienTai: CGFloat = 0
        for i in 0..<giaTriCot.count {
            let rong = chieuRongCot[i]
            let khungO = CGRect(x: xHienTai, y: 0, width: rong, height: chieuCao)

            let laCotPhanTram = xemDuKien ? (i == 5 || i == 7) : (i == 6 || i == 7)
            if laCotPhanTram {
                let badge = UILabel(frame: khungO.insetBy(dx: 5, dy: max(4, (chieuCao - 30) / 2)))
                badge.text = giaTriCot[i]
                badge.font = fontDongNhat
                badge.textAlignment = .center
                badge.numberOfLines = 0
                badge.lineBreakMode = .byWordWrapping
                badge.adjustsFontSizeToFitWidth = false
                if xemDuKien {
                    badge.textColor = (i == 7) ? mauChuDuBao : mauChuHT
                    badge.backgroundColor = (i == 7) ? mauNenDuBao : mauNenHT
                } else {
                    badge.textColor = (i == 6) ? mauChuHT : mauChuDuBao
                    badge.backgroundColor = (i == 6) ? mauNenHT : mauNenDuBao
                }
                badge.layer.cornerRadius = 6
                badge.clipsToBounds = true
                khung.addSubview(badge)
            } else if i == 1 && hienNhanNV {
                let chuoiNV = "👥 \(soNVGiao) NV (\(String(format: "%.1f", moiNV))/NV)"
                let rectNV = (chuoiNV as NSString).boundingRect(
                    with: CGSize(width: rong - 12, height: CGFloat.greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: [.font: fontChuDongNhat],
                    context: nil
                )
                let caoNV = max(18, ceil(rectNV.height))
                let caoTen = max(20, chieuCao - caoNV - 10)

                let coSao8 = KhoDuLieu.dungChung.caiDat.coDanhDauSao(khoa: khoaTheoDoi(dong))
                let lbTen = UILabel(frame: CGRect(x: xHienTai + 6, y: 4, width: rong - 12, height: caoTen))
                lbTen.text = coSao8 ? "★ \(dong.tenNganhHang)" : dong.tenNganhHang
                lbTen.font = fontChuDongNhat
                lbTen.textColor = coSao8 ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : mauChuChinh
                lbTen.numberOfLines = 0
                lbTen.lineBreakMode = .byWordWrapping
                lbTen.adjustsFontSizeToFitWidth = false

                let lbNV = UILabel(frame: CGRect(x: xHienTai + 6, y: chieuCao - caoNV - 4, width: rong - 12, height: caoNV))
                lbNV.text = chuoiNV
                lbNV.font = fontChuDongNhat
                lbNV.textColor = BangMauBCTD.indigoDam
                lbNV.numberOfLines = 0
                lbNV.lineBreakMode = .byWordWrapping
                lbNV.adjustsFontSizeToFitWidth = false

                khung.addSubview(lbTen)
                khung.addSubview(lbNV)
            } else {
                let nhan = UILabel(frame: khungO.insetBy(dx: 6, dy: 4))
                nhan.text = giaTriCot[i]
                nhan.numberOfLines = 0
                nhan.lineBreakMode = .byWordWrapping
                nhan.adjustsFontSizeToFitWidth = false
                if i == 1 {
                    let coSao8 = KhoDuLieu.dungChung.caiDat.coDanhDauSao(khoa: khoaTheoDoi(dong))
                    nhan.text = coSao8 ? "★ \(dong.tenNganhHang)" : dong.tenNganhHang
                    nhan.font = fontChuDongNhat
                    nhan.textAlignment = .left
                    nhan.textColor = coSao8 ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : mauChuChinh
                } else if i == 0 {
                    nhan.font = fontDongNhat
                    nhan.textAlignment = .center
                    nhan.textColor = BangMauBCTD.indigoDam
                } else if i == 2 {
                    nhan.font = fontDongNhat
                    nhan.textAlignment = .center
                    nhan.textColor = BangMauBCTD.chuMo
                } else if i == 5 {
                    nhan.font = fontDongNhat
                    nhan.textAlignment = .right
                    nhan.textColor = xemDuKien ? mauChuDuBao : mauChuHT
                } else if i == 3 && dong.thucHien < 0 {
                    nhan.font = fontDongNhat
                    nhan.textAlignment = .right
                    nhan.textColor = BangMauBCTD.doYeuChu
                } else {
                    nhan.font = fontDongNhat
                    nhan.textAlignment = .right
                    nhan.textColor = mauChuChinh
                }
                khung.addSubview(nhan)
            }

            xHienTai += rong
            if i < giaTriCot.count - 1 {
                let vach = UIView(frame: CGRect(x: xHienTai, y: 0, width: 0.5, height: chieuCao))
                vach.backgroundColor = BangMauBCTD.vienThe
                khung.addSubview(vach)
            }
        }
        return khung
    }

    // MARK: - Mẫu 3: Bảng Tiến Độ Nhóm (Thanh tiến độ trong dòng + đánh dấu ★ nổi bật)

    private func tinhChieuCaoDongBangTienDo(dong: DongThiDua, rong: CGFloat) -> CGFloat {
        let cot = chieuRongCotTienDo(choRong: rong)
        let laHep = (rong < 600)
        let rongTen = cot[1] - (laHep ? 8 : 12)
        let coSao = KhoDuLieu.dungChung.caiDat.coDanhDauSao(khoa: khoaTheoDoi(dong))
        let chuoiTen = coSao ? "★ \(dong.tenNganhHang)" : dong.tenNganhHang
        let fontTen = UIFont.systemFont(ofSize: laHep ? 11.5 : 12.5, weight: .bold)
        let rect = (chuoiTen as NSString).boundingRect(
            with: CGSize(width: rongTen, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTen],
            context: nil
        )
        return max(laHep ? 42 : 44, ceil(rect.height) + (laHep ? 16 : 20))
    }

    private func taoDongTieuDeBangTienDo(rong: CGFloat, cheDo: LoaiCheDoDoanhThu? = nil, choXuatAnh: Bool = false) -> UIView {
        let cheDoHT = cheDo ?? cheDoDoanhThu
        let cot = chieuRongCotTienDo(choRong: rong)
        let laHep = (rong < 600)
        let cao: CGFloat = laHep ? 36 : 40
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: cao))
        khung.backgroundColor = UIColor(red: 1.0, green: 0.85, blue: 0.08, alpha: 1.0)

        let tieuDe: [String]
        if laHep {
            tieuDe = ["STT", "Môn thi đua", "TH / Target", "HT", cheDoHT == .luyKe ? "DK tháng" : "Thừa/Thiếu LK"]
        } else {
            tieuDe = ["STT", "Môn thi đua", "Thực hiện / Target", "Hoàn thành", cheDoHT == .luyKe ? "DK cuối tháng" : "Thừa/Thiếu LK"]
        }
        let canLe: [NSTextAlignment] = [.center, .left, .right, .center, .right]
        var x: CGFloat = 0
        for i in 0..<tieuDe.count {
            let w = cot[i]
            let padTrai: CGFloat = (i == 1) ? (laHep ? 4 : 8) : (laHep ? 2 : 6)
            let padPhai: CGFloat = (i == 4) ? (laHep ? 6 : 12) : (laHep ? 2 : 6)
            let lb = UILabel(frame: CGRect(x: x + padTrai, y: 2, width: max(12, w - padTrai - padPhai), height: cao - 4))
            lb.text = tieuDe[i]
            lb.font = .systemFont(ofSize: laHep ? 10.5 : 13, weight: .heavy)
            lb.textColor = UIColor(red: 0.07, green: 0.09, blue: 0.15, alpha: 1.0)
            lb.textAlignment = canLe[i]
            lb.numberOfLines = 1
            lb.adjustsFontSizeToFitWidth = true
            lb.minimumScaleFactor = 0.78
            khung.addSubview(lb)
            x += w
        }
        return khung
    }

    private func taoViewDongBangTienDo(
        stt: Int,
        dong: DongThiDua,
        rong: CGFloat,
        chieuCao: CGFloat,
        maMauNhom: MauNhomThiDua?,
        choXuatAnh: Bool
    ) -> UIView {
        let cot = chieuRongCotTienDo(choRong: rong)
        let laHep = (rong < 600)
        let mauNhom = maMauNhom ?? .xam
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: chieuCao))
        khung.backgroundColor = mauNhom.mauNenNhat(choXuatAnh: choXuatAnh)

        // Thanh tiến độ ngang theo % Hoàn thành (từ mép trái tới hết cột Thực hiện / Target)
        let rongVungTienDo = cot[0] + cot[1] + cot[2]
        let tyLeHT = CGFloat(min(1.0, max(0.0, dong.phanTramHT / 100.0)))
        if tyLeHT > 0.001 {
            let rongThanh = max(10, rongVungTienDo * tyLeHT)
            let thanh = UIView(frame: CGRect(x: 0, y: 2, width: rongThanh, height: chieuCao - 4))
            thanh.backgroundColor = mauNhom.mauThanhTienDo(choXuatAnh: choXuatAnh)
            thanh.layer.cornerRadius = laHep ? 6 : 8
            thanh.layer.maskedCorners = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
            thanh.clipsToBounds = true
            khung.addSubview(thanh)
        }

        let coSao = KhoDuLieu.dungChung.caiDat.coDanhDauSao(khoa: khoaTheoDoi(dong))
        let mauDoSao = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
        let mauChuChinh = (choXuatAnh || !BangMauBCTD.laToiNeon)
            ? UIColor(red: 0.10, green: 0.13, blue: 0.20, alpha: 1.0)
            : BangMauBCTD.chuChinh

        var x: CGFloat = 0

        // Cột 0: STT
        let w0 = cot[0]
        let lbSTT = UILabel(frame: CGRect(x: x + 2, y: 0, width: w0 - 4, height: chieuCao))
        lbSTT.text = "\(stt)"
        lbSTT.font = .monospacedDigitSystemFont(ofSize: laHep ? 10.5 : 12, weight: .semibold)
        lbSTT.textColor = mauNhom.mauChuTen(choXuatAnh: choXuatAnh).withAlphaComponent(0.78)
        lbSTT.textAlignment = .center
        khung.addSubview(lbSTT)
        x += w0

        // Cột 1: Môn thi đua (nổi bật đỏ + ★ nếu được đánh dấu sao)
        let w1 = cot[1]
        let lbTen = UILabel(frame: CGRect(x: x + (laHep ? 4 : 8), y: 3, width: w1 - (laHep ? 8 : 12), height: chieuCao - 6))
        lbTen.text = coSao ? "★ \(dong.tenNganhHang)" : dong.tenNganhHang
        lbTen.font = .systemFont(ofSize: laHep ? 11.5 : 12.5, weight: .bold)
        lbTen.textColor = coSao ? mauDoSao : mauNhom.mauChuTen(choXuatAnh: choXuatAnh)
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        khung.addSubview(lbTen)
        x += w1

        // Cột 2: Thực hiện / Target + dòng phụ (Đã đạt chỉ tiêu / Còn thiếu ...)
        let w2 = cot[2]
        let topSoY: CGFloat = max(3, (chieuCao - (laHep ? 30 : 34)) / 2)
        let lbSo = UILabel(frame: CGRect(x: x + 2, y: topSoY, width: w2 - (laHep ? 6 : 10), height: laHep ? 16 : 18))
        lbSo.text = "\(dong.thucHien.chuoiSoVN) / \(dong.target.chuoiSoVN)"
        lbSo.font = .monospacedDigitSystemFont(ofSize: laHep ? 10.5 : 12.5, weight: .bold)
        lbSo.textColor = dong.thucHien < 0 ? mauDoSao : mauChuChinh
        lbSo.textAlignment = .right
        lbSo.adjustsFontSizeToFitWidth = true
        lbSo.minimumScaleFactor = 0.72
        khung.addSubview(lbSo)

        let lbPhu = UILabel(frame: CGRect(x: x + 2, y: topSoY + (laHep ? 16 : 18), width: w2 - (laHep ? 6 : 10), height: laHep ? 14 : 16))
        if dong.conThieu <= 0.005 {
            lbPhu.text = laHep ? "Đã đạt" : "Đã đạt chỉ tiêu"
            lbPhu.textColor = UIColor(red: 0.09, green: 0.50, blue: 0.31, alpha: 1.0)
        } else {
            lbPhu.text = laHep ? "Thiếu \(dong.conThieu.chuoiSoVN)" : "Còn thiếu \(dong.conThieu.chuoiSoVN)"
            lbPhu.textColor = UIColor(red: 0.72, green: 0.18, blue: 0.18, alpha: 1.0)
        }
        lbPhu.font = .systemFont(ofSize: laHep ? 9.5 : 10.5, weight: .semibold)
        lbPhu.textAlignment = .right
        lbPhu.adjustsFontSizeToFitWidth = true
        lbPhu.minimumScaleFactor = 0.75
        khung.addSubview(lbPhu)
        x += w2

        // Cột 3: Hoàn thành (%)
        let w3 = cot[3]
        let ttHT = BangMauBCTD.mauTrangThai(phanTram: dong.phanTramHT)
        let lbHT = UILabel(frame: CGRect(x: x + 2, y: 0, width: w3 - 4, height: chieuCao))
        lbHT.text = dong.phanTramHT.chuoiPhanTramVN
        lbHT.font = .monospacedDigitSystemFont(ofSize: laHep ? 11 : 13, weight: .heavy)
        lbHT.textColor = ttHT.chu
        lbHT.textAlignment = .center
        lbHT.adjustsFontSizeToFitWidth = true
        lbHT.minimumScaleFactor = 0.75
        khung.addSubview(lbHT)
        x += w3

        // Cột 4: DK cuối tháng (Lũy kế) hoặc Thừa/Thiếu LK sau trừ Realtime (Realtime)
        let w4 = cot[4]
        let pillH: CGFloat = laHep ? 24 : 26
        let pillW: CGFloat = w4 - (laHep ? 10 : 18)
        let khungPill = UIView(frame: CGRect(x: x + (laHep ? 4 : 6), y: (chieuCao - pillH) / 2, width: pillW, height: pillH))
        khungPill.layer.cornerRadius = 6
        khungPill.clipsToBounds = true

        let lbDK = UILabel(frame: CGRect(x: 4, y: 0, width: pillW - (laHep ? 8 : 12), height: pillH))
        if cheDoDoanhThu == .realtime {
            if let ttLK = thuaThieuLuyKeSauRealtime(cho: dong) {
                let daDatLK = ttLK >= -0.005
                lbDK.text = daDatLK ? "+\(max(0, ttLK).chuoiSoVN) ✓" : "-\(abs(ttLK).chuoiSoVN)"
                lbDK.textColor = daDatLK
                    ? UIColor(red: 0.08, green: 0.48, blue: 0.28, alpha: 1.0)
                    : UIColor(red: 0.76, green: 0.14, blue: 0.14, alpha: 1.0)
                khungPill.backgroundColor = daDatLK
                    ? UIColor(red: 0.16, green: 0.72, blue: 0.44, alpha: 0.20)
                    : UIColor(red: 0.88, green: 0.22, blue: 0.22, alpha: 0.16)
            } else {
                lbDK.text = "—"
                lbDK.textColor = mauChuChinh.withAlphaComponent(0.55)
                khungPill.backgroundColor = mauNhom.mauThanhTienDo(choXuatAnh: choXuatAnh).withAlphaComponent(0.30)
            }
        } else {
            let ttDK = BangMauBCTD.mauTrangThai(phanTram: dong.phanTramDuBao)
            khungPill.backgroundColor = mauNhom.mauThanhTienDo(choXuatAnh: choXuatAnh).withAlphaComponent(0.58)
            let ptDKLamTron = Int(round(dong.phanTramDuBao))
            lbDK.text = dong.daHoanThanhDuBao ? "\(ptDKLamTron)% ✓" : "\(ptDKLamTron)%"
            lbDK.textColor = ttDK.chu
        }
        lbDK.font = .monospacedDigitSystemFont(ofSize: laHep ? 10.5 : 12.5, weight: .heavy)
        lbDK.textAlignment = .right
        lbDK.adjustsFontSizeToFitWidth = true
        lbDK.minimumScaleFactor = 0.68
        khungPill.addSubview(lbDK)
        khung.addSubview(khungPill)

        // Đường kẻ mảnh ngăn dòng
        let vachDuoi = UIView(frame: CGRect(x: 0, y: chieuCao - 1, width: rong, height: 1))
        vachDuoi.backgroundColor = (choXuatAnh || !BangMauBCTD.laToiNeon)
            ? UIColor.white.withAlphaComponent(0.85)
            : BangMauBCTD.vienThe.withAlphaComponent(0.45)
        khung.addSubview(vachDuoi)

        return khung
    }

    private struct BoCucHeroXuatAnh {
        let rongNoiDung: CGFloat
        let rongKPI: CGFloat
        let rongKhoiNV: CGFloat
        let khoangCachHero: CGFloat
        let chieuCaoHero: CGFloat
        let khoiNVView: UIView?
    }

    /// Tạo khối Bảng Xếp Hạng Doanh Thu Nhân Viên (mẫu thẻ trắng + thanh tiến độ xanh dương)
    /// đặt ngay bên phải Cụm 7 thẻ KPI trong ảnh xuất Thi đua Lũy kế & Realtime.
    /// - Không có NV: giữ nguyên bề rộng gốc.
    /// - 1..9 NV: nới rộng ảnh (>= 1100pt), 1 bảng nhân viên đặt bên phải cụm KPI.
    /// - > 9 NV: nới rộng ảnh (>= 1300pt), tách 2 bảng nhân viên đặt cạnh nhau bên phải cụm KPI.
    private func tinhBoCucHeroXuatAnh(
        rongGoc: CGFloat,
        ngay: Date,
        cheDo: LoaiCheDoDoanhThu
    ) -> BoCucHeroXuatAnh {
        let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngay, sapXep: .doanhThuQD, cheDo: cheDo)
        guard !dsNV.isEmpty else {
            return BoCucHeroXuatAnh(
                rongNoiDung: rongGoc,
                rongKPI: rongGoc,
                rongKhoiNV: 0,
                khoangCachHero: 0,
                chieuCaoHero: 260,
                khoiNVView: nil
            )
        }

        let tach2Bang = dsNV.count > 9
        let rongNoiDung = max(rongGoc, tach2Bang ? 1300 : 1100)
        let khoangCachHero: CGFloat = 12
        let rongKhoiNV: CGFloat = tach2Bang ? 620 : 420
        let rongKPI = rongNoiDung - rongKhoiNV - khoangCachHero

        let tongDTDuong = dsNV.reduce(0.0) { $0 + max(0.0, $1.doanhThuQD) }
        let maxDT = dsNV.reduce(0.0) { max($0, $1.doanhThuQD) }

        let gapThe: CGFloat = 10
        let nhomThe: [(tieuDe: String, hangBatDau: Int, ds: [TongHopNhanVien])]
        if tach2Bang {
            let mid = Int(ceil(Double(dsNV.count) / 2.0))
            nhomThe = [
                ("DOANH THU NHÂN VIÊN (1–\(mid))", 1, Array(dsNV.prefix(mid))),
                ("DOANH THU NHÂN VIÊN (\(mid + 1)–\(dsNV.count))", mid + 1, Array(dsNV.dropFirst(mid)))
            ]
        } else {
            nhomThe = [("DOANH THU NHÂN VIÊN", 1, dsNV)]
        }

        let rongThe: CGFloat = tach2Bang ? (rongKhoiNV - gapThe) / 2.0 : rongKhoiNV
        let soDongMax = nhomThe.map(\.ds.count).max() ?? 0
        let padX: CGFloat = tach2Bang ? 10 : 14
        let caoHeaderThe: CGFloat = tach2Bang ? 44 : 48
        let caoDong: CGFloat = tach2Bang ? 29 : 31
        let chieuCaoHero: CGFloat = max(260, caoHeaderThe + CGFloat(soDongMax) * caoDong + 10)
        let rongBenTrong = rongThe - padX * 2

        let mauTieuDe = UIColor(red: 0.07, green: 0.21, blue: 0.48, alpha: 1.0)
        let mauPhu = UIColor(red: 0.39, green: 0.45, blue: 0.55, alpha: 1.0)
        let mauTen = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
        let mauSo = UIColor(red: 0.09, green: 0.28, blue: 0.61, alpha: 1.0)
        let mauVien = UIColor(red: 0.85, green: 0.88, blue: 0.93, alpha: 1.0)
        let mauNenThanh = UIColor(red: 0.89, green: 0.91, blue: 0.94, alpha: 1.0)
        let mauThanhXanh = UIColor(red: 0.15, green: 0.39, blue: 0.92, alpha: 1.0)

        let fontTieuDe = UIFont.systemFont(ofSize: tach2Bang ? 13.0 : 15.5, weight: .heavy)
        let fontPhu = UIFont.systemFont(ofSize: tach2Bang ? 10.0 : 11.0, weight: .semibold)
        let fontTen = UIFont.systemFont(ofSize: tach2Bang ? 11.0 : 12.0, weight: .bold)
        let fontSo = UIFont.monospacedDigitSystemFont(ofSize: tach2Bang ? 10.5 : 11.5, weight: .bold)

        let khungTong = UIView(frame: CGRect(x: 0, y: 0, width: rongKhoiNV, height: chieuCaoHero))
        khungTong.backgroundColor = .clear
        khungTong.overrideUserInterfaceStyle = .light

        for (cIdx, theInfo) in nhomThe.enumerated() {
            let xThe = CGFloat(cIdx) * (rongThe + gapThe)
            let the = UIView(frame: CGRect(x: xThe, y: 0, width: rongThe, height: chieuCaoHero))
            the.backgroundColor = .white
            the.layer.cornerRadius = 12
            the.layer.borderWidth = 1.1
            the.layer.borderColor = mauVien.cgColor
            the.clipsToBounds = true

            let lbTieuDe = UILabel(frame: CGRect(x: padX, y: 9, width: rongBenTrong, height: 18))
            lbTieuDe.text = theInfo.tieuDe
            lbTieuDe.font = fontTieuDe
            lbTieuDe.textColor = mauTieuDe
            lbTieuDe.adjustsFontSizeToFitWidth = true
            lbTieuDe.minimumScaleFactor = 0.80
            the.addSubview(lbTieuDe)

            let lbPhu = UILabel(frame: CGRect(x: padX, y: 27, width: rongBenTrong, height: 14))
            lbPhu.text = "DT QĐ (triệu) · % tỉ trọng · SL"
            lbPhu.font = fontPhu
            lbPhu.textColor = mauPhu
            the.addSubview(lbPhu)

            for (idx, nv) in theInfo.ds.enumerated() {
                let hang = theInfo.hangBatDau + idx
                let yDong = caoHeaderThe + CGFloat(idx) * caoDong
                let dtVal = nv.doanhThuQD
                let slVal = nv.soLuongDon
                let tyTrong = tongDTDuong > 0.0001 ? (max(0.0, dtVal) / tongDTDuong) * 100.0 : 0.0
                let tyLeThanh = maxDT > 0.0001 ? min(1.0, max(0.0, dtVal / maxDT)) : 0.0
                let tyTrongStr = String(format: "%.1f%%", tyTrong).replacingOccurrences(of: ".", with: ",")
                let chuSo = "\(dtVal.chuoiSoVN) · \(tyTrongStr) · SL \(slVal.chuoiSoVN)"

                let rongSoRaw = ceil((chuSo as NSString).size(withAttributes: [.font: fontSo]).width) + 4
                let rongSo = min(rongSoRaw, rongBenTrong * 0.50)
                let rongTen = max(60, rongBenTrong - rongSo - 6)

                let lbTen = UILabel(frame: CGRect(x: padX, y: yDong + 1, width: rongTen, height: 15))
                lbTen.text = "\(hang). \(nv.nhanVien.hoTen)"
                lbTen.font = fontTen
                lbTen.textColor = mauTen
                lbTen.lineBreakMode = .byTruncatingTail
                the.addSubview(lbTen)

                let lbSo = UILabel(frame: CGRect(x: rongThe - padX - rongSo, y: yDong + 1, width: rongSo, height: 15))
                lbSo.text = chuSo
                lbSo.font = fontSo
                lbSo.textColor = mauSo
                lbSo.textAlignment = .right
                lbSo.adjustsFontSizeToFitWidth = true
                lbSo.minimumScaleFactor = 0.78
                the.addSubview(lbSo)

                let nenThanh = UIView(frame: CGRect(x: padX, y: yDong + 18, width: rongBenTrong, height: 6.5))
                nenThanh.backgroundColor = mauNenThanh
                nenThanh.layer.cornerRadius = 3.25
                nenThanh.clipsToBounds = true
                the.addSubview(nenThanh)

                if tyLeThanh > 0.0001 {
                    let wFill = max(6.5, round(rongBenTrong * CGFloat(tyLeThanh)))
                    let thanhFill = UIView(frame: CGRect(x: 0, y: 0, width: wFill, height: 6.5))
                    thanhFill.backgroundColor = mauThanhXanh
                    thanhFill.layer.cornerRadius = 3.25
                    nenThanh.addSubview(thanhFill)
                }
            }

            khungTong.addSubview(the)
        }

        return BoCucHeroXuatAnh(
            rongNoiDung: rongNoiDung,
            rongKPI: rongKPI,
            rongKhoiNV: rongKhoiNV,
            khoangCachHero: khoangCachHero,
            chieuCaoHero: chieuCaoHero,
            khoiNVView: khungTong
        )
    }

    private func taoAnhMauBangTienDoNhom(
        ngay: Date,
        doanhThu: ThongTinDoanhThu,
        danhSach: [DongThiDua],
        cheDoDoanhThu: LoaiCheDoDoanhThu,
        xemDuKien: Bool = false,
        thongTinDonVi: String,
        capNhatLuc: String
    ) -> UIImage? {
        let ds = danhSach
        let dungDK = (cheDoDoanhThu == .luyKe)
        let soDat = ds.filter { dungDK ? $0.daHoanThanhDuBao : $0.daDat }.count
        let soKhongDat = ds.count - soDat

        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let nhanCheDo = (cheDoDoanhThu == .luyKe)
            ? (xemDuKien ? "LŨY KẾ (% DỰ KIẾN CUỐI THÁNG)" : "LŨY KẾ (TIẾN ĐỘ THEO NHÓM)")
            : "REALTIME (TIẾN ĐỘ THEO NHÓM)"

        let le: CGFloat = 16
        let hero = tinhBoCucHeroXuatAnh(rongGoc: rongBangTienDoXuatAnh, ngay: ngay, cheDo: cheDoDoanhThu)
        let rongBang = hero.rongNoiDung
        let chieuRongAnh = rongBang + le * 2
        let rongNoiDung = rongBang
        let chieuCaoHeaderCot: CGFloat = 40
        let chieuCaoHeaderNhom: CGFloat = 32
        let cacNhom = gomNhom(ds)

        let tongCaoCacDong: CGFloat
        if ds.isEmpty {
            tongCaoCacDong = 52
        } else if cacNhom.isEmpty {
            tongCaoCacDong = ds.reduce(CGFloat(0)) { $0 + tinhChieuCaoDongBangTienDo(dong: $1, rong: rongBang) }
        } else {
            tongCaoCacDong = cacNhom.reduce(CGFloat(0)) { tong, nhom in
                let caoMon = nhom.danhSach.reduce(CGFloat(0)) { $0 + tinhChieuCaoDongBangTienDo(dong: $1, rong: rongBang) }
                return tong + chieuCaoHeaderNhom + caoMon
            }
        }

        let chuPhu = "Ngày \(ngayStr)\(capNhatLuc.isEmpty ? "" : "  •  Cập nhật: \(capNhatLuc)")"
        let chuTieuDe = "BẢNG TỔNG HỢP THI ĐUA — \(nhanCheDo)"
        let nhanDat = dungDK ? "DK đạt" : "Đạt"
        let nhanChuaDat = dungDK ? "DK chưa đạt" : "Chưa đạt"
        let chuThongKe = "Tổng: \(ds.count) môn   •   \(nhanDat): \(soDat)   •   \(nhanChuaDat): \(soKhongDat)"

        let banner = BangMauBCTD.taoHeaderBannerBaoCao(
            rong: chieuRongAnh,
            kicker: chuPhu,
            tieuDe: chuTieuDe,
            thongKePhu: chuThongKe
        )
        let chieuCaoDoanhThu: CGFloat = hero.chieuCaoHero + 12
        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let caoFooter: CGFloat = tenDonViChan.isEmpty ? 0 : 30
        let chieuCaoAnh = banner.chieuCao + 14 + chieuCaoDoanhThu + chieuCaoHeaderCot + tongCaoCacDong + caoFooter + le

        let khungBaoCao = UIView(frame: CGRect(x: 0, y: 0, width: chieuRongAnh, height: chieuCaoAnh))
        khungBaoCao.backgroundColor = .white
        khungBaoCao.overrideUserInterfaceStyle = .light
        khungBaoCao.addSubview(banner.view)

        var yHienTai = banner.chieuCao + 14

        let cumChiSo = CumChiSoChinhView(coLon: true, anHangNutCheDo: true)
        cumChiSo.overrideUserInterfaceStyle = .light
        cumChiSo.frame = CGRect(x: le, y: yHienTai, width: hero.rongKPI, height: hero.chieuCaoHero)
        let soDatThucTe = ds.filter { $0.daDat }.count
        let soDatDuKien: Int? = (cheDoDoanhThu == .luyKe) ? ds.filter { $0.daHoanThanhDuBao }.count : nil
        cumChiSo.capNhat(doanhThu: doanhThu, soNganhDat: soDatThucTe, tongSoNganh: ds.count, ngay: ngay, cheDo: cheDoDoanhThu, soNganhDatDuKien: soDatDuKien)
        cumChiSo.layoutIfNeeded()
        khungBaoCao.addSubview(cumChiSo)

        if let khoiNVView = hero.khoiNVView {
            khoiNVView.frame = CGRect(
                x: le + hero.rongKPI + hero.khoangCachHero,
                y: yHienTai,
                width: hero.rongKhoiNV,
                height: hero.chieuCaoHero
            )
            khungBaoCao.addSubview(khoiNVView)
        }
        yHienTai += chieuCaoDoanhThu

        let khungBang = UIView(frame: CGRect(
            x: le,
            y: yHienTai,
            width: rongBang,
            height: chieuCaoHeaderCot + tongCaoCacDong
        ))
        khungBang.layer.cornerRadius = 10
        khungBang.layer.borderWidth = 1
        khungBang.layer.borderColor = UIColor(red: 0.85, green: 0.88, blue: 0.93, alpha: 1.0).cgColor
        khungBang.clipsToBounds = true
        khungBaoCao.addSubview(khungBang)

        let header = taoDongTieuDeBangTienDo(rong: rongBang, cheDo: cheDoDoanhThu, choXuatAnh: true)
        header.frame = CGRect(x: 0, y: 0, width: rongBang, height: chieuCaoHeaderCot)
        khungBang.addSubview(header)

        if ds.isEmpty {
            let lbTrong = UILabel(frame: CGRect(x: 0, y: chieuCaoHeaderCot, width: rongBang, height: 52))
            lbTrong.text = "Chưa có môn thi đua nào trong danh sách."
            lbTrong.font = .systemFont(ofSize: 12.5, weight: .medium)
            lbTrong.textColor = .gray
            lbTrong.textAlignment = .center
            khungBang.addSubview(lbTrong)
        } else if cacNhom.isEmpty {
            var yDong = chieuCaoHeaderCot
            for (i, dong) in ds.enumerated() {
                let caoDong = tinhChieuCaoDongBangTienDo(dong: dong, rong: rongBang)
                let vDong = taoViewDongBangTienDo(stt: i + 1, dong: dong, rong: rongBang, chieuCao: caoDong, maMauNhom: nil, choXuatAnh: true)
                vDong.frame = CGRect(x: 0, y: yDong, width: rongBang, height: caoDong)
                khungBang.addSubview(vDong)
                yDong += caoDong
            }
        } else {
            var yDong = chieuCaoHeaderCot
            for nhom in cacNhom {
                let vHeaderNhom = taoHeaderNhomView(
                    nhom: nhom,
                    rong: rongBang,
                    chieuCao: chieuCaoHeaderNhom,
                    xemDuKien: dungDK,
                    boGoc: 0,
                    choXuatAnh: true
                )
                vHeaderNhom.frame = CGRect(x: 0, y: yDong, width: rongBang, height: chieuCaoHeaderNhom)
                khungBang.addSubview(vHeaderNhom)
                yDong += chieuCaoHeaderNhom

                for (i, dong) in nhom.danhSach.enumerated() {
                    let caoDong = tinhChieuCaoDongBangTienDo(dong: dong, rong: rongBang)
                    let vDong = taoViewDongBangTienDo(
                        stt: nhom.sttBatDau + i,
                        dong: dong,
                        rong: rongBang,
                        chieuCao: caoDong,
                        maMauNhom: nhom.maMau,
                        choXuatAnh: true
                    )
                    vDong.frame = CGRect(x: 0, y: yDong, width: rongBang, height: caoDong)
                    khungBang.addSubview(vDong)
                    yDong += caoDong
                }
            }
        }

        if caoFooter > 0 {
            let lbFooter = UILabel(frame: CGRect(x: le, y: khungBang.frame.maxY + 8, width: rongNoiDung, height: 20))
            lbFooter.text = tenDonViChan.uppercased()
            lbFooter.font = .systemFont(ofSize: 13, weight: .heavy)
            lbFooter.textColor = UIColor(red: 0.06, green: 0.19, blue: 0.45, alpha: 1.0)
            lbFooter.textAlignment = .center
            khungBaoCao.addSubview(lbFooter)
        }

        return khungBaoCao.ketXuatAnhChuanSang(scale: 2.5)
    }

    // MARK: - Xuất Ảnh Báo Cáo Thi Đua (Các dòng text có cùng cỡ chữ, tự xuống dòng đầy đủ, không có dấu "...")

    func taoAnhBaoCao(
        ngay: Date,
        doanhThu: ThongTinDoanhThu,
        danhSach: [DongThiDua]? = nil,
        cheDoDoanhThu: LoaiCheDoDoanhThu = .luyKe,
        xemDuKien: Bool? = nil,
        thongTinDonVi: String,
        capNhatLuc: String
    ) -> UIImage? {
        let xemDK = (cheDoDoanhThu == .luyKe) ? (xemDuKien ?? dangXemDuKien) : false
        let dsXuat = danhSach.map { locVaSapXep($0, xemDuKien: xemDK, cheDoLoc: cheDoDoanhThu) }
            ?? locVaSapXep(danhSachGoc, xemDuKien: xemDK, cheDoLoc: cheDoDoanhThu)
        let kieu: KieuHienThiBaoCao = KhoDuLieu.dungChung.caiDat.kieuHienThi
        switch kieu {
        case .bangChiTiet:
            return taoAnhMauBang8Cot(
                ngay: ngay,
                doanhThu: doanhThu,
                danhSach: dsXuat,
                cheDoDoanhThu: cheDoDoanhThu,
                xemDuKien: xemDK,
                thongTinDonVi: thongTinDonVi,
                capNhatLuc: capNhatLuc
            )
        case .theGon:
            return taoAnhMauTheGon(
                ngay: ngay,
                doanhThu: doanhThu,
                danhSach: dsXuat,
                cheDoDoanhThu: cheDoDoanhThu,
                xemDuKien: xemDK,
                thongTinDonVi: thongTinDonVi,
                capNhatLuc: capNhatLuc
            )
        case .bangTienDoNhom:
            return taoAnhMauBangTienDoNhom(
                ngay: ngay,
                doanhThu: doanhThu,
                danhSach: dsXuat,
                cheDoDoanhThu: cheDoDoanhThu,
                xemDuKien: xemDK,
                thongTinDonVi: thongTinDonVi,
                capNhatLuc: capNhatLuc
            )
        }
    }

    private func taoAnhMauBang8Cot(
        ngay: Date,
        doanhThu: ThongTinDoanhThu,
        danhSach: [DongThiDua],
        cheDoDoanhThu: LoaiCheDoDoanhThu,
        xemDuKien: Bool = false,
        thongTinDonVi: String,
        capNhatLuc: String
    ) -> UIImage? {
        let ds = danhSach
        let soDat = ds.filter { xemDuKien ? $0.daHoanThanhDuBao : $0.daDat }.count
        let soKhongDat = ds.count - soDat

        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let nhanCheDo = (cheDoDoanhThu == .luyKe)
            ? (xemDuKien ? "LŨY KẾ (% DỰ KIẾN CUỐI THÁNG)" : "LŨY KẾ (THỰC HIỆN & TARGET)")
            : "REALTIME"

        let le: CGFloat = 16
        let hero = tinhBoCucHeroXuatAnh(rongGoc: tongChieuRongBang, ngay: ngay, cheDo: cheDoDoanhThu)
        let rongNoiDung = hero.rongNoiDung
        let chieuRongAnh = rongNoiDung + le * 2
        let chieuCaoHeaderCot: CGFloat = 42
        let chieuCaoHeaderNhom: CGFloat = 36
        let cacNhom = gomNhom(ds)
        let cacChieuCaoDong: [CGFloat] = ds.isEmpty
            ? [52]
            : ds.map { tinhChieuCaoDong8Cot(dong: $0, hienNhanNV: false) }
        let tongCaoCacDong: CGFloat
        if ds.isEmpty {
            tongCaoCacDong = 52
        } else if cacNhom.isEmpty {
            tongCaoCacDong = cacChieuCaoDong.reduce(0, +)
        } else {
            tongCaoCacDong = cacNhom.reduce(CGFloat(0)) { tong, nhom in
                let caoMon = nhom.danhSach.reduce(CGFloat(0)) { $0 + tinhChieuCaoDong8Cot(dong: $1, hienNhanNV: false) }
                return tong + chieuCaoHeaderNhom + caoMon
            }
        }

        let chuPhu = "Ngày \(ngayStr)\(capNhatLuc.isEmpty ? "" : "  •  Cập nhật: \(capNhatLuc)")"
        let fontPhu = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        let caoPhu = max(20, ceil((chuPhu as NSString).boundingRect(
            with: CGSize(width: rongNoiDung, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontPhu],
            context: nil
        ).height))

        let chuTieuDe = "BẢNG TỔNG HỢP THI ĐUA — \(nhanCheDo)"
        let fontTieuDe = UIFont.systemFont(ofSize: 18.0, weight: .heavy)
        let caoTieuDeChinh = max(26, ceil((chuTieuDe as NSString).boundingRect(
            with: CGSize(width: rongNoiDung, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTieuDe],
            context: nil
        ).height))

        let nhanDat = xemDuKien ? "Đạt dự kiến" : "Đạt"
        let nhanChuaDat = xemDuKien ? "Chưa đạt dự kiến" : "Không đạt"
        let chuThongKe = "Tổng: \(ds.count) ngành hàng   •   \(nhanDat): \(soDat)   •   \(nhanChuaDat): \(soKhongDat)"
        let fontThongKe = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        let caoThongKe = max(22, ceil((chuThongKe as NSString).boundingRect(
            with: CGSize(width: rongNoiDung, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontThongKe],
            context: nil
        ).height))

        let banner = BangMauBCTD.taoHeaderBannerBaoCao(
            rong: chieuRongAnh,
            kicker: chuPhu,
            tieuDe: chuTieuDe,
            thongKePhu: chuThongKe
        )
        let chieuCaoDoanhThu: CGFloat = hero.chieuCaoHero + 12
        let chieuCaoDongThongKe = caoThongKe + 8
        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let caoFooter: CGFloat = tenDonViChan.isEmpty ? 0 : 30
        let chieuCaoAnh = banner.chieuCao + 14 + chieuCaoDoanhThu + chieuCaoDongThongKe + chieuCaoHeaderCot + tongCaoCacDong + caoFooter + le

        let khungBaoCao = UIView(frame: CGRect(x: 0, y: 0, width: chieuRongAnh, height: chieuCaoAnh))
        khungBaoCao.backgroundColor = BangMauBCTD.nenTrang
        khungBaoCao.overrideUserInterfaceStyle = .light
        khungBaoCao.addSubview(banner.view)

        var yHienTai = banner.chieuCao + 14

        let cumChiSo = CumChiSoChinhView(coLon: true, anHangNutCheDo: true)
        cumChiSo.overrideUserInterfaceStyle = .light
        cumChiSo.frame = CGRect(x: le, y: yHienTai, width: hero.rongKPI, height: hero.chieuCaoHero)
        let soDatThucTe = ds.filter { $0.daDat }.count
        let soDatDuKien: Int? = (cheDoDoanhThu == .luyKe) ? ds.filter { $0.daHoanThanhDuBao }.count : nil
        cumChiSo.capNhat(doanhThu: doanhThu, soNganhDat: soDatThucTe, tongSoNganh: ds.count, ngay: ngay, cheDo: cheDoDoanhThu, soNganhDatDuKien: soDatDuKien)
        cumChiSo.layoutIfNeeded()
        khungBaoCao.addSubview(cumChiSo)

        if let khoiNVView = hero.khoiNVView {
            khoiNVView.frame = CGRect(
                x: le + hero.rongKPI + hero.khoangCachHero,
                y: yHienTai,
                width: hero.rongKhoiNV,
                height: hero.chieuCaoHero
            )
            khungBaoCao.addSubview(khoiNVView)
        }
        yHienTai += chieuCaoDoanhThu

        let dongThongKe = UILabel(frame: CGRect(x: le, y: yHienTai, width: rongNoiDung, height: caoThongKe))
        dongThongKe.text = chuThongKe
        dongThongKe.font = fontThongKe
        dongThongKe.textColor = .darkGray
        dongThongKe.numberOfLines = 0
        dongThongKe.lineBreakMode = .byWordWrapping
        dongThongKe.adjustsFontSizeToFitWidth = false
        khungBaoCao.addSubview(dongThongKe)

        yHienTai += chieuCaoDongThongKe

        let xBang8Cot = le + max(0, (rongNoiDung - tongChieuRongBang) / 2.0)
        let khungBang = UIView(frame: CGRect(
            x: xBang8Cot,
            y: yHienTai,
            width: tongChieuRongBang,
            height: chieuCaoHeaderCot + tongCaoCacDong
        ))
        khungBang.layer.borderWidth = 1
        khungBang.layer.borderColor = UIColor.systemGray4.cgColor
        khungBang.layer.cornerRadius = 8
        khungBang.clipsToBounds = true
        khungBaoCao.addSubview(khungBang)

        let header = taoDongTieuDeCot(cheDo: cheDoDoanhThu, xemDuKien: xemDuKien)
        header.frame = CGRect(x: 0, y: 0, width: tongChieuRongBang, height: chieuCaoHeaderCot)
        khungBang.addSubview(header)

        if ds.isEmpty {
            let lbTrong = UILabel(frame: CGRect(x: 0, y: chieuCaoHeaderCot, width: tongChieuRongBang, height: 52))
            lbTrong.text = "Chưa có ngành hàng thi đua nào trong danh sách."
            lbTrong.font = .systemFont(ofSize: 12.5, weight: .medium)
            lbTrong.textColor = .gray
            lbTrong.textAlignment = .center
            lbTrong.numberOfLines = 0
            lbTrong.lineBreakMode = .byWordWrapping
            khungBang.addSubview(lbTrong)
        } else if cacNhom.isEmpty {
            var yDong = chieuCaoHeaderCot
            for (i, dong) in ds.enumerated() {
                let caoDong = cacChieuCaoDong[i]
                let vDong = taoViewDongDuLieu8Cot(stt: i + 1, dong: dong, chieuCao: caoDong, hienNhanNV: false, xemDuKien: xemDuKien, maMauNhom: nil, choXuatAnh: true)
                vDong.frame = CGRect(x: 0, y: yDong, width: tongChieuRongBang, height: caoDong)
                let vach = UIView(frame: CGRect(x: 0, y: caoDong - 0.5, width: tongChieuRongBang, height: 0.5))
                vach.backgroundColor = .systemGray4
                vDong.addSubview(vach)
                khungBang.addSubview(vDong)
                yDong += caoDong
            }
        } else {
            var yDong = chieuCaoHeaderCot
            for nhom in cacNhom {
                let vHeaderNhom = taoHeaderNhomView(
                    nhom: nhom,
                    rong: tongChieuRongBang,
                    chieuCao: chieuCaoHeaderNhom,
                    xemDuKien: xemDuKien,
                    boGoc: 0,
                    choXuatAnh: true
                )
                vHeaderNhom.frame = CGRect(x: 0, y: yDong, width: tongChieuRongBang, height: chieuCaoHeaderNhom)
                khungBang.addSubview(vHeaderNhom)
                yDong += chieuCaoHeaderNhom

                for (i, dong) in nhom.danhSach.enumerated() {
                    let caoDong = tinhChieuCaoDong8Cot(dong: dong, hienNhanNV: false)
                    let vDong = taoViewDongDuLieu8Cot(
                        stt: nhom.sttBatDau + i,
                        dong: dong,
                        chieuCao: caoDong,
                        hienNhanNV: false,
                        xemDuKien: xemDuKien,
                        maMauNhom: nhom.maMau,
                        choXuatAnh: true
                    )
                    vDong.frame = CGRect(x: 0, y: yDong, width: tongChieuRongBang, height: caoDong)
                    let vach = UIView(frame: CGRect(x: 0, y: caoDong - 0.5, width: tongChieuRongBang, height: 0.5))
                    vach.backgroundColor = nhom.maMau.mauVien(choXuatAnh: true)
                    vDong.addSubview(vach)
                    khungBang.addSubview(vDong)
                    yDong += caoDong
                }
            }
        }

        if caoFooter > 0 {
            let lbFooter = UILabel(frame: CGRect(x: le, y: khungBang.frame.maxY + 8, width: rongNoiDung, height: 20))
            lbFooter.text = tenDonViChan.uppercased()
            lbFooter.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbFooter.textColor = UIColor(red: 0.06, green: 0.19, blue: 0.45, alpha: 1.0)
            lbFooter.textAlignment = .center
            khungBaoCao.addSubview(lbFooter)
        }

        return khungBaoCao.ketXuatAnhChuanSang(scale: 2.0)
    }

    private func taoAnhMauTheGon(
        ngay: Date,
        doanhThu: ThongTinDoanhThu,
        danhSach: [DongThiDua],
        cheDoDoanhThu: LoaiCheDoDoanhThu,
        xemDuKien: Bool = false,
        thongTinDonVi: String,
        capNhatLuc: String
    ) -> UIImage? {
        let ds = danhSach
        let soDat = ds.filter { xemDuKien ? $0.daHoanThanhDuBao : $0.daDat }.count
        let soKhongDat = ds.count - soDat

        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let nhanCheDo = (cheDoDoanhThu == .luyKe)
            ? (xemDuKien ? "LŨY KẾ (% DỰ KIẾN CUỐI THÁNG)" : "LŨY KẾ (THỰC HIỆN & TARGET)")
            : "REALTIME"

        let soCot = max(1, min(4, KhoDuLieu.dungChung.caiDat.soCotXuatAnh))
        let le: CGFloat = 16
        let khoangCachO: CGFloat = 12
        let rongOGoc: CGFloat = 330
        let rongNoiDungGoc = max(780 - le * 2, CGFloat(soCot) * rongOGoc + CGFloat(soCot - 1) * khoangCachO)
        let hero = tinhBoCucHeroXuatAnh(rongGoc: rongNoiDungGoc, ngay: ngay, cheDo: cheDoDoanhThu)
        let rongNoiDung = hero.rongNoiDung
        let rongAnh = rongNoiDung + le * 2
        let rongO = floor((rongNoiDung - CGFloat(soCot - 1) * khoangCachO) / CGFloat(soCot))

        let cacNhom = gomNhom(ds)
        let chieuCaoHeaderNhom: CGFloat = 36
        let khoangSauHeaderNhom: CGFloat = 8
        let khoangGiuaCacNhom: CGFloat = 14

        func tinhChieuCaoHang(cho list: [DongThiDua]) -> [CGFloat] {
            let sh = Int(ceil(Double(list.count) / Double(soCot)))
            var kq: [CGFloat] = []
            for h in 0..<sh {
                var maxH: CGFloat = 88
                for c in 0..<soCot {
                    let idx = h * soCot + c
                    if idx < list.count {
                        let hThe = OTheThiDuaCell.tinhChieuCaoThe(cho: list[idx], rongThe: rongO, xemDuKien: xemDuKien)
                        maxH = max(maxH, hThe)
                    }
                }
                kq.append(maxH)
            }
            return kq
        }

        let soHang = Int(ceil(Double(ds.count) / Double(soCot)))
        let chieuCaoTungHang: [CGFloat] = cacNhom.isEmpty ? tinhChieuCaoHang(cho: ds) : []
        let chieuCaoHangTheoNhom: [[CGFloat]] = cacNhom.map { tinhChieuCaoHang(cho: $0.danhSach) }

        let chuPhu = "Ngày \(ngayStr)\(capNhatLuc.isEmpty ? "" : "  •  Cập nhật: \(capNhatLuc)")"
        let fontPhu = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        let caoPhu = max(20, ceil((chuPhu as NSString).boundingRect(
            with: CGSize(width: rongNoiDung, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontPhu],
            context: nil
        ).height))

        let chuDau = "BẢNG TỔNG HỢP THI ĐUA — \(nhanCheDo)"
        let fontDau = UIFont.systemFont(ofSize: 18.0, weight: .heavy)
        let caoDau = max(26, ceil((chuDau as NSString).boundingRect(
            with: CGSize(width: rongNoiDung, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontDau],
            context: nil
        ).height))

        let nhanDat = xemDuKien ? "Đạt dự kiến" : "Đạt"
        let nhanChuaDat = xemDuKien ? "Chưa đạt dự kiến" : "Không đạt"
        let chuThongKe = "Tổng: \(ds.count) ngành hàng   •   \(nhanDat): \(soDat)   •   \(nhanChuaDat): \(soKhongDat)"
        let fontThongKe = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        let caoThongKe = max(22, ceil((chuThongKe as NSString).boundingRect(
            with: CGSize(width: rongNoiDung, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontThongKe],
            context: nil
        ).height))

        let banner = BangMauBCTD.taoHeaderBannerBaoCao(
            rong: rongAnh,
            kicker: chuPhu,
            tieuDe: chuDau,
            thongKePhu: chuThongKe
        )
        let caoPhanDoanhThu: CGFloat = hero.chieuCaoHero + 12
        let caoDongThongKe = caoThongKe + 8
        let caoLuoi: CGFloat
        if ds.isEmpty {
            caoLuoi = 48
        } else if cacNhom.isEmpty {
            caoLuoi = chieuCaoTungHang.reduce(0, +) + CGFloat(max(0, soHang - 1)) * khoangCachO
        } else {
            var tong: CGFloat = 0
            for (idxN, hangN) in chieuCaoHangTheoNhom.enumerated() {
                let caoCacHang = hangN.reduce(0, +) + CGFloat(max(0, hangN.count - 1)) * khoangCachO
                tong += chieuCaoHeaderNhom + khoangSauHeaderNhom + caoCacHang
                if idxN < chieuCaoHangTheoNhom.count - 1 {
                    tong += khoangGiuaCacNhom
                }
            }
            caoLuoi = tong
        }
        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let caoFooter: CGFloat = tenDonViChan.isEmpty ? 0 : 30
        let caoAnh = banner.chieuCao + 14 + caoPhanDoanhThu + caoDongThongKe + caoLuoi + caoFooter + le

        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongAnh, height: caoAnh))
        khung.backgroundColor = BangMauBCTD.nenTrang
        khung.overrideUserInterfaceStyle = .light
        khung.addSubview(banner.view)

        var yHienTai: CGFloat = banner.chieuCao + 14

        let cumChiSo = CumChiSoChinhView(coLon: true, anHangNutCheDo: true)
        cumChiSo.overrideUserInterfaceStyle = .light
        cumChiSo.frame = CGRect(x: le, y: yHienTai, width: hero.rongKPI, height: hero.chieuCaoHero)
        let soDatThucTe = ds.filter { $0.daDat }.count
        let soDatDuKien: Int? = (cheDoDoanhThu == .luyKe) ? ds.filter { $0.daHoanThanhDuBao }.count : nil
        cumChiSo.capNhat(doanhThu: doanhThu, soNganhDat: soDatThucTe, tongSoNganh: ds.count, ngay: ngay, cheDo: cheDoDoanhThu, soNganhDatDuKien: soDatDuKien)
        cumChiSo.layoutIfNeeded()
        khung.addSubview(cumChiSo)

        if let khoiNVView = hero.khoiNVView {
            khoiNVView.frame = CGRect(
                x: le + hero.rongKPI + hero.khoangCachHero,
                y: yHienTai,
                width: hero.rongKhoiNV,
                height: hero.chieuCaoHero
            )
            khung.addSubview(khoiNVView)
        }
        yHienTai += caoPhanDoanhThu

        let dongThongKe = UILabel(frame: CGRect(x: le, y: yHienTai, width: rongNoiDung, height: caoThongKe))
        dongThongKe.text = chuThongKe
        dongThongKe.font = fontThongKe
        dongThongKe.textColor = .darkGray
        dongThongKe.numberOfLines = 0
        dongThongKe.lineBreakMode = .byWordWrapping
        dongThongKe.adjustsFontSizeToFitWidth = false
        khung.addSubview(dongThongKe)

        yHienTai += caoDongThongKe

        var yHang = yHienTai
        if cacNhom.isEmpty {
            for h in 0..<soHang {
                let caoO = chieuCaoTungHang[h]
                for c in 0..<soCot {
                    let idx = h * soCot + c
                    guard idx < ds.count else { break }
                    let x = le + CGFloat(c) * (rongO + khoangCachO)
                    let oThe = OTheThiDuaCell(frame: CGRect(x: x, y: yHang, width: rongO, height: caoO))
                    oThe.overrideUserInterfaceStyle = .light
                    oThe.gan(ds[idx], xemDuKien: xemDuKien, maMauNhom: nil, choXuatAnh: true)
                    khung.addSubview(oThe)
                    oThe.layoutIfNeeded()
                }
                yHang += caoO + khoangCachO
            }
        } else {
            for (idxN, nhom) in cacNhom.enumerated() {
                let vHeader = taoHeaderNhomView(
                    nhom: nhom,
                    rong: rongNoiDung,
                    chieuCao: chieuCaoHeaderNhom,
                    xemDuKien: xemDuKien,
                    boGoc: 8,
                    choXuatAnh: true
                )
                vHeader.frame = CGRect(x: le, y: yHang, width: rongNoiDung, height: chieuCaoHeaderNhom)
                khung.addSubview(vHeader)
                yHang += chieuCaoHeaderNhom + khoangSauHeaderNhom

                let hangN = chieuCaoHangTheoNhom[idxN]
                let listN = nhom.danhSach
                for h in 0..<hangN.count {
                    let caoO = hangN[h]
                    for c in 0..<soCot {
                        let idx = h * soCot + c
                        guard idx < listN.count else { break }
                        let x = le + CGFloat(c) * (rongO + khoangCachO)
                        let oThe = OTheThiDuaCell(frame: CGRect(x: x, y: yHang, width: rongO, height: caoO))
                        oThe.overrideUserInterfaceStyle = .light
                        oThe.gan(listN[idx], xemDuKien: xemDuKien, maMauNhom: nhom.maMau, choXuatAnh: true)
                        khung.addSubview(oThe)
                        oThe.layoutIfNeeded()
                    }
                    yHang += caoO + (h < hangN.count - 1 ? khoangCachO : 0)
                }
                if idxN < cacNhom.count - 1 {
                    yHang += khoangGiuaCacNhom
                }
            }
        }

        if caoFooter > 0 {
            let lbFooter = UILabel(frame: CGRect(x: le, y: yHienTai + caoLuoi + 8, width: rongNoiDung, height: 20))
            lbFooter.text = tenDonViChan.uppercased()
            lbFooter.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbFooter.textColor = UIColor(red: 0.06, green: 0.19, blue: 0.45, alpha: 1.0)
            lbFooter.textAlignment = .center
            khung.addSubview(lbFooter)
        }

        return khung.ketXuatAnhChuanSang(scale: 3.0)
    }

    // MARK: - Xuất File Excel (.csv chuẩn UTF-8 BOM)

    func taoChuoiExcelCSV(doanhThu: ThongTinDoanhThu, danhSach: [DongThiDua]? = nil, cheDo: LoaiCheDoDoanhThu? = nil, ngay: Date = Date()) -> String {
        var cacDong: [String] = []
        let cheDoCSV = cheDo ?? cheDoDoanhThu
        let xemDK = (cheDoCSV == .luyKe && dangXemDuKien)
        let dsLoc = danhSach.map { locVaSapXep($0, xemDuKien: xemDK, cheDoLoc: cheDoCSV) } ?? danhSachHienThi
        let cacNhomCSV = gomNhom(dsLoc)
        let ds = cacNhomCSV.isEmpty ? dsLoc : cacNhomCSV.flatMap(\.danhSach)
        let soDat = ds.filter { xemDK ? $0.daHoanThanhDuBao : $0.daDat }.count

        if doanhThu.coDuLieu {
            cacDong.append("CHỈ SỐ CHÍNH,GIÁ TRỊ CHÍNH,CHI TIẾT / MỤC TIÊU")
            cacDong.append("Doanh thu quy đổi,\(doanhThu.doanhThuQuyDoi),Target: \(doanhThu.targetQuyDoi)")
            cacDong.append("% Trả góp,\(String(format: "%.2f%%", doanhThu.phanTramTraGop)),DT trả góp: \(doanhThu.doanhThuTraGop)")
            cacDong.append("Lượt khách,\(Int(doanhThu.luotKhach)),Bill: \(Int(doanhThu.soBill)) | PVTC: \(String(format: "%.1f%%", doanhThu.phanTramPVTC))")
            let dk = doanhThu.duKienQuyDoi > 0 ? doanhThu.duKienQuyDoi : doanhThu.duKienThuc
            let kqDK = doanhThu.phanTramHTQDDuKienHienThi >= 99.995 ? "ĐẠT MỤC TIÊU" : "CHƯA ĐẠT"
            cacDong.append("\"% HT QĐ dự kiến\",\(String(format: "%.2f%%", doanhThu.phanTramHTQDDuKienHienThi)),\"DTQĐ DK: \(dk) (\(kqDK))\"")
            cacDong.append("% Quy đổi,\(String(format: "%.2f%%", doanhThu.phanTramQuyDoi)),Mục tiêu: 50%")
            cacDong.append("Thi đua hoàn thành,\(soDat)/\(ds.count),Tỷ lệ: \(ds.count > 0 ? Int(round(Double(soDat) / Double(ds.count) * 100)) : 0)%")
            cacDong.append("Tăng/giảm cùng kỳ,\(String(format: "%.1f%%", doanhThu.tangGiamCungKy)),TB3T: \(doanhThu.tb3Thang)")
            cacDong.append("")
        }

        if cheDoCSV == .luyKe {
            cacDong.append("STT,Ngành hàng (Chương trình),ĐVT,Thực hiện,Target,Thiếu / Vượt,% HT Tháng,DT/SL Dự kiến,Thiếu / Vượt DK,% Dự kiến,Trạng thái Thực hiện,Trạng thái Dự kiến")
            for (i, d) in ds.enumerated() {
                let tenSach = "\"\(d.tenNganhHang.replacingOccurrences(of: "\"", with: "\"\""))\""
                let ttTH = d.daDat ? "Đạt" : "Chưa đạt"
                let ttDK = d.daHoanThanhDuBao ? "Đạt DK" : "Chưa đạt DK"
                let dong = "\(i + 1),\(tenSach),\(d.loaiChiTieu.maBang),\(d.thucHien),\(d.target),\(d.chenhLech),\(String(format: "%.2f", d.phanTramHT))%,\(d.duKien),\(d.chenhLechDuKien),\(String(format: "%.2f", d.phanTramDuBao))%,\(ttTH),\(ttDK)"
                cacDong.append(dong)
            }
        } else {
            cacDong.append("STT,Ngành hàng (Chương trình),ĐVT,Thực hiện,Target,Thiếu / Vượt,% HT Ngày,% Dự kiến,Trạng thái")
            for (i, d) in ds.enumerated() {
                let tenSach = "\"\(d.tenNganhHang.replacingOccurrences(of: "\"", with: "\"\""))\""
                let trangThai = d.daDat ? "Đạt" : "Chưa đạt"
                let dong = "\(i + 1),\(tenSach),\(d.loaiChiTieu.maBang),\(d.thucHien),\(d.target),\(d.chenhLech),\(String(format: "%.2f", d.phanTramHT))%,\(String(format: "%.2f", d.phanTramDuBao))%,\(trangThai)"
                cacDong.append(dong)
            }
        }
        return "\u{FEFF}" + cacDong.joined(separator: "\n")
    }
}

// MARK: - 4. Màn hình / Khung Tổng Hợp Biểu Đồ Realtime Theo Tháng (Nút Biểu đồ)
