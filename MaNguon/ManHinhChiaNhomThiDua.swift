import UIKit

/// Màn hình chia nhóm môn thi đua (áp dụng chung cho cả Lũy kế, Realtime và Xuất ảnh).
final class ManHinhChiaNhomThiDua: UIViewController {
    struct MucMon {
        let khoa: String
        let ten: String
    }

    var khiThayDoi: (() -> Void)?

    private let cacMon: [MucMon]
    private let banDoLoaiMon: [String: LoaiChiTieuThiDua]
    private var dsNhom: [NhomMonThiDua]
    private var banDoNhom: [String: String]
    private var tapMonSao: Set<String>
    private var batTheoNhom: Bool
    private var boLocNhomID: String? = nil // nil = Tất cả, "__SAO__" = Đánh dấu ★, "__CHUA_GAN__" = Chưa gán, else nhom.id

    private let nhanMoTa = UILabel()
    private let congTacTheoNhom = UISwitch()
    private let nganNoiDung = UIStackView()
    private let cuon = UIScrollView()

    init(cacMon: [MucMon]) {
        self.cacMon = cacMon
        var mapLoai: [String: LoaiChiTieuThiDua] = [:]
        for m in KhoDuLieu.dungChung.danhSachMonThiDuaCoSan() {
            mapLoai[m.khoaMon] = m.loaiChiTieu
        }
        self.banDoLoaiMon = mapLoai
        let cd = KhoDuLieu.dungChung.caiDat
        self.dsNhom = cd.nhomMonThiDua.isEmpty ? NhomMonThiDua.macDinh : cd.nhomMonThiDua
        self.banDoNhom = cd.phanNhomMonThiDua
        self.tapMonSao = Set(cd.monThiDuaDanhDauSao)
        self.batTheoNhom = cd.batHienThiTheoNhomThiDua
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
    }

    required init?(coder: NSCoder) {
        fatalError("Khong ho tro coder")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.14)

