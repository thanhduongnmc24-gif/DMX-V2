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
    private let rongBangTienDoXuatAnh: CGFloat = 1064
    private var rangBuocRongBang: NSLayoutConstraint?
    private var kieuHienThiDangDung: KieuHienThiBaoCao {
        .bangTienDoNhom
    }

    private var rongBangTienDoManHinh: CGFloat {
        let w = cuonNgang.bounds.width > 10 ? cuonNgang.bounds.width : bounds.width
        return max(348, floor(w))
    }

    private func chieuRongCotTienDo(choRong rong: CGFloat, choXuatAnh: Bool = false, cheDo: LoaiCheDoDoanhThu? = nil) -> [CGFloat] {
        let cd = cheDo ?? cheDoDoanhThu
        if choXuatAnh && rong >= 820 {
            if rong < 1020 {
                if cd == .realtime {
                    // Lưới 2x2 Realtime (tổng khít đúng rong = 964, nới rộng cột cuối Thừa thiếu lũy kế)
                    let w0: CGFloat = 40
                    let w2: CGFloat = 148
                    let w3: CGFloat = 110
                    let w4: CGFloat = 108
                    let w5: CGFloat = 126
                    let w6: CGFloat = 196
                    let w1 = max(140, rong - w0 - w2 - w3 - w4 - w5 - w6)
                    return [w0, w1, w2, w3, w4, w5, w6]
                } else {
                    // Lưới 2x2 Lũy kế (tổng khít đúng rong = 964)
                    let w0: CGFloat = 42
                    let w2: CGFloat = 184
                    let w3: CGFloat = 136
                    let w4: CGFloat = 128
                    let w5: CGFloat = 154
                    let w1 = max(180, rong - w0 - w2 - w3 - w4 - w5)
                    return [w0, w1, w2, w3, w4, w5]
                }
            }
            if cd == .realtime {
                // Realtime dọc: 7 cột (tổng = 1064)
                let w0: CGFloat = 46
                let w2: CGFloat = 168
                let w3: CGFloat = 126
                let w4: CGFloat = 122
                let w5: CGFloat = 138
                let w6: CGFloat = 178
                let w1 = max(240, rong - w0 - w2 - w3 - w4 - w5 - w6)
                return [w0, w1, w2, w3, w4, w5, w6]
            } else {
                // Lũy kế dọc: 6 cột (tổng = 1064)
                let w0: CGFloat = 48
                let w2: CGFloat = 206
                let w3: CGFloat = 152
                let w4: CGFloat = 138
                let w5: CGFloat = 154
                let w1 = max(280, rong - w0 - w2 - w3 - w4 - w5)
                return [w0, w1, w2, w3, w4, w5]
            }
        } else if rong >= 600 {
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
        let mauChuHdr = nhom.maMau.mauChuHeader(choXuatAnh: choXuatAnh)
        let lbTrai = UILabel(frame: CGRect(x: padNgang, y: 0, width: max(60, rong - rongPhai - padNgang * 2 - 4), height: chieuCao))
        lbTrai.text = textTrai
        lbTrai.font = .systemFont(ofSize: laHep ? 11 : (choXuatAnh ? 17.5 : 12.5), weight: .heavy)
        lbTrai.textColor = mauChuHdr
        lbTrai.lineBreakMode = .byTruncatingTail

        let lbPhai = UILabel(frame: CGRect(x: rong - rongPhai - padNgang, y: 0, width: rongPhai, height: chieuCao))
        lbPhai.text = textPhai
        lbPhai.font = .monospacedDigitSystemFont(ofSize: laHep ? 10.5 : (choXuatAnh ? 17 : 12), weight: .heavy)
        lbPhai.textColor = mauChuHdr.withAlphaComponent(0.96)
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

    private func taoDongTieuDeCot(cheDo: LoaiCheDoDoanhThu? = nil, xemDuKien: Bool = false, choXuatAnh: Bool = false) -> UIView {
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: tongChieuRongBang, height: 42))
        khung.backgroundColor = choXuatAnh
            ? UIColor(red: 0.886, green: 0.910, blue: 0.941, alpha: 1.0) // #E2E8F0 (không trùng màu nhóm hàng)
            : BangMauBCTD.nenHeaderBang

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
            let laCotNoiBat = (xemDuKien && i == 7) || (!xemDuKien && i == 6)
            if choXuatAnh {
                nhan.textColor = laCotNoiBat
                    ? UIColor(red: 0.043, green: 0.302, blue: 0.733, alpha: 1.0) // #0B4DBB
                    : UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0) // #0F172A
            } else {
                nhan.textColor = laCotNoiBat ? BangMauBCTD.vangChuDao : .white
            }
            nhan.numberOfLines = 0
            nhan.lineBreakMode = .byWordWrapping
            nhan.adjustsFontSizeToFitWidth = false
            nhan.textAlignment = (i == 1) ? .left : .center
            khung.addSubview(nhan)

            xHienTai += rong
            if i < tieuDe.count - 1 {
                let vach = UIView(frame: CGRect(x: xHienTai, y: 0, width: 0.5, height: 42))
                vach.backgroundColor = choXuatAnh
                    ? UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 0.55)
                    : UIColor.white.withAlphaComponent(0.14)
                khung.addSubview(vach)
            }
        }

        let vachDuoi = UIView(frame: CGRect(x: 0, y: 39.5, width: tongChieuRongBang, height: 2.5))
        vachDuoi.backgroundColor = choXuatAnh
            ? UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1.0) // #94A3B8
            : BangMauBCTD.vangChuDao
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

    private func tinhChieuCaoDongBangTienDo(dong: DongThiDua, rong: CGFloat, choXuatAnh: Bool = false, cheDo: LoaiCheDoDoanhThu? = nil) -> CGFloat {
        let cot = chieuRongCotTienDo(choRong: rong, choXuatAnh: choXuatAnh, cheDo: cheDo)
        let laHep = (rong < 600)
        let rongTen = cot[1] - (laHep ? 8 : 18)
        let coSao = KhoDuLieu.dungChung.caiDat.coDanhDauSao(khoa: khoaTheoDoi(dong))
        let chuoiTen = coSao ? "★ \(dong.tenNganhHang)" : dong.tenNganhHang
        let fontTen = UIFont.systemFont(ofSize: laHep ? 11.5 : (choXuatAnh ? 18.5 : 12.5), weight: .heavy)
        let rect = (chuoiTen as NSString).boundingRect(
            with: CGSize(width: rongTen, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: fontTen],
            context: nil
        )
        return max(laHep ? 42 : (choXuatAnh ? 56 : 44), ceil(rect.height) + (laHep ? 16 : 22))
    }

    private func taoDongTieuDeBangTienDo(rong: CGFloat, cheDo: LoaiCheDoDoanhThu? = nil, choXuatAnh: Bool = false) -> UIView {
        let cheDoHT = cheDo ?? cheDoDoanhThu
        let cot = chieuRongCotTienDo(choRong: rong, choXuatAnh: choXuatAnh, cheDo: cheDoHT)
        let laHep = (rong < 600)
        let laXuatBang = (choXuatAnh && cot.count >= 6)
        let cao: CGFloat = laHep ? 36 : (laXuatBang ? 54 : 40)
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: cao))
        khung.backgroundColor = choXuatAnh
            ? UIColor(red: 0.886, green: 0.910, blue: 0.941, alpha: 1.0) // #E2E8F0 (không trùng màu nhóm hàng)
            : UIColor(red: 1.0, green: 0.85, blue: 0.08, alpha: 1.0)

        let tieuDe: [String]
        let canLe: [NSTextAlignment]
        if laXuatBang && cot.count == 7 {
            tieuDe = ["STT", "Môn thi đua", "Thực hiện / Target", "Thừa thiếu", "Hoàn thành", "DK cuối ngày", "Thừa thiếu lũy kế"]
            canLe = [.center, .left, .center, .center, .center, .center, .center]
        } else if laXuatBang && cot.count == 6 {
            tieuDe = ["STT", "Môn thi đua", "Thực hiện / Target", "Thừa thiếu", "Hoàn thành", "DK cuối tháng"]
            canLe = [.center, .left, .center, .center, .center, .center]
        } else if laHep {
            tieuDe = ["STT", "Môn thi đua", "TH / Target", "HT", cheDoHT == .luyKe ? "DK tháng" : "Thừa/Thiếu LK"]
            canLe = [.center, .left, .right, .center, .right]
        } else {
            tieuDe = ["STT", "Môn thi đua", "Thực hiện / Target", "Hoàn thành", cheDoHT == .luyKe ? "DK cuối tháng" : "Thừa/Thiếu LK"]
            canLe = [.center, .left, .right, .center, .right]
        }
        var x: CGFloat = 0
        for i in 0..<tieuDe.count {
            let w = cot[i]
            let padTrai: CGFloat = (i == 1) ? (laHep ? 4 : 12) : (laHep ? 2 : 4)
            let padPhai: CGFloat = (i == tieuDe.count - 1) ? (laHep ? 6 : 8) : (laHep ? 2 : 4)
            let lb = UILabel(frame: CGRect(x: x + padTrai, y: 2, width: max(12, w - padTrai - padPhai), height: cao - 4))
            lb.text = tieuDe[i]
            lb.font = .systemFont(ofSize: laHep ? 10.5 : (laXuatBang ? 18 : 13), weight: .heavy)
            lb.textColor = choXuatAnh
                ? UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0) // #0F172A
                : UIColor(red: 0.07, green: 0.09, blue: 0.15, alpha: 1.0)
            lb.textAlignment = canLe[i]
            lb.numberOfLines = 1
            lb.adjustsFontSizeToFitWidth = true
            lb.minimumScaleFactor = 0.72
            khung.addSubview(lb)
            x += w
            if laXuatBang && i < tieuDe.count - 1 {
                let vach = UIView(frame: CGRect(x: x, y: 4, width: 1, height: cao - 8))
                vach.backgroundColor = UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 0.55)
                khung.addSubview(vach)
            }
        }
        if choXuatAnh {
            let vachDuoi = UIView(frame: CGRect(x: 0, y: cao - 1.5, width: rong, height: 1.5))
            vachDuoi.backgroundColor = UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1.0) // #94A3B8
            khung.addSubview(vachDuoi)
        }
        return khung
    }

    private func taoViewDongBangTienDo(
        stt: Int,
        dong: DongThiDua,
        rong: CGFloat,
        chieuCao: CGFloat,
        maMauNhom: MauNhomThiDua?,
        choXuatAnh: Bool,
        cheDo: LoaiCheDoDoanhThu? = nil
    ) -> UIView {
        let cheDoHT = cheDo ?? cheDoDoanhThu
        let cot = chieuRongCotTienDo(choRong: rong, choXuatAnh: choXuatAnh, cheDo: cheDoHT)
        let laXuatBang = (choXuatAnh && cot.count >= 6)
        let coCotThu7 = (cot.count == 7)
        let laHep = (rong < 600)
        let mauNhom = maMauNhom ?? .xam
        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: chieuCao))
        let daDatChoNen = dong.daHoanThanhDuBao || dong.daDat
        if choXuatAnh {
            khung.backgroundColor = daDatChoNen
                ? UIColor(red: 0.93, green: 0.985, blue: 0.95, alpha: 1.0)
                : (stt % 2 == 1 ? .white : UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0))
        } else {
            khung.backgroundColor = mauNhom.mauNenNhat(choXuatAnh: choXuatAnh)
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
        }

        let coSao = KhoDuLieu.dungChung.caiDat.coDanhDauSao(khoa: khoaTheoDoi(dong))
        let mauDoSao = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
        let mauChuChinh = (choXuatAnh || !BangMauBCTD.laToiNeon)
            ? UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
            : BangMauBCTD.chuChinh

        var x: CGFloat = 0

        // Cột 0: STT
        let w0 = cot[0]
        let lbSTT = UILabel(frame: CGRect(x: x + 2, y: 0, width: w0 - 4, height: chieuCao))
        lbSTT.text = "\(stt)"
        lbSTT.font = .monospacedDigitSystemFont(ofSize: laHep ? 10.5 : (laXuatBang ? 18 : 13), weight: .bold)
        lbSTT.textColor = choXuatAnh
            ? UIColor(red: 0.20, green: 0.25, blue: 0.33, alpha: 1.0)
            : mauNhom.mauChuTen(choXuatAnh: choXuatAnh).withAlphaComponent(0.78)
        lbSTT.textAlignment = .center
        khung.addSubview(lbSTT)
        x += w0

        // Cột 1: Môn thi đua (nổi bật đỏ + ★ nếu được đánh dấu sao)
        let w1 = cot[1]
        let lbTen = UILabel(frame: CGRect(x: x + (laHep ? 4 : 12), y: 3, width: w1 - (laHep ? 8 : 18), height: chieuCao - 6))
        lbTen.text = coSao ? "★ \(dong.tenNganhHang)" : dong.tenNganhHang
        lbTen.font = .systemFont(ofSize: laHep ? 11.5 : (laXuatBang ? 18.5 : 13.5), weight: .heavy)
        lbTen.textColor = coSao ? mauDoSao : (choXuatAnh ? mauChuChinh : mauNhom.mauChuTen(choXuatAnh: choXuatAnh))
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping
        khung.addSubview(lbTen)
        x += w1

        if laXuatBang {
            // Cột 2: Thực hiện / Target
            let w2 = cot[2]
            let lbSo = UILabel(frame: CGRect(x: x + 4, y: 0, width: w2 - 8, height: chieuCao))
            lbSo.text = "\(dong.thucHien.chuoiSoVN) / \(dong.target.chuoiSoVN)"
            lbSo.font = .monospacedDigitSystemFont(ofSize: 18.5, weight: .heavy)
            lbSo.textColor = dong.thucHien < 0 ? mauDoSao : mauChuChinh
            lbSo.textAlignment = .center
            lbSo.adjustsFontSizeToFitWidth = true
            lbSo.minimumScaleFactor = 0.72
            khung.addSubview(lbSo)
            x += w2

            // Cột 3: Thừa thiếu
            let w3 = cot[3]
            let diff = dong.thucHien - dong.target
            let diffOk = diff >= -0.005
            let lbTT = UILabel(frame: CGRect(x: x + 4, y: 0, width: w3 - 8, height: chieuCao))
            lbTT.text = diffOk ? "+\(max(0, diff).chuoiSoVN)" : "-\(abs(diff).chuoiSoVN)"
            lbTT.font = .monospacedDigitSystemFont(ofSize: 18.5, weight: .heavy)
            lbTT.textColor = diffOk
                ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1.0)
                : mauDoSao
            lbTT.textAlignment = .center
            lbTT.adjustsFontSizeToFitWidth = true
            lbTT.minimumScaleFactor = 0.72
            khung.addSubview(lbTT)
            x += w3

            // Cột 4: Hoàn thành (%)
            let w4 = cot[4]
            let ttHT = BangMauBCTD.mauTrangThai(phanTram: dong.phanTramHT)
            let lbHT = UILabel(frame: CGRect(x: x + 4, y: 0, width: w4 - 8, height: chieuCao))
            lbHT.text = dong.phanTramHT.chuoiPhanTramVN
            lbHT.font = .monospacedDigitSystemFont(ofSize: 19, weight: .heavy)
            lbHT.textColor = ttHT.chu
            lbHT.textAlignment = .center
            lbHT.adjustsFontSizeToFitWidth = true
            lbHT.minimumScaleFactor = 0.72
            khung.addSubview(lbHT)
            x += w4

            // Cột 5: DK cuối ngày (Realtime) / DK cuối tháng (Lũy kế)
            let w5 = cot[5]
            let ttDK = BangMauBCTD.mauTrangThai(phanTram: dong.phanTramDuBao)
            let ptDKLamTron = Int(round(dong.phanTramDuBao))
            let lbDK = UILabel(frame: CGRect(x: x + 4, y: 0, width: w5 - 8, height: chieuCao))
            lbDK.text = dong.daHoanThanhDuBao ? "\(ptDKLamTron)% ✓" : "\(ptDKLamTron)%"
            lbDK.font = .monospacedDigitSystemFont(ofSize: 19, weight: .heavy)
            lbDK.textColor = dong.daHoanThanhDuBao ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1.0) : ttDK.chu
            lbDK.textAlignment = .center
            lbDK.adjustsFontSizeToFitWidth = true
            lbDK.minimumScaleFactor = 0.72
            khung.addSubview(lbDK)
            x += w5

            // Cột 6 (chỉ Realtime): Thừa thiếu lũy kế (không nền: dương xanh lá, âm đỏ)
            if coCotThu7 {
                let w6 = cot[6]
                let pH: CGFloat = 34
                let pW: CGFloat = w6 - 10
                let pill = UILabel(frame: CGRect(x: x + 5, y: (chieuCao - pH) / 2, width: pW, height: pH))
                pill.font = .monospacedDigitSystemFont(ofSize: 17.5, weight: .heavy)
                pill.textAlignment = .center
                pill.backgroundColor = .clear
                pill.adjustsFontSizeToFitWidth = true
                pill.minimumScaleFactor = 0.72
                if let ttLK = thuaThieuLuyKeSauRealtime(cho: dong) {
                    if ttLK >= -0.005 {
                        pill.text = "+\(max(0, ttLK).chuoiSoVN)"
                        pill.textColor = UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1.0) // #15803D
                    } else {
                        pill.text = "-\(abs(ttLK).chuoiSoVN)"
                        pill.textColor = UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0) // #DC2626
                    }
                } else {
                    pill.text = "—"
                    pill.textColor = mauChuChinh.withAlphaComponent(0.55)
                }
                khung.addSubview(pill)
            }

            // Vạch ngăn cột dọc mảnh chuẩn bảng mẫu
            var vx: CGFloat = 0
            for ci in 0..<(cot.count - 1) {
                vx += cot[ci]
                let vachDoc = UIView(frame: CGRect(x: vx, y: 0, width: 0.9, height: chieuCao))
                vachDoc.backgroundColor = UIColor(red: 0.80, green: 0.84, blue: 0.88, alpha: 1.0)
                khung.addSubview(vachDoc)
            }
        } else {
            // Chế độ 5 cột gọn trong màn hình app điện thoại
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
        }

        // Đường kẻ mảnh ngăn dòng
        let vachDuoi = UIView(frame: CGRect(x: 0, y: chieuCao - 1, width: rong, height: 1))
        vachDuoi.backgroundColor = laXuatBang
            ? UIColor(red: 0.80, green: 0.84, blue: 0.88, alpha: 1.0)
            : ((choXuatAnh || !BangMauBCTD.laToiNeon)
                ? UIColor.white.withAlphaComponent(0.85)
                : BangMauBCTD.vienThe.withAlphaComponent(0.45))
        khung.addSubview(vachDuoi)

        return khung
    }

    // MARK: - Phần đầu Dashboard ĐMX & Chân ảnh Tên siêu thị (dùng chung cho cả Realtime & Lũy kế)

    private struct MucXepHangNVRutGon {
        let maNV: String
        let hoTen: String
        let doanhThuQD: Double
        let phanTramTiTrong: Double
    }

    private func rutGonTenNhanVienPhanBiet(_ ds: [MucXepHangNVRutGon]) -> [String] {
        func chuanHoa(_ s: String) -> String {
            s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
                .replacingOccurrences(of: "đ", with: "d")
                .replacingOccurrences(of: "Đ", with: "d")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        struct ThongTinTen {
            let raw: String
            let last: String
            let midLast: String
            let surInitial: String
        }

        let parsed: [ThongTinTen] = ds.map { item in
            let raw = item.hoTen.split(whereSeparator: \.isWhitespace).map(String.init).joined(separator: " ")
            let parts = raw.isEmpty ? [item.maNV.isEmpty ? "NV" : item.maNV] : raw.split(separator: " ").map(String.init)
            let last = parts.last ?? "NV"
            let midLast = parts.count >= 2 ? "\(parts[parts.count - 2]) \(last)" : last
            let surInitial: String
            if parts.count >= 3, let ch = parts.first?.first {
                surInitial = "\(String(ch).uppercased()). \(parts.dropFirst().joined(separator: " "))"
            } else {
                surInitial = raw.isEmpty ? last : raw
            }
            return ThongTinTen(raw: raw.isEmpty ? last : raw, last: last, midLast: midLast, surInitial: surInitial)
        }

        func demTanSuat(_ mang: [String]) -> [String: Int] {
            var dict: [String: Int] = [:]
            for v in mang {
                let k = chuanHoa(v)
                dict[k, default: 0] += 1
            }
            return dict
        }

        let cLast = demTanSuat(parsed.map(\.last))
        let stage2 = parsed.map { (cLast[chuanHoa($0.last)] ?? 0) > 1 ? $0.midLast : $0.last }
        let cMid = demTanSuat(stage2)
        let stage3 = parsed.enumerated().map { idx, p -> String in
            if (cLast[chuanHoa(p.last)] ?? 0) <= 1 { return p.last }
            if (cMid[chuanHoa(stage2[idx])] ?? 0) > 1 { return p.surInitial }
            return p.midLast
        }
        let cSur = demTanSuat(stage3)
        return parsed.enumerated().map { idx, p -> String in
            if (cSur[chuanHoa(stage3[idx])] ?? 0) > 1 { return p.raw }
            return stage3[idx]
        }
    }

    private func chiaDeu3Cot<T>(_ ds: [T]) -> [[T]] {
        let n = ds.count
        let c1 = Int(ceil(Double(n) / 3.0))
        let rem = max(0, n - c1)
        let c2 = Int(ceil(Double(rem) / 2.0))
        let col1 = Array(ds.prefix(c1))
        let col2 = Array(ds.dropFirst(c1).prefix(c2))
        let col3 = Array(ds.dropFirst(c1 + c2))
        return [col1, col2, col3]
    }

    private func layDanhSachDoanhThuNVChoAnh(ngay: Date, cheDo: LoaiCheDoDoanhThu) -> [MucXepHangNVRutGon] {
        let dlNgay = KhoDuLieu.dungChung.duLieu(cho: ngay)
        let raw = (cheDo == .realtime)
            ? KhoDuLieu.locSachDanhSachDTNV(dlNgay.doanhThuNhanVienRealtime)
            : KhoDuLieu.locSachDanhSachDTNV(dlNgay.doanhThuNhanVien)
        let dsQL = KhoDuLieu.dungChung.caiDat.danhSachNhanVien
        var dtMap: [String: DoanhThuNhanVienItem] = [:]
        for item in raw {
            let ma = item.maNV.trimmingCharacters(in: .whitespacesAndNewlines)
            if ma.isEmpty { continue }
            if let cu = dtMap[ma] {
                if abs(item.doanhThuQD) > abs(cu.doanhThuQD) { dtMap[ma] = item }
            } else {
                dtMap[ma] = item
            }
        }
        var ketQua: [MucXepHangNVRutGon] = []
        if !dsQL.isEmpty {
            for nv in dsQL {
                let ma = nv.maNV.trimmingCharacters(in: .whitespacesAndNewlines)
                let rec = dtMap[ma]
                ketQua.append(MucXepHangNVRutGon(
                    maNV: ma,
                    hoTen: nv.hoTen.isEmpty ? (rec?.hoTen ?? ma) : nv.hoTen,
                    doanhThuQD: rec?.doanhThuQD ?? 0,
                    phanTramTiTrong: 0
                ))
            }
        } else {
            for (_, rec) in dtMap {
                ketQua.append(MucXepHangNVRutGon(
                    maNV: rec.maNV,
                    hoTen: rec.hoTen.isEmpty ? rec.maNV : rec.hoTen,
                    doanhThuQD: rec.doanhThuQD,
                    phanTramTiTrong: 0
                ))
            }
        }
        let tongDT = ketQua.reduce(0.0) { $0 + max(0, $1.doanhThuQD) }
        return ketQua.map {
            MucXepHangNVRutGon(
                maNV: $0.maNV,
                hoTen: $0.hoTen,
                doanhThuQD: $0.doanhThuQD,
                phanTramTiTrong: tongDT > 0 ? ($0.doanhThuQD / tongDT) * 100.0 : 0
            )
        }.sorted {
            if abs($0.doanhThuQD - $1.doanhThuQD) > 0.001 { return $0.doanhThuQD > $1.doanhThuQD }
            return $0.hoTen.localizedCaseInsensitiveCompare($1.hoTen) == .orderedAscending
        }
    }

    private func taoBannerDauBaoCao(
        rong: CGFloat,
        laRT: Bool,
        tenDonVi: String,
        ngayStr: String,
        gioCapNhat: String
    ) -> UIView {
        let hdrH: CGFloat = 92
        let hdr = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: hdrH))
        let hdrGrad = CAGradientLayer()
        hdrGrad.frame = hdr.bounds
        hdrGrad.colors = [
            UIColor(red: 0.03, green: 0.23, blue: 0.55, alpha: 1.0).cgColor,
            UIColor(red: 0.06, green: 0.34, blue: 0.74, alpha: 1.0).cgColor,
            UIColor(red: 0.04, green: 0.22, blue: 0.53, alpha: 1.0).cgColor
        ]
        hdrGrad.startPoint = CGPoint(x: 0, y: 0.5)
        hdrGrad.endPoint = CGPoint(x: 1, y: 0.5)
        hdr.layer.addSublayer(hdrGrad)

        let diagX = rong - 216
        let stripePath = UIBezierPath()
        stripePath.move(to: CGPoint(x: diagX, y: 0))
        stripePath.addLine(to: CGPoint(x: diagX + 18, y: 0))
        stripePath.addLine(to: CGPoint(x: diagX - 8, y: hdrH))
        stripePath.addLine(to: CGPoint(x: diagX - 26, y: hdrH))
        stripePath.close()
        let stripeLayer = CAShapeLayer()
        stripeLayer.path = stripePath.cgPath
        stripeLayer.fillColor = UIColor(red: 1.0, green: 0.83, blue: 0.0, alpha: 1.0).cgColor
        hdr.layer.addSublayer(stripeLayer)

        let rightPanelPath = UIBezierPath()
        rightPanelPath.move(to: CGPoint(x: diagX + 18, y: 0))
        rightPanelPath.addLine(to: CGPoint(x: rong, y: 0))
        rightPanelPath.addLine(to: CGPoint(x: rong, y: hdrH))
        rightPanelPath.addLine(to: CGPoint(x: diagX - 8, y: hdrH))
        rightPanelPath.close()
        let rightPanel = CAShapeLayer()
        rightPanel.path = rightPanelPath.cgPath
        rightPanel.fillColor = UIColor(red: 0.03, green: 0.18, blue: 0.42, alpha: 0.72).cgColor
        hdr.layer.addSublayer(rightPanel)

        let titleAreaX: CGFloat = 18
        let titleAreaW = max(220, (diagX - 32) - titleAreaX)
        let lbMainTitle = UILabel(frame: CGRect(x: titleAreaX, y: 14, width: titleAreaW, height: 34))
        lbMainTitle.text = laRT ? "BÁO CÁO THI ĐUA – REALTIME" : "BÁO CÁO THI ĐUA – LŨY KẾ"
        lbMainTitle.font = .systemFont(ofSize: 26, weight: .black)
        lbMainTitle.textColor = .white
        lbMainTitle.textAlignment = .center
        lbMainTitle.adjustsFontSizeToFitWidth = true
        lbMainTitle.minimumScaleFactor = 0.72
        hdr.addSubview(lbMainTitle)

        let lbStoreSub = UILabel(frame: CGRect(x: titleAreaX, y: 50, width: titleAreaW, height: 24))
        lbStoreSub.text = tenDonVi.isEmpty ? "Điện Máy Xanh" : tenDonVi
        lbStoreSub.font = .systemFont(ofSize: 16, weight: .bold)
        lbStoreSub.textColor = UIColor(red: 0.88, green: 0.95, blue: 1.0, alpha: 1.0)
        lbStoreSub.textAlignment = .center
        lbStoreSub.adjustsFontSizeToFitWidth = true
        lbStoreSub.minimumScaleFactor = 0.72
        hdr.addSubview(lbStoreSub)

        let lbDateR = UILabel(frame: CGRect(x: diagX + 14, y: 18, width: 196, height: 22))
        lbDateR.text = "📅 Ngày: \(ngayStr)"
        lbDateR.font = .systemFont(ofSize: 14.5, weight: .bold)
        lbDateR.textColor = .white
        lbDateR.adjustsFontSizeToFitWidth = true
        hdr.addSubview(lbDateR)

        let lbUpdR = UILabel(frame: CGRect(x: diagX + 14, y: 48, width: 196, height: 22))
        lbUpdR.text = "🕒 Cập nhật: \(gioCapNhat)"
        lbUpdR.font = .systemFont(ofSize: 14.5, weight: .bold)
        lbUpdR.textColor = UIColor(red: 0.88, green: 0.95, blue: 1.0, alpha: 1.0)
        lbUpdR.adjustsFontSizeToFitWidth = true
        hdr.addSubview(lbUpdR)
        return hdr
    }

    private func taoPhanDauDashboardBaoCao(
        rong: CGFloat,
        le: CGFloat,
        ngay: Date,
        doanhThu: ThongTinDoanhThu,
        danhSach ds: [DongThiDua],
        cheDoDoanhThu: LoaiCheDoDoanhThu,
        xemDuKien: Bool,
        tenDonVi: String,
        capNhatLuc: String,
        boQuaBanner: Bool = false
    ) -> (view: UIView, chieuCao: CGFloat) {
        let laRT = (cheDoDoanhThu == .realtime)
        let dungDK = !laRT
        let rongND = rong - le * 2
        let soDatThucTe = ds.filter { $0.daDat }.count
        let tyLeThucTe = ds.isEmpty ? 0 : Int(round(Double(soDatThucTe) * 100.0 / Double(ds.count)))
        let soDatDuKien = ds.filter { $0.daHoanThanhDuBao }.count
        let tyLeDuKien = ds.isEmpty ? 0 : Int(round(Double(soDatDuKien) * 100.0 / Double(ds.count)))
        let soDat = dungDK ? soDatDuKien : soDatThucTe
        let soChuaDat = max(0, ds.count - soDat)
        let tyLeDat = dungDK ? tyLeDuKien : tyLeThucTe

        let dtQD = doanhThu.doanhThuQuyDoi
        // `doanhThu` truyền vào từ `doanhThuHienThi(...)` đã được nhân sẵn `phanTramTarget(cho:)` — không nhân lặp lần 2
        let targetQD = doanhThu.targetQuyDoi
        let duKienQD = doanhThu.duKienQuyDoi
        let ptHTQD = targetQD > 0 ? (dtQD / targetQD) * 100.0 : doanhThu.phanTramHTQuyDoi
        let ptDuKienQD = (targetQD > 0 && duKienQD > 0) ? (duKienQD / targetQD) * 100.0 : ptHTQD
        let ptLon = laRT ? ptHTQD : (xemDuKien ? ptDuKienQD : ptHTQD)

        let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
        let ngayNgan = String(ngayStr.prefix(5))
        let thangNam = ngayStr.count >= 10 ? String(ngayStr.dropFirst(3)) : ngayStr
        let gioCapNhat: String = {
            let s = capNhatLuc.trimmingCharacters(in: .whitespacesAndNewlines)
            if let r = s.range(of: #"\d{2}:\d{2}"#, options: .regularExpression) { return String(s[r]) }
            return s.isEmpty ? "—" : s
        }()

        let fmtIntVN: (Double) -> String = { v in
            let f = NumberFormatter()
            f.numberStyle = .decimal
            f.locale = Locale(identifier: "vi_VN")
            f.maximumFractionDigits = 0
            return f.string(from: NSNumber(value: round(v))) ?? "\(Int(round(v)))"
        }
        let fmtPctVN: (Double) -> String = { v in
            let f = NumberFormatter()
            f.numberStyle = .decimal
            f.locale = Locale(identifier: "vi_VN")
            f.minimumFractionDigits = 1
            f.maximumFractionDigits = 1
            return (f.string(from: NSNumber(value: v)) ?? String(format: "%.1f", v)) + "%"
        }

        let container = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: 100))
        container.backgroundColor = boQuaBanner ? .white : UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0)

        var y: CGFloat
        if boQuaBanner {
            y = 12
        } else {
            let hdr = taoBannerDauBaoCao(
                rong: rong,
                laRT: laRT,
                tenDonVi: tenDonVi,
                ngayStr: ngayStr,
                gioCapNhat: gioCapNhat
            )
            container.addSubview(hdr)
            y = hdr.frame.height + 14
        }

        // 2. HÀNG 1: 3 THẺ KPI LỚN (Tăng mạnh cỡ chữ DT QĐ & % HT Target, thẻ Thi đua hiện Thực tế + Dự kiến)
        let g1: CGFloat = 12
        let w1 = (rongND - g1 * 2) / 3
        let h1: CGFloat = 132

        func taoIconVectorKPI(loai: String, frame: CGRect) -> UIView {
            let v = UIView(frame: frame)
            v.backgroundColor = .clear
            switch loai {
            case "coins":
                let p = UIBezierPath()
                p.append(UIBezierPath(ovalIn: CGRect(x: 4, y: 6, width: 28, height: 11)))
                p.move(to: CGPoint(x: 4, y: 11.5))
                p.addLine(to: CGPoint(x: 4, y: 21.5))
                p.addCurve(to: CGPoint(x: 32, y: 21.5), controlPoint1: CGPoint(x: 4, y: 27), controlPoint2: CGPoint(x: 32, y: 27))
                p.addLine(to: CGPoint(x: 32, y: 11.5))
                p.move(to: CGPoint(x: 4, y: 21.5))
                p.addLine(to: CGPoint(x: 4, y: 31.5))
                p.addCurve(to: CGPoint(x: 32, y: 31.5), controlPoint1: CGPoint(x: 4, y: 37), controlPoint2: CGPoint(x: 32, y: 37))
                p.addLine(to: CGPoint(x: 32, y: 21.5))
                let sh = CAShapeLayer()
                sh.path = p.cgPath
                sh.fillColor = UIColor.clear.cgColor
                sh.strokeColor = UIColor.white.cgColor
                sh.lineWidth = 2.4
                v.layer.addSublayer(sh)
            case "bars_white", "bars_blue":
                let clr = loai == "bars_white" ? UIColor.white : UIColor(red: 0.01, green: 0.52, blue: 0.78, alpha: 1.0)
                let hScale: CGFloat = loai == "bars_white" ? 1.0 : 0.76
                let rects = [
                    CGRect(x: 4, y: 24 * hScale, width: 6 * hScale, height: 14 * hScale),
                    CGRect(x: 4 + 9 * hScale, y: 16 * hScale, width: 6 * hScale, height: 22 * hScale),
                    CGRect(x: 4 + 18 * hScale, y: 6 * hScale, width: 6 * hScale, height: 32 * hScale),
                ]
                for r in rects {
                    let b = UIView(frame: r)
                    b.backgroundColor = clr
                    b.layer.cornerRadius = 1.8
                    v.addSubview(b)
                }
            case "trophy":
                let iv = UIImageView(frame: CGRect(x: 2, y: 4, width: 34, height: 34))
                iv.image = UIImage(systemName: "trophy.fill")
                iv.tintColor = UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1.0)
                iv.contentMode = .scaleAspectFit
                v.addSubview(iv)
            case "users":
                let iv = UIImageView(frame: CGRect(x: 2, y: 2, width: 26, height: 26))
                iv.image = UIImage(systemName: "person.2.fill")
                iv.tintColor = UIColor(red: 0.01, green: 0.52, blue: 0.78, alpha: 1.0)
                iv.contentMode = .scaleAspectFit
                v.addSubview(iv)
            case "cart":
                let iv = UIImageView(frame: CGRect(x: 2, y: 2, width: 26, height: 26))
                iv.image = UIImage(systemName: "cart.fill")
                iv.tintColor = UIColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1.0)
                iv.contentMode = .scaleAspectFit
                v.addSubview(iv)
            case "trend":
                let p = UIBezierPath()
                p.move(to: CGPoint(x: 3, y: 23))
                p.addLine(to: CGPoint(x: 11, y: 14))
                p.addLine(to: CGPoint(x: 16, y: 18))
                p.addLine(to: CGPoint(x: 25, y: 7))
                p.move(to: CGPoint(x: 19, y: 7))
                p.addLine(to: CGPoint(x: 25, y: 7))
                p.addLine(to: CGPoint(x: 25, y: 13))
                let sh = CAShapeLayer()
                sh.path = p.cgPath
                sh.fillColor = UIColor.clear.cgColor
                sh.strokeColor = UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0).cgColor
                sh.lineWidth = 2.6
                sh.lineCap = .round
                sh.lineJoin = .round
                v.layer.addSublayer(sh)
            default: break
            }
            return v
        }

        let mauVangNoi = UIColor(red: 1.0, green: 0.831, blue: 0.231, alpha: 1.0) // #FFD43B

        func themTheLon(x: CGFloat, c1: UIColor, c2: UIColor, border: UIColor?, icon: String, lbl: String, val: String, tyLePhai: String? = nil, sub: String, mauSub: UIColor, chuTrang: Bool) {
            let v = UIView(frame: CGRect(x: x, y: y, width: w1, height: h1))
            v.layer.cornerRadius = 12
            v.clipsToBounds = true
            let gl = CAGradientLayer()
            gl.frame = v.bounds
            gl.colors = [c1.cgColor, c2.cgColor]
            gl.startPoint = CGPoint(x: 0, y: 0)
            gl.endPoint = CGPoint(x: 1, y: 1)
            v.layer.addSublayer(gl)
            if let border {
                v.layer.borderWidth = 1.4
                v.layer.borderColor = border.cgColor
            }
            v.addSubview(taoIconVectorKPI(loai: icon, frame: CGRect(x: 14, y: 40, width: 38, height: 42)))

            let lbL = UILabel(frame: CGRect(x: 52, y: 10, width: w1 - 60, height: 22))
            lbL.text = lbl
            lbL.font = .systemFont(ofSize: 16.5, weight: .heavy)
            lbL.textColor = chuTrang ? UIColor.white.withAlphaComponent(0.92) : UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1.0)
            lbL.textAlignment = .center
            lbL.adjustsFontSizeToFitWidth = true
            v.addSubview(lbL)

            if let tyLePhai {
                let lbV = UILabel(frame: CGRect(x: 52, y: 36, width: w1 * 0.42, height: 50))
                lbV.text = val
                lbV.font = .monospacedDigitSystemFont(ofSize: 38, weight: .black)
                lbV.textColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
                lbV.textAlignment = .center
                lbV.adjustsFontSizeToFitWidth = true
                lbV.minimumScaleFactor = 0.7
                v.addSubview(lbV)

                let divX = 52 + w1 * 0.42 + 4
                let div = UIView(frame: CGRect(x: divX, y: 44, width: 1.5, height: 38))
                div.backgroundColor = UIColor(red: 0.83, green: 0.71, blue: 0.35, alpha: 1.0)
                v.addSubview(div)

                let lbTL = UILabel(frame: CGRect(x: divX + 6, y: 44, width: w1 - divX - 14, height: 38))
                lbTL.text = tyLePhai
                lbTL.font = .systemFont(ofSize: 19, weight: .heavy)
                lbTL.textColor = UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1.0)
                lbTL.textAlignment = .center
                lbTL.adjustsFontSizeToFitWidth = true
                v.addSubview(lbTL)
            } else {
                let lbV = UILabel(frame: CGRect(x: 52, y: 34, width: w1 - 60, height: 54))
                lbV.text = val
                lbV.font = .monospacedDigitSystemFont(ofSize: 44, weight: .black)
                lbV.textColor = .white
                lbV.textAlignment = .center
                lbV.adjustsFontSizeToFitWidth = true
                lbV.minimumScaleFactor = 0.7
                v.addSubview(lbV)
            }

            let lbS = UILabel(frame: CGRect(x: 52, y: 94, width: w1 - 60, height: 24))
            lbS.text = sub
            lbS.font = .systemFont(ofSize: tyLePhai != nil ? 17 : 18.5, weight: .heavy)
            lbS.textColor = mauSub
            lbS.textAlignment = .center
            lbS.adjustsFontSizeToFitWidth = true
            v.addSubview(lbS)
            container.addSubview(v)
        }

        themTheLon(
            x: le,
            c1: UIColor(red: 0.04, green: 0.42, blue: 0.23, alpha: 1.0),
            c2: UIColor(red: 0.09, green: 0.54, blue: 0.31, alpha: 1.0),
            border: nil,
            icon: "coins",
            lbl: "DT QUY ĐỔI",
            val: "\(fmtIntVN(dtQD)) tr",
            sub: duKienQD > 0 ? "DTDK: \(fmtIntVN(duKienQD)) tr" : "Target: \(fmtIntVN(targetQD)) tr",
            mauSub: mauVangNoi,
            chuTrang: true
        )
        themTheLon(
            x: le + w1 + g1,
            c1: UIColor(red: 0.05, green: 0.32, blue: 0.63, alpha: 1.0),
            c2: UIColor(red: 0.08, green: 0.44, blue: 0.82, alpha: 1.0),
            border: nil,
            icon: "bars_white",
            lbl: laRT ? "% HT TARGET NGÀY" : (xemDuKien ? "% HT QĐ DỰ KIẾN" : "% HT TARGET THÁNG"),
            val: fmtPctVN(ptLon),
            sub: laRT ? "Target ngày: \(fmtIntVN(targetQD)) tr" : "Target tháng: \(fmtIntVN(targetQD)) tr",
            mauSub: mauVangNoi,
            chuTrang: true
        )
        themTheLon(
            x: le + (w1 + g1) * 2,
            c1: UIColor(red: 1.0, green: 0.98, blue: 0.88, alpha: 1.0),
            c2: UIColor(red: 0.99, green: 0.96, blue: 0.82, alpha: 1.0),
            border: UIColor(red: 0.91, green: 0.79, blue: 0.48, alpha: 1.0),
            icon: "trophy",
            lbl: "THI ĐUA HOÀN THÀNH",
            val: "\(soDatThucTe)/\(ds.count)",
            tyLePhai: "Tỷ lệ: \(tyLeThucTe)%",
            sub: "Dự kiến: \(soDatDuKien)/\(ds.count) (\(tyLeDuKien)%)",
            mauSub: UIColor(red: 0.05, green: 0.32, blue: 0.63, alpha: 1.0),
            chuTrang: false
        )
        y += h1 + 12

        // 3. HÀNG 2: 4 THẺ CHỈ SỐ PHỤ
        let g2: CGFloat = 10
        let w2 = (rongND - g2 * 3) / 4
        let h2: CGFloat = 94
        let ptPVTC = doanhThu.phanTramPVTC > 0 ? doanhThu.phanTramPVTC : (doanhThu.luotKhach > 0 ? (doanhThu.soBill / doanhThu.luotKhach) * 100.0 : 0)
        let tg = doanhThu.tangGiamCungKy
        let coTG = doanhThu.coTangGiam || abs(tg) > 0.001
        let tgTxt = coTG ? "\(tg > 0 ? "+" : "")\(fmtPctVN(tg))" : "—"
        let tgClr: UIColor = tg > 0 ? UIColor(red: 0.07, green: 0.49, blue: 0.23, alpha: 1.0) : (tg < 0 ? UIColor(red: 0.73, green: 0.11, blue: 0.11, alpha: 1.0) : UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0))

        let subItems: [(UIColor, UIColor, String, String, String, UIColor, String)] = [
            (UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0), UIColor(red: 0.83, green: 0.90, blue: 0.98, alpha: 1.0), "bars_blue", laRT ? "SSG HÔM NAY" : "SSG LŨY KẾ", tgTxt, tgClr, doanhThu.tb3Thang > 0 ? "TB3T: \(fmtIntVN(doanhThu.tb3Thang))" : "—"),
            (UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0), UIColor(red: 0.83, green: 0.90, blue: 0.98, alpha: 1.0), "users", "LƯỢT KHÁCH", fmtIntVN(doanhThu.luotKhach), UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0), "BILL: \(fmtIntVN(doanhThu.soBill))"),
            (UIColor(red: 1.0, green: 0.99, blue: 0.95, alpha: 1.0), UIColor(red: 0.95, green: 0.89, blue: 0.71, alpha: 1.0), "cart", laRT ? "TLPVTC HÔM NAY" : "TLPVTC LŨY KẾ", fmtPctVN(ptPVTC), UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0), "\(fmtIntVN(doanhThu.soBill)) bill / \(fmtIntVN(doanhThu.luotKhach)) khách"),
            (UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0), UIColor(red: 0.86, green: 0.90, blue: 0.94, alpha: 1.0), "trend", "TĂNG/GIẢM CÙNG KỲ", tgTxt, tgClr, doanhThu.tb3Thang > 0 ? "TB3T: \(fmtIntVN(doanhThu.tb3Thang))" : "TB3T: —")
        ]
        for (idx, it) in subItems.enumerated() {
            let sx = le + CGFloat(idx) * (w2 + g2)
            let v = UIView(frame: CGRect(x: sx, y: y, width: w2, height: h2))
            v.backgroundColor = it.0
            v.layer.cornerRadius = 10
            v.layer.borderWidth = 1.2
            v.layer.borderColor = it.1.cgColor

            v.addSubview(taoIconVectorKPI(loai: it.2, frame: CGRect(x: 10, y: 28, width: 30, height: 30)))

            let lbL = UILabel(frame: CGRect(x: 36, y: 8, width: w2 - 42, height: 20))
            lbL.text = it.3
            lbL.font = .systemFont(ofSize: 14, weight: .heavy)
            lbL.textColor = UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1.0)
            lbL.textAlignment = .center
            lbL.adjustsFontSizeToFitWidth = true
            v.addSubview(lbL)

            let lbV = UILabel(frame: CGRect(x: 36, y: 30, width: w2 - 42, height: 34))
            lbV.text = it.4
            lbV.font = .monospacedDigitSystemFont(ofSize: 28, weight: .black)
            lbV.textColor = it.5
            lbV.textAlignment = .center
            lbV.adjustsFontSizeToFitWidth = true
            v.addSubview(lbV)

            let lbS = UILabel(frame: CGRect(x: 36, y: 66, width: w2 - 42, height: 20))
            lbS.text = it.6
            lbS.font = .systemFont(ofSize: 14.5, weight: .bold)
            lbS.textColor = UIColor(red: 0.28, green: 0.33, blue: 0.41, alpha: 1.0)
            lbS.textAlignment = .center
            lbS.adjustsFontSizeToFitWidth = true
            v.addSubview(lbS)
            container.addSubview(v)
        }
        y += h2 + 12

        // 4. HÀNG 3: THANH QUỸ GIỜ / QUỸ THỜI GIAN
        let hTime: CGFloat = 84
        let pctTime: Int = {
            if doanhThu.phanTramTienDoThang > 0 { return max(0, min(100, Int(round(doanhThu.phanTramTienDoThang)))) }
            if laRT {
                let comps = gioCapNhat.split(separator: ":").compactMap { Int($0) }
                if comps.count >= 2 {
                    let mins = comps[0] * 60 + comps[1]
                    return max(0, min(100, Int(round(Double(mins - 8 * 60) / Double(14 * 60) * 100.0))))
                }
                return 50
            } else {
                let tong = max(1, doanhThu.tongSoNgay > 0 ? doanhThu.tongSoNgay : 30)
                return max(0, min(100, Int(round(Double(doanhThu.soNgayDaQua) * 100.0 / Double(tong)))))
            }
        }()

        let vTime = UIView(frame: CGRect(x: le, y: y, width: rongND, height: hTime))
        vTime.backgroundColor = .white
        vTime.layer.cornerRadius = 10
        vTime.layer.borderWidth = 1.2
        vTime.layer.borderColor = UIColor(red: 0.86, green: 0.90, blue: 0.94, alpha: 1.0).cgColor
        vTime.clipsToBounds = true
        let leftAccent = UIView(frame: CGRect(x: 0, y: 0, width: 5, height: hTime))
        leftAccent.backgroundColor = UIColor(red: 0.98, green: 0.80, blue: 0.08, alpha: 1.0)
        vTime.addSubview(leftAccent)

        let lbTimeTitle = UILabel(frame: CGRect(x: 16, y: 8, width: rongND - 30, height: 20))
        let lbTimeLeft = UILabel(frame: CGRect(x: 16, y: 57, width: rongND * 0.48, height: 19))
        let lbTimeRight = UILabel(frame: CGRect(x: rongND * 0.48, y: 57, width: rongND * 0.52 - 14, height: 19))
        if laRT {
            lbTimeTitle.text = "QUỸ GIỜ BÁN HÀNG TRONG NGÀY (08:00 – 22:00 = 100%)"
            let remMins = max(0, Int(round(Double(14 * 60) * (1.0 - Double(pctTime) / 100.0))))
            lbTimeLeft.text = "\(gioCapNhat == "—" ? "" : "Lúc \(gioCapNhat): ")đã qua \(pctTime)% quỹ giờ – còn \(remMins / 60)h\(String(format: "%02d", remMins % 60)) bán hàng"
            let dk = duKienQD > 0 ? duKienQD : (pctTime > 0 ? dtQD * 100.0 / Double(pctTime) : dtQD)
            let dkPct = targetQD > 0 ? Int(round(dk / targetQD * 100.0)) : Int(round(ptHTQD))
            lbTimeRight.text = "Dự kiến cuối ngày theo nhịp hiện tại: \(fmtIntVN(dk)) tr (\(dkPct)% target)"
        } else {
            let soN = doanhThu.soNgayDaQua
            let tongN = doanhThu.tongSoNgay > 0 ? doanhThu.tongSoNgay : 30
            lbTimeTitle.text = "QUỸ THỜI GIAN TRONG THÁNG (\(soN)/\(tongN) ngày = 100%)"
            lbTimeLeft.text = "Đã qua \(pctTime)% quỹ thời gian – còn \(max(0, tongN - soN)) ngày bán hàng"
            let dk = duKienQD > 0 ? duKienQD : (pctTime > 0 ? dtQD * 100.0 / Double(pctTime) : dtQD)
            let dkPct = targetQD > 0 ? Int(round(dk / targetQD * 100.0)) : Int(round(ptDuKienQD))
            lbTimeRight.text = "Dự kiến cuối tháng theo nhịp hiện tại: \(fmtIntVN(dk)) tr (\(dkPct)% target)"
        }
        lbTimeTitle.font = .systemFont(ofSize: 14, weight: .heavy)
        lbTimeTitle.textColor = UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1.0)
        lbTimeLeft.font = .systemFont(ofSize: 13.5, weight: .semibold)
        lbTimeLeft.textColor = UIColor(red: 0.28, green: 0.33, blue: 0.41, alpha: 1.0)
        lbTimeRight.font = .systemFont(ofSize: 13.8, weight: .heavy)
        lbTimeRight.textColor = UIColor(red: 0.06, green: 0.34, blue: 0.74, alpha: 1.0)
        lbTimeRight.textAlignment = .right
        lbTimeRight.adjustsFontSizeToFitWidth = true
        vTime.addSubview(lbTimeTitle)
        vTime.addSubview(lbTimeLeft)
        vTime.addSubview(lbTimeRight)

        let pillW: CGFloat = 118
        let barW = rongND - 32 - pillW - 12
        let barTrack = UIView(frame: CGRect(x: 16, y: 34, width: barW, height: 15))
        barTrack.backgroundColor = UIColor(red: 0.89, green: 0.91, blue: 0.94, alpha: 1.0)
        barTrack.layer.cornerRadius = 7.5
        barTrack.clipsToBounds = true
        if pctTime > 0 {
            let fill = UIView(frame: CGRect(x: 0, y: 0, width: max(15, barW * CGFloat(pctTime) / 100.0), height: 15))
            fill.backgroundColor = UIColor(red: 0.16, green: 0.68, blue: 0.31, alpha: 1.0)
            fill.layer.cornerRadius = 7.5
            barTrack.addSubview(fill)
        }
        vTime.addSubview(barTrack)

        let lbPill = UILabel(frame: CGRect(x: 16 + barW + 12, y: 28, width: pillW, height: 27))
        lbPill.text = "Đã qua: \(pctTime)%"
        lbPill.font = .systemFont(ofSize: 14, weight: .heavy)
        lbPill.textColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
        lbPill.textAlignment = .center
        lbPill.backgroundColor = UIColor(red: 0.93, green: 0.95, blue: 0.97, alpha: 1.0)
        lbPill.layer.cornerRadius = 8
        lbPill.layer.borderWidth = 1
        lbPill.layer.borderColor = UIColor(red: 0.80, green: 0.84, blue: 0.88, alpha: 1.0).cgColor
        lbPill.clipsToBounds = true
        vTime.addSubview(lbPill)
        container.addSubview(vTime)
        y += hTime + 12

        // 5. HÀNG 4: BẢNG XẾP HẠNG NHÂN VIÊN 3 CỘT ĐỀU NHAU
        let dsNV = layDanhSachDoanhThuNVChoAnh(ngay: ngay, cheDo: cheDoDoanhThu)
        if !dsNV.isEmpty {
            let tenNgan = rutGonTenNhanVienPhanBiet(dsNV)
            let enriched = dsNV.enumerated().map { (rank: $0 + 1, item: $1, shortName: tenNgan[$0]) }
            let cols3 = chiaDeu3Cot(enriched)
            let maxPerCol = max(1, cols3.map(\.count).max() ?? 1)
            let empHdrH: CGFloat = 38
            let empRowH: CGFloat = 30
            let empTotalH = empHdrH + CGFloat(maxPerCol) * empRowH + 14
            let tongDTNV = dsNV.reduce(0.0) { $0 + $1.doanhThuQD }
            let perStaffTarget = (targetQD > 0 && !dsNV.isEmpty) ? (targetQD / Double(dsNV.count)) : 0
            let maxEmpDT = max(1.0, dsNV.map { max(0.0, $0.doanhThuQD) }.max() ?? 1.0)
            let ngayKey = TienIchNgay.khoa.string(from: ngay)
            let laEvent = KhoDuLieu.dungChung.danhSachEventNhanVien().contains { ngayKey >= $0.ngayBatDau && ngayKey <= $0.ngayKetThuc }

            let vEmp = UIView(frame: CGRect(x: le, y: y, width: rongND, height: empTotalH))
            vEmp.backgroundColor = .white
            vEmp.layer.cornerRadius = 10
            vEmp.layer.borderWidth = 1.5
            vEmp.layer.borderColor = UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1.0).cgColor // #94A3B8
            vEmp.clipsToBounds = true

            let empHdr = UIView(frame: CGRect(x: 0, y: 0, width: rongND, height: empHdrH))
            empHdr.backgroundColor = UIColor(red: 1.0, green: 0.83, blue: 0.23, alpha: 1.0)
            let lbEmpL = UILabel(frame: CGRect(x: 14, y: 0, width: rongND * 0.56, height: empHdrH))
            lbEmpL.text = laRT ? "DOANH THU NHÂN VIÊN TRONG NGÀY \(ngayNgan)" : "DOANH THU NHÂN VIÊN LŨY KẾ THÁNG \(thangNam)"
            lbEmpL.font = .systemFont(ofSize: 15.5, weight: .black)
            lbEmpL.textColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
            lbEmpL.adjustsFontSizeToFitWidth = true
            lbEmpL.minimumScaleFactor = 0.78
            empHdr.addSubview(lbEmpL)

            let lbEmpR = UILabel(frame: CGRect(x: rongND * 0.54, y: 0, width: rongND * 0.46 - 14, height: empHdrH))
            lbEmpR.text = "\(laEvent ? "★ NGÀY EVENT  |  " : "")Tổng: \(fmtIntVN(tongDTNV)) tr  |  \(dsNV.count) NV"
            lbEmpR.font = .systemFont(ofSize: 14.5, weight: .heavy)
            lbEmpR.textColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
            lbEmpR.textAlignment = .right
            lbEmpR.adjustsFontSizeToFitWidth = true
            lbEmpR.minimumScaleFactor = 0.78
            empHdr.addSubview(lbEmpR)
            let vachDuoiEmpHdr = UIView(frame: CGRect(x: 0, y: empHdrH - 1.2, width: rongND, height: 1.2))
            vachDuoiEmpHdr.backgroundColor = UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1.0)
            empHdr.addSubview(vachDuoiEmpHdr)
            vEmp.addSubview(empHdr)

            let colW3Full = rongND / 3.0
            let innerColW = colW3Full - 16
            for (ci, colList) in cols3.enumerated() {
                let colLeft = CGFloat(ci) * colW3Full
                let cx = colLeft + 8
                for (ri, row) in colList.enumerated() {
                    let ry = empHdrH + 7 + CGFloat(ri) * empRowH
                    let rowBgV = UIView(frame: CGRect(x: colLeft, y: ry, width: colW3Full, height: empRowH))
                    rowBgV.backgroundColor = (ri % 2 == 1)
                        ? UIColor(red: 0.945, green: 0.961, blue: 0.976, alpha: 1.0) // #F1F5F9
                        : .white
                    vEmp.addSubview(rowBgV)
                    if ri < maxPerCol - 1 {
                        let vachNgang = UIView(frame: CGRect(x: colLeft + 1, y: ry + empRowH - 0.9, width: colW3Full - 2, height: 0.9))
                        vachNgang.backgroundColor = UIColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 1.0) // #CBD5E1
                        vEmp.addSubview(vachNgang)
                    }

                    let lbRank = UILabel(frame: CGRect(x: cx, y: ry + 5, width: 20, height: 20))
                    lbRank.text = "\(row.rank)"
                    lbRank.textAlignment = .center
                    if row.rank <= 3 {
                        lbRank.font = .systemFont(ofSize: 12, weight: .black)
                        lbRank.textColor = .white
                        lbRank.backgroundColor = row.rank == 1
                            ? UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1.0)
                            : row.rank == 2
                                ? UIColor(red: 0.58, green: 0.64, blue: 0.72, alpha: 1.0)
                                : UIColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1.0)
                        lbRank.layer.cornerRadius = 10
                        lbRank.clipsToBounds = true
                    } else {
                        lbRank.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
                        lbRank.textColor = UIColor(red: 0.28, green: 0.33, blue: 0.41, alpha: 1.0)
                    }
                    vEmp.addSubview(lbRank)

                    let nameW = min(94, innerColW * 0.30)
                    let lbName = UILabel(frame: CGRect(x: cx + 24, y: ry + 3, width: nameW, height: 24))
                    lbName.text = row.shortName
                    lbName.font = .systemFont(ofSize: 13.8, weight: .heavy)
                    lbName.textColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
                    lbName.adjustsFontSizeToFitWidth = true
                    lbName.minimumScaleFactor = 0.72
                    vEmp.addSubview(lbName)

                    let dtVal = row.item.doanhThuQD
                    let empPct = perStaffTarget > 0 ? Int(round(dtVal / perStaffTarget * 100.0)) : Int(round(row.item.phanTramTiTrong))
                    let barLeft = cx + 24 + nameW + 4
                    let rightZoneW: CGFloat = 104
                    let barMaxW = max(20, innerColW - (barLeft - cx) - rightZoneW)
                    let ratio = CGFloat(max(0.0, min(1.0, dtVal / maxEmpDT)))
                    let barV = UIView(frame: CGRect(x: barLeft, y: ry + 7, width: ratio > 0.005 ? max(5, barMaxW * ratio) : 3, height: 15))
                    barV.layer.cornerRadius = 3.5
                    barV.backgroundColor = ratio <= 0.005
                        ? UIColor(red: 0.80, green: 0.84, blue: 0.88, alpha: 1.0)
                        : ((perStaffTarget > 0 ? empPct >= 100 : row.rank <= 3)
                            ? UIColor(red: 0.35, green: 0.70, blue: 0.41, alpha: 1.0)
                            : UIColor(red: 0.96, green: 0.76, blue: 0.56, alpha: 1.0))
                    vEmp.addSubview(barV)

                    let lbDT = UILabel(frame: CGRect(x: cx + innerColW - 102, y: ry + 3, width: 56, height: 24))
                    lbDT.text = "\(fmtIntVN(dtVal)) tr"
                    lbDT.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
                    lbDT.textColor = dtVal < 0 ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
                    lbDT.textAlignment = .right
                    lbDT.adjustsFontSizeToFitWidth = true
                    lbDT.minimumScaleFactor = 0.75
                    vEmp.addSubview(lbDT)

                    let lbPct = UILabel(frame: CGRect(x: cx + innerColW - 44, y: ry + 3, width: 44, height: 24))
                    lbPct.text = "\(empPct)%"
                    lbPct.font = .monospacedDigitSystemFont(ofSize: 13.2, weight: .heavy)
                    lbPct.textColor = (perStaffTarget > 0 ? empPct >= 100 : empPct >= 10)
                        ? UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1.0)
                        : UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
                    lbPct.textAlignment = .right
                    vEmp.addSubview(lbPct)
                }
                if ci > 0 {
                    let sep = UIView(frame: CGRect(x: colLeft, y: empHdrH, width: 1.2, height: empTotalH - empHdrH))
                    sep.backgroundColor = UIColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 1.0) // #CBD5E1
                    vEmp.addSubview(sep)
                }
            }
            container.addSubview(vEmp)
            y += empTotalH + 12
        }

        // 6. HÀNG 5: KẾT QUẢ THI ĐUA THEO MÔN (cỡ chữ lớn +2)
        let lbSec = UILabel(frame: CGRect(x: le, y: y, width: rongND, height: 24))
        lbSec.text = "KẾT QUẢ THI ĐUA THEO MÔN"
        lbSec.font = .systemFont(ofSize: 19, weight: .black)
        lbSec.textColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
        container.addSubview(lbSec)
        y += 30

        let sumH: CGFloat = 80
        let donutZoneW: CGFloat = 178
        let sumCardsW = rongND - donutZoneW - 14
        let sumGap: CGFloat = 10
        let sumW = (sumCardsW - sumGap * 2) / 3
        let sumSpecs: [(UIColor, String, String, String, UIColor)] = [
            (UIColor(red: 0.11, green: 0.39, blue: 0.84, alpha: 1.0), "🎯", "\(ds.count) môn", "Tổng số môn thi đua", UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)),
            (UIColor(red: 0.13, green: 0.60, blue: 0.28, alpha: 1.0), "✓", "\(soDat) môn", dungDK ? "ĐK đạt (≥100%)" : "Đạt (≥100%)", UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1.0)),
            (UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0), "✕", "\(soChuaDat) môn", dungDK ? "ĐK chưa đạt" : "Chưa đạt", UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0))
        ]
        for (idx, sp) in sumSpecs.enumerated() {
            let sx = le + CGFloat(idx) * (sumW + sumGap)
            let v = UIView(frame: CGRect(x: sx, y: y, width: sumW, height: sumH))
            v.backgroundColor = .white
            v.layer.cornerRadius = 10
            v.layer.borderWidth = 1.2
            v.layer.borderColor = UIColor(red: 0.86, green: 0.90, blue: 0.94, alpha: 1.0).cgColor

            let ic = UILabel(frame: CGRect(x: 12, y: 18, width: 44, height: 44))
            ic.text = sp.1
            ic.font = .systemFont(ofSize: 21, weight: .black)
            ic.textColor = .white
            ic.textAlignment = .center
            ic.backgroundColor = sp.0
            ic.layer.cornerRadius = 10
            ic.clipsToBounds = true
            v.addSubview(ic)

            let lbV = UILabel(frame: CGRect(x: 66, y: 12, width: sumW - 74, height: 30))
            lbV.text = sp.2
            lbV.font = .systemFont(ofSize: 25, weight: .black)
            lbV.textColor = sp.4
            v.addSubview(lbV)

            let lbS = UILabel(frame: CGRect(x: 66, y: 46, width: sumW - 74, height: 20))
            lbS.text = sp.3
            lbS.font = .systemFont(ofSize: 15, weight: .bold)
            lbS.textColor = UIColor(red: 0.28, green: 0.33, blue: 0.41, alpha: 1.0)
            lbS.adjustsFontSizeToFitWidth = true
            lbS.minimumScaleFactor = 0.75
            v.addSubview(lbS)
            container.addSubview(v)
        }

        // Vòng tròn tỷ lệ môn đạt
        let dcx = le + sumCardsW + 52
        let dcy = y + sumH / 2
        let trackPath = UIBezierPath(arcCenter: CGPoint(x: dcx, y: dcy), radius: 33, startAngle: -.pi / 2, endAngle: .pi * 1.5, clockwise: true)
        let trackLayer = CAShapeLayer()
        trackLayer.path = trackPath.cgPath
        trackLayer.strokeColor = UIColor(red: 0.80, green: 0.84, blue: 0.88, alpha: 1.0).cgColor
        trackLayer.fillColor = UIColor.clear.cgColor
        trackLayer.lineWidth = 8
        container.layer.addSublayer(trackLayer)
        if tyLeDat > 0 {
            let progLayer = CAShapeLayer()
            progLayer.path = trackPath.cgPath
            progLayer.strokeColor = UIColor(red: 0.13, green: 0.60, blue: 0.28, alpha: 1.0).cgColor
            progLayer.fillColor = UIColor.clear.cgColor
            progLayer.lineWidth = 8
            progLayer.lineCap = .round
            progLayer.strokeEnd = CGFloat(min(100, tyLeDat)) / 100.0
            container.layer.addSublayer(progLayer)
        }
        let lbDonut = UILabel(frame: CGRect(x: dcx - 28, y: dcy - 12, width: 56, height: 24))
        lbDonut.text = "\(tyLeDat)%"
        lbDonut.font = .monospacedDigitSystemFont(ofSize: 18, weight: .black)
        lbDonut.textColor = UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1.0)
        lbDonut.textAlignment = .center
        container.addSubview(lbDonut)

        let lbDonutCap = UILabel(frame: CGRect(x: dcx + 42, y: dcy - 22, width: 88, height: 44))
        lbDonutCap.text = "Tỷ lệ môn\nđạt"
        lbDonutCap.numberOfLines = 2
        lbDonutCap.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbDonutCap.textColor = UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1.0)
        container.addSubview(lbDonutCap)
        y += sumH + 12

        // 2 khung Cận đích & Nguy cơ
        let metricOf: (DongThiDua) -> Double = { dungDK ? $0.phanTramDuBao : $0.phanTramHT }
        let canDich = ds.filter { let p = metricOf($0); return p >= 85 && p < 99.995 }.sorted { metricOf($0) > metricOf($1) }.prefix(3)
        let nguyCo = ds.filter { metricOf($0) < 50 }.sorted { metricOf($0) < metricOf($1) }.prefix(3)
        let hlRows = max(1, max(canDich.count, nguyCo.count))
        let hlH: CGFloat = 46 + CGFloat(hlRows) * 26 + 10
        let hlW = (rongND - 12) / 2
        let pctTag = dungDK ? "ĐK" : "HT"

        let vCD = UIView(frame: CGRect(x: le, y: y, width: hlW, height: hlH))
        vCD.backgroundColor = UIColor(red: 0.94, green: 0.96, blue: 1.0, alpha: 1.0)
        vCD.layer.cornerRadius = 10
        vCD.layer.borderWidth = 1.2
        vCD.layer.borderColor = UIColor(red: 0.75, green: 0.86, blue: 0.99, alpha: 1.0).cgColor
        let lbCDH = UILabel(frame: CGRect(x: 12, y: 10, width: hlW - 24, height: 24))
        lbCDH.text = "🏆 Cận đích (\(pctTag) 85–99%) – Ưu tiên bứt phá"
        lbCDH.font = .systemFont(ofSize: 16, weight: .heavy)
        lbCDH.textColor = UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1.0)
        lbCDH.adjustsFontSizeToFitWidth = true
        vCD.addSubview(lbCDH)
        if canDich.isEmpty {
            let lb = UILabel(frame: CGRect(x: 34, y: 40, width: hlW - 46, height: 22))
            lb.text = "Không có môn nào"
            lb.font = .systemFont(ofSize: 15.5, weight: .semibold)
            lb.textColor = UIColor(red: 0.28, green: 0.33, blue: 0.41, alpha: 1.0)
            vCD.addSubview(lb)
        } else {
            for (idx, d) in canDich.enumerated() {
                let ly = 40 + CGFloat(idx) * 26
                let lbN = UILabel(frame: CGRect(x: 34, y: ly, width: hlW - 124, height: 22))
                lbN.text = d.tenNganhHang
                lbN.font = .systemFont(ofSize: 15.5, weight: .bold)
                lbN.textColor = UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1.0)
                vCD.addSubview(lbN)
                let lbP = UILabel(frame: CGRect(x: hlW - 88, y: ly, width: 76, height: 22))
                lbP.text = "\(pctTag): \(Int(round(metricOf(d))))%"
                lbP.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .heavy)
                lbP.textColor = UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1.0)
                lbP.textAlignment = .right
                vCD.addSubview(lbP)
            }
        }
        container.addSubview(vCD)

        let vNC = UIView(frame: CGRect(x: le + hlW + 12, y: y, width: hlW, height: hlH))
        vNC.backgroundColor = UIColor(red: 0.996, green: 0.95, blue: 0.95, alpha: 1.0)
        vNC.layer.cornerRadius = 10
        vNC.layer.borderWidth = 1.2
        vNC.layer.borderColor = UIColor(red: 0.99, green: 0.79, blue: 0.79, alpha: 1.0).cgColor
        let lbNCH = UILabel(frame: CGRect(x: 12, y: 10, width: hlW - 24, height: 24))
        lbNCH.text = "⚠️ Nguy cơ không đạt (\(pctTag) dưới 50%)"
        lbNCH.font = .systemFont(ofSize: 16, weight: .heavy)
        lbNCH.textColor = UIColor(red: 0.73, green: 0.11, blue: 0.11, alpha: 1.0)
        lbNCH.adjustsFontSizeToFitWidth = true
        vNC.addSubview(lbNCH)
        if nguyCo.isEmpty {
            let lb = UILabel(frame: CGRect(x: 34, y: 40, width: hlW - 46, height: 22))
            lb.text = "Không có môn nào dưới 50%"
            lb.font = .systemFont(ofSize: 15.5, weight: .semibold)
            lb.textColor = UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1.0)
            vNC.addSubview(lb)
        } else {
            for (idx, d) in nguyCo.enumerated() {
                let ly = 40 + CGFloat(idx) * 26
                let lbN = UILabel(frame: CGRect(x: 34, y: ly, width: hlW - 124, height: 22))
                lbN.text = d.tenNganhHang
                lbN.font = .systemFont(ofSize: 15.5, weight: .bold)
                lbN.textColor = UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1.0)
                vNC.addSubview(lbN)
                let lbP = UILabel(frame: CGRect(x: hlW - 88, y: ly, width: 76, height: 22))
                lbP.text = "\(pctTag): \(Int(round(metricOf(d))))%"
                lbP.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .heavy)
                lbP.textColor = UIColor(red: 0.73, green: 0.11, blue: 0.11, alpha: 1.0)
                lbP.textAlignment = .right
                vNC.addSubview(lbP)
            }
        }
        container.addSubview(vNC)

        y += hlH + 14
        container.frame = CGRect(x: 0, y: 0, width: rong, height: y)
        return (container, y)
    }

    private func taoChanAnhTenSieuThi(rong: CGFloat, le: CGFloat, y: CGFloat, tenDonVi: String) -> UIView {
        let fh: CGFloat = 38
        let v = UIView(frame: CGRect(x: 0, y: y, width: rong, height: fh))
        v.backgroundColor = UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0)
        let topLine = UIView(frame: CGRect(x: 0, y: 0, width: rong, height: 1))
        topLine.backgroundColor = UIColor(red: 0.89, green: 0.91, blue: 0.94, alpha: 1.0)
        v.addSubview(topLine)

        let label = tenDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        if !label.isEmpty {
            let ribbonW = min(rong * 0.56, max(260, CGFloat(label.count) * 9 + 64))
            let rx = rong - ribbonW
            let p = UIBezierPath()
            p.move(to: CGPoint(x: rx + 22, y: 0))
            p.addLine(to: CGPoint(x: rong, y: 0))
            p.addLine(to: CGPoint(x: rong, y: fh))
            p.addLine(to: CGPoint(x: rx, y: fh))
            p.close()
            let sh = CAShapeLayer()
            sh.path = p.cgPath
            sh.fillColor = UIColor(red: 0.04, green: 0.31, blue: 0.64, alpha: 1.0).cgColor
            v.layer.addSublayer(sh)

            let lbStore = UILabel(frame: CGRect(x: rx + 24, y: 0, width: ribbonW - 32, height: fh))
            lbStore.text = label
            lbStore.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbStore.textColor = .white
            lbStore.textAlignment = .center
            lbStore.adjustsFontSizeToFitWidth = true
            lbStore.minimumScaleFactor = 0.75
            v.addSubview(lbStore)
        }
        return v
    }

    private enum MucBangBento {
        case nhom(NhomHienThiThiDua)
        case dong(stt: Int, dong: DongThiDua, maMau: MauNhomThiDua?)
    }

    private func chiaDeuThanh3BangBento(
        ds: [DongThiDua],
        cacNhom: [NhomHienThiThiDua],
        rongCard: CGFloat,
        cheDo: LoaiCheDoDoanhThu,
        chieuCaoHeaderNhom: CGFloat
    ) -> [[MucBangBento]] {
        guard !ds.isEmpty else { return [[], [], []] }

        // Chưa chia nhóm: tự động chia đều thành 3 bảng
        if cacNhom.isEmpty {
            var ketQua: [[MucBangBento]] = [[], [], []]
            var idx = 0
            for c in 0..<3 {
                let rem = ds.count - idx
                let take = rem > 0 ? Int(ceil(Double(rem) / Double(3 - c))) : 0
                for _ in 0..<take {
                    ketQua[c].append(.dong(stt: idx + 1, dong: ds[idx], maMau: nil))
                    idx += 1
                }
            }
            return ketQua
        }

        func tachNhom(_ nhom: NhomHienThiThiDua, thanh soPhan: Int) -> [NhomHienThiThiDua?] {
            let list = nhom.danhSach
            if soPhan <= 1 || list.count <= 1 {
                var out: [NhomHienThiThiDua?] = [nhom]
                while out.count < soPhan { out.append(nil) }
                return out
            }
            var out: [NhomHienThiThiDua?] = []
            var offset = 0
            for p in 0..<soPhan {
                let rem = list.count - offset
                let take = rem > 0 ? Int(ceil(Double(rem) / Double(soPhan - p))) : 0
                let slice = Array(list[offset..<(offset + take)])
                if !slice.isEmpty {
                    out.append(NhomHienThiThiDua(
                        tieuDe: "\(nhom.tieuDe) (\(p + 1)/\(soPhan))",
                        maMau: nhom.maMau,
                        danhSach: slice,
                        sttBatDau: nhom.sttBatDau + offset
                    ))
                } else {
                    out.append(nil)
                }
                offset += take
            }
            return out
        }

        var buckets: [[NhomHienThiThiDua]] = [[], [], []]
        if cacNhom.count == 1 {
            let parts = tachNhom(cacNhom[0], thanh: 3)
            buckets = parts.map { $0.map { [$0] } ?? [] }
        } else if cacNhom.count == 2 {
            let g0 = cacNhom[0]
            let g1 = cacNhom[1]
            if g0.danhSach.count >= g1.danhSach.count {
                let parts = tachNhom(g0, thanh: 2)
                buckets = [
                    parts[0].map { [$0] } ?? [],
                    parts[1].map { [$0] } ?? [],
                    [g1]
                ]
            } else {
                let parts = tachNhom(g1, thanh: 2)
                buckets = [
                    [g0],
                    parts[0].map { [$0] } ?? [],
                    parts[1].map { [$0] } ?? []
                ]
            }
        } else {
            var weights: [CGFloat] = [0, 0, 0]
            for g in cacNhom {
                let hNhom = chieuCaoHeaderNhom + g.danhSach.reduce(CGFloat(0)) {
                    $0 + tinhChieuCaoDongBangTienDo(dong: $1, rong: rongCard, choXuatAnh: true, cheDo: cheDo)
                }
                var minIdx = 0
                if weights[1] < weights[minIdx] { minIdx = 1 }
                if weights[2] < weights[minIdx] { minIdx = 2 }
                buckets[minIdx].append(g)
                weights[minIdx] += hNhom
            }
        }

        return buckets.map { dsNhom in
            var entries: [MucBangBento] = []
            for g in dsNhom {
                entries.append(.nhom(g))
                for (i, d) in g.danhSach.enumerated() {
                    entries.append(.dong(stt: g.sttBatDau + i, dong: d, maMau: g.maMau))
                }
            }
            return entries
        }
    }

    private func taoCardBangBento(
        frame: CGRect,
        entries: [MucBangBento],
        cheDoDoanhThu: LoaiCheDoDoanhThu,
        dungDK: Bool,
        chieuCaoHeaderCot: CGFloat,
        chieuCaoHeaderNhom: CGFloat
    ) -> UIView {
        let rongCard = frame.width
        let card = UIView(frame: frame)
        card.backgroundColor = .white
        card.layer.cornerRadius = 12
        card.layer.borderWidth = 1.8
        card.layer.borderColor = UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1.0).cgColor // #94A3B8
        card.clipsToBounds = true

        let header = taoDongTieuDeBangTienDo(rong: rongCard, cheDo: cheDoDoanhThu, choXuatAnh: true)
        header.frame = CGRect(x: 0, y: 0, width: rongCard, height: chieuCaoHeaderCot)
        card.addSubview(header)

        if entries.isEmpty {
            let lbTrong = UILabel(frame: CGRect(x: 0, y: chieuCaoHeaderCot, width: rongCard, height: 52))
            lbTrong.text = "Chưa có môn thi đua nào."
            lbTrong.font = .systemFont(ofSize: 13, weight: .medium)
            lbTrong.textColor = .gray
            lbTrong.textAlignment = .center
            card.addSubview(lbTrong)
        } else {
            var yDong = chieuCaoHeaderCot
            for muc in entries {
                switch muc {
                case .nhom(let nhom):
                    let vHdr = taoHeaderNhomView(
                        nhom: nhom,
                        rong: rongCard,
                        chieuCao: chieuCaoHeaderNhom,
                        xemDuKien: dungDK,
                        boGoc: 0,
                        choXuatAnh: true
                    )
                    vHdr.frame = CGRect(x: 0, y: yDong, width: rongCard, height: chieuCaoHeaderNhom)
                    card.addSubview(vHdr)
                    yDong += chieuCaoHeaderNhom
                case .dong(let stt, let dong, let maMau):
                    let caoDong = tinhChieuCaoDongBangTienDo(dong: dong, rong: rongCard, choXuatAnh: true, cheDo: cheDoDoanhThu)
                    let vDong = taoViewDongBangTienDo(
                        stt: stt,
                        dong: dong,
                        rong: rongCard,
                        chieuCao: caoDong,
                        maMauNhom: maMau,
                        choXuatAnh: true,
                        cheDo: cheDoDoanhThu
                    )
                    vDong.frame = CGRect(x: 0, y: yDong, width: rongCard, height: caoDong)
                    card.addSubview(vDong)
                    yDong += caoDong
                }
            }
        }
        return card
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
        let cacNhom = gomNhom(ds)
        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)

        // === KIỂU 3: THANH TIẾN ĐỘ NGANG (3 môn/hàng, đầu thanh là % thực hiện được, ghi rõ % Dự kiến) ===
        if KhoDuLieu.dungChung.caiDat.kieuBoCucXuatAnh == "cot_tien_do" {
            let chieuRongAnh: CGFloat = 1200
            let le: CGFloat = 16
            let rongND: CGFloat = chieuRongAnh - le * 2 // 1168
            let groupHdrH: CGFloat = 42
            let groupPad: CGFloat = 10
            let groupGap: CGFloat = 10
            let cardGap: CGFloat = 10
            let cols = 3
            let cardW: CGFloat = (rongND - groupPad * 2 - cardGap * CGFloat(cols - 1)) / CGFloat(cols) // 376
            let cardH: CGFloat = 92
            let laRT = (cheDoDoanhThu == .realtime)

            let phanDau = taoPhanDauDashboardBaoCao(
                rong: chieuRongAnh,
                le: le,
                ngay: ngay,
                doanhThu: doanhThu,
                danhSach: ds,
                cheDoDoanhThu: cheDoDoanhThu,
                xemDuKien: xemDuKien,
                tenDonVi: tenDonViChan,
                capNhatLuc: capNhatLuc
            )

            let groupsToDraw: [NhomHienThiThiDua] = cacNhom.isEmpty
                ? [NhomHienThiThiDua(
                    tieuDe: laRT ? "DANH SÁCH MÔN THI ĐUA – REALTIME" : "DANH SÁCH MÔN THI ĐUA – LŨY KẾ",
                    maMau: .xanhDuong,
                    danhSach: ds,
                    sttBatDau: 1
                )]
                : cacNhom

            let groupHeights: [CGFloat] = groupsToDraw.map { nhom in
                if nhom.danhSach.isEmpty { return groupHdrH + 66 }
                let rowCount = Int(ceil(Double(nhom.danhSach.count) / Double(cols)))
                let bodyH = groupPad * 2 + CGFloat(rowCount) * cardH + CGFloat(max(0, rowCount - 1)) * cardGap
                return groupHdrH + bodyH
            }
            let tongCaoNhom = groupHeights.reduce(0, +) + CGFloat(max(0, groupsToDraw.count - 1)) * groupGap
            let chieuCaoAnh = phanDau.chieuCao + tongCaoNhom + 16

            let khungBaoCao = UIView(frame: CGRect(x: 0, y: 0, width: chieuRongAnh, height: chieuCaoAnh))
            khungBaoCao.backgroundColor = UIColor(red: 0.875, green: 0.906, blue: 0.949, alpha: 1.0) // #DFE7F2
            khungBaoCao.overrideUserInterfaceStyle = .light
            khungBaoCao.addSubview(phanDau.view)

            var yCur = phanDau.chieuCao
            for (gIdx, nhom) in groupsToDraw.enumerated() {
                let boxH = groupHeights[gIdx]
                let khungNhom = UIView(frame: CGRect(x: le, y: yCur, width: rongND, height: boxH))
                khungNhom.backgroundColor = .white
                khungNhom.layer.cornerRadius = 12
                khungNhom.layer.borderWidth = 1.5
                khungNhom.layer.borderColor = UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1.0).cgColor
                khungNhom.clipsToBounds = true

                let vHdr = taoHeaderNhomView(
                    nhom: nhom,
                    rong: rongND,
                    chieuCao: groupHdrH,
                    xemDuKien: dungDK,
                    boGoc: 0,
                    choXuatAnh: true
                )
                vHdr.frame = CGRect(x: 0, y: 0, width: rongND, height: groupHdrH)
                khungNhom.addSubview(vHdr)

                if nhom.danhSach.isEmpty {
                    let lbTrong = UILabel(frame: CGRect(x: 0, y: groupHdrH, width: rongND, height: 66))
                    lbTrong.text = "Chưa có môn thi đua nào trong nhóm này."
                    lbTrong.font = .systemFont(ofSize: 14, weight: .semibold)
                    lbTrong.textColor = UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1.0)
                    lbTrong.textAlignment = .center
                    khungNhom.addSubview(lbTrong)
                } else {
                    for (idx, dong) in nhom.danhSach.enumerated() {
                        let colIdx = idx % cols
                        let rowIdx = idx / cols
                        let cx = groupPad + CGFloat(colIdx) * (cardW + cardGap)
                        let cy = groupHdrH + groupPad + CGFloat(rowIdx) * (cardH + cardGap)
                        let stt = nhom.sttBatDau + idx
                        let pctHT = dong.phanTramHT
                        let pctDK = dong.phanTramDuBao
                        let isAchActual = dong.daDat || pctHT >= 99.995
                        let isAchCard = dong.daHoanThanhDuBao || isAchActual
                        let isMidActual = !isAchActual && pctHT >= 50
                        let coSao = KhoDuLieu.dungChung.caiDat.coDanhDauSao(khoa: khoaTheoDoi(dong))

                        let the = UIView(frame: CGRect(x: cx, y: cy, width: cardW, height: cardH))
                        the.backgroundColor = isAchCard
                            ? UIColor(red: 0.925, green: 0.992, blue: 0.953, alpha: 1.0) // #ECFDF3
                            : .white
                        the.layer.cornerRadius = 10
                        the.layer.borderWidth = isAchCard ? 1.5 : 1.3
                        the.layer.borderColor = (isAchCard
                            ? UIColor(red: 0.525, green: 0.937, blue: 0.675, alpha: 1.0) // #86EFAC
                            : UIColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 1.0)).cgColor
                        the.clipsToBounds = true

                        let innerPad: CGFloat = 11
                        // Hàng 1: STT + sao + tên môn | % Thực hiện được + dấu tích xanh
                        let pctHTTxt = String(format: "%.1f%%", pctHT).replacingOccurrences(of: ".", with: ",")
                        let lbPctHT = UILabel(frame: CGRect(x: cardW - innerPad - 92, y: 6, width: 92, height: 22))
                        lbPctHT.text = isAchActual ? "✓ \(pctHTTxt)" : pctHTTxt
                        lbPctHT.font = .monospacedDigitSystemFont(ofSize: 17.5, weight: .black)
                        lbPctHT.textAlignment = .right
                        lbPctHT.adjustsFontSizeToFitWidth = true
                        lbPctHT.minimumScaleFactor = 0.78
                        lbPctHT.textColor = isAchActual
                            ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1.0)
                            : isMidActual
                                ? UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1.0)
                                : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0)
                        the.addSubview(lbPctHT)

                        let lbTen = UILabel(frame: CGRect(x: innerPad, y: 6, width: cardW - innerPad * 2 - 96, height: 22))
                        if coSao {
                            let attr = NSMutableAttributedString(
                                string: "\(stt). ",
                                attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .heavy), .foregroundColor: UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0)]
                            )
                            attr.append(NSAttributedString(
                                string: "★ ",
                                attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .heavy), .foregroundColor: UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0)]
                            ))
                            attr.append(NSAttributedString(
                                string: dong.tenNganhHang,
                                attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .heavy), .foregroundColor: UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0)]
                            ))
                            lbTen.attributedText = attr
                        } else {
                            lbTen.text = "\(stt). \(dong.tenNganhHang)"
                            lbTen.font = .systemFont(ofSize: 15, weight: .heavy)
                            lbTen.textColor = UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0)
                        }
                        lbTen.lineBreakMode = .byTruncatingTail
                        the.addSubview(lbTen)

                        // Hàng 2: Thanh tiến độ ngang theo % thực hiện được
                        let barW = cardW - innerPad * 2
                        let barH: CGFloat = 12
                        let track = UIView(frame: CGRect(x: innerPad, y: 31, width: barW, height: barH))
                        track.backgroundColor = isAchActual
                            ? UIColor(red: 0.820, green: 0.980, blue: 0.898, alpha: 1.0)
                            : isMidActual
                                ? UIColor(red: 0.996, green: 0.953, blue: 0.780, alpha: 1.0)
                                : UIColor(red: 0.996, green: 0.886, blue: 0.886, alpha: 1.0)
                        track.layer.cornerRadius = barH / 2.0
                        track.clipsToBounds = true
                        let fillPct = max(0.0, min(100.0, pctHT))
                        if fillPct > 0.4 {
                            let fw = max(10, barW * CGFloat(fillPct / 100.0))
                            let fill = UIView(frame: CGRect(x: 0, y: 0, width: fw, height: barH))
                            fill.backgroundColor = isAchActual
                                ? UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: 1.0)
                                : isMidActual
                                    ? UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1.0)
                                    : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0)
                            fill.layer.cornerRadius = barH / 2.0
                            track.addSubview(fill)
                        }
                        the.addSubview(track)

                        // Hàng 3: Thực hiện / Target | Thừa/thiếu
                        let lbTH = UILabel(frame: CGRect(x: innerPad, y: 47, width: cardW - innerPad * 2 - 90, height: 20))
                        lbTH.text = "Thực hiện: \(dong.thucHien.chuoiSoVN) / \(dong.target.chuoiSoVN)"
                        lbTH.font = .monospacedDigitSystemFont(ofSize: 13.2, weight: .bold)
                        lbTH.textColor = UIColor(red: 0.118, green: 0.161, blue: 0.231, alpha: 1.0)
                        lbTH.adjustsFontSizeToFitWidth = true
                        lbTH.minimumScaleFactor = 0.78
                        the.addSubview(lbTH)

                        let diff = dong.thucHien - dong.target
                        let diffOk = diff >= -0.005
                        let lbDiff = UILabel(frame: CGRect(x: cardW - innerPad - 88, y: 47, width: 88, height: 20))
                        lbDiff.text = diffOk ? "+\(max(0, diff).chuoiSoVN)" : "-\(abs(diff).chuoiSoVN)"
                        lbDiff.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
                        lbDiff.textAlignment = .right
                        lbDiff.textColor = diffOk
                            ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1.0)
                            : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0)
                        lbDiff.adjustsFontSizeToFitWidth = true
                        lbDiff.minimumScaleFactor = 0.75
                        the.addSubview(lbDiff)

                        // Hàng 4: Ghi rõ % Dự kiến | Thừa thiếu lũy kế (Realtime, không gắn chữ tr)
                        let dkColor: UIColor = pctDK >= 99.995
                            ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1.0)
                            : pctDK >= 50
                                ? UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1.0)
                                : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0)
                        let lkWidth: CGFloat = 212
                        let dkWidth: CGFloat = laRT ? (cardW - innerPad * 2 - lkWidth - 6) : (cardW - innerPad * 2)
                        let lbDK = UILabel(frame: CGRect(x: innerPad, y: 68, width: dkWidth, height: 20))
                        lbDK.text = laRT
                            ? "Dự kiến: \(Int(round(pctDK)))%\(dong.daHoanThanhDuBao ? " ✓" : "")"
                            : "Dự kiến cuối tháng: \(Int(round(pctDK)))%\(dong.daHoanThanhDuBao ? " ✓" : "")"
                        lbDK.font = .monospacedDigitSystemFont(ofSize: laRT ? 12.4 : 13.2, weight: .heavy)
                        lbDK.textColor = dkColor
                        lbDK.adjustsFontSizeToFitWidth = true
                        lbDK.minimumScaleFactor = 0.72
                        the.addSubview(lbDK)

                        if laRT, let ttLK = thuaThieuLuyKeSauRealtime(cho: dong) {
                            let okLK = ttLK >= -0.005
                            let lbLK = UILabel(frame: CGRect(x: cardW - innerPad - lkWidth, y: 68, width: lkWidth, height: 20))
                            lbLK.text = okLK ? "Thừa thiếu lũy kế: +\(max(0, ttLK).chuoiSoVN)" : "Thừa thiếu lũy kế: -\(abs(ttLK).chuoiSoVN)"
                            lbLK.font = .monospacedDigitSystemFont(ofSize: 12.4, weight: .heavy)
                            lbLK.textAlignment = .right
                            lbLK.textColor = okLK
                                ? UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1.0)
                                : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0)
                            lbLK.adjustsFontSizeToFitWidth = true
                            lbLK.minimumScaleFactor = 0.68
                            the.addSubview(lbLK)
                        }

                        khungNhom.addSubview(the)
                    }
                }

                khungBaoCao.addSubview(khungNhom)
                yCur += boxH + groupGap
            }

            return khungBaoCao.ketXuatAnhChuanSang(scale: 2.0)
        }

        // === KIỂU 2: LƯỚI 2×2 (Trên-Trái: Doanh thu & NV | Trên-Phải: Bảng 1 | Dưới-Trái: Bảng 2 | Dưới-Phải: Bảng 3) ===
        if KhoDuLieu.dungChung.caiDat.kieuBoCucXuatAnh == "luoi_2x2" {
            let chieuRongAnh: CGFloat = 1980
            let le: CGFloat = 18
            let gap: CGFloat = 16
            let cardW: CGFloat = (chieuRongAnh - le * 2 - gap) / 2.0 // 964
            let chieuCaoHeaderCot: CGFloat = 50
            let chieuCaoHeaderNhom: CGFloat = 42

            let ngayStr = TienIchNgay.hienThiNgay.string(from: ngay)
            let gioCapNhat: String = {
                let s = capNhatLuc.trimmingCharacters(in: .whitespacesAndNewlines)
                if let r = s.range(of: #"\d{2}:\d{2}"#, options: .regularExpression) { return String(s[r]) }
                return s.isEmpty ? "—" : s
            }()
            let banner = taoBannerDauBaoCao(
                rong: chieuRongAnh,
                laRT: cheDoDoanhThu == .realtime,
                tenDonVi: tenDonViChan,
                ngayStr: ngayStr,
                gioCapNhat: gioCapNhat
            )

            let phanDauCard = taoPhanDauDashboardBaoCao(
                rong: cardW,
                le: 12,
                ngay: ngay,
                doanhThu: doanhThu,
                danhSach: ds,
                cheDoDoanhThu: cheDoDoanhThu,
                xemDuKien: xemDuKien,
                tenDonVi: tenDonViChan,
                capNhatLuc: capNhatLuc,
                boQuaBanner: true
            )

            let baBang = chiaDeuThanh3BangBento(
                ds: ds,
                cacNhom: cacNhom,
                rongCard: cardW,
                cheDo: cheDoDoanhThu,
                chieuCaoHeaderNhom: chieuCaoHeaderNhom
            )
            func doCaoCard(_ entries: [MucBangBento]) -> CGFloat {
                if entries.isEmpty { return chieuCaoHeaderCot + 56 }
                let bodyH = entries.reduce(CGFloat(0)) { acc, muc in
                    switch muc {
                    case .nhom: return acc + chieuCaoHeaderNhom
                    case .dong(_, let d, _):
                        return acc + tinhChieuCaoDongBangTienDo(dong: d, rong: cardW, choXuatAnh: true, cheDo: cheDoDoanhThu)
                    }
                }
                return chieuCaoHeaderCot + bodyH
            }

            let row1Y: CGFloat = banner.frame.height + 14
            let row1H: CGFloat = max(phanDauCard.chieuCao + 8, doCaoCard(baBang[0]))
            let row2Y: CGFloat = row1Y + row1H + gap
            let row2H: CGFloat = max(doCaoCard(baBang[1]), doCaoCard(baBang[2]))
            let chieuCaoAnh: CGFloat = row2Y + row2H + 18

            let khungBaoCao = UIView(frame: CGRect(x: 0, y: 0, width: chieuRongAnh, height: chieuCaoAnh))
            khungBaoCao.backgroundColor = UIColor(red: 0.875, green: 0.906, blue: 0.949, alpha: 1.0) // #DFE7F2
            khungBaoCao.overrideUserInterfaceStyle = .light
            khungBaoCao.addSubview(banner)

            // Góc trên trái: khung trắng chứa Doanh thu, Quỹ giờ, Nhân viên & Tổng hợp thi đua
            let cardTopLeft = UIView(frame: CGRect(x: le, y: row1Y, width: cardW, height: row1H))
            cardTopLeft.backgroundColor = .white
            cardTopLeft.layer.cornerRadius = 12
            cardTopLeft.layer.borderWidth = 1.8
            cardTopLeft.layer.borderColor = UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1.0).cgColor
            cardTopLeft.clipsToBounds = true
            phanDauCard.view.frame = CGRect(x: 0, y: 0, width: cardW, height: phanDauCard.chieuCao)
            cardTopLeft.addSubview(phanDauCard.view)
            khungBaoCao.addSubview(cardTopLeft)

            // Góc trên phải: Bảng 1
            khungBaoCao.addSubview(taoCardBangBento(
                frame: CGRect(x: le + cardW + gap, y: row1Y, width: cardW, height: row1H),
                entries: baBang[0],
                cheDoDoanhThu: cheDoDoanhThu,
                dungDK: dungDK,
                chieuCaoHeaderCot: chieuCaoHeaderCot,
                chieuCaoHeaderNhom: chieuCaoHeaderNhom
            ))

            // Góc dưới trái: Bảng 2
            khungBaoCao.addSubview(taoCardBangBento(
                frame: CGRect(x: le, y: row2Y, width: cardW, height: row2H),
                entries: baBang[1],
                cheDoDoanhThu: cheDoDoanhThu,
                dungDK: dungDK,
                chieuCaoHeaderCot: chieuCaoHeaderCot,
                chieuCaoHeaderNhom: chieuCaoHeaderNhom
            ))

            // Góc dưới phải: Bảng 3
            khungBaoCao.addSubview(taoCardBangBento(
                frame: CGRect(x: le + cardW + gap, y: row2Y, width: cardW, height: row2H),
                entries: baBang[2],
                cheDoDoanhThu: cheDoDoanhThu,
                dungDK: dungDK,
                chieuCaoHeaderCot: chieuCaoHeaderCot,
                chieuCaoHeaderNhom: chieuCaoHeaderNhom
            ))

            return khungBaoCao.ketXuatAnhChuanSang(scale: 2.0)
        }

        // === KIỂU 1: ẢNH DỌC 1 CỘT TRUYỀN THỐNG ===
        let le: CGFloat = 16
        let rongBang = rongBangTienDoXuatAnh
        let chieuRongAnh = rongBang + le * 2
        let chieuCaoHeaderCot: CGFloat = 54
        let chieuCaoHeaderNhom: CGFloat = 46

        let tongCaoCacDong: CGFloat
        if ds.isEmpty {
            tongCaoCacDong = 56
        } else if cacNhom.isEmpty {
            tongCaoCacDong = ds.reduce(CGFloat(0)) { $0 + tinhChieuCaoDongBangTienDo(dong: $1, rong: rongBang, choXuatAnh: true, cheDo: cheDoDoanhThu) }
        } else {
            tongCaoCacDong = cacNhom.reduce(CGFloat(0)) { tong, nhom in
                let caoMon = nhom.danhSach.reduce(CGFloat(0)) { $0 + tinhChieuCaoDongBangTienDo(dong: $1, rong: rongBang, choXuatAnh: true, cheDo: cheDoDoanhThu) }
                return tong + chieuCaoHeaderNhom + caoMon
            }
        }

        let phanDau = taoPhanDauDashboardBaoCao(
            rong: chieuRongAnh,
            le: le,
            ngay: ngay,
            doanhThu: doanhThu,
            danhSach: ds,
            cheDoDoanhThu: cheDoDoanhThu,
            xemDuKien: xemDuKien,
            tenDonVi: tenDonViChan,
            capNhatLuc: capNhatLuc
        )
        let chieuCaoAnh = phanDau.chieuCao + chieuCaoHeaderCot + tongCaoCacDong + 18

        let khungBaoCao = UIView(frame: CGRect(x: 0, y: 0, width: chieuRongAnh, height: chieuCaoAnh))
        khungBaoCao.backgroundColor = UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0)
        khungBaoCao.overrideUserInterfaceStyle = .light
        khungBaoCao.addSubview(phanDau.view)

        let yHienTai = phanDau.chieuCao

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
                let caoDong = tinhChieuCaoDongBangTienDo(dong: dong, rong: rongBang, choXuatAnh: true, cheDo: cheDoDoanhThu)
                let vDong = taoViewDongBangTienDo(stt: i + 1, dong: dong, rong: rongBang, chieuCao: caoDong, maMauNhom: nil, choXuatAnh: true, cheDo: cheDoDoanhThu)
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
                    let caoDong = tinhChieuCaoDongBangTienDo(dong: dong, rong: rongBang, choXuatAnh: true, cheDo: cheDoDoanhThu)
                    let vDong = taoViewDongBangTienDo(
                        stt: nhom.sttBatDau + i,
                        dong: dong,
                        rong: rongBang,
                        chieuCao: caoDong,
                        maMauNhom: nhom.maMau,
                        choXuatAnh: true,
                        cheDo: cheDoDoanhThu
                    )
                    vDong.frame = CGRect(x: 0, y: yDong, width: rongBang, height: caoDong)
                    khungBang.addSubview(vDong)
                    yDong += caoDong
                }
            }
        }

        return khungBaoCao.ketXuatAnhChuanSang(scale: 3.0)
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
        // Khi xuất ảnh Realtime (dù màn hình chính đang ở tab Lũy kế), luôn nạp bảng chênh lệch Lũy kế cho ngày đó để cột "Thừa thiếu lũy kế" hiển thị đầy đủ
        let bangLuyKeCu = bangChenhLechLuyKe
        defer { bangChenhLechLuyKe = bangLuyKeCu }
        if cheDoDoanhThu == .realtime {
            var dsLK = KhoDuLieu.dungChung.duLieu(cho: ngay).danhSachThiDua
            if dsLK.isEmpty {
                let cal = Calendar.current
                for offset in 1...5 {
                    if let ngayTruoc = cal.date(byAdding: .day, value: -offset, to: ngay) {
                        let c = KhoDuLieu.dungChung.duLieu(cho: ngayTruoc).danhSachThiDua
                        if !c.isEmpty { dsLK = c; break }
                    }
                }
            }
            napBangChenhLechLuyKe(tu: dsLK)
        }
        let dsXuat = danhSach.map { locVaSapXep($0, xemDuKien: xemDK, cheDoLoc: cheDoDoanhThu) }
            ?? locVaSapXep(danhSachGoc, xemDuKien: xemDK, cheDoLoc: cheDoDoanhThu)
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
        let chieuRongAnh = tongChieuRongBang + le * 2
        let rongNoiDung = chieuRongAnh - le * 2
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

        let tenDonViChan = thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? KhoDuLieu.dungChung.tenDonViHienThi()
            : thongTinDonVi.trimmingCharacters(in: .whitespacesAndNewlines)
        let phanDau = taoPhanDauDashboardBaoCao(
            rong: chieuRongAnh,
            le: le,
            ngay: ngay,
            doanhThu: doanhThu,
            danhSach: ds,
            cheDoDoanhThu: cheDoDoanhThu,
            xemDuKien: xemDuKien,
            tenDonVi: tenDonViChan,
            capNhatLuc: capNhatLuc
        )
        let caoFooter: CGFloat = 38
        let chieuCaoAnh = phanDau.chieuCao + chieuCaoHeaderCot + tongCaoCacDong + 14 + caoFooter

        let khungBaoCao = UIView(frame: CGRect(x: 0, y: 0, width: chieuRongAnh, height: chieuCaoAnh))
        khungBaoCao.backgroundColor = UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0)
        khungBaoCao.overrideUserInterfaceStyle = .light
        khungBaoCao.addSubview(phanDau.view)

        let yHienTai = phanDau.chieuCao

        let khungBang = UIView(frame: CGRect(
            x: le,
            y: yHienTai,
            width: tongChieuRongBang,
            height: chieuCaoHeaderCot + tongCaoCacDong
        ))
        khungBang.layer.borderWidth = 1
        khungBang.layer.borderColor = UIColor.systemGray4.cgColor
        khungBang.layer.cornerRadius = 8
        khungBang.clipsToBounds = true
        khungBaoCao.addSubview(khungBang)

        let header = taoDongTieuDeCot(cheDo: cheDoDoanhThu, xemDuKien: xemDuKien, choXuatAnh: true)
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

        return khungBaoCao.ketXuatAnhChuanSang(scale: 3.0)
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
        let rongO: CGFloat = 330
        let rongAnh = max(780, le * 2 + CGFloat(soCot) * rongO + CGFloat(soCot - 1) * khoangCachO)
        let rongNoiDung = rongAnh - le * 2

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
        let phanDau = taoPhanDauDashboardBaoCao(
            rong: rongAnh,
            le: le,
            ngay: ngay,
            doanhThu: doanhThu,
            danhSach: ds,
            cheDoDoanhThu: cheDoDoanhThu,
            xemDuKien: xemDuKien,
            tenDonVi: tenDonViChan,
            capNhatLuc: capNhatLuc
        )
        let caoFooter: CGFloat = 38
        let caoAnh = phanDau.chieuCao + caoLuoi + 14 + caoFooter

        let khung = UIView(frame: CGRect(x: 0, y: 0, width: rongAnh, height: caoAnh))
        khung.backgroundColor = UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0)
        khung.overrideUserInterfaceStyle = .light
        khung.addSubview(phanDau.view)

        let yHienTai: CGFloat = phanDau.chieuCao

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
