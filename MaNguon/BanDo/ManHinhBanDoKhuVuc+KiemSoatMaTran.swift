import UIKit
import MapKit
import CoreLocation
import Security

extension ManHinhBanDoKhuVuc {
    // MARK: - Thẻ Ma Trận Phát Tờ Rơi Xoay Vòng — Đồng Bộ 2 Chiều DMX275 (Cloudflare D1 + R2)

    func taoTheMaTranPhatToRoi() -> UIView {
        khungMaTranToRoi.backgroundColor = BangMauBCTD.nenThe
        khungMaTranToRoi.layer.cornerRadius = 14
        khungMaTranToRoi.layer.borderWidth = 1.1
        khungMaTranToRoi.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        // 1. Khối Đồng bộ Cloudflare D1 + R2 (DMX275) gọn gàng — kèm nút Tuần / Web / Nhắc CN
        let khungDongBo = UIView()
        khungDongBo.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungDongBo.layer.cornerRadius = 11
        khungDongBo.layer.borderWidth = 1
        khungDongBo.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        let nhanNguonCloud = UILabel()
        nhanNguonCloud.text = "☁️ Đồng bộ DMX275 (D1 + R2)"
        nhanNguonCloud.font = .systemFont(ofSize: 12, weight: .heavy)
        nhanNguonCloud.textColor = BangMauBCTD.xanhChuDaoDam

        nhanTrangThaiDongBo.text = "Chưa có dữ liệu lịch — bấm Đồng bộ"
        nhanTrangThaiDongBo.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanTrangThaiDongBo.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiDongBo.numberOfLines = 1
        nhanTrangThaiDongBo.adjustsFontSizeToFitWidth = true
        nhanTrangThaiDongBo.minimumScaleFactor = 0.82

        let cotThongTinCloud = UIStackView(arrangedSubviews: [nhanNguonCloud, nhanTrangThaiDongBo])
        cotThongTinCloud.axis = .vertical
        cotThongTinCloud.spacing = 2

        vongQuayDMX275.color = BangMauBCTD.xanhChuDao
        vongQuayDMX275.hidesWhenStopped = true

        nutDongBoDMX275.setTitle("🔄 Đồng bộ", for: .normal)
        nutDongBoDMX275.titleLabel?.font = .systemFont(ofSize: 12, weight: .heavy)
        nutDongBoDMX275.setTitleColor(.white, for: .normal)
        nutDongBoDMX275.backgroundColor = BangMauBCTD.xanhChuDao
        nutDongBoDMX275.layer.cornerRadius = 9
        nutDongBoDMX275.contentEdgeInsets = UIEdgeInsets(top: 7, left: 11, bottom: 7, right: 11)
        nutDongBoDMX275.setContentHuggingPriority(.required, for: .horizontal)
        nutDongBoDMX275.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutDongBoDMX275.addTarget(self, action: #selector(bamDongBoDMX275ThuCong), for: .touchUpInside)

        let hangDongBoTren = UIStackView(arrangedSubviews: [cotThongTinCloud, vongQuayDMX275, nutDongBoDMX275])
        hangDongBoTren.axis = .horizontal
        hangDongBoTren.alignment = .center
        hangDongBoTren.spacing = 8

        nutChonTuanPG.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutChonTuanPG.titleLabel?.numberOfLines = 1
        nutChonTuanPG.titleLabel?.adjustsFontSizeToFitWidth = true
        nutChonTuanPG.titleLabel?.minimumScaleFactor = 0.80
        nutChonTuanPG.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutChonTuanPG.backgroundColor = BangMauBCTD.nenThe
        nutChonTuanPG.layer.cornerRadius = 8
        nutChonTuanPG.layer.borderWidth = 1
        nutChonTuanPG.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutChonTuanPG.contentHorizontalAlignment = .left
        nutChonTuanPG.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        nutChonTuanPG.showsMenuAsPrimaryAction = true
        nutChonTuanPG.isHidden = true

        nutCongDMX275.setTitle("🌐 Web ▾", for: .normal)
        nutCongDMX275.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutCongDMX275.titleLabel?.numberOfLines = 1
        nutCongDMX275.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutCongDMX275.backgroundColor = BangMauBCTD.nenThe
        nutCongDMX275.layer.cornerRadius = 8
        nutCongDMX275.layer.borderWidth = 1
        nutCongDMX275.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutCongDMX275.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
        nutCongDMX275.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        nutCongDMX275.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutCongDMX275.showsMenuAsPrimaryAction = true

        nutNhacChuNhat.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        nutNhacChuNhat.layer.cornerRadius = 8
        nutNhacChuNhat.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
        nutNhacChuNhat.setContentHuggingPriority(.required, for: .horizontal)
        nutNhacChuNhat.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutNhacChuNhat.addTarget(self, action: #selector(bamBatTatNhacChuNhat), for: .touchUpInside)

        let hangDongBoDuoi = UIStackView(arrangedSubviews: [nutChonTuanPG, nutCongDMX275, nutNhacChuNhat])
        hangDongBoDuoi.axis = .horizontal
        hangDongBoDuoi.spacing = 6
        hangDongBoDuoi.alignment = .fill

        let stackDongBo = UIStackView(arrangedSubviews: [hangDongBoTren, hangDongBoDuoi])
        stackDongBo.axis = .vertical
        stackDongBo.spacing = 7
        stackDongBo.translatesAutoresizingMaskIntoConstraints = false
        khungDongBo.addSubview(stackDongBo)
        NSLayoutConstraint.activate([
            stackDongBo.topAnchor.constraint(equalTo: khungDongBo.topAnchor, constant: 9),
            stackDongBo.leadingAnchor.constraint(equalTo: khungDongBo.leadingAnchor, constant: 10),
            stackDongBo.trailingAnchor.constraint(equalTo: khungDongBo.trailingAnchor, constant: -10),
            stackDongBo.bottomAnchor.constraint(equalTo: khungDongBo.bottomAnchor, constant: -9)
        ])

        // 1B. Khối Phân quyền Chốt tuyến duy nhất & Bản nháp (1 người chốt chính thức, người khác gửi nháp duyệt)
        khungQuyenChotTuyen.backgroundColor = BangMauBCTD.nenThePhu
        khungQuyenChotTuyen.layer.cornerRadius = 11
        khungQuyenChotTuyen.layer.borderWidth = 1.1
        khungQuyenChotTuyen.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        nhanQuyenChotTuyen.font = .systemFont(ofSize: 11.5, weight: .bold)
        nhanQuyenChotTuyen.textColor = BangMauBCTD.xanhChuDaoDam
        nhanQuyenChotTuyen.numberOfLines = 0
        nhanQuyenChotTuyen.lineBreakMode = .byWordWrapping

        for nut in [nutPhatHanhHoacGuiNhap, nutMoBanNhapTuyen, nutDanLichNVNhanh, nutTaiBanChinhThucTuWeb] {
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .heavy)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.78
            nut.layer.cornerRadius = 8
            nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 7, bottom: 7, right: 7)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
        }

        nutPhatHanhHoacGuiNhap.addTarget(self, action: #selector(bamPhatHanhHoacGuiBanNhap), for: .touchUpInside)
        nutMoBanNhapTuyen.addTarget(self, action: #selector(bamMoQuanLyWebVeTinh), for: .touchUpInside)

        nutDanLichNVNhanh.setTitle("📋 Dán lịch NV", for: .normal)
        nutDanLichNVNhanh.setTitleColor(UIColor(red: 0.05, green: 0.14, blue: 0.38, alpha: 1.0), for: .normal)
        nutDanLichNVNhanh.backgroundColor = BangMauBCTD.vangChuDao
        nutDanLichNVNhanh.layer.borderWidth = 1.1
        nutDanLichNVNhanh.layer.borderColor = UIColor(red: 0.85, green: 0.65, blue: 0.0, alpha: 0.9).cgColor
        nutDanLichNVNhanh.addTarget(self, action: #selector(bamDanLichNhanVienNhanh), for: .touchUpInside)

        nutTaiBanChinhThucTuWeb.setTitle("⬇️ Bản web", for: .normal)
        nutTaiBanChinhThucTuWeb.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutTaiBanChinhThucTuWeb.backgroundColor = BangMauBCTD.nenThe
        nutTaiBanChinhThucTuWeb.layer.borderWidth = 1
        nutTaiBanChinhThucTuWeb.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutTaiBanChinhThucTuWeb.isHidden = true
        nutTaiBanChinhThucTuWeb.addTarget(self, action: #selector(bamTaiBanChinhThucTuWeb), for: .touchUpInside)

        hangNutQuyen.axis = .horizontal
        hangNutQuyen.spacing = 6
        hangNutQuyen.distribution = .fillEqually
        [nutPhatHanhHoacGuiNhap, nutMoBanNhapTuyen].forEach { hangNutQuyen.addArrangedSubview($0) }

        hangNutQuyenDuoi.axis = .horizontal
        hangNutQuyenDuoi.spacing = 6
        hangNutQuyenDuoi.distribution = .fillEqually
        [nutDanLichNVNhanh, nutTaiBanChinhThucTuWeb].forEach { hangNutQuyenDuoi.addArrangedSubview($0) }

        let stackQuyen = UIStackView(arrangedSubviews: [nhanQuyenChotTuyen, hangNutQuyen, hangNutQuyenDuoi])
        stackQuyen.axis = .vertical
        stackQuyen.spacing = 7
        stackQuyen.translatesAutoresizingMaskIntoConstraints = false
        khungQuyenChotTuyen.addSubview(stackQuyen)
        NSLayoutConstraint.activate([
            stackQuyen.topAnchor.constraint(equalTo: khungQuyenChotTuyen.topAnchor, constant: 8),
            stackQuyen.leadingAnchor.constraint(equalTo: khungQuyenChotTuyen.leadingAnchor, constant: 10),
            stackQuyen.trailingAnchor.constraint(equalTo: khungQuyenChotTuyen.trailingAnchor, constant: -10),
            stackQuyen.bottomAnchor.constraint(equalTo: khungQuyenChotTuyen.bottomAnchor, constant: -8)
        ])

        // 2. Thanh cảnh báo tuyến chưa phát / sai điểm
        khungNhacTuyen.layer.cornerRadius = 10
        khungNhacTuyen.clipsToBounds = true
        nhanNhacTuyenChuaPhat.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanNhacTuyenChuaPhat.numberOfLines = 0
        nhanNhacTuyenChuaPhat.lineBreakMode = .byWordWrapping
        nhanNhacTuyenChuaPhat.translatesAutoresizingMaskIntoConstraints = false
        khungNhacTuyen.addSubview(nhanNhacTuyenChuaPhat)
        NSLayoutConstraint.activate([
            nhanNhacTuyenChuaPhat.topAnchor.constraint(equalTo: khungNhacTuyen.topAnchor, constant: 8),
            nhanNhacTuyenChuaPhat.leadingAnchor.constraint(equalTo: khungNhacTuyen.leadingAnchor, constant: 10),
            nhanNhacTuyenChuaPhat.trailingAnchor.constraint(equalTo: khungNhacTuyen.trailingAnchor, constant: -10),
            nhanNhacTuyenChuaPhat.bottomAnchor.constraint(equalTo: khungNhacTuyen.bottomAnchor, constant: -8)
        ])

        // 3. Cấu hình chia tuyến 2x2 thu gọn mặc định trong 1 nút tóm tắt
        nutMoCauHinhChiaTuyen.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutMoCauHinhChiaTuyen.titleLabel?.numberOfLines = 1
        nutMoCauHinhChiaTuyen.titleLabel?.adjustsFontSizeToFitWidth = true
        nutMoCauHinhChiaTuyen.titleLabel?.minimumScaleFactor = 0.80
        nutMoCauHinhChiaTuyen.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutMoCauHinhChiaTuyen.backgroundColor = BangMauBCTD.nenThePhu
        nutMoCauHinhChiaTuyen.layer.cornerRadius = 9
        nutMoCauHinhChiaTuyen.layer.borderWidth = 1
        nutMoCauHinhChiaTuyen.layer.borderColor = BangMauBCTD.vienThe.cgColor
        nutMoCauHinhChiaTuyen.contentHorizontalAlignment = .left
        nutMoCauHinhChiaTuyen.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        nutMoCauHinhChiaTuyen.addTarget(self, action: #selector(bamBatTatCauHinhChiaTuyen), for: .touchUpInside)

        khungCauHinhTuyenBoc.backgroundColor = BangMauBCTD.nenThePhu
        khungCauHinhTuyenBoc.layer.cornerRadius = 10
        khungCauHinhTuyenBoc.layer.borderWidth = 1
        khungCauHinhTuyenBoc.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungCauHinhTuyenBoc.isHidden = true

        for nut in [nutChonSoPG, nutChonSoNV, nutChonSoTuyen, nutChonBanKinhToRoi] {
            nut.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.82
            nut.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            nut.backgroundColor = BangMauBCTD.nenThe
            nut.layer.cornerRadius = 8
            nut.layer.borderWidth = 1
            nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
            nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
            nut.showsMenuAsPrimaryAction = true
        }
        nutChonBanKinhToRoi.setTitleColor(BangMauBCTD.xanhDatChu, for: .normal)
        nutChonBanKinhToRoi.layer.borderColor = BangMauBCTD.xanhDatVach.withAlphaComponent(0.5).cgColor

        let hangCauHinh1 = UIStackView(arrangedSubviews: [nutChonSoPG, nutChonSoNV])
        hangCauHinh1.axis = .horizontal
        hangCauHinh1.spacing = 7
        hangCauHinh1.distribution = .fillEqually

        let hangCauHinh2 = UIStackView(arrangedSubviews: [nutChonSoTuyen, nutChonBanKinhToRoi])
        hangCauHinh2.axis = .horizontal
        hangCauHinh2.spacing = 7
        hangCauHinh2.distribution = .fillEqually

        let stackCauHinhTuyen = UIStackView(arrangedSubviews: [hangCauHinh1, hangCauHinh2])
        stackCauHinhTuyen.axis = .vertical
        stackCauHinhTuyen.spacing = 7
        stackCauHinhTuyen.translatesAutoresizingMaskIntoConstraints = false
        khungCauHinhTuyenBoc.addSubview(stackCauHinhTuyen)
        NSLayoutConstraint.activate([
            stackCauHinhTuyen.topAnchor.constraint(equalTo: khungCauHinhTuyenBoc.topAnchor, constant: 8),
            stackCauHinhTuyen.leadingAnchor.constraint(equalTo: khungCauHinhTuyenBoc.leadingAnchor, constant: 8),
            stackCauHinhTuyen.trailingAnchor.constraint(equalTo: khungCauHinhTuyenBoc.trailingAnchor, constant: -8),
            stackCauHinhTuyen.bottomAnchor.constraint(equalTo: khungCauHinhTuyenBoc.bottomAnchor, constant: -8)
        ])

        // 4. Dòng tóm tắt xoay vòng ngắn gọn
        nhanTomTatXoayVong.font = .systemFont(ofSize: 11.5, weight: .medium)
        nhanTomTatXoayVong.textColor = BangMauBCTD.chuPhu
        nhanTomTatXoayVong.numberOfLines = 0
        nhanTomTatXoayVong.lineBreakMode = .byWordWrapping

        // 5. Hàng hành động chính (Phân lịch + Copy tuần)
        nutTaoMaTran.setTitle("⚡ Phân lịch xoay vòng", for: .normal)
        nutTaoMaTran.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutTaoMaTran.titleLabel?.numberOfLines = 1
        nutTaoMaTran.titleLabel?.adjustsFontSizeToFitWidth = true
        nutTaoMaTran.titleLabel?.minimumScaleFactor = 0.85
        nutTaoMaTran.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutTaoMaTran.backgroundColor = BangMauBCTD.vangSang
        nutTaoMaTran.layer.cornerRadius = 9
        nutTaoMaTran.layer.borderWidth = 1
        nutTaoMaTran.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutTaoMaTran.heightAnchor.constraint(equalToConstant: 36).isActive = true
        nutTaoMaTran.addTarget(self, action: #selector(bamTaoMaTranXoayVong), for: .touchUpInside)

        nutCopyMaTran.setTitle("📋 Copy tuần", for: .normal)
        nutCopyMaTran.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutCopyMaTran.titleLabel?.numberOfLines = 1
        nutCopyMaTran.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutCopyMaTran.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutCopyMaTran.layer.cornerRadius = 9
        nutCopyMaTran.layer.borderWidth = 1
        nutCopyMaTran.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutCopyMaTran.heightAnchor.constraint(equalToConstant: 36).isActive = true
        nutCopyMaTran.widthAnchor.constraint(equalToConstant: 112).isActive = true
        nutCopyMaTran.addTarget(self, action: #selector(bamCopyMaTranTuan), for: .touchUpInside)

        let hangHanhDong = UIStackView(arrangedSubviews: [nutTaoMaTran, nutCopyMaTran])
        hangHanhDong.axis = .horizontal
        hangHanhDong.spacing = 7

        // 6. Hàng 3 nút tiện ích gọn: Lịch ca | Xoay vòng | Lọc PG/NV
        for nut in [nutXemLichCa, nutSoXoayTuaThang, nutLocNhanSuMaTran] {
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.78
            nut.layer.cornerRadius = 9
            nut.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
        }

        nutXemLichCa.setTitle("🗓️ Lịch ca", for: .normal)
        nutXemLichCa.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutXemLichCa.backgroundColor = BangMauBCTD.nenThePhu
        nutXemLichCa.layer.borderWidth = 1
        nutXemLichCa.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutXemLichCa.addTarget(self, action: #selector(bamXemLichCaDaQuet), for: .touchUpInside)

        nutSoXoayTuaThang.setTitle("📊 Xoay vòng", for: .normal)
        nutSoXoayTuaThang.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutSoXoayTuaThang.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutSoXoayTuaThang.layer.borderWidth = 1
        nutSoXoayTuaThang.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutSoXoayTuaThang.addTarget(self, action: #selector(bamXemSoXoayTuaThang), for: .touchUpInside)

        nutLocNhanSuMaTran.setTitle("👤 Lọc PG/NV ▾", for: .normal)
        nutLocNhanSuMaTran.setTitleColor(BangMauBCTD.camPhanTich, for: .normal)
        nutLocNhanSuMaTran.backgroundColor = BangMauBCTD.vangNhatNen.withAlphaComponent(0.6)
        nutLocNhanSuMaTran.layer.borderWidth = 1
        nutLocNhanSuMaTran.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutLocNhanSuMaTran.contentHorizontalAlignment = .center
        nutLocNhanSuMaTran.showsMenuAsPrimaryAction = true

        let hangTienIch = UIStackView(arrangedSubviews: [nutXemLichCa, nutSoXoayTuaThang, nutLocNhanSuMaTran])
        hangTienIch.axis = .horizontal
        hangTienIch.spacing = 6
        hangTienIch.distribution = .fillEqually

        khungLichNhanSuChon.backgroundColor = BangMauBCTD.nenHeaderPhu
        khungLichNhanSuChon.layer.cornerRadius = 11
        khungLichNhanSuChon.layer.borderWidth = 1.2
        khungLichNhanSuChon.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.5).cgColor
        khungLichNhanSuChon.isHidden = true

        nganLichNhanSuChon.axis = .vertical
        nganLichNhanSuChon.spacing = 6
        nganLichNhanSuChon.translatesAutoresizingMaskIntoConstraints = false
        khungLichNhanSuChon.addSubview(nganLichNhanSuChon)
        NSLayoutConstraint.activate([
            nganLichNhanSuChon.topAnchor.constraint(equalTo: khungLichNhanSuChon.topAnchor, constant: 10),
            nganLichNhanSuChon.leadingAnchor.constraint(equalTo: khungLichNhanSuChon.leadingAnchor, constant: 10),
            nganLichNhanSuChon.trailingAnchor.constraint(equalTo: khungLichNhanSuChon.trailingAnchor, constant: -10),
            nganLichNhanSuChon.bottomAnchor.constraint(equalTo: khungLichNhanSuChon.bottomAnchor, constant: -10)
        ])

        chonLocMaTran.selectedSegmentIndex = 0
        chonLocMaTran.apportionsSegmentWidthsByContent = true
        chonLocMaTran.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11, weight: .bold)], for: .normal)
        chonLocMaTran.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11, weight: .heavy)], for: .selected)
        chonLocMaTran.addTarget(self, action: #selector(doiBoLocMaTran), for: .valueChanged)

        nganDanhSachMaTran.axis = .vertical
        nganDanhSachMaTran.spacing = 7

        let stack = UIStackView(arrangedSubviews: [
            khungDongBo, khungQuyenChotTuyen, khungNhacTuyen, nutMoCauHinhChiaTuyen, khungCauHinhTuyenBoc, nhanTomTatXoayVong, hangHanhDong, hangTienIch, khungLichNhanSuChon, chonLocMaTran, nganDanhSachMaTran
        ])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        khungMaTranToRoi.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: khungMaTranToRoi.topAnchor, constant: 11),
            stack.leadingAnchor.constraint(equalTo: khungMaTranToRoi.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: khungMaTranToRoi.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: khungMaTranToRoi.bottomAnchor, constant: -11)
        ])

        return khungMaTranToRoi
    }