        let khung = UIView()
        khung.backgroundColor = BangMauBCTD.laToiNeon ? BangMauBCTD.nenMenuToi : UIColor(red: 0.05, green: 0.17, blue: 0.42, alpha: 1.0)
        khung.layer.cornerRadius = 18
        khung.layer.borderWidth = 2.2
        khung.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        khung.clipsToBounds = true
        khung.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khung)

        let vachTrai = UIView()
        vachTrai.backgroundColor = BangMauBCTD.vangSang
        vachTrai.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(vachTrai)

        let tieuDe = UILabel()
        tieuDe.text = "📂 CHIA NHÓM MÔN THI ĐUA"
        tieuDe.font = .systemFont(ofSize: 15, weight: .heavy)
        tieuDe.textColor = BangMauBCTD.vangSang
        tieuDe.numberOfLines = 0

        let nutXong = taoNutHeader("Xong", nen: BangMauBCTD.vangSang, mauChu: BangMauBCTD.chuTrenNenVang)
        nutXong.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        nutXong.setContentHuggingPriority(.required, for: .horizontal)

        let hangDau = UIStackView(arrangedSubviews: [tieuDe, nutXong])
        hangDau.axis = .horizontal
        hangDau.spacing = 8
        hangDau.alignment = .center

        nhanMoTa.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanMoTa.textColor = .white
        nhanMoTa.numberOfLines = 0

        // Hàng công tắc bật/tắt hiển thị theo nhóm
        let nhanCongTac = UILabel()
        nhanCongTac.text = "Hiển thị & xuất ảnh theo nhóm (Lũy kế + Realtime)"
        nhanCongTac.font = .systemFont(ofSize: 12, weight: .bold)
        nhanCongTac.textColor = .white
        nhanCongTac.numberOfLines = 0
        nhanCongTac.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        congTacTheoNhom.isOn = batTheoNhom
        congTacTheoNhom.onTintColor = UIColor(red: 0.98, green: 0.80, blue: 0.08, alpha: 1.0)
        congTacTheoNhom.addTarget(self, action: #selector(doiCongTacTheoNhom), for: .valueChanged)
        congTacTheoNhom.setContentHuggingPriority(.required, for: .horizontal)
        congTacTheoNhom.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hangCongTac = UIStackView(arrangedSubviews: [nhanCongTac, congTacTheoNhom])
        hangCongTac.axis = .horizontal
        hangCongTac.spacing = 8
        hangCongTac.alignment = .center

        // Hàng nút nhanh: Quản lý nhóm (Thêm / Sửa / Xóa) / Tự chia / Xóa gán
        let nutThemNhom = taoNutHeader("+ Thêm nhóm", nen: BangMauBCTD.vangSang, mauChu: BangMauBCTD.chuTrenNenVang)
        nutThemNhom.addAction(UIAction { [weak self] _ in self?.moMenuQuanLyNhom(nguon: nutThemNhom) }, for: .touchUpInside)

        let nutTuChia = taoNutHeader("✨ Tự chia", nen: .white, mauChu: BangMauBCTD.xanhChuDaoDam)
        nutTuChia.addAction(UIAction { [weak self] _ in self?.tuDongChiaNhom() }, for: .touchUpInside)

        let nutXoaGan = taoNutHeader("🗑 Xóa gán", nen: UIColor.white.withAlphaComponent(0.16), mauChu: .white)
        nutXoaGan.addAction(UIAction { [weak self] _ in self?.xacNhanXoaPhanNhom() }, for: .touchUpInside)

        let hangNutNhanh = UIStackView(arrangedSubviews: [nutThemNhom, nutTuChia, nutXoaGan])
        hangNutNhanh.axis = .horizontal
        hangNutNhanh.spacing = 6
        hangNutNhanh.distribution = .fillEqually

        // Khung danh sách cuộn
        let khungDanhSach = UIView()
        khungDanhSach.backgroundColor = BangMauBCTD.nenTrang
        khungDanhSach.layer.cornerRadius = 12
        khungDanhSach.layer.borderWidth = 1.6
        khungDanhSach.layer.borderColor = BangMauBCTD.vangSang.cgColor
        khungDanhSach.clipsToBounds = true

        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        khungDanhSach.addSubview(cuon)

        nganNoiDung.axis = .vertical
        nganNoiDung.spacing = 10
        nganNoiDung.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(nganNoiDung)

        [hangDau, nhanMoTa, hangCongTac, hangNutNhanh, khungDanhSach].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            khung.addSubview($0)
        }

        NSLayoutConstraint.activate([
            khung.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            khung.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            khung.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            khung.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),

            vachTrai.topAnchor.constraint(equalTo: khung.topAnchor),
            vachTrai.bottomAnchor.constraint(equalTo: khung.bottomAnchor),
            vachTrai.leadingAnchor.constraint(equalTo: khung.leadingAnchor),
            vachTrai.widthAnchor.constraint(equalToConstant: 5),

            hangDau.topAnchor.constraint(equalTo: khung.topAnchor, constant: 12),
            hangDau.leadingAnchor.constraint(equalTo: vachTrai.trailingAnchor, constant: 12),
            hangDau.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -12),

            nhanMoTa.topAnchor.constraint(equalTo: hangDau.bottomAnchor, constant: 4),
            nhanMoTa.leadingAnchor.constraint(equalTo: vachTrai.trailingAnchor, constant: 12),
            nhanMoTa.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -12),

            hangCongTac.topAnchor.constraint(equalTo: nhanMoTa.bottomAnchor, constant: 8),
            hangCongTac.leadingAnchor.constraint(equalTo: vachTrai.trailingAnchor, constant: 12),
            hangCongTac.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -12),

            hangNutNhanh.topAnchor.constraint(equalTo: hangCongTac.bottomAnchor, constant: 8),
            hangNutNhanh.leadingAnchor.constraint(equalTo: vachTrai.trailingAnchor, constant: 12),
            hangNutNhanh.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -12),

            khungDanhSach.topAnchor.constraint(equalTo: hangNutNhanh.bottomAnchor, constant: 10),
            khungDanhSach.leadingAnchor.constraint(equalTo: vachTrai.trailingAnchor, constant: 10),
            khungDanhSach.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -10),
            khungDanhSach.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -10),

            cuon.topAnchor.constraint(equalTo: khungDanhSach.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: khungDanhSach.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: khungDanhSach.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: khungDanhSach.bottomAnchor),

            nganNoiDung.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 10),
            nganNoiDung.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 10),
            nganNoiDung.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -10),
            nganNoiDung.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -14)
        ])

        veLaiNoiDung()
    }

    private func taoNutHeader(_ tieuDe: String, nen: UIColor, mauChu: UIColor) -> UIButton {
        let nut = UIButton(type: .system)
        nut.setTitle(tieuDe, for: .normal)
        nut.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nut.titleLabel?.numberOfLines = 1
        nut.titleLabel?.adjustsFontSizeToFitWidth = true
        nut.titleLabel?.minimumScaleFactor = 0.8
        nut.backgroundColor = nen
        nut.setTitleColor(mauChu, for: .normal)
        nut.layer.cornerRadius = 9
        nut.layer.borderWidth = 1.2
        nut.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        return nut
    }

    private func luuVaThongBao() {
        var cd = KhoDuLieu.dungChung.caiDat
        cd.nhomMonThiDua = dsNhom
        cd.phanNhomMonThiDua = banDoNhom
        cd.monThiDuaDanhDauSao = Array(tapMonSao).sorted()
        cd.batHienThiTheoNhomThiDua = batTheoNhom
        KhoDuLieu.dungChung.luuCaiDat(cd)
        NotificationCenter.default.post(name: .yeuCauTaoLaiAnhBaoCaoBot, object: nil)
        NotificationCenter.default.post(name: .duLieuDMXDaDongBo, object: nil)
        khiThayDoi?()
    }

    @objc private func doiCongTacTheoNhom() {
        batTheoNhom = congTacTheoNhom.isOn
        luuVaThongBao()
        capNhatMoTa()
    }

    private func capNhatMoTa() {
        let tapHopLe = Set(dsNhom.map(\.id))
        let soDaGan = cacMon.filter { mon in
            guard let id = banDoNhom[mon.khoa] else { return false }
            return tapHopLe.contains(id)
        }.count
        let soSao = cacMon.filter { tapMonSao.contains($0.khoa) }.count
        let trangThai = batTheoNhom ? "Đang bật chia nhóm" : "Đang tắt chia nhóm"
        let chuoiSao = soSao > 0 ? " • ★ \(soSao) nổi bật" : ""
        nhanMoTa.text = "\(trangThai) • \(dsNhom.count) nhóm • Đã gán \(soDaGan)/\(cacMon.count) môn\(chuoiSao)"
    }

    private func veLaiNoiDung() {
        capNhatMoTa()
        nganNoiDung.arrangedSubviews.forEach {
            nganNoiDung.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        // Phần 1: Quản lý các nhóm
        let tieuDeNhom = taoTieuDePhan("1. CÁC NHÓM HIỂN THỊ (THỨ TỰ TỪ TRÊN XUỐNG)")
        nganNoiDung.addArrangedSubview(tieuDeNhom)

        let tapKhoaMon = Set(cacMon.map(\.khoa))
        for (idx, nhom) in dsNhom.enumerated() {
            let soMonTrongNhom = banDoNhom.filter { tapKhoaMon.contains($0.key) && $0.value == nhom.id }.count
            nganNoiDung.addArrangedSubview(taoTheNhom(nhom: nhom, viTri: idx, soMon: soMonTrongNhom))
        }

        // Phần 2: Lọc & Gán môn vào nhóm
        let tieuDeMon = taoTieuDePhan("2. CHẠM ĐỂ GÁN NHÓM CHO TỪNG MÔN (\(cacMon.count) MÔN)")
        nganNoiDung.addArrangedSubview(tieuDeMon)

        // Thanh lọc nhanh theo nhóm
        nganNoiDung.addArrangedSubview(taoThanhLocNhom())

        if cacMon.isEmpty {
            let lbTrong = UILabel()
            lbTrong.text = "Chưa có môn thi đua nào. Hãy quét bảng thi đua Lũy kế hoặc Realtime trước để gán nhóm."
            lbTrong.font = .systemFont(ofSize: 13, weight: .medium)
            lbTrong.textColor = BangMauBCTD.chuPhu
            lbTrong.numberOfLines = 0
            lbTrong.textAlignment = .center
            nganNoiDung.addArrangedSubview(lbTrong)
            return
        }

        let tapIDNhom = Set(dsNhom.map(\.id))
        let monHienThi = cacMon.filter { mon in
            guard let loc = boLocNhomID else { return true }
            let idGan = banDoNhom[mon.khoa]
            if loc == "__SAO__" {
                return tapMonSao.contains(mon.khoa)
            }
            if loc == "__CHUA_GAN__" {
                return idGan == nil || !tapIDNhom.contains(idGan!)
            }
            return idGan == loc
        }

        if monHienThi.isEmpty {
            let lbTrongLoc = UILabel()
            lbTrongLoc.text = "Không có môn nào trong bộ lọc này."
            lbTrongLoc.font = .systemFont(ofSize: 12.5, weight: .medium)
            lbTrongLoc.textColor = BangMauBCTD.chuMo
            lbTrongLoc.textAlignment = .center
            nganNoiDung.addArrangedSubview(lbTrongLoc)
        } else {
            for mon in monHienThi {
                nganNoiDung.addArrangedSubview(taoTheGanMon(mon: mon))
            }
        }
    }

    private func taoTieuDePhan(_ text: String) -> UILabel {
        let lb = UILabel()
        lb.text = text
        lb.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lb.textColor = BangMauBCTD.chuPhu
        lb.numberOfLines = 0
        return lb
    }

    private func taoTheNhom(nhom: NhomMonThiDua, viTri: Int, soMon: Int) -> UIView {
        let card = UIView()
        card.backgroundColor = nhom.maMau.mauNenDong(choXuatAnh: false)
        card.layer.cornerRadius = 10
        card.layer.borderWidth = 1.2
        card.layer.borderColor = nhom.maMau.mauVien(choXuatAnh: false).cgColor
        card.clipsToBounds = true

        let vachMau = UIView()
        vachMau.backgroundColor = nhom.maMau.mauHeader(choXuatAnh: false)
        vachMau.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vachMau)

        let lbTen = UILabel()
        lbTen.text = "\(nhom.ten) (\(soMon) môn)"
        lbTen.font = .systemFont(ofSize: 12, weight: .bold)
        lbTen.textColor = BangMauBCTD.chuChinh
        lbTen.numberOfLines = 0
        lbTen.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        lbTen.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let nutLen = taoNutNho("↑", enabled: viTri > 0) { [weak self] in
            guard let self, viTri > 0 else { return }
            self.dsNhom.swapAt(viTri, viTri - 1)
            self.luuVaThongBao()
            self.veLaiNoiDung()
        }
        let nutXuong = taoNutNho("↓", enabled: viTri < dsNhom.count - 1) { [weak self] in
            guard let self, viTri < self.dsNhom.count - 1 else { return }
            self.dsNhom.swapAt(viTri, viTri + 1)
            self.luuVaThongBao()
            self.veLaiNoiDung()
        }
        let nutSua = taoNutNho("✏️", enabled: true) { [weak self] in
            self?.moHopSuaNhom(nhom)
        }
        let nutXoa = taoNutNho("🗑", enabled: true) { [weak self] in
            self?.xacNhanXoaNhom(nhom)
        }

        let cumNut = UIStackView(arrangedSubviews: [nutLen, nutXuong, nutSua, nutXoa])
        cumNut.axis = .horizontal
        cumNut.spacing = 4
        cumNut.distribution = .fillEqually
        cumNut.setContentHuggingPriority(.required, for: .horizontal)
        cumNut.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hang = UIStackView(arrangedSubviews: [lbTen, cumNut])
        hang.axis = .horizontal
        hang.spacing = 8
        hang.alignment = .center
        hang.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(hang)

        NSLayoutConstraint.activate([
            vachMau.topAnchor.constraint(equalTo: card.topAnchor),
            vachMau.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            vachMau.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            vachMau.widthAnchor.constraint(equalToConstant: 6),

            hang.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            hang.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
            hang.leadingAnchor.constraint(equalTo: vachMau.trailingAnchor, constant: 10),
            hang.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8)
        ])
        return card
    }

    private func taoNutNho(_ title: String, enabled: Bool, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        b.setTitleColor(enabled ? BangMauBCTD.chuChinh : BangMauBCTD.chuMo.withAlphaComponent(0.35), for: .normal)
        b.backgroundColor = BangMauBCTD.nenThe
        b.layer.cornerRadius = 7
        b.layer.borderWidth = 0.8
        b.layer.borderColor = BangMauBCTD.vienThe.cgColor
        b.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            b.widthAnchor.constraint(equalToConstant: 28),
            b.heightAnchor.constraint(equalToConstant: 28)
        ])
        b.isEnabled = enabled
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func taoThanhLocNhom() -> UIView {
        let cuonLoc = UIScrollView()
        cuonLoc.showsHorizontalScrollIndicator = false
        cuonLoc.heightAnchor.constraint(equalToConstant: 32).isActive = true

        let hang = UIStackView()
        hang.axis = .horizontal
        hang.spacing = 6
        hang.translatesAutoresizingMaskIntoConstraints = false
        cuonLoc.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: cuonLoc.contentLayoutGuide.topAnchor),
            hang.bottomAnchor.constraint(equalTo: cuonLoc.contentLayoutGuide.bottomAnchor),
            hang.leadingAnchor.constraint(equalTo: cuonLoc.contentLayoutGuide.leadingAnchor),
            hang.trailingAnchor.constraint(equalTo: cuonLoc.contentLayoutGuide.trailingAnchor),
            hang.heightAnchor.constraint(equalTo: cuonLoc.frameLayoutGuide.heightAnchor)
        ])

        let tapIDNhom = Set(dsNhom.map(\.id))
        let soChuaGan = cacMon.filter { mon in
            guard let id = banDoNhom[mon.khoa] else { return true }
            return !tapIDNhom.contains(id)
        }.count

        hang.addArrangedSubview(taoChipLoc(
            tieuDe: "Tất cả (\(cacMon.count))",
            dangChon: boLocNhomID == nil,
            mauNen: BangMauBCTD.xanhChuDao
        ) { [weak self] in
            self?.boLocNhomID = nil
            self?.veLaiNoiDung()
        })

        let soSao = cacMon.filter { tapMonSao.contains($0.khoa) }.count
        hang.addArrangedSubview(taoChipLoc(
            tieuDe: "★ Nổi bật (\(soSao))",
            dangChon: boLocNhomID == "__SAO__",
            mauNen: UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
        ) { [weak self] in
            self?.boLocNhomID = "__SAO__"
            self?.veLaiNoiDung()
        })

        hang.addArrangedSubview(taoChipLoc(
            tieuDe: "Chưa gán (\(soChuaGan))",
            dangChon: boLocNhomID == "__CHUA_GAN__",
            mauNen: MauNhomThiDua.xam.mauHeader(choXuatAnh: false)
        ) { [weak self] in
            self?.boLocNhomID = "__CHUA_GAN__"
            self?.veLaiNoiDung()
        })

        for nhom in dsNhom {
            let dem = cacMon.filter { banDoNhom[$0.khoa] == nhom.id }.count
            hang.addArrangedSubview(taoChipLoc(
                tieuDe: "\(tenNganNhom(nhom.ten)) (\(dem))",
                dangChon: boLocNhomID == nhom.id,
                mauNen: nhom.maMau.mauHeader(choXuatAnh: false)
            ) { [weak self] in
                self?.boLocNhomID = nhom.id
                self?.veLaiNoiDung()
            })
        }
        return cuonLoc
    }

    private func taoChipLoc(tieuDe: String, dangChon: Bool, mauNen: UIColor, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(tieuDe, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        b.backgroundColor = dangChon ? mauNen : BangMauBCTD.nenThe
        b.setTitleColor(dangChon ? .white : BangMauBCTD.chuChinh, for: .normal)
        b.layer.cornerRadius = 14
        b.layer.borderWidth = 1
        b.layer.borderColor = (dangChon ? mauNen : BangMauBCTD.vienThe).cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func tenNganNhom(_ ten: String) -> String {
        let sach = ten.replacingOccurrences(of: "NHÓM ", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let r = sach.range(of: "–") ?? sach.range(of: "-") {
            let dau = sach[..<r.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            if dau.count >= 2 && dau.count <= 14 { return dau }
        }
        return sach.count > 16 ? String(sach.prefix(15)) + "…" : sach
    }

    private func taoTheGanMon(mon: MucMon) -> UIView {
        let nhomHienTai = banDoNhom[mon.khoa].flatMap { id in dsNhom.first(where: { $0.id == id }) }

        let card = UIView()
        card.backgroundColor = nhomHienTai?.maMau.mauNenDong(choXuatAnh: false) ?? BangMauBCTD.nenThe
        card.layer.cornerRadius = 10
        card.layer.borderWidth = 1
        card.layer.borderColor = (nhomHienTai?.maMau.mauVien(choXuatAnh: false) ?? BangMauBCTD.vienThe).cgColor
        card.clipsToBounds = true

        let dangSao = tapMonSao.contains(mon.khoa)
        let lbTen = UILabel()
        lbTen.text = dangSao ? "★ \(mon.ten)" : mon.ten
        lbTen.font = .systemFont(ofSize: 13.5, weight: .bold)
        lbTen.textColor = dangSao ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.chuChinh
        lbTen.numberOfLines = 0

        let nutSao = UIButton(type: .system)
        nutSao.setTitle(dangSao ? "★ Nổi bật" : "☆ Đánh dấu *", for: .normal)
        nutSao.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutSao.backgroundColor = dangSao
            ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
            : BangMauBCTD.nenThePhu
        nutSao.setTitleColor(dangSao ? .white : BangMauBCTD.chuPhu, for: .normal)
        nutSao.layer.cornerRadius = 8
        nutSao.layer.borderWidth = 1
        nutSao.layer.borderColor = (dangSao
            ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0)
            : BangMauBCTD.vienThe).cgColor
        nutSao.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nutSao.setContentHuggingPriority(.required, for: .horizontal)
        nutSao.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutSao.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.tapMonSao.contains(mon.khoa) {
                self.tapMonSao.remove(mon.khoa)
            } else {
                self.tapMonSao.insert(mon.khoa)
            }
            self.luuVaThongBao()
            self.veLaiNoiDung()
        }, for: .touchUpInside)

        let khoaLienMach = KhoDuLieu.chuanHoaKhoaLienMachThiDua(mon.ten)
        let dangTheoDoi = KhoDuLieu.dungChung.dotThiDuaDangChon()?.danhSachMon.contains(where: { $0.khoaMon == khoaLienMach }) ?? false
        let nutThemTheoDoi = UIButton(type: .system)
        nutThemTheoDoi.setTitle(dangTheoDoi ? "✓ Theo dõi" : "+ Theo dõi", for: .normal)
        nutThemTheoDoi.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutThemTheoDoi.backgroundColor = dangTheoDoi
            ? BangMauBCTD.xanhDatChu
            : BangMauBCTD.xanhChuDao.withAlphaComponent(0.10)
        nutThemTheoDoi.setTitleColor(dangTheoDoi ? .white : BangMauBCTD.xanhChuDao, for: .normal)
        nutThemTheoDoi.layer.cornerRadius = 8
        nutThemTheoDoi.layer.borderWidth = 1
        nutThemTheoDoi.layer.borderColor = (dangTheoDoi
            ? BangMauBCTD.xanhDatChu
            : BangMauBCTD.xanhChuDao.withAlphaComponent(0.45)).cgColor
        nutThemTheoDoi.contentEdgeInsets = UIEdgeInsets(top: 4, left: 7, bottom: 4, right: 7)
        nutThemTheoDoi.setContentHuggingPriority(.required, for: .horizontal)
        nutThemTheoDoi.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutThemTheoDoi.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.batTatMonTrongDotTheoDoi(tenMon: mon.ten, khoaLienMach: khoaLienMach)
            self.khiThayDoi?()
            self.veLaiNoiDung()
        }, for: .touchUpInside)

        let hangTenVaSao = UIStackView(arrangedSubviews: [lbTen, nutThemTheoDoi, nutSao])
        hangTenVaSao.axis = .horizontal
        hangTenVaSao.spacing = 6
        hangTenVaSao.alignment = .center

        let cuonNut = UIScrollView()
        cuonNut.showsHorizontalScrollIndicator = false
        cuonNut.heightAnchor.constraint(equalToConstant: 30).isActive = true

        let hangNut = UIStackView()
        hangNut.axis = .horizontal
        hangNut.spacing = 6
        hangNut.translatesAutoresizingMaskIntoConstraints = false
        cuonNut.addSubview(hangNut)

        NSLayoutConstraint.activate([
            hangNut.topAnchor.constraint(equalTo: cuonNut.contentLayoutGuide.topAnchor),
            hangNut.bottomAnchor.constraint(equalTo: cuonNut.contentLayoutGuide.bottomAnchor),
            hangNut.leadingAnchor.constraint(equalTo: cuonNut.contentLayoutGuide.leadingAnchor),
            hangNut.trailingAnchor.constraint(equalTo: cuonNut.contentLayoutGuide.trailingAnchor),
            hangNut.heightAnchor.constraint(equalTo: cuonNut.frameLayoutGuide.heightAnchor)
        ])

        for nhom in dsNhom {
            let dangChon = (nhomHienTai?.id == nhom.id)
            let b = UIButton(type: .system)
            b.setTitle(dangChon ? "✓ \(tenNganNhom(nhom.ten))" : tenNganNhom(nhom.ten), for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            let mau = nhom.maMau.mauHeader(choXuatAnh: false)
            b.backgroundColor = dangChon ? mau : BangMauBCTD.nenThe
            b.setTitleColor(dangChon ? .white : mau, for: .normal)
            b.layer.cornerRadius = 8
            b.layer.borderWidth = 1.2
            b.layer.borderColor = mau.withAlphaComponent(dangChon ? 1.0 : 0.45).cgColor
            b.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
            b.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                if self.banDoNhom[mon.khoa] == nhom.id {
                    self.banDoNhom.removeValue(forKey: mon.khoa)
                } else {
                    self.banDoNhom[mon.khoa] = nhom.id
                    self.batTheoNhom = true
                    self.congTacTheoNhom.isOn = true
                }
                self.luuVaThongBao()
                self.veLaiNoiDung()
            }, for: .touchUpInside)
            hangNut.addArrangedSubview(b)
        }

        // Nút bỏ gán
        if nhomHienTai != nil {
            let bBo = UIButton(type: .system)
            bBo.setTitle("Bỏ nhóm", for: .normal)
            bBo.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
            bBo.backgroundColor = BangMauBCTD.nenThePhu
            bBo.setTitleColor(BangMauBCTD.chuMo, for: .normal)
            bBo.layer.cornerRadius = 8
            bBo.layer.borderWidth = 1
            bBo.layer.borderColor = BangMauBCTD.vienThe.cgColor
            bBo.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
            bBo.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.banDoNhom.removeValue(forKey: mon.khoa)
                self.luuVaThongBao()
                self.veLaiNoiDung()
            }, for: .touchUpInside)
            hangNut.addArrangedSubview(bBo)
        }

        let ngan = UIStackView(arrangedSubviews: [hangTenVaSao, cuonNut])
        ngan.axis = .vertical
        ngan.spacing = 6
        ngan.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: card.topAnchor, constant: 9),
            ngan.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -9),
            ngan.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            ngan.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10)
        ])
        return card
    }

    private func batTatMonTrongDotTheoDoi(tenMon: String, khoaLienMach: String) {
        let loai = banDoLoaiMon[khoaLienMach] ?? .soLuong
        if var dot = KhoDuLieu.dungChung.dotThiDuaDangChon() {
            if let idx = dot.danhSachMon.firstIndex(where: { $0.khoaMon == khoaLienMach }) {
                dot.danhSachMon.remove(at: idx)
            } else {
                dot.danhSachMon.append(MonTheoDoiThiDua(
                    khoaMon: khoaLienMach,
                    tenMon: tenMon,
                    loaiChiTieu: loai,
                    targetRieng: 0
                ))
            }
            KhoDuLieu.dungChung.luuDotThiDua(dot, chonLamHienTai: true)
        } else {
            let homNay = Date()
            let denNgay = Calendar.current.date(byAdding: .day, value: 6, to: homNay) ?? homNay
            let dotMoi = DotThiDuaKhoangNgay(
                id: UUID().uuidString,
                tenDot: "Đợt thi đua",
                ngayBatDau: TienIchNgay.khoa.string(from: homNay),
                ngayKetThuc: TienIchNgay.khoa.string(from: denNgay),
                danhSachMon: [
                    MonTheoDoiThiDua(
                        khoaMon: khoaLienMach,
                        tenMon: tenMon,
                        loaiChiTieu: loai,
                        targetRieng: 0
                    )
                ],
                ngayTao: homNay
            )
            KhoDuLieu.dungChung.luuDotThiDua(dotMoi, chonLamHienTai: true)
        }
    }

    // MARK: - Hành động Quản lý Nhóm

    private func moMenuQuanLyNhom(nguon: UIView?) {
        let sheet = UIAlertController(
            title: "Quản lý nhóm thi đua",
            message: "Chọn thao tác thêm, sửa tên hoặc xóa nhóm",
            preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(title: "➕ Thêm nhóm mới", style: .default) { [weak self] _ in
            self?.moHopThemNhom()
        })
        if !dsNhom.isEmpty {
            sheet.addAction(UIAlertAction(title: "✏️ Sửa tên / màu nhóm", style: .default) { [weak self] _ in
                self?.moChonNhomDeSua(nguon: nguon)
            })
            sheet.addAction(UIAlertAction(title: "🗑️ Xóa nhóm", style: .destructive) { [weak self] _ in
                self?.moChonNhomDeXoa(nguon: nguon)
            })
        }
        sheet.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = nguon ?? view
            pop.sourceRect = nguon?.bounds ?? CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func moChonNhomDeSua(nguon: UIView?) {
        let sheet = UIAlertController(
            title: "Chọn nhóm cần sửa",
            message: "Chạm vào nhóm để đổi tên hoặc đổi màu",
            preferredStyle: .actionSheet
        )
        for nhom in dsNhom {
            sheet.addAction(UIAlertAction(title: "✏️ \(nhom.ten)", style: .default) { [weak self] _ in
                self?.moHopSuaNhom(nhom)
            })
        }
        sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = nguon ?? view
            pop.sourceRect = nguon?.bounds ?? CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func moChonNhomDeXoa(nguon: UIView?) {
        guard dsNhom.count > 1 else {
            let tb = UIAlertController(
                title: "Không thể xóa nhóm cuối",
                message: "Cần giữ lại ít nhất 1 nhóm. Anh hai có thể thêm nhóm mới trước hoặc đổi tên nhóm hiện tại.",
                preferredStyle: .alert
            )
            tb.addAction(UIAlertAction(title: "OK", style: .default))
            present(tb, animated: true)
            return
        }
        let sheet = UIAlertController(
            title: "Chọn nhóm cần xóa",
            message: "Các môn thuộc nhóm bị xóa sẽ chuyển về Chưa phân nhóm",
            preferredStyle: .actionSheet
        )
        for nhom in dsNhom {
            sheet.addAction(UIAlertAction(title: "🗑️ \(nhom.ten)", style: .destructive) { [weak self] _ in
                self?.xacNhanXoaNhom(nhom)
            })
        }
        sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = nguon ?? view
            pop.sourceRect = nguon?.bounds ?? CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func moHopThemNhom() {
        let alert = UIAlertController(title: "Thêm nhóm thi đua", message: "Nhập tên nhóm mới (ví dụ: NHÓM GIA DỤNG)", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "Tên nhóm..."
            tf.autocapitalizationType = .allCharacters
        }
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        alert.addAction(UIAlertAction(title: "Tiếp chọn màu", style: .default) { [weak self] _ in
            guard let self else { return }
            let ten = (alert.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ten.isEmpty else { return }
            self.moChonMauNhom(tieuDe: "Chọn màu cho \"\(ten)\"") { mau in
                let moi = NhomMonThiDua(id: "nhom_\(UUID().uuidString.prefix(8))", ten: ten, maMau: mau)
                self.dsNhom.append(moi)
                self.luuVaThongBao()
                self.veLaiNoiDung()
            }
        })
        present(alert, animated: true)
    }

    private func moHopSuaNhom(_ nhom: NhomMonThiDua) {
        let sheet = UIAlertController(title: nhom.ten, message: "Chọn thao tác chỉnh sửa nhóm", preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "✏️ Đổi tên nhóm", style: .default) { [weak self] _ in
            guard let self else { return }
            let alert = UIAlertController(title: "Đổi tên nhóm", message: nil, preferredStyle: .alert)
            alert.addTextField { tf in
                tf.text = nhom.ten
                tf.autocapitalizationType = .allCharacters
            }
            alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
            alert.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
                guard let self else { return }
                let tenMoi = (alert.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !tenMoi.isEmpty, let i = self.dsNhom.firstIndex(where: { $0.id == nhom.id }) else { return }
                self.dsNhom[i].ten = tenMoi
                self.luuVaThongBao()
                self.veLaiNoiDung()
            })
            self.present(alert, animated: true)
        })
        sheet.addAction(UIAlertAction(title: "🎨 Đổi màu nhóm (\(nhom.maMau.tenHienThi))", style: .default) { [weak self] _ in
            guard let self else { return }
            self.moChonMauNhom(tieuDe: "Đổi màu cho \"\(nhom.ten)\"") { mauMoi in
                guard let i = self.dsNhom.firstIndex(where: { $0.id == nhom.id }) else { return }
                self.dsNhom[i].maMau = mauMoi
                self.luuVaThongBao()
                self.veLaiNoiDung()
            }
        })
        sheet.addAction(UIAlertAction(title: "🗑️ Xóa nhóm này", style: .destructive) { [weak self] _ in
            self?.xacNhanXoaNhom(nhom)
        })
        sheet.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func moChonMauNhom(tieuDe: String, chon: @escaping (MauNhomThiDua) -> Void) {
        let sheet = UIAlertController(title: tieuDe, message: nil, preferredStyle: .actionSheet)
        for mau in MauNhomThiDua.danhSachChon {
            sheet.addAction(UIAlertAction(title: mau.tenHienThi, style: .default) { _ in
                chon(mau)
            })
        }
        sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func xacNhanXoaNhom(_ nhom: NhomMonThiDua) {
        guard dsNhom.count > 1 else {
            let tb = UIAlertController(
                title: "Không thể xóa nhóm cuối",
                message: "Cần giữ lại ít nhất 1 nhóm. Anh hai có thể thêm nhóm mới trước hoặc đổi tên nhóm hiện tại.",
                preferredStyle: .alert
            )
            tb.addAction(UIAlertAction(title: "OK", style: .default))
            present(tb, animated: true)
            return
        }
        let alert = UIAlertController(
            title: "Xóa nhóm \"\(nhom.ten)\"?",
            message: "Các môn đang thuộc nhóm này sẽ chuyển về Chưa phân nhóm.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        alert.addAction(UIAlertAction(title: "Xóa", style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.dsNhom.removeAll { $0.id == nhom.id }
            self.banDoNhom = self.banDoNhom.filter { $0.value != nhom.id }
            if self.boLocNhomID == nhom.id { self.boLocNhomID = nil }
            self.luuVaThongBao()
            self.veLaiNoiDung()
        })
        present(alert, animated: true)
    }

    private func tuDongChiaNhom() {
        // Đảm bảo có 3 nhóm chuẩn nếu người dùng đã xóa mất
        for macDinh in NhomMonThiDua.macDinh where !dsNhom.contains(where: { $0.id == macDinh.id }) {
            dsNhom.append(macDinh)
        }
        var soGanMoi = 0
        for mon in cacMon {
            if let goiY = NhomMonThiDua.goiYNhomMacDinh(choTenMon: mon.ten) {
                banDoNhom[mon.khoa] = goiY
                soGanMoi += 1
            }
        }
        batTheoNhom = true
        congTacTheoNhom.isOn = true
        luuVaThongBao()
        veLaiNoiDung()

        let tb = UIAlertController(
            title: "Đã tự chia nhóm",
            message: "Đã gợi ý phân nhóm cho \(soGanMoi)/\(cacMon.count) môn vào CE – Điện máy, ICT và Dịch vụ. Bạn có thể chạm trực tiếp từng môn để chỉnh lại.",
            preferredStyle: .alert
        )
        tb.addAction(UIAlertAction(title: "OK", style: .default))
        present(tb, animated: true)
    }

    private func xacNhanXoaPhanNhom() {
        let alert = UIAlertController(
            title: "Xóa toàn bộ gán nhóm?",
            message: "Tất cả môn sẽ trở về trạng thái chưa phân nhóm (danh sách nhóm vẫn được giữ lại).",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        alert.addAction(UIAlertAction(title: "Xóa gán", style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.banDoNhom = [:]
            self.luuVaThongBao()
            self.veLaiNoiDung()
        })
        present(alert, animated: true)
    }
}