    // MARK: - Tab Kiểm Soát Trực Tiếp (Thống Kê Đúng/Sai Tuyến + Danh Sách Check-in PWA)

    func taoTabKiemSoatCheckIn() -> UIView {
        let the = taoKhungThe()

        func taoOThongKe(tieuDe: String, nhanSo: UILabel, mauChu: UIColor, mauNen: UIColor, mauVien: UIColor, khung: UIView? = nil) -> UIView {
            let v = khung ?? UIView()
            v.backgroundColor = mauNen
            v.layer.cornerRadius = 11
            v.layer.borderWidth = 1.1
            v.layer.borderColor = mauVien.cgColor

            nhanSo.text = "0"
            nhanSo.font = .systemFont(ofSize: 20, weight: .heavy)
            nhanSo.textColor = mauChu
            nhanSo.textAlignment = .center

            let lb = UILabel()
            lb.text = tieuDe
            lb.font = .systemFont(ofSize: 11, weight: .bold)
            lb.textColor = BangMauBCTD.chuPhu
            lb.textAlignment = .center
            lb.numberOfLines = 1
            lb.adjustsFontSizeToFitWidth = true
            lb.minimumScaleFactor = 0.8

            let st = UIStackView(arrangedSubviews: [nhanSo, lb])
            st.axis = .vertical
            st.spacing = 2
            st.translatesAutoresizingMaskIntoConstraints = false
            v.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: v.topAnchor, constant: 9),
                st.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 6),
                st.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -6),
                st.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -9)
            ])
            return v
        }

        let oTong = taoOThongKe(
            tieuDe: "📸 Check-in",
            nhanSo: nhanSoTongKiemSoat,
            mauChu: BangMauBCTD.xanhChuDaoDam,
            mauNen: BangMauBCTD.nenHeaderPhu,
            mauVien: BangMauBCTD.vienXanhNhat
        )
        let oDung = taoOThongKe(
            tieuDe: "🟢 Đúng tuyến",
            nhanSo: nhanSoDungKiemSoat,
            mauChu: BangMauBCTD.xanhDatChu,
            mauNen: BangMauBCTD.xanhDatNenDong,
            mauVien: BangMauBCTD.xanhDatVach.withAlphaComponent(0.55)
        )
        let oSai = taoOThongKe(
            tieuDe: "🚨 Sai điểm",
            nhanSo: nhanSoSaiKiemSoat,
            mauChu: BangMauBCTD.doYeuChu,
            mauNen: BangMauBCTD.doYeuNenDong,
            mauVien: BangMauBCTD.doYeuVach.withAlphaComponent(0.65),
            khung: theKPISaiKiemSoat
        )

        let hangKPI = UIStackView(arrangedSubviews: [oTong, oDung, oSai])
        hangKPI.axis = .horizontal
        hangKPI.spacing = 7
        hangKPI.distribution = .fillEqually

        let nutDongBoKS = UIButton(type: .system)
        nutDongBoKS.setTitle("🔄 Đồng bộ", for: .normal)
        nutDongBoKS.setTitleColor(.white, for: .normal)
        nutDongBoKS.backgroundColor = BangMauBCTD.xanhChuDao
        nutDongBoKS.addTarget(self, action: #selector(bamDongBoDMX275ThuCong), for: .touchUpInside)

        let nutXemBanDoKS = UIButton(type: .system)
        nutXemBanDoKS.setTitle("🗺️ Xem bản đồ", for: .normal)
        nutXemBanDoKS.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutXemBanDoKS.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutXemBanDoKS.layer.borderWidth = 1
        nutXemBanDoKS.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutXemBanDoKS.addTarget(self, action: #selector(bamXemTatCaCheckInTrenBanDo), for: .touchUpInside)

        nutKiemSoatTuan.setTitle("📋 Theo buổi", for: .normal)
        nutKiemSoatTuan.setTitleColor(.white, for: .normal)
        nutKiemSoatTuan.backgroundColor = BangMauBCTD.xanhLaDam
        nutKiemSoatTuan.addTarget(self, action: #selector(bamXemKiemSoatTuan), for: .touchUpInside)

        for nut in [nutDongBoKS, nutXemBanDoKS, nutKiemSoatTuan] {
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.8
            nut.layer.cornerRadius = 9
            nut.contentEdgeInsets = UIEdgeInsets(top: 7, left: 6, bottom: 7, right: 6)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
        }

        let hangNutKS = UIStackView(arrangedSubviews: [nutDongBoKS, nutXemBanDoKS, nutKiemSoatTuan])
        hangNutKS.axis = .horizontal
        hangNutKS.spacing = 6
        hangNutKS.distribution = .fillEqually

        chonLocKiemSoat.selectedSegmentIndex = 0
        chonLocKiemSoat.apportionsSegmentWidthsByContent = true
        chonLocKiemSoat.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11.5, weight: .bold)], for: .normal)
        chonLocKiemSoat.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 11.5, weight: .heavy)], for: .selected)
        chonLocKiemSoat.addTarget(self, action: #selector(doiLocKiemSoat), for: .valueChanged)

        nganDanhSachKiemSoat.axis = .vertical
        nganDanhSachKiemSoat.spacing = 8

        let stack = UIStackView(arrangedSubviews: [hangKPI, hangNutKS, chonLocKiemSoat, nganDanhSachKiemSoat])
        stack.axis = .vertical
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 11),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -11),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -11)
        ])

        return the
    }

    @objc func doiLocKiemSoat() {
        capNhatTabKiemSoat()
    }

    @objc func bamXemTatCaCheckInTrenBanDo() {
        cheDoTrangThaiPhat = true
        hienTuyenToRoi = true
        tuyenDangLocTrenBanDo = nil
        capNhatNutCheDoTrangThaiPhat()
        dungLaiThanhChuThichTuyen()
        capNhatKhungTuyenPhatToRoi()
        capNhatTamVaVongTronTrenBanDo(diChuyenCamera: false)
        veLaiGhimVaTuyenTrenBanDo()
        chuyenSangTabBanDoVaCuonDenBanDo()
        zoomToanCanhTrangThaiPhat()
    }

    func capNhatTabKiemSoat() {
        let nguongGPS = cauHinhPhanTuyen.nguongKiemSoatMet
        let tatCa = dsCheckInPWA.map { bc in
            (banGhi: bc, ketQua: BoKiemTraViTriPhatToRoi.phanTich(banGhi: bc, trong: keHoachMaTran, nguongMet: nguongGPS))
        }
        let dsSai = tatCa.filter { $0.ketQua.laSaiViTri }
        let dsDung = tatCa.filter { !$0.ketQua.laSaiViTri }

        nhanSoTongKiemSoat.text = "\(tatCa.count)"
        nhanSoDungKiemSoat.text = "\(dsDung.count)"
        nhanSoSaiKiemSoat.text = "\(dsSai.count)"
        theKPISaiKiemSoat.layer.borderWidth = dsSai.isEmpty ? 1.0 : 1.6

        chonLocKiemSoat.setTitle(dsSai.isEmpty ? "🚨 Sai điểm" : "🚨 Sai (\(dsSai.count))", forSegmentAt: 0)
        chonLocKiemSoat.setTitle("📸 Tất cả (\(tatCa.count))", forSegmentAt: 1)
        chonLocKiemSoat.setTitle("🟢 Đúng (\(dsDung.count))", forSegmentAt: 2)

        chonTabConKhuVuc.setTitle(dsSai.isEmpty ? "🛡️ Kiểm soát" : "🚨 Sai (\(dsSai.count))", forSegmentAt: 2)

        if dsSai.isEmpty {
            khungCanhBaoSaiBanDo.isHidden = true
        } else {
            let tenNgan = dsSai.prefix(2).map { "\($0.banGhi.tenSachKhongNgoac) (\($0.ketQua.nhanGhimNgan))" }.joined(separator: ", ")
            let them = dsSai.count > 2 ? " +\(dsSai.count - 2)" : ""
            nhanCanhBaoSaiBanDo.text = "🚨 \(dsSai.count) lượt phát sai tuyến/lệch điểm: \(tenNgan)\(them)  ›"
            khungCanhBaoSaiBanDo.isHidden = false
        }

        nganDanhSachKiemSoat.arrangedSubviews.forEach {
            nganDanhSachKiemSoat.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let dsHien: [(banGhi: BanGhiCheckInPWA, ketQua: KetQuaKiemTraViTriCheckIn)]
        switch chonLocKiemSoat.selectedSegmentIndex {
        case 0: dsHien = dsSai
        case 2: dsHien = dsDung
        default: dsHien = dsSai + dsDung
        }

        if dsHien.isEmpty {
            let lb = UILabel()
            if tatCa.isEmpty {
                lb.text = "Chưa có lượt check-in nào từ DMX275. Bấm “🔄 Đồng bộ” để tải dữ liệu mới nhất."
            } else if chonLocKiemSoat.selectedSegmentIndex == 0 {
                lb.text = "🟢 Tuyệt vời! Không có lượt check-in nào bị phát sai tuyến hoặc lệch điểm (ngưỡng \(Int(nguongGPS))m)."
            } else {
                lb.text = "Không có lượt check-in nào trong bộ lọc này."
            }
            lb.font = .systemFont(ofSize: 12.5, weight: .semibold)
            lb.textColor = BangMauBCTD.chuPhu
            lb.textAlignment = .center
            lb.numberOfLines = 0
            lb.lineBreakMode = .byWordWrapping
            nganDanhSachKiemSoat.addArrangedSubview(lb)
            return
        }

        for item in dsHien {
            nganDanhSachKiemSoat.addArrangedSubview(taoTheKiemSoatCheckInInline(item.banGhi, ketQua: item.ketQua))
        }
    }

    func taoTheKiemSoatCheckInInline(_ bc: BanGhiCheckInPWA, ketQua kq: KetQuaKiemTraViTriCheckIn) -> UIView {
        let laSai = kq.laSaiViTri
        let the = UIControl()
        the.backgroundColor = laSai ? BangMauBCTD.doYeuNenDong : BangMauBCTD.nenThePhu
        the.layer.cornerRadius = 10
        the.layer.borderWidth = laSai ? 1.5 : 1
        the.layer.borderColor = (laSai ? BangMauBCTD.doYeuVach : BangMauBCTD.vienThe).cgColor

        let thumb = UIImageView()
        thumb.backgroundColor = BangMauBCTD.nenThe
        thumb.contentMode = .scaleAspectFill
        thumb.clipsToBounds = true
        thumb.layer.cornerRadius = 8
        thumb.translatesAutoresizingMaskIntoConstraints = false
        thumb.widthAnchor.constraint(equalToConstant: 62).isActive = true
        thumb.heightAnchor.constraint(equalToConstant: 62).isActive = true
        BoTaiAnhCheckInPWA.dungChung.taiAnh(cho: bc) { img in
            thumb.image = img ?? UIImage(systemName: "photo")
        }

        let lbTen = UILabel()
        lbTen.text = "\(laSai ? "🚨" : "✅") \(bc.hoTen) (\(bc.nhom)) • \(bc.tuyen)"
        lbTen.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbTen.textColor = laSai ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhChuDaoDam
        lbTen.numberOfLines = 0
        lbTen.lineBreakMode = .byWordWrapping

        var cotViews: [UIView] = [lbTen]
        if kq.trangThai != .chuaCoDuLieu {
            let lbTT = UILabel()
            lbTT.text = kq.tieuDeTrangThai
            lbTT.font = .systemFont(ofSize: 11.5, weight: .heavy)
            lbTT.textColor = (kq.trangThai == .dungDiem)
                ? BangMauBCTD.xanhDatChu
                : (kq.laSaiSangTuyenKhac ? BangMauBCTD.doYeuChu : BangMauBCTD.vangKhaChu)
            lbTT.numberOfLines = 0
            lbTT.lineBreakMode = .byWordWrapping
            cotViews.append(lbTT)
        }

        let lbPhu = UILabel()
        lbPhu.text = "🕒 \(bc.thoiGian)\n📍 \(bc.diaDiem)"
        lbPhu.font = .systemFont(ofSize: 11.5, weight: .medium)
        lbPhu.textColor = BangMauBCTD.chuPhu
        lbPhu.numberOfLines = 0
        lbPhu.lineBreakMode = .byWordWrapping
        cotViews.append(lbPhu)

        let nutAnh = UIButton(type: .system)
        nutAnh.setTitle("🖼️ Xem ảnh", for: .normal)
        nutAnh.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutAnh.setTitleColor(.white, for: .normal)
        nutAnh.backgroundColor = laSai ? UIColor(red: 0.86, green: 0.15, blue: 0.15, alpha: 1.0) : BangMauBCTD.xanhChuDao
        nutAnh.layer.cornerRadius = 7
        nutAnh.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutAnh.addAction(UIAction { [weak self] _ in
            self?.moChiTietCheckInPWA(bc, ketQua: kq)
        }, for: .touchUpInside)

        let nutBanDo = UIButton(type: .system)
        nutBanDo.setTitle("📍 Bản đồ", for: .normal)
        nutBanDo.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .bold)
        nutBanDo.setTitleColor(laSai ? BangMauBCTD.doYeuChu : BangMauBCTD.xanhDatChu, for: .normal)
        nutBanDo.backgroundColor = laSai ? BangMauBCTD.doYeuPill : BangMauBCTD.xanhDatPill
        nutBanDo.layer.cornerRadius = 7
        nutBanDo.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        nutBanDo.isEnabled = (bc.toaDoHopLe != nil)
        nutBanDo.alpha = (bc.toaDoHopLe != nil) ? 1.0 : 0.45
        nutBanDo.addAction(UIAction { [weak self] _ in
            self?.zoomDenGhimCheckInPWA(bc)
        }, for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutAnh, nutBanDo])
        hangNut.axis = .horizontal
        hangNut.spacing = 6
        cotViews.append(hangNut)

        let cot = UIStackView(arrangedSubviews: cotViews)
        cot.axis = .vertical
        cot.spacing = 4

        let hang = UIStackView(arrangedSubviews: [thumb, cot])
        hang.axis = .horizontal
        hang.spacing = 9
        hang.alignment = .top
        hang.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: the.topAnchor, constant: 8),
            hang.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 8),
            hang.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -8),
            hang.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -8)
        ])

        the.addAction(UIAction { [weak self] _ in
            self?.moChiTietCheckInPWA(bc, ketQua: kq)
        }, for: .touchUpInside)

        return the
    }

    @objc func bamBatTatNhacChuNhat() {
        let batMoi = !KhoMaTranPhatToRoi.dungChung.dangBatNhacChuNhat
        KhoMaTranPhatToRoi.dungChung.capNhatNhacChuNhatHangTuan(bat: batMoi) { [weak self] _, msg in
            self?.capNhatNutNhacChuNhat()
            self?.hienThongBao(tieuDe: "Nhắc lịch Chủ nhật hằng tuần", noiDung: msg)
        }
    }

    func capNhatNutNhacChuNhat() {
        let dangBat = KhoMaTranPhatToRoi.dungChung.dangBatNhacChuNhat
        nutNhacChuNhat.setTitle(dangBat ? "🔔 Nhắc CN" : "🔕 Nhắc CN", for: .normal)
        nutNhacChuNhat.backgroundColor = dangBat ? BangMauBCTD.xanhDatPill : BangMauBCTD.nenHeaderPhu
        nutNhacChuNhat.setTitleColor(dangBat ? BangMauBCTD.xanhDatChu : BangMauBCTD.chuPhu, for: .normal)
    }

    @objc func bamDongBoDMX275ThuCong() {
        dongBoToanBoTuDMX275(imLang: false)
    }

    func layLinkWebVeTinhCaNhan() -> String {
        if let u = webUrlCaNhan, !u.isEmpty { return u }
        let base = KhoMaTranPhatToRoi.dungChung.layLinkCongDMX275().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh
        return "\(base)/?w=\(tenant)"
    }

    func capNhatMenuCongDMX275() {
        let portalUrl = layLinkWebVeTinhCaNhan()
        let duocDungWeb = DichVuDongBo.dungChung.choDungWeb
        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh.uppercased()
        var muc: [UIAction] = []
        if duocDungWeb {
            muc.append(UIAction(title: "👥 Quản lý Bộ PG / NV & Tài khoản Web (\(tenant))") { [weak self] _ in
                self?.bamMoQuanLyWebVeTinh()
            })
            muc.append(UIAction(title: "📋 Dán lịch làm việc Nhân viên...") { [weak self] _ in
                self?.bamDanLichNhanVienNhanh()
            })
            muc.append(UIAction(title: "📋 Copy link Web riêng (?w=\(DichVuDongBo.dungChung.maCumWebVeTinh))") { [weak self] _ in
                UIPasteboard.general.string = portalUrl
                self?.hienThongBao(
                    tieuDe: "✅ Đã sao chép link Web riêng",
                    noiDung: "\(portalUrl)\n\nGửi link này cùng tài khoản đăng nhập cho PG/NV của cụm \(tenant). Web tự tách dữ liệu hoàn toàn độc lập."
                )
            })
            muc.append(UIAction(title: "🌐 Mở Web vệ tinh trên Safari") { [weak self] _ in
                let openStr = (self?.webSsoUrlCaNhan?.isEmpty == false) ? (self?.webSsoUrlCaNhan ?? portalUrl) : portalUrl
                if let url = URL(string: openStr) {
                    UIApplication.shared.open(url)
                }
            })
            muc.append(UIAction(title: "🚀 Đẩy tuyến hiện tại lên Web riêng") { [weak self] _ in
                self?.bamPhatHanhHoacGuiBanNhap()
            })
        }
        muc.append(UIAction(title: "📥 Bản nháp tuyến đã lưu...") { [weak self] _ in
            self?.bamMoHopBanNhapTuyen()
        })
        muc.append(UIAction(title: "✏️ Đổi địa chỉ máy chủ Web...") { [weak self] _ in
            self?.moHopDoiLinkCongDMX275()
        })
        nutCongDMX275.menu = UIMenu(title: "Web vệ tinh (\(tenant))", children: muc)
    }

    @objc func bamMoQuanLyWebVeTinh() {
        guard DichVuDongBo.dungChung.choDungWeb else {
            hienThongBao(
                tieuDe: "🔒 Chưa cấp quyền Web vệ tinh",
                noiDung: "Tài khoản \"\(DichVuDongBo.dungChung.tenDangNhap)\" chưa được Admin bật quyền 🌐 Web vệ tinh trong mục Quản trị tài khoản."
            )
            return
        }
        let vc = HopQuanLyWebVeTinhViewController(webUrlMacDinh: layLinkWebVeTinhCaNhan()) { [weak self] in
            self?.dongBoToanBoTuDMX275(imLang: true)
        }
        let nav = UINavigationController(rootViewController: vc)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc func bamDanLichNhanVienNhanh() {
        guard DichVuDongBo.dungChung.choDungWeb else {
            hienThongBao(
                tieuDe: "🔒 Chưa cấp quyền Web vệ tinh",
                noiDung: "Tài khoản \"\(DichVuDongBo.dungChung.tenDangNhap)\" chưa được Admin bật quyền 🌐 Web vệ tinh trong mục Quản trị tài khoản."
            )
            return
        }
        let tenant = DichVuDongBo.dungChung.maCumWebVeTinh.uppercased()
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
            self.vongQuayDMX275.startAnimating()
            self.nutDanLichNVNhanh.isEnabled = false
            self.nhanTrangThaiDongBo.text = "⏳ Đang lưu & đồng bộ lịch Nhân viên lên cụm \(tenant)..."
            DichVuDongBo.dungChung.themNVWeb(bulkText: raw, fallbackWeek: fallbackWeek) { [weak self] res in
                guard let self else { return }
                self.vongQuayDMX275.stopAnimating()
                self.nutDanLichNVNhanh.isEnabled = true
                switch res {
                case .success(let ph):
                    let soNV = ph.staff?.count ?? 0
                    let cheDo = (ph.mode == "tsv") ? "bảng phân ca Excel" : "danh sách nhân viên"
                    let nhanTuan = (ph.week_label ?? "").isEmpty ? "" : " (\(ph.week_label ?? ""))"
                    self.dongBoToanBoTuDMX275(imLang: true)
                    self.hienThongBao(
                        tieuDe: "✅ Đã lưu Lịch Nhân viên",
                        noiDung: "Đã cập nhật \(cheDo)\(nhanTuan) gồm \(soNV) nhân viên cho cụm \(tenant) và tự động đồng bộ về App & Web.\n\nBấm “⚡ Phân lịch xoay vòng” nếu muốn chia lại ma trận phát tờ rơi theo lịch mới."
                    )
                case .failure(let loi):
                    self.capNhatGiaoDienMaTran()
                    self.hienThongBao(tieuDe: "Chưa lưu được lịch Nhân viên", noiDung: loi.localizedDescription)
                }
            }
        }
        hienHopThoaiDMX(
            tieuDe: "📋 Dán lịch làm việc Nhân viên",
            huongDan: "• Copy trực tiếp bảng phân ca 6 ca (Excel) từ MWG/ĐMX rồi dán vào ô dưới (tự nhận ngày nếu có dòng ngày đầu).\n• Hoặc dán danh sách tên NV (cách nhau dấu phẩy / xuống dòng).\n• Nếu bảng không có ngày tháng, chọn Tuần hiện tại hoặc Tuần tiếp theo.",
            cacTruong: [
                TruongNhapDMX(
                    nhan: "Bảng phân ca Excel hoặc danh sách tên NV (cụm \(tenant))",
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
}
